(load "gates/common.lisp")
(in-package #:lisploop2)
(defvar *only-recurrence-tools* t)
(load (merge-pathnames "recurrences.lisp" *load-truename*))

(defun lift-teachers (files)
  (loop for form in (mapcan #'read-forms files) for id from 1
        for task = (rec-task form :rows)
        for env = (loop for x in (task-params task) collect (cons (term-head x) (term-type x)))
        for tm = (parse-term (getf form :solution) env (task-returns task))
        do (setf (task-name task) id)
        collect (accepted-instance :task task :program tm
                                   :checks (append (task-rows (rec-task form :test))
                                                   (task-rows (rec-task form :wide))))))


(defun check-lifted-code (dict instances saved ledger log)
  ;; Use the actual dictionary prefixes. Re-read every written call
  ;; in the final scope. Count even programs that were left alone.
  (let* ((*kernel* (fresh-kernel)) (*library* nil)
         (before (corpus-bits instances (scope-names))) (index (make-hash-table))
         (definitions 0) (after 0) (hits 0) (charged 0))
    (dolist (a dict)
      (let* ((e (abstraction-entry a)) (env (loop for (n tp) in (entry-params e) collect (cons n tp)))
             (body (parse-term (entry-program e) env (entry-returns e)))
             (price (let ((*names-in-scope* (scope-names))) (definition-bits e body))))
        (incf definitions price)
        (define-entry (copy-entry e))
        (dolist (site (abstraction-sites a))
          (assert (not (gethash (first site) index)))
          (setf (gethash (first site) index) site))))
    (let ((*names-in-scope* (scope-names)))
      (dolist (inst instances)
        ;; EMIT-TERM looks up leaves by identity. Reparse both the
        ;; variables and the body inside this same child kernel.
        (let* ((task (instance-task inst)) (site (gethash (task-name task) index))
               (env (loop for x in (task-params task) collect (cons (term-head x) (term-type x))))
               (params (loop for (name . tp) in env collect (var name tp)))
               (form (if site (third site) (term->sexp (instance-program inst))))
               (tm (parse-term form env (task-returns task)))
               (size (term-bits tm params)))
          (incf after size)
          (when site
            (incf hits)
            (incf charged (second site))
            (assert (= (fourth site) size))
            (assert (matches-instance-p tm inst ledger))))))
    (assert (and (= hits (hash-table-count index)) (= saved (- before definitions after))))
    (format log "before ~d  references ~d  definitions ~d  saved ~d  rewritten ~d  gross ~d  check ~d~%"
            before after definitions saved hits charged (ledger-total ledger))))

(defun record-lots (offers instances out)
  ;; Emit the actual support-overlap graph and prices for comparing
  ;; optimizers without paying for the program search again.
  (let* ((scope (scope-names)) (n (length scope)) (ledger (make-ledger))
         (original (corpus-bits instances scope))
         (wider (padded-names scope (1+ (ash 1 (index-width n)))))
         (slopes (loop for a in offers collect (offer-slope a wider ledger))))
    (format out "width~cn~ctax~cname~cslope~cprofit~cmask~%" #\Tab #\Tab #\Tab #\Tab #\Tab #\Tab)
    (loop for width from (index-width (1+ n)) to (index-width (+ n (length offers))) do
      (let* ((labels (padded-names scope (ash 1 width)))
             (tax (- (corpus-bits instances labels) original))
             (items (priced-lots offers slopes instances labels ledger)))
        (dolist (x items)
          (format out "~d~c~d~c~d~c~s~c~d~c~d~c~d~%" width #\Tab n #\Tab tax #\Tab
                  (entry-name (abstraction-entry (lot-offer x))) #\Tab (lot-slope x)
                  #\Tab (lot-profit x) #\Tab (lot-mask x)))))))

(defun lift-experiment (out budget files)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*print-pretty* nil)
         (*print-case* :downcase) (*read-eval* nil)
         (ledger (make-ledger)) (instances (lift-teachers files)))
    (multiple-value-bind (offers count) (abstract-callbacks instances ledger :budget 300000000)
      (assert (integerp count))
      (format t "sources ~d  groups ~d  offers ~d  learning ~d  ~s~%"
              (length instances) count (length offers) (ledger-total ledger) (ledger-counts ledger))
      (let ((start (ledger-total ledger)))
        (multiple-value-bind (dict saved others) (dictionary-proposals offers instances ledger budget)
          (format t "selected ~d  eligible ~d  saving ~d  selection ~d  cap ~d  total ~d~%"
                  (length dict) (length others) saved (- (ledger-total ledger) start) budget
                  (ledger-total ledger))
          (save-library (merge-pathnames "learned.sexp" out) (mapcar #'abstraction-entry dict))
          (with-open-file (f (merge-pathnames "lots.tsv" out) :direction :output)
            (record-lots offers instances f))
          (with-open-file (f (merge-pathnames "offers.tsv" out) :direction :output)
            (format f "name~cslot~cuses~calone~cdefinition~cfunctions~cbody~%"
                    #\Tab #\Tab #\Tab #\Tab #\Tab #\Tab)
            (dolist (a offers)
              (let* ((e (abstraction-entry a)) (slot (position e dict :key #'abstraction-entry)))
                (format f "~s~c~d~c~d~c~d~c~d~c~d~c~s~%"
                        (entry-name e) #\Tab (if slot (1+ slot) 0) #\Tab (length (abstraction-sites a)) #\Tab
                        (abstraction-gain a) #\Tab (abstraction-definition a) #\Tab
                        (count-if (lambda (arg) (fn-type-p (second arg))) (entry-params e))
                        #\Tab (entry-program e)))))
          (check-lifted-code dict instances saved (make-ledger) t))))))

(destructuring-bind (dir cells &rest files) (cdr sb-ext:*posix-argv*)
  (lift-experiment (pathname (concatenate 'string dir "/")) (parse-integer cells) files))

;;; Enumerate a small typed product and a set of target outputs.
;;; Check every conflict by querying every completion separately.
(load "gates/common.lisp")
(in-package #:lisploop2)

(defparameter *experiments*
  '((direct t ((f (:fn (:int) :int))) (tabulate (length data) f))
    (indirect t ((g (:fn (:int) :bool)))
      (where (length data) (lambda (i) (call g (at data i)))))
    (both t ((f (:fn (:int) :int)) (g (:fn (:int) :bool)))
      (where (length data) (lambda (i) (call g (try (call f (at data i)) 0)))))
    (repeated t ((f (:fn (:int) :int)))
      (scan 1 (lambda (a v0) (+ (call f v0) (call f (+ a v0)))) data))
    (paired t ((f (:fn (:int :int) :int)) (g (:fn (:int) :bool)))
      (scan 0 (lambda (a x) (try (if (call g x) (call f x a) (call f a x)) x)) data))
    (two-args t ((f (:fn (:int :int) :int))) (scan (length data) f data))
    (open-count nil ((f (:fn (:int) :int))) (tabulate (call f (length data)) f))
    (open-source nil ((f (:fn (:int) :int)))
      (scan 0 (lambda (a x) (+ a x)) (tabulate (length data) f)))
    (open-init nil ((f (:fn (:int) :int)))
      (scan (call f 0) (lambda (a x) (+ a x)) data))
    (recover-all nil ((f (:fn (:int) :int)))
      (try (tabulate (length data) f) data))
    (reduction nil ((f (:fn (:int) :int)))
      (fold data (lambda (a x) (tabulate (length a) (lambda (i) (call f (+ i x))))) data))))

(defun alternatives (spec)
  (destructuring-bind (slot inputs ops) spec
    (declare (ignore ops))
    (let* ((type (term-type slot))
           (vars (remove-if-not (lambda (v) (eq (term-kind v) :var)) inputs))
           (scope (loop for v in vars collect (cons (term-head v) (term-type v))))
           (parameters (loop for (nm . tp) in scope when (eq tp :int) collect nm))
           (a (first parameters)) (b (second parameters))
           (forms (if (eq type :bool)
                      '((< x 0) (< 0 x) (= x 1) (< (/ 1 x) 0) (= x (length v0)))
                      (append '(0 1 -1 x (+ x 1) (/ 1 x) (try (/ 1 x) 1)
                                (length v0) (at v0 x))
                              (when b '(y (+ x y) (- x y) (try (/ y x) y)))))))
      (assert (and a (not (member 'v0 parameters))))
      (loop for f in forms
            collect (cons slot (parse-term (sublis (list (cons 'x a) (cons 'y b)) f) scope type))))))

(defun product-bindings (specs)
  (if (null specs) '(nil)
      (let ((rhs (product-bindings (cdr specs))))
        (loop for alt in (alternatives (first specs))
              append (loop for rest in rhs collect (cons alt rest))))))

(defun answers-like-p (bindings specs path)
  (loop for ((index . args) . value) in path
        for term = (cdr (nth index bindings))
        for env = (loop for x in (second (nth index specs)) for arg across args
                        when (eq (term-kind x) :var) collect (cons (term-head x) arg))
        always (cell= (run-term term env) value)))

(defun same-history-p (a b)
  (and (= (length a) (length b))
       (loop for ((i . x) . u) in a for ((j . y) . v) in b
             always (and (= i j) (cell= x y) (cell= u v)))))

(defvar *extra-step-check* nil)

(defun compare-replies (frame context bindings test outcomes stats)
  (flet ((ask (*observe-steps*)
           (setf (demand-frame-step-test frame) (and *observe-steps* test))
           (multiple-value-list (demand-call context bindings frame))))
    (let* ((plain (ask nil)) (early (ask :prefix)) (cut (ask :slice))
           (answers (second early)) (proof (second cut))
           (match (cdr (assoc bindings outcomes))) (short (< (length proof) (length answers))))
      (when *extra-step-check*
        (funcall *extra-step-check* (ask :predicate) early outcomes stats))
      (charge stats :pairs)
      (assert (eq match (first plain)))
      (assert (eq match (first early)))
      (assert (eq match (first cut)))
      (cond
        (match
         (charge stats :solved)
         (assert (and (same-history-p (car (second plain)) (car answers))
                      (same-history-p (car answers) (car proof)))))
        (t
         (when (< (length answers) (length (second plain))) (charge stats :early))
         (when short (charge stats :short))
         (assert (and (<= (length proof) (length answers) (length (second plain)))
                      (same-history-p answers (subseq (second plain) 0 (length answers)))
                      (same-history-p proof (last answers (length proof)))))
         (let ((specs (demand-frame-columns frame)))
           (assert (answers-like-p bindings specs proof))
           ;; Use the substituted VM result as the oracle. Allow class
           ;; membership even when the alternative would not make the call.
           (loop for (other . ok) in outcomes do
             (charge stats :tested)
             (when (answers-like-p other specs proof)
               (charge stats :same)
               (assert (not ok))
               (when (and short (not (answers-like-p other specs answers)))
                 (charge stats :more))))))))))

(defun check-case (e wanted x xs target stats)
  (let* ((cost (make-ledger)) (*search* (make-search-state :ledger cost)) (*reserved-inputs* '(v0))
         (tk (make-task :params (list x) :rows (list (cons (list xs) target))
                        :returns '(:seq :int)))
         (p (root-problem tk (task-rows tk))) (plans (call-placements p cost))
         (plan (first plans)))
    (assert (and (= (length plans) 1) (eq (call-plan-entry plan) e)))
    (ensure-bank p)
    (multiple-value-bind (pattern specs) (call-pattern plan p cost)
      (let* ((slot (caar specs)) (ctx (pull-back p pattern)) (rows (requirement-rows p))
             (client (%make-problem :parent p :owner p :label :callback :type (term-type slot)
                                    :hole slot :requirement ctx :rows rows))
             (test (forced-steps plan pattern ctx cost))
             (frame (make-demand-frame :ledger cost :problem client :columns specs
                                       :trial (make-demand-trial) :review t))
             (out (loop for b in (product-bindings specs)
                        for v = (run-term (substitute-term ctx b) (car rows))
                        do (assert (not (fuel-out-p v))) (when (fault-p v) (charge stats :faults))
                        collect (cons b (eq t v)))))
        (assert (eq wanted (not (null test))))
        (dolist (pair out) (compare-replies frame ctx (car pair) test out stats))
        (when (and wanted (zerop (length xs)) (zerop (length target)))
          (let ((was (entry-program e)))
            (unwind-protect
                 (progn (setf (entry-program e) 'data)
                        (assert (null (forced-steps plan pattern ctx cost))))
              (setf (entry-program e) was))))))))

(defparameter *stats* (append '(:pairs :solved :faults :early :short :tested :same :more)
                              (when *extra-step-check* '(:claims :questions :refuted :extended))))

(defun check-constructor (spec)
  (destructuring-bind (name wanted params program) spec
    (let* ((*kernel* (fresh-kernel)) (*library* nil) (*record* nil) (*use-scope-guards* nil)
           (stats (make-ledger)) (x (var 'v0 '(:seq :int)))
           (e (make-entry :name name :origin :hof :program program :returns '(:seq :int)
                          :params (append params '((data (:seq :int)))))))
      (define-entry e)
      (dolist (xs '(#() #(0) #(1) #(1 0) #(-1 1) #(0 1 2) #(1 2 0) #(-2 0 1 2)))
        (dolist (target '(#() #(1) #(0) #(2) #(-1) #(1 0) #(1 1) #(1 2) #(0 1)
                          #(0 1 2) #(1 1 1) #(0 1 3) #(-2 -2 -1 1) #(0 1 2 3)))
          (check-case e wanted x xs target stats)))
      (unless wanted (assert (= 0 (ledger-count stats :short) (ledger-count stats :early))))
      (format t "~(~a~)" name)
      (dolist (k *stats*) (format t "~c~d" #\Tab (ledger-count stats k)))
      (terpri) (finish-output))))

(format t "context")
(dolist (k *stats*) (format t "~c~(~a~)" #\Tab k))
(terpri)
(mapc #'check-constructor *experiments*)

(defun require-step-fuel ()
  ;; No mismatch occurs before the fuel is spent. The subsequent
  ;; transcript must never be interpreted as evidence for a cut.
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*record* nil) (*use-scope-guards* nil)
         (bill (make-ledger)) (*search* (make-search-state :ledger bill))
         (*reserved-inputs* '(v0)) (x (var 'v0 '(:seq :int)))
         (tk (make-task :params (list x) :rows (list (cons (list #(1)) #(99999)))
                        :returns '(:seq :int)))
         (p (root-problem tk (task-rows tk))))
    (define-entry
     (make-entry :name 'expensive :params '((f (:fn (:int) :int)) (data (:seq :int)))
                 :origin :hof :returns '(:seq :int)
                 :program '(tabulate (length data) (lambda (i) (call f i)))))
    (ensure-bank p)
    (let ((plan (first (call-placements p bill))))
      (multiple-value-bind (pat specs) (call-pattern plan p bill)
        (let* ((slot (caar specs)) (ctx (pull-back p pat))
               (client (%make-problem :parent p :owner p :label :callback :type :int
                                      :hole slot :requirement ctx :rows (requirement-rows p)))
               (term (parse-term '(length (tabulate 99999 (lambda (i) i))) nil :int))
               (bindings (list (cons slot term))) (test (forced-steps plan pat ctx bill)))
          (assert (and test (eq t (run-term (substitute-term ctx bindings)
                                             (first (requirement-rows p))))))
          (dolist (*observe-steps* (if *extra-step-check* '(:predicate) '(nil :prefix :slice)))
            (let ((frame (make-demand-frame :ledger bill :problem client :columns specs
                                            :trial (make-demand-trial) :review t
                                            :step-test (and *observe-steps* test))))
              (assert (eq :fuel (catch 'forest-limit (demand-call ctx bindings frame)))))))))))

(require-step-fuel)

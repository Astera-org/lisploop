;;; Same hidden transition with and without intermediate outputs.
(load "gates/common.lisp")
(in-package #:lisploop2)
(defvar *only-service-tools* t)
(load (merge-pathnames "demand-service.lisp" *load-truename*))

(defun rec-task (f part)
  (when (getf f :params)
    (return-from rec-task
      (read-task 'from-examples (getf f :params) (getf f :returns) (getf f part))))
  ;; Only the single application needs the second input. The
  ;; transition, seed and operator context are never given to SOLVE.
  (let ((kind (getf f :kind)) (rows (getf f part)))
    (read-task 'from-examples (if (eq kind :call) '((xs (:seq :int)) (y :int)) '((xs (:seq :int))))
               (if (or (eq kind :each) (eq (getf f :case) :trace)) '(:seq :int) :int)
               (if (member kind '(:fold :each))
                   (loop for (args result) in rows collect (list (list (first args)) result))
                   rows))))

(defun rec-truth (f)
  (when (getf f :params)
    (let* ((task (rec-task f :rows))
           (env (loop for (name type) in (getf f :params) collect (cons name type)))
           (tm (parse-term (getf f :body) env (getf f :returns))))
      (assert (= (getf f :size) (term-size tm)))
      (loop for frame in '(:rows :test :wide) for expected in '(16 96 96)
            for rows = (task-rows (rec-task f frame)) do
        (assert (= expected (length rows)))
        (assert (fits-rows-p tm task rows))))
    (return-from rec-truth))
  (destructuring-bind (id kind start body)
      (mapcar (lambda (k) (getf f k)) '(:id :case :start :body))
    (let* ((task (rec-task f :rows))
           (tm (parse-term (list (if (eq kind :last) 'fold 'scan) start (list 'lambda '(s x) body) 'xs)
                           '((xs :seq :int)) (task-returns task))))
      (assert (= (getf f :size) (term-size (term-body (second (term-args tm))))))
      (loop for frame in '(:rows :test :wide) for expected in '(16 96 96)
            for rows = (task-rows (rec-task f frame)) do
        (assert (= expected (length rows)))
        (assert (fits-rows-p tm task rows) () "Different interpretation ~a ~a ~a" id kind frame)))))

(defun rec-run (f budget method)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*use-problem-memo* :task)
         (*work-by-reader* (make-array 9 :initial-element 0))
         (*refine-requirements* (unless (eq method :off) method)) (*demand-meter* (make-ledger))
         (account (make-ledger)) (task (rec-task f :rows))
         (out (solve-task task :budget budget :account account))
         (p (outcome-program out)) (ledger (kernel-last-ledger *kernel*))
         (review (make-ledger)))
    (flet ((check (frame)
             (if p
                 (loop for r in (task-rows (rec-task f frame))
                       count (multiple-value-bind (y work) (run-term p (row-environment task r))
                               (charge review :judge (max 1 work)) (cell= (cdr r) y)))
                 0)))
      (let ((near (check :test)) (far (check :wide)))
        (apply #'put-row (or (getf f :case) (getf f :kind)) 'cold (getf f :id) 'example
               (verdict out (+ near far) 192) (outcome-work out) (ledger-total account)
               (ledger-count ledger :check) (getf f :size) near far (ledger-total review)
               (if p (round (term-size p)) 0) (demand-outcome task out ledger))))))

(defun recurrence-study (file partition shards cells &rest arms)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (forms (read-forms file))
         (k (parse-integer partition)) (n (parse-integer shards)) (budget (parse-integer cells)))
    (if (zerop budget)
        (progn
          (mapc #'rec-truth forms)
          (format t "~d problems, 208 examples each. All checked.~%" (length forms)))
        (progn
          (apply #'put-row 'suite 'dictionary 'i 'name 'verdict 'work 'paid 'checks
                 'size 'near 'far 'judge 'length 'method 'winner 'enumeration 'counting
                 (append (mapcar (lambda (name) (format nil "d-~(~a~)" name)) *receipt-fields*) '(program)))
          (dolist (f forms)
            (when (= (mod (1- (getf f :id)) n) k)
              (dolist (name (or arms '("off" "feedback" "priority" "only" "skip" "shadow")))
                (rec-run f budget (intern (string-upcase name) :keyword)))
              (finish-output)))))))

(defvar *only-recurrence-tools* nil)
(unless *only-recurrence-tools*
  (apply #'recurrence-study (cdr sb-ext:*posix-argv*)))

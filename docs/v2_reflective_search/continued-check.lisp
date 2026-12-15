;;; Test a conditional question against actual completions, without
;;; abstract evaluation in the reference interpreter.
(defvar cl-user::*required-load-only* t)
(load (merge-pathnames "required-check.lisp" *load-truename*))
(in-package #:lisploop2)

(defun check-continued (pattern specs rows bodies)
  (let* ((ledger (make-ledger)) (frame (evidence-frame pattern specs rows ledger))
         (path nil))
    (multiple-value-bind (status facts request) (infer-answers pattern frame t)
      (assert (eq status :complete))
      (when request
        (assert (null facts))
        (let ((cursor request))
          (loop
            (multiple-value-bind (status query tail) (resolve-request cursor path specs ledger)
              (multiple-value-bind (start question)
                  (resolve-request request path specs (make-ledger))
                (assert (eq start status))
                (assert (eql (null query) (null question)))
                (when query
                  (assert (cell= (demand-query-values query) (demand-query-values question)))
                  (assert (cell= (demand-query-required query) (demand-query-required question)))))
              (assert (eql (eq status :split) (not (null tail))))
              (when tail (setf cursor tail))
              (case status
                (:satisfied (assert (null query)) (return))
                ((:required :split)
                 (let* ((key (demand-query-values query)) (index (car key))
                        (inputs (second (nth index specs)))
                        (env (loop for v in inputs for val across (cdr key)
                                   when (eq (term-kind v) :var) collect (cons (term-head v) val)))
                        (actual (run-term (nth index bodies) env)))
                   (assert (and (not (status-p actual)) (not (assoc key path :test #'cell=))))
                   (assert (equalp (demand-query-required query)
                                   (when (eq status :required) (list actual))))
                   (push (cons key actual) path)
                   (assert (<= (length path) (length (cdr request))))
                   (when (eq status :required)
                     (assert (eq :satisfied (resolve-request request path specs ledger)))
                     (return))))
                (otherwise (error "Spurious conclusion ~a, ~a" status path))))))))
    (values (length path) (ledger-total ledger))))

(let ((*answer-oracle* #'check-continued))
  (small-body-checks))



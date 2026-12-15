;;; Replay every saved separating input against both programs without
;;; reading the test sample or relying on the packed search.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-data.lisp")
(in-package #:lisploop2)

(defun check-alternative (task main fields ledger)
  (destructuring-bind (rival args expected other) fields
    (let* ((env (loop for v in (task-params task) collect (cons (term-head v) (term-type v))))
           (a (parse-term main env (task-returns task))) (b (parse-term rival env (task-returns task)))
           (objs (mapcar #'read-value args (mapcar #'cdr env)))
           (probe (pairlis (mapcar #'car env) objs))
           (x (run-term a probe)) (y (run-term b probe)))
      (assert (and (= (length env) (length args)) (<= (term-size b) (term-size a))
                   (not (check-sample a task (task-rows task) ledger :judge))
                   (not (check-sample b task (task-rows task) ledger :judge))
                   (not (status-p x)) (not (status-p y))
                   (cell= expected x) (cell= other y) (not (cell= x y)))))))

(defun check-decisions (path get-task cap)
  (with-open-file (s path)
    (read-line s)
    (let ((*read-eval* nil) (paid (make-ledger)) (n 0) (m 0))
      (loop for sample = (read s nil nil) while sample
            for tail = (loop repeat 11 collect (read s))
            do (destructuring-bind (id mode status search main result extra links splits calls evidence) tail
                 (declare (ignore mode status links splits calls))
                 (assert (and (<= 0 search (+ search extra) cap) (<= extra (floor cap 4))))
                 (incf n)
                 (if (eq result 'rival)
                     (progn (check-alternative (funcall get-task sample id) main evidence paid)
                            (incf m))
                     (assert (null evidence)))))
      (format t "~d decisions, ~d separating pairs replayed, ~d cells checking agreement.~%"
              n m (ledger-total paid)))))

(destructuring-bind (results a b) (rest sb-ext:*posix-argv*)
  (let ((*kernel* (fresh-kernel)) (*library* nil))
    (if (member b '("off" "both") :test #'equal)
        (let* ((*use-packed-witnesses* t) (*joint-dictionary* t) (*use-problem-memo* :task)
               (shop (x5-workshop (parse-integer a) "rivals" 24 24 5000000 1000000 nil))
               (state (workshop-state shop)))
          (let* ((*use-order-transport* (equal b "both")) (*use-degree-transport* *use-order-transport*))
            (loop until (agenda-campaign state) do (assert (discovery-step shop))))
          (let ((*library* (campaign-scope (agenda-campaign state))))
            (check-decisions
             results
             (lambda (group i)
               (ecase group
                 (validation (validation-task (aref (workshop-validation shop) i)))
                 (stream (learning-case-task (aref (workshop-cases shop) (+ i (agenda-catalog-size state)))))))
             5000000)))
        (progn
          (load-library b)
          (let ((tasks (mapcar #'examples-from (read-forms a))))
            (check-decisions results (lambda (group i) (declare (ignore group)) (nth i tasks)) 1000000))))))

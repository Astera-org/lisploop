;;; No search, chart construction or intermediate classes. Only the
;;; declarations, rows, printed program and independent evaluator.
(defvar cl-user::*panel-functions-only* t)
(load (merge-pathnames "tree-panel.lisp" *load-truename*))
(in-package #:lisploop2)

(defun recheck-tree (record)
  (destructuring-bind (depth seed coding count rows columns answer expected bill cost path) record
    (let* ((*kernel* (fresh-kernel)) (ledger (make-ledger))
           (generator (ecase coding
                        ((:given :comparison) #'tree-table)
                        ((:shared-pair :shared-flag :local-pair :local-flag :chain-pair :chain-flag) #'unseen-tree)
                        ((:echo-pair :echo-flag :length-pair :length-flag :uneven-pair :uneven-flag) #'panel-task)))
           (train (funcall generator seed depth coding nil)) (test (funcall generator seed depth coding t))
           (env (loop for v in (task-params train) collect (cons (term-head v) (term-type v))))
           (tm (parse-term answer env :int)))
      (assert (and (= (length (task-rows train)) rows) (= (length env) columns)
                   (= 257 (length (task-rows test))) (= cost (term-size tm)) (= path (conditional-depth tm))
                   (fits-rows-p tm train (task-rows train))
                   (eq expected (if (check-sample tm test (task-rows test) ledger) :wrong :checked))
                   (= bill (ledger-total ledger))))
      count)))

(let ((*read-eval* nil) (n 0) (calls 0))
  (loop for row = (read *standard-input* nil) while row do
    (incf calls (recheck-tree row)) (incf n))
  (format t "Reparsed ~d unique (table, program) pairs covering ~d accepted results.~%" n calls))

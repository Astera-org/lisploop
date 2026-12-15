;;; The reference is available for offline verification.
(load "package.lisp")
(in-package #:lisploop2)
(defvar *only-recurrence-tools* t)
(load (merge-pathnames "recurrences.lisp" *load-truename*))

(load (merge-pathnames "teacher-code.lisp" *load-truename*))

(let* ((*kernel* (fresh-kernel)) (*library* nil)
       (data (read-forms (second sb-ext:*posix-argv*)))
       (clean (read-forms (third sb-ext:*posix-argv*)))
       (bill (make-ledger)) (n 0))
  (assert (= (length data) (length clean)))
  (loop for f in data for g in clean
        for task = (rec-task g :rows)
        for types = (loop for p in (task-params task) collect (cons (term-head p) (term-type p)))
        for program = (parse-term (teacher-code f) types (task-returns task)) do
    (loop for (k) on g by #'cddr do
      (assert (or (eq k :oracle)
                  (and (member k '(:id :kind :case :rows :test :wide))
                       (cell= (getf g k) (getf f k))))))
    (let ((inputs (make-hash-table :test 'equalp)))
      (loop for key in '(:rows :test :wide :oracle) for count in '(16 96 96 32)
            for rows = (task-rows (rec-task g key)) do
        (assert (= count (length rows)))
        (dolist (row rows)
          (assert (not (gethash (car row) inputs)))
          (setf (gethash (car row) inputs) t))
        (assert (null (check-sample program task rows bill)))
        (incf n count))))
  (format t "checked ~d rows with ~d verification cells~%" n (ledger-total bill)))

;;; Split the original generators offline. Only references are needed
;;; to serve a question. Test and wide observations go to neither party.
(load "package.lisp")
(in-package #:lisploop2)
(defvar *only-recurrence-tools* t)
(load (merge-pathnames "recurrences.lisp" *load-truename*))
(setf *print-length* nil *print-level* nil *print-pretty* nil)

(load (merge-pathnames "teacher-code.lisp" *load-truename*))

(defun member-key (f) (list (or (getf f :kind) (getf f :case)) (getf f :id)))

(defun member-forms (path)
  (let ((tally (make-hash-table :test 'equal)))
    (dolist (f (read-forms path) tally)
      (assert (not (gethash (member-key f) tally)))
      (setf (gethash (member-key f) tally) f))))

(defun write-record (f out) (write f :stream out) (terpri out))

(defun split-inputs (raw finite target reference &optional extra)
  (with-open-file (train target :direction :output :if-exists :error)
    (with-open-file (teacher reference :direction :output :if-exists :error)
      (let ((truth (member-forms raw)) (seen 0))
        (dolist (f (read-forms finite))
          (let* ((r (gethash (member-key f) truth))
                 (id (if (getf f :kind) :kind :case))
                 (key (list id (getf f id) :id (getf f :id))))
            (assert (and r (cell= (getf r :rows) (getf f :rows))))
            (flet ((sample (given oracle)
                     (append key (list :rows (subseq (getf f :rows) 0 given)
                                       :oracle (subseq (getf f :oracle) 0 oracle)))))
              (write-record (if extra (sample 4 4) (sample 16 32)) train)
              (when extra
                (with-open-file (file extra :direction :output :if-exists :append
                                            :if-does-not-exist :create)
                  (write-record (sample 4 11) file))))
            (write-record (append key (list :answer (teacher-code r))) teacher)
            (incf seen)))
        (assert (= seen (hash-table-count truth)))))))

(defun member-parse (code task)
  (parse-term code (loop for x in (task-params task) collect (cons (term-head x) (term-type x)))
              (task-returns task)))

(defun teacher-answer (reference inputs cap)
  (assert (and (integerp cap) (plusp cap)))
  (let* ((task (rec-task reference :rows))
         (program (member-parse (getf reference :answer) task))
         (env (row-environment task (list inputs))))
    (assert (and (= (length (task-params task)) (length inputs))
                 (every #'value-of-type-p inputs (mapcar #'term-type (task-params task)))))
    (when (= cap 1) (return-from teacher-answer '(nil 1 nil)))
    (multiple-value-bind (v work) (run-term program env :fuel (min 200000 (- cap 2)))
      (let ((defined (not (status-p v))))
        (assert (and (<= (1+ work) cap)
                     (or (not defined) (value-of-type-p v (task-returns task)))))
        (list (when defined v) (1+ work) defined)))))

(defun serve (path)
  (let ((*read-eval* nil) (*kernel* (fresh-kernel)) (*library* nil)
        (data (member-forms path)))
    (loop for record = (read *standard-input* nil nil) while record do
      (destructuring-bind (op key inputs cap) record
        (assert (eq op :ask))
        (write-record (teacher-answer (gethash key data) inputs cap) *standard-output*)
        (finish-output)))))

(unless (boundp '*only-membership-tools*)
  (destructuring-bind (mode &rest args) (rest sb-ext:*posix-argv*)
    (ecase (intern (string-upcase mode) :keyword)
      (:split (apply #'split-inputs args))
      (:serve (apply #'serve args)))))

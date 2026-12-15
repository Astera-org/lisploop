;;; Read-only analysis of frozen training artifacts. No task rows, score
;;; outcomes, worker state or model changes are required.
(load "gates/common.lisp")
(in-package #:lisploop2)
(setf *read-eval* nil)

(defun argument-inventory (path stream)
  (let* ((a (first (read-forms path))) (factors (agenda-factors a)))
    (dolist (e (agenda-entries a))
      (let* ((name (getf e :name))
             (fn (remove-if-not #'fn-type-p (mapcar #'second (getf e :params))))
             (site (cdr (assoc name factors)))
             (note (getf e :note))
             (origin (getf e :origin))
             (support (when (eq note :lifted) (getf e :work))))
        (when (eq note :lifted)
          (assert (and (eq origin :hof) fn (consp support) (every #'integerp support))))
        (format stream "~a~c~a~c~a~c~a~c~d~c~{~d~^,~}~c~d~c~d~c~d~c~{~a~^,~}~%"
                (pathname-name path) #\tab name #\tab origin #\tab
                (if (consp note) (first note) note) #\tab (length fn) #\tab
                (mapcar (lambda (type) (length (second type))) fn) #\tab
                (length site) #\tab (length (remove-duplicates (mapcar #'car site))) #\tab
                (length (remove-duplicates support)) #\tab support)))))

(destructuring-bind (out &rest checkpoints) (rest sb-ext:*posix-argv*)
  (with-open-file (s out :direction :output :if-exists :error)
    (write-line "hour	name	origin	note	functions	arities	sites	sources	support	ids" s)
    (dolist (path checkpoints) (argument-inventory path s))))

;;; Shared loader and helpers for docs/reflection/ reproduction scripts.
;;; Loads v2/ in memory via *load-truename* without modifying any file in v2/.

(setf *compile-verbose* nil *load-verbose* nil)

(defparameter cl-user::*reflection-dir*
  (make-pathname :name nil :type nil :defaults *load-truename*))

(defparameter cl-user::*v2-dir*
  (merge-pathnames "../../v2/" cl-user::*reflection-dir*))

(handler-bind ((warning #'muffle-warning))
  (load (merge-pathnames "load.lisp" cl-user::*v2-dir*))
  (load (merge-pathnames "gates/ladder.lisp" cl-user::*v2-dir*)))

(in-package #:lisploop2)
(setf *print-pretty* nil *print-case* :downcase)

(defun v2-file (relpath)
  (merge-pathnames relpath cl-user::*v2-dir*))

(defun reflection-file (relpath)
  (merge-pathnames relpath cl-user::*reflection-dir*))

(defun read-forms-at (path)
  (with-open-file (s path)
    (let ((*package* (find-package '#:lisploop2)) (*read-eval* nil))
      (loop for form = (read s nil :eof) until (eq form :eof) collect form))))

(defun base-integer-solvers (&key (reach 6) (pad 6))
  "Standard integer arithmetic solvers from forward tables (matching gates/common.lisp)."
  (let ((*library* '())
        (inner (loop for v from (- reach) to reach collect v))
        (wide (loop for v from (- (+ reach pad)) to (+ reach pad) collect v)))
    (loop for name in '(+ - * /)
          append (loop for pos below 2
                       for s = (reorient name '(:int :int) pos
                                         :ranges (if (= pos 0) (list wide inner) (list inner wide))
                                         :inner inner :op-names '(+ - * / mod < = if)
                                         :constants '((:int 0 1)) :max-size 7 :budget 10000000)
                       when (solver-answer s) collect s))))

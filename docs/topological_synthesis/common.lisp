;;; Shared repo-relative loader for docs/topological_synthesis/ reproduction scripts.
;;; Loads committed v2/ in memory via *load-truename* without modifying any file in v2/.

(setf *compile-verbose* nil *load-verbose* nil)

(defparameter cl-user::*topo-dir*
  (make-pathname :name nil :type nil :defaults *load-truename*))

(defparameter cl-user::*v2-gates-dir*
  (merge-pathnames "../../v2/gates/" cl-user::*topo-dir*))

(load (merge-pathnames "common.lisp" cl-user::*v2-gates-dir*))
(load (merge-pathnames "ladder.lisp" cl-user::*v2-gates-dir*))

(in-package #:lisploop2)

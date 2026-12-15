;;; Run HEAD's test files against the working-tree kernel; print failures.
;;; usage: sbcl --noinform --script showfail.lisp <kernel-root/> <tests-root/>
(setf *compile-verbose* nil *load-verbose* nil)
(defvar cl-user::*root* (pathname (second sb-ext:*posix-argv*)))
(defvar cl-user::*troot* (pathname (third sb-ext:*posix-argv*)))
(handler-bind ((warning (lambda (w) (muffle-warning w))))
  (load (merge-pathnames "load.lisp" cl-user::*root*))
  (with-compilation-unit ()
    (dolist (name '("support" "core" "codec" "algebra" "synth" "law" "audit" "record" "kernel" "phase1" "phase2" "phase3" "phase4" "x7"))
      (load (merge-pathnames (format nil "tests/~a.lisp" name) cl-user::*troot*)))))
(sb-ext:exit :code (if (funcall (intern "RUN-TESTS" "LISPLOOP2")) 0 1))

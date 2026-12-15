;;; Set the bound before loading the kernel, including worker threads.
(load "package.lisp")
(defvar lisploop2::*guarded-projections* (ecase (parse-integer (second sb-ext:*posix-argv*))
                                          (1 t) (3 3)))
(let ((sb-ext:*posix-argv* (cons (first sb-ext:*posix-argv*) (cddr sb-ext:*posix-argv*))))
  (load (merge-pathnames "allocation.lisp" *load-truename*)))

;;; Load the kernel, relative to this file.
(let ((root (make-pathname :name nil :type nil :defaults *load-truename*)))
  (with-compilation-unit ()
    (dolist (name '("package" "ledger" "values" "kernel" "ops" "terms" "eval" "store" "codec" "laws" "reorient" "evidence" "synth" "wake" "law" "record" "task" "library" "reflect"))
      (load (merge-pathnames (make-pathname :name name :type "lisp") root))))
  (let ((prelude (merge-pathnames "prelude.sexp" root)))
    (if (probe-file prelude)
        (funcall (find-symbol "LOAD-STAGE0-PRELUDE" "LISPLOOP2") prelude))))

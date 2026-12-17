;;; Load the kernel, relative to this file.
(let ((root (make-pathname :name nil :type nil :defaults *load-truename*)))
  (with-compilation-unit ()
    (dolist (name '("package" "ledger" "values" "kernel" "ops" "terms" "eval" "store" "codec" "laws" "reorient" "evidence" "probe" "vocab" "synth" "wake" "law" "record" "reflect" "task" "library"))
      (load (merge-pathnames (make-pathname :name name :type "lisp") root)))))

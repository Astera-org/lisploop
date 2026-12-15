;;; Load the kernel, relative to this file.
(let ((root (make-pathname :name nil :type nil :defaults *load-truename*)))
  (with-compilation-unit ()
    (dolist (name '("package" "ledger" "values" "kernel" "ops" "terms" "eval" "store" "codec" "laws" "reorient" "evidence" "probe" "vocab" "synth" "separators" "transport" "positions" "coordinates" "wake" "law" "record" "context" "task" "witness" "forest" "library" "uniform" "validation" "reflect" "abstraction" "schemes" "function-space" "retries" "agenda" "sections" "transfer" "observations" "obligations" "demand" "required" "bindings" "productions"))
      (load (merge-pathnames (make-pathname :name name :type "lisp") root)))))

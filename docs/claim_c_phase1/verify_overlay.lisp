;;; Verify loading docs/claim_c_phase1/overlay.lisp directly on UNMODIFIED v2/load.lisp
;;; and running all 97 base tests + 3 Phase 1 contract tests (100 tests total).
(setf *compile-verbose* nil *load-verbose* nil)
(let ((v2 "/home/tlh24/lisploop/v2/")
      (out "/home/tlh24/lisploop/docs/claim_c_phase1/"))
  (handler-bind ((warning #'muffle-warning))
    (load (merge-pathnames "load.lisp" v2))
    (load (merge-pathnames "overlay.lisp" out))
    (with-compilation-unit ()
      (dolist (name '("support" "core" "codec" "algebra" "synth" "law" "audit" "record" "kernel"))
        (load (merge-pathnames (format nil "tests/~a.lisp" name) v2)))
      (load (merge-pathnames "test-phase1.lisp" out)))))
(sb-ext:exit :code (if (lisploop2::run-tests) 0 1))

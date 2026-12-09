;;; Verify loading Phase 2 overlay.lisp directly over an unmodified v2/ image
;;; and running all 103 tests (97 base + 3 Phase 1 + 3 Phase 2).

(let* ((here (make-pathname :name nil :type nil :defaults *load-truename*))
       (v2-root (merge-pathnames "../../v2/" here))
       (v2-tests (merge-pathnames "tests/" v2-root))
       (p1-dir (merge-pathnames "../claim_c_phase1/" here)))
  (handler-bind ((warning (lambda (w) (format t "WARNING: ~a~%" w) (muffle-warning w))))
    (load (merge-pathnames "load.lisp" v2-root))
    (load (merge-pathnames "overlay.lisp" here))
    (with-compilation-unit ()
      (dolist (name '("support" "core" "codec" "algebra" "synth" "law" "audit" "record" "kernel"))
        (load (merge-pathnames (make-pathname :name name :type "lisp") v2-tests)))
      (load (merge-pathnames "test-phase1.lisp" p1-dir))
      (load (merge-pathnames "test-phase2.lisp" here)))))

(sb-ext:exit :code (if (lisploop2::run-tests) 0 1))

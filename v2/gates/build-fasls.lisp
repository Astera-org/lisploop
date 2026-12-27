;;; Precompile the 19 v2 kernel source files and 3 shared gate helpers into
;;; gates/results/.fasl/<sbcl-version>/ so parallel gate workers start in ~0.02 s
;;; instead of recompiling all 22 Lisp files (~2.0 s) on every SBCL process spawn.
;;;
;;; Invoked automatically by `make -C v2` via the `$(FASL_STAMP)` prerequisite whenever
;;; any kernel or gate-helper source changes. Safe to run standalone:
;;;   sbcl --noinform --script gates/build-fasls.lisp

(setf *compile-verbose* nil *load-verbose* nil *compile-print* nil)
(require :sb-posix)

(let* ((gates-dir (make-pathname :name nil :type nil :defaults *load-truename*))
       (root (truename (merge-pathnames (make-pathname :directory '(:relative :up)) gates-dir)))
       (ver (lisp-implementation-version))
       (fasl-dir (merge-pathnames
                  (make-pathname :directory `(:relative "gates" "results" ".fasl" ,ver))
                  root))
       (stamp (merge-pathnames "stamp" fasl-dir))
       (kernel-files '("package" "ledger" "values" "kernel" "ops" "terms" "eval" "store" "codec"
                       "laws" "reorient" "evidence" "propagator" "synth" "lenses" "wake" "law" "record" "task" "library" "reflect"))
       (gate-files '("stage0-laws" "prelude" "ladder"))
       (t0 (get-internal-real-time)))
  (defparameter cl-user::*v2-root* root)
  (defparameter cl-user::*gates-directory* gates-dir)
  (defvar cl-user::*prelude-loading-p* t)
  (ensure-directories-exist stamp)
  (flet ((compile-and-load (src fasl)
           (let ((tmp (merge-pathnames
                       (make-pathname :name (format nil "~a-~d" (pathname-name fasl) (sb-unix:unix-getpid))
                                      :type "tmp")
                       fasl-dir)))
             (multiple-value-bind (out warnings-p failure-p)
                 (compile-file src :output-file tmp :verbose nil :print nil)
               (declare (ignore warnings-p))
               (when (or (null out) failure-p)
                 (ignore-errors (delete-file tmp))
                 (format *error-output* "~&ERROR: failed to compile ~a~%" src)
                 (sb-ext:exit :code 1))
               (rename-file out fasl)
               (load fasl)))))
    (handler-bind ((warning #'muffle-warning))
      (with-compilation-unit ()
        (dolist (name kernel-files)
          (compile-and-load (merge-pathnames (make-pathname :name name :type "lisp") root)
                            (merge-pathnames (make-pathname :name name :type "fasl") fasl-dir)))
        (let ((prelude (merge-pathnames "prelude.sexp" root)))
          (when (probe-file prelude)
            (funcall (find-symbol "LOAD-STAGE0-PRELUDE" "LISPLOOP2") prelude)))
        (let ((cl-user::*prelude-loading-p* t))
          (dolist (name gate-files)
            (compile-and-load (merge-pathnames (make-pathname :name name :type "lisp") gates-dir)
                              (merge-pathnames (make-pathname :name (concatenate 'string "gate-" name)
                                                              :type "fasl")
                                               fasl-dir)))))))
  (with-open-file (out stamp :direction :output :if-exists :supersede)
    (format out "~a~%" ver))
  (format t "Compiled ~d v2 kernel + gate FASLs into ~a (~,2f s)~%"
          (+ (length kernel-files) (length gate-files))
          (namestring fasl-dir)
          (/ (- (get-internal-real-time) t0) (float internal-time-units-per-second))))

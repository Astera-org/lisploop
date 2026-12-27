;;; Load the kernel, relative to this file.
;;; Uses precompiled FASLs under gates/results/.fasl/<sbcl-version>/ when present and at least as
;;; new as every kernel source file (built once by `make -C v2 fasls`), falling back seamlessly to
;;; loading .lisp source files otherwise.
(defparameter cl-user::*v2-root*
  (make-pathname :name nil :type nil :defaults *load-truename*))
(defparameter cl-user::*v2-kernel-files*
  '("package" "ledger" "values" "kernel" "ops" "terms" "eval" "store" "codec"
    "laws" "reorient" "evidence" "propagator" "synth" "lenses" "wake" "law" "record" "task" "library" "reflect"))
(defparameter cl-user::*v2-fasl-dir*
  (merge-pathnames
   (make-pathname :directory `(:relative "gates" "results" ".fasl" ,(lisp-implementation-version)))
   cl-user::*v2-root*))
(defvar cl-user::*v2-kernel-max-mtime* 0)

(defun cl-user::v2-fasls-fresh-p (srcs fasls)
  "True when every FASL exists and is at least as new as every source file in SRCS."
  (and (every #'probe-file fasls)
       (>= (reduce #'min fasls :key #'file-write-date)
           (reduce #'max srcs :key #'file-write-date))))

(defun cl-user::v2-load-gate-file (dir name &optional deps)
  "Load gate helper NAME from its precompiled FASL when newer than the kernel, NAME, and DEPS."
  (let* ((src (merge-pathnames (make-pathname :name name :type "lisp") dir))
         (fasl (merge-pathnames (make-pathname :name (concatenate 'string "gate-" name) :type "fasl")
                                cl-user::*v2-fasl-dir*))
         (srcs (cons src (mapcar (lambda (d) (merge-pathnames (make-pathname :name d :type "lisp") dir)) deps))))
    (load (if (and (probe-file fasl)
                   (>= (file-write-date fasl)
                       (max cl-user::*v2-kernel-max-mtime* (reduce #'max srcs :key #'file-write-date))))
              fasl src))))

(let* ((srcs (mapcar (lambda (n) (merge-pathnames (make-pathname :name n :type "lisp") cl-user::*v2-root*))
                     cl-user::*v2-kernel-files*))
       (fasls (mapcar (lambda (n) (merge-pathnames (make-pathname :name n :type "fasl") cl-user::*v2-fasl-dir*))
                      cl-user::*v2-kernel-files*))
       (use-fasl (cl-user::v2-fasls-fresh-p srcs fasls)))
  (defparameter cl-user::*v2-kernel-max-mtime* (reduce #'max srcs :key #'file-write-date))
  (with-compilation-unit ()
    (dolist (f (if use-fasl fasls srcs)) (load f)))
  (let ((prelude (merge-pathnames "prelude.sexp" cl-user::*v2-root*)))
    (if (probe-file prelude)
        (funcall (find-symbol "LOAD-STAGE0-PRELUDE" "LISPLOOP2") prelude))))

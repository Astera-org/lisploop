;;; Run the unmodified driver under the same settings as PUBLIC.
(load "package.lisp")
(let ((*read-eval* nil))
  (progv '(lisploop2::*guarded-projections* lisploop2::*separator-budget*)
         (mapcar #'read-from-string (subseq sb-ext:*posix-argv* 1 3))
    (let ((sb-ext:*posix-argv* (cons (car sb-ext:*posix-argv*) (nthcdr 3 sb-ext:*posix-argv*))))
      (load "gates/x4.lisp"))))

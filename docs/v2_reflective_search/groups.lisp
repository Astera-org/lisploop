;;; Keep the randomization and singleton controls out of the kernel.
(defvar cl-user::*load-nomination-only* t)
(load (merge-pathnames "nomination.lisp" *load-truename*))
(in-package #:lisploop2)

(defun call-control (sets kind seed)
  (let ((flat (loop for names in sets append names)))
    (ecase kind
      (:same sets)
      (:one (mapcar #'list flat))
      (:shuffle
       (let* ((a (make-agenda :seed seed)) (order (agenda-permutation (length flat) (agenda-prng a 91080))))
         (loop for group in sets collect (loop repeat (length group) collect (nth (pop order) flat))))))))

(destructuring-bind (n method bank) (rest sb-ext:*posix-argv*)
  (let* ((seed (parse-integer n))
         (kind (intern (string-upcase method) :keyword))
         (*nominate-solutions* (lambda (groups) (call-control groups kind seed)))
         (*use-packed-witnesses* t) (*joint-dictionary* (equal bank "joint"))
         (*composition-only* (equal bank "bank")))
    (assert (or *joint-dictionary* *composition-only*))
    (nomination-experiment seed nil)))

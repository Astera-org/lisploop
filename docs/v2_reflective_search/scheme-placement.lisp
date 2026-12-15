;;; The projected space has an independent finite target. Its supplied
;;; arguments are exactly the quotient classes used as lambda parameters.
(in-package #:lisploop2)

(defun scheme-placement (site size)
  (let ((sites (intern (string-upcase site) :keyword))
        (cap (unless (string= size "full") (parse-integer size))))
    (assert (member sites '(:root :projected :both)))
    (lambda (lower higher measure)
      (let ((*use-packed-witnesses* t)
            (*witness-sites* sites) (*local-witness-size* cap)
            (*scope-policy* (apply #'make-scope-policy :general higher :witnesses lower
                                   (when (equal (sb-ext:posix-getenv "SUPPLY") "live")
                                     '(:compose-inputs t))))) ;; The prototype reads its own configuration.
        (funcall measure)))))

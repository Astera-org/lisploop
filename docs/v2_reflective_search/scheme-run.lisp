;;; Each run receives a fixed grammar arm and no task labels. Type
;;; specialization happens once per input and output type signature.
(load (merge-pathnames "scheme-check.lisp" *load-truename*))
(load "gates/x5-account.lisp")
(in-package #:lisploop2)

(defun higher-copies (families mode sig ledger)
  (let ((seen nil) (offset -1))
    (loop for (a . class) in families
          for support = (scheme-support a)
          append (loop for tp in (grounded-signatures class (second sig) (third sig) ledger)
                       for label = (intern (format nil "~a-~d" (entry-name (abstraction-entry a)) (incf offset)))
                       unless (and (not (eq mode :all)) (member support seen :test #'equal))
                         append (let ((e (scheme-entry class tp label ledger)))
                                  (when e
                                    (charge ledger :install (tree-size-of-code (entry-program e)))
                                    (list (define-entry e)))) into copies
                       finally (when copies (push support seen))
                               (return copies)))))

(defun learn-options (mode learn infer)
  (let ((*kernel* (fresh-kernel)) (*use-problem-memo* nil))
    (getf (choose-schemes (training-proposals learn) infer) mode)))

(defun trial-library () (x5-names *library*))

(load (merge-pathnames "scheme-score.lisp" *load-truename*))

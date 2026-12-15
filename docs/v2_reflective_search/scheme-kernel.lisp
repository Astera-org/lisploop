;;; Identical examples and scoring with the kernel implementation.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)

(defun learn-options (mode learn infer)
  (learn-supply-options learn :mode mode :typing infer))

(defun higher-copies (options mode sig ledger)
  (declare (ignore mode))
  (install-specializations options (second sig) (third sig) ledger))

(defun trial-library ()
  ;; Keep the discovered source ID beside a newly allocated name.
  (x5-names (loop for n in *library* for e = (archive-entry n) for note = (entry-note e)
                  collect (if (and (consp note) (eq :specialized (car note)))
                              (format nil "~a=~a" n (second note)) n))))

(load (merge-pathnames "scheme-score.lisp" *load-truename*))

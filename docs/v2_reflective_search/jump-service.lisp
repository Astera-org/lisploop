;;; Run one observation policy and keep the release's per-task schema.
(load "gates/common.lisp")
(in-package #:lisploop2)
(defvar *only-recurrence-tools* t)
(load (merge-pathnames "recurrences.lisp" *load-truename*))

(destructuring-bind (study mode &rest args) (cdr sb-ext:*posix-argv*)
  (let* ((method (intern (string-upcase mode) :keyword))
         (*share-questions* (ecase method
                              ((:tree :jump) nil)
                              ((:memo :memo-jump) t)
                              ((:root :root-jump) :root)))
         (*jump-demands* (member method '(:jump :memo-jump :root-jump))))
    (apply (ecase (intern (string-upcase study) :keyword)
             (:public #'compare-demands)
             (:examples #'recurrence-study))
           args)))

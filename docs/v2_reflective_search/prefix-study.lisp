;;; Interventions on the order in which a partially observed fold searches.
(load "gates/common.lisp")
(in-package #:lisploop2)
(defvar *only-recurrence-tools* t)
(load (merge-pathnames "recurrences.lisp" *load-truename*))

;; The same driver also works on the original kernel. GRID needs
;; only the old public switch. No change to the original code.
(defvar *joint-fold-price* nil)
(defvar *race-prefix-fold* nil)
(let* ((options (cdr sb-ext:*posix-argv*))
       (mode (intern (string-upcase (first options)) :keyword))
       (*use-prefix-fold* (not (eq :grid mode)))
       (*joint-fold-price* (member mode '(:price :race)))
       (*race-prefix-fold* (member mode '(:parallel :race))))
  (assert (member mode '(:series :grid :price :parallel :race)))
  (ecase (intern (string-upcase (second options)) :keyword)
    (:generated (apply #'recurrence-study (cddr options)))
    (:public (apply #'compare-demands (cddr options)))))

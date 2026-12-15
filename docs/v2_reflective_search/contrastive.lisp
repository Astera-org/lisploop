;;; Run on the same frozen X7 support kernel as the other paired
;;; interventions. Load the word fitter from this checkout.
(load (merge-pathnames "input-support.lisp" *load-truename*))
(in-package #:lisploop2)
(unless (fboundp 'learn-input-language)
  (load (merge-pathnames "../../v2/context.lisp" *load-truename*)))

(defun fit-language (rec entries ledger)
  (let* ((ids (remove-duplicates
               (loop for e in entries when (and (not (eq :replay (entry-origin e))) (listp (entry-work e)))
                       append (copy-list (entry-work e)))))
         (roots (loop for i in ids collect (gethash i (record-roots rec)))))
    (multiple-value-list (learn-input-language roots ledger))))

(defun score-language (root model ledger)
  (values (input-language-score root (first model) ledger)
          (input-language-score root (second model) ledger t)))

(cond ((x7-flag-p "learn") (support-fit #'fit-language))
      ((or (x7-flag-p "diagnose") (x7-flag-p "predict"))
       (predictive-worker #'identity #'score-language)))

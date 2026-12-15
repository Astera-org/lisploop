;;; Make one opening bid. The regular validation procedure prices
;;; and may discard every such proposal regardless of provenance.
(defvar cl-user::*load-conflict-only* t)
(load (merge-pathnames "conflicts.lisp" *load-truename*))
(in-package #:lisploop2)

(defun new-opening (shop panel ledger groups trim)
  (let* ((a (workshop-state shop)) (batch (agenda-campaign a)) (names (campaign-cohort batch))
         (plain (campaign-baseline batch)) (wide (cdr (assoc names (campaign-prices batch) :test #'equal)))
         (bank (dictionary-scope a (apply #'append groups))) (records nil)
         (before (ledger-total ledger)))
    (assert (and (null (campaign-base batch)) (= (length wide) (length plain) (length panel))))
    (charge ledger :nominate (+ (length names) (length plain) (loop for g in groups sum (length g))))
    (when trim
      (loop for trial in wide for prior in plain for case in panel for index from 0
            when (and (eq (car trial) :wrong) (< (trial-rank trial) (trial-rank prior))) do
        (let* ((replay (read-offer case index 1000000 names ledger))
               (calls (getf replay :calls)) (best nil) (scores nil))
          (assert (and (eq :wrong (getf replay :verdict)) (= (cdr trial) (getf replay :search))))
          (when (and calls (subsetp calls bank))
            (let ((value -1))
              (dolist (nm calls)
                (let* ((alt (dictionary-minus bank nm))
                       (weight (count-if (lambda (g) (subsetp g alt)) groups)))
                  (charge ledger :nominate (+ (length bank) (loop for g in groups sum (length g))))
                  (push (cons nm weight) scores)
                  (when (> weight value) (setf best nm value weight))))))
          (when best (setf bank (dictionary-minus bank best)))
          (push (list :calls calls :at index :work (getf replay :paid) :omit best :scores (nreverse scores)) records))))
    (let ((first (remove-if-not (lambda (nm) (some (lambda (g) (member nm g)) groups)) bank)))
      (format *error-output* "~s~%" (list :bid first :trace (nreverse records) :cost (- (ledger-total ledger) before)))
      (if first (cons first groups) groups))))

(defun opening-trial (shop output arm)
  (let* ((trim (eq arm :trim))
         (*panel-bid* (lambda (s p l g) (new-opening s p l g trim))))
    (assert (member arm '(:trim :all)))
    (run-panel shop nil (intern (string-upcase output) :keyword))))

(defvar cl-user::*load-opening-only* nil)
(unless cl-user::*load-opening-only* (credit-main #'opening-trial))

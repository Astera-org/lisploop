;;; A policy on an entire grammar. Ex ante panel and controls in protocol.md.
(defvar cl-user::*load-panel-only* t)
(load (merge-pathnames "panels.lisp" *load-truename*))
(in-package #:lisploop2)

(defun state-bits (case book ledger)
  (let* ((tk (sample-task case)) (*vocabulary* book)
         (*search* (make-search-state :ledger ledger :alternates (make-hash-table :test 'eq)))
         (p (root-problem tk (task-rows tk)))
         (bits (problem-signature p ledger)))
    ;; Remap flags 1..6 onto guard arguments. 6..11 of the arguments
    ;; require an individual entry and are kept false here.
    (charge ledger :profile (+ (problem-n p) 30 16))
    (logior (ldb (byte 6 1) bits) (logandc2 bits #xfff))))

(defun price-scope (case names cap fee ledger)
  (let* ((*library* names) (*scope-policy* (make-scope-policy :witnesses names))
         (result (validation-trial case (- cap fee) ledger)))
    (assert (and (<= (cdr result) (- cap fee)) (not (eq :fit (car result)))))
    (cons (car result) (+ fee (cdr result)))))

(defun alternative-keys (kind a rows salt)
  (let ((bits (map 'vector (lambda (c) (getf c :bits)) rows)))
    (ecase kind
      (:words (coerce bits 'list))
      (:types (loop for b across bits collect (logand b 63)))
      (:shuffle (loop for j in (agenda-permutation (length rows) (agenda-prng a salt))
                      collect (svref bits j))))))

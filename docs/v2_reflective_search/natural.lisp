;;; Re-instantiate a discovered expression over a different element type.
;;; The source is an ordinary library entry and the result has the same VM
;;; syntax and operator definitions as its source. No closure is imported.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-data.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)
(load (merge-pathnames "positions.lisp" *load-truename*))

(defun position-instance-p (proof tm element)
  (and (eq (term-kind proof) (term-kind tm))
       (equal (subst element :opaque (term-type proof)) (term-type tm))
       (case (term-kind tm)
         (:app (and (eq (op-def (term-head tm)) (op-def (term-head proof)))
                    (= (length (term-args tm)) (length (term-args proof)))
                    (every (lambda (p v) (position-instance-p p v element))
                           (term-args proof) (term-args tm))))
         (:const (cell= (term-head proof) (term-head tm)))
         (:var (eq (term-head tm) (term-head proof)))
         (:lam (and (equal (mapcar #'term-head (term-head proof)) (mapcar #'term-head (term-head tm)))
                    (position-instance-p (term-body proof) (term-body tm) element))))))

(defun specialize-element (e element label ledger)
  (let ((kind (position-result e ledger)))
    (when kind
      (let* ((program (entry-program e)) (arg (caar (entry-params e)))
             (type (seq-of element)) (proof (parse-term program (list (cons arg '(:seq :opaque)))))
             (tm (ignore-errors (parse-term program (list (cons arg type))))))
        (charge ledger :specialize (ceiling (* 4 (term-size proof))))
        (when (and tm (position-instance-p proof tm element))
          (values (make-entry :name label :params (list (list arg type))
                              :returns (term-type tm) :program program :origin :abstract)
                  kind))))))

(defun archive-scope (a scope)
  (remove-if-not (lambda (n) (ground-entry-p (archive-entry n)))
                 (ecase scope
                   (:active (deployed-names a))
                   (:roots (remove-if (lambda (n) (entry-deps (archive-entry n))) (archive-names a))))))

(defun install-carrier (scope element ledger)
  (loop for name in scope for i from 0
        for label = (intern (format nil "TRANSFER~d" i) '#:lisploop2)
        for instance = (specialize-element (archive-entry name) element label ledger)
        when instance collect (define-entry instance)))

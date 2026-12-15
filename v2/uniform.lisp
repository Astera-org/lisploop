(in-package #:lisploop2)

;;; A learned function of [A] may work without observing A. Check a
;;; second typing derivation with a rigid, unknown type in place of A.
;;; If it returns [A], every successful result is a selection from the
;;; input. Running it on the distinct positions gives the selection for
;;; *all* sequences of this length. The same proof can type a copy at B.
;;;
;;; On well-typed data each primitive below commutes with a relabelling
;;; of the elements. Equality needs an extra restriction, including on
;;; functions whose names contain captured elements. Status, control
;;; flow and VM fuel are preserved. Trust only these original overloads.
(defparameter *uniform-primitives*
  (loop for name in '(+ - * / mod < = if try length at tabulate where fold scan
                       gather tuple left right both either not_b)
        append (copy-list (gethash name (kernel-opdefs *kernel*)))))

(defun uniform-instance-p (proof term element)
  "Substitution must yield the same typing, variable bindings and overloads."
  (and (eq (term-kind proof) (term-kind term))
       (equal (subst element :opaque (term-type proof)) (term-type term))
       (case (term-kind term)
         (:app (let ((op (term-head proof)))
                 (and (eq (op-def op) (op-def (term-head term)))
                      (member (op-def op) *uniform-primitives*)
                      (or (not (eq '= (op-name op))) (forest-data-p (first (op-args op))))
                      (= (length (term-args proof)) (length (term-args term)))
                      (every (lambda (p tm) (uniform-instance-p p tm element))
                             (term-args proof) (term-args term)))))
         (:var (eq (term-head proof) (term-head term)))
         (:const (and (equal (term-type proof) (term-type term))
                      (cell= (term-head proof) (term-head term))))
         (:lam (and (equal (mapcar #'term-head (term-head proof)) (mapcar #'term-head (term-head term)))
                    (uniform-instance-p (term-body proof) (term-body term) element))))))

(defun uniform-parse (entry element expected ledger)
  (charge ledger :retype (tree-size-of-code (entry-program entry)))
  (ignore-errors
    (parse-term (entry-program entry) (list (cons (caar (entry-params entry)) (seq-of element))) expected)))

(defun uniform-proof (name ledger)
  "Prove one CURRENT operator. A template, the result kind and the exact
operator are returned together. Absence of a proof entails no exclusion."
  (charge ledger :retype)
  (let* ((e (gethash name (kernel-library-entries *kernel*)))
         (def (and e (entry-definition e)))
         (params (and e (entry-params e))) (type (second (first params))))
    (when (and def (opdef-instance-p def) (not (eq (entry-origin e) :replay))
               (= (length params) 1) (seq-type-p type) (forest-data-p type)
               (equal (opdef-args def) (list type)) (in-scope-p def))
      (let* ((op (find-op name (list type)))
             (proof (and (eq def (op-def op)) (uniform-parse e :opaque nil ledger))))
        (when (and proof (funcall (opdef-instance-p def) (mapcar #'first params) proof (second type)))
          (let* ((out (term-type proof))
                 (kind (cond ((equal out '(:seq :opaque)) :move)
                             ((eq out :opaque) :read)
                             ((forest-data-p out) :fixed))))
            (when kind (values proof kind op))))))))

(defun retype-entry (name element label ledger)
  "A proposal for a new entry over ELEMENT. Recompile its entire body with
DEFINE-ENTRY. This does not install anything, inherit a guard, or transfer
empirical evidence about the source task."
  (when (forest-data-p element)
    (multiple-value-bind (proof kind) (uniform-proof name ledger)
      (when proof
        (let* ((e (gethash name (kernel-library-entries *kernel*)))
               (out (subst element :opaque (term-type proof)))
               (tm (uniform-parse e element out ledger)))
          (when (and tm (uniform-instance-p proof tm element))
            (values (make-entry :name label :params (list (list (caar (entry-params e)) (seq-of element)))
                                :returns out :program (copy-tree (entry-program e))
                                :origin :abstract :note (list :retyped name))
                    kind)))))))

(defstruct selection length fuel value)

(defun make-position-table (names ledger &key (capacity 257))
  "At most CAPACITY successful index specializations per proved operator.
Bind *POSITION-TABLE* while solving. No global storage or lookup by name."
  (check-type capacity (integer 1 *))
  (let ((table (make-hash-table :test 'eq)))
    (dolist (name names table)
      (multiple-value-bind (proof kind op) (uniform-proof name ledger)
        (when proof
          (charge ledger :positions capacity)
          (setf (gethash op table) (cons kind (make-array capacity :initial-element nil))))))))

(defun selection-at (op n slots ledger)
  (charge ledger :index 2)
  (let* ((key (mod n (length slots))) (old (svref slots key)) (fuel (- *fuel* *spent*)))
    (cond ((and old (= n (selection-length old)) (= fuel (selection-fuel old))) old)
          (t
           ;; The typed body is uniform. Its compiled VM representation
           ;; can act directly on the integer indices. Do not share fault
           ;; payloads, which can contain the original arguments.
           (charge ledger :specialize (1+ n))
           (let* ((*spent* 0) (*fuel* fuel)
                  (v (funcall (op-fn op) (iota-vector n))))
             (charge ledger :specialize *spent*)
             (unless (status-p v)
               (charge ledger :index)
               (setf (svref slots key) (make-selection :length n :fuel fuel :value v))))))))

(defun position-reader (table ledger)
  ;; Only the outer call in a packed bank is replaced. Nested VM calls
  ;; and the independent verifier keep their original evaluation and fuel.
  (charge ledger :index)
  (lambda (op x)
    (charge ledger :index)
    (let* ((row (and (not *energy*) (gethash op table)))
           (entry (and row (selection-at op (length x) (cdr row) ledger))))
      (if entry
          (let ((v (selection-value entry)))
            (ecase (car row)
              (:fixed v)
              (:read (charge ledger :move) (svref x v))
              (:move (charge ledger :move (length v)) (reindex v x))))
          (funcall (op-fn op) x)))))

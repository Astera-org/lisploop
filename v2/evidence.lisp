(in-package #:lisploop2)

;;; Evidence: three grades, and certificates that lapse.
;;;
;;; A class, a law or a solver has one of three grades (plan section 5.5).
;;;
;;;   :observed   the same column on one space. Exact for any question about that space, so two
;;;               terms in one class are interchangeable there. This is where pruning comes from.
;;;   :tested     the same on several fresh spaces as well. It may be used wherever a mistake
;;;               costs only time or a missed answer: to order a search or to propose a step.
;;;   :certified  exhaustive on a finite domain, derived from certified statements, or a declared
;;;               axiom. Only this may eliminate an alternative for all inputs.
;;;
;;; A certificate binds a grade to a statement and to the definitions the statement was checked
;;; under. It is v1's rule (v1/evidence.lisp): evidence binds to semantics, not to a status flag,
;;; so a certificate lapses by itself when anything it depends on is defined again.

(defstruct certificate
  grade         ; :observed, :tested or :certified
  method        ; how it was established, for example :exhaustive
  statement     ; the terms the certificate is about
  dependencies  ; alist from operator name to the version of its definition that was checked
  definitions)  ; the definitions themselves, with those their compiled bodies close over

(defun attest (grade method &rest terms)
  "A certificate of GRADE for the statement made of TERMS, under the semantic digests now in force (IRAE.md §10.4 #1)."
  (let* ((defs (remove-duplicates (mapcan #'term-definitions (copy-list terms)) :test #'eq))
         (names (remove-duplicates (append (mapcan #'term-operators (copy-list terms))
                                           (mapcar #'opdef-name defs))
                                   :test #'eq :from-end t)))
    (make-certificate
     :grade grade :method method :statement terms :definitions defs
     :dependencies (loop for name in names collect (cons name (name-semantic-digest name))))))

(defun certificate-current-p (certificate)
  "True while every operator in CERTIFICATE's transitive closure still has its attested semantic digest
and (when live definitions were attached in RAM) every attached OPDEF remains current (IRAE.md §10.4 #1)."
  (and certificate
       (every #'current-definition-p (certificate-definitions certificate))
       (loop for (name . digest) in (certificate-dependencies certificate)
             always (and (plusp (name-semantic-digest name))
                         (eql digest (name-semantic-digest name))))))

(defun licenses-elimination-p (certificate)
  "True when the certificate may be used to rule an alternative out for all inputs: it is
certified, and it has not lapsed. A tested or observed statement never licenses that."
  (and (certificate-current-p certificate)
       (eq :certified (certificate-grade certificate))))

(defun current-solver-evidence-p (solver)
  "True when SOLVER's grade of :TESTED or :CERTIFIED is backed by a certificate that has not
lapsed, has that grade, and is about the claim the solver makes now (SOLVER-STATEMENT)."
  (let ((cert (solver-certificate solver)))
    (and (member (solver-grade solver) '(:tested :certified))
         (certificate-current-p cert)
         (eq (solver-grade solver) (certificate-grade cert))
         (equal (certificate-statement cert) (solver-statement solver)))))

(defun current-law-p (law)
  "True when LAW is certified for the statement it now holds, under the definitions now in force.
An observed collision is exact only on its own rows; a grade without a certificate is a stamp."
  (let ((cert (law-certificate law)))
    (and (eq (law-grade law) :certified) (licenses-elimination-p cert)
         (equal (certificate-statement cert) (law-statement law)))))

(defun current-tested-or-certified-law-p (law)
  "True when LAW is backed by a non-lapsed :TESTED or :CERTIFIED certificate matching LAW-STATEMENT,
licensing offline reflection-time SIMPNF canonicalization without relaxing LICENSES-ELIMINATION-P
(docs/information_routing_and_experimentation.md §12.2 #1, §12.4 #4)."
  (let ((cert (law-certificate law)))
    (and (member (law-grade law) '(:tested :certified))
         (certificate-current-p cert)
         (eq (law-grade law) (certificate-grade cert))
         (equal (certificate-statement cert) (law-statement law)))))

(defun law-fault-closed (law)
  "True when LAW's proof also covered substitutions that fault (CERTIFY-LAW)."
  (and (current-law-p law)
       (eq (certificate-method (law-certificate law)) :exhaustive-with-faults)))

(defun certify-law-by-induction (law)
  "Attempt to prove LAW over infinite domains (:INT, :SEQ, :FN) by equational/structural induction,
attaching a :CERTIFIED certificate on success without disturbing an existing :TESTED grade on failure."
  (multiple-value-bind (verdict method witness)
      (prove-equation-by-induction (law-lhs law) (law-rhs law) :guard (law-guard law))
    (if (eq verdict :certified)
        (progn
          (setf (law-grade law) :certified
                (law-certificate law) (apply #'attest :certified method (law-statement law)))
          (values :certified witness))
        (values :undecided nil))))

(defun certify-law (law)
  "Check LAW exhaustively on finite domains, falling back to structural induction on infinite
domains (:INT, :SEQ, :FN), and attach a certificate when it holds."
  (setf (law-certificate law) nil)
  (multiple-value-bind (verdict counterexample)
      (certify-equation (law-lhs law) (law-rhs law) :guard (law-guard law))
    (cond ((eq verdict :certified)
           (let* ((a (law-lhs law)) (b (law-rhs law)) (g (law-guard law))
                  (faults (and (null g) (small-finite-equation-p a b t)
                               (eq :certified (certify-equation a b :faults t)))))
             (setf (law-grade law) :certified
                   (law-certificate law)
                   (apply #'attest :certified (if faults :exhaustive-with-faults :exhaustive)
                          (law-statement law))))
           (values :certified nil))
          ((eq verdict :refuted)
           (setf (law-grade law) :refuted (law-certificate law) nil)
           (values :refuted counterexample))
          (t (certify-law-by-induction law)))))

(defun reintern-cert (cert)
  (when cert
    (let ((c (copy-certificate cert)))
      (setf (certificate-statement c) (mapcar #'reintern-term (certificate-statement c)))
      c)))

(defun reintern-solver (s)
  (when s
    (let ((c (copy-solver s)))
      (setf (solver-term c) (reintern-term (solver-term c))
            (solver-unknown c) (reintern-term (solver-unknown c))
            (solver-result c) (reintern-term (solver-result c))
            (solver-answer c) (reintern-term (solver-answer c))
            (solver-reading c) (reintern-term (solver-reading c))
            (solver-guard c) (reintern-term (solver-guard c))
            (solver-unique-guard c) (reintern-term (solver-unique-guard c))
            (solver-certificate c) (reintern-cert (solver-certificate c)))
      c)))

(defun reintern-law (law memo)
  (or (gethash law memo)
      (let ((nl (make-law (reintern-term (law-lhs law))
                          (reintern-term (law-rhs law))
                          (law-grade law)
                          (reintern-term (law-guard law)))))
        (setf (law-certificate nl) (reintern-cert (law-certificate law))
              (gethash law memo) nl))))

(defun reintern-instance-value (x &optional law-memo)
  (cond ((null x) nil)
        ((term-p x) (reintern-term x))
        ((law-p x) (reintern-law x (or law-memo (make-hash-table :test 'eq))))
        ((solver-p x) (reintern-solver x))
        ((qsolver-p x)
         (let ((q (copy-qsolver x)))
           (setf (qsolver-answer q) (reintern-term (qsolver-answer q))
                 (qsolver-solver q) (reintern-solver (qsolver-solver q)))
           q))
        ((dual-chart-p x)
         (let ((d (copy-dual-chart x)))
           (setf (dual-chart-psi d) (reintern-term (dual-chart-psi d)))
           d))
        ((op-fiber-p x)
         (let ((f (copy-op-fiber x)))
           (setf (op-fiber-unknown f) (reintern-term (op-fiber-unknown f))
                 (op-fiber-knowns f) (mapcar #'reintern-term (op-fiber-knowns f))
                 (op-fiber-result f) (reintern-term (op-fiber-result f))
                 (op-fiber-cand-terms f) (mapcar #'reintern-term (op-fiber-cand-terms f))
                 (op-fiber-solvers f) (mapcar #'reintern-solver (op-fiber-solvers f)))
           f))
        ((consp x) (cons (reintern-instance-value (car x) law-memo)
                         (reintern-instance-value (cdr x) law-memo)))
        (t x)))

(defun reintern-rule-table (tbl law-memo)
  (maphash (lambda (k rules)
             (setf (gethash k tbl)
                   (mapcar (lambda (r)
                             (let* ((nl (reintern-law (rewrite-rule-law r) law-memo))
                                    (l-p (eq (rewrite-rule-from r) (law-lhs (rewrite-rule-law r)))))
                               (rewrite-rule nl
                                             (if l-p (law-lhs nl) (law-rhs nl))
                                             (if l-p (law-rhs nl) (law-lhs nl))
                                             (law-guard nl))))
                           rules)))
           tbl))

(defun reintern-kernel-tables (fresh)
  "Re-intern all parent-kernel TERM pointers inside FRESH's copied :INSTANCES, SIMP-RULES, and REFLECT-RULES tables (IRAE.md §10.1 #1)."
  (let ((*kernel* fresh) (law-memo (make-hash-table :test 'eq)))
    (maphash (lambda (k row)
               (let ((nr (copy-instance-row row)))
                 (setf (instance-row-data nr) (reintern-instance-value (instance-row-data row) law-memo)
                       (gethash k (kernel-instances fresh)) nr)))
             (kernel-instances fresh))
    (reintern-rule-table (kernel-simp-rules fresh) law-memo)
    (reintern-rule-table (kernel-reflect-rules fresh) law-memo)))

(setf *reintern-kernel-hook* #'reintern-kernel-tables)

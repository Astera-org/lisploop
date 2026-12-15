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

(defun term-operators (term)
  "The names of the operators that TERM applies, each once."
  (let ((names '()))
    (labels ((walk (term)
               (case (term-kind term)
                 (:app (pushnew (op-name (term-head term)) names) (mapc #'walk (term-args term)))
                 (:lam (walk (term-body term))))))
      (walk term))
    names))

(defun attest (grade method &rest terms)
  "A certificate of GRADE for the statement made of TERMS, under the definitions now in force."
  (make-certificate
   :grade grade :method method :statement terms
   :definitions (remove-duplicates (mapcan #'term-definitions (copy-list terms)))
   :dependencies (loop for name in (remove-duplicates (mapcan #'term-operators (copy-list terms)))
                       collect (cons name (definition-version name)))))

(defun certificate-current-p (certificate)
  "True while every operator the statement uses still has the definition it was checked under,
and so does every definition those were compiled over: a version counts the definitions of a
name, and says nothing when a function that the name calls is defined again."
  (and certificate
       (every #'current-definition-p (certificate-definitions certificate))
       (loop for (name . version) in (certificate-dependencies certificate)
             always (eql version (definition-version name)))))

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
  "True when LAW is certified for the two terms it now holds, under the definitions now in force.
An observed collision is exact only on its own rows; a grade without a certificate is a stamp."
  (let ((cert (law-certificate law)))
    (and (eq (law-grade law) :certified) (licenses-elimination-p cert)
         (equal (certificate-statement cert) (list (law-lhs law) (law-rhs law))))))

(defun law-fault-closed (law)
  "True when LAW's proof also covered substitutions that fault (CERTIFY-LAW)."
  (and (current-law-p law)
       (eq (certificate-method (law-certificate law)) :exhaustive-with-faults)))

(defun certify-law (law)
  "Check LAW on every assignment of its variables, and attach a certificate when it holds.
Returns the verdict of CERTIFY-EQUATION, and its counterexample when the law is refuted. The
certificate's method is :EXHAUSTIVE-WITH-FAULTS when the law also holds with a fault put for any
variable; only then may a term that can fault be put for a variable (SAFE-LAW-INSTANCE-P)."
  (setf (law-certificate law) nil)
  (multiple-value-bind (verdict counterexample) (certify-equation (law-lhs law) (law-rhs law))
    (cond ((eq verdict :certified)
           (let* ((a (law-lhs law)) (b (law-rhs law))
                  (faults (and (small-finite-equation-p a b t)
                               (eq :certified (certify-equation a b :faults t)))))
             (setf (law-grade law) :certified
                   (law-certificate law)
                   (attest :certified (if faults :exhaustive-with-faults :exhaustive) a b))))
          ;; neither proved nor refuted: the law keeps the grade it had, and gets no certificate
          ((eq verdict :undecided) (setf (law-certificate law) nil))
          (t (setf (law-grade law) :refuted (law-certificate law) nil)))
    (values verdict counterexample)))

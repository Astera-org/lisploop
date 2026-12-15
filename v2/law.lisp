(in-package #:lisploop2)

;;; The law route: a conserved relation of a task, turned into a generator.
;;;
;;; A law of a problem is an equation L = R that holds on every row, in which L reads the wanted
;;; value and R does not. The term that every other route looks for is the law whose left side
;;; is the wanted value alone: wanted = T. This route looks for the others.
;;;
;;; The right sides are there already: they are the classes of the problem's own bank. The route
;;; keeps a second bank on the same space for the left sides. Its leaves are the wanted column,
;;; under the name that requirements already give it (WANTED), and the problem's leaves. Its
;;; operators are those that reorientation has found a solver for (reorient.lisp), and it
;;; evaluates only the candidates that read the wanted value. So its terms are the wanted value
;;; with operators around it that can each be undone: (dec wanted), (reverse (dec_all wanted)),
;;; (+ x1 (* x0 wanted)).
;;;
;;; A law is then two classes with one column, one in each bank. Nothing is compared to find it.
;;; Each new class of either bank is looked up in the table of the other, which is one probe. A
;;; left side that has the same value on every row is a law as well, with that value for its
;;; right side; this is how a conserved constant that is not among the leaves is found.
;;;
;;; A law says what the wanted value satisfies, and a program must say how to compute it.
;;; SOLVE-FOR turns the one into the other with the solvers, one operator at a time, from the
;;; outside of L inward. The term that results is offered like any other. OFFER evaluates it
;;; against the requirement on every row, and the evidence rule, the size-order rule and the
;;; comparison of rivals apply to it as they do to a conditional.
;;;
;;; The route is made for a problem only while *USE-LAWS* is true (synth.lisp), and it is off
;;; by default: at the owner's ruling of 3 December 2026 it is in the kernel behind that switch.
;;; With the switch off a search does exactly what it did before this file existed.

(defvar *law-solvers* '()
  "The solvers that the law route may undo an operator with: SOLVER structures (reorient.lisp).
The route uses those whose term is one operator applied to variables, and whose table determined
the unknown on nine rows in ten at least.")

(defvar *law-size* :law
  "How the size-order rule sizes a term that the law route found, when it asks whether every
smaller term has been ruled out. :LAW: by the size of the law it was solved from, on the scale
of ordinary terms: the nodes of both sides, less the one for the wanted value, so that the law
wanted = T has the size of T. :TERM: by the term's own size, as for the inverse row. The term is
held under the size-order rule either way.")

(defun effective-law-solvers ()
  "Solvers active for conservation: caller-bound *LAW-SOLVERS* when non-empty, or the cached
Krohn-Rhodes :GROUP solvers from SCOPE-SYM-CATALOG when conservation is active."
  (cond (*law-solvers* *law-solvers*)
        ((and *use-symmetry* (or (eq *use-laws* t) (eq *use-laws* :auto)))
         (remove-if-not #'solver-enabled-p (sym-catalog-law-solvers (scope-sym-catalog))))
        (t '())))

(defun solve-for (term unknown result &optional (solvers (effective-law-solvers)))
  "A term for the variable UNKNOWN that makes TERM equal to RESULT, or nil. TERM reads UNKNOWN and
RESULT does not. Each solver is a pattern: its term, with its own unknown standing for the part
of TERM that reads UNKNOWN and its other variables for parts that do not. Where one matches, its
answer gives what that part must equal, and the same question is asked of the part. No guard is
evaluated here: the caller checks the term that comes back against the rows."
  (when (eq term unknown) (return-from solve-for result))
  (dolist (solver solvers)
    (let* ((bindings (match-pattern (solver-term solver) term nil))
           (inner (unless (eq bindings :fail) (cdr (assoc (solver-unknown solver) bindings)))))
      (when (and inner (member unknown (term-variables inner))
                 (every (lambda (vp) (or (eq (car vp) (solver-unknown solver))
                                         (not (member unknown (term-variables (cdr vp))))))
                        bindings))
        (let ((solved (solve-for inner unknown
                                 (substitute-term (solver-answer solver)
                                                  (acons (solver-result solver) result bindings))
                                 solvers)))
          (if solved (return solved)))))))

(defun collect-law-solvables (solvers target-type)
  (let ((solvable '()) (any-on-y nil))
    (dolist (solver solvers (values (nreverse solvable) any-on-y))
      (let ((term (solver-term solver)))
        (when (and (>= (solver-share solver) 9/10)
                   (every (lambda (a) (eq :var (term-kind a))) (term-args term)))
          (when (equal (term-type (solver-unknown solver)) target-type)
            (setf any-on-y t))
          (pushnew (cons (op-name (term-head term))
                         (position (solver-unknown solver) (term-args term)))
                   solvable :test #'equal))))))

(defun law-route (p &key gated)
  "The route that looks for a law of P between a term around the wanted value and a class of P's
own bank, and offers P the term that the law gives when it is solved for the wanted value."
  (let* ((ledger (search-ledger *search*))
         (y (wanted (problem-type p)))
         (own (ensure-bank p))
         (solvers (effective-law-solvers))
         (reads (make-hash-table :test 'eq))
         (bank nil) (shared nil) (dead nil) (solvable nil))
    (multiple-value-bind (sv any-on-y) (collect-law-solvables solvers (problem-type p))
      (setf solvable sv)
      (when (or (not any-on-y)
                (member (problem-target p) (problem-leaves p) :key #'cdr :test #'col=))
        (setf dead t)))
    (labels ((propose (left right place)
               (let ((counts (kernel-law-counts *kernel*))
                     (term (and (active-p p) (solve-for left y right solvers))))
                 (incf (first counts))
                 (when term
                   (incf (second counts))
                   (when (and (or (null (problem-held p))
                                  (< (term-size term) (term-size (held-term p))))
                              (satisfies-p p term))
                     (incf (third counts))
                     (offer p term :alternatives place :strict t
                                   :size (and (eq *law-size* :law)
                                              (- (+ (term-size left) (term-size right))
                                                 (term-size y))))))))
             (probe (class other)
               (charge ledger :law 1)
               (lookup other (cls-col class) (cls-type class)))
             (ready-p ()
               (or (not gated)
                   (let ((lr (leaf-route-of p)))
                     (or (>= (bank-done own) 3) (not (and lr (eq :open (route-status lr))))))))
             (ensure-law-bank ()
               (when (and (not dead) (null bank))
                 (setf bank (make-bank (problem-space p) (remove-duplicates (mapcar #'car solvable))
                                       :types (list (problem-type p) :int :bool))
                       shared (make-shared :bank bank :space (problem-space p))
                       (bank-costs bank) (search-costs *search*))
                 (loop for (term . column) in (problem-leaves p) do (add-leaf bank term column))
                 (loop for (type . entries) in *constants*
                       do (dolist (entry entries)
                            (when (= 1 (term-size (const (constant-entry-value entry) type)))
                              (add-constant bank (constant-entry-value entry) type))))
                 (let ((class (add-leaf bank y (problem-target p))))
                   (if (eq y (cls-term class))
                       (setf (gethash class reads) t)
                       (progn (setf dead t) (return-from ensure-law-bank nil))))
                 (setf (bank-skip-candidate bank)
                       (lambda (op args)
                         (let ((k (position-if (lambda (a) (gethash a reads)) args)))
                           (not (and k (member (cons (op-name op) k) solvable :test #'equal)))))
                       (bank-on-new bank)
                       (lambda (class)
                         (incf (search-classes *search*))
                         (setf (gethash class reads) t)
                         (let* ((column (cls-col class)) (first (svref column 0))
                                (right (probe class own)))
                           (cond (right
                                  (propose (cls-term class) (cls-term right)
                                           (* (1+ (cls-id class)) (1+ (cls-id right)))))
                                 ((and (eq :int (cls-type class)) (integerp first)
                                       (every (lambda (v) (eql v first)) column))
                                  (propose (cls-term class) (const first :int)
                                           (* (1+ (cls-id class)) (expt 2 (literal-bits first)))))))
                         (not (active-p p)))
                       (bank-on-collision bank)
                       (lambda (class op args)
                         (unless (gethash class reads)
                           (propose (app-op op (mapcar #'cls-term args)) (cls-term class)
                                    (* (1+ (cls-id class)) (bank-size bank))))
                         (not (active-p p))))
                 (push (lambda (class)
                         (when (active-p p)
                           (let ((left (probe class bank)))
                             (when (and left (gethash left reads))
                               (propose (cls-term left) (cls-term class)
                                        (* (1+ (cls-id left)) (1+ (cls-id class)))))))
                         nil)
                       (shared-goals (problem-shared p))))))
      (unless gated (ensure-law-bank))
      (make-route
       :name :law
       :targetless (if gated (constantly t) (constantly nil))
       :cost (lambda ()
               (cond (dead most-positive-fixnum)
                     ((not (ready-p)) (defer-behind-leaf-cost p))
                     (t (ensure-law-bank)
                        (if dead most-positive-fixnum (predicted-level-cost shared (problem-n p))))))
       :bound (lambda ()
                (cond (dead most-positive-fixnum)
                      ((null bank) 2)
                      (t (or (next-level bank) most-positive-fixnum))))
       :step (lambda (budget)
               (ensure-law-bank)
               (let ((next (and bank (next-level bank)))
                     (max-lvl (if gated (min *max-size* 5) *max-size*))
                     (max-cls (if gated 2500 *max-classes*)))
                 (cond ((or dead (not (active-p p)) (null next) (> next max-lvl)
                            (> (bank-size bank) max-cls) (> (search-classes *search*) *max-classes*))
                        :exhausted)
                       (t (enumerate bank next ledger (if gated (min budget 250000) budget))
                          :working))))))))

;;; --- Invertible Dual-Chart Transport (claim_c_reflection_plan.md §5 Phase 2.3(i); claim_c_audit.md §4) ---

(defun exploded-fiber-dep (in-cols target-col n ledger)
  (let ((lens (map 'simple-vector #'length target-col)))
    (if (not (every (lambda (col)
                      (every (lambda (s l) (and (simple-vector-p s) (>= l 2) (= (length s) l))) col lens))
                    in-cols))
        (values 0 nil 0 0 nil nil)
        (multiple-value-bind (pos home idx) (explode (make-space n) lens :name :dual-pos)
          (let* ((npos (space-n pos))
                 (t-elem (element-column (reindex home target-col) idx))
                 (in-elems (mapcar (lambda (c) (element-column (reindex home c) idx)) in-cols)))
            (multiple-value-bind (groups ngroups) (group-rows in-elems npos)
              (charge ledger :dependency (* 2 npos))
              (values (nth-value 1 (dependency t-elem in-elems npos))
                      groups ngroups npos t-elem in-elems)))))))

(defun solve-dual-fiber (p chart in-terms dual-ins-p t-elem in-elems groups ngroups budget)
  "Solve the pointwise dual-space fibre problem under the active *GRAMMAR* once Phi lifts exploded
fibre DEPENDENCY to 1.0."
  (let* ((npos (length t-elem))
         (reps (let ((rows (make-array ngroups :initial-element nil)))
                 (dotimes (r npos rows)
                   (unless (svref rows (svref groups r)) (setf (svref rows (svref groups r)) r)))))
         (pick (lambda (col) (map 'simple-vector (lambda (r) (svref col r)) reps)))
         (zvars (loop for k below (length in-terms)
                      collect (var (intern (format nil "Z~d" k) '#:lisploop2) :int)))
         (slib (remove-if (lambda (nm)
                            (let ((e (gethash nm (kernel-library-entries *kernel*))))
                              (and e (member (entry-origin e) '(:replay :hof)))))
                          *library*))
         (sub (let ((*library* slib))
                (make-problem :label "dual-fiber" :space (make-space ngroups :name :dual-groups)
                              :leaves (mapcar (lambda (zv ic) (cons zv (funcall pick ic))) zvars in-elems)
                              :type :int :target (funcall pick t-elem) :depth (1+ (problem-depth p))
                              :projected t))))
    (let ((*library* slib)) (advance sub (min budget 80000)))
    (when (and (null (problem-solution sub)) (problem-held sub) (not (fit-strict (problem-held sub))))
      (finalize sub))
    (let ((fsol (problem-solution sub)))
      (when fsol
        (let* ((phi (dual-chart-phi chart))
               (kv (bound-var (problem-depth p) :int))
               (wrapped (mapcar (lambda (tm) (if dual-ins-p (app phi tm) tm)) in-terms))
               (elem (substitute-free fsol (mapcar (lambda (zv w) (cons zv (app 'at w kv))) zvars wrapped)))
               (seq-dual (app 'tabulate (app 'length (first wrapped)) (lam (list kv) elem)))
               (primal (subst-var-by-name (dual-chart-psi chart) 'c seq-dual))
               (ncharts (max 1 (length (scope-dual-charts)))))
          ;; Offer PRIMAL under its honest TERM-SIZE (no :size shortcut) and price against P's
          ;; primal baseline so smallest-first confirmation holds (second audit section 2.2 S3, D8).
          (offer p primal
                 :alternatives (* 2 ncharts (max 1 (problem-tries sub)))))))))

(defun apply-seq-chart-col (phi col n ledger)
  (let ((op (find-op phi (list (seq-of :int)) nil)) (buf (make-array n)))
    (when op
      (multiple-value-bind (h any ex) (apply-op-column op (list col) buf n)
        (declare (ignore h))
        (charge ledger :law (+ n ex))
        (and any (every #'simple-vector-p buf) buf)))))

(defun try-one-dual-chart (p dc in-terms in-cols target n budget ledger)
  (let ((dtarg (apply-seq-chart-col (dual-chart-phi dc) target n ledger)))
    (dolist (dual-ins-p (and dtarg '(t nil)))
      (let ((dins (if dual-ins-p
                      (mapcar (lambda (c) (apply-seq-chart-col (dual-chart-phi dc) c n ledger)) in-cols)
                      in-cols)))
        (when (every #'identity dins)
          (multiple-value-bind (dep groups ngroups dpos t-elem in-elems)
              (exploded-fiber-dep dins dtarg n ledger)
            (when (and (= dep 1)
                       (< ngroups (if (= 1 (length in-terms)) (floor (* 3 dpos) 4) (- dpos 2)))
                       (solve-dual-fiber p dc in-terms dual-ins-p t-elem in-elems groups ngroups budget))
              (return t))))))))

(defun step-dual-charts (p seq-leaves target n budget)
  (let ((charts (scope-dual-charts))
        (ledger (search-ledger *search*))
        (in-terms (mapcar #'car seq-leaves))
        (in-cols (mapcar #'cdr seq-leaves)))
    (when (and charts (= (length seq-leaves) (length (problem-leaves p))) (<= 1 (length seq-leaves) 2))
      (multiple-value-bind (pdep pgroups pngroups npos) (exploded-fiber-dep in-cols target n ledger)
        (declare (ignore pgroups pngroups))
        (when (and (>= npos 12) (< pdep 1))
          (dolist (dc charts)
            (when (and (active-p p) (try-one-dual-chart p dc in-terms in-cols target n budget ledger))
              (return)))))))
  :exhausted)

(defun dual-chart-route (p)
  "Test discovered non-local dual charts (Phi, Psi) on equal-length root sequence problems once P's
own bank has completed size 2 (and early-compared size 3), preserving smallest-first order."
  (let* ((main-bank (ensure-bank p)) (seq-leaves (sequence-leaves p :int)) (n (problem-n p))
         (tried (or (null seq-leaves) (/= (length seq-leaves) (length (problem-leaves p))) (> (length seq-leaves) 2))))
    (flet ((ready-p ()
             (let ((lr (find :leaf (problem-routes p) :key #'route-name)))
               (or (>= (bank-done main-bank) 3) (not (and lr (eq :open (route-status lr))))))))
      (make-route
       :name :law
       :cost (lambda ()
               (cond (tried most-positive-fixnum)
                     ((ready-p) n)
                     (t (1+ (funcall (route-cost (find :leaf (problem-routes p) :key #'route-name)))))))
       :bound (lambda () (if tried most-positive-fixnum 6))
       :step (lambda (budget)
               (cond (tried :exhausted)
                     ((not (ready-p)) :working)
                     (t (setf tried t)
                        (step-dual-charts p seq-leaves (problem-target p) n budget))))))))

(in-package #:lisploop2)

;;; External Stage-0 collision law-book harness for Gate X1 and algebra unit tests (§6.1, §9 Stage 2).

(defun term-class (bank term &optional (memo (make-hash-table :test 'eq)))
  "The class of BANK that TERM falls in, found by evaluating TERM on the bank's space."
  (lookup bank (term-column term (bank-space bank) (bank-leaves bank) memo) (term-type term)))

(defstruct (law-book (:constructor %make-law-book))
  bank grade
  (laws (make-array 64 :adjustable t :fill-pointer 0))
  (rules '())
  (loose '())
  table
  (collisions 0) (instances 0))

(defun instance-of-law-p (law a b)
  (flet ((matches (x y)
           (let* ((b1 (match-pattern (law-lhs law) x nil))
                  (all (match-pattern (law-rhs law) y b1)))
             (and (not (eq all :fail)) (safe-law-instance-p law all)))))
    (or (matches a b) (matches b a))))

(defun follows-p (lhs rhs book)
  (let* ((rules (law-book-rules book))
         (a (normalize-by-rules lhs rules)) (b (normalize-by-rules rhs rules)))
    (values (or (eq a b)
                (and (some (lambda (law) (instance-of-law-p law a b)) (law-book-loose book)) t))
            a b)))

(defun keep-collision (book a b)
  (let ((law (if (term< a b) (make-law b a) (make-law a b))))
    (vector-push-extend law (law-book-laws book))
    (when (and (or (eq (law-book-grade book) :certified)
                   (eq (space-name (bank-space (law-book-bank book))) :exhaustive))
               (small-finite-equation-p a b)
               (eq :certified (certify-law law)))
      (let ((rules (law-rules law)))
        (if rules
            (setf (law-book-rules book) (append (law-book-rules book) rules))
            (push law (law-book-loose book)))))))

(defun collect-laws (bank &key (grade :observed) every)
  (let ((book (%make-law-book :bank bank :grade grade
                              :table (and every (make-hash-table :test 'eq)))))
    (setf (bank-on-collision bank)
          (lambda (class op args)
            (incf (law-book-collisions book))
            (let* ((new (app-op op (mapcar #'cls-term args)))
                   (rep (cls-term class))
                   (later (if (term< rep new) new rep))
                   (earlier (if (eq later new) rep new)))
              (when every (setf (gethash new (law-book-table book)) rep))
              (multiple-value-bind (follows a b) (follows-p later earlier book)
                (if follows
                    (incf (law-book-instances book))
                    (keep-collision book a b))))
            nil))
    book))

(defun normal-form (term table)
  (if (eq :app (term-kind term))
      (let ((rebuilt (app-op-retyped (term-head term)
                                     (mapcar (lambda (a) (normal-form a table)) (term-args term)))))
        (or (gethash rebuilt table) rebuilt))
      term))

(defun derivable-p (lhs rhs rules &key space leaves)
  "True when the kept laws rewrite LHS and RHS to one term."
  (eq (normalize-by-rules lhs rules :space space :leaves leaves)
      (normalize-by-rules rhs rules :space space :leaves leaves)))

;;; --- Stage-0 experiment-backed law & solver verification drivers (Gates X1/X2; §6.1, §9 Stage 2) ---

(defun solver-context-p (s)
  "True when S states a well-formed claim."
  (let* ((term (solver-term s)) (u (solver-unknown s)) (c (solver-result s))
         (answer (solver-answer s)) (guard (solver-guard s)) (unique (solver-unique-guard s))
         (inputs (term-variables term)) (known (cons c (remove u inputs)))
         (bodies (remove nil (list answer guard unique))))
    (and (member u inputs) (eq (term-kind c) :var)
         (not (find (term-head c) inputs :key #'term-head))
         (equal (term-type c) (term-type term)) (equation-context-p term term inputs)
         answer (equal (term-type answer) (term-type u))
         guard (every (lambda (g) (eq :bool (term-type g))) (remove nil (list guard unique)))
         (every (lambda (b) (and (not (term-holes b)) (subsetp (term-variables b) known))) bodies))))

(defun synth-one-col (space ops leaves target type max-size ledger &optional (budget 400000))
  (let ((bank (make-bank space ops :types (list (seq-of :int) :int))))
    (loop for (v . col) in leaves do (add-leaf bank v col))
    (add-constant bank 0 :int) (add-constant bank 1 :int)
    (let ((hit (find-column bank target type max-size ledger budget)))
      (and hit (cls-term hit)))))

(defun solver-case-failures (solver term unknown unknown-values known-env env fuel)
  "The claims of SOLVER that fail on the case ENV, as a list of keywords, and whether the guard
held there. :UNDECIDED instead of the list when an evaluation ran out of FUEL."
  (flet ((value (expr row)
           (let ((v (run-term expr row :fuel fuel)))
             (when (fuel-out-p v) (return-from solver-case-failures :undecided))
             v)))
    (let* ((guard (eq t (value (solver-guard solver) env)))
           (unique (and guard (solver-unique-guard solver) (eq t (value (solver-unique-guard solver) env))))
           (c (cdr (first env)))
           (sols (loop for u in unknown-values
                       when (cell= c (value term (acons (term-head unknown) u known-env))) collect u))
           (ans (and guard (value (solver-answer solver) env))))
      (values (remove nil
                      (list (and guard (not (member ans sols :test #'cell=)) :unsound)
                            (and sols (not guard) :incomplete)
                            (and unique (/= 1 (length sols)) :not-unique)
                            (and (not (eq unique (= 1 (length sols)))) :not-exact)))
              guard))))

(defun check-solver (solver ranges result-values &key (fuel 1000000))
  "Check SOLVER on every combination of values of its known variables and of RESULT-VALUES."
  (unless (solver-context-p solver)
    (return-from check-solver (list :undecided t :rows-guarded 0)))
  (let* ((term (solver-term solver)) (unknown (solver-unknown solver))
         (variables (term-variables term)) (knowns (remove unknown variables))
         (known-ranges (loop for v in variables for range in ranges unless (eq v unknown) collect range))
         (unknown-values (nth (position unknown variables) ranges))
         (result-name (term-head (solver-result solver)))
         (counterexamples '()) (guarded 0) (undecided nil))
    (loop for known-values in (cartesian-product known-ranges)
          for known-env = (pairlis (mapcar #'term-head knowns) known-values) do
            (loop for c in result-values for env = (acons result-name c known-env) do
              (multiple-value-bind (failures applies)
                  (solver-case-failures solver term unknown unknown-values known-env env fuel)
                (if applies (incf guarded))
                (if (eq failures :undecided)
                    (setf undecided t)
                    (loop for fail in failures unless (assoc fail counterexamples)
                          do (push (list fail env) counterexamples))))))
    (flet ((passed (kind) (not (or undecided (assoc kind counterexamples)))))
      (list :sound (passed :unsound) :complete (passed :incomplete)
            :unique (passed :not-unique) :exact (passed :not-exact)
            :undecided undecided :rows-guarded guarded :counterexamples (nreverse counterexamples)))))

(defun certify-solver (solver &key (fuel 1000000))
  "Check SOLVER on its whole finite domain and grade it :CERTIFIED when every claim holds."
  (let* ((term (solver-term solver)) (vars (term-variables term))
         (finite (and (finite-domain-size (term-type term))
                      (every (lambda (v) (finite-domain-size (term-type v))) vars)))
         (report (if finite
                     (check-solver solver (mapcar (lambda (v) (type-values (term-type v))) vars)
                                   (type-values (term-type term)) :fuel fuel)
                     (list :undecided t :rows-guarded 0))))
    (setf (solver-certificate solver) nil
          (solver-grade solver) (when (or (assoc :unsound (getf report :counterexamples))
                                          (assoc :not-unique (getf report :counterexamples)))
                                  :refuted))
    (when (and (getf report :sound) (plusp (getf report :rows-guarded))
               (or (null (solver-unique-guard solver)) (getf report :unique)))
      (setf (solver-grade solver) :certified
            (solver-certificate solver) (apply #'attest :certified :exhaustive (solver-statement solver))))
    report))

(defun fuzz-equal (a b &key (count 300) like (seed 20261126) (fuel 200000) ledger)
  "Compare A and B on an interventional experiment space of COUNT rows, logging trials to :TRIALS."
  (let ((variables (equation-variables a b)) (compared 0))
    (unless (equation-context-p a b variables) (return-from fuzz-equal :undecided))
    (multiple-value-bind (sp leaves rows)
        (design-experiment-space variables count :like like :seed seed)
      (let ((xa (run-experiment a sp leaves :fuel fuel :ledger ledger))
            (xb (run-experiment b sp leaves :fuel fuel :ledger ledger)))
        (loop for env in rows for u across xa for v across xb
              unless (or (fuel-out-p u) (fuel-out-p v)) do
                (incf compared)
                (unless (cell= u v) (return-from fuzz-equal (values :refuted env))))
        (if (plusp compared) :tested :undecided)))))

(defun test-law (law &key (count 1000) (seed 20261126) ledger)
  "Test LAW via interventional RUN-EXPERIMENT trials and attach a :TESTED certificate on survival."
  (multiple-value-bind (verdict env)
      (fuzz-equal (law-lhs law) (law-rhs law) :count count :seed seed :ledger ledger)
    (cond ((eq verdict :tested)
           (setf (law-grade law) :tested
                 (law-certificate law) (apply #'attest :tested :experiment (law-statement law))))
          ((eq verdict :undecided))
          (t (setf (law-grade law) :refuted (law-certificate law) nil)))
    (values verdict env)))

(defun verify-solver-trial-row (solver tm u r env c fuel)
  (when (fuel-out-p c) (return-from verify-solver-trial-row :cut))
  (when (status-p c) (return-from verify-solver-trial-row :skip))
  (let* ((kn (acons r c (remove u env :key #'car)))
         (gv (run-term (solver-guard solver) kn :fuel fuel)))
    (when (fuel-out-p gv) (return-from verify-solver-trial-row :cut))
    (unless (eq gv t) (return-from verify-solver-trial-row :skip))
    (let* ((ans (run-term (solver-answer solver) kn :fuel fuel))
           (rep (unless (fuel-out-p ans) (run-term tm (acons u ans kn) :fuel fuel)))
           (uv (and (solver-unique-guard solver) (run-term (solver-unique-guard solver) kn :fuel fuel))))
      (cond ((or (fuel-out-p ans) (fuel-out-p rep) (fuel-out-p uv)) :cut)
            ((or (status-p ans) (not (cell= c rep))) (cons :not-a-solution (eq uv t)))
            ((and (eq uv t) (not (cell= ans (cdr (assoc u env))))) (cons :not-unique t))
            (t (cons :ok (eq uv t)))))))

(defun finalize-tested-solver (solver gcnt cut cex)
  (cond (cex (setf (solver-grade solver) :refuted (solver-certificate solver) nil))
        ((current-solver-evidence-p solver))
        ((and (plusp gcnt) (zerop cut))
         (setf (solver-grade solver) :tested
               (solver-certificate solver) (apply #'attest :tested :experiment (solver-statement solver))))
        ((solver-certificate solver) (setf (solver-grade solver) nil (solver-certificate solver) nil))))

(defun test-solver (solver &key (count 2000) (seed 20261126) (fuel 1000000) ledger)
  "Test SOLVER via interventional RUN-EXPERIMENT trials on :TRIALS, grading :TESTED on survival."
  (unless (solver-context-p solver)
    (setf (solver-certificate solver) nil (solver-grade solver) nil)
    (return-from test-solver (list :undecided t :rows-guarded 0 :rows-unique 0)))
  (let* ((tm (solver-term solver)) (u (term-head (solver-unknown solver)))
         (r (term-head (solver-result solver)))
         (sol t) (uniq t) (gcnt 0) (ucnt 0) (cut 0) (cex nil))
    (multiple-value-bind (sp leaves rows) (design-experiment-space (term-variables tm) count :seed seed)
      (loop for env in rows for c across (run-experiment tm sp leaves :fuel fuel :ledger ledger)
            for res = (verify-solver-trial-row solver tm u r env c fuel) do
              (if (eq res :cut) (incf cut))
              (when (consp res)
                (incf gcnt) (if (cdr res) (incf ucnt))
                (if (eq (car res) :not-a-solution) (setf sol nil cex (or cex (list :not-a-solution env))))
                (if (eq (car res) :not-unique) (setf uniq nil cex (or cex (list :not-unique env)))))))
    (finalize-tested-solver solver gcnt cut cex)
    (list :solution sol :unique uniq :rows-guarded gcnt :rows-unique ucnt
          :undecided (plusp cut) :counterexample cex)))

;;; --- Stage-0 operator-table qsolver, dual-chart & homomorphism audit curricula (§6.1, §6.3 #2-4) ---

(defun qsolver-length-spec (sub ucol kcol ccol kvar cvar ledger)
  (let* ((n (space-n sub)) (lu (map 'simple-vector #'length ucol))
         (lk (map 'simple-vector #'length kcol)) (lc (map 'simple-vector #'length ccol)))
    (charge ledger :dependency n)
    (when (= 1 (nth-value 1 (dependency lu (list lk lc) n)))
      (let ((ltm (synth-one-col sub '(+ - / mod) (list (cons (var 'lk :int) lk) (cons (var 'lc :int) lc))
                                lu :int 3 ledger)))
        (return-from qsolver-length-spec
          (when ltm
            (values :exact
                    (subst-var-by-name (subst-var-by-name ltm 'lk (app 'length kvar)) 'lc (app 'length cvar))
                    sub ucol kcol ccol lu)))))
    (let ((pmask (map 'simple-vector (lambda (u-l k-l c-l) (and (plusp c-l) (>= u-l c-l) (>= k-l c-l) t))
                      lu lk lc)))
      (when (>= (count t pmask) 12)
        (multiple-value-bind (psub back) (subspace sub pmask)
          (values :prefix (app 'length cvar) psub
                  (reindex back ucol) (reindex back kcol) (reindex back ccol) (reindex back lc)))))))

(defun synth-qsolver-elem (name pos-sp leaves ue ledger)
  (let ((core '(+ - / mod length at)))
    (or (synth-one-col pos-sp core leaves ue :int 7 ledger 400000)
        (let ((lib-ops (remove-if-not
                        (lambda (nm)
                          (some (lambda (d)
                                  (and (in-scope-p d) (<= (length (opdef-args d)) 2)
                                       (member (type-kind (opdef-res d)) '(:int :bool))))
                                (gethash nm (kernel-opdefs *kernel*))))
                        (first-order-library-names))))
          (and lib-ops
               (synth-one-col pos-sp (append core lib-ops) leaves ue :int 7 ledger
                              (if (op-reflected-p name) 60000 800000)))))))

(defun exploded-pos-qsolver (name arg-types res-type pos sub us ks cs k c iv ledger)
  (multiple-value-bind (kind len-tm rsub ru rk rc counts) (qsolver-length-spec sub us ks cs k c ledger)
    (unless kind (return-from exploded-pos-qsolver nil))
    (multiple-value-bind (pos-sp home idx) (explode rsub counts)
      (when (< (space-n pos-sp) 16) (return-from exploded-pos-qsolver nil))
      (let ((ue (element-column (reindex home ru) idx))
            (kp (reindex home rk)) (cp (reindex home rc)))
        (charge ledger :dependency (space-n pos-sp))
        (when (= 1 (nth-value 1 (dependency ue (list kp cp idx) (space-n pos-sp))))
          (let ((etm (synth-qsolver-elem name pos-sp (list (cons k kp) (cons c cp) (cons iv idx))
                                         ue ledger)))
            (and etm (make-qsolver :kind kind :op name :arg-types arg-types :res-type res-type :pos pos
                                   :answer (app 'tabulate len-tm (lam (list iv) etm))))))))))

(defun exploded-qsolver (name arg-types res-type pos seqs ops ledger)
  (let* ((u (var 'u (seq-of :int))) (k (var 'k (seq-of :int))) (c (var 'c (seq-of :int)))
         (iv (var 'i :int)) (term (if (= pos 0) (app name u k) (app name k u))))
    (multiple-value-bind (sp leaves) (term-table term (list u k) (list seqs seqs))
      (multiple-value-bind (val fks spents w tid)
          (run-experiment term sp leaves :ledger ledger :charge-tag :reorient)
        (declare (ignore fks spents w))
        (let ((vmask (map 'simple-vector #'simple-vector-p val)))
          (when (< (count t vmask) 16) (return-from exploded-qsolver nil))
          (multiple-value-bind (sub back) (subspace sp vmask)
            (let ((us (reindex back (cdr (assoc 'u leaves))))
                  (ks (reindex back (cdr (assoc 'k leaves))))
                  (cs (reindex back val))
                  (hit nil))
              (setf hit (or (exploded-pos-qsolver name arg-types res-type pos sub us ks cs k c iv ledger)
                            (progn (charge ledger :dependency (space-n sub))
                                   (when (= 1 (nth-value 1 (dependency us (list ks cs) (space-n sub))))
                                     (let ((ans (synth-one-col sub ops (list (cons k ks) (cons c cs))
                                                               us (seq-of :int) 3 ledger 80000)))
                                       (and ans (make-qsolver :kind :exact :op name :arg-types arg-types
                                                              :res-type res-type :pos pos :answer ans)))))))
              (values hit tid))))))))

(defun non-local-bijection-p (sp ucol out n ledger)
  (and (>= n 12)
       (progn (charge ledger :dependency n) (= 1 (nth-value 1 (dependency ucol (list out) n))))
       (some (lambda (u y) (not (equalp (sort (copy-seq u) #'<) (sort (copy-seq y) #'<)))) ucol out)
       (multiple-value-bind (pos home idx) (explode sp (map 'simple-vector #'length ucol))
         (charge ledger :dependency (space-n pos))
         (< (nth-value 1 (dependency (element-column (reindex home out) idx)
                                     (list (element-column (reindex home ucol) idx))
                                     (space-n pos)))
            1))))

(defun audit-one-dual-chart (name sp ucol cvar scope ledger &optional known-psi)
  (let ((op (find-op name (list (seq-of :int)) nil)))
    (unless (and op (equal (op-res op) (seq-of :int))) (return-from audit-one-dual-chart nil))
    (multiple-value-bind (raw fks spents w tid)
        (run-experiment op sp (list (cons 'u ucol)) :ledger ledger :charge-tag :reorient)
      (declare (ignore fks spents w))
      (let ((vmask (map 'simple-vector (lambda (u y) (and (simple-vector-p y) (= (length u) (length y))))
                        ucol raw)))
        (unless (>= (count t vmask) 12) (return-from audit-one-dual-chart nil))
        (multiple-value-bind (sub back) (subspace sp vmask)
          (let ((us (reindex back ucol)) (ys (reindex back raw)))
            (unless (non-local-bijection-p sub us ys (space-n sub) ledger)
              (return-from audit-one-dual-chart nil))
            (let ((psi (or (and known-psi
                                (multiple-value-bind (got gw) (term-column known-psi sub (list (cons 'c ys)))
                                  (charge ledger :reorient gw) (and (col= got us) known-psi)))
                           (synth-one-col sub (unary-seq-ops scope) (list (cons cvar ys)) us (seq-of :int) 3 ledger)
                           (and (not (op-reflected-p name))
                                (synth-one-col sub scope (list (cons cvar ys)) us (seq-of :int) 4 ledger 400000)))))
              (and psi (values (make-dual-chart :phi name :psi psi) (list psi) tid)))))))))

(defun analogy-probe-maps (op1-inst a-col b-col ledger)
  (let* ((raw-n (length a-col)) (sp (make-space raw-n :name :analogy-exp))
         (raw-c (run-experiment op1-inst sp (list (cons 'a a-col) (cons 'b b-col))
                                :ledger ledger :charge-tag :analogy))
         (keep (coerce (loop for i below raw-n
                             unless (some #'status-p (list (svref a-col i) (svref b-col i) (svref raw-c i)))
                               collect i)
                       'simple-vector))
         (n (length keep)))
    (when (plusp n)
      (let ((all (concatenate 'simple-vector (reindex keep a-col) (reindex keep b-col) (reindex keep raw-c))))
        (charge ledger :analogy (* 3 n))
        (multiple-value-bind (groups nbase) (group-rows (list all) (* 3 n))
          (values (make-space nbase :name :analogy-base)
                  (reindex (group-first-rows groups nbase) all)
                  (subseq groups 0 n) (subseq groups n (* 2 n)) (subseq groups (* 2 n) (* 3 n)) n))))))

(defun verify-homomorphism-fresh-p (f-term op1-inst op2-inst fresh-a fresh-b ledger)
  (let* ((sp (make-space (length fresh-a) :name :analogy-fresh))
         (ab (run-experiment op1-inst sp (list (cons 'a fresh-a) (cons 'b fresh-b)) :ledger ledger :charge-tag :analogy))
         (fa (run-experiment f-term sp (list (cons 'x fresh-a)) :ledger ledger :charge-tag :analogy))
         (fb (run-experiment f-term sp (list (cons 'x fresh-b)) :ledger ledger :charge-tag :analogy))
         (fab (run-experiment f-term sp (list (cons 'x ab)) :ledger ledger :charge-tag :analogy))
         (rhs (run-experiment op2-inst sp (list (cons 'a fa) (cons 'b fb)) :ledger ledger :charge-tag :analogy)))
    (loop for z across ab for fz across fab for r across rhs
          always (or (status-p z) (and (not (status-p fz)) (not (status-p r)) (cell= fz r))))))

(defun check-analogy-pair (ftm xvar op1 op1-inst domain-type codomain-type pair fa fb fz fresh-cols ledger)
  (let ((o2 (car pair)) (o2-inst (cdr pair)) (n (length fa)))
    (unless (and (eq ftm xvar) (equal domain-type codomain-type) (eq op1 o2))
      (let ((rhs (run-experiment o2-inst (make-space n :name :analogy-chk)
                                 (list (cons 'a fa) (cons 'b fb))
                                 :ledger ledger :charge-tag :analogy :persist nil)))
        (when (and (values-only-p rhs) (col= fz rhs)
                   (or (null fresh-cols)
                       (verify-homomorphism-fresh-p ftm op1-inst o2-inst
                                                    (car fresh-cols) (cdr fresh-cols) ledger)))
          (list :term ftm :sexp (term->sexp ftm) :op1 op1 :op2 o2 :verified-p t :rows-checked n))))))

(defun discover-operator-analogies (op1 ops2 domain-type codomain-type pair-cols
                                    &key (grammar '(+ - * < = if length at fold tabulate))
                                      (constants '(0 1 2)) (max-size 4)
                                      fresh-cols (ledger (make-ledger)) (budget 500000))
  (let ((op1-inst (find-op op1 (list domain-type domain-type) nil)))
    (unless op1-inst (return-from discover-operator-analogies nil))
    (multiple-value-bind (base-space base-col map-a map-b map-c n)
        (analogy-probe-maps op1-inst (car pair-cols) (cdr pair-cols) ledger)
      (unless (and base-space (plusp n)) (return-from discover-operator-analogies nil))
      (let* ((xvar (var 'x domain-type))
             (fbank (make-bank base-space (append grammar *library*)
                               :types (remove-duplicates (list domain-type codomain-type :int :bool) :test #'equal)))
             (op2-insts (loop for o2 in ops2 for inst = (find-op o2 (list codomain-type codomain-type) nil)
                              when inst collect (cons o2 inst)))
             (found '()))
        (add-leaf fbank xvar base-col)
        (dolist (c constants) (add-constant fbank c :int))
        (enumerate fbank max-size ledger budget)
        (loop for fc across (bank-all fbank) for fcol = (cls-col fc) and ftm = (cls-term fc)
              when (equal (cls-type fc) codomain-type) when (notany #'status-p fcol)
              unless (every (lambda (v) (cell= v (svref fcol 0))) fcol)
                do (let ((fa (reindex map-a fcol)) (fb (reindex map-b fcol)) (fz (reindex map-c fcol)))
                     (charge ledger :analogy (* 3 n))
                     (dolist (pair op2-insts)
                       (let ((hit (check-analogy-pair ftm xvar op1 op1-inst domain-type codomain-type
                                                      pair fa fb fz fresh-cols ledger)))
                         (if hit (push hit found))))))
        (nreverse found)))))

(defun compute-op-qsolvers (name scope ledger)
  (let* ((*library* scope)
         (op (find-op name (list (seq-of :int) (seq-of :int)) nil)))
    (when (and op (in-scope-p (op-def op)) (equal (op-res op) (seq-of :int)))
      (let ((seqs (exp-seq-pool 8 20261208)) (qlist '()) (tid *none*))
        (dotimes (pos 2 (values (nreverse qlist) (mapcar #'qsolver-answer qlist) tid))
          (multiple-value-bind (qs qtid)
              (exploded-qsolver name (op-args op) (op-res op) pos seqs (append '(+ - * / mod) scope) ledger)
            (when qs (push qs qlist) (setf tid qtid))))))))

(defun ensure-op-qsolvers (name scope)
  (ensure-instance :op-qsolver name scope (lambda (ledger) (compute-op-qsolvers name scope ledger))))

(defun ensure-op-dual-chart (name scope &optional known-psi)
  (ensure-instance
   :op-dual-chart name scope
   (lambda (ledger)
     (let* ((*library* scope)
            (ucol (coerce (append (exp-seq-pool 16 20261208 4) (exp-seq-pool 8 20261209)) 'simple-vector))
            (sp (make-space (length ucol) :name :chart-exp)))
       (audit-one-dual-chart name sp ucol (var 'c (seq-of :int)) scope ledger known-psi)))))

(defun ensure-op-homomorphisms (op1 scope)
  (ensure-instance
   :op-homomorphism op1 scope
   (lambda (ledger)
     (let* ((*library* scope)
            (op (find-op op1 (list (seq-of :int) (seq-of :int)) nil)))
       (when (and op (equal (seq-of :int) (op-res op)))
         (let ((p0 (coerce (exp-seq-pool 18 20261211) 'simple-vector))
               (p1 (coerce (exp-seq-pool 18 20261212) 'simple-vector))
               (f0 (coerce (exp-seq-pool 12 20261213) 'simple-vector))
               (f1 (coerce (exp-seq-pool 12 20261214) 'simple-vector))
               (b-int (loop for nm in scope for io = (find-op nm '(:int :int) nil)
                            when (and io (eq :int (op-res io))) collect nm)))
           (let ((hits (discover-operator-analogies op1 (remove-duplicates (append '(+ - *) b-int))
                                                    (seq-of :int) :int (cons p0 p1)
                                                    :grammar '(length) :constants '() :max-size 2
                                                    :fresh-cols (cons f0 f1) :ledger ledger :budget 25000)))
             (values hits (mapcar (lambda (h) (getf h :term)) hits)))))))))

(setf *op-qsolvers-fn* #'ensure-op-qsolvers
      *op-dual-chart-fn* #'ensure-op-dual-chart
      *op-homomorphisms-fn* #'ensure-op-homomorphisms)

;;; --- Legacy 1-step verb-table aim & label-mode comparison arms (Gate X4; §5.5, §6.1) ---

(defun labels-key (labels)
  (let ((key 0)) (dolist (l labels key) (setf key (+ (* 16 key) l)))))

(defun column-labels (vocabulary column &optional type)
  (mapcar (lambda (word)
            (map 'simple-vector (lambda (cell) (if (status-p cell) +other+ (value-label word cell type))) column))
          (vocabulary-words vocabulary)))

(defun labels-admit-p (vocabulary name argument-labels target-labels)
  (loop for j from 0 below (length (vocabulary-words vocabulary))
        for wanted in target-labels
        for table = (gethash (cons name j) (vocabulary-tables vocabulary))
        always (or (null table)
                   (loop for want across wanted for r from 0
                         always (or (= want +other+)
                                    (logbitp want
                                             (gethash (labels-key (mapcar (lambda (ls) (svref (nth j ls) r))
                                                                          argument-labels))
                                                      table +any-label+)))))))

(defun fast-tables (vocabulary name arity)
  (let ((cached (gethash name (vocabulary-fast vocabulary) :unset)))
    (unless (eq cached :unset) (return-from fast-tables cached))
    (setf (gethash name (vocabulary-fast vocabulary))
          (when (and (<= 1 arity 3) (gethash (cons name 0) (vocabulary-tables vocabulary)))
            (coerce (loop for j below (length (vocabulary-words vocabulary))
                          for out = (make-array (expt 16 arity) :initial-element +any-label+)
                          and table = (gethash (cons name j) (vocabulary-tables vocabulary))
                          do (if table (maphash (lambda (key mask) (setf (svref out key) mask)) table))
                          collect out)
                    'simple-vector)))))

(defun build-aim-reach (from consumers vocabulary wanted n places)
  (let ((reach (make-array (* places 16) :initial-element 0)) (bit 0))
    (loop for (op) in consumers
          when (= 1 (op-arity op)) when (equal from (first (op-args op))) do
            (let ((tables (fast-tables vocabulary (op-name op) 1)))
              (loop for i below places for want = (svref wanted i) and table = (svref tables (floor i n)) do
                (loop for a below 16 when (or (= want +other+) (logbitp want (svref table a)))
                      do (setf (svref reach (+ (* i 16) a))
                               (logior (svref reach (+ (* i 16) a)) (ash 1 bit))))))
            (incf bit))
    reach))

(defun aim-at (consumers vocabulary target type)
  (let ((types '()) (free '()) (masks '()) (work 0))
    (loop for (op . k) in consumers for from = (nth k (op-args op)) do
      (pushnew from types :test #'equal)
      (unless (and vocabulary (= 1 (op-arity op)) (fast-tables vocabulary (op-name op) 1))
        (pushnew from free :test #'equal)))
    (when vocabulary
      (multiple-value-bind (wanted spent) (column-signature vocabulary target type)
        (setf work spent)
        (loop for from in types unless (member from free :test #'equal) do
          (push (cons from (build-aim-reach from consumers vocabulary wanted (length target) (length wanted)))
                masks))))
    (values (make-aim :types types :free free :masks masks) work)))

(defun aim-view (aim vocabulary op)
  (let ((type (op-res op)))
    (cond ((not (member type (aim-types aim) :test #'equal)) :put-off)
          ((or (null vocabulary) (member type (aim-free aim) :test #'equal)) :keep)
          (t (let ((tables (fast-tables vocabulary (op-name op) (op-arity op)))
                   (reach (cdr (assoc type (aim-masks aim) :test #'equal))))
               (if (and tables reach) (cons tables reach) :keep))))))

(defun expand-reach-bits (seen reach base)
  (declare (type fixnum seen base) (type simple-vector reach))
  (let ((some 0))
    (map-set-bits seen (lambda (b) (setf some (logior some (svref reach (+ base b))))))
    some))

(defun labels-reach-p (view signatures n)
  (declare (type fixnum n) (optimize (speed 2)))
  (let ((tables (car view)) (reach (cdr view)) (live -1) (i 0))
    (declare (type simple-vector tables reach) (type fixnum i))
    (dotimes (j (length tables) (values t i))
      (let ((table (svref tables j)))
        (declare (type simple-vector table))
        (dotimes (r n)
          (let ((key 0))
            (declare (type fixnum key))
            (dolist (s signatures)
              (setf key (+ (* 16 key) (the fixnum (svref (the simple-vector s) i)))))
            (let ((seen (svref table key)))
              (declare (type fixnum seen))
              (unless (= seen +any-label+)
                (setf live (logand live (expand-reach-bits seen reach (* i 16))))
                (if (eql live 0) (return-from labels-reach-p (values nil (1+ i)))))))
          (incf i))))))

(defun word-label-vec-on-pool (word tp col)
  (cond ((eq tp :bool) (map 'simple-vector (lambda (b) (if b 1 0)) col))
        ((plusp (length col)) (kw-build-atom-col word col tp nil))))

(defun record-verb-obs (tables j gv op ks rk places out)
  (when (and (svref gv rk) (every (lambda (k) (svref gv k)) ks))
    (let ((out-lab (aref (svref gv rk) out))
          (alabs (mapcar (lambda (k pl) (aref (svref gv k) pl)) ks places)))
      (when (and (< out-lab +other+) (every (lambda (l) (< l +other+)) alabs))
        (let ((tbl (or (gethash (cons (op-name op) j) tables)
                       (setf (gethash (cons (op-name op) j) tables) (make-hash-table))))
              (key (labels-key alabs)))
          (setf (gethash key tbl) (logior (gethash key tbl 0) (ash 1 out-lab))))))))

(defun build-1step-verb-tables (words vb)
  (let* ((tables (make-hash-table :test 'equal))
         (tvec (vb-types vb)) (fpools (vb-full-pools vb))
         (fvecs (map 'simple-vector (lambda (tp) (or (cdr (assoc tp fpools :test #'equal)) #())) tvec)))
    (loop for w in words for j from 0
          for gv = (map 'simple-vector (lambda (tp col) (word-label-vec-on-pool w tp col)) tvec fvecs) do
            (loop for (op ks rk places out) in (vb-obs vb) do
              (record-verb-obs tables j gv op ks rk places out)))
    tables))

(setf *build-verb-tables-fn* #'build-1step-verb-tables)

(defstruct leaf-label-cache
  target-labels
  (signatures (make-hash-table :test 'eq))
  (signature-ids (make-hash-table :test 'equalp))
  (signature-labels (make-hash-table))
  (decided (make-hash-table :test 'equal))
  (labelled (make-array 256 :initial-element nil))
  (reads 0 :type fixnum))

(defun charge-leaf-reads (lc ledger &optional (least 1))
  (when (>= (leaf-label-cache-reads lc) least)
    (charge ledger :label (leaf-label-cache-reads lc))
    (setf (leaf-label-cache-reads lc) 0)))

(defun leaf-class-signature (lc c n ledger)
  (or (gethash c (leaf-label-cache-signatures lc))
      (let ((labels (column-labels *vocabulary* (cls-col c))))
        (charge ledger :label (* n (length labels)))
        (setf (gethash c (leaf-label-cache-signatures lc))
              (or (gethash labels (leaf-label-cache-signature-ids lc))
                  (let ((id (hash-table-count (leaf-label-cache-signature-ids lc))))
                    (setf (gethash id (leaf-label-cache-signature-labels lc)) labels
                          (gethash labels (leaf-label-cache-signature-ids lc)) id)))))))

(defun leaf-cand-admitted-p (lc op args n ledger)
  (let ((key (cons (op-name op) (mapcar (lambda (a) (leaf-class-signature lc a n ledger)) args))))
    (charge ledger :label 1)
    (multiple-value-bind (answer known) (gethash key (leaf-label-cache-decided lc))
      (if known
          answer
          (setf (gethash key (leaf-label-cache-decided lc))
                (labels-admit-p *vocabulary* (op-name op)
                                (mapcar (lambda (id) (gethash id (leaf-label-cache-signature-labels lc)))
                                        (rest key))
                                (leaf-label-cache-target-labels lc)))))))

(defun leaf-class-labels (lc c)
  (let ((id (cls-id c)) (vec (leaf-label-cache-labelled lc)))
    (when (>= id (length vec))
      (setf vec (replace (make-array (* 2 (1+ id)) :initial-element nil) vec)
            (leaf-label-cache-labelled lc) vec))
    (or (svref vec id)
        (multiple-value-bind (signature work) (column-signature *vocabulary* (cls-col c) (cls-type c))
          (incf (leaf-label-cache-reads lc) work)
          (setf (svref vec id) signature)))))

(defun make-aim-defer-fn (p bank lc level target type ledger)
  (let* ((vocabulary (and (eq *defer-mode* :labels) *vocabulary*))
         (aim (multiple-value-bind (aim work) (aim-at (consumers bank level type) vocabulary target type)
                (incf (leaf-label-cache-reads lc) work) aim))
         (n (problem-n p)) (last nil) (view nil))
    (lambda (op args)
      (unless (eq op last) (setf last op view (aim-view aim vocabulary op)))
      (let ((rank (+ (path-scope-rank p op)
                     (case view
                       (:keep 0)
                       (:put-off (if vocabulary 2 1))
                       (t (multiple-value-bind (reach count)
                              (labels-reach-p view (mapcar (lambda (a) (leaf-class-labels lc a)) args) n)
                            (incf (leaf-label-cache-reads lc) count)
                            (if reach 0 1)))))))
        (if (plusp rank) (incf (first (kernel-defer-counts *kernel*))))
        (charge-leaf-reads lc ledger 1024)
        rank))))

(setf *leaf-label-hooks*
      (list :make #'make-leaf-label-cache
            :charge #'charge-leaf-reads
            :admit #'leaf-cand-admitted-p
            :target (lambda (lc target)
                      (unless (leaf-label-cache-target-labels lc)
                        (setf (leaf-label-cache-target-labels lc) (column-labels *vocabulary* target))))
            :defer #'make-aim-defer-fn))

;;; --- Isolated 1-parameter (:SEQ :INT) quotient clique-join harness (§6.1, §6.3 #4) ---

(defun prefix-trunc-col (col lengths)
  (let* ((n (length lengths)) (out (make-array n)))
    (dotimes (r n out)
      (let ((v (svref col r)) (len (svref lengths r)))
        (unless (and (simple-vector-p v) (>= (length v) len))
          (return-from prefix-trunc-col nil))
        (setf (svref out r) (if (= (length v) len) v (subseq v 0 len)))))))

(defun zero-vec-col-p (col)
  (every (lambda (v) (and (simple-vector-p v) (every #'zerop v))) col))

(defun eval-qsolver-col (ans kcol target n ledger)
  (let ((out (make-array n)) (*spent* 0) (*fuel* 0))
    (dotimes (r n (progn (charge ledger :inverse *spent*) out))
      (setf *fuel* (+ *spent* *cell-fuel*))
      (let ((v (ev ans (list (cons 'k (svref kcol r)) (cons 'c (svref target r))))))
        (when (or (status-p v) (not (simple-vector-p v)))
          (charge ledger :inverse *spent*)
          (return nil))
        (setf (svref out r) v)))))

(defun verify-clique-pair (op-name pos u-cls k-cls target n ledger)
  (let ((op (find-op op-name (list (seq-of :int) (seq-of :int)) nil))
        (lcls (if (= pos 0) u-cls k-cls))
        (rcls (if (= pos 0) k-cls u-cls)))
    (when op
      (let ((buf (make-array n)))
        (multiple-value-bind (h any ex)
            (apply-op-column op (list (cls-col lcls) (cls-col rcls)) buf n)
          (declare (ignore h))
          (charge ledger :compare (+ n ex))
          (when (and any (col= buf target))
            (cons (app-op op (list (cls-term lcls) (cls-term rcls)))
                  (* (max 1 (cls-id u-cls)) (max 1 (cls-id k-cls))))))))))

(defun term-app-count (tm)
  (if (eq :app (term-kind tm))
      (1+ (reduce #'+ (term-args tm) :key #'term-app-count :initial-value 0))
      0))

(defun make-clique-bank (space leaf skip)
  (let* ((*grammar* '()) (*constants* '())
         (bank (ensure-bank (%make-problem :space space :type (seq-of :int) :leaves (list leaf)))))
    (setf (bank-skip-op bank) skip
          (bank-skip-candidate bank)
          (lambda (op args)
            (declare (ignore op))
            (> (1+ (reduce #'+ args :key (lambda (c) (term-app-count (cls-term c))) :initial-value 0)) 3))
          (bank-on-collision bank)
          (lambda (old op args)
            (let ((new-tm (app-op op (mapcar #'cls-term args))))
              (when (and (= (term-size new-tm) (round (cls-size old)))
                         (< (term-app-count new-tm) (term-app-count (cls-term old))))
                (setf (cls-term old) new-tm)))
            nil))
    bank))

(defun cached-qsolver-col (qs kcls wpre-cache target t-lens n ledger)
  (let ((key (cons qs kcls)))
    (multiple-value-bind (val present) (gethash key wpre-cache)
      (if present
          val
          (setf (gethash key wpre-cache)
                (and (equal (seq-of :int) (cls-type kcls))
                     (or (eq :exact (qsolver-kind qs))
                         (and (not (zero-vec-col-p (cls-col kcls)))
                              (every (lambda (kv tl) (and (simple-vector-p kv) (>= (length kv) tl)))
                                     (cls-col kcls) t-lens)))
                     (let ((wcol (eval-qsolver-col (qsolver-answer qs) (cls-col kcls) target n ledger)))
                       (and wcol (or (eq :exact (qsolver-kind qs)) (not (zero-vec-col-p wcol))) wcol))))))))

(defun try-clique-entry (qs entry wcol kcls new-k-p from-u target n ledger)
  (let ((ucls (cdr entry)))
    (when (and (or new-k-p (>= (cls-id ucls) from-u)) (col= (car entry) wcol))
      (verify-clique-pair (qsolver-op qs) (qsolver-pos qs) ucls kcls target n ledger))))

(defun join-clique-qsolver (qs u-bank u-pre from-u k-bank from-k wpre-cache target t-lens n ledger stop-at hits)
  (loop for j below (bank-size k-bank) while (< (ledger-total ledger) stop-at)
        for kcls = (aref (bank-all k-bank) j)
        for wcol = (cached-qsolver-col qs kcls wpre-cache target t-lens n ledger)
        for entries = (and wcol (if (eq :exact (qsolver-kind qs))
                                    (let ((u (lookup u-bank wcol (seq-of :int)))) (if u (list (cons wcol u))))
                                    (gethash (col-hash wcol) u-pre)))
        do (loop for entry in entries
                 for cand = (try-clique-entry qs entry wcol kcls (>= j from-k) from-u target n ledger)
                 when cand do (push cand hits)))
  hits)

(defun index-clique-prefixes (bank from table t-lens)
  (loop for i from from below (bank-size bank)
        for cls = (aref (bank-all bank) i)
        when (equal (seq-of :int) (cls-type cls)) unless (zero-vec-col-p (cls-col cls))
          do (let ((pre (prefix-trunc-col (cls-col cls) t-lens)))
               (if pre (push (cons pre cls) (gethash (col-hash pre) table)))))
  (bank-size bank))

(defun offer-best-clique-hit (p hits n-qsolvers)
  (let* ((sorted (sort (remove-duplicates hits :test #'eq :key #'car)
                       (lambda (a b)
                         (let ((sa (term-size (car a))) (sb (term-size (car b))))
                           (if (= sa sb) (< (cdr a) (cdr b)) (< sa sb))))))
         (best-hit (first sorted)) (best (car best-hit)) (min-s (term-size best)))
    (loop for (alt) in (and (search-alternates *search*) (rest sorted))
          when (= (term-size alt) min-s)
            do (pushnew alt (gethash best (search-alternates *search*))))
    (offer p best :alternatives (* (max 1 n-qsolvers) (cdr best-hit)))))

(defun order-qsolvers-by-analogies (qsolvers)
  (if (not *use-symmetry*)
      qsolvers
      (let ((analogies (sym-catalog-analogies (scope-sym-catalog))))
        (if (null analogies)
            qsolvers
            (stable-sort (copy-list qsolvers) #'>
                         :key (lambda (qs) (count (qsolver-op qs) analogies :key (lambda (a) (getf a :op1)))))))))

(defun clique-ready-p (p main-bank sz)
  (let ((lr (leaf-route-of p)))
    (or (null lr) (eq :exhausted (route-status lr))
        (and (or (>= (bank-done main-bank) 4)
                 (and (>= (bank-done main-bank) 3) (> (problem-spent p) 6000000)))
             (> (effective-route-cost p lr) 2000000)
             (or (< sz 4) (> (problem-spent p) 15000000))))))

(defun clique-route (p)
  (let* ((main-bank (ensure-bank p)) (space (problem-space p)) (n (problem-n p))
         (target (problem-target p)) (t-lens (map 'simple-vector #'length target))
         (leaves (problem-leaves p))
         (b0 nil) (b1 nil) (pre0 (make-hash-table)) (pre1 (make-hash-table))
         (wpre-cache (make-hash-table :test 'equal))
         (idx0 0) (idx1 0) (sz 1) (max-sz 5))
    (make-route
     :name :law
     :cost (lambda ()
             (cond ((> sz max-sz) most-positive-fixnum)
                   ((clique-ready-p p main-bank sz) (* n (expt 15 (min 4 sz))))
                   (t (defer-behind-leaf-cost p))))
     :bound (lambda () (if (> sz max-sz) most-positive-fixnum (+ 1 (* 2 (max 2 sz)))))
     :step
     (lambda (budget)
       (block step
         (let* ((ledger (search-ledger *search*)) (stop-at (+ (ledger-total ledger) budget))
                (qsolvers (order-qsolvers-by-analogies
                           (remove-if-not (lambda (qs) (equal (qsolver-res-type qs) (seq-of :int)))
                                          (scope-qsolvers)))))
           (when (or (null qsolvers) (<= budget 0) (> sz max-sz) (not (active-p p))
                     (not (clique-ready-p p main-bank sz)))
             (return-from step :exhausted))
           (unless b0
             (let ((skip (lambda (op size) (and (> size max-sz) (not (equal (op-res op) (seq-of :int)))))))
               (setf b0 (make-clique-bank space (first leaves) skip)
                     b1 (make-clique-bank space (second leaves) skip))))
           (incf sz)
           (let ((ebud (if (< sz 5) budget (max 0 (- budget (min 2000000 (floor budget 8)))))))
             (enumerate b0 sz ledger (floor ebud 2))
             (enumerate b1 sz ledger (- ebud (floor ebud 2))))
           (let ((prev0 idx0) (prev1 idx1) (hits '()))
             (setf idx0 (index-clique-prefixes b0 idx0 pre0 t-lens)
                   idx1 (index-clique-prefixes b1 idx1 pre1 t-lens))
             (loop for qs in qsolvers
                   when (< (ledger-total ledger) stop-at)
                   when (or (zerop (qsolver-pos qs))
                            (not (find (qsolver-op qs) qsolvers
                                       :key (lambda (q) (and (zerop (qsolver-pos q)) (qsolver-op q))))))
                     do (setf hits (join-clique-qsolver qs b0 pre0 prev0 b1 prev1 wpre-cache target t-lens n ledger stop-at hits)
                              hits (join-clique-qsolver qs b1 pre1 prev1 b0 prev0 wpre-cache target t-lens n ledger stop-at hits)))
             (unless hits (return-from step (if (> sz max-sz) :exhausted :working)))
             (offer-best-clique-hit p hits (length qsolvers))
             :exhausted)))))))

(setf *clique-route-fn* #'clique-route)

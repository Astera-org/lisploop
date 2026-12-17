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

(in-package #:lisploop2)

;;; Persistent, data-driven discovery (plan_v2c §7.5).
;;;
;;; The runner supplies cases, never an operator list or solution. Only
;;; serializable data live in AGENDA. The VM, cached probes and immutable
;;; case vectors live in the process. A checkpoint is between paid jobs.
;;; A name in the solution archive need not have earned a place in search.

(defvar *learn-productions* nil
  "Offer the syntax of earlier solutions as a paid policy on composition.")
(declaim (ftype function propose-productions compile-solution-history))

(defstruct learning-case task oracle checks)
(defstruct ticket kind payload priority created)
(defstruct agenda
  (version 1) identity seed
  ;; NIL for the open agenda. A staged run drains all outstanding
  ;; questions between the initial tasks and the finite second pass.
  stage
  (steps 0) (wall 0d0) (cpu 0d0) (ledger (make-ledger)) (jobs nil)
  (catalog-size 0) (unseen nil) (pending nil) (attempts nil)
  (revision 0) (expansion 0) (coverage #()) (counterexamples nil)
  (serial 0) (entries nil) (solutions nil) (active nil) (composed nil) (utility nil)
  (policy nil) (vocab nil) (grammar-through nil) (inverses nil) (equations nil) (domains nil)
  (factors nil) (lifted nil) (orientations nil)
  (epoch 0) (trials 0) (campaign nil) (model-price nil) (guard-trials nil) (guard-prices nil)
  (module-price nil) (catalog-complete nil)
  (last-cohort 0) (statistics nil) (round 0) (exposures nil) (model-prefix nil) (retries nil))

(defstruct workshop
  state cases validation (vocabulary nil) (productions nil)
  (case-budget 5000000) (trial-budget 1000000) (panel-size 24) (batch-size 24))

(defun agenda-prng (a &optional (offset 0))
  ;; Every decision uses the checkpointed index. No dependence on draws
  ;; by earlier search jobs, time, task labels or Lisp's global RNG.
  (sb-ext:seed-random-state (mod (+ (agenda-seed a) (* 104729 offset)) #x100000000)))

(defun agenda-permutation (n state &optional (offset 0))
  (let ((v (iota-vector n)))
    (loop for i downfrom (1- n) above 0 do (rotatef (svref v i) (svref v (random (1+ i) state))))
    (map 'list (lambda (i) (+ i offset)) v)))

(defun enqueue-discovery (a kind priority &optional payload)
  (unless (some (lambda (j) (and (eq kind (ticket-kind j)) (equal payload (ticket-payload j))))
                (agenda-jobs a))
    (push (make-ticket :kind kind :payload payload :created (agenda-steps a) :priority priority)
          (agenda-jobs a))))

(defun choose-discovery (a)
  "Prefer open questions made relevant by a new solution. Increase the
priority of older questions to prevent an endless stream of discoveries
from starving the original tasks. Break ties in order of insertion."
  (let ((best nil) (score nil))
    (dolist (job (agenda-jobs a))
      (let ((s (+ (ticket-priority job) (floor (- (agenda-steps a) (ticket-created job)) 4))))
        (when (or (null best) (>= s score)) (setf best job score s))))
    (setf (agenda-jobs a) (delete best (agenda-jobs a)))
    best))

(defun initial-agenda (seed identity catalog-size total)
  (assert (<= 1 catalog-size total))
  (let* ((a (make-agenda :identity identity :seed seed :catalog-size catalog-size
                         :coverage (make-array total :initial-element nil)))
         (state (agenda-prng a)))
    (dolist (id (agenda-permutation catalog-size state))
      (enqueue-discovery a :solve 100 (list id 0 :plain)))
    (setf (agenda-unseen a) (agenda-permutation (- total catalog-size) state catalog-size))
    a))

(defun panel-offset (shop width)
  (mod (* (workshop-panel-size shop) (agenda-epoch (workshop-state shop))) width))

(defun rotate-panel (items offset)
  (append (nthcdr offset items) (subseq items 0 offset)))

(defun workshop-panel (shop &optional (purpose :modules))
  "Keep validation roles disjoint across epochs. Use the whole module
block for admission. Rotate the partition used to check retirements."
  (let* ((a (workshop-state shop)) (v (workshop-validation shop))
         (order (agenda-permutation (length v) (agenda-prng a 5000)))
         (width (floor (length v) 3)) (size (workshop-panel-size shop))
         (block (ecase purpose (:modules 0) (:guards 1) ((:model :deployment) 2)))
         (start (* width block)) (ids (subseq order start (+ start width)))
         (rotated (rotate-panel ids (panel-offset shop width))))
    (assert (<= 1 size width))
    (loop for id in (if (member purpose '(:guards :deployment)) ids rotated)
          repeat (case purpose (:model size) (t width))
          collect (aref v id))))

(defun archive-entry (name)
  (or (gethash name (kernel-library-entries *kernel*)) (error "Missing archive definition ~a" name)))

(defun archive-names (a)
  (mapcar (lambda (form) (getf form :name)) (agenda-entries a)))

(defun dictionary-scope (a names)
  "Preserve the original topological order, including all dependencies."
  (let ((closure (remove-duplicates (append names (loop for nm in names append (entry-deps (archive-entry nm)))))))
    (loop for nm in (archive-names a) when (member nm closure) collect nm)))

(defun dictionary-minus (names omit)
  "Remove the whole reverse dependency cone, never a dangling caller."
  (let* ((imports (compiled-imports))
         (*library* (remove omit names))
         (*library-interface*
           (if (assoc omit imports)
               (make-library-interface :owner *kernel* :generation (kernel-generation *kernel*)
                                       :definitions (remove omit imports :key #'car))
               *library-interface*)))
    (active-library)))

(defun deployed-names (a)
  (dictionary-scope a (append (agenda-active a) (agenda-composed a))))

(defun deployed-policy (a &optional productions)
  (make-scope-policy :general (agenda-active a) :witnesses (agenda-composed a) :productions productions))

(defun register-proposal (a entry)
  "Give an immutable ordinal to a definition, separate from the task's
external label. Mutations of guards do not change the denotation."
  (let* ((names (archive-names a)) (*library* names)
         (same (find-if (lambda (form)
                          (and (equal (getf form :params) (entry-params entry))
                               (equalp (getf form :program) (entry-program entry))
                               (equal (getf form :returns) (entry-returns entry))))
                        (agenda-entries a))))
    (if same
        (values (getf same :name) nil)
        (progn
          ;; A fresh agenda may run in a fork containing earlier names.
          ;; Never replace one of its caller's definitions.
          (setf (entry-name entry)
                (loop for n = (incf (agenda-serial a))
                      for name = (intern (format nil "DISC~5,'0d" n) '#:lisploop2)
                      unless (gethash name (kernel-opdefs *kernel*)) return name))
          (define-entry entry)
          (setf (agenda-entries a) (nconc (agenda-entries a) (list (entry-form entry))))
          (values (entry-name entry) t)))))

(defun archive-program (a id)
  (let ((name (cdr (assoc id (agenda-solutions a)))))
    (and name (library-entry-ast name))))

(defun archive-instances (shop ids)
  (let ((a (workshop-state shop)))
    (loop for id in ids for c = (aref (workshop-cases shop) id)
          for program = (archive-program a id) when program
            collect (accepted-instance :task (learning-case-task c) :program program
                                       :checks (append (learning-case-oracle c) (learning-case-checks c))))))

(defun archive-scope (a instances &optional names)
  (dictionary-scope a (append names (loop for i in instances append
                                    (intersection (archive-names a) (term-operators (instance-program i)))))))

(defun archive-options (shop ids ledger &key (mode :wider))
  "Rebuild the compression frontier from accepted solutions on the given
cases. No program search and no use of the validation panel. The current
kernel must contain this workshop's definitions and task variables."
  (let* ((instances (archive-instances shop (remove-duplicates ids :from-end t)))
         (*library* (archive-scope (workshop-state shop) instances)))
    (dolist (i instances)
      (unless (matches-instance-p (instance-program i) i ledger)
        (error "Archived program fails its training rows for case ~a" (task-name (instance-task i)))))
    (compressed-options instances ledger ledger mode)))

(defun policy-alist (policy)
  (loop for k being the hash-keys in policy using (hash-value v) collect (cons k v)))

(defun load-agenda-policy (pairs)
  (let ((table (kernel-route-policy *kernel*)))
    (clrhash table)
    (dolist (kv pairs) (setf (gethash (car kv) table) (cdr kv)))))

(defun agenda-price-cases (cases budget ledger &optional incumbent)
  ;; A validation trial sees only the given rows. The untouched checks
  ;; enter only after the kernel has either accepted a program or failed.
  (let ((*record* nil) (*use-problem-memo* :task))
    (validation-panel cases budget ledger incumbent)))

(defun trial-summary (trials)
  (list :right (count :checked trials :key #'car) :wrong (count :wrong trials :key #'car)
        :skipped (count :skipped trials :key #'car)
        :search (reduce #'+ trials :key #'cdr :initial-value 0)))

(defun acceptable-trials-p (new old)
  (and (= (length new) (length old)) (utility-improves-p new old)))

(defun agenda-stage-budget (shop level)
  ;; Increase resources for unsolved questions without granting a solved
  ;; problem another budget. A high ceiling bounds single-job latency.
  (min 250000000 (* (workshop-case-budget shop) (expt 4 level))))

(defun agenda-cases (shop ids)
  (loop for i in ids collect (aref (workshop-cases shop) i)))

(defun acquisition-version (a mode)
  (ecase mode
    (:plain 0)
    (:active (agenda-revision a))
    ((:explore :roots) (cons (agenda-revision a) (agenda-expansion a)))
    (:used (list (agenda-revision a) (agenda-expansion a) (length (agenda-solutions a))))))

(defun remember-attempt (a id mode budget)
  (let* ((versions (svref (agenda-coverage a) id))
         (tried (list mode (acquisition-version a mode) budget (length (cdr (assoc id (agenda-counterexamples a)))))))
    (setf (svref (agenda-coverage a) id)
          (cons tried (remove mode versions :key #'first))))
  (let ((p (assoc id (agenda-attempts a))))
    (if p (incf (cdr p)) (push (cons id 1) (agenda-attempts a)))))

(defun untried-mode (a id modes budget)
  ;; This is a record of jobs already paid for, never a proof of
  ;; exhaustion. A changed model or a larger allowance reopens the root.
  (loop for mode in modes
        for last = (assoc mode (svref (agenda-coverage a) id))
        unless (and last (equal (second last) (acquisition-version a mode)) (>= (third last) budget)
                    (eql (fourth last) (length (cdr (assoc id (agenda-counterexamples a))))))
          return mode))

(defun remember-counterexamples (a id case examples)
  ;; Positions refer exclusively to that case's independent oracle, never
  ;; to judging data. The case itself and the initial given rows are immutable.
  (let ((ids (loop for r in examples collect (or (position r (learning-case-oracle case))
                                                   (error "Example is not from the oracle")))))
    (when ids
      (let ((prior (assoc id (agenda-counterexamples a))))
        (if prior (setf (cdr prior) (remove-duplicates (append (cdr prior) ids) :from-end t))
            (push (cons id (copy-list ids)) (agenda-counterexamples a)))))
    ids))

(defun acquisition-task (a id case)
  (let ((task (copy-task (learning-case-task case))))
    (setf (task-rows task)
          (append (task-rows task)
                  (loop for i in (cdr (assoc id (agenda-counterexamples a)))
                        collect (nth i (learning-case-oracle case)))))
    task))

(defun nominate (a name)
  (unless (or (member name (agenda-active a)) (member name (agenda-pending a)))
    (incf (agenda-expansion a))
    (push name (agenda-pending a))))

(declaim (ftype function restore-equation))

(defvar *acquisition-policy* :standard)

(defun acquisition-witnesses (a regime ledger)
  "Two subgrammars of the immutable archive. Neither depends on a task
name, its position in the curriculum or a proposed definition's origin."
  (case regime
    (:roots
     (charge ledger :dependency (length (agenda-entries a)))
     (loop for nm in (archive-names a) unless (entry-deps (archive-entry nm)) collect nm))
    (:used
     (let ((seen (make-hash-table)))
       (loop for (nil . name) in (agenda-solutions a)
             for deps = (entry-deps (archive-entry name)) do
         (charge ledger :dependency (1+ (length deps)))
         (dolist (ref deps) (setf (gethash ref seen) t)))
       (charge ledger :dependency (length (agenda-entries a)))
       (loop for nm in (archive-names a) when (gethash nm seen) collect nm)))
    (t :archive)))

(defun attempt-case (shop task oracle regime budget ledger &optional (witnesses :archive))
  "Run a trial without mutating agenda coverage, nominations or the archive.
Only exploration can choose a provisional subgrammar. Its operations must
separately earn their place in the deployed dictionary."
  (let* ((a (workshop-state shop))
         (plain (eq regime :plain)) (provisional (member regime '(:explore :roots :used)))
         (general (when provisional
                    (dictionary-scope a (append (agenda-active a) (agenda-pending a)
                                                (mapcar #'car (agenda-factors a))))))
         ;; An experiment over the whole archive is permitted only during
         ;; acquisition. Its answer must be checked and nominated as usual.
         (*library* (cond (plain nil) (provisional (archive-names a)) (t (deployed-names a))))
         (*scope-policy* (cond (plain nil)
                               (provisional (make-scope-policy
                                             :general general
                                             :witnesses (if (eq witnesses :archive) *library* witnesses)))
                               (t (deployed-policy a (workshop-productions shop)))))
         (*vocabulary* (unless (or plain provisional) (workshop-vocabulary shop)))
         (*use-wake* (and *vocabulary* t))
         (*use-scope-guards* (not (or plain provisional)))
         (*use-route-policy* *use-scope-guards*) (*use-scope-order* *use-scope-guards*)
         (*use-problem-memo* :task)
         (*solvers* (unless plain *solvers*)) (*law-solvers* (unless plain *law-solvers*))
         (*use-laws* (and (not plain) *use-laws*))
         (*use-clique-cuts* (and (not plain) *use-clique-cuts*))
         (*use-dual-charts* (and (not plain) *use-dual-charts*))
         (*call-contexts* (unless plain *call-contexts*))
         (*function-laws* (unless plain
                            (append (and provisional (mapcar #'restore-equation (agenda-lifted a)))
                                    *function-laws*))))
    (solve-with-counterexamples task oracle :ledger ledger :budget budget)))

(defun learn-case (shop id stage regime ledger)
  (let* ((a (workshop-state shop)) (c (aref (workshop-cases shop) id))
         (task (acquisition-task a id c)) (budget (agenda-stage-budget shop stage))
         (*record* (make-record))
         (result (attempt-case shop task (learning-case-oracle c) regime budget ledger
                               (acquisition-witnesses a regime ledger)))
         (status (refinement-status result)) (out (refinement-outcome result))
         (program (and (eq status :consistent) (outcome-program out)))
         (name nil))
    (remember-attempt a id regime budget)
    (charge ledger :record (record-work *record*))
    (when program
      (if (check-sample program task (learning-case-checks c) ledger)
          (setf status :failed-check)
          (let ((entry (entry-from-task task program :work (refinement-work result)
                                       :evidence (outcome-evidence (refinement-outcome result)))))
            (setf name (register-proposal a entry))
            (push (cons id name) (agenda-solutions a))
            (nominate a name))))
    (list :status status :learned name :regime regime :given (length (task-rows task))
          :winner (and out (outcome-winner out)) :witnesses (and out (outcome-witnesses out))
          :rounds (refinement-rounds result)
          :added (remember-counterexamples a id c (refinement-examples result))
          :conflicts (length (record-conflicts *record*))
          :steps (length (record-steps *record*)) :budget budget)))


;;; Probability matching over observed wins per paid cap. These counts
;;; choose acquisition work only. A rollout sees one result, including
;;; the ordinary admission check. No transfer outcome enters the state.
(defparameter *acquisition-modes* '(:roots :used :explore :active :plain))

(defun acquisition-options (a id budget)
  (loop for mode in *acquisition-modes*
        when (untried-mode a id (list mode) budget) collect mode))

(defun exposure-row (a mode budget)
  (let ((key (cons mode budget)))
    (or (assoc key (agenda-exposures a) :test #'equal)
        (car (push (list key 0 0) (agenda-exposures a))))))

(defun sample-rate (row state ledger)
  ;; Gamma(hits+1, rate=1+work/cap), using independent exponentials.
  (destructuring-bind ((mode . cap) hits work) row
    (declare (ignore mode))
    (charge ledger :estimate (+ 3 (* 3 (1+ hits))))
    (/ (loop repeat (1+ hits) sum (- (log (- 1d0 (random 1d0 state)))))
       (+ 1d0 (/ work cap)))))

(defun choose-acquisition (a id modes budget ledger)
  (let ((state (agenda-prng a (+ 80000 (agenda-steps a)))))
    (charge ledger :estimate (length modes))
    (ecase *acquisition-policy*
      (:roots
       (or (find-if-not (lambda (key) (assoc key (svref (agenda-coverage a) id))) modes)
           (nth (mod (cdr (assoc id (agenda-attempts a))) (length modes)) modes)))
      (:adaptive
       (let ((best nil) (rate -1d0))
         (dolist (mode modes best)
           (let ((score (sample-rate (exposure-row a mode budget) state ledger)))
             (when (> score rate) (setf best mode rate score)))))))))

(defun schedule-acquisition (shop id stage ledger)
  (let* ((a (workshop-state shop)) (budget (agenda-stage-budget shop stage))
         (modes (acquisition-options a id budget))
         (mode (or (and modes (choose-acquisition a id modes budget ledger))
                   (error "No eligible search for acquisition ticket ~d" id)))
         (row (exposure-row a mode budget))
         (details (learn-case shop id stage mode ledger)))
    (incf (third row) (ledger-total ledger))
    (when (eq :consistent (getf details :status)) (incf (second row)))
    (append details (list :options modes :exposure (copy-list row)))))

;;; A campaign is one paired comparison on a fixed panel. Trials are
;;; individual tickets so an interruption need never discard a cohort.
;;; Nominations can continue during the campaign but do not enter it.
(defstruct campaign base baseline scope full todo stage candidates cohort changed channel revisit prices columns)

(defvar *use-nomination-support* nil
  "Shortlist additions by realized reuse before pricing removals. This
affects discovery order only. No entry earns admission from a use count.")

(defvar *joint-dictionary* nil
  "Price each addition and removal simultaneously in both searches.
The witness grammar still requires ground applications.")

(defvar *nominate-solutions* nil
  "When enabled, offer the calls made together by each checked solution
as an addition. The function takes the groups in panel order. Use
IDENTITY outside the controls. Every addition still needs ablation.")

(defvar *composition-only* nil
  "Restrict dictionary growth to the compositional proposal grammar.")

(defvar *placement-order* nil
  "Offer additions to the two search spaces separately, then test each
operation in the combined model. A pair is (general witnesses).")

(defun scope-members (a batch scope)
  (if (eq (campaign-channel batch) :paired)
      (dictionary-scope a (append (first scope) (second scope)))
      scope))

(defun campaign-views (a batch names)
  (ecase (campaign-channel batch)
    (:general (list names (agenda-composed a)))
    (:witness (list (agenda-active a) names))
    (:both (list names names))
    (:paired names)))

(defvar *share-validation-prices* t)

(defvar *fixed-module-panel* nil
  "Only for a run whose identity binds the code, settings and immutable
data. Keep one complete passive price between module campaigns.")

(defun campaign-column (batch role names n ledger)
  ;; A batch has immutable definitions and exactly one ordered panel.
  ;; The final key (actual allowance) is looked up in VALIDATION-TRIAL.
  (let* ((key (cons role names))
         (saved (assoc key (campaign-columns batch) :test #'equal))
         (column (or (cdr saved) (make-array n :initial-element nil))))
    (charge ledger :comparison (+ (length key) (length (campaign-columns batch))))
    (unless saved (push (cons key column) (campaign-columns batch)))
    (cons role column)))

(defun share-view-prices-p (&key receipts)
  ;; A prior over all names couples both views. Only the passive
  ;; admission panel can replay checked calls for observers. A
  ;; checked price without calls must be measured again for them.
  (and *share-validation-prices* (staged-search-p) (not *price-by-names*)
       (or receipts (not *validation-uses*))))

(defun view-prices (batch witness general n ledger)
  ;; Relations, nested questions and input composition can bring names
  ;; from the first grammar into the second. In those cases only the
  ;; first grammar is independent, even at identical second allowances.
  (cons (campaign-column batch :witness witness n ledger)
        (unless (indirect-witnesses-p)
          (list (campaign-column batch :general general n ledger)))))

(defun candidate-trials (shop names ledger &optional incumbent)
  ;; The panel, immutable definitions and any fixed view stay the same
  ;; for this campaign. Reuse only an identical pair of ordered views.
  (let* ((a (workshop-state shop)) (batch (agenda-campaign a))
         (key (cons (workshop-trial-budget shop) names))
         (known (and *use-validation-witnesses* (not *validation-uses*)
                     (assoc key (campaign-prices batch) :test #'equal)))
         (views (campaign-views a batch names))
         (general (first views)) (witness (second views))
         (*scope-policy* (make-scope-policy :general general :witnesses witness))
         (*use-problem-memo* :task))
    (when known
      (charge ledger :comparison (length (cdr known)))
      (return-from candidate-trials (cdr known)))
    (incf (agenda-trials a))
    (let* ((panel (workshop-panel shop)) (n (length panel))
           (*validation-prices* (when (share-view-prices-p :receipts t)
                                  (view-prices batch witness general n ledger)))
           (out (passive-trials panel (dictionary-scope a (append general witness))
                                (workshop-trial-budget shop) ledger incumbent)))
      (when (and *use-validation-witnesses* (complete-trials-p out))
        (push (cons key out) (campaign-prices batch)))
      out)))

(defun module-price-key (shop views)
  ;; Both ordered scopes matter even when the union is unchanged.
  (let ((a (workshop-state shop)))
    (list (agenda-identity a) (agenda-seed a) (workshop-trial-budget shop) views)))

(defun retained-columns (batch views ledger)
  ;; One actual price per task and role, including its exact allowance.
  ;; Take only the last insertion when prefix costs have varied. Missing
  ;; or differently priced searches will be measured again.
  (loop for (key . column) in (campaign-columns batch)
        for names = (ecase (car key) (:general (first views)) (:witness (second views)))
        do (charge ledger :comparison (length key))
        when (equal names (cdr key))
          collect (progn (charge ledger :comparison (length column))
                         (cons key (map 'list #'first column)))))

(defun restore-columns (batch columns rotation ledger)
  (loop for (key . prices) in columns
        for old = (rotate-panel prices rotation)
        do (charge ledger :comparison (length prices))
           (push (cons key (map 'vector (lambda (p) (and p (list p))) old))
                 (campaign-columns batch))))

(defun module-baseline (shop base ledger)
  ;; Consume once. The next campaign can have a different channel and
  ;; a different split for retirement. Reuse individual observations,
  ;; including any checked calls stored with a trial. Each observer
  ;; must still rebuild its groups and each campaign judge its edits.
  (let* ((a (workshop-state shop)) (batch (agenda-campaign a))
         (prior (shiftf (agenda-module-price a) nil)))
    (when (and prior *fixed-module-panel* *share-validation-prices*
               *use-validation-witnesses* (not *validation-uses*))
      (destructuring-bind (key offset rows columns) prior
        (let* ((n (floor (length (workshop-validation shop)) 3))
               (views (campaign-views a batch base)))
          (charge ledger :comparison (+ 3 (length (first views)) (length (second views))))
          (when (and (equal key (module-price-key shop views)) (= (length rows) n))
            (charge ledger :module-reuse n)
            (let* ((rotation (mod (- (panel-offset shop n) offset) n))
                   (out (rotate-panel rows rotation)))
              (restore-columns batch columns rotation ledger)
              (push (cons (cons (workshop-trial-budget shop) base) out) (campaign-prices batch))
              (return-from module-baseline out))))))
    (candidate-trials shop base ledger)))

(defun nomination-scope (a base scope uses)
  ;; Include the dependencies of calls and never filter an incumbent.
  (if uses
      (dictionary-scope a (append base (remove-if-not (lambda (nm) (gethash nm uses)) scope)))
      scope))

(defun proposed-groups (shop scope proposed ledger &optional view)
  (let* ((groups nil)
         (*validation-uses*
           (lambda (ops)
             (charge ledger :nominate (+ (length proposed) (length ops)))
             (let ((names (remove-if-not (lambda (name) (member name ops)) proposed)))
               (when names (push (if view (cons view names) names) groups)))))
         (joint (candidate-trials shop scope ledger)))
    (values (nreverse groups) (trial-summary joint))))

(defun schedule-groups (batch groups)
  (setf (campaign-stage batch) :groups
        (campaign-todo batch) groups
        (campaign-scope batch) (campaign-base batch)
        (campaign-full batch) (campaign-baseline batch))
  (copy-tree groups))

(defun price-groups (shop batch scope proposed ledger)
  (multiple-value-bind (groups joint) (proposed-groups shop scope proposed ledger)
    (list :joint joint :groups (schedule-groups batch (funcall *nominate-solutions* groups)))))

(defun add-to-view (a views view names)
  (let* ((copy (copy-list views))
         (i (ecase view (:general 0) (:witness 1))))
    (setf (nth i copy) (dictionary-scope a (append (nth i copy) names)))
    copy))

(defun view-candidates (view names)
  (if (eq view :witness)
      (remove-if-not (lambda (name) (ground-entry-p (archive-entry name))) names)
      names))

(defvar *probe-unseen-placements* nil
  "Give an uncalled proposal eligible for only one view an isolated
trial. It still owes a checked use and a benefit against today's model.")

(defun unseen-placements (new groups ledger)
  ;; See "An additional chance to nominate a call" in the experiment
  ;; protocol. Eligibility follows the actual grammars, never provenance.
  (let ((eligible (make-hash-table)) (used (make-hash-table)))
    (dolist (view *placement-order*)
      (charge ledger :nominate (length new))
      (dolist (name (view-candidates view new))
        (pushnew view (gethash name eligible))))
    (dolist (group groups)
      (charge ledger :nominate (length group))
      (dolist (name (cdr group)) (setf (gethash name used) t)))
    (charge ledger :nominate (length new))
    (loop for name in new for views = (gethash name eligible)
          when (and views (null (cdr views)) (not (gethash name used)))
            collect (list :probe (first views) name))))

(defun start-placements (shop ledger)
  ;; Learn what to offer from each bank before trying either bank's
  ;; groups. Thereafter every trial holds the other bank at its *current*
  ;; value. A final removal tests an operation in both views together.
  (let* ((a (workshop-state shop)) (new (reverse (agenda-pending a)))
         (base (list (agenda-active a) (agenda-composed a)))
         (batch (setf (agenda-campaign a) (make-campaign :base base :channel :paired)))
         (prior (setf (campaign-baseline batch) (module-baseline shop base ledger)))
         (groups nil) (trials nil))
    (dolist (view *placement-order*)
      (let* ((i (ecase view (:general 0) (:witness 1)))
             (wide (add-to-view a base view (view-candidates view new)))
             (proposed (remove-if (lambda (n) (member n (nth i base))) (nth i wide))))
        (multiple-value-bind (sets summary) (proposed-groups shop wide proposed ledger view)
          (setf groups (nconc groups sets))
          (push (list view summary) trials))))
    (when new (incf (agenda-expansion a)))
    (setf (agenda-pending a) nil)
    (enqueue-discovery a :ablate 75)
    (let ((probes (when *probe-unseen-placements* (unseen-placements new groups ledger))))
      (schedule-groups batch (append groups probes))
      (append (list :channel :paired :proposed new :initial (trial-summary prior) :views (nreverse trials)
                    :groups (copy-tree groups))
              (when probes (list :probes (copy-tree probes)))))))

(defun price-cohort (shop batch scope proposed ledger)
  (let* ((base (campaign-base batch))
         (uses (when (and *use-nomination-support* proposed) (make-hash-table)))
         (joint (let ((*validation-uses* uses)) (candidate-trials shop scope ledger)))
         (shortlist (nomination-scope (workshop-state shop) base scope uses))
         (full (cond ((equal shortlist scope) joint)
                     ((equal shortlist base) (campaign-baseline batch))
                     (t (candidate-trials shop shortlist ledger)))))
    (setf (campaign-full batch) full (campaign-scope batch) shortlist
          (campaign-todo batch) (reverse shortlist)
          (campaign-candidates batch) (remove-if (lambda (nm) (member nm base)) shortlist))
    (append (list :joint (trial-summary joint))
            (when uses
              (list :deferred (set-difference proposed shortlist) :screened (trial-summary full))))))

(defun start-campaign (shop ledger &optional payload)
  "Measure a cohort in both banks, jointly or one view at a time.
Origins play no part."
  (when *placement-order* (return-from start-campaign (start-placements shop ledger)))
  (let* ((a (workshop-state shop))
         (channel (cond ((or payload *composition-only*) :witness) (*joint-dictionary* :both) (t :general)))
         (base (if (eq channel :witness) (agenda-composed a) (agenda-active a)))
         (pending (if payload (cdr payload) (reverse (agenda-pending a))))
         (new (view-candidates channel pending))
         (scope (dictionary-scope a (append base new)))
         (proposed (remove-if (lambda (nm) (member nm base)) scope))
         (batch (setf (agenda-campaign a)
                      (make-campaign :base base :revisit (car payload)
                                     :channel channel :stage :joint :cohort proposed)))
         (baseline (setf (campaign-baseline batch) (module-baseline shop base ledger)))
         (summary (if (and *nominate-solutions* proposed)
                      (price-groups shop batch scope proposed ledger)
                      (price-cohort shop batch scope proposed ledger))))
    (unless payload
      (when pending (incf (agenda-expansion a)))
      (setf (agenda-pending a) nil))
    (enqueue-discovery a :ablate 75)
    (append (list :channel channel :proposed proposed :initial (trial-summary baseline)) summary)))

(defun sync-archive (a)
  (setf (agenda-entries a) (mapcar (lambda (nm) (entry-form (archive-entry nm))) (archive-names a))))

(defun reset-active-model (shop)
  ;; Orders, guards, inverse tactics and words must be revalidated on a
  ;; changed scope. The archive can still be read as pure definitions.
  (let ((a (workshop-state shop)))
    (incf (agenda-revision a))
    (dolist (name (archive-names a))
      (let ((e (archive-entry name)))
        (when (entry-guard e) (install-guard e nil nil))))
    (setf (agenda-vocab a) nil (workshop-vocabulary shop) nil
          (agenda-grammar-through a) nil (workshop-productions shop) nil
          (agenda-model-price a) nil (agenda-model-prefix a) nil
          (agenda-guard-trials a) nil (agenda-guard-prices a) nil
          (agenda-policy a) nil (agenda-inverses a) nil
          (agenda-equations a) nil (agenda-domains a) nil (agenda-orientations a) nil
          *solvers* nil *law-solvers* nil *function-laws* nil)
    (load-agenda-policy nil)
    (sync-archive a)))

(defun finish-campaign (shop batch &optional (ledger (make-ledger)))
  (let* ((a (workshop-state shop))
         (ok (acceptable-trials-p (campaign-full batch) (campaign-baseline batch)))
         (new (if ok (campaign-scope batch) (campaign-base batch)))
         (channel (campaign-channel batch))
         (old (scope-members a batch (campaign-base batch)))
         (names (scope-members a batch new))
         (changed (not (equal new (campaign-base batch))))
         (views (campaign-views a batch new)))
    (when (and *fixed-module-panel* *share-validation-prices* *use-validation-witnesses*)
      (let ((rows (if ok (campaign-full batch) (campaign-baseline batch))))
        (assert (and (complete-trials-p rows) (plusp (length rows))))
        (setf (agenda-module-price a)
              (list (module-price-key shop views) (panel-offset shop (length rows)) rows
                    (retained-columns batch views ledger)))))
    ;; The model block takes a different subsample each epoch.
    (setf (agenda-campaign a) nil (agenda-model-price a) nil (agenda-model-prefix a) nil
          (agenda-active a) (first views) (agenda-composed a) (second views))
    (if (eq channel :general)
        ;; Give independent witness pricing the entire cohort even if
        ;; no general search called any of its names.
        (enqueue-discovery a :campaign 75 (cons changed (campaign-cohort batch)))
        (incf (agenda-epoch a)))
    (when changed (reset-active-model shop))
    (when (and (not (eq channel :general)) (or (campaign-revisit batch) changed))
      (dolist (nm (append *grammar* (agenda-active a))) (enqueue-discovery a :inspect 45 nm))
      (when (deployed-names a)
        (enqueue-discovery a :vocabulary 50)
        (dolist (kind '(:dual :join)) (enqueue-discovery a :orient 45 kind)))
      (enqueue-discovery a :policy 48)
      (when (and *learn-productions* (agenda-composed a)) (enqueue-discovery a :productions 47))
      (when (deployed-names a) (enqueue-discovery a :guards 42)))
    (list :channel channel :admitted (set-difference names old) :retired (set-difference old names)
          :active (deployed-names a)
          :before (trial-summary (campaign-baseline batch))
          :after (trial-summary (if ok (campaign-full batch) (campaign-baseline batch))))))

(defun retirement-wins-p (with without)
  (let ((split (floor (length with) 2)))
    (and (plusp split)
         (acceptable-trials-p (subseq without 0 split) (subseq with 0 split))
         (acceptable-trials-p (nthcdr split without) (nthcdr split with)))))

(defun campaign-alternative (a batch scope item adding)
  (cond ((eq (campaign-channel batch) :paired)
         (if adding (add-to-view a scope (car item) (cdr item))
             (mapcar (lambda (view) (dictionary-minus view item)) scope)))
        (adding (dictionary-scope a (append (if (listp item) item (list item)) scope)))
        (t (dictionary-minus scope item))))

(defun campaign-vote (shop batch item ledger)
  (let* ((a (workshop-state shop)) (scope (campaign-scope batch)) (cur (campaign-full batch))
         (adding (member (campaign-stage batch) '(:single :groups)))
         (probe (and (consp item) (eq :probe (car item))))
         (nm (if probe (cdr item) item))
         (alternative (campaign-alternative a batch scope nm adding)))
    (when (equal scope alternative)
      (return-from campaign-vote (list :inactive item)))
    (let* ((old (member nm (scope-members a batch (campaign-base batch))))
           (uses 0)
           ;; A cached price cannot establish use. Count only direct
           ;; occurrences of this probe in checked answers.
           (*validation-uses*
             (if probe (lambda (ops)
                         (charge ledger :nominate (1+ (length ops)))
                         (when (member (second nm) ops) (incf uses)))
                 *validation-uses*))
           ;; A losing addition or retirement leaves CUR in force.
           ;; Removing a new candidate may instead make OTHER the
           ;; next baseline, so that comparison must run to completion.
           (other (candidate-trials shop alternative ledger (when (or adding old) cur)))
           (with (if adding other cur)) (without (if adding cur other))
           (keep (if old (not (retirement-wins-p with without))
                     (and (or (not probe) (plusp uses)) (acceptable-trials-p with without))))
           (decision (append (list :name nm :epoch (agenda-epoch a) :channel (campaign-channel batch)
                                   :mode (if probe :probe (campaign-stage batch))
                                   :keep keep :with (trial-summary with) :without (trial-summary without))
                             (when probe (list :uses uses)))))
      (push decision (agenda-utility a))
      (when (if adding keep (not keep))
        (setf (campaign-scope batch) alternative (campaign-full batch) other)
        (unless adding (setf (campaign-changed batch) t)))
      (append decision (list :incumbent (and old t) :trials-with with :trials-without without)))))

(defun campaign-next (shop ledger)
  (let* ((a (workshop-state shop)) (batch (agenda-campaign a))
         (scope (campaign-scope batch)) (cur (campaign-full batch))
         (names (campaign-candidates batch))
         (nm (pop (campaign-todo batch))))
    (when (null nm)
      (cond ((campaign-changed batch)
             ;; Every survivor must win a removal-free sweep in the
             ;; final context. Finish the current sweep before restarting.
             (setf (campaign-changed batch) nil
                   (campaign-todo batch) (reverse (scope-members a batch scope))))
            ((and (eq :joint (campaign-stage batch)) (cdr names)
                  (not (acceptable-trials-p cur (campaign-baseline batch))))
             ;; Some candidates can help alone, even when the widened
             ;; grammar as a whole lost tasks. Compare additions directly.
             (setf (campaign-stage batch) :single (campaign-todo batch) (copy-list names)
                   (campaign-scope batch) (campaign-base batch)
                   (campaign-full batch) (campaign-baseline batch)))
            ((and (member (campaign-stage batch) '(:single :groups))
                  (not (equal scope (campaign-base batch))))
             (setf (campaign-stage batch) :final
                   (campaign-todo batch) (reverse (scope-members a batch scope))))
            (t (return-from campaign-next (finish-campaign shop batch ledger))))
      (enqueue-discovery a :ablate 75)
      (return-from campaign-next (list :next (campaign-stage batch))))
    (enqueue-discovery a :ablate 75)
    (campaign-vote shop batch nm ledger)))

;;; Instance-space compression and repeated subexpressions. Only
;;; nominations use these heuristics. Even a positive isolated description
;;; saving must survive the joint validation before entering task search.
(defun recent-ids (a count)
  (loop for (id) in (agenda-solutions a) repeat count collect id))

(defun ground-fragments (instances ledger)
  (let ((pool nil))
    (dolist (i instances)
      (let ((tk (instance-task i)))
        (dolist (tm (stable-sort (loop for sub being the hash-keys of (collect-subterms (instance-program i))
                                       collect sub)
                                 #'string< :key (lambda (tm) (prin1-to-string (term->sexp tm)))))
           (charge ledger :instance)
           (when (and (eq :app (term-kind tm)) (>= (term-size tm) 3)
                      (subsetp (term-variables tm) (task-params tk)))
             (multiple-value-bind (anon places) (anonymize-term tm (task-params tk))
               (when places (push (list anon places (task-name tk)) pool)))))))
    (nreverse pool)))

(defun propose-fragments (instances ledger)
  (let* ((fragments (ground-fragments instances ledger))
         (pool (append fragments (extract-au-items fragments 3 instances ledger)))
         (candidates (probe-canonicalize pool ledger (make-hash-table :test 'equal))))
    (rank-canonical-entries candidates 2 8 "CAND_" nil (make-hash-table :test 'equal))))

(defun remember-factor (a name ab ledger)
  ;; A local compression can suggest new ways of factorizing an old
  ;; instance. It does not license adding a name to the deployed scope.
  (when (and ab (plusp (abstraction-gain ab)) (not (assoc name (agenda-factors a))))
    (let ((sites (loop for (id nil call) in (abstraction-sites ab) collect (cons id (cons name (rest call))))))
      (charge ledger :instance (length sites))
      (incf (agenda-expansion a))
      (push (cons name sites) (agenda-factors a))
      (enqueue-discovery a :lift 60 name))))

(defun recall-factors (a instances ledger)
  (loop for (name . sites) in (agenda-factors a) when (member name *library*) do
    (dolist (i instances)
      (let* ((tk (instance-task i)) (call (cdr (assoc (task-name tk) sites))))
        (when call
          (let ((tm (parse-term call (loop for v in (task-params tk) collect (cons (term-head v) (term-type v)))
                                (task-returns tk))))
            (when (matches-instance-p tm i ledger) (pushnew tm (instance-variants i)))))))))

(defvar *section-pricing* nil
  "Also propose repeated strict subcomputations. :NET prices the
definition and the scope. :GROSS experiments on site savings alone.")
(defvar *infer-callbacks* nil
  "Nominate compatible higher-order definitions during an abstraction
job. Only the usual paired trials can admit them to the active model.")

(declaim (ftype function section-proposals learn-callbacks))

(defun learn-abstractions (shop ledger)
  (let* ((a (workshop-state shop)) (ids (recent-ids a 80))
         (instances (archive-instances shop ids))
         (*library* (archive-scope a instances (append (agenda-active a) (mapcar #'car (agenda-factors a)))))
         (items nil) (scores nil) (ranked nil) (status :limited) (sections nil))
    (setf (agenda-last-cohort a) (length (agenda-solutions a)))
    (with-work-limit (ledger 25000000 nil)
      (recall-factors a instances ledger)
      (loop for i in instances repeat 8 do
        (let* ((own (cdr (assoc (task-name (instance-task i)) (agenda-solutions a))))
               (*library* (dictionary-minus *library* own)))
          (alternative-representatives i ledger :attempts 2 :budget 150000)))
      (setf ranked (abstract-instances instances ledger))
      (dolist (ab ranked)
        (let ((e (abstraction-entry ab)))
          (push (list (entry-program e) (abstraction-gain ab) (length (abstraction-sites ab))) scores)
          (when (>= (length (abstraction-sites ab)) 2)
            (push e items))))
      (setf items (append (nreverse items) (propose-fragments instances ledger)))
      (when *section-pricing*
        (multiple-value-bind (extra audit) (section-proposals a instances ledger *section-pricing*)
          (setf items (append items extra) sections audit)))
      (setf status :complete))
    (let ((proposed nil) (report nil))
      (when *infer-callbacks*
        (multiple-value-bind (calls cost) (learn-callbacks instances ledger :budget 25000000)
          ;; Keep the joint price separate from the individual scores.
          ;; The definitions compete with every other nomination.
          (setf items (append items (mapcar #'abstraction-entry calls))
                ranked (append ranked calls) report cost)))
      (dolist (e items)
        (multiple-value-bind (name new) (register-proposal a e)
          (when new (nominate a name) (push name proposed))
          (remember-factor a name (find e ranked :key #'abstraction-entry) ledger)))
      (append (list :status status :instances (length instances) :proposed (reverse proposed) :mdl (reverse scores))
              (when *section-pricing* (list :sections sections))
              (when report (list :callbacks report))))))

;;; Probe questions over a typed operator. Definedness, equations and
;;; conditional inverses all need separate, independently checked witnesses.
(defun agenda-range (tp state)
  (remove-duplicates
   (append (case (type-kind tp)
             (:bool '(nil t))
             (:int '(0 1 -1 2 -2))
             (:seq (list #())))
           (loop repeat 12 collect (made-up-value tp state))) :test #'equalp :from-end t))

(defun question-variables (types)
  (loop for tp in types for k from 0 collect (place-var k tp)))

(defun question-frames (types state)
  (let* ((vars (question-variables types))
         (ranges (loop for tp in types collect (agenda-range tp state)))
         (rows (cartesian-product ranges))
         (fresh (loop repeat 96 collect (loop for tp in types collect (made-up-value tp state)))))
    (values (function-rows vars rows) (function-rows vars fresh) ranges)))

(defun probe-definedness (tm frame fresh ledger)
  ;; FUEL-OUT must not be turned into a false example for definedness.
  (let* ((vs (mapcar #'car (function-space-leaves frame)))
         (answers (frame-column tm frame ledger)))
    (unless (and (some #'fault-p answers) (some (complement #'status-p) answers)
                 (notany #'fuel-out-p answers))
      (return-from probe-definedness nil))
    (let* ((rows (loop for x across answers for i from 0 collect
                   (cons (loop for leaf in (function-space-leaves frame) collect (svref (cdr leaf) i))
                         (not (fault-p x)))))
           (tk (make-task :name :defined :params vs :returns :bool :rows rows))
           (*record* nil) (*vocabulary* nil) (*solvers* nil) (*use-problem-memo* nil)
           (out (solve-task tk :budget (remaining-work ledger 300000) :account ledger))
           (answer (outcome-program out)))
      (when (eq :solved (outcome-status out))
        (let ((y (frame-column tm fresh ledger)) (guard (frame-column answer fresh ledger)))
          (when (and (notany #'fuel-out-p y)
                     (every (lambda (v b) (eq b (not (fault-p v)))) y guard))
            (term->sexp answer)))))))

(defun solver-description (s)
  (let* ((term (solver-term s)) (vars (term-variables term)) (result (solver-result s)))
    (list (loop for v in vars collect (cons (term-head v) (term-type v)))
          (position (solver-unknown s) vars) (term-type result) (solver-share s)
          (mapcar (lambda (tm) (when tm (term->sexp tm)))
                  (list term (solver-answer s) (solver-unique-guard s) (solver-reading s))))))

(defun restore-solver (item)
  (destructuring-bind (specs pos ret share (expr a g r)) item
    (let* ((env (acons 'c ret specs)) (term (parse-term expr specs ret))
           (u (var (car (nth pos specs)) (cdr (nth pos specs)))) (c (var 'c ret))
           (ans (parse-term a env (term-type u)))
           (s (make-solver :term term :unknown u :result c :share share :answer ans
                           :reading (and r (parse-term r env (term-type u)))
                           :unique-guard (and g (parse-term g env :bool))
                           :guard (replay-guard term u ans c) :grade :tested)))
      (assert (solver-context-p s))
      (setf (solver-certificate s) (apply #'attest :tested :agenda (solver-statement s)))
      s)))

(defun validate-inverse (s frame ledger)
  "Require the proposed inverse to recover its input wherever it claims
uniqueness on fresh, defined calls. Every actual use still checks replay."
  (let* ((term (solver-term s)) (vars (term-variables term)) (u (solver-unknown s))
         (unique (solver-unique-guard s)) (support 0)
         (*verification-ledger* ledger))
    (when (and (solver-answer s) unique)
      (dotimes (r (space-n (function-space-space frame)))
        (let* ((env (loop for x in vars for lf in (function-space-leaves frame)
                          collect (cons (term-head x) (svref (cdr lf) r))))
               (y (run-term term env))
               (known (acons (term-head (solver-result s)) y (remove (term-head u) env :key #'car))))
          (when (and (not (status-p y)) (eq t (run-term unique known)))
            (unless (and (eq t (run-term (solver-guard s) known))
                         (cell= (run-term (solver-answer s) known) (cdr (assoc (term-head u) env))))
              (return-from validate-inverse nil))
            (incf support))))
      (plusp support))))

(defun equation-description (law)
  (let ((lhs (law-lhs law)) (rhs (law-rhs law)))
    (list (loop for v in (union (term-variables lhs) (term-variables rhs))
                collect (cons (term-head v) (term-type v)))
          (term-type lhs) (term->sexp lhs) (term->sexp rhs))))

(defun restore-equation (item)
  (destructuring-bind (specs type a b) item
    (let* ((lhs (parse-term a specs type)) (rhs (parse-term b specs type))
           (law (make-law lhs rhs :tested)))
      (setf (law-certificate law) (attest :tested :agenda lhs rhs))
      law)))

(defun probe-equations (name frame fresh ledger)
  ;; A bounded sample of nonconstant collisions involving the new operator.
  ;; Both sides are templates, never elimination rules.
  (let* ((vars (mapcar #'car (function-space-leaves frame)))
         (bank (make-bank (function-space-space frame) (append *grammar* *library*)))
         (proposed nil))
    (loop for lf in (function-space-leaves frame) do (add-leaf bank (car lf) (cdr lf)))
    (setf (bank-on-collision bank)
          (lambda (old op args)
            (when (and (< (length proposed) 16) (non-constant-col-p (cls-col old)))
              (let ((law (functional-collision old op args vars)))
                (when (and law (or (member name (term-operators (law-lhs law)))
                                   (member name (term-operators (law-rhs law)))))
                  (push law proposed))))
            nil))
    (enumerate bank 4 ledger 300000)
    (loop for law in (nreverse proposed) when (test-function-equation law fresh ledger)
            collect (equation-description law))))


(defun ground-question-types (name)
  (remove-duplicates
   (loop for d in (gethash name (kernel-opdefs *kernel*))
           for types = (mapcar #'default-vocab-type (opdef-args d))
           when (and (in-scope-p d) (<= 1 (length types) 2)
                     (every #'probeable-vocab-type-p types)
                     (probeable-vocab-type-p (default-vocab-type (opdef-res d))))
             collect types)
   :test #'equal))

(defun probe-inverses (name types ranges fresh ledger)
  (loop for tp in types for i from 0
        for wide = (if (eq tp :int)
                       (loop for r in ranges for j from 0 collect
                         (if (= i j) (loop for v from -20 to 20 collect v) r))
                       ranges)
        for s = (reorient name types i :ranges wide
                          :inner (when (eq tp :int) (loop for v from -9 to 9 collect v))
                          :op-names (append *grammar* *library*) :constants '((:int 0 1))
                          :max-size 5 :ledger ledger :budget (remaining-work ledger 400000))
        when (validate-inverse s fresh ledger) collect (solver-description s)))

(defun probe-ground-operation (shop name types ledger)
  (let* ((a (workshop-state shop))
         (state (agenda-prng a (+ 10000 (agenda-steps a))))
         (domain nil) (solvers nil) (equations nil) (cutoff t))
    (with-work-limit (ledger 3000000 nil)
      (multiple-value-bind (frame fresh ranges) (question-frames types state)
        (let ((tm (apply #'app name (mapcar #'car (function-space-leaves frame)))))
          (setf domain (probe-definedness tm frame fresh ledger)
                solvers (probe-inverses name types ranges fresh ledger)
                equations (probe-equations name frame fresh ledger)
                cutoff nil))))
    ;; Journal the complete observations, including rejected suggestions.
    ;; A definedness predicate is measured evidence, never a proof.
    (when domain (pushnew (list name types domain) (agenda-domains a) :test #'equal))
    (dolist (s solvers)
      (unless (member s (agenda-inverses a) :test #'equal)
        (enqueue-discovery a :inverse 44 s)))
    (when equations (enqueue-discovery a :equations 43 equations))
    (list :args types :defined domain :inverses solvers :equations equations :cutoff cutoff)))

(defun inspect-operation (shop name ledger)
  (if (member name (append *grammar* *library*))
      (list :questions (loop for tps in (ground-question-types name)
                            collect (probe-ground-operation shop name tps ledger)))
      (list :status :retired)))

;;; The scope and learned features influence the same trials. Validate
;;; adding one change to THAT model on a separate block of tasks, and
;;; undo rejected changes before any acquisition job can see them.
(defvar *confirm-model* nil
  "Require each change of guidance to improve on the full model block
at the intended solving allowance as well as on its rotating screen.")

(defun model-prefix-column (a panel n ledger)
  ;; SEARCH-PLAN removes orientation, inverse and equation tactics
  ;; from the witness stage. Keep the comparison flag separate and
  ;; never share this stage when varying the policy, words or guards.
  ;; The panel identity fixes case order. VALIDATION-TRIAL separately
  ;; checks the allowance actually offered to this stage.
  (when (and *fixed-module-panel* *use-validation-witnesses* (agenda-composed a)
             (share-view-prices-p))
    (let* ((key (cons panel *use-laws*))
           (prior (assoc key (agenda-model-prefix a) :test #'equal))
           (column (or (cdr prior) (make-array n :initial-element nil))))
      (charge ledger :comparison (+ 2 (length (agenda-model-prefix a)) (if prior 0 n)))
      (unless prior (push (cons key column) (agenda-model-prefix a)))
      (list (cons :witness column)))))

(defun price-model (shop ledger &key same-prefix)
  (let* ((a (workshop-state shop)) (old (agenda-model-price a))
         (sample (workshop-panel shop :model)) (n (length sample))
         (reference (when old (subseq old 0 n)))
         (*use-wake* (and *vocabulary* t)) (*use-laws* (and *law-solvers* t))
         (*use-route-policy* t) (*use-scope-order* t) (*use-scope-guards* t))
    (flet ((price (role panel cap incumbent)
             (incf (agenda-trials a))
             (let ((*validation-prices* (when same-prefix
                                          (model-prefix-column a role (length panel) ledger))))
               (agenda-price-cases panel cap ledger incumbent))))
      (let ((screen (price :model sample (workshop-trial-budget shop) reference)))
        (if (not *confirm-model*) screen
            ;; Each half is a separate claim. Keep the price of a miss
            ;; at one allowance out of the comparison at the other.
            (let ((all (workshop-panel shop :deployment)))
              (assert (or (null old) (= (length old) (+ n (length all)))))
              (append screen
                      (if (and old (not (acceptable-trials-p screen reference)))
                          (make-list (length all) :initial-element '(:skipped . 0))
                          (price :deployment all (workshop-case-budget shop) (nthcdr n old))))))))))

(defun guidance-improves-p (shop before after)
  (if *confirm-model*
      (let ((n (workshop-panel-size shop)))
        (and (acceptable-trials-p (subseq after 0 n) (subseq before 0 n))
             (acceptable-trials-p (nthcdr n after) (nthcdr n before))))
      (acceptable-trials-p after before)))

(defun current-model-price (shop ledger)
  ;; The same paid vector of (verdict . work) pairs can be reused while
  ;; the model and panel stay fixed. Never cache banks or answer terms.
  (let ((a (workshop-state shop)))
    (charge ledger :comparison)
    (or (agenda-model-price a)
        (setf (agenda-model-price a) (price-model shop ledger :same-prefix t)))))

(defun adopt-model-p (shop before after)
  (when (guidance-improves-p shop before after)
    (incf (agenda-revision (workshop-state shop)))
    (setf (agenda-model-prefix (workshop-state shop)) nil
          (agenda-model-price (workshop-state shop)) after)))

(defun model-comparison (shop before after &rest more)
  (list* :keep (and before (guidance-improves-p shop before after))
         :before (trial-summary before) :after (trial-summary after)
         :trials-before before :trials-after after
         (if *confirm-model* (list* :screen-size (workshop-panel-size shop) more) more)))

;;; Test a proposed change of coordinates on a second, variable-length
;;; grid, including empty and singleton sequences. Failure to reconstruct
;;; a single row in its claimed domain invalidates the orientation.
(defun orientation-form (value)
  (etypecase value
    (dual-chart (list :dual (dual-chart-phi value) (term->sexp (dual-chart-psi value))))
    (qsolver (list :join (qsolver-op value) (term->sexp (qsolver-answer value))
                   (qsolver-kind value) (qsolver-pos value)))))

(defun restore-orientation (form)
  (destructuring-bind (kind name expr &optional scope pos) form
    (let* ((tp (seq-of :int))
           (ans (parse-term expr (list (cons 'c tp) (cons 'k tp)) tp)))
      (ecase kind
        (:dual (make-dual-chart :phi name :psi ans))
        (:join (make-qsolver :op name :arg-types (list tp tp) :res-type tp
                              :kind scope :pos pos :answer ans))))))

(defun check-reconstruction (answer env expected ledger)
  (multiple-value-bind (recovered work) (run-term answer env)
    (charge ledger :reorient (1+ work))
    (cell= recovered expected)))

(defun validate-orientation (tactic probes ledger)
  (let ((u (var 'u (seq-of :int))) (k (var 'k (seq-of :int))))
    (etypecase tactic
      (dual-chart
       (multiple-value-bind (sp leaves phi)
           (term-table (app (dual-chart-phi tactic) u) (list u) (list probes) ledger)
         (and (= (space-n sp) (length probes))
              (loop for x across (cdr (assoc 'u leaves)) for y across phi
                    always (and (= (length x) (length y))
                                (check-reconstruction (dual-chart-psi tactic)
                                                      (list (cons 'c y)) x ledger))))))
      (qsolver
       (let* ((order (if (zerop (qsolver-pos tactic)) (list u k) (list k u)))
              (op (apply #'app (qsolver-op tactic) order)))
         (multiple-value-bind (sp leaves out) (term-table op (list u k) (list probes probes) ledger)
           (and (>= (space-n sp) 16) (some #'plusp (map 'list #'length out))
                (loop for xs across (cdr (assoc 'u leaves)) for ks across (cdr (assoc 'k leaves))
                      for y across out for n = (length y)
                      for expected = (ecase (qsolver-kind tactic)
                                       (:exact xs)
                                       (:prefix (and (<= n (length xs)) (<= n (length ks))
                                                     (subseq xs 0 n))))
                      always (and expected
                                  (check-reconstruction (qsolver-answer tactic)
                                                        (list (cons 'k ks) (cons 'c y)) expected ledger))))))))))

(defun inspect-orientations (shop kind ledger)
  (let* ((a (workshop-state shop))
         (seed (random #x100000000 (agenda-prng a (+ 80000 (agenda-steps a)))))
         (probes (append (probe-seq-pool 10 seed) (probe-seq-pool 4 (1+ seed) 8)))
         (passed nil) (failed nil) (limited t))
    (with-work-limit (ledger 5000000 nil)
      (let ((found (ecase kind
                     (:dual (audit-dual-charts *library* ledger))
                     (:join (audit-qsolvers ledger)))))
        (dolist (candidate found)
          (let ((form (orientation-form candidate)))
            (if (validate-orientation candidate probes ledger)
                (progn (push form passed) (enqueue-discovery a :orientation 43 form))
                (push form failed))))
        (setf limited nil)))
    (list :seed seed :tested passed :rejected failed :limited limited)))

(defmacro with-orientations ((forms) &body body)
  (let ((all (gensym)))
    `(let* ((,all ,forms)
            (*dual-charts* (loop for it in ,all when (eq (car it) :dual) collect (restore-orientation it)))
            (*quotient-solvers* (loop for it in ,all when (eq (car it) :join) collect (restore-orientation it)))
            (*use-dual-charts* (and *dual-charts* t))
            (*use-clique-cuts* (and *quotient-solvers* t)))
       ,@body)))

(defun propose-orientation (shop form ledger)
  (let* ((a (workshop-state shop)) (changed (cons form (agenda-orientations a))))
    (unless (and (not (member form (agenda-orientations a) :test #'equal))
                 (with-orientations ((list form)) (or (scope-qsolvers) (scope-dual-charts))))
      (return-from propose-orientation (list :status :inactive)))
    (let* ((before (current-model-price shop ledger))
           (after (with-orientations (changed) (price-model shop ledger :same-prefix t))))
      (when (adopt-model-p shop before after)
        (setf (agenda-orientations a) changed))
      (model-comparison shop before after))))

(defun propose-inverse (shop item ledger)
  (let* ((s (restore-solver item)) (a (workshop-state shop)))
    (if (and (solver-enabled-p s) (not (member item (agenda-inverses a) :test #'equal)))
        (let* ((before (current-model-price shop ledger))
               (after (let ((*solvers* (cons s *solvers*)) (*law-solvers* (cons s *law-solvers*)))
                        (price-model shop ledger :same-prefix t))))
          (when (adopt-model-p shop before after)
            (push item (agenda-inverses a))
            (push s *solvers*) (push s *law-solvers*))
          (model-comparison shop before after))
        (list :status :inactive))))

(defun propose-equations (shop items ledger)
  (let* ((a (workshop-state shop))
         (new (loop for x in items unless (member x (agenda-equations a) :test #'equal)
                      when (tested-templates (restore-equation x)) collect x)))
    (if new
        (let* ((before (current-model-price shop ledger))
               (laws (append (mapcar #'restore-equation new) *function-laws*))
               (after (let ((*function-laws* laws)) (price-model shop ledger :same-prefix t))))
          (when (adopt-model-p shop before after)
            (setf (agenda-equations a) (append new (agenda-equations a)) *function-laws* laws))
          (model-comparison shop before after :templates new))
        (list :status :inactive))))

(defun training-panel (shop)
  ;; Replay a sample of real jobs for a coherent record under this
  ;; scope. Even an accepted task cannot be solved by calling itself.
  (let* ((a (workshop-state shop)) (seen (mapcar #'car (agenda-attempts a)))
         (order (agenda-permutation (length seen) (agenda-prng a (+ 20000 (agenda-steps a))))))
    (loop for i in order repeat (workshop-panel-size shop) collect (nth i seen))))

(defun derive-policy (shop ledger)
  (let* ((a (workshop-state shop)) (*record* (make-record))
         (*use-problem-memo* nil) (*use-route-policy* nil) (*use-scope-order* nil)
         (*use-wake* nil) (*use-scope-guards* nil) (*vocabulary* nil))
    (dolist (id (training-panel shop))
      (let* ((c (aref (workshop-cases shop) id))
             (*library* (dictionary-minus *library* (cdr (assoc id (agenda-solutions a)))))
             (task (acquisition-task a id c))
             (out (solve-task task :budget (workshop-trial-budget shop) :account ledger)))
        (when (and (eq :solved (outcome-status out))
                   (check-sample (outcome-program out) task (learning-case-checks c) ledger))
          ;; Remove only this root's success. Its cost remains in the record.
          (setf (gethash (outcome-row out) (record-accepted *record*)) nil))))
    (charge ledger :record (record-work *record*))
    (policy-alist (reflect-policy *record* :ledger ledger))))

(defun propose-policy (shop ledger)
  (let* ((a (workshop-state shop))
         (proposal (derive-policy shop ledger))
         (before (current-model-price shop ledger)))
    (load-agenda-policy proposal)
    (let ((after (price-model shop ledger)))
      (if (adopt-model-p shop before after)
          (setf (agenda-policy a) proposal)
          (load-agenda-policy (agenda-policy a)))
      (model-comparison shop before after :policy proposal))))

(defun propose-vocabulary (shop ledger)
  (let* ((a (workshop-state shop))
         (seed (random #x100000000 (agenda-prng a (+ 30000 (agenda-steps a)))))
         (candidate (build-vocabulary *library* :seed seed)))
    (charge ledger :vocabulary (vocabulary-cells candidate))
    (let* ((before (current-model-price shop ledger))
           (after (let ((*vocabulary* candidate)) (price-model shop ledger))))
      (when (adopt-model-p shop before after)
        (setf (agenda-vocab a) (list :seed seed :scope *library* :dictionary (word-dictionary candidate))
              (workshop-vocabulary shop) candidate))
      (model-comparison shop before after :seed seed :size (length (vocabulary-words candidate))
                        :generation (vocabulary-cells candidate)))))

(defun guard-price-columns (a omit n ledger)
  ;; With one removal per trial, only the original price of an
  ;; unchanged view can be used again. The deployed views are closed
  ;; under dependencies. Removing a helper affects all its callers in
  ;; that view. Keep the two columns separate from campaign pricing.
  (if omit
      (loop for column in (agenda-guard-prices a)
            for names = (ecase (car column)
                          (:witness (agenda-composed a))
                          (:general (agenda-active a)))
            do (charge ledger :comparison (1+ (length names)))
            unless (member omit names) collect column)
      (let ((width (length *library*)))
        (charge ledger :comparison (+ width (length (agenda-active a)) (length (agenda-composed a))))
        (setf (agenda-guard-prices a)
              (append (when (< 0 (length (agenda-composed a)) width)
                        (list (cons :witness (make-array n :initial-element nil))))
                      (when (and (not (indirect-witnesses-p)) (< (length (agenda-active a)) width))
                        (list (cons :general (make-array n :initial-element nil)))))))))

(defun omission-trials (a panel omit budget ledger)
  ;; These trials survive guidance changes. Keep the feedback about
  ;; dictionary membership independent of the fitted productions.
  (let ((*scope-policy* (deployed-policy a))
        (*validation-prices* (when (share-view-prices-p)
                               (guard-price-columns a omit (length panel) ledger))))
    (passive-trials panel (remove omit *library*) budget ledger)))

(defun propose-guards (shop ledger)
  ;; A large scope can cost minutes to price. Keep one marginal vector
  ;; per ticket, and discard the entire panel if the live scope changes.
  (let* ((a (workshop-state shop)) (trials (agenda-guard-trials a))
         (next (and trials (find-if-not (lambda (nm) (assoc nm (cdr trials))) *library*)))
         (tasks (workshop-panel shop :guards)) (budget (workshop-trial-budget shop)))
    (when (or (null trials) next)
      (let ((out (omission-trials a tasks next budget ledger)))
        (incf (agenda-trials a))
        (if next (push (cons next out) (cdr trials))
            (setf (agenda-guard-trials a) (list out)))
        (enqueue-discovery a :guards 51)
        (return-from propose-guards (list :omit next :observations out))))
    ;; Keep the paired observations. The per-pass prices have no more
    ;; consumers until a different scope starts a fresh panel.
    (setf (agenda-guard-prices a) nil)
    (charge ledger :comparison (length trials))
    (compare-guards shop tasks trials ledger)))

(defun compare-guards (shop tasks trials ledger)
  (let* ((a (workshop-state shop))
         (original (mapcar #'archive-entry *library*))
         (copies (mapcar #'fork-entry original))
         (budget (workshop-trial-budget shop))
         (table (kernel-library-entries *kernel*))
         (before (current-model-price shop ledger)))
    (let ((*solvers* nil) (*law-solvers* nil) (*function-laws* nil) (*call-contexts* nil) (*use-laws* nil) (*use-wake* nil))
      (learn-scope-guards copies :validation-tasks tasks :trials trials :budget budget :ledger ledger))
    (dolist (e copies) (setf (gethash (entry-name e) table) e))
    (let ((after (price-model shop ledger)))
      (if (adopt-model-p shop before after)
          (sync-archive a)
          (dolist (e original) (setf (gethash (entry-name e) table) e)))
      (model-comparison shop before after
                        :guards (loop for e in copies when (entry-guard e)
                                        collect (list (entry-name e) (entry-guard e)))))))


;;; Scheduler. Finish the first blind pass before admitting names.
;;; Thereafter admission and new proposals may overlap. New problems,
;;; restarts with deeper budgets, and introspection all pay the same ledger.
(defun initial-discovery (shop)
  (let* ((a (workshop-state shop)) (n (agenda-catalog-size a)))
    (setf (agenda-catalog-complete a) t)
    (enqueue-discovery a :abstract 90)
    (dolist (id (agenda-permutation n (agenda-prng a 1)))
      (unless (assoc id (agenda-solutions a))
        (enqueue-discovery a :solve 85 (list id 0 :explore))))
    (dolist (nm *grammar*) (enqueue-discovery a :inspect 45 nm))
    (enqueue-discovery a :campaign 70)
    (enqueue-discovery a :policy 48)))

(defun remaining-discoveries (a)
  (loop for (id . n) in (agenda-attempts a)
        unless (assoc id (agenda-solutions a)) collect (cons id n)))

(defun retry-regime (a id attempts budget)
  (if (or (< id (agenda-catalog-size a)) (eq *acquisition-policy* :standard))
      (untried-mode a id (case (mod attempts 4)
                           (1 '(:explore :active :plain)) (3 '(:plain :active :explore))
                           (t '(:active :explore :plain)))
                    budget)
      (and (acquisition-options a id budget) :choose)))

(defun rank-frontier (shop candidates ledger)
  (let* ((a (workshop-state shop)) (book (agenda-retries a)) (catalog (agenda-catalog-size a)))
    (flet ((open-retry (item)
             (let ((id (car item)) (n (cdr item)))
               (and (>= id catalog) (retry-regime a id n (agenda-stage-budget shop (min 14 n)))))))
      ;; No score or model work if there is no eligible stream ticket.
      (if (and book (retry-history-models book) (some #'open-retry candidates))
          (order-retries book candidates catalog ledger)
          candidates))))

(defun prepare-frontier (shop &optional planner)
  ;; Unsolved roots may be reopened at a larger budget. Every restart is
  ;; charged from the first cell. Only the current cohort is enqueued.
  (let* ((a (workshop-state shop)) (width (workshop-batch-size shop))
         (unseen (agenda-unseen a)) (left (coerce (remaining-discoveries a) 'simple-vector))
         (catalog (agenda-catalog-size a)) (order (agenda-prng a (+ 40000 (agenda-round a))))
         (retry (cond ((agenda-stage a) 0) (unseen (ceiling width 4)) (t width))))
    (when (and (agenda-stage a) (not (and (eq :stream (agenda-stage a)) unseen)))
      (return-from prepare-frontier))
    (incf (agenda-round a))
    (loop repeat width while (agenda-unseen a) do
      (enqueue-discovery a :solve 32 (list (pop (agenda-unseen a)) 0
                                           (if (eq *acquisition-policy* :standard) :active :choose))))
    (let ((candidates (and (plusp retry) (stable-sort
                       (loop for k in (agenda-permutation (length left) order) collect (svref left k))
                       #'< :key (lambda (p) (- (cdr p) (if (< (car p) catalog) 2 0)))))))
      (when planner (setf candidates (rank-frontier shop candidates planner)))
      (loop for (id . attempts) in candidates while (plusp retry)
            for catalogp = (< id catalog)
            for level = (min 14 (if catalogp (1- attempts) attempts))
            for mode = (retry-regime a id attempts (agenda-stage-budget shop level))
            when mode do
              (decf retry)
              (enqueue-discovery a :solve (if catalogp 35 29) (list id level mode))))
    ;; The model may be useful even if the latest cohort introduced
    ;; no names. Revisit fitting on a new window of the real attempts.
    (when (and (plusp (agenda-epoch a)) (zerop (mod (agenda-round a) 8))
               (find :solve (agenda-jobs a) :key #'ticket-kind))
      (enqueue-discovery a :policy 35)
      (when (and *learn-productions* (agenda-composed a)) (enqueue-discovery a :productions 34))
      (when (deployed-names a)
        (enqueue-discovery a :vocabulary 34)
        (enqueue-discovery a :guards 33)))))

(defun replenish-discovery (shop &optional planner)
  (let* ((a (workshop-state shop)) (width (workshop-batch-size shop))
         (n (length (agenda-solutions a))))
    (unless (agenda-catalog-complete a)
      (when (= (length (agenda-attempts a)) (agenda-catalog-size a))
        (initial-discovery shop))
      (return-from replenish-discovery))
    (unless (or (find :solve (agenda-jobs a) :key #'ticket-kind)
                (zerop (agenda-epoch a)))
      (prepare-frontier shop planner))
    (when (or (>= (- n (agenda-last-cohort a)) width)
              (and (agenda-stage a) (null (agenda-jobs a)) (> n (agenda-last-cohort a))))
      (enqueue-discovery a :abstract 56))
    (when (and (agenda-pending a) (null (agenda-campaign a))
               (not (find :campaign (agenda-jobs a) :key #'ticket-kind))
               (or (>= (length (agenda-pending a)) width) (null (agenda-jobs a))))
      (enqueue-discovery a :campaign 53))))

(defun advance-curriculum (a)
  "Release the next block only at a drained pass boundary. Retain every
paid observation, including the original order of the unseen block."
  (assert (and (agenda-catalog-complete a) (not (agenda-jobs a))
               (not (agenda-campaign a)) (not (agenda-pending a))))
  (ecase (agenda-stage a)
    (:catalog
     (assert (= (length (agenda-attempts a)) (agenda-catalog-size a)))
     (setf (agenda-stage a) :stream))
    ((:stream :complete)
     (assert (and (null (agenda-unseen a))
                  (= (length (agenda-attempts a)) (length (agenda-coverage a)))))
     (setf (agenda-stage a) :complete))))

(defun restore-workshop (shop &optional (ledger (make-ledger)))
  "Install the data in an independently initialized kernel. Recreate
the dictionary of guard words and any released syntax from their saved inputs."
  (let* ((a (workshop-state shop)) (v (agenda-vocab a)) (*library* nil))
    (assert (zerop (hash-table-count (kernel-library-entries *kernel*))))
    (dolist (form (agenda-entries a)) (define-entry (form-entry form)))
    (assert (equal (agenda-active a) (dictionary-scope a (agenda-active a))))
    (assert (equal (agenda-composed a) (dictionary-scope a (agenda-composed a))))
    (load-agenda-policy (agenda-policy a))
    (when v
      (let* ((*library* (deployed-names a))
             (voc (build-vocabulary *library* :seed (getf v :seed))))
        (charge ledger :vocabulary (vocabulary-cells voc))
        (assert (and (equal (getf v :scope) *library*)
                     (equalp (getf v :dictionary) (word-dictionary voc))))
        (setf (workshop-vocabulary shop) voc)))
    (setf (workshop-productions shop)
          (when (agenda-grammar-through a)
            (compile-solution-history a (agenda-grammar-through a) ledger)))
    (values shop ledger)))

(defmacro with-workshop-model ((shop) &body body)
  (let ((s (gensym)) (a (gensym)))
    `(let* ((,s ,shop) (,a (workshop-state ,s))
            (*library* (deployed-names ,a)) (*scope-policy* (deployed-policy ,a (workshop-productions ,s)))
            (*vocabulary* (workshop-vocabulary ,s))
            (*use-wake* (and *vocabulary* t))
            ;; Compare and learn only from state that survives a checkpoint.
            (*position-table* nil) (*record* nil) (*use-problem-memo* :task)
            (*solvers* (mapcar #'restore-solver (agenda-inverses ,a)))
            (*law-solvers* *solvers*) (*use-laws* (and *solvers* t))
            (*function-laws* (mapcar #'restore-equation (agenda-equations ,a))))
       (with-orientations ((agenda-orientations ,a)) ,@body))))

(declaim (ftype function inspect-lifts))

(defun execute-discovery (shop job ledger)
  (let ((payload (ticket-payload job)))
    (ecase (ticket-kind job)
      (:solve (destructuring-bind (id stage mode) payload
                (if (eq mode :choose) (schedule-acquisition shop id stage ledger)
                    (learn-case shop id stage mode ledger))))
      (:abstract (learn-abstractions shop ledger))
      (:campaign (start-campaign shop ledger payload))
      (:ablate (campaign-next shop ledger))
      (:inspect (inspect-operation shop payload ledger))
      (:lift (inspect-lifts shop payload ledger))
      (:orient (inspect-orientations shop payload ledger))
      (:orientation (propose-orientation shop payload ledger))
      (:vocabulary (propose-vocabulary shop ledger))
      (:productions (propose-productions shop ledger))
      (:policy (propose-policy shop ledger))
      (:guards (propose-guards shop ledger))
      (:inverse (propose-inverse shop payload ledger))
      (:equations (propose-equations shop payload ledger)))))

(defun tally-job (a kind ledger)
  (dolist (pair (ledger-counts ledger))
    (charge (agenda-ledger a) (car pair) (cdr pair)))
  (let ((pair (assoc kind (agenda-statistics a))))
    (unless pair
      (setf pair (list kind 0 0))
      (push pair (agenda-statistics a)))
    (incf (second pair))
    (incf (third pair) (ledger-total ledger))))

(defun learn-retry-order (a job details work planner)
  (when (eq :solve (ticket-kind job))
    (let ((id (first (ticket-payload job))))
      (when (>= id (agenda-catalog-size a))
        (unless (agenda-retries a)
          (let ((n (length (agenda-coverage a))))
            (charge planner :forecast n)
            (setf (agenda-retries a) (make-retry-history :last (make-array n :initial-element nil)))))
        (charge planner :forecast (length (agenda-attempts a)))
        (retry-observe (agenda-retries a) id (cdr (assoc id (agenda-attempts a))) details work planner))))
  ;; Charge the planner once. Its work must not change a solver's
  ;; remaining allowance or the price attributed to a search mode.
  (when (plusp (ledger-total planner))
    (charge work :forecast (ledger-total planner))))

(defun discovery-step (shop)
  "Run one paid job, returning a portable audit event. NIL means that
the finite stream has been exhausted and all questions are resolved."
  (let* ((a (workshop-state shop))
         (start (get-internal-real-time)) (cpu (get-internal-run-time))
         (ledger (make-ledger))
         (planner (and *rank-retries* (null (agenda-stage a)) (make-ledger))))
    (replenish-discovery shop planner)
    (let ((job (choose-discovery a)))
      (unless job (return-from discovery-step nil))
      (let ((details (with-workshop-model (shop) (execute-discovery shop job ledger))))
        (when planner (learn-retry-order a job details ledger planner))
        (incf (agenda-steps a))
        (tally-job a (ticket-kind job) ledger)
        (when (or (zerop (mod (agenda-steps a) 64))
                  (> (hash-table-count (kernel-terms *kernel*)) 350000))
          (compact-terms))
        (let ((wall (/ (- (get-internal-real-time) start) (float internal-time-units-per-second 1d0)))
              (spent (/ (- (get-internal-run-time) cpu) (float internal-time-units-per-second 1d0))))
          (incf (agenda-wall a) wall)
          (incf (agenda-cpu a) spent)
          (list :step (agenda-steps a) :job (ticket-kind job) :payload (ticket-payload job)
                :epoch (agenda-epoch a) :round (agenda-round a)
                :new-time wall :cpu spent :wall (agenda-wall a)
                :work (ledger-total ledger) :counts (ledger-counts ledger)
                :total (ledger-total (agenda-ledger a))
                :archive (length (agenda-entries a))
                :solved (length (agenda-solutions a)) :active (length (deployed-names a))
                :details details))))))


;;; Depth-two questions on the same agenda. Form a grid of independently
;;; synthesized functions. A tested equation may also suggest ground
;;; programs: instantiate the free functions and check again on fresh
;;; inputs. No rewrite or subterm elimination is licensed by this.
(defun lift-frame (vars pools rows state ledger)
  ;; Cross the first two variables. Draw the remaining columns
  ;; independently instead of materializing an exponential grid.
  (let ((columns (loop for ts in pools collect (mapcar (lambda (f) (make-closure f nil)) ts))))
    (function-rows vars
      (loop for f in (first columns) append
        (loop for g in (second columns) append
          (loop for data in rows
                do (charge ledger :functions (length vars))
                collect (list* f g (append (loop for col in (cddr columns)
                                                 collect (nth (random (length col) state) col))
                                           data))))))))

(defun closure-panels (types state ledger)
  "One signature can supply several independent function columns.
Fit and check pools must be disjoint, including for repeated types."
  (let ((probes nil) (pools nil))
    (dolist (type (remove-duplicates types :test #'equal :from-end t))
      (let* ((args (second type))
             (rows (or (cdr (assoc args probes :test #'equal))
                       (let ((rows (loop repeat 12 collect (loop for tp in args collect (made-up-value tp state)))))
                         (push (cons args rows) probes)
                         rows)))
             (cols (loop for j below (length args)
                         collect (map 'simple-vector (lambda (r) (nth j r)) rows)))
             (pool (probe-closures type cols ledger :names (append *grammar* *library*))))
        (when (< (length pool) 8) (return-from closure-panels (values nil nil nil (length pool))))
        (push (cons type pool) pools)))
    (let ((columns (loop for tp in types collect (cdr (assoc tp pools :test #'equal)))))
      (values (loop for pool in columns collect (subseq pool 0 4))
              (loop for pool in columns collect (subseq pool 4 (min 10 (length pool))))
              (nreverse probes) (reduce #'min columns :key #'length)))))

(defun specialize-equation (law bindings frame ledger)
  (let* ((lhs (substitute-free (law-lhs law) bindings))
         (rhs (substitute-free (law-rhs law) bindings))
         (ground (make-law lhs rhs)))
    (when (and (not (eq lhs rhs)) (test-function-equation ground frame ledger))
      (equation-description ground))))

(defvar *nominate-contexts* nil
  "Offer a general expression from a function experiment for admission
as an ordinary definition. The equation itself never becomes a rewrite.")

(defun context-entry (term ledger)
  ;; Rename by first occurrence so reordering a law's parameters or
  ;; changing a local variable cannot produce a second definition.
  (let* ((vars (term-variables term)) (args (term-args term)))
    (charge ledger :context (+ (length vars) (ceiling (term-size term))))
    (when (and (eq (term-kind term) :app) (forest-data-p (term-type term))
               (every (lambda (v) (forest-input-p (term-type v))) vars)
               (find-if #'fn-type-p vars :key #'term-type)
               ;; A permutation of existing formals only renames a call.
               (not (and (= (length vars) (length args))
                         (every (lambda (x) (eq :var (term-kind x))) args)))
               (notany (lambda (d) (replay-entry-name-p (opdef-name d))) (term-definitions term)))
      (let* ((params (question-variables (mapcar #'term-type vars)))
             (body (canonical-term (substitute-free term (mapcar #'cons vars params))))
             (task (make-task :params params :returns (term-type body))))
        (values (entry-from-task task body :origin :context) body)))))

(defun nominate-context (a laws ledger)
  ;; Spend at most one nomination on this experiment. Measure the
  ;; price in the current vocabulary before allocating any new name.
  ;; Only a later intervention on other tasks can justify its use.
  (let* ((*names-in-scope* (scope-names))
         (choice nil) (source nil) (count 0) (price nil))
    (loop for law in laws for i from 0 for term = (first (tested-templates law))
          when term do
            (multiple-value-bind (entry body) (context-entry term ledger)
              (when entry
                (let ((bits (definition-bits entry body)))
                  (incf count)
                  (charge ledger :context bits)
                  (when (or (null price) (< bits price))
                    (setf price bits choice entry source i))))))
    (when choice
      ;; No budget exit after changing the archive. Do not schedule
      ;; another lift merely because an expression acquired a name.
      (charge ledger :context (1+ (length (agenda-entries a))))
      (multiple-value-bind (name new) (register-proposal a choice)
        (when new (nominate a name))
        (list :name name :new new :index source :bits price :choices count)))))

(defun specialize-lifted-laws (name laws vars fit check fresh ledger)
  ;; One bounded sample supplies both the general proposal and the
  ;; substitutions. Record every sampled equation, even if no concrete
  ;; substitution is supported by the independent rows.
  (let (equations ground candidates)
    (dolist (law laws)
      (when (= (length equations) 4) (return))
      (when (or (member name (term-operators (law-lhs law)))
                (member name (term-operators (law-rhs law))))
        (push (equation-description law) equations)
        (when *nominate-contexts* (push law candidates))
        (dotimes (i 4)
          (let* ((bindings (loop for v in vars for xs in fit for ys in check for j from 0
                                 collect (cons v (nth i (if (evenp j) xs ys)))))
                 (candidate (specialize-equation law bindings fresh ledger)))
            (when candidate (pushnew candidate ground :test #'equal))))))
    (values equations ground candidates)))

(defun probe-lifted-operation (shop name ledger)
  (let* ((a (workshop-state shop)) (state (agenda-prng a (+ 60000 (agenda-steps a))))
         (*library* (dictionary-scope a (append *library* (mapcar #'car (agenda-factors a)))))
         (types (mapcar #'second (entry-params (archive-entry name))))
         (functional (remove-if-not #'fn-type-p types)) (data (remove-if #'fn-type-p types))
         ;; X6 asks for at least two independently varied functions.
         (fs (if (cdr functional) functional (append functional functional)))
         (vars (question-variables (append fs data)))
         (inputs (loop repeat 10 collect (loop for tp in data collect (made-up-value tp state))))
         (fresh-inputs (nthcdr 4 inputs))
         (fresh (function-rows (nthcdr (length fs) vars) fresh-inputs)))
    (unless fs (return-from probe-lifted-operation (list :status :first-order)))
    (multiple-value-bind (fit check probes count) (closure-panels fs state ledger)
      (unless fit (return-from probe-lifted-operation (list :status :insufficient :arguments count)))
      (multiple-value-bind (laws raw size cutoff)
          (discover-function-laws (lift-frame vars fit (subseq inputs 0 4) state ledger)
                                  (lift-frame vars check fresh-inputs state ledger)
                                  (function-operators) probes ledger :depth 7 :budget 4000000)
        (multiple-value-bind (equations ground candidates)
            (specialize-lifted-laws name laws vars fit check fresh ledger)
          (let ((context (when candidates (nominate-context a candidates ledger))))
            (dolist (item ground)
              (unless (member item (agenda-lifted a) :test #'equal)
                (incf (agenda-expansion a))
                (push item (agenda-lifted a))))
            (when ground (enqueue-discovery a :equations 43 ground))
            (append (list :arguments count :classes size :raw raw :cutoff cutoff :general equations
                          :specialized ground)
                    (when context (list :context context)))))))))

(defun inspect-lifts (shop name ledger)
  (with-work-limit (ledger 6000000 (list :status :limited))
    (probe-lifted-operation shop name ledger)))

;;; Gate X7: Reflection — Unified *LIBRARY* Coarsening, Exact HOF AST-Fiber Pullbacks,
;;; Self-Referential :PROBLEMS Scope Guards, Problem Memo, and Derivation Counts under Ablation
;;; (docs/plan_v2c.md §7.2 step 1, §7.4, §10 Risk 5, §11.2 X7;
;;;  docs/coarsening_physics_and_biology.md §§4.1-4.6).
;;;
;;;   make x7-tasks public-tasks
;;;   sbcl --noinform --dynamic-space-size 6000 --script gates/x7.lisp [SUITE ...] [arms=A,B,...] [jobs=N] [every=K] [quick]
;;;
;;; Evaluates every reflection and coarsening mechanism under orthogonal & 4-column ablation with
;;; unified Total Cells = Learning + Search, strictly non-circular whole-family holdout
;;; (leave-family-out) or cross-stage splits, Pass-1 reserve completeness, and zero domain ASTs:
;;;
;;;   Suites:
;;;     replay      positive-control cohort (12 train -> 12 fresh-draw/permuted test tasks, 51 ops)
;;;     lifted      multi-route 51-operator lifted battery (120 tasks, 12 families, 6-fold LFO)
;;;     eclist      DreamCoder's 217 list tasks (56 families, 6-fold LFO, *library* = '())
;;;     lf250       List Function 250 (250 distinct functions, 5-fold holdout, *library* = '())
;;;     1darc-xfer  unseeded Stage-1 boundary tasks -> 1D-ARC (with sibling-family generality check)
;;;
;;;   Ablation Arms (including §4.1 4-column discipline: cold-p4, placebo, struct-noreplay, full):
;;;     0. Controls:        cold-p1 (prior=1), cold-p4 (cold floor, prior=4),
;;;                         placebo (unlearned placeholder ops + shuffled library + random task-hash gate)
;;;     1. Memo & Replay:   memo, replay, replay+memo
;;;     2. Derivation Cnts: op-order, name-price, route-policy, counts-all
;;;     3. Unified Library: struct-noreplay (Stages 1-3 ex-replay), full-noguard (Stages 1-2 + replay/memo,
;;;                         guards off), full (Stages 1-3 + replay/memo + policy),
;;;                         wake / full+wake (Stage 4 coarse macrostate fibers)
;;;
;;;   Verdict, on the :FULL arm alone: no defect in any arm; on `replay`, the :REPLAY and :MEMO
;;;   controls each spend fewer cells than cold-p4; on every other suite selected, :FULL is sound
;;;   on no fewer tasks than cold-p4; and on at least one of them it spends fewer cells or has a
;;;   speed-up above 1.05 on the tasks sound both ways. A run that leaves out the `replay` suite,
;;;   either control, or the :FULL arm of a selected suite has not put the criteria to the test:
;;;   it prints "incomplete" and exits with code 2. Exit code 0 is "passed", 1 is "FAILED".

(defparameter cl-user::*x7-script* *load-truename*)
(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

;;; --- CLI options & file paths ---

(defun x7-opt (key &optional default)
  (let ((prefix (concatenate 'string key "=")))
    (dolist (arg (rest sb-ext:*posix-argv*) default)
      (when (and (> (length arg) (length prefix)) (string= prefix arg :end2 (length prefix)))
        (return (subseq arg (length prefix)))))))

(defun x7-int-opt (key default)
  (let ((v (x7-opt key))) (if v (parse-integer v) default)))

(defun x7-flag-p (word)
  (not (null (member word (rest sb-ext:*posix-argv*) :test #'string=))))

(defun x7-split-csv (str)
  (loop for start = 0 then (1+ comma)
        for comma = (position #\, str :start start)
        for part = (subseq str start comma)
        when (plusp (length part)) collect part
        while comma))

(defun x7-file (control &rest args)
  (merge-pathnames (apply #'format nil control args) cl-user::*gates-directory*))

;;; --- Library loading, deterministic shuffling & whole-family holdout splits ---

(defun x7-load-library-names (lib-mode)
  (let ((*library* '()))
    (ecase lib-mode
      (:none '())
      (:lib51 (mapcar #'entry-name (load-library (library-path)))))))

(defun x7-shuffle-list (items seed)
  (let ((rng (sb-ext:seed-random-state seed))
        (vec (coerce items 'vector)))
    (loop for i from (1- (length vec)) downto 1
          do (rotatef (aref vec i) (aref vec (random (1+ i) rng))))
    (coerce vec 'list)))

(defun x7-family-of (form idx)
  (or (getf form :family) (intern (format nil "FAM-~d" idx) '#:lisploop2)))

(defun x7-make-folds (suite forms)
  "Build non-circular (TRAIN-INDICES . TEST-INDICES) folds:
   - REPLAY: train on x7r-train (0..11), test on x7r-test (12..23) (1 fold)
   - LF250:  each task f001..f250 is a distinct function -> 5 stratified index folds
   - LIFTED / ECLIST / 1DARC: greedy balanced whole-family holdout (6 folds, zero family overlap)."
  (cond
    ((string= suite "replay")
     (let ((tr '()) (te '()))
       (loop for form in forms for idx from 0
             do (if (string-equal "x7r-train" (symbol-name (x7-family-of form idx)))
                    (push idx tr)
                    (push idx te)))
       (list (cons (nreverse tr) (nreverse te)))))
    ((string= suite "lf250")
     (let ((k 5) (n (length forms)))
       (loop for f below k
             collect (cons (loop for i below n unless (= f (mod i k)) collect i)
                           (loop for i below n when (= f (mod i k)) collect i)))))
    (t
     (let ((by-fam (make-hash-table :test 'equal))
           (k 6))
       (loop for form in forms for idx from 0
             for fam = (symbol-name (x7-family-of form idx))
             do (push idx (gethash fam by-fam)))
       (let ((fams '()))
         (maphash (lambda (fam idxs) (push (cons fam (nreverse idxs)) fams)) by-fam)
         (setf fams (sort fams (lambda (a b)
                                 (or (> (length (cdr a)) (length (cdr b)))
                                     (and (= (length (cdr a)) (length (cdr b)))
                                          (string< (car a) (car b)))))))
         (let ((fold-fams (make-array k :initial-element '()))
               (fold-cnts (make-array k :initial-element 0)))
           (dolist (entry fams)
             (let ((best 0))
               (loop for f from 1 below k
                     when (< (svref fold-cnts f) (svref fold-cnts best))
                       do (setf best f))
               (push (car entry) (svref fold-fams best))
               (incf (svref fold-cnts best) (length (cdr entry)))))
           (loop for f below k
                 for held = (svref fold-fams f)
                 when held
                   collect (let ((tr '()) (te '()))
                             (loop for form in forms for idx from 0
                                   for fam = (symbol-name (x7-family-of form idx))
                                   do (if (member fam held :test #'string=)
                                          (push idx te)
                                          (push idx tr)))
                             (cons (nreverse tr) (nreverse te))))))))))

;;; --- Per-task summary of the derivation record & unified *LIBRARY* snapshot serialization ---
;;;
;;; X7-MERGE-RECORDS reconstructs the fold's training :PROBLEMS and :STEPS spaces and populates
;;; RECORD-ROOTS from the parallel training task forms (given rows only, zero held-out access) so
;;; Stage 3 self-referential scope-guard synthesis on :PROBLEMS has exact root problem columns
;;; (docs/coarsening_physics_and_biology.md §4.2-§4.4).

(defun x7-construct-tag (construct parent)
  (cond ((aggregate-key-of-construct construct))
        ((and (none-p parent) (not (none-p construct))) :projected)
        (t nil)))

(defun x7-serialize-record (rec)
  "Serialize settled REC into pure s-expressions preserving ON-ANSWER-PATH fills, PATH, SIG, REASON,
WINNER, per-problem SPENT, (:AGGREGATE F) / :PROJECTED construct tags, and :STEPS rows."
  (multiple-value-bind (problems pcols steps scols) (derivation rec)
    (let* ((np (space-n problems))
           (ns (space-n steps))
           (on-p (on-answer-path problems pcols))
           (parent (column-named 'parent pcols))
           (construct (column-named 'construct pcols))
           (req (column-named 'requirement pcols))
           (ans (column-named 'answer pcols))
           (pspent (column-named 'spent pcols))
           (pcol (column-named 'path pcols))
           (sig (column-named 'sig pcols))
           (rsn (column-named 'reason pcols))
           (win (column-named 'winner pcols))
           (paths-vec (record-paths rec))
           (sprob (column-named 'problem scols))
           (sroute (column-named 'route scols))
           (spred (column-named 'predicted scols))
           (sspent (column-named 'spent scols))
           (scls (column-named 'classes scols))
           (send (column-named 'ended scols)))
      (list :record-work (record-work rec)
            :problems
            (loop for p below np
                  for par = (svref parent p)
                  for on = (and (svref on-p p) t)
                  for w = (svref win p)
                  for fill = (and on (hole-fill-term (svref req p) (svref ans p)))
                  collect (list (if (none-p par) nil par)
                                (x7-construct-tag (svref construct p) par)
                                (aref paths-vec (svref pcol p))
                                (svref pspent p)
                                (svref sig p)
                                (svref rsn p)
                                (and fill t)
                                (if (or (not fill) (none-p w)) nil w)
                                (and fill
                                     (list (term->sexp fill)
                                           (loop for v in (term-variables fill)
                                                 collect (cons (term-head v) (term-type v)))
                                           (term-type fill)))))
            :steps
            (loop for s below ns
                  for r = (svref sroute s)
                  for pr = (svref spred s)
                  collect (list (svref sprob s)
                                (if (none-p r) nil r)
                                (if (none-p pr) nil pr)
                                (svref sspent s)
                                (svref scls s)
                                (svref send s)))))))

(defun x7-intern-chain (chain rec)
  (let ((table (record-path-ids rec)))
    (or (gethash chain table)
        (let ((id (length (record-paths rec))))
          (vector-push-extend chain (record-paths rec))
          (setf (gethash chain table) id)))))

(defun x7-reconstruct-construct (ctag)
  (cond ((null ctag) *none*)
        ((eq ctag :projected) (app '= (hole '?h :int) (wanted :int)))
        ((and (consp ctag) (eq :aggregate (first ctag)))
         (let ((fn (second ctag))
               (idx (var 'v0 :int)))
           (if (gethash fn (kernel-opdefs *kernel*))
               (app '= (app fn (app 'tabulate (const 0 :int) (lam (list idx) (hole '?e :int))))
                    (wanted :int))
               *none*)))
        (t *none*)))

(defun x7-form-root-problem (form)
  "Construct a side-effect-free root PROBLEM struct from FORM's given rows (zero held-out access)."
  (let* ((tk (read-task (getf form :name) (getf form :params)
                        (getf form :returns) (getf form :rows)))
         (rows (task-rows tk)))
    (%make-problem :space (make-space (length rows) :name (task-name tk))
                   :leaves (loop for v in (task-params tk) for k from 0
                                 collect (cons v (map 'simple-vector (lambda (row) (nth k (car row))) rows)))
                   :type (task-returns tk)
                   :target (map 'simple-vector #'cdr rows))))

(defun x7-merge-records (summaries &optional train-forms)
  "Reconstruct one RECORD strictly from the training task record SUMMARIES of a fold, populating
RECORD-ROOTS from parallel TRAIN-FORMS for Stage 3 scope-guard synthesis."
  (let ((rec (make-record)))
    (loop for sum in summaries
          for form = (pop train-forms)
          when sum do
            (incf (record-work rec) (or (getf sum :record-work) 0))
            (let ((p-off (length (record-problems rec))))
              (when form
                (setf (gethash p-off (record-roots rec)) (x7-form-root-problem form)))
              (dolist (prow (getf sum :problems))
                (destructuring-bind (par ctag chain pspent sig rsn on win fspec) prow
                  (let ((pid (x7-intern-chain chain rec))
                        (cterm (x7-reconstruct-construct ctag)))
                    (if (and on fspec)
                        (let* ((ftm (parse-term (first fspec) (second fspec) (third fspec)))
                               (ftp (third fspec)))
                          (vector-push-extend
                           (vector (if par (+ p-off par) *none*) cterm
                                   (app '= (hole '?h ftp) (wanted ftp))
                                   1 1 pspent 1 (app '= ftm (wanted ftp)) *none*
                                   pid sig rsn (or win *none*))
                           (record-problems rec)))
                        (vector-push-extend
                         (vector (if par (+ p-off par) *none*) cterm
                                 (app '= (hole '?h :int) (wanted :int))
                                 1 1 pspent (if (= rsn 4) 0 2) *none* *none*
                                 pid sig rsn *none*)
                         (record-problems rec))))))
              (dolist (srow (getf sum :steps))
                (destructuring-bind (sp r pr spent cls ended) srow
                  (vector-push-extend
                   (vector (+ p-off sp) (or r *none*) (or pr *none*) spent cls ended)
                   (record-steps rec))))))
    rec))

(defun x7-ht->alist (ht)
  (let ((acc '()))
    (when ht (maphash (lambda (k v) (push (cons k v) acc)) ht))
    (nreverse acc)))

(defun x7-serialize-entry (e)
  (list :name (entry-name e) :params (entry-params e) :returns (entry-returns e)
        :program (entry-program e) :origin (entry-origin e)
        :evidence (entry-evidence e) :note (entry-note e) :guard (entry-guard e)))

(defun x7-placebo-entry-specs ()
  "Unlearned domain-agnostic placeholder *LIBRARY* entries (§4.1 & §4.4 placebo control;
docs/x7_audit.md §§2.2, 9.3)."
  (list (list :name 'placebo_lm0 :params '(($0 (:seq :int))) :returns :int
              :program '(try (at $0 0) 0) :origin :landmark :note :reflected)
        (list :name 'placebo_op1 :params '(($0 (:seq :int)) ($1 :int)) :returns '(:seq :int)
              :program '(tabulate (length $0) (lambda (v0) (+ (at $0 v0) (+ $1 97))))
              :origin :found :note :reflected)))

(defun x7-write-snapshot (path entries policy learn-cells &optional train-memo)
  (with-open-file (out path :direction :output :if-exists :supersede)
    (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil))
      (prin1 (list :learn-cells learn-cells
                   :entries (mapcar (lambda (e) (if (entry-p e) (x7-serialize-entry e) e)) entries)
                   :policy (x7-ht->alist policy)
                   :train-memo train-memo)
             out)
      (terpri out))))

(defun x7-load-snapshot (path)
  "Reset reflection tables and install serialized *LIBRARY* entries (compiled forward + AST backward
+ compiled Stage 3 scope guard) and route-policy counts from PATH."
  (clear-reflection)
  (when (and path (plusp (length path)) (probe-file path))
    (let ((snap (first (read-forms path)))
          (loaded '()))
      (dolist (kv (getf snap :policy))
        (setf (gethash (car kv) (kernel-route-policy *kernel*)) (cdr kv)))
      (dolist (spec (getf snap :entries))
        (let ((e (make-entry :name (getf spec :name) :params (getf spec :params)
                             :returns (getf spec :returns) :program (getf spec :program)
                             :origin (getf spec :origin) :evidence (getf spec :evidence)
                             :note (or (getf spec :note) :reflected) :guard (getf spec :guard))))
          (define-entry e)
          (push e loaded)))
      (values (or (getf snap :learn-cells) 0)
              (getf snap :train-memo)
              (nreverse loaded)))))

(defun x7-seed-memo-from-train (train-memo forms ledger)
  "Populate (KERNEL-PROBLEM-MEMO *KERNEL*) from training tasks (IDX . PROGRAM-SEXP) solved on
given rows (zero held-out access), charging exact canonicalization cells to LEDGER."
  (when (and *use-problem-memo* train-memo forms)
    (dolist (pair train-memo)
      (destructuring-bind (idx . psexp) pair
        (let ((form (and psexp (< idx (length forms)) (nth idx forms))))
          (when form
            (let* ((task (read-task (getf form :name) (getf form :params)
                                    (getf form :returns) (getf form :rows)))
                   (rows (task-rows task))
                   (*search* (make-search-state :ledger ledger
                                                :alternates (make-hash-table :test 'eq)
                                                :extra-constants (extract-recurring-int-constants rows)))
                   (*names-in-scope* (and *price-by-names* (scope-names)))
                   (*name-prices* (and (eq *price-by-names* :use) (use-prices)))
                   (p (root-problem task rows))
                   (env (loop for v in (task-params task)
                              collect (cons (term-head v) (term-type v))))
                   (sol (ignore-errors (parse-term psexp env (task-returns task)))))
              (when (and sol (memoizable-problem-p p))
                (setf (problem-memo-probe p) (build-problem-memo-key p ledger)
                      (problem-solution p) sol)
                (store-problem-memo p)))))))))

(defun x7-reflect-for-arm (arm rec lib-names)
  "Run ONLY the reflection learner(s) required by ARM inside an isolated FRESH-KERNEL so unified
Learning + Search cell accounting charges each ablated mechanism its exact learning cost
(docs/plan_v2c.md §11.2 X7; docs/coarsening_physics_and_biology.md §4.1-§4.5)."
  (let ((*kernel* (fresh-kernel))
        (*library* (copy-list lib-names))
        (ledger (make-ledger))
        (cache (make-hash-table :test 'equal))
        (empty (make-hash-table :test 'equal)))
    (ecase arm
      ((:memo :wake)
       (values '() empty 0))
      (:placebo
       (values (x7-placebo-entry-specs) empty 0))
      ((:replay :replay+memo)
       (let ((reps (reflect-library-entries rec :min-tasks 999999 :max-entries 0 :max-hof 0
                                                :replay-min-tasks 1 :max-replay 32
                                                :ledger ledger :probe-cache cache)))
         (values reps empty (+ (record-work rec) (ledger-total ledger)))))
      ((:op-order :name-price :route-policy :counts-all)
       (let ((pol (reflect-policy rec :ledger ledger)))
         (values '() pol (+ (record-work rec) (ledger-total ledger)))))
      (:struct-noreplay
       (multiple-value-bind (entries hofs pol lcells)
           (reflect-record rec :min-tasks 2 :replay-min-tasks nil :max-replay 0
                               :synthesize-guards t :install t :clear t)
         (declare (ignore hofs))
         (values entries pol lcells)))
      ((:full-noguard :full-nominton)
       (multiple-value-bind (entries hofs pol lcells)
           (reflect-record rec :min-tasks 2 :replay-min-tasks 1
                               :synthesize-guards nil :install t :clear t)
         (declare (ignore hofs))
         (values entries pol lcells)))
      ((:full :full-nosym :full+wake :full+laws :full+dual :full+clique :full+sym)
       (multiple-value-bind (entries hofs pol lcells)
           (reflect-record rec :min-tasks 2 :replay-min-tasks 1
                               :synthesize-guards t :install t :clear t)
         (declare (ignore hofs))
         (values entries pol lcells))))))

;;; --- Suite definitions & unseeded Stage-1 boundary task generator (zero domain ASTs) ---

(defun x7-stage1-boundary-forms ()
  "Load charts-stage1.sexp when present, else generate 20 pure I/O boundary-index tasks from a fixed
seed (first/last nonzero index and span width) with zero domain ASTs."
  (let ((p3-s1 (x7-file "../../docs/claim_c_phase3/data/charts-stage1.sexp")))
    (if (probe-file p3-s1)
        (read-forms p3-s1)
        (let ((rng (sb-ext:seed-random-state 20261214))
              (forms '()))
          (flet ((mk-rows (n mode)
                   (loop repeat n
                         collect (let* ((lp (random 4 rng))
                                        (rp (random 4 rng))
                                        (w (if (zerop (random 5 rng)) 0 (+ 1 (random 5 rng))))
                                        (len (max 2 (+ lp w rp)))
                                        (xs (make-list len :initial-element 0)))
                                   (dotimes (i w)
                                     (setf (nth (+ lp i) xs) (+ 1 (random 8 rng))))
                                   (list (list xs)
                                         (ecase mode
                                           (:first (if (zerop w) len lp))
                                           (:last  (if (zerop w) -1 (+ lp w -1)))))))))
            (dotimes (k 10)
              (push (list :name (intern (format nil "X7-S1-FIRST-~2,'0d" k) '#:lisploop2)
                          :family 's1-first :params '((x0 (:seq :int))) :returns :int
                          :rows (mk-rows 12 :first) :held-out (mk-rows 50 :first))
                    forms)
              (push (list :name (intern (format nil "X7-S1-LAST-~2,'0d" k) '#:lisploop2)
                          :family 's1-last :params '((x0 (:seq :int))) :returns :int
                          :rows (mk-rows 12 :last) :held-out (mk-rows 50 :last))
                    forms)))
          (nreverse forms)))))

(defun x7-suite-spec (suite quick-p every)
  "Return plist (:FORMS :BUDGET :LIB-MODE :STAGE1-FORMS :CHECK-FAMILY-P :DESC)."
  (flet ((sample (forms k)
           (if (<= k 1)
               forms
               (loop for f in forms for i from 0 when (zerop (mod i k)) collect f))))
    (cond
      ((string= suite "replay")
       (list :forms (read-forms (x7-file "results/tasks/x7-replay.sexp"))
             :budget (if quick-p 4000000 10000000)
             :lib-mode :lib51
             :desc "Replay & Memo positive control (12 train -> 12 fresh/permuted test, 51 ops)"))
      ((string= suite "lifted")
       (list :forms (sample (read-forms (x7-file "results/tasks/x7-lifted.sexp"))
                            (if (and quick-p (= every 1)) 2 every))
             :budget (if quick-p 5000000 15000000)
             :lib-mode :lib51
             :desc "Multi-route 51-operator lifted library battery (12 families, 6-fold LFO)"))
      ((string= suite "eclist")
       (list :forms (sample (read-forms (x7-file "results/tasks/public/eclist.sexp"))
                            (if (and quick-p (= every 1)) 5 every))
             :budget (if quick-p 16000000 50000000)
             :lib-mode :none
             :desc "DreamCoder list tasks (217 tasks, 56 families, 6-fold LFO)"))
      ((string= suite "lf250")
       (list :forms (sample (read-forms (x7-file "results/tasks/public/lf250.sexp"))
                            (if (and quick-p (= every 1)) 5 every))
             :budget (if quick-p 15000000 50000000)
             :lib-mode :none
             :desc "List Function 250 (250 distinct functions, 5-fold holdout)"))
      ((string= suite "1darc-xfer")
       (list :forms (sample (read-forms (x7-file "results/tasks/public/1darc.sexp"))
                            (if (and quick-p (= every 1)) 10 every))
             :stage1-forms (x7-stage1-boundary-forms)
             :budget (if quick-p 8000000 20000000)
             :lib-mode :none
             :check-family-p t
             :desc "Unseeded Stage-1 boundary synthesis -> 1D-ARC transfer + sibling-family check"))
      (t (error "Unknown X7 suite ~s" suite)))))

;;; --- Solving a single task form & arm configuration ---

(defun x7-apply-placebo-task-gate (task-name entries)
  "Deterministic 50/50 task-name hash gate for the :PLACEBO control (§4.1 & §4.4): admits placebo
entries on even hashes and defers them to Pass-1 reserve on odd hashes."
  (let ((admit-p (evenp (sxhash (symbol-name task-name)))))
    (dolist (e entries)
      (setf (entry-guard e) (if admit-p nil 'false)
            (entry-guard-fn e) (if admit-p nil (constantly nil))))))

(defun x7-solve-one (idx form budget &key capture-record)
  (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows)))
         (types (mapcar #'term-type (task-params task)))
         (held (loop for (inputs output) in (getf form :held-out)
                     collect (cons (mapcar #'read-value inputs types)
                                   (read-value output (task-returns task)))))
         (rec (and capture-record (make-record)))
         (*record* rec)
         (outcome (solve-task task :budget budget))
         (program (outcome-program outcome))
         (score (and program
                     (count-if (lambda (row) (cell= (cdr row) (program-value program task row))) held)))
         (verd (verdict outcome score (length held))))
    (list :idx idx
          :name (getf form :name)
          :family (x7-family-of form idx)
          :verdict verd
          :cells (outcome-work outcome)
          :seconds (outcome-seconds outcome)
          :program (and program (term->sexp program))
          :params (loop for p in (task-params task) collect (cons (term-head p) (term-type p)))
          :returns (task-returns task)
          :record (and rec (x7-serialize-record rec)))))

(defun x7-full-like-arm-p (arm)
  (not (null (member arm '(:full :full-nosym :full+wake :full+laws :full+dual :full+clique :full+sym)))))

(defun x7-call-with-arm (arm thunk)
  "Bind the orthogonal ablation switches for ARM and invoke THUNK."
  (let* ((full-p (x7-full-like-arm-p arm))
         (*targetless-route-prior* (if (eq arm :cold-p1) 1 4))
         (*use-replay*       (or full-p (and (member arm '(:replay :replay+memo :full-noguard :full-nominton)) t)))
         (*use-problem-memo* (or full-p (and (member arm '(:memo :replay+memo :full-noguard :full-nominton)) t)))
         (*use-scope-order*  (or full-p (and (member arm '(:op-order :counts-all :struct-noreplay :full-noguard :full-nominton)) t)))
         (*price-by-names*   (and (eq arm :name-price) :use))
         (*use-route-policy* (or full-p (and (member arm '(:route-policy :counts-all :struct-noreplay :full-noguard :full-nominton)) t)))
         (*use-hof-routes*   (or full-p (and (member arm '(:placebo :struct-noreplay :full-noguard :full-nominton)) t)))
         (*use-scope-guards* (or full-p (and (member arm '(:placebo :struct-noreplay)) t)))
         ;; The wake arms must run the wake store. They used to bind *DEFER-MODE* to :LABELS, the
         ;; older level-order strategy, under which KW-ATTACH-BANK returns at once (wake.lisp):
         ;; those arms never attached a bank (weekend-second-audit.md section 4.3, on branch
         ;; weekend-astra).
         (*use-wake*         (and (member arm '(:wake :full+wake)) t))
         (*defer-mode*       (if (member arm '(:wake :full+wake)) nil *defer-mode*))
         (*use-symmetry*     (not (eq arm :full-nosym)))
         (*use-laws*         (cond ((member arm '(:full+laws :full+sym)) t)
                                   ((eq arm :full-nosym) nil)
                                   (t *use-laws*)))
         (*use-dual-charts*  (cond ((member arm '(:full+dual :full+sym)) t)
                                   ((eq arm :full-nosym) nil)
                                   (t *use-dual-charts*)))
         (*use-clique-cuts*  (cond ((member arm '(:full+clique :full+sym)) t)
                                   ((eq arm :full-nosym) nil)
                                   (t *use-clique-cuts*))))
    (funcall thunk)))

;;; --- Worker entrypoints (spawned in parallel by master) ---

(defun x7-worker-cold ()
  (let* ((suite (x7-opt "suite"))
         (quick-p (x7-flag-p "quick"))
         (every (x7-int-opt "every" 1))
         (spec (x7-suite-spec suite quick-p every))
         (forms (if (x7-flag-p "stage1") (getf spec :stage1-forms) (getf spec :forms)))
         (budget (if (x7-flag-p "stage1") 5000000 (getf spec :budget)))
         (lib-names (if (x7-flag-p "stage1") '() (x7-load-library-names (getf spec :lib-mode))))
         (prior (x7-int-opt "prior" 4))
         (capture-p (x7-flag-p "capture"))
         (shard-str (x7-opt "shard" "0/1"))
         (slash (position #\/ shard-str))
         (shard-i (parse-integer shard-str :end slash))
         (shard-n (parse-integer shard-str :start (1+ slash)))
         (out-path (x7-opt "out")))
    (setf *solvers* (integer-solvers))
    (let ((*library* (copy-list lib-names))
          (*targetless-route-prior* prior))
      (clear-reflection)
      (with-open-file (out out-path :direction :output :if-exists :supersede)
        (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil))
          (loop for form in forms for idx from 0
                when (= shard-i (mod idx shard-n))
                  do (compact-terms)
                     (prin1 (x7-solve-one idx form budget :capture-record capture-p) out)
                     (terpri out)
                     (finish-output out)))))))

(defun x7-worker-fold ()
  (let* ((suite (x7-opt "suite"))
         (quick-p (x7-flag-p "quick"))
         (every (x7-int-opt "every" 1))
         (spec (x7-suite-spec suite quick-p every))
         (forms (getf spec :forms))
         (budget (getf spec :budget))
         (arm (intern (string-upcase (x7-opt "arm")) :keyword))
         (base-lib (x7-load-library-names (getf spec :lib-mode)))
         (lib-names (if (and base-lib (eq arm :placebo))
                        (x7-shuffle-list base-lib 20261210)
                        base-lib))
         (indices-path (x7-opt "indices"))
         (snap-path (x7-opt "snap"))
         (out-path (x7-opt "out"))
         (test-indices (first (read-forms indices-path))))
    (setf *solvers* (integer-solvers))
    (let ((*library* (copy-list lib-names)))
      (multiple-value-bind (lcells train-memo loaded-entries) (x7-load-snapshot snap-path)
        (declare (ignore lcells))
        (let* ((*vocabulary* (when (and (member arm '(:wake :full+wake)) *library*)
                               (build-vocabulary *library*)))
               (vcells (if *vocabulary* (vocabulary-cells *vocabulary*) 0))
               (has-new-ops (some (lambda (e) (not (eq :replay (entry-origin e)))) loaded-entries)))
          (x7-call-with-arm
           arm
           (lambda ()
             (let ((sym-cells 0)
                   (new-ops (remove-if (lambda (nm) (member nm base-lib :test #'eq)) *library*)))
               (cond ((eq *use-laws* t)
                      (multiple-value-bind (ls lw) (law-solvers *library* *solvers*)
                        (setf *law-solvers* ls)
                        (if (null base-lib)
                            (incf sym-cells lw)
                            (incf sym-cells (if (search "-f0." snap-path)
                                                lw
                                                (nth-value 1 (library-solvers new-ops)))))))
                     ((and *use-symmetry* has-new-ops (not (member arm '(:cold-p4 :placebo))))
                      (let ((*library* (copy-list base-lib))) (scope-sym-catalog))
                      (let ((base-work (scope-reorient-work)))
                        (scope-sym-catalog)
                        (incf sym-cells (- (scope-reorient-work) base-work)))))
               (when (eq *use-dual-charts* t) (scope-dual-charts))
               (when (eq *use-clique-cuts* t) (scope-qsolvers))
               (when (and (or (eq *use-dual-charts* t) (eq *use-clique-cuts* t))
                          (or (null base-lib) (search "-f0." snap-path)))
                 (incf sym-cells (scope-reorient-work)))
               (incf vcells sym-cells))
             (x7-seed-memo-from-train train-memo forms (make-ledger))
             (let ((rows '()))
               (dolist (idx test-indices)
                 (compact-terms)
                 (let ((form (nth idx forms)))
                   (when (eq arm :placebo)
                     (x7-apply-placebo-task-gate (getf form :name) loaded-entries))
                   (push (x7-solve-one idx form budget :capture-record nil) rows)))
               (with-open-file (out out-path :direction :output :if-exists :supersede)
                 (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil))
                   (prin1 (list :arm arm
                                :vocab-cells vcells
                                :has-new-ops has-new-ops
                                :rows (nreverse rows))
                          out)
                   (terpri out)))))))))))

;;; --- Parallel process pool ---

(defun x7-run-pool (cmd-specs max-jobs)
  "Run CMD-SPECS = ((LABEL ARGS LOG-PATH) ...) with at most MAX-JOBS concurrent SBCL workers."
  (let ((pending (copy-list cmd-specs))
        (running '()))
    (labels ((launch-next ()
               (destructuring-bind (label args log-path) (pop pending)
                 (ensure-directories-exist log-path)
                 (let ((proc (sb-ext:run-program
                              sb-ext:*runtime-pathname*
                              (append (list "--core" (sb-ext:native-namestring sb-ext:*core-pathname*)
                                            "--noinform" "--dynamic-space-size" "13000"
                                            "--script" (sb-ext:native-namestring cl-user::*x7-script*))
                                      args)
                              :wait nil :error :output :if-output-exists :supersede
                              :output log-path)))
                   (push (list proc label log-path) running))))
             (reap-finished ()
               (let ((still '()))
                 (dolist (item running)
                   (destructuring-bind (proc label log-path) item
                     (if (sb-ext:process-alive-p proc)
                         (push item still)
                         (unless (eql 0 (sb-ext:process-exit-code proc))
                           (format t "~&X7 worker ~a failed (exit ~a); log at ~a~%"
                                   label (sb-ext:process-exit-code proc) log-path)
                           (when (probe-file log-path)
                             (with-open-file (in log-path)
                               (loop repeat 20 for line = (read-line in nil nil) while line
                                     do (format t "  ~a~%" line))))
                           (sb-ext:exit :code 2)))))
                 (setf running still))))
      (loop while (or pending running)
            do (loop while (and pending (< (length running) max-jobs))
                     do (launch-next))
               (reap-finished)
               (when running (sleep 0.05))))))

;;; --- 1D-ARC sibling-family generality & cross-domain Stage 3 guard diagnostics ---

(defun x7-1darc-family-general-count (rows all-forms &optional snap-file)
  "Count :SOUND programs in ROWS that also fit every given and held-out row of >= 90% of all
sibling tasks in the same 1D-ARC family (installing SNAP-FILE entries so Stage-1 *LIBRARY* calls
parse and evaluate cleanly)."
  (let ((*kernel* (fresh-kernel))
        (*library* '())
        (by-fam (make-hash-table :test 'equal))
        (general 0))
    (when snap-file (x7-load-snapshot snap-file))
    (dolist (form all-forms)
      (let* ((fam (symbol-name (getf form :family)))
             (task (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows)))
             (types (mapcar #'term-type (task-params task)))
             (hrows (loop for (in out) in (getf form :held-out)
                          collect (cons (mapcar #'read-value in types)
                                        (read-value out (task-returns task))))))
        (push (cons task (append (task-rows task) hrows)) (gethash fam by-fam))))
    (dolist (r rows general)
      (when (and (eq :sound (getf r :verdict)) (getf r :program))
        (let* ((fam (symbol-name (getf r :family)))
               (siblings (gethash fam by-fam))
               (prog (ignore-errors (parse-term (getf r :program) (getf r :params) (getf r :returns))))
               (fit-sibs (and prog
                              (count-if (lambda (sib)
                                          (fits-rows-p prog (car sib) (cdr sib)))
                                        siblings))))
          (when (and fit-sibs (plusp (length siblings))
                     (>= (* 10 fit-sibs) (* 9 (length siblings))))
            (incf general)))))))

(defun x7-report-stage3-cross-domain-guards (snap-file arc-forms)
  "Report Stage 3 self-referential :PROBLEMS scope-guard admission/rejection rates for Stage-1
landmarks across 1D-ARC (matching) vs DreamCoder and LF250 (non-matching; §4.4 Stage 3 gate)."
  (let ((*kernel* (fresh-kernel))
        (*library* '()))
    (multiple-value-bind (lc tm entries) (x7-load-snapshot snap-file)
      (declare (ignore lc tm))
      (let ((lms (remove-if (lambda (e) (member (entry-origin e) '(:replay :hof))) entries)))
        (when lms
          (format t "Stage-3 :PROBLEMS scope guards (~d Stage-1 landmarks):" (length lms))
          (dolist (pair (list (cons "1D-ARC" arc-forms)
                              (cons "DreamCoder" (let ((p (x7-file "results/tasks/public/eclist.sexp")))
                                                   (and (probe-file p) (read-forms p))))
                              (cons "LF250" (let ((p (x7-file "results/tasks/public/lf250.sexp")))
                                              (and (probe-file p) (read-forms p))))))
            (when (cdr pair)
              (let ((adm 0) (n (length (cdr pair))))
                (dolist (f (cdr pair))
                  (let ((rp (x7-form-root-problem f)))
                    (when (some (lambda (e) (entry-admitted-on-root-p rp (entry-name e))) lms)
                      (incf adm))))
                (format t " ~a admit ~,1f% (reject ~,1f%);"
                        (car pair) (* 100d0 (/ adm (max 1 n)))
                        (* 100d0 (- 1d0 (/ adm (max 1 n))))))))
          (terpri))))))

;;; --- Suite runner & ablation table printer ---

(defparameter *x7-default-arms*
  '(:cold-p1 :cold-p4 :placebo :memo :replay :replay+memo :op-order :name-price :route-policy
    :counts-all :struct-noreplay :full-noguard :full))

(defun x7-run-cold-pass (suite workdir jobs prior &key capture stage1 quick every)
  (let* ((tag (format nil "~a-~:[main~;s1~]-p~d" suite stage1 prior))
         (njobs (max 1 (min jobs 32)))
         (cmds (loop for i below njobs
                     for out = (format nil "~a/~a.part-~d.sexp" workdir tag i)
                     for log = (format nil "~a/~a.log-~d.txt" workdir tag i)
                     collect (list (format nil "~a/~d" tag i)
                                   (append (list "worker=cold"
                                                 (format nil "suite=~a" suite)
                                                 (format nil "prior=~d" prior)
                                                 (format nil "every=~d" every)
                                                 (format nil "shard=~d/~d" i njobs)
                                                 (format nil "out=~a" out))
                                           (and capture (list "capture"))
                                           (and stage1 (list "stage1"))
                                           (and quick (list "quick")))
                                   log))))
    (x7-run-pool cmds njobs)
    (let ((rows (loop for i below njobs
                      for out = (format nil "~a/~a.part-~d.sexp" workdir tag i)
                      append (prog1 (read-forms out) (ignore-errors (delete-file out))))))
      (dotimes (i njobs)
        (ignore-errors (delete-file (format nil "~a/~a.log-~d.txt" workdir tag i))))
      (sort rows #'< :key (lambda (r) (getf r :idx))))))

(defun x7-summarize-arm (arm rows learn-cells base-map &key family-forms snap-file)
  (let ((sound 0) (imp 0) (undet 0) (unsolved 0) (defect 0)
        (search-cells 0)
        (mutual-n 0) (mutual-base 0) (mutual-arm 0))
    (dolist (r rows)
      (let ((v (getf r :verdict))
            (c (getf r :cells))
            (b (gethash (getf r :idx) base-map)))
        (incf search-cells c)
        (case v
          (:sound (incf sound))
          (:impostor (incf imp))
          ((:underdetermined :underdetermined-with-a-fit) (incf undet))
          (:defect (incf defect))
          (t (incf unsolved)))
        (when (and (eq v :sound) b (eq :sound (getf b :verdict)))
          (incf mutual-n)
          (incf mutual-base (getf b :cells))
          (incf mutual-arm c))))
    (list :arm arm
          :tasks (length rows)
          :sound sound :impostors imp :undetermined undet :unsolved unsolved :defects defect
          :search-cells search-cells
          :learn-cells learn-cells
          :total-cells (+ search-cells learn-cells)
          :mutual-n mutual-n
          :mutual-ratio (if (plusp mutual-arm) (/ (float mutual-base 1d0) mutual-arm) 1d0)
          :family-general (and family-forms (x7-1darc-family-general-count rows family-forms snap-file)))))

(defun x7-run-suite (suite arms jobs quick every workdir)
  (let* ((t0 (get-internal-real-time))
         (spec (x7-suite-spec suite quick every))
         (forms (getf spec :forms))
         (folds (x7-make-folds suite forms))
         (test-set (let ((ht (make-hash-table :test 'eql)))
                     (dolist (f folds ht) (dolist (i (cdr f)) (setf (gethash i ht) t)))))
         (lib-names (x7-load-library-names (getf spec :lib-mode)))
         (check-fam-p (getf spec :check-family-p))
         (all-1darc-forms (and check-fam-p (read-forms (x7-file "results/tasks/public/1darc.sexp")))))
    (format t "~%====================================================================================================~%")
    (format t "SUITE ~:@(~a~): ~a~%" suite (getf spec :desc))
    (format t "Tasks: ~d total (~d scored across ~d non-circular fold~:p) | Library: ~d ops | Budget: ~:d cells~%"
            (length forms) (hash-table-count test-set) (length folds)
            (length lib-names) (getf spec :budget))
    (format t "====================================================================================================~%")
    (finish-output)
    ;; 1. Run cold-p4 across all tasks (capturing per-task records for training folds!)
    (let* ((p4-all (x7-run-cold-pass suite workdir jobs 4 :capture t :quick quick :every every))
           (p4-by-idx (let ((ht (make-hash-table :test 'eql)))
                        (dolist (r p4-all ht) (setf (gethash (getf r :idx) ht) r))))
           (p4-test (loop for r in p4-all when (gethash (getf r :idx) test-set) collect r))
           ;; Stage-1 unseeded boundary synthesis for 1darc-xfer
           (s1-forms (getf spec :stage1-forms))
           (s1-rows (and s1-forms
                         (x7-run-cold-pass suite workdir jobs 4 :capture t :stage1 t :quick quick :every 1)))
           (s1-solved (if s1-rows (count :sound s1-rows :key (lambda (r) (getf r :verdict))) 0))
           (s1-search-cells (if s1-rows (reduce #'+ s1-rows :key (lambda (r) (getf r :cells))) 0))
           (p1-test (and (member :cold-p1 arms)
                         (loop for r in (x7-run-cold-pass suite workdir jobs 1 :capture nil :quick quick :every every)
                               when (gethash (getf r :idx) test-set) collect r)))
           (active-arms (remove-if (lambda (a) (member a '(:cold-p1 :cold-p4))) arms))
           (learn-by-arm (make-hash-table :test 'eq))
           (s1-guard-snap nil)
           (fold-cmds '())
           (fold-outs '()))
      (when s1-rows
        (format t "Stage-1 unseeded boundary synthesis: ~d/~d sound (~:d search cells)~%"
                s1-solved (length s1-rows) s1-search-cells))
      ;; 2. Build per-fold snapshots strictly from training records (or Stage-1 records on 1darc-xfer)
      (let ((*library* (copy-list lib-names)))
        (loop for (train-idxs . test-idxs) in folds for f from 0
              for idx-file = (format nil "~a/~a-f~d-idxs.sexp" workdir suite f)
              for train-recs = (if s1-rows
                                   (mapcar (lambda (r) (getf r :record)) s1-rows)
                                   (mapcar (lambda (i) (getf (gethash i p4-by-idx) :record)) train-idxs))
              for train-forms = (if s1-rows
                                    s1-forms
                                    (mapcar (lambda (i) (nth i forms)) train-idxs))
              for train-memo = (and (null s1-rows)
                                    (loop for i in train-idxs
                                          for r = (gethash i p4-by-idx)
                                          when (and r (getf r :program))
                                            collect (cons i (getf r :program))))
              for merged = (x7-merge-records train-recs train-forms)
              do (with-open-file (out idx-file :direction :output :if-exists :supersede)
                   (prin1 test-idxs out) (terpri out))
                 (dolist (arm active-arms)
                   (let ((snap-file (format nil "~a/~a-~(~a~)-f~d.snap.sexp" workdir suite arm f))
                         (out-file  (format nil "~a/~a-~(~a~)-f~d.out.sexp" workdir suite arm f))
                         (log-file  (format nil "~a/~a-~(~a~)-f~d.log.txt" workdir suite arm f)))
                     (multiple-value-bind (entries pol lcells)
                         (x7-reflect-for-arm arm merged lib-names)
                       (let* ((use-memo (and (or (x7-full-like-arm-p arm)
                                                 (member arm '(:memo :replay+memo :full-noguard :full-nominton)))
                                             train-memo))
                              (mcells (if use-memo
                                          (let ((ml (make-ledger)))
                                            (x7-call-with-arm
                                             arm
                                             (lambda () (x7-seed-memo-from-train use-memo forms ml)))
                                            (clrhash (kernel-problem-memo *kernel*))
                                            (ledger-total ml))
                                          0))
                              (tot-lcells (+ lcells mcells)))
                         ;; On 1darc-xfer, Stage-1 reflection is done ONCE across all folds, not K times!
                         (when (or (null s1-rows) (zerop f))
                           (incf (gethash arm learn-by-arm 0) tot-lcells))
                         (x7-write-snapshot snap-file entries pol tot-lcells use-memo)
                         (when (and s1-rows (zerop f) (null s1-guard-snap)
                                    (member arm '(:struct-noreplay :full :full+wake)))
                           (setf s1-guard-snap snap-file))))
                     (push (list arm f out-file) fold-outs)
                     (push (list (format nil "~a/~(~a~)/f~d" suite arm f)
                                 (append (list "worker=fold"
                                               (format nil "suite=~a" suite)
                                               (format nil "arm=~(~a~)" arm)
                                               (format nil "every=~d" every)
                                               (format nil "indices=~a" idx-file)
                                               (format nil "snap=~a" snap-file)
                                               (format nil "out=~a" out-file))
                                         (and quick (list "quick")))
                                 log-file)
                           fold-cmds)))))
      (when (and s1-guard-snap all-1darc-forms)
        (x7-report-stage3-cross-domain-guards s1-guard-snap all-1darc-forms)
        (finish-output))
      ;; 3. Execute all (fold, arm) jobs in parallel across JOBS workers
      (x7-run-pool (nreverse fold-cmds) jobs)
      ;; 4. Collect results & Stage 4 vocabulary build cell accounting
      (let ((rows-by-arm (make-hash-table :test 'eq))
            (summaries '()))
        (dolist (item (nreverse fold-outs))
          (destructuring-bind (arm f out-file) item
            (let ((payload (first (read-forms out-file))))
              (setf (gethash arm rows-by-arm)
                    (append (gethash arm rows-by-arm) (getf payload :rows)))
              (when (and (plusp (or (getf payload :vocab-cells) 0))
                         (or (zerop f) (and (null s1-rows) (getf payload :has-new-ops))))
                (incf (gethash arm learn-by-arm 0) (getf payload :vocab-cells))))))
        (when (member :cold-p1 arms)
          (push (x7-summarize-arm :cold-p1 p1-test 0 p4-by-idx :family-forms all-1darc-forms) summaries))
        (let ((p4-sum (x7-summarize-arm :cold-p4 p4-test 0 p4-by-idx :family-forms all-1darc-forms)))
          (when (member :cold-p4 arms) (push p4-sum summaries))
          (dolist (arm active-arms)
            (let* ((arows (sort (copy-list (gethash arm rows-by-arm)) #'< :key (lambda (r) (getf r :idx))))
                   (lcells (gethash arm learn-by-arm 0))
                   (asnap (and s1-rows (format nil "~a/~a-~(~a~)-f0.snap.sexp" workdir suite arm)))
                   (asum (x7-summarize-arm arm arows lcells p4-by-idx
                                           :family-forms all-1darc-forms :snap-file asnap)))
              (when (x7-flag-p "print-diffs")
                (dolist (r arows)
                  (let* ((b (gethash (getf r :idx) p4-by-idx))
                         (bv (and b (getf b :verdict)))
                         (av (getf r :verdict)))
                    (unless (eq bv av)
                      (format t "  [DIFF ~a/~(~a~)] ~a: ~a (~:d, ~s) -> ~a (~:d, ~s)~%"
                              suite arm (getf r :name)
                              bv (and b (getf b :cells)) (and b (getf b :program))
                              av (getf r :cells) (getf r :program))))))
              (push asum summaries)))
          (setf summaries (nreverse summaries))
          ;; Print clean ablation table
          (format t "~%~16a ~6a ~5a ~6a ~6a ~14a ~11a ~14a ~8a ~8a~@[ ~7a~]~%"
                  "arm" "sound" "imp" "undet" "unsolv" "search cells" "learn cells"
                  "total cells" "vs p4" "mut.spd" (and check-fam-p "fam>=90"))
          (let ((base-tot (max 1 (getf p4-sum :total-cells))))
            (dolist (s summaries)
              (let* ((tot (getf s :total-cells))
                     (pct (* 100d0 (/ (- tot base-tot) (float base-tot 1d0)))))
                (format t "~16a ~6d ~5d ~6d ~6d ~14:d ~11:d ~14:d ~+7,1f% ~7,2fx~@[ ~7d~]~%"
                        (string-downcase (symbol-name (getf s :arm)))
                        (getf s :sound) (getf s :impostors) (getf s :undetermined) (getf s :unsolved)
                        (getf s :search-cells) (getf s :learn-cells) tot pct (getf s :mutual-ratio)
                        (getf s :family-general)))))
          (format t "Elapsed: ~,1f s~%" (seconds-since t0))
          (finish-output)
          (list :suite suite :p4 p4-sum :summaries summaries))))))

;;; --- Main driver & Gate X7 verdict ---

(cond
  ((string= (x7-opt "worker") "cold") (x7-worker-cold))
  ((string= (x7-opt "worker") "fold") (x7-worker-fold))
  (t
   (let* ((t-all (get-internal-real-time))
          (quick-p (x7-flag-p "quick"))
          (every (x7-int-opt "every" 1))
          (jobs (x7-int-opt "jobs" 16))
          (arms-opt (x7-opt "arms"))
          (arms (cond ((and arms-opt (string-equal arms-opt "4col"))
                       '(:cold-p4 :placebo :struct-noreplay :full))
                      (arms-opt
                       (mapcar (lambda (s) (intern (string-upcase s) :keyword)) (x7-split-csv arms-opt)))
                      (quick-p
                       '(:cold-p1 :cold-p4 :placebo :memo :replay :counts-all :struct-noreplay :full-noguard :full))
                      (t *x7-default-arms*)))
          (named-suites (loop for a in (rest sb-ext:*posix-argv*)
                              when (member a '("replay" "lifted" "eclist" "lf250" "1darc-xfer") :test #'string=)
                                collect a))
          (suites (or named-suites
                      (if quick-p
                          '("replay" "lifted" "eclist")
                          '("replay" "lifted" "eclist" "lf250" "1darc-xfer"))))
          (workdir (namestring (x7-file "results/x7-work-~d" (sb-unix:unix-getpid))))
          (results '()))
     (ensure-directories-exist (concatenate 'string workdir "/"))
     (format t "Experiment / Gate X7 (plan_v2c.md §7.4, §11.2; coarsening_physics_and_biology.md §4): Reflection under Ablation.~%")
     (format t "Suites: ~{~a~^, ~} | Arms: ~{~(~a~)~^, ~} | Workers: ~d~@[ | QUICK~]~%"
             suites arms jobs quick-p)
     (unwind-protect
          (dolist (suite suites)
            (push (x7-run-suite suite arms jobs quick-p every workdir) results))
       (ignore-errors (sb-ext:delete-directory (concatenate 'string workdir "/") :recursive t)))
     (setf results (nreverse results))
     ;; Compute Gate X7 checks. The verdict is about the :FULL arm and nothing else, and a
     ;; criterion that was not put to the test is "untested", not met: the gate passes only when
     ;; the replay suite ran with both controls and every selected held-out suite ran :FULL.
     ;; Otherwise the run is incomplete, with exit code 2. Before, a run of one suite and any
     ;; arms printed "positive control reduction: yes" and "passed" with the controls not run
     ;; (weekend-second-audit.md sections 4.3 and 9.2 on branch weekend-astra).
     (let ((zero-defects t)
           (replay-ok t) (controls-tested nil)
           (heldout-reductions 0) (heldout-tested 0)
           (no-sound-regression t))
       (dolist (res results)
         (let* ((suite (getf res :suite))
                (p4 (getf res :p4))
                (sums (getf res :summaries))
                (full (find :full sums :key (lambda (s) (getf s :arm)))))
           (dolist (s sums)
             (when (plusp (getf s :defects)) (setf zero-defects nil)))
           (when (string= suite "replay")
             (let ((rep-s (find :replay sums :key (lambda (s) (getf s :arm))))
                   (mem-s (find :memo sums :key (lambda (s) (getf s :arm)))))
               (setf controls-tested (and rep-s mem-s t))
               (when (and rep-s (>= (getf rep-s :total-cells) (getf p4 :total-cells)))
                 (setf replay-ok nil))
               (when (and mem-s (>= (getf mem-s :total-cells) (getf p4 :total-cells)))
                 (setf replay-ok nil))))
           (when (and full (not (string= suite "replay")))
             (incf heldout-tested)
             (when (< (getf full :sound) (getf p4 :sound))
               (setf no-sound-regression nil))
             (when (or (< (getf full :total-cells) (getf p4 :total-cells))
                       (> (getf full :mutual-ratio) 1.05d0))
               (incf heldout-reductions)))))
       (let* ((complete (and controls-tested (plusp heldout-tested)
                             (= heldout-tested (count "replay" suites :test-not #'string=))))
              (passed (and zero-defects complete replay-ok no-sound-regression (plusp heldout-reductions))))
         (format t "~%GATE X7~:[~; (selected suites only, sampled)~]~%" (or quick-p (> every 1)))
         (format t "  defects across all arms and suites: ~:[NON-ZERO~;0~]~%" zero-defects)
         (format t "  replay & problem-memo positive control reduction: ~a~%"
                 (cond ((not replay-ok) "no") (controls-tested "yes") (t "untested")))
         (format t "  held-out sound tasks preserved (full >= cold-p4): ~a~%"
                 (cond ((zerop heldout-tested) "untested") (no-sound-regression "yes") (t "no")))
         (format t "  held-out suites with measured work reduction over cold-p4: ~d~%" heldout-reductions)
         (format t "  total elapsed: ~,1f s~%" (seconds-since t-all))
         (format t "  ~a~%" (cond (passed "passed")
                                   ((not complete) "incomplete (missing controls or held-out full arm)")
                                   (t "FAILED")))
         (sb-ext:exit :code (cond (passed 0) ((not complete) 2) (t 1))))))))

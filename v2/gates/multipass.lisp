;;; Stage-5 Leak-Free Out-of-Sample Multi-Pass Induction Gate (IRAE.md §5.1, §9 Stage 5)
;;;
;;;   make -C v2 multipass-quick
;;;   make -C v2 multipass
;;;   sbcl --noinform --dynamic-space-size 6000 --script gates/multipass.lisp [quick] [every=K] [budget=B] [jobs=N]
;;;
;;; Evaluates fixed-budget (B = const) cold-to-warm solve-rate & expense deltas across a 6-domain
;;; heterogeneous benchmark (LF250 + DreamCoder + SyGuS + 1D-ARC + Symmetry + Physics) under a
;;; strict Pass-0 -> Pass-1+ non-leakage firewall:
;;;
;;;   1. Strictly Disjoint Train / Test Corpora (D_train ∩ D_test = ∅):
;;;      - Stage-0 / Stage-1 curriculum tasks (`arc-s1`, `phys-s0`) live EXCLUSIVELY in D_train
;;;        and never appear in D_test.
;;;      - All benchmark tasks are partitioned into balanced, strictly disjoint whole-family /
;;;        problem-stem halves across every domain (whole `:family` in DreamCoder & 1D-ARC;
;;;        stripped variant stem in SyGuS; group-disjoint `:held` split in Symmetry; sub-system
;;;        stem within each of the 9 Physics families; even/odd concept index in LF250).
;;;   2. Zero Held-Out / Pass-0 Test Leakage:
;;;      - Pass-0 Training (`mp-worker=train`) runs strictly on D_train with `:score-held-out nil`
;;;        (never parses or evaluates `:held-out` rows).
;;;      - Pass-0 Cold Test (`pass0-cold`) runs strictly on D_test with `:capture-record nil`
;;;        (creates zero derivation records and has zero data path to consolidation).
;;;      - Inter-pass consolidation (`mp-consolidate-train`) reads D_train derivations only.
;;;   3. Per-Task Test Isolation & Complete Warm Expense Accounting:
;;;      - Every worker resets per-task `kernel-conflict-motifs` via `reset-task-isolation`.
;;;      - `pass1-full` binds `*use-problem-memo*` to `:frozen` (seeded from D_train only;
;;;        D_test tasks cannot write to `kernel-problem-memo`).
;;;      - `Learn Cells` charges Stage-0 synthesis + store reflection (`plain-lib`), plus scope
;;;        guards + `:instances` symmetry catalog + `wake` vocabulary (`pass1-struct`), plus
;;;        memo canonicalization (`pass1-full`).

(require :sb-posix)
(defparameter cl-user::*multipass-script* *load-truename*)
(defvar cl-user::*x7-library-only* t)
(load (merge-pathnames "x7.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(in-package #:lisploop2)

(defun mp-sample (forms every &optional (offset 0))
  (if (<= every 1)
      forms
      (loop for f in forms for i from 0
            when (= (mod offset every) (mod i every)) collect f)))

(defun mp-tag-domain (forms domain &key stage0 group-key)
  (mapcar (lambda (f)
            (append (list :mp-domain domain
                          :mp-stage0 stage0
                          :mp-group (and group-key (funcall group-key f)))
                    f))
          forms))

(defun mp-strip-suffix (str suffixes)
  (dolist (suf suffixes str)
    (let ((n (length str)) (m (length suf)))
      (when (and (> n m) (string= suf str :start2 (- n m)))
        (return (subseq str 0 (- n m)))))))

(defun mp-sygus-stem (form)
  (mp-strip-suffix (string-downcase (princ-to-string (getf form :name)))
                   '("-long-repeat" "-small-repeat" "-short-repeat"
                     "-repeat" "-long" "-short" "-small")))

(defun mp-split-hyphens (s)
  (loop for start = 0 then (1+ pos)
        for pos = (position #\- s :start start)
        collect (subseq s start pos)
        while pos))

(defun mp-physics-stem (form)
  (let* ((nm (string-downcase (princ-to-string (getf form :name))))
         (parts (mp-split-hyphens nm))
         (p2 (second parts))
         (keep (if (member p2 '("cont" "rca" "wht" "2field" "ctrl" "circuit"
                                "optics" "thermo" "traj" "verlet" "lattice")
                           :test #'string=)
                   3 2))
         (stem (format nil "~{~a~^-~}" (subseq parts 0 (min keep (length parts))))))
    (format nil "~(~a~):~a" (getf form :family) stem)))

(defun mp-split-by-key (forms key-fn)
  "Deterministically partition FORMS into two balanced halves (VALUES TRAIN TEST) with zero
KEY-FN overlap between halves."
  (let ((by-k (make-hash-table :test 'equal))
        (groups '()))
    (dolist (f forms)
      (push f (gethash (funcall key-fn f) by-k)))
    (maphash (lambda (k fs) (push (cons k (nreverse fs)) groups)) by-k)
    (setf groups (sort groups (lambda (a b)
                                (or (> (length (cdr a)) (length (cdr b)))
                                    (and (= (length (cdr a)) (length (cdr b)))
                                         (string< (car a) (car b)))))))
    (let ((tr-keys (make-hash-table :test 'equal))
          (n-tr 0) (n-te 0)
          (tr '()) (te '()))
      (dolist (g groups)
        (if (<= n-tr n-te)
            (progn (setf (gethash (car g) tr-keys) t) (incf n-tr (length (cdr g))))
            (incf n-te (length (cdr g)))))
      (dolist (f forms (values (nreverse tr) (nreverse te)))
        (if (gethash (funcall key-fn f) tr-keys)
            (push f tr)
            (push f te))))))

(defun mp-split-within-families (forms fam-fn stem-fn)
  "Partition FORMS 50/50 by STEM-FN inside each FAM-FN bucket so every family is represented on
both sides with zero shared STEM-FN groups."
  (let ((fams '()) (by-f (make-hash-table :test 'equal))
        (tr '()) (te '()))
    (dolist (f forms)
      (let ((fk (funcall fam-fn f)))
        (unless (gethash fk by-f) (push fk fams))
        (push f (gethash fk by-f))))
    (dolist (fk (nreverse fams) (values tr te))
      (multiple-value-bind (ftr fte)
          (mp-split-by-key (nreverse (gethash fk by-f)) stem-fn)
        (setf tr (nconc tr ftr) te (nconc te fte))))))

(defun mp-interleave-lists (lists)
  (let ((ptrs (copy-list lists))
        (out '()))
    (loop while (some #'identity ptrs) do
      (dotimes (i (length ptrs))
        (when (nth i ptrs)
          (push (pop (nth i ptrs)) out))))
    (nreverse out)))

(defun mp-assert-split-hygiene (train-forms test-forms)
  "Enforce D_train ∩ D_test = ∅, zero Stage-0 tasks in D_test, and zero shared family/stem groups."
  (let ((tr-names (make-hash-table :test 'equal))
        (tr-groups (make-hash-table :test 'equal)))
    (dolist (f train-forms)
      (setf (gethash (princ-to-string (getf f :name)) tr-names) t)
      (when (getf f :mp-group)
        (setf (gethash (cons (getf f :mp-domain) (getf f :mp-group)) tr-groups) t)))
    (dolist (f test-forms)
      (when (getf f :mp-stage0)
        (error "Hygiene violation: Stage-0 task ~s leaked into test corpus" (getf f :name)))
      (when (gethash (princ-to-string (getf f :name)) tr-names)
        (error "Hygiene violation: task ~s present in both train and test" (getf f :name)))
      (when (and (getf f :mp-group)
                 (gethash (cons (getf f :mp-domain) (getf f :mp-group)) tr-groups))
        (error "Hygiene violation: group (~s . ~s) shared across train and test"
               (getf f :mp-domain) (getf f :mp-group)))))
  t)

(defun mp-build-splits (quick-p every)
  "Construct deterministically interleaved, strictly disjoint (VALUES TRAIN-FORMS TEST-FORMS)
spanning all 6 domains, with Stage-0 curriculum tasks exclusively in TRAIN-FORMS."
  (let* ((ev-lf   (if (> every 1) every (if quick-p 8 3)))
         (ev-ec   (if (> every 1) every (if quick-p 5 2)))
         (ev-sy   (if (> every 1) every (if quick-p 4 2)))
         (ev-arc  (if (> every 1) every (if quick-p 12 4)))
         (ev-sym  (if (> every 1) every (if quick-p 5 2)))
         (ev-phys (if (> every 1) every (if quick-p 4 1)))
         (s1-ev   (if quick-p 2 1))
         ;; 1. LF250: 250 distinct concepts -> even/odd split
         (lf-sub (mp-tag-domain (mp-sample (read-forms (x7-file "results/tasks/public/lf250.sexp")) ev-lf)
                                :lf250 :group-key (lambda (f) (princ-to-string (getf f :name)))))
         (lf-tr  (loop for f in lf-sub for i from 0 when (evenp i) collect f))
         (lf-te  (loop for f in lf-sub for i from 0 when (oddp i) collect f))
         ;; 2. DreamCoder: whole-family disjoint split
         (ec-key (lambda (f) (symbol-name (getf f :family))))
         (ec-sub (mp-tag-domain (mp-sample (read-forms (x7-file "results/tasks/public/eclist.sexp")) ev-ec)
                                :eclist :group-key ec-key))
         ;; 3. SyGuS: variant-stripped problem-stem disjoint split
         (sy-sub (mp-tag-domain (mp-sample (read-forms (x7-file "results/tasks/public/sygus.sexp")) ev-sy)
                                :sygus :group-key #'mp-sygus-stem))
         ;; 4. 1D-ARC: Stage-1 boundary curriculum in TRAIN only + whole-family disjoint 1D-ARC split
         (arc-key (lambda (f) (symbol-name (getf f :family))))
         (arc-s1  (mp-tag-domain (mp-sample (x7-stage1-boundary-forms) s1-ev) :1darc :stage0 :landmark))
         (arc-sub (mp-tag-domain (mp-sample (read-forms (x7-file "results/tasks/public/1darc.sexp")) ev-arc)
                                 :1darc :group-key arc-key))
         ;; 5. Symmetry: make-symmetry-tasks.py's group-disjoint :HELD NIL (train) vs :HELD T (test)
         (sym-key (lambda (f) (format nil "~(~a~):~a" (getf f :family) (getf f :group))))
         (sym-raw (remove-if (lambda (f) (eq :library (getf f :scope)))
                             (read-forms (x7-file "results/tasks/symmetry.sexp"))))
         (sym-tr  (mp-tag-domain (mp-sample (remove-if (lambda (f) (getf f :held)) sym-raw) ev-sym)
                                 :symmetry :group-key sym-key))
         (sym-te  (mp-tag-domain (mp-sample (remove-if-not (lambda (f) (getf f :held)) sym-raw) ev-sym)
                                 :symmetry :group-key sym-key))
         ;; 6. Physics: Stage-0 field basis in TRAIN only + sub-system-disjoint split per physical family
         (phys-s0  (mp-tag-domain (read-forms (x7-file "results/tasks/physics-stage0.sexp"))
                                  :physics :stage0 :found))
         (phys-sub (mp-tag-domain (mp-sample (read-forms (x7-file "results/tasks/physics.sexp")) ev-phys)
                                  :physics :group-key #'mp-physics-stem)))
    (multiple-value-bind (ec-tr ec-te) (mp-split-by-key ec-sub (lambda (f) (getf f :mp-group)))
      (multiple-value-bind (sy-tr sy-te) (mp-split-by-key sy-sub (lambda (f) (getf f :mp-group)))
        (multiple-value-bind (arc-tr arc-te) (mp-split-by-key arc-sub (lambda (f) (getf f :mp-group)))
          (multiple-value-bind (ph-tr ph-te)
              (mp-split-within-families phys-sub
                                        (lambda (f) (symbol-name (getf f :family)))
                                        (lambda (f) (getf f :mp-group)))
            (let ((train-forms (mp-interleave-lists
                                (list lf-tr ec-tr sy-tr (append arc-s1 arc-tr) sym-tr (append phys-s0 ph-tr))))
                  (test-forms  (mp-interleave-lists
                                (list lf-te ec-te sy-te arc-te sym-te ph-te))))
              (mp-assert-split-hygiene train-forms test-forms)
              (values train-forms test-forms))))))))

(defun mp-stage0-candidates (train-forms train-rows root-pids)
  "Extract solved Stage-0 curriculum candidates strictly from given-row acceptance (:SOLVED status,
zero :HELD-OUT or :VERDICT inspection!)."
  (let ((by-idx (make-hash-table :test 'eql))
        (entries '()))
    (dolist (r train-rows) (setf (gethash (getf r :idx) by-idx) r))
    (loop for form in train-forms for idx from 0
          for s0 = (getf form :mp-stage0)
          for row = (and s0 (gethash idx by-idx))
          for prog = (and row (eq :solved (getf row :status)) (getf row :program))
          when (and prog (eq :found s0)) do
            (let* ((task (read-task (getf form :name) (getf form :params)
                                    (getf form :returns) (getf form :rows)
                                    :dataset (getf form :mp-domain)))
                   (env (loop for v in (task-params task) collect (cons (term-head v) (term-type v))))
                   (tm (ignore-errors (parse-term prog env (task-returns task)))))
              (when (and tm (> (term-size tm) 2d0))
                (let ((e (entry-from-task task tm :origin :found :note :reflected))
                      (rpid (nth idx root-pids)))
                  (setf (entry-work e) (and rpid (list rpid))
                        (entry-evidence e) 3d0)
                  (push e entries)))))
    (nreverse entries)))

(defun mp-write-consolidated-snapshot (path entries policy learn-plist train-memo)
  (with-open-file (out path :direction :output :if-exists :supersede)
    (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil))
      (prin1 (list :learn-cells (getf learn-plist :full)
                   :learn-breakdown learn-plist
                   :entries (mapcar #'x7-serialize-entry entries)
                   :laws (mapcar #'law->store-form (collect-store-reflect-laws *kernel*))
                   :policy (x7-ht->alist policy)
                   :dataset-instances (x7-dataset-instance-forms)
                   :train-memo train-memo)
             out)
      (terpri out))))

(defun mp-consolidate-train (train-forms train-rows snap-path &optional prior-snap-path)
  "Run inter-pass X5 Hora residual synthesis, reflection, Stage-0 promotion, scope-guard synthesis,
X6 laws + Relational REORIENT, vocabulary construction, and memo-seeding strictly on D_train inside
an isolated FRESH-KERNEL."
  (let* ((*kernel* (fresh-kernel))
         (*library* '())
         (*solvers* (integer-solvers))
         (prior-lcells 0) (prior-memo '()) (prior-entries '()) (prior-policy nil)
         (res-ledger (make-ledger))
         (train-memo (loop for r in train-rows
                           when (and (eq :solved (getf r :status)) (getf r :program))
                             collect (cons (getf r :idx) (getf r :program)))))
    (when prior-snap-path
      (multiple-value-setq (prior-lcells prior-memo prior-entries) (x7-load-snapshot prior-snap-path))
      (setf prior-policy (x7-ht->alist (kernel-route-policy *kernel*)))
      (dolist (pm prior-memo)
        (unless (assoc (car pm) train-memo :test #'eql) (push pm train-memo))))
    (let* ((merged-rec (x7-merge-records (mapcar (lambda (r) (getf r :record)) train-rows)
                                         (copy-list train-forms)))
           (root-pids (sort (loop for k being the hash-keys of (record-roots merged-rec) collect k) #'<))
           (s0-cells (if prior-snap-path
                         0
                         (loop for form in train-forms for idx from 0
                               for r = (find idx train-rows :key (lambda (x) (getf x :idx)))
                               when (and r (getf form :mp-stage0))
                                 sum (getf r :cells))))
           (s0-raw (mp-stage0-candidates train-forms train-rows root-pids)))
      (dolist (e s0-raw)
        (unless (gethash (entry-name e) (kernel-library-entries *kernel*))
          (let ((saved-w (entry-work e)))
            (define-entry e)
            (setf (entry-work e) saved-w))))
      (let ((pre-x6-ledger (make-ledger)))
        (discover-dataset-laws merged-rec pre-x6-ledger)
        (when *library*
          (discover-x6-laws :ledger pre-x6-ledger))
        (let ((upgraded (solve-hora-residual-tasks merged-rec :budget 1000000 :max-tasks 24 :ledger res-ledger)))
          (dolist (up upgraded)
            (let ((idx (position (getf up :root) root-pids :test #'eql)))
              (when (and idx (not (assoc idx train-memo :test #'eql)))
                (push (cons idx (term->sexp (getf up :program))) train-memo))))
          (multiple-value-bind (ref-entries hofs policy ref-cells)
              (reflect-record merged-rec :min-tasks 2 :au-min-tasks 3
                                         :max-landmarks 16 :max-skeletons 12
                                         :synthesize-guards nil :discover-datasets nil :install nil :clear nil)
            (declare (ignore hofs))
            (let* ((kept-names (append (mapcar #'entry-name prior-entries)
                                       (mapcar #'entry-name ref-entries)))
                   (new-s0 (remove-if (lambda (e)
                                        (or (member (entry-name e) kept-names :test #'eq)
                                            (let ((*library* (remove (entry-name e) *library* :test #'eq)))
                                              (simp-redundant-entry-p e))))
                                      s0-raw))
                   (fresh-entries (append ref-entries new-s0))
                   (all-raw (append prior-entries fresh-entries))
                   (guard-ledger (make-ledger))
                   (memo-ledger (make-ledger)))
              (clear-reflection)
              (if prior-policy
                  (dolist (kv prior-policy)
                    (setf (gethash (car kv) (kernel-route-policy *kernel*)) (cdr kv)))
                  (maphash (lambda (k v) (setf (gethash k (kernel-route-policy *kernel*)) v)) policy))
              (dolist (e all-raw)
                (let ((saved-w (entry-work e)))
                  (define-entry e)
                  (setf (entry-work e) saved-w)))
              (learn-scope-guards fresh-entries :record merged-rec :ledger guard-ledger)
              (when prior-entries
                (ratify-entries-minton-on-record prior-entries merged-rec))
              (let* ((eff-policy (kernel-route-policy *kernel*))
                     (sym-before (scope-reorient-work))
                     (x6-ledger (make-ledger))
                     (cat (let ((*use-symmetry* t))
                            (discover-x6-laws :ledger x6-ledger)
                            (scope-sym-catalog)))
                     (sym-cells (+ (- (scope-reorient-work) sym-before)
                                   (ledger-total pre-x6-ledger)
                                   (ledger-total x6-ledger)))
                     (voc (build-vocabulary *library*))
                     (vcells (vocabulary-cells voc))
                     (mcells (let ((*use-problem-memo* :frozen))
                               (x7-seed-memo-from-train train-memo train-forms memo-ledger)
                               (clrhash (kernel-problem-memo *kernel*))
                               (ledger-total memo-ledger)))
                     (guard-cells (ledger-total guard-ledger))
                     (tot-ref (+ ref-cells (ledger-total res-ledger)))
                     (l-plain (+ prior-lcells s0-cells tot-ref))
                     (l-struct (+ l-plain guard-cells sym-cells vcells))
                     (l-full (+ l-struct mcells))
                     (breakdown (list :stage0 s0-cells :reflect tot-ref :residuals (length upgraded)
                                      :guards guard-cells :sym sym-cells :vocab vcells :memo mcells
                                      :plain l-plain :struct l-struct :full l-full)))
                (mp-write-consolidated-snapshot snap-path all-raw eff-policy breakdown train-memo)
                (values breakdown
                        (length all-raw)
                        (count :hof all-raw :key #'entry-origin)
                        (length (sym-catalog-law-solvers cat))
                        (length (sym-catalog-dual-charts cat))
                        (length (sym-catalog-qsolvers cat)))))))))))

(defun mp-call-with-arm (arm thunk)
  (let* ((*targetless-route-prior* 4)
         ;; :FROZEN reads D_train's memo while preventing D_test tasks from writing cross-task entries!
         (*use-problem-memo* (and (member arm '(:pass1-full :pass2-full)) :frozen))
         (*use-scope-order*  (not (eq arm :plain-lib)))
         (*use-route-policy* (not (eq arm :plain-lib)))
         (*use-hof-routes*   t)
         (*use-scope-guards* (not (eq arm :plain-lib)))
         (*use-wake*         (not (eq arm :plain-lib)))
         (*use-symmetry*     (not (eq arm :plain-lib)))
         (*use-laws*         (if (eq arm :plain-lib) nil :auto))
         (*use-dual-charts*  (if (eq arm :plain-lib) nil :auto))
         (*use-clique-cuts*  (if (eq arm :plain-lib) nil :auto)))
    (funcall thunk)))

(defun mp-worker ()
  (let* ((mode (x7-opt "mp-worker"))
         (quick-p (x7-flag-p "quick"))
         (every (x7-int-opt "every" 1))
         (budget (x7-int-opt "budget" (if quick-p 12000000 20000000)))
         (shard-str (x7-opt "shard" "0/1"))
         (slash (position #\/ shard-str))
         (s-idx (parse-integer shard-str :end slash))
         (s-cnt (parse-integer shard-str :start (1+ slash)))
         (out-path (x7-opt "out"))
         (snap-path (x7-opt "snap"))
         (arm (intern (string-upcase (x7-opt "arm" "pass0-cold")) :keyword))
         (*kernel* (fresh-kernel))
         (*library* '())
         (*solvers* (integer-solvers)))
    (multiple-value-bind (train-forms test-forms) (mp-build-splits quick-p every)
      (cond
        ;; 1. Pass-0 Training on D_train ONLY (zero :HELD-OUT evaluation!)
        ((string= mode "train")
         (let ((*targetless-route-prior* 4)
               (*use-problem-memo* nil)
               (rows '()))
           (loop for form in train-forms for idx from 0
                 when (= s-idx (mod idx s-cnt)) do
                   (reset-task-isolation)
                   (let ((t-budget (if (getf form :mp-stage0) (min budget 5000000) budget)))
                     (push (append (list :domain (getf form :mp-domain))
                                   (x7-solve-one idx form t-budget :capture-record t :score-held-out nil))
                           rows)))
           (with-open-file (out out-path :direction :output :if-exists :supersede)
             (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil))
               (dolist (r (nreverse rows)) (prin1 r out) (terpri out))))))
        ;; 2. Pass-0 Cold Baseline on D_test ONLY (zero record capture, zero path to consolidation!)
        ((string= mode "cold-test")
         (let ((*targetless-route-prior* 4)
               (*use-problem-memo* nil)
               (rows '()))
           (loop for form in test-forms for idx from 0
                 when (= s-idx (mod idx s-cnt)) do
                   (reset-task-isolation)
                   (push (append (list :domain (getf form :mp-domain))
                                 (x7-solve-one idx form budget :capture-record nil :score-held-out t
                                               :blind-dataset t))
                         rows))
           (with-open-file (out out-path :direction :output :if-exists :supersede)
             (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil))
               (dolist (r (nreverse rows)) (prin1 r out) (terpri out))))))
        ;; 3. Warm Pass-1+ Training on D_train ONLY (zero :HELD-OUT evaluation!)
        ((string= mode "warm-train")
         (multiple-value-bind (learn-cells train-memo loaded) (x7-load-snapshot snap-path)
           (declare (ignore learn-cells train-memo loaded))
           (let ((*vocabulary* (and *library* (build-vocabulary *library*))))
             (mp-call-with-arm
              :pass1-struct
              (lambda ()
                (when *use-symmetry* (scope-sym-catalog))
                (let ((rows '())
                      (base-motifs (copy-list (kernel-conflict-motifs *kernel*))))
                  (loop for form in train-forms for idx from 0
                        when (= s-idx (mod idx s-cnt)) do
                          (reset-task-isolation base-motifs)
                          (let ((t-budget (if (getf form :mp-stage0) (min budget 5000000) budget)))
                            (push (append (list :domain (getf form :mp-domain))
                                          (x7-solve-one idx form t-budget :capture-record t :score-held-out nil))
                                  rows)))
                  (with-open-file (out out-path :direction :output :if-exists :supersede)
                    (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil))
                      (dolist (r (nreverse rows)) (prin1 r out) (terpri out))))))))))
        ;; 4. Warm Evaluation on D_test ONLY (isolated per task, :FROZEN D_train memo)
        ((string= mode "warm-test")
         (multiple-value-bind (learn-cells train-memo loaded) (x7-load-snapshot snap-path)
           (declare (ignore learn-cells loaded))
           (let ((*vocabulary* (and (not (eq arm :plain-lib)) *library* (build-vocabulary *library*))))
             (mp-call-with-arm
              arm
              (lambda ()
                (when *use-symmetry* (scope-sym-catalog))
                (when *use-problem-memo*
                  (x7-seed-memo-from-train train-memo train-forms (make-ledger)))
                (let ((rows '())
                      (base-motifs (copy-list (kernel-conflict-motifs *kernel*))))
                  (loop for form in test-forms for idx from 0
                        when (= s-idx (mod idx s-cnt)) do
                          (reset-task-isolation base-motifs)
                          (push (append (list :domain (getf form :mp-domain))
                                        (x7-solve-one idx form budget :capture-record nil :score-held-out t
                                                      :blind-dataset t))
                                rows))
                  (with-open-file (out out-path :direction :output :if-exists :supersede)
                    (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil))
                      (dolist (r (nreverse rows)) (prin1 r out) (terpri out))))))))))))))

(defun mp-launch-shards (script-args tag njobs workdir)
  (let ((outs '()) (cmds '()))
    (dotimes (i njobs)
      (let ((out (format nil "~a/~a.part-~d.sexp" workdir tag i))
            (log (format nil "~a/~a.log-~d.txt" workdir tag i)))
        (push out outs)
        (push (list (format nil "~a/~d" tag i)
                    (append script-args
                            (list (format nil "shard=~d/~d" i njobs)
                                  (format nil "out=~a" out)))
                    log)
              cmds)))
    (values (nreverse cmds) (nreverse outs))))

(defun mp-summarize (arm rows learn-cells base-map)
  (let ((sum (x7-summarize-arm arm rows learn-cells base-map))
        (gained 0) (lost 0)
        (by-dom (make-hash-table :test 'eq)))
    (dolist (r rows)
      (let* ((b (gethash (getf r :idx) base-map))
             (s-now (eq :sound (getf r :verdict)))
             (s-base (and b (eq :sound (getf b :verdict))))
             (dom (getf r :domain))
             (cell (or (gethash dom by-dom) (setf (gethash dom by-dom) (list 0 0 0)))))
        (incf (third cell))
        (if s-now (incf (first cell)))
        (if (eq :impostor (getf r :verdict)) (incf (second cell)))
        (if (and s-now (not s-base)) (incf gained))
        (if (and s-base (not s-now)) (incf lost))))
    (append sum (list :gained gained :lost lost :by-domain by-dom))))

(defun mp-run-suite (quick-p every budget jobs workdir &optional (passes 2))
  (multiple-value-bind (train-forms test-forms) (mp-build-splits quick-p every)
    (let* ((n-train (length train-forms))
           (n-s0 (count-if (lambda (f) (getf f :mp-stage0)) train-forms))
           (n-test (length test-forms))
           (tr-jobs (max 1 (min n-train (max jobs (ceiling n-train 10)))))
           (te-jobs (max 1 (min n-test (max jobs (ceiling n-test 10)))))
           (common-args (append (list (format nil "every=~d" every)
                                      (format nil "budget=~d" budget))
                                (and quick-p (list "quick"))))
           (snap-path (format nil "~a/train-consolidated.sexp" workdir))
           (snap2-path (format nil "~a/train-consolidated-p2.sexp" workdir)))
      (format t "Stage-5 Leak-Free Out-of-Sample Multi-Pass Induction Gate (IRAE.md §5.1, §9 Stage 5)~%")
      (format t "Disjoint Split: D_train = ~d tasks (incl. ~d Stage-0) | D_test = ~d tasks (0 overlap, 0 Stage-0)~%"
              n-train n-s0 n-test)
      (format t "Fixed Cap B: ~:d cells/task | Passes: ~d | Workers: ~d~@[ | QUICK~]~%~%"
              budget passes jobs quick-p)
      (finish-output)
      ;; 1. Pool Pass-0 Training (on D_train, no :held-out) + Pass-0 Cold Yardstick (on D_test, no :record)
      (multiple-value-bind (tr-cmds tr-outs)
          (mp-launch-shards (cons "mp-worker=train" common-args) "p0-train" tr-jobs workdir)
        (multiple-value-bind (c0-cmds c0-outs)
            (mp-launch-shards (cons "mp-worker=cold-test" common-args) "p0-cold" te-jobs workdir)
          (let ((cl-user::*x7-script* cl-user::*multipass-script*))
            (x7-run-pool (append tr-cmds c0-cmds) jobs))
          (let* ((train-rows (x7-collect-cold-rows tr-outs "p0-train" tr-jobs workdir))
                 (p0-test-rows (x7-collect-cold-rows c0-outs "p0-cold" te-jobs workdir))
                 (train-solved (count :solved train-rows :key (lambda (r) (getf r :status))))
                 (train-search-cells (reduce #'+ train-rows :key (lambda (r) (getf r :cells))))
                 (base-map (let ((ht (make-hash-table :test 'eql)))
                             (dolist (r p0-test-rows ht) (setf (gethash (getf r :idx) ht) r)))))
            ;; 2. Inter-Pass Consolidation 1 strictly on D_train (p0-test-rows NEVER passed here!)
            (multiple-value-bind (breakdown n-ent n-hof n-sol n-dc n-qs)
                (mp-consolidate-train train-forms train-rows snap-path)
              (format t "Pass-0 Train (D_train only, 0 held-out reads): ~d/~d given-row solved (~:d train search cells)~%"
                      train-solved n-train train-search-cells)
              (format t "Consolidation 1: ~d entries (~d HOFs, ~d X5 residuals), ~d solvers, ~d dual-charts, ~d qsolvers~%"
                      n-ent n-hof (or (getf breakdown :residuals) 0) n-sol n-dc n-qs)
              (format t "Learn Ledger 1: stage0 ~:d + reflect/X5 ~:d + guards ~:d + sym ~:d + vocab ~:d + memo ~:d = ~:d cells~%~%"
                      (getf breakdown :stage0) (getf breakdown :reflect) (getf breakdown :guards)
                      (getf breakdown :sym) (getf breakdown :vocab) (getf breakdown :memo)
                      (getf breakdown :full))
              (finish-output)
              ;; 3. Pass-1 Warm Parallel Arms on disjoint D_test (+ Pass-1 Warm Train on D_train when PASSES >= 3)
              (let ((all-p1-cmds '())
                    (arm-outs '())
                    (p1-tr-outs nil)
                    (arms '(:plain-lib :pass1-struct :pass1-full)))
                (when (>= passes 3)
                  (multiple-value-bind (cmds outs)
                      (mp-launch-shards (append (list "mp-worker=warm-train"
                                                      (format nil "snap=~a" snap-path))
                                                common-args)
                                        "p1-train" tr-jobs workdir)
                    (setf p1-tr-outs outs
                          all-p1-cmds (nconc all-p1-cmds cmds))))
                (dolist (arm arms)
                  (let ((tag (string-downcase (symbol-name arm))))
                    (multiple-value-bind (cmds outs)
                        (mp-launch-shards (append (list "mp-worker=warm-test"
                                                        (format nil "arm=~a" tag)
                                                        (format nil "snap=~a" snap-path))
                                                  common-args)
                                          tag te-jobs workdir)
                      (push (cons arm outs) arm-outs)
                      (setf all-p1-cmds (nconc all-p1-cmds cmds)))))
                (let ((cl-user::*x7-script* cl-user::*multipass-script*))
                  (x7-run-pool all-p1-cmds jobs))
                (let* ((p0-sum (mp-summarize :pass0-cold p0-test-rows 0 base-map))
                       (p1-sums (loop for arm in arms
                                      for outs = (cdr (assoc arm arm-outs))
                                      for tag = (string-downcase (symbol-name arm))
                                      for rows = (x7-collect-cold-rows outs tag te-jobs workdir)
                                      for lcells = (ecase arm
                                                     (:plain-lib (getf breakdown :plain))
                                                     (:pass1-struct (getf breakdown :struct))
                                                     (:pass1-full (getf breakdown :full)))
                                      collect (mp-summarize arm rows lcells base-map))))
                  (if (< passes 3)
                      (cons p0-sum p1-sums)
                      (let* ((p1-train-rows (x7-collect-cold-rows p1-tr-outs "p1-train" tr-jobs workdir))
                             (p1-tr-solved (count :solved p1-train-rows :key (lambda (r) (getf r :status))))
                             (p1-tr-cells (reduce #'+ p1-train-rows :key (lambda (r) (getf r :cells)))))
                        (multiple-value-bind (bd2 n-ent2 n-hof2 n-sol2 n-dc2 n-qs2)
                            (mp-consolidate-train train-forms p1-train-rows snap2-path snap-path)
                          (format t "Pass-1 Train (D_train only, 0 held-out reads): ~d/~d given-row solved (~:d train search cells)~%"
                                  p1-tr-solved n-train p1-tr-cells)
                          (format t "Consolidation 2: ~d entries (~d HOFs, ~d X5 residuals), ~d solvers, ~d dual-charts, ~d qsolvers~%"
                                  n-ent2 n-hof2 (or (getf bd2 :residuals) 0) n-sol2 n-dc2 n-qs2)
                          (format t "Learn Ledger 2 (cumul): ~:d cells~%~%" (getf bd2 :full))
                          (finish-output)
                          (let ((p2-cmds '()) (p2-outs '()) (p2-arms '(:pass2-struct :pass2-full)))
                            (dolist (arm p2-arms)
                              (let ((tag (string-downcase (symbol-name arm))))
                                (multiple-value-bind (cmds outs)
                                    (mp-launch-shards (append (list "mp-worker=warm-test"
                                                                    (format nil "arm=~a" tag)
                                                                    (format nil "snap=~a" snap2-path))
                                                              common-args)
                                                      tag te-jobs workdir)
                                  (push (cons arm outs) p2-outs)
                                  (setf p2-cmds (nconc p2-cmds cmds)))))
                            (let ((cl-user::*x7-script* cl-user::*multipass-script*))
                              (x7-run-pool p2-cmds jobs))
                            (append (cons p0-sum p1-sums)
                                    (loop for arm in p2-arms
                                          for outs = (cdr (assoc arm p2-outs))
                                          for tag = (string-downcase (symbol-name arm))
                                          for rows = (x7-collect-cold-rows outs tag te-jobs workdir)
                                          for lcells = (ecase arm
                                                         (:pass2-struct (getf bd2 :struct))
                                                         (:pass2-full (getf bd2 :full)))
                                          collect (mp-summarize arm rows lcells base-map))))))))))))))))

(defun mp-print-table (sums)
  (let* ((p0 (first sums))
         (p0-snd (getf p0 :sound))
         (p0-srch (max 1 (getf p0 :search-cells)))
         (p0-tot (max 1 (getf p0 :total-cells)))
         (doms '(:lf250 :eclist :sygus :1darc :symmetry :physics)))
    (format t "~14a ~6a ~6a ~5a ~9a ~14a ~11a ~14a ~8a ~8a ~7a~%"
            "arm" "sound" "d.snd" "imp" "+G/-L" "search cells" "learn cells"
            "total cells" "d.srch" "d.total" "mut.spd")
    (dolist (s sums)
      (let* ((srch (getf s :search-cells))
             (tot (getf s :total-cells))
             (dsnd (- (getf s :sound) p0-snd))
             (pct-s (* 100d0 (/ (- srch p0-srch) (float p0-srch 1d0))))
             (pct-t (* 100d0 (/ (- tot p0-tot) (float p0-tot 1d0)))))
        (format t "~14a ~6d ~+6d ~5d ~9a ~14:d ~11:d ~14:d ~+7,1f% ~+7,1f% ~6,2fx~%"
                (string-downcase (symbol-name (getf s :arm)))
                (getf s :sound) dsnd (getf s :impostors)
                (format nil "+~d/-~d" (getf s :gained) (getf s :lost))
                srch (getf s :learn-cells) tot pct-s pct-t (getf s :mutual-ratio))))
    (format t "~%By domain on held-out D_test (sound/imp of N):~%  ~14a~{ ~12a~}~%"
            "arm" (mapcar (lambda (d) (string-downcase (symbol-name d))) doms))
    (dolist (s sums)
      (let ((bd (getf s :by-domain)))
        (format t "  ~14a" (string-downcase (symbol-name (getf s :arm))))
        (dolist (d doms)
          (destructuring-bind (snd imp cnt) (gethash d bd '(0 0 0))
            (format t " ~12a" (format nil "~d/~d(~d)" snd imp cnt))))
        (terpri)))))

(cond
  ((x7-opt "mp-worker") (mp-worker))
  (t
   (let* ((t0 (get-internal-real-time))
          (quick-p (x7-flag-p "quick"))
          (every (x7-int-opt "every" 1))
          (passes (x7-int-opt "passes" 2))
          (budget (x7-int-opt "budget" (if quick-p 12000000 20000000)))
          (jobs (x7-int-opt "jobs" 16))
          (workdir (namestring (x7-file "results/mp-work-~d" (sb-unix:unix-getpid))))
          (sums nil))
     (ensure-directories-exist (concatenate 'string workdir "/"))
     (unwind-protect
          (setf sums (mp-run-suite quick-p every budget jobs workdir passes))
       (ignore-errors (sb-ext:delete-directory (concatenate 'string workdir "/") :recursive t)))
     (mp-print-table sums)
     (let* ((p0 (find :pass0-cold sums :key (lambda (s) (getf s :arm))))
            (plain (find :plain-lib sums :key (lambda (s) (getf s :arm))))
            (p1s (find :pass1-struct sums :key (lambda (s) (getf s :arm))))
            (p1f (find :pass1-full sums :key (lambda (s) (getf s :arm))))
            (p2s (find :pass2-struct sums :key (lambda (s) (getf s :arm))))
            (p2f (find :pass2-full sums :key (lambda (s) (getf s :arm))))
            (zero-defects (every (lambda (s) (zerop (getf s :defects))) sums))
            (struct-beats-cold (> (getf p1s :sound) (getf p0 :sound)))
            (struct-beats-plain (>= (getf p1s :sound) (getf plain :sound)))
            (full-beats-cold (> (getf p1f :sound) (getf p0 :sound)))
            (p2-monotonic (or (null p2s)
                              (and (>= (getf p2s :sound) (getf p1s :sound))
                                   (>= (getf p2f :sound) (getf p1f :sound)))))
            (search-saving (- (getf p0 :search-cells) (getf p1s :search-cells)))
            (net-ledger (- (getf p0 :total-cells) (getf p1s :total-cells)))
            (passed (and zero-defects struct-beats-cold struct-beats-plain
                         full-beats-cold p2-monotonic (plusp search-saving) (plusp net-ledger))))
       (format t "~%GATE MULTIPASS (strictly out-of-sample D_test, 0 Pass-0 leakage)~%")
       (format t "  defects across all arms: ~:[NON-ZERO~;0~]~%" zero-defects)
       (format t "  pass1-struct > pass0-cold sound (~d vs ~d): ~:[no~;yes~]~%"
               (getf p1s :sound) (getf p0 :sound) struct-beats-cold)
       (format t "  pass1-struct >= plain-lib sound (~d vs ~d): ~:[no~;yes~]~%"
               (getf p1s :sound) (getf plain :sound) struct-beats-plain)
       (format t "  pass1-full > pass0-cold sound (~d vs ~d): ~:[no~;yes~]~%"
               (getf p1f :sound) (getf p0 :sound) full-beats-cold)
       (when p2s
         (format t "  pass2 >= pass1 monotonic sound (struct ~d >= ~d, full ~d >= ~d): ~:[no~;yes~]~%"
                 (getf p2s :sound) (getf p1s :sound) (getf p2f :sound) (getf p1f :sound) p2-monotonic))
       (format t "  held-out search cell saving (Pass0Cold - Pass1Struct): ~+:d cells~%" search-saving)
       (format t "  net total ledger saving (Pass0Cold - [Pass1Struct + Learn]): ~+:d cells~%" net-ledger)
       (format t "  total elapsed: ~,1f s~%" (seconds-since t0))
       (format t "  ~a~%" (if passed "passed" "FAILED"))
       (sb-ext:exit :code (if passed 0 1))))))

;;; Multi-Pass Escalating-Depth 2D ARC-AGI-2 Campaign Runner
;;;
;;;   sbcl --noinform --dynamic-space-size 12000 --script gates/arc-agi-2-deep.lisp \
;;;        [jobs=32] [start-pass=0] [passes=8] [hours=4.6] [every=1] [scale=0] [resume=PATH]
;;;
;;; References:
;;;   - docs/v2_kernel_assessment_and_experiments.md §7 (Steps 1-4: Stage-0 HOF unfolding,
;;;     L1->L2->L3 caches + Cross-Table Constant AU + Minton utility, Erlangen modal bg, 1-WL objects)
;;;   - docs/information_routing_and_experimentation.md §12.2, §14.4-§14.7
;;;
;;; Strict Hygiene & Non-Circularity Protocol:
;;;   1. Zero human-seeded 2D/D4 library (*LIBRARY* = '(); arc2d-lib.sexp completely withheld).
;;;   2. Zero :HELD-OUT leakage: :HELD-OUT test grids are NEVER read during search, Hora harvesting,
;;;      X5 subspace repair, Cross-Table Constant AU, guard synthesis, Minton ratification, or X6 laws.
;;;   3. Disjoint Official Corpus Evaluation on EVERY pass p = 0 .. P-1:
;;;      - EVAL-XFER (120 official ARC-AGI-2 public evaluation tasks): uses store S_full^(p)
;;;        consolidated strictly from the :ROWS of the 1,000 ARC-AGI-2 training tasks (0 overlap).
;;;      - EVAL-ADAPT (120 official ARC-AGI-2 eval tasks, p >= 1): consolidates S_full^(p) + D_eval's
;;;        own visible demonstration :ROWS (0 :HELD-OUT reads) to measure test-time cohort adaptation.
;;;      - TRAIN-2FOLD-XFER (1,000 ARC-AGI-2 training tasks): maintains two completely independent
;;;        500-task training trajectories T_0 (even) and T_1 (odd) with zero cross-fold coupling;
;;;        scores odd tasks under S_0^(p) and even tasks under S_1^(p) strictly out-of-task & out-of-sample.
;;;      - TRAIN-COHORT (1,000 ARC-AGI-2 training tasks): scores T_0 u T_1 on unseen :HELD-OUT grids.
;;;   4. Durable per-pass checkpointing to gates/results/arc-agi-2-deep.txt and
;;;      gates/results/arc-agi-2-campaign/ immediately as each pass completes, plus task-level
;;;      resilient shard recovery (.trying sentinel + automatic shard retry) for ultra-deep passes.

(require :sb-posix)
(defparameter cl-user::*arc2-deep-script* *load-truename*)
(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(cl-user::v2-load-gate-file cl-user::*gates-directory* "ladder" '("stage0-laws" "prelude"))
(in-package #:lisploop2)

(defun a2-opt (key &optional default)
  (let ((prefix (concatenate 'string key "=")))
    (dolist (arg (rest sb-ext:*posix-argv*) default)
      (when (and (> (length arg) (length prefix)) (string= prefix arg :end2 (length prefix)))
        (return (subseq arg (length prefix)))))))

(defun a2-int (key default)
  (let ((v (a2-opt key))) (if v (parse-integer v) default)))

(defun a2-float (key default)
  (let ((v (a2-opt key)))
    (if v (let ((*read-eval* nil)) (float (read-from-string v) 1d0)) (float default 1d0))))

(defun a2-file (control &rest args)
  (merge-pathnames (apply #'format nil control args) cl-user::*gates-directory*))

(defun a2-vkind (v)
  (case v
    ((:sound :impostor :unsolved) v)
    ((:underdetermined :underdetermined-with-a-fit) :undetermined)
    (t :other)))

(defun a2-rung (base-sz)
  (cond ((null base-sz) 0)
        ((<= base-sz 11) 1)
        ((<= base-sz 17) 2)
        ((<= base-sz 29) 3)
        (t 4)))

(defun a2-aggregate-steps (sprob sroute sspent scls ns)
  "Pre-aggregate NS raw step rows by (PROBLEM . ROUTE), summing SPENT and CLASSES so deep
400M-800M cell tasks emit ~20 compact summary rows instead of 80,000+ raw step rows while
preserving 100% identical DERIVATION classes and REFLECT-POLICY route totals (reflect.lisp §4.2)."
  (let ((agg (make-hash-table :test 'equal))
        (keys '()))
    (dotimes (s ns)
      (let* ((pr (svref sprob s))
             (rt-raw (svref sroute s))
             (rt (if (none-p rt-raw) nil rt-raw))
             (k (cons pr rt))
             (cell (gethash k agg)))
        (unless cell
          (setf cell (cons 0 0)
                (gethash k agg) cell)
          (push k keys))
        (incf (car cell) (svref sspent s))
        (incf (cdr cell) (svref scls s))))
    (loop for k in (nreverse keys)
          for cell = (gethash k agg)
          collect (list (car k) (cdr k) nil (car cell) (cdr cell) nil))))

(defun a2-readable-sexp-p (x)
  "True when X prints readably under PRIN1 without #<...> struct tokens (e.g. (:ROW #<SPACE ...>))."
  (cond ((or (null x) (symbolp x) (numberp x) (characterp x) (stringp x)) t)
        ((consp x) (and (a2-readable-sexp-p (car x)) (a2-readable-sexp-p (cdr x))))
        ((simple-vector-p x) (every #'a2-readable-sexp-p x))
        (t nil)))

(defun a2-serialize-rec (rec)
  "Serialize settled :PROBLEMS, pre-aggregated :STEPS, and unsolved :STEPPING stones strictly from training :ROWS."
  (multiple-value-bind (problems pcols steps scols) (derivation rec)
    (let* ((np (space-n problems)) (ns (space-n steps))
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
           (sspent (column-named 'spent scols))
           (scls (column-named 'classes scols)))
      (list :record-work (record-work rec)
            :problems
            (loop for p below np
                  for par = (svref parent p)
                  for on = (and (svref on-p p) t)
                  for w = (svref win p)
                  for fill = (and on (hole-fill-term (svref req p) (svref ans p)))
                  for fspec = (and fill
                                   (let ((cand (list (term->sexp fill)
                                                     (loop for v in (term-variables fill)
                                                           collect (cons (term-head v) (term-type v)))
                                                     (term-type fill))))
                                     (and (a2-readable-sexp-p cand) cand)))
                  for ctag = (cond ((aggregate-key-of-construct (svref construct p)))
                                   ((and (none-p par) (not (none-p (svref construct p)))) :projected)
                                   (t nil))
                  collect (list (if (none-p par) nil par) ctag
                                (aref paths-vec (svref pcol p))
                                (svref pspent p) (svref sig p) (svref rsn p)
                                (and fill t) (if (or (not fill) (none-p w)) nil w)
                                fspec))
            :steps (a2-aggregate-steps sprob sroute sspent scls ns)
            :stepping
            (loop for rid in (sort (loop for k being the hash-keys of (record-stepping rec) collect k) #'<)
                  append (loop for st in (gethash rid (record-stepping rec))
                               for tm = (getf st :term)
                               for entry = (and tm
                                                (list rid (getf st :kind) (term->sexp tm)
                                                      (loop for v in (term-variables tm)
                                                            collect (cons (term-head v) (term-type v)))
                                                      (term-type tm) (getf st :gain)))
                               when (and entry (a2-readable-sexp-p entry))
                                 collect entry))
            :messages
            (loop for rid in (sort (loop for k being the hash-keys of (record-messages rec) collect k) #'<)
                  for minfo = (gethash rid (record-messages rec))
                  for entry = (and minfo
                                   (list rid
                                         :count (or (getf minfo :count) 0)
                                         :woken-ops (getf minfo :woken-ops)
                                         :wake-spent (getf minfo :wake-spent)
                                         :why-stages (getf minfo :why-stages)
                                         :why-spent (getf minfo :why-spent)))
                  when (and entry (a2-readable-sexp-p entry))
                    collect entry)))))

(defun a2-merge-records (rows forms-by-key)
  "Rehydrate worker record summaries strictly from training :ROWS (zero :HELD-OUT access)."
  (let ((rec (make-record)))
    (flet ((intern-ch (chain)
             (let ((tbl (record-path-ids rec)))
               (or (gethash chain tbl)
                   (let ((id (length (record-paths rec))))
                     (vector-push-extend chain (record-paths rec))
                     (setf (gethash chain tbl) id)))))
           (mk-root (form)
             (let* ((tk (read-task (getf form :name) (getf form :params)
                                   (getf form :returns) (getf form :rows)
                                   :dataset 'arc2d))
                    (rws (task-rows tk)))
               (%make-problem :space (make-space (length rws) :name (task-name tk))
                              :dataset 'arc2d
                              :leaves (loop for v in (task-params tk) for k from 0
                                            collect (cons v (map 'simple-vector (lambda (row) (nth k (car row))) rws)))
                              :type (task-returns tk)
                              :target (map 'simple-vector #'cdr rws)))))
      (dolist (r rows)
        (let* ((sum (getf r :record))
               (form (gethash (getf r :name) forms-by-key))
               (root-tp (if form (read-type (getf form :returns)) :int)))
          (when sum
            (incf (record-work rec) (or (getf sum :record-work) 0))
            (let ((p-off (length (record-problems rec))))
              (when form (setf (gethash p-off (record-roots rec)) (mk-root form)))
              (dolist (prow (getf sum :problems))
                (destructuring-bind (par ctag chain pspent sig rsn on win fspec) prow
                  (declare (ignore ctag))
                  (let* ((pid (intern-ch chain))
                         (last-h (and chain (consp (car (last chain))) (cdar (last chain))))
                         (hsym (if (member last-h '(?fib ?cpix) :test #'eq) last-h '?h)))
                    (if (and on fspec)
                        (let* ((ftm (ignore-errors (parse-term (first fspec) (second fspec) (third fspec))))
                               (ftp (third fspec)))
                          (if ftm
                              (vector-push-extend
                               (vector (if par (+ p-off par) *none*) *none*
                                       (app '= (hole hsym ftp) (wanted ftp))
                                       1 1 pspent 1 (app '= ftm (wanted ftp)) *none*
                                       pid sig rsn (or win *none*)
                                       (and par t))
                               (record-problems rec))
                              (vector-push-extend
                               (vector (if par (+ p-off par) *none*) *none*
                                       (app '= (hole hsym ftp) (wanted ftp))
                                       1 1 pspent 2 *none* *none*
                                       pid sig rsn *none* nil)
                               (record-problems rec))))
                        (let ((utp (if par :int root-tp)))
                          (vector-push-extend
                           (vector (if par (+ p-off par) *none*) *none*
                                   (app '= (hole hsym utp) (wanted utp))
                                   1 1 pspent (if (= rsn 4) 0 2) *none* *none*
                                   pid sig rsn *none* nil)
                           (record-problems rec)))))))
              (dolist (srow (getf sum :steps))
                (destructuring-bind (sp sr pr spent cls ended) srow
                  (vector-push-extend
                   (vector (+ p-off sp) (or sr *none*) (or pr *none*) spent cls ended)
                   (record-steps rec))))
              (dolist (st (getf sum :stepping))
                (destructuring-bind (rid kind sexp env tp gain) st
                  (let ((tm (ignore-errors (parse-term sexp env tp))))
                    (when tm
                      (push (list :kind kind :term tm :gain gain)
                            (gethash (+ p-off rid) (record-stepping rec)))))))
              (dolist (m (getf sum :messages))
                (when (and (consp m) (integerp (first m)))
                  (setf (gethash (+ p-off (first m)) (record-messages rec)) (rest m))))))))
      (maphash (lambda (k v) (setf (gethash k (record-stepping rec)) (nreverse v))) (record-stepping rec))
      rec)))

(defun a2-merge-rows-with-archive (current-rows solved-archive)
  "Keep cumulative :ROWS-solved records in SOLVED-ARCHIVE (keyed by task :NAME, strictly from
training :ROWS with 0 :HELD-OUT inspection!) so multi-pass reflection never forgets an earlier
pass's solved training derivation while replacing unsolved entries whenever a later pass solves."
  (dolist (r current-rows)
    (when (getf r :train-solved)
      (setf (gethash (getf r :name) solved-archive) r)))
  (let ((seen (make-hash-table :test 'eq))
        (out '()))
    (dolist (r current-rows)
      (let* ((nm (getf r :name))
             (arch (gethash nm solved-archive)))
        (setf (gethash nm seen) t)
        (push (if (and (not (getf r :train-solved)) arch) arch r) out)))
    (maphash (lambda (nm arch)
               (unless (gethash nm seen) (push arch out)))
             solved-archive)
    (nreverse out)))

(defun a2-consolidate (train-rows forms-by-key store-out-path &key prior-store-path
                                                                   (hora-budget 4000000)
                                                                   (max-hora 64))
  "Consolidate training :ROWS records into STORE-OUT-PATH with deep X5 2-axis Hora repair,
Cross-Table Constant AU, L2/L3 Minton ratification, scope guards, and X6 container/functor laws."
  (let* ((*kernel* (fresh-kernel))
         (*library* '())
         (*solvers* (integer-solvers))
         (prior-entries '())
         (prior-policy nil)
         (res-ledger (make-ledger))
         (guard-ledger (make-ledger))
         (x6-ledger (make-ledger)))
    (when (and prior-store-path (probe-file prior-store-path))
      (setf prior-entries (load-store prior-store-path))
      (setf prior-policy (let ((al '()))
                           (maphash (lambda (k v) (push (cons k v) al)) (kernel-route-policy *kernel*))
                           al)))
    (let* ((merged (a2-merge-records train-rows forms-by-key))
           (upgraded (progn
                       (discover-dataset-laws merged x6-ledger)
                       (let ((*use-hof-routes* t)
                             (*use-scope-guards* t)
                             (*use-symmetry* t)
                             (*max-size* 14))
                         (solve-hora-residual-tasks merged :budget hora-budget
                                                           :max-tasks max-hora
                                                           :ledger res-ledger)))))
      (multiple-value-bind (ref-entries hofs policy ref-cells)
          (reflect-record merged :min-tasks 2 :au-min-tasks 2
                                 :max-landmarks 32 :max-skeletons 24
                                 :synthesize-guards nil :discover-datasets nil :install nil :clear nil)
        (declare (ignore hofs))
        (let* ((prior-names (mapcar #'entry-name prior-entries))
               (fresh-entries (remove-if (lambda (e)
                                           (or (member (entry-name e) prior-names :test #'eq)
                                               (simp-redundant-entry-p e)))
                                         ref-entries))
               (all-raw (append prior-entries fresh-entries)))
          (clear-reflection)
          (dolist (kv prior-policy)
            (setf (gethash (car kv) (kernel-route-policy *kernel*)) (cdr kv)))
          (maphash (lambda (k v) (setf (gethash k (kernel-route-policy *kernel*)) v)) policy)
          (dolist (e all-raw)
            (let ((saved-w (entry-work e)))
              (define-entry e)
              (setf (entry-work e) saved-w)))
          (learn-scope-guards fresh-entries :record merged :ledger guard-ledger)
          (setf prior-entries (ratify-entries-minton-on-record prior-entries merged)
                all-raw (append prior-entries fresh-entries))
          (let* ((sym-before (scope-reorient-work))
                 (x6-scope (append *grammar*
                                   (loop for e in all-raw
                                         unless (eq :l1 (entry-tier e))
                                           collect (entry-name e))))
                 (x6-laws (let ((*use-symmetry* t))
                            (discover-x6-laws :scope x6-scope :ledger x6-ledger)))
                 (cat (let ((*use-symmetry* t)) (scope-sym-catalog)))
                 (sym-cells (+ (- (scope-reorient-work) sym-before) (ledger-total x6-ledger)))
                 (lcells (+ ref-cells (ledger-total res-ledger) (ledger-total guard-ledger) sym-cells)))
            (save-store store-out-path :entries all-raw :laws t :reflect-laws t
                        :instances t :trials nil :motifs t :vocab nil :meta t)
            (values lcells all-raw upgraded (length x6-laws)
                    (length (sym-catalog-law-solvers cat))
                    (length (sym-catalog-dual-charts cat))
                    (length (sym-catalog-qsolvers cat)))))))))

(defun a2-peek-store-entries (store-path)
  "Load STORE-PATH inside an isolated temporary *KERNEL* to inspect its ENTRY list cleanly."
  (when (and store-path (probe-file store-path))
    (let ((*kernel* (fresh-kernel))
          (*library* '())
          (*solvers* '()))
      (load-store store-path))))

(defvar *a2-base-kernel* nil
  "Pristine Stage-0 kernel snapshot forked before each store load in persistent queue workers.")

(defun a2-setup-worker-store (store-path)
  (unless *a2-base-kernel*
    (setf *a2-base-kernel* (fresh-kernel *kernel*)))
  (setf *kernel* (fresh-kernel *a2-base-kernel*))
  (clear-reflection)
  (clear-dataset-instances *kernel*)
  (setf *solvers* (integer-solvers)
        *library* '()
        *vocabulary* nil)
  (when (and store-path (plusp (length store-path)))
    (load-store store-path)
    (setf *use-hof-routes* t
          *use-scope-guards* t
          *use-route-policy* t
          *use-scope-order* t
          *use-wake* nil
          *use-laws* :auto
          *use-dual-charts* :auto
          *use-clique-cuts* :auto)))

(defun a2-read-safe-forms (path)
  "Read all complete line-delimited forms from PATH, skipping any truncated or unreadable line
without dropping subsequent completed task rows."
  (let ((acc '()))
    (when (probe-file path)
      (with-open-file (s path :direction :input)
        (let ((*package* (find-package '#:lisploop2)) (*read-eval* nil))
          (loop for line = (read-line s nil :eof)
                until (eq line :eof)
                for form = (and (plusp (length line))
                                (ignore-errors (values (read-from-string line nil nil))))
                when (and (consp form) (integerp (getf form :idx)))
                  do (push form acc)))))
    (nreverse acc)))

(defun a2-append-worker-row (out-path row)
  "Append one completed worker ROW to OUT-PATH and close immediately so an abnormal exit on a
subsequent task never triggers CL:WITH-OPEN-FILE's (:ABORT T) file deletion on OUT-PATH."
  (with-open-file (out out-path :direction :output :if-exists :append :if-does-not-exist :create)
    (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil))
      (prin1 row out)
      (terpri out)
      (finish-output out))))

(defun a2-run-one-worker-task (form idx budget capture-p out-path &optional qtrack)
  "Execute and flush a single task inside a worker, returning T."
  (reset-task-isolation)
  (let* ((task (read-task (getf form :name) (getf form :params)
                          (getf form :returns) (getf form :rows)
                          :dataset 'arc2d))
         (rec (and capture-p (make-record)))
         (*record* rec)
         (outcome (solve-task task :budget budget))
         (prog (outcome-program outcome))
         (train-ok (eq :solved (outcome-status outcome)))
         (csz (and prog (nodes (term-size prog))))
         (bsz (and prog (nodes (base-term-size prog))))
         (types (mapcar #'term-type (task-params task)))
         (held (loop for (inputs output) in (getf form :held-out)
                     collect (cons (mapcar #'read-value inputs types)
                                   (read-value output (task-returns task)))))
         (score (and prog
                     (count-if (lambda (r) (cell= (cdr r) (program-value prog task r)))
                               held)))
         (guess (or prog (outcome-held outcome)))
         (gscore (if guess
                     (count-if (lambda (r)
                                 (cell= (cdr r) (ignore-errors (program-value guess task r))))
                               held)
                     0))
         (verd (a2-vkind (verdict outcome score (length held))))
         (exact-g (= gscore (length held)))
         (ser-rec (and rec (a2-serialize-rec rec)))
         (row (list :idx idx
                    :name (getf form :name)
                    :family (getf form :family)
                    :train-solved train-ok
                    :verdict verd
                    :exact-guess exact-g
                    :hora-repaired (and prog (some (lambda (n) (search "Hora SUBSPACE" n))
                                                   (outcome-notes outcome))
                                        t)
                    :cells (outcome-work outcome)
                    :seconds (outcome-seconds outcome)
                    :size csz
                    :base-size bsz
                    :program (and prog (princ-to-string prog))
                    :guess-program (and (not prog) exact-g guess (princ-to-string guess))
                    :record ser-rec)))
    (a2-append-worker-row out-path (if qtrack (list* :qtrack qtrack row) row)))
  ;; Release all per-task banks and weak terms immediately before the next deep search starts.
  (reset-task-isolation)
  (sb-ext:gc :full t)
  t)

(defun a2-run-queue-worker (queue-path claims-dir out-path trying-path sym-p budget max-sz max-cls)
  "Dynamic work-stealing worker: atomically claims individual tasks via POSIX MKDIR across all pass
tracks, keeping all 32 cores saturated until < 32 single tasks remain in the pass."
  (let* ((items (coerce (read-forms queue-path) 'simple-vector))
         (n-items (length items))
         (forms-cache (make-hash-table :test 'equal))
         (prior-done (a2-read-safe-forms out-path))
         (crashed-item (and (probe-file trying-path)
                            (ignore-errors
                              (with-open-file (ts trying-path) (read ts nil nil)))))
         (cur-store :uninitialized)
         (*use-symmetry* sym-p)
         (*max-size* max-sz)
         (*max-classes* max-cls))
    (labels ((forms-vec (tpath)
               (or (gethash tpath forms-cache)
                   (setf (gethash tpath forms-cache)
                         (coerce (read-forms tpath) 'simple-vector)))))
      (when (and (integerp crashed-item) (< -1 crashed-item n-items))
        (ignore-errors (delete-file trying-path))
        (destructuring-bind (iid qtrack tpath idx spath cap-p) (svref items crashed-item)
          (declare (ignore iid spath cap-p))
          (let* ((fvec (forms-vec tpath))
                 (cform (and (< -1 idx (length fvec)) (svref fvec idx))))
            (when cform
              (format t "[WARN] Marking previously crashed task item=~d idx=~d (~s) as :UNSOLVED cutoff and continuing worker.~%"
                      crashed-item idx (getf cform :name))
              (finish-output)
              (push (list :qtrack qtrack :idx idx :name (getf cform :name) :family (getf cform :family)
                          :train-solved nil :verdict :unsolved :exact-guess nil :hora-repaired nil
                          :cells budget :seconds 0.0 :size nil :base-size nil
                          :program nil :guess-program nil :record nil)
                    prior-done)))))
      (with-open-file (out out-path :direction :output :if-exists :supersede)
        (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil))
          (dolist (row prior-done)
            (prin1 row out) (terpri out))
          (finish-output out)))
      (dotimes (item-id n-items)
        (let ((cdir (format nil "~a/c~d" claims-dir item-id)))
          (when (and (not (probe-file cdir))
                     (ignore-errors (sb-posix:mkdir cdir #o755)))
            (destructuring-bind (iid qtrack tpath idx spath cap-p) (svref items item-id)
              (declare (ignore iid))
              (unless (equal spath cur-store)
                (a2-setup-worker-store spath)
                (setf cur-store spath)
                (sb-ext:gc :full t))
              (let ((form (svref (forms-vec tpath) idx)))
                (with-open-file (ts trying-path :direction :output :if-exists :supersede)
                  (prin1 item-id ts) (terpri ts))
                (a2-run-one-worker-task form idx budget cap-p out-path qtrack)
                (ignore-errors (delete-file trying-path))))))))))

(defun a2-run-worker ()
  (let* ((queue-path (a2-opt "queue" ""))
         (claims-dir (a2-opt "claims" ""))
         (out-path (a2-opt "out"))
         (trying-path (concatenate 'string out-path ".trying"))
         (sym-p (string= (a2-opt "sym" "1") "1"))
         (budget (a2-int "budget" 25000000))
         (max-sz (a2-int "max-size" 13))
         (max-cls (a2-int "max-classes" 5000000)))
    (when (plusp (length queue-path))
      (return-from a2-run-worker
        (a2-run-queue-worker queue-path claims-dir out-path trying-path sym-p budget max-sz max-cls)))
    (let* ((tasks-path (a2-opt "tasks"))
           (store-path (a2-opt "store" ""))
           (capture-p (string= (a2-opt "capture" "0") "1"))
           (every (a2-int "every" 1))
           (fold-mod (a2-int "fold-mod" 0))
           (fold-rem (a2-int "fold-rem" -1))
           (shard-str (a2-opt "shard" "0/1"))
           (slash (position #\/ shard-str))
           (s-idx (parse-integer shard-str :end slash))
           (s-cnt (parse-integer shard-str :start (1+ slash)))
           (forms (read-forms tasks-path))
           (prior-done (a2-read-safe-forms out-path))
           (done-ht (make-hash-table :test 'eql))
           (crashed-idx (and (probe-file trying-path)
                             (ignore-errors
                               (with-open-file (ts trying-path) (read ts nil nil)))))
           (*use-symmetry* sym-p)
           (*max-size* max-sz)
           (*max-classes* max-cls))
      (dolist (pf prior-done)
        (setf (gethash (getf pf :idx) done-ht) pf))
      (when (integerp crashed-idx)
        (ignore-errors (delete-file trying-path))
        (let ((cform (and (< -1 crashed-idx (length forms)) (nth crashed-idx forms))))
          (when (and cform (not (gethash crashed-idx done-ht)))
            (format t "[WARN] Marking previously crashed task idx=~d (~s) as :UNSOLVED cutoff and continuing shard.~%"
                    crashed-idx (getf cform :name))
            (finish-output)
            (setf (gethash crashed-idx done-ht)
                  (list :idx crashed-idx :name (getf cform :name) :family (getf cform :family)
                        :train-solved nil :verdict :unsolved :exact-guess nil :hora-repaired nil
                        :cells budget :seconds 0.0 :size nil :base-size nil
                        :program nil :guess-program nil :record nil)))))
      (a2-setup-worker-store store-path)
      (sb-ext:gc :full t)
      (with-open-file (out out-path :direction :output :if-exists :supersede)
        (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil))
          (maphash (lambda (idx row)
                     (declare (ignore idx))
                     (prin1 row out) (terpri out))
                   done-ht)
          (finish-output out)))
      (let ((k -1))
        (loop for form in forms for idx from 0
              for pos = (floor idx every)
              when (zerop (mod idx every))
              when (or (<= fold-mod 0) (= (mod pos fold-mod) fold-rem))
                do (incf k)
                   (when (and (= s-idx (mod k s-cnt))
                              (not (gethash idx done-ht)))
                     (with-open-file (ts trying-path :direction :output :if-exists :supersede)
                       (prin1 idx ts) (terpri ts))
                     (a2-run-one-worker-task form idx budget capture-p out-path)
                     (ignore-errors (delete-file trying-path))))))))

(defun a2-run-batch (specs max-jobs &key (dynamic-space-size 14000) (max-retries 3))
  "Execute worker SPECS across up to MAX-JOBS concurrent 14GB-ceiling SBCL workers, automatically
retrying any crashed worker shard (skipping its offending task via .trying) without aborting."
  (when (null specs) (return-from a2-run-batch nil))
  (let* ((pending (loop for (part log args) in specs
                        collect (list (pathname-name part)
                                      (list* "worker=1" (format nil "out=~a" part) args)
                                      log 0)))
         (running '())
         (heap-arg (princ-to-string dynamic-space-size))
         (script-str (sb-ext:native-namestring cl-user::*arc2-deep-script*)))
    (labels ((launch-next ()
               (destructuring-bind (label args log-path tries) (pop pending)
                 (ensure-directories-exist log-path)
                 (let ((proc (sb-ext:run-program
                              sb-ext:*runtime-pathname*
                              (append (list "--core" (sb-ext:native-namestring sb-ext:*core-pathname*)
                                            "--noinform" "--dynamic-space-size" heap-arg
                                            "--script" script-str)
                                      args)
                              :wait nil :error :output
                              :if-output-exists (if (zerop tries) :supersede :append)
                              :output log-path)))
                   (push (list proc label args log-path tries) running))))
             (terminate-all ()
               (dolist (item running)
                 (let ((proc (first item)))
                   (when (sb-ext:process-alive-p proc)
                     (ignore-errors (sb-ext:process-kill proc sb-posix:sigterm)))))
               (dolist (item running)
                 (ignore-errors (sb-ext:process-wait (first item))))
               (setf running '()))
             (reap-finished ()
               (let ((still '()) (fatal nil))
                 (dolist (item running)
                   (destructuring-bind (proc label args log-path tries) item
                     (if (sb-ext:process-alive-p proc)
                         (push item still)
                         (let ((code (sb-ext:process-exit-code proc)))
                           (unless (eql 0 code)
                             (if (< tries max-retries)
                                 (progn
                                   (format t "~&  [RETRY ~d/~d] Worker ~a exited ~a; resuming shard cleanly...~%"
                                           (1+ tries) max-retries label code)
                                   (when (probe-file log-path)
                                     (with-open-file (in log-path)
                                       (let* ((lines (loop for l = (read-line in nil nil) while l collect l))
                                              (n-lines (length lines)))
                                         (dolist (hl (subseq lines 0 (min 15 n-lines)))
                                           (format t "    [worker-head] ~a~%" hl))
                                         (when (> n-lines 15)
                                           (dolist (tl (subseq lines (max 15 (- n-lines 10))))
                                             (format t "    [worker-tail] ~a~%" tl))))))
                                   (finish-output)
                                   (push (list label args log-path (1+ tries)) pending))
                                 (setf fatal (list label code log-path))))))))
                 (setf running still)
                 (when fatal
                   (destructuring-bind (label code log-path) fatal
                     (format t "~&ARC-AGI-2 worker ~a failed after ~d retries (exit ~a); log at ~a~%"
                             label max-retries code log-path)
                     (when (probe-file log-path)
                       (with-open-file (in log-path)
                         (loop repeat 40 for line = (read-line in nil nil) while line
                               do (format t "  ~a~%" line))))
                     (finish-output)
                     (terminate-all)
                     (sb-ext:exit :code 2))))))
      (unwind-protect
           (loop while (or pending running)
                 do (loop while (and pending (< (length running) max-jobs))
                          do (launch-next))
                    (reap-finished)
                    (when running (sleep 0.03)))
        (terminate-all)))))

(defun a2-run-dynamic-pass (pass workdir jobs every budget max-sz max-cls track-defs)
  "Build a flat dynamic work-stealing queue across TRACK-DEFS = ((QTRACK TASKS-PATH N-RAW FOLD-MOD FOLD-REM STORE CAPTURE-P) ...),
execute across JOBS persistent workers, clean up temp queue/claim files, and return track->rows alist."
  (let* ((queue-path (format nil "~a/p~d-queue.sexp" workdir pass))
         (claims-dir (format nil "~a/p~d-claims" workdir pass))
         (n-items 0))
    (ignore-errors (sb-ext:delete-directory (concatenate 'string claims-dir "/") :recursive t))
    (ensure-directories-exist (concatenate 'string claims-dir "/"))
    (with-open-file (qout queue-path :direction :output :if-exists :supersede)
      (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil))
        (dolist (td track-defs)
          (destructuring-bind (qtrack tpath n-raw fold-mod fold-rem spath cap-p) td
            (dotimes (idx n-raw)
              (when (zerop (mod idx every))
                (let ((pos (floor idx every)))
                  (when (or (<= fold-mod 0) (= (mod pos fold-mod) fold-rem))
                    (prin1 (list n-items qtrack tpath idx (or spath "") cap-p) qout)
                    (terpri qout)
                    (incf n-items)))))))))
    (let* ((n-workers (max 1 (min jobs n-items)))
           (w-args (list (format nil "queue=~a" queue-path)
                         (format nil "claims=~a" claims-dir)
                         (format nil "budget=~d" budget)
                         (format nil "max-size=~d" max-sz)
                         (format nil "max-classes=~d" max-cls)
                         "sym=1"))
           (w-specs (loop for w below n-workers
                          collect (list (format nil "~a/p~d-w~d.sexp" workdir pass w)
                                        (format nil "~a/p~d-w~d.log" workdir pass w)
                                        w-args)))
           (by-track (make-hash-table :test 'equal)))
      (a2-run-batch w-specs n-workers)
      (dolist (sp w-specs)
        (dolist (row (a2-read-safe-forms (first sp)))
          (let ((qt (getf row :qtrack))
                (clean (loop for (k v) on row by #'cddr unless (eq k :qtrack) append (list k v))))
            (push clean (gethash qt by-track))))
        (ignore-errors (delete-file (first sp)))
        (ignore-errors (delete-file (second sp))))
      (ignore-errors (delete-file queue-path))
      (ignore-errors (sb-ext:delete-directory (concatenate 'string claims-dir "/") :recursive t))
      (loop for td in track-defs
            for qt = (first td)
            collect (cons qt (sort (gethash qt by-track) #'< :key (lambda (r) (getf r :idx))))))))

(defun a2-save-pass-row-summaries (campaign-dir pass track-alist)
  "Persist compact per-task summary rows (without :RECORD bloat) for every track on PASS."
  (let ((path (format nil "~a/pass-~d-rows-summary.sexp" campaign-dir pass)))
    (with-open-file (out path :direction :output :if-exists :supersede)
      (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil))
        (dolist ( pair track-alist)
          (let ((tlabel (car pair)) (rows (cdr pair)))
            (dolist (r rows)
              (prin1 (append (list :pass pass :track tlabel)
                             (loop for (k v) on r by #'cddr
                                   unless (eq k :record) append (list k v)))
                     out)
              (terpri out))))))))

(defun a2-pass-schedule (pass budget0 scale)
  "Return (VALUES BUDGET MAX-SIZE MAX-CLASSES HORA-BUDGET MAX-HORA) for PASS >= 0.
Capping *MAX-CLASSES* at 5,000,000 bounds stored bank memory to ~2.2GB on small-row spaces while
streaming 2-level early comparison evaluates 400M-850M+ candidate cells in O(1) extra memory."
  (let* ((mults #(1.0d0 1.6d0 2.6d0 4.0d0 6.0d0 9.0d0 13.0d0 18.0d0 24.0d0))
         (m (svref mults (min pass (1- (length mults)))))
         (b (round (* budget0 scale m)))
         (msz (min 16 (+ 13 (floor (1+ pass) 2))))
         (mcls 5000000)
         (hbud (min 15000000 (max 2500000 (floor b 12))))
         (mhora (min 128 (+ 48 (* 12 pass)))))
    (values b msz mcls hbud mhora)))

(defun a2-summarize-rows (rows)
  (let* ((snd (remove :sound rows :key (lambda (r) (getf r :verdict)) :test-not #'eq))
         (r1 (count 1 snd :key (lambda (r) (a2-rung (getf r :base-size)))))
         (r2 (count 2 snd :key (lambda (r) (a2-rung (getf r :base-size)))))
         (r3 (count 3 snd :key (lambda (r) (a2-rung (getf r :base-size)))))
         (r4 (count 4 snd :key (lambda (r) (a2-rung (getf r :base-size))))))
    (list :total (length rows)
          :train-solved (count-if (lambda (r) (getf r :train-solved)) rows)
          :sound (length snd)
          :exact-guess (count-if (lambda (r) (getf r :exact-guess)) rows)
          :impostor (count :impostor rows :key (lambda (r) (getf r :verdict)))
          :undetermined (count :undetermined rows :key (lambda (r) (getf r :verdict)))
          :unsolved (count :unsolved rows :key (lambda (r) (getf r :verdict)))
          :r1 r1 :r2 r2 :r3 r3 :r4 r4
          :cells (reduce #'+ rows :key (lambda (r) (getf r :cells)))
          :sound-rows snd)))

(defun a2-format-summary-row (stream label pass budget max-sz rows lcells elapsed-s)
  (let ((s (a2-summarize-rows rows)))
    (format stream "~22a | P~d | ~11:d | ~2d | ~5d/~4d | ~6d | ~4d | ~5d | ~2d/~2d/~2d/~2d | ~16:d | ~13:d | ~7,1fs~%"
            label pass budget max-sz
            (getf s :sound) (getf s :total)
            (getf s :exact-guess)
            (getf s :impostor)
            (getf s :train-solved)
            (getf s :r1) (getf s :r2) (getf s :r3) (getf s :r4)
            (getf s :cells) lcells elapsed-s)))

(defun a2-write-checkpoint (report-path campaign-dir pass prior-table-lines history n-eval n-train
                            cumul-eval-sound cumul-train-xfer-sound cumul-train-cohort-sound
                            latest-entries t0 prior-elapsed-s)
  (let ((tot-elapsed (+ prior-elapsed-s (seconds-since t0))))
    (dolist (path (list report-path
                        (format nil "~a/pass-~d-checkpoint.txt" campaign-dir pass)))
      (with-open-file (out path :direction :output :if-exists :supersede)
        (format out "=====================================================================================================================================================~%")
        (format out "ARC-AGI-2 MULTI-PASS ESCALATING-DEPTH CAMPAIGN (Checkpoint after Pass ~d | Total Elapsed: ~,1f s = ~,2f hrs)~%"
                pass tot-elapsed (/ tot-elapsed 3600d0))
        (format out "Hygiene: *LIBRARY* = '() (0 arc2d-lib.sexp) | 0 :HELD-OUT reads anywhere during train/consolidate | Disjoint D_train (~d) & Official D_eval (~d)~%"
                n-train n-eval)
        (format out "-----------------------------------------------------------------------------------------------------------------------------------------------------~%")
        (format out "~22a | ~2a | ~11a | ~2a | ~10a | ~6a | ~4a | ~5a | ~11a | ~16a | ~13a | ~8a~%"
                "Track" "Ps" "Budget/Task" "Sz" "Sound/N" "ExGues" "Imp" "TrSlv" "R1/R2/R3/R4" "Search Cells" "Learn Cells" "PassTime")
        (format out "-----------------------------------------------------------------------------------------------------------------------------------------------------~%")
        (dolist (tl prior-table-lines)
          (format out "~a~%" tl))
        (dolist (h (reverse history))
          (apply #'a2-format-summary-row out h))
        (format out "-----------------------------------------------------------------------------------------------------------------------------------------------------~%")
        (format out "Cumulative Unique Out-of-Sample SOUND Tasks Solved Across Passes 0..~d:~%" pass)
        (format out "  * Official ARC-AGI-2 Public Evaluation (~d tasks, strict transfer / adapted): ~3d / ~4d (~5,2f%)~%"
                n-eval (hash-table-count cumul-eval-sound) n-eval
                (* 100d0 (/ (hash-table-count cumul-eval-sound) (max 1d0 (float n-eval 1d0)))))
        (format out "  * ARC-AGI-2 Training Set (~:d tasks, strict 2-fold out-of-task Xfer)       : ~3d / ~4d (~5,2f%)~%"
                n-train (hash-table-count cumul-train-xfer-sound) n-train
                (* 100d0 (/ (hash-table-count cumul-train-xfer-sound) (max 1d0 (float n-train 1d0)))))
        (format out "  * ARC-AGI-2 Training Set (~:d tasks, cohort out-of-sample :HELD-OUT)       : ~3d / ~4d (~5,2f%)~%"
                n-train (hash-table-count cumul-train-cohort-sound) n-train
                (* 100d0 (/ (hash-table-count cumul-train-cohort-sound) (max 1d0 (float n-train 1d0)))))
        (format out "~%--- Consolidated Full-1000 Store Library Entries at Pass ~d (~d entries: ~d :L3 active, ~d :L2 probation) ---~%"
                pass (length latest-entries)
                (count :l3 latest-entries :key #'entry-tier)
                (count :l2 latest-entries :key #'entry-tier))
        (dolist (e latest-entries)
          (format out "  ~12a [~8a | ~3a | util=~9:d] ~s -> ~s : ~s (guard=~s)~%"
                  (entry-name e) (entry-origin e) (entry-tier e) (entry-minton-utility e)
                  (entry-params e) (entry-returns e) (entry-program e) (entry-guard e)))
        (format out "~%--- All Sound Official ARC-AGI-2 PUBLIC EVALUATION Solves (~d tasks) ---~%"
                (hash-table-count cumul-eval-sound))
        (let ((ev-list '()))
          (maphash (lambda (k v) (declare (ignore k)) (push v ev-list)) cumul-eval-sound)
          (dolist (r (sort ev-list #'> :key (lambda (x) (or (getf x :base-size) 0))))
            (format out "  ~16a [Pass ~d | ~12a | Rung ~d | size=~2d -> base=~3d nodes | ~11:d cells]: ~a~%"
                    (getf r :name) (getf r :pass) (getf r :track) (a2-rung (getf r :base-size))
                    (getf r :size) (getf r :base-size) (getf r :cells) (getf r :program))))
        (format out "~%--- All Sound ARC-AGI-2 TRAINING (Strict 2-Fold Out-of-Task Xfer) Solves (~d tasks, sorted by base AST nodes) ---~%"
                (hash-table-count cumul-train-xfer-sound))
        (let ((tr-list '()))
          (maphash (lambda (k v) (declare (ignore k)) (push v tr-list)) cumul-train-xfer-sound)
          (dolist (r (sort tr-list #'> :key (lambda (x) (or (getf x :base-size) 0))))
            (format out "  ~16a [Pass ~d | Rung ~d | size=~2d -> base=~3d nodes | ~11:d cells]: ~a~%"
                    (getf r :name) (getf r :pass) (a2-rung (getf r :base-size))
                    (getf r :size) (getf r :base-size) (getf r :cells) (getf r :program))))))))

(defun a2-record-sound-hits (table rows pass track-label)
  (let ((new-hits '()))
    (dolist (r rows (nreverse new-hits))
      (when (eq :sound (getf r :verdict))
        (let ((nm (getf r :name)))
          (unless (gethash nm table)
            (let ((annotated (append (list :pass pass :track track-label)
                                     (loop for (k v) on r by #'cddr
                                           unless (eq k :record) append (list k v)))))
              (setf (gethash nm table) annotated)
              (push annotated new-hits))))))))

(if (string= (a2-opt "worker") "1")
    (a2-run-worker)
    (let* ((t0 (get-internal-real-time))
           (train-path (a2-opt "train" (namestring (a2-file "results/tasks/public/arc-agi-2-train.sexp"))))
           (eval-path  (a2-opt "eval"  (namestring (a2-file "results/tasks/public/arc-agi-2-eval.sexp"))))
           (report-path (a2-opt "report" (namestring (a2-file "results/arc-agi-2-deep.txt"))))
           (campaign-dir (a2-opt "dir" (namestring (a2-file "results/arc-agi-2-campaign"))))
           (store-dir (a2-opt "store-dir" campaign-dir))
           (resume-path (a2-opt "resume" ""))
           (jobs (a2-int "jobs" 32))
           (start-pass (a2-int "start-pass" 0))
           (max-passes (a2-int "passes" 8))
           (every (a2-int "every" 1))
           (budget0 (a2-int "budget0" 25000000))
           (scale-opt (a2-float "scale" 0d0))
           (target-hours (a2-float "hours" 4.6d0))
           (deadline-s (* target-hours 3600d0))
           (train-forms (read-forms train-path))
           (eval-forms  (read-forms eval-path))
           (forms-by-key (let ((ht (make-hash-table :test 'eq)))
                           (dolist (f train-forms) (setf (gethash (getf f :name) ht) f))
                           (dolist (f eval-forms)
                             (when (gethash (getf f :name) ht)
                               (error "Hygiene violation: task ~s present in both D_train and D_eval!" (getf f :name)))
                             (setf (gethash (getf f :name) ht) f))
                           ht))
           (n-train (floor (length train-forms) every))
           (n-eval  (max 1 (floor (length eval-forms) every)))
           (workdir (format nil "~a/work-~d" campaign-dir (sb-unix:unix-getpid)))
           (arch-f0 (make-hash-table :test 'eq))
           (arch-f1 (make-hash-table :test 'eq))
           (arch-ev (make-hash-table :test 'eq))
           (store-f0 (and (> start-pass 0) (format nil "~a/pass-~d-fold0.store.sexp" store-dir start-pass)))
           (store-f1 (and (> start-pass 0) (format nil "~a/pass-~d-fold1.store.sexp" store-dir start-pass)))
           (store-full (and (> start-pass 0) (format nil "~a/pass-~d-full.store.sexp" store-dir start-pass)))
           (store-eval-adapt (and (> start-pass 0) (format nil "~a/pass-~d-eval-adapt.store.sexp" store-dir start-pass)))
           (prior-elapsed-s 0d0)
           (prior-table-lines '())
           (cumul-lcells 0)
           (history '())
           (latest-entries (and store-full (a2-peek-store-entries store-full)))
           (cumul-eval-sound (make-hash-table :test 'eq))
           (cumul-train-xfer-sound (make-hash-table :test 'eq))
           (cumul-train-cohort-sound (make-hash-table :test 'eq))
           (scale (if (plusp scale-opt) scale-opt 1.0d0)))
      (when (> start-pass 0)
        (dolist (sp (list store-f0 store-f1 store-full store-eval-adapt))
          (unless (and sp (probe-file sp))
            (error "start-pass=~d missing required store file: ~a" start-pass sp))))
      (when (and (plusp (length resume-path)) (probe-file resume-path))
        (let ((rstate (first (read-forms resume-path))))
          (setf prior-elapsed-s (float (or (getf rstate :prior-elapsed-s) 0d0) 1d0)
                cumul-lcells (or (getf rstate :prior-learn-cells) 0)
                prior-table-lines (getf rstate :prior-table-lines))
          (dolist (item (getf rstate :prior-eval-sound))
            (setf (gethash (getf item :name) cumul-eval-sound) item))
          (dolist (item (getf rstate :prior-train-xfer-sound))
            (setf (gethash (getf item :name) cumul-train-xfer-sound) item))
          (dolist (item (getf rstate :prior-train-cohort-sound))
            (setf (gethash (getf item :name) cumul-train-cohort-sound) item))))
      (ensure-directories-exist (concatenate 'string workdir "/"))
      (ensure-directories-exist report-path)
      (format t "=== ARC-AGI-2 Multi-Pass Escalating-Depth Campaign ===~%")
      (format t "  D_train: ~d tasks (~a) | D_eval: ~d official tasks (~a) | Overlap: 0 verified~%"
              n-train train-path n-eval eval-path)
      (format t "  Workers: ~d (14GB ceiling) | Passes: ~d..~d | B_0: ~:d | Scale: ~,2fx | Remaining Window: ~,2f hrs~%"
              jobs start-pass (1- max-passes) budget0 scale target-hours)
      (when (> start-pass 0)
        (format t "  Resumed from Pass ~d stores (~d Full-1000 entries, ~d prior unique Train-Xfer sound solves, ~,1fs prior elapsed)~%"
                start-pass (length latest-entries) (hash-table-count cumul-train-xfer-sound) prior-elapsed-s))
      (terpri)
      (finish-output)
      (unwind-protect
           (loop for pass from start-pass below max-passes
                 for elapsed-before = (seconds-since t0)
                 while (or (= pass start-pass) (< elapsed-before (* 0.89d0 deadline-s)))
                 do (multiple-value-bind (b msz mcls hbud mhora)
                        (a2-pass-schedule pass budget0 scale)
                      ;; Adaptively fit upcoming pass budget to remaining deadline based on real cells/s
                      (when (and (> pass start-pass) history (> elapsed-before 60d0))
                        (let* ((rem-s (max 120d0 (- deadline-s elapsed-before)))
                               (tot-c (reduce #'+ history :key (lambda (h) (getf (a2-summarize-rows (fifth h)) :cells))))
                               (cps (max 50000000d0 (/ (float (max 1 tot-c) 1d0) elapsed-before)))
                               (ntasks-pass (max 1 (+ (* (if (zerop pass) 1 2) n-train)
                                                      (* (if (zerop pass) 1 2) n-eval))))
                               (max-b-for-rem (floor (* 0.86d0 rem-s cps) ntasks-pass)))
                          (when (and (= pass (1- max-passes)) (> max-b-for-rem b))
                            ;; Expand final pass to saturate remaining window cleanly (up to 850M/task)!
                            (setf b (min 850000000 max-b-for-rem)))
                          (when (< max-b-for-rem b)
                            (setf b (max budget0 max-b-for-rem)))))
                      (let ((pt0 (get-internal-real-time))
                            (n-raw-train (length train-forms))
                            (n-raw-eval (length eval-forms)))
                        (format t "~%>>> [PASS ~d] Starting: budget=~:d cells/task | *max-size*=~d | *max-classes*=~:d | run-elapsed=~,1fs <<<~%"
                                pass b msz mcls (seconds-since t0))
                        (finish-output)
                        (cond
                          ;; ==================== PASS 0 (COLD BOOTSTRAP) ====================
                          ((zerop pass)
                           (let* ((by-tr (a2-run-dynamic-pass
                                          0 workdir jobs every b msz mcls
                                          (list (list "p0-eval"  eval-path  n-raw-eval  0 -1 "" t)
                                                (list "p0-tr-f0" train-path n-raw-train 2  0 "" t)
                                                (list "p0-tr-f1" train-path n-raw-train 2  1 "" t))))
                                  (r-ev  (cdr (assoc "p0-eval"  by-tr :test #'string=)))
                                  (r-tr0 (cdr (assoc "p0-tr-f0" by-tr :test #'string=)))
                                  (r-tr1 (cdr (assoc "p0-tr-f1" by-tr :test #'string=)))
                                  (r-tr  (sort (append (copy-list r-tr0) (copy-list r-tr1))
                                               #'< :key (lambda (r) (getf r :idx))))
                                  (dt    (seconds-since pt0)))
                             (a2-save-pass-row-summaries campaign-dir 0
                                                         (list (cons "eval-official-120" r-ev)
                                                               (cons "train-2fold-xfer" r-tr)))
                             (a2-record-sound-hits cumul-eval-sound r-ev 0 "eval-cold")
                             (a2-record-sound-hits cumul-train-xfer-sound r-tr 0 "train-cold")
                             (a2-record-sound-hits cumul-train-cohort-sound r-tr 0 "train-cold")
                             (push (list "eval-official-120" 0 b msz r-ev 0 dt) history)
                             (push (list "train-2fold-xfer"  0 b msz r-tr 0 dt) history)
                             (format t "  [Pass 0 Done in ~,1fs] Eval-120: ~d/~d sound (~d ex-guess) | Train-1000: ~d/~d sound (~d ex-guess, ~d :rows-solved)~%"
                                     dt
                                     (getf (a2-summarize-rows r-ev) :sound) (length r-ev)
                                     (getf (a2-summarize-rows r-ev) :exact-guess)
                                     (getf (a2-summarize-rows r-tr) :sound) (length r-tr)
                                     (getf (a2-summarize-rows r-tr) :exact-guess)
                                     (getf (a2-summarize-rows r-tr) :train-solved))
                             (finish-output)
                             (when (and (<= scale-opt 0d0) (> max-passes 2) (> deadline-s 600d0))
                               (let* ((p0-cells (+ (getf (a2-summarize-rows r-tr) :cells)
                                                   (getf (a2-summarize-rows r-ev) :cells)))
                                      (cps (max 50000000d0 (/ (float (max 1 p0-cells) 1d0) (max 1d0 dt))))
                                      (rem-budget-cells (* 0.84d0 (- deadline-s (seconds-since t0)) cps))
                                      (mult-sum (loop for q from 1 below max-passes
                                                      sum (nth-value 0 (a2-pass-schedule q 1 1.0d0))))
                                      (planned-cells (* budget0 mult-sum (+ (* 2 n-train) (* 2 n-eval)))))
                                 (when (plusp planned-cells)
                                   (setf scale (max 0.5d0 (min 3.5d0 (/ rem-budget-cells planned-cells))))
                                   (format t "  [Auto-Calibration] Measured throughput: ~,1fM cells/s across ~d workers -> depth scale=~,2fx~%"
                                           (/ cps 1d6) jobs scale))))
                             (let ((m-f0 (a2-merge-rows-with-archive r-tr0 arch-f0))
                                   (m-f1 (a2-merge-rows-with-archive r-tr1 arch-f1))
                                   (m-ev (a2-merge-rows-with-archive r-ev  arch-ev))
                                   (s0-path (format nil "~a/pass-1-fold0.store.sexp" campaign-dir))
                                   (s1-path (format nil "~a/pass-1-fold1.store.sexp" campaign-dir))
                                   (sf-path (format nil "~a/pass-1-full.store.sexp" campaign-dir))
                                   (se-path (format nil "~a/pass-1-eval-adapt.store.sexp" campaign-dir)))
                               (multiple-value-bind (lc0 e0 up0 nl0)
                                   (a2-consolidate m-f0 forms-by-key s0-path :hora-budget hbud :max-hora mhora)
                                 (declare (ignore e0))
                                 (multiple-value-bind (lc1 e1 up1 nl1)
                                     (a2-consolidate m-f1 forms-by-key s1-path :hora-budget hbud :max-hora mhora)
                                   (declare (ignore e1))
                                   (multiple-value-bind (lcf ef upf nlf)
                                       (a2-consolidate (append m-f0 m-f1) forms-by-key sf-path
                                                       :hora-budget hbud :max-hora (* 2 mhora))
                                     (multiple-value-bind (lce ee upe nle)
                                         (a2-consolidate (append (remove-if-not (lambda (r) (getf r :train-solved))
                                                                                (append m-f0 m-f1))
                                                                 m-ev)
                                                         forms-by-key se-path
                                                         :prior-store-path sf-path
                                                         :hora-budget hbud :max-hora mhora)
                                       (declare (ignore ee upe nle))
                                       (incf cumul-lcells (+ lc0 lc1 lcf lce))
                                       (setf store-f0 s0-path
                                             store-f1 s1-path
                                             store-full sf-path
                                             store-eval-adapt se-path
                                             latest-entries ef)
                                       (format t "  [Consolidation 0->1] Full-1000: ~d entries (~d HOFs, ~d :L3/~d :L2), ~d X5 Hora upgrades, ~d X6 laws | Fold0/1 Hora: ~d/~d (~d/~d laws)~%"
                                               (length ef) (count :hof ef :key #'entry-origin)
                                               (count :l3 ef :key #'entry-tier) (count :l2 ef :key #'entry-tier)
                                               (length upf) nlf (length up0) (length up1) nl0 nl1)))))
                               (a2-write-checkpoint report-path campaign-dir 0 prior-table-lines history
                                                    (length r-ev) (length r-tr)
                                                    cumul-eval-sound cumul-train-xfer-sound
                                                    cumul-train-cohort-sound latest-entries t0 prior-elapsed-s))))

                          ;; ==================== PASSES 1 .. P-1 (WARM ESCALATING DEPTH) ====================
                          (t
                           ;; Group tracks sharing a store adjacently so dynamic workers load each store at most once!
                           (let* ((by-tr (a2-run-dynamic-pass
                                          pass workdir jobs every b msz mcls
                                          (list (list "evx" eval-path  n-raw-eval  0 -1 store-full       nil)
                                                (list "eva" eval-path  n-raw-eval  0 -1 store-eval-adapt t)
                                                (list "xf1" train-path n-raw-train 2  1 store-f0         nil)
                                                (list "tr0" train-path n-raw-train 2  0 store-f0         t)
                                                (list "xf0" train-path n-raw-train 2  0 store-f1         nil)
                                                (list "tr1" train-path n-raw-train 2  1 store-f1         t))))
                                  (r-evx (cdr (assoc "evx" by-tr :test #'string=)))
                                  (r-eva (cdr (assoc "eva" by-tr :test #'string=)))
                                  (r-xf0 (cdr (assoc "xf0" by-tr :test #'string=)))
                                  (r-xf1 (cdr (assoc "xf1" by-tr :test #'string=)))
                                  (r-xf  (sort (append (copy-list r-xf0) (copy-list r-xf1))
                                               #'< :key (lambda (r) (getf r :idx))))
                                  (r-tr0 (cdr (assoc "tr0" by-tr :test #'string=)))
                                  (r-tr1 (cdr (assoc "tr1" by-tr :test #'string=)))
                                  (r-trc (sort (append (copy-list r-tr0) (copy-list r-tr1))
                                               #'< :key (lambda (r) (getf r :idx))))
                                  (dt    (seconds-since pt0))
                                  (new-evx (a2-record-sound-hits cumul-eval-sound r-evx pass "eval-xfer"))
                                  (new-eva (a2-record-sound-hits cumul-eval-sound r-eva pass "eval-adapt"))
                                  (new-xf  (a2-record-sound-hits cumul-train-xfer-sound r-xf pass "train-2fold"))
                                  (new-trc (a2-record-sound-hits cumul-train-cohort-sound r-trc pass "train-cohort")))
                             (a2-save-pass-row-summaries campaign-dir pass
                                                         (list (cons "eval-official-xfer" r-evx)
                                                               (cons "eval-official-adapt" r-eva)
                                                               (cons "train-2fold-xfer" r-xf)
                                                               (cons "train-cohort-1000" r-trc)))
                             (push (list "eval-official-xfer"  pass b msz r-evx cumul-lcells dt) history)
                             (push (list "eval-official-adapt" pass b msz r-eva cumul-lcells dt) history)
                             (push (list "train-2fold-xfer"    pass b msz r-xf  cumul-lcells dt) history)
                             (push (list "train-cohort-1000"   pass b msz r-trc cumul-lcells dt) history)
                             (format t "  [Pass ~d Done in ~,1fs] Eval-Xfer: ~d/~d (+~d new) | Eval-Adapt: ~d/~d (+~d new) | Train-2Fold: ~d/~d (+~d new) | Train-Cohort: ~d/~d (+~d new)~%"
                                     pass dt
                                     (getf (a2-summarize-rows r-evx) :sound) (length r-evx) (length new-evx)
                                     (getf (a2-summarize-rows r-eva) :sound) (length r-eva) (length new-eva)
                                     (getf (a2-summarize-rows r-xf)  :sound) (length r-xf)  (length new-xf)
                                     (getf (a2-summarize-rows r-trc) :sound) (length r-trc) (length new-trc))
                             (dolist (g (append new-evx new-eva))
                               (format t "    NEW EVAL-120 SOUND [P~d ~a]: ~16a (base=~d nodes, ~:d cells): ~a~%"
                                       pass (getf g :track) (getf g :name) (getf g :base-size)
                                       (getf g :cells) (getf g :program)))
                             (dolist (g new-xf)
                               (format t "    NEW TRAIN-XFER SOUND [P~d]: ~16a (base=~d nodes, ~:d cells): ~a~%"
                                       pass (getf g :name) (getf g :base-size)
                                       (getf g :cells) (getf g :program)))
                             (finish-output)
                             ;; Consolidate next pass stores unless this was the final pass
                             (when (< (1+ pass) max-passes)
                               (let ((np (1+ pass))
                                     (m-f0 (a2-merge-rows-with-archive r-tr0 arch-f0))
                                     (m-f1 (a2-merge-rows-with-archive r-tr1 arch-f1))
                                     (m-ev (a2-merge-rows-with-archive r-eva arch-ev)))
                                 (let ((s0-path (format nil "~a/pass-~d-fold0.store.sexp" campaign-dir np))
                                       (s1-path (format nil "~a/pass-~d-fold1.store.sexp" campaign-dir np))
                                       (sf-path (format nil "~a/pass-~d-full.store.sexp" campaign-dir np))
                                       (se-path (format nil "~a/pass-~d-eval-adapt.store.sexp" campaign-dir np)))
                                   (multiple-value-bind (lc0 e0 up0)
                                       (a2-consolidate m-f0 forms-by-key s0-path
                                                       :prior-store-path store-f0
                                                       :hora-budget hbud :max-hora mhora)
                                     (declare (ignore e0))
                                     (multiple-value-bind (lc1 e1 up1)
                                         (a2-consolidate m-f1 forms-by-key s1-path
                                                         :prior-store-path store-f1
                                                         :hora-budget hbud :max-hora mhora)
                                       (declare (ignore e1))
                                       (multiple-value-bind (lcf ef upf nlf)
                                           (a2-consolidate (append m-f0 m-f1) forms-by-key sf-path
                                                           :prior-store-path store-full
                                                           :hora-budget hbud :max-hora (* 2 mhora))
                                         (multiple-value-bind (lce)
                                             (a2-consolidate (append (remove-if-not (lambda (r) (getf r :train-solved))
                                                                                    (append m-f0 m-f1))
                                                                     m-ev)
                                                             forms-by-key se-path
                                                             :prior-store-path sf-path
                                                             :hora-budget hbud :max-hora mhora)
                                           (incf cumul-lcells (+ lc0 lc1 lcf lce))
                                           (setf store-f0 s0-path
                                                 store-f1 s1-path
                                                 store-full sf-path
                                                 store-eval-adapt se-path
                                                 latest-entries ef)
                                           (format t "  [Consolidation ~d->~d] Full-1000: ~d entries (~d HOFs, ~d :L3/~d :L2), ~d X5 Hora upgrades, ~d X6 laws (Fold0/1 Hora: ~d/~d)~%"
                                                   pass np (length ef) (count :hof ef :key #'entry-origin)
                                                   (count :l3 ef :key #'entry-tier) (count :l2 ef :key #'entry-tier)
                                                   (length upf) nlf (length up0) (length up1)))))))))
                             ;; Write durable checkpoint after every pass!
                             (a2-write-checkpoint report-path campaign-dir pass prior-table-lines history
                                                  n-eval n-train
                                                  cumul-eval-sound cumul-train-xfer-sound
                                                  cumul-train-cohort-sound latest-entries t0 prior-elapsed-s)))))))
        (ignore-errors (sb-ext:delete-directory (concatenate 'string workdir "/") :recursive t)))
      (format t "~%=== ARC-AGI-2 Campaign Complete in ~,1f s (~,2f total hours) | Full report: ~a ===~%"
              (+ prior-elapsed-s (seconds-since t0)) (/ (+ prior-elapsed-s (seconds-since t0)) 3600d0) report-path)
      (finish-output)))

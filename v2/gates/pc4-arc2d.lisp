;;; PC-4 Positive Control: Hygienic 3-Pass Non-Circular Cross-Fitted 2D ARC-AGI-1 Runner
;;; (docs/information_routing_and_experimentation.md §14.5 PC-4, §14.6, Appendix A.1-A.4)
;;;
;;;   sbcl --noinform --dynamic-space-size 6000 --script gates/pc4-arc2d.lisp [jobs=32] [folds=4] [budget=15000000]
;;;
;;; Strict Data Hygiene Guarantees:
;;;   1. Zero human-seeded 2D/D4 library (*LIBRARY* = '(); arc2d-lib.sexp is completely withheld).
;;;   2. Zero cherry-picking: runs across all 400 public Chollet ARC-AGI-1 tasks (every=1 by default).
;;;   3. Zero :HELD-OUT leakage: :HELD-OUT test grids are NEVER read during search, Hora harvesting,
;;;      X5 subspace repair, reflection, scope-guard synthesis, X6 law discovery, or stratification.
;;;   4. Strict K-fold multi-pass non-circularity: for each held-out fold F in 0..K-1, BOTH Pass-1
;;;      and Pass-2 consolidated stores are learned exclusively from the complement training tasks
;;;      (IDX mod K != F) running strictly within that fold's isolated training trajectory.

(defparameter cl-user::*pc4-script* *load-truename*)
(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(cl-user::v2-load-gate-file cl-user::*gates-directory* "ladder" '("stage0-laws" "prelude"))
(in-package #:lisploop2)

(defun pc4-opt (key &optional default)
  (let ((prefix (concatenate 'string key "=")))
    (dolist (arg (rest sb-ext:*posix-argv*) default)
      (when (and (> (length arg) (length prefix)) (string= prefix arg :end2 (length prefix)))
        (return (subseq arg (length prefix)))))))

(defun pc4-int (key default)
  (let ((v (pc4-opt key))) (if v (parse-integer v) default)))

(defun pc4-file (control &rest args)
  (merge-pathnames (apply #'format nil control args) cl-user::*gates-directory*))

(defun pc4-vkind (v)
  (case v
    ((:sound :impostor :unsolved) v)
    ((:underdetermined :underdetermined-with-a-fit) :undetermined)
    (t :other)))

(defun pc4-serialize-rec (rec)
  "Serialize settled :PROBLEMS, :STEPS, and unsolved :STEPPING stones strictly from training :ROWS."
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
                  for ctag = (cond ((aggregate-key-of-construct (svref construct p)))
                                   ((and (none-p par) (not (none-p (svref construct p)))) :projected)
                                   (t nil))
                  collect (list (if (none-p par) nil par) ctag
                                (aref paths-vec (svref pcol p))
                                (svref pspent p) (svref sig p) (svref rsn p)
                                (and fill t) (if (or (not fill) (none-p w)) nil w)
                                (and fill
                                     (list (term->sexp fill)
                                           (loop for v in (term-variables fill)
                                                 collect (cons (term-head v) (term-type v)))
                                           (term-type fill)))))
            :steps
            (loop for s below ns
                  for r = (svref sroute s) and pr = (svref spred s)
                  collect (list (svref sprob s) (if (none-p r) nil r) (if (none-p pr) nil pr)
                                (svref sspent s) (svref scls s) (svref send s)))
            :stepping
            (loop for rid in (sort (loop for k being the hash-keys of (record-stepping rec) collect k) #'<)
                  append (loop for st in (gethash rid (record-stepping rec))
                               for tm = (getf st :term)
                               when tm
                                 collect (list rid (getf st :kind) (term->sexp tm)
                                               (loop for v in (term-variables tm)
                                                     collect (cons (term-head v) (term-type v)))
                                               (term-type tm) (getf st :gain))))))))

(defun pc4-merge-records (rows forms-by-idx)
  "Rehydrate worker record summaries for training-fold tasks ONLY (never touching :HELD-OUT)."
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
      (dolist (r rows rec)
        (let* ((sum (getf r :record))
               (form (gethash (getf r :idx) forms-by-idx))
               (root-tp (if form (read-type (getf form :returns)) :int)))
          (when sum
            (incf (record-work rec) (or (getf sum :record-work) 0))
            (let ((p-off (length (record-problems rec))))
              (when form (setf (gethash p-off (record-roots rec)) (mk-root form)))
              (dolist (prow (getf sum :problems))
                (destructuring-bind (par ctag chain pspent sig rsn on win fspec) prow
                  (declare (ignore ctag))
                  (let ((pid (intern-ch chain)))
                    (if (and on fspec)
                        (let* ((ftm (parse-term (first fspec) (second fspec) (third fspec)))
                               (ftp (third fspec)))
                          (vector-push-extend
                           (vector (if par (+ p-off par) *none*) *none*
                                   (app '= (hole '?h ftp) (wanted ftp))
                                   1 1 pspent 1 (app '= ftm (wanted ftp)) *none*
                                   pid sig rsn (or win *none*))
                           (record-problems rec)))
                        (let ((utp (if par :int root-tp)))
                          (vector-push-extend
                           (vector (if par (+ p-off par) *none*) *none*
                                   (app '= (hole '?h utp) (wanted utp))
                                   1 1 pspent (if (= rsn 4) 0 2) *none* *none*
                                   pid sig rsn *none*)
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
                            (gethash (+ p-off rid) (record-stepping rec)))))))))))
      (maphash (lambda (k v) (setf (gethash k (record-stepping rec)) (nreverse v))) (record-stepping rec))
      rec)))

(defun pc4-consolidate-fold (train-rows forms-by-idx store-out-path &optional prior-store-path)
  "Run inter-pass X5 2-axis Hora SUBSPACE + DIP-guard synthesis, rank-1/rank-2 reflection,
scope-guard synthesis, X6 container/functor law discovery, Relational REORIENT, and DMRG vocabulary
construction strictly on a fold's complement training tasks inside an isolated FRESH-KERNEL."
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
    (let* ((merged (pc4-merge-records train-rows forms-by-idx))
           (upgraded (progn
                       (discover-dataset-laws merged x6-ledger)
                       (let ((*use-hof-routes* t)
                             (*use-scope-guards* t)
                             (*use-symmetry* t))
                         (solve-hora-residual-tasks merged :budget 1500000 :max-tasks 32 :ledger res-ledger)))))
      (multiple-value-bind (ref-entries hofs policy ref-cells)
          (reflect-record merged :min-tasks 2 :au-min-tasks 2
                                 :max-landmarks 20 :max-skeletons 16
                                 :synthesize-guards nil :discover-datasets nil :install nil :clear nil)
        (declare (ignore hofs))
        (let* ((prior-names (mapcar #'entry-name prior-entries))
               (fresh-entries (remove-if (lambda (e)
                                           (or (member (entry-name e) prior-names :test #'eq)
                                               (simp-redundant-entry-p e)))
                                         ref-entries))
               (all-raw (append prior-entries fresh-entries)))
          (clear-reflection)
          (if prior-policy
              (dolist (kv prior-policy)
                (setf (gethash (car kv) (kernel-route-policy *kernel*)) (cdr kv)))
              (maphash (lambda (k v) (setf (gethash k (kernel-route-policy *kernel*)) v)) policy))
          (dolist (e all-raw)
            (let ((saved-w (entry-work e)))
              (define-entry e)
              (setf (entry-work e) saved-w)))
          (learn-scope-guards fresh-entries :record merged :ledger guard-ledger)
          (when prior-entries
            (ratify-entries-minton-on-record prior-entries merged))
          (let* ((sym-before (scope-reorient-work))
                 (x6-laws (let ((*use-symmetry* t))
                            (discover-x6-laws :ledger x6-ledger)))
                 (cat (let ((*use-symmetry* t)) (scope-sym-catalog)))
                 (sym-cells (+ (- (scope-reorient-work) sym-before) (ledger-total x6-ledger)))
                 (lcells (+ ref-cells (ledger-total res-ledger) (ledger-total guard-ledger) sym-cells)))
            (save-store store-out-path :entries all-raw :laws t :reflect-laws t
                        :instances t :trials nil :motifs t :vocab nil :meta t)
            (values lcells all-raw upgraded (length x6-laws)
                    (length (sym-catalog-law-solvers cat))
                    (length (sym-catalog-dual-charts cat))
                    (length (sym-catalog-qsolvers cat)))))))))

(defun pc4-setup-worker-store (store-path)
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

(defun pc4-run-worker ()
  (let* ((tasks-path (pc4-opt "tasks"))
         (out-path (pc4-opt "out"))
         (store-path (pc4-opt "store" ""))
         (sym-p (string= (pc4-opt "sym" "1") "1"))
         (capture-p (string= (pc4-opt "capture" "0") "1"))
         (score-held-p (string= (pc4-opt "score-held" "1") "1"))
         (budget (pc4-int "budget" 15000000))
         (every (pc4-int "every" 1))
         (fold-mod (pc4-int "fold-mod" 0))
         (fold-rem (pc4-int "fold-rem" -1))
         (fold-inv (string= (pc4-opt "fold-inv" "0") "1"))
         (shard-str (pc4-opt "shard" "0/1"))
         (slash (position #\/ shard-str))
         (s-idx (parse-integer shard-str :end slash))
         (s-cnt (parse-integer shard-str :start (1+ slash)))
         (forms (read-forms tasks-path))
         (*use-symmetry* sym-p))
    (pc4-setup-worker-store store-path)
    (with-open-file (out out-path :direction :output :if-exists :supersede)
      (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil) (k -1))
        (loop for form in forms for idx from 0
              for pos = (floor idx every)
              for rem-match = (and (> fold-mod 0) (= (mod pos fold-mod) fold-rem))
              when (zerop (mod idx every))
              when (or (<= fold-mod 0) (if fold-inv (not rem-match) rem-match))
                do (incf k)
                   (when (= s-idx (mod k s-cnt))
                     (reset-task-isolation)
                     (let* ((task (read-task (getf form :name) (getf form :params)
                                             (getf form :returns) (getf form :rows)
                                             :dataset 'arc2d))
                            (rec (and capture-p (make-record)))
                            (*record* rec)
                            (outcome (solve-task task :budget budget))
                            (prog (outcome-program outcome))
                            (csz (and prog (nodes (term-size prog))))
                            (bsz (and prog (nodes (base-term-size prog))))
                            (verd :unsolved)
                            (exact-g nil))
                       ;; :HELD-OUT is evaluated ONLY when scoring out-of-sample test folds, NEVER on train runs!
                       (if score-held-p
                           (let* ((types (mapcar #'term-type (task-params task)))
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
                                              0)))
                             (setf verd (pc4-vkind (verdict outcome score (length held)))
                                   exact-g (= gscore (length held))))
                           (setf verd (if (eq :solved (outcome-status outcome)) :train-solved :unsolved)))
                       (prin1 (list :idx idx
                                    :name (getf form :name)
                                    :family (getf form :family)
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
                                    :record (and rec (pc4-serialize-rec rec)))
                              out)
                       (terpri out)
                       (finish-output out))))))))

(defun pc4-run-batch (specs max-jobs &optional (heap-mb 4500))
  "Schedule SPECS = ((PART-FILE LOG-FILE ARGS-LIST) ...) via shared jobserver-aware RUN-WORKER-POOL."
  (run-worker-pool
   cl-user::*pc4-script*
   (loop for (part log args) in specs
         collect (list (pathname-name part)
                       (list* "worker=1" (format nil "out=~a" part) args)
                       log))
   max-jobs :dynamic-space-size heap-mb :tag "PC-4"))

(defun pc4-make-specs (label shards workdir extra-args)
  (loop for s below shards
        collect (list (format nil "~a/~a-p~d.sexp" workdir label s)
                      (format nil "~a/~a-p~d.log" workdir label s)
                      (cons (format nil "shard=~d/~d" s shards) extra-args))))

(defun pc4-strip-records (rows)
  (dolist (r rows rows)
    (when (getf r :record) (setf (getf r :record) nil))))

(defun pc4-read-specs (specs &key strip-record)
  (let ((rows (sort (loop for (part) in specs append (read-forms part))
                    #'< :key (lambda (r) (getf r :idx)))))
    (if strip-record (pc4-strip-records rows) rows)))

(defun pc4-run-consolidate-worker ()
  (let* ((tasks-path (pc4-opt "tasks"))
         (out-path (pc4-opt "out"))
         (manifest-path (pc4-opt "manifest"))
         (store-out (pc4-opt "store-out"))
         (prior-store (pc4-opt "prior-store" ""))
         (every (pc4-int "every" 1))
         (fold-mod (pc4-int "fold-mod" 0))
         (fold-rem (pc4-int "fold-rem" -1))
         (forms (read-forms tasks-path))
         (forms-by-idx (let ((ht (make-hash-table :test 'eql)))
                         (loop for f in forms for i from 0 do (setf (gethash i ht) f))
                         ht))
         (part-files (first (read-forms manifest-path)))
         (raw-rows (loop for pf in part-files append (read-forms pf)))
         (train-rows (if (> fold-mod 0)
                         (loop for r in raw-rows
                               for pos = (floor (getf r :idx) every)
                               unless (= (mod pos fold-mod) fold-rem) collect r)
                         raw-rows)))
    (multiple-value-bind (lc entries upgraded nlaws nsol ndc nqs)
        (pc4-consolidate-fold train-rows forms-by-idx store-out
                              (and (plusp (length prior-store)) prior-store))
      (with-open-file (out out-path :direction :output :if-exists :supersede)
        (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil))
          (prin1 (list :lcells lc
                       :n-entries (length entries)
                       :n-hofs (count :hof entries :key #'entry-origin)
                       :n-upgraded (length upgraded)
                       :nlaws nlaws :nsol nsol :ndc ndc :nqs nqs
                       :upgraded (loop for u in upgraded
                                       collect (list :root (getf u :root)
                                                     :program (term->sexp (getf u :program))))
                       :entries (loop for e in entries
                                      collect (list :name (entry-name e)
                                                    :origin (entry-origin e)
                                                    :params (entry-params e)
                                                    :returns (entry-returns e)
                                                    :program (entry-program e)
                                                    :guard (entry-guard e))))
                 out)
          (terpri out))))))

(defun pc4-rung (base-sz)
  (cond ((null base-sz) 0)
        ((<= base-sz 11) 1)
        ((<= base-sz 17) 2)
        (t 3)))

(cond ((string= (pc4-opt "consolidate") "1") (pc4-run-consolidate-worker))
      ((string= (pc4-opt "worker") "1") (pc4-run-worker))
      (t
    (let* ((t0 (get-internal-real-time))
           (tasks-path (pc4-opt "tasks" (namestring (pc4-file "results/tasks/public/arc2d.sexp"))))
           (jobs (pc4-int "jobs" 32))
           (folds (pc4-int "folds" 4))
           (every (pc4-int "every" 1))
           (budget (pc4-int "budget" 15000000))
           (forms (read-forms tasks-path))
           (n-tasks (floor (length forms) every))
           (workdir (namestring (pc4-file "results/pc4-work-~d" (sb-unix:unix-getpid)))))
      (ensure-directories-exist (concatenate 'string workdir "/"))
      (unwind-protect
           (progn
             (format t "=== PC-4: Hygienic 3-Pass Real ARC-AGI-1 2D Positive Control (~d tasks, ~d-fold non-circular, B=~:d, jobs=~d) ===~%"
                     n-tasks folds budget jobs)
             (format t "    Hygiene: *LIBRARY* = '() (0 arc2d-lib.sexp) | 0 :HELD-OUT reads during train/consolidate~%~%")
             (finish-output)
             ;; 1. Pass-0 Cold-NoSym & Cold-Sym across all tasks (Cold-Sym captures :ROWS-only records)
             (let* ((cn-specs (pc4-make-specs "p0-nosym" jobs workdir
                                              (list (format nil "tasks=~a" tasks-path)
                                                    (format nil "every=~d" every)
                                                    (format nil "budget=~d" budget)
                                                    "sym=0" "capture=0" "score-held=1")))
                    (cs-specs (pc4-make-specs "p0-sym" jobs workdir
                                              (list (format nil "tasks=~a" tasks-path)
                                                    (format nil "every=~d" every)
                                                    (format nil "budget=~d" budget)
                                                    "sym=1" "capture=1" "score-held=1"))))
               (pc4-run-batch (append cn-specs cs-specs) jobs)
               (let ((r-p0-nosym (pc4-read-specs cn-specs :strip-record t))
                     (r-p0-sym   (pc4-read-specs cs-specs :strip-record t))
                     (p0-manifest (format nil "~a/p0-sym-parts.sexp" workdir))
                     (p1-stores  (make-array folds))
                     (p2-stores  (make-array folds))
                     (p1-lcells  0)
                     (p2-lcells  0))
                 (with-open-file (mo p0-manifest :direction :output :if-exists :supersede)
                   (prin1 (mapcar #'first cs-specs) mo) (terpri mo))
                 ;; 2. Consolidation 1 per fold in parallel isolated 16 GB child processes
                 (format t "--- Pass-0 -> Pass-1 Consolidation (strictly on complement training :ROWS) ---~%")
                 (finish-output)
                 (let ((c1-specs '()))
                   (dotimes (f folds)
                     (let ((s1 (format nil "~a/fold-~d-p1.store.sexp" workdir f))
                           (co (format nil "~a/fold-~d-p1.sum.sexp" workdir f))
                           (cl (format nil "~a/fold-~d-p1.con.log" workdir f)))
                       (setf (svref p1-stores f) s1)
                       (push (list co cl (list "consolidate=1"
                                               (format nil "tasks=~a" tasks-path)
                                               (format nil "manifest=~a" p0-manifest)
                                               (format nil "store-out=~a" s1)
                                               (format nil "every=~d" every)
                                               (format nil "fold-mod=~d" folds)
                                               (format nil "fold-rem=~d" f)))
                             c1-specs)))
                   (pc4-run-batch (nreverse c1-specs) (min folds jobs) 16000)
                   (dotimes (f folds)
                     (let* ((sum (first (read-forms (format nil "~a/fold-~d-p1.sum.sexp" workdir f))))
                            (lc (getf sum :lcells)))
                       (incf p1-lcells lc)
                       (format t "  [Fold ~d P1] ~2d entries (~2d HOFs), ~2d X5 Hora upgrades, ~3d X6 laws, ~2d solvers/~d charts/~d qsolvers (~:d learn cells)~%"
                               f (getf sum :n-entries) (getf sum :n-hofs)
                               (getf sum :n-upgraded) (getf sum :nlaws)
                               (getf sum :nsol) (getf sum :ndc) (getf sum :nqs) lc)
                       (when (= f 0)
                         (dolist (u (getf sum :upgraded))
                           (format t "      Fold-0 X5 Hora upgrade (rid=~d): ~s~%"
                                   (getf u :root) (getf u :program)))
                         (dolist (e (getf sum :entries))
                           (format t "      Fold-0 entry ~10a [~8a] ~s -> ~s : ~s (guard=~s)~%"
                                   (getf e :name) (getf e :origin) (getf e :params)
                                   (getf e :returns) (getf e :program) (getf e :guard)))))))
                 (finish-output)
                 ;; 3. Pass 1: run both out-of-sample test folds (score-held=1, capture=0) AND
                 ;;    in-fold complement training runs (score-held=0, capture=1) in one 32-core pool!
                 (let ((p1-test-specs-by-f (make-array folds))
                       (p1-train-specs-by-f (make-array folds))
                       (fshards-test (max 2 (floor jobs folds)))
                       (fshards-train (max 4 (floor (* 2 jobs) folds)))
                       (all-p1-specs '()))
                   (dotimes (f folds)
                     (let ((ts (pc4-make-specs (format nil "p1-test-f~d" f) fshards-test workdir
                                               (list (format nil "tasks=~a" tasks-path)
                                                     (format nil "every=~d" every)
                                                     (format nil "budget=~d" budget)
                                                     (format nil "fold-mod=~d" folds)
                                                     (format nil "fold-rem=~d" f)
                                                     "fold-inv=0"
                                                     (format nil "store=~a" (svref p1-stores f))
                                                     "sym=1" "capture=0" "score-held=1")))
                           (trs (pc4-make-specs (format nil "p1-train-f~d" f) fshards-train workdir
                                                (list (format nil "tasks=~a" tasks-path)
                                                      (format nil "every=~d" every)
                                                      (format nil "budget=~d" budget)
                                                      (format nil "fold-mod=~d" folds)
                                                      (format nil "fold-rem=~d" f)
                                                      "fold-inv=1"
                                                      (format nil "store=~a" (svref p1-stores f))
                                                      "sym=1" "capture=1" "score-held=0"))))
                       (setf (svref p1-test-specs-by-f f) ts
                             (svref p1-train-specs-by-f f) trs
                             all-p1-specs (append all-p1-specs ts trs))))
                   (pc4-run-batch all-p1-specs jobs)
                   (let ((r-p1-test (sort (loop for f below folds
                                                append (pc4-read-specs (svref p1-test-specs-by-f f) :strip-record t))
                                          #'< :key (lambda (r) (getf r :idx)))))
                     ;; 4. Consolidation 2 per fold in parallel isolated 16 GB child processes
                     (format t "~%--- Pass-1 -> Pass-2 Consolidation (strictly on complement Pass-1 training :ROWS) ---~%")
                     (finish-output)
                     (setf p2-lcells p1-lcells)
                     (let ((c2-specs '()))
                       (dotimes (f folds)
                         (let ((mf (format nil "~a/p1-train-f~d-parts.sexp" workdir f))
                               (s2 (format nil "~a/fold-~d-p2.store.sexp" workdir f))
                               (co (format nil "~a/fold-~d-p2.sum.sexp" workdir f))
                               (cl (format nil "~a/fold-~d-p2.con.log" workdir f)))
                           (with-open-file (mo mf :direction :output :if-exists :supersede)
                             (prin1 (mapcar #'first (svref p1-train-specs-by-f f)) mo) (terpri mo))
                           (setf (svref p2-stores f) s2)
                           (push (list co cl (list "consolidate=1"
                                                   (format nil "tasks=~a" tasks-path)
                                                   (format nil "manifest=~a" mf)
                                                   (format nil "store-out=~a" s2)
                                                   (format nil "prior-store=~a" (svref p1-stores f))))
                                 c2-specs)))
                       (pc4-run-batch (nreverse c2-specs) (min folds jobs) 16000)
                       (dotimes (f folds)
                         (let* ((sum (first (read-forms (format nil "~a/fold-~d-p2.sum.sexp" workdir f))))
                                (lc (getf sum :lcells)))
                           (incf p2-lcells lc)
                           (format t "  [Fold ~d P2] ~2d entries (~2d HOFs), ~2d X5 Hora upgrades, ~3d X6 laws, ~2d solvers/~d charts/~d qsolvers (+~:d learn cells)~%"
                                   f (getf sum :n-entries) (getf sum :n-hofs)
                                   (getf sum :n-upgraded) (getf sum :nlaws)
                                   (getf sum :nsol) (getf sum :ndc) (getf sum :nqs) lc)
                           (when (= f 0)
                             (dolist (u (getf sum :upgraded))
                               (format t "      Fold-0 P2 X5 Hora upgrade (rid=~d): ~s~%"
                                       (getf u :root) (getf u :program)))))))
                     (finish-output)
                     ;; 5. Pass 2: strictly out-of-sample test folds
                     (let ((p2-test-specs-by-f (make-array folds))
                           (all-p2-specs '()))
                       (dotimes (f folds)
                         (let ((ts (pc4-make-specs (format nil "p2-test-f~d" f) fshards-test workdir
                                                   (list (format nil "tasks=~a" tasks-path)
                                                         (format nil "every=~d" every)
                                                         (format nil "budget=~d" budget)
                                                         (format nil "fold-mod=~d" folds)
                                                         (format nil "fold-rem=~d" f)
                                                         "fold-inv=0"
                                                         (format nil "store=~a" (svref p2-stores f))
                                                         "sym=1" "capture=0" "score-held=1"))))
                           (setf (svref p2-test-specs-by-f f) ts
                                 all-p2-specs (append all-p2-specs ts))))
                       (pc4-run-batch all-p2-specs jobs)
                       (let* ((r-p2-test (sort (loop for f below folds
                                                     append (pc4-read-specs (svref p2-test-specs-by-f f) :strip-record t))
                                               #'< :key (lambda (r) (getf r :idx))))
                              (arms (list (list "pass0-cold-nosym" r-p0-nosym 0)
                                          (list "pass0-cold-sym"   r-p0-sym   0)
                                          (list "pass1-consol-sym" r-p1-test  p1-lcells)
                                          (list "pass2-consol-sym" r-p2-test  p2-lcells))))
                         (format t "~%================================================================================================================~%")
                         (format t "PC-4: 2D ARC-AGI-1 HYGIENIC 3-PASS OUT-OF-SAMPLE RESULTS (~d tasks, 0 arc2d-lib.sexp, 100%% exact held-out match)~%"
                                 (length r-p0-sym))
                         (format t "----------------------------------------------------------------------------------------------------------------~%")
                         (format t "~18a | ~6a | ~10a | ~4a | ~6a | ~6a | ~9a | ~15a | ~12a~%"
                                 "Arm" "Sound" "ExactGuess" "Imp" "Undet" "Unsolv" "R1/R2/R3" "Search Cells" "Learn Cells")
                         (format t "----------------------------------------------------------------------------------------------------------------~%")
                         (dolist (a arms)
                           (destructuring-bind (lbl rows lcells) a
                             (let* ((snd (remove :sound rows :key (lambda (r) (getf r :verdict)) :test-not #'eq))
                                    (r1 (count 1 snd :key (lambda (r) (pc4-rung (getf r :base-size)))))
                                    (r2 (count 2 snd :key (lambda (r) (pc4-rung (getf r :base-size)))))
                                    (r3 (count 3 snd :key (lambda (r) (pc4-rung (getf r :base-size))))))
                               (format t "~18a | ~6d | ~10d | ~4d | ~6d | ~6d | ~2d/~2d/~2d  | ~15:d | ~12:d~%"
                                       lbl (length snd)
                                       (count-if (lambda (r) (getf r :exact-guess)) rows)
                                       (count :impostor rows :key (lambda (r) (getf r :verdict)))
                                       (count :undetermined rows :key (lambda (r) (getf r :verdict)))
                                       (count :unsolved rows :key (lambda (r) (getf r :verdict)))
                                       r1 r2 r3
                                       (reduce #'+ rows :key (lambda (r) (getf r :cells)))
                                       lcells))))
                         ;; Print newly solved out-of-sample tasks in Pass 1 & Pass 2 (and all Rung-2 / Rung-3 sound solves)
                         (let ((p0-set (mapcar (lambda (r) (getf r :name))
                                               (remove :sound r-p0-sym :key (lambda (r) (getf r :verdict)) :test-not #'eq))))
                           (dolist (pair (list (cons "Pass-1" r-p1-test) (cons "Pass-2" r-p2-test)))
                             (let ((gains (loop for r in (cdr pair)
                                                when (and (eq :sound (getf r :verdict))
                                                          (not (member (getf r :name) p0-set :test #'eq)))
                                                  collect r)))
                               (format t "~%Out-of-sample ~a NEW sound 2D ARC-AGI-1 solves over Pass-0 Cold (~d tasks):~%"
                                       (car pair) (length gains))
                               (dolist (g gains)
                                 (format t "  ~16a [Rung ~d: size=~2d -> base=~2d nodes, ~:d cells]: ~a~%"
                                         (getf g :name) (pc4-rung (getf g :base-size))
                                         (getf g :size) (getf g :base-size)
                                         (getf g :cells) (getf g :program)))))
                           (let ((deep (loop for r in r-p2-test
                                             when (and (eq :sound (getf r :verdict))
                                                       (>= (or (getf r :base-size) 0) 12))
                                               collect r)))
                             (format t "~%All Pass-2 Rung-2/3 (>=12 base-grammar nodes) sound 2D ARC-AGI-1 programs (~d tasks):~%"
                                     (length deep))
                             (dolist (g (sort (copy-list deep) #'> :key (lambda (r) (getf r :base-size))))
                               (format t "  ~16a [Rung ~d: size=~2d -> base=~2d nodes, ~:d cells]: ~a~%"
                                       (getf g :name) (pc4-rung (getf g :base-size))
                                       (getf g :size) (getf g :base-size)
                                       (getf g :cells) (getf g :program)))))
                         (format t "~%Total elapsed: ~,1f s~%" (seconds-since t0)))))))))
        (ignore-errors (sb-ext:delete-directory (concatenate 'string workdir "/") :recursive t))))))

;;; PC-2 Positive Control: Hygienic Multi-Regime Piecewise & Sparse-Edit Repair on Real 1D-ARC & LF250
;;; (docs/information_routing_and_experimentation.md §14.5 PC-2, §14.6, Appendix A.1-A.4)
;;;
;;;   sbcl --noinform --dynamic-space-size 6000 --script gates/pc2-piecewise.lisp [jobs=32] [every=2] [budget=15000000]
;;;
;;; Strict Data Hygiene Guarantees:
;;;   1. Zero human-seeded Stage-1/boundary curriculum (*LIBRARY* = '(); x7-stage1-boundary-forms is
;;;      completely withheld) and zero external :ORACLE queries.
;;;   2. Strictly disjoint D_train ∩ D_test = ∅ split across real public 1D-ARC (all 18 families)
;;;      and LF250 tasks (even within-family index -> D_train, odd within-family index -> D_test).
;;;   3. Zero :HELD-OUT leakage: :HELD-OUT test pairs are NEVER read during search, Hora harvesting,
;;;      live or inter-pass SUBSPACE + DIP-guard repair, reflection, scope guards, or X6 law discovery.
;;;   4. Compares 4 strictly out-of-sample arms on unseen D_test at fixed per-task cell cap B:
;;;        - pass0-cold-nohora : *LIBRARY* = '(), live intra-task Hora SUBSPACE repair OFF
;;;        - pass0-cold-hora   : *LIBRARY* = '(), live intra-task Hora SUBSPACE repair ON (within cap B)
;;;        - pass1-consol-hora : D_train Pass-1 consolidated store + live Hora SUBSPACE repair (cap B)
;;;        - pass2-consol-hora : D_train Pass-2 consolidated store + live Hora SUBSPACE repair (cap B)

(defparameter cl-user::*pc2-script* *load-truename*)
(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(cl-user::v2-load-gate-file cl-user::*gates-directory* "ladder" '("stage0-laws" "prelude"))
(in-package #:lisploop2)

(defun pc2-opt (key &optional default)
  (let ((prefix (concatenate 'string key "=")))
    (dolist (arg (rest sb-ext:*posix-argv*) default)
      (when (and (> (length arg) (length prefix)) (string= prefix arg :end2 (length prefix)))
        (return (subseq arg (length prefix)))))))

(defun pc2-int (key default)
  (let ((v (pc2-opt key))) (if v (parse-integer v) default)))

(defun pc2-file (control &rest args)
  (merge-pathnames (apply #'format nil control args) cl-user::*gates-directory*))

(defun pc2-vkind (v)
  (case v
    ((:sound :impostor :unsolved) v)
    ((:underdetermined :underdetermined-with-a-fit) :undetermined)
    (t :other)))

(defun pc2-build-corpus (every)
  "Deterministically sample real 1D-ARC (all 18 families) and LF250 tasks with ZERO seeded Stage-1
curriculum, returning strictly disjoint (VALUES TRAIN-FORMS TEST-FORMS)."
  (let* ((arc-raw (read-forms (pc2-file "results/tasks/public/1darc.sexp")))
         (lf-raw  (read-forms (pc2-file "results/tasks/public/lf250.sexp")))
         (arc-sub (loop for f in arc-raw for i from 0
                        when (zerop (mod i (max 1 every)))
                          collect (append (list :pc2-dom :1darc) f)))
         (lf-sub  (loop for f in lf-raw for i from 0
                        when (zerop (mod i (max 1 every)))
                          collect (append (list :pc2-dom :lf250) f)))
         (by-fam  (make-hash-table :test 'equal))
         (fams    '())
         (tr      '())
         (te      '()))
    (dolist (f arc-sub)
      (let ((fk (symbol-name (getf f :family))))
        (unless (gethash fk by-fam) (push fk fams))
        (push f (gethash fk by-fam))))
    (dolist (fk (nreverse fams))
      (loop for f in (nreverse (gethash fk by-fam)) for k from 0
            do (if (evenp k) (push f tr) (push f te))))
    (loop for f in lf-sub for k from 0
          do (if (evenp k) (push f tr) (push f te)))
    (let ((train-forms (nreverse tr))
          (test-forms  (nreverse te))
          (seen (make-hash-table :test 'equal)))
      (dolist (f train-forms) (setf (gethash (princ-to-string (getf f :name)) seen) t))
      (dolist (f test-forms)
        (when (gethash (princ-to-string (getf f :name)) seen)
          (error "PC-2 hygiene violation: task ~s present in both D_train and D_test" (getf f :name))))
      (values train-forms test-forms))))

(defun pc2-serialize-rec (rec)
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

(defun pc2-merge-records (rows forms-vec)
  (let ((rec (make-record))
        (root-to-idx (make-hash-table :test 'eql)))
    (flet ((intern-ch (chain)
             (let ((tbl (record-path-ids rec)))
               (or (gethash chain tbl)
                   (let ((id (length (record-paths rec))))
                     (vector-push-extend chain (record-paths rec))
                     (setf (gethash chain tbl) id)))))
           (mk-root (form)
             (let* ((ds (getf form :pc2-dom))
                    (tk (read-task (getf form :name) (getf form :params)
                                   (getf form :returns) (getf form :rows) :dataset ds))
                    (rws (task-rows tk)))
               (%make-problem :space (make-space (length rws) :name (task-name tk))
                              :dataset ds
                              :leaves (loop for v in (task-params tk) for k from 0
                                            collect (cons v (map 'simple-vector (lambda (row) (nth k (car row))) rws)))
                              :type (task-returns tk)
                              :target (map 'simple-vector #'cdr rws)))))
      (dolist (r rows)
        (let* ((idx (getf r :idx))
               (sum (getf r :record))
               (form (and (< -1 idx (length forms-vec)) (aref forms-vec idx)))
               (root-tp (if form (read-type (getf form :returns)) :int)))
          (when sum
            (incf (record-work rec) (or (getf sum :record-work) 0))
            (let ((p-off (length (record-problems rec))))
              (when form
                (setf (gethash p-off (record-roots rec)) (mk-root form)
                      (gethash p-off root-to-idx) idx))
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
      (values rec root-to-idx))))

(defun pc2-consolidate-train (train-rows train-vec store-out-path &optional prior-store-path)
  "Consolidate D_train derivations ONLY (zero :HELD-OUT access, zero D_test access)."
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
    (multiple-value-bind (merged root-to-idx) (pc2-merge-records train-rows train-vec)
      (discover-dataset-laws merged x6-ledger)
      (let ((upgraded (let ((*use-hof-routes* t)
                            (*use-scope-guards* t)
                            (*use-symmetry* t))
                        (solve-hora-residual-tasks merged :budget 1500000 :max-tasks 40 :ledger res-ledger))))
        (multiple-value-bind (ref-entries hofs policy ref-cells)
            (reflect-record merged :min-tasks 2 :au-min-tasks 3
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
            (let* ((sym-before (scope-reorient-work))
                   (x6-laws (let ((*use-symmetry* t)) (discover-x6-laws :ledger x6-ledger)))
                   (cat (let ((*use-symmetry* t)) (scope-sym-catalog)))
                   (sym-cells (+ (- (scope-reorient-work) sym-before) (ledger-total x6-ledger)))
                   (lcells (+ ref-cells (ledger-total res-ledger) (ledger-total guard-ledger) sym-cells))
                   (up-specs (loop for u in upgraded
                                   for idx = (gethash (getf u :root) root-to-idx)
                                   for fm = (and idx (aref train-vec idx))
                                   when fm
                                     collect (list :idx idx :name (getf fm :name)
                                                   :dom (getf fm :pc2-dom)
                                                   :size (nodes (term-size (getf u :program)))
                                                   :base-size (nodes (base-term-size (getf u :program)))
                                                   :sexp (term->sexp (getf u :program))))))
              (save-store store-out-path :entries all-raw :laws t :reflect-laws t
                          :instances t :trials nil :motifs t :vocab nil :meta t)
              (values lcells all-raw up-specs (length x6-laws)
                      (length (sym-catalog-law-solvers cat))
                      (length (sym-catalog-dual-charts cat))
                      (length (sym-catalog-qsolvers cat))))))))))

(defun pc2-setup-worker-store (store-path)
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

(defun pc2-run-worker ()
  (let* ((split (pc2-opt "split" "test"))
         (every (pc2-int "every" 2))
         (out-path (pc2-opt "out"))
         (store-path (pc2-opt "store" ""))
         (live-hora (string= (pc2-opt "live-hora" "1") "1"))
         (capture-p (string= (pc2-opt "capture" "0") "1"))
         (score-held-p (string= (pc2-opt "score-held" "1") "1"))
         (budget (pc2-int "budget" 15000000))
         (shard-str (pc2-opt "shard" "0/1"))
         (slash (position #\/ shard-str))
         (s-idx (parse-integer shard-str :end slash))
         (s-cnt (parse-integer shard-str :start (1+ slash)))
         (*use-symmetry* t)
         (*use-live-hora-repair* live-hora))
    (multiple-value-bind (tr-forms te-forms) (pc2-build-corpus every)
      (let ((forms (if (string= split "train") tr-forms te-forms)))
        (pc2-setup-worker-store store-path)
        (with-open-file (out out-path :direction :output :if-exists :supersede)
          (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil))
            (loop for form in forms for idx from 0
                  when (= s-idx (mod idx s-cnt)) do
                    (reset-task-isolation)
                    (let* ((task (read-task (getf form :name) (getf form :params)
                                            (getf form :returns) (getf form :rows)
                                            :dataset (and (string= split "train") (getf form :pc2-dom))))
                           (rec (and capture-p (make-record)))
                           (*record* rec)
                           (outcome (solve-task task :budget budget))
                           (prog (outcome-program outcome))
                           (csz (and prog (nodes (term-size prog))))
                           (bsz (and prog (nodes (base-term-size prog))))
                           (verd :unsolved))
                      (if score-held-p
                          (let* ((types (mapcar #'term-type (task-params task)))
                                 (held (loop for (inputs output) in (getf form :held-out)
                                             collect (cons (mapcar #'read-value inputs types)
                                                           (read-value output (task-returns task)))))
                                 (score (and prog
                                             (count-if (lambda (r) (cell= (cdr r) (program-value prog task r)))
                                                       held))))
                            (setf verd (pc2-vkind (verdict outcome score (length held)))))
                          (setf verd (if (eq :solved (outcome-status outcome)) :train-solved :unsolved)))
                      (prin1 (list :idx idx
                                   :name (getf form :name)
                                   :dom (getf form :pc2-dom)
                                   :family (getf form :family)
                                   :verdict verd
                                   :hora-repaired (and prog (some (lambda (n) (search "Hora SUBSPACE" n))
                                                                  (outcome-notes outcome))
                                                       t)
                                   :cells (outcome-work outcome)
                                   :seconds (outcome-seconds outcome)
                                   :size csz
                                   :base-size bsz
                                   :program (and prog (princ-to-string prog))
                                   :record (and rec (pc2-serialize-rec rec)))
                             out)
                      (terpri out)
                      (finish-output out)))))))))

(defun pc2-run-batch (specs max-jobs)
  "Schedule SPECS = ((PART-FILE LOG-FILE ARGS-LIST) ...) via shared jobserver-aware RUN-WORKER-POOL."
  (run-worker-pool
   cl-user::*pc2-script*
   (loop for (part log args) in specs
         collect (list (pathname-name part)
                       (list* "worker=1" (format nil "out=~a" part) args)
                       log))
   max-jobs :dynamic-space-size 4500 :tag "PC-2"))

(defun pc2-make-specs (label shards workdir extra-args)
  (loop for s below shards
        collect (list (format nil "~a/~a-p~d.sexp" workdir label s)
                      (format nil "~a/~a-p~d.log" workdir label s)
                      (cons (format nil "shard=~d/~d" s shards) extra-args))))

(defun pc2-read-specs (specs)
  (sort (loop for (part) in specs append (read-forms part))
        #'< :key (lambda (r) (getf r :idx))))

(defun pc2-rung (base-sz)
  (cond ((null base-sz) 0)
        ((<= base-sz 11) 1)
        ((<= base-sz 15) 2)
        (t 3)))

(if (string= (pc2-opt "worker") "1")
    (pc2-run-worker)
    (let* ((t0 (get-internal-real-time))
           (jobs (pc2-int "jobs" 32))
           (every (pc2-int "every" 2))
           (budget (pc2-int "budget" 15000000))
           (workdir (namestring (pc2-file "results/pc2-work-~d" (sb-unix:unix-getpid)))))
      (ensure-directories-exist (concatenate 'string workdir "/"))
      (unwind-protect
           (multiple-value-bind (tr-forms te-forms) (pc2-build-corpus every)
             (let ((train-vec (coerce tr-forms 'simple-vector))
                   (s1 (format nil "~a/p1.store.sexp" workdir))
                   (s2 (format nil "~a/p2.store.sexp" workdir)))
               (format t "=== PC-2: Hygienic Multi-Regime Piecewise & Sparse-Edit Positive Control (every=~d, B=~:d, jobs=~d) ===~%"
                       every budget jobs)
               (format t "    Disjoint Corpus: D_train = ~d tasks | D_test = ~d tasks (0 overlap, 0 charts-stage1, 0 :oracle)~%~%"
                       (length tr-forms) (length te-forms))
               (finish-output)
               ;; 1. Run Pass-0 Train (score-held=0, capture=1) + D_test Cold-NoHora + D_test Cold-Hora
               (let ((tr0-specs (pc2-make-specs "tr-p0" jobs workdir
                                                (list "split=train" (format nil "every=~d" every)
                                                      (format nil "budget=~d" budget)
                                                      "live-hora=1" "capture=1" "score-held=0")))
                     (te0n-specs (pc2-make-specs "te-p0-nohora" jobs workdir
                                                 (list "split=test" (format nil "every=~d" every)
                                                       (format nil "budget=~d" budget)
                                                       "live-hora=0" "capture=0" "score-held=1")))
                     (te0h-specs (pc2-make-specs "te-p0-hora" jobs workdir
                                                 (list "split=test" (format nil "every=~d" every)
                                                       (format nil "budget=~d" budget)
                                                       "live-hora=1" "capture=0" "score-held=1"))))
                 (pc2-run-batch (append tr0-specs te0n-specs te0h-specs) jobs)
                 (let ((r-tr0  (pc2-read-specs tr0-specs))
                       (r-te0n (pc2-read-specs te0n-specs))
                       (r-te0h (pc2-read-specs te0h-specs)))
                   (format t "Pass-0 D_train (0 held-out reads): ~d/~d solved on training rows.~%"
                           (count :train-solved r-tr0 :key (lambda (r) (getf r :verdict)))
                           (length r-tr0))
                   ;; 2. Consolidation 1 on D_train
                   (multiple-value-bind (lc1 entries1 up1 nlaws1 nsol1 ndc1 nqs1)
                       (pc2-consolidate-train r-tr0 train-vec s1 nil)
                     (format t "Consolidation 1 (D_train only): ~2d entries (~2d HOFs), ~2d X5 Hora upgrades, ~3d X6 laws, ~2d solvers/~d charts/~d qsolvers (~:d learn cells)~%"
                             (length entries1) (count :hof entries1 :key #'entry-origin)
                             (length up1) nlaws1 nsol1 ndc1 nqs1 lc1)
                     (dolist (u up1)
                       (format t "  [D_train P1 X5 Hora upgrade] [~a] ~a (base=~d nodes): ~s~%"
                               (getf u :dom) (getf u :name) (getf u :base-size) (getf u :sexp)))
                     (finish-output)
                     ;; 3. Pass 1: Train (score-held=0, capture=1) & Test (score-held=1, capture=0)
                     (let ((tr1-specs (pc2-make-specs "tr-p1" jobs workdir
                                                      (list "split=train" (format nil "every=~d" every)
                                                            (format nil "budget=~d" budget)
                                                            (format nil "store=~a" s1)
                                                            "live-hora=1" "capture=1" "score-held=0")))
                           (te1-specs (pc2-make-specs "te-p1" jobs workdir
                                                      (list "split=test" (format nil "every=~d" every)
                                                            (format nil "budget=~d" budget)
                                                            (format nil "store=~a" s1)
                                                            "live-hora=1" "capture=0" "score-held=1"))))
                       (pc2-run-batch (append tr1-specs te1-specs) jobs)
                       (let ((r-tr1 (pc2-read-specs tr1-specs))
                             (r-te1 (pc2-read-specs te1-specs)))
                         (format t "Pass-1 D_train (0 held-out reads): ~d/~d solved on training rows.~%"
                                 (count :train-solved r-tr1 :key (lambda (r) (getf r :verdict)))
                                 (length r-tr1))
                         ;; 4. Consolidation 2 on D_train
                         (multiple-value-bind (lc2-delta entries2 up2 nlaws2 nsol2 ndc2 nqs2)
                             (pc2-consolidate-train r-tr1 train-vec s2 s1)
                           (let ((lc2 (+ lc1 lc2-delta)))
                             (format t "Consolidation 2 (D_train only): ~2d entries (~2d HOFs), ~2d X5 Hora upgrades, ~3d X6 laws, ~2d solvers/~d charts/~d qsolvers (~:d cumul learn cells)~%"
                                     (length entries2) (count :hof entries2 :key #'entry-origin)
                                     (length up2) nlaws2 nsol2 ndc2 nqs2 lc2)
                             (dolist (u up2)
                               (format t "  [D_train P2 X5 Hora upgrade] [~a] ~a (base=~d nodes): ~s~%"
                                       (getf u :dom) (getf u :name) (getf u :base-size) (getf u :sexp)))
                             (finish-output)
                             ;; 5. Pass 2 on D_test
                             (let ((te2-specs (pc2-make-specs "te-p2" jobs workdir
                                                              (list "split=test" (format nil "every=~d" every)
                                                                    (format nil "budget=~d" budget)
                                                                    (format nil "store=~a" s2)
                                                                    "live-hora=1" "capture=0" "score-held=1"))))
                               (pc2-run-batch te2-specs jobs)
                               (let* ((r-te2 (pc2-read-specs te2-specs))
                                      (arms (list (list "pass0-cold-nohora" r-te0n 0)
                                                  (list "pass0-cold-hora"   r-te0h 0)
                                                  (list "pass1-consol-hora" r-te1  lc1)
                                                  (list "pass2-consol-hora" r-te2  lc2))))
                                 (format t "~%===========================================================================================================================~%")
                                 (format t "PC-2: OUT-OF-SAMPLE MULTI-REGIME PIECEWISE & SPARSE-EDIT RESULTS (D_test = ~d tasks, 0 charts-stage1, 0 :oracle)~%"
                                         (length te-forms))
                                 (format t "---------------------------------------------------------------------------------------------------------------------------~%")
                                 (format t "~19a | ~6a | ~4a | ~6a | ~9a | ~11a | ~11a | ~15a | ~12a~%"
                                         "Arm" "Sound" "Imp" "Hora*" "R1/R2/R3" "1D-ARC" "LF250" "Search Cells" "Learn Cells")
                                 (format t "---------------------------------------------------------------------------------------------------------------------------~%")
                                 (dolist (a arms)
                                   (destructuring-bind (lbl rows lcells) a
                                     (let* ((snd (remove :sound rows :key (lambda (r) (getf r :verdict)) :test-not #'eq))
                                            (arc-r (remove :1darc rows :key (lambda (r) (getf r :dom)) :test-not #'eq))
                                            (lf-r  (remove :lf250 rows :key (lambda (r) (getf r :dom)) :test-not #'eq))
                                            (r1 (count 1 snd :key (lambda (r) (pc2-rung (getf r :base-size)))))
                                            (r2 (count 2 snd :key (lambda (r) (pc2-rung (getf r :base-size)))))
                                            (r3 (count 3 snd :key (lambda (r) (pc2-rung (getf r :base-size))))))
                                       (format t "~19a | ~6d | ~4d | ~6d | ~2d/~2d/~2d  | ~3d/~2d(~3d) | ~3d/~2d(~3d) | ~15:d | ~12:d~%"
                                               lbl (length snd)
                                               (count :impostor rows :key (lambda (r) (getf r :verdict)))
                                               (count-if (lambda (r) (and (eq :sound (getf r :verdict))
                                                                          (getf r :hora-repaired)))
                                                         rows)
                                               r1 r2 r3
                                               (count :sound arc-r :key (lambda (r) (getf r :verdict)))
                                               (count :impostor arc-r :key (lambda (r) (getf r :verdict)))
                                               (length arc-r)
                                               (count :sound lf-r :key (lambda (r) (getf r :verdict)))
                                               (count :impostor lf-r :key (lambda (r) (getf r :verdict)))
                                               (length lf-r)
                                               (reduce #'+ rows :key (lambda (r) (getf r :cells)))
                                               lcells))))
                                 (let ((base-set (mapcar (lambda (r) (getf r :name))
                                                         (remove :sound r-te0n :key (lambda (r) (getf r :verdict)) :test-not #'eq))))
                                   (dolist (pair (list (cons "Pass-0 Live-Hora" r-te0h)
                                                       (cons "Pass-1 Consol+Hora" r-te1)
                                                       (cons "Pass-2 Consol+Hora" r-te2)))
                                     (let ((gains (loop for r in (cdr pair)
                                                        when (and (eq :sound (getf r :verdict))
                                                                  (not (member (getf r :name) base-set :test #'eq)))
                                                          collect r)))
                                       (format t "~%Out-of-sample ~a NEW sound solves over Pass-0 Cold-NoHora (~d tasks):~%"
                                               (car pair) (length gains))
                                       (dolist (g (subseq (sort (copy-list gains) #'> :key (lambda (r) (or (getf r :base-size) 0)))
                                                          0 (min 20 (length gains))))
                                         (format t "  [~6a] ~20a [Rung ~d: size=~a -> base=~a nodes~:[~; HORA~], ~:d cells]: ~a~%"
                                                 (getf g :dom) (getf g :name) (pc2-rung (getf g :base-size))
                                                 (getf g :size) (getf g :base-size) (getf g :hora-repaired)
                                                 (getf g :cells) (getf g :program))))))
                                 (format t "~%Total elapsed: ~,1f s~%" (seconds-since t0)))))))))))))
        (ignore-errors (sb-ext:delete-directory (concatenate 'string workdir "/") :recursive t)))))

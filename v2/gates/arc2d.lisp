;;; Parallel 2D ARC-AGI-1 benchmark runner over (:seq (:seq :int)) grids (400 public tasks).
;;;
;;;   sbcl --noinform --dynamic-space-size 8000 --script gates/arc2d.lisp [jobs=32] [budget=15000000]
;;;
;;; Evaluates three settings on all 400 Chollet ARC-AGI-1 training tasks (train -> :rows, test -> :held-out):
;;;   1. Cold (zero domain primitives, *LIBRARY* = '()): cold-nosym vs cold-sym
;;;   2. Non-circular 5-fold reflected *LIBRARY* (learned strictly from training folds of Pass 1 Cold):
;;;      reflected-nosym vs reflected-sym
;;;   3. Elementary 8-operator 2D dihedral (D4) & block basis (gates/arc2d-lib.sexp):
;;;      d4lib-nosym vs d4lib-sym

(defparameter cl-user::*arc2d-script* *load-truename*)
(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(cl-user::v2-load-gate-file cl-user::*gates-directory* "ladder" '("stage0-laws" "prelude"))
(in-package #:lisploop2)

(defun aopt (key &optional default)
  (let ((prefix (concatenate 'string key "=")))
    (dolist (arg (rest sb-ext:*posix-argv*) default)
      (when (and (> (length arg) (length prefix)) (string= prefix arg :end2 (length prefix)))
        (return (subseq arg (length prefix)))))))

(defun aint (key default)
  (let ((v (aopt key))) (if v (parse-integer v) default)))

(defun afile (control &rest args)
  (merge-pathnames (apply #'format nil control args) cl-user::*gates-directory*))

(defun arc-vkind (v)
  (case v
    ((:sound :impostor :unsolved) v)
    ((:underdetermined :underdetermined-with-a-fit) :undetermined)
    (t :other)))

(defun arc-serialize-rec (rec)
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

(defun arc-merge-records (rows forms-by-idx)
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
        (let ((sum (getf r :record))
              (form (gethash (getf r :idx) forms-by-idx)))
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
                        (vector-push-extend
                         (vector (if par (+ p-off par) *none*) *none*
                                 (app '= (hole '?h :int) (wanted :int))
                                 1 1 pspent (if (= rsn 4) 0 2) *none* *none*
                                 pid sig rsn *none*)
                         (record-problems rec))))))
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

(defun arc-setup-lib (lib-mode snap-path)
  (clear-reflection)
  (clear-dataset-instances *kernel*)
  (setf *solvers* (integer-solvers))
  (cond
    ((string= lib-mode "none")
     (setf *library* '()))
    ((string= lib-mode "d4lib")
     (let ((entries (let ((*library* '())) (load-library (afile "arc2d-lib.sexp")))))
       (setf *library* (mapcar #'entry-name entries))))
    ((string= lib-mode "snap")
     (let ((snap (first (read-forms snap-path))))
       (setf *library* '())
       (dolist (inf (getf snap :dataset-instances))
         (load-store-instance inf))
       (dolist (kv (getf snap :policy))
         (setf (gethash (car kv) (kernel-route-policy *kernel*)) (cdr kv)))
       (dolist (spec (getf snap :entries))
         (define-entry (make-entry :name (getf spec :name) :params (getf spec :params)
                                   :returns (getf spec :returns) :program (getf spec :program)
                                   :origin (getf spec :origin) :evidence (getf spec :evidence)
                                   :note (or (getf spec :note) :reflected)
                                   :dataset (getf spec :dataset) :guard (getf spec :guard))))
       (setf *use-hof-routes* t *use-scope-guards* t
             *use-route-policy* t *use-scope-order* t)))))

(defun arc-run-worker ()
  (let* ((tasks-path (aopt "tasks"))
         (out-path (aopt "out"))
         (lib-mode (aopt "lib-mode" "none"))
         (snap-path (aopt "snap" ""))
         (sym-p (string= (aopt "sym" "1") "1"))
         (capture-p (string= (aopt "capture" "0") "1"))
         (budget (aint "budget" 15000000))
         (every (aint "every" 1))
         (fold-mod (aint "fold-mod" 0))
         (fold-rem (aint "fold-rem" -1))
         (shard-str (aopt "shard" "0/1"))
         (slash (position #\/ shard-str))
         (s-idx (parse-integer shard-str :end slash))
         (s-cnt (parse-integer shard-str :start (1+ slash)))
         (forms (read-forms tasks-path))
         (*use-symmetry* sym-p))
    (arc-setup-lib lib-mode snap-path)
    (let ((cat-work 0)
          (charged-p nil))
      (when (and (= s-idx 0) sym-p *library*)
        (let* ((before-work (scope-reorient-work))
               (cat (scope-sym-catalog)))
          (setf cat-work (- (scope-reorient-work) before-work))
          (format t "[CATALOG lib=~a] ops=~d law-solvers=~d dual-charts=~d qsolvers=~d work=~:d~%"
                  lib-mode (length *library*)
                  (length (sym-catalog-law-solvers cat))
                  (length (sym-catalog-dual-charts cat))
                  (length (sym-catalog-qsolvers cat))
                  cat-work)
          (finish-output)))
      (with-open-file (out out-path :direction :output :if-exists :supersede)
        (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil) (k -1))
          (loop for form in forms for idx from 0
                when (zerop (mod idx every))
                when (or (<= fold-mod 0) (= (mod (floor idx every) fold-mod) fold-rem))
                  do (incf k)
                     (when (= s-idx (mod k s-cnt))
                       (reset-task-isolation)
                       (let* ((task (read-task (getf form :name) (getf form :params)
                                               (getf form :returns) (getf form :rows)
                                               :dataset 'arc2d))
                              (types (mapcar #'term-type (task-params task)))
                              (held (loop for (inputs output) in (getf form :held-out)
                                          collect (cons (mapcar #'read-value inputs types)
                                                        (read-value output (task-returns task)))))
                              (rec (and capture-p (make-record)))
                              (*record* rec)
                              (outcome (solve-task task :budget budget))
                              (prog (outcome-program outcome))
                              (score (and prog
                                          (count-if (lambda (r) (cell= (cdr r) (program-value prog task r))) held)))
                              (guess (or prog (outcome-held outcome)))
                              (gscore (if guess
                                          (count-if (lambda (r)
                                                      (cell= (cdr r) (ignore-errors (program-value guess task r))))
                                                    held)
                                          0))
                              (verd (arc-vkind (verdict outcome score (length held))))
                              (cw (if charged-p 0 (prog1 cat-work (setf charged-p t)))))
                         (prin1 (list :idx idx
                                      :name (getf form :name)
                                      :family (getf form :family)
                                      :verdict verd
                                      :exact-guess (= gscore (length held))
                                      :cells (outcome-work outcome)
                                      :cat-work cw
                                      :seconds (outcome-seconds outcome)
                                      :program (and prog (princ-to-string prog))
                                      :record (and rec (arc-serialize-rec rec)))
                                out)
                         (terpri out)
                         (finish-output out)))))))))

(defun arc-make-cmd-specs (label shards workdir extra-args)
  "Build RUN-WORKER-POOL command specs for SHARDS shards of LABEL."
  (loop for i below shards
        for part = (format nil "~a/~a-p~d.sexp" workdir label i)
        for log  = (format nil "~a/~a-p~d.log" workdir label i)
        collect (list (format nil "~a/~d" label i)
                      (append (list "worker=1"
                                    (format nil "shard=~d/~d" i shards)
                                    (format nil "out=~a" part))
                              extra-args)
                      log)))

(defun arc-collect-shards (label shards workdir)
  "Collect completed shard outputs and print any [CATALOG ...] line for LABEL."
  (let ((log0 (format nil "~a/~a-p0.log" workdir label)))
    (when (probe-file log0)
      (with-open-file (in log0)
        (loop for ln = (read-line in nil nil) while ln
              when (and (>= (length ln) 8) (string= "[CATALOG" ln :end2 8))
                do (format t "  ~a~%" ln)))))
  (sort (loop for i below shards append (read-forms (format nil "~a/~a-p~d.sexp" workdir label i)))
        #'< :key (lambda (r) (getf r :idx))))

(if (string= (aopt "worker") "1")
    (arc-run-worker)
    (let* ((t0 (get-internal-real-time))
           (tasks-path (aopt "tasks" (namestring (afile "results/tasks/public/arc2d.sexp"))))
           (jobs (aint "jobs" 32))
           (every (aint "every" 1))
           (budget (aint "budget" 15000000))
           (forms (read-forms tasks-path))
           (forms-by-idx (let ((ht (make-hash-table :test 'eql)))
                           (loop for f in forms for i from 0 do (setf (gethash i ht) f))
                           ht))
           (workdir (namestring (afile "results/arc2d-work-~d" (sb-unix:unix-getpid))))
           (arms '()))
      (ensure-directories-exist (concatenate 'string workdir "/"))
      (unwind-protect
           (progn
             (format t "=== 2D ARC-AGI-1 Spatial Dihedral Benchmark (~d tasks, every=~d, budget=~:d, jobs=~d) ===~%"
                     (floor (length forms) every) every budget jobs)
             ;; Pool all 4 independent arms (cold-nosym, cold-sym, d4lib-nosym, d4lib-sym) together
             ;; via the shared jobserver-aware worker pool.
             (let* ((base-args (list (format nil "tasks=~a" tasks-path)
                                     (format nil "every=~d" every)
                                     (format nil "budget=~d" budget)))
                    (shards (max 1 (min (max 1 (floor (length forms) every)) jobs)))
                    (indep-cmds
                      (append (arc-make-cmd-specs "cold-nosym" shards workdir
                                                  (append base-args '("lib-mode=none" "sym=0")))
                              (arc-make-cmd-specs "cold-sym" shards workdir
                                                  (append base-args '("lib-mode=none" "sym=1" "capture=1")))
                              (arc-make-cmd-specs "d4lib-nosym" shards workdir
                                                  (append base-args '("lib-mode=d4lib" "sym=0")))
                              (arc-make-cmd-specs "d4lib-sym" shards workdir
                                                  (append base-args '("lib-mode=d4lib" "sym=1"))))))
               (run-worker-pool cl-user::*arc2d-script* indep-cmds jobs
                                :dynamic-space-size 4500 :tag "arc2d")
               (let ((r-cn (arc-collect-shards "cold-nosym" shards workdir))
                     (r-cs (arc-collect-shards "cold-sym" shards workdir))
                     (r-dn (arc-collect-shards "d4lib-nosym" shards workdir))
                     (r-ds (arc-collect-shards "d4lib-sym" shards workdir)))
                 (push (list "cold-nosym" r-cn 0) arms)
                 (push (list "cold-sym" r-cs 0) arms)
                 ;; Build 5 non-circular reflection snapshots from cold-sym records
                 (let ((tot-lcells 0) (snaps '()))
                   (dotimes (f 5)
                     (let* ((train (loop for r in r-cs
                                         for pos = (floor (getf r :idx) every)
                                         unless (= (mod pos 5) f) collect r))
                            (merged (arc-merge-records train forms-by-idx))
                            (sfile (format nil "~a/fold-~d.snap.sexp" workdir f))
                            (*kernel* (fresh-kernel))
                            (*library* '()))
                       (multiple-value-bind (entries hofs pol lcells)
                           (reflect-record merged :min-tasks 2 :synthesize-guards t :install t :clear t)
                         (declare (ignore hofs))
                         (incf tot-lcells lcells)
                         (let ((al '()))
                           (maphash (lambda (k v) (push (cons k v) al)) pol)
                           (with-open-file (out sfile :direction :output :if-exists :supersede)
                             (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil))
                               (prin1 (list :learn-cells lcells
                                            :entries (mapcar (lambda (e)
                                                               (list :name (entry-name e) :params (entry-params e)
                                                                     :returns (entry-returns e) :program (entry-program e)
                                                                     :origin (entry-origin e) :evidence (entry-evidence e)
                                                                     :note (entry-note e) :dataset (entry-dataset e)
                                                                     :guard (entry-guard e)))
                                                             entries)
                                            :dataset-instances
                                            (mapcar #'instance->store-form
                                                    (remove-if-not (lambda (r)
                                                                     (member (instance-row-trait r)
                                                                             '(:dataset-laws :dataset-io-laws) :test #'eq))
                                                                   (collect-store-instances *kernel*)))
                                            :policy al)
                                      out)
                               (terpri out))))
                         (format t "  [Fold ~d] reflected ~d entries (~:d learn cells)~%" f (length entries) lcells)
                         (finish-output)
                         (push (cons f sfile) snaps))))
                   ;; Evaluate all 5 folds x 2 arms through the shared jobserver-aware pool
                   (let ((fshards (max 2 (floor jobs 5)))
                         (ref-cmds '())
                         (nosym-parts '())
                         (sym-parts '()))
                     (dolist (pair (nreverse snaps))
                       (let ((f (car pair)) (sfile (cdr pair)))
                         (dolist (sym-val '("0" "1"))
                           (dotimes (s fshards)
                             (let ((part (format nil "~a/ref-s~a-f~d-p~d.sexp" workdir sym-val f s))
                                   (log  (format nil "~a/ref-s~a-f~d-p~d.log" workdir sym-val f s)))
                               (if (string= sym-val "0") (push part nosym-parts) (push part sym-parts))
                               (push (list (format nil "ref-s~a-f~d/~d" sym-val f s)
                                           (append (list "worker=1")
                                                   base-args
                                                   (list "fold-mod=5" (format nil "fold-rem=~d" f)
                                                         (format nil "shard=~d/~d" s fshards)
                                                         "lib-mode=snap" (format nil "snap=~a" sfile)
                                                         (format nil "sym=~a" sym-val)
                                                         (format nil "out=~a" part)))
                                           log)
                                     ref-cmds))))))
                     (run-worker-pool cl-user::*arc2d-script* (nreverse ref-cmds) jobs
                                      :dynamic-space-size 4500 :tag "arc2d")
                     (let ((r-rn (loop for p in nosym-parts append (read-forms p)))
                           (r-rs (loop for p in sym-parts append (read-forms p))))
                       (push (list "reflected-nosym" (sort r-rn #'< :key (lambda (r) (getf r :idx))) tot-lcells) arms)
                       (push (list "reflected-sym"   (sort r-rs #'< :key (lambda (r) (getf r :idx))) tot-lcells) arms))))
                 (push (list "d4lib-nosym" r-dn 0) arms)
                 (push (list "d4lib-sym"   r-ds 0) arms)))
             (setf arms (nreverse arms))
             (format t "~%==========================================================================================================~%")
             (format t "2D ARC-AGI-1 SPATIAL DIHEDRAL RESULTS (~d real tasks, 100%% exact held-out test grid match)~%"
                     (length (second (first arms))))
             (format t "----------------------------------------------------------------------------------------------------------~%")
             (format t "~18a | ~6a | ~10a | ~4a | ~6a | ~6a | ~15a | ~12a~%"
                     "Arm" "Sound" "ExactGuess" "Imp" "Undet" "Unsolv" "Search Cells" "Learn Cells")
             (format t "----------------------------------------------------------------------------------------------------------~%")
             (dolist (a arms)
               (destructuring-bind (lbl rows lcells) a
                 (let ((cat-cells (reduce #'+ rows :key (lambda (r) (or (getf r :cat-work) 0)))))
                   (format t "~18a | ~6d | ~10d | ~4d | ~6d | ~6d | ~15:d | ~12:d~%"
                           lbl
                           (count :sound rows :key (lambda (r) (getf r :verdict)))
                           (count-if (lambda (r) (getf r :exact-guess)) rows)
                           (count :impostor rows :key (lambda (r) (getf r :verdict)))
                           (count :undetermined rows :key (lambda (r) (getf r :verdict)))
                           (count :unsolved rows :key (lambda (r) (getf r :verdict)))
                           (reduce #'+ rows :key (lambda (r) (getf r :cells)))
                           (+ lcells cat-cells)))))
             ;; Print sample solved programs from d4lib-sym and cold-sym
             (dolist (a arms)
               (when (member (first a) '("cold-sym" "d4lib-sym") :test #'string=)
                 (let ((snd (remove :sound (second a) :key (lambda (r) (getf r :verdict)) :test-not #'eq)))
                   (format t "~%Sample sound 2D ARC-AGI programs [~a] (~d total sound):~%" (first a) (length snd))
                   (dolist (r (subseq snd 0 (min 10 (length snd))))
                     (format t "  ~16a (~(~a~), ~:d cells): ~a~%"
                             (getf r :name) (getf r :family) (getf r :cells) (getf r :program))))))
             (format t "~%Total elapsed: ~,1f s~%" (seconds-since t0)))
        (ignore-errors (sb-ext:delete-directory (concatenate 'string workdir "/") :recursive t)))))

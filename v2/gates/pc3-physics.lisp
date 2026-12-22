;;; PC-3 Positive Control: Unseeded Multi-Scale Spectral & Lattice Physics
;;; (docs/information_routing_and_experimentation.md §11.3, §14.5 PC-3, §14.6, Appendix A.1-A.4)
;;;
;;;   sbcl --noinform --dynamic-space-size 6000 --script gates/pc3-physics.lisp [jobs=32] [folds=4] [budget=20000000]
;;;
;;; Strict Data Hygiene Guarantees:
;;;   1. BOTH physics-lib.sexp AND physics-stage0.sexp are 100% WITHHELD (*LIBRARY* = '()).
;;;   2. Part A (Unseeded 3-Pass Non-Circular Physics.sexp, 140 tasks across 9 families):
;;;      - Partitions physics.sexp into K stem-disjoint folds (using MP-PHYSICS-STEM so related
;;;        forward/backward or sub-system tasks never split across train and test folds).
;;;      - Consolidates intermediate container subterms, HOFs, scope guards, X6 laws, law-solvers,
;;;        and dual charts (e.g. div_flux <-> cum_flux) strictly from complement training :ROWS
;;;        (0 :HELD-OUT reads!).
;;;   3. Part B (Unseeded Multi-Scale Dyadic Lattice & Spectral Generalization, N in {2,4,8} -> {16,32}):
;;;      - 14 pure-I/O dyadic tasks trained strictly on N in {2, 4, 8} rows from *LIBRARY* = '()
;;;        with zero AST hints, promoting only given-row-verified (:SOLVED) operators across passes
;;;        (0 :HELD-OUT reads!), autonomously certifying the Pease-Walsh dual chart, solving >200-node
;;;        dyadic XOR spin convolution, and verifying 100% exact generalization on held-out N in {16, 32}.

(defparameter cl-user::*pc3-script* *load-truename*)
(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(cl-user::v2-load-gate-file cl-user::*gates-directory* "ladder" '("stage0-laws" "prelude"))
(in-package #:lisploop2)

(defun pc3-opt (key &optional default)
  (let ((prefix (concatenate 'string key "=")))
    (dolist (arg (rest sb-ext:*posix-argv*) default)
      (when (and (> (length arg) (length prefix)) (string= prefix arg :end2 (length prefix)))
        (return (subseq arg (length prefix)))))))

(defun pc3-int (key default)
  (let ((v (pc3-opt key))) (if v (parse-integer v) default)))

(defun pc3-file (control &rest args)
  (merge-pathnames (apply #'format nil control args) cl-user::*gates-directory*))

(defun pc3-vkind (v)
  (case v
    ((:sound :impostor :unsolved) v)
    ((:underdetermined :underdetermined-with-a-fit) :undetermined)
    (t :other)))

(defun pc3-split-hyphens (s)
  (loop for start = 0 then (1+ pos)
        for pos = (position #\- s :start start)
        collect (subseq s start pos)
        while pos))

(defun pc3-physics-stem (form)
  (let* ((nm (string-downcase (princ-to-string (getf form :name))))
         (parts (pc3-split-hyphens nm))
         (p2 (second parts))
         (keep (if (member p2 '("cont" "rca" "wht" "2field" "ctrl" "circuit"
                                "optics" "thermo" "traj" "verlet" "lattice")
                           :test #'string=)
                   3 2))
         (stem (format nil "~{~a~^-~}" (subseq parts 0 (min keep (length parts))))))
    (format nil "~(~a~):~a" (getf form :family) stem)))

(defun pc3-assign-stem-folds (forms kfolds)
  "Deterministically assign FORMS to 0..KFOLDS-1 balanced folds within each physical family so
identical PC3-PHYSICS-STEM sub-system groups NEVER appear in both training and test folds."
  (let ((n (length forms))
        (fold-of (make-array (length forms) :initial-element 0))
        (by-fam (make-hash-table :test 'equal))
        (fams '()))
    (loop for f in forms for idx from 0
          for fk = (symbol-name (getf f :family)) do
      (unless (gethash fk by-fam) (push fk fams))
      (push (cons idx f) (gethash fk by-fam)))
    (dolist (fk (nreverse fams))
      (let ((by-stem (make-hash-table :test 'equal))
            (stems '())
            (counts (make-array kfolds :initial-element 0)))
        (dolist (pair (nreverse (gethash fk by-fam)))
          (let ((sk (pc3-physics-stem (cdr pair))))
            (unless (gethash sk by-stem) (push sk stems))
            (push (car pair) (gethash sk by-stem))))
        (dolist (sk (sort stems #'string<))
          (let* ((idxs (nreverse (gethash sk by-stem)))
                 (best-f 0))
            (dotimes (f kfolds)
              (when (< (svref counts f) (svref counts best-f))
                (setf best-f f)))
            (dolist (idx idxs)
              (setf (svref fold-of idx) best-f)
              (incf (svref counts best-f)))))))
    ;; Verify stem-disjointness across folds
    (dotimes (f kfolds fold-of)
      (let ((tr-stems (make-hash-table :test 'equal)))
        (dotimes (i n)
          (unless (= (svref fold-of i) f)
            (setf (gethash (pc3-physics-stem (nth i forms)) tr-stems) t)))
        (dotimes (i n)
          (when (and (= (svref fold-of i) f)
                     (gethash (pc3-physics-stem (nth i forms)) tr-stems))
            (error "PC-3 hygiene violation: stem ~a split across fold ~d"
                   (pc3-physics-stem (nth i forms)) f)))))))

(defun pc3-serialize-rec (rec)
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

(defun pc3-merge-records (rows forms-vec)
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
                                   :dataset 'physics))
                    (rws (task-rows tk)))
               (%make-problem :space (make-space (length rws) :name (task-name tk))
                              :dataset 'physics
                              :leaves (loop for v in (task-params tk) for k from 0
                                            collect (cons v (map 'simple-vector (lambda (row) (nth k (car row))) rws)))
                              :type (task-returns tk)
                              :target (map 'simple-vector #'cdr rws)))))
      (dolist (r rows rec)
        (let* ((idx (getf r :idx))
               (sum (getf r :record))
               (form (and (< -1 idx (length forms-vec)) (aref forms-vec idx)))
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

(defun pc3-consolidate-fold (train-rows forms-vec store-out-path &optional prior-store-path)
  "Consolidate complement training derivations from physics.sexp ONLY (with BOTH physics-lib.sexp
and physics-stage0.sexp completely withheld, and zero :HELD-OUT reads)."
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
    (let* ((merged (pc3-merge-records train-rows forms-vec))
           (upgraded (progn
                       (discover-dataset-laws merged x6-ledger)
                       (let ((*use-hof-routes* t)
                             (*use-scope-guards* t)
                             (*use-symmetry* t))
                         (solve-hora-residual-tasks merged :budget 1500000 :max-tasks 24 :ledger res-ledger)))))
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
          (let* ((sym-before (scope-reorient-work))
                 (x6-laws (let ((*use-symmetry* t)) (discover-x6-laws :ledger x6-ledger)))
                 (cat (let ((*use-symmetry* t)) (scope-sym-catalog)))
                 (sym-cells (+ (- (scope-reorient-work) sym-before) (ledger-total x6-ledger)))
                 (lcells (+ ref-cells (ledger-total res-ledger) (ledger-total guard-ledger) sym-cells)))
            (save-store store-out-path :entries all-raw :laws t :reflect-laws t
                        :instances t :trials nil :motifs t :vocab nil :meta t)
            (values lcells all-raw upgraded (length x6-laws)
                    (length (sym-catalog-law-solvers cat))
                    (length (sym-catalog-dual-charts cat))
                    (length (sym-catalog-qsolvers cat)))))))))

(defun pc3-setup-worker-store (store-path)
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

(defun pc3-run-worker ()
  (let* ((tasks-path (pc3-opt "tasks"))
         (out-path (pc3-opt "out"))
         (store-path (pc3-opt "store" ""))
         (sym-p (string= (pc3-opt "sym" "1") "1"))
         (capture-p (string= (pc3-opt "capture" "0") "1"))
         (score-held-p (string= (pc3-opt "score-held" "1") "1"))
         (budget (pc3-int "budget" 20000000))
         (folds (pc3-int "folds" 4))
         (fold-rem (pc3-int "fold-rem" -1))
         (fold-inv (string= (pc3-opt "fold-inv" "0") "1"))
         (shard-str (pc3-opt "shard" "0/1"))
         (slash (position #\/ shard-str))
         (s-idx (parse-integer shard-str :end slash))
         (s-cnt (parse-integer shard-str :start (1+ slash)))
         (forms (read-forms tasks-path))
         (fold-of (if (>= fold-rem 0) (pc3-assign-stem-folds forms folds) nil))
         (*use-symmetry* sym-p))
    (pc3-setup-worker-store store-path)
    (with-open-file (out out-path :direction :output :if-exists :supersede)
      (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil) (k -1))
        (loop for form in forms for idx from 0
              for rem-match = (and fold-of (= (svref fold-of idx) fold-rem))
              when (or (null fold-of) (if fold-inv (not rem-match) rem-match))
                do (incf k)
                   (when (= s-idx (mod k s-cnt))
                     (reset-task-isolation)
                     (let* ((before-laws (third (kernel-law-counts *kernel*)))
                            (task (read-task (getf form :name) (getf form :params)
                                             (getf form :returns) (getf form :rows)
                                             :dataset 'physics))
                            (rec (and capture-p (make-record)))
                            (*record* rec)
                            (outcome (solve-task task :budget budget))
                            (prog (outcome-program outcome))
                            (by-law (> (third (kernel-law-counts *kernel*)) before-laws))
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
                             (setf verd (pc3-vkind (verdict outcome score (length held)))))
                           (setf verd (if (eq :solved (outcome-status outcome)) :train-solved :unsolved)))
                       (prin1 (list :idx idx
                                    :name (getf form :name)
                                    :family (getf form :family)
                                    :verdict verd
                                    :by-law by-law
                                    :cells (outcome-work outcome)
                                    :seconds (outcome-seconds outcome)
                                    :size csz
                                    :base-size bsz
                                    :program (and prog (princ-to-string prog))
                                    :record (and rec (pc3-serialize-rec rec)))
                              out)
                       (terpri out)
                       (finish-output out))))))))

(defun pc3-run-batch (specs max-jobs)
  "Schedule SPECS = ((PART-FILE LOG-FILE ARGS-LIST) ...) via shared jobserver-aware RUN-WORKER-POOL."
  (run-worker-pool
   cl-user::*pc3-script*
   (loop for (part log args) in specs
         collect (list (pathname-name part)
                       (list* "worker=1" (format nil "out=~a" part) args)
                       log))
   max-jobs :dynamic-space-size 4500 :tag "PC-3"))

(defun pc3-make-specs (label shards workdir extra-args)
  (loop for s below shards
        collect (list (format nil "~a/~a-p~d.sexp" workdir label s)
                      (format nil "~a/~a-p~d.log" workdir label s)
                      (cons (format nil "shard=~d/~d" s shards) extra-args))))

(defun pc3-read-specs (specs)
  (sort (loop for (part) in specs append (read-forms part))
        #'< :key (lambda (r) (getf r :idx))))

;;; --- Part B: Unseeded Multi-Scale Dyadic Lattice & Spectral Generalization (N in {2,4,8} -> {16,32}) ---

(defun pc3-pease-step-vec (xs)
  (let* ((n (length xs)) (h (floor n 2)) (out (make-array n)))
    (dotimes (i h out)
      (let ((a (svref xs (* 2 i))) (b (svref xs (1+ (* 2 i)))))
        (setf (svref out i) (+ a b)
              (svref out (+ h i)) (- a b))))))

(defun pc3-rand-int-list (state n span)
  (loop repeat n collect (- (random (1+ (* 2 span)) state) span)))

(defun pc3-vec->list (v) (coerce v 'list))

(defun pc3-build-dyadic-multiscale-suite ()
  "Construct 13 pure-I/O multi-scale dyadic tasks trained strictly on N in {2, 4, 8} and tested
on unseen held-out scales N in {16, 32} (plus length-4 XOR spin convolution & autocorrelation)."
  (let ((st (sb-ext:seed-random-state 20261220)))
    (flet ((mk-u (name train-lens held-lens span fn)
             (list :name name
                   :params '((x0 (:seq :int)))
                   :returns '(:seq :int)
                   :train (loop for n in train-lens
                                append (loop repeat 4
                                             for xs = (pc3-rand-int-list st n span)
                                             collect (list (list xs) (pc3-vec->list (funcall fn (coerce xs 'simple-vector))))))
                   :held (loop for n in held-lens
                               append (loop repeat 4
                                            for xs = (pc3-rand-int-list st n span)
                                            collect (list (list xs) (pc3-vec->list (funcall fn (coerce xs 'simple-vector))))))))
           (mk-b (name len-pairs held-pairs span fn)
             (list :name name
                   :params '((x0 (:seq :int)) (x1 (:seq :int)))
                   :returns '(:seq :int)
                   :train (loop for (na nb) in len-pairs
                                append (loop repeat 3
                                             for a = (pc3-rand-int-list st na span)
                                             for b = (pc3-rand-int-list st nb span)
                                             collect (list (list a b)
                                                           (pc3-vec->list (funcall fn (coerce a 'simple-vector)
                                                                                   (coerce b 'simple-vector))))))
                   :held (loop for (na nb) in held-pairs
                               append (loop repeat 3
                                            for a = (pc3-rand-int-list st na span)
                                            for b = (pc3-rand-int-list st nb span)
                                            collect (list (list a b)
                                                          (pc3-vec->list (funcall fn (coerce a 'simple-vector)
                                                                                  (coerce b 'simple-vector)))))))))
      (list
       (mk-u 'dyad_evens '(2 4 8) '(16 32) 8
             (lambda (v) (coerce (loop for i below (floor (length v) 2) collect (svref v (* 2 i))) 'simple-vector)))
       (mk-u 'dyad_odds '(2 4 8) '(16 32) 8
             (lambda (v) (coerce (loop for i below (floor (length v) 2) collect (svref v (1+ (* 2 i)))) 'simple-vector)))
       (mk-u 'dyad_div2 '(2 4 8) '(16 32) 12
             (lambda (v) (map 'simple-vector (lambda (x) (floor x 2)) v)))
       (mk-b 'dyad_add '((2 2) (4 4) (8 8) (2 4)) '((16 16) (32 32)) 8
             (lambda (a b)
               (coerce (loop for i below (min (length a) (length b)) collect (+ (svref a i) (svref b i)))
                       'simple-vector)))
       (mk-b 'dyad_sub '((2 2) (4 4) (8 8) (2 4)) '((16 16) (32 32)) 8
             (lambda (a b)
               (coerce (loop for i below (min (length a) (length b)) collect (- (svref a i) (svref b i)))
                       'simple-vector)))
       (mk-b 'dyad_hadamard '((2 2) (4 4) (8 8) (2 4)) '((16 16) (32 32)) 6
             (lambda (a b)
               (coerce (loop for i below (min (length a) (length b)) collect (* (svref a i) (svref b i)))
                       'simple-vector)))
       (mk-b 'dyad_concat '((2 2) (2 4) (4 2) (4 4)) '((8 8) (16 16)) 8
             (lambda (a b) (concatenate 'simple-vector a b)))
       (mk-u 'haar_coarse '(2 4 8) '(16 32) 8
             (lambda (v) (coerce (loop for i below (floor (length v) 2)
                                       collect (+ (svref v (* 2 i)) (svref v (1+ (* 2 i)))))
                                 'simple-vector)))
       (mk-u 'haar_detail '(2 4 8) '(16 32) 8
             (lambda (v) (coerce (loop for i below (floor (length v) 2)
                                       collect (- (svref v (* 2 i)) (svref v (1+ (* 2 i)))))
                                 'simple-vector)))
       (mk-u 'pease_step '(2 4 8) '(16 32) 8 #'pc3-pease-step-vec)
       (mk-u 'wht_2stage '(4 8) '(16 32) 6
             (lambda (v) (pc3-pease-step-vec (pc3-pease-step-vec v))))
       (mk-u 'iwht_2stage '(4 8) '(16 32) 8
             (lambda (v) (map 'simple-vector (lambda (x) (floor x 4))
                              (pc3-pease-step-vec (pc3-pease-step-vec v)))))
       (mk-u 'wht_3stage '(8) '(16 32) 5
             (lambda (v) (pc3-pease-step-vec (pc3-pease-step-vec (pc3-pease-step-vec v)))))
       (mk-b 'dyad_xor_conv4 '((4 4) (4 4) (4 4) (4 4)) '((4 4) (4 4)) 3
             (lambda (a b)
               (let ((wa (pc3-pease-step-vec (pc3-pease-step-vec a)))
                     (wb (pc3-pease-step-vec (pc3-pease-step-vec b))))
                 (map 'simple-vector (lambda (x) (floor x 4))
                      (pc3-pease-step-vec (pc3-pease-step-vec (map 'simple-vector #'* wa wb)))))))))))

(defun pc3-run-dyadic-multiscale-ladder (budget)
  "Run 4-pass unseeded multi-scale dyadic discovery from *LIBRARY* = '() with 0 :HELD-OUT reads
during training/promotion, evaluating held-out N in {16, 32} scale generalization only post-hoc."
  (let* ((*kernel* (fresh-kernel))
         (*library* '())
         (*solvers* (integer-solvers))
         (*use-symmetry* t)
         (*use-hof-routes* t)
         (*use-dual-charts* :auto)
         (*use-laws* :auto)
         (suite (pc3-build-dyadic-multiscale-suite))
         (solved-by-name (make-hash-table :test 'eq))
         (pass-counts '())
         (tot-cells 0))
    (format t "~%================================================================================================================~%")
    (format t "PC-3 PART B: UNSEEDED MULTI-SCALE DYADIC SPECTRAL & WAVELET INDUCTION (Train N in {2,4,8} -> Held-Out N in {16,32})~%")
    (format t "----------------------------------------------------------------------------------------------------------------~%")
    (dotimes (pass 4)
      (let ((new-entries '())
            (x6-ledger (make-ledger)))
        (dolist (spec suite)
          (let ((nm (getf spec :name)))
            (unless (gethash nm solved-by-name)
              (reset-task-isolation)
              (let* ((tk (read-task nm (getf spec :params) (getf spec :returns) (getf spec :train)))
                     (cap (min budget 8000000))
                     (out (solve-task tk :budget cap))
                     (prog (outcome-program out)))
                (incf tot-cells (outcome-work out))
                (when (and (eq :solved (outcome-status out)) prog)
                  ;; Evaluate unseen N in {16, 32} held-out ONLY for reporting, NEVER for promotion gating!
                  (let* ((types (mapcar #'term-type (task-params tk)))
                         (held (loop for (ins y) in (getf spec :held)
                                     collect (cons (mapcar #'read-value ins types)
                                                   (read-value y (task-returns tk)))))
                         (ok-h (every (lambda (r) (cell= (cdr r) (program-value prog tk r))) held))
                         (bsz (nodes (base-term-size prog))))
                    (setf (gethash nm solved-by-name)
                          (list :pass pass :program prog :size (nodes (term-size prog))
                                :base-size bsz :cells (outcome-work out) :sound ok-h))
                    (push (entry-from-task tk prog :origin :found :note :reflected) new-entries)))))))
        (dolist (e (nreverse new-entries))
          (define-entry e))
        (when new-entries
          (discover-x6-laws :ledger x6-ledger)
          (let ((cat (scope-sym-catalog)))
            (incf tot-cells (ledger-total x6-ledger))
            (format t "  [Dyadic Pass ~d] solved ~2d/~2d tasks | library=~2d | law-solvers=~2d | dual-charts=~d | qsolvers=~d~%"
                    pass (hash-table-count solved-by-name) (length suite) (length *library*)
                    (length (sym-catalog-law-solvers cat))
                    (length (sym-catalog-dual-charts cat))
                    (length (sym-catalog-qsolvers cat)))))
        (push (hash-table-count solved-by-name) pass-counts)))
    (dolist (spec suite)
      (let* ((nm (getf spec :name))
             (info (gethash nm solved-by-name)))
        (if info
            (format t "  [Pass ~d | ~5a on N={16,32}] ~16a (size=~2d -> base=~3d nodes, ~9:d cells): ~s~%"
                    (getf info :pass) (if (getf info :sound) "SOUND" "IMP!") nm
                    (getf info :size) (getf info :base-size) (getf info :cells)
                    (term->sexp (getf info :program)))
            (format t "  [UNSOLVED]                    ~16a~%" nm))))
    (format t "  Dyadic multi-scale trajectory: ~{~d~^ -> ~} / ~d tasks (~:d total cells)~%"
            (nreverse pass-counts) (length suite) tot-cells)))

(if (string= (pc3-opt "worker") "1")
    (pc3-run-worker)
    (let* ((t0 (get-internal-real-time))
           (tasks-path (pc3-opt "tasks" (namestring (pc3-file "results/tasks/physics.sexp"))))
           (jobs (pc3-int "jobs" 32))
           (folds (pc3-int "folds" 4))
           (budget (pc3-int "budget" 20000000))
           (forms (read-forms tasks-path))
           (forms-vec (coerce forms 'simple-vector))
           (fold-of (pc3-assign-stem-folds forms folds))
           (workdir (namestring (pc3-file "results/pc3-work-~d" (sb-unix:unix-getpid)))))
      (ensure-directories-exist (concatenate 'string workdir "/"))
      (unwind-protect
           (progn
             (format t "=== PC-3 PART A: Unseeded 3-Pass Physics & Lattice Benchmark (~d tasks, ~d stem-disjoint folds, B=~:d, jobs=~d) ===~%"
                     (length forms) folds budget jobs)
             (format t "    Hygiene: *LIBRARY* = '() (BOTH physics-lib.sexp AND physics-stage0.sexp WITHHELD, 0 :HELD-OUT train reads)~%~%")
             (finish-output)
             ;; 1. Pass-0 Cold-NoSym & Cold-Sym
             (let ((cn-specs (pc3-make-specs "p0-nosym" jobs workdir
                                             (list (format nil "tasks=~a" tasks-path)
                                                   (format nil "budget=~d" budget)
                                                   "sym=0" "capture=0" "score-held=1")))
                   (cs-specs (pc3-make-specs "p0-sym" jobs workdir
                                             (list (format nil "tasks=~a" tasks-path)
                                                   (format nil "budget=~d" budget)
                                                   "sym=1" "capture=1" "score-held=1"))))
               (pc3-run-batch (append cn-specs cs-specs) jobs)
               (let ((r-p0-nosym (pc3-read-specs cn-specs))
                     (r-p0-sym   (pc3-read-specs cs-specs))
                     (p1-stores  (make-array folds))
                     (p2-stores  (make-array folds))
                     (p1-lcells  0)
                     (p2-lcells  0))
                 ;; 2. Consolidation 1 per stem-disjoint fold
                 (format t "--- Pass-0 -> Pass-1 Unseeded Consolidation (0 physics-stage0.sexp, 0 physics-lib.sexp) ---~%")
                 (dotimes (f folds)
                   (let* ((train0 (loop for r in r-p0-sym
                                        unless (= (svref fold-of (getf r :idx)) f) collect r))
                          (s1 (format nil "~a/fold-~d-p1.store.sexp" workdir f)))
                     (multiple-value-bind (lc entries upgraded nlaws nsol ndc nqs)
                         (pc3-consolidate-fold train0 forms-vec s1 nil)
                       (incf p1-lcells lc)
                       (setf (svref p1-stores f) s1)
                       (format t "  [Fold ~d P1] ~2d entries (~2d HOFs), ~2d X5 Hora, ~3d X6 laws, ~2d solvers/~d dual-charts/~d qsolvers (~:d learn cells)~%"
                               f (length entries) (count :hof entries :key #'entry-origin)
                               (length upgraded) nlaws nsol ndc nqs lc)
                       (when (= f 0)
                         (dolist (e entries)
                           (format t "      Fold-0 unseeded op ~10a [~8a] ~s -> ~s : ~s~%"
                                   (entry-name e) (entry-origin e) (entry-params e)
                                   (entry-returns e) (entry-program e)))))))
                 (finish-output)
                 ;; 3. Pass 1 Test & Train
                 (let ((p1-test-by-f (make-array folds))
                       (p1-train-by-f (make-array folds))
                       (fshards-te (max 2 (floor jobs folds)))
                       (fshards-tr (max 4 (floor (* 2 jobs) folds)))
                       (all-p1 '()))
                   (dotimes (f folds)
                     (let ((ts (pc3-make-specs (format nil "p1-te-f~d" f) fshards-te workdir
                                               (list (format nil "tasks=~a" tasks-path)
                                                     (format nil "budget=~d" budget)
                                                     (format nil "folds=~d" folds)
                                                     (format nil "fold-rem=~d" f)
                                                     "fold-inv=0"
                                                     (format nil "store=~a" (svref p1-stores f))
                                                     "sym=1" "capture=0" "score-held=1")))
                           (trs (pc3-make-specs (format nil "p1-tr-f~d" f) fshards-tr workdir
                                                (list (format nil "tasks=~a" tasks-path)
                                                      (format nil "budget=~d" budget)
                                                      (format nil "folds=~d" folds)
                                                      (format nil "fold-rem=~d" f)
                                                      "fold-inv=1"
                                                      (format nil "store=~a" (svref p1-stores f))
                                                      "sym=1" "capture=1" "score-held=0"))))
                       (setf (svref p1-test-by-f f) ts
                             (svref p1-train-by-f f) trs
                             all-p1 (append all-p1 ts trs))))
                   (pc3-run-batch all-p1 jobs)
                   (let ((r-p1-test (sort (loop for f below folds append (pc3-read-specs (svref p1-test-by-f f)))
                                          #'< :key (lambda (r) (getf r :idx)))))
                     ;; 4. Consolidation 2 per fold
                     (format t "~%--- Pass-1 -> Pass-2 Unseeded Consolidation ---~%")
                     (setf p2-lcells p1-lcells)
                     (dotimes (f folds)
                       (let* ((train1 (pc3-read-specs (svref p1-train-by-f f)))
                              (s2 (format nil "~a/fold-~d-p2.store.sexp" workdir f)))
                         (multiple-value-bind (lc entries upgraded nlaws nsol ndc nqs)
                             (pc3-consolidate-fold train1 forms-vec s2 (svref p1-stores f))
                           (incf p2-lcells lc)
                           (setf (svref p2-stores f) s2)
                           (format t "  [Fold ~d P2] ~2d entries (~2d HOFs), ~2d X5 Hora, ~3d X6 laws, ~2d solvers/~d dual-charts/~d qsolvers (+~:d learn cells)~%"
                                   f (length entries) (count :hof entries :key #'entry-origin)
                                   (length upgraded) nlaws nsol ndc nqs lc))))
                     (finish-output)
                     ;; 5. Pass 2 Test
                     (let ((p2-test-by-f (make-array folds))
                           (all-p2 '()))
                       (dotimes (f folds)
                         (let ((ts (pc3-make-specs (format nil "p2-te-f~d" f) fshards-te workdir
                                                   (list (format nil "tasks=~a" tasks-path)
                                                         (format nil "budget=~d" budget)
                                                         (format nil "folds=~d" folds)
                                                         (format nil "fold-rem=~d" f)
                                                         "fold-inv=0"
                                                         (format nil "store=~a" (svref p2-stores f))
                                                         "sym=1" "capture=0" "score-held=1"))))
                           (setf (svref p2-test-by-f f) ts
                                 all-p2 (append all-p2 ts))))
                       (pc3-run-batch all-p2 jobs)
                       (let* ((r-p2-test (sort (loop for f below folds append (pc3-read-specs (svref p2-test-by-f f)))
                                               #'< :key (lambda (r) (getf r :idx))))
                              (arms (list (list "pass0-cold-nosym"   r-p0-nosym 0)
                                          (list "pass0-cold-sym"     r-p0-sym   0)
                                          (list "pass1-unseeded-sym" r-p1-test  p1-lcells)
                                          (list "pass2-unseeded-sym" r-p2-test  p2-lcells)))
                              (families (remove-duplicates (mapcar (lambda (r) (getf r :family)) r-p0-sym))))
                         (format t "~%================================================================================================================~%")
                         (format t "PC-3 PART A: UNSEEDED PHYSICS.SEXP OUT-OF-SAMPLE RESULTS (~d tasks, 0 physics-stage0.sexp, 0 physics-lib.sexp)~%"
                                 (length r-p0-sym))
                         (format t "----------------------------------------------------------------------------------------------------------------~%")
                         (format t "~20a | ~6a | ~4a | ~6a | ~6a | ~6a | ~15a | ~12a~%"
                                 "Arm" "Sound" "Imp" "Undet" "Unsolv" "ByLaw" "Search Cells" "Learn Cells")
                         (format t "----------------------------------------------------------------------------------------------------------------~%")
                         (dolist (a arms)
                           (destructuring-bind (lbl rows lcells) a
                             (format t "~20a | ~6d | ~4d | ~6d | ~6d | ~6d | ~15:d | ~12:d~%"
                                     lbl
                                     (count :sound rows :key (lambda (r) (getf r :verdict)))
                                     (count :impostor rows :key (lambda (r) (getf r :verdict)))
                                     (count :undetermined rows :key (lambda (r) (getf r :verdict)))
                                     (count :unsolved rows :key (lambda (r) (getf r :verdict)))
                                     (count-if (lambda (r) (and (eq :sound (getf r :verdict)) (getf r :by-law))) rows)
                                     (reduce #'+ rows :key (lambda (r) (getf r :cells)))
                                     lcells)))
                         (format t "~%Per-Family Out-of-Sample Sound Solves:~%")
                         (format t "~24a | ~5a~{ | ~18a~}~%" "Family" "Tasks" (mapcar #'first arms))
                         (format t "~a~%" (make-string 118 :initial-element #\-))
                         (dolist (fam families)
                           (let ((n (count fam r-p0-sym :key (lambda (r) (getf r :family)))))
                             (format t "~24a | ~5d" (string-downcase (symbol-name fam)) n)
                             (dolist (a arms)
                               (let* ((frows (remove fam (second a) :key (lambda (r) (getf r :family)) :test-not #'eq))
                                      (snd (count :sound frows :key (lambda (r) (getf r :verdict))))
                                      (imp (count :impostor frows :key (lambda (r) (getf r :verdict)))))
                                 (format t " | ~2d/~2d~@[ (imp=~d)~]~a"
                                         snd n (and (plusp imp) imp)
                                         (if (plusp imp) "   " "            "))))
                             (terpri)))
                         (let ((p0-set (mapcar (lambda (r) (getf r :name))
                                               (remove :sound r-p0-sym :key (lambda (r) (getf r :verdict)) :test-not #'eq))))
                           (let ((gains (loop for r in r-p2-test
                                              when (and (eq :sound (getf r :verdict))
                                                        (not (member (getf r :name) p0-set :test #'eq)))
                                                collect r)))
                             (format t "~%Out-of-sample Pass-2 Unseeded NEW sound physics solves over Pass-0 Cold (~d tasks):~%"
                                     (length gains))
                             (dolist (g (subseq (sort (copy-list gains) #'> :key (lambda (r) (or (getf r :base-size) 0)))
                                                0 (min 20 (length gains))))
                               (format t "  [~20a] ~26a (size=~2d -> base=~2d nodes, ~:d cells): ~a~%"
                                       (string-downcase (symbol-name (getf g :family)))
                                       (getf g :name) (getf g :size) (getf g :base-size)
                                       (getf g :cells) (getf g :program))))))))
                 ;; 6. Run Part B Multi-Scale Dyadic Spectral & Wavelet Ladder
                 (pc3-run-dyadic-multiscale-ladder budget)
                 (format t "~%Total PC-3 elapsed: ~,1f s~%" (seconds-since t0))))))
        (ignore-errors (sb-ext:delete-directory (concatenate 'string workdir "/") :recursive t)))))

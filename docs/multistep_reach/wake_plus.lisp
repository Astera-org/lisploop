;;; Audited multi-step wake-sleep store overlay (extending wake.lisp).
;;;
;;; Restores three design mechanisms from docs/plan_v2c.md, docs/plan_v2c_audit.md (§2.2), and
;;; docs/topological_synthesis.md (§6.2) that wake.lisp left out, and fixes three bound/store defects:
;;;
;;;   1. Per-row Knuth (1977) shortest-hyperpath DP (*WAKE-KNUTH*):
;;;      - Seeds forward reachability on each row from that row's actual leaf labels and sizes
;;;        (instead of reach.lisp's flat projection that assumed every probe label exists at size 1),
;;;        and omits vacuous (try non-faulting-arg0 arg1) slot-1 transitions.
;;;      - Uses the true minimum :bool term size from forward DP (size 3, giving if-branch cost 5
;;;        instead of wake.lisp's hardcoded (:bool . 1) -> cost 3 clamp).
;;;      - Includes the :int decode meta-edge (cost 2) when *USE-DECODE* is active on an :int goal,
;;;        matching residual-proposals ((+ m c) / (* m c)) in synth.lisp.
;;;
;;;   2. Pre-evaluation verb-table sleeping (*WAKE-PREEVAL* and *WAKE-PRE-COMPARE*):
;;;      - Predicts reachable output states of (op . args) from its operator verb table row by row
;;;        before apply-op-column in enumeration/catch-up (and before candidate-matches-p in
;;;        compare-level), deferring inadmissible candidates until wk-bound >= level + h_pred.
;;;      - Lazily computes and charges class word labels row by row (short-circuiting on the first
;;;        excluding row, and skipping creation-time labelling whenever max_possible_h already
;;;        guarantees staying awake).
;;;      - Caches per-(aim, row, op) step-distance bounds in dense fixnum arrays for O(1) lookups.
;;;      - Advances next-level past empty awake levels while sleeping classes/candidates remain.
;;;
;;;   3. Optional inner-VM word metering (*STRICT-WORD-COST*) and table-lookup charging
;;;      (*WAKE-CHARGE-TABLE-READS*).
;;;
;;; Like wake.lisp, this file changes nothing in v2/ and defines no symbol already present in the
;;; kernel, reach.lisp, pool.lisp, words.lisp, or wake.lisp.

(in-package #:lisploop2)

(defvar *wake-knuth* nil
  "When true, use per-row Knuth forward-backward hypergraph DP for wake-up bounds.")
(defvar *wake-preeval* nil
  "When true, sleep candidates before evaluation via verb tables and label class rows lazily.")
(defvar *wake-pre-compare* nil
  "When true (with *WAKE-PREEVAL*), also pre-filter compare-level via verb tables.")
(defvar *wake-charge-table-reads* t
  "When true (default, matching vocab.lisp/Arm 6), charge 1 :label cell per verb-table row lookup.")
(defvar *strict-word-cost* nil
  "When true, charge exact inner-VM *SPENT* cells when evaluating composite term-feature words.")
(defvar *word-vm-cells* 0)
(defvar *wake-kbundle* nil "The KBUNDLE used when *WAKE-KNUTH* is true.")
(defvar *wp-enum-limit* nil)
(defvar *wp-dp-cache* (make-hash-table :test 'equal)
  "Per-search memo table from (op-present goal-kind target-label . leaf-states) to row step-distance vector.")

;;; --- Extra telemetry ---

(defvar *plus-counts* (make-array 8 :initial-element 0))
(defvar *plus-wks* (make-hash-table :test 'eq :weakness :key))
(defvar *pwk-class-next-row* (make-hash-table :test 'eq :weakness :key))

(defmacro plus-count (name)
  `(aref *plus-counts*
         ,(position name '(:pre-eval-slept :pre-eval-woken :pre-cmp-slept :pre-cmp-woken
                           :table-reads :row-label-reads :lazy-saved :audit-missing))))

(defun reset-plus-counts ()
  (fill *plus-counts* 0)
  (when (boundp '*wp-dp-cache*) (clrhash *wp-dp-cache*))
  (when (boundp '*plus-wks*) (clrhash *plus-wks*))
  (when (boundp '*pwk-class-next-row*) (clrhash *pwk-class-next-row*))
  (when (boundp '*wakes*) (clrhash *wakes*))
  (setf *last-bank* nil *last-wk* nil *last-cursor* nil))

(defun metered-word-value (term w)
  "Replacement for WORD-VALUE under *STRICT-WORD-COST*: counts actual inner-VM cells in *WORD-VM-CELLS*."
  (ecase (term-kind term)
    (:var w)
    (:const (term-head term))
    (:app (let* ((op (term-head term))
                 (args (mapcar (lambda (a) (metered-word-value a w)) (term-args term))))
            (or (and (op-strict op) (find-if #'status-p args))
                (let ((*spent* 0) (*fuel* 10000))
                  (prog1 (apply (op-fn op) args)
                    (incf *word-vm-cells* (1+ *spent*)))))))))

;;; --- Atomic + merged feature bundle and verb-table hypergraph ---

(defstruct kbundle
  name
  atoms         ; #(seq-atoms int-atoms bool-atoms), each a list of atomic FEATs (size <= 15)
  merged        ; #(seq-feat int-feat bool-feat), each 1 merged FEAT
  cell-fns      ; #(seq-cell-fn int-cell-fn bool-cell-fn): cell -> merged state id (fixnum-packed)
  state-atoms   ; #(seq-tuples int-tuples bool-tuples): state-id -> simple-vector of atomic labels
  offsets       ; #(0 M_seq M_seq+M_int)
  total         ; M_seq + M_int + M_bool
  max-op-id     ; largest op-id seen among OPS
  unary-tab     ; simple-vector by op-id: nil or simple-vector (length M_ak) of output state lists / :unseen
  binary-masks  ; simple-vector by op-id: nil or simple-vector over result atoms of 16x16 uint16 bitmasks
  binary-cache  ; simple-vector by op-id: nil or hash-table (s0*2048 + s1) -> output state list / :all
  unary-edges   ; list of (op price ak rk vec)
  binary-edges) ; list of (op price ak0 ak1 rk is-try)

(defun wp-kind-idx (type)
  (cond ((equal type '(:seq :int)) 0) ((eq type :int) 1) ((eq type :bool) 2) (t nil)))

(defun wp-build-merged-kind (k col af-list)
  "Label value vector COL under atomic features AF-LIST using fixnum-packed 4-bit tuples;
return (values acols mcol tuples feat cell-fn)."
  (let* ((acols (mapcar (lambda (f) (funcall (feat-fn f) col)) af-list))
         (sizes (mapcar #'feat-size af-list))
         (tuple->id (make-hash-table :test 'eql))
         (id->tuple (make-array 64 :adjustable t :fill-pointer 0))
         (mcol (make-labels (length col)))
         (ktype (svref #(:seq :int :bool) k)))
    (dotimes (i (length col))
      (let ((packed 0) (shift 0) (wild nil))
        (loop for ac in acols for sz in sizes
              for a = (aref ac i)
              do (if (>= a sz)
                     (progn (setf wild t) (return))
                     (setf packed (logior packed (ash a shift))
                           shift (+ shift 4))))
        (unless wild
          (let ((id (or (gethash packed tuple->id)
                        (let ((nid (hash-table-count tuple->id)))
                          (vector-push-extend
                           (coerce (loop for ac in acols collect (aref ac i)) 'simple-vector)
                           id->tuple)
                          (setf (gethash packed tuple->id) nid)))))
            (setf (aref mcol i) id)))))
    (values acols mcol (copy-seq id->tuple)
            (make-feat :name (format nil "merged-~(~a~)" ktype)
                       :kind ktype
                       :size (hash-table-count tuple->id)
                       :reads (reduce #'+ af-list :key #'feat-reads)
                       :fn (lambda (column)
                             (let* ((n (length column)) (out (make-labels n))
                                    (each (mapcar (lambda (f) (funcall (feat-fn f) column)) af-list)))
                               (dotimes (r n out)
                                 (let ((packed 0) (shift 0) (wild nil))
                                   (loop for ac in each for sz in sizes
                                         for a = (aref ac r)
                                         do (if (>= a sz)
                                                (progn (setf wild t) (return))
                                                (setf packed (logior packed (ash a shift))
                                                      shift (+ shift 4))))
                                   (unless wild
                                     (let ((id (gethash packed tuple->id)))
                                       (when id (setf (aref out r) id)))))))))
            (let ((one (make-array 1)))
              (lambda (cell)
                (block cell-fn
                  (when (status-p cell) (return-from cell-fn +wild+))
                  (setf (svref one 0) cell)
                  (let ((packed 0) (shift 0))
                    (loop for f in af-list for sz in sizes
                          for a = (aref (funcall (feat-fn f) one) 0)
                          do (when (>= a sz) (return-from cell-fn +wild+))
                             (setf packed (logior packed (ash a shift))
                                   shift (+ shift 4)))
                    (gethash packed tuple->id +wild+))))))))

(defun wp-record-binary-obs (grid ac0 ac1 acr p0 p1 out)
  (let ((n0 (length ac0)) (n1 (length ac1)))
    (loop for br-col in acr for jr from 0
          for br = (aref br-col out)
          for a0 = (aref (nth (min jr (1- n0)) ac0) p0)
          for a1 = (aref (nth (min jr (1- n1)) ac1) p1)
          when (and (< br 15) (< a0 15) (< a1 15))
            do (let ((arr (or (svref grid jr)
                              (setf (svref grid jr)
                                    (make-array '(16 16) :element-type '(unsigned-byte 16)
                                                         :initial-element 0)))))
                 (setf (aref arr a0 a1) (logior (aref arr a0 a1) (ash 1 br)))))))

(defun wp-fill-unseen-masks (bmasks)
  (loop for grid across bmasks
        when grid
          do (loop for arr across grid
                   when arr
                     do (dotimes (a0 16)
                          (dotimes (a1 16)
                            (when (zerop (aref arr a0 a1))
                              (setf (aref arr a0 a1) #xFFFF)))))))

(defun build-kbundle (name atomic-feats observations ops)
  "Build a KBUNDLE from unmerged ATOMIC-FEATS across :seq, :int, :bool and sampled OBSERVATIONS."
  (let* ((atoms (vector (or (remove :seq atomic-feats :key #'feat-kind :test-not #'eq)
                            (list (constant-feature :seq)))
                        (or (remove :int atomic-feats :key #'feat-kind :test-not #'eq)
                            (list (constant-feature :int)))
                        (or (remove :bool atomic-feats :key #'feat-kind :test-not #'eq)
                            (list (boolean-feature)))))
         (pools (vector (make-hash-table :test 'equalp)
                        (make-hash-table :test 'equalp)
                        (make-hash-table :test 'equalp)))
         (lists (vector '() '() '()))
         (state-atoms (make-array 3))
         (merged (make-array 3))
         (atom-cols (make-array 3))
         (merged-cols (make-array 3))
         (max-id (loop for op in ops maximize (op-id op) into m finally (return (or m 0)))))
    (flet ((place (k v)
             (let ((ht (svref pools k)))
               (or (gethash v ht)
                   (prog1 (setf (gethash v ht) (hash-table-count ht))
                     (push v (svref lists k)))))))
      (place 2 nil) (place 2 t) (place 1 0) (place 1 1)
      (let ((valid (loop for o in observations
                         for op = (obs-op o)
                         for rk = (wp-kind-idx (op-res op))
                         for aks = (mapcar #'wp-kind-idx (op-args op))
                         when (and rk (<= 1 (length aks) 2) (notany #'null aks) (<= (op-id op) max-id))
                           collect (list op aks rk (mapcar #'place aks (obs-args o)) (place rk (obs-res o))))))
        (let ((cell-fns (make-array 3)))
          (dotimes (k 3)
            (multiple-value-bind (acols mcol tuples feat cfn)
                (wp-build-merged-kind k (coerce (reverse (svref lists k)) 'simple-vector) (svref atoms k))
              (setf (svref atom-cols k) acols
                    (svref merged-cols k) mcol
                    (svref state-atoms k) tuples
                    (svref merged k) feat
                    (svref cell-fns k) cfn)))
          (let* ((m0 (feat-size (svref merged 0)))
               (m1 (feat-size (svref merged 1)))
               (m2 (feat-size (svref merged 2)))
               (nslots (1+ max-id))
               (utab (make-array nslots :initial-element nil))
               (bmasks (make-array nslots :initial-element nil))
               (bcache (make-array nslots :initial-element nil))
               (uedges '()) (bedges '()))
          (dolist (op ops)
            (let ((rk (wp-kind-idx (op-res op)))
                  (aks (mapcar #'wp-kind-idx (op-args op)))
                  (pr (round (price (op-name op))))
                  (oid (op-id op)))
              (when (and rk (notany #'null aks))
                (cond ((= 1 (length aks))
                       (let ((vec (make-array (feat-size (svref merged (first aks))) :initial-element :unseen)))
                         (setf (svref utab oid) vec)
                         (push (list op pr (first aks) rk vec) uedges)))
                      ((= 2 (length aks))
                       (setf (svref bmasks oid) (make-array (length (svref atoms rk)) :initial-element nil)
                             (svref bcache oid) (make-hash-table :test 'eql))
                       (push (list op pr (first aks) (second aks) rk (eq (op-name op) 'try)) bedges))))))
          (dolist (entry valid)
            (destructuring-bind (op aks rk places out) entry
              (let ((oid (op-id op)))
                (cond ((= 1 (length aks))
                       (let* ((vec (svref utab oid))
                              (a (and vec (aref (svref merged-cols (first aks)) (first places))))
                              (b (aref (svref merged-cols rk) out)))
                         (when (and vec (< a (length vec)) (< b (feat-size (svref merged rk))))
                           (let ((cur (svref vec a)))
                             (setf (svref vec a) (if (eq cur :unseen) (list b) (adjoin b cur :test #'=)))))))
                      ((= 2 (length aks))
                       (when (svref bmasks oid)
                         (wp-record-binary-obs (svref bmasks oid)
                                               (svref atom-cols (first aks))
                                               (svref atom-cols (second aks))
                                               (svref atom-cols rk)
                                               (first places) (second places) out)))))))
          (wp-fill-unseen-masks bmasks)
          (let ((kb (make-kbundle :name name :atoms atoms :merged merged :cell-fns cell-fns
                                  :state-atoms state-atoms
                                  :offsets (vector 0 m0 (+ m0 m1)) :total (+ m0 m1 m2) :max-op-id max-id
                                  :unary-tab utab :binary-masks bmasks :binary-cache bcache
                                  :unary-edges nil :binary-edges nil)))
            (setf (kbundle-unary-edges kb)
                  (loop for (op pr ak rk vec) in (nreverse uedges)
                        for mak = (feat-size (svref merged ak))
                        for mrk = (feat-size (svref merged rk))
                        for full-rk = (1- (ash 1 mrk))
                        for fvec = (make-array mak :initial-element 0)
                        for bvec = (make-array mrk :initial-element 0)
                        do (dotimes (s0 mak)
                             (let* ((outs (svref vec s0))
                                    (mask (if (eq outs :unseen)
                                              full-rk
                                              (let ((m 0))
                                                (dolist (sr outs m)
                                                  (setf m (logior m (ash 1 sr))))))))
                               (setf (svref fvec s0) mask)
                               (dotimes (sr mrk)
                                 (when (logbitp sr mask)
                                   (setf (svref bvec sr) (logior (svref bvec sr) (ash 1 s0)))))))
                        collect (list op pr ak rk vec fvec bvec))
                  (kbundle-binary-edges kb)
                  (loop for (op pr ak0 ak1 rk is-try) in (nreverse bedges)
                        for bm0 = (feat-size (svref merged ak0))
                        for bm1 = (feat-size (svref merged ak1))
                        for mrk = (feat-size (svref merged rk))
                        for full-rk = (1- (ash 1 mrk))
                        for fmat = (make-array (list bm0 bm1) :initial-element 0)
                        for bmat1 = (make-array (list bm1 mrk) :initial-element 0)
                        for bmat0 = (and (not is-try) (make-array (list bm0 mrk) :initial-element 0))
                        do (dotimes (s0 bm0)
                             (dotimes (s1 bm1)
                               (let* ((outs (wp-binary-merged-outputs kb op ak0 ak1 rk s0 s1))
                                      (mask (if (eq outs :all)
                                                full-rk
                                                (let ((m 0))
                                                  (dolist (sr outs m)
                                                    (setf m (logior m (ash 1 sr))))))))
                                 (setf (aref fmat s0 s1) mask)
                                 (dotimes (sr mrk)
                                   (when (logbitp sr mask)
                                     (setf (aref bmat1 s1 sr)
                                           (logior (aref bmat1 s1 sr) (ash 1 s0)))
                                     (when bmat0
                                       (setf (aref bmat0 s0 sr)
                                             (logior (aref bmat0 s0 sr) (ash 1 s1)))))))))
                        collect (list op pr ak0 ak1 rk is-try fmat bmat1 bmat0)))
            kb)))))))

(defun wp-compute-binary-outputs (kb oid ak0 ak1 rk s0 s1 m-rk)
  (let* ((grid (svref (kbundle-binary-masks kb) oid))
         (at0 (svref (svref (kbundle-state-atoms kb) ak0) s0))
         (at1 (svref (svref (kbundle-state-atoms kb) ak1) s1))
         (sat-rk (svref (kbundle-state-atoms kb) rk))
         (n-ra (length grid)) (n-0 (length at0)) (n-1 (length at1))
         (allowed (make-array n-ra :element-type '(unsigned-byte 16) :initial-element #xFFFF))
         (out '()))
    (dotimes (jr n-ra)
      (let ((arr (svref grid jr))
            (a0 (svref at0 (min jr (1- n-0))))
            (a1 (svref at1 (min jr (1- n-1)))))
        (when (and arr (< a0 15) (< a1 15))
          (setf (aref allowed jr) (aref arr a0 a1)))))
    (dotimes (sr m-rk)
      (let ((atr (svref sat-rk sr)))
        (when (loop for jr below n-ra always (logbitp (svref atr jr) (aref allowed jr)))
          (push sr out))))
    (if (or (null out) (= (length out) m-rk)) :all (nreverse out))))

(defun wp-binary-merged-outputs (kb op ak0 ak1 rk s0 s1)
  "List of merged states of kind RK compatible with binary OP on merged states (S0, S1), or :ALL."
  (let* ((oid (op-id op))
         (cache (and (<= oid (kbundle-max-op-id kb)) (svref (kbundle-binary-cache kb) oid)))
         (m-rk (feat-size (svref (kbundle-merged kb) rk))))
    (if (or (null cache)
            (>= s0 (feat-size (svref (kbundle-merged kb) ak0)))
            (>= s1 (feat-size (svref (kbundle-merged kb) ak1))))
        :all
        (let ((key (+ (* s0 2048) s1)))
          (multiple-value-bind (ans found) (gethash key cache)
            (if found ans
                (setf (gethash key cache)
                      (wp-compute-binary-outputs kb oid ak0 ak1 rk s0 s1 m-rk))))))))

;;; --- Per-row Knuth (1977) bitmask forward-backward hypergraph DP ---

(defun wp-forward-costs (kb op-present leaf-states)
  "Bitmask-accelerated Knuth (1977) shortest-hyperpath forward DP up to cost 13 from LEAF-STATES."
  (let* ((tot (kbundle-total kb))
         (off (kbundle-offsets kb))
         (merged (kbundle-merged kb))
         (full (vector (1- (ash 1 (feat-size (svref merged 0))))
                       (1- (ash 1 (feat-size (svref merged 1))))
                       (1- (ash 1 (feat-size (svref merged 2))))))
         (have-le (make-array '(3 14) :initial-element 0))
         (g (make-array tot :element-type '(unsigned-byte 8) :initial-element 255))
         (min-k (make-array 3 :element-type '(unsigned-byte 8) :initial-element 255))
         (buckets (make-array 14 :initial-element '()))
         (settled (vector '() '() '()))
         (in-settled (make-array tot :element-type 'bit :initial-element 0))
         (uedges-by-ak (vector '() '() '()))
         (bedges-by-0 (vector '() '() '()))
         (bedges-by-1 (vector '() '() '()))
         (work 0))
    (dolist (ue (kbundle-unary-edges kb))
      (when (= 1 (sbit op-present (op-id (first ue))))
        (push ue (svref uedges-by-ak (third ue)))))
    (dolist (be (kbundle-binary-edges kb))
      (when (= 1 (sbit op-present (op-id (first be))))
        (push be (svref bedges-by-0 (third be)))
        (push be (svref bedges-by-1 (fourth be)))))
    (flet ((relax-mask (rk mask cost)
             (incf work)
             (let ((new (logandc2 mask (aref have-le rk cost))))
               (when (plusp new)
                 (loop for k from cost below 14
                       do (setf (aref have-le rk k) (logior (aref have-le rk k) new)))
                 (when (< cost (aref min-k rk)) (setf (aref min-k rk) cost))
                 (let ((ork (svref off rk)))
                   (loop while (plusp new)
                         for low = (logand new (- new))
                         for sr = (1- (integer-length low))
                         do (setf (aref g (+ ork sr)) cost)
                            (push (cons rk sr) (svref buckets cost))
                            (setf new (logxor new low))))))))
      (dolist (ls leaf-states)
        (destructuring-bind (k st . sz) ls
          (when (< sz 14)
            (let ((mk (feat-size (svref merged k))))
              (relax-mask k (if (< st mk) (ash 1 st) (svref full k)) sz)))))
      (loop for c from 1 below 14
            do (loop while (svref buckets c)
                     do (destructuring-bind (ak . s) (pop (svref buckets c))
                          (let ((u (+ (svref off ak) s)))
                            (when (and (= c (aref g u)) (zerop (sbit in-settled u)))
                              (setf (sbit in-settled u) 1)
                              (push s (svref settled ak))
                              (dolist (ue (svref uedges-by-ak ak))
                                (destructuring-bind (op pr uak rk vec fvec bvec) ue
                                  (declare (ignore op uak vec bvec))
                                  (let ((nc (+ c pr)))
                                    (when (and (< nc 14) (/= (aref have-le rk nc) (svref full rk)))
                                      (relax-mask rk (svref fvec s) nc)))))
                              (dolist (be (svref bedges-by-0 ak))
                                (destructuring-bind (op pr ak0 ak1 rk is-try fmat bmat1 bmat0) be
                                  (declare (ignore op ak0 is-try bmat1 bmat0))
                                  (when (< (+ c pr (aref min-k ak1)) 14)
                                    (let ((o1 (svref off ak1)) (f-rk (svref full rk)))
                                      (dolist (s1 (svref settled ak1))
                                        (let ((nc (+ c pr (aref g (+ o1 s1)))))
                                          (when (and (< nc 14) (/= (aref have-le rk nc) f-rk))
                                            (relax-mask rk (aref fmat s s1) nc))))))))
                              (dolist (be (svref bedges-by-1 ak))
                                (destructuring-bind (op pr ak0 ak1 rk is-try fmat bmat1 bmat0) be
                                  (declare (ignore op is-try bmat1 bmat0))
                                  (when (< (+ c pr (aref min-k ak0)) 14)
                                    (let ((o0 (svref off ak0)) (f-rk (svref full rk)))
                                      (dolist (s0 (svref settled ak0))
                                        (unless (and (= ak0 ak1) (= s0 s))
                                          (let ((nc (+ c pr (aref g (+ o0 s0)))))
                                            (when (and (< nc 14) (/= (aref have-le rk nc) f-rk))
                                              (relax-mask rk (aref fmat s0 s) nc)))))))))))))))
    (values g min-k settled work)))

(defun wp-backward-step-d (kb op-present g min-k settled goal-kind target-state)
  "Bitmask-accelerated 0..14 backward Dijkstra directly over pre-indexed inverse hyperedges,
returning >=1-step distance vector (length TOTAL, 255 for >14) and DP work units."
  (let* ((tot (kbundle-total kb))
         (off (kbundle-offsets kb))
         (merged (kbundle-merged kb))
         (mg (feat-size (svref merged goal-kind)))
         (full (vector (1- (ash 1 (feat-size (svref merged 0))))
                       (1- (ash 1 (feat-size (svref merged 1))))
                       (1- (ash 1 (feat-size (svref merged 2))))))
         (bw-le (make-array '(3 15) :initial-element 0))
         (step-out (make-array tot :element-type '(unsigned-byte 8) :initial-element 255))
         (buckets (make-array 15 :initial-element '()))
         (ordered (vector (reverse (svref settled 0))
                          (reverse (svref settled 1))
                          (reverse (svref settled 2))))
         (uedges-by-rk (vector '() '() '()))
         (bedges-by-rk (vector '() '() '()))
         (work 0))
    (dolist (ue (kbundle-unary-edges kb))
      (when (= 1 (sbit op-present (op-id (first ue))))
        (push ue (svref uedges-by-rk (fourth ue)))))
    (dolist (be (kbundle-binary-edges kb))
      (when (= 1 (sbit op-present (op-id (first be))))
        (push be (svref bedges-by-rk (fifth be)))))
    (labels ((relax-bw (ak mask nd)
               (incf work)
               (let ((new (logandc2 mask (aref bw-le ak nd))))
                 (when (plusp new)
                   (loop for k from nd below 15
                         do (setf (aref bw-le ak k) (logior (aref bw-le ak k) new)))
                   (let ((oak (svref off ak)))
                     (loop while (plusp new)
                           for low = (logand new (- new))
                           for s = (1- (integer-length low))
                           do (setf (aref step-out (+ oak s)) nd)
                              (push (cons ak s) (svref buckets nd))
                              (setf new (logxor new low)))))))
             (expand-pred (rk sr d)
               (dolist (ue (svref uedges-by-rk rk))
                 (destructuring-bind (op pr ak urk vec fvec bvec) ue
                   (declare (ignore op urk vec fvec))
                   (let ((nd (+ d pr)))
                     (when (and (< nd 15) (/= (aref bw-le ak nd) (svref full ak)))
                       (relax-bw ak (svref bvec sr) nd)))))
               (dolist (be (svref bedges-by-rk rk))
                 (destructuring-bind (op pr ak0 ak1 brk is-try fmat bmat1 bmat0) be
                   (declare (ignore op brk fmat))
                   (when (< (+ d pr (aref min-k ak1)) 15)
                     (let ((o1 (svref off ak1)) (f0 (svref full ak0)))
                       (dolist (s1 (svref ordered ak1))
                         (let ((nd (+ d pr (aref g (+ o1 s1)))))
                           (when (>= nd 15) (return))
                           (when (/= (aref bw-le ak0 nd) f0)
                             (relax-bw ak0 (aref bmat1 s1 sr) nd))))))
                   (when (and (not is-try) bmat0 (< (+ d pr (aref min-k ak0)) 15))
                     (let ((o0 (svref off ak0)) (f1 (svref full ak1)))
                       (dolist (s0 (svref ordered ak0))
                         (let ((nd (+ d pr (aref g (+ o0 s0)))))
                           (when (>= nd 15) (return))
                           (when (/= (aref bw-le ak1 nd) f1)
                             (relax-bw ak1 (aref bmat0 s0 sr) nd))))))))))
      ;; Conditional (find-split) and decode meta-edges into goal-kind at d = 0
      (let ((g-goal (aref min-k goal-kind)) (g-bool (aref min-k 2)))
        (when (< g-goal 255)
          (let ((fg (+ (round (price 'if)) (* 2 g-goal)))
                (fb (and (< g-bool 255) (+ (round (price 'if)) g-bool g-goal))))
            (when (< fg 15) (relax-bw 2 (svref full 2) fg))
            (when (and fb (< fb 15)) (relax-bw goal-kind (svref full goal-kind) fb)))))
      (when (and *use-decode* (= goal-kind 1) (member '+ *grammar*))
        (let ((dc (1+ (round (price '+)))))
          (when (< dc 15) (relax-bw 1 (svref full 1) dc))))
      (if (< target-state mg)
          (expand-pred goal-kind target-state 0)
          (dotimes (sr mg) (expand-pred goal-kind sr 0)))
      (loop for d from 1 below 14
            do (loop while (svref buckets d)
                     do (destructuring-bind (rk . sr) (pop (svref buckets d))
                          (when (= d (aref step-out (+ (svref off rk) sr)))
                            (expand-pred rk sr d))))))
    (values step-out work)))

(defun kbundle-row-step-distances (kb op-present leaf-states goal-kind target-state)
  "Per-node >=1-step backward distance vector (length TOTAL) on one row, plus DP work units."
  (multiple-value-bind (g min-k settled fw-work) (wp-forward-costs kb op-present leaf-states)
    (multiple-value-bind (step-out bw-work)
        (wp-backward-step-d kb op-present g min-k settled goal-kind target-state)
      (values step-out (+ fw-work bw-work)))))

;;; --- Per-bank state and lazy row / verb-table evaluation ---

(defconstant +wp-uncomputed+ 65534)

(defconstant +wp-max-bucket+ 17)

(defstruct pwk
  wk
  kb
  (started nil)
  (base-leaves :unset)
  (late-cols :unset)
  (op-present nil)
  (row-labs (make-array 256 :initial-element nil))
  (paims '())
  (sleep-evals (make-array 18 :initial-element '()))
  (sleep-cmps (make-array 18 :initial-element '()))
  (sleep-eval-cnt 0 :type fixnum)
  (sleep-cmp-cnt 0 :type fixnum)
  (scratch-need (make-array 16 :element-type 'fixnum :initial-element 0))
  (woken-evals (make-hash-table :test 'eql))
  (woken-cmps '())
  (guaranteed nil))

(declaim (inline wp-bucket-idx wp-push-sleep-eval wp-push-sleep-cmp))
(defun wp-bucket-idx (need) (min +wp-max-bucket+ (max 0 (round need))))

(defun wp-push-sleep-eval (pwk need entry)
  (incf (pwk-sleep-eval-cnt pwk))
  (push entry (svref (pwk-sleep-evals pwk) (wp-bucket-idx need))))

(defun wp-push-sleep-cmp (pwk need entry)
  (incf (pwk-sleep-cmp-cnt pwk))
  (push entry (svref (pwk-sleep-cmps pwk) (wp-bucket-idx need))))

(defstruct paim
  problem
  goal-type
  goal-kind
  target-labs   ; uint16 vector of length N
  row-step-d    ; simple-vector of length N -> uint8 step-distance vector
  row-op-cache) ; simple-vector of length N -> simple-vector by op-id of fixnum (lo | hi<<8) cache

(defun pwk-of (wk) (gethash wk *plus-wks*))

(defun wp-eval-merged-cell (kb kind cell)
  (if (status-p cell)
      +wild+
      (funcall (svref (kbundle-cell-fns kb) kind) cell)))

(defun wp-class-row-label (pwk c r)
  "Lazily compute, cache, and charge the merged label of class C on row R."
  (let* ((id (cls-id c))
         (rl (pwk-row-labs pwk)))
    (when (>= id (length rl))
      (setf rl (setf (pwk-row-labs pwk) (grow rl id))))
    (let ((vec (or (svref rl id)
                   (setf (svref rl id)
                         (make-array (wk-n (pwk-wk pwk)) :element-type '(unsigned-byte 16)
                                                         :initial-element +wp-uncomputed+)))))
      (let ((cur (aref vec r)))
        (if (/= cur +wp-uncomputed+)
            cur
            (let* ((kb (pwk-kb pwk)) (k (wp-kind-idx (cls-type c))))
              (if (null k)
                  (setf (aref vec r) +wild+)
                  (let* ((reads (feat-reads (svref (kbundle-merged kb) k)))
                         (*word-vm-cells* 0)
                         (lab (wp-eval-merged-cell kb k (svref (cls-col c) r)))
                         (cost (if (and *strict-word-cost* (plusp *word-vm-cells*))
                                   *word-vm-cells*
                                   reads)))
                    (when (plusp cost)
                      (incf (wake-count :reads) cost)
                      (incf (plus-count :row-label-reads) cost)
                      (charge (wake-ledger) :label cost))
                    (setf (aref vec r) lab)))))))))

(defun wp-make-paim (pwk p)
  "Allocate lazy per-row PAIM state for problem P on PWK's bank; target labels and Knuth DP
step-distance vectors are computed and charged on demand per row (second audit section 10 D11)."
  (let* ((wk (pwk-wk pwk)) (n (wk-n wk))
         (goal (problem-type p)) (gk (wp-kind-idx goal)))
    (make-paim :problem p :goal-type goal :goal-kind gk
               :target-labs (and gk (make-array n :element-type '(unsigned-byte 16)
                                                  :initial-element +wp-uncomputed+))
               :row-step-d (make-array n :initial-element nil)
               :row-op-cache (make-array n :initial-element nil))))

(defun wp-target-row-label (pwk paim r)
  "Lazily compute, cache, and charge the merged target label of PAIM on row R."
  (let ((tlabs (paim-target-labs paim)))
    (if (null tlabs)
        +wild+
        (let ((cur (aref tlabs r)))
          (if (/= cur +wp-uncomputed+)
              cur
              (let* ((kb (pwk-kb pwk)) (gk (paim-goal-kind paim))
                     (mfeat (svref (kbundle-merged kb) gk))
                     (*word-vm-cells* 0)
                     (lab (wp-eval-merged-cell kb gk (svref (problem-target (paim-problem paim)) r)))
                     (cost (if (and *strict-word-cost* (plusp *word-vm-cells*))
                               *word-vm-cells*
                               (feat-reads mfeat))))
                (when (plusp cost)
                  (incf (wake-count :reads) cost)
                  (incf (plus-count :row-label-reads) cost)
                  (charge (wake-ledger) :label cost))
                (setf (aref tlabs r) lab)))))))

(defun wp-ensure-bank-leaves (pwk)
  (when (eq :unset (pwk-base-leaves pwk))
    (let* ((wk (pwk-wk pwk)) (bank (wk-bank wk)) (kb (pwk-kb pwk)) (n (wk-n wk))
           (op-pres (make-array (1+ (kbundle-max-op-id kb)) :element-type 'bit :initial-element 0)))
      (dolist (op (fix-operators bank))
        (when (<= (op-id op) (kbundle-max-op-id kb))
          (setf (sbit op-pres (op-id op)) 1)))
      (setf (pwk-op-present pwk) op-pres
            (pwk-base-leaves pwk)
            (loop for c across (bank-all bank)
                  when (and (<= (cls-size c) 1.5d0) (wp-kind-idx (cls-type c)))
                    collect c)
            (pwk-late-cols pwk)
            (loop for (at term col) in (bank-late-leaves bank)
                  for ck = (wp-kind-idx (term-type term))
                  when ck
                    collect (list ck (ceiling at) col
                                  (make-array n :element-type '(unsigned-byte 16)
                                                :initial-element +wp-uncomputed+)))))))

(defun wp-late-row-label (kb ck col lvec r)
  (let ((cur (aref lvec r)))
    (if (/= cur +wp-uncomputed+)
        cur
        (let* ((mfeat (svref (kbundle-merged kb) ck))
               (*word-vm-cells* 0)
               (lab (wp-eval-merged-cell kb ck (svref col r)))
               (cost (if (and *strict-word-cost* (plusp *word-vm-cells*))
                         *word-vm-cells*
                         (feat-reads mfeat))))
          (when (plusp cost)
            (incf (wake-count :reads) cost)
            (incf (plus-count :row-label-reads) cost)
            (charge (wake-ledger) :label cost))
          (setf (aref lvec r) lab)))))

(defun wp-row-step-d (pwk paim r)
  "Lazily compute, memoize across *WP-DP-CACHE*, and charge row R's Knuth DP step-distance vector."
  (or (svref (paim-row-step-d paim) r)
      (let* ((kb (pwk-kb pwk)) (gk (paim-goal-kind paim)))
        (wp-ensure-bank-leaves pwk)
        (let* ((tlab (wp-target-row-label pwk paim r))
               (lstates (nconc (loop for c in (pwk-base-leaves pwk)
                                     collect (list* (wp-kind-idx (cls-type c))
                                                    (wp-class-row-label pwk c r)
                                                    (round (cls-size c))))
                               (loop for (ck sz col lvec) in (pwk-late-cols pwk)
                                     collect (list* ck (wp-late-row-label kb ck col lvec r) sz))))
               (op-pres (pwk-op-present pwk))
               (dkey (list* op-pres gk tlab lstates))
               (cached (gethash dkey *wp-dp-cache*)))
          (if cached
              (progn
                (incf (wake-count :reads) 1)
                (charge (wake-ledger) :label 1)
                (setf (svref (paim-row-step-d paim) r) cached))
              (multiple-value-bind (dvec work)
                  (kbundle-row-step-distances kb op-pres lstates gk tlab)
                (when (plusp work)
                  (incf (wake-count :reads) work)
                  (charge (wake-ledger) :label work))
                (setf (gethash dkey *wp-dp-cache*) dvec
                      (svref (paim-row-step-d paim) r) dvec)))))))

(defun wp-pack-out-bounds (outs dvec ork mrk want same-goal)
  (declare (type (simple-array (unsigned-byte 8) (*)) dvec))
  (let ((lo 255) (hi 0))
    (cond
      ((or (eq outs :unseen) (eq outs :all))
       (when same-goal (setf lo 0))
       (dotimes (sr mrk)
         (let ((d (aref dvec (+ ork sr))))
           (when (< d lo) (setf lo d))
           (when (> d hi) (setf hi d)))))
      ((null outs)
       (setf lo 255 hi 255))
      (t
       (dolist (sr outs)
         (let ((d (if (and same-goal (or (= sr want) (>= want mrk)))
                      0
                      (aref dvec (+ ork sr))))
               (ds (aref dvec (+ ork sr))))
           (when (< d lo) (setf lo d))
           (when (> ds hi) (setf hi ds))))))
    (logior lo (ash hi 8))))

(defun wp-count-table-read ()
  (incf (plus-count :table-reads) 1)
  (when *wake-charge-table-reads*
    (incf (wake-count :reads) 1)
    (charge (wake-ledger) :label 1)))

(defun wp-op-row-step-bounds (pwk paim op args r)
  "O(1)-cached (values min-d max-d) for (OP . ARGS) on row R toward PAIM."
  (let* ((kb (pwk-kb pwk)) (oid (op-id op))
         (rk (wp-kind-idx (op-res op))) (gk (paim-goal-kind paim)))
    (when (or (null rk) (null gk) (> oid (kbundle-max-op-id kb)))
      (return-from wp-op-row-step-bounds (values 0 255)))
    (let ((arity (op-arity op))
          (rcache (or (svref (paim-row-op-cache paim) r)
                      (setf (svref (paim-row-op-cache paim) r)
                            (make-array (1+ (kbundle-max-op-id kb)) :initial-element nil)))))
      (cond
        ((= arity 1)
         (let ((vec (svref (kbundle-unary-tab kb) oid)))
           (unless vec (return-from wp-op-row-step-bounds (values 0 255)))
           (let* ((a0 (wp-class-row-label pwk (first args) r))
                  (m0 (length vec)) (idx (min a0 m0))
                  (cvec (or (svref rcache oid)
                            (setf (svref rcache oid)
                                  (make-array (1+ m0) :element-type '(signed-byte 32) :initial-element -1))))
                  (packed (aref (the (simple-array (signed-byte 32) (*)) cvec) idx)))
             (wp-count-table-read)
             (when (< packed 0)
               (let ((dvec (wp-row-step-d pwk paim r))
                     (want (wp-target-row-label pwk paim r)))
                 (setf packed (wp-pack-out-bounds (if (< a0 m0) (svref vec a0) :unseen)
                                                  dvec
                                                  (svref (kbundle-offsets kb) rk)
                                                  (feat-size (svref (kbundle-merged kb) rk))
                                                  want
                                                  (equal (op-res op) (paim-goal-type paim)))
                       (aref cvec idx) packed)))
             (values (logand packed #xFF) (ash packed -8)))))
        ((= arity 2)
         (let ((ak0 (wp-kind-idx (first (op-args op))))
               (ak1 (wp-kind-idx (second (op-args op)))))
           (unless (and ak0 ak1 (svref (kbundle-binary-masks kb) oid))
             (return-from wp-op-row-step-bounds (values 0 255)))
           (let* ((a0 (wp-class-row-label pwk (first args) r))
                  (a1 (wp-class-row-label pwk (second args) r))
                  (m0 (feat-size (svref (kbundle-merged kb) ak0)))
                  (m1 (feat-size (svref (kbundle-merged kb) ak1)))
                  (idx (+ (* (min a0 m0) (1+ m1)) (min a1 m1)))
                  (cvec (or (svref rcache oid)
                            (setf (svref rcache oid)
                                  (make-array (* (1+ m0) (1+ m1))
                                              :element-type '(signed-byte 32) :initial-element -1))))
                  (packed (aref (the (simple-array (signed-byte 32) (*)) cvec) idx)))
             (wp-count-table-read)
             (when (< packed 0)
               (let ((dvec (wp-row-step-d pwk paim r))
                     (want (wp-target-row-label pwk paim r)))
                 (setf packed (wp-pack-out-bounds (wp-binary-merged-outputs kb op ak0 ak1 rk a0 a1)
                                                  dvec
                                                  (svref (kbundle-offsets kb) rk)
                                                  (feat-size (svref (kbundle-merged kb) rk))
                                                  want
                                                  (equal (op-res op) (paim-goal-type paim)))
                       (aref cvec idx) packed)))
             (values (logand packed #xFF) (ash packed -8)))))
        (t (values 0 255))))))

(defun wp-candidate-pre-check-single (pwk pa op args ilev cap n start-row)
  "Zero-consing fast path for WP-CANDIDATE-PRE-CHECK when a bank has one active PAIM."
  (let ((max-need ilev) (any-uncertain nil))
    (declare (type fixnum max-need ilev n start-row))
    (loop for r fixnum from start-row below n
          do (multiple-value-bind (lo hi) (wp-op-row-step-bounds pwk pa op args r)
               (let ((need (min 255 (+ ilev (the fixnum lo))))
                     (worst (+ ilev (the fixnum hi))))
                 (when (> need max-need) (setf max-need need))
                 (when (> worst cap) (setf any-uncertain t))
                 (when (> max-need cap)
                   (return-from wp-candidate-pre-check-single
                     (values nil max-need (1+ r) nil))))))
    (values t ilev n (not any-uncertain))))

(defun wp-candidate-pre-check (pwk op args level start-row for-compare)
  "Short-circuiting row-by-row admissibility check for (OP . ARGS) at LEVEL.
Returns (values admit-p min-need-bound stopped-row guaranteed-awake-p)."
  (let* ((wk (pwk-wk pwk)) (n (wk-n wk)) (bound (wk-bound wk))
         (cap (if for-compare level bound))
         (ilev (round level))
         (paims (pwk-paims pwk)))
    (when (null (cdr paims))
      (let ((pa (car paims)))
        (return-from wp-candidate-pre-check
          (if (and pa (active-p (paim-problem pa))
                   (or (not for-compare) (equal (op-res op) (paim-goal-type pa))))
              (wp-candidate-pre-check-single pwk pa op args ilev cap n start-row)
              (values nil 255 start-row nil)))))
    (let ((live (loop for pa in paims
                      when (and (active-p (paim-problem pa))
                                (or (not for-compare) (equal (op-res op) (paim-goal-type pa))))
                        collect pa)))
      (when (null live)
        (return-from wp-candidate-pre-check (values nil 255 start-row nil)))
      (when (null (cdr live))
        (return-from wp-candidate-pre-check
          (wp-candidate-pre-check-single pwk (car live) op args ilev cap n start-row)))
      (let* ((m (length live))
             (aim-need (if (<= m (length (pwk-scratch-need pwk)))
                           (pwk-scratch-need pwk)
                           (setf (pwk-scratch-need pwk)
                                 (make-array (* 2 m) :element-type 'fixnum :initial-element 0))))
             (any-uncertain nil))
        (dotimes (i m) (setf (aref aim-need i) ilev))
        (loop for r from start-row below n
              do (let ((any-alive nil) (best-need 255))
                   (loop for pa in live for idx from 0
                         do (multiple-value-bind (lo hi) (wp-op-row-step-bounds pwk pa op args r)
                              (let ((need (min 255 (+ ilev lo)))
                                    (worst (+ ilev hi)))
                                (when (> need (aref aim-need idx)) (setf (aref aim-need idx) need))
                                (when (> worst cap) (setf any-uncertain t))
                                (if (<= (aref aim-need idx) cap)
                                    (setf any-alive t)
                                    (when (< (aref aim-need idx) best-need)
                                      (setf best-need (aref aim-need idx)))))))
                   (unless any-alive
                     (return-from wp-candidate-pre-check (values nil best-need (1+ r) nil)))))
        (values t ilev n (not any-uncertain))))))

(defun wp-judge-class-rows (pwk c start-row broken-in)
  "Check class C's concrete labels starting at START-ROW against active PAIMs."
  (let* ((wk (pwk-wk pwk)) (kb (pwk-kb pwk)) (n (wk-n wk))
         (sz (round (cls-size c))) (type (cls-type c)) (ck (wp-kind-idx type))
         (bound (wk-bound wk))
         (live (loop for pa in (pwk-paims pwk) when (active-p (paim-problem pa)) collect pa)))
    (when (or (null ck) (null live))
      (setf (svref (wk-h wk) (cls-id c)) 0)
      (return-from wp-judge-class-rows (values (<= sz bound) 0 n nil)))
    (let* ((m (length live))
           (ock (svref (kbundle-offsets kb) ck))
           (mck (feat-size (svref (kbundle-merged kb) ck)))
           (broken (or broken-in
                       (let ((bv (make-array m :initial-element nil)))
                         (loop for pa in live for i from 0
                               do (unless (equal type (paim-goal-type pa)) (setf (aref bv i) t)))
                         bv)))
           (max-h (or (third (gethash c *pwk-class-next-row*))
                      (make-array m :initial-element 0))))
      (loop for r from start-row below n
            for lab = (wp-class-row-label pwk c r)
            do (let ((any-awake nil) (best-need 255))
                 (loop for pa in live for i from 0
                       do (when (and (paim-goal-kind pa) (< lab mck))
                            (let* ((want (wp-target-row-label pwk pa r))
                                   (mg (feat-size (svref (kbundle-merged kb) (paim-goal-kind pa))))
                                   (dvec (wp-row-step-d pwk pa r))
                                   (d (aref (the (simple-array (unsigned-byte 8) (*)) dvec) (+ ock lab))))
                              (when (and (not (aref broken i)) (< want mg) (/= lab want))
                                (setf (aref broken i) t))
                              (when (> d (aref max-h i)) (setf (aref max-h i) d))))
                          (let ((eff-h (if (aref broken i) (aref max-h i) 0)))
                            (if (<= (+ sz eff-h) bound)
                                (setf any-awake t)
                                (let ((need (min 255 (+ sz (aref max-h i)))))
                                  (when (< need best-need) (setf best-need need))))))
                 (unless any-awake
                   (let ((h-int (max 0 (- best-need sz))))
                     (setf (svref (wk-h wk) (cls-id c)) h-int
                           (gethash c *pwk-class-next-row*) (list (1+ r) broken max-h))
                     (return-from wp-judge-class-rows (values nil h-int (1+ r) broken))))))
      (remhash c *pwk-class-next-row*)
      (let ((min-h (loop for i below m minimize (if (aref broken i) (aref max-h i) 0))))
        (setf (svref (wk-h wk) (cls-id c)) (if (= min-h 255) 0 min-h))
        (values t (svref (wk-h wk) (cls-id c)) n broken)))))

(defun wp-wake-judge (wk c)
  (let ((pwk (pwk-of wk)))
    (unless (or (wk-off wk) (and pwk (not (pwk-started pwk))))
      (let ((id (cls-id c)))
        (setf (wk-h wk) (grow (wk-h wk) id))
        (cond
          ((and *wake-preeval* (pwk-guaranteed pwk))
           (setf (pwk-guaranteed pwk) nil)
           (incf (plus-count :lazy-saved))
           (setf (svref (wk-h wk) id) 0))
          ((not *wake-preeval*)
           (incf (wake-count :judged))
           (dotimes (r (wk-n wk)) (wp-class-row-label pwk c r))
           (multiple-value-bind (awake-p h) (wp-judge-class-rows pwk c 0 nil)
             (setf (svref (wk-h wk) id) h)
             (unless awake-p (put-to-sleep wk c))))
          (t
           (incf (wake-count :judged))
           (unless (nth-value 0 (wp-judge-class-rows pwk c 0 nil))
             (put-to-sleep wk c))))))))

(defun wp-class-admitted-p (pwk c)
  (let* ((wk (pwk-wk pwk))
         (partial (gethash c *pwk-class-next-row*))
         (h (or (svref (wk-h wk) (cls-id c)) 0)))
    (cond
      ((> (+ (cls-size c) h) (wk-bound wk)) nil)
      (partial (nth-value 0 (wp-judge-class-rows pwk c (first partial) (second partial))))
      (t t))))

(defun wp-min-wake-bound (wk pwk)
  "Least finite bound <= 1 + *MAX-SIZE* at which some sleeping class or candidate in WK wakes, or nil."
  (let ((best nil) (limit (1+ (round *max-size*))))
    (dolist (c (wk-queue wk))
      (unless (awake-p wk c)
        (let ((need (+ (round (cls-size c)) (or (svref (wk-h wk) (cls-id c)) 0))))
          (when (and (<= need limit) (or (null best) (< need best)))
            (setf best need)))))
    (when (and pwk (plusp (pwk-sleep-eval-cnt pwk)))
      (loop for b from 0 to (min limit +wp-max-bucket+)
            when (svref (pwk-sleep-evals pwk) b)
              do (when (or (null best) (< b best)) (setf best b))
                 (return)))
    best))

(defun wp-audit (wk)
  "Check store invariant when *WAKE-PREEVAL* is active."
  (let ((pwk (pwk-of wk)))
    (if (or (null pwk) (not *wake-preeval*))
        (funcall (get 'install-wake-plus :orig-audit) wk)
        (let* ((bank (wk-bank wk)) (n (wk-n wk))
               (buffer (make-array n :initial-element nil))
               (sleeping (make-hash-table :test 'equal))
               (missing 0))
          (dotimes (b (1+ +wp-max-bucket+))
            (dolist (entry (svref (pwk-sleep-evals pwk) b))
              (when (> (first entry) (wk-bound wk))
                (setf (gethash (cons (second entry) (third entry)) sleeping) t))))
          (dolist (level (bank-levels bank))
            (when (and (> level 1) (<= level (bank-done bank))
                       (not (and (bank-cursor bank) (= level (cursor-size (bank-cursor bank))))))
              (let ((cursor (make-cursor :size level :ops (copy-list (fix-operators bank)))))
                (loop
                  (multiple-value-bind (op args) (funcall *plain-next-candidate* bank cursor)
                    (unless op (return))
                    (unless (gethash (cons op args) sleeping)
                      (multiple-value-bind (hash any) (apply-op-column op (mapcar #'cls-col args) buffer n)
                        (when any
                          (let ((old (lookup bank buffer (op-res op) hash)))
                            (unless (and old (<= (cls-size old) level))
                              (incf missing)))))))))))
          (incf (wake-count :audit-missing) missing)
          (incf (plus-count :audit-missing) missing)
          missing))))

(defun read-atomic-word-features (path)
  "Read unmerged atomic FEATs from a .words file written by words_bench.lisp."
  (let ((out '()))
    (dolist (form (read-forms path) (nreverse out))
      (let ((kind (getf form :kind)))
        (push (if (getf form :term)
                  (let ((cells (make-hash-table)) (top 0))
                    (loop for (value . label) in (getf form :cells)
                          do (setf (gethash value cells) label top (max top label)))
                    (term-feature kind
                                  (parse-term (getf form :term)
                                              (list (cons 'w (svref *kind-types* (position kind #(:seq :int :bool))))))
                                  cells (1+ top)))
                  (boolean-feature))
              out)))))

;;; --- Upgraded wake.lisp hooks ---

(defun wp-wake-sleeping-evals (wk pwk bank bound max-ev-level)
  (when (plusp (pwk-sleep-eval-cnt pwk))
    (let* ((buckets (pwk-sleep-evals pwk))
           (top-b (if (wk-off wk) +wp-max-bucket+ (wp-bucket-idx bound))))
      (loop for b from 0 to top-b
            for entries = (nreverse (shiftf (svref buckets b) '()))
            do (dolist (entry entries)
                 (decf (pwk-sleep-eval-cnt pwk))
                 (destructuring-bind (need op args level next-row) entry
                   (cond
                     ((wk-off wk)
                      (let ((flev (float level 1d0)))
                        (incf (plus-count :pre-eval-woken))
                        (index-vector bank (op-res op) flev)
                        (setf max-ev-level (max max-ev-level flev))
                        (push (list op args t) (gethash flev (pwk-woken-evals pwk)))))
                     ((<= need bound)
                      (multiple-value-bind (admit new-need stopped guar)
                          (wp-candidate-pre-check pwk op args level next-row nil)
                        (if admit
                            (let ((flev (float level 1d0)))
                              (incf (plus-count :pre-eval-woken))
                              (index-vector bank (op-res op) flev)
                              (setf max-ev-level (max max-ev-level flev))
                              (push (list op args guar) (gethash flev (pwk-woken-evals pwk))))
                            (unless (> new-need (1+ (round *max-size*)))
                              (wp-push-sleep-eval pwk new-need
                                                  (list new-need op args level stopped))))))
                     (t (wp-push-sleep-eval pwk need entry))))))))
  max-ev-level)

(defun wp-wake-sleeping-cmps (wk pwk bound)
  (when (plusp (pwk-sleep-cmp-cnt pwk))
    (let* ((buckets (pwk-sleep-cmps pwk))
           (top-b (if (wk-off wk) +wp-max-bucket+ (wp-bucket-idx bound)))
           (woken '()))
      (loop for b from 0 to top-b
            for entries = (nreverse (shiftf (svref buckets b) '()))
            do (dolist (entry entries)
                 (decf (pwk-sleep-cmp-cnt pwk))
                 (destructuring-bind (eff-need op args level next-row) entry
                   (declare (ignore next-row))
                   (if (or (wk-off wk) (<= eff-need bound))
                       (progn
                         (incf (plus-count :pre-cmp-woken))
                         (push (list op args level) woken))
                       (wp-push-sleep-cmp pwk eff-need entry)))))
      (when woken
        (setf (pwk-woken-cmps pwk) (nconc (pwk-woken-cmps pwk) (nreverse woken)))))))

(defun wp-wake-pass (wk)
  (let ((pwk (pwk-of wk)))
    (if (null pwk)
        (funcall (get 'install-wake-plus :orig-pass) wk)
        (let* ((bank (wk-bank wk)) (marks (make-hash-table :test 'eq))
               (woken 0) (bound (wk-bound wk)))
          (assert (null (wk-catch wk)))
          (maphash (lambda (key vector)
                     (declare (ignore key))
                     (setf (gethash vector marks) (length vector)))
                   (bank-by bank))
          (setf (wk-queue wk)
                (delete-if (lambda (c)
                             (cond ((awake-p wk c) t)
                                   ((or (wk-off wk) (wp-class-admitted-p pwk c))
                                    (remhash c (wk-asleep wk))
                                    (remhash c *pwk-class-next-row*)
                                    (vector-push-extend c (index-vector bank (cls-type c) (cls-size c)))
                                    (incf woken)
                                    t)))
                           (wk-queue wk)))
          (incf (wake-count :woken) woken)
          (let ((max-ev (wp-wake-sleeping-evals wk pwk bank bound (bank-done bank))))
            (wp-wake-sleeping-cmps wk pwk bound)
            (when (or (plusp woken)
                      (not (null (pwk-woken-cmps pwk)))
                      (plusp (hash-table-count (pwk-woken-evals pwk))))
              (when (bank-cursor bank) (incf (wake-count :mid-level)))
              (setf (bank-next bank) nil
                    (wk-catch wk) (make-catch-up :top max-ev :marks marks))
              t))))))

(defun wp-make-skip-hook (wk pwk bank)
  (lambda (op args)
    (cond
      ((wk-off wk) nil)
      ((and *wp-enum-limit* (>= (ledger-total (wake-ledger)) *wp-enum-limit*))
       (setf (pwk-guaranteed pwk) nil)
       nil)
      (t
       (let ((lev (+ (price (op-name op)) (reduce #'+ args :key #'cls-size))))
         (multiple-value-bind (admit need stopped guar)
             (wp-candidate-pre-check pwk op args lev 0 nil)
           (if admit
               (progn (setf (pwk-guaranteed pwk) guar) nil)
               (progn
                 (incf (plus-count :pre-eval-slept))
                 (index-vector bank (op-res op) lev)
                 (unless (and (> lev 4) (> need (1+ (round *max-size*))))
                   (wp-push-sleep-eval pwk need (list need op args lev stopped)))
                 t))))))))

(defun wp-ensure-started (wk pwk)
  "Lazily judge initial leaves of WK's bank on its first actual enumeration or comparison step."
  (when (and pwk (not (pwk-started pwk)))
    (wake-notice wk)
    (unless (pwk-started pwk)
      (setf (pwk-started pwk) t)
      (unless (wk-off wk)
        (let* ((bank (wk-bank wk))
               (classes (coerce (bank-all bank) 'list)))
          (clrhash (bank-by bank))
          (dolist (c classes)
            (vector-push-extend c (index-vector bank (cls-type c) (cls-size c)))
            (wp-wake-judge wk c)))))))

(defun wp-wake-bank (shared p)
  (if (not *wake-knuth*)
      (funcall (get 'install-wake-plus :orig-bank) shared p)
      (let* ((bank (shared-bank shared)) (n (space-n (bank-space bank)))
             (wk (make-wk :bank bank :shared shared :absn *wake-absn* :n n
                          :bound 2d0 :buffer (make-array n :initial-element nil)))
             (pwk (make-pwk :wk wk :kb *wake-kbundle*))
             (old (bank-on-new bank)))
        (setf (gethash bank *wakes*) wk
              (gethash wk *plus-wks*) pwk
              *last-bank* nil)
        (push (make-wake-aim :problem p :goal (problem-type p)) (wk-aims wk))
        (push (wp-make-paim pwk p) (pwk-paims pwk))
        (setf (bank-on-new bank) (lambda (c) (wp-wake-judge wk c) (and old (funcall old c))))
        (when *wake-preeval*
          (setf (bank-skip-candidate bank) (wp-make-skip-hook wk pwk bank)))
        wk)))

(defun wp-wake-notice (wk)
  (let ((pwk (pwk-of wk)))
    (if (null pwk)
        (funcall (get 'install-wake-plus :orig-notice) wk)
        (let ((problems (shared-problems (wk-shared wk))))
          (unless (or (wk-off wk) (eq problems (wk-known wk)))
            (let ((new (remove-if (lambda (p) (member p (wk-known wk))) problems))
                  (bank (wk-bank wk)))
              (setf (wk-known wk) problems)
              (dolist (p new)
                (cond ((find p (wk-aims wk) :key #'wa-problem))
                      ((null (problem-target p))
                       (setf (wk-off wk) t)
                       (incf (wake-count :off))
                       (fill (wk-h wk) 0))
                      (t
                       (push (make-wake-aim :problem p :goal (problem-type p)) (wk-aims wk))
                       (push (wp-make-paim pwk p) (pwk-paims pwk))
                       (when (pwk-started pwk)
                         (loop for c across (bank-all bank)
                               when (not (awake-p wk c))
                                 do (remhash c *pwk-class-next-row*)
                                    (setf (svref (wk-h wk) (cls-id c)) nil))))))
              (and (pwk-started pwk)
                   (or (wk-queue wk) (plusp (pwk-sleep-eval-cnt pwk)) (plusp (pwk-sleep-cmp-cnt pwk)))
                   (null (wk-catch wk))
                   (wake-pass wk))))))))

(defun wp-catch-up-next (wk cu)
  (let ((pwk (pwk-of wk)))
    (if (or (null pwk) (not *wake-preeval*))
        (funcall (get 'install-wake-plus :orig-catch-up-next) wk cu)
        (let ((bank (wk-bank wk)))
          (loop
            (when (pwk-woken-cmps pwk)
              (destructuring-bind (op args level) (pop (pwk-woken-cmps pwk))
                (return (values op args level :compare))))
            (destructuring-bind (&optional kind level part below goals) (cu-stage cu)
              (cond
                ((and (eq kind :store) (gethash (float level 1d0) (pwk-woken-evals pwk)))
                 (let* ((flev (float level 1d0))
                        (entry (pop (gethash flev (pwk-woken-evals pwk)))))
                   (when (null (gethash flev (pwk-woken-evals pwk)))
                     (remhash flev (pwk-woken-evals pwk)))
                   (setf (pwk-guaranteed pwk) (third entry))
                   (return (values (first entry) (second entry) flev :store))))
                ((cu-cursor cu)
                 (multiple-value-bind (op args) (funcall *plain-next-candidate* bank (cu-cursor cu))
                   (cond ((null op) (setf (cu-cursor cu) nil))
                         ((and (eq kind :store) (bank-skip-candidate bank)
                               (funcall (bank-skip-candidate bank) op args))
                          (incf (bank-pruned bank)))
                         ((and *wake-pre-compare* (eq kind :compare) (not (wk-off wk)))
                          (multiple-value-bind (admit need stopped)
                              (wp-candidate-pre-check pwk op args level 0 t)
                              (if admit
                                  (return (values op args level :compare))
                                  (progn
                                    (incf (plus-count :pre-cmp-slept))
                                    (let ((eff-need (min need (+ (round level) 2))))
                                      (when (<= eff-need (round *max-size*))
                                        (wp-push-sleep-cmp pwk eff-need
                                                           (list eff-need op args level stopped))))))))
                         (t (return (values op args level kind))))))
                ((cu-splits cu)
                 (let* ((split (pop (cu-splits cu))) (op (cu-op cu))
                        (vectors (map 'simple-vector (lambda (type size) (classes bank type size))
                                      (op-args op) split)))
                   (unless (or (some (lambda (v) (zerop (length v))) vectors)
                               (and part (not (eq (eq part :with) (and (member below split :test #'=) t)))))
                     (let ((blocks (delta-blocks vectors (cu-marks cu))))
                       (when blocks
                         (setf (cu-cursor cu) (make-cursor :size level :op op :blocks blocks)))))))
                ((cu-ops cu)
                 (let ((op (pop (cu-ops cu))))
                   (cond ((and (eq kind :store) (bank-skip-op bank) (funcall (bank-skip-op bank) op level))
                          (incf (bank-skipped bank)))
                         ((or (eq kind :store) (member (op-res op) goals :test #'equal))
                          (setf (cu-op cu) op
                                (cu-splits cu) (level-splits (bank-levels bank)
                                                             (- level (price (op-name op)))
                                                             (op-arity op)))))))
                ((cu-stages cu)
                 (setf (cu-stage cu) (pop (cu-stages cu))
                       (cu-ops cu) (copy-list (fix-operators bank))))
                (t (let ((next (if (cu-level cu)
                                   (least-cost-above bank (cu-level cu) (bank-levels bank))
                                   (first (bank-levels bank)))))
                     (when (or (null next) (> next (cu-top cu))) (return nil))
                     (setf (cu-level cu) (float next 1d0)
                           (cu-stages cu) (catch-up-stages wk next)))))))))))

(defun wp-wake-next-candidate (bank cursor)
  (let* ((wk (and (not (eq cursor (bank-cursor bank))) (wake-of bank)))
         (pwk (and wk (pwk-of wk))))
    (when (and pwk (not (cursor-every cursor)))
      (wp-ensure-started wk pwk))
    (if (or (null pwk) (not *wake-pre-compare*) (cursor-every cursor))
        (funcall (get 'install-wake-plus :orig-next-candidate) bank cursor)
        (let ((ledger (wake-ledger)))
          (loop
            (when (wk-catch wk)
              (let ((result (wake-catch-up wk ledger (or *step-end* most-positive-fixnum))))
                (unless (eq result :done)
                  (incf (wake-count :pauses))
                  (when *step-end* (throw 'wake-step :working)))))
            (unless (or (wk-catch wk) (wake-notice wk) (wake-raise wk (cursor-size cursor)))
              (return)))
          (unless (eq cursor *last-cursor*)
            (setf *last-cursor* cursor)
            (let ((aim (find *stepping* (wk-aims wk) :key #'wa-problem)))
              (when (and aim (> (cursor-size cursor) (wa-seen aim)))
                (setf (wa-seen aim) (cursor-size cursor)))))
          (loop
            (when (and *step-end* (>= (ledger-total ledger) *step-end*))
              (incf (wake-count :pauses))
              (throw 'wake-step :working))
            (multiple-value-bind (op args place) (funcall *plain-next-candidate* bank cursor)
              (cond
                ((null op) (return nil))
                ((wk-off wk) (return (values op args place)))
                (t
                 (multiple-value-bind (admit need stopped)
                     (wp-candidate-pre-check pwk op args (cursor-size cursor) 0 t)
                   (if admit
                       (return (values op args place))
                       (progn
                         (incf (plus-count :pre-cmp-slept))
                         (let ((eff-need (min need (+ (round (cursor-size cursor)) 2))))
                           (when (<= eff-need (round *max-size*))
                             (wp-push-sleep-cmp pwk eff-need
                                                (list eff-need op args (cursor-size cursor) stopped)))))))))))))))

(defun install-wake-plus ()
  "Upgrade wake.lisp functions in-place when *WAKE-KNUTH* is set."
  (unless (get 'install-wake-plus :installed)
    (setf (get 'install-wake-plus :installed) t
          (get 'install-wake-plus :orig-pass) (fdefinition 'wake-pass)
          (get 'install-wake-plus :orig-bank) (fdefinition 'wake-bank)
          (get 'install-wake-plus :orig-notice) (fdefinition 'wake-notice)
          (get 'install-wake-plus :orig-catch-up-next) (fdefinition 'catch-up-next)
          (get 'install-wake-plus :orig-enumerate) (fdefinition 'wake-enumerate)
          (get 'install-wake-plus :orig-next-candidate) (fdefinition 'wake-next-candidate)
          (get 'install-wake-plus :orig-next-level) (fdefinition 'next-level)
          (get 'install-wake-plus :orig-solve-task) (fdefinition 'solve-task)
          (get 'install-wake-plus :orig-audit) (fdefinition 'wake-audit)))
  (setf (fdefinition 'solve-task)
        (lambda (task &rest keys)
          (clrhash *wp-dp-cache*)
          (clrhash *plus-wks*)
          (clrhash *pwk-class-next-row*)
          (clrhash *wakes*)
          (setf *last-bank* nil *last-wk* nil *last-cursor* nil)
          (apply (get 'install-wake-plus :orig-solve-task) task keys))
        (fdefinition 'class-h)
        (lambda (wk c)
          (let ((h (wk-h wk)) (id (cls-id c)))
            (or (and (< id (length h)) (svref h id)) 0)))
        (fdefinition 'wake-audit) #'wp-audit
        (fdefinition 'wake-pass) #'wp-wake-pass
        (fdefinition 'wake-bank) #'wp-wake-bank
        (fdefinition 'wake-notice) #'wp-wake-notice
        (fdefinition 'catch-up-next) #'wp-catch-up-next
        (fdefinition 'wake-next-candidate) #'wp-wake-next-candidate
        (fdefinition 'next-candidate) #'wp-wake-next-candidate
        (fdefinition 'wake-enumerate)
        (lambda (bank max-size ledger budget)
          (let* ((wk (and *wake-knuth* (wake-of bank)))
                 (pwk (and wk (pwk-of wk)))
                 (*wp-enum-limit* (+ (ledger-total ledger) budget)))
            (when pwk (wp-ensure-started wk pwk))
            (funcall (get 'install-wake-plus :orig-enumerate) bank max-size ledger budget)))
        (fdefinition 'enumerate) (fdefinition 'wake-enumerate)
        (fdefinition 'next-level)
        (lambda (bank)
          (or (funcall (get 'install-wake-plus :orig-next-level) bank)
              (let* ((wk (and *wake-knuth* (wake-of bank)))
                     (pwk (and wk (not (wk-off wk)) (pwk-of wk))))
                (when (and wk (wp-min-wake-bound wk pwk))
                  (float (1+ (round (bank-done bank))) 1d0)))))))

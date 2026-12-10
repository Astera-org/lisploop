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
  "Label value vector COL under atomic features AF-LIST; return (values acols mcol tuples feat)."
  (let* ((acols (mapcar (lambda (f) (funcall (feat-fn f) col)) af-list))
         (tuple->id (make-hash-table :test 'equal))
         (id->tuple (make-array 64 :adjustable t :fill-pointer 0))
         (mcol (make-labels (length col)))
         (ktype (svref #(:seq :int :bool) k)))
    (dotimes (i (length col))
      (let ((key (mapcar (lambda (ac) (aref ac i)) acols)))
        (unless (some (lambda (a f) (>= a (feat-size f))) key af-list)
          (let ((id (or (gethash key tuple->id)
                        (let ((nid (hash-table-count tuple->id)))
                          (vector-push-extend (coerce key 'simple-vector) id->tuple)
                          (setf (gethash key tuple->id) nid)))))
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
                                 (let ((id (gethash (mapcar (lambda (ac) (aref ac r)) each) tuple->id)))
                                   (when id (setf (aref out r) id))))))))))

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
        (dotimes (k 3)
          (multiple-value-bind (acols mcol tuples feat)
              (wp-build-merged-kind k (coerce (reverse (svref lists k)) 'simple-vector) (svref atoms k))
            (setf (svref atom-cols k) acols
                  (svref merged-cols k) mcol
                  (svref state-atoms k) tuples
                  (svref merged k) feat)))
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
          (make-kbundle :name name :atoms atoms :merged merged :state-atoms state-atoms
                        :offsets (vector 0 m0 (+ m0 m1)) :total (+ m0 m1 m2) :max-op-id max-id
                        :unary-tab utab :binary-masks bmasks :binary-cache bcache
                        :unary-edges (nreverse uedges) :binary-edges (nreverse bedges)))))))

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

;;; --- Per-row Knuth (1977) forward-backward hypergraph DP ---

(defun wp-relax-outs (outs mrk ork cost g min-k rk)
  (let ((changed nil))
    (flet ((one (sr)
             (let ((u (+ ork sr)))
               (when (< cost (aref g u))
                 (setf (aref g u) cost changed t)
                 (when (< cost (aref min-k rk)) (setf (aref min-k rk) cost))))))
      (if (or (eq outs :unseen) (eq outs :all))
          (dotimes (sr mrk) (one sr))
          (dolist (sr outs) (one sr))))
    changed))

(defun wp-forward-costs (kb op-present leaf-states)
  "Forward Knuth DP up to cost 13 from row LEAF-STATES. Returns (values g min-k)."
  (let* ((tot (kbundle-total kb))
         (off (kbundle-offsets kb))
         (merged (kbundle-merged kb))
         (g (make-array tot :element-type '(unsigned-byte 8) :initial-element 255))
         (min-k (make-array 3 :element-type '(unsigned-byte 8) :initial-element 255)))
    (dolist (ls leaf-states)
      (destructuring-bind (k st . sz) ls
        (let ((mk (feat-size (svref merged k))) (ok (svref off k)))
          (setf (aref min-k k) (min (aref min-k k) sz))
          (if (< st mk)
              (setf (aref g (+ ok st)) (min (aref g (+ ok st)) sz))
              (dotimes (s mk) (setf (aref g (+ ok s)) (min (aref g (+ ok s)) sz)))))))
    (loop
      (let ((changed nil))
        (dolist (ue (kbundle-unary-edges kb))
          (destructuring-bind (op pr ak rk vec) ue
            (when (= 1 (sbit op-present (op-id op)))
              (let ((mak (feat-size (svref merged ak)))
                    (mrk (feat-size (svref merged rk)))
                    (oak (svref off ak)) (ork (svref off rk)))
                (dotimes (s0 mak)
                  (let ((c (+ pr (aref g (+ oak s0)))))
                    (when (< c 14)
                      (when (wp-relax-outs (svref vec s0) mrk ork c g min-k rk)
                        (setf changed t)))))))))
        (dolist (be (kbundle-binary-edges kb))
          (destructuring-bind (op pr ak0 ak1 rk is-try) be
            (declare (ignore is-try))
            (when (and (= 1 (sbit op-present (op-id op)))
                       (< (aref min-k ak0) 14) (< (aref min-k ak1) 14))
              (let ((m0 (feat-size (svref merged ak0)))
                    (m1 (feat-size (svref merged ak1)))
                    (mrk (feat-size (svref merged rk)))
                    (o0 (svref off ak0)) (o1 (svref off ak1)) (ork (svref off rk)))
                (dotimes (s0 m0)
                  (let ((g0 (aref g (+ o0 s0))))
                    (when (< (+ pr g0 (aref min-k ak1)) 14)
                      (dotimes (s1 m1)
                        (let ((c (+ pr g0 (aref g (+ o1 s1)))))
                          (when (< c 14)
                            (when (wp-relax-outs (wp-binary-merged-outputs kb op ak0 ak1 rk s0 s1)
                                                 mrk ork c g min-k rk)
                              (setf changed t))))))))))))
        (unless changed (return (values g min-k)))))))

(defun wp-add-out-edges (w u outs mrk ork cost)
  (let ((c (min 254 cost)))
    (if (or (eq outs :unseen) (eq outs :all))
        (dotimes (sr mrk)
          (let ((v (+ ork sr))) (when (< c (aref w u v)) (setf (aref w u v) c))))
        (dolist (sr outs)
          (let ((v (+ ork sr))) (when (< c (aref w u v)) (setf (aref w u v) c)))))))

(defun wp-backward-weights (kb op-present g min-k goal-kind)
  "Build backward transition cost matrix W weighted by partner forward costs G."
  (let* ((tot (kbundle-total kb))
         (off (kbundle-offsets kb))
         (merged (kbundle-merged kb))
         (w (make-array (list tot tot) :element-type '(unsigned-byte 8) :initial-element 255))
         (mg (feat-size (svref merged goal-kind)))
         (og (svref off goal-kind)))
    (dolist (ue (kbundle-unary-edges kb))
      (destructuring-bind (op pr ak rk vec) ue
        (when (= 1 (sbit op-present (op-id op)))
          (let ((mak (feat-size (svref merged ak))) (mrk (feat-size (svref merged rk)))
                (oak (svref off ak)) (ork (svref off rk)))
            (dotimes (s0 mak)
              (wp-add-out-edges w (+ oak s0) (svref vec s0) mrk ork pr))))))
    (dolist (be (kbundle-binary-edges kb))
      (destructuring-bind (op pr ak0 ak1 rk is-try) be
        (when (= 1 (sbit op-present (op-id op)))
          (let ((m0 (feat-size (svref merged ak0))) (m1 (feat-size (svref merged ak1)))
                (mrk (feat-size (svref merged rk)))
                (o0 (svref off ak0)) (o1 (svref off ak1)) (ork (svref off rk)))
            (when (< (aref min-k ak1) 255)
              (dotimes (s1 m1)
                (let ((g1 (aref g (+ o1 s1))))
                  (when (< g1 255)
                    (dotimes (s0 m0)
                      (wp-add-out-edges w (+ o0 s0)
                                        (wp-binary-merged-outputs kb op ak0 ak1 rk s0 s1)
                                        mrk ork (+ pr g1)))))))
            (when (and (not is-try) (< (aref min-k ak0) 255))
              (dotimes (s0 m0)
                (let ((g0 (aref g (+ o0 s0))))
                  (when (< g0 255)
                    (dotimes (s1 m1)
                      (wp-add-out-edges w (+ o1 s1)
                                        (wp-binary-merged-outputs kb op ak0 ak1 rk s0 s1)
                                        mrk ork (+ pr g0)))))))))))
    ;; Conditional (find-split) meta-edges with true min-k(:bool)
    (let ((g-goal (aref min-k goal-kind)) (g-bool (aref min-k 2)))
      (when (< g-goal 255)
        (let ((fg (+ (round (price 'if)) (* 2 g-goal)))
              (fb (and (< g-bool 255) (+ (round (price 'if)) g-bool g-goal)))
              (ob (svref off 2)) (mb (feat-size (svref merged 2))))
          (dotimes (sb mb) (wp-add-out-edges w (+ ob sb) :all mg og fg))
          (when fb (dotimes (s0 mg) (wp-add-out-edges w (+ og s0) :all mg og fb))))))
    ;; Integer decode meta-edge: residual-proposals ((+ m c) / (* m c)) on :int problems
    (when (and *use-decode* (= goal-kind 1) (member '+ *grammar*))
      (let ((dc (1+ (round (price '+)))))
        (dotimes (s0 mg) (wp-add-out-edges w (+ og s0) :all mg og dc))))
    w))

(defun wp-step-dijkstra (w tot og mg target-state)
  "Backward Dijkstra on W to TARGET-STATE, returning >=1-step distance vector."
  (let ((dist (make-array tot :element-type '(unsigned-byte 8) :initial-element 255))
        (done (make-array tot :element-type 'bit :initial-element 0))
        (step-out (make-array tot :element-type '(unsigned-byte 8) :initial-element 255)))
    (if (< target-state mg)
        (setf (aref dist (+ og target-state)) 0)
        (dotimes (sr mg) (setf (aref dist (+ og sr)) 0)))
    (loop
      (let ((best nil) (best-d 255))
        (dotimes (v tot)
          (when (and (zerop (aref done v)) (< (aref dist v) best-d))
            (setf best v best-d (aref dist v))))
        (unless best (return))
        (setf (aref done best) 1)
        (dotimes (u tot)
          (let ((st (aref w u best)))
            (when (and (< st 255) (zerop (aref done u)) (< (+ best-d st) (aref dist u)))
              (setf (aref dist u) (+ best-d st)))))))
    (dotimes (u tot step-out)
      (let ((best 255))
        (dotimes (x tot)
          (let ((st (aref w u x)) (dx (aref dist x)))
            (when (and (< st 255) (< dx 255) (< (+ st dx) best))
              (setf best (+ st dx)))))
        (setf (aref step-out u) best)))))

(defun kbundle-row-step-distances (kb bank-ops leaf-states goal-kind target-state)
  "Per-node >=1-step backward distance vector (length TOTAL) on one row."
  (let ((op-present (make-array (1+ (kbundle-max-op-id kb)) :element-type 'bit :initial-element 0)))
    (dolist (op bank-ops)
      (when (<= (op-id op) (kbundle-max-op-id kb))
        (setf (sbit op-present (op-id op)) 1)))
    (multiple-value-bind (g min-k) (wp-forward-costs kb op-present leaf-states)
      (let ((w (wp-backward-weights kb op-present g min-k goal-kind)))
        (wp-step-dijkstra w (kbundle-total kb)
                          (svref (kbundle-offsets kb) goal-kind)
                          (feat-size (svref (kbundle-merged kb) goal-kind))
                          target-state)))))

;;; --- Per-bank state and lazy row / verb-table evaluation ---

(defconstant +wp-uncomputed+ 65534)

(defstruct pwk
  wk
  kb
  (row-labs (make-array 256 :initial-element nil))
  (paims '())
  (sleep-evals '())
  (sleep-cmps '())
  (woken-evals (make-hash-table :test 'eql))
  (woken-cmps '())
  (guaranteed nil))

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
      (aref (funcall (feat-fn (svref (kbundle-merged kb) kind)) (vector cell)) 0)))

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

(defun wp-row-leaves (kb base-classes lates r)
  (let ((leaves '()))
    (dolist (c base-classes)
      (let ((ck (wp-kind-idx (cls-type c))))
        (when ck
          (push (cons ck (cons (wp-eval-merged-cell kb ck (svref (cls-col c) r))
                               (round (cls-size c))))
                leaves))))
    (dolist (late lates leaves)
      (destructuring-bind (at term col) late
        (let ((ck (wp-kind-idx (term-type term))))
          (when ck
            (push (cons ck (cons (wp-eval-merged-cell kb ck (svref col r)) (ceiling at)))
                  leaves)))))))

(defun wp-make-paim (pwk p)
  "Build PAIM for problem P on PWK's bank."
  (let* ((wk (pwk-wk pwk)) (bank (wk-bank wk)) (kb (pwk-kb pwk))
         (n (wk-n wk)) (goal (problem-type p)) (gk (wp-kind-idx goal))
         (mfeat (and gk (svref (kbundle-merged kb) gk)))
         (*word-vm-cells* 0)
         (tlabs (and mfeat (funcall (feat-fn mfeat) (problem-target p))))
         (ops (fix-operators bank))
         (row-d (make-array n))
         (row-cache (make-array n :initial-element nil)))
    (when (and mfeat (plusp (feat-reads mfeat)))
      (let ((r (if (and *strict-word-cost* (plusp *word-vm-cells*))
                   *word-vm-cells*
                   (* n (feat-reads mfeat)))))
        (incf (wake-count :reads) r)
        (charge (wake-ledger) :label r)))
    (when gk
      (let ((base (loop for c across (bank-all bank) when (<= (cls-size c) 1.5d0) collect c))
            (lates (bank-late-leaves bank)))
        (dotimes (r n)
          (setf (svref row-d r)
                (kbundle-row-step-distances kb ops (wp-row-leaves kb base lates r) gk (aref tlabs r))
                (svref row-cache r)
                (make-array (1+ (kbundle-max-op-id kb)) :initial-element nil)))))
    (make-paim :problem p :goal-type goal :goal-kind gk
               :target-labs tlabs :row-step-d row-d :row-op-cache row-cache)))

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
          (rcache (svref (paim-row-op-cache paim) r)))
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
               (setf packed (wp-pack-out-bounds (if (< a0 m0) (svref vec a0) :unseen)
                                                (svref (paim-row-step-d paim) r)
                                                (svref (kbundle-offsets kb) rk)
                                                (feat-size (svref (kbundle-merged kb) rk))
                                                (aref (paim-target-labs paim) r)
                                                (equal (op-res op) (paim-goal-type paim)))
                     (aref cvec idx) packed))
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
               (setf packed (wp-pack-out-bounds (wp-binary-merged-outputs kb op ak0 ak1 rk a0 a1)
                                                (svref (paim-row-step-d paim) r)
                                                (svref (kbundle-offsets kb) rk)
                                                (feat-size (svref (kbundle-merged kb) rk))
                                                (aref (paim-target-labs paim) r)
                                                (equal (op-res op) (paim-goal-type paim)))
                     (aref cvec idx) packed))
             (values (logand packed #xFF) (ash packed -8)))))
        (t (values 0 255))))))

(defun wp-candidate-pre-check (pwk op args level start-row for-compare)
  "Short-circuiting row-by-row admissibility check for (OP . ARGS) at LEVEL.
Returns (values admit-p min-need-bound stopped-row guaranteed-awake-p)."
  (let* ((wk (pwk-wk pwk)) (n (wk-n wk)) (bound (wk-bound wk))
         (cap (if for-compare level bound))
         (live (loop for pa in (pwk-paims pwk)
                     when (and (active-p (paim-problem pa))
                               (or (not for-compare) (equal (op-res op) (paim-goal-type pa))))
                       collect pa)))
    (when (null live)
      (return-from wp-candidate-pre-check (values nil 255 start-row nil)))
    (let ((aim-need (make-array (length live) :initial-element (round level)))
          (any-uncertain nil))
      (loop for r from start-row below n
            do (let ((any-alive nil) (best-need 255))
                 (loop for pa in live for idx from 0
                       do (multiple-value-bind (lo hi) (wp-op-row-step-bounds pwk pa op args r)
                            (let ((need (min 255 (+ (round level) lo)))
                                  (worst (+ (round level) hi)))
                              (when (> need (aref aim-need idx)) (setf (aref aim-need idx) need))
                              (when (> worst cap) (setf any-uncertain t))
                              (if (<= (aref aim-need idx) cap)
                                  (setf any-alive t)
                                  (when (< (aref aim-need idx) best-need)
                                    (setf best-need (aref aim-need idx)))))))
                 (unless any-alive
                   (return-from wp-candidate-pre-check (values nil best-need (1+ r) nil)))))
      (values t (round level) n (not any-uncertain)))))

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
                            (let* ((want (aref (paim-target-labs pa) r))
                                   (mg (feat-size (svref (kbundle-merged kb) (paim-goal-kind pa))))
                                   (dvec (svref (paim-row-step-d pa) r))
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
  (unless (wk-off wk)
    (let* ((pwk (pwk-of wk)) (id (cls-id c)))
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
           (put-to-sleep wk c)))))))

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
    (when pwk
      (dolist (entry (pwk-sleep-evals pwk))
        (let ((need (first entry)))
          (when (and (<= need limit) (or (null best) (< need best)))
            (setf best need)))))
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
          (dolist (entry (pwk-sleep-evals pwk))
            (when (> (first entry) (wk-bound wk))
              (setf (gethash (cons (second entry) (third entry)) sleeping) t)))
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
  (when (pwk-sleep-evals pwk)
    (let ((still '()))
      (dolist (entry (pwk-sleep-evals pwk))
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
                   (push (list new-need op args level stopped) still))))
            (t (push entry still)))))
      (setf (pwk-sleep-evals pwk) (nreverse still))))
  max-ev-level)

(defun wp-wake-sleeping-cmps (wk pwk bound)
  (when (pwk-sleep-cmps pwk)
    (let ((still '()))
      (dolist (entry (pwk-sleep-cmps pwk))
        (destructuring-bind (need op args level next-row) entry
          (declare (ignore next-row))
          (if (or (wk-off wk) (<= (min need (+ (round level) 2)) bound))
              (progn
                (incf (plus-count :pre-cmp-woken))
                (push (list op args level) (pwk-woken-cmps pwk)))
              (push entry still))))
      (setf (pwk-sleep-cmps pwk) (nreverse still)
            (pwk-woken-cmps pwk) (nreverse (pwk-woken-cmps pwk))))))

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
                   (push (list need op args lev stopped) (pwk-sleep-evals pwk)))
                 t))))))))

(defun wp-wake-bank (shared p)
  (if (not *wake-knuth*)
      (funcall (get 'install-wake-plus :orig-bank) shared p)
      (let* ((bank (shared-bank shared)) (n (space-n (bank-space bank)))
             (wk (make-wk :bank bank :shared shared :absn *wake-absn* :n n
                          :buffer (make-array n :initial-element nil)))
             (pwk (make-pwk :wk wk :kb *wake-kbundle*))
             (old (bank-on-new bank)))
        (setf (gethash bank *wakes*) wk
              (gethash wk *plus-wks*) pwk
              *last-bank* nil)
        (push (make-wake-aim :problem p :goal (problem-type p)) (wk-aims wk))
        (push (wp-make-paim pwk p) (pwk-paims pwk))
        (let ((classes (coerce (bank-all bank) 'list)))
          (clrhash (bank-by bank))
          (dolist (c classes)
            (vector-push-extend c (index-vector bank (cls-type c) (cls-size c)))
            (wp-wake-judge wk c)))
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
                       (loop for c across (bank-all bank)
                             when (not (awake-p wk c))
                               do (remhash c *pwk-class-next-row*)
                                  (setf (svref (wk-h wk) (cls-id c)) nil)))))
              (and (or (wk-queue wk) (pwk-sleep-evals pwk) (pwk-sleep-cmps pwk))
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
                                    (when (<= (min need (+ (round level) 2)) (round *max-size*))
                                      (push (list need op args level stopped) (pwk-sleep-cmps pwk)))))))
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
                         (when (<= (min need (+ (round (cursor-size cursor)) 2)) (round *max-size*))
                           (push (list need op args (cursor-size cursor) stopped)
                                 (pwk-sleep-cmps pwk))))))))))))))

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
          (clrhash *plus-wks*)
          (clrhash *pwk-class-next-row*)
          (clrhash *wakes*)
          (setf *last-bank* nil *last-wk* nil *last-cursor* nil)
          (apply (get 'install-wake-plus :orig-solve-task) task keys))
        (fdefinition 'wake-audit) #'wp-audit
        (fdefinition 'wake-pass) #'wp-wake-pass
        (fdefinition 'wake-bank) #'wp-wake-bank
        (fdefinition 'wake-notice) #'wp-wake-notice
        (fdefinition 'catch-up-next) #'wp-catch-up-next
        (fdefinition 'wake-next-candidate) #'wp-wake-next-candidate
        (fdefinition 'wake-enumerate)
        (lambda (bank max-size ledger budget)
          (let ((*wp-enum-limit* (+ (ledger-total ledger) budget)))
            (funcall (get 'install-wake-plus :orig-enumerate) bank max-size ledger budget)))
        (fdefinition 'next-level)
        (lambda (bank)
          (or (funcall (get 'install-wake-plus :orig-next-level) bank)
              (let* ((wk (and *wake-knuth* (wake-of bank)))
                     (pwk (and wk (not (wk-off wk)) (pwk-of wk))))
                (when (and wk (wp-min-wake-bound wk pwk))
                  (float (1+ (round (bank-done bank))) 1d0)))))))

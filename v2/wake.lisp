(in-package #:lisploop2)

;;; Multi-step Knuth wake-sleep store over learned vocabulary words
;;; (docs/plan_v2c.md §§6.4-6.5 & 7.2; docs/multistep_reach.md §10;
;;;  docs/coarsening_physics_and_biology.md §4.5 Steps 4a, 4b, 4c).
;;;
;;; Stage 4 extensions (§4.5):
;;;   - Step 4a: Dynamic type-slot vector VB-TYPES indexed from active operators (with lazy bank
;;;     extension via KW-VBUNDLE-FOR-BANK), attaching wake only when KW-NONDEGENERATE-VBUNDLE-P holds.
;;;   - Step 4b: Bitmask TARGET-MASK seeding in KW-BACKWARD-DP, shared-bank per-aim mask union in
;;;     KW-NOTICE (replacing KWS-OFF = T blackouts), and unary preimage pullbacks for AGGREGATE.
;;;   - Step 4c: Compact 12-bank Knuth replay word chooser (KW-CHOOSE-REPLAY-WORDS) selecting
;;;     loss-0 merged word tuples minimizing kept_cells + metered_word_cells in < 2.0 s.

(defvar *use-replay-words* t
  "Compatibility switch for admitting VM-metered 1-pass scalar *LIBRARY* summaries into word selection.")

(defparameter *word-constants* '((:int 0 1 2)))
(defconstant +any-label+ #xFFFF)
(declaim (ftype function candidate-words))

(defun word-entry-for-type (word type)
  (let ((hit (assoc type (append (word-by-type word)
                                 (list (list* (seq-of :int) (word-seq-term word) (word-seq-cells word))
                                       (list* :int (word-int-term word) (word-int-cells word))))
                    :test #'equal)))
    (values (second hit) (cddr hit))))

(defstruct aim types free masks)

(defun probeable-vocab-type-p (type)
  (case (type-kind type)
    ((:int :bool :gf) t)
    (:seq (probeable-vocab-type-p (second type)))
    (:tuple (every #'probeable-vocab-type-p (rest type)))))

(defun library-vocab-types (names &optional extra-types include-bool-args)
  (let* ((defs (loop for nm in names append (remove-if-not #'in-scope-p (gethash nm (kernel-opdefs *kernel*)))))
         (seeds (loop for nm in names
                      for e = (gethash nm (kernel-library-entries *kernel*))
                      when e append (entry-seed-types e)))
         (arg-tps (mapcar #'default-vocab-type (loop for d in defs append (opdef-args d))))
         (res-tps (mapcar #'default-vocab-type
                          (append (mapcar #'opdef-res defs) seeds (remove nil extra-types))))
         (raw (append (if include-bool-args arg-tps (remove :bool arg-tps)) (remove :bool res-tps))))
    (remove-duplicates (append (list (seq-of :int) :int) (remove-if #'fn-type-p raw))
                       :test #'equal :from-end t)))

(defun cell-label-key (cell) (if (status-p cell) :no-value cell))

(defun grouping (column)
  (let ((ids (make-hash-table)) (out (make-array (length column))))
    (dotimes (i (length column) (values out (hash-table-count ids) ids))
      (let ((key (cell-label-key (svref column i))))
        (setf (svref out i) (or (gethash key ids) (setf (gethash key ids) (hash-table-count ids))))))))

(defun map-set-bits (mask fn)
  (dotimes (b (integer-length mask))
    (if (logbitp b mask) (funcall fn b))))

(defun column-signature (vocabulary column type)
  (let* ((n (length column)) (words (vocabulary-words vocabulary))
         (out (make-array (* n (length words)) :initial-element +other+)) (work 0))
    (unless (some (lambda (w) (nth-value 0 (word-entry-for-type w type))) words)
      (return-from column-signature (values out 0)))
    (let ((space (make-space n)) (memo (make-hash-table :test 'eq)) (leaves (list (cons 'w column))))
      (loop for word in words for j from 0 do
        (multiple-value-bind (term cells) (word-entry-for-type word type)
          (when term
            (multiple-value-bind (vals s) (term-column term space leaves memo)
              (loop for r below n unless (status-p (svref column r))
                    do (setf (svref out (+ (* j n) r)) (gethash (cell-label-key (svref vals r)) cells +other+)))
              (incf work (+ s n)))))))
    (values out work)))

(defun value-label (word value &optional type)
  (let ((tp (or type
                (typecase value
                  (simple-vector (seq-of :int))
                  (integer :int)
                  (t (first (find-if (lambda (e) (value-of-type-p value (first e)))
                                     (word-by-type word))))))))
    (multiple-value-bind (term cells) (word-entry-for-type word tp)
      (if (null term)
          (values +other+ 0)
          (multiple-value-bind (v work) (run-term term (list (cons 'w value)) :fuel 10000)
            (values (gethash (cell-label-key v) cells +other+) work))))))

(defvar *build-verb-tables-fn* nil)

(defvar *wake-extensions* nil
  "The extensions of a VBUNDLE made for the banks of the task in hand (KW-VBUNDLE-FOR-BANK), or
nil outside a task. SOLVE-TASK binds a fresh table, so what a task is charged for an extension
does not depend on which tasks were solved before it. At 2e896cd the table was a slot of the
bundle: the first task to need an extension paid for it and every later task had it for nothing
(weekend-second-audit.md section 9.2 on branch weekend-astra).")

(defconstant +kw-wild+ 65535)
(defconstant +kw-uncomputed+ 65534)
(defconstant +kw-max-bucket+ 17)

(defstruct (vbundle (:conc-name vb-))
  types         ; #((:seq :int) :int :bool ...): dynamically indexed concrete types (§4.5 Step 4a)
  words         ; learned WORD list from BUILD-VOCABULARY
  library       ; library operator names VBUNDLE was built for
  pools         ; per-type sample vectors retained for dynamic bank-type extension
  atoms         ; #(type0-words type1-words (:bool) ...): deduplicated WORDs per type slot
  merged-sizes  ; #(m0 m1 m2 ...)
  full-masks    ; #(2^m0-1 2^m1-1 2^m2-1 ...)
  tuple-ids     ; #(ht0 ht1 ht2 ...): fixnum-packed atomic tuple -> merged state id
  offsets       ; #(0 m0 m0+m1 ...)
  total         ; sum of merged-sizes
  max-op-id     ; largest op-id indexed
  unary-tab     ; simple-vector by op-id -> nil or forward output bitmasks
  unary-bvec    ; simple-vector by op-id -> nil or backward preimage bitmasks (§4.5 Step 4b)
  unary-seen    ; simple-vector by op-id -> observed raw output bitmask across probes (§4.5 Step 4b)
  unary-lseen   ; simple-vector by op-id -> nil or #(9) output bitmasks by input seq length 0..8
  len-counts    ; #(9) count of probe sequences per length bucket 0..8
  binary-tab    ; simple-vector by op-id -> nil or 2D array of forward output bitmasks
  uby-in uby-out bby0 bby1 bby-out
  obs full-pools)

(defstruct (kw-aim (:conc-name kwa-))
  problem goal-type goal-kind (seen 0d0)
  target-labs target-masks check-rows wild-bounds row-step-d row-op-cache)

(defstruct (kw-catch (:conc-name kwc-))
  top level (stages '()) stage (ops '()) op (splits '()) cursor marks eval-level pending)

(defstruct (kw-state (:conc-name kws-))
  bank shared vb n
  (started nil) (off nil) (bound 2d0 :type double-float)
  (known '()) (aims '())
  (base-leaves :unset) (late-cols :unset) (op-present nil)
  (h (make-array 256 :initial-element nil))
  (row-labs (make-array 256 :initial-element nil))
  (asleep (make-hash-table :test 'eq))
  (queue '())
  (sleep (make-array 18 :initial-element '()))
  (sleep-cnt 0 :type fixnum)
  (woken-evals (make-hash-table :test 'eql))
  (woken-cmps '())
  (guaranteed nil) (enum-limit nil)
  catch)

;;; --- 1. Dynamic type indexing, word evaluation, and bitmask hypergraph bundle (§4.5 Step 4a) ---

(defun kw-charge (n)
  (if (and *search* (plusp n)) (charge (search-ledger *search*) :label n)))

(defun kw-cls-h (kws c)
  (let ((hv (kws-h kws)))
    (or (and (< (cls-id c) (length hv)) (svref hv (cls-id c))) 0)))

(defun kw-grow-vec (vec id)
  (if (>= id (length vec)) (replace (make-array (* 2 (1+ id)) :initial-element nil) vec) vec))

(defun kw-kind-idx (vb type)
  "Dynamic slot index of concrete TYPE in VB-TYPES, or NIL (§4.5 Step 4a)."
  (position type (vb-types vb) :test #'equal))

(defun kw-type-indices (tps types)
  (mapcar (lambda (tp) (position tp types :test #'equal)) tps))

(defun kw-nondegenerate-vbundle-p (vb)
  "True when VB has (> (VB-TOTAL VB) 4) or at least one multi-state non-:BOOL partition (§4.5 4a)."
  (and vb
       (or (> (vb-total vb) 4)
           (loop for tp across (vb-types vb) for m across (vb-merged-sizes vb)
                 thereis (and (not (eq tp :bool)) (> m 1))))))

(defvar *kw-atom-eval-cache* nil)

(defun kw-atom-eval (atom cell &optional type)
  (cond ((status-p cell) (values +other+ 0))
        ((null atom) (values 0 0))
        ((eq atom :bool) (values (if cell 1 0) 1))
        ((null *kw-atom-eval-cache*) (value-label atom cell type))
        ;; One value can inhabit two types (the empty sequence does), and a word has a program
        ;; and a label map for each, so the cache is by type and then by value. A hit returns a
        ;; third value, true: the label was read, not computed.
        (t (let* ((by-type (or (gethash atom *kw-atom-eval-cache*)
                               (setf (gethash atom *kw-atom-eval-cache*) (make-hash-table :test 'equal))))
                  (ht (or (gethash type by-type)
                          (setf (gethash type by-type) (make-hash-table :test 'equalp))))
                  (hit (gethash cell ht)))
             (if hit
                 (values (first hit) (second hit) t)
                 (values-list (setf (gethash cell ht) (multiple-value-list (value-label atom cell type)))))))))

(defun kw-cell-label (vb kind cell)
  "Evaluate learned words of KIND on CELL; returns (VALUES MERGED-STATE-ID VM-CELLS)."
  (when (status-p cell) (return-from kw-cell-label (values +kw-wild+ 0)))
  (let ((packed 0) (shift 0) (cost 0) (tp (svref (vb-types vb) kind)))
    (dolist (atom (svref (vb-atoms vb) kind)
             (values (gethash packed (svref (vb-tuple-ids vb) kind) +kw-wild+) cost))
      (multiple-value-bind (a c) (kw-atom-eval atom cell tp)
        (incf cost c)
        (when (>= a +other+) (return-from kw-cell-label (values +kw-wild+ cost)))
        (setf packed (logior packed (ash a shift)) shift (+ shift 4))))))

(defun kw-build-atom-col (atom col type ledger)
  "The labels that ATOM gives the values in COL. The VM cells of each label are charged to LEDGER
under :VOCABULARY, or one cell when the label was read from the cache."
  (let* ((n (length col))
         (v (make-array n :element-type '(unsigned-byte 16) :initial-element +other+)))
    (dotimes (i n v)
      (multiple-value-bind (label work cached) (kw-atom-eval atom (aref col i) type)
        (charge ledger :vocabulary (if cached 1 work))
        (setf (aref v i) label)))))

(defun kw-pack-row-atoms (acols i)
  (let ((packed 0) (shift 0))
    (dolist (ac acols packed)
      (let ((a (aref ac i)))
        (when (>= a +other+) (return nil))
        (setf packed (logior packed (ash a shift)) shift (+ shift 4))))))

(defun kw-build-kind-tuples (atoms col type ledger)
  (let* ((n (length col))
         (acols (mapcar (lambda (atom) (kw-build-atom-col atom col type ledger)) atoms))
         (tuple->id (make-hash-table :test 'eql))
         (id->tuple (make-array 32 :adjustable t :fill-pointer 0))
         (mcol (make-array n :element-type '(unsigned-byte 16) :initial-element +kw-wild+)))
    (loop for i below n for packed = (kw-pack-row-atoms acols i) when packed do
      (setf (aref mcol i)
            (or (gethash packed tuple->id)
                (prog1 (setf (gethash packed tuple->id) (hash-table-count tuple->id))
                  (vector-push-extend (map 'simple-vector (lambda (ac) (aref ac i)) acols) id->tuple)))))
    (if (zerop (length id->tuple))
        (vector-push-extend (make-array (length atoms) :initial-element +other+) id->tuple))
    (values acols mcol (coerce id->tuple 'simple-vector) tuple->id (length id->tuple))))

(defun kw-place-pool-val (hts vecs k v)
  (let ((ht (svref hts k)))
    (or (gethash v ht)
        (prog1 (setf (gethash v ht) (hash-table-count ht))
          (vector-push-extend v (svref vecs k))))))

(defun experiment-op-transitions (op aks rk vecs state hts out-vecs &optional (u-cap 2000) (b-cap 512))
  "Probe OP on an interventional SPACE via RUN-EXPERIMENT, persisting to :TRIALS and returning transitions."
  (let* ((unary (= 1 (length aks)))
         (n (if unary (min u-cap (length (first vecs))) b-cap))
         (sp (make-space n :name :verb-trial))
         (cols (if unary
                   (list (subseq (first vecs) 0 n))
                   (mapcar (lambda (v)
                             (let ((c (make-array n)))
                               (dotimes (i n c) (setf (svref c i) (svref v (random (length v) state))))))
                           vecs)))
         (leaves (loop for c in cols for j from 0 collect (cons j c)))
         (obs '()))
    (multiple-value-bind (outs fks spents tot)
        (run-experiment op sp leaves :fuel 10000 :persist (null *search*))
      (declare (ignore fks spents))
      (dotimes (r n (values (nreverse obs) tot))
        (let ((out (svref outs r)))
          (unless (status-p out)
            (push (list op aks rk (mapcar (lambda (k c) (kw-place-pool-val hts out-vecs k (svref c r))) aks cols)
                        (kw-place-pool-val hts out-vecs rk out))
                  obs)))))))

(defun experiment-ops-transitions (ops types pools hts out-vecs &optional (u-cap 2000) (b-cap 512))
  (let ((state (sb-ext:seed-random-state 20261207)) (all '()) (spent 0))
    (loop for op in ops
          for rk = (position (op-res op) types :test #'equal)
          and aks = (kw-type-indices (op-args op) types)
          when rk when (<= 1 (length aks) 2) when (notany #'null aks) do
            (let ((vecs (mapcar (lambda (k) (svref pools k)) aks)))
              (unless (find 0 vecs :key #'length)
                (multiple-value-bind (obs s)
                    (experiment-op-transitions op aks rk vecs state hts out-vecs u-cap b-cap)
                  (setf all (nconc obs all)) (incf spent s)))))
    (values all spent)))

(defun kw-record-binary-obs (grid ac0 ac1 acr p0 p1 out)
  (loop for br-col in acr for jr from 0
        for br = (aref br-col out)
        for a0 = (aref (nth (min jr (1- (length ac0))) ac0) p0)
        for a1 = (aref (nth (min jr (1- (length ac1))) ac1) p1)
        when (< br 15) when (< a0 15) when (< a1 15) do
          (let ((arr (or (svref grid jr)
                         (setf (svref grid jr)
                               (make-array '(16 16) :element-type '(unsigned-byte 16) :initial-element 0)))))
            (setf (aref arr a0 a1) (logior (aref arr a0 a1) (ash 1 br))))))

(defun kw-record-unary-atoms (ugrid uacnt nr aca acr p0 out)
  (loop for ca in aca for ja from 0 for a0 = (aref ca p0)
        when (< a0 15) do
          (incf (svref uacnt (+ (ash ja 4) a0)))
          (loop for cr in acr for jr from 0 for br = (aref cr out)
                for idx = (+ (ash (+ (* ja nr) jr) 4) a0)
                when (< br 15) do (setf (svref ugrid idx) (logior (svref ugrid idx) (ash 1 br))))))

(defun kw-record-unary-obs (oid ak rk p0 out utab ucnt ugrids uacnts unrs atom-cols merged-cols sizes ulseen seq-pool)
  (let ((vec (svref utab oid)) (a (aref (svref merged-cols ak) p0)) (b (aref (svref merged-cols rk) out)))
    (unless vec (return-from kw-record-unary-obs nil))
    (kw-record-unary-atoms (svref ugrids oid) (svref uacnts oid) (svref unrs oid)
                           (svref atom-cols ak) (svref atom-cols rk) p0 out)
    (unless (and (< a (length vec)) (< b (svref sizes rk))) (return-from kw-record-unary-obs nil))
    (incf (svref (svref ucnt oid) a))
    (setf (svref vec a) (logior (svref vec a) (ash 1 b)))
    (when (and (zerop ak) (< p0 (length seq-pool)) (simple-vector-p (svref seq-pool p0)))
      (let ((lvec (or (svref ulseen oid) (setf (svref ulseen oid) (make-array 9 :initial-element 0)))))
        (setf (svref lvec (min 8 (length (svref seq-pool p0))))
              (logior (svref lvec (min 8 (length (svref seq-pool p0)))) (ash 1 b)))))))

(defun kw-record-obs (entries utab ucnt ugrids uacnts unrs bmasks atom-cols merged-cols sizes ulseen seq-pool)
  (loop for (op aks rk places out) in entries for oid = (op-id op) do
    (if (= 1 (length aks))
        (kw-record-unary-obs oid (first aks) rk (first places) out utab ucnt ugrids uacnts unrs
                             atom-cols merged-cols sizes ulseen seq-pool)
        (if (svref bmasks oid)
            (kw-record-binary-obs (svref bmasks oid) (svref atom-cols (first aks)) (svref atom-cols (second aks))
                                  (svref atom-cols rk) (first places) (second places) out)))))

(defun kw-out-atom-masks (satr n-ra)
  (let ((tab (make-array (list n-ra 16) :initial-element 0)))
    (loop for atr across satr for sr from 0 for bit = (ash 1 sr) do
      (loop for jr below (min n-ra (length atr)) for b = (svref atr jr)
            when (< b 16) do (setf (aref tab jr b) (logior (aref tab jr b) bit))))
    tab))

(defun kw-expand-atom-bits (cell otab jr)
  (let ((allow 0))
    (map-set-bits cell (lambda (b) (setf allow (logior allow (aref otab jr b)))))
    allow))

(defun kw-unary-atom-mask (ugrid uacnt na nr at0 otab full-rk)
  (let ((mask full-rk))
    (loop for ja below (min na (length at0)) for a0 = (svref at0 ja)
          when (< a0 15) do
            (let ((ac (svref uacnt (+ (ash ja 4) a0))))
              (loop for jr below nr for cell = (svref ugrid (+ (ash (+ (* ja nr) jr) 4) a0))
                    when (plusp cell) when (>= ac (* 3 (logcount cell))) do
                      (setf mask (logand mask (kw-expand-atom-bits cell otab jr)))
                      (if (zerop mask) (return-from kw-unary-atom-mask full-rk)))))
    mask))

(defun kw-compile-unary-edge (ue sizes full state-atoms utab ubvec useen)
  ;; Coupon-collector / Good-Turing guard with factored per-atom fallback (§2.1, §4.5):
  ;; keep joint mask R0 when >= 3 observations/bucket saturated S0; otherwise fall back to
  ;; saturated per-word unary masks, avoiding diffusive false pruning while sharpening unseen tuples.
  (destructuring-bind (op pr ak rk raw cvec ugrid uacnt na nr) ue
    (let* ((mak (svref sizes ak)) (mrk (svref sizes rk)) (full-rk (svref full rk))
           (sat0 (svref state-atoms ak)) (otab (kw-out-atom-masks (svref state-atoms rk) nr))
           (fvec (make-array mak :initial-element 0)) (bvec (make-array mrk :initial-element 0))
           (seen-out 0) (tot-c 0))
      (dotimes (s0 mak)
        (let* ((r0 (svref raw s0)) (c0 (svref cvec s0))
               (m (if (and (plusp r0) (>= c0 (* 3 (logcount r0))))
                      r0
                      (logior r0 (kw-unary-atom-mask ugrid uacnt na nr (svref sat0 s0) otab full-rk)))))
          (incf tot-c c0)
          (setf seen-out (logior seen-out r0) (svref fvec s0) m)
          (loop for sr below mrk when (logbitp sr m)
                do (setf (svref bvec sr) (logior (svref bvec sr) (ash 1 s0))))))
      (setf (svref utab (op-id op)) fvec
            (svref ubvec (op-id op)) bvec
            (svref useen (op-id op)) (if (or (zerop seen-out) (< tot-c (* 3 (logcount seen-out)))) full-rk seen-out))
      (list op pr ak rk fvec bvec))))

(defun kw-pair-mask (grid at0 at1 otab full-rk)
  (let ((mask full-rk))
    (loop for arr across grid for jr from 0
          for a0 = (svref at0 (min jr (1- (length at0))))
          and a1 = (svref at1 (min jr (1- (length at1))))
          when arr when (< a0 15) when (< a1 15) do
            (let ((cell (aref arr a0 a1)))
              (unless (zerop cell)
                (setf mask (logand mask (kw-expand-atom-bits cell otab jr)))
                (if (zerop mask) (return-from kw-pair-mask full-rk)))))
    mask))

(defun kw-compile-binary-edge (be sizes full state-atoms bmasks btab)
  (destructuring-bind (op pr ak0 ak1 rk is-try) be
    (let* ((bm0 (svref sizes ak0)) (bm1 (svref sizes ak1))
           (mrk (svref sizes rk)) (full-rk (svref full rk))
           (grid (svref bmasks (op-id op)))
           (sat0 (svref state-atoms ak0)) (sat1 (svref state-atoms ak1))
           (otab (kw-out-atom-masks (svref state-atoms rk) (length grid)))
           (fmat (make-array (list bm0 bm1) :initial-element 0))
           (bmat1 (make-array (list bm1 mrk) :initial-element 0))
           (bmat0 (make-array (list bm0 mrk) :initial-element 0)))
      (dotimes (s0 bm0)
        (let ((b0 (ash 1 s0)))
          (dotimes (s1 bm1)
            (let ((mask (kw-pair-mask grid (svref sat0 s0) (svref sat1 s1) otab full-rk))
                  (b1 (ash 1 s1)))
              (setf (aref fmat s0 s1) mask)
              (map-set-bits mask (lambda (sr)
                                   (setf (aref bmat1 s1 sr) (logior (aref bmat1 s1 sr) b0)
                                         (aref bmat0 s0 sr) (logior (aref bmat0 s0 sr) b1))))))))
      (setf (svref btab (op-id op)) fmat)
      (list op pr ak0 ak1 rk is-try fmat bmat1 (unless is-try bmat0)))))

(defun kw-select-atoms (words types)
  (map 'simple-vector
       (lambda (tp)
         (if (eq tp :bool)
             (list :bool)
             (let ((seen '()) (kept '()))
               (loop for w in words for tm = (nth-value 0 (word-entry-for-type w tp))
                     when tm unless (member tm seen :test #'equal)
                       do (push tm seen) (push w kept))
               (or (nreverse kept) (list nil)))))
       types))

(defun kw-index-edges (comp-u comp-b nk)
  (let ((uin (make-array nk :initial-element '())) (uout (make-array nk :initial-element '()))
        (b0 (make-array nk :initial-element '())) (b1 (make-array nk :initial-element '()))
        (bout (make-array nk :initial-element '())))
    (dolist (ue (reverse comp-u))
      (push ue (svref uin (third ue))) (push ue (svref uout (fourth ue))))
    (dolist (be (reverse comp-b))
      (push be (svref b0 (third be))) (push be (svref b1 (fourth be))) (push be (svref bout (fifth be))))
    (values uin uout b0 b1 bout)))

(defun kw-compute-offsets (sizes)
  (let ((off (make-array (length sizes))) (acc 0))
    (dotimes (k (length sizes) (values off acc))
      (setf (svref off k) acc)
      (incf acc (svref sizes k)))))

(defun kw-make-type-pools (nk)
  (let ((hts (coerce (loop repeat nk collect (make-hash-table :test 'equalp)) 'simple-vector))
        (vecs (coerce (loop repeat nk collect (make-array 8 :adjustable t :fill-pointer 0)) 'simple-vector)))
    (kw-place-pool-val hts vecs 1 0) (kw-place-pool-val hts vecs 1 1)
    (kw-place-pool-val hts vecs 2 nil) (kw-place-pool-val hts vecs 2 t)
    (values hts vecs)))

(defun kw-seed-vbundle-pools (types vocab-obs val-alist max-id)
  (let ((nk (length types)) (state (sb-ext:seed-random-state 20261211)))
    (multiple-value-bind (hts vecs) (kw-make-type-pools nk)
      (dotimes (k nk)
        (unless (= k 2)
          (let* ((tp (svref types k)) (given (cdr (assoc tp val-alist :test #'equal)))
                 (src (or (and (plusp (length given)) given)
                          (and (>= k 3) (probeable-vocab-type-p tp)
                               (loop repeat 32 collect (made-up-value tp state))))))
            (map nil (lambda (v) (kw-place-pool-val hts vecs k v)) src))))
      (values hts vecs
              (remove-if-not (lambda (o) (and (< (third o) nk) (<= (op-id (first o)) max-id))) vocab-obs)
              (map 'simple-vector (lambda (v) (coerce v 'simple-vector)) vecs)))))

(defun kw-init-vbundle-edges (ops types atoms sizes utab ucnt ugrids uacnts unrs bmasks)
  (let ((uedges '()) (bedges '()))
    (loop for op in ops
          for rk = (position (op-res op) types :test #'equal)
          and aks = (kw-type-indices (op-args op) types)
          and pr = (round (price (op-name op))) and oid = (op-id op)
          when (and rk (notany #'null aks)) do
            (cond ((= 1 (length aks))
                   (let* ((ak (first aks)) (na (length (svref atoms ak))) (nr (length (svref atoms rk))))
                     (setf (svref unrs oid) nr)
                     (push (list op pr ak rk
                                 (setf (svref utab oid) (make-array (svref sizes ak) :initial-element 0))
                                 (setf (svref ucnt oid) (make-array (svref sizes ak) :initial-element 0))
                                 (setf (svref ugrids oid) (make-array (* na nr 16) :initial-element 0))
                                 (setf (svref uacnts oid) (make-array (* na 16) :initial-element 0))
                                 na nr)
                           uedges)))
                  ((= 2 (length aks))
                   (setf (svref bmasks oid) (make-array (length (svref atoms rk)) :initial-element nil))
                   (push (list op pr (first aks) (second aks) rk (eq (op-name op) 'try)) bedges))))
    (values (nreverse uedges) (nreverse bedges))))

(defun build-vbundle (words vocab-obs library-names &optional val-alist tvec extra-types extra-ops sample-cap sizes-cap)
  "Construct a dynamically typed learned-word VBUNDLE (§4.5 Steps 4a & 4b)."
  (let* ((base-list (if tvec (coerce tvec 'list) (append (library-vocab-types library-names) (list :bool))))
         (type-list (remove-duplicates (append (list (seq-of :int) :int :bool) base-list extra-types)
                                       :test #'equal :from-end t))
         (types (coerce type-list 'simple-vector)) (nk (length types))
         (atoms (kw-select-atoms words types))
         (ops (remove-duplicates (append (let ((*library* library-names))
                                           (op-instances (append *grammar* library-names) type-list))
                                         extra-ops)
                                 :test #'eq))
         (max-id (reduce #'max ops :key #'op-id :initial-value 0)))
    (multiple-value-bind (hts vecs valid sample-pools)
        (kw-seed-vbundle-pools types vocab-obs val-alist max-id)
      (multiple-value-bind (g-obs g-spent)
          (if (or (eql sample-cap 0) (and (null words) (null extra-types)))
              (values '() 0)
              (experiment-ops-transitions (or extra-ops ops) types sample-pools hts vecs
                                          (or sample-cap 2000) (min 512 (or sample-cap 512))))
        (let ((pricing (make-ledger))
              (atom-cols (make-array nk)) (merged-cols (make-array nk))
              (state-atoms (make-array nk)) (tuple-ids (make-array nk)) (sizes (make-array nk))
              (utab (make-array (1+ max-id) :initial-element nil))
              (ucnt (make-array (1+ max-id) :initial-element nil))
              (ugrids (make-array (1+ max-id) :initial-element nil))
              (uacnts (make-array (1+ max-id) :initial-element nil))
              (unrs (make-array (1+ max-id) :initial-element 0))
              (ubvec (make-array (1+ max-id) :initial-element nil))
              (useen (make-array (1+ max-id) :initial-element 0))
              (ulseen (make-array (1+ max-id) :initial-element nil))
              (lcnts (make-array 9 :initial-element 0))
              (btab (make-array (1+ max-id) :initial-element nil))
              (bmasks (make-array (1+ max-id) :initial-element nil)))
          (loop for sv across (svref sample-pools 0)
                when (simple-vector-p sv) do (incf (svref lcnts (min 8 (length sv)))))
          (dotimes (k nk)
            (multiple-value-bind (ac mc tups tids sz)
                (kw-build-kind-tuples (svref atoms k) (coerce (svref vecs k) 'simple-vector) (svref types k) pricing)
              (when (and sizes-cap (> sz sizes-cap))
                (return-from build-vbundle (values nil (+ g-spent (ledger-total pricing)))))
              (setf (svref atom-cols k) ac (svref merged-cols k) mc
                    (svref state-atoms k) tups (svref tuple-ids k) tids (svref sizes k) sz)))
          (multiple-value-bind (uedges bedges)
              (kw-init-vbundle-edges ops types atoms sizes utab ucnt ugrids uacnts unrs bmasks)
            (let ((all-entries (nconc valid g-obs))
                  (full (map 'simple-vector (lambda (sz) (1- (ash 1 sz))) sizes))
                  (fpools (map 'list (lambda (tp v) (cons tp (coerce v 'simple-vector))) types vecs)))
              (kw-record-obs all-entries utab ucnt ugrids uacnts unrs bmasks atom-cols merged-cols sizes
                             ulseen (svref sample-pools 0))
              (let ((comp-u (mapcar (lambda (u) (kw-compile-unary-edge u sizes full state-atoms utab ubvec useen)) uedges))
                    (comp-b (mapcar (lambda (b) (kw-compile-binary-edge b sizes full state-atoms bmasks btab)) bedges)))
                (multiple-value-bind (uin uout b0 b1 bout) (kw-index-edges comp-u comp-b nk)
                  (multiple-value-bind (off tot) (kw-compute-offsets sizes)
                    (values (make-vbundle :types types :words words :library library-names
                                          :pools (map 'simple-vector (lambda (v) (subseq v 0 (min 256 (length v)))) sample-pools)
                                          :atoms atoms :merged-sizes sizes :full-masks full :tuple-ids tuple-ids
                                          :offsets off :total tot :max-op-id max-id
                                          :unary-tab utab :unary-bvec ubvec :unary-seen useen
                                          :unary-lseen ulseen :len-counts lcnts :binary-tab btab
                                          :uby-in uin :uby-out uout :bby0 b0 :bby1 b1 :bby-out bout
                                          :obs all-entries :full-pools fpools)
                            (+ g-spent (ledger-total pricing)))))))))))))

(defun kw-extend-type-words (tp state ext-words)
  (let ((vals (coerce (loop repeat 32 collect (made-up-value tp state)) 'simple-vector)))
    (multiple-value-bind (cands cspent) (candidate-words vals tp :max-cost 4 :max-labels 8)
      (loop for (tm nil tbl) in (subseq cands 0 (min 2 (length cands))) for j from 0 do
        (if (>= j (length ext-words)) (setf ext-words (append ext-words (list (make-word)))))
        (push (list* tp tm tbl) (word-by-type (nth j ext-words))))
      (values vals ext-words cspent))))

(defun kw-extend-types-words (extra seed val-alist base-words)
  (let ((state (sb-ext:seed-random-state seed))
        (ext-words (mapcar #'copy-word base-words))
        (spent 0))
    (dolist (tp (remove-if-not #'probeable-vocab-type-p extra) (values val-alist ext-words spent))
      (multiple-value-bind (vals nw cs) (kw-extend-type-words tp state ext-words)
        (push (cons tp vals) val-alist) (setf ext-words nw) (incf spent cs)))))

(defun kw-vbundle-for-bank (vb bank)
  "Lazily extend VB with type slots, words, and verb-table edges for any concrete types or newly
defined *LIBRARY* operators in (FIX-OPERATORS BANK) not yet present in VB (§2.3 #5, §4.5-§4.6)."
  (let* ((known (vb-types vb)) (ops (fix-operators bank))
         (new-ops (remove-if-not (lambda (op) (> (op-id op) (vb-max-op-id vb))) ops))
         (extra (remove-duplicates
                 (remove-if (lambda (tp) (or (null tp) (fn-type-p tp) (find tp known :test #'equal)))
                            (mapcan (lambda (op) (copy-list (cons (op-res op) (op-args op)))) ops))
                 :test #'equal :from-end t)))
    (when (and (null extra) (null new-ops)) (return-from kw-vbundle-for-bank vb))
    (let* ((ckey (list* vb extra (mapcar #'op-id new-ops)))
           (cached (and *wake-extensions* (gethash ckey *wake-extensions*))))
      (or cached
          (multiple-value-bind (val-alist ext-words spent)
              (kw-extend-types-words extra 20261212 (map 'list #'cons known (vb-pools vb)) (vb-words vb))
            (multiple-value-bind (ext-vb vb-spent)
                (build-vbundle ext-words '() (vb-library vb) val-alist known extra ops)
              (kw-charge (+ spent vb-spent))
              (if *wake-extensions* (setf (gethash ckey *wake-extensions*) ext-vb))
              ext-vb))))))

;;; --- 2. Per-row bitmask Knuth (1977) forward-backward hypergraph DP (§4.5 Step 4b) ---

(defun kw-relax-mask (rk mask cost cap have-le min-k out-vec off buckets)
  (let ((new (logandc2 mask (aref have-le rk cost))))
    (when (plusp new)
      (loop for k from cost below cap do (setf (aref have-le rk k) (logior (aref have-le rk k) new)))
      (if (and min-k (< cost (aref min-k rk))) (setf (aref min-k rk) cost))
      (let ((ork (svref off rk)))
        (loop while (plusp new) for low = (logand new (- new)) for sr = (1- (integer-length low))
              do (setf (aref out-vec (+ ork sr)) cost)
                 (push (cons rk sr) (svref buckets cost))
                 (setf new (logxor new low))))))
  1)

(defun kw-fw-binary (s c pr pk rk fmat swap-p same-k g min-k settled have-le full off buckets)
  (when (>= (+ c pr (aref min-k pk)) 14) (return-from kw-fw-binary 0))
  (let ((opk (svref off pk)) (frk (svref full rk)) (work 0))
    (loop for sp in (svref settled pk)
          for nc = (+ c pr (aref g (+ opk sp)))
          unless (and same-k (= sp s))
          when (< nc 14) when (/= (aref have-le rk nc) frk)
            do (incf work (kw-relax-mask rk (if swap-p (aref fmat sp s) (aref fmat s sp))
                                         nc 14 have-le min-k g off buckets)))
    work))

(defun kw-fw-expand-node (vb op-pres ak s c g min-k settled have-le off buckets)
  (let ((full (vb-full-masks vb)) (work 0))
    (loop for ue in (svref (vb-uby-in vb) ak)
          for nc = (+ c (second ue)) and rk = (fourth ue)
          when (= 1 (sbit op-pres (op-id (first ue))))
          when (< nc 14) when (/= (aref have-le rk nc) (svref full rk))
            do (incf work (kw-relax-mask rk (svref (fifth ue) s) nc 14 have-le min-k g off buckets)))
    (loop for be in (svref (vb-bby0 vb) ak) when (= 1 (sbit op-pres (op-id (first be)))) do
      (incf work (kw-fw-binary s c (second be) (fourth be) (fifth be) (seventh be) nil nil
                               g min-k settled have-le full off buckets)))
    (loop for be in (svref (vb-bby1 vb) ak) when (= 1 (sbit op-pres (op-id (first be)))) do
      (incf work (kw-fw-binary s c (second be) (third be) (fifth be) (seventh be) t (= (third be) (fourth be))
                               g min-k settled have-le full off buckets)))
    work))

(defun kw-forward-dp (vb op-present leaf-states)
  (let* ((nk (length (vb-types vb)))
         (tot (vb-total vb)) (off (vb-offsets vb)) (sizes (vb-merged-sizes vb)) (full (vb-full-masks vb))
         (have-le (make-array (list nk 14) :initial-element 0))
         (g (make-array tot :element-type '(unsigned-byte 8) :initial-element 255))
         (min-k (make-array nk :element-type '(unsigned-byte 8) :initial-element 255))
         (buckets (make-array 14 :initial-element '()))
         (settled (make-array nk :initial-element '()))
         (in-settled (make-array tot :element-type 'bit :initial-element 0))
         (work 0))
    (loop for (k st . sz) in leaf-states when (< sz 14) do
      (incf work (kw-relax-mask k (if (< st (svref sizes k)) (ash 1 st) (svref full k))
                                sz 14 have-le min-k g off buckets)))
    (loop for c from 1 below 14 do
      (loop while (svref buckets c) for (ak . s) = (pop (svref buckets c))
            for u = (+ (svref off ak) s)
            when (= c (aref g u)) when (zerop (sbit in-settled u)) do
              (setf (sbit in-settled u) 1) (push s (svref settled ak))
              (incf work (kw-fw-expand-node vb op-present ak s c g min-k settled have-le off buckets))))
    (values g min-k settled work)))

(defun kw-bw-binary (d pr pk out-k bmat sr g min-k ordered bw-le full step-out off buckets)
  (when (or (null bmat) (>= (+ d pr (aref min-k pk)) 15)) (return-from kw-bw-binary 0))
  (let ((opk (svref off pk)) (fout (svref full out-k)) (work 0))
    (loop for sp in (svref ordered pk)
          for nd = (+ d pr (aref g (+ opk sp)))
          while (< nd 15)
          when (/= (aref bw-le out-k nd) fout)
            do (incf work (kw-relax-mask out-k (aref bmat sp sr) nd 15 bw-le nil step-out off buckets)))
    work))

(defun kw-bw-expand-node (vb op-pres rk sr d g min-k ordered bw-le step-out off buckets)
  (let ((full (vb-full-masks vb)) (work 0))
    (loop for ue in (svref (vb-uby-out vb) rk)
          for nd = (+ d (second ue)) and ak = (third ue)
          when (= 1 (sbit op-pres (op-id (first ue))))
          when (< nd 15) when (/= (aref bw-le ak nd) (svref full ak))
            do (incf work (kw-relax-mask ak (svref (sixth ue) sr) nd 15 bw-le nil step-out off buckets)))
    (loop for be in (svref (vb-bby-out vb) rk) when (= 1 (sbit op-pres (op-id (first be)))) do
      (destructuring-bind (op pr ak0 ak1 brk is-try fmat bmat1 bmat0) be
        (declare (ignore op brk is-try fmat))
        (incf work (kw-bw-binary d pr ak1 ak0 bmat1 sr g min-k ordered bw-le full step-out off buckets))
        (incf work (kw-bw-binary d pr ak0 ak1 bmat0 sr g min-k ordered bw-le full step-out off buckets))))
    work))

(defun kw-backward-dp (vb op-present g min-k settled goal-kind target-mask)
  "Bitmask-seeded backward Knuth (1977) shortest-hyperpath pass for exact or coarse set-valued
TARGET-MASK (docs/coarsening_physics_and_biology.md §4.5 Step 4b)."
  (let* ((nk (length (vb-types vb)))
         (tot (vb-total vb)) (off (vb-offsets vb)) (full (vb-full-masks vb))
         (mg (svref (vb-merged-sizes vb) goal-kind))
         (bw-le (make-array (list nk 15) :initial-element 0))
         (step-out (make-array tot :element-type '(unsigned-byte 8) :initial-element 255))
         (buckets (make-array 15 :initial-element '()))
         (ordered (map 'simple-vector #'reverse settled))
         (bool-k (kw-kind-idx vb :bool)) (int-k (kw-kind-idx vb :int))
         (work 0) (g-goal (aref min-k goal-kind))
         (g-bool (if bool-k (aref min-k bool-k) 255)))
    (flet ((relax-full (k cost)
             (if (and k (< cost 15))
                 (incf work (kw-relax-mask k (svref full k) cost 15 bw-le nil step-out off buckets)))))
      (when (and bool-k (< g-goal 255))
        (relax-full bool-k (+ (round (price 'if)) (* 2 g-goal)))
        (relax-full goal-kind (+ (round (price 'if)) g-bool g-goal)))
      (if (and *use-decode* (eql goal-kind int-k) (member '+ *grammar*))
          (relax-full int-k (1+ (round (price '+))))))
    (loop for sr below mg when (logbitp sr target-mask) do
      (incf work (kw-bw-expand-node vb op-present goal-kind sr 0 g min-k ordered bw-le step-out off buckets)))
    (loop for d from 1 below 14 do
      (loop while (svref buckets d) for (rk . sr) = (pop (svref buckets d))
            when (= d (aref step-out (+ (svref off rk) sr))) do
              (incf work (kw-bw-expand-node vb op-present rk sr d g min-k ordered bw-le step-out off buckets))))
    (values step-out work)))

;;; --- 2b. Store MI word selection over :TRIALS & incremental EXTEND-VOCABULARY (§5.3, §6.1, §9 Stage 2) ---

(defun word-vm-cost-avg (term p96 &optional (mult 2) (base 4) ledger)
  (let ((n (length p96)))
    (when (zerop n) (return-from word-vm-cost-avg 1d0))
    (let ((budget (loop for v across p96 sum (max base (* mult (if (simple-vector-p v) (length v) 1)))))
          (spent 0))
      (dotimes (i n (/ (float spent 1d0) n))
        (incf spent (charge ledger :vocabulary
                            (nth-value 1 (run-term term (list (cons 'w (svref p96 i))) :fuel 2000))))
        (when (> spent budget) (return-from word-vm-cost-avg nil))))))

(defun eligible-word-lib-ops (library type p96 ledger)
  (when (and *use-replay-words* library (seq-type-p type))
    (let ((*library* library) (wvar (var 'w type)))
      (loop for nm in library for op = (find-op nm (list type) nil)
            when (and op (in-scope-p (op-def op))) when (member (op-res op) '(:int :bool))
            when (word-vm-cost-avg (app-op op (list wvar)) p96 2 4 ledger) collect nm))))

(defun eval-candidate-word-col (c u-lib p96 values full-sp memo ledger)
  (when (member (type-kind (cls-type c)) '(:int :bool :gf :row :term))
    (if (null u-lib)
        (cls-col c)
        (when (word-vm-cost-avg (cls-term c) p96 2 4 ledger)
          (multiple-value-bind (fc fs) (term-column (cls-term c) full-sp (list (cons 'w values)) memo)
            (charge ledger :vocabulary fs) fc)))))

(defun whole-seq-word-specs (type)
  "Object-language 1-pass O(|w|) sequence quotient invariants (clipped length, nonzero support weight,
abelian sum sign/parity, and signedness; IRAE.md §12.1 #2, §12.2 #4) supplementing size-<=5 bank words."
  (when (equal type (seq-of :int))
    '(((if (< (length w) 3) (length w) 3) . :int)
      ((if (< (length (where (length w) (lambda (v0) (if (= (at w v0) 0) false true)))) 2)
           (length (where (length w) (lambda (v0) (if (= (at w v0) 0) false true))))
           2) . :int)
      ((if (= (fold 0 (lambda (v0 v1) (+ v0 v1)) w) 0)
           0
           (if (< 0 (fold 0 (lambda (v0 v1) (+ v0 v1)) w)) 1 -1)) . :int)
      ((mod (fold 0 (lambda (v0 v1) (+ v0 v1)) w) 2) . :int)
      ((< 0 (length (where (length w) (lambda (v0) (< (at w v0) 0))))) . :bool))))

(defun append-whole-seq-words (values type p96 full-sp max-labels memo seen ledger words)
  (dolist (spec (whole-seq-word-specs type) words)
    (let ((tm (ignore-errors (parse-term (car spec) (list (cons 'w type)) (cdr spec)))))
      (when (and tm (word-vm-cost-avg tm p96 3 6 ledger))
        (multiple-value-bind (fc fs) (term-column tm full-sp (list (cons 'w values)) memo)
          (charge ledger :vocabulary fs)
          (multiple-value-bind (groups count cells) (grouping fc)
            (when (and (<= 2 count max-labels) (not (gethash groups seen)))
              (setf (gethash groups seen) t)
              (push (list tm groups cells count) words))))))))

(defun candidate-words (values type &key (max-cost 5) (max-labels 8) library)
  "Small terms over W of TYPE that partition VALUES into 2..MAX-LABELS classes (with 1-pass *LIBRARY* cap
and 1-pass O(|w|) sequence quotient summaries)."
  (when (zerop (length values)) (return-from candidate-words (values '() 0)))
  (let* ((p96 (subseq values 0 (min 96 (length values))))
         (ledger (make-ledger))
         (u-lib (eligible-word-lib-ops library type p96 ledger))
         (btypes (remove (seq-of :int)
                         (remove-duplicates (append (nreverse (collect-type-parts type)) '(:int :bool))
                                            :test #'equal)
                         :test #'equal))
         (base-ops (if (eq type :int) '(+ - * / mod < =) '(length at left right + - * / mod < = try)))
         (ev (if u-lib p96 values))
         (bank (make-bank (make-space (length ev) :name :values) (append base-ops u-lib) :types btypes))
         (full-sp (make-space (length values) :name :full-values))
         (memo (make-hash-table :test 'eq))
         (seen (make-hash-table :test 'equalp)) (words '()))
    (add-leaf bank (var 'w type) ev)
    (if u-lib
        (setf (bank-skip-op bank) (lambda (op size) (and (> size 2) (member (op-name op) u-lib :test #'eq)))))
    (let ((*constants* *word-constants*) (*library* (or library *library*)))
      (mapc (lambda (c) (add-constant bank c :int)) (cdr (assoc :int *word-constants*)))
      (loop for bt in btypes when (gf-type-p bt) do
        (dotimes (c (min 3 (second bt))) (add-constant bank c bt)))
      (enumerate bank max-cost ledger most-positive-fixnum))
    (loop for c across (bank-all bank)
          for col = (eval-candidate-word-col c u-lib p96 values full-sp memo ledger)
          when col do
            (multiple-value-bind (groups count cells) (grouping col)
              (when (and (<= 2 count max-labels) (not (gethash groups seen)))
                (setf (gethash groups seen) t)
                (push (list (cls-term c) groups cells count) words))))
    (setf words (append-whole-seq-words values type p96 full-sp max-labels memo seen ledger words))
    (values (nreverse words) (ledger-total ledger))))

(defun entropy (counts)
  (let ((total (reduce #'+ counts)))
    (if (zerop total) 0d0
        (- (loop for c across counts when (plusp c)
                 sum (let ((p (/ c (float total 1d0)))) (* p (log p 2d0))))))))

(defun label-entropies (pairs)
  (let ((by-key (make-hash-table)) (all (make-array 64 :initial-element 0)) (n 0) (cond-h 0d0))
    (loop for (key . label) in pairs when (< label 64) do
      (incf n) (incf (svref all label))
      (incf (svref (or (gethash key by-key) (setf (gethash key by-key) (make-array 64 :initial-element 0)))
                   label)))
    (maphash (lambda (k cv) (declare (ignore k))
               (incf cond-h (* (/ (reduce #'+ cv) (float (max 1 n) 1d0)) (entropy cv))))
             by-key)
    (values (entropy all) cond-h)))

(defun told-share (pairs)
  (multiple-value-bind (h conditional) (label-entropies pairs)
    (if (< h 1d-9) 0d0 (- 1d0 (/ conditional h)))))

(defun told-bits (pairs)
  (multiple-value-bind (h conditional) (label-entropies pairs)
    (max 0d0 (- h conditional))))

(defun canonical-type-groups (values type)
  (values
   (grouping
    (map 'simple-vector
         (lambda (v)
           (if (status-p v) :no-value
               (case (type-kind type)
                 (:int (* (signum v) (min 3 (integer-length (abs v)))))
                 (:bool (if v 1 0))
                 (:seq (min 7 (length v)))
                 (t (mod (cell-hash v) 8)))))
         values))))

(defun score-word-observations (observations gvecs pred &optional (measure #'told-share))
  (let ((by-op (make-hash-table :test 'eq)) (sum 0d0))
    (loop for (op kinds result places out) in observations
          when (svref gvecs result) when (funcall pred kinds result)
          when (every (lambda (k) (svref gvecs k)) kinds)
            do (push (cons (loop with key = 0 for k in kinds for pl in places
                                 do (setf key (+ (* 64 key) (svref (svref gvecs k) pl))) finally (return key))
                           (svref (svref gvecs result) out))
                     (gethash (op-name op) by-op)))
    (maphash (lambda (nm pairs) (declare (ignore nm)) (incf sum (funcall measure pairs))) by-op)
    (if (zerop (hash-table-count by-op)) 0d0 (/ sum (hash-table-count by-op)))))

(defun nonredundant-joint-groups (gr chosen repeat joint-g state-cap)
  (unless (notany (lambda (tk) (> (told-share (map 'list #'cons (third tk) gr)) (- 1d0 repeat))) chosen)
    (return-from nonredundant-joint-groups nil))
  (multiple-value-bind (mg mcnt)
      (if joint-g (group-rows (list joint-g gr) (length gr)) (grouping gr))
    (when (<= mcnt state-cap) (values mg mcnt))))

(defun eval-joint-mi-cand (cand chosen repeat joint-g joint-cnt state-cap tid gvecs observations pred measure tax)
  (destructuring-bind (m0 tm gr tbl) cand
    (declare (ignore m0))
    (when (member tm chosen :key #'second :test #'eq) (return-from eval-joint-mi-cand nil))
    (multiple-value-bind (mg mcnt) (nonredundant-joint-groups gr chosen repeat joint-g state-cap)
      (when (and mg (> mcnt joint-cnt))
        (setf (svref gvecs tid) mg)
        (let* ((raw (score-word-observations observations gvecs pred measure))
               (adj (- raw (* tax (let ((*constants* *word-constants*)) (term-size tm))))))
          (list adj (list raw tm gr tbl) mg mcnt))))))

(defun choose-joint-mi-words (top max-words repeat state-cap min-gain tid gvecs observations pred measure tax)
  (let ((chosen '()) (joint-g nil) (joint-cnt 1) (cur-mi 0d0))
    (dotimes (step max-words (values (nreverse chosen) joint-g))
      (let ((best nil) (best-mi (+ cur-mi min-gain)))
        (dolist (cand top)
          (let ((hit (eval-joint-mi-cand cand chosen repeat joint-g joint-cnt state-cap tid gvecs observations pred measure tax)))
            (when (and hit (> (first hit) best-mi))
              (setf best hit best-mi (first hit)))))
        (unless best (return (values (nreverse chosen) joint-g)))
        (push (second best) chosen)
        (setf cur-mi (first best) joint-g (third best) joint-cnt (fourth best))))))

(defun word-tid-predicate (tid observations)
  (let ((pure (remove-duplicates
               (loop for (op kinds res) in observations
                     when (and (= res tid) (not (position tid kinds :test-not #'=)))
                       collect (op-name op)))))
    (if (cdr pure)
        (lambda (ks r) (and (= r tid) (not (position tid ks :test-not #'=))))
        (lambda (ks r) (or (= r tid) (member tid ks))))))

(defun greedy-mi-words (scored max-words repeat state-cap)
  (let ((chosen '()) (joint-g nil))
    (dolist (cand (remove-if-not #'plusp scored :key #'first) (nreverse chosen))
      (when (>= (length chosen) max-words) (return (nreverse chosen)))
      (let ((mg (nonredundant-joint-groups (third cand) chosen repeat joint-g state-cap)))
        (when mg (push cand chosen) (setf joint-g mg))))))

(defun choose-mi-words-for-tid (candidates tid observations canon-vecs max-words repeat
                                &key (measure #'told-share) (state-cap 60) (min-gain 0d0) compact-p)
  "Select up to MAX-WORDS predicates for TID by mutual information over :TRIALS transitions."
  (unless candidates (return-from choose-mi-words-for-tid nil))
  (let* ((gvecs (copy-seq canon-vecs)) (pred (word-tid-predicate tid observations))
         (pool (or (and compact-p (remove-if (lambda (c) (> (or (fourth c) 2) 5)) candidates)) candidates))
         (scored (sort (mapcar (lambda (c)
                                 (setf (svref gvecs tid) (second c))
                                 (list (score-word-observations observations gvecs pred measure)
                                       (first c) (second c) (third c)))
                               (if (< (length pool) 3) candidates pool))
                       #'> :key #'first)))
    (if compact-p
        (choose-joint-mi-words (subseq scored 0 (min 32 (length scored))) max-words repeat state-cap min-gain
                               tid gvecs observations pred #'told-bits 0.008d0)
        (greedy-mi-words scored max-words repeat state-cap))))

(defun install-tid-word-picks (wlist tid etp picks)
  (loop for (nil tm nil tbl) in picks for j from 0 do
    (if (>= j (length wlist)) (setf wlist (append wlist (list (make-word)))))
    (let ((w (nth j wlist)))
      (if (= tid 1) (setf (word-int-term w) tm (word-int-cells w) tbl))
      (push (list* etp tm tbl) (word-by-type w))))
  wlist)

(declaim (ftype function record-p record-roots))

(defun seed-one-vocab-col (col k pools vecs counts cap-per-type)
  (when (and col k (/= k 2) (< (svref counts k) cap-per-type))
    (loop for v across col while (< (svref counts k) cap-per-type)
          unless (status-p v) do
            (let ((before (length (svref vecs k))))
              (kw-place-pool-val pools vecs k v)
              (if (> (length (svref vecs k)) before) (incf (svref counts k)))))))

(defun seed-vocab-pools-from-record (record tvec pools vecs &optional (cap-per-type 32))
  "DMRG data-manifold seeding (IRAE.md §12.1 #2, §12.2 #4): seed up to CAP-PER-TYPE real training
leaf/target values from RECORD-ROOTS (in deterministic sorted RID order) before random fill so verb
trials cover sparse/structured task manifolds without touching held-out or test tasks."
  (declare (notinline record-p record-roots))
  (when (and record (fboundp 'record-p) (record-p record))
    (let ((roots (record-roots record))
          (counts (make-array (length tvec) :initial-element 0)))
      (dolist (rid (sort (loop for k being the hash-keys of roots collect k) #'<))
        (let ((rp (gethash rid roots)))
          (when rp
            (dolist (pair (cons (cons (problem-type rp) (problem-target rp))
                                (mapcar (lambda (lf) (cons (term-type (car lf)) (cdr lf)))
                                        (problem-leaves rp))))
              (seed-one-vocab-col (cdr pair) (position (car pair) tvec :test #'equal)
                                  pools vecs counts cap-per-type))))))))

(defun experiment-library-trials (names rows seed tvec &optional record)
  "Probe NAMES via 2-pass interventional RUN-EXPERIMENT trials, enriching pools and logging to :TRIALS."
  (let* ((state (sb-ext:seed-random-state seed)) (nt (length tvec)) (tlist (coerce tvec 'list))
         (lib-ops (let ((*library* names)) (op-instances names tlist)))
         (g-ops (remove-if (lambda (op) (member (op-name op) names)) (op-instances *grammar* tlist))))
    (multiple-value-bind (pools vecs) (kw-make-type-pools nt)
      (seed-vocab-pools-from-record record tvec pools vecs)
      (dotimes (k nt)
        (when (and (/= k 2) (probeable-vocab-type-p (svref tvec k)))
          (dotimes (r (* 2 rows)) (kw-place-pool-val pools vecs k (made-up-value (svref tvec k) state nil 7)))))
      (flet ((pvecs () (map 'simple-vector (lambda (v) (coerce v 'simple-vector)) vecs)))
        (multiple-value-bind (obs1 s1) (experiment-ops-transitions lib-ops tvec (pvecs) pools vecs (* 2 rows) (* 2 rows))
          (multiple-value-bind (obs2 s2) (experiment-ops-transitions lib-ops tvec (pvecs) pools vecs (* 3 rows) (* 2 rows))
            (multiple-value-bind (own s3) (experiment-ops-transitions g-ops tvec (pvecs) pools vecs 512 0)
              (values (nconc obs1 obs2) own (pvecs) (+ s1 s2 s3)))))))))

(defun build-verb-tables (words vb)
  (if *build-verb-tables-fn*
      (funcall *build-verb-tables-fn* words vb)
      (make-hash-table :test 'equal)))

(defun best-companion-int-word (groups int-cands joint-ig state-cap observations canon-vecs ipred measure)
  (let ((gv (copy-seq canon-vecs)) (best nil) (best-s -1d0) (best-jg joint-ig))
    (setf (svref gv 0) groups)
    (dolist (ic int-cands (values best best-s best-jg))
      (multiple-value-bind (mg mcnt)
          (if joint-ig (group-rows (list joint-ig (second ic)) (length (second ic))) (grouping (second ic)))
        (when (<= mcnt state-cap)
          (setf (svref gv 1) (second ic))
          (let ((sc (score-word-observations observations gv ipred measure)))
            (when (> sc best-s) (setf best ic best-s sc best-jg mg))))))))

(defun pair-mi-seq-int-words (seq-picks int-cands observations canon-vecs measure state-cap)
  (let* ((has-s2i (some (lambda (o) (and (= (third o) 1) (member 0 (second o)))) observations))
         (ipred (if has-s2i
                    (lambda (ks r) (and (= r 1) (member 0 ks)))
                    (lambda (ks r) (and (member 1 (cons r ks)) (member 0 (cons r ks))))))
         (joint-ig nil) (words '()))
    (dolist (sp seq-picks (nreverse words))
      (destructuring-bind (share term groups table) sp
        (declare (ignore share))
        (multiple-value-bind (best best-s next-jg)
            (best-companion-int-word groups int-cands joint-ig state-cap observations canon-vecs ipred measure)
          (declare (ignore best-s))
          (setf joint-ig next-jg)
          (push (make-word :seq-term term :seq-cells table :int-term (first best) :int-cells (third best)
                           :by-type (cons (list* (seq-of :int) term table)
                                          (if (first best) (list (list* :int (first best) (third best))))))
                words))))))

(defun select-vocab-words (vals-vec tvec observations canon-vecs words repeat cap-labels measure compact-p names)
  (let ((has-s (some (lambda (ob) (or (eql 0 (third ob)) (member 0 (second ob)))) observations))
        (spent 0) (wlist '()))
    (multiple-value-bind (scands ss)
        (if has-s (candidate-words (svref vals-vec 0) (seq-of :int) :max-labels (if compact-p 5 6) :library names) (values '() 0))
      (multiple-value-bind (icands is)
          (candidate-words (svref vals-vec 1) :int :max-labels (if compact-p 6 (min 6 cap-labels)))
        (incf spent (+ ss is))
        (let ((spicks (choose-mi-words-for-tid scands 0 observations canon-vecs (if compact-p (min words 5) words) repeat
                                               :state-cap (if compact-p 40 60) :min-gain (if compact-p 0.015d0 0d0) :compact-p compact-p)))
          (setf wlist (if spicks
                          (pair-mi-seq-int-words spicks icands observations canon-vecs measure (if compact-p 28 56))
                          (install-tid-word-picks '() 1 :int (choose-mi-words-for-tid icands 1 observations canon-vecs words repeat :state-cap 32)))))))
    (loop for k from 3 below (length tvec) do
      (multiple-value-bind (ec es) (candidate-words (svref vals-vec k) (svref tvec k) :max-labels cap-labels :library names)
        (incf spent es)
        (setf wlist (install-tid-word-picks wlist k (svref tvec k)
                                            (choose-mi-words-for-tid ec k observations canon-vecs words repeat :state-cap 32)))))
    (values wlist spent)))

(defun build-vocabulary (raw-names &key (words 6) (repeat 0.3d0) (rows 96) (seed 20261201)
                                         (int-score :bits) (int-labels 8) (replay *use-replay-words*)
                                         (record *record*) types &allow-other-keys)
  "Select up to WORDS (<= 64) predicates over :TRIALS by store mutual information and compile 1-step & multi-step verb tables."
  (let* ((names (first-order-library-names raw-names))
         (t0 (get-internal-real-time)) (cells 0)
         (vtypes (library-vocab-types names types))
         (tvec (coerce (list* (seq-of :int) :int :bool (cddr vtypes)) 'simple-vector))
         (measure (if (eq int-score :bits) #'told-bits #'told-share))
         (*use-replay-words* replay))
    (when (null names)
      (multiple-value-bind (vb vbs) (build-vbundle '() '() '() nil tvec)
        (return-from build-vocabulary
          (make-vocabulary :words '() :tables (make-hash-table :test 'equal) :library '()
                           :vbundle vb :cells vbs :seconds 0d0 :notes '("empty library")))))
    (multiple-value-bind (observations own vals-vec t-spent)
        (experiment-library-trials names rows seed tvec record)
      (incf cells t-spent)
      (let ((canon-vecs (map 'simple-vector #'canonical-type-groups vals-vec tvec)))
        (multiple-value-bind (wlist w-spent)
            (select-vocab-words vals-vec tvec observations canon-vecs words repeat
                                (min int-labels 15) measure (>= (length names) 8) names)
          (incf cells w-spent)
          (multiple-value-bind (vb vb-spent)
              (build-vbundle wlist (append observations own) names (map 'list #'cons tvec vals-vec) tvec)
            (incf cells vb-spent)
            (make-vocabulary :words wlist :tables (build-verb-tables wlist vb)
                             :library names :vbundle vb :cells cells
                             :seconds (/ (- (get-internal-real-time) t0)
                                         (float internal-time-units-per-second))
                             :notes (list (format nil "store MI selector over :trials (~:d transitions, ~d words, states ~a)"
                                                  (length (vb-obs vb)) (length wlist) (vb-merged-sizes vb))))))))))

(defun extend-vocabulary (vocab raw-names)
  "Incrementally probe newly admitted RAW-NAMES on VOCAB's pools via RUN-EXPERIMENT and append
their verb-table hyperedges with 0 dictionary-edit word invalidations (§5.2 #2, §9 Stage 2)."
  (let ((names (first-order-library-names raw-names)))
    (when (or (null vocab) (not (kw-nondegenerate-vbundle-p (vocabulary-vbundle vocab))))
      (let ((v (build-vocabulary names)))
        (return-from extend-vocabulary (values v (vocabulary-cells v)))))
    (let* ((base-vb (vocabulary-vbundle vocab))
           (added (set-difference names (vocabulary-library vocab) :test #'eq)))
      (when (null added) (return-from extend-vocabulary (values vocab 0)))
      (let* ((t0 (get-internal-real-time))
             (known (vb-types base-vb))
             (extra (remove-if (lambda (tp) (find tp known :test #'equal)) (library-vocab-types names)))
             (type-list (remove-duplicates (append (coerce known 'list) extra) :test #'equal :from-end t))
             (new-ops (let ((*library* names))
                        (remove-if-not (lambda (op) (member (op-name op) added :test #'eq))
                                       (op-instances names type-list)))))
        (multiple-value-bind (val-alist ext-words spent)
            (kw-extend-types-words extra 20261216 (copy-list (vb-full-pools base-vb)) (vocabulary-words vocab))
          (multiple-value-bind (new-vb vbs)
              (build-vbundle ext-words (copy-list (vb-obs base-vb)) names val-alist known extra new-ops 256)
            (incf spent vbs)
            (values (make-vocabulary :words ext-words :tables (build-verb-tables ext-words new-vb)
                                     :library names :vbundle new-vb
                                     :cells (+ (vocabulary-cells vocab) spent)
                                     :seconds (+ (vocabulary-seconds vocab)
                                                 (/ (- (get-internal-real-time) t0)
                                                    (float internal-time-units-per-second)))
                                     :notes (append (vocabulary-notes vocab)
                                                    (list (format nil "incremental experiment extension (+~d ops, ~:d cells)"
                                                                  (length added) spent))))
                    spent)))))))

;;; --- 3. Lazy per-row labelling, bitmask target pullbacks, and admissibility (§4.5 Step 4b) ---

(defun kw-eval-slot (vb kind col lvec r)
  (let ((cur (aref lvec r)))
    (cond ((/= cur +kw-uncomputed+) cur)
          ((null kind) (setf (aref lvec r) +kw-wild+))
          (t (multiple-value-bind (lab cost) (kw-cell-label vb kind (svref col r))
               (kw-charge cost)
               (setf (aref lvec r) lab))))))

(defun kw-class-row-label (kws c r)
  (let* ((id (cls-id c)) (rl (setf (kws-row-labs kws) (kw-grow-vec (kws-row-labs kws) id)))
         (vb (kws-vb kws)) (bmap (if (cls-base c) (bank-base-map (kws-bank kws))))
         (col (if bmap (cls-base c) (cls-col c)))
         (vec (or (svref rl id)
                  (setf (svref rl id)
                        (make-array (length col) :element-type '(unsigned-byte 16)
                                                 :initial-element +kw-uncomputed+)))))
    (kw-eval-slot vb (kw-kind-idx vb (cls-type c)) col vec (if bmap (svref bmap r) r))))

(defun kw-target-row-mask (kws aim r)
  "Bitmask of admissible target macrostates on row R for AIM (§4.5 Step 4b)."
  (let* ((vb (kws-vb kws)) (gk (kwa-goal-kind aim)) (full-g (svref (vb-full-masks vb) gk))
         (m (cond ((kwa-target-labs aim)
                   (let ((lab (kw-eval-slot vb gk (problem-target (kwa-problem aim)) (kwa-target-labs aim) r)))
                     (if (< lab (svref (vb-merged-sizes vb) gk)) (ash 1 lab) 0)))
                  ((kwa-target-masks aim) (logand (svref (kwa-target-masks aim) r) full-g))
                  (t 0))))
    (if (zerop m) full-g m)))

(defun kw-row-preimage-mask (lab bvec full-ak seen lseen lcnts cnt)
  (when (>= lab (length bvec)) (return-from kw-row-preimage-mask full-ak))
  (let* ((ib (and lseen (integerp cnt) (<= 0 cnt) (min 8 cnt)))
         (lm (if (and ib (>= (svref lcnts ib) 16) (plusp (svref lseen ib))) (svref lseen ib) -1)))
    (if (logbitp lab (logand seen lm)) (svref bvec lab) 0)))

(defun kw-unary-preimage-masks (vb op target &optional counts)
  "Pull concrete TARGET backward through unary OP's preimage table (and per-length observations
when COUNTS is provided); returns (VALUES MASKS EMPTY-P) (§4.5 Step 4b)."
  (let* ((oid (op-id op))
         (bvec (and (= 1 (op-arity op)) (<= oid (vb-max-op-id vb)) (svref (vb-unary-bvec vb) oid)))
         (ak (and bvec (kw-kind-idx vb (first (op-args op)))))
         (rk (and ak (kw-kind-idx vb (op-res op)))))
    (unless rk (return-from kw-unary-preimage-masks nil))
    (let* ((n (length target)) (full-ak (svref (vb-full-masks vb) ak))
           (seen (svref (vb-unary-seen vb) oid))
           (lseen (and counts (zerop ak) (svref (vb-unary-lseen vb) oid)))
           (masks (make-array n)) (empty nil))
      (dotimes (r n (values masks empty))
        (multiple-value-bind (lab cost) (kw-cell-label vb rk (svref target r))
          (kw-charge cost)
          (let ((m (kw-row-preimage-mask lab bvec full-ak seen lseen
                                         (vb-len-counts vb) (and lseen (svref counts r)))))
            (when (zerop m) (setf empty t m full-ak))
            (setf (svref masks r) m)))))))

(defun kw-init-leaf-meta (kws)
  (unless (eq :unset (kws-base-leaves kws)) (return-from kw-init-leaf-meta nil))
  (let* ((vb (kws-vb kws)) (bank (kws-bank kws)) (n (kws-n kws))
         (op-pres (make-array (1+ (vb-max-op-id vb)) :element-type 'bit :initial-element 0)))
    (loop for op in (fix-operators bank) when (<= (op-id op) (vb-max-op-id vb))
          do (setf (sbit op-pres (op-id op)) 1))
    (setf (kws-op-present kws) op-pres
          (kws-base-leaves kws)
          (loop for c across (bank-all bank)
                when (<= (cls-size c) 1.5d0) when (kw-kind-idx vb (cls-type c)) collect c)
          (kws-late-cols kws)
          (loop for (at term col) in (bank-late-leaves bank)
                for ck = (kw-kind-idx vb (term-type term))
                when (eq :const (term-kind term)) when ck
                  collect (list ck (ceiling at) col
                                (make-array n :element-type '(unsigned-byte 16)
                                              :initial-element +kw-uncomputed+))))))

(defun kw-bank-leaf-states (kws &optional r)
  (let ((vb (kws-vb kws)))
    (nconc (mapcar (lambda (c)
                     (list* (kw-kind-idx vb (cls-type c))
                            (if r (kw-class-row-label kws c r) +kw-wild+)
                            (round (cls-size c))))
                   (kws-base-leaves kws))
           (mapcar (lambda (lc)
                     (list* (first lc)
                            (if r (kw-eval-slot vb (first lc) (third lc) (fourth lc) r) +kw-wild+)
                            (second lc)))
                   (kws-late-cols kws)))))

(defun kw-wild-bounds (kws aim)
  "Exact zero-word-evaluation type-and-arity Knuth bounds per type slot RK when a row's coarse
target mask is FULL-GK (or on :BOOL position aims where concrete row words collapse to H <= 1)."
  (when (kwa-wild-bounds aim) (return-from kw-wild-bounds (kwa-wild-bounds aim)))
  (kw-init-leaf-meta kws)
  (let* ((vb (kws-vb kws)) (gk (kwa-goal-kind aim)) (nk (length (vb-types vb)))
         (out (make-array nk :element-type '(signed-byte 32) :initial-element 0)))
    (multiple-value-bind (g min-k settled fw-w) (kw-forward-dp vb (kws-op-present kws) (kw-bank-leaf-states kws))
      (multiple-value-bind (dvec bw-w)
          (kw-backward-dp vb (kws-op-present kws) g min-k settled gk (svref (vb-full-masks vb) gk))
        (kw-charge (+ fw-w bw-w))
        (loop for rk below nk unless (= rk gk) do
          (setf (aref out rk)
                (kw-pack-bounds (svref (vb-full-masks vb) rk) dvec
                                (svref (vb-offsets vb) rk) (svref (vb-full-masks vb) gk) nil)))
        (setf (kwa-wild-bounds aim) out)))))

(defun kw-row-step-d (kws aim r)
  (when (svref (kwa-row-step-d aim) r) (return-from kw-row-step-d (svref (kwa-row-step-d aim) r)))
  (kw-init-leaf-meta kws)
  (let* ((vb (kws-vb kws)) (gk (kwa-goal-kind aim))
         (dpc (or (search-wake-dp *search*)
                  (setf (search-wake-dp *search*) (make-hash-table :test 'equal))))
         (tmask (kw-target-row-mask kws aim r))
         (lstates (kw-bank-leaf-states kws r))
         (op-pres (kws-op-present kws))
         (dkey (list* op-pres gk tmask lstates))
         (cached (gethash dkey dpc)))
    (when cached
      (kw-charge 1)
      (return-from kw-row-step-d (setf (svref (kwa-row-step-d aim) r) cached)))
    (multiple-value-bind (g min-k settled fw-w) (kw-forward-dp vb op-pres lstates)
      (multiple-value-bind (dvec bw-w) (kw-backward-dp vb op-pres g min-k settled gk tmask)
        (kw-charge (+ fw-w bw-w))
        (setf (gethash dkey dpc) dvec (svref (kwa-row-step-d aim) r) dvec)))))

(defun kw-pack-bounds (mask dvec ork want-mask same-goal)
  (declare (type (simple-array (unsigned-byte 8) (*)) dvec))
  (when (zerop mask) (return-from kw-pack-bounds #xFFFF))
  (let ((lo (if (and same-goal (logtest want-mask mask)) 0 255)) (hi 0))
    (map-set-bits mask (lambda (b)
                         (let ((d (aref dvec (+ ork b))))
                           (setf lo (min lo d) hi (max hi d)))))
    (logior lo (ash hi 8))))

(defun kw-probe-op-bounds (kws aim r rcache oid rk same-goal idx nslots mask)
  (let* ((vb (kws-vb kws))
         (cvec (or (svref rcache oid)
                   (setf (svref rcache oid)
                         (make-array nslots :element-type '(signed-byte 32) :initial-element -1))))
         (packed (aref (the (simple-array (signed-byte 32) (*)) cvec) idx)))
    (charge (search-ledger *search*) :label 1)
    (when (< packed 0)
      (setf packed (kw-pack-bounds mask (kw-row-step-d kws aim r) (svref (vb-offsets vb) rk)
                                   (kw-target-row-mask kws aim r) same-goal)
            (aref cvec idx) packed))
    (values (logand packed #xFF) (ash packed -8))))

(defun kw-op-row-bounds (kws aim op args r)
  (let* ((vb (kws-vb kws)) (oid (op-id op))
         (rk (kw-kind-idx vb (op-res op))) (gk (kwa-goal-kind aim)))
    (when (or (null rk) (null gk) (> oid (vb-max-op-id vb)))
      (return-from kw-op-row-bounds (values 0 255)))
    (when (= (kw-target-row-mask kws aim r) (svref (vb-full-masks vb) gk))
      (kw-charge 1)
      (let ((packed (aref (kw-wild-bounds kws aim) rk)))
        (return-from kw-op-row-bounds (values (logand packed #xFF) (ash packed -8)))))
    (let ((arity (op-arity op)) (full-rk (svref (vb-full-masks vb) rk))
          (same-goal (equal (op-res op) (kwa-goal-type aim)))
          (rcache (or (svref (kwa-row-op-cache aim) r)
                      (setf (svref (kwa-row-op-cache aim) r)
                            (make-array (1+ (vb-max-op-id vb)) :initial-element nil))))
          (fvec (if (= 1 (op-arity op)) (svref (vb-unary-tab vb) oid)))
          (fmat (if (= 2 (op-arity op)) (svref (vb-binary-tab vb) oid))))
      (declare (ignore arity))
      (cond
        (fvec (let ((a0 (kw-class-row-label kws (first args) r)) (m0 (length fvec)))
                (kw-probe-op-bounds kws aim r rcache oid rk same-goal (min a0 m0) (1+ m0)
                                    (if (< a0 m0) (svref fvec a0) full-rk))))
        (fmat (let ((a0 (kw-class-row-label kws (first args) r))
                    (a1 (kw-class-row-label kws (second args) r))
                    (m0 (array-dimension fmat 0)) (m1 (array-dimension fmat 1)))
                (kw-probe-op-bounds kws aim r rcache oid rk same-goal
                                    (+ (* (min a0 m0) (1+ m1)) (min a1 m1)) (* (1+ m0) (1+ m1))
                                    (if (and (< a0 m0) (< a1 m1)) (aref fmat a0 a1) full-rk))))
        (t (values 0 255))))))

(defun kw-pre-check-one (kws aim op args ilev cap n start-row)
  (when (and (equal (op-res op) (kwa-goal-type aim))
             (null (kwa-target-labs aim)) (null (kwa-target-masks aim)))
    (return-from kw-pre-check-one (values (<= ilev cap) ilev n t)))
  (let* ((crows (kwa-check-rows aim)) (lim (if crows (length crows) n))
         (max-need ilev) (any-uncertain nil))
    (declare (type fixnum max-need ilev lim start-row))
    (loop for idx fixnum from (min start-row lim) below lim
          for r fixnum = (if crows (svref crows idx) idx) do
            (multiple-value-bind (lo hi) (kw-op-row-bounds kws aim op args r)
              (setf max-need (max max-need (min 255 (+ ilev (the fixnum lo)))))
              (if (> (+ ilev (the fixnum hi)) cap) (setf any-uncertain t))
              (if (> max-need cap) (return-from kw-pre-check-one (values nil max-need (1+ idx) nil)))))
    (values t ilev lim (not any-uncertain))))

(defun kw-pre-check (kws op args level start-row for-compare)
  (let ((n (kws-n kws)) (cap (if for-compare level (kws-bound kws)))
        (ilev (round level)) (best-need 255) (best-stop start-row))
    (loop for aim in (kws-aims kws)
          when (active-p (kwa-problem aim))
          when (or (not for-compare) (equal (op-res op) (kwa-goal-type aim))) do
            (multiple-value-bind (admit need stop guar) (kw-pre-check-one kws aim op args ilev cap n start-row)
              (if admit (return-from kw-pre-check (values t ilev n (and guar (null (cdr (kws-aims kws)))))))
              (if (< need best-need) (setf best-need need best-stop stop))))
    (values nil best-need best-stop nil)))

(defun kw-aim-row-h (kws aim c r full-gk ck ock mck broken)
  (let ((want-mask (kw-target-row-mask kws aim r)))
    (when (= want-mask full-gk)
      (return-from kw-aim-row-h
        (values (if broken (logand (aref (kw-wild-bounds kws aim) ck) #xFF) 0) broken)))
    (let ((lab (kw-class-row-label kws c r)))
      (when (>= lab mck) (return-from kw-aim-row-h (values 0 broken)))
      (values (aref (the (simple-array (unsigned-byte 8) (*)) (kw-row-step-d kws aim r)) (+ ock lab))
              (or broken (not (logbitp lab want-mask)))))))

(defun kw-judge-one-aim (kws aim c sz ock mck bound n)
  (let* ((vb (kws-vb kws)) (ck (kw-kind-idx vb (cls-type c))) (gk (kwa-goal-kind aim))
         (full-gk (svref (vb-full-masks vb) gk))
         (crows (kwa-check-rows aim)) (lim (if crows (length crows) n))
         (broken (not (equal (cls-type c) (kwa-goal-type aim)))) (max-h 0))
    (when (and (not broken) (null (kwa-target-labs aim)) (null (kwa-target-masks aim)))
      (return-from kw-judge-one-aim (values (<= sz bound) 0)))
    (dotimes (idx lim (values t (if broken max-h 0)))
      (multiple-value-bind (rh rb)
          (kw-aim-row-h kws aim c (if crows (svref crows idx) idx) full-gk ck ock mck broken)
        (setf max-h (max max-h rh) broken rb)
        (when (and broken (> (+ sz max-h) bound))
          (return-from kw-judge-one-aim (values nil max-h)))))))

(defun kw-judge-class-rows (kws c)
  (let* ((vb (kws-vb kws)) (n (kws-n kws)) (sz (round (cls-size c)))
         (ck (kw-kind-idx vb (cls-type c))) (bound (kws-bound kws))
         (live (remove-if-not (lambda (a) (and (active-p (kwa-problem a)) (kwa-goal-kind a))) (kws-aims kws))))
    (when (or (null ck) (null live))
      (setf (svref (kws-h kws) (cls-id c)) 0)
      (return-from kw-judge-class-rows (<= sz bound)))
    (let ((ock (svref (vb-offsets vb) ck)) (mck (svref (vb-merged-sizes vb) ck)) (best-h 255) (ok nil))
      (dolist (aim live)
        (multiple-value-bind (admit h) (kw-judge-one-aim kws aim c sz ock mck bound n)
          (setf best-h (min best-h h) ok (or ok admit))
          (if ok (return))))
      (setf (svref (kws-h kws) (cls-id c)) (mod best-h 255))
      ok)))

;;; --- 4. Sleep/wake bank index management, catch-up, and kernel hooks ---

(defun kw-index-vec (bank type size)
  (let* ((size (float size 1d0)) (key (cons type size)))
    (unless (member size (bank-levels bank))
      (setf (bank-levels bank) (sort (cons size (copy-list (bank-levels bank))) #'<)
            (bank-next bank) nil))
    (or (gethash key (bank-by bank))
        (setf (gethash key (bank-by bank)) (make-array 16 :adjustable t :fill-pointer 0)))))

(defun kw-push-sleep (kws kind need op args level stop)
  (incf (kws-sleep-cnt kws))
  (push (list kind need op args level stop)
        (svref (kws-sleep kws) (min +kw-max-bucket+ (max 0 (round need))))))

(defun kw-aim-check-rows (tmasks full-gk)
  (when tmasks
    (let* ((wild-p (lambda (m) (let ((cm (logand m full-gk))) (or (zerop cm) (= cm full-gk)))))
           (tight (loop for m across tmasks for r from 0 unless (funcall wild-p m) collect r))
           (wild (position-if wild-p tmasks)))
      (coerce (if wild (cons wild tight) tight) 'simple-vector))))

(defun kw-val-bit (vb gk mg full-gk v)
  (multiple-value-bind (lab cost) (kw-cell-label vb gk v)
    (kw-charge cost)
    (if (< lab mg) (ash 1 lab) full-gk)))

(defun kw-fiber-dom-mask (vb gk mg full-gk fib r)
  (let* ((ex (and (fiber-exact fib) (svref (fiber-exact fib) r)))
         (iv (and (eq :int (fiber-type fib)) (fiber-intervals fib) (svref (fiber-intervals fib) r)))
         (cs (or (and (fiber-candidates fib) (svref (fiber-candidates fib) r))
                 (and iv (<= 0 (- (cdr iv) (car iv)) 32) (iota-range-vec (car iv) (cdr iv))))))
    (cond ((and ex (not (none-p ex))) (kw-val-bit vb gk mg full-gk ex))
          ((and cs (<= 1 (length cs) 32))
           (reduce (lambda (acc v) (logior acc (kw-val-bit vb gk mg full-gk v))) cs :initial-value 0))
          (t full-gk))))

(defun kw-fiber-row-mask (vb gk mg full-gk fib r)
  (let* ((fms (fiber-masks fib))
         (b0 (if fms (logand (svref fms r) full-gk) 0))
         (base (if (plusp b0) b0 full-gk))
         (dom (kw-fiber-dom-mask vb gk mg full-gk fib r))
         (hit (logand base dom)))
    (cond ((plusp hit) hit) ((plusp dom) dom) (t full-gk))))

(defun kw-fiber-target-masks (vb gk full-gk fib n)
  (when (and (fiber-constrains-p fib) (= (space-n (fiber-space fib)) n))
    (let ((mg (svref (vb-merged-sizes vb) gk)) (out (make-array n)))
      (dotimes (r n out) (setf (svref out r) (kw-fiber-row-mask vb gk mg full-gk fib r))))))

(defun kw-make-aim (vb p n)
  (let* ((goal (problem-type p)) (gk (kw-kind-idx vb goal))
         (full-gk (and gk (svref (vb-full-masks vb) gk)))
         (exact-p (and gk (not (and (eq goal :bool) (plusp (problem-depth p)) (> n 16)))))
         (has-target (and exact-p (problem-target p)))
         (tmasks (when (and gk (not has-target))
                   (or (and exact-p (kw-fiber-target-masks vb gk full-gk (problem-fiber p) n))
                       (make-array n :initial-element full-gk)))))
    (make-kw-aim :problem p :goal-type goal :goal-kind gk
                 :target-labs (if has-target (make-array n :element-type '(unsigned-byte 16)
                                                           :initial-element +kw-uncomputed+))
                 :target-masks tmasks :check-rows (kw-aim-check-rows tmasks full-gk)
                 :row-step-d (make-array n :initial-element nil)
                 :row-op-cache (make-array n :initial-element nil))))

(defun kw-judge-class (kws c)
  (when (or (kws-off kws) (not (kws-started kws))) (return-from kw-judge-class nil))
  (let* ((id (cls-id c)) (h (setf (kws-h kws) (kw-grow-vec (kws-h kws) id))))
    (cond ((kws-guaranteed kws)
           (setf (kws-guaranteed kws) nil (svref h id) 0))
          ((not (kw-judge-class-rows kws c))
           (decf (fill-pointer (gethash (cons (cls-type c) (cls-size c)) (bank-by (kws-bank kws)))))
           (setf (gethash c (kws-asleep kws)) t)
           (push c (kws-queue kws))))))

(defun kw-wake-one-entry (kws entry bound max-ev)
  (destructuring-bind (kind need op args level stop) entry
    (let ((flev (float level 1d0)))
      (cond
        ((and (not (kws-off kws)) (> need bound))
         (kw-push-sleep kws kind need op args level stop)
         max-ev)
        ((eq kind :cmp)
         (push (list op args level) (kws-woken-cmps kws))
         max-ev)
        ((kws-off kws)
         (kw-index-vec (kws-bank kws) (op-res op) flev)
         (push (list op args t) (gethash flev (kws-woken-evals kws)))
         (max max-ev flev))
        (t (multiple-value-bind (admit new-need new-stop guar) (kw-pre-check kws op args level stop nil)
             (cond (admit
                    (kw-index-vec (kws-bank kws) (op-res op) flev)
                    (push (list op args guar) (gethash flev (kws-woken-evals kws)))
                    (max max-ev flev))
                   (t (if (<= new-need (1+ (round *max-size*)))
                          (kw-push-sleep kws :eval new-need op args level new-stop))
                      max-ev))))))))

(defun kw-wake-buckets (kws bound max-ev)
  (unless (plusp (kws-sleep-cnt kws)) (return-from kw-wake-buckets max-ev))
  (let ((buckets (kws-sleep kws))
        (top-b (if (kws-off kws) +kw-max-bucket+ (min +kw-max-bucket+ (max 0 (round bound)))))
        (old-cmps (kws-woken-cmps kws)))
    (setf (kws-woken-cmps kws) '())
    (loop for b from 0 to top-b
          for entries = (nreverse (shiftf (svref buckets b) '()))
          do (dolist (entry entries)
               (decf (kws-sleep-cnt kws))
               (setf max-ev (kw-wake-one-entry kws entry bound max-ev))))
    (setf (kws-woken-cmps kws) (nconc old-cmps (nreverse (kws-woken-cmps kws)))))
  max-ev)

(defun kw-wake-pass (kws)
  (let ((bank (kws-bank kws)) (marks (make-hash-table :test 'eq))
        (woken 0) (bound (kws-bound kws)))
    (maphash (lambda (k vec) (declare (ignore k)) (setf (gethash vec marks) (length vec))) (bank-by bank))
    (setf (kws-queue kws)
          (delete-if (lambda (c)
                       (cond ((not (gethash c (kws-asleep kws))) t)
                             ((or (kws-off kws) (and (<= (+ (cls-size c) (kw-cls-h kws c)) bound)
                                                     (kw-judge-class-rows kws c)))
                              (remhash c (kws-asleep kws))
                              (vector-push-extend c (kw-index-vec bank (cls-type c) (cls-size c)))
                              (incf woken) t)))
                     (kws-queue kws)))
    (let ((max-ev (kw-wake-buckets kws bound (bank-done bank))))
      (when (or (plusp woken) (kws-woken-cmps kws) (plusp (hash-table-count (kws-woken-evals kws))))
        (setf (bank-next bank) nil (kws-catch kws) (make-kw-catch :top max-ev :marks marks))
        t))))

(defun kw-notice (kws)
  "Register newly attached problems on KWS's shared bank as per-aim mask targets instead of
permanently setting KWS-OFF = T on :TARGET NIL problems (§4.5 Step 4b)."
  (let ((problems (shared-problems (kws-shared kws))) (vb (kws-vb kws)))
    (when (or (kws-off kws) (eq problems (kws-known kws))) (return-from kw-notice nil))
    (let ((new (loop for p in problems unless (member p (kws-known kws)) collect p)))
      (setf (kws-known kws) problems)
      (dolist (p new)
        (cond ((find p (kws-aims kws) :key #'kwa-problem))
              ((null (kw-kind-idx vb (problem-type p)))
               (setf (kws-off kws) t) (fill (kws-h kws) 0))
              (t (push (kw-make-aim vb p (kws-n kws)) (kws-aims kws))
                 (fill (kws-h kws) 0))))
      (and (kws-started kws) (null (kws-catch kws))
           (or (kws-queue kws) (plusp (kws-sleep-cnt kws)))
           (kw-wake-pass kws)))))

(defun kw-ensure-started (kws)
  (when (kws-started kws) (return-from kw-ensure-started nil))
  (kw-notice kws)
  (when (kws-started kws) (return-from kw-ensure-started nil))
  (setf (kws-started kws) t)
  (unless (kws-off kws)
    (let* ((bank (kws-bank kws)) (classes (coerce (bank-all bank) 'list)))
      (clrhash (bank-by bank))
      (dolist (c classes)
        (vector-push-extend c (kw-index-vec bank (cls-type c) (cls-size c)))
        (kw-judge-class kws c)))))

(defun kw-delta-blocks (vectors marks)
  (let* ((k (length vectors))
         (olds (map 'simple-vector (lambda (v) (min (length v) (gethash v marks 0))) vectors)))
    (loop for pivot below k
          when (< (svref olds pivot) (length (svref vectors pivot)))
          when (loop for q below pivot always (plusp (svref olds q)))
            collect (let ((starts (make-array k :initial-element 0))
                          (limits (map 'simple-vector #'length vectors)))
                      (loop for q below pivot do (setf (svref limits q) (svref olds q)))
                      (setf (svref starts pivot) (svref olds pivot))
                      (list vectors starts limits)))))

(defun kw-admit-compare-p (kws op args level)
  (or (kws-off kws)
      (multiple-value-bind (admit need stopped) (kw-pre-check kws op args level 0 t)
        (or admit
            (let ((eff-need (min need (+ (round level) 2))))
              (if (<= eff-need (round *max-size*))
                  (kw-push-sleep kws :cmp eff-need op args level stopped))
              nil)))))

(defun kw-catch-open-split (bank cu level part below)
  (let* ((split (pop (kwc-splits cu))) (op (kwc-op cu))
         (vectors (coerce (mapcar (lambda (tp sz) (classes bank tp sz)) (op-args op) split) 'simple-vector)))
    (unless (or (find 0 vectors :key #'length)
                (and part (not (eq (eq part :with) (and (member below split :test #'=) t)))))
      (let ((blocks (kw-delta-blocks vectors (kwc-marks cu))))
        (if blocks (setf (kwc-cursor cu) (make-cursor :size level :op op :blocks blocks)))))))

(defun kw-catch-next-level (kws cu bank)
  (let ((next (if (kwc-level cu)
                  (least-cost-above bank (kwc-level cu) (bank-levels bank))
                  (first (bank-levels bank)))))
    (when (and next (<= next (kwc-top cu)))
      (let* ((above (and (null (bank-cursor bank)) (level-above bank next)))
             (gs (and above (mapcar #'kwa-goal-type
                                    (remove-if-not (lambda (a) (and (problem-target (kwa-problem a)) (>= (kwa-seen a) above)))
                                                   (kws-aims kws))))))
        (setf (kwc-level cu) (float next 1d0)
              (kwc-stages cu)
              (append (and gs (list (list :compare above :without next gs)))
                      (list (list :store next))
                      (and gs (list (list :compare above :with next gs)))))
        t))))

(defun kw-catch-advance (kws cu)
  (let ((bank (kws-bank kws)))
    (destructuring-bind (&optional kind level part below goals) (kwc-stage cu)
      (cond
        ((kwc-splits cu) (kw-catch-open-split bank cu level part below) t)
        ((kwc-ops cu)
         (let ((op (pop (kwc-ops cu))))
           (cond ((and (eq kind :store) (bank-skip-op bank) (funcall (bank-skip-op bank) op level))
                  (incf (bank-skipped bank)))
                 ((or (eq kind :store) (member (op-res op) goals :test #'equal))
                  (setf (kwc-op cu) op
                        (kwc-splits cu) (level-splits (bank-levels bank) (- level (price (op-name op))) (op-arity op))))))
         t)
        ((kwc-stages cu)
         (setf (kwc-stage cu) (pop (kwc-stages cu)) (kwc-ops cu) (copy-list (fix-operators bank))) t)
        (t (kw-catch-next-level kws cu bank))))))

(defun kw-pop-woken-eval (kws flev)
  (let ((entry (pop (gethash flev (kws-woken-evals kws)))))
    (unless (gethash flev (kws-woken-evals kws)) (remhash flev (kws-woken-evals kws)))
    (setf (kws-guaranteed kws) (third entry))
    (values (first entry) (second entry) flev :store)))

(defun kw-step-catch-cursor (kws cu bank kind level)
  (multiple-value-bind (op args) (raw-next-candidate bank (kwc-cursor cu))
    (cond ((null op) (setf (kwc-cursor cu) nil))
          ((and (eq kind :store) (bank-skip-candidate bank) (funcall (bank-skip-candidate bank) op args))
           (incf (bank-pruned bank)) nil)
          ((or (not (eq kind :compare)) (kw-admit-compare-p kws op args level))
           (list op args level kind)))))

(defun kw-catch-next (kws cu)
  (let ((bank (kws-bank kws)))
    (loop
      (when (kws-woken-cmps kws)
        (destructuring-bind (op args level) (pop (kws-woken-cmps kws))
          (return (values op args level :compare))))
      (let* ((stage (kwc-stage cu)) (kind (first stage)) (level (second stage))
             (flev (if level (float level 1d0))))
        (cond
          ((and (eq kind :store) flev (gethash flev (kws-woken-evals kws)))
           (return (kw-pop-woken-eval kws flev)))
          ((kwc-cursor cu)
           (let ((hit (kw-step-catch-cursor kws cu bank kind level)))
             (if hit (return (values-list hit)))))
          ((not (kw-catch-advance kws cu)) (return nil)))))))

(defun kw-shrink (kws cu c level term)
  (let* ((bank (kws-bank kws))
         (vec (gethash (cons (cls-type c) (cls-size c)) (bank-by bank)))
         (place (if (and vec (not (gethash c (kws-asleep kws)))) (position c vec))))
    (when place
      (replace vec vec :start1 place :start2 (1+ place))
      (decf (fill-pointer vec))
      (let ((mark (gethash vec (kwc-marks cu))))
        (if (and mark (< place mark)) (decf (gethash vec (kwc-marks cu))))))
    (setf (cls-size c) (float level 1d0) (cls-term c) term)
    (when (<= (+ level (kw-cls-h kws c)) (kws-bound kws))
      (remhash c (kws-asleep kws))
      (vector-push-extend c (kw-index-vec bank (cls-type c) level)))))

(defun kw-file-catch-staged (cu bank ledger limit)
  (pay-debt (bank-debt bank) (max 0 (- limit (ledger-total ledger))) ledger :enumerate)
  (if (plusp (bank-debt bank))
      :cutoff
      (let ((saved (bank-cursor bank)) (ev-lev (kwc-eval-level cu)))
        (if ev-lev (setf (bank-cursor bank) (make-cursor :size ev-lev)))
        (unwind-protect (file-candidate bank)
          (setf (bank-cursor bank) saved (kwc-eval-level cu) nil)))))

(defun kw-compare-catch-pending (kws cu ledger)
  (destructuring-bind (op args level) (shiftf (kwc-pending cu) nil)
    (let ((taken nil))
      (dolist (aim (kws-aims kws) taken)
        (let ((p (kwa-problem aim)))
          (when (and (problem-target p) (>= (kwa-seen aim) level)
                     (equal (op-res op) (kwa-goal-type aim)) (active-p p)
                     (comparison-permitted-p p op args))
            (count-try p)
            (multiple-value-bind (fits rows extra)
                (compare-problem-candidate p op args (problem-target p) (problem-n p))
              (charge ledger :compare (+ rows extra))
              (if (and fits (offer p (app-op op (mapcar #'cls-term args))))
                  (setf taken :taken)))))))))

(defun kw-catch-up (kws ledger limit)
  (let ((cu (kws-catch kws)) (bank (kws-bank kws)))
    (loop
      (let ((stop (cond ((bank-staged bank) (kw-file-catch-staged cu bank ledger limit))
                        ((not (kwc-pending cu)) nil)
                        ((>= (ledger-total ledger) limit) :cutoff)
                        (t (kw-compare-catch-pending kws cu ledger)))))
        (if stop (return stop)))
      (multiple-value-bind (op args level kind) (kw-catch-next kws cu)
        (when (null op) (setf (kws-catch kws) nil (bank-next bank) nil) (return :done))
        (if (eq kind :compare)
            (setf (kwc-pending cu) (list op args level))
            (progn (setf (kwc-eval-level cu) level) (stage-candidate bank op args)))))))

(defun kw-min-wake-bound (kws)
  (let* ((limit (1+ (round *max-size*))) (best (1+ limit)))
    (loop for c in (kws-queue kws)
          for need = (+ (round (cls-size c)) (kw-cls-h kws c))
          when (gethash c (kws-asleep kws)) do (setf best (min best need)))
    (when (plusp (kws-sleep-cnt kws))
      (loop for b from 0 below (min best (1+ +kw-max-bucket+))
            when (find :eval (svref (kws-sleep kws) b) :key #'first)
              do (setf best b) (return)))
    (if (<= best limit) best)))

(defun kw-skip-candidate-p (kws op args)
  (cond
    ((kws-off kws) nil)
    ((and (kws-enum-limit kws) (>= (ledger-total (search-ledger *search*)) (kws-enum-limit kws)))
     (setf (kws-guaranteed kws) nil) nil)
    (t (let ((lev (+ (price (op-name op)) (reduce #'+ args :key #'cls-size))))
         (multiple-value-bind (admit need stopped guar) (kw-pre-check kws op args lev 0 nil)
           (cond (admit (setf (kws-guaranteed kws) guar) nil)
                 (t (kw-index-vec (kws-bank kws) (op-res op) lev)
                    (if (or (cdr (kws-aims kws)) (<= lev 4) (<= need (1+ (round *max-size*))))
                        (kw-push-sleep kws :eval need op args lev stopped))
                    t)))))))

(defun kw-exploded-1d-landmark-op-p (op p)
  (let ((e (and (problem-home p) (not (seq-type-p (problem-type p)))
                (gethash (op-name op) (kernel-library-entries *kernel*)))))
    (and e (eq :reflected (entry-note e)) (eq :landmark (entry-origin e))
         (notany (lambda (lf)
                   (let ((tp (term-type (car lf))))
                     (or (and (seq-type-p tp) (seq-type-p (second tp)))
                         (eq :tuple (type-kind tp)))))
                 (problem-leaves p)))))

(defun kw-attach-bank (shared p)
  (unless (and *search* (or (problem-target p) (fiber-constrains-p (problem-fiber p)))
               *use-wake* *vocabulary* *library*
               (null *label-mode*) (not (eq *defer-mode* :labels)))
    (return-from kw-attach-bank nil))
  (let* ((bank (shared-bank shared))
         (has-lib-op (some (lambda (op)
                             (and (library-op-p op) (not (kw-exploded-1d-landmark-op-p op p))))
                           (fix-operators bank)))
         (base-vb (and has-lib-op (vocabulary-vbundle *vocabulary*)))
         (vb (if base-vb (kw-vbundle-for-bank base-vb bank))))
    (unless (and (kw-nondegenerate-vbundle-p vb) (kw-kind-idx vb (problem-type p)))
      (return-from kw-attach-bank nil))
    (let* ((n (space-n (bank-space bank)))
           (kws (make-kw-state :bank bank :shared shared :vb vb :n n))
           (old-new (bank-on-new bank))
           (old-coll (bank-on-collision bank))
           (old-skip (bank-skip-candidate bank))
           (wakes (or (search-wakes *search*)
                      (setf (search-wakes *search*) (make-hash-table :test 'eq)))))
      (setf (gethash bank wakes) kws)
      (push (kw-make-aim vb p n) (kws-aims kws))
      (setf (bank-on-new bank) (lambda (c) (kw-judge-class kws c) (and old-new (funcall old-new c)))
            (bank-on-collision bank)
            (lambda (old op args)
              (let ((cu (kws-catch kws)))
                (if (and cu (kwc-eval-level cu) (< (kwc-eval-level cu) (cls-size old)))
                    (progn (kw-shrink kws cu old (kwc-eval-level cu) (app-op op (mapcar #'cls-term args))) nil)
                    (and old-coll (funcall old-coll old op args)))))
            (bank-skip-candidate bank)
            (lambda (op args)
              (or (and old-skip (funcall old-skip op args)) (kw-skip-candidate-p kws op args))))
      kws)))

(defun kw-bank-state (bank)
  (let ((wakes (and *search* (search-wakes *search*))))
    (and wakes (gethash bank wakes))))

(defun kw-wake-sleeping-ops (bank)
  "Enable newly woken guard-deferred *LIBRARY* operators in BANK's attached wake state (§5.3 #3)."
  (let ((kws (kw-bank-state bank)))
    (when (and kws (not (kws-off kws)))
      (setf (kws-vb kws) (kw-vbundle-for-bank (kws-vb kws) bank)
            (kws-base-leaves kws) :unset
            (kws-late-cols kws) :unset
            (kws-op-present kws) nil)
      (dolist (aim (kws-aims kws))
        (setf (kwa-wild-bounds aim) nil
              (kwa-row-step-d aim) (make-array (kws-n kws) :initial-element nil)
              (kwa-row-op-cache aim) (make-array (kws-n kws) :initial-element nil))))))

(defun kw-sleeping-next-level (bank)
  (let ((kws (kw-bank-state bank)))
    (if (and kws (not (kws-off kws)) (kw-min-wake-bound kws))
        (float (1+ (round (bank-done bank))) 1d0))))

(defun kw-raise-to (kws target-size)
  (when (> target-size (kws-bound kws))
    (setf (kws-bound kws) (float target-size 1d0))
    (kw-wake-pass kws)))

(defun kw-prepare-cursor (kws cursor ledger step-end)
  (kw-ensure-started kws)
  (loop
    (when (and (kws-catch kws) (not (eq :done (kw-catch-up kws ledger (or step-end most-positive-fixnum)))))
      (if step-end (throw 'kw-step-pause :working)))
    (unless (or (kws-catch kws) (kw-notice kws) (kw-raise-to kws (cursor-size cursor)))
      (return)))
  (unless (eq cursor (search-last-cursor *search*))
    (setf (search-last-cursor *search*) cursor)
    (let ((aim (find *stepping* (kws-aims kws) :key #'kwa-problem)))
      (if aim (setf (kwa-seen aim) (max (kwa-seen aim) (cursor-size cursor)))))))

(defun kw-next-candidate (bank cursor)
  (let ((kws (unless (eq cursor (bank-cursor bank)) (kw-bank-state bank))))
    (when (or (null kws) (cursor-every cursor))
      (return-from kw-next-candidate (raw-next-candidate bank cursor)))
    (let ((ledger (search-ledger *search*)) (step-end (search-step-end *search*)))
      (kw-prepare-cursor kws cursor ledger step-end)
      (loop
        (if (and step-end (>= (ledger-total ledger) step-end))
            (throw 'kw-step-pause :working))
        (multiple-value-bind (op args place) (raw-next-candidate bank cursor)
          (if (null op) (return nil))
          (if (kw-admit-compare-p kws op args (cursor-size cursor))
              (return (values op args place))))))))

(defun kw-step-enumerate-once (kws bank max-size ledger limit)
  (let ((cres (if (kws-catch kws) (kw-catch-up kws ledger limit) :done)))
    (unless (eq cres :done) (return-from kw-step-enumerate-once cres)))
  (let* ((in-hand (and (bank-cursor bank) (cursor-size (bank-cursor bank))))
         (next (or in-hand (next-level bank)))
         (to (min max-size (or next max-size))))
    (when (or (kw-notice kws)
              (and next (not in-hand) (<= next max-size)
                   (kw-raise-to kws (or (level-above bank next) (1+ next)))))
      (return-from kw-step-enumerate-once :again))
    (let ((res (raw-enumerate bank to ledger (max 0 (- limit (ledger-total ledger))))))
      (if (or (not (eq res :done)) (>= to max-size)) res :again))))

(defun kw-enumerate (bank max-size ledger budget)
  (let ((kws (kw-bank-state bank)))
    (when (null kws)
      (return-from kw-enumerate (raw-enumerate bank max-size ledger budget)))
    (let ((limit (+ (ledger-total ledger) budget)))
      (kw-ensure-started kws)
      (setf (kws-enum-limit kws) limit)
      (unwind-protect
           (loop for step = (kw-step-enumerate-once kws bank max-size ledger limit)
                 unless (eq step :again) return step)
        (setf (kws-enum-limit kws) nil)))))

(setf *kw-next-level-fn* #'kw-sleeping-next-level
      *kw-next-candidate-fn* #'kw-next-candidate
      *kw-enumerate-fn* #'kw-enumerate)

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

(defvar *use-wake* nil
  "When true and *VOCABULARY* (with a nondegenerate VBUNDLE) and *LIBRARY* are in force without a
1-step *LABEL-MODE* or (*DEFER-MODE* :LABELS) override, use the multi-step wake-sleep store.")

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
  uby-in uby-out bby0 bby1 bby-out)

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

(defun kw-vbundle-type-info (vb type)
  "Return (VALUES FULL-MASK KIND MERGED-SIZE) for TYPE in nondegenerate VB, or NIL."
  (when (kw-nondegenerate-vbundle-p vb)
    (let ((k (kw-kind-idx vb type)))
      (if k (values (svref (vb-full-masks vb) k) k (svref (vb-merged-sizes vb) k))))))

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

(defun kw-sample-op-obs (op aks rk vecs state hts out-vecs &optional (u-cap 2000) (b-cap 512))
  (let ((tuples (if (= 1 (length aks))
                    (loop for x across (subseq (first vecs) 0 (min u-cap (length (first vecs)))) collect (list x))
                    (loop repeat b-cap
                          collect (mapcar (lambda (v) (svref v (random (length v) state))) vecs))))
        (obs '()) (spent 0))
    (dolist (args tuples (values obs spent))
      (let* ((*spent* 0) (*fuel* 10000) (out (apply (op-fn op) args)))
        (incf spent (1+ *spent*))
        (unless (status-p out)
          (push (list op aks rk (mapcar (lambda (k a) (kw-place-pool-val hts out-vecs k a)) aks args)
                      (kw-place-pool-val hts out-vecs rk out))
                obs))))))

(defun kw-sample-grammar-obs (grammar-ops types pools hts out-vecs &optional (u-cap 2000) (b-cap 512))
  (let ((state (sb-ext:seed-random-state 20261207)) (all '()) (spent 0))
    (loop for op in grammar-ops
          for rk = (position (op-res op) types :test #'equal)
          and aks = (kw-type-indices (op-args op) types)
          when rk when (<= 1 (length aks) 2) when (notany #'null aks) do
            (let ((vecs (mapcar (lambda (k) (svref pools k)) aks)))
              (unless (find 0 vecs :key #'length)
                (multiple-value-bind (obs s) (kw-sample-op-obs op aks rk vecs state hts out-vecs u-cap b-cap)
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
  (let ((allow 0) (rem cell))
    (loop while (plusp rem) for low = (logand rem (- rem))
          do (setf allow (logior allow (aref otab jr (1- (integer-length low))))
                   rem (logxor rem low)))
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
              (let ((rem mask))
                (loop while (plusp rem) for low = (logand rem (- rem))
                      for sr = (1- (integer-length low))
                      do (setf (aref bmat1 s1 sr) (logior (aref bmat1 s1 sr) b0)
                               (aref bmat0 s0 sr) (logior (aref bmat0 s0 sr) b1)
                               rem (logxor rem low))))))))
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

(defun kw-sym-kind (sym types nk)
  (or (and (integerp sym) (< -1 sym nk) sym)
      (position (if (eq sym :seq) (seq-of :int) sym) types :test #'equal)))

(defun kw-seed-extra-pool (hts vecs k tp val-alist state)
  (let ((given (cdr (assoc tp val-alist :test #'equal))))
    (when (and given (plusp (length given)))
      (loop for v across given do (kw-place-pool-val hts vecs k v))
      (return-from kw-seed-extra-pool nil))
    (when (probeable-vocab-type-p tp)
      (dotimes (i 32) (kw-place-pool-val hts vecs k (made-up-value tp state))))))

(defun kw-seed-vbundle-pools (types vocab-obs seq-values int-values val-alist max-id)
  (let* ((nk (length types))
         (hts (coerce (loop repeat nk collect (make-hash-table :test 'equalp)) 'simple-vector))
         (vecs (coerce (loop repeat nk collect (make-array 8 :adjustable t :fill-pointer 0)) 'simple-vector))
         (state (sb-ext:seed-random-state 20261211)))
    (loop for v across seq-values do (kw-place-pool-val hts vecs 0 v))
    (loop for v across int-values do (kw-place-pool-val hts vecs 1 v))
    (kw-place-pool-val hts vecs 1 0) (kw-place-pool-val hts vecs 1 1)
    (kw-place-pool-val hts vecs 2 nil) (kw-place-pool-val hts vecs 2 t)
    (loop for k from 3 below nk do (kw-seed-extra-pool hts vecs k (svref types k) val-alist state))
    (values hts vecs
            (loop for (op kinds rk-sym places out) in vocab-obs
                  for rk = (kw-sym-kind rk-sym types nk)
                  and aks = (mapcar (lambda (s) (kw-sym-kind s types nk)) kinds)
                  when rk when (<= 1 (length aks) 2) when (notany #'null aks) when (<= (op-id op) max-id)
                    collect (list op aks rk places out))
            (coerce (loop for k below nk
                          collect (if (= k 2) #(nil t) (coerce (svref vecs k) 'simple-vector)))
                    'simple-vector))))

(defun build-vbundle (words vocab-obs seq-values int-values library-names
                      &optional val-alist tvec extra-types extra-ops sample-cap sizes-cap)
  "Construct a dynamically typed learned-word VBUNDLE (§4.5 Steps 4a & 4b)."
  (let* ((base-list (if tvec (coerce tvec 'list) (append (library-vocab-types library-names) (list :bool))))
         ;; The first occurrence is kept: slots 0 to 2 are read by number, and the index of an
         ;; observation must survive an extension by further types. Keeping the last, as before,
         ;; moved :BOOL behind a third library type.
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
        (kw-seed-vbundle-pools types vocab-obs seq-values int-values val-alist max-id)
      (multiple-value-bind (g-obs g-spent)
          (if (or (eql sample-cap 0) (and (null words) (null extra-types)))
              (values '() 0)
              (kw-sample-grammar-obs ops types sample-pools hts vecs (or sample-cap 2000) (or sample-cap 512)))
        (let ((pricing (make-ledger))      ; the label work of this bundle, returned with G-SPENT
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
              (bmasks (make-array (1+ max-id) :initial-element nil))
              (uedges '()) (bedges '()))
          (loop for sv across (svref sample-pools 0)
                when (simple-vector-p sv) do (incf (svref lcnts (min 8 (length sv)))))
          (dotimes (k nk)
            (multiple-value-bind (ac mc tups tids sz)
                (kw-build-kind-tuples (svref atoms k) (coerce (svref vecs k) 'simple-vector) (svref types k) pricing)
              (when (and sizes-cap (> sz sizes-cap))
                (return-from build-vbundle (values nil (+ g-spent (ledger-total pricing)))))
              (setf (svref atom-cols k) ac (svref merged-cols k) mc
                    (svref state-atoms k) tups (svref tuple-ids k) tids (svref sizes k) sz)))
          (loop for op in ops
                for rk = (position (op-res op) types :test #'equal)
                and aks = (kw-type-indices (op-args op) types)
                and pr = (round (price (op-name op))) and oid = (op-id op)
                when rk when (notany #'null aks) do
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
          (let ((all-entries (nconc valid g-obs))
                (full (map 'simple-vector (lambda (sz) (1- (ash 1 sz))) sizes)))
            (kw-record-obs all-entries utab ucnt ugrids uacnts unrs bmasks atom-cols merged-cols sizes
                           ulseen (svref sample-pools 0))
            (let ((comp-u (mapcar (lambda (u) (kw-compile-unary-edge u sizes full state-atoms utab ubvec useen))
                                  (nreverse uedges)))
                  (comp-b (mapcar (lambda (b) (kw-compile-binary-edge b sizes full state-atoms bmasks btab))
                                  (nreverse bedges))))
              (multiple-value-bind (uin uout b0 b1 bout) (kw-index-edges comp-u comp-b nk)
                (multiple-value-bind (off tot) (kw-compute-offsets sizes)
                  (values (make-vbundle :types types :words words :library library-names
                                        :pools (map 'simple-vector (lambda (v) (subseq v 0 (min 256 (length v)))) sample-pools)
                                        :atoms atoms :merged-sizes sizes :full-masks full :tuple-ids tuple-ids
                                        :offsets off :total tot :max-op-id max-id
                                        :unary-tab utab :unary-bvec ubvec :unary-seen useen
                                        :unary-lseen ulseen :len-counts lcnts :binary-tab btab
                                        :uby-in uin :uby-out uout :bby0 b0 :bby1 b1 :bby-out bout)
                          (+ g-spent (ledger-total pricing)) all-entries
                          (coerce (svref vecs 0) 'simple-vector)
                          (coerce (svref vecs 1) 'simple-vector)
                          ;; every pool with its type, in slot order: what a second bundle
                          ;; over the same observations must be built from
                          (map 'list (lambda (tp v) (cons tp (coerce v 'simple-vector))) types vecs)))))))))))

(defun kw-extend-type-words (tp state ext-words)
  (let ((vals (coerce (loop repeat 32 collect (made-up-value tp state)) 'simple-vector)))
    (multiple-value-bind (cands cspent) (candidate-words vals tp :max-cost 4 :max-labels 8)
      (loop for (tm nil tbl) in (subseq cands 0 (min 2 (length cands))) for j from 0 do
        (if (>= j (length ext-words)) (setf ext-words (append ext-words (list (make-word)))))
        (push (list* tp tm tbl) (word-by-type (nth j ext-words))))
      (values vals ext-words cspent))))

(defun kw-vbundle-for-bank (vb bank)
  "Lazily extend VB with type slots, words, and verb-table edges for any concrete types or newly
defined *LIBRARY* operators in (FIX-OPERATORS BANK) not yet present in VB (§2.3 #5, §4.5-§4.6)."
  (let ((extra '()) (new-ops '()) (known (vb-types vb)))
    (dolist (op (fix-operators bank))
      (if (> (op-id op) (vb-max-op-id vb)) (push op new-ops))
      (loop for tp in (cons (op-res op) (op-args op))
            when tp unless (fn-type-p tp) unless (find tp known :test #'equal)
            do (pushnew tp extra :test #'equal)))
    (when (and (null extra) (null new-ops)) (return-from kw-vbundle-for-bank vb))
    (setf extra (nreverse extra) new-ops (nreverse new-ops))
    (let* ((ckey (list* vb extra (mapcar #'op-id new-ops)))       ; VB itself: EQUAL compares it by EQ
           (cached (and *wake-extensions* (gethash ckey *wake-extensions*))))
      (when cached (return-from kw-vbundle-for-bank cached))
      (let ((state (sb-ext:seed-random-state 20261212))
            (val-alist (map 'list #'cons known (vb-pools vb)))
            (ext-words (mapcar #'copy-word (vb-words vb)))
            (spent 0))
        (loop for tp in extra when (probeable-vocab-type-p tp) do
          (multiple-value-bind (vals nw cs) (kw-extend-type-words tp state ext-words)
            (push (cons tp vals) val-alist) (setf ext-words nw) (incf spent cs)))
        (multiple-value-bind (ext-vb vb-spent)
            (build-vbundle ext-words '() (svref (vb-pools vb) 0) (svref (vb-pools vb) 1)
                           (vb-library vb) val-alist known extra (fix-operators bank))
          (kw-charge (+ spent vb-spent))
          (when *wake-extensions* (setf (gethash ckey *wake-extensions*) ext-vb))
          ext-vb)))))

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

;;; --- 2b. Compact 12-bank Knuth replay word chooser (§4.5 Step 4c) ---

(defun kw-class-ancestors (c t->c top &optional acc)
  (when (eq :app (term-kind (cls-term c)))
    (loop for a in (term-args (cls-term c)) for p = (gethash a t->c)
          when p when (< (round (cls-size p)) top) unless (member p acc :test #'eq)
            do (setf acc (kw-class-ancestors p t->c top (cons p acc)))))
  acc)

(defun kw-play-col (rows fn)
  (let ((v (make-array rows)))
    (dotimes (r rows v) (setf (svref v r) (funcall fn)))))

(defun kw-build-one-play-bank (names bi state)
  (let* ((rows 4) (top (if (< bi 1) 4 3))
         (bank (make-bank (make-space rows :name :play) (append *grammar* names)
                          :types (list (seq-of :int) :int :bool)))
         (ledger (make-ledger)) (t->c (make-hash-table :test 'eq))
         (below '()) (at-top '()) (b-w 0))
    (add-leaf bank (var 'xs (seq-of :int)) (kw-play-col rows (lambda () (probe-sequence state))))
    (when (>= bi 9)
      (add-leaf bank (var 'ys (seq-of :int)) (kw-play-col rows (lambda () (probe-sequence state))))
      (add-leaf bank (var 'n :int) (kw-play-col rows (lambda () (- (random 19 state) 9)))))
    (mapc (lambda (c) (add-constant bank c :int)) (cdr (assoc :int *constants*)))
    (let ((*library* names)) (enumerate bank top ledger most-positive-fixnum))
    (loop for c across (bank-all bank) for sz = (round (cls-size c)) and tm = (cls-term c)
          for app-p = (eq :app (term-kind tm)) do
            (setf (gethash tm t->c) c)
            (cond ((< sz top)
                   (let ((w (if (and app-p (member (op-name (term-head tm)) names)) 96 8)))
                     (incf b-w (* 49 w))
                     (push (list c (if app-p (remove nil (mapcar (lambda (a) (gethash a t->c)) (term-args tm)))) w)
                           below)))
                  ((not (eq (cls-type c) :bool)) (push c at-top))))
    (let* ((tv (coerce (nreverse at-top) 'simple-vector))
           (picked (loop for i below (min 4 (length tv))
                         do (rotatef (svref tv i) (svref tv (+ i (random (- (length tv) i) state))))
                         collect (cons (svref tv i) (kw-class-ancestors (svref tv i) t->c top)))))
      (values (list bank (nreverse below) picked (float top 1d0))
              (ledger-total ledger) (* (length picked) b-w)))))

(defun kw-make-play-banks (names seed)
  "Build 12 synthetic play banks (9 unary, 3 multi-leaf; 4 rows) for Step 4c's replay judge."
  (let ((state (sb-ext:seed-random-state (+ seed 7))) (out '()) (spent 0) (tbase 0d0))
    (dotimes (bi 12 (values (nreverse out) spent (max 1d0 tbase)))
      (multiple-value-bind (entry s bw) (kw-build-one-play-bank names bi state)
        (push entry out) (incf spent s) (incf tbase bw)))))

(defun kw-verify-play-loss-zero (vb pbanks)
  (loop for (bank nil targets bnd) in pbanks
        for kws = (make-kw-state :bank bank :vb vb :n 4 :bound bnd
                                 :h (make-array (1+ (length (bank-all bank))) :initial-element 0))
        collect (cons kws
                      (loop for (tgt . ancs) in targets
                            for aim = (list (kw-make-aim vb (%make-problem :space (bank-space bank)
                                                                           :type (cls-type tgt) :target (cls-col tgt))
                                                         4))
                            do (fill (kws-h kws) 0) (setf (kws-aims kws) aim)
                               (unless (every (lambda (a) (kw-judge-class-rows kws a)) ancs)
                                 (return-from kw-verify-play-loss-zero nil))
                            collect aim))))

(defun kw-score-one-play-aim (kws aim below awake)
  (fill (kws-h kws) 0) (setf (kws-aims kws) aim) (fill awake 0)
  (let ((kept 0d0))
    (loop for (c ps w) in below
          when (every (lambda (p) (= 1 (sbit awake (cls-id p)))) ps) do
            (incf kept w)
            (when (kw-judge-class-rows kws c)
              (setf (sbit awake (cls-id c)) 1) (incf kept (* 48 w))))
    kept))

(defun kw-judge-replay-words (wlist pbanks tbase cap-ratio obs pools names)
  "Replay WAKE's own KW-JUDGE-CLASS-ROWS across PBANKS; returns (kept+4*label_cells)/tbase if loss = 0.
POOLS is an alist from each type slot to its values, as BUILD-VBUNDLE returns it: the indices in
OBS are positions in these pools, so the bundle judged here is built over the same slots."
  (multiple-value-bind (vb vspent)
      (build-vbundle wlist obs (cdar pools) (cdadr pools) names pools (mapcar #'car pools) nil nil 0 96)
    (unless vb (return-from kw-judge-replay-words (values nil vspent)))
    (let* ((*search* (make-search-state))
           (states (kw-verify-play-loss-zero vb pbanks)))
      (unless states
        (return-from kw-judge-replay-words (values nil (+ vspent (ledger-total (search-ledger *search*))))))
      (let ((kept 0d0) (cap (if cap-ratio (* cap-ratio tbase))))
        (loop for (bank below) in pbanks for (kws . aims) in states
              for awake = (make-array (1+ (length (bank-all bank))) :element-type 'bit) do
                (dolist (aim aims)
                  (incf kept (kw-score-one-play-aim kws aim below awake))
                  (when (and cap (>= (+ kept (* 4d0 (ledger-count (search-ledger *search*) :label))) cap))
                    (return-from kw-judge-replay-words
                      (values nil (+ vspent (ledger-total (search-ledger *search*))))))))
        (values (/ (+ kept (* 4d0 (ledger-count (search-ledger *search*) :label))) tbase)
                (+ vspent (ledger-total (search-ledger *search*))))))))

(defun kw-pick-next-replay-word (pool chosen cur pbanks tbase pre-obs pools names)
  (let ((best nil) (bc cur) (spent 0))
    (loop for cand in (rest pool) unless (member cand chosen :test #'eq) do
      (multiple-value-bind (c cs)
          (kw-judge-replay-words (mapcar #'first (append (reverse chosen) (list cand)))
                                 pbanks tbase (- bc 0.0005d0) pre-obs pools names)
        (incf spent cs)
        (if (and c (< c (- bc 0.0005d0))) (setf bc c best cand))))
    (values best bc spent)))

(defun kw-choose-replay-words (seq-cands int-cands observations canon-vecs values types names max-words seed)
  "Select up to MAX-WORDS sequence/integer words via 12-bank Knuth replay (loss = 0; §4.5 Step 4c).
VALUES holds the pool of each type slot and TYPES the slots, as COLLECT-VOCAB-OBSERVATIONS left them."
  (when (or (zerop (length (svref values 0))) (zerop (length (svref values 1))))
    (return-from kw-choose-replay-words (values nil 0 nil)))
  (let* ((prim-p (lambda (c) (subsetp (term-operators (first c)) '(length at + - * / mod < = try))))
         (lib-s (remove-if prim-p seq-cands))
         (top-s (append (choose-words-for-tid (remove-if-not prim-p seq-cands) 0 observations canon-vecs (if lib-s 5 8) 0.3d0)
                        (choose-words-for-tid lib-s 0 observations canon-vecs 4 0.3d0)))
         (top-i (mapcar #'rest (choose-words-for-tid int-cands 1 observations canon-vecs 5 0.25d0 #'told-bits))))
    (when (or (null top-s) (null top-i))
      (return-from kw-choose-replay-words (values nil 0 nil)))
    (let ((pool (pair-seq-int-words top-s top-i observations canon-vecs #'told-bits (length types)))
          (*kw-atom-eval-cache* (make-hash-table :test 'eq)))
      (multiple-value-bind (vb0 s0 pre-obs pre-seq pre-int pools)
          (build-vbundle (list (first (first pool))) observations (svref values 0) (svref values 1)
                         names (map 'list #'cons types values) types nil nil 256)
        (declare (ignore vb0 pre-seq pre-int))
        (multiple-value-bind (pbanks spent tbase) (kw-make-play-banks names seed)
          (incf spent s0)
          (let ((chosen (list (first pool))))
            (multiple-value-bind (cur c0)
                (kw-judge-replay-words (list (first (first chosen))) pbanks tbase nil pre-obs pools names)
              (incf spent c0)
              (dotimes (step (if cur (min 5 (1- max-words)) 0))
                (multiple-value-bind (best bc cs)
                    (kw-pick-next-replay-word pool chosen cur pbanks tbase pre-obs pools names)
                  (incf spent cs)
                  (unless best (return))
                  (push best chosen) (setf cur bc)))
              (unless (and cur (cdr chosen))
                (return-from kw-choose-replay-words (values nil spent nil)))
              (let ((res (nreverse chosen)))
                (values res spent
                        (format nil "12-bank Knuth replay chooser (loss 0, cost ~,3f): ~{~a~^, ~}"
                                cur (mapcar (lambda (x) (word-seq-term (first x))) res)))))))))))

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

(defun kw-expected-h (vb &key (library (if vb (vb-library vb))) (pairs 64) (seed 20261215))
  "Estimate net expected multi-step Knuth distance E[H] across sampled probe pairs on VB, scaled by
VB's operator coverage of LIBRARY (docs/coarsening_physics_and_biology.md §4.6 Stage 5)."
  (unless (and (kw-nondegenerate-vbundle-p vb) (>= (length (svref (vb-pools vb) 0)) 2))
    (return-from kw-expected-h 0d0))
  (let* ((seqs (svref (vb-pools vb) 0)) (ns (length seqs))
         (state (sb-ext:seed-random-state seed))
         (op-pres (make-array (1+ (vb-max-op-id vb)) :element-type 'bit :initial-element 1))
         (m0 (svref (vb-merged-sizes vb) 0)) (full0 (svref (vb-full-masks vb) 0))
         (off0 (svref (vb-offsets vb) 0)) (sum-h 0d0) (sum-cost 0d0)
         (lib (or library (vb-library vb)))
         (cov (/ (count-if (lambda (nm) (member nm (vb-library vb) :test #'eq)) lib)
                 (float (max 1 (length lib)) 1d0))))
    (dotimes (i pairs (* cov (max 0d0 (- (/ sum-h pairs) (* 0.02d0 (/ sum-cost pairs))))))
      (multiple-value-bind (lin cin) (kw-cell-label vb 0 (svref seqs (random ns state)))
        (multiple-value-bind (lout cout) (kw-cell-label vb 0 (svref seqs (random ns state)))
          (incf sum-cost (+ cin cout))
          (multiple-value-bind (g min-k settled)
              (kw-forward-dp vb op-pres (list (list* 0 lin 1) (list* 1 0 1)))
            (let ((dvec (kw-backward-dp vb op-pres g min-k settled 0 (if (< lout m0) (ash 1 lout) full0))))
              (unless (or (>= lin m0) (= lin lout))
                (incf sum-h (min 14 (aref dvec (+ off0 lin))))))))))))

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

(defun kw-wild-bounds (kws aim)
  "Exact zero-word-evaluation type-and-arity Knuth bounds per type slot RK when a row's coarse
target mask is FULL-GK (or on :BOOL position aims where concrete row words collapse to H <= 1)."
  (when (kwa-wild-bounds aim) (return-from kw-wild-bounds (kwa-wild-bounds aim)))
  (kw-init-leaf-meta kws)
  (let* ((vb (kws-vb kws)) (gk (kwa-goal-kind aim)) (nk (length (vb-types vb)))
         (out (make-array nk :element-type '(signed-byte 32) :initial-element 0))
         (wstates (nconc (mapcar (lambda (c) (list* (kw-kind-idx vb (cls-type c)) +kw-wild+ (round (cls-size c))))
                                 (kws-base-leaves kws))
                         (mapcar (lambda (lc) (list* (first lc) +kw-wild+ (second lc)))
                                 (kws-late-cols kws)))))
    (multiple-value-bind (g min-k settled fw-w) (kw-forward-dp vb (kws-op-present kws) wstates)
      (multiple-value-bind (dvec bw-w)
          (kw-backward-dp vb (kws-op-present kws) g min-k settled gk (svref (vb-full-masks vb) gk))
        (kw-charge (+ fw-w bw-w))
        (loop for rk below nk unless (= rk gk) do
          (setf (aref out rk)
                (kw-pack-bounds (svref (vb-full-masks vb) rk) (svref (vb-full-masks vb) rk)
                                dvec (svref (vb-offsets vb) rk) (svref (vb-merged-sizes vb) rk)
                                (svref (vb-full-masks vb) gk) nil)))
        (setf (kwa-wild-bounds aim) out)))))

(defun kw-row-step-d (kws aim r)
  (when (svref (kwa-row-step-d aim) r) (return-from kw-row-step-d (svref (kwa-row-step-d aim) r)))
  (kw-init-leaf-meta kws)
  (let* ((vb (kws-vb kws)) (gk (kwa-goal-kind aim))
         (dpc (or (search-wake-dp *search*)
                  (setf (search-wake-dp *search*) (make-hash-table :test 'equal))))
         (tmask (kw-target-row-mask kws aim r))
         (lstates (nconc (mapcar (lambda (c)
                                   (list* (kw-kind-idx vb (cls-type c))
                                          (kw-class-row-label kws c r) (round (cls-size c))))
                                 (kws-base-leaves kws))
                         (mapcar (lambda (lc)
                                   (list* (first lc) (kw-eval-slot vb (first lc) (third lc) (fourth lc) r) (second lc)))
                                 (kws-late-cols kws))))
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

(defun kw-pack-bounds (mask full-rk dvec ork mrk want-mask same-goal)
  (declare (type (simple-array (unsigned-byte 8) (*)) dvec) (ignore full-rk mrk))
  (when (zerop mask) (return-from kw-pack-bounds #xFFFF))
  (let ((lo (if (and same-goal (logtest want-mask mask)) 0 255)) (hi 0) (rem mask))
    (loop while (plusp rem) for low = (logand rem (- rem))
          for d = (aref dvec (+ ork (1- (integer-length low))))
          do (setf lo (min lo d) hi (max hi d) rem (logxor rem low)))
    (logior lo (ash hi 8))))

(defun kw-probe-op-bounds (kws aim r rcache oid rk same-goal idx nslots mask)
  (let* ((vb (kws-vb kws))
         (cvec (or (svref rcache oid)
                   (setf (svref rcache oid)
                         (make-array nslots :element-type '(signed-byte 32) :initial-element -1))))
         (packed (aref (the (simple-array (signed-byte 32) (*)) cvec) idx)))
    (charge (search-ledger *search*) :label 1)
    (when (< packed 0)
      (setf packed (kw-pack-bounds mask (svref (vb-full-masks vb) rk) (kw-row-step-d kws aim r)
                                   (svref (vb-offsets vb) rk) (svref (vb-merged-sizes vb) rk)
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

(defun kw-make-aim (vb p n)
  (let* ((goal (problem-type p)) (gk (kw-kind-idx vb goal))
         (full-gk (and gk (svref (vb-full-masks vb) gk)))
         (exact-p (and gk (not (and (eq goal :bool) (plusp (problem-depth p)) (> n 16)))))
         (has-target (and exact-p (problem-target p)))
         (tmasks (when (and gk (not has-target))
                   (if (and exact-p (eql (length (problem-target-mask p)) n))
                       (problem-target-mask p)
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
  (when (plusp (kws-sleep-cnt kws))
    (let ((buckets (kws-sleep kws))
          (top-b (if (kws-off kws) +kw-max-bucket+ (min +kw-max-bucket+ (max 0 (round bound)))))
          (old-cmps (kws-woken-cmps kws)))
      (setf (kws-woken-cmps kws) '())
      (loop for b from 0 to top-b
            for entries = (nreverse (shiftf (svref buckets b) '()))
            do (dolist (entry entries)
                 (decf (kws-sleep-cnt kws))
                 (setf max-ev (kw-wake-one-entry kws entry bound max-ev))))
      (setf (kws-woken-cmps kws) (nconc old-cmps (nreverse (kws-woken-cmps kws))))))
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
      (let* ((above (if (null (bank-cursor bank)) (level-above bank next)))
             (gs (if above (loop for aim in (kws-aims kws)
                                 when (problem-target (kwa-problem aim)) when (>= (kwa-seen aim) above)
                                   collect (kwa-goal-type aim)))))
        (setf (kwc-level cu) (float next 1d0)
              (kwc-stages cu)
              (append (if gs (list (list :compare above :without next gs)))
                      (list (list :store next))
                      (if gs (list (list :compare above :with next gs)))))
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
      (loop for aim in (kws-aims kws) for p = (kwa-problem aim)
            when (problem-target p) when (>= (kwa-seen aim) level)
            when (equal (op-res op) (kwa-goal-type aim)) when (active-p p)
            when (comparison-permitted-p p op args) do   ; a replay entry only answers a root (synth.lisp)
              (count-try p)
              (multiple-value-bind (fits rows extra)
                  (compare-problem-candidate p op args (problem-target p) (problem-n p))
                (charge ledger :compare (+ rows extra))
                (if (and fits (offer p (app-op op (mapcar #'cls-term args)))) (setf taken t))))
      (if taken :taken))))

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

(defun kw-attach-bank (shared p)
  (unless (and *search* (or (problem-target p) (problem-target-mask p))
               *use-wake* *vocabulary* *library*
               (null *label-mode*) (not (eq *defer-mode* :labels)))
    (return-from kw-attach-bank nil))
  (let* ((bank (shared-bank shared))
         (base-vb (vocabulary-vbundle *vocabulary*))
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

(defun kw-enumerate-loop (kws bank max-size ledger limit)
  (loop
    (let ((cres (if (kws-catch kws) (kw-catch-up kws ledger limit) :done)))
      (unless (eq cres :done) (return cres)))
    (let* ((in-hand (and (bank-cursor bank) (cursor-size (bank-cursor bank))))
           (next (or in-hand (next-level bank)))
           (to (min max-size (or next max-size))))
      (unless (or (kw-notice kws)
                  (and next (not in-hand) (<= next max-size)
                       (kw-raise-to kws (or (level-above bank next) (1+ next)))))
        (let ((res (raw-enumerate bank to ledger (max 0 (- limit (ledger-total ledger))))))
          (if (or (not (eq res :done)) (>= to max-size)) (return res)))))))

(defun kw-enumerate (bank max-size ledger budget)
  (let ((kws (kw-bank-state bank)))
    (when (null kws)
      (return-from kw-enumerate (raw-enumerate bank max-size ledger budget)))
    (let ((limit (+ (ledger-total ledger) budget)))
      (kw-ensure-started kws)
      (setf (kws-enum-limit kws) limit)
      (unwind-protect (kw-enumerate-loop kws bank max-size ledger limit)
        (setf (kws-enum-limit kws) nil)))))

(setf *kw-next-level-fn* #'kw-sleeping-next-level
      *kw-next-candidate-fn* #'kw-next-candidate
      *kw-enumerate-fn* #'kw-enumerate)

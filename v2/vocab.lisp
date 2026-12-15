(in-package #:lisploop2)

;;; Words and verb tables (docs/plan_v2c.md §§6.4-6.5; docs/coarsening_physics_and_biology.md §4.5).
;;;
;;; Stage 4 extensions (§4.5 Steps 4a and 4c):
;;;   - Step 4a: Dynamic concrete data types beyond ((:seq :int) :int :bool) indexed uniformly,
;;;     plus cross-signature word scoring backed by a canonical <=8-bucket partition so
;;;     (:seq -> :int) landmarks and mixed-arity ((:seq, :int) -> :seq) ops choose nondegenerate words.
;;;   - Step 4c: VM-metered 1-pass scalar *library* summaries in CANDIDATE-WORDS (capped on a
;;;     96-value probe subsample), paired with a 12-bank Knuth replay chooser on >=8-op libraries.

(defstruct word
  seq-term seq-cells
  int-term int-cells
  (by-type '()))

(defun word-entries (word)
  (append (word-by-type word)
          (list (list* (seq-of :int) (word-seq-term word) (word-seq-cells word))
                (list* :int (word-int-term word) (word-int-cells word)))))

(defun word-entry-for-type (word type)
  (let ((hit (assoc type (word-entries word) :test #'equal)))
    (values (second hit) (cddr hit))))

(defstruct vocabulary
  words tables library dictionary (reads :unset)
  (fast (make-hash-table :test 'eq))
  vbundle cells seconds notes)

(defun vocabulary-definitions (voc)
  ;; Some words call learned summaries. They need not have a verb table
  ;; themselves. Retain the overloads, including their transitive reads.
  (when (eq :unset (vocabulary-reads voc))
    (setf (vocabulary-reads voc)
          (remove-duplicates
           (loop for w in (vocabulary-words voc) append
             (loop for (nil term) in (word-entries w) when term append
               (if (consp term) (loop for tm in term append (term-definitions tm)) (term-definitions term)))))))
  (vocabulary-reads voc))

(defun word-dictionary (voc)
  "Portable identity of the word features in PROBLEM-SIGNATURE. Equal programs
with different cell labels do not give interchangeable NONZERO bits."
  (labels ((code (tm) (if (consp tm) (mapcar #'term->sexp tm) (and tm (term->sexp tm))))
           (table (ht)
             (when ht
               (sort (loop for k being the hash-keys in ht using (hash-value v)
                           collect (list k (if (hash-table-p v) (table v) v)))
                     #'string< :key (lambda (pair) (prin1-to-string (first pair)))))))
    (and voc
         (or (vocabulary-dictionary voc)
             (setf (vocabulary-dictionary voc)
                   (list
                    (loop for w in (vocabulary-words voc) repeat 6 collect
                      (loop for (type tm . ht) in (remove-duplicates (word-entries w)
                                                        :from-end t :key #'car :test #'equal)
                            when tm collect (list type (code tm) (table ht))))
                    (loop for def in (vocabulary-definitions voc)
                          for e = (gethash (opdef-name def) (kernel-library-entries *kernel*))
                          when (and e (eq def (entry-definition e)))
                            collect (list (entry-name e) (entry-params e) (entry-returns e)
                                          (entry-program e)))))))))

(defconstant +other+ 15 "The label of a value that the probes never showed.")
(defvar *use-wake* nil)
(defvar *use-replay-words* t
  "When true, admit 1-pass scalar *LIBRARY* summaries into CANDIDATE-WORDS and select word tuples
on >=8-op libraries via the 12-bank Knuth replay judge (§4.5 Step 4c).")

;;; --- 1. Dynamic active types and synthetic probe rows (§4.5 Step 4a) ---

(defun probe-sequence (state)
  (coerce (loop repeat (random 8 state) collect (- (random 19 state) 9)) 'simple-vector))

(defun default-vocab-type (pattern)
  (cond ((type-variable-p pattern) :int)
        ((atom pattern) pattern)
        (t (mapcar #'default-vocab-type pattern))))

(defun probeable-vocab-type-p (type)
  (case (type-kind type)
    ((:int :bool :gf) t)
    (:seq (probeable-vocab-type-p (second type)))
    (:tuple (every #'probeable-vocab-type-p (rest type)))))

(defun library-vocab-types (names &optional extra-types include-bool-args)
  "Ordered concrete non-function data types active across NAMES and EXTRA-TYPES, keeping
(:SEQ :INT) and :INT first so standard libraries preserve exact probe PRNG streams (§4.5 Step 4a)."
  (let* ((defs (loop for nm in names append (remove-if-not #'in-scope-p (gethash nm (kernel-opdefs *kernel*)))))
         (arg-tps (mapcar #'default-vocab-type (loop for d in defs append (opdef-args d))))
         (res-tps (mapcar #'default-vocab-type (append (mapcar #'opdef-res defs) (remove nil extra-types))))
         (raw (append (if include-bool-args arg-tps (remove :bool arg-tps)) (remove :bool res-tps))))
    (remove-duplicates (append (list (seq-of :int) :int) (remove-if #'fn-type-p raw))
                       :test #'equal :from-end t)))

(defun observe-library (names &key (rows 96) (max-cost 3) (per-operator 8) (seed 20261201) types)
  "Run NAMES on ROWS made-up rows of two sequences, two integers, and any extra active data types."
  (let* ((state (sb-ext:seed-random-state seed))
         (probe-types (library-vocab-types names types t))
         (bank (make-bank (make-space rows :name :probes) names))
         (seen (make-hash-table :test 'eq)) (kept (make-hash-table :test 'eq))
         (ledger (make-ledger)))
    (flet ((col (fn) (let ((v (make-array rows))) (dotimes (r rows v) (setf (svref v r) (funcall fn))))))
      (add-leaf bank (var 'xs (seq-of :int)) (col (lambda () (probe-sequence state))))
      (add-leaf bank (var 'ys (seq-of :int)) (col (lambda () (probe-sequence state))))
      (add-leaf bank (var 'n :int) (col (lambda () (- (random 19 state) 9))))
      (add-leaf bank (var 'm :int) (col (lambda () (- (random 19 state) 9))))
      (loop for tp in (cddr probe-types) for k from 0 when (probeable-vocab-type-p tp) do
        (dotimes (side 2)
          (add-leaf bank (var (intern (format nil "E~d_~d" k side) '#:lisploop2) tp)
                    (col (lambda () (made-up-value tp state)))))))
    (setf (bank-on-evaluate bank)
          (lambda (op args buffer)
            (let ((count (incf (gethash op seen 0)))
                  (sample (or (gethash op kept)
                              (setf (gethash op kept) (make-array per-operator :fill-pointer 0)))))
              (if (< (length sample) per-operator)
                  (vector-push (cons (mapcar #'cls-col args) (copy-seq buffer)) sample)
                  (let ((slot (random count state)))
                    (if (< slot per-operator)
                        (setf (aref sample slot) (cons (mapcar #'cls-col args) (copy-seq buffer)))))))))
    (let ((*library* names)) (enumerate bank max-cost ledger most-positive-fixnum))
    (values kept (ledger-total ledger))))

;;; --- 2. Candidate words with VM-metered 1-pass *library* summaries (§4.5 Steps 4a & 4c) ---

(defun cell-label-key (cell) (if (status-p cell) :no-value cell))

(defun grouping (column)
  (let ((ids (make-hash-table)) (out (make-array (length column))))
    (dotimes (i (length column) (values out (hash-table-count ids) ids))
      (let ((key (cell-label-key (svref column i))))
        (setf (svref out i) (or (gethash key ids) (setf (gethash key ids) (hash-table-count ids))))))))

(defparameter *word-constants* '((:int 0 1 2)))

(defun collect-type-parts (type &optional acc)
  (when (member type acc :test #'equal) (return-from collect-type-parts acc))
  (let ((next (cons type acc)))
    (cond ((seq-type-p type) (collect-type-parts (second type) next))
          ((eq :tuple (type-kind type))
           (dolist (p (rest type) next) (setf next (collect-type-parts p next))))
          (t next))))

(defun word-vm-cost-avg (term p96 &optional (mult 2) (base 4) ledger)
  "Meter inner-VM cells of TERM across 96 probe values P96; returns mean VM cells per value when
within SUM_v MAX(BASE, MULT * |v|), or NIL if TERM is multi-pass/expensive (§1.5, §4.5 Step 4c)."
  (let ((n (length p96)))
    (when (zerop n) (return-from word-vm-cost-avg 1d0))
    (let ((budget (loop for v across p96 sum (max base (* mult (if (simple-vector-p v) (length v) 1)))))
          (spent 0))
      (dotimes (i n (/ (float spent 1d0) n))
        (incf spent (charge ledger :vocabulary
                            (nth-value 1 (run-term term (list (cons 'w (svref p96 i))) :fuel 2000))))
        (when (> spent budget) (return-from word-vm-cost-avg nil))))))

(defun eval-candidate-word-col (c u-lib p96 values full-sp memo ledger)
  (when (member (type-kind (cls-type c)) '(:int :bool :gf :row :term))
    (if (null u-lib)
        (cls-col c)
        (when (word-vm-cost-avg (cls-term c) p96 2 4 ledger)
          (multiple-value-bind (fc fs) (term-column (cls-term c) full-sp (list (cons 'w values)) memo)
            (charge ledger :vocabulary fs)
            fc)))))

(defun eligible-word-lib-ops (library type p96 ledger)
  (when (and *use-replay-words* library (seq-type-p type))
    (let ((*library* library) (wvar (var 'w type)))
      (loop for nm in library for op = (find-op nm (list type) nil)
            when (and op (in-scope-p (op-def op))) when (member (op-res op) '(:int :bool))
            when (word-vm-cost-avg (app-op op (list wvar)) p96 2 4 ledger) collect nm))))

(defun candidate-words (values type &key (max-cost 5) (max-labels 8) library)
  "Small terms over W of TYPE that give VALUES between 2 and MAX-LABELS labels (§4.5 Steps 4a, 4c)."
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
                (push (list (cls-term c) groups cells) words))))
    (values (nreverse words) (ledger-total ledger))))

;;; --- 3. Word scoring and canonical <=8-bucket partition (§4.5 Step 4a) ---

(defun entropy (counts)
  (let ((total (reduce #'+ counts)))
    (if (zerop total)
        0d0
        (- (loop for c across counts when (plusp c)
                 sum (let ((p (/ c (float total 1d0)))) (* p (log p 2d0))))))))

(defun label-entropies (pairs)
  (let ((by-key (make-hash-table)) (all (make-array 16 :initial-element 0)) (n 0) (cond-h 0d0))
    (loop for (key . label) in pairs do
      (incf n) (incf (svref all label))
      (incf (svref (or (gethash key by-key) (setf (gethash key by-key) (make-array 16 :initial-element 0)))
                   label)))
    (maphash (lambda (k counts) (declare (ignore k))
               (incf cond-h (* (/ (reduce #'+ counts) (float n 1d0)) (entropy counts))))
             by-key)
    (values (entropy all) cond-h)))

(defun told-share (pairs)
  (multiple-value-bind (h conditional) (label-entropies pairs)
    (if (< h 1d-9) 0d0 (- 1d0 (/ conditional h)))))

(defun told-bits (pairs)
  (multiple-value-bind (h conditional) (label-entropies pairs)
    (max 0d0 (- h conditional))))

(defun two-part-cell-table (ca cb ids)
  (let ((cells (make-hash-table)))
    (maphash (lambda (ka ga)
               (let ((inner (make-hash-table)))
                 (maphash (lambda (kb gb)
                            (let ((lab (gethash (+ (* 16 ga) gb) ids)))
                              (if lab (setf (gethash kb inner) lab))))
                          cb)
                 (setf (gethash ka cells) inner)))
             ca)
    cells))

(defun two-part-words (candidates max-labels)
  (let ((small (let ((*constants* *word-constants*))
                 (remove-if (lambda (c) (> (term-size (first c)) 4)) candidates)))
        (seen (make-hash-table :test 'equalp)) (out '()))
    (dolist (c candidates) (setf (gethash (second c) seen) t))
    (loop for (a . rest) on small do
      (dolist (b rest)
        (let ((ids (make-hash-table)) (groups (make-array (length (second a)))))
          (loop for ga across (second a) for gb across (second b) for i from 0
                for k = (+ (* 16 ga) gb)
                do (setf (svref groups i) (or (gethash k ids) (setf (gethash k ids) (hash-table-count ids)))))
          (when (and (<= 2 (hash-table-count ids) max-labels) (not (gethash groups seen)))
            (setf (gethash groups seen) t)
            (push (list (list (first a) (first b)) groups (two-part-cell-table (third a) (third b) ids)) out)))))
    (nreverse out)))

(defun labels-key (labels) (let ((key 0)) (dolist (l labels key) (setf key (+ (* 16 key) l)))))

(defun canonical-type-groups (values type)
  "Canonical <=8-bucket partition over VALUES of TYPE (§4.5 Step 4a)."
  (values
   (grouping
    (map 'simple-vector
         (lambda (v)
           (cond ((status-p v) :no-value)
                 ((eq type :int) (* (signum v) (min 3 (integer-length (abs v)))))
                 ((eq type :bool) (if v 1 0))
                 ((seq-type-p type) (min 7 (length v)))
                 (t (mod (cell-hash v) 8))))
         values))))

(defun score-word-observations (observations gvecs pred &optional (measure #'told-share))
  (let ((by-op (make-hash-table :test 'eq)) (sum 0d0))
    (loop for (op kinds result places out) in observations
          when (svref gvecs result) when (funcall pred kinds result)
          when (every (lambda (k) (svref gvecs k)) kinds)
            do (push (cons (labels-key (loop for k in kinds for pl in places collect (svref (svref gvecs k) pl)))
                           (svref (svref gvecs result) out))
                     (gethash (op-name op) by-op)))
    (maphash (lambda (nm pairs) (declare (ignore nm)) (incf sum (funcall measure pairs))) by-op)
    (if (zerop (hash-table-count by-op)) 0d0 (/ sum (hash-table-count by-op)))))

(defun choose-words-for-tid (candidates tid observations canon-vecs max-words repeat
                             &optional (measure #'told-share))
  "Score CANDIDATES for type index TID on pure TID^k -> TID ops when >= 2 exist, falling back to
all TID-touching operators (§4.5 Step 4a)."
  (let ((pure-ops '()) (gvecs (copy-seq canon-vecs)) (chosen '()))
    (loop for (op kinds res) in observations
          when (= res tid) when (every (lambda (k) (= k tid)) kinds)
            do (pushnew (op-name op) pure-ops :test #'eq))
    (let* ((pred (if (cdr pure-ops)
                     (lambda (ks r) (and (= r tid) (every (lambda (k) (= k tid)) ks)))
                     (lambda (ks r) (or (= r tid) (member tid ks)))))
           (scored (sort (loop for (term groups table) in candidates
                               do (setf (svref gvecs tid) groups)
                               collect (list (score-word-observations observations gvecs pred measure)
                                             term groups table))
                         #'> :key #'first)))
      (loop for cand in scored
            while (< (length chosen) max-words)
            when (> (first cand) 0d0)
            unless (some (lambda (tk)
                           (> (told-share (map 'list #'cons (third tk) (third cand))) (- 1d0 repeat)))
                         chosen)
              do (push cand chosen))
      (nreverse chosen))))

(defun pair-seq-int-words (seq-picks int-cands observations canon-vecs measure nt &optional with-notes)
  "Pair each chosen sequence word (SHARE TERM GROUPS TABLE) with its best companion integer word."
  (let* ((has-s2i (some (lambda (o) (and (= (third o) 1) (member 0 (second o)))) observations))
         (ipred (if has-s2i
                    (lambda (ks r) (and (= r 1) (member 0 ks)))
                    (lambda (ks r) (and (member 1 (cons r ks)) (member 0 (cons r ks))))))
         (notes '())
         (made (loop for (share term groups table) in seq-picks
                     for gv = (copy-seq canon-vecs)
                     for scored = (progn (setf (svref gv 0) groups)
                                         (stable-sort
                                          (mapcar (lambda (ic)
                                                    (setf (svref gv 1) (second ic))
                                                    (cons (score-word-observations observations gv ipred measure) ic))
                                                  int-cands)
                                          #'> :key #'car))
                     for (best-s . best) = (or (first scored) '(-1d0))
                     do (if with-notes
                            (push (format nil "word ~a, share told ~,2f; with it on integers ~a, ~,2f"
                                          term share (first best) best-s)
                                  notes))
                     collect (let ((gv-out (make-array nt :initial-element nil))
                                   (by-tp (cons (list* (seq-of :int) term table)
                                                (if (first best) (list (list* :int (first best) (third best)))))))
                               (setf (svref gv-out 0) groups (svref gv-out 1) (second best))
                               (list (make-word :seq-term term :seq-cells table
                                                :int-term (first best) :int-cells (third best)
                                                :by-type by-tp)
                                     gv-out)))))
    (values made (nreverse notes))))

;;; --- 4. Choosing words and building 1-step & multi-step verb tables ---

(defvar *grammar*)
(defvar *vocabulary* nil "The vocabulary that a search may read, or nil.")
(defvar *label-mode* nil)

(defun attach-extra-vocab-words (made int-cands vals-vec tvec observations canon-vecs cap-labels words repeat names)
  "Fallback :INT words on sequence-free libraries plus dynamic extra-type word attachment (§4.5 4a)."
  (let ((nt (length tvec)) (spent 0))
    (when (and (null made) int-cands)
      (setf made (loop for (nil it ig itbl) in (choose-words-for-tid int-cands 1 observations canon-vecs words repeat)
                       for gv = (make-array nt :initial-element nil) do (setf (svref gv 1) ig)
                       collect (list (make-word :int-term it :int-cells itbl :by-type (list (list* :int it itbl))) gv))))
    (loop for k from 3 below nt for etp = (svref tvec k) do
      (multiple-value-bind (ecands espent) (candidate-words (svref vals-vec k) etp :max-labels cap-labels :library names)
        (incf spent espent)
        (loop for (nil et eg etbl) in (choose-words-for-tid ecands k observations canon-vecs words repeat)
              for j from 0 do
                (if (>= j (length made))
                    (setf made (append made (list (list (make-word) (make-array nt :initial-element nil))))))
                (push (list* etp et etbl) (word-by-type (first (nth j made))))
                (setf (svref (second (nth j made)) k) eg))))
    (if (plusp (length (svref vals-vec 2)))
        (dolist (slot made) (setf (svref (second slot) 2) (svref canon-vecs 2))))
    (values made spent)))

(defun collect-vocab-observations (samples names vtypes tvec)
  (let* ((nt (length tvec))
         (spent 0)
         (pools (coerce (loop repeat nt collect (make-hash-table :test 'equalp)) 'simple-vector))
         (observations '()) (own '()))
    (flet ((tid (tp) (position tp tvec :test #'equal))
           (place (k val)
             (let ((ht (svref pools k)))
               (or (gethash val ht) (setf (gethash val ht) (hash-table-count ht))))))
      ;; The two Boolean states have fixed codes in the abstract DP.
      ;; Observation indices must agree even when T is encountered first.
      (place (tid :bool) nil) (place (tid :bool) t)
      (maphash (lambda (op sample)
                 (let ((ks (mapcar #'tid (op-args op))) (rk (tid (op-res op))))
                   (when (and rk (notany #'null ks))
                     (loop for (cols . out) across sample do
                       (loop for val across out for r from 0 unless (status-p val) do
                         (push (list op ks rk (loop for col in cols for k in ks collect (place k (svref col r)))
                                     (place rk val))
                               observations))))))
               samples)
      (loop for op in (op-instances *grammar* vtypes)
            for fk = (if (= 1 (op-arity op)) (tid (first (op-args op))))
            and tk = (tid (op-res op))
            when fk when tk when (/= fk 2) when (/= tk 2) unless (member (op-name op) names) do
              (let ((vals '()))
                (maphash (lambda (v i) (declare (ignore i)) (push v vals)) (svref pools fk))
                (loop for v in vals do
                  (let* ((*spent* 0) (*fuel* 10000) (out (funcall (op-fn op) v)))
                    (incf spent (1+ *spent*))
                    (unless (status-p out)
                      (push (list op (list fk) tk (list (place fk v)) (place tk out)) own)))))))
    (values observations own
            (coerce (loop for k below nt for ht = (svref pools k)
                          for v = (make-array (hash-table-count ht))
                          do (maphash (lambda (val idx) (setf (svref v idx) val)) ht)
                          collect v)
                    'simple-vector)
            spent)))

(defun build-verb-tables (ext-made all-obs)
  (let ((tables (make-hash-table :test 'equal)))
    (loop for (nil gv) in ext-made for j from 0 do
      (loop for (op ks rk places out) in all-obs
            when (svref gv rk) when (every (lambda (k) (svref gv k)) ks) do
              (let ((tbl (or (gethash (cons (op-name op) j) tables)
                             (setf (gethash (cons (op-name op) j) tables) (make-hash-table))))
                    (akey (labels-key (mapcar (lambda (k pl) (svref (svref gv k) pl)) ks places))))
                (setf (gethash akey tbl) (logior (gethash akey tbl 0) (ash 1 (svref (svref gv rk) out)))))))
    tables))

(defun build-vocabulary (raw-names &key (words 6) (repeat 0.3d0) (rows 96) (seed 20261201)
                                         (int-score :bits) (int-labels 8) (int-parts 1)
                                         (replay *use-replay-words*) types)
  "Choose WORDS words for RAW-NAMES and build 1-step verb tables + multi-step VBUNDLE (§4.5)."
  (let* ((names (remove-if-not (lambda (nm) (ground-entry-p (gethash nm (kernel-library-entries *kernel*))))
                               raw-names))
         (t0 (get-internal-real-time)) (cells 0) (notes '())
         (vtypes (library-vocab-types names types))
         (tvec (coerce (list* (seq-of :int) :int :bool (cddr vtypes)) 'simple-vector))
         (nt (length tvec)) (cap-labels (min int-labels 15))
         (measure (if (eq int-score :bits) #'told-bits #'told-share))
         (*use-replay-words* replay))
    (multiple-value-bind (samples spent) (observe-library names :rows rows :seed seed :types types)
      (incf cells spent)
      (multiple-value-bind (observations own vals-vec own-work) (collect-vocab-observations samples names vtypes tvec)
        (incf cells own-work)
        (let ((canon-vecs (map 'simple-vector #'canonical-type-groups vals-vec tvec))
              (seq-values (svref vals-vec 0)) (int-values (svref vals-vec 1)) (made nil) (vb nil))
          (multiple-value-bind (seq-cands s-spent) (candidate-words seq-values (seq-of :int) :library names)
            (multiple-value-bind (int-cands i-spent) (candidate-words int-values :int :max-labels cap-labels)
              (incf cells (+ s-spent i-spent))
              (if (= int-parts 2) (setf int-cands (append int-cands (two-part-words int-cands cap-labels))))
              (push (format nil "~:d probe observations; ~:d sequence values and ~:d integers; ~:d candidate words on sequences and ~:d on integers"
                            (length observations) (length seq-values) (length int-values)
                            (length seq-cands) (length int-cands))
                    notes)
              (when (and replay (>= (length names) 8) (>= (length seq-cands) 4) (fboundp 'kw-choose-replay-words))
                (multiple-value-bind (rmade rspent rnote)
                    (funcall 'kw-choose-replay-words seq-cands int-cands observations canon-vecs
                             vals-vec tvec names words seed)
                  (incf cells rspent)
                  (if rmade (setf made rmade notes (remove nil (cons rnote notes))))))
              (unless made
                (multiple-value-bind (pmade pnotes)
                    (pair-seq-int-words (choose-words-for-tid seq-cands 0 observations canon-vecs words repeat)
                                        int-cands observations canon-vecs measure nt t)
                  (setf made pmade notes (nconc (nreverse pnotes) notes))))
              (multiple-value-bind (ext-made ext-spent)
                  (attach-extra-vocab-words made int-cands vals-vec tvec observations canon-vecs cap-labels words repeat names)
                (incf cells ext-spent)
                (let ((all-obs (append observations own))
                      (wlist (mapcar #'first ext-made))
                      (val-alist (map 'list #'cons tvec vals-vec)))
                  (when (fboundp 'build-vbundle)
                    (multiple-value-bind (bundle vb-spent)
                        (funcall 'build-vbundle wlist all-obs seq-values int-values names val-alist tvec)
                      (setf vb bundle) (incf cells vb-spent)))
                  (make-vocabulary :words wlist :tables (build-verb-tables ext-made all-obs)
                                   :library names :vbundle vb :cells cells
                                   :seconds (/ (- (get-internal-real-time) t0) (float internal-time-units-per-second))
                                   :notes (nreverse notes)))))))))))

;;; --- 5. Labels in a search ---

(defun value-label (word value &optional type)
  "The label that WORD gives VALUE (of optional concrete TYPE), or +OTHER+, and VM cells spent."
  (let ((tp (or type
                (cond ((simple-vector-p value) (seq-of :int))
                      ((integerp value) :int)
                      (t (first (find-if (lambda (e) (value-of-type-p value (first e)))
                                         (word-by-type word))))))))
    (multiple-value-bind (term cells) (word-entry-for-type word tp)
      (when (null term) (return-from value-label (values +other+ 0)))
      (let ((work 0) (env (list (cons 'w value))))
        (flet ((key (tm)
                 (multiple-value-bind (v c) (run-term tm env :fuel 10000)
                   (incf work c) (cell-label-key v))))
          (values (if (consp term)
                      (let ((inner (gethash (key (first term)) cells)))
                        (if inner (gethash (key (second term)) inner +other+) +other+))
                      (gethash (key term) cells +other+))
                  work))))))

(defun column-labels (vocabulary column &optional type)
  (mapcar (lambda (word)
            (map 'simple-vector (lambda (cell) (if (status-p cell) +other+ (value-label word cell type))) column))
          (vocabulary-words vocabulary)))

(defconstant +any-label+ #xFFFF)

(defun labels-admit-p (vocabulary name argument-labels target-labels)
  (loop for j from 0 below (length (vocabulary-words vocabulary))
        for wanted in target-labels
        for table = (gethash (cons name j) (vocabulary-tables vocabulary))
        always (or (null table)
                   (loop for want across wanted for r from 0
                         always (or (= want +other+)
                                    (logbitp want
                                             (gethash (labels-key (mapcar (lambda (ls) (svref (nth j ls) r))
                                                                          argument-labels))
                                                      table +any-label+)))))))

;;; --- 6. Fast bitmask 1-step reachability (plan_v2c.md §7.2 step 2) ---

(defun fast-tables (vocabulary name arity)
  (let ((cached (gethash name (vocabulary-fast vocabulary) :unset)))
    (unless (eq cached :unset) (return-from fast-tables cached))
    (setf (gethash name (vocabulary-fast vocabulary))
          (when (and (<= 1 arity 3) (gethash (cons name 0) (vocabulary-tables vocabulary)))
            (coerce (loop for j below (length (vocabulary-words vocabulary))
                          for out = (make-array (expt 16 arity) :initial-element +any-label+)
                          and table = (gethash (cons name j) (vocabulary-tables vocabulary))
                          do (if table (maphash (lambda (key mask) (setf (svref out key) mask)) table))
                          collect out)
                    'simple-vector)))))

(defun fill-word-signature (term cells column out base space leaves memo)
  (let ((n (length column)))
    (if (not (consp term))
        (multiple-value-bind (vals s) (term-column term space leaves memo)
          (loop for r below n unless (status-p (svref column r))
                do (setf (svref out (+ base r)) (gethash (cell-label-key (svref vals r)) cells +other+)))
          (+ s n))
        (multiple-value-bind (a sa) (term-column (first term) space leaves memo)
          (multiple-value-bind (b sb) (term-column (second term) space leaves memo)
            (loop for r below n
                  for inner = (gethash (cell-label-key (svref a r)) cells)
                  unless (status-p (svref column r)) when inner
                    do (setf (svref out (+ base r)) (gethash (cell-label-key (svref b r)) inner +other+)))
            (+ sa sb n))))))

(defun column-signature (vocabulary column type)
  (let* ((n (length column)) (words (vocabulary-words vocabulary))
         (out (make-array (* n (length words)) :initial-element +other+)) (work 0))
    (when (some (lambda (w) (nth-value 0 (word-entry-for-type w type))) words)
      (let ((space (make-space n)) (memo (make-hash-table :test 'eq)) (leaves (list (cons 'w column))))
        (loop for word in words for j from 0 do
          (multiple-value-bind (term cells) (word-entry-for-type word type)
            (if term (incf work (fill-word-signature term cells column out (* j n) space leaves memo)))))))
    (values out work)))

(defstruct aim types free masks)

(defun build-aim-reach (from consumers vocabulary wanted n places)
  (let ((reach (make-array (* places 16) :initial-element 0)) (bit 0))
    (loop for (op) in consumers
          when (= 1 (op-arity op)) when (equal from (first (op-args op))) do
            (let ((tables (fast-tables vocabulary (op-name op) 1)))
              (dotimes (i places)
                (let ((want (svref wanted i)) (table (svref tables (floor i n))))
                  (loop for a below 16 when (or (= want +other+) (logbitp want (svref table a)))
                        do (setf (svref reach (+ (* i 16) a))
                                 (logior (svref reach (+ (* i 16) a)) (ash 1 bit)))))))
            (incf bit))
    reach))

(defun aim-at (consumers vocabulary target type)
  (let ((types '()) (free '()) (masks '()) (work 0))
    (loop for (op . k) in consumers for from = (nth k (op-args op)) do
      (pushnew from types :test #'equal)
      (unless (and vocabulary (= 1 (op-arity op)) (fast-tables vocabulary (op-name op) 1))
        (pushnew from free :test #'equal)))
    (when vocabulary
      (multiple-value-bind (wanted spent) (column-signature vocabulary target type)
        (setf work spent)
        (loop for from in types unless (member from free :test #'equal) do
          (push (cons from (build-aim-reach from consumers vocabulary wanted (length target) (length wanted)))
                masks))))
    (values (make-aim :types types :free free :masks masks) work)))

(defun aim-view (aim vocabulary op)
  (let ((type (op-res op)))
    (cond ((not (member type (aim-types aim) :test #'equal)) :put-off)
          ((or (null vocabulary) (member type (aim-free aim) :test #'equal)) :keep)
          (t (let ((tables (fast-tables vocabulary (op-name op) (op-arity op)))
                   (reach (cdr (assoc type (aim-masks aim) :test #'equal))))
               (if (and tables reach) (cons tables reach) :keep))))))

(defun expand-reach-bits (seen reach base)
  (declare (type fixnum seen base) (type simple-vector reach))
  (let ((some 0))
    (loop while (plusp seen)
          do (setf some (logior some (svref reach (+ base (1- (integer-length (logand seen (- seen)))))))
                   seen (logand seen (1- seen))))
    some))

(defun labels-reach-p (view signatures n)
  (declare (type fixnum n) (optimize (speed 2)))
  (let ((tables (car view)) (reach (cdr view)) (live -1) (i 0))
    (declare (type simple-vector tables reach) (type fixnum i))
    (dotimes (j (length tables) (values t i))
      (let ((table (svref tables j)))
        (declare (type simple-vector table))
        (dotimes (r n)
          (let ((key 0))
            (declare (type fixnum key))
            (dolist (s signatures)
              (setf key (+ (* 16 key) (the fixnum (svref (the simple-vector s) i)))))
            (let ((seen (svref table key)))
              (declare (type fixnum seen))
              (unless (= seen +any-label+)
                (setf live (logand live (expand-reach-bits seen reach (* i 16))))
                (if (eql live 0) (return-from labels-reach-p (values nil (1+ i)))))))
          (incf i))))))

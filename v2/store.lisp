(in-package #:lisploop2)

;;; The store: spaces, columns, classes.
;;;
;;; Evaluating one term on N rows gives an execution graph that is N copies of the term's own
;;; shape. The store keeps the factors and not the product: the term once, the rows once, and
;;; the values at the crossings as one column per class (plan section 5.1).

;;; --- spaces and maps ---

(defstruct (space (:constructor make-space (n &key name)))
  "A finite set of rows. A space keeps no map to any other space: a map is a column (below), and
whoever makes one holds it. ID is the space's own number. A space is named in the type of a row
reference, and a type is part of the key that stores a term once: the number keeps two spaces of
one size from being taken for one space there."
  (id (incf (kernel-space-count *kernel*)) :type fixnum) (n 0 :type fixnum) name)

(defmethod print-object ((s space) stream)
  (format stream "#<space ~@[~a ~]~d rows>" (space-name s) (space-n s)))

(defun constant-column (space value)
  (make-array (space-n space) :initial-element value))

;;; A map is a column whose cells are rows of a space (plan section 5.2): the type (:row S). Two
;;; operations move a column along a map, one each way. Reindexing one map along another
;;; composes them. A map need not be total: a row without an image holds NONE.

(defun reindex (map column)
  "Move COLUMN, a column of the space that MAP leads to, along MAP: each row reads the cell of the
row it refers to. A row that holds a status in MAP gets that status: NONE where it has no image."
  (map 'simple-vector (lambda (r) (if (status-p r) r (svref column r))) map))

(defun step-collect-cell (acc r v init-p fold)
  (cond ((null fold) (push v (svref acc r)))
        ((and (not init-p) (none-p (svref acc r))) (setf (svref acc r) v))
        (t (setf (svref acc r) (funcall fold (svref acc r) v)))))

(defun collect (map n column &key (init nil init-p) fold)
  "Move COLUMN back along MAP onto N rows (the dependent pushforward Sigma_MAP / Pi_MAP): by default
gathers each fiber in order as a sequence; when FOLD (and optional INIT) are supplied, reduces each
row's fiber directly through (FUNCALL FOLD ACC V) without intermediate sequence allocation."
  (let ((acc (make-array n :initial-element (cond ((not fold) '()) (init-p init) (t *none*))))
        (bad (make-array n :initial-element nil)))
    (loop for r across map for v across column
          do (cond ((status-p r))
                   ((status-p v) (unless (svref bad r) (setf (svref bad r) v)))
                   (t (step-collect-cell acc r v init-p fold))))
    (dotimes (r n acc)
      (setf (svref acc r)
            (cond ((svref bad r)) (fold (svref acc r)) (t (coerce (nreverse (svref acc r)) 'simple-vector)))))))

(defun explode (space counts &key name)
  "The space with one row for each pair (row r of SPACE, index i below COUNTS[r]). Returns the
new space, its map back to SPACE, and its index column. This is unnesting: a sequence-valued
column unfolds into a space of positions when COUNTS holds its lengths."
  (let ((map '()) (index '()))
    (dotimes (r (space-n space))
      (dotimes (i (svref counts r)) (push r map) (push i index)))
    (values (make-space (length map) :name name)
            (coerce (nreverse map) 'simple-vector)
            (coerce (nreverse index) 'simple-vector))))

(defun subspace (space mask &key name)
  "The space of the rows of SPACE at which MASK is true. Returns the new space and its map back
to SPACE. A row at which MASK is a status is left out: a guard that has no value there selects
nothing, as with IF."
  (let ((map (coerce (loop for r below (space-n space) when (eq t (svref mask r)) collect r)
                     'simple-vector)))
    (values (make-space (length map) :name name) map)))

(defun element-column (sequences index &optional (offset 0))
  "The column whose cell is element INDEX+OFFSET of the row's sequence, and a fault where that
is out of range."
  (map 'simple-vector
       (lambda (s i)
         (cond ((status-p s) s)
               ((status-p i) i)
               (t (let ((j (+ i offset)))
                    (if (and (<= 0 j) (< j (length s)))
                        (svref s j)
                        (make-fault 'at (list s j)))))))
       sequences index))

;;; --- group-by and the dependency test ---

(defun group-rows (columns n)
  "Group the rows 0..N-1 by their cells in COLUMNS. Returns a vector that gives each row the
number of its group, and the number of groups. Rows are in one group when they agree on every
column. This is one pass and one hash table: the group-by that the dependency test, the fibers
of a column, and the tables of section 6 are all computed with."
  (let ((table (make-hash-table)) (groups (make-array n)) (count 0))
    (dotimes (r n (values groups count))
      (let* ((h (let ((h +hash-seed+))
                  (dolist (c columns h) (setf h (hash-mix h (cell-hash (svref c r)))))))
             (hit (find-if (lambda (entry)
                             (every (lambda (c) (cell= (svref c r) (svref c (car entry)))) columns))
                           (gethash h table))))
        (if hit
            (setf (svref groups r) (cdr hit))
            (progn (push (cons r count) (gethash h table))
                   (setf (svref groups r) count)
                   (incf count)))))))

(defun group-first-rows (groups count)
  "Vector of the earliest row index 0..N-1 in each group 0..COUNT-1."
  (let ((rows (make-array count :initial-element nil)))
    (dotimes (r (length groups) rows)
      (unless (svref rows (svref groups r)) (setf (svref rows (svref groups r)) r)))))

(defun dependency (target keys n)
  "Is the column TARGET a function of the columns KEYS on these N rows? Returns the mask of the
rows that lie in a group where TARGET takes one value only, and the share of rows for which
that holds. The share is 1 exactly when TARGET is determined by KEYS."
  (multiple-value-bind (groups count) (group-rows keys n)
    (let ((first-value (make-array count :initial-element nil))
          (seen (make-array count :initial-element nil))
          (single (make-array count :initial-element t)))
      (dotimes (r n)
        (let ((g (svref groups r)))
          (cond ((not (svref seen g))
                 (setf (svref seen g) t (svref first-value g) (svref target r)))
                ((not (cell= (svref first-value g) (svref target r)))
                 (setf (svref single g) nil)))))
      (let ((mask (make-array n)))
        (dotimes (r n) (setf (svref mask r) (svref single (svref groups r))))
        (values mask (if (zerop n) 1 (/ (count t mask) n)))))))

;;; --- 1-WL colour refinement and capped cross-space map search (X9) ---
;;;
;;; A relational domain is a node SPACE together with initial unary attribute columns INIT-COLS and
;;; a list of binary incidence RELATIONS ((FROM-MAP . TO-MAP) ...), where FROM-MAP and TO-MAP are
;;; (:row node-space) columns on an edge/incidence space (docs/plan_v2c.md section 5.9;
;;; docs/research/cross-space.md section M3; docs/claim_c_audit.md section 10.3).
;;;
;;; One 1-WL round pulls node colours to each incidence space via REINDEX, gathers neighbour colour
;;; multisets back to nodes via COLLECT, sorts each multiset into a (:seq :int) column, and
;;; partitions (own-colour, neighbour-multisets) with GROUP-ROWS, ranking groups canonically so
;;; colour IDs and motif signatures are invariant under arbitrary node and edge permutations
;;; (docs/claim_c_reflection_plan.md section 5 Phase 4.2). When ambiguous orbits remain,
;;; FIND-SPACE-MAP branches on the smallest colour class >= 2 under an isolated backtrack cap
;;; and ledger work limit (docs/plan_v2c.md section 10 Risk 11).

(defun symbol-cell< (a b)
  "Strict total order on distinct symbols across packages and uninterned symbols."
  (let ((pa (symbol-package a)) (pb (symbol-package b)))
    (cond ((not (eq (null pa) (null pb))) (null pa))
          ((and pa pb (not (eq pa pb))) (string< (package-name pa) (package-name pb)))
          (t (string< (symbol-name a) (symbol-name b))))))

(declaim (ftype function term< term-p))

(defun canonical-cell-tag (v)
  ;; Separate SYMBOLP and STRINGP so mixed symbol/string columns satisfy strict weak ordering
  ;; (docs/claim_c_phase3_4_audit.md section 1.1.2, Directive D1.4).
  (cond ((status-p v) 0)
        ((typep v 'boolean) 1)
        ((realp v) 2)
        ((symbolp v) 3)
        ((stringp v) 4)
        ((simple-vector-p v) 5)
        ((consp v) 6)
        ((term-p v) 7)
        (t 8)))

(defun canonical-cons< (a b)
  (cond ((not (cell= (car a) (car b))) (canonical-cell< (car a) (car b)))
        ((and (consp (cdr a)) (consp (cdr b))) (canonical-cons< (cdr a) (cdr b)))
        ((not (cell= (cdr a) (cdr b))) (canonical-cell< (cdr a) (cdr b)))))

(defun canonical-cell< (a b)
  "Deterministic strict total order on non-CELL= store cells and term metadata."
  (when (cell= a b) (return-from canonical-cell< nil))
  (let ((ta (canonical-cell-tag a)) (tb (canonical-cell-tag b)))
    (if (/= ta tb)
        (< ta tb)
        (case ta
          (1 (null a))
          (2 (< a b))
          (3 (symbol-cell< a b))
          (4 (string< a b))
          (5 (if (/= (length a) (length b))
                 (< (length a) (length b))
                 (loop for x across a for y across b
                       unless (cell= x y) return (canonical-cell< x y))))
          (6 (canonical-cons< a b))
          (7 (term< a b))
          (t (string< (prin1-to-string a) (prin1-to-string b)))))))

(defun canonical-tuple< (t1 t2)
  (loop for a in t1 for b in t2
        unless (cell= a b) return (canonical-cell< a b)))

(defun rank-canonical-groups (columns n ledger)
  "Partition N rows by COLUMNS via GROUP-ROWS and assign canonical lexicographic group IDs 0..K-1.
Returns (VALUES COLORS K SORTED-KEYS COUNTS)."
  (when (zerop n)
    (return-from rank-canonical-groups (values #() 0 #() #())))
  (when (null columns)
    (return-from rank-canonical-groups
      (values (make-array n :initial-element 0) 1 (vector '()) (vector n))))
  (charge ledger :wl (* n (length columns)))
  (multiple-value-bind (groups k) (group-rows columns n)
    (let ((reps (make-array k :initial-element nil)))
      (dotimes (r n)
        (let ((g (svref groups r)))
          (unless (svref reps g)
            (setf (svref reps g) (mapcar (lambda (c) (svref c r)) columns)))))
      (let* ((order (sort (loop for g below k collect g)
                          (lambda (g1 g2) (canonical-tuple< (svref reps g1) (svref reps g2)))))
             (old-to-rank (make-array k))
             (sorted-keys (make-array k))
             (counts (make-array k :initial-element 0))
             (colors (make-array n)))
        (loop for old in order for rank from 0 do
          (setf (svref old-to-rank old) rank
                (svref sorted-keys rank) (svref reps old)))
        (dotimes (r n (values colors k sorted-keys counts))
          (let ((rk (svref old-to-rank (svref groups r))))
            (setf (svref colors r) rk)
            (incf (svref counts rk))))))))

(defun wl-round (n colors relations ledger)
  "Execute one 1-WL colour refinement round over RELATIONS ((FROM-MAP . TO-MAP) ...)."
  (let ((channels (loop for (from-map . to-map) in relations
                        for m = (length from-map)
                        for eff = (if (some #'status-p to-map)
                                      (map 'simple-vector (lambda (u v) (if (status-p v) *none* u)) from-map to-map)
                                      from-map)
                        do (charge ledger :wl (+ (* 2 m) n))
                        collect (map 'simple-vector (lambda (s) (sort (copy-seq s) #'<))
                                     (collect eff n (reindex to-map colors))))))
    (rank-canonical-groups (cons colors channels) n ledger)))

(defun wl-sexp (x)
  "Convert any vectors in X to lists so canonical 1-WL signatures compare structurally under EQUAL."
  (typecase x
    (simple-vector (map 'list #'wl-sexp x))
    (cons (mapcar #'wl-sexp x))
    (t x)))

(defun wl-refine (space init-cols relations &key (ledger (make-ledger)))
  "Refine SPACE under 1-WL from INIT-COLS across RELATIONS until the partition stabilizes.
Returns (VALUES COLORS NUM-CLASSES CANONICAL-SIGNATURE ROUNDS), where CANONICAL-SIGNATURE is a
pure s-expression list invariant under row/edge permutations (usable in :TEST 'EQUAL hash tables)."
  (let ((n (space-n space)))
    (when (zerop n)
      (return-from wl-refine (values #() 0 '(0 () () () ()) 0)))
    (multiple-value-bind (colors k init-keys init-counts) (rank-canonical-groups init-cols n ledger)
      (loop for rounds from 1 do
        (multiple-value-bind (next-colors next-k step-keys next-counts)
            (wl-round n colors relations ledger)
          (when (= next-k k)
            ;; Include INIT-COUNTS alongside INIT-KEYS so graphs with distinct initial attribute
            ;; multiplicities never collide on one 1-WL signature (second audit section 2.2 S1).
            (return (values next-colors next-k
                            (wl-sexp (list n init-keys init-counts step-keys next-counts))
                            rounds)))
          (setf colors next-colors k next-k))))))

(defun pick-ambiguous-color (counts)
  "Index of the smallest colour class in COUNTS with at least 2 rows (lowest ID on ties), or NIL."
  (let ((best nil))
    (dotimes (c (length counts) best)
      (let ((cnt (svref counts c)))
        (when (and (> cnt 1) (or (null best) (< cnt (svref counts best))))
          (setf best c))))))

(defun verify-relation-map-p (perm d-src d-dst c-src c-dst &optional (mode :isomorphism))
  "Check via REINDEX that PERM : dom -> cod maps incidence (D-SRC, D-DST) into (C-SRC, C-DST) under MODE."
  (let ((md (length d-src)) (mc (length c-src)))
    (and (case mode (:isomorphism (= md mc)) (:injective (<= md mc)) (t t))
         (let ((msrc (reindex d-src perm)) (mdst (reindex d-dst perm))
               (tab (make-hash-table :test 'equal)))
           (dotimes (e mc) (incf (gethash (cons (svref c-src e) (svref c-dst e)) tab 0)))
           (if (eq mode :homomorphism)
               (loop for u across msrc for v across mdst always (plusp (gethash (cons u v) tab 0)))
               (and (loop for u across msrc for v across mdst
                          always (not (minusp (decf (gethash (cons u v) tab 0)))))
                    (or (eq mode :injective)
                        (loop for cnt being the hash-values of tab always (zerop cnt)))))))))

(defun injective-map-p (perm nc)
  (let ((seen (make-array nc :initial-element nil)))
    (loop for v across perm
          always (and (integerp v) (< -1 v nc) (not (svref seen v)) (setf (svref seen v) t)))))

(defun verify-space-map (n perm dom-init cod-init dom-rels cod-rels ledger
                         &key (mode :isomorphism) cod-n)
  "Verify that map PERM : (:row cod-space) preserves INIT-COLS and RELATIONS under MODE
(:ISOMORPHISM, :INJECTIVE, or :HOMOMORPHISM)."
  (let ((nc (or cod-n (if cod-init (length (first cod-init))
                          (if (and (eq mode :isomorphism) perm) n (reduce #'max perm :initial-value -1))))))
    (if (and (not cod-n) (null cod-init) (not (eq mode :isomorphism))) (incf nc))
    (charge ledger :wl (+ (* n (max 1 (length dom-init)))
                          (loop for rel in dom-rels sum (* 2 (length (car rel))))))
    (and (= (length perm) n)
         (if (eq mode :homomorphism)
             (every (lambda (v) (and (integerp v) (< -1 v nc))) perm)
             (and (if (eq mode :isomorphism) (= n nc) (<= n nc))
                  (injective-map-p perm nc)))
         (every (lambda (dc cc) (col= dc (reindex perm cc))) dom-init cod-init)
         (every (lambda (dr cr) (verify-relation-map-p perm (car dr) (cdr dr) (car cr) (cdr cr) mode))
                dom-rels cod-rels))))

(defun wl-refine-pair (n cg ch ncol dom-rels cod-rels ledger)
  "Synchronized 1-WL refinement on (CG, DOM-RELS) and (CH, COD-RELS); returns (VALUES CG CH K COUNTS ROUNDS)
or NIL immediately when canonical key palettes or class histograms diverge."
  (loop for r from 1 do
    (multiple-value-bind (ng kg keys-g cnt-g) (wl-round n cg dom-rels ledger)
      (multiple-value-bind (nh kh keys-h cnt-h) (wl-round n ch cod-rels ledger)
        (unless (and (= kg kh) (equalp keys-g keys-h) (equalp cnt-g cnt-h))
          (return nil))
        (when (= kg ncol)
          (return (values ng nh kg cnt-g r)))
        (setf cg ng ch nh ncol kg)))))

(defun discrete-bijection (n ncol cg ch)
  (let ((inv (make-array ncol)) (perm (make-array n)))
    (dotimes (v n) (setf (svref inv (svref ch v)) v))
    (dotimes (u n perm) (setf (svref perm u) (svref inv (svref cg u))))))

(defun aut-dfs (n ca cb ncol guard-cols rels cap-box ledger)
  (multiple-value-bind (na nb k cnt) (wl-refine-pair n ca cb ncol rels rels ledger)
    (unless na (return-from aut-dfs nil))
    (let ((cls (pick-ambiguous-color cnt)))
      (unless cls
        (let ((cand (discrete-bijection n k na nb)))
          (return-from aut-dfs (and (verify-space-map n cand guard-cols guard-cols rels rels ledger) cand))))
      (let ((u (position cls na)))
        (loop for v below n when (= (svref nb v) cls) do
          (let ((a1 (copy-seq na)) (b1 (copy-seq nb)))
            (setf (svref a1 u) k (svref b1 v) k)
            (let ((hit (aut-dfs n a1 b1 (1+ k) guard-cols rels cap-box ledger)))
              (when (or hit (< (car cap-box) 0)) (return hit)))
            (when (< (decf (car cap-box)) 0) (return nil))))))))

(defun mark-aut-cycles (perm nh cls pruned)
  (loop for w below (length nh)
        when (= (svref nh w) cls) unless (svref pruned w) do
          (loop for z = (svref perm w) then (svref perm z) until (= z w)
                do (setf (svref pruned (max w z)) t)
                   (if (< z w) (return)))))

(defun target-orbit-reps (n nh cod-init cod-rels k cls ledger)
  "Canonical orbit representatives of colour CLS in NH under VERIFY-SPACE-MAP-certified self-maps."
  (let ((pruned (make-array n :initial-element nil))
        (guard-cols (cons nh cod-init))
        (reps '()))
    (dotimes (v n (nreverse reps))
      (when (and (= (svref nh v) cls) (not (svref pruned v)))
        (let ((aut (loop for r in reps
                         for ca = (copy-seq nh) and cb = (copy-seq nh)
                         do (setf (svref ca r) k (svref cb v) k)
                         thereis (aut-dfs n ca cb (1+ k) guard-cols cod-rels (list 8) ledger))))
          (if aut
              (mark-aut-cycles aut nh cls pruned)
              (push v reps)))))))

(defun orbit-branch-cands (n nh cod-init cod-rels k cls orbit-prune ledger)
  (if orbit-prune
      (target-orbit-reps n nh cod-init cod-rels k cls ledger)
      (loop for v below n when (= (svref nh v) cls) collect v)))

(defstruct smap-ctx
  nd nc dom-init cod-init dom-rels cod-rels etabs mode orbit-prune max-back
  (first-pass t) (r0 0) (k0 0) (u0 0) (rounds 0) (indiv 0) (back 0) cutoff ledger)

(defun space-map-result (status map &optional (ctx (make-smap-ctx)))
  (list :status status :map map
        :rounds0 (smap-ctx-r0 ctx) :classes0 (smap-ctx-k0 ctx)
        :unique0 (smap-ctx-u0 ctx) :rounds (smap-ctx-rounds ctx)
        :individualizations (smap-ctx-indiv ctx) :backtracks (smap-ctx-back ctx)))

(defun build-rel-edge-tables (cod-rels)
  (mapcar (lambda (cr)
            (let ((tab (make-hash-table :test 'equal)))
              (loop for u across (car cr) for v across (cdr cr)
                    unless (or (status-p u) (status-p v)) do (incf (gethash (cons u v) tab 0)))
              tab))
          cod-rels))

(defun rel-assigned-ok-p (u v perm dsrc ddst etab)
  (loop for su across dsrc for sv across ddst
        always (or (and (/= su u) (/= sv u))
                   (let ((mu (if (= su u) v (svref perm su))) (mv (if (= sv u) v (svref perm sv))))
                     (or (null mu) (null mv) (plusp (gethash (cons mu mv) etab 0)))))))

(defun directed-step-ok-p (ctx u v perm used)
  (and (or (eq (smap-ctx-mode ctx) :homomorphism) (not (svref used v)))
       (every (lambda (dr etab) (rel-assigned-ok-p u v perm (car dr) (cdr dr) etab))
              (smap-ctx-dom-rels ctx) (smap-ctx-etabs ctx))))

(declaim (ftype function directed-map-dfs iso-space-dfs))

(defun try-directed-choice (ctx u v rest-rem cands perm used)
  (incf (smap-ctx-indiv ctx))
  (charge (smap-ctx-ledger ctx) :wl 1)
  (setf (svref perm u) v)
  (if (eq (smap-ctx-mode ctx) :injective) (setf (svref used v) t))
  (let ((hit (directed-map-dfs ctx rest-rem cands perm used)))
    (unless hit
      (setf (svref perm u) nil (svref used v) nil)
      (if (> (incf (smap-ctx-back ctx)) (smap-ctx-max-back ctx))
          (setf (smap-ctx-cutoff ctx) t)))
    hit))

(defun directed-map-dfs (ctx rem cands perm used)
  (when (null rem)
    (return-from directed-map-dfs
      (and (verify-space-map (smap-ctx-nd ctx) perm (smap-ctx-dom-init ctx) (smap-ctx-cod-init ctx)
                             (smap-ctx-dom-rels ctx) (smap-ctx-cod-rels ctx) (smap-ctx-ledger ctx)
                             :mode (smap-ctx-mode ctx) :cod-n (smap-ctx-nc ctx))
           (copy-seq perm))))
  (let ((u (car rem)))
    (dolist (v (svref cands u))
      (when (directed-step-ok-p ctx u v perm used)
        (let ((hit (try-directed-choice ctx u v (cdr rem) cands perm used)))
          (if (or hit (smap-ctx-cutoff ctx)) (return hit)))))))

(defun directed-node-cands (nd nc dom-init cod-init)
  (let ((cands (make-array nd)))
    (dotimes (u nd cands)
      (setf (svref cands u)
            (loop for v below nc
                  when (every (lambda (dc cc) (cell= (svref dc u) (svref cc v))) dom-init cod-init)
                    collect v)))))

(defun filter-directed-cands-wl (nd nc cands dom-rels cod-rels mode ledger)
  "1-WL relational degree and 1-step arc-consistency (AC-1) domain filter for :INJECTIVE and
:HOMOMORPHISM space maps before backtracking DFS."
  (when (null dom-rels) (return-from filter-directed-cands-wl cands))
  (loop for (dsrc . ddst) in dom-rels
        for (csrc . cdst) in cod-rels do
          (let ((dout (make-array nd :initial-element '()))
                (din  (make-array nd :initial-element 0))
                (cout (make-array nc :initial-element nil))
                (cout-deg (make-array nc :initial-element 0))
                (cin-deg  (make-array nc :initial-element 0)))
            (dotimes (v nc) (setf (svref cout v) (make-hash-table :test 'eql)))
            (loop for u across dsrc for w across ddst do
              (push w (svref dout u))
              (incf (svref din w)))
            (loop for u across csrc for w across cdst do
              (incf (svref cout-deg u))
              (incf (svref cin-deg w))
              (setf (gethash w (svref cout u)) t))
            (charge ledger :wl (+ (length dsrc) (length csrc) nd))
            ;; 1. Degree lower-bound filter
            (dotimes (u nd)
              (let ((uo (length (svref dout u)))
                    (ui (svref din u)))
                (when (or (plusp uo) (plusp ui))
                  (setf (svref cands u)
                        (remove-if-not
                         (lambda (v)
                           (if (eq mode :injective)
                               (and (<= uo (svref cout-deg v)) (<= ui (svref cin-deg v)))
                               (and (or (zerop uo) (plusp (svref cout-deg v)))
                                    (or (zerop ui) (plusp (svref cin-deg v))))))
                         (svref cands u))))))
            ;; 2. Two rounds of 1-WL / AC-1 neighbor candidate support
            (dotimes (round 2)
              (let ((changed nil))
                (dotimes (u nd)
                  (let ((nbrs (svref dout u)))
                    (when (and nbrs (svref cands u))
                      (let ((kept (remove-if-not
                                   (lambda (v)
                                     (let ((vtab (svref cout v)))
                                       (every (lambda (w)
                                                (some (lambda (vw) (gethash vw vtab))
                                                      (svref cands w)))
                                              nbrs)))
                                   (svref cands u))))
                        (unless (= (length kept) (length (svref cands u)))
                          (setf (svref cands u) kept changed t))))))
                (charge ledger :wl (* 2 nd))
                (unless changed (return))))))
  cands)

(defun find-directed-space-map (dom-space cod-space dom-init cod-init dom-rels cod-rels
                                mode max-backtracks ledger)
  (let ((nd (space-n dom-space)) (nc (space-n cod-space)))
    (unless (and (= (length dom-init) (length cod-init)) (= (length dom-rels) (length cod-rels))
                 (or (eq mode :homomorphism)
                     (and (<= nd nc)
                          (every (lambda (dr cr) (<= (length (car dr)) (length (car cr))))
                                 dom-rels cod-rels))))
      (return-from find-directed-space-map (space-map-result :no-map nil)))
    (when (zerop nd)
      (return-from find-directed-space-map (space-map-result mode #())))
    (let* ((cands (filter-directed-cands-wl nd nc (directed-node-cands nd nc dom-init cod-init)
                                            dom-rels cod-rels mode ledger))
           (order (sort (loop for u below nd collect u) #'<
                        :key (lambda (u) (length (svref cands u)))))
           (ctx (make-smap-ctx :nd nd :nc nc :dom-init dom-init :cod-init cod-init
                               :dom-rels dom-rels :cod-rels cod-rels
                               :etabs (build-rel-edge-tables cod-rels)
                               :mode mode :max-back max-backtracks :ledger ledger)))
      (charge ledger :wl (* nd (max 1 nc)))
      (when (some #'null cands)
        (return-from find-directed-space-map (space-map-result :no-map nil)))
      (let ((ans (directed-map-dfs ctx order cands (make-array nd :initial-element nil)
                                   (make-array nc :initial-element nil))))
        (space-map-result (cond (ans mode) ((smap-ctx-cutoff ctx) :cutoff) (t :no-map))
                          ans ctx)))))

(defun iso-branch-children (ctx n u k ng nh cntands)
  (dolist (v cntands)
    (incf (smap-ctx-indiv ctx))
    (let ((cg1 (copy-seq ng)) (ch1 (copy-seq nh)))
      (setf (svref cg1 u) k (svref ch1 v) k)
      (let ((hit (iso-space-dfs ctx n cg1 ch1 (1+ k))))
        (if (or hit (smap-ctx-cutoff ctx)) (return hit)))
      (when (> (incf (smap-ctx-back ctx)) (smap-ctx-max-back ctx))
        (setf (smap-ctx-cutoff ctx) t)
        (return nil)))))

(defun iso-space-dfs (ctx n cg ch ncol)
  (multiple-value-bind (ng nh k cnt r)
      (wl-refine-pair n cg ch ncol (smap-ctx-dom-rels ctx) (smap-ctx-cod-rels ctx) (smap-ctx-ledger ctx))
    (incf (smap-ctx-rounds ctx) (or r 1))
    (when (smap-ctx-first-pass ctx)
      (setf (smap-ctx-first-pass ctx) nil (smap-ctx-r0 ctx) (or r 1)
            (smap-ctx-k0 ctx) (or k 0) (smap-ctx-u0 ctx) (if cnt (count 1 cnt) 0)))
    (when ng
      (let ((cls (pick-ambiguous-color cnt)))
        (if (null cls)
            (let ((cand (discrete-bijection n k ng nh)))
              (and (verify-space-map n cand (smap-ctx-dom-init ctx) (smap-ctx-cod-init ctx)
                                     (smap-ctx-dom-rels ctx) (smap-ctx-cod-rels ctx) (smap-ctx-ledger ctx))
                   cand))
            (iso-branch-children ctx n (position cls ng) k ng nh
                                 (orbit-branch-cands n nh (smap-ctx-cod-init ctx) (smap-ctx-cod-rels ctx)
                                                     k cls (smap-ctx-orbit-prune ctx)
                                                     (smap-ctx-ledger ctx))))))))

(defun find-space-map (dom-space cod-space dom-init cod-init dom-rels cod-rels
                       &key (mode :isomorphism) (max-backtracks 4096) (orbit-prune t) (ledger (make-ledger)))
  "Find an attribute- and relation-preserving map (:row COD-SPACE) on DOM-SPACE under MODE
(:ISOMORPHISM via 1-WL + certified McKay orbit pruning; :INJECTIVE subgraph monomorphism; or
:HOMOMORPHISM directed space map)."
  (unless (eq mode :isomorphism)
    (return-from find-space-map
      (find-directed-space-map dom-space cod-space dom-init cod-init dom-rels cod-rels
                               mode max-backtracks ledger)))
  (let ((n (space-n dom-space)))
    (unless (and (= n (space-n cod-space)) (= (length dom-init) (length cod-init))
                 (= (length dom-rels) (length cod-rels))
                 (every (lambda (dr cr) (= (length (car dr)) (length (car cr)))) dom-rels cod-rels))
      (return-from find-space-map (space-map-result :not-isomorphic nil)))
    (when (zerop n) (return-from find-space-map (space-map-result :isomorphic #())))
    (multiple-value-bind (cg0 kg0 ik-g cnt-g) (rank-canonical-groups dom-init n ledger)
      (multiple-value-bind (ch0 kh0 ik-h cnt-h) (rank-canonical-groups cod-init n ledger)
        (unless (and (= kg0 kh0) (equalp ik-g ik-h) (equalp cnt-g cnt-h))
          (return-from find-space-map (space-map-result :not-isomorphic nil)))
        (let* ((ctx (make-smap-ctx :nd n :nc n :dom-init dom-init :cod-init cod-init
                                   :dom-rels dom-rels :cod-rels cod-rels
                                   :orbit-prune orbit-prune :max-back max-backtracks :ledger ledger))
               (perm (iso-space-dfs ctx n cg0 ch0 kg0)))
          (space-map-result (cond (perm :isomorphic) ((smap-ctx-cutoff ctx) :cutoff) (t :not-isomorphic))
                            perm ctx))))))

;;; --- classes and banks ---

(defstruct (cls (:constructor %make-cls))
  "All the terms that denote one column on a space. It stores the column once, the smallest
term that denotes it, and an evidence grade (plan section 5.5): :observed means the same column
on this space, which is exact for any question about this space. CAT marks classes carrying an
attested Erlangen S_{Sigma\\{b_0}}-categorical payload sort (IRAE.md §14.7); AXIS marks classes
carrying a canonical rectangular tensor axis sort 0..d-1 on non-square rank-d containers."
  (id 0 :type fixnum) col base type (size 1d0 :type double-float) term (grade :observed)
  (cat nil :type boolean)
  (axis nil))

(defmethod print-object ((c cls) stream)
  (format stream "#<class ~d ~a>" (cls-id c) (cls-term c)))

(defstruct (bank (:constructor %make-bank))
  "Every class found so far on one space, from one set of leaves and operators. The class table
is content-addressed by type and column, so it is also the memo of evaluation: a term whose
column is already present at its type costs one evaluation and stores nothing."
  space
  op-names types                          ; what the bank was asked to enumerate over
  (operators :unset)                      ; the operators themselves, fixed at the first enumeration
  (leaves '())                            ; variable name -> its column on this space
  (late-leaves '())                       ; (size term column): constants that count for more
                                          ; than one node, each entered when its size is reached
  (table (make-hash-table))               ; column hash -> list of classes with that hash
  (terms (make-hash-table :test 'eq))     ; cls-term -> class (O(1) lookup for certified law pruning)
  (by (make-hash-table :test 'equal))     ; (type . size) -> vector of classes, in creation order
  (all (make-array 64 :adjustable t :fill-pointer 0))
  (done 1d0 :type double-float)           ; the largest cost fully enumerated
  (levels '())                            ; the costs at which the bank has classes, ascending
  next                                    ; (done . the next level), once worked out for DONE
  cursor                                  ; where enumeration stands inside size DONE + 1
  staged                                  ; a candidate that is evaluated and not yet paid for
  (debt 0 :type fixnum)                   ; the work still owed for STAGED
  buffer                                  ; scratch column for candidates
  (candidates 0) (cells 0) (collisions 0) (dropped 0)
  skip-op                                 ; function of (operator size): true when no term of that
                                          ; size built with the operator can be part of an answer
  (skipped 0)                             ; operators skipped at some size by SKIP-OP
  skip-candidate                          ; function of (operator classes): true when the candidate
                                          ; need not be evaluated, because a law already places it
  (pruned 0)                              ; candidates skipped by SKIP-CANDIDATE
  on-evaluate                             ; function of (operator classes column) for every
                                          ; candidate evaluated: how the probe bank is observed
  on-new                                  ; function of a new class; a true value stops enumeration
  on-collision                            ; function of (class op args) when a term hits a class
  defer                                   ; function of (operator classes): the rank of the
                                          ; candidate. One of rank 0 is evaluated in the first
                                          ; pass of its level; one of a higher rank waits
  marks                                   ; the rank of each candidate of the first pass of the
                                          ; level in hand, in order
  (ranks '())                             ; the ranks above 0 given in that level, ascending
  (waiting 0)                             ; how many candidates of that level still wait
  (put-off 0)                             ; candidates put off at any level, for measurement
  pass-starts                             ; (level . ids) for the last level that was enumerated
                                          ; in more than one pass: the id of the first class of
                                          ; each pass after the first, in order
  costs                                   ; a table from an operator to (cells . rows): what its
                                          ; candidates were charged, and the rows they were
                                          ; evaluated on. The banks of one search share one
                                          ; table. Nil: no such count is kept
  base-map base-n                         ; optional (:ROW ROOT) pullback map & root row count (§4.2)
  axis-map)                               ; optional #(c0 ... c_{d-1}) canonical axis IDs for non-square rank-d tensors

(defun make-bank (space op-names &key types)
  "A bank on SPACE over the operators named OP-NAMES, instantiated at TYPES and at the types of
the leaves added before the first enumeration."
  (%make-bank :space space :op-names op-names :types types
              :buffer (make-array (space-n space) :initial-element nil)))

(defun bank-size (bank) (length (bank-all bank)))

(defun classes (bank type size)
  (or (gethash (cons type (float size 1d0)) (bank-by bank)) #()))

(defun lookup (bank column type &optional (hash (col-hash column)))
  "The class of BANK of TYPE whose column is COLUMN, or nil. One hash probe. A column is typed
(values.lisp): the same cells at two types are two classes, since an integer and an element of
a field, or two empty sequences of different element types, are not interchangeable."
  (dolist (c (gethash hash (bank-table bank)))
    (when (and (equal type (cls-type c)) (col= (cls-col c) column)) (return c))))

(defun new-class (bank column hash type size term)
  (let* ((size (float size 1d0))
         (c (%make-cls :id (bank-size bank) :col column :type type :size size :term term))
         (key (cons type size)))
    (push c (gethash hash (bank-table bank)))
    (setf (gethash term (bank-terms bank)) c)
    (vector-push-extend c (or (gethash key (bank-by bank))
                              (setf (gethash key (bank-by bank))
                                    (make-array 16 :adjustable t :fill-pointer 0))))
    (vector-push-extend c (bank-all bank))
    (unless (member size (bank-levels bank))
      (setf (bank-levels bank) (sort (cons size (copy-list (bank-levels bank))) #'<)))
    c))

(defun add-leaf (bank term column)
  "Enter a leaf: the class of TERM, a variable or constant whose column on this space is COLUMN.
A leaf whose column is already present joins that class."
  (assert (= (length column) (space-n (bank-space bank))))
  (assert (eq :unset (bank-operators bank)) () "Leaves must be added before enumeration starts")
  (when (eq :var (term-kind term))
    (setf (bank-leaves bank) (append (bank-leaves bank) (list (cons (term-head term) column)))))
  (or (lookup bank column (term-type term))
      (new-class bank column (col-hash column) (term-type term) 1 term)))

(defun add-constant (bank value type)
  "Enter the constant VALUE. One that counts for a single node is a leaf. One that counts for
more is kept aside and entered when the enumeration reaches its size."
  (let ((term (const value type))
        (bcol (and (bank-base-n bank) (make-array (bank-base-n bank) :initial-element value))))
    (if (= 1 (term-size term))
        (let ((c (add-leaf bank term (constant-column (bank-space bank) value))))
          (when (and bcol (null (cls-base c))) (setf (cls-base c) bcol))
          c)
        (push (list (term-size term) term (constant-column (bank-space bank) value) bcol)
              (bank-late-leaves bank)))))

(defun seq-nesting-depth (tp)
  "Nesting depth of (:SEQ ...) wrappers on type TP (0 for scalars, 2 for 2D grids, d for rank-d tensors)."
  (if (seq-type-p tp) (1+ (seq-nesting-depth (second tp))) 0))

(defun merge-axes (a b)
  "Combine two optional axis IDs (NIL = neutral, :MIXED = conflicting)."
  (cond ((or (eq a :mixed) (eq b :mixed)) :mixed)
        ((null a) b) ((null b) a)
        ((= a b) a) (t :mixed)))

(defun term-axis-walk (tm guards axis-map d)
  (case (term-kind tm)
    (:var (let ((g (and guards (cdr (assoc tm guards :test #'eq)))))
            (cond ((integerp g) g)
                  ((= d (seq-nesting-depth (term-type tm))) (svref axis-map 0)))))
    (:app (let ((nm (op-name (term-head tm))) (args (term-args tm)))
            (case nm
              ((length set_at update_at scatter) (term-axis-walk (first args) guards axis-map d))
              (at (let ((k (seq-nesting-depth (term-type tm))))
                    (and (<= 1 k (1- d))
                         (integerp (term-axis-walk (first args) guards axis-map d))
                         (svref axis-map (- d k)))))
              ((+ - * / mod if try)
               (let ((acc nil))
                 (dolist (a (if (eq nm 'if) (rest args) args) acc)
                   (setf acc (merge-axes acc (term-axis-walk a guards axis-map d)))))))))))

(defun term-inferred-axis (tm guards axis-map)
  "Infer canonical tensor axis ID (0..d-1) for term TM under GUARDS and AXIS-MAP, or NIL when
neutral, mixed, or derived from a non-tensor sequence (such as WHERE)."
  (let ((ax (and axis-map (term-axis-walk tm guards axis-map (length axis-map)))))
    (and (integerp ax) ax)))

(defun enter-late-leaves (bank size)
  "Enter the constants that count for SIZE nodes, unless a smaller term has their column already."
  (let ((amap (bank-axis-map bank)))
    (dolist (late (remove size (reverse (bank-late-leaves bank)) :test-not #'= :key #'first))
      (destructuring-bind (at term column &optional bcol cat-p) late
        (declare (ignore at))
        (let ((old (lookup bank column (term-type term)))
              (ax (and amap (term-inferred-axis term nil amap))))
          (cond (old (if (and bcol (null (cls-base old))) (setf (cls-base old) bcol))
                     (unless cat-p (setf (cls-cat old) nil))
                     (unless ax (setf (cls-axis old) nil)))
                (t (let ((c (new-class bank column (col-hash column) (term-type term) size term)))
                     (setf (cls-base c) bcol (cls-cat c) (and cat-p t) (cls-axis c) ax)
                     (if (bank-on-new bank) (funcall (bank-on-new bank) c))))))))))

(defvar *use-size-order*)

(defun bank-live-direct-entry-safe-p (bank)
  "True when BANK can safely accept a new class at size <= BANK-DONE without desynchronizing
an in-flight multi-pass deferral cursor or violating *USE-SIZE-ORDER* completeness."
  (and (not (and (boundp '*use-size-order*) *use-size-order*))
       (null (bank-defer bank))
       (null (bank-marks bank))
       (not (and (bank-cursor bank) (cursor-rank (bank-cursor bank))))))

(defun stage-or-enter-bank-leaf (bank bits term column &optional bcol cat-p)
  "Stage TERM onto BANK before or during enumeration without stranding entries whose cost BITS is
already <= BANK-DONE (entering directly when safe, or staging at the next frontier beyond any
in-flight multi-pass cursor or *USE-SIZE-ORDER* boundary)."
  (let* ((sz (max 1d0 (float bits 1d0)))
         (tp (term-type term))
         (old (lookup bank column tp))
         (ax (and (bank-axis-map bank) (term-inferred-axis term nil (bank-axis-map bank)))))
    (cond (old
           (when (and bcol (null (cls-base old))) (setf (cls-base old) bcol))
           (unless cat-p (setf (cls-cat old) nil))
           (unless ax (setf (cls-axis old) nil))
           nil)
          ((find term (bank-late-leaves bank) :key #'second :test #'eq)
           nil)
          ((and (eq :unset (bank-operators bank)) (= sz 1d0) (not cat-p))
           (let ((c (add-leaf bank term column)))
             (when (and bcol (null (cls-base c))) (setf (cls-base c) bcol))
             (when ax (setf (cls-axis c) ax))
             t))
          ((and (not (eq :unset (bank-operators bank))) (<= sz (bank-done bank)))
           (cond ((bank-live-direct-entry-safe-p bank)
                  (let ((c (new-class bank column (col-hash column) tp sz term)))
                    (setf (cls-base c) bcol (cls-cat c) (and cat-p t) (cls-axis c) ax
                          (bank-next bank) nil)
                    (when (bank-on-new bank) (funcall (bank-on-new bank) c))
                    t))
                 (t
                  (let* ((cur-sz (if (bank-cursor bank) (cursor-size (bank-cursor bank)) (bank-done bank)))
                         (eff (+ (max (bank-done bank) cur-sz) 0.25d0)))
                    (push (list eff term column bcol (and cat-p t)) (bank-late-leaves bank))
                    (setf (bank-next bank) nil)
                    t))))
          (t
           (push (list sz term column bcol (and cat-p t)) (bank-late-leaves bank))
           (unless (eq :unset (bank-operators bank))
             (setf (bank-next bank) nil))
           t))))

(defun fix-operators (bank)
  "The operators of BANK. They are fixed at the first enumeration, from the types of the leaves."
  (if (eq :unset (bank-operators bank))
      (setf (bank-operators bank)
            (op-instances (bank-op-names bank)
                          (remove-duplicates
                           (append (bank-types bank)
                                   (map 'list #'cls-type (bank-all bank))
                                   (mapcar (lambda (late) (term-type (second late))) (bank-late-leaves bank)))
                           :test #'equal :from-end t)))
      (bank-operators bank)))

;;; --- evaluation by column ---

(defun eval-strict-cell (fn arity columns r)
  (declare (type function fn) (type fixnum arity r))
  (case arity
    (1 (let ((x (svref (first columns) r))) (if (status-p x) x (funcall fn x))))
    (2 (let ((x (svref (first columns) r)) (y (svref (second columns) r)))
         (cond ((status-p x) x) ((status-p y) y) (t (funcall fn x y)))))
    (t (let ((cells (mapcar (lambda (c) (svref c r)) columns)))
         (or (find-if #'status-p cells) (apply fn cells))))))

(defun apply-op-column (op columns buffer n)
  "Apply OP down the argument COLUMNS into BUFFER. Returns the hash of the result, whether any
cell is a value, and the work spent beyond one unit per row."
  (declare (type simple-vector buffer) (type fixnum n))
  (let ((fn (op-fn op)) (strict (op-strict op)) (arity (op-arity op))
        (h +hash-seed+) (any nil) (*spent* 0) (*fuel* 0))
    (declare (type function fn) (type fixnum h arity))
    (dotimes (r n (values h any *spent*))
      ;; each cell has its own fuel (section 7.1): one that exceeds it is out of fuel
      (setf *fuel* (+ *spent* *cell-fuel*))
      (let ((v (if strict
                   (eval-strict-cell fn arity columns r)
                   (apply fn (mapcar (lambda (c) (svref c r)) columns)))))
        (unless (status-p v) (setf any t))
        (setf (svref buffer r) v h (hash-mix h (cell-hash v)))))))

;;; --- enumeration, by size, of terms over classes ---
;;;
;;; A candidate is one operator applied to classes already in the bank. Its arguments are
;;; classes and never raw terms, so each class is built on once however many terms denote it.
;;; The sizes of the argument classes of a candidate of size S sum to S - 1, so the classes a
;;; size is built from are complete before it starts, and the order of candidates is fixed.
;;;
;;; Enumeration is resumable and its result does not depend on how its budget is sliced. A
;;; candidate is evaluated, and its column is filed only once its cost has been charged. If the
;;; budget ends first, the candidate stays staged with its debt, and the next call pays the rest
;;; before doing anything else. This is v1's discipline of staged work (PAY-DEBT).

(defstruct cursor
  size ops op splits vectors index
  starts limits  ; for each argument, where its index begins and where it ends in its vector
  blocks         ; for a cursor with a window: the blocks of the split in hand still to go through
  (count 0)      ; how many candidates this cursor has given out
  seen           ; in a first pass: for each operator gone through, last first, a list of the
                 ; operator, COUNT when its candidates began, and a property list from a rank to
                 ; how many of them were put off with it. In a later pass: those entries in order
  rank           ; nil in a first pass. In a later pass, the rank that it goes through; its OPS
                 ; are then the entries of SEEN
  need           ; when set, a level: only the splits that have a part at that level are gone through
  without        ; when set, a level: the splits that have a part at that level are left out
  window         ; when set, a list (level lo hi). Of the candidates that take a class of that
                 ; level, only those are given whose newest such class has an id from LO, or
                 ; from the first when LO is nil, to below HI, or to the last when HI is nil. A
                 ; candidate that takes none is given only when LO is nil
  every)         ; when true, the look-ahead skips no operator for this cursor: it reads the
                 ; level for the rivals of a term that is already held

;;; Enumeration goes by cost. A level is a cost at which the bank has classes. A candidate of
;;; cost T is an operator of price p applied to classes whose costs sum to T - p, so its
;;; arguments lie at lower levels, which are complete. When every price is one the levels are
;;; the sizes 1, 2, 3, ... and this is enumeration by size.

(defun level-splits (levels total parts)
  "Every way to write TOTAL as an ordered sum of PARTS of the LEVELS, which are ascending."
  (cond ((= parts 0) (if (= total 0) (list '()) '()))
        ((= parts 1) (if (member total levels :test #'=) (list (list total)) '()))
        (t (loop for first in levels
                 while (< first total)
                 append (mapcar (lambda (rest) (cons first rest))
                                (level-splits levels (- total first) (1- parts)))))))

(defun least-sum-above (levels parts floor)
  "The least sum of PARTS of the LEVELS that is greater than FLOOR, or nil."
  (cond ((= parts 0) (and (< floor 0) 0))
        ((null levels) nil)
        (t (let ((best nil))
             (dolist (first levels best)
               (let ((rest (least-sum-above levels (1- parts) (- floor first))))
                 (when (and rest (or (null best) (< (+ first rest) best)))
                   (setf best (+ first rest)))))))))

(defun least-cost-above (bank done levels)
  "The least cost above DONE that a term built on classes at LEVELS can have: an operator's price
and the costs of its arguments, or a constant that enters at that cost. Nil when there is none."
  (let ((best nil) (seen '()))
    (flet ((offer (cost) (when (and cost (> cost done) (or (null best) (< cost best))) (setf best cost))))
      (dolist (late (bank-late-leaves bank)) (offer (first late)))
      (dolist (op (fix-operators bank))
        (let ((kind (cons (price (op-name op)) (op-arity op))))
          (unless (member kind seen :test #'equal)
            (push kind seen)
            (let ((sum (least-sum-above levels (cdr kind) (- done (car kind)))))
              (offer (and sum (+ (car kind) sum))))))))
    best))

(defvar *kw-next-level-fn* nil)
(defvar *kw-next-candidate-fn* nil)
(defvar *kw-enumerate-fn* nil)

(defun next-level (bank)
  "The least cost above the last complete one that some term of the bank can have. Nil when there
is none. Types are not looked at, so a level may turn out to hold nothing."
  (let ((done (bank-done bank)))
    (if (and (bank-next bank) (= done (car (bank-next bank))))
        (or (cdr (bank-next bank)) (and *kw-next-level-fn* (funcall *kw-next-level-fn* bank)))
        (let ((best (least-cost-above bank done (bank-levels bank))))
          (setf (bank-next bank) (cons done best))
          (or best (and *kw-next-level-fn* (funcall *kw-next-level-fn* bank)))))))

(defun levels-with (bank level)
  "The levels of BANK with LEVEL among them, ascending."
  (if (member level (bank-levels bank) :test #'=)
      (bank-levels bank)
      (sort (cons level (copy-list (bank-levels bank))) #'<)))

(defun level-above (bank level)
  "The level that follows LEVEL once LEVEL has classes: what NEXT-LEVEL gives when it is complete."
  (least-cost-above bank level (levels-with bank level)))

(defun consumers (bank level type)
  "The operators that could take a class of LEVEL on to a term of TYPE at the level that follows
it, each with the place of that class among its arguments: a list of (operator . position)."
  (let ((levels (levels-with bank level)) (above (level-above bank level)) (found '()))
    (loop for op in (and above (fix-operators bank))
          when (equal type (op-res op)) do
            (dolist (split (level-splits levels (- above (price (op-name op))) (op-arity op)))
              (loop for part in split for k from 0
                    when (= part level) do (pushnew (cons op k) found :test #'equal))))
    (nreverse found)))

(defun candidate-matches-p (op args target n)
  "True when OP applied to the classes ARGS gives the column TARGET. It is evaluated one row at a
time and stops at the first row that differs. Returns also the rows evaluated, and the work
spent beyond one unit for each of them."
  (let ((fn (op-fn op)) (columns (mapcar #'cls-col args)) (strict (op-strict op))
        (*spent* 0) (*fuel* 0))
    (declare (type function fn))
    (dotimes (r n (values t n *spent*))
      (setf *fuel* (+ *spent* *cell-fuel*))
      (let* ((cells (mapcar (lambda (column) (svref column r)) columns))
             (v (or (and strict (find-if #'status-p cells)) (apply fn cells))))
        (unless (cell= v (svref target r))
          (return (values nil (1+ r) *spent*)))))))

(defun cell-cost (bank op)
  "The mean cost, in cells, of applying OP on one row, over the candidates of OP that were
evaluated so far where the table of BANK is kept: one for the application, and the work inside
it, which for a library function is the work of its body. One until OP has been applied."
  (let ((entry (and (bank-costs bank) (gethash op (bank-costs bank)))))
    (if entry (/ (car entry) (cdr entry)) 1)))

(defun level-candidates (bank cost &optional result)
  "How many candidates the level at COST has: for each operator and each way to split what is
left of COST among its arguments, the product of the numbers of classes at those levels. It is
what enumerating that level will evaluate, known before any of it is done. With RESULT, a type,
only the candidates whose result is of that type are counted: those are the ones a comparison reads. The second
value is what evaluating the counted candidates on one row is expected to cost, in cells, each
at the mean cost of its operator so far (CELL-COST)."
  (let ((levels (bank-levels bank)) (count 0) (cells 0))
    (loop for op in (fix-operators bank)
          when (or (null result) (equal result (op-res op))) do
            (let ((mine (loop for split in (level-splits levels (- cost (price (op-name op))) (op-arity op))
                              sum (let ((product 1))
                                    (loop for type in (op-args op) for size in split
                                          do (setf product (* product (length (classes bank type size))))
                                          while (plusp product))
                                    product))))
              (incf count mine)
              (incf cells (* mine (cell-cost bank op)))))
    (values count (ceiling cells))))

(defun level-after (bank cost)
  "The least level of BANK above COST, or nil."
  (find cost (bank-levels bank) :test #'<))

(defun level-before (bank cost)
  "The greatest level of BANK below COST, or nil."
  (find cost (bank-levels bank) :from-end t :test #'>))

(defun classes-before (vector id)
  "How many classes of VECTOR, which is in the order of their creation, have an id below ID."
  (let ((lo 0) (hi (length vector)))
    (loop while (< lo hi)
          do (let ((mid (floor (+ lo hi) 2)))
               (if (< (cls-id (aref vector mid)) id) (setf lo (1+ mid)) (setf hi mid))))
    lo))

(defun window-blocks (window split vectors)
  "The candidates over VECTORS, the classes at the levels of SPLIT, that WINDOW admits, as a list of blocks."
  (destructuring-bind (level lo hi) window
    (let ((at (loop for part in split for p from 0 when (= part level) collect p))
          (k (length vectors)))
      (flet ((block-at (pivot)
               (let ((starts (make-array k :initial-element 0))
                     (limits (map 'simple-vector #'length vectors)))
                 (dolist (q at)
                   (let* ((vector (svref vectors q))
                          (from (if lo (classes-before vector lo) 0))
                          (to (if hi (classes-before vector hi) (length vector))))
                     (setf (svref limits q) (if (< q pivot) from to))
                     (if (= q pivot) (setf (svref starts q) from))))
                 (and (every #'< starts limits) (list vectors starts limits)))))
        (cond (at (loop for pivot in at for found = (block-at pivot) when found collect found))
              (lo '())
              (t (list (list vectors (make-array k :initial-element 0)
                             (map 'simple-vector #'length vectors)))))))))

(defun advance-cursor-odometer (cursor)
  (let* ((vectors (cursor-vectors cursor)) (index (cursor-index cursor))
         (starts (cursor-starts cursor)) (limits (cursor-limits cursor))
         (args (loop for v across vectors for i across index collect (aref v i))))
    (loop for p downfrom (1- (length vectors)) to 0
          do (if (< (incf (svref index p)) (svref limits p))
                 (return)
                 (setf (svref index p) (svref starts p)))
          finally (setf (cursor-vectors cursor) nil))
    (values (cursor-op cursor) args (1- (incf (cursor-count cursor))))))

(defun open-cursor-block (cursor found)
  (destructuring-bind (vectors starts limits) found
    (setf (cursor-vectors cursor) vectors (cursor-starts cursor) starts
          (cursor-limits cursor) limits (cursor-index cursor) (copy-seq starts))))

(defun open-cursor-split (bank cursor split)
  (when (or (and (cursor-need cursor) (not (member (cursor-need cursor) split :test #'=)))
            (and (cursor-without cursor) (member (cursor-without cursor) split :test #'=)))
    (return-from open-cursor-split nil))
  (let ((vectors (map 'simple-vector (lambda (type size) (classes bank type size))
                      (op-args (cursor-op cursor)) split)))
    (when (find 0 vectors :key #'length) (return-from open-cursor-split nil))
    (if (cursor-window cursor)
        (setf (cursor-blocks cursor) (window-blocks (cursor-window cursor) split vectors))
        (open-cursor-block cursor (list vectors (make-array (length vectors) :initial-element 0)
                                        (map 'simple-vector #'length vectors))))))

(defun begin-cursor-op (bank cursor op)
  (setf (cursor-op cursor) op
        (cursor-splits cursor)
        (level-splits (bank-levels bank) (- (cursor-size cursor) (price (op-name op))) (op-arity op))))

(defun step-raw-cursor-op (bank cursor entry)
  (cond ((cursor-rank cursor)
         (destructuring-bind (op start put-off) entry
           (when (plusp (getf put-off (cursor-rank cursor) 0))
             (setf (cursor-count cursor) start)
             (begin-cursor-op bank cursor op))))
        ((and (bank-skip-op bank) (not (cursor-every cursor))
              (funcall (bank-skip-op bank) entry (cursor-size cursor)))
         (incf (bank-skipped bank)))
        (t (push (list entry (cursor-count cursor) '()) (cursor-seen cursor))
           (begin-cursor-op bank cursor entry))))

(defun raw-next-candidate (bank cursor)
  "The next candidate of the cursor's size as an operator and a list of argument classes, or
nil when the size is exhausted. The third value is the candidate's place among those of its pass:
the same candidate has the same place in every pass of its level."
  (loop
    (cond ((cursor-vectors cursor) (return (advance-cursor-odometer cursor)))
          ((cursor-blocks cursor) (open-cursor-block cursor (pop (cursor-blocks cursor))))
          ((cursor-splits cursor) (open-cursor-split bank cursor (pop (cursor-splits cursor))))
          ((cursor-ops cursor) (step-raw-cursor-op bank cursor (pop (cursor-ops cursor))))
          (t (return nil)))))

(defun next-candidate (bank cursor)
  (if (and *kw-next-candidate-fn* (not (eq cursor (bank-cursor bank))))
      (funcall *kw-next-candidate-fn* bank cursor)
      (raw-next-candidate bank cursor)))

(defconstant +last-rank+ 255
  "The highest rank a candidate can be given: a rank is kept in one byte, and a higher one counts
as this one.")

(defun put-off (bank place rank)
  "Record that the candidate at PLACE in the first pass of the level in hand waits, with RANK."
  (let ((marks (bank-marks bank)) (rank (min rank +last-rank+)))
    (when (or (null marks) (>= place (length marks)))
      (let ((new (make-array (max 1024 (* 2 (1+ place))) :element-type '(unsigned-byte 8)
                                                         :initial-element 0)))
        (when marks (replace new marks))
        (setf marks (setf (bank-marks bank) new))))
    (setf (aref marks place) rank)
    (unless (member rank (bank-ranks bank))
      (setf (bank-ranks bank) (sort (cons rank (copy-list (bank-ranks bank))) #'<)))
    (incf (bank-waiting bank))
    (incf (bank-put-off bank))
    rank))

(defun rank-at (bank place)
  "The rank that the candidate at PLACE in the first pass of the level in hand was given."
  (let ((marks (bank-marks bank)))
    (if (and marks (< place (length marks))) (aref marks place) 0)))

(defun between-passes-p (bank level)
  "True when the first pass of LEVEL is over and its last pass is not: the level is incomplete."
  (let ((cursor (bank-cursor bank)))
    (and cursor (cursor-rank cursor) (= level (cursor-size cursor)))))

(defun passes-over (bank level)
  "How many passes of LEVEL are over while candidates of it still wait. 0 when the level is not
between two passes."
  (let ((starts (bank-pass-starts bank)))
    (if (and (between-passes-p bank level) starts (= level (car starts)))
        (length (cdr starts))
        0)))

(defun stage-candidate (bank op args)
  "Evaluate the candidate into the bank's buffer and stage it with its cost, commuting evaluation
with BANK-BASE-MAP via REINDEX whenever every argument is base-invariant (§4.2 Stage 1, §14.7)."
  (let* ((n (space-n (bank-space bank)))
         (bmap (bank-base-map bank))
         (bn (and bmap (bank-base-n bank))))
    (multiple-value-bind (hash any extra bbuf)
        (if (and bn args (every #'cls-base args))
            (let ((bb (make-array bn)) (buf (bank-buffer bank)) (h +hash-seed+) (a nil))
              (multiple-value-bind (bh ba bextra)
                  (apply-op-column op (mapcar #'cls-base args) bb bn)
                (declare (ignore bh ba))
                (dotimes (r n (values h a bextra bb))
                  (let ((v (svref bb (svref bmap r))))
                    (unless (status-p v) (setf a t))
                    (setf (svref buf r) v h (hash-mix h (cell-hash v)))))))
            (apply-op-column op (mapcar #'cls-col args) (bank-buffer bank) n))
      (incf (bank-candidates bank))
      (when (bank-costs bank)
        (let ((entry (or (gethash op (bank-costs bank))
                         (setf (gethash op (bank-costs bank)) (cons 0 0)))))
          (incf (car entry) (+ n extra))
          (incf (cdr entry) n)))
      (setf (bank-staged bank) (list op args hash any bbuf)
            (bank-debt bank) (+ n extra)))))

(defun op-propagates-cat-p (op args)
  "Propagate Erlangen categorical payload provenance through parametric (?A/?E) container & control
operators while clearing cardinal (:INT/?N/:BOOL) outputs like LENGTH (IRAE.md §14.7)."
  (let* ((def (op-def op)) (rpat (and def (opdef-res def))))
    (and rpat (not (or (eq rpat :int) (eq rpat :bool) (numeric-type-variable-p rpat)))
         (if (eq 'at (op-name op))
             (cls-cat (first args))
             (some (lambda (pat a)
                     (and (cls-cat a)
                          (not (or (eq pat :int) (eq pat :bool) (numeric-type-variable-p pat)))))
                   (opdef-args def) args)))))

(defun op-propagated-axis (axis-map op args)
  "Propagate canonical rank-d rectangular tensor axis sorts through LENGTH, AT, container updates,
and same-axis arithmetic/control operators."
  (let ((ax (case (op-name op)
              ((length set_at update_at scatter) (cls-axis (first args)))
              (at (when (and (cls-axis (first args)) (seq-type-p (op-res op)))
                    (let ((k (seq-nesting-depth (op-res op))) (d (length axis-map)))
                      (and (<= 1 k (1- d)) (svref axis-map (- d k))))))
              ((+ - * / mod try) (merge-axes (cls-axis (first args)) (cls-axis (second args))))
              (if (merge-axes (cls-axis (second args)) (cls-axis (third args)))))))
    (and (integerp ax) ax)))

(defun file-candidate (bank)
  "File the staged candidate, which is now paid for: a new class, or a collision with a class
already present. A column with no value in it is dropped. Returns what a hook returned."
  (destructuring-bind (op args hash any &optional bbuf) (bank-staged bank)
    (setf (bank-staged bank) nil)
    (incf (bank-cells bank) (space-n (bank-space bank)))
    (if (bank-on-evaluate bank) (funcall (bank-on-evaluate bank) op args (bank-buffer bank)))
    (unless any (incf (bank-dropped bank)) (return-from file-candidate nil))
    (let ((old (lookup bank (bank-buffer bank) (op-res op) hash))
          (amap (bank-axis-map bank)))
      (cond (old (if (and bbuf (null (cls-base old))) (setf (cls-base old) bbuf))
                 (incf (bank-collisions bank))
                 (and (bank-on-collision bank) (funcall (bank-on-collision bank) old op args)))
            (t (let ((c (new-class bank (copy-seq (bank-buffer bank)) hash (op-res op)
                                   (cursor-size (bank-cursor bank))
                                   (app-op op (mapcar #'cls-term args)))))
                 (setf (cls-base c) bbuf
                       (cls-cat c) (and (op-propagates-cat-p op args) t)
                       (cls-axis c) (and amap (op-propagated-axis amap op args)))
                 (and (bank-on-new bank) (funcall (bank-on-new bank) c))))))))

(defun finish-bank-cursor-pass (bank cursor)
  (let* ((rank (cursor-rank cursor))
         (later (find (or rank 0) (bank-ranks bank) :test #'<)))
    (cond (later
           (let ((entries (if rank (cursor-seen cursor) (reverse (cursor-seen cursor)))))
             (setf (bank-pass-starts bank)
                   (cons (cursor-size cursor)
                         (append (if rank (cdr (bank-pass-starts bank))) (list (bank-size bank))))
                   (bank-cursor bank) (make-cursor :size (cursor-size cursor) :ops entries :seen entries :rank later)))
           :pass)
          (t (unless rank (setf (bank-pass-starts bank) nil))
             (setf (bank-done bank) (cursor-size cursor)
                   (bank-cursor bank) nil (bank-marks bank) nil
                   (bank-ranks bank) '() (bank-waiting bank) 0)
             nil))))

(defun step-bank-cursor-cand (bank cursor op args place ledger limit)
  (cond ((null op) (finish-bank-cursor-pass bank cursor))
        ((cursor-rank cursor)
         (when (= (rank-at bank place) (cursor-rank cursor))
           (decf (bank-waiting bank)) (stage-candidate bank op args))
         nil)
        ((and (bank-skip-candidate bank) (funcall (bank-skip-candidate bank) op args))
         (incf (bank-pruned bank)) nil)
        (t (let* ((ans (and (bank-defer bank) (funcall (bank-defer bank) op args)))
                  (rank (if (eq ans t) 1 (or ans 0))))
             (if (zerop rank)
                 (progn (stage-candidate bank op args) nil)
                 (progn (incf (getf (third (first (cursor-seen cursor))) (put-off bank place rank) 0))
                        (and (>= (ledger-total ledger) limit) :cutoff)))))))

(defun flush-staged-candidate (bank ledger limit)
  (pay-debt (bank-debt bank) (max 0 (- limit (ledger-total ledger))) ledger :enumerate)
  (if (plusp (bank-debt bank)) :cutoff (file-candidate bank)))

(defun ensure-bank-cursor (bank max-size operators)
  (or (bank-cursor bank)
      (let ((next (next-level bank)))
        (cond ((or (null next) (> next max-size))
               (setf (bank-done bank) (max (bank-done bank) (float max-size 1d0))) nil)
              (t (enter-late-leaves bank next)
                 (setf (bank-cursor bank) (make-cursor :size next :ops (copy-list operators))))))))

(defun raw-enumerate (bank max-size ledger budget)
  "Enumerate the terms of BANK up to the cost MAX-SIZE, charging LEDGER at most BUDGET units."
  (let ((limit (+ (ledger-total ledger) budget)) (operators (fix-operators bank)))
    (loop
      (when (bank-staged bank)
        (let ((stop (flush-staged-candidate bank ledger limit)))
          (if stop (return stop))))
      (let ((cursor (ensure-bank-cursor bank max-size operators)))
        (unless cursor (return :done))
        (multiple-value-bind (op args place) (next-candidate bank cursor)
          (let ((res (step-bank-cursor-cand bank cursor op args place ledger limit)))
            (if res (return res))))))))

(defun enumerate (bank max-size ledger budget)
  (if *kw-enumerate-fn*
      (funcall *kw-enumerate-fn* bank max-size ledger budget)
      (raw-enumerate bank max-size ledger budget)))

;;; --- evaluating a given term on a space ---

(defun term-column (term space leaves &optional (memo (make-hash-table :test 'eq)) (allow-lam t))
  "The column that TERM denotes on SPACE. LEAVES is an alist from variable names to their
columns on SPACE. MEMO, a table from term to column, shares the work across calls: with
hash-consed terms a shared sub-term is evaluated once. Returns the column and the work spent,
one unit per cell and what the cell functions spend inside. When ALLOW-LAM is true and TERM
contains a lambda, evaluates row by row via RUN-TERM."
  (let ((n (space-n space)) (work 0))
    (when (and allow-lam (not (binder-free-p term)))
      (let* ((params (mapcar #'car leaves))
             (fn (cond ((term-holes term) nil)
                       ((eq :eager *use-jit-pid*) (ensure-compiled-term-fn term params))
                       (*use-jit-pid* (ensure-adaptive-term-fn term params))
                       (t nil)))
             (out (make-array n)))
        (return-from term-column
          (dotimes (r n (values out work))
            (multiple-value-bind (val w)
                (if fn
                    (run-compiled-term fn (mapcar (lambda (vc) (svref (cdr vc) r)) leaves) :fuel 20000)
                    (run-term term (mapcar (lambda (vc) (cons (car vc) (svref (cdr vc) r))) leaves) :fuel 20000))
              (incf work (max 1 w))
              (setf (svref out r) val))))))
    (labels ((walk (term)
               (or (gethash term memo)
                   (setf (gethash term memo)
                         (ecase (term-kind term)
                           (:const (constant-column space (term-head term)))
                           (:var (or (cdr (assoc (term-head term) leaves))
                                     (error "No column for the variable ~a" (term-head term))))
                           (:app (let ((columns (mapcar #'walk (term-args term)))
                                       (out (make-array n)))
                                   (multiple-value-bind (hash any extra)
                                       (apply-op-column (term-head term) columns out n)
                                     (declare (ignore hash any))
                                     (incf work (+ n extra)))
                                   out)))))))
      (values (walk term) work))))

;;; --- Metered experiments and relational :TRIALS / :INSTANCES spaces (§4.1-4.2, §6.2 P2) ---

(declaim (ftype function finite-domain-size type-values))

(defun column-named (name columns)
  "The column of the variable named NAME among COLUMNS, an alist from a variable to its column."
  (cdr (or (find name columns :key (lambda (c) (term-head (car c)))) (error "No column ~a" name))))

(defun coded (values &key (test #'equal))
  "A column of whole numbers for VALUES, a sequence of anything: equal values get one number, and
the numbers go from 0 in the order in which the values first appear. Returns the column and the
list of the values in the order of their numbers."
  (let ((seen '()))
    (values (map 'simple-vector
                 (lambda (value)
                   (or (position value seen :test test)
                       (progn (setf seen (append seen (list value))) (1- (length seen)))))
                 values)
            seen)))

(defstruct trial-record id target rows leaves outcomes fault-codes total-spent defined)
(defstruct instance-row trait name sig data grade defs deps scope-digest trial-id)

(defparameter *boundary-integers* '(0 1 -1 2 -2 3 10 -10 100 -100)
  "Boundary integers included in interventional experiment spaces to expose edge behavior.")

(defun cell-fault-kind (cell)
  (cond ((not (status-p cell)) :ok)
        ((fault-p cell) (fault-op cell))
        ((fuel-out-p cell) :fuel-out)
        (t :none)))

(defun trial-witness-priority-p (r cell seen)
  (let ((h (cell-hash cell)))
    (when (or (< r 4) (status-p cell) (not (gethash h seen)))
      (setf (gethash h seen) t))))

(defun select-trial-witness-map (outcomes n &optional (cap 32))
  "Select up to CAP witness row indices prioritizing boundary rows 0..3, faults, and distinct output fibers (IRAE.md §10.4 #2)."
  (when (<= n cap)
    (let ((v (make-array n))) (dotimes (i n v) (setf (svref v i) i)) (return-from select-trial-witness-map v)))
  (let ((keep '()) (seen (make-hash-table :test 'eql)))
    (loop for r below n while (< (length keep) cap)
          when (trial-witness-priority-p r (svref outcomes r) seen) do (push r keep))
    (loop for r below n while (< (length keep) cap)
          unless (member r keep) do (push r keep))
    (coerce (sort keep #'<) 'simple-vector)))

(defun pack-trial-input-rows (wleaves m)
  "Transpose witness WLEAVES ((NAME . COL) ...) into a vector of M per-row argument vectors for TRIALS-SPACE."
  (let ((rows (make-array m)))
    (dotimes (r m rows)
      (setf (svref rows r) (coerce (mapcar (lambda (lc) (svref (cdr lc) r)) wleaves) 'simple-vector)))))

(defun record-trial (target space leaves outcomes fault-kinds spent total-spent &optional explicit-term)
  (declare (ignore fault-kinds spent))
  (let* ((vec (kernel-trials *kernel*)) (id (length vec))
         (n (space-n space)) (wmap (select-trial-witness-map outcomes n 32))
         (prev (reindex wmap outcomes))
         (wleaves (loop for (nm . col) in leaves collect (cons nm (reindex wmap col))))
         (tkey (if (term-p explicit-term)
                   (list :term (term->sexp explicit-term))
                   (etypecase target
                     (op (list :op (op-name target) (op-args target)))
                     (term (list :term (term->sexp target)))
                     (fnval (list :fn (fnval-name target)))
                     (function :oracle))))
         (fcodes (map 'simple-vector
                      (lambda (c) (cond ((not (status-p c)) 0) ((fault-p c) 1) ((fuel-out-p c) 2) (t 3)))
                      prev)))
    (vector-push-extend
     (make-trial-record :id id :target tkey :rows n :leaves wleaves :outcomes prev :fault-codes fcodes
                        :total-spent total-spent :defined (count-if-not #'status-p outcomes))
     vec)
    id))

(defun trials-space (&optional (kernel *kernel*))
  "Materialize KERNEL's persisted :TRIALS log as a relational store SPACE with witness INPUTS and OUTCOMES (IRAE.md §10.4 #2)."
  (let* ((vec (kernel-trials kernel)) (n (length vec)) (sp (make-space n :name :trials)))
    (multiple-value-bind (tcol targets) (coded (map 'list #'trial-record-target vec))
      (values sp
              (list (cons (var 'target :int) tcol)
                    (cons (var 'rows :int) (map 'simple-vector #'trial-record-rows vec))
                    (cons (var 'inputs (seq-of '?a))
                          (map 'simple-vector
                               (lambda (tr) (pack-trial-input-rows (trial-record-leaves tr) (length (trial-record-outcomes tr))))
                               vec))
                    (cons (var 'outcomes (seq-of '?a)) (map 'simple-vector #'trial-record-outcomes vec))
                    (cons (var 'fault-kinds (seq-of :int)) (map 'simple-vector #'trial-record-fault-codes vec))
                    (cons (var 'spent :int) (map 'simple-vector #'trial-record-total-spent vec))
                    (cons (var 'defined :int) (map 'simple-vector #'trial-record-defined vec)))
              targets))))

(defun eval-term-on-row-adaptive (tm leaves r)
  (if (or (not *use-jit-pid*) (term-holes tm) (term-small-binder-free-p tm 6))
      (ev tm (mapcar (lambda (lc) (cons (car lc) (svref (cdr lc) r))) leaves))
      (apply (ensure-adaptive-term-fn tm (mapcar #'car leaves))
             (mapcar (lambda (lc) (svref (cdr lc) r)) leaves))))

(defun eval-experiment-row (target leaves r fuel)
  (let ((*spent* 0) (*fuel* (max 0 fuel)))
    (values (etypecase target
              (op (let ((args (mapcar (lambda (lc) (svref (cdr lc) r)) leaves)))
                    (cond ((and (op-strict target) (find-if #'status-p args)))
                          ((> (incf *spent*) *fuel*) *fuel-out*)
                          (t (apply (op-fn target) args)))))
              (term (eval-term-on-row-adaptive target leaves r))
              (fnval (apply #'apply-fn target (mapcar (lambda (lc) (svref (cdr lc) r)) leaves)))
              (function (let ((args (mapcar (lambda (lc) (svref (cdr lc) r)) leaves)))
                          (handler-case (apply target args)
                            (error () (make-fault 'oracle args))))))
            (max 1 *spent*))))

(declaim (special *blackboard*))

(defvar *inside-bb-experiment* nil
  "Reentrancy guard when BB-ASK-EXPERIMENT delegates down into RUN-EXPERIMENT.")

(defun run-experiment (target space leaves &key (fuel *cell-fuel*) ledger (charge-tag :experiment) (persist t) term)
  "Execute TARGET (an OP, TERM, FNVAL, or external oracle function) across SPACE under per-row
sub-budget FUEL, charging LEDGER and persisting (OUTCOMES, FAULT-KINDS, SPENT) into :TRIALS.
When an episode *BLACKBOARD* is active, automatically routes through BB-ASK-EXPERIMENT so
in-episode self-experiments are causally linked and memoized on :MESSAGES."
  (when (and (not *inside-bb-experiment*)
             (boundp '*blackboard*) *blackboard*
             (fboundp 'bb-ask-experiment))
    (multiple-value-bind (outs fks spents tot qmsg tid)
        (funcall 'bb-ask-experiment *blackboard* target space leaves
                 :subkind :experiment :fuel fuel :ledger ledger
                 :charge-tag charge-tag :persist persist :term term)
      (declare (ignore qmsg))
      (return-from run-experiment (values outs fks spents tot tid))))
  (let* ((n (space-n space)) (outs (make-array n)) (fks (make-array n)) (spents (make-array n)) (tot 0))
    (dotimes (r n)
      (multiple-value-bind (val w) (eval-experiment-row target leaves r fuel)
        (incf tot w)
        (setf (svref outs r) val (svref fks r) (cell-fault-kind val) (svref spents r) w)))
    (if ledger (charge ledger charge-tag tot))
    (let ((tid (if persist (record-trial target space leaves outs fks spents tot term) *none*)))
      (values outs fks spents tot tid))))

(defun record-instance (trait name sig data &key op terms (grade :tested) (trial-id *none*) scope-digest explicit-deps)
  (let ((defs (if explicit-deps
                  '()
                  (if op (cons (op-def op) (copy-list (opdef-requires (op-def op))))
                      (copy-list (remove-if-not #'in-scope-p (gethash name (kernel-opdefs *kernel*)))))))
        (names (if (and name (not (keywordp name))
                        (remove-if-not #'in-scope-p (gethash name (kernel-opdefs *kernel*))))
                   (list name)
                   '())))
    (dolist (tm terms)
      (when (term-p tm)
        (setf defs (union defs (term-definitions tm) :test #'eq)
              names (union names (term-operators tm) :test #'eq))))
    (dolist (d defs) (pushnew (opdef-name d) names :test #'eq))
    (setf (gethash (list trait name sig) (kernel-instances *kernel*))
          (make-instance-row :trait trait :name name :sig sig :data data :grade grade
                             :defs (remove-duplicates defs :test #'eq)
                             :deps (or explicit-deps
                                       (mapcar (lambda (nm) (cons nm (name-semantic-digest nm))) names))
                             :scope-digest scope-digest
                             :trial-id trial-id))))

(defun instance-current-p (row)
  "True while every referenced operator in ROW's transitive closure keeps its semantic digest (IRAE.md §10.4 #1)."
  (and row
       (every #'current-definition-p (instance-row-defs row))
       (loop for (nm . dig) in (instance-row-deps row)
             always (and (plusp (name-semantic-digest nm))
                         (eql dig (name-semantic-digest nm))))))

(defun lookup-instance (trait name sig)
  (let ((row (or (gethash (list trait name sig) (kernel-instances *kernel*))
                 (and (consp sig) (symbolp (car sig)) (not (keywordp (car sig)))
                      (gethash (list trait name :any) (kernel-instances *kernel*))))))
    (and (instance-current-p row) row)))

(defun instances-space (&optional (kernel *kernel*) (trials-sp (trials-space kernel)))
  "Materialize live version-valid :INSTANCES rows as a typed store SPACE linked via (:ROW :TRIALS)."
  (let ((rows '()) (ntrials (space-n trials-sp)))
    (maphash (lambda (k row) (declare (ignore k)) (if (instance-current-p row) (push row rows)))
             (kernel-instances kernel))
    (setf rows (nreverse rows))
    (let ((sp (make-space (length rows) :name :instances)))
      (multiple-value-bind (tr-c traits) (coded (mapcar #'instance-row-trait rows))
        (multiple-value-bind (nm-c names) (coded (mapcar #'instance-row-name rows))
          (multiple-value-bind (sg-c sigs) (coded (mapcar #'instance-row-sig rows))
            (multiple-value-bind (gr-c grades) (coded (mapcar #'instance-row-grade rows))
              (values sp
                      (list (cons (var 'trait :int) tr-c)
                            (cons (var 'name :int) nm-c)
                            (cons (var 'sig :int) sg-c)
                            (cons (var 'grade :int) gr-c)
                            (cons (var 'trial (row-of trials-sp))
                                  (map 'simple-vector
                                       (lambda (r)
                                         (let ((id (instance-row-trial-id r)))
                                           (if (and (integerp id) (< -1 id ntrials)) id *none*)))
                                       rows)))
                      traits names sigs grades))))))))

(defun sample-int-value (state like)
  (let ((ints (remove-if-not #'integerp like)))
    (cond (ints
           (let ((lo (reduce #'min ints)) (hi (reduce #'max ints)))
             (+ lo (random (1+ (- hi lo)) state))))
          ((zerop (random 3 state))
           (nth (random (length *boundary-integers*) state) *boundary-integers*))
          (t (- (random 19 state) 9)))))

(defun made-up-seq-value (elem-type state like max-len)
  (let* ((vecs (remove-if-not #'simple-vector-p like))
         (lo (if vecs (reduce #'min vecs :key #'length) 0))
         (hi (if vecs (+ 3 (reduce #'max vecs :key #'length)) max-len))
         (elems (loop for s in vecs append (coerce s 'list))))
    (coerce (loop repeat (+ lo (random (1+ (- hi lo)) state))
                  collect (made-up-value elem-type state elems max-len))
            'simple-vector)))

(defvar *making-fnval-pool-p* nil)
(declaim (ftype function raw-enumerate design-experiment-space boundary-probe-cell sentinel-probe-cell))

(defun seed-fnval-probe-constants (bank types)
  (dolist (tp types)
    (case (type-kind tp)
      (:int (dolist (c '(0 1 2 -1)) (add-constant bank c :int)))
      (:bool (add-constant bank nil :bool) (add-constant bank t :bool))
      (:gf (dotimes (c (min 3 (second tp))) (add-constant bank c tp)))
      (:seq (add-constant bank #() tp)))))

(defun build-fnval-pool (fn-type)
  "Synthesize a deterministic basis of <= 12 metered VM FNVAL closures for FN-TYPE = (:FN ATYPES RTYPE)
by enumerating a 12-row mini-bank up to size 3, enabling X6 function-space laws and C[?f] loop probing
(docs/plan_v2c.md §11.2 X6; docs/information_routing_and_experimentation.md §4.1, §12.2 #1)."
  (let* ((atypes (second fn-type)) (rtype (third fn-type))
         (pvars (loop for tp in atypes for k from 0
                      collect (var (intern (format nil "%FP~d" k) '#:lisploop2) tp))))
    (when (or *making-fnval-pool-p* (null pvars))
      (return-from build-fnval-pool
        (loop for r below 2
              collect (make-closure (lam pvars (const (boundary-probe-cell 'f rtype r) rtype)) nil))))
    (let* ((*making-fnval-pool-p* t)
           (btypes (remove-duplicates
                    (append (collect-type-parts rtype)
                            (mapcan (lambda (t0) (copy-list (collect-type-parts t0))) atypes)
                            '(:int :bool))
                    :test #'equal)))
      (multiple-value-bind (sp leaves) (design-experiment-space pvars 12 :seed 20261206)
        (let ((bank (make-bank sp (remove-if-not (lambda (nm) (gethash nm (kernel-opdefs *kernel*)))
                                                 '(+ - * < = not_b length at tuple left right call))
                               :types btypes)))
          (loop for pv in pvars for (nil . col) in leaves do (add-leaf bank pv col))
          (seed-fnval-probe-constants bank (remove-if #'fn-type-p btypes))
          (raw-enumerate bank 3 (make-ledger) 240)
          (let* ((cands (loop for c across (bank-all bank)
                              when (and (equal rtype (cls-type c))
                                        (>= (count-if-not #'status-p (cls-col c)) 6))
                                collect c))
                 (ordered (append (remove-if-not (lambda (c) (position (svref (cls-col c) 0) (cls-col c) :test-not #'cell=)) cands)
                                  (remove-if (lambda (c) (position (svref (cls-col c) 0) (cls-col c) :test-not #'cell=)) cands)))
                 (picked (subseq ordered 0 (min 12 (length ordered)))))
            (or (mapcar (lambda (c) (make-closure (lam pvars (cls-term c)) nil)) picked)
                (list (make-closure (lam pvars (const (boundary-probe-cell 'f rtype 0) rtype)) nil)))))))))

(defun probe-fnval-pool (fn-type)
  (let ((gtp (default-vocab-type fn-type)))
    (or (gethash gtp (kernel-fnval-pools *kernel*))
        (setf (gethash gtp (kernel-fnval-pools *kernel*)) (build-fnval-pool gtp)))))

(defun made-up-value (type state &optional like (max-len 6))
  "Sample an interventional probe value of TYPE, respecting observed domain LIKE when provided."
  (ecase (type-kind type)
    (:int (sample-int-value state like))
    (:bool (zerop (random 2 state)))
    (:gf (random (second type) state))
    (:seq (made-up-seq-value (second type) state like max-len))
    (:tuple (loop for part in (rest type) for k from 0
                  collect (made-up-value part state (mapcar (lambda (v) (and (listp v) (nth k v))) like) max-len)))
    (:fn (let ((pool (or like (probe-fnval-pool type))))
           (nth (random (length pool) state) pool)))))

(defun probe-sequence (state &optional (max-len 7))
  (made-up-value (seq-of :int) state nil max-len))

(defun boundary-probe-cell (name type r)
  "Universal polymorphic boundary cell for row R in 0..3 across containers, scalars, fields, functions, and tuples."
  (let ((idx (mod (if (member name '($1 v1 b y k k0 x1 g)) (1+ r) r) 4)))
    (case (type-kind type)
      (:int (svref #(0 1 2 -1) idx))
      (:bool (oddp idx))
      (:gf (mod idx (second type)))
      (:seq (map 'simple-vector (lambda (j) (boundary-probe-cell name (second type) j))
                 (svref #(#() #(0) #(1 2) #(3 0 1)) idx)))
      (:tuple (loop for part in (rest type) for k from 0
                    collect (boundary-probe-cell name part (+ idx k))))
      (:fn (let ((pool (probe-fnval-pool type)))
             (nth (mod idx (length pool)) pool)))
      (t (made-up-value type (sb-ext:seed-random-state (1+ idx)))))))

(defun made-up-rows (variables count &key like (seed 20261126) (max-len 6))
  (let ((state (sb-ext:seed-random-state seed))
        (use-b (and (null like) (>= count 6))))
    (loop for r below count
          collect (loop for v in variables
                        collect (cons (term-head v)
                                      (if (and use-b (< r 4))
                                          (boundary-probe-cell (term-head v) (term-type v) r)
                                          (made-up-value (term-type v) state
                                                         (cdr (assoc (term-head v) like)) max-len)))))))

(defun rows->experiment-space (variables rows &optional (name :experiment))
  (let ((sp (make-space (length rows) :name name)))
    (values sp
            (loop for v in variables for nm = (term-head v)
                  collect (cons nm (map 'simple-vector (lambda (r) (cdr (assoc nm r))) rows)))
            rows)))

(defun sentinel-probe-cell (type r)
  (let ((base (+ 101 (* 37 r))))
    (case (type-kind type)
      (:int base)
      (:gf (mod base (second type)))
      (:bool (evenp r))
      (:seq (coerce (loop for j below (if (zerop r) 0 (1+ (mod r 4)))
                          collect (sentinel-probe-cell (second type) (+ (* 5 r) j 1)))
                    'simple-vector))
      (:tuple (loop for part in (rest type) for k from 0
                    collect (sentinel-probe-cell part (+ (* 3 r) k))))
      (:fn (let ((pool (probe-fnval-pool type)))
             (nth (mod r (length pool)) pool))))))

(defun pack-orbit-symmetry-space (variables orbits)
  (let ((rows '()) (sw '()) (dm '()) (idx 0))
    (dolist (orb orbits)
      (cond ((null (cdr orb))
             (push (first orb) rows) (push idx sw) (push t dm) (incf idx))
            (t (push (first orb) rows) (push (1+ idx) sw) (push nil dm)
               (push (second orb) rows) (push idx sw) (push nil dm) (incf idx 2))))
    (let ((rvec (nreverse rows)))
      (values (make-space idx :name :symmetry-exp)
              (loop for v in variables for k from 0
                    collect (cons (term-head v) (map 'simple-vector (lambda (r) (nth k r)) rvec)))
              (coerce (nreverse sw) 'simple-vector)
              (coerce (nreverse dm) 'simple-vector)))))

(defun symmetry-pool-orbits (unary-p pool)
  (if unary-p
      (loop for x in pool for rx = (if (simple-vector-p x) (reverse x) x)
            collect (if (cell= x rx) (list (list x)) (list (list x) (list rx))))
      (append (mapcar (lambda (x) (list (list x x))) pool)
              (loop for (x . rest) on pool
                    append (mapcar (lambda (y) (list (list x y) (list y x))) rest)))))

(defun design-experiment-space (variables count &key (mode :domain) like (seed 20261126)
                                                  (max-len 6) (vary-index 0) fixed-env)
  "Construct an interventional SPACE and leaf columns (:DOMAIN, :VARY-ONE, :SYMMETRY, or :SENTINELS; §4.1)."
  (case mode
    (:sentinels
     (let ((rows (loop for r below count
                       collect (loop for v in variables for k from 0
                                     collect (cons (term-head v)
                                                   (sentinel-probe-cell (term-type v) (+ r (* 7 k))))))))
       (rows->experiment-space variables rows :sentinels)))
    (:symmetry
     (let* ((tp (term-type (first variables))) (state (sb-ext:seed-random-state seed))
            (sentinels (and (seq-type-p tp)
                            (loop for r below 5 collect (sentinel-probe-cell tp r))))
            (raw (or (and (finite-domain-size tp) (<= (finite-domain-size tp) 16) (type-values tp))
                     (append sentinels (loop repeat (max 6 count) collect (made-up-value tp state nil (min 4 max-len))))))
            (pool (remove-duplicates raw :test #'cell=)))
       (pack-orbit-symmetry-space variables (symmetry-pool-orbits (null (cdr variables)) pool))))
    (:vary-one
     (let* ((base (or fixed-env (first (made-up-rows variables 1 :like like :seed seed :max-len max-len))))
            (target-v (nth vary-index variables))
            (draws (made-up-rows (list target-v) (max 0 (1- count)) :like like :seed (1+ seed) :max-len max-len))
            (rows (cons base
                        (mapcar (lambda (d) (acons (term-head target-v) (cdar d)
                                                   (remove (term-head target-v) base :key #'car)))
                                draws))))
       (rows->experiment-space variables rows :vary-one)))
    (t (rows->experiment-space variables (made-up-rows variables count :like like :seed seed :max-len max-len)))))

;;; --- Closed relational fiber and conflict table (§2.2, §6.2 P3, §8.1 #2) ---

(defstruct (fiber (:constructor %make-fiber))
  space type exact candidates intervals masks conflicts orders (readings '()) empty-p)

(defun order-edge-violated-p (e col)
  "True when column COL violates binary order edge (R1 R2 . STRICT-P): COL[R1] < (or <=) COL[R2]."
  (let ((v1 (svref col (car e))) (v2 (svref col (cadr e))))
    (cond ((or (none-p v1) (none-p v2)) nil)
          ((or (status-p v1) (status-p v2)) t)
          ((cddr e) (not (ord< v1 v2)))
          (t (ord< v2 v1)))))

(defun propagate-fiber-orders (orders n ex-v)
  "Verify exact-value consistency and strict-order acyclicity of ORDERS on N rows."
  (when (null orders) (return-from propagate-fiber-orders t))
  (let ((n-strict 0))
    (dolist (e orders)
      (when (cddr e) (incf n-strict))
      (when (or (and (cddr e) (= (car e) (cadr e)))
                (and ex-v (order-edge-violated-p e ex-v)))
        (return-from propagate-fiber-orders nil)))
    (when (zerop n-strict) (return-from propagate-fiber-orders t))
    (let ((dist (make-array n :element-type 'fixnum :initial-element 0)))
      (dotimes (iter n t)
        (declare (ignore iter))
        (let ((changed nil))
          (dolist (e orders)
            (let* ((u (car e)) (v (cadr e))
                   (cand (+ (aref dist u) (if (cddr e) 1 0))))
              (when (> cand (aref dist v))
                (when (> cand n-strict) (return-from propagate-fiber-orders nil))
                (setf (aref dist v) cand changed t))))
          (unless changed (return t)))))))

(defun fiber-order-tie-edges (fib col)
  "Check COL against (FIBER-ORDERS FIB). When COL has zero order reversals, return
(VALUES T TIED-EDGES STRICT-RESOLVED HAS-TIED-STRICT); otherwise return NIL."
  (let ((orders (and fib (fiber-orders fib))))
    (when (and orders (values-only-p col) (= (length col) (space-n (fiber-space fib))))
      (let ((tied '()) (resolved 0) (has-tied-strict nil))
        (dolist (e orders (values t (nreverse tied) resolved has-tied-strict))
          (let ((v1 (svref col (car e))) (v2 (svref col (cadr e))))
            (cond ((ord< v2 v1) (return-from fiber-order-tie-edges nil))
                  ((ord< v1 v2) (incf resolved))
                  (t (push e tied) (when (cddr e) (setf has-tied-strict t))))))))))

(defun iota-range-vec (lo hi)
  (if (> lo hi) #() (coerce (loop for j from lo to hi collect j) 'simple-vector)))

(defun canon-fiber-conflict (c)
  (if (integerp (car c)) (cons (vector (car c) (cdr c)) :all-equal) c))

(defun conflict-tup-match-p (sub tup)
  (if (eq tup :all-equal)
      (let ((v0 (find-if-not #'none-p sub)))
        (and v0 (every (lambda (v) (or (none-p v) (cell= v v0))) sub) v0))
      (and (every (lambda (v tv) (or (none-p v) (cell= v tv))) sub tup) tup)))

(defun conflict-violated-p (c col)
  (let ((sub (reindex (car c) col)))
    (and (notany #'status-p sub) (conflict-tup-match-p sub (cdr c)) t)))

(defun prop-fiber-unit (c ex-v cs-v)
  (let* ((rows (car c)) (sub (reindex rows ex-v)) (idx (position-if #'none-p sub))
         (m (and cs-v (= 1 (count-if #'none-p sub)) (conflict-tup-match-p sub (cdr c))))
         (r (and m (svref rows idx)))
         (forb (and m (if (simple-vector-p m) (svref m idx) m)))
         (cs (and r (svref cs-v r))))
    (when (and cs (find forb cs :test #'cell=))
      (let ((rem (setf (svref cs-v r) (remove forb cs :test #'cell=))))
        (if (and (= 1 (length rem)) (none-p (svref ex-v r))) (setf (svref ex-v r) (svref rem 0)))
        t))))

(defun propagate-fiber-conflicts (conflicts ex-v cs-v)
  (loop while (some (lambda (c) (prop-fiber-unit c ex-v cs-v)) conflicts))
  (and (notany (lambda (c) (conflict-violated-p c ex-v)) conflicts)
       (or (null cs-v) (notany (lambda (cs) (and cs (zerop (length cs)))) cs-v))))

(defun intersect-fiber-vec (v1 v2 fn)
  (cond ((null v1) v2)
        ((null v2) v1)
        (t (map 'simple-vector (lambda (a b) (cond ((null a) b) ((null b) a) (t (funcall fn a b)))) v1 v2))))

(defun row-interval-admits-p (iv v)
  (or (null iv) (and (integerp v) (<= (car iv) v (cdr iv)))))

(defun filter-row-cands (ex cs iv)
  (cond (cs (remove-duplicates
             (remove-if (lambda (v)
                          (or (status-p v) (not (row-interval-admits-p iv v))
                              (and (not (none-p ex)) (not (cell= v ex)))))
                        cs)
             :test #'cell= :from-end t))
        ((and iv (<= 0 (- (cdr iv) (car iv)) 64))
         (if (none-p ex)
             (iota-range-vec (car iv) (cdr iv))
             (if (row-interval-admits-p iv ex) (vector ex) #())))))

(defun tighten-row-interval (iv ex cs)
  (cond ((and iv (> (car iv) (cdr iv))) :empty)
        ((integerp ex) (if (row-interval-admits-p iv ex) (cons ex ex) :empty))
        ((and cs (plusp (length cs)) (every #'integerp cs))
         (let* ((lo (reduce #'min cs)) (hi (reduce #'max cs))
                (nlo (if iv (max (car iv) lo) lo)) (nhi (if iv (min (cdr iv) hi) hi)))
           (if (> nlo nhi) :empty (cons nlo nhi))))
        (t iv)))

(defun fiber-constrains-p (fiber)
  "True when FIBER is non-empty and restricts at least one row or multi-row relation."
  (and fiber (not (fiber-empty-p fiber))
       (or (and (fiber-exact fiber) (some (complement #'none-p) (fiber-exact fiber)))
           (fiber-candidates fiber) (fiber-intervals fiber)
           (fiber-masks fiber) (fiber-conflicts fiber) (fiber-orders fiber))
       t))

(defun bad-fiber-inputs-p (empty-p exact intervals)
  (or empty-p
      (and exact (some #'fault-p exact))
      (and intervals (some (lambda (iv) (and iv (> (car iv) (cdr iv)))) intervals))
      (and exact intervals
           (some (lambda (e iv) (and (not (none-p e)) (not (row-interval-admits-p iv e))))
                 exact intervals))))

(defun promote-singleton-cands (ex0 cs-v)
  (if cs-v
      (map 'simple-vector (lambda (ex cs) (if (and cs (= 1 (length cs))) (svref cs 0) ex)) ex0 cs-v)
      (copy-seq ex0)))

(defun finalize-relational-fiber (space type ex-v cs-v intervals nil-v masks cconfs orders readings)
  (let* ((ok (and (not (find 0 masks)) (notany #'fault-p ex-v)
                  (propagate-fiber-conflicts cconfs ex-v cs-v)
                  (propagate-fiber-orders orders (space-n space) ex-v)))
         (ivs-v (and ok intervals (map 'simple-vector #'tighten-row-interval intervals ex-v (or cs-v nil-v)))))
    (if (and ok (not (find :empty ivs-v)))
        (%make-fiber :space space :type type :exact ex-v :candidates (and cs-v (some #'identity cs-v) cs-v)
                     :intervals ivs-v :masks masks :conflicts cconfs :orders orders :readings readings)
        (%make-fiber :space space :type type :readings readings :empty-p t))))

(defun make-relational-fiber (space type &key exact candidates intervals masks conflicts orders readings empty-p)
  "Construct a closed relational FIBER over SPACE, normalizing singleton candidates/intervals into
EXACT and propagating multi-row inequalities (R1 . R2), k-tuple nogoods, and binary :ORD edges."
  (cond ((bad-fiber-inputs-p empty-p exact intervals)
         (%make-fiber :space space :type type :readings readings :empty-p t))
        ((not (or candidates intervals masks conflicts orders))
         (%make-fiber :space space :type type :exact exact :readings readings))
        (t (let* ((n (space-n space)) (nil-v (make-array n :initial-element nil))
                  (ex0 (or exact (make-array n :initial-element *none*)))
                  (cs-v (when (or candidates intervals)
                          (map 'simple-vector #'filter-row-cands ex0 (or candidates nil-v) (or intervals nil-v)))))
             (finalize-relational-fiber space type (promote-singleton-cands ex0 cs-v) cs-v
                                        intervals nil-v masks (mapcar #'canon-fiber-conflict conflicts)
                                        orders readings)))))

(defun fiber-admits-col-p (fiber col)
  "True when COLUMN satisfies every row domain, multi-row conflict, and :ORD constraint of FIBER."
  (let ((ex (fiber-exact fiber)) (cs (fiber-candidates fiber)) (ivs (fiber-intervals fiber)))
    (and (not (fiber-empty-p fiber)) (= (length col) (space-n (fiber-space fiber)))
         (values-only-p col)
         (or (null ex) (every (lambda (v e) (or (none-p e) (cell= v e))) col ex))
         (or (null cs) (every (lambda (v c) (or (null c) (find v c :test #'cell=))) col cs))
         (or (null ivs) (every (lambda (v iv) (row-interval-admits-p iv v)) col ivs))
         (notany (lambda (c) (conflict-violated-p (canon-fiber-conflict c) col)) (fiber-conflicts fiber))
         (notany (lambda (e) (order-edge-violated-p e col)) (fiber-orders fiber)))))

(defun merge-exact-cell (a b)
  (cond ((none-p a) b) ((none-p b) a) ((cell= a b) a) (t (make-fault 'fiber nil))))

(defun fiber-intersect (f1 f2)
  "Closed relational intersection of F1 and F2 on the same SPACE."
  (let ((sp (fiber-space f1)) (tp (or (fiber-type f1) (fiber-type f2))))
    (if (or (fiber-empty-p f1) (fiber-empty-p f2))
        (%make-fiber :space sp :type tp :empty-p t)
        (make-relational-fiber
         sp tp
         :exact (intersect-fiber-vec (fiber-exact f1) (fiber-exact f2) #'merge-exact-cell)
         :candidates (intersect-fiber-vec (fiber-candidates f1) (fiber-candidates f2)
                                          (lambda (a b) (remove-if-not (lambda (v) (find v b :test #'cell=)) a)))
         :intervals (intersect-fiber-vec (fiber-intervals f1) (fiber-intervals f2)
                                         (lambda (a b) (cons (max (car a) (car b)) (min (cdr a) (cdr b)))))
         :masks (intersect-fiber-vec (fiber-masks f1) (fiber-masks f2) #'logand)
         :conflicts (union (copy-list (fiber-conflicts f1)) (copy-list (fiber-conflicts f2)) :test #'equalp)
         :orders (union (copy-list (fiber-orders f1)) (copy-list (fiber-orders f2)) :test #'equal)
         :readings (or (fiber-readings f1) (fiber-readings f2))))))

(defun fiber-reindex (map fiber &optional (target-space (make-space (length map) :name :reindexed-fiber)))
  "Pull FIBER back along MAP : (:ROW OLD-SPACE) onto TARGET-SPACE."
  (if (fiber-empty-p fiber)
      (%make-fiber :space target-space :type (fiber-type fiber) :empty-p t)
      (make-relational-fiber
       target-space (fiber-type fiber)
       :exact (and (fiber-exact fiber) (reindex map (fiber-exact fiber)))
       :candidates (and (fiber-candidates fiber) (reindex map (fiber-candidates fiber)))
       :intervals (and (fiber-intervals fiber) (reindex map (fiber-intervals fiber)))
       :masks (and (fiber-masks fiber) (reindex map (fiber-masks fiber)))
       :conflicts (loop for c in (fiber-conflicts fiber)
                        for cc = (canon-fiber-conflict c)
                        for mapped = (map 'simple-vector (lambda (r) (position r map)) (car cc))
                        when (every #'integerp mapped) collect (cons mapped (cdr cc)))
       :orders (loop for e in (fiber-orders fiber)
                     for p1 = (position (car e) map) and p2 = (position (cadr e) map)
                     when (and p1 p2) collect (list* p1 p2 (cddr e))))))

(defun fiber-singleton-p (fiber)
  (and fiber (not (fiber-empty-p fiber)) (fiber-exact fiber) (notany #'none-p (fiber-exact fiber)) t))

(defun fiber-space-columns (fiber)
  "Materialize FIBER as typed relational store columns over (FIBER-SPACE FIBER)."
  (let* ((sp (fiber-space fiber)) (n (space-n sp)) (tp (or (fiber-type fiber) :int))
         (ivs (or (fiber-intervals fiber) (make-array n :initial-element nil)))
         (empty (make-array n :initial-element *none*)))
    (values sp
            (list (cons (var 'exact tp) (or (fiber-exact fiber) empty))
                  (cons (var 'candidates (seq-of tp)) (or (fiber-candidates fiber) empty))
                  (cons (var 'lo :int) (map 'simple-vector (lambda (iv) (or (car iv) *none*)) ivs))
                  (cons (var 'hi :int) (map 'simple-vector (lambda (iv) (or (cdr iv) *none*)) ivs))
                  (cons (var 'mask :int) (or (fiber-masks fiber) empty)))
            (fiber-conflicts fiber))))

(defun construct-fiber (n home candidates values target &key (space (make-space n :name :construct-fiber)) type)
  "Group CANDIDATES on an exploded space (mapped back by HOME to 0..N-1) whose evaluated VALUES
equal TARGET on their parent row, returning (VALUES NONEMPTY-P EXACT COUNTS FIBER)."
  (let ((counts (make-array n :initial-element 0))
        (csets (make-array n :initial-element '())))
    (loop for r across home for cand across candidates for val across values
          when (cell= val (svref target r)) do
            (incf (svref counts r))
            (pushnew cand (svref csets r) :test #'cell=))
    (let* ((nonempty (every #'plusp counts))
           (cvec (map 'simple-vector (lambda (lst) (coerce (nreverse lst) 'simple-vector)) csets))
           (fib (make-relational-fiber space type :candidates cvec :empty-p (not nonempty))))
      (values (not (fiber-empty-p fib))
              (or (fiber-exact fib) (make-array n :initial-element *none*))
              counts fib))))

(defun index-fiber (space target column &optional type)
  "Relational fiber of (AT xs ?j) on SPACE: returns (VALUES NONEMPTY-P WANTED COUNTS FIBER)."
  (let ((n (space-n space)) (counts (map 'simple-vector #'length column)))
    (when (some #'zerop counts)
      (return-from index-fiber (values nil nil counts (%make-fiber :space space :type :int :empty-p t))))
    (multiple-value-bind (positions home idx) (explode space counts :name :index-fiber)
      (declare (ignore positions))
      (construct-fiber n home idx (element-column (reindex home column) idx) target
                       :space space :type (or type :int)))))

(defun left-monotone-positions (short long match)
  (let* ((k (length short)) (left (make-array k :initial-element 0)) (s 0))
    (loop for x across long for j from 0 while (< s k)
          when (funcall match (svref short s) x) do (setf (svref left s) j) (incf s))
    (and (= s k) left)))

(defun monotone-subseq-fiber (short long &optional (match #'cell=) (every-way t))
  "Propagate monotone order bounds [L[s] .. R[s]] for SHORT in LONG under MATCH, returning
(VALUES POS-TERNARY-VEC SUBSEQ-INDEX-FIBER)."
  (let ((left (left-monotone-positions short long match)) (k (length short)))
    (unless left (return-from monotone-subseq-fiber (values nil nil)))
    (let* ((m (1- (length long)))
           (right (if every-way
                      (reverse (map 'simple-vector (lambda (x) (- m x))
                                    (left-monotone-positions (reverse short) (reverse long) match)))
                      left))
           (out (make-array (length long) :initial-element nil))
           (ivs (map 'simple-vector #'cons left right))
           (cands (map 'simple-vector
                       (lambda (sv iv)
                         (let* ((l (car iv)) (r (cdr iv))
                                (cs (remove-if-not (lambda (j) (funcall match sv (svref long j)))
                                                   (iota-range-vec l r))))
                           (map nil (lambda (j) (setf (svref out j) (if (= l j r) t (or (eq t (svref out j)) *none*)))) cs)
                           cs))
                       short ivs)))
      (values out
              (make-relational-fiber (make-space k :name :subseq-fiber) :int
                                     :intervals ivs :candidates cands
                                     :conflicts (loop for i below (1- k) collect (cons i (1+ i))))))))

(defun order-fiber (short long &optional (match #'cell=) (every-way t))
  (nth-value 0 (monotone-subseq-fiber short long match every-way)))

;;; --- 1D induced order geometry: multiset bijection & stable order-by fiber ---

(defun multiset-stable-perm (want have)
  "When WANT and HAVE are equal-length sequences with the same multiset of cells, return
(VALUES SIGMA MULTIPLICITIES) where SIGMA[q] is the matched ascending index in HAVE of WANT[q]
(unique stable matching on equal values); otherwise NIL."
  (unless (and (simple-vector-p want) (simple-vector-p have) (= (length want) (length have)))
    (return-from multiset-stable-perm nil))
  (let* ((n (length have))
         (ht (make-hash-table :test 'eql :size (max 8 n)))
         (entries '()))
    (dotimes (j n)
      (let* ((v (svref have j)) (h (cell-hash v))
             (hit (find v (gethash h ht) :key #'car :test #'cell=)))
        (if hit
            (push j (cdr hit))
            (let ((cell (cons v (list j))))
              (push cell (gethash h ht))
              (push cell entries)))))
    (let ((mults (mapcar (lambda (e)
                           (setf (cdr e) (nreverse (cdr e)))
                           (length (cdr e)))
                         entries))
          (sigma (make-array n :element-type 'fixnum)))
      (dotimes (q n (values sigma mults))
        (let* ((v (svref want q)) (h (cell-hash v))
               (hit (find v (gethash h ht) :key #'car :test #'cell=)))
          (unless (and hit (cdr hit)) (return-from multiset-stable-perm nil))
          (setf (aref sigma q) (pop (cdr hit))))))))

(defun multiset-stable-positions (want have)
  "When WANT is a sub-multiset of sequence HAVE, return a fixnum vector OUT-POS of length
(length HAVE) where OUT-POS[j] = q is the matched output index of HAVE[j] in WANT (using ascending
stable matching on equal values) or -1 if HAVE[j] is unmatched; otherwise NIL."
  (unless (and (simple-vector-p want) (simple-vector-p have) (<= (length want) (length have)))
    (return-from multiset-stable-positions nil))
  (let* ((n (length have)) (m (length want))
         (ht (make-hash-table :test 'eql :size (max 8 n)))
         (entries '())
         (out-pos (make-array n :element-type 'fixnum :initial-element -1)))
    (dotimes (j n)
      (let* ((v (svref have j)) (h (cell-hash v))
             (hit (find v (gethash h ht) :key #'car :test #'cell=)))
        (if hit (push j (cdr hit))
            (let ((cell (cons v (list j))))
              (push cell (gethash h ht))
              (push cell entries)))))
    (dolist (e entries) (setf (cdr e) (nreverse (cdr e))))
    (dotimes (q m out-pos)
      (let* ((v (svref want q)) (h (cell-hash v))
             (hit (find v (gethash h ht) :key #'car :test #'cell=)))
        (unless (and hit (cdr hit)) (return-from multiset-stable-positions nil))
        (setf (aref out-pos (pop (cdr hit))) q)))))

(defun row-order-by-edges (ys sigma base)
  "Collect exact necessary-and-sufficient 1D order edges (U V . STRICT-P) on row output YS
with stable source permutation SIGMA starting at exploded offset BASE. Returns (VALUES OK EDGES HAS-STRICT)."
  (let* ((m (length ys))
         (strict-pref (make-array (1+ m) :element-type 'fixnum :initial-element 0))
         (edges '())
         (seen (make-hash-table :test 'eql :size (max 8 m)))
         (has-strict nil))
    (loop for q below (1- m)
          for st = (> (aref sigma q) (aref sigma (1+ q))) do
            (when st (setf has-strict t))
            (setf (aref strict-pref (1+ q)) (+ (aref strict-pref q) (if st 1 0)))
            (push (list* (+ base q) (+ base q 1) st) edges))
    (when (plusp m)
      (setf (aref strict-pref m) (aref strict-pref (1- m))))
    ;; Identical element values within a row must receive equal keys, forcing every step between
    ;; two occurrences of the same value to be non-strict (otherwise f(v) < f(v) contradiction).
    (dotimes (q m (values t (nreverse edges) has-strict))
      (let* ((v (svref ys q)) (h (cell-hash v))
             (hit (find v (gethash h seen) :key #'car :test #'cell=)))
        (if hit
            (let ((prev (cdr hit)))
              (when (> (aref strict-pref q) (aref strict-pref prev))
                (return-from row-order-by-edges (values nil nil nil)))
              (push (list* (+ base q) (+ base prev) nil) edges)
              (setf (cdr hit) q))
            (push (cons v q) (gethash h seen)))))))

(defun order-by-fiber (space target column &optional (key-type :int))
  "Exact relational :ORD fiber of (ORDER_BY xs (LAMBDA (v) ?key)) = TARGET on SPACE.
Returns (VALUES OK POS-SPACE HOME ELEM-COL FIBER) when every row of TARGET is a multiset
permutation of COLUMN with at least one strict inversion and acyclic within-row order constraints."
  (let* ((n (space-n space))
         (sigmas (make-array n :initial-element nil))
         (counts (make-array n :initial-element 0)))
    (dotimes (r n)
      (let ((y (svref target r)) (x (svref column r)))
        (when (or (status-p y) (status-p x) (not (simple-vector-p y)) (not (simple-vector-p x)))
          (return-from order-by-fiber nil))
        (let ((sig (multiset-stable-perm y x)))
          (unless sig (return-from order-by-fiber nil))
          (setf (svref sigmas r) sig (svref counts r) (length y)))))
    (let ((all-edges '()) (any-strict nil) (base 0))
      (dotimes (r n)
        (let ((ys (svref target r)))
          (multiple-value-bind (ok redges st) (row-order-by-edges ys (svref sigmas r) base)
            (unless ok (return-from order-by-fiber nil))
            (when st (setf any-strict t))
            (setf all-edges (nconc all-edges redges)
                  base (+ base (length ys))))))
      (unless (and any-strict (plusp base))
        (return-from order-by-fiber nil))
      (multiple-value-bind (pos-sp home idx-col) (explode space counts :name :order-elems)
        (let* ((elem-col (element-column (reindex home target) idx-col))
               (fib (make-relational-fiber pos-sp key-type :orders all-edges)))
          (unless (fiber-empty-p fib)
            (values t pos-sp home elem-col fib)))))))

;;; --- Stage 5 (§7.2 #7, §8.1 #1): 1-WL indexed, VERIFY-SPACE-MAP-certified conflict motifs ---

(defstruct conflict-motif wl-sig space init rels n-rows)

(defun row-finite-domain (fib r tp)
  (let ((ex (and (fiber-exact fib) (svref (fiber-exact fib) r)))
        (cs (and (fiber-candidates fib) (svref (fiber-candidates fib) r))))
    (cond ((and ex (not (none-p ex))) (vector ex))
          ((and cs (<= 1 (length cs) 6)) cs)
          ((and tp (finite-domain-size tp) (<= (finite-domain-size tp) 6))
           (coerce (type-values tp) 'simple-vector)))))

(defun extract-fiber-conflict-slice (fib)
  (let* ((tp (and fib (fiber-type fib)))
         (raw-e (loop for raw in (and fib (fiber-conflicts fib))
                      for c = (canon-fiber-conflict raw)
                      when (and (eq :all-equal (cdr c)) (= 2 (length (car c))) (/= (svref (car c) 0) (svref (car c) 1)))
                        collect (cons (min (svref (car c) 0) (svref (car c) 1))
                                      (max (svref (car c) 0) (svref (car c) 1)))))
         (edges (remove-if-not (lambda (e)
                                 (and (row-finite-domain fib (car e) tp)
                                      (row-finite-domain fib (cdr e) tp)))
                               (remove-duplicates raw-e :test #'equal))))
    (unless edges (return-from extract-fiber-conflict-slice nil))
    (let ((rows (sort (remove-duplicates (append (mapcar #'car edges) (mapcar #'cdr edges))) #'<)))
      (when (<= (length rows) 16)
        (values (map 'simple-vector (lambda (r) (row-finite-domain fib r tp)) rows)
                (mapcar (lambda (e) (cons (position (car e) rows) (position (cdr e) rows))) edges))))))

(defun build-conflict-motif-space (doms edges ledger)
  (let* ((nr (length doms))
         (flat (loop for d across doms append (coerce d 'list)))
         (asrc (loop for d across doms for r from 0 append (make-list (length d) :initial-element r))))
    (multiple-value-bind (vcodes vals) (coded flat :test #'cell=)
      (let* ((nv (length vals)) (sp (make-space (+ nr nv) :name :conflict-motif))
             (init (make-array (+ nr nv) :initial-element 0))
             (adst (map 'simple-vector (lambda (c) (+ nr c)) vcodes))
             (csrc (coerce (mapcan (lambda (e) (list (car e) (cdr e))) edges) 'simple-vector))
             (cdst (coerce (mapcan (lambda (e) (list (cdr e) (car e))) edges) 'simple-vector))
             (rels (list (cons (coerce asrc 'simple-vector) adst) (cons csrc cdst))))
        (dotimes (r nr) (setf (svref init r) (- -1 (length (svref doms r)))))
        (make-conflict-motif :wl-sig (nth-value 2 (wl-refine sp (list init) rels :ledger ledger))
                             :space sp :init (list init) :rels rels :n-rows nr)))))

(defun csp-sat-dfs (order doms adj assign budget-box)
  (when (null order) (return-from csp-sat-dfs t))
  (when (minusp (decf (car budget-box))) (return-from csp-sat-dfs :cutoff))
  (let ((u (car order)))
    (loop for val across (svref doms u)
          when (notany (lambda (v) (and (not (none-p (svref assign v))) (cell= val (svref assign v))))
                       (svref adj u))
            do (setf (svref assign u) val)
               (let ((hit (csp-sat-dfs (cdr order) doms adj assign budget-box)))
                 (setf (svref assign u) *none*)
                 (when hit (return hit))))))

(defun fiber-csp-unsat-p (doms edges &optional (max-nodes 512))
  (let* ((nr (length doms)) (adj (make-array nr :initial-element '())))
    (dolist (e edges)
      (push (cdr e) (svref adj (car e)))
      (push (car e) (svref adj (cdr e))))
    (let ((order (sort (loop for r below nr collect r) #'<
                       :key (lambda (r) (- (* 16 (length (svref doms r))) (length (svref adj r)))))))
      (null (csp-sat-dfs order doms adj (make-array nr :initial-element *none*) (list max-nodes))))))

(defun motif-embeds-in-p (m cur ledger)
  (and (<= (conflict-motif-n-rows m) (conflict-motif-n-rows cur))
       (<= (space-n (conflict-motif-space m)) (space-n (conflict-motif-space cur)))
       (member (getf (find-space-map (conflict-motif-space m) (conflict-motif-space cur)
                                     (conflict-motif-init m) (conflict-motif-init cur)
                                     (conflict-motif-rels m) (conflict-motif-rels cur)
                                     :mode (if (equal (conflict-motif-wl-sig m) (conflict-motif-wl-sig cur))
                                               :isomorphism :injective)
                                     :max-backtracks 256 :ledger ledger)
                     :status)
               '(:isomorphic :injective))))

(defun fiber-refuted-by-conflict-motif-p (fib &optional (ledger (make-ledger)))
  "Refute FIB when an already-certified unsat conflict motif embeds injectively via VERIFY-SPACE-MAP,
or certify & cache a new 1-WL-indexed unsat motif on small finite-domain conflict graphs (§7.2 #7)."
  (multiple-value-bind (doms edges) (extract-fiber-conflict-slice fib)
    (unless doms (return-from fiber-refuted-by-conflict-motif-p nil))
    (let ((cur (build-conflict-motif-space doms edges ledger)))
      (cond ((some (lambda (m) (motif-embeds-in-p m cur ledger)) (kernel-conflict-motifs *kernel*))
             (values t :motif-hit))
            ((and (<= (length doms) 12) (fiber-csp-unsat-p doms edges))
             (if (< (length (kernel-conflict-motifs *kernel*)) 32)
                 (push cur (kernel-conflict-motifs *kernel*)))
             (values t :motif-learned))))))

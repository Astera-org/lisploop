(in-package #:lisploop2)

;;; Rectangular pullbacks. See docs/topological_synthesis.md §5 and
;;; docs/v2_reflective_search/protocol.md. Learn two kinds of integer
;;; expression. The extents depend on input extents. Each input index
;;; depends on extents and one output index. Different source indices
;;; may read the same output axis. Every input element, including a
;;; repeated one, remains a possible explanation until it is refuted.
;;; This restricted factorization is an optional competitor. A failure
;;; says nothing about the rest of the grammar.

(defun innermost-type (type)
  (if (seq-type-p type) (innermost-type (second type)) type))

(defun rectangular-axes (values type ledger &key allow-empty)
  "One length vector per axis. Inputs must be positive rectangles.
On outputs ALLOW-EMPTY distinguishes a witnessed zero from NIL, a
length that no traversal could observe under an empty prefix."
  (let ((rank (loop for ty = type then (second ty) while (seq-type-p ty) count t)))
    (let ((axes (loop repeat rank collect (make-array (length values)))))
      (labels ((walk (x tail r)
                 (charge ledger :shape)
                 (when tail
                   (let* ((axis (car tail)) (n (length x)))
                     (when (or (and (not allow-empty) (zerop n))
                               (and (svref axis r) (/= n (svref axis r))))
                       (return-from rectangular-axes nil))
                     (setf (svref axis r) n)
                     (loop for v across x do (walk v (cdr tail) r))))))
        (loop for x across values for r from 0 do
          (dolist (axis axes) (setf (svref axis r) nil))
          (walk x axes r)))
      axes)))

(defun extent-leaves (xs axes)
  (loop for a in axes for slice = xs then (app 'at slice (const 0 :int))
        collect (cons (app 'length slice) a)))

(defun explode-axes (space target axes ledger)
  "Pull the task down to the space of all requested positions. Keep the
map back to examples and each individual map back to an axis."
  (let ((home (iota-vector (space-n space))) (coords nil))
    (dolist (a axes)
      (let ((counts (reindex home a)))
        (charge ledger :shape (* (+ 3 (length coords)) (reduce #'+ counts)))
        (multiple-value-bind (child back pos) (explode space counts :name :positions)
          (setf home (reindex back home)
                coords (cons pos (loop for c in coords collect (reindex back c)))
                target (element-column (reindex back target) pos)
                space child))))
    (values home (nreverse coords) target)))

(defun prefer-smaller-expansion (old op args)
  ;; A whole extent is one local feature. Two names can tie at the
  ;; same enumeration level yet have very different expansion costs.
  ;; Only replace a representative at its own level, before any parent
  ;; can read it. The equality is local to this one observed column.
  (when (= (cls-size old) (+ (price (op-name op)) (reduce #'+ args :key #'cls-size)))
    (when (< (+ (price (op-name op)) (loop for c in args sum (term-size (cls-term c))))
             (term-size (cls-term old)))
      (setf (cls-term old) (app-op op (mapcar #'cls-term args)))))
  nil)

(defun index-bank (leaves ledger)
  "Collapse positions that no expression in this coordinate can separate.
The second value is the pullback to use on *all* produced classes."
  (let* ((cols (mapcar #'cdr leaves)) (n (length (car cols))))
    (charge ledger :shape (* n (length leaves)))
    (multiple-value-bind (groups k) (group-rows cols n)
      (let ((rows (make-array k))
            (bank (make-bank (make-space k :name :axis)
                             (intersection '(+ - * / mod) *grammar*))))
        (dotimes (i n) (setf (svref rows (svref groups i)) i))
        (setf (bank-on-collision bank) #'prefer-smaller-expansion)
        (loop for (tm . col) in leaves do (add-leaf bank tm (reindex rows col)))
        (dolist (v (cdr (assoc :int *constants*))) (add-constant bank (constant-entry-value v) :int))
        (values bank groups)))))

(defun grow-index-bank (bank size ledger)
  (let ((start (bank-size bank)) (*prices* nil)) ; local unit grammar as in ACCESS-PRICE
    (unless (eq :done (enumerate bank size ledger (remaining-work ledger most-positive-fixnum)))
      (return-from grow-index-bank nil))
    (incf (search-classes *search*) (- (bank-size bank) start))
    t))

(defun extent-matches-p (observed computed)
  ;; A hidden length imposes no constraint. The induced term still
  ;; has to run in the actual tabulation, with its ordinary evaluation.
  (every (lambda (n v) (or (null n) (eql n v))) observed computed))

(defun axis-name (bank back wanted ledger)
  (loop for c across (bank-all bank) do
    (charge ledger :shape (length back))
    (when (extent-matches-p wanted (reindex back (cls-col c))) (return (cls-term c)))))

(defun infer-extents (inputs axes ledger)
  ;; Prefer native lengths when multiple axes coincide on this sample.
  ;; A missing extent gets one more level on strictly unary supports.
  (multiple-value-bind (bank back) (index-bank inputs ledger)
    (let ((left (copy-list axes)) (terms (make-list (length axes))) (ways 0))
      (labels ((use (b rows)
                 (incf ways (bank-size b))
                 (loop for a in left for i from 0 when a do
                   (let* ((aligned (nth i inputs))
                          (term (or (and aligned (extent-matches-p a (cdr aligned)) (car aligned))
                                    (axis-name b rows a ledger))))
                     (when term (setf (nth i left) nil (nth i terms) term))))
                 (unless (some #'identity left)
                   (return-from infer-extents (values terms (expt ways (length axes)))))))
        (dolist (size '(1 3 5))
          (unless (grow-index-bank bank size ledger) (return-from infer-extents nil))
          (use bank back))
        (dolist (input inputs)
          (multiple-value-bind (single rows) (index-bank (list input) ledger)
            (unless (grow-index-bank single 7 ledger) (return-from infer-extents nil))
            (use single rows)))))))

;;; The output defines a relation from each destination to every source
;;; with the requested value. Its marginals are necessary, not sufficient.
;;; Never choose a unique explanation for repeated symbols here.

(defun inverse-images (space leaf axes home wanted ledger)
  (let ((index (make-hash-table :test 'equal)) (rank (length axes)))
    (multiple-value-bind (rows coords cells) (explode-axes space (cdr leaf) axes ledger)
      (loop for x across cells for row across rows for r from 0
            for key = (cons row x)
            for hit = (or (gethash key index)
                          (setf (gethash key index) (make-array rank :initial-element 0)))
            do (loop for col in coords for d from 0 for i = (svref col r) do
                 (charge ledger :shape (1+ (floor i 64)))
                 (setf (svref hit d) (logior (ash 1 i) (svref hit d)))))
      (charge ledger :shape (length home))
      (map 'simple-vector (lambda (r v) (or (gethash (cons r v) index)
                                            (return-from inverse-images nil)))
           home wanted))))

(defstruct index-counts (complete 0) (cuts 0) (eliminated 0) (work 0) (blocked 0))
(defvar *index-counts* nil "Optional diagnostics local to a measurement.")
(defstruct axis-space bank back limits masks)

(defun axis-space-for (coord input output home images d ledger)
  "An index expression can only see COORD, INPUT extent and OUTPUT
extent. If two destinations requiring disjoint sets of indices are
indistinguishable there, skip the whole bank, at any expression size."
  (let ((sizes (reindex home (cdr input))))
    (multiple-value-bind (bank back)
        (index-bank (list coord (cons (car input) sizes)
                          (cons (car output) (reindex home (cdr output)))) ledger)
      (let* ((k (space-n (bank-space bank))) (limits (make-array k))
             (masks (when images (make-array k :initial-element -1))))
        (loop for g across back for n across sizes for r from 0 do
          (setf (svref limits g) n)
          (when masks
            (charge ledger :coordinate (ceiling n 64))
            (when (zerop (setf (svref masks g) (logand (svref masks g) (svref (svref images r) d))))
              (when *index-counts* (incf (index-counts-blocked *index-counts*)))
              (return-from axis-space-for nil))))
        (make-axis-space :bank bank :back back :limits limits :masks masks)))))

(defun axis-spaces (inputs outputs home indices coords images ledger)
  (loop for src in inputs for d from 0
        collect (loop for out in outputs for i in indices for col in coords
                      for s = (axis-space-for (cons i col) src out home images d ledger)
                      when s collect s)))

(defun valid-index-column (axis col ledger)
  (charge ledger :shape (length col))
  (if (axis-space-masks axis)
      (every (lambda (i n mask) (and (integerp i) (<= 0 i) (< i n) (logbitp i mask)))
             col (axis-space-limits axis) (axis-space-masks axis))
      (every (lambda (i n) (and (integerp i) (<= 0 i) (< i n))) col (axis-space-limits axis))))

(defun index-domain (spaces size ledger)
  "One representative for each legal column. The order is independent
of exclusions on a disjoint prefix or an impossible variable support."
  (let ((seen (make-hash-table :test 'equalp)) (domain nil))
    (dolist (axis spaces)
      (let ((bank (axis-space-bank axis)) (back (axis-space-back axis)))
        (unless (grow-index-bank bank size ledger) (return-from index-domain nil))
        (loop for c across (bank-all bank) for col = (cls-col c)
              when (valid-index-column axis col ledger) do
                (charge ledger :shape (length back))
                (let ((full (reindex back col)))
                  (unless (gethash full seen)
                    (setf (gethash full seen) t)
                    (push (cons (cls-term c) full) domain))))))
    (stable-sort (nreverse domain) #'< :key (lambda (v) (term-size (car v))))))

(defun reachable-value-p (part rest y ledger)
  ;; Non-membership gives a necessary condition on this prefix whatever
  ;; expressions are chosen for the remaining axes. At a leaf it is exact.
  (charge ledger :coordinate)
  (if rest (loop for item across part thereis (reachable-value-p item (cdr rest) y ledger))
      (cell= part y)))


(defun bad-position (values col rest wanted ledger)
  (loop for x across values for i across col for y across wanted for r from 0
        unless (reachable-value-p (svref x i) rest y ledger) return r))

(defun restrict-indices (candidates values r rest wanted ledger)
  "A failed position refutes an entire cylinder of the product. Compute
its support once per distinct observed index, then discard it locally."
  (let* ((xs (svref values r)) (y (svref wanted r))
         (memo (make-array (length xs) :initial-element :new)))
    (charge ledger :coordinate (+ (length xs) (length candidates)))
    (when *index-counts* (incf (index-counts-cuts *index-counts*)))
    (loop for item in candidates for i = (svref (cdr item) r) do
      (when (eq (svref memo i) :new)
        (setf (svref memo i) (reachable-value-p (svref xs i) rest y ledger)))
      if (svref memo i) collect item
      else do (when *index-counts*
                (incf (index-counts-eliminated *index-counts*)
                      (reduce #'* rest :key #'length :initial-value 1))))))

(defun pullback-join (domains values wanted ledger prune)
  "Lexicographic join. PRODUCT visits exactly the same hypotheses with
all nonterminal checks and sibling cuts disabled. No persistent exclusion
survives a change of position space."
  (let ((rest (cdr domains)) (candidates (car domains)))
    (loop while candidates for (tm . col) = (pop candidates) do
      (when (and *index-counts* (null rest)) (incf (index-counts-complete *index-counts*)))
      (let ((bad (and (or prune (null rest)) (bad-position values col rest wanted ledger))))
        (cond (bad
               (when prune (setf candidates (restrict-indices candidates values bad rest wanted ledger))))
              ((null rest) (return (list tm)))
              (t
               (charge ledger :coordinate (length col))
               (let ((more (pullback-join rest (element-column values col) wanted ledger prune)))
                 (when more (return (cons tm more))))))))))

(defun accessible-p (values wanted rank ledger &optional frequency)
  ;; An empty inverse image excludes the representation. A conserved
  ;; distribution or a row with an injective map suggests an order only.
  (let ((injective nil) (proportional t))
    (loop for x across values for y across wanted do
      (let ((seen (make-hash-table :test 'equalp)) (nx 0) (ny 0))
        (labels ((visit (v tail write-p)
                   (charge ledger :shape)
                   (cond (tail (loop for a across v always (visit a (cdr tail) write-p)))
                         ((not frequency) (if write-p (setf (gethash v seen) t) (gethash v seen)))
                         (write-p
                          (charge ledger :shape)
                          (incf nx)
                          (incf (car (or (gethash v seen) (setf (gethash v seen) (cons 0 0))))))
                         ((gethash v seen)
                          (charge ledger :shape)
                          (incf ny) (incf (cdr (gethash v seen)))))))
          (visit x (car rank) t)
          (unless (visit y (cdr rank) nil) (return-from accessible-p nil))
          (when frequency
            (charge ledger :shape (hash-table-count seen))
            (when (= nx (hash-table-count seen)) (setf injective t))
            (unless (loop for pair being the hash-values of seen
                          always (= (* ny (car pair)) (* nx (cdr pair))))
              (setf proportional nil))))))
    (values t (and frequency (or injective proportional)))))

(defun tabulate-indices (sizes variables body)
  (if sizes
      (app 'tabulate (car sizes)
           (lam (list (car variables)) (tabulate-indices (cdr sizes) (cdr variables) body)))
      body))

(defun access-price (size dims)
  ;; Upper bound for *unpruned* index syntax. One axis, three coordinates
  ;; (index and two extents), constants, and all binary trees of 1,3,5
  ;; nodes. The data-dependent support must not give the fit cheap bits.
  (let* ((a (+ 3 (length (cdr (assoc :int *constants*)))))
         (b (length (intersection '(+ - * / mod) *grammar*))))
    (* dims (+ a (if (>= size 3) (* b a a) 0)
               (if (>= size 5) (* 2 b b a a a) 0)))))

(defun synthesize-indices (p leaf inputs axes extents count ledger)
  (multiple-value-bind (home coords wanted)
      (explode-axes (problem-space p) (problem-target p) axes ledger)
    (let* ((vars (loop for i from 0 below (length axes) collect (bound-var i :int)))
           (images (when (eq *coordinate-mode* :pullback)
                     (inverse-images (problem-space p) leaf (mapcar #'cdr inputs) home wanted ledger)))
           (spaces (axis-spaces inputs (mapcar #'cons extents axes) home vars coords images ledger))
           (xs (reindex home (cdr leaf)))
           (prune (ecase *coordinate-mode* ((:prefix :pullback) t) (:product nil))))
      (when (every #'identity spaces)
        (loop for size in '(1 3 5) do
          (let* ((domains (loop for ss in spaces for domain = (index-domain ss size ledger)
                                unless domain return nil collect domain))
                 (indices (and domains (pullback-join domains xs wanted ledger prune))))
            (when indices
              (let* ((body (reduce (lambda (x i) (app 'at x i)) indices :initial-value (car leaf)))
                     (tm (tabulate-indices extents vars body))
                     (choices (* 3 (length (problem-leaves p)) count
                                 (expt (access-price size (length axes)) (length inputs)))))
                (when (satisfies-p p tm)
                  (return (offer p tm :strict t :alternatives choices)))))))))))

;;; A chart above the address chart. After direct reindexing fails,
;;; move ordinary input values to the output positions. A function of
;;; the values must be constant on each fibre. Every counterexample to
;;; this statement excludes many other proposals in the same frame.

;;; An induction over the disjoint union of axes. A rule for all axes
;;; must satisfy the bounds on their union. Fresh formal variables keep
;;; the proof local even if two actual extent arguments are identical.
(defstruct linked-readings products)

(defun axis-union (inputs outputs vars coords home ledger)
  (let* ((n (length home)) (d (length inputs))
         (formal (loop repeat 3 collect (var (gensym "PLACE") :int)))
         (actual (mapcar (lambda (a b c) (list a (car b) (car c))) vars inputs outputs)))
    (charge ledger :shape (* 5 n d))
    (flet ((sizes (items)
             (apply #'concatenate 'simple-vector
                    (loop for x in items collect (reindex home (cdr x))))))
      (let* ((xs (sizes inputs)) (ys (sizes outputs))
             (cols (list (apply #'concatenate 'simple-vector coords) xs ys)))
        (multiple-value-bind (bank back) (index-bank (mapcar #'cons formal cols) ledger)
          (let ((limits (make-array (space-n (bank-space bank)))))
            (loop for r across back for x across xs do (setf (svref limits r) x))
            (let* ((space (make-axis-space :bank bank :back back :limits limits))
                   (domain (index-domain (list space) 5 ledger)))
              (when domain
                (make-linked-readings
                 :products
                 (loop for (expr . values) in domain collect
                   (loop for args in actual for r from 0 by n
                         do (charge ledger :shape (+ 5 n))
                         collect (list (cons (substitute-term expr (mapcar #'cons formal args))
                                             (subseq values r (+ r n)))))))))))))))

(defun aligned-readings (inputs outputs vars coords home ledger)
  ;; Change just one axis. On the others use identity only if it is
  ;; defined at every requested position, including on shorter inputs.
  (let* ((native (loop for (nil . xs) in inputs for (nil . ys) in outputs for v in vars for col in coords
                       do (charge ledger :shape (length ys))
                       collect (and (every (lambda (m n) (or (null m) (<= m n))) ys xs)
                                    (list (cons v col)))))
         (forced (count nil native)))
    (when (<= forced 1)
      (loop for x in inputs for y in outputs for v in vars for c in coords for i from 0
            when (or (zerop forced) (null (nth i native)))
              collect (let ((a x) (b y) (coordinate (cons v c)) (focus i))
                        (lambda ()
                          (let* ((space (axis-space-for coordinate a b home nil nil ledger))
                                 (choices (index-domain (list space) 5 ledger)))
                            (loop for row in native for j from 0
                                  collect (if (= j focus) choices row)))))))))

(defun extent-alignment (inputs outputs ledger)
  "Infer the dependence of output extents on input extents. Use only
a permutation of singleton supports. Lacking one, try the prior order."
  (let ((dep nil))
    (dolist (out outputs)
      (let (refs)
        (labels ((visit (tm)
                   (charge ledger :shape (length inputs))
                   (let ((index (position tm inputs :key #'car)))
                     (cond (index (pushnew index refs))
                           ((eq :app (term-kind tm)) (mapc #'visit (term-args tm)))
                           ((not (eq :const (term-kind tm))) (return-from extent-alignment nil))))))
          (visit (car out)))
        (unless (and refs (null (cdr refs)) (not (member (car refs) dep)))
          (return-from extent-alignment nil))
        (push (car refs) dep)))
    (setf dep (nreverse dep))
    (charge ledger :shape (* 5 (length inputs) (length inputs)))
    (loop for i below (length inputs) collect (position i dep))))

(defun size-fibers (space home x y ledger)
  ;; A quotient row is (i, n, m), so every extent pair has exactly
  ;; m positions. Whole arrays repeat these rows unequally.
  (let* ((n (space-n (bank-space (axis-space-bank space))))
         (seen (make-array n :initial-element nil))
         (groups (make-hash-table :test 'equal)) (keys nil))
    (charge ledger :shape (+ (length home) n))
    (loop for i across (axis-space-back space) for r across home unless (svref seen i) do
      (let ((key (cons (svref x r) (svref y r))))
        (setf (svref seen i) t)
        (unless (gethash key groups) (push key keys))
        (push i (gethash key groups))))
    (loop for k in keys collect
      (let ((rows (gethash k groups)))
        (assert (= (length rows) (cdr k)))
        (cons (car k) rows)))))

(defun balanced-column-p (col fibers ledger)
  (loop for (n . positions) in fibers for m = (length positions)
        for low = (floor m n) for high = (ceiling m n) do
          (charge ledger :shape (+ (* 2 n) m))
        always
          (let ((counts (make-array n :initial-element 0)))
            (dolist (i positions) (incf (svref counts (svref col i))))
            (every (lambda (k) (<= low k high)) counts))))

(defun axis-alternatives (x y v pos home ledger)
  (let* ((axis (axis-space-for (cons v pos) x y home nil nil ledger))
         (bank (axis-space-bank axis)) (back (axis-space-back axis))
         (groups (size-fibers axis home (cdr x) (cdr y) ledger)))
    (unless (grow-index-bank bank 5 ledger) (return-from axis-alternatives nil))
    (loop for cls across (bank-all bank) for col = (cls-col cls)
          when (and (valid-index-column axis col ledger)
                    (balanced-column-p col groups ledger))
            collect (progn (charge ledger :shape (length back))
                           (list* (ceiling (cls-size cls)) (cls-term cls) (reindex back col))))))

(defun joint-level (domains count size ledger)
  (let ((products nil))
    (labels ((extend (left remaining room path)
               (charge ledger :shape)
               (cond ((not (<= remaining room (* remaining 5))))
                     (left (dolist (choice (car left))
                             (extend (cdr left) (1- remaining) (- room (car choice))
                                     (cons (list (cdr choice)) path))))
                     (t (charge ledger :shape count) (push (reverse path) products)))))
      (extend domains count size nil)
      (when products (make-linked-readings :products (nreverse products))))))

(defun independent-stages (inputs outputs vars coords home ledger)
  ;; Under the unit binary grammar every local size is odd. With
  ;; priced constants enumerate all bins, rounding each size upward.
  (let ((cache nil) (count (length inputs))
        (step (if (every (lambda (e) (= 1 (constant-entry-size e)))
                         (cdr (assoc :int *constants*))) 2 1)))
    (labels ((queries ()
               (or cache
                   (setf cache
                         (loop for x in inputs for y in outputs for v in vars for pos in coords
                               collect (axis-alternatives x y v pos home ledger)))))
             (at-size (k) (lambda () (joint-level (queries) count k ledger))))
      (loop for s from count to (* count 5) by step collect (at-size s)))))

(defun coupled-stages (inputs outputs vars coords home ledger)
  "Use the proposed extent map to try three families before the
general small product. Each of them supplies ordinary reading columns
to the same chart. None can rule out a different axis assignment."
  (when (and (eq *coordinate-mode* :factor-coupled) (= (length inputs) (length outputs)))
    (let ((perm (extent-alignment inputs outputs ledger)))
      (flet ((order (xs) (if perm (loop for i in perm collect (nth i xs)) xs)))
        (let ((ys (order outputs)) (vs (order vars)) (cs (order coords)))
          (append (aligned-readings inputs ys vs cs home ledger)
                  (when (cdr inputs)
                    (list (lambda () (axis-union inputs ys vs cs home ledger))))
                  (independent-stages inputs ys vs cs home ledger)))))))

(defun reading-classes (bank leaf home domains ledger)
  (let* ((n (length home)) (start (bank-size bank)))
    (labels ((visit (expr values more)
               (if more
                   (dolist (next (car more))
                     (charge ledger :coordinate n)
                     (visit (app 'at expr (car next)) (element-column values (cdr next)) (cdr more)))
                   (progn (charge ledger :coordinate n) (add-leaf bank expr values)))))
      (let ((col (reindex home (cdr leaf))))
        (if (linked-readings-p domains)
            (dolist (row (linked-readings-products domains)) (visit (car leaf) col row))
            (visit (car leaf) col domains))))
    (loop for i from start below (bank-size bank) collect (aref (bank-all bank) i))))

(defun supported-origins (groups k home ledger)
  "A representative per tuple, only if at least two tuples occur in multiple
examples. Repetition within one container provides no such support."
  (let ((rows (make-array k :initial-element nil)) (seen (make-array k :initial-element nil)))
    (charge ledger :support (length home))
    (loop for g across groups for i from 0 for first = (svref rows g) do
      (cond ((not first) (setf (svref rows g) i))
            ((/= (svref home i) (svref home first)) (setf (svref seen g) t))))
    (and (>= (count t seen) 2) rows)))

(defun point-function (classes rows wanted ledger)
  "On the quotient, each reading is one feature. Only the expanded
term can be offered. The local expression sizes are enumeration levels."
  (let* ((space (make-space (length rows) :name :readings))
         (bank (make-bank space (intersection '(+ - * / mod < =) *grammar*)))
         (target (reindex rows wanted))
         (p (%make-problem :shared (make-shared :bank bank :space space) :space space :target target :type :int))
         (seen (make-hash-table)))
    (flet ((literals (col)
             (charge ledger :support (length col))
             (loop for v across col unless (gethash v seen) do
               (setf (gethash v seen) t)
               (add-constant bank v :int))))
      (dolist (c classes) (add-leaf bank (cls-term c) (reindex rows (cls-col c))))
      (literals (map 'simple-vector #'constant-entry-value (cdr (assoc :int *constants*))))
      (dolist (c classes) (literals (reindex rows (cls-col c))))
      (literals target))
    (dolist (size '(1 3 5))
      (unless (grow-index-bank bank size ledger) (return nil))
      (let ((hit (lookup bank target :int)))
        (when hit (return (cls-term hit))))
      (when (>= size 3)
        (let ((split (find-split p ledger (length wanted))))
          (when split (return split)))))))

(defun value-chart (leaf home wanted stages ledger)
  "Visit the smaller product first. A refutation lives in the same
position space throughout. Recompile the masks as new columns arrive."
  (let* ((space (make-space (length home) :name :positions))
         (frame (%make-problem :space space :type :int :target wanted))
         (bank (make-bank space nil)) (old nil)
         (*use-conflict-cuts* (and *use-conflict-cuts*
                                   (case *coordinate-mode*
                                     (:factor-direct nil) (:factor-scan t) (otherwise :masks)))))
    (flet ((try (keys groups count)
             (let* ((rows (supported-origins groups count home ledger))
                    (body (and rows (point-function keys rows wanted ledger))))
               (when body (return-from value-chart body)))))
      (dolist (stage stages)
        (let* ((domains (and stage (funcall stage)))
               (fresh (and domains (or (linked-readings-p domains) (every #'identity domains))
                           (reading-classes bank leaf home domains ledger))))
          (when fresh
            (let ((keys (append old fresh)))
              (map-chart-keys frame keys ledger #'try :old (length old)
                              :unary (eq *coordinate-mode* :factor-single))
              (setf old keys))))))))

(defun reading-products (inputs axes extents vars coords home ledger)
  ;; First try fixing every unchanged axis, growing the other banks
  ;; only once. Relax all the equalities on the next call. No assertion
  ;; about unobserved shapes follows from observing matching lengths.
  (let* ((fixed (and (= (length inputs) (length axes))
                     (loop for (nil . sizes) in inputs for out in axes for v in vars for col in coords
                           collect (and (extent-matches-p out sizes) (list (cons v col))))))
         (outputs (mapcar #'cons extents axes))
         (built (make-hash-table :test 'eq)))
    (labels ((domain (source)
               (or (gethash source built)
                   (let ((ss (first (axis-spaces (list source) outputs home vars coords nil ledger))))
                     (setf (gethash source built) (index-domain ss 3 ledger))))))
      (append (list (and (some #'identity fixed)
                         (lambda () (mapcar (lambda (f src) (or f (domain src))) fixed inputs))))
              (coupled-stages inputs outputs vars coords home ledger)
              (list (lambda () (mapcar #'domain inputs)))))))

(defun factor-values (p leaf inputs axes extents ledger direct &optional mode)
  (multiple-value-bind (home coords wanted)
      (explode-axes (problem-space p) (problem-target p) axes ledger)
    (let* ((vars (loop for i below (length axes) collect (bound-var i :int)))
           (stages (reading-products inputs axes extents vars coords home ledger))
           (body (value-chart leaf home wanted
                              (list* (first stages)
                                     (lambda ()
                                       (when (funcall direct) (return-from factor-values t))
                                       (when (and mode (subsetp '(= where) *grammar*)
                                                  (= (length inputs) (length axes))
                                                  (loop for (nil . xs) in inputs for ys in axes
                                                        always (equalp xs ys)))
                                         (when (with-work-limit (ledger (floor (remaining-work ledger most-positive-fixnum) 2) nil)
                                                 (position-answer p leaf inputs vars coords home wanted mode ledger))
                                           (return-from factor-values t)))
                                       nil)
                                     (rest stages))
                              ledger)))
      (when body
        (let* ((tm (tabulate-indices extents vars body)) (*names-in-scope* (scope-names)))
          (when (satisfies-p p tm)
            (offer p tm :strict t :place (ash 1 (ceiling (name-bits p tm))))))))))

(defun try-coordinates (p leaf ledger)
  (let* ((target (problem-target p))
         (mode (and (member *coordinate-mode* '(:position :position-single :position-direct))
                    *coordinate-mode*))
         (*coordinate-mode* (if mode :factor-coupled *coordinate-mode*))
         (empty-ok (eq *coordinate-mode* :factor-coupled))
         (ys (rectangular-axes target (problem-type p) ledger :allow-empty empty-ok))
         ;; With no positions whatsoever there is no address or body
         ;; observation. Leave the entire root to the ordinary routes.
         (xs (and ys (or (not empty-ok)
                         (some (lambda (n) (and n (plusp n))) (car (last ys))))
                  (rectangular-axes (cdr leaf) (term-type (car leaf)) ledger)))
         (factor (member *coordinate-mode* '(:factor :factor-single :factor-direct :factor-scan :factor-coupled)))
         (point (and factor (eq :int (innermost-type (problem-type p))))))
    (when xs
      (multiple-value-bind (direct first) (accessible-p (cdr leaf) target (cons xs ys) ledger point)
        (when (or direct point)
          (let ((inputs (extent-leaves (car leaf) xs)))
            (multiple-value-bind (sizes count) (infer-extents inputs ys ledger)
              (when sizes
                (flet ((pullback ()
                         (when direct
                           (let ((*coordinate-mode* (if factor :pullback *coordinate-mode*)))
                             (synthesize-indices p leaf inputs ys sizes count ledger)))))
                  (cond ((not point) (pullback))
                        (first (or (pullback)
                                   (factor-values p leaf inputs ys sizes ledger (constantly nil) mode)))
                        (t (factor-values p leaf inputs ys sizes ledger #'pullback mode))))))))))))

(defun coordinate-route (p leaf)
  (make-route
   :name :coordinate :bound (constantly 4)
   :cost (lambda () (* (problem-n p) (length *grammar*)))
   :step (lambda (budget)
           (let* ((ledger (search-ledger *search*)) (before (ledger-total ledger)))
             (with-work-limit (ledger (floor budget 4) nil)
               (try-coordinates p leaf ledger))
             (when *index-counts*
               (incf (index-counts-work *index-counts*) (- (ledger-total ledger) before))))
           :exhausted)))

(defun add-coordinate-routes (p add)
  (let ((type (problem-type p)))
    (when (and (seq-type-p type) (plusp (problem-n p))
               (member (type-kind (innermost-type type)) '(:bool :int :gf))
               (subsetp '(at tabulate length) *grammar*))
      (dolist (leaf (sequence-leaves p))
        (when (equal (innermost-type type) (innermost-type (term-type (car leaf))))
          (funcall add (coordinate-route p leaf)))))))

(in-package #:lisploop2)

;;; Local sufficiency, docs/topological_synthesis.md and plan_v2c §6.2.
;;; For fixed wanted values Y, Y[i] != Y[j] implies a disjunction. At
;;; least one coordinate used by ANY deterministic completion must split
;;; (i,j). This depends only on equality, not the syntax of that completion.
;;; Store a refutation once. A surviving proposal still needs an exact check.
;;; The outer search is always left available.

(defstruct conflict left right keys (uses 0))

(defun split-pair-p (column pair ledger)
  (charge ledger :cut)
  (not (cell= (svref column (conflict-left pair)) (svref column (conflict-right pair)))))

(defun missed-pair (pairs cols ledger)
  (dolist (pair pairs)
    (unless (some (lambda (col) (split-pair-p col pair ledger)) cols)
      (incf (conflict-uses pair))
      (return pair))))

;;; A fixed row pair with different outputs must be separated by at
;;; least one argument of every deterministic explanation. A bit is set
;;; exactly when that input can separate the pair. The bit positions
;;; have meaning only in this particular sequence of observed columns.
(defun separation-mask (columns conflict ledger)
  (let* ((n (length columns)) (words (ceiling n 64))
         (bits (make-array words :element-type '(unsigned-byte 64) :initial-element 0)))
    (charge ledger :masks words)
    (dotimes (i n (cons conflict bits))
      (when (split-pair-p (svref columns i) conflict ledger)
        (multiple-value-bind (word bit) (floor i 64)
          (setf (aref bits word) (logior (aref bits word) (ash 1 bit))))))))

(defun narrow-choices (test left index pending ledger)
  "A single intersection can reject up to 64 right arguments."
  (let ((bits (cdr test)))
    (charge ledger :masks)
    (if (and left (logbitp (mod left 64) (aref bits (floor left 64))))
        pending
        (let ((kept (logand pending (aref bits index))))
          (charge ledger :masks)
          (incf (conflict-uses (car test)) (logcount (logxor kept pending)))
          kept))))

(defun visit-determinants (columns check ledger &key (old 0) (end (length columns)) conflicts)
  "Visit unary keys then ordered pairs I < J, omitting old-old pairs.
CHECK takes the indices (NIL J) or (I J), performs the exact test and
returns a new CONFLICT on failure, NIL on success. Recompile masks if
the available columns change. END restricts unary and left arguments."
  (let ((n (length columns)) (cuts (loop for c in conflicts collect (separation-mask columns c ledger))))
    (labels ((block-of-keys (left index lo hi)
               (charge ledger :masks)
               (let* ((base (* 64 index))
                      (pending (ash (1- (ash 1 (- hi lo))) (- lo base))))
                 (dolist (test cuts)
                   (setf pending (narrow-choices test left index pending ledger))
                   (when (zerop pending) (return-from block-of-keys nil)))
                 (loop for j = (+ base (1- (integer-length (logand pending (- pending)))))
                       until (zerop pending)
                       do (charge ledger :masks)
                          (setf pending (logand pending (1- pending)))
                          (let ((conflict (funcall check left j)))
                            (when conflict
                              (let ((test (separation-mask columns conflict ledger)))
                                (push test cuts)
                                (setf pending (narrow-choices test left index pending ledger))))))))
             (visit (left from to)
               (loop for word from (floor from 64) below (ceiling to 64)
                     for lo = (max from (* 64 word)) for hi = (min to (* 64 (1+ word)))
                     when (< lo hi) do (block-of-keys left word lo hi))))
      (visit nil old end)
      (dotimes (i end)
        (visit i (max old (1+ i)) n)))))

(defun check-coordinates (p classes ledger &optional filtered)
  (check-columns p (mapcar #'cls-col classes) ledger (lambda () (mapcar #'cls-term classes)) filtered))

(defun check-columns (p cols ledger keys &optional filtered)
  "Return GROUPS, COUNT and a possible refutation. A hit need not allocate a
quotient at all. Pair IDs belong to P, even when two siblings share a bank.
Build the terms naming the tested columns only to record a new witness."
  (let* ((n (problem-n p))
         (miss (unless filtered (missed-pair (problem-conflicts p) cols ledger))))
    (when miss (return-from check-columns (values nil nil miss)))
    (charge ledger :dependency (* 2 n))
    (multiple-value-bind (groups count) (group-rows cols n)
      (let* ((rows (conflicting-rows (problem-target p) groups count))
             (pair (and rows (make-conflict :left (car rows) :right (cdr rows)
                                            :keys (funcall keys)))))
        (when (and pair *use-conflict-cuts*) (push pair (problem-conflicts p)))
        (values groups count pair)))))

(defun address-conflict-p (element xs indices ledger)
  ;; See "One quotient shared by the choice of inputs and the element
  ;; search" in docs/v2_reflective_search/protocol.md. Both addresses
  ;; must be defined. Free padding could separate a missing position.
  (flet ((read-at (i)
           (let ((s (svref xs i)) (k (svref indices i)))
             (when (and (integerp k) (< -1 k (length s)))
               (values (svref s k) t)))))
    (dolist (pair (problem-conflicts element))
      (charge ledger :cut 2)
      (multiple-value-bind (u ok) (read-at (conflict-left pair))
        (when ok
          (multiple-value-bind (v found) (read-at (conflict-right pair))
            (when (and found (cell= u v))
              (incf (conflict-uses pair))
              (return pair))))))))

(defun map-chart-keys (p classes ledger admit &key (old 0) (end (length classes)) distinct unary)
  "Send all determining keys to ADMIT in stable order. An initial
prefix may have been processed before the arrival of new columns.
Only unary and left arguments are restricted by END."
  (let* ((items (coerce classes 'simple-vector)) (n (length items))
         (masks (and (not unary) (eq *use-conflict-cuts* :masks))))
    (labels ((try (i j)
               (let* ((a (and i (svref items i))) (b (svref items j)))
                 (unless (and a distinct (col= (cls-col a) (cls-col b)))
                   (let ((keys (if a (list a b) (list b))))
                     (multiple-value-bind (groups count conflict) (check-coordinates p keys ledger masks)
                       (unless conflict (funcall admit keys groups count))
                       conflict))))))
      (cond (masks
             (charge ledger :masks n)
             (visit-determinants (map 'simple-vector #'cls-col items) #'try ledger
                                 :old old :end end :conflicts (problem-conflicts p)))
            (t (loop for i from old below end do (try nil i))
               (unless unary
                 (dotimes (i end)
                   (loop for j from (max old (1+ i)) below n do (try i j)))))))))

(defun improve-chart (p classes groups count mode best)
  (if (and (or (null best) (< count (third best))) (supported-chart-p groups count (problem-n p) mode))
      (list classes groups count)
      best))

(defun consider-chart-tuple (p classes mode best ledger)
  (multiple-value-bind (groups count conflict) (check-coordinates p classes ledger)
    (if conflict best (improve-chart p classes groups count mode best))))

(defun extend-chart (p pool ledger)
  "Bounded hitting-set refinement. Every sufficient extension must separate
the first unresolved pair. Branch only on those columns. The siblings exclude
each earlier choice *for that pair* so no combination is explored twice.
A singleton group can never gain support when refined."
  (when (cddr pool)
    (let ((left *separator-budget*) (n (problem-n p)) (best nil))
      (labels ((grow (chosen available need)
                 (let ((rest available))
                   (dolist (key available)
                     (when (zerop left) (return))
                     (when (split-pair-p (cls-col key) need ledger)
                       (decf left)
                       (setf rest (remove key rest))
                       (let ((next (cons key chosen)))
                         (multiple-value-bind (groups count miss) (check-coordinates p next ledger)
                           (when (and (or (null best) (null groups) (< count (third best)))
                                      (or (null groups) (supported-chart-p groups count n :base)))
                             (if miss
                                 (when rest (grow next rest miss))
                                 (setf best (list (reverse next) groups count)))))))))))
        (grow nil pool (first (problem-conflicts p))))
      best)))


;;; A guard may make two much narrower quotients possible. Pull back the
;;; target to each support, factor it there, and only then create the two
;;; subproblems. Rows outside the support incur no definedness obligation.
;;; The final IF and the size/evidence check are the same as for FIND-SPLIT.

(defun independent-support-p (sources back groups count)
  "Every coordinate value must recur on two distinct original inputs.
Repeated positions of a single example give no independent confirmation."
  (let ((first (make-array count :initial-element nil)) (seen (make-array count :initial-element nil)))
    (loop for g across groups for i across back for id = (svref sources i) do
      (cond ((null (svref first g)) (setf (svref first g) id))
            ((/= (svref first g) id) (setf (svref seen g) t))))
    (every #'identity seen)))

(defun active-rows (mask)
  (coerce (loop for i below (length mask) when (plusp (sbit mask i)) collect i) 'simple-vector))

(defun supported-coordinate (p mask keys ledger sources)
  "A sufficient key and one representative per value on these exact rows.
An earlier counterexample applies only if both endpoints are present."
  (let* ((back (active-rows mask))
         (n (length back)) (target (reindex back (problem-target p)))
         (pairs (remove-if-not (lambda (pair)
                                 (and (plusp (sbit mask (conflict-left pair)))
                                      (plusp (sbit mask (conflict-right pair)))))
                               (problem-conflicts p))))
    (when (and (>= n 4) (non-constant-col-p target))
      (dolist (k keys)
        (unless (missed-pair pairs (list (cls-col k)) ledger)
          (charge ledger :dependency (* 2 n))
          (let ((col (reindex back (cls-col k))))
            (when (values-only-p col)
              (multiple-value-bind (groups count) (group-rows (list col) n)
                (when (and (<= 2 count (floor n 2)) (independent-support-p sources back groups count)
                           (null (conflicting-rows target groups count)))
                  (let ((rows (make-array count)))
                    (dotimes (i n) (setf (svref rows (svref groups i)) (svref back i)))
                    (return (cons k rows))))))))))))

(defun guard-masks (col ledger cache)
  "A fault belongs to neither truth set. A later split may exclude that
row without weakening the guard's definedness on the remaining support."
  (or (and cache (gethash col cache))
      (let* ((n (length col)) (yes (make-array n :element-type 'bit :initial-element 0))
             (no (copy-seq yes)))
        (charge ledger :cut n)
        (dotimes (i n)
          (case (svref col i)
            ((t) (setf (sbit yes i) 1))
            ((nil) (setf (sbit no i) 1))))
        (let ((masks (cons yes no)))
          (when cache (setf (gethash col cache) masks))
          masks))))

(defun cut-support (mask col ledger cache)
  (let ((bits (guard-masks col ledger cache)))
    (charge ledger :cut (* 5 (ceiling (length mask) 64)))
    (let* ((yes (bit-and mask (car bits))) (no (bit-and mask (cdr bits)))
           (a (count 1 yes)) (b (count 1 no)))
      (when (and (>= a 4) (>= b 4) (= (+ a b) (count 1 mask))) (values yes no)))))

(defstruct support-index key values joint nv nj veto clauses capacity)

(defun unsupported-rows (joint nj sources column ledger)
  ;; A leaf needs independent confirmation for each key value.
  ;; Removing rows cannot create a second witness for (value, target).
  (let ((first (make-array nj :initial-element nil))
        (bad (make-array nj :element-type 'bit :initial-element 1))
        (out (make-array (length joint) :element-type 'bit)))
    (charge ledger :support-index (* 2 (length joint)))
    (loop for g across joint for id across sources do
      (cond ((null (svref first g)) (setf (svref first g) id))
            ((/= (svref first g) id) (setf (sbit bad g) 0))))
    (loop for g across joint for v across column for i from 0
          do (setf (sbit out i) (if (status-p v) 1 (sbit bad g))))
    out))

(defun supported-keys (table mask ledger)
  (charge ledger :support-index (* 2 (length table) (ceiling (length mask) 64)))
  (loop for entry in table unless (position 1 (bit-and mask (support-index-veto entry)))
        collect (support-index-key entry)))

(defun chart-witnesses (ids m target singletons ledger)
  ;; For each value keep up to two representatives with distinct targets.
  ;; Each new row conflicting with either supplies a clause, reusable on
  ;; every subset containing both endpoints. Full pair coverage isn't needed.
  (charge ledger :support-index (length target))
  (let ((a (make-array m :initial-element nil)) (b (make-array m :initial-element nil)) units pairs)
    (loop for id across ids for r from 0 for first = (svref a id)
          do (cond ((plusp (sbit singletons r)) (push r units))
                   ((null first) (setf (svref a id) r))
                   ((not (cell= (svref target first) (svref target r)))
                    (push (cons r first) pairs) (setf (svref b id) r))
                   ((svref b id) (push (cons r (svref b id)) pairs))))
    (cons units pairs)))

(defun index-coordinate (key target sources ledger)
  "A leaf has at most one target for each value. Sum the largest
independently supported fiber at each value. This upper bound holds
even when the guard needed to realize those choices doesn't exist."
  (let ((col (cls-col key)) (n (length target)))
    (charge ledger :support-index (* 3 n))
    (multiple-value-bind (ids m) (group-rows (list col) n)
      (multiple-value-bind (joint nj) (group-rows (list col target) n)
        (let ((veto (unsupported-rows joint nj sources col ledger))
              (sizes (make-array nj :initial-element 0)) (top (make-array m :initial-element 0)))
          (charge ledger :packing (+ n m nj))
          (loop for v across ids for y across joint for b across veto when (zerop b)
                do (setf (svref top v) (max (svref top v) (incf (svref sizes y)))))
          (make-support-index :key key :values ids :joint joint :nv m :nj nj :veto veto
                              :clauses (chart-witnesses ids m target veto ledger)
                              :capacity (reduce #'+ top)))))))

(defun leaf-depth-bound (capacity n)
  ;; A depth-d binary tree of such leaves can cover at most 2^d C rows.
  (if (plusp capacity) (integer-length (1- (ceiling n capacity))) most-positive-fixnum))

(defun orient-tests (guards n ledger)
  ;; Two bits per test. A status selects neither side. CUT-SUPPORT
  ;; remains responsible for coverage of the rows in the support.
  (let ((width (* 2 (length guards))) (bits (make-array n)))
    (charge ledger :support-index (* n (+ (length guards) (ceiling width 64))))
    (dotimes (i n) (setf (svref bits i) (make-array width :element-type 'bit :initial-element 0)))
    (loop for g in guards for side from 0 by 2 do
      (loop for v across (cls-col g) for row across bits unless (status-p v)
            do (setf (sbit row (if v side (1+ side))) 1)))
    bits))

(defun surviving-sides (mask rows clauses ledger)
  ;; A unit rules out tests selecting that row. A conflicting pair
  ;; rules out tests selecting both. The support is part of every check.
  (let* ((width (length (svref rows 0))) (words (ceiling width 64))
         (live (make-array width :element-type 'bit :initial-element 1)))
    (charge ledger :support-index words)
    (dolist (i (car clauses))
      (charge ledger :support-index)
      (when (plusp (sbit mask i))
        (charge ledger :support-index (* 2 words))
        (bit-andc2 live (svref rows i) live)
        (unless (position 1 live) (return-from surviving-sides live))))
    (loop for (i . j) in (cdr clauses) do
      (charge ledger :support-index 2)
      (when (and (plusp (sbit mask i)) (plusp (sbit mask j)))
        (charge ledger :support-index (* 3 words))
        (bit-andc2 live (bit-and (svref rows i) (svref rows j)) live)
        (unless (position 1 live) (return))))
    live))

(defun viable-tests (guards mask rows table ledger)
  ;; Require SOME surviving coordinate on each side, then examine
  ;; surviving splits in the original order using the ordinary solver.
  (let* ((width (* 2 (length guards))) (seen (make-array width :element-type 'bit :initial-element 0)))
    (loop for index in table do
      (charge ledger :support-index (* 2 (ceiling width 64)))
      (bit-ior seen (surviving-sides mask rows (support-index-clauses index) ledger) seen)
      (unless (position 0 seen) (return)))
    (charge ledger :support-index width)
    (charge ledger :tested-guards (length guards))
    (loop for g in guards for j from 0 by 2
          when (= 1 (sbit seen j) (sbit seen (1+ j))) collect g)))

(defun support-counts (ids size back)
  (let ((bins (make-array size :initial-element 0)))
    (loop for i across back do (incf (svref bins (svref ids i))))
    bins))

(defun predictive-rows (index back labels target-count n ledger)
  ;; Predict by another row with the same key, versus any other row.
  ;; Mark only the rows on which the former is more accurate in expectation.
  (let* ((count (length back)) (joint (support-index-joint index)) (ids (support-index-values index))
         (marks (make-array n :element-type 'bit :initial-element 0)))
    (charge ledger :priority (+ (* 3 count) (support-index-nv index) (support-index-nj index)))
    (let ((hits (support-counts joint (support-index-nj index) back))
          (bins (support-counts ids (support-index-nv index) back)))
      (loop for i across back
            when (and (zerop (sbit (support-index-veto index) i))
                      (> (* (1- count) (1- (svref hits (svref joint i))))
                         (* (1- (svref bins (svref ids i))) (1- (svref target-count (svref labels i))))))
              do (setf (sbit marks i) 1)))
    (let ((k (count 1 marks))) (when (< 0 k count) (cons k marks)))))

(defun association (a marks n ledger)
  "Sum squared correlations of this split with each predictive subset.
This score orders eligible splits and has no bearing on acceptance."
  (let* ((m (count 1 a)) (scale (* m (- n m))) (sum 0d0))
    (charge ledger :priority (* (length marks) (+ 4 (* 2 (ceiling (length a) 64)))))
    (loop for (k . mask) in marks for diff = (- (* n (count 1 (bit-and mask a))) (* m k))
          do (incf sum (/ (* 1d0 diff diff) (* scale k (- n k)))))
    sum))

(defun order-guards (p table guards mask ledger cache)
  (let* ((n (length mask)) (back (active-rows mask)) (count (length back)) (choices nil))
    (charge ledger :priority (* 3 n))
    (multiple-value-bind (labels total) (group-rows (list (problem-target p)) n)
      (let* ((bins (support-counts labels total back))
             (marks (loop for index in table
                          for points = (predictive-rows index back labels bins n ledger)
                          when points collect points)))
        (dolist (g guards)
          (let ((a (cut-support mask (cls-col g) ledger cache)))
            (when a (push (cons (association a marks count ledger) g) choices))))))
    (charge ledger :priority (* (length choices) (integer-length (length choices))))
    (mapcar #'cdr (stable-sort (nreverse choices) #'> :key #'car))))

(defun conditional-chart (p guards keys sources ledger depth)
  "Search the supports in order of increasing depth. A cache entry
describes just this problem and its fixed set of guards and keys."
  (let* ((left *separator-budget*) (n (problem-n p)) (nested (> depth 1))
         (masks (and nested (make-hash-table)))
         (cache (and nested (make-hash-table :test 'equal)))
         (orders (and nested (make-hash-table :test 'equal)))
         (table (when nested (loop for k in keys collect (index-coordinate k (problem-target p) sources ledger))))
         (best (if nested (loop for item in table maximize (support-index-capacity item)) n))
         (minimum (leaf-depth-bound best n))
         (rows (and nested (<= minimum depth) (orient-tests guards n ledger))))
    (labels ((leaf (mask)
               (let ((candidates (if table (supported-keys table mask ledger) keys)))
                 (when candidates
                   (charge ledger :support (+ n (length (problem-conflicts p))))
                   (supported-coordinate p mask candidates ledger sources))))
             (grow (mask room)
               (unless nested (return-from grow (leaf mask)))
               (charge ledger :support-index (* 2 (ceiling n 64)))
               (let ((size (count 1 mask)) (prior (gethash mask cache)))
                 (when (or (< size 4) (> size (ash best room))) (return-from grow nil))
                 ;; A success fits at least this much room. An exhaustive
                 ;; failure holds for at most this much room. The cut quota
                 ;; is shared, so reaching it cannot establish a failure.
                 (when (and prior (if (cdr prior) (>= room (car prior)) (<= room (car prior))))
                   (charge ledger :support-hit)
                   (return-from grow (cdr prior)))
                 (let* ((chart (and (<= size best) (or (null prior) (cdr prior)) (leaf mask)))
                        (answer (or chart (and (plusp room) (fork mask room)))))
                   (when (or answer (zerop room) (plusp left))
                     (setf (gethash mask cache) (cons (if chart 0 room) answer)))
                   answer)))
             (ranking (mask room)
               (cond ((null rows) guards)
                     ((= room 1) (viable-tests guards mask rows table ledger))
                     (t (charge ledger :support-index (ceiling n 64))
                        (or (gethash mask orders)
                            (setf (gethash mask orders) (order-guards p table guards mask ledger masks))))))
             (fork (mask room)
               (when (or (zerop left) (< (count 1 mask) 8)) (return-from fork nil))
               (dolist (g (ranking mask room))
                 (when (zerop left) (return))
                 (decf left)
                 (multiple-value-bind (a b) (cut-support mask (cls-col g) ledger masks)
                   (when a
                     (charge ledger :branch)
                     (let* ((yes (grow a (1- room))) (no (and yes (grow b (1- room)))))
                       (when (and no (or nested (not (eq (car yes) (car no)))))
                         (return (list (cls-term g) yes no)))))))))
      (loop with root = (make-array n :element-type 'bit :initial-element 1)
            for d from (max 1 minimum) to depth do (setf left *separator-budget*)
            thereis (fork root d)))))

(defun partition-classes (bank cost depth ledger)
  ;; A nested guard or key may be undefined outside its own support.
  (if (= depth 1) (cheap-chart-classes bank cost)
      (loop for c across (bank-all bank) for col = (cls-col c) do (charge ledger :guard-bank)
            when (and (<= (cls-size c) cost)
                      (loop for v across col do (charge ledger :guard-bank)
                            thereis (not (cell= v (svref col 0)))))
              collect c)))

(defun partition-plan (p bank ledger depth sources)
  (let* ((keys (remove-if (lambda (c) (seq-type-p (cls-type c))) (partition-classes bank 2 depth ledger)))
         (guards (remove-if-not (lambda (c) (eq (cls-type c) :bool)) (partition-classes bank 3 depth ledger))))
    (when (and guards keys (or (> depth 1) (cdr keys)))
      (values (conditional-chart p guards keys sources ledger depth)
              (length guards) (length keys)))))

(defun planning-price (p bank)
  ;; A private extension pays for the rest of the cheap prefix, then
  ;; only Boolean productions. Estimate index creation on the known
  ;; keys and one sweep to copy the prefix. Cache until the level changes.
  (let ((n (problem-n p)) (last nil) (estimate nil))
    (lambda ()
      (unless (eql last (bank-done bank))
        (let* ((cost (bank-done bank)) (prefix 0) (keys 0) (guards 0))
          (loop for c across (bank-all bank) when (<= (cls-size c) 2) do
            (incf prefix)
            (unless (seq-type-p (cls-type c)) (incf keys))
            (when (eq :bool (cls-type c)) (incf guards)))
          (setf last cost
                estimate
                (* n (+ 1
                        (if (< cost 3)
                            (+ prefix (if (< cost 2) (nth-value 1 (level-candidates bank 2)) 0)
                               (nth-value 1 (level-candidates bank 3 :bool))) 0)
                        (* 7 keys) guards)))))
      estimate)))

(defun partition-sources (p depth ledger)
  (when (and (= depth 1) (problem-separator p) (not (cddr (problem-separator p))))
    (return-from partition-sources nil))
  (let* ((context (context-variables p)) (n (problem-n p))
         (original (loop for (v) in (context-variables (problem-root p))
                         collect (cdr (assoc v context)))))
    (when (and original (every #'identity original))
      (charge ledger :dependency (* n (length original)))
      (let ((sources (group-rows original n)))
        (when (> depth 1)
          (charge ledger :support-index (* 3 n))
          (multiple-value-bind (groups count) (group-rows (list (problem-target p)) n)
            (unless (independent-support-p sources (iota-vector n) groups count)
              (return-from partition-sources nil))))
        sources))))

(defun guard-bank (bank ledger)
  "Extend the shared prefix through cost three only for Boolean results.
Use private class objects and an independent cursor, never complete the
shared bank on behalf of siblings that still need its other types."
  (when (>= (bank-done bank) 3) (return-from guard-bank bank))
  (let* ((space (bank-space bank)) (view (make-bank space nil)))
    (loop for c across (bank-all bank) when (<= (cls-size c) (min 2 (bank-done bank))) do
      (charge ledger :guard-bank (space-n space))
      (let ((copy (new-class view (cls-col c) (col-hash (cls-col c)) (cls-type c) (cls-size c) (cls-term c))))
        (setf (cls-base copy) (cls-base c))))
    (let ((ops (fix-operators bank)) (skip (bank-skip-op bank)))
      (charge ledger :guard-bank (length ops))
      (setf (bank-done view) (min 2d0 (bank-done bank))
            (bank-costs view) (bank-costs bank)
            (bank-base-map view) (bank-base-map bank) (bank-base-n view) (bank-base-n bank)
            (bank-skip-candidate view) (bank-skip-candidate bank)
            (bank-on-new view) (lambda (c) (declare (ignore c))
                                 (>= (incf (search-classes *search*)) *max-classes*))
            (bank-operators view) ops
            (bank-skip-op view) (lambda (op size)
                                  (or (and skip (funcall skip op size))
                                      (and (> size 2) (not (eq :bool (op-res op))))))
            (bank-late-leaves view) (bank-late-leaves bank)))
    (when (< (search-classes *search*) *max-classes*)
      (raw-enumerate view (min *max-size* 3) ledger (remaining-work ledger most-positive-fixnum)))
    view))

(defun partition-child (p name chart construct)
  (let ((key (car chart)) (take (cdr chart)))
    (make-problem :label (symbol-name name) :construct construct :hole (hole name (problem-type p))
                  :space (make-space (length take) :name :support)
                  :leaves (list (cons (cls-term key) (reindex take (cls-col key))))
                  :bound (pulled-leaves take (context-variables p))
                  :type (problem-type p) :target (reindex take (problem-target p))
                  :depth (problem-depth p) :projected t)))

(defun instantiate-partition (p bank ledger depth)
  (let ((sources (partition-sources p depth ledger)))
    (unless sources (return-from instantiate-partition nil))
    (multiple-value-bind (plan tests keys) (partition-plan p (guard-bank bank ledger) ledger depth sources)
      (when plan
        (let ((charts nil) (count 0))
          (labels ((expand (tree)
                     (if (cls-p (car tree))
                         (let ((name (case (incf count)
                                       (1 '?then) (2 '?else)
                                       (t (intern (format nil "?BRANCH~d" count) '#:lisploop2)))))
                           (push (cons name tree) charts)
                           (hole name (problem-type p)))
                         (app 'if (car tree) (expand (second tree)) (expand (third tree))))))
            (let* ((body (expand plan))
                   (construct (substitute-term (problem-requirement p) (list (cons (problem-hole p) body))))
                   (subs (loop for (name . chart) in (nreverse charts)
                               collect (partition-child p name chart construct))))
              ;; Encode the shape of a deeper ordered binary tree by its
              ;; preorder string (internal node or leaf) including the stop.
              ;; In nested search a leaf can also be offered on all rows.
              (values body subs (* (if (> depth 1) (1+ count) 1)
                                   (if (= count 2) 1 (ash 1 (1- (* 2 count))))
                                   (expt tests (1- count)) (expt keys count))))))))))

(defun guarded-chart-route (p)
  (let* ((bank (ensure-bank p)) (depth (chart-depth p)) (start (if (> depth 1) 1 3))
         (quote-plan (and (> depth 1) (planning-price p bank))) body subs ways done)
    (make-route
     :name :partition :bound (constantly (if (> depth 1) 1 4))
     :cost (lambda () (cond (subs (problem-next-cost (car subs)))
                            ((>= (bank-done bank) start) (if quote-plan (funcall quote-plan) (problem-n p)))
                            (t (defer-behind-leaf-cost p))))
     :step
     (lambda (budget)
       (cond ((not body)
              (when (>= (bank-done bank) start)
                (let* ((ledger (search-ledger *search*))
                       (cap (if (> depth 1) (floor (* 3 budget) 4) budget)))
                  (multiple-value-setq (body subs ways)
                    (with-work-limit (ledger cap nil) (instantiate-partition p bank ledger depth)))))
              (if body :working :exhausted))
             (t
              (let ((sub (car subs)))
                (step-problem sub budget)
                (cond ((problem-solution sub)
                       (setf ways (* ways (max 1 (place sub))))
                       (push (cons (problem-hole sub) (problem-solution sub)) done)
                       (pop subs)
                       (cond ((and (> depth 1) (satisfies-p p (problem-solution sub))
                                   (offer p (problem-solution sub) :strict t :alternatives ways))
                              :exhausted)
                             (subs :working)
                             (t (offer p (substitute-term body done) :strict t :alternatives ways)
                                :exhausted)))
                      ((closed-p sub) :exhausted)
                      (t :working)))))))))
;;; Given two possible leaf values A and B, the guard must select A
;;; wherever B cannot be used and reject it wherever A cannot be used.
;;; The remaining rows are unconstrained in value, NOT in definedness.
;;; This view deliberately ranges over tests defined on the whole frame.

(defstruct gate-set terms sides project)

(defun index-gates (guards n ledger &key (project t))
  (let ((available (loop for g in guards for c = (cls-col g) do
                     (assert (and (eq :bool (cls-type g)) (= n (length c))))
                     (charge ledger :gate n)
                     when (every (lambda (v) (typep v 'boolean)) c) collect g)))
    (make-gate-set :terms (map 'simple-vector #'cls-term available) :project project
                   :sides (coerce
                           (loop for g in available for (yes . no) = (guard-masks (cls-col g) ledger nil)
                                 collect yes collect no)
                           'simple-vector))))

(defun map-gate-covers (index yes no ledger visit &key (pairs t))
  "Emit each signed single test and ordered-by-index pair whose
conjunction separates YES from NO. Two tests containing YES and
with the same image on NO have the same possible partners."
  (let* ((cols (gate-set-sides index)) (n (length yes)) (words (ceiling n 64))
         (ids (coerce
               (loop for col across cols for i from 0
                     do (charge ledger :gate (1+ (* 2 words)))
                     unless (position 1 (bit-andc2 yes col)) collect i)
               'simple-vector))
         (k (length ids))
         ;; A lone pair is cheaper to test than to index.
         (seen (when (and pairs (> k 2) (gate-set-project index))
                 (make-hash-table :test 'equal))))
    (labels ((partners (bad start)
               (charge ledger :residue)
               (coerce
                (loop for p from start below k for j = (svref ids p)
                      do (charge ledger :gate (1+ (* 2 words)))
                      unless (position 1 (bit-and bad (svref cols j))) collect j)
                'simple-vector))
             (choices (bad start)
               (if seen
                   (progn
                     (charge ledger :gate (+ 1 (* 2 words)))
                     ;; Only the first use builds the list. Subsequent
                     ;; uses need a suffix, even after many free rows.
                     (or (gethash bad seen) (setf (gethash bad seen) (partners bad start))))
                   (partners bad start)))
             (emit (i j) (charge ledger :cover) (funcall visit i j)))
      (loop for i across ids for start from 1 do
        (charge ledger :gate (* 2 words))
        (let ((bad (bit-and no (svref cols i))))
          (unless (position 1 bad) (emit i nil))
          (when (and pairs (< start k))
            (loop for j across (choices bad start) do (charge ledger :gate)
                  when (> j i) do (emit i j))))))))

(defun gate-conditional (index i j a b)
  ;; (if (and G (not H)) A B) is (if (if G H true) B A).
  ;; The inner expression uses the same IF semantics as the parent.
  (let* ((terms (gate-set-terms index)) (g (svref terms (floor i 2))))
    (flet ((choose (x y) (if (evenp i) (app 'if g x y) (app 'if g y x))))
      (if j
          (let ((h (svref terms (floor j 2))))
            (if (evenp j) (app 'if (choose h (false)) a b)
                (app 'if (choose h (true)) b a)))
          (choose a b)))))

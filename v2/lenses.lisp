(in-package #:lisploop2)

;;; Pure-FP Topological Quotient-Lens Route, Point-Scatter Dual, Lexical Closures,
;;; Targeted X9 1-WL Determinization, and Ambient/Induced Locality
;;;
;;; Implements Section 15.4 of docs/information_routing_and_experimentation.md with ZERO
;;; domain-specific defops, ZERO 1D-vs-2D coordinate type forks, and ZERO duplicate host
;;; quotient or partner-join evaluators:
;;;   - Every indexed point in a rank-d container has uniform type (:TUPLE (:SEQ :INT) ?A),
;;;     so every fiber across 1D, 2D, ... shares one type (:SEQ (:TUPLE (:SEQ :INT) ?A)).
;;;   - Quotient extraction and relational partner joins construct a single pure-FP TERM over
;;;     *GRAMMAR* + {QUOTIENT, SCATTER} + cold-synthesized Stage-0 FP list combinators
;;;     (GATHER, SLICE, SET_AT, MAP, FILTER, MIN_BY, COUNT_WHERE, ARG_MIN_OR, UPDATE_AT)
;;;     and evaluate that term directly through the metered VM (RUN-TERM / RUN-EXPERIMENT).

;;; --- 1. General 1D Covariant Single-Point SCATTER Route (Dual to GATHER Selection) ---

(defun row-single-scatter-diffs (target xcol)
  "When every row of XCOL and TARGET has matching positive length and <= 1 differing cell
(with >= min(2, N) 1-diff rows), return vector of diff index or NIL per row; else NIL."
  (when (and (values-only-p xcol) (plusp (length target)))
    (let ((n (length target))
          (out (make-array (length target) :initial-element nil))
          (n1 0))
      (dotimes (r n (and (>= n1 (min 2 n)) out))
        (let ((y (svref target r)) (s (svref xcol r)))
          (unless (and (simple-vector-p y) (simple-vector-p s)
                       (plusp (length y)) (= (length y) (length s)))
            (return nil))
          (let ((hit nil) (too-many nil))
            (dotimes (k (length y))
              (unless (cell= (svref y k) (svref s k))
                (if hit (progn (setf too-many t) (return)) (setf hit k))))
            (when too-many (return nil))
            (when hit (setf (svref out r) hit) (incf n1))))))))

(defun scatter-point-eligible-leaf-p (target xcol)
  (not (null (row-single-scatter-diffs target xcol))))

(defun scatter-point-route (p leaf)
  "Synthesize (set_at xs ?idx ?val) / single-point covariant scatter on 1-cell updates."
  (let* ((xvar (car leaf)) (xcol (cdr leaf))
         (elem-tp (second (problem-type p)))
         (idx-sub nil) (val-sub nil) (offered nil))
    (make-route
     :name :scatter
     :cost (lambda ()
             (cond (offered most-positive-fixnum)
                   ((null idx-sub) (* 8 (problem-n p)))
                   ((null (problem-solution idx-sub)) (problem-next-cost idx-sub))
                   ((null (problem-solution val-sub)) (problem-next-cost val-sub))
                   (t most-positive-fixnum)))
     :bound (lambda ()
              (if offered
                  most-positive-fixnum
                  (+ 4
                     (if idx-sub (problem-lower-bound idx-sub) 1)
                     (if val-sub (problem-lower-bound val-sub) 1))))
     :step (lambda (budget)
             (block step
               (when offered (return-from step :exhausted))
               (when (null idx-sub)
                 (let ((diffs (row-single-scatter-diffs (problem-target p) xcol)))
                   (unless diffs (setf offered t) (return-from step :exhausted))
                   (let* ((mask (map 'simple-vector (lambda (d) (not (null d))) diffs))
                          (m (count t mask))
                          (icol (make-array m))
                          (vcol (make-array m))
                          (j 0))
                     (dotimes (r (length diffs))
                       (let ((d (svref diffs r)))
                         (when d
                           (setf (svref icol j) d
                                 (svref vcol j) (svref (svref (problem-target p) r) d))
                           (incf j))))
                     (multiple-value-bind (dsp lvs bnd hm)
                         (if (= m (problem-n p))
                             (values (problem-space p) (problem-leaves p) (problem-bound p) (problem-home p))
                             (multiple-value-bind (sub-sp back)
                                 (subspace (problem-space p) mask :name :scatter-pt)
                               (values sub-sp
                                       (pulled-leaves back (problem-leaves p))
                                       (pulled-leaves back (problem-bound p))
                                       (and (problem-home p) (reindex back (problem-home p))))))
                       (setf idx-sub (mark-problem-cardinal-hole
                                      (make-problem :label "scatter-idx" :space dsp
                                                    :leaves lvs :bound bnd :type :int :target icol
                                                    :depth (1+ (problem-depth p))
                                                    :hole (hole '?j :int)
                                                    :construct (problem-requirement p) :home hm))
                             val-sub (make-problem :label "scatter-val" :space dsp
                                                   :leaves lvs :bound bnd :type elem-tp :target vcol
                                                   :depth (1+ (problem-depth p))
                                                   :hole (hole '?sv elem-tp)
                                                   :construct (problem-requirement p) :home hm))
                       (let ((b0 (or (problem-baseline p) 0)))
                         (setf (problem-baseline idx-sub) (max (or (problem-baseline idx-sub) 0) b0)
                               (problem-baseline val-sub) (max (or (problem-baseline val-sub) 0) b0)))))))
               (cond ((null (problem-solution idx-sub))
                      (step-problem idx-sub budget)
                      (when (and (null (problem-solution idx-sub)) (closed-p idx-sub))
                        (setf offered t) (return-from step :exhausted)))
                     ((null (problem-solution val-sub))
                      (step-problem val-sub budget)
                      (when (and (null (problem-solution val-sub)) (closed-p val-sub))
                        (setf offered t) (return-from step :exhausted))))
               (when (and (problem-solution idx-sub) (problem-solution val-sub))
                 (setf offered t)
                 (let* ((ctx-vars (mapcar #'car (context-variables p)))
                        (pnames (union (mapcar #'term-head ctx-vars) *reserved-inputs*))
                        (kv (var '%sp0 :int))
                        (raw (app 'scatter xvar
                                  (app 'tabulate (const 1 :int)
                                       (lam (list kv)
                                            (app 'tuple
                                                 (problem-solution idx-sub)
                                                 (problem-solution val-sub))))))
                        (ans (canonical-term raw (problem-depth p) pnames)))
                   (when (satisfies-p p ans)
                     (offer p ans :alternatives (* (max 1 (place idx-sub))
                                                   (max 1 (place val-sub)))))))
               (if (and (active-p p) (not offered)) :working :exhausted))))))

;;; --- 2. CBV LET Common-Subexpression Sharing & :DAG Pricing (§15.4 Step 5) ---

(defun plet (v val body)
  (if (member (term-kind val) '(:var :const))
      (substitute-term body (list (cons v val)))
      (app 'call (lam (list v) body) val)))

(defun plets (bindings body)
  (reduce (lambda (pair acc) (plet (car pair) (cdr pair) acc))
          bindings :from-end t :initial-value body))

(defun let-bind-if-reused (var-tm val-tm body-tm)
  "Bind VAR-TM to VAL-TM via CBV LET when referenced >= 2 times or inside an inner LAMBDA."
  (let ((uses (labels ((cnt (x in-lam)
                         (cond ((eq x var-tm) (if in-lam 2 1))
                               ((eq :app (term-kind x))
                                (loop for a in (term-args x) sum (cnt a in-lam)))
                               ((eq :lam (term-kind x))
                                (if (member var-tm (term-head x) :test #'eq)
                                    0
                                    (cnt (term-body x) t)))
                               (t 0))))
                (cnt body-tm nil))))
    (cond ((zerop uses) body-tm)
          ((or (= uses 1) (<= (term-size val-tm) 1d0))
           (substitute-term body-tm (list (cons var-tm val-tm))))
          (t (app 'call (lam (list var-tm) body-tm) val-tm)))))

(defun binder-shadows-sym-p (tm sym)
  (case (term-kind tm)
    (:lam (or (member sym (term-head tm) :key #'term-head :test #'eq)
              (binder-shadows-sym-p (term-body tm) sym)))
    (:app (some (lambda (a) (binder-shadows-sym-p a sym)) (term-args tm)))
    (t nil)))

(defun beta-reduce-trivial-lets (tm)
  "Collapse trivial variable/constant CBV-let aliases (CALL (LAMBDA (V) BODY) VAR-OR-CONST)."
  (case (term-kind tm)
    (:lam (lam (term-head tm) (beta-reduce-trivial-lets (term-body tm))))
    (:app (let* ((op (term-head tm))
                 (args (mapcar #'beta-reduce-trivial-lets (term-args tm))))
            (if (and (eq 'call (op-name op))
                     (= 2 (length args))
                     (eq :lam (term-kind (first args)))
                     (= 1 (length (term-head (first args))))
                     (member (term-kind (second args)) '(:var :const) :test #'eq)
                     (or (eq :const (term-kind (second args)))
                         (not (binder-shadows-sym-p (term-body (first args))
                                                    (term-head (second args))))))
                (beta-reduce-trivial-lets
                 (substitute-term (term-body (first args))
                                  (list (cons (first (term-head (first args))) (second args)))))
                (app-op op args))))
    (t tm)))

(defun valid-fiber-expr-p (tm fiber-vars fiber-tab-vars)
  (or (member tm fiber-vars :test #'eq)
      (and (eq :app (term-kind tm))
           (let ((nm (op-name (term-head tm))) (args (term-args tm)))
             (or (and (eq nm 'try) (valid-fiber-expr-p (second args) fiber-vars fiber-tab-vars))
                 (and (eq nm 'arg_min_or)
                      (valid-fiber-expr-p (second args) fiber-vars fiber-tab-vars)
                      (member (third args) fiber-tab-vars :test #'eq)))))))

(defun valid-point-expr-p (tm fiber-vars fiber-tab-vars point-vars)
  (or (member tm point-vars :test #'eq)
      (and (eq :app (term-kind tm))
           (let ((nm (op-name (term-head tm))) (args (term-args tm)))
             (or (and (eq nm 'at)
                      (valid-fiber-expr-p (first args) fiber-vars fiber-tab-vars)
                      (or (and (eq :const (term-kind (second args)))
                               (eql 0 (term-head (second args))))
                          (and (eq :app (term-kind (second args)))
                               (eq '- (op-name (term-head (second args))))
                               (let ((sargs (term-args (second args))))
                                 (and (eq :app (term-kind (first sargs)))
                                      (eq 'length (op-name (term-head (first sargs))))
                                      (eq (first args) (first (term-args (first sargs))))
                                      (eq :const (term-kind (second sargs)))
                                      (eql 1 (term-head (second sargs))))))))
                 (and (eq nm 'arg_min_or)
                      (valid-point-expr-p (second args) fiber-vars fiber-tab-vars point-vars)
                      (valid-fiber-expr-p (third args) fiber-vars fiber-tab-vars)))))))

(defun fault-free-fiber-term-p (tm rank fiber-vars &optional fiber-tab-vars point-vars)
  "True when TM is guaranteed fault-free across non-empty rank-RANK quotient fibers."
  (ecase (term-kind tm)
    ((:const :var) t)
    (:hole nil)
    (:lam (fault-free-fiber-term-p (term-body tm) rank fiber-vars fiber-tab-vars point-vars))
    (:app (let ((nm (op-name (term-head tm))) (args (term-args tm)))
            (cond ((eq nm 'try)
                   (fault-free-fiber-term-p (second args) rank fiber-vars fiber-tab-vars point-vars))
                  ((eq nm 'if)
                   (every (lambda (a) (fault-free-fiber-term-p a rank fiber-vars fiber-tab-vars point-vars))
                          args))
                  ((eq nm 'at)
                   (or (valid-point-expr-p tm fiber-vars fiber-tab-vars point-vars)
                       (and (eq :const (term-kind (second args)))
                            (integerp (term-head (second args)))
                            (<= 0 (term-head (second args)) (1- rank))
                            (eq :app (term-kind (first args)))
                            (eq 'left (op-name (term-head (first args))))
                            (valid-point-expr-p (first (term-args (first args)))
                                                fiber-vars fiber-tab-vars point-vars))))
                  ((member nm '(arg_min_or filter count_where map) :test #'eq)
                   (let* ((lam-arg (first args))
                          (seq-arg (car (last args)))
                          (bvars (and (eq :lam (term-kind lam-arg)) (term-head lam-arg)))
                          (nfibs (if (and bvars (member seq-arg fiber-tab-vars :test #'eq))
                                     (append bvars fiber-vars)
                                     fiber-vars))
                          (npts (if (and bvars (valid-fiber-expr-p seq-arg fiber-vars fiber-tab-vars))
                                    (append bvars point-vars)
                                    point-vars)))
                     (and (every (lambda (a)
                                   (if (eq a lam-arg)
                                       (fault-free-fiber-term-p a rank nfibs fiber-tab-vars npts)
                                       (fault-free-fiber-term-p a rank fiber-vars fiber-tab-vars point-vars)))
                                 args))))
                  ((member nm '(+ - * < = length tuple left right both either not_b min_by call)
                           :test #'eq)
                   (every (lambda (a) (fault-free-fiber-term-p a rank fiber-vars fiber-tab-vars point-vars))
                          args))
                  (t nil))))))

(defun collect-inner-bound-vars (tm)
  (let ((acc '()))
    (labels ((walk (node)
               (case (term-kind node)
                 (:lam (dolist (v (term-head node)) (pushnew v acc :test #'eq))
                       (walk (term-body node)))
                 (:app (mapc #'walk (term-args node))))))
      (walk tm))
    acc))

(defun hoist-shared-fiber-subterms (tm rank fiber-vars &optional fiber-tab-vars)
  "General pure-FP CBV-LET CSE pass hoisting shared fault-free sub-DAGs in bottom-up order."
  (let ((cur (beta-reduce-trivial-lets tm))
        (fvars (copy-list fiber-vars))
        (fib-tp (and fiber-vars (term-type (first fiber-vars))))
        (bindings '()))
    (dotimes (step 16 (beta-reduce-trivial-lets (plets (nreverse bindings) cur)))
      (let ((inner-bound (collect-inner-bound-vars cur))
            (counts (make-hash-table :test 'eq))
            (best nil)
            (best-nodes most-positive-fixnum))
        (labels ((tally (node in-lam)
                   (when (eq :app (term-kind node))
                     (let* ((op (term-head node))
                            (args (term-args node))
                            (is-let (and (eq 'call (op-name op))
                                         (= 2 (length args))
                                         (eq :lam (term-kind (first args))))))
                       (unless is-let
                         (incf (gethash node counts 0) (if in-lam 2 1)))
                       (dolist (a args)
                         (if (eq :lam (term-kind a))
                             (tally (term-body a) t)
                             (tally a in-lam)))))))
          (tally cur nil))
        (maphash (lambda (sub cnt)
                   (when (>= cnt 2)
                     (let ((nsz (term-ast-node-count sub)))
                       (when (and (>= nsz 4)
                                  (< nsz best-nodes)
                                  (null (intersection (term-variables sub) inner-bound :test #'eq))
                                  (every (lambda (fv) (not (binder-shadows-sym-p cur (term-head fv))))
                                         (term-variables sub))
                                  (fault-free-fiber-term-p sub rank fvars fiber-tab-vars))
                         (setf best sub best-nodes nsz)))))
                 counts)
        (unless best (return (beta-reduce-trivial-lets (plets (nreverse bindings) cur))))
        (let ((cv (var (intern (format nil "%CSE~d" step) '#:lisploop2) (term-type best))))
          (when (and fib-tp (equal (term-type best) fib-tp))
            (push cv fvars))
          (push (cons cv best) bindings)
          (setf cur (beta-reduce-trivial-lets (substitute-term cur (list (cons best cv))))))))))

;;; --- 3. Rank-d Container Inspection, Boundary Vacuum & Uniform Fiber Geometry ---

(defun container-rank-and-elem (tp)
  "Return (VALUES RANK ELEM-TP) for rectangular sequence types (:SEQ ... ?E) of any rank d >= 1."
  (when (seq-type-p tp)
    (let ((rank 0) (cur tp))
      (loop while (seq-type-p cur) do (incf rank) (setf cur (second cur)))
      (when (eq-type-p cur)
        (values rank cur)))))

(defun container-dims (rank c &optional (max-1d 128) (max-nd 48))
  "Return simple-vector #(L_0 ... L_{rank-1}) when C is a valid non-empty rectangular rank-d container."
  (labels ((dims (x r lim)
             (when (and (simple-vector-p x) (<= 1 (length x) lim))
               (if (= r 1)
                   (list (length x))
                   (let ((d0 (dims (svref x 0) (1- r) lim)))
                     (when (and d0 (every (lambda (sub) (equal (dims sub (1- r) lim) d0)) x))
                       (cons (length x) d0)))))))
    (let ((ds (dims c rank (if (= rank 1) max-1d max-nd))))
      (and ds (coerce ds 'simple-vector)))))

(defun valid-rank-container-p (rank c) (not (null (container-dims rank c))))

(defun same-container-dims-p (rank a b)
  (let ((da (container-dims rank a)))
    (and da (equalp da (container-dims rank b)))))

(defun visit-container-cells (rank c fn)
  (if (= rank 1)
      (loop for v across c do (funcall fn v))
      (loop for sub across c do (visit-container-cells (1- rank) sub fn))))

(defun visit-container-boundary (rank c fn)
  (let ((n (length c)))
    (when (plusp n)
      (if (= rank 1)
          (progn (funcall fn (svref c 0))
                 (when (> n 1) (funcall fn (svref c (1- n)))))
          (dotimes (i n)
            (if (or (zerop i) (= i (1- n)))
                (visit-container-cells (1- rank) (svref c i) fn)
                (visit-container-boundary (1- rank) (svref c i) fn)))))))

(defun modal-tie-wins-p (v ord best-val best-ord)
  (cond ((and (integerp v) (integerp best-val)) (< v best-val))
        ((and (typep v 'boolean) (typep best-val 'boolean)) (and (null v) (eq best-val t)))
        (t (< ord best-ord))))

(defun tally-modal-cell (visit-fn)
  "Overflow-free modal element breaking ties lexicographically by (< VAL BEST) on ordered/boolean
elements and earliest first-seen raster order otherwise (matching PURE-MODAL-BG-EXPR)."
  (let ((buckets (make-hash-table :test 'eql))
        (entries '())
        (seen-idx 0))
    (funcall visit-fn
             (lambda (v)
               (let* ((h (cell-hash v))
                      (hit (find-if (lambda (ent) (cell= (first ent) v)) (gethash h buckets))))
                 (if hit
                     (incf (second hit))
                     (let ((ent (list v 1 (prog1 seen-idx (incf seen-idx)))))
                       (push ent (gethash h buckets))
                       (push ent entries))))))
    (let ((best-val *none*) (best-cnt 0) (best-ord most-positive-fixnum))
      (dolist (ent entries best-val)
        (let ((val (first ent)) (cnt (second ent)) (ord (third ent)))
          (when (or (> cnt best-cnt)
                    (and (= cnt best-cnt) (modal-tie-wins-p val ord best-val best-ord)))
            (setf best-val val best-cnt cnt best-ord ord)))))))

(defun modal-container-cell (rank c)
  (tally-modal-cell (lambda (see) (visit-container-cells rank c see))))

(defun shared-column-vacuum (rank xcol)
  "Detect an invariant cross-row boundary vacuum element when foreground objects overflow 50%
of one or more rows, falling back to NIL (dynamic per-input modal background) otherwise."
  (when (and (plusp (length xcol))
             (every (lambda (c) (valid-rank-container-p rank c)) xcol))
    (let* ((row-modals (loop for c across xcol collect (modal-container-cell rank c)))
           (all-same-modal (every (lambda (v) (cell= v (first row-modals))) (rest row-modals)))
           (vb (tally-modal-cell
                (lambda (see)
                  (loop for c across xcol do (visit-container-boundary rank c see)))))
           (any-nonfull nil))
      (when (and (not (status-p vb))
                 (or (not all-same-modal)
                     (and (= rank 1) (cell= vb (first row-modals))))
                 (loop for c across xcol
                       always (let ((tot 0) (hits 0) (bhits 0))
                                (visit-container-cells rank c
                                  (lambda (v) (incf tot) (when (cell= v vb) (incf hits))))
                                (visit-container-boundary rank c
                                  (lambda (v) (when (cell= v vb) (incf bhits))))
                                (when (< hits tot) (setf any-nonfull t))
                                (and (plusp tot) (plusp bhits) (>= (* 10 hits) tot))))
                 any-nonfull)
        (values t vb)))))

(defun nd-read-cell (c coord &optional (axis 0))
  (let ((sub (svref c (svref coord axis))))
    (if (= axis (1- (length coord))) sub (nd-read-cell sub coord (1+ axis)))))

(defun nd-write-cell (c coord val &optional (axis 0))
  (if (= axis (1- (length coord)))
      (setf (svref c (svref coord axis)) val)
      (nd-write-cell (svref c (svref coord axis)) coord val (1+ axis))))

(defun nd-blank-canvas (dims bg &optional (axis 0))
  (let ((len (svref dims axis)))
    (if (= axis (1- (length dims)))
        (make-array len :initial-element bg)
        (coerce (loop repeat len collect (nd-blank-canvas dims bg (1+ axis))) 'simple-vector))))

(defun nd-clone-canvas (rank c)
  (if (= rank 1)
      (copy-seq c)
      (map 'simple-vector (lambda (sub) (nd-clone-canvas (1- rank) sub)) c)))

(defun fiber-bounds (fib)
  "Return (VALUES LO-VEC HI-VEC SPAN-VEC) across all axes of uniform rank-d fiber FIB."
  (let* ((c0 (first (svref fib 0)))
         (d (length c0))
         (lo (copy-seq c0))
         (hi (copy-seq c0)))
    (loop for pt across fib for c = (first pt) do
      (dotimes (a d)
        (let ((v (svref c a)))
          (when (< v (svref lo a)) (setf (svref lo a) v))
          (when (> v (svref hi a)) (setf (svref hi a) v)))))
    (values lo hi (map 'simple-vector (lambda (l h) (1+ (- h l))) lo hi))))

(defun nd-crop-fiber (c fib)
  (multiple-value-bind (lo hi) (fiber-bounds fib)
    (labels ((crop (x axis)
               (let ((sl (subseq x (svref lo axis) (1+ (svref hi axis)))))
                 (if (= axis (1- (length lo)))
                     sl
                     (map 'simple-vector (lambda (sub) (crop sub (1+ axis))) sl)))))
      (crop c 0))))

(defun fiber-box-gap (a b)
  (multiple-value-bind (alo ahi) (fiber-bounds a)
    (multiple-value-bind (blo bhi) (fiber-bounds b)
      (loop for a0 across alo for a1 across ahi for b0 across blo for b1 across bhi
            sum (cond ((< a1 b0) (- b0 a1))
                      ((< b1 a0) (- a0 b1))
                      (t 0))))))

(defun build-rank-fiber-space (rank fibs &key (include-val t) (include-pos nil))
  "Construct 1-WL relational space over uniform rank-d FIBS for FIND-SPACE-MAP."
  (let* ((n (length fibs))
         (sp (make-space n :name :fib))
         (vals (map 'simple-vector (lambda (f) (second (svref f 0))) fibs))
         (masses (map 'simple-vector #'length fibs))
         (los (make-array n)) (his (make-array n)) (spans (make-array n)) (footprints (make-array n)))
    (dotimes (i n)
      (let ((f (svref fibs i)))
        (multiple-value-bind (lo hi spn) (fiber-bounds f)
          (setf (svref los i) lo (svref his i) hi (svref spans i) spn
                (svref footprints i)
                (map 'simple-vector (lambda (pt) (map 'simple-vector #'- (first pt) lo)) f)))))
    (let ((init (append (if include-val (list vals) '())
                        (if include-pos
                            (loop for a below rank
                                  collect (map 'simple-vector (lambda (v) (svref v a)) los))
                            '())
                        (list footprints masses)
                        (loop for a below rank
                              collect (map 'simple-vector (lambda (v) (svref v a)) spans)))))
      (flet ((mk-rel (pred)
               (let ((srcs '()) (dsts '()))
                 (dotimes (i n (cons (coerce (nreverse srcs) 'simple-vector)
                                     (coerce (nreverse dsts) 'simple-vector)))
                   (dotimes (j n)
                     (when (and (/= i j) (funcall pred i j))
                       (push i srcs) (push j dsts)))))))
        (values sp init
                (append
                 (when (>= rank 2)
                   (loop for a below rank
                         collect (mk-rel (lambda (i j)
                                           (and (<= (svref (svref los i) a) (svref (svref his j) a))
                                                (<= (svref (svref los j) a) (svref (svref his i) a)))))))
                 (list (mk-rel (lambda (i j) (= 1 (fiber-box-gap (svref fibs i) (svref fibs j)))))
                       (mk-rel (lambda (i j) (> (svref masses i) (svref masses j))))
                       (mk-rel (lambda (i j) (cell= (svref footprints i) (svref footprints j)))))))))))

;;; --- 4. Unified Pure-FP Quotient & Combinator Term Builders (Zero 1D/2D Type Split) ---

(defun bool-and-tm (a b) (app 'if a b (false)))
(defun bool-or-tm (a b) (app 'if a (true) b))
(defun bool-not-tm (a) (app 'if a (false) (true)))
(defun int-le-tm (a b) (app '< a (app '+ b (const 1 :int))))
(defun int-abs-diff-tm (a b) (app 'if (app '< a b) (app '- b a) (app '- a b)))

(defun point-type-for (elem-tp) (list :tuple '(:seq :int) elem-tp))
(defun fiber-type-for (elem-tp) (seq-of (point-type-for elem-tp)))

(defun coord-vec-tm (coord-tms)
  "Construct dynamic (:SEQ :INT) coordinate vector [E_0, ..., E_{d-1}] via SET_AT over (SEQ 0 ... 0)."
  (let ((acc (const (make-array (length coord-tms) :initial-element 0) '(:seq :int))))
    (loop for e in coord-tms for axis from 0
          do (setf acc (app 'set_at acc (const axis :int) e)))
    acc))

(defun pt-axis-tm (pt-tm axis)
  (app 'at (app 'left pt-tm) (const axis :int)))

(defun pure-fiber-val-tm (q-tm)
  (app 'right (app 'at q-tm (const 0 :int))))

(defun pure-max-axis-len-tm (xvar axis)
  "Total, ragged-safe extent of container XVAR along AXIS >= 0 via nested max-length FOLD."
  (if (zerop axis)
      (app 'length xvar)
      (let* ((mv (var (intern (format nil "%MX~d" axis) '#:lisploop2) :int))
             (sv (var (intern (format nil "%MS~d" axis) '#:lisploop2) (second (term-type xvar))))
             (lv (var (intern (format nil "%ML~d" axis) '#:lisploop2) :int))
             (sub-len (pure-max-axis-len-tm sv (1- axis))))
        (app 'fold (const 0 :int)
             (lam (list mv sv)
                  (let-bind-if-reused lv sub-len
                    (app 'if (app '< mv lv) lv mv)))
             xvar))))

(defun pure-indexed-points-expr (rank xvar)
  "Lift rank-d container XVAR (for any d >= 1) to flat (:SEQ (:TUPLE (:SEQ :INT) ?A)) in raster order."
  (if (= rank 1)
      (let ((iv (var '%li :int)))
        (app 'tabulate (app 'length xvar)
             (lam (list iv) (app 'tuple (coord-vec-tm (list iv)) (app 'at xvar iv)))))
      (let* ((dvs (loop for a from 1 below rank
                        collect (var (intern (format nil "%LD~d" a) '#:lisploop2) :int)))
             (svs (if (= rank 2)
                      (list (first dvs))
                      (append (loop for a below (- rank 2)
                                    collect (var (intern (format nil "%LS~d" a) '#:lisploop2) :int))
                              (list (car (last dvs))))))
             (stride-binds (when (> rank 2)
                             (loop for a downfrom (- rank 3) to 0
                                   collect (cons (nth a svs)
                                                 (app '* (nth a dvs) (nth (1+ a) svs))))))
             (tot-tm (app '* (app 'length xvar) (first svs)))
             (kv (var '%lk :int))
             (cvs (loop for a below rank
                        collect (var (intern (format nil "%LC~d" a) '#:lisploop2) :int)))
             (rvs (loop for a below (- rank 2)
                        collect (var (intern (format nil "%LRM~d" a) '#:lisploop2) :int)))
             (cell-tm (reduce (lambda (ctm cv) (app 'at ctm cv)) cvs :initial-value xvar))
             (inner-binds '()))
        (loop for a below (1- rank)
              for num = (if (zerop a) kv (nth (1- a) rvs))
              for stride = (nth a svs) do
                (push (cons (nth a cvs) (app '/ num stride)) inner-binds)
                (if (= a (- rank 2))
                    (push (cons (nth (1+ a) cvs) (app 'mod num stride)) inner-binds)
                    (push (cons (nth a rvs) (app 'mod num stride)) inner-binds)))
        (plets (append (loop for a from 1 below rank for dv in dvs
                             collect (cons dv (pure-max-axis-len-tm xvar a)))
                       (nreverse stride-binds))
               (app 'tabulate tot-tm
                    (lam (list kv)
                         (plets (nreverse inner-binds)
                                (app 'tuple (coord-vec-tm cvs) cell-tm))))))))

(defun pure-modal-bg-expr (pts-var elem-tp)
  "Overflow-free modal background via GROUP_BY value grouping + 2-key lexicographic FOLD."
  (let* ((pt-tp (second (term-type pts-var)))
         (cls-tp (term-type pts-var))
         (vc-var (var '%lvc (seq-of cls-tp)))
         (pa (var '%lba pt-tp))
         (vc-expr (app 'group_by pts-var (lam (list pa) (app 'right pa))))
         (bestv (var '%lmb cls-tp)) (cv (var '%lmc cls-tp))
         (tie-tm (cond ((type-satisfies-sort-p elem-tp :ord)
                        (app 'if (app '< (pure-fiber-val-tm cv) (pure-fiber-val-tm bestv)) cv bestv))
                       ((eq elem-tp :bool)
                        (app 'if (pure-fiber-val-tm cv) bestv cv))
                       (t bestv))))
    (plet vc-var vc-expr
          (pure-fiber-val-tm
           (app 'fold (app 'at vc-var (const 0 :int))
                (lam (list bestv cv)
                     (app 'if (app '< (app 'length bestv) (app 'length cv))
                          cv
                          (app 'if (app '< (app 'length cv) (app 'length bestv))
                               bestv
                               tie-tm)))
                vc-var)))))

(defun pure-incidence-rel-lam (rank topo pt-tp)
  "Local incidence relation over uniform (:TUPLE (:SEQ :INT) ?A) points for any RANK."
  (let ((pa (var '%qa pt-tp)) (pb (var '%qb pt-tp)))
    (if (= topo 3)
        (lam (list pa pb) (app '= (app 'right pa) (app 'right pb)))
        (let* ((dvars (loop for a below rank
                            collect (var (intern (format nil "%QD~d" a) '#:lisploop2) :int)))
               (sq-terms (mapcar (lambda (dv) (app '* dv dv)) dvars))
               (d2 (reduce (lambda (x y) (app '+ x y)) sq-terms))
               (test (if (zerop topo)
                         (app '= d2 (const 1 :int))
                         (app '< d2 (const (1+ rank) :int))))
               (adj (plets (loop for a below rank for dv in dvars
                                 collect (cons dv (app '- (pt-axis-tm pa a) (pt-axis-tm pb a))))
                           test)))
          (lam (list pa pb)
               (if (= topo 2) adj (app 'if (app '= (app 'right pa) (app 'right pb)) adj (false))))))))

(defun pure-quotient-expr (topo pt-tp pts-tm)
  "Honestly metered O(N) GROUP_BY / LOCAL_QUOTIENT decomposition over uniform (:TUPLE (:SEQ :INT) ?A) points."
  (let ((pa (var '%qa pt-tp)) (pb (var '%qb pt-tp)))
    (case topo
      (3 (app 'group_by pts-tm (lam (list pa) (app 'right pa))))
      (0 (app 'local_quotient pts-tm (lam (list pa) (app 'left pa)) (false)
              (lam (list pa pb) (app '= (app 'right pa) (app 'right pb)))))
      (1 (app 'local_quotient pts-tm (lam (list pa) (app 'left pa)) (true)
              (lam (list pa pb) (app '= (app 'right pa) (app 'right pb)))))
      (2 (app 'local_quotient pts-tm (lam (list pa) (app 'left pa)) (true)
              (lam (list pa pb) (true))))
      (t (error "Unknown lens topology ~s" topo)))))

(defun wrap-pure-quotient-spine (rank spec-pair elem-tp xvar qtab-var bg-var outer-body)
  "Wrap OUTER-BODY in CBV LET bindings computing uniform indexed points, vacuum BG, and Q."
  (let* ((topo (first spec-pair))
         (include-bg (= 1 (second spec-pair)))
         (fixed-bg-cell (cddr spec-pair))
         (pts-tp (fiber-type-for elem-tp))
         (pt-tp (second pts-tp))
         (pts-var (var '%lpts pts-tp))
         (pts-expr (pure-indexed-points-expr rank xvar))
         (ptv (var '%lfpt pt-tp))
         (use-pts (if include-bg
                      pts-var
                      (app 'filter (lam (list ptv) (bool-not-tm (app '= (app 'right ptv) bg-var)))
                           pts-var)))
         (q-expr (pure-quotient-expr topo pt-tp use-pts))
         (bg-expr (if fixed-bg-cell
                      (const (car fixed-bg-cell) elem-tp)
                      (pure-modal-bg-expr pts-var elem-tp)))
         (with-q (let-bind-if-reused qtab-var q-expr outer-body))
         (with-bg (let-bind-if-reused bg-var bg-expr with-q)))
    (let-bind-if-reused pts-var pts-expr with-bg)))

(defun eval-pure-point-bases (rank xvar xcol elem-tp fixed-bg-p fixed-bg ledger)
  "Evaluate indexed points, vacuum BG, and foreground points once per leaf in the metered VM."
  (let* ((n (length xcol))
         (x-in-var (var '%lx (term-type xvar)))
         (pts-tp (fiber-type-for elem-tp))
         (pt-tp (second pts-tp))
         (pts-var (var '%lpts pts-tp))
         (bg-var (var '%lbg elem-tp))
         (ptv (var '%lfpt pt-tp))
         (pts-fn (ensure-compiled-term-fn (pure-indexed-points-expr rank x-in-var) '(%lx)))
         (bg-fn (and (not fixed-bg-p)
                     (ensure-compiled-term-fn (pure-modal-bg-expr pts-var elem-tp) '(%lpts))))
         (fg-fn (ensure-compiled-term-fn
                 (app 'filter (lam (list ptv) (bool-not-tm (app '= (app 'right ptv) bg-var))) pts-var)
                 '(%lpts %lbg)))
         (row-pts '()) (row-fg '()) (row-bgs '()))
    (dotimes (r n (list (nreverse row-pts) (nreverse row-fg) (nreverse row-bgs)))
      (let* ((xin (svref xcol r))
             (dims (container-dims rank xin)))
        (unless dims (return-from eval-pure-point-bases nil))
        (let ((area (reduce #'* dims)))
          (when (and (not fixed-bg-p) (> area 1024))
            (charge ledger :dependency area)
            (return-from eval-pure-point-bases nil))
          (multiple-value-bind (pts w1) (run-compiled-term pts-fn (list xin) :fuel 600000)
            (charge ledger :dependency (max 1 w1))
            (when (status-p pts) (return-from eval-pure-point-bases nil))
            (let ((bg (if fixed-bg-p
                          fixed-bg
                          (multiple-value-bind (bv w2)
                              (run-compiled-term bg-fn (list pts) :fuel 800000)
                            (charge ledger :dependency (max 1 w2))
                            (when (status-p bv) (return-from eval-pure-point-bases nil))
                            bv))))
              (multiple-value-bind (fg w3)
                  (run-compiled-term fg-fn (list pts bg) :fuel 600000)
                (charge ledger :dependency (max 1 w3))
                (when (or (status-p fg) (> (length fg) 1024))
                  (return-from eval-pure-point-bases nil))
                (push pts row-pts)
                (push fg row-fg)
                (push bg row-bgs)))))))))

(defun eval-pure-quotient-rows (rank xvar xcol elem-tp topo include-bg fixed-bg-p fixed-bg ledger
                                &optional pre-bases)
  "Evaluate the actual pure-FP quotient terms directly in the metered VM (zero host BFS mirrors)."
  (let ((bases (or pre-bases
                   (eval-pure-point-bases rank xvar xcol elem-tp fixed-bg-p fixed-bg ledger))))
    (unless bases (return-from eval-pure-quotient-rows (values nil nil)))
    (destructuring-bind (row-pts row-fg row-bgs) bases
      (let* ((pts-tp (fiber-type-for elem-tp))
             (pt-tp (second pts-tp))
             (u-var (var '%lupts pts-tp))
             (q-fn (ensure-compiled-term-fn
                    (pure-quotient-expr topo pt-tp u-var)
                    '(%lupts)))
             (max-pts 1024)
             (src-pts (if include-bg row-pts row-fg))
             (row-fibs '()))
        (dolist (upts src-pts (values (nreverse row-fibs) row-bgs))
          (unless (<= 0 (length upts) max-pts)
            (return-from eval-pure-quotient-rows (values nil nil)))
          (multiple-value-bind (fibs w4)
              (run-compiled-term q-fn (list upts) :fuel 900000)
            (charge ledger :dependency (max 1 w4))
            (when (status-p fibs)
              (return-from eval-pure-quotient-rows (values nil nil)))
            (push fibs row-fibs)))))))

(defun fiber-axis-bounds-tm (q-tm axis)
  "Return (LIST LO-TM HI-TM SPAN-TM) along AXIS using raster order on axis 0 and Stage-0 ARG_MIN_OR on inner axes."
  (let* ((pt-tp (second (term-type q-tm)))
         (p0 (app 'at q-tm (const 0 :int)))
         (lo (if (zerop axis)
                 (pt-axis-tm p0 0)
                 (let ((pv (var (intern (format nil "%FLO~d" axis) '#:lisploop2) pt-tp)))
                   (pt-axis-tm (app 'arg_min_or (lam (list pv) (pt-axis-tm pv axis)) p0 q-tm) axis))))
         (hi (if (zerop axis)
                 (pt-axis-tm (app 'at q-tm (app '- (app 'length q-tm) (const 1 :int))) 0)
                 (let ((pv (var (intern (format nil "%FHI~d" axis) '#:lisploop2) pt-tp)))
                   (pt-axis-tm (app 'arg_min_or
                                    (lam (list pv) (app '- (const 0 :int) (pt-axis-tm pv axis)))
                                    p0 q-tm)
                               axis))))
         (sp (app '+ (app '- hi lo) (const 1 :int))))
    (list lo hi sp)))

(defun fiber-all-bounds-list (rank q-tm)
  "Return list of (LO_a HI_a SPAN_a) triples across axes 0 .. RANK-1."
  (loop for a below rank collect (fiber-axis-bounds-tm q-tm a)))

(defun fiber-all-edge-terms (rank q-tm)
  "Flat list (LO_0 HI_0 ... LO_{rank-1} HI_{rank-1}) of 2*RANK edge bound terms."
  (loop for (lo hi) in (fiber-all-bounds-list rank q-tm) append (list lo hi)))

(defun pure-interval-gap-tm (alo ahi blo bhi)
  (app 'if (app '< ahi blo) (app '- blo ahi)
       (app 'if (app '< bhi alo) (app '- alo bhi) (const 0 :int))))

(defun pure-edges-box-gap-tm (rank a-edges b-edges)
  (reduce (lambda (x y) (app '+ x y))
          (loop for axis below rank
                for i = (* 2 axis)
                collect (pure-interval-gap-tm (nth i a-edges) (nth (1+ i) a-edges)
                                              (nth i b-edges) (nth (1+ i) b-edges)))))

(defun pure-fiber-box-gap-tm (rank a-tm b-tm)
  (pure-edges-box-gap-tm rank (fiber-all-edge-terms rank a-tm) (fiber-all-edge-terms rank b-tm)))

(defun pure-edges-closeness-tm (rank a-edges b-edges)
  (app '+ (app '* (const 64 :int) (pure-edges-box-gap-tm rank a-edges b-edges))
       (reduce (lambda (x y) (app '+ x y))
               (mapcar #'int-abs-diff-tm a-edges b-edges))))

(defun pure-count-siblings-tm (qtab-var b-var pred-body)
  (app 'count_where (lam (list b-var) pred-body) qtab-var))

(defun pure-axis-len-tm (xvar sample-pt-tm axis)
  (let ((cur xvar))
    (dotimes (a axis (app 'length cur))
      (setf cur (app 'at cur (pt-axis-tm sample-pt-tm a))))))

(defun pure-ray-clearance-tm (rank q-var xvar bg-var axis sign)
  "Rank-d free-flight clearance along (AXIS, SIGN in {+1, -1}) using short-circuiting FOLD + COUNT_WHERE."
  (let* ((pt-tp (second (term-type q-var)))
         (iv (var '%ri :int)) (accv (var '%racc :int))
         (kv (var '%rk :int)) (sd (var '%rsd :int)) (nav (var '%rna :int))
         (limv (var '%rlim :int)) (qlov (var '%rqlo :int)) (qhiv (var '%rqhi :int))
         (pv (var '%rp pt-tp)) (uv (var '%ru pt-tp))
         (ax-bounds (fiber-axis-bounds-tm q-var axis))
         (lim-expr (pure-axis-len-tm xvar (app 'at q-var (const 0 :int)) axis))
         (na-expr (if (= sign 1)
                      (app '+ (pt-axis-tm pv axis) sd)
                      (app '- (pt-axis-tm pv axis) sd)))
         (same-pt (reduce #'bool-and-tm
                          (loop for a below rank
                                collect (app '= (pt-axis-tm uv a)
                                             (if (= a axis) nav (pt-axis-tm pv a))))))
         (in-box (bool-and-tm (int-le-tm qlov nav) (int-le-tm nav qhiv)))
         (in-q (bool-and-tm in-box
                            (app '< (const 0 :int) (app 'count_where (lam (list uv) same-pt) q-var))))
         (cell-ok (labels ((chk (a ctm)
                             (let ((idx (if (= a axis) nav (pt-axis-tm pv a))))
                               (bool-and-tm (app '< (const -1 :int) idx)
                                (bool-and-tm (app '< idx (app 'length ctm))
                                             (if (= a (1- rank))
                                                 (bool-or-tm (app '= (app 'at ctm idx) bg-var) in-q)
                                                 (chk (1+ a) (app 'at ctm idx))))))))
                    (chk 0 xvar)))
         (clear-p (plet nav na-expr cell-ok))
         (blocked-p (app '< (app 'count_where (lam (list pv) clear-p) q-var) (app 'length q-var)))
         (free-tm (plets (list (cons limv lim-expr)
                               (cons qlov (first ax-bounds))
                               (cons qhiv (second ax-bounds)))
                         (app 'fold limv
                              (lam (list accv kv)
                                   (app 'if (app '< kv accv)
                                        (app 'if (plet sd (app '+ kv (const 1 :int)) blocked-p) kv accv)
                                        accv))
                              (app 'tabulate limv (lam (list iv) iv))))))
    (if (= sign 1) free-tm (app '- (const 0 :int) free-tm))))

(defun pure-partner-pred-tm (rank q-tm b-tm bg-var kind q-edges)
  "Domain-blind relational partner predicate; short-circuits value/mass checks before computing B-TM bounds."
  (let ((same-v (app '= (pure-fiber-val-tm b-tm) (pure-fiber-val-tm q-tm)))
        (diff-v (bool-not-tm (app '= (pure-fiber-val-tm b-tm) (pure-fiber-val-tm q-tm))))
        (bevs (loop for k below (* 2 rank) collect (var (intern (format nil "%PPB~d" k) '#:lisploop2) :int))))
    (flet ((with-b-edges (body)
             (plets (mapcar #'cons bevs (fiber-all-edge-terms rank b-tm)) body)))
      (cond
        ((eq kind :enclose-diff)
         (let ((fg-b (if bg-var (bool-not-tm (app '= (pure-fiber-val-tm b-tm) bg-var)) (true)))
               (inside (reduce #'bool-and-tm
                               (loop for a below rank for i = (* 2 a)
                                     collect (bool-and-tm (app '< (nth i bevs) (nth i q-edges))
                                                          (app '< (nth (1+ i) q-edges) (nth (1+ i) bevs)))))))
           (bool-and-tm fg-b (bool-and-tm diff-v (with-b-edges inside)))))
        ((eq kind :touch-diff)
         (bool-and-tm diff-v
                      (with-b-edges
                        (app '= (pure-edges-box-gap-tm rank q-edges bevs) (const 1 :int)))))
        ((eq kind :same-val-larger)
         (bool-and-tm same-v (app '< (app 'length q-tm) (app 'length b-tm))))
        ((eq kind :same-val) same-v)
        ((eq kind :same-span)
         (with-b-edges
           (reduce #'bool-and-tm
                   (loop for a below rank for i = (* 2 a)
                         for qsp = (app '- (nth (1+ i) q-edges) (nth i q-edges))
                         for bsp = (app '- (nth (1+ i) bevs) (nth i bevs))
                         collect (app '= bsp qsp)))))
        ((eq kind :diff-larger)
         (bool-and-tm diff-v (app '< (app 'length q-tm) (app 'length b-tm))))
        ((eq kind :any-near) (true))
        ((and (consp kind) (eq :band (first kind)))
         (let* ((axis (second kind)) (same-p (third kind)) (i (* 2 axis)))
           (bool-and-tm (if same-p same-v diff-v)
                        (with-b-edges
                          (bool-and-tm (int-le-tm (nth i q-edges) (nth (1+ i) bevs))
                                       (int-le-tm (nth i bevs) (nth (1+ i) q-edges)))))))
        (t (error "Unknown partner join kind ~s" kind))))))

(defun pure-partner-selector-tm (rank q-var qtab-var bg-var kind)
  "Nearest sibling selector via Stage-0 FILTER + ARG_MIN_OR (faults when empty so TRY catches misses)."
  (let* ((fib-tp (term-type q-var))
         (bv (var '%pb fib-tp)) (cv (var '%pc fib-tp))
         (cands-v (var '%pcands (seq-of fib-tp)))
         (q-edges (fiber-all-edge-terms rank q-var))
         (qevs (loop for k below (* 2 rank) collect (var (intern (format nil "%PQE~d" k) '#:lisploop2) :int)))
         (cevs (loop for k below (* 2 rank) collect (var (intern (format nil "%PCE~d" k) '#:lisploop2) :int)))
         (pred-lam (lam (list bv)
                        (app 'if (app '= bv q-var) (false)
                             (pure-partner-pred-tm rank q-var bv bg-var kind qevs))))
         (dist-lam (lam (list cv)
                        (plets (mapcar #'cons cevs (fiber-all-edge-terms rank cv))
                               (pure-edges-closeness-tm rank qevs cevs)))))
    (plets (append (mapcar #'cons qevs q-edges)
                   (list (cons cands-v (app 'filter pred-lam qtab-var))))
           (app 'arg_min_or dist-lam (app 'at cands-v (const 0 :int)) cands-v))))

;;; --- 5. Five Backward Determinizers Over VM-Evaluated Quotient Fibers ---

(defun make-lens-spec-pair (topo include-bg fixed-bg-p fixed-bg)
  (list* topo (if include-bg 1 0) (if fixed-bg-p (list fixed-bg) nil)))

(defun determinize-crop-lens (rank xcol target topo row-fibs row-bgs fixed-bg-p fixed-bg)
  (let ((n (length xcol)) (counts (make-array (length xcol)))
        (wanted '()) (any-proper nil))
    (loop for r below n for xin across xcol for yout across target
          for fibs in row-fibs do
      (unless (and (valid-rank-container-p rank yout) (<= 1 (length fibs) 256))
        (return-from determinize-crop-lens nil))
      (let ((hit nil))
        (loop for f across fibs for m = (cell= yout (nd-crop-fiber xin f)) do
          (when m (setf hit t)) (push (and m t) wanted))
        (unless hit (return-from determinize-crop-lens nil))
        (when (or (> (length fibs) 1) (not (same-container-dims-p rank xin yout)))
          (setf any-proper t))
        (setf (svref counts r) (length fibs))))
    (when any-proper
      (list :crop rank (make-lens-spec-pair topo nil fixed-bg-p fixed-bg)
            counts row-fibs row-bgs (coerce (nreverse wanted) 'simple-vector) :bool))))

(defun determinize-paint-lens (rank xvar xcol target topo include-bg elem-tp
                               row-fibs row-bgs ledger fixed-bg-p fixed-bg)
  (let ((n (length xcol)) (counts (make-array (length xcol)))
        (wanted '()) (any-changed nil) (any-multi nil)
        (out-fibs (and (not include-bg)
                       (every (lambda (x y) (same-container-dims-p rank x y)) xcol target)
                       (eval-pure-quotient-rows rank xvar target elem-tp topo nil
                                                fixed-bg-p fixed-bg ledger))))
    (loop for r below n for xin across xcol for yout across target
          for fin in row-fibs for bg in row-bgs
          for fout = (and out-fibs (nth r out-fibs)) do
      (unless (and (same-container-dims-p rank xin yout) (<= 1 (length fin) 128))
        (return-from determinize-paint-lens nil))
      (unless (cell= xin yout) (setf any-changed t))
      (when (>= (length fin) 2) (setf any-multi t))
      (let ((painted (nd-clone-canvas rank xin)) (tvals '()))
        (loop for f across fin
              for v = (nd-read-cell yout (first (svref f 0))) do
                (unless (every (lambda (pt) (cell= (nd-read-cell yout (first pt)) v)) f)
                  (return-from determinize-paint-lens nil))
                (push v tvals)
                (loop for pt across f do (nd-write-cell painted (first pt) v)))
        (unless (cell= painted yout) (return-from determinize-paint-lens nil))
        (when (and (not include-bg) fout (cell= bg (modal-container-cell rank yout))
                   (= (length fin) (length fout)) (<= (length fin) 64))
          (multiple-value-bind (sp-in i-in r-in)
              (build-rank-fiber-space rank fin :include-val nil :include-pos t)
            (multiple-value-bind (sp-out i-out r-out)
                (build-rank-fiber-space rank fout :include-val nil :include-pos t)
              (unless (eq :isomorphic
                          (getf (find-space-map sp-in sp-out i-in i-out r-in r-out
                                                :mode :isomorphism :max-backtracks 256
                                                :ledger ledger)
                                :status))
                (return-from determinize-paint-lens nil)))))
        (setf (svref counts r) (length fin))
        (dolist (tv (nreverse tvals)) (push tv wanted))))
    (when (and any-changed (or any-multi (>= n 3)))
      (list :paint rank (make-lens-spec-pair topo include-bg fixed-bg-p fixed-bg)
            counts row-fibs row-bgs (coerce (nreverse wanted) 'simple-vector) elem-tp))))

(defun determinize-keep-lens (rank xcol target topo row-fibs row-bgs ledger fixed-bg-p fixed-bg)
  (declare (ignore ledger))
  (let ((n (length xcol)) (counts (make-array (length xcol)))
        (wanted '()) (any-dropped nil))
    (loop for r below n for xin across xcol for yout across target
          for fin in row-fibs for bg in row-bgs do
      (unless (and (same-container-dims-p rank xin yout) (<= 2 (length fin) 256))
        (return-from determinize-keep-lens nil))
      (let ((kept '()) (flags '()) (painted (nd-blank-canvas (container-dims rank xin) bg)))
        (loop for f across fin
              for intact = (every (lambda (pt) (cell= (nd-read-cell yout (first pt)) (second pt))) f)
              do (push intact flags)
                 (when intact
                   (push f kept)
                   (loop for pt across f do (nd-write-cell painted (first pt) (second pt)))))
        (unless (and kept (cell= painted yout)) (return-from determinize-keep-lens nil))
        (when (< (length kept) (length fin))
          (setf any-dropped t))
        (setf (svref counts r) (length fin))
        (dolist (fl (nreverse flags)) (push fl wanted))))
    (when any-dropped
      (list :keep rank (make-lens-spec-pair topo nil fixed-bg-p fixed-bg)
            counts row-fibs row-bgs (coerce (nreverse wanted) 'simple-vector) :bool))))

(defun quick-fiber-invariant-vec (fib all-fibs)
  (let ((v (second (svref fib 0))) (m (length fib)))
    (vector (if (every (lambda (pt) (cell= (second pt) v)) fib) 1 0)
            v
            (count-if (lambda (b) (cell= (second (svref b 0)) v)) all-fibs)
            (count-if (lambda (b) (> (length b) m)) all-fibs)
            (count-if (lambda (b) (< (length b) m)) all-fibs)
            m)))

(defun pick-unique-chart-stars (row-cands)
  (if (every (lambda (cs) (= 1 (length cs))) row-cands)
      (mapcar #'first row-cands)
      (loop for k below 6
            for u0 = (remove-if-not
                      (lambda (cf)
                        (= 1 (count (svref (cdr cf) k) (first row-cands)
                                    :key (lambda (x) (svref (cdr x) k)) :test #'equalp)))
                      (first row-cands))
            thereis (loop for cf0 in u0
                          for key = (svref (cdr cf0) k)
                          for picks = (loop for cs in row-cands
                                            for hits = (remove key cs
                                                               :key (lambda (x) (svref (cdr x) k))
                                                               :test-not #'equalp)
                                            when (= 1 (length hits)) collect (first hits))
                          when (= (length picks) (length row-cands))
                            return picks))))

(defun determinize-chart-patch-lens (rank xcol target topo elem-tp row-fibs row-bgs fixed-bg-p fixed-bg)
  (let ((n (length xcol)) (counts (make-array (length xcol))) (row-cands '()))
    (loop for r below n for xin across xcol for yout across target
          for fibs in row-fibs do
      (let ((ydims (container-dims rank yout)))
        (unless (and ydims (not (same-container-dims-p rank xin yout)) (<= 1 (length fibs) 256))
          (return-from determinize-chart-patch-lens nil))
        (let* ((all-span (loop for f across fibs
                               when (equalp ydims (nth-value 2 (fiber-bounds f)))
                                 collect f))
               (non-crop (remove-if (lambda (f) (cell= yout (nd-crop-fiber xin f))) all-span))
               (use-fs (or non-crop all-span))
               (cands (mapcar (lambda (f) (cons f (quick-fiber-invariant-vec f fibs))) use-fs)))
          (unless cands (return-from determinize-chart-patch-lens nil))
          (setf (svref counts r) (length fibs))
          (push cands row-cands))))
    (let ((stars (pick-unique-chart-stars (nreverse row-cands))))
      (when (and stars
                 (loop for r below n for st in stars
                       thereis (not (cell= (svref target r)
                                           (nd-crop-fiber (svref xcol r) (car st))))))
        (let ((wanted '()))
          (loop for fibs in row-fibs for st in stars do
            (loop for f across fibs do (push (and (eq f (car st)) t) wanted)))
          (list :patch rank (make-lens-spec-pair topo nil fixed-bg-p fixed-bg)
                counts row-fibs row-bgs (coerce (nreverse wanted) 'simple-vector) elem-tp
                (mapcar #'car stars)))))))

(defun nd-flat-index (coord dims)
  (let ((idx 0))
    (dotimes (a (length dims) idx)
      (setf idx (+ (* idx (svref dims a)) (svref coord a))))))

(defun nd-unflat-coord (flat dims)
  (let* ((d (length dims)) (out (make-array d)) (rem flat))
    (loop for a downfrom (1- d) to 0 do
      (multiple-value-bind (q r) (floor rem (svref dims a))
        (setf (svref out a) r rem q)))
    out))

(defun coord+ (a b) (map 'simple-vector #'+ a b))
(defun coord- (a b) (map 'simple-vector #'- a b))
(defun coord-in-dims-p (c dims)
  (loop for v across c for lim across dims always (< -1 v lim)))

(defun fiber-rigid-match-deltas (fib yout dims)
  (let* ((p0 (svref fib 0)) (c0 (first p0)) (v0 (second p0))
         (total (reduce #'* dims)) (out '()))
    (dotimes (flat total (nreverse out))
      (let ((pos (nd-unflat-coord flat dims)))
        (when (cell= (nd-read-cell yout pos) v0)
          (let ((delta (coord- pos c0)))
            (when (every (lambda (pt)
                           (let ((nc (coord+ (first pt) delta)))
                             (and (coord-in-dims-p nc dims)
                                  (cell= (nd-read-cell yout nc) (second pt)))))
                         fib)
              (push delta out))))))))

(defun solve-rigid-disjoint-cover (fin yout dims bg cap-box)
  (let* ((k (length fin))
         (order (sort (loop for idx below k collect idx) #'>
                      :key (lambda (idx) (length (svref fin idx)))))
         (cands (map 'simple-vector (lambda (f) (fiber-rigid-match-deltas f yout dims)) fin))
         (claim (make-array (reduce #'* dims) :element-type 'bit :initial-element 0))
         (ans (make-array k :initial-element nil)))
    (when (some #'null cands) (return-from solve-rigid-disjoint-cover nil))
    (labels ((free-p (fib d)
               (every (lambda (pt) (zerop (sbit claim (nd-flat-index (coord+ (first pt) d) dims)))) fib))
             (toggle (fib d bit)
               (loop for pt across fib do
                 (setf (sbit claim (nd-flat-index (coord+ (first pt) d) dims)) bit)))
             (dfs (rem)
               (when (null rem) (return-from dfs t))
               (let* ((idx (first rem)) (fib (svref fin idx))
                      (ds (stable-sort (copy-list (svref cands idx)) #'<
                                       :key (lambda (d) (loop for x across d sum (abs x))))))
                 (dolist (d ds nil)
                   (when (free-p fib d)
                     (toggle fib d 1) (setf (svref ans idx) d)
                     (when (dfs (rest rem)) (return t))
                     (toggle fib d 0)
                     (when (< (decf (car cap-box)) 0) (return nil)))))))
      (when (dfs order)
        (let ((painted (nd-blank-canvas dims bg)))
          (dotimes (i k)
            (let ((d (svref ans i)))
              (loop for pt across (svref fin i) do
                (nd-write-cell painted (coord+ (first pt) d) (second pt)))))
          (and (cell= painted yout) ans))))))

(defun determinize-shift-lens (rank xcol target topo row-fibs row-bgs fixed-bg-p fixed-bg)
  (let ((n (length xcol)) (counts (make-array (length xcol)))
        (axis-lists (make-array rank :initial-element '()))
        (any-moved nil))
    (loop for r below n for xin across xcol for yout across target
          for fin in row-fibs for bg in row-bgs do
      (let ((dims (container-dims rank yout)))
        (unless (and dims (same-container-dims-p rank xin yout) (<= 1 (length fin) 28))
          (return-from determinize-shift-lens nil))
        (let ((in-mass (loop for f across fin sum (length f)))
              (out-mass 0))
          (visit-container-cells rank yout (lambda (v) (unless (cell= v bg) (incf out-mass))))
          (unless (= in-mass out-mass) (return-from determinize-shift-lens nil))
          (let ((ans (solve-rigid-disjoint-cover fin yout dims bg (list 256))))
            (unless ans (return-from determinize-shift-lens nil))
            (setf (svref counts r) (length fin))
            (loop for d across ans do
              (when (some (lambda (x) (not (zerop x))) d) (setf any-moved t))
              (dotimes (a rank) (push (svref d a) (svref axis-lists a))))))))
    (let ((w-axes (loop for a below rank collect (nreverse (svref axis-lists a)))))
      (when (and any-moved
                 (not (and (= rank 1) (< n *min-residual-rows*)
                           (member 0 (first w-axes) :test #'=)
                           (<= (length (remove-duplicates (remove 0 (first w-axes) :test #'=) :test #'=)) 1))))
        (list :shift rank (make-lens-spec-pair topo nil fixed-bg-p fixed-bg)
              counts row-fibs row-bgs
              (mapcar (lambda (lst) (coerce lst 'simple-vector)) w-axes))))))

;;; --- 6. Lexical Feature & Partner-Join Pool (100% Metered VM Evaluation) ---

(defun eval-fiber-env-col (tm fib-sp vcols ledger)
  (let* ((params (mapcar #'term-head (term-variables tm)))
         (lvs (mapcar (lambda (p) (or (assoc p vcols :test #'eq)
                                      (error "Missing fiber column ~a" p)))
                      params)))
    (values (bb-ask-experiment (ensure-blackboard) (ensure-adaptive-term-fn tm params) fib-sp lvs
                               :fuel *cell-fuel* :ledger ledger :charge-tag :dependency :persist nil
                               :term tm :tags '(:lens-feature)))))

(defun extract-partner-summary-cols (rank pcol q-col)
  "Extract (VAL-COL LO_0 SPAN_0 HI_0 ... LO_{d-1} SPAN_{d-1} HI_{d-1}) from VM-evaluated partner column PCOL."
  (when (some (lambda (v) (not (status-p v))) pcol)
    (let* ((m (length pcol))
           (v-out (make-array m))
           (c-outs (loop repeat (* 3 rank) collect (make-array m))))
      (dotimes (r m (cons v-out c-outs))
        (let* ((hit (svref pcol r))
               (use (if (status-p hit) (svref q-col r) hit)))
          (setf (svref v-out r) (second (svref use 0)))
          (multiple-value-bind (lo hi spn) (fiber-bounds use)
            (dotimes (a rank)
              (let ((base (* 3 a)))
                (setf (svref (nth base c-outs) r) (svref lo a)
                      (svref (nth (+ base 1) c-outs) r) (svref spn a)
                      (svref (nth (+ base 2) c-outs) r) (svref hi a))))))))))

(defun ordered-fiber-bound-terms (rank q-tm)
  "Flat list (LO_0 SPAN_0 HI_0 ... LO_{d-1} SPAN_{d-1} HI_{d-1}) matching EXTRACT-PARTNER-SUMMARY-COLS."
  (loop for (lo hi sp) in (fiber-all-bounds-list rank q-tm) append (list lo sp hi)))

(defun publish-fiber-invariant-conflicts! (fib-sp inv-cols wanted m)
  "Publish up to 8 coboundary :CONFLICT pairs on FIB-SP when quotient fibers share intrinsic
(val, mass) invariants yet diverge on WANTED, seeding DIP separator search on the fiber subproblem."
  (let ((bb (ensure-blackboard)))
    (when (and bb inv-cols (>= m 2))
      (multiple-value-bind (groups count) (group-rows inv-cols m)
        (let ((rep (make-array count :initial-element nil)) (emitted 0))
          (loop for r below m while (< emitted 8)
                for g = (svref groups r) and yr = (svref wanted r)
                for r0 = (svref rep g) do
                  (cond ((null r0) (setf (svref rep g) r))
                        ((not (cell= (svref wanted r0) yr))
                         (incf emitted)
                         (bb-publish-conflict bb fib-sp (vector r0 r) :all-equal
                                              :target wanted :tags '(:lens-fiber))))))))))

(defun candidate-fiber-feature-pool (rank lens-kind q-var qtab-var xvar bg-var
                                     fib-sp q-col vcols wanted ret-tp cat-p ledger)
  (let* ((m (space-n fib-sp))
         (b-var (var '%qb (term-type q-var)))
         (q-triples (fiber-all-bounds-list rank q-var))
         (b-triples (fiber-all-bounds-list rank b-var))
         (qb-flat (ordered-fiber-bound-terms rank q-var))
         (pool '()))
    (labels ((admit (cost tm &optional is-cat)
               (let ((col (eval-fiber-env-col tm fib-sp vcols ledger)))
                 (when (and col (values-only-p col)
                            (or (null pool) (non-constant-col-p col))
                            (not (find-if (lambda (e)
                                            (and (equal (term-type (second e)) (term-type tm))
                                                 (col= (third e) col)))
                                          pool)))
                   (push (list (float cost 1d0) tm col (and is-cat t)) pool)
                   col))))
      ;; Tier 1a (cost 1.0): O(1) atomic fiber projections (val, mass)
      ;; Tier 1b (cost 1.5): Intrinsic translation-invariant axis spans
      (let* ((val-col (admit 1 (pure-fiber-val-tm q-var) cat-p))
             (mass-col (admit 1 (app 'length q-var) nil))
             (elem-tp (term-type bg-var)))
        (dolist (tr q-triples) (admit 1.5d0 (third tr) nil))
        ;; Admit in-scope :L3 unary *LIBRARY* operators over fibers as learned fiber coordinates
        (dolist (nm (active-library))
          (let* ((ent (gethash nm (kernel-library-entries *kernel*)))
                 (op (and (or (null ent) (not (eq :l2 (entry-tier ent))))
                          (find-op nm (list (term-type q-var)) nil))))
            (when (and op (in-scope-p (op-def op))
                       (or (member (op-res op) '(:int :bool) :test #'eq)
                           (equal (op-res op) elem-tp)))
              (admit (max 1.5d0 (float (price nm) 1d0))
                     (app-op op (list q-var))
                     (and cat-p (equal (op-res op) elem-tp) (not (eq elem-tp :bool)))))))
        ;; Tier 2 (cost 2.0): Translation-invariant unary self-joins via Stage-0 COUNT_WHERE (no shape_freq)
        (admit 2 (pure-count-siblings-tm qtab-var b-var
                                         (app '= (pure-fiber-val-tm b-var) (pure-fiber-val-tm q-var))))
        (admit 2 (pure-count-siblings-tm qtab-var b-var (app '< (app 'length q-var) (app 'length b-var))))
        (admit 2 (pure-count-siblings-tm qtab-var b-var (app '< (app 'length b-var) (app 'length q-var))))
        (admit 2 (pure-count-siblings-tm qtab-var b-var
                                         (app '= (pure-fiber-box-gap-tm rank q-var b-var) (const 1 :int))))
        (loop for qtr in q-triples for btr in b-triples do
          (admit 2 (pure-count-siblings-tm qtab-var b-var (app '< (third qtr) (third btr)))))
        ;; Directional free-flight ray clearances along all 2*RANK signed axes on :SHIFT
        (when (and (eq lens-kind :shift)
                   (<= (reduce #'+ q-col :key #'length) 160))
          (dotimes (axis rank)
            (dolist (sign '(1 -1))
              (admit 2 (pure-ray-clearance-tm rank q-var xvar bg-var axis sign)))))
        ;; Locality-ordered binary partner joins (q_i, q_j) in Q x Q evaluated directly in the metered VM
        (when (and wanted (>= m 2) (<= m 48))
          (let* ((inv-cols (remove nil (if (and cat-p (eq lens-kind :shift))
                                           (list mass-col)
                                           (list val-col mass-col))))
                 (inv-dep (nth-value 1 (dependency wanted inv-cols m))))
            (when (< inv-dep 1)
              (publish-fiber-invariant-conflicts! fib-sp inv-cols wanted m)
              (let* ((own-b-cols (if (eq lens-kind :shift)
                                     (mapcar (lambda (ct) (eval-fiber-env-col ct fib-sp vcols ledger)) qb-flat)
                                     '()))
                     (band-kinds (when (>= rank 2)
                                   (loop for a below rank
                                         append (list (list :band a nil) (list :band a t)))))
                     (kinds (append '(:enclose-diff :touch-diff :same-val-larger :same-val :same-span)
                                    band-kinds
                                    '(:diff-larger :any-near)))
                     (scored '()))
                (dolist (knd kinds)
                  (let* ((ptm (pure-partner-selector-tm rank q-var qtab-var bg-var knd))
                         (pcol (eval-fiber-env-col ptm fib-sp vcols ledger))
                         (hcols (and pcol (extract-partner-summary-cols rank pcol q-col))))
                    (when hcols
                      (let* ((dcols (if (and (eq lens-kind :shift) (every #'identity own-b-cols))
                                        (loop for pc in (rest hcols) for oc in own-b-cols
                                              collect (map 'simple-vector #'- pc oc))
                                        '()))
                             (test-cols (append dcols hcols inv-cols))
                             (exact (or (and (equal (term-type bg-var) ret-tp) (col= (first hcols) wanted))
                                        (and (eq :int ret-tp)
                                             (some (lambda (c) (col= c wanted))
                                                   (append dcols (rest hcols))))))
                             (dep (if exact 3
                                      (+ (if (= 1 (nth-value 1 (dependency wanted test-cols m))) 2 0)
                                         (if (and dcols
                                                  (= 1 (nth-value 1 (dependency wanted
                                                                                (if mass-col
                                                                                    (append dcols (list mass-col))
                                                                                    dcols)
                                                                                m))))
                                             1 0)))))
                        (charge ledger :dependency (* m (1+ (length test-cols))))
                        (when (> dep inv-dep)
                          (push (list dep knd ptm) scored)
                          (when (or exact (>= (count-if (lambda (s) (>= (first s) 2)) scored) 2))
                            (return)))))))
                (dolist (winner (subseq (stable-sort (nreverse scored) #'> :key #'first)
                                        0 (min 2 (length scored))))
                  (let* ((ptm (third winner))
                         (p-safe (app 'try ptm q-var))
                         (p-var (var '%qprt (term-type q-var)))
                         (pb-flat (ordered-fiber-bound-terms rank p-var)))
                    (admit 2 (plet p-var p-safe (pure-fiber-val-tm p-var)) cat-p)
                    (if (eq lens-kind :shift)
                        (loop for qct in qb-flat for pct in pb-flat do
                          (admit 2 (app '- (plet p-var p-safe pct) qct) nil))
                        (loop for qtr in q-triples for ptr in (fiber-all-bounds-list rank p-var) do
                          (admit 3 (plet p-var p-safe (first ptr)) nil)
                          (admit 2 (plet p-var p-safe (third ptr)) nil))))))))))
      ;; Tier 3 (cost 3.0): Soft-deferred frame-origin coordinates & ambient container extents
      (dolist (tr q-triples) (admit 3 (first tr) nil))
      (dotimes (a rank) (admit 3 (pure-max-axis-len-tm xvar a) nil)))
    (nreverse pool)))

(defun make-lexical-fiber-subproblem (p lens-kind rank spec-pair counts row-fibs row-bgs wanted ret-tp xvar)
  (multiple-value-bind (fib-sp home) (explode (problem-space p) counts :name :fibers)
    (let* ((m (space-n fib-sp))
           (elem-tp (nth-value 1 (container-rank-and-elem (term-type xvar))))
           (fib-tp (fiber-type-for elem-tp))
           (q-var (var '%q_cur fib-tp))
           (qtab-var (var '%q_tab (seq-of fib-tp)))
           (bg-var (var '%lbg elem-tp))
           (q-col (make-array m))
           (qtab-col (reindex home (coerce row-fibs 'simple-vector)))
           (bg-col (reindex home (coerce row-bgs 'simple-vector)))
           (k 0))
      (dolist (fibs row-fibs)
        (loop for f across fibs do (setf (svref q-col k) f) (incf k)))
      (let* ((pulled-ctx (pulled-leaves home (context-variables p)))
             (vcols (list* (cons '%q_cur q-col)
                           (cons '%q_tab qtab-col)
                           (cons '%lbg bg-col)
                           (mapcar (lambda (cv) (cons (term-head (car cv)) (cdr cv))) pulled-ctx)))
             (cat-p (and (eq elem-tp :int) (root-erlangen-sort (problem-root p)) t))
             (ledger (search-ledger *search*))
             (pool (candidate-fiber-feature-pool rank lens-kind q-var qtab-var xvar bg-var
                                                 fib-sp q-col vcols wanted ret-tp cat-p ledger))
             (fvars (loop for entry in pool for idx from 0
                          collect (var (intern (format nil "%LF~d" idx) '#:lisploop2)
                                       (term-type (second entry)))))
             (fsubst (loop for fv in fvars for entry in pool collect (cons fv (second entry))))
             (all-leaves (loop for fv in fvars for entry in pool collect (cons fv (third entry))))
             (tier1-leaves (loop for fv in fvars for entry in pool
                                 when (= 1d0 (first entry)) collect (cons fv (third entry))))
             (use-tier1 (or tier1-leaves (list (first all-leaves))))
             (sub (make-problem
                   :label (format nil "lens-~(~a~)-~dr-m~d" lens-kind rank (car spec-pair))
                   :space fib-sp :leaves use-tier1 :bound pulled-ctx
                   :type ret-tp :target wanted
                   :depth (1+ (problem-depth p)) :hole (hole '?fib ret-tp)
                   :construct (problem-requirement p) :home home)))
        (setf (problem-baseline sub) (max (or (problem-baseline sub) 0) (or (problem-baseline p) 0)))
        (when (and (eq lens-kind :shift) (eq :int ret-tp))
          (mark-problem-cardinal-hole sub))
        (dolist (fv-entry (mapcar #'cons fvars pool))
          (when (fourth (cdr fv-entry))
            (pushnew (cons (car fv-entry) :cat) (problem-guards sub) :test #'equal)))
        (let* ((bank (let ((*use-wake* nil)) (ensure-bank sub)))
               (fsubst-box (list fsubst))
               (esort (and cat-p (root-erlangen-sort (problem-root p))))
               (cat-cost (or (and *categorical-const-cost* (second *categorical-const-cost*))
                             (and esort (getf esort :cat-cost))
                             1.5d0))
               (base-seeds '(2 3 -1))
               (paint-seeds (if (and (eq lens-kind :paint) (eq :int ret-tp))
                                (remove-duplicates (coerce wanted 'list) :test #'=)
                                '())))
          (setf (problem-leaves sub) all-leaves
                (bank-leaves bank) (mapcar (lambda (lf) (cons (term-head (car lf)) (cdr lf))) all-leaves))
          (dolist (cval base-seeds)
            (when (and (integerp cval) (<= -32 cval 32) (not (<= 0 cval 1)))
              (let ((ctm (const cval :int)))
                (stage-or-enter-bank-leaf bank (term-size ctm) ctm (constant-column fib-sp cval)
                                          (and (bank-base-n bank)
                                               (make-array (bank-base-n bank) :initial-element cval))
                                          nil))))
          (dolist (cval paint-seeds)
            (when (and (integerp cval) (<= -32 cval 32) (not (<= 0 cval 1))
                       (not (member cval base-seeds :test #'=)))
              (let ((ctm (const cval :int))
                    (bcol (and (bank-base-n bank)
                               (make-array (bank-base-n bank) :initial-element cval))))
                (stage-or-enter-bank-leaf bank (if cat-p cat-cost (term-size ctm))
                                          ctm (constant-column fib-sp cval) bcol cat-p))))
          (loop for fv in fvars for entry in pool
                when (and (> (first entry) 1d0)
                          (not (member fv use-tier1 :key #'car :test #'eq)))
                  do (stage-or-enter-bank-leaf bank (first entry) fv (third entry) nil (fourth entry)))
          (let* ((lcols (mapcar #'cdr all-leaves))
                 (dep (nth-value 1 (dependency wanted lcols m))))
            (charge ledger :dependency (* m (1+ (length lcols))))
            (when (< dep 1)
              (publish-fiber-invariant-conflicts! fib-sp lcols wanted m)
              (let ((bb (ensure-blackboard p)))
                (when bb
                  (push (list :parent p :sub sub :lens-kind lens-kind :rank rank :spec-pair spec-pair
                              :xvar xvar :q-var q-var :q-col q-col :qtab-var qtab-var :qtab-col qtab-col
                              :bg-var bg-var :bg-col bg-col :vcols vcols :wanted wanted :ret-tp ret-tp
                              :fsubst-box fsubst-box :dep dep :tried nil)
                        (bb-parked-fibers bb))))
              (mark-problem-reason sub :empty-fiber)
              (setf (problem-exhausted sub) t)))
          (values sub q-var qtab-var bg-var fsubst-box))))))

(defun expand-fiber-body (sub-sol fsubst &optional rank q-var qtab-var)
  (let ((raw (reduce (lambda (pair body) (let-bind-if-reused (car pair) (cdr pair) body))
                     fsubst :from-end t :initial-value sub-sol)))
    (if (and rank q-var)
        (hoist-shared-fiber-subterms raw rank (list q-var) (and qtab-var (list qtab-var)))
        (beta-reduce-trivial-lets raw))))

;;; --- 7. Rank-d Pure-FP Lens Program Assembly (MAP, FILTER, UPDATE_AT, SET_AT, SLICE, SCATTER) ---

(defun pure-blank-nd-tm (cont-tm bg-var rank)
  (if (= rank 1)
      (let ((iv (var '%cvi :int)))
        (app 'tabulate (app 'length cont-tm) (lam (list iv) bg-var)))
      (let ((sub-v (var (intern (format nil "%CV~d" rank) '#:lisploop2)
                        (second (term-type cont-tm)))))
        (app 'map (lam (list sub-v) (pure-blank-nd-tm sub-v bg-var (1- rank))) cont-tm))))

(defun pure-select-fiber-tm (q-var qtab-var pred-body)
  (app 'at (app 'filter (lam (list q-var) pred-body) qtab-var) (const 0 :int)))

(defun pure-crop-nd-tm (cont-tm lo-tms span-tms rank &optional (axis 0))
  (let ((sliced (app 'slice cont-tm (nth axis lo-tms) (nth axis span-tms))))
    (if (= axis (1- rank))
        sliced
        (let ((sub-v (var (intern (format nil "%CRP~d" axis) '#:lisploop2)
                          (second (term-type cont-tm)))))
          (app 'map (lam (list sub-v) (pure-crop-nd-tm sub-v lo-tms span-tms rank (1+ axis)))
               sliced)))))

(defun pure-crop-fiber-tm (rank xvar q-tm)
  (let* ((triples (fiber-all-bounds-list rank q-tm))
         (lo-vs (loop for a below rank collect (var (intern (format nil "%CLO~d" a) '#:lisploop2) :int)))
         (sp-vs (loop for a below rank collect (var (intern (format nil "%CSP~d" a) '#:lisploop2) :int)))
         (body (pure-crop-nd-tm xvar lo-vs sp-vs rank)))
    (reduce (lambda (pair acc) (let-bind-if-reused (car pair) (cdr pair) acc))
            (append (mapcar #'cons lo-vs (mapcar #'first triples))
                    (mapcar #'cons sp-vs (mapcar #'third triples)))
            :from-end t :initial-value body)))

(defun pure-write-nd-at-tm (cont-tm idx-tms val-tm)
  (if (null (rest idx-tms))
      (app 'set_at cont-tm (first idx-tms) val-tm)
      (let ((sub-v (var (intern (format nil "%UPD~d" (length idx-tms)) '#:lisploop2)
                        (second (term-type cont-tm)))))
        (app 'update_at cont-tm (first idx-tms)
             (lam (list sub-v) (pure-write-nd-at-tm sub-v (rest idx-tms) val-tm))))))

(defun pure-scatter-fiber-pts-tm (rank canvas-tm q-tm idx-fn val-fn)
  "Write each point PT of fiber Q-TM into rank-d CANVAS-TM using SCATTER in 1D and UPDATE_AT+SET_AT in >=2D."
  (let ((ptv (var '%spt (second (term-type q-tm)))))
    (if (= rank 1)
        (app 'scatter canvas-tm
             (app 'map (lam (list ptv) (app 'tuple (first (funcall idx-fn ptv)) (funcall val-fn ptv)))
                  q-tm))
        (let ((gv (var '%sgrid (term-type canvas-tm))))
          (app 'fold canvas-tm
               (lam (list gv ptv) (pure-write-nd-at-tm gv (funcall idx-fn ptv) (funcall val-fn ptv)))
               q-tm)))))

(defun reconstruct-lens-program (p lens-kind rank spec-pair xvar q-var qtab-var bg-var fsubst sols)
  "Assemble pure-FP lens program over uniform rank-d coordinates and Stage-0 FP combinators."
  (let* ((ctx-vars (mapcar #'car (context-variables p)))
         (pnames (union (mapcar #'term-head ctx-vars) *reserved-inputs*))
         (elem-tp (nth-value 1 (container-rank-and-elem (term-type xvar))))
         (bodies (mapcar (lambda (s)
                           (if fsubst
                               (expand-fiber-body s fsubst rank q-var qtab-var)
                               (hoist-shared-fiber-subterms s rank (list q-var) (list qtab-var))))
                         sols))
         (mv (var '%lm (term-type xvar)))
         (outer
           (ecase lens-kind
             (:crop
              (let-bind-if-reused q-var (pure-select-fiber-tm q-var qtab-var (first bodies))
                (pure-crop-fiber-tm rank xvar q-var)))
             (:paint
              (let ((nv (var '%pnv elem-tp)))
                (app 'fold xvar
                     (lam (list mv q-var)
                          (plet nv (first bodies)
                                (pure-scatter-fiber-pts-tm
                                 rank mv q-var
                                 (lambda (pt) (loop for a below rank collect (pt-axis-tm pt a)))
                                 (lambda (pt) (declare (ignore pt)) nv))))
                     qtab-var)))
             (:keep
              (let* ((m0 (pure-blank-nd-tm xvar bg-var rank))
                     (kv (var '%kq (term-type q-var)))
                     (kept (app 'filter (lam (list q-var) (first bodies)) qtab-var)))
                (app 'fold m0
                     (lam (list mv kv)
                          (pure-scatter-fiber-pts-tm
                           rank mv kv
                           (lambda (pt) (loop for a below rank collect (pt-axis-tm pt a)))
                           (lambda (pt) (app 'right pt))))
                     kept)))
             (:shift
              (let* ((m0 (pure-blank-nd-tm xvar bg-var rank))
                     (dvs (loop for a below rank collect (var (intern (format nil "%SD~d" a) '#:lisploop2) :int)))
                     (step-body (hoist-shared-fiber-subterms
                                 (plets (mapcar #'cons dvs bodies)
                                        (pure-scatter-fiber-pts-tm
                                         rank mv q-var
                                         (lambda (pt)
                                           (loop for a below rank for dv in dvs
                                                 collect (if (and (eq :const (term-kind dv)) (eql 0 (term-head dv)))
                                                             (pt-axis-tm pt a)
                                                             (app '+ (pt-axis-tm pt a) dv))))
                                         (lambda (pt) (app 'right pt))))
                                 rank (list q-var) (list qtab-var))))
                (app 'fold m0 (lam (list mv q-var) step-body) qtab-var))))))
    (canonical-term
     (wrap-pure-quotient-spine rank spec-pair elem-tp xvar qtab-var bg-var outer)
     (problem-depth p) pnames)))

;;; --- 8. Rank-d Bounding-Chart Pullback & Sibling-Tile Template Patch (:PATCH) ---

(defun make-chart-patch-pixel-subproblem (p rank spec-pair stars &optional xvar xcol)
  (let* ((target (problem-target p))
         (elem-tp (nth-value 1 (container-rank-and-elem (problem-type p))))
         (pcounts (map 'simple-vector
                       (lambda (f) (reduce #'* (nth-value 2 (fiber-bounds f))))
                       stars)))
    (multiple-value-bind (pix-sp home) (explode (problem-space p) pcounts :name :chart-pixels)
      (let* ((npix (space-n pix-sp))
             (ivars (loop for a below rank collect (var (intern (format nil "%PI~d" a) '#:lisploop2) :int)))
             (avars (loop for a below rank collect (var (intern (format nil "%PA~d" a) '#:lisploop2) :int)))
             (icols (loop repeat rank collect (make-array npix)))
             (acols (loop repeat rank collect (make-array npix)))
             (ycol (make-array npix))
             (k 0))
        (loop for f in stars for yout across target do
          (multiple-value-bind (lo hi spn) (fiber-bounds f)
            (declare (ignore hi))
            (dotimes (flat (reduce #'* spn))
              (let ((loc (nd-unflat-coord flat spn)))
                (dotimes (a rank)
                  (setf (svref (nth a icols) k) (svref loc a)
                        (svref (nth a acols) k) (+ (svref lo a) (svref loc a))))
                (setf (svref ycol k) (nd-read-cell yout loc))
                (incf k)))))
        (let* ((pulled-p (pulled-leaves home (problem-leaves p)))
               (extra-x (if (and xvar xcol (not (assoc xvar pulled-p :test #'eq)))
                            (list (cons xvar (reindex home xcol)))
                            '()))
               (sub (make-problem
                     :label (format nil "lens-patch-~dr-m~d" rank (car spec-pair))
                     :space pix-sp
                     :leaves (append (mapcar #'cons avars acols) pulled-p)
                     :bound (append (mapcar #'cons ivars icols)
                                    extra-x
                                    (pulled-leaves home (problem-bound p)))
                     :type elem-tp :target ycol
                     :depth (+ 2 rank (problem-depth p)) :hole (hole '?cpix elem-tp)
                     :construct (problem-requirement p) :home home))
               (bank (let ((*use-wake* nil)) (ensure-bank sub))))
          (setf (problem-baseline sub) (max (or (problem-baseline sub) 0) (or (problem-baseline p) 0)))
          (loop for iv in ivars for ic in icols
                when (non-constant-col-p ic)
                  do (push (list 2d0 iv ic nil nil) (bank-late-leaves bank)))
          (values sub (append ivars avars)))))))

(defun try-sibling-tile-template-crop (p rank row-fibs row-bgs stars xvar q-var qtab-var bg-var &optional xcol-in)
  "Evaluate the actual pure-FP sibling-tile SLICE+ARG_MIN_OR term in the metered VM."
  (let* ((target (problem-target p))
         (xcol (or xcol-in (cdr (assoc xvar (context-variables p) :test #'eq)))))
    (when xcol
      (let* ((xin-v (if (eq :var (term-kind xvar)) xvar (var '%lxin (term-type xvar))))
             (ptm (pure-partner-selector-tm rank q-var qtab-var bg-var :same-span))
             (pv (var '%tplq (term-type q-var)))
             (tpl-eval (let-bind-if-reused pv ptm (pure-crop-fiber-tm rank xin-v pv)))
             (lvs (list (cons (term-head xin-v) xcol)
                        (cons '%q_cur (coerce stars 'simple-vector))
                        (cons '%q_tab (coerce row-fibs 'simple-vector))
                        (cons '%lbg (coerce row-bgs 'simple-vector))))
             (fn (ensure-adaptive-term-fn tpl-eval (mapcar #'car lvs)))
             (out (bb-ask-experiment (ensure-blackboard p) fn (problem-space p) lvs
                                     :fuel *cell-fuel* :ledger (search-ledger *search*)
                                     :charge-tag :dependency :persist nil
                                     :term tpl-eval :tags '(:lens-template))))
        (when (and out (values-only-p out) (col= out target))
          (if (eq xin-v xvar)
              tpl-eval
              (substitute-term tpl-eval (list (cons xin-v xvar)))))))))

(defun try-chart-slice-map-fit (pix-sub all-vars slices min-g max-g min-bud max-bud rem-bud ledger
                                &optional cbank (extra-tries 0))
  (let* ((pix-sp (problem-space pix-sub)) (npix (space-n pix-sp))
         (ycol (problem-target pix-sub)) (elem-tp (problem-type pix-sub))
         (cols (mapcar #'cdr slices)))
    (multiple-value-bind (groups ngroups) (group-rows cols npix)
      (declare (ignore groups))
      (charge ledger :dependency (* 2 npix))
      (when (and (< min-g ngroups max-g)
                 (= 1 (nth-value 1 (dependency ycol cols npix))))
        (multiple-value-bind (msol mev mtries)
            (solve-map-subproblem pix-sub 0 pix-sp slices all-vars elem-tp ycol
                                  (min max-bud (max min-bud rem-bud))
                                  (problem-home pix-sub))
          (declare (ignore mev))
          (when msol
            (let ((ev (pullback-offer-evidence pix-sub msol cbank (+ extra-tries mtries))))
              (when (or (not *use-evidence*) (null ev) (> ev 0d0))
                (setf (problem-solution pix-sub) msol (problem-evidence pix-sub) ev)
                msol))))))))

(defun seed-chart-coord-bank (pix-sub xvar g-pos pix-vars ledger cap)
  (destructuring-bind (vi vj vr vc) pix-vars
    (let* ((pix-sp (problem-space pix-sub))
           (all-vars (append (problem-leaves pix-sub) (problem-bound pix-sub)))
           (icol (cdr (assoc vi all-vars :test #'eq)))
           (jcol (cdr (assoc vj all-vars :test #'eq)))
           (rcol (cdr (assoc vr all-vars :test #'eq)))
           (ccol (cdr (assoc vc all-vars :test #'eq)))
           (cbank (make-bank pix-sp '(+ - * / mod) :types '(:int)))
           (cat (and *use-symmetry* (scope-sym-catalog)))
           (hcol (map 'simple-vector #'length g-pos))
           (wcol (map 'simple-vector (lambda (g) (length (svref g 0))) g-pos))
           (h-tm (app 'length xvar))
           (w-tm (if (grid-rect-widths g-pos)
                     (app 'length (app 'at xvar (const 0 :int)))
                     (pure-max-axis-len-tm xvar 1))))
      (when cat
        (setf (bank-skip-candidate cbank)
              (lambda (op args) (symmetric-redundant-candidate-p cbank cat op args nil))))
      (add-leaf cbank vr rcol) (add-leaf cbank vc ccol)
      (stage-or-enter-bank-leaf cbank (term-size h-tm) h-tm hcol)
      (unless (col= wcol hcol)
        (stage-or-enter-bank-leaf cbank (term-size w-tm) w-tm wcol))
      (add-constant cbank 0 :int) (add-constant cbank 1 :int)
      (let ((bb (ensure-blackboard pix-sub)))
        (bb-publish-problem-scale-nouns! bb (problem-root pix-sub))
        (bb-pull-nouns-into-bank bb cbank pix-sub :int-consts-only t))
      (when (and icol (non-constant-col-p icol)) (push (list 2d0 vi icol nil nil) (bank-late-leaves cbank)))
      (when (and jcol (non-constant-col-p jcol)) (push (list 2d0 vj jcol nil nil) (bank-late-leaves cbank)))
      (enumerate cbank 6 ledger (min (floor (* 2 cap) 3) 60000))
      (values (loop for cls across (bank-all cbank)
                    when (and (eq :int (cls-type cls)) (<= (cls-size cls) 6d0)) collect cls)
              cbank))))

(defun ordered-chart-coord-pairs (coords vr vc)
  (let ((pairs '()) (seen (make-hash-table :test 'equal)) (out '())
        (rc0 (find vr coords :key #'cls-term :test #'eq))
        (cc0 (find vc coords :key #'cls-term :test #'eq)))
    (dolist (c coords)
      (push (cons c cc0) pairs) (push (cons rc0 c) pairs)
      (push (cons c rc0) pairs) (push (cons cc0 c) pairs))
    (dolist (rc coords)
      (dolist (cc coords)
        (when (> (+ (cls-size rc) (cls-size cc)) 2d0) (push (cons rc cc) pairs))))
    (dolist (pr (nreverse pairs) (nreverse out))
      (when (and (car pr) (cdr pr))
        (let ((key (cons (cls-id (car pr)) (cls-id (cdr pr)))))
          (unless (gethash key seen)
            (setf (gethash key seen) t)
            (push pr out)))))))

(defun try-2d-chart-patch-pullbacks (pix-sub xvar pix-vars budget)
  (let* ((npix (space-n (problem-space pix-sub)))
         (ycol (problem-target pix-sub))
         (ledger (search-ledger *search*)) (start (ledger-total ledger))
         (cap (min budget 250000))
         (all-vars (append (problem-leaves pix-sub) (problem-bound pix-sub)))
         (g-pos (cdr (assoc xvar all-vars :test #'eq))))
    (when (and g-pos (= 4 (length pix-vars)) (plusp npix)
               (cdr (assoc (third pix-vars) all-vars :test #'eq))
               (cdr (assoc (fourth pix-vars) all-vars :test #'eq)))
      (multiple-value-bind (coords cbank)
          (seed-chart-coord-bank pix-sub xvar g-pos pix-vars ledger cap)
        (let ((valid-slices '())
              (checked 0))
          (dolist (pr (ordered-chart-coord-pairs coords (third pix-vars) (fourth pix-vars)))
            (when (>= (- (ledger-total ledger) start) cap) (return))
            (incf checked)
            (charge ledger :dependency npix)
            (let* ((rc (car pr)) (cc (cdr pr))
                   (pcol (pullback-2d-slice-col g-pos (cls-col rc) (cls-col cc) npix)))
              (when pcol
                (let ((sl-tm (app 'at (app 'at xvar (cls-term rc)) (cls-term cc))))
                  (cond ((col= pcol ycol)
                         (let ((ev (pullback-offer-evidence pix-sub sl-tm cbank checked)))
                           (when (or (not *use-evidence*) (null ev) (> ev 0d0))
                             (setf (problem-solution pix-sub) sl-tm (problem-evidence pix-sub) ev)
                             (return-from try-2d-chart-patch-pullbacks sl-tm))))
                        ((non-constant-col-p pcol)
                         (unless (find pcol valid-slices :key #'cdr :test #'col=)
                           (push (cons sl-tm pcol) valid-slices))
                         (when (>= npix 8)
                           (let ((hit (try-chart-slice-map-fit
                                       pix-sub all-vars (list (cons sl-tm pcol))
                                       0 (min 16 (floor (* 2 npix) 3)) 4000 60000
                                       (- cap (- (ledger-total ledger) start)) ledger cbank checked)))
                             (when hit (return-from try-2d-chart-patch-pullbacks hit))))))))))
          (let ((rev (nreverse valid-slices)))
            (loop for (s1 . rest) on (subseq rev 0 (min 12 (length rev)))
                  while (< (- (ledger-total ledger) start) cap)
                  do (dolist (s2 rest)
                       (when (>= (- (ledger-total ledger) start) cap) (return))
                       (incf checked)
                       (let ((hit (try-chart-slice-map-fit
                                   pix-sub all-vars (list s1 s2)
                                   1 (min 36 (1+ (floor (* 2 npix) 3))) 6000 80000
                                   (- cap (- (ledger-total ledger) start)) ledger cbank checked)))
                         (when hit (return-from try-2d-chart-patch-pullbacks hit)))))))))))

(defun reconstruct-chart-patch-program (p rank spec-pair xvar q-var qtab-var bg-var pred-body
                                        pix-vars pix-sol &optional direct-q-expr)
  (let* ((ctx-vars (mapcar #'car (context-variables p)))
         (pnames (union (mapcar #'term-head ctx-vars) *reserved-inputs*))
         (elem-tp (nth-value 1 (container-rank-and-elem (term-type xvar))))
         (sel-tm (pure-select-fiber-tm q-var qtab-var pred-body))
         (chart-tm
           (or direct-q-expr
               (let* ((triples (fiber-all-bounds-list rank q-var))
                      (ivars (subseq pix-vars 0 rank))
                      (avars (subseq pix-vars rank (* 2 rank)))
                      (tvs (loop for a below rank
                                 collect (var (intern (format nil "%TI~d" a) '#:lisploop2) :int)))
                      (lovs (loop for a below rank
                                  collect (var (intern (format nil "%TLO~d" a) '#:lisploop2) :int)))
                      (spvs (loop for a below rank
                                  collect (var (intern (format nil "%TSP~d" a) '#:lisploop2) :int)))
                      (subst (append (mapcar #'cons ivars tvs)
                                     (loop for av in avars for lov in lovs for tv in tvs
                                           collect (cons av (app '+ lov tv)))))
                      (body (substitute-term pix-sol subst))
                      (tabs (labels ((mk (a)
                                       (if (= a rank)
                                           body
                                           (app 'tabulate (nth a spvs)
                                                (lam (list (nth a tvs)) (mk (1+ a)))))))
                              (mk 0))))
                 (reduce (lambda (pair acc) (let-bind-if-reused (car pair) (cdr pair) acc))
                         (append (mapcar #'cons lovs (mapcar #'first triples))
                                 (mapcar #'cons spvs (mapcar #'third triples)))
                         :from-end t :initial-value tabs))))
         (with-q (let-bind-if-reused q-var sel-tm
                   (hoist-shared-fiber-subterms chart-tm rank (list q-var) (list qtab-var)))))
    (canonical-term
     (wrap-pure-quotient-spine rank spec-pair elem-tp xvar qtab-var bg-var with-q)
     (problem-depth p) pnames)))

;;; --- 9. Top-Down Topological Quotient-Lens Route (:OBJECT) ---

(defun make-standard-lens-pick (p spec xvar)
  (destructuring-bind (lens-kind rank spec-pair counts row-fibs row-bgs wanted ret-tp) spec
    (multiple-value-bind (sub q-var qtab-var bg-var fsubst-box)
        (make-lexical-fiber-subproblem p lens-kind rank spec-pair counts row-fibs row-bgs wanted ret-tp xvar)
      (setf (problem-lifter sub)
            (lambda (tm)
              (reconstruct-lens-program p lens-kind rank spec-pair xvar q-var qtab-var bg-var
                                        (car fsubst-box) (list tm))))
      (list :mode (car spec-pair) :sub sub :pre-step nil
            :advance (lambda (sol)
                       (values nil (reconstruct-lens-program
                                    p lens-kind rank spec-pair xvar q-var qtab-var bg-var
                                    (car fsubst-box) (list sol))))))))

(defun make-chart-patch-pick (p spec xvar &optional xcol)
  (destructuring-bind (lens-kind rank spec-pair counts row-fibs row-bgs wanted elem-tp stars) spec
    (declare (ignore lens-kind))
    (let* ((fib-tp (fiber-type-for elem-tp))
           (q-var (var '%q_cur fib-tp))
           (qtab-var (var '%q_tab (seq-of fib-tp)))
           (bg-var (var '%lbg elem-tp))
           (tile-expr (try-sibling-tile-template-crop p rank row-fibs row-bgs stars xvar q-var qtab-var bg-var xcol)))
      (if (every (lambda (x) (eq x t)) wanted)
          (if tile-expr
              (list :mode (car spec-pair) :has-tile t
                    :instant (reconstruct-chart-patch-program
                              p rank spec-pair xvar q-var qtab-var bg-var (true) nil nil tile-expr))
              (multiple-value-bind (pix-sub pix-vars)
                  (make-chart-patch-pixel-subproblem p rank spec-pair stars xvar xcol)
                (setf (problem-lifter pix-sub)
                      (lambda (psol)
                        (reconstruct-chart-patch-program p rank spec-pair xvar q-var qtab-var bg-var
                                                         (true) pix-vars psol)))
                (list :mode (car spec-pair) :sub pix-sub
                      :pre-step (and (= rank 2)
                                     (lambda (bud) (try-2d-chart-patch-pullbacks pix-sub xvar pix-vars bud)))
                      :advance (lambda (psol)
                                 (values nil (reconstruct-chart-patch-program
                                              p rank spec-pair xvar q-var qtab-var bg-var
                                              (true) pix-vars psol))))))
          (multiple-value-bind (pred-sub pq-var pqtab-var pbg-var fsubst-box)
              (make-lexical-fiber-subproblem p :patch rank spec-pair counts row-fibs row-bgs wanted :bool xvar)
            (when tile-expr
              (setf (problem-lifter pred-sub)
                    (lambda (sol)
                      (let ((pb (expand-fiber-body sol (car fsubst-box) rank pq-var pqtab-var))
                            (te (substitute-term tile-expr (list (cons q-var pq-var)
                                                                 (cons qtab-var pqtab-var)))))
                        (reconstruct-chart-patch-program
                         p rank spec-pair xvar pq-var pqtab-var pbg-var pb nil nil te)))))
            (let ((pred-body nil) (pix-vars nil))
              (list :mode (car spec-pair) :sub pred-sub :pre-step nil :has-tile (not (null tile-expr))
                    :advance
                    (lambda (sol)
                      (cond ((and (null pred-body) tile-expr)
                             (let ((pb (expand-fiber-body sol (car fsubst-box) rank pq-var pqtab-var))
                                   (te (substitute-term tile-expr (list (cons q-var pq-var)
                                                                        (cons qtab-var pqtab-var)))))
                               (values nil (reconstruct-chart-patch-program
                                            p rank spec-pair xvar pq-var pqtab-var pbg-var pb nil nil te))))
                            ((null pred-body)
                             (setf pred-body (expand-fiber-body sol (car fsubst-box) rank pq-var pqtab-var))
                             (multiple-value-bind (psub pvars)
                                 (make-chart-patch-pixel-subproblem p rank spec-pair stars xvar xcol)
                               (setf pix-vars pvars
                                     (problem-lifter psub)
                                     (lambda (psol)
                                       (reconstruct-chart-patch-program
                                        p rank spec-pair xvar pq-var pqtab-var pbg-var
                                        pred-body pvars psol)))
                               (values psub nil
                                       (and (= rank 2)
                                            (lambda (bud)
                                              (try-2d-chart-patch-pullbacks psub xvar pvars bud))))))
                            (t
                             (values nil (reconstruct-chart-patch-program
                                          p rank spec-pair xvar pq-var pqtab-var pbg-var
                                          pred-body pix-vars sol))))))))))))

(defun make-shift-lens-pick (p spec xvar)
  (destructuring-bind (lens-kind rank spec-pair counts row-fibs row-bgs w-axes) spec
    (declare (ignore lens-kind))
    (let* ((z0 (const 0 :int))
           (fib-tp (fiber-type-for (nth-value 1 (container-rank-and-elem (term-type xvar)))))
           (canon-q (var '%q_cur fib-tp))
           (canon-qt (var '%q_tab (seq-of fib-tp)))
           (canon-bg (var '%lbg (nth-value 1 (container-rank-and-elem (term-type xvar)))))
           (active-axes (loop for a below rank unless (every #'zerop (nth a w-axes)) collect a))
           (axis-terms (make-array rank :initial-element z0)))
      (labels ((open-axis (rem)
                 (let ((axis (first rem)))
                   (multiple-value-bind (sub qv qtv bgv fsubst-box)
                       (make-lexical-fiber-subproblem p :shift rank spec-pair counts
                                                      row-fibs row-bgs (nth axis w-axes) :int xvar)
                     (when (null (rest rem))
                       (setf (problem-lifter sub)
                             (lambda (tm)
                               (let ((tmp (copy-seq axis-terms))
                                     (exp (substitute-term
                                           (expand-fiber-body tm (car fsubst-box) rank qv qtv)
                                           (list (cons qv canon-q) (cons qtv canon-qt) (cons bgv canon-bg)))))
                                 (setf (svref tmp axis) exp)
                                 (reconstruct-lens-program
                                  p :shift rank spec-pair xvar canon-q canon-qt canon-bg nil
                                  (coerce tmp 'list))))))
                     (values sub
                             (lambda (sol)
                               (let ((exp (substitute-term
                                           (expand-fiber-body sol (car fsubst-box) rank qv qtv)
                                           (list (cons qv canon-q) (cons qtv canon-qt) (cons bgv canon-bg)))))
                                 (setf (svref axis-terms axis) exp)
                                 (if (rest rem)
                                     (multiple-value-bind (nsub nadv) (open-axis (rest rem))
                                       (values nsub nil nil nadv))
                                     (values nil (reconstruct-lens-program
                                                  p :shift rank spec-pair xvar
                                                  canon-q canon-qt canon-bg nil
                                                  (coerce axis-terms 'list)))))))))))
        (multiple-value-bind (sub0 adv0) (open-axis active-axes)
          (let ((cur-adv adv0))
            (list :mode (car spec-pair) :sub sub0 :pre-step nil
                  :advance (lambda (sol)
                             (multiple-value-bind (nsub ans npre nadv) (funcall cur-adv sol)
                               (when nadv (setf cur-adv nadv))
                               (values nsub ans npre))))))))))

(defun same-lens-spec-p (a b)
  (and (eq (first a) (first b))
       (eql (second a) (second b))
       (equalp (fourth a) (fourth b))
       (equalp (seventh a) (seventh b))
       (equalp (fifth a) (fifth b))))

(defun same-patch-lens-spec-p (a b)
  (and (eql (second a) (second b))
       (equalp (ninth a) (ninth b))
       (equalp (fifth a) (fifth b))))

(defun 1d-vacuum-structured-col-p (p col)
  "Domain-blind vacuum check on 1D (:SEQ ?E), guarding < *MIN-RESIDUAL-ROWS* low-baseline rows."
  (and (or (>= (problem-n p) *min-residual-rows*)
           (null *use-evidence*)
           (>= (or (problem-baseline p) 64) 64))
       (every (lambda (s) (and (simple-vector-p s) (<= 6 (length s) 128))) col)
       (multiple-value-bind (fixed-p fbg) (shared-column-vacuum 1 col)
         (or fixed-p
             (every (lambda (s)
                      (let* ((bg (if fixed-p fbg (modal-container-cell 1 s)))
                             (bg-cnt (count-if (lambda (v) (cell= v bg)) s)))
                        (and (< 0 bg-cnt (length s)) (>= (* 3 bg-cnt) (length s)))))
                    col)))))

(defun eligible-lens-leaf-p (p rank xcol target)
  (and (values-only-p xcol)
       (not (col= xcol target))
       (if (= rank 1)
           (1d-vacuum-structured-col-p p xcol)
           (every (lambda (g) (valid-rank-container-p rank g)) xcol))))

(defun lens-subproblem-p (q)
  (and (problem-hole q) (member (term-head (problem-hole q)) '(?fib ?cpix) :test #'eq)))

(defun has-lens-ancestor-p (p)
  (loop for cur = p then (problem-parent cur)
        while cur
        thereis (lens-subproblem-p cur)))

(defun candidate-lens-leaves (p inner-tp)
  "Container leaves of type (:SEQ INNER-TP) in P's context, plus indexed (AT OUTER IDX) projections
when P stands under an unnested TABULATE / outer container explosion."
  (let* ((ctx (context-variables p))
         (want-tp (seq-of inner-tp))
         (outer-tp (seq-of want-tp))
         (direct (loop for lf in ctx
                       when (and (equal (term-type (car lf)) want-tp)
                                 (values-only-p (cdr lf)))
                         collect lf)))
    (if direct
        direct
        (let ((idx-leaves (loop for lf in (problem-leaves p)
                                when (and (eq :int (term-type (car lf)))
                                          (values-only-p (cdr lf)))
                                  collect lf))
              (proj '()))
          (dolist (olf ctx (nreverse proj))
            (when (and (equal (term-type (car olf)) outer-tp)
                       (values-only-p (cdr olf)))
              (dolist (ilf idx-leaves)
                (let ((ecol (element-column (cdr olf) (cdr ilf))))
                  (when (values-only-p ecol)
                    (push (cons (app 'at (car olf) (car ilf)) ecol) proj))))))))))

(defun object-space-eligible-p (p)
  (and (gethash 'slice (kernel-opdefs *kernel*))
       (gethash 'set_at (kernel-opdefs *kernel*))
       (<= (problem-tree-depth p) 2)
       (<= 2 (problem-n p) 32)
       (not (has-lens-ancestor-p p))
       (multiple-value-bind (rank elem-tp) (container-rank-and-elem (problem-type p))
         (when (and rank elem-tp
                    (or (null (problem-parent p)) (null (problem-home p)) (>= rank 2))
                    (problem-target p) (values-only-p (problem-target p))
                    (every (lambda (y) (valid-rank-container-p rank y)) (problem-target p)))
           (let ((inner-tp (second (problem-type p))))
             (some (lambda (lf) (eligible-lens-leaf-p p rank (cdr lf) (problem-target p)))
                   (candidate-lens-leaves p inner-tp)))))))

(defun offer-lens-solution (p ans alternatives &optional rival-terms)
  "Offer pure-FP ANS priced by its DAG size (:DAG description pricing, §15.4 Step 5)."
  (when (and ans (satisfies-p p ans))
    (when (and rival-terms (search-alternates *search*))
      (dolist (rv rival-terms)
        (when (and rv (not (eq rv ans)) (<= (term-size rv) (term-size ans)))
          (pushnew rv (gethash ans (search-alternates *search*)) :test #'eq))))
    (offer p ans :alternatives (max 1 alternatives)
           :size (min (term-size ans) (float (term-dag-size ans) 1d0)))))

(defun discover-quotient-lens-picks (p ledger)
  (multiple-value-bind (rank elem-tp) (container-rank-and-elem (problem-type p))
    (unless rank (return-from discover-quotient-lens-picks nil))
    (let ((target (problem-target p))
          (inner-tp (second (problem-type p)))
          (topos (if (= rank 1) '(0 2 3) '(0 1 2 3)))
          (paint-topos (if (= rank 1) '(0) '(0 1)))
          (shift-topos (if (= rank 1) '(0 2) '(0 1 2)))
          (picks '()))
      (dolist (lf (candidate-lens-leaves p inner-tp))
        (let ((xvar (car lf)) (xcol (cdr lf))
              (specs '()) (patch-specs '()) (shift-specs '())
              (qcache (make-hash-table :test 'equal)))
          (when (eligible-lens-leaf-p p rank xcol target)
            (multiple-value-bind (fbg-p fbg) (shared-column-vacuum rank xcol)
              (let ((bases (eval-pure-point-bases rank xvar xcol elem-tp fbg-p fbg ledger)))
                (flet ((get-q (topo inc-bg)
                         (let ((key (cons topo inc-bg)))
                           (multiple-value-bind (val hit) (gethash key qcache)
                             (if hit
                                 (values (car val) (cdr val))
                                 (if (not bases)
                                     (values nil nil)
                                     (multiple-value-bind (rf rb)
                                         (eval-pure-quotient-rows rank xvar xcol elem-tp topo inc-bg
                                                                  fbg-p fbg ledger bases)
                                       (setf (gethash key qcache) (cons rf rb))
                                       (values rf rb))))))))
                  (dolist (m topos)
                    (multiple-value-bind (rf rb) (get-q m nil)
                      (when rf
                        (let ((s (determinize-crop-lens rank xcol target m rf rb fbg-p fbg)))
                          (when (and s (not (find s specs :test #'same-lens-spec-p))) (push s specs)))
                        (when (member m paint-topos :test #'=)
                          (let ((s (determinize-paint-lens rank xvar xcol target m nil elem-tp
                                                           rf rb ledger fbg-p fbg)))
                            (when (and s (not (find s specs :test #'same-lens-spec-p))) (push s specs))))
                        (let ((s (determinize-keep-lens rank xcol target m rf rb ledger fbg-p fbg)))
                          (when (and s (not (find s specs :test #'same-lens-spec-p))) (push s specs)))
                        (let ((s (determinize-chart-patch-lens rank xcol target m elem-tp rf rb fbg-p fbg)))
                          (when (and s (not (find s patch-specs :test #'same-patch-lens-spec-p)))
                            (push s patch-specs)))
                        (when (member m shift-topos :test #'=)
                          (let ((s (determinize-shift-lens rank xcol target m rf rb fbg-p fbg)))
                            (when (and s (not (find s shift-specs :test #'same-lens-spec-p)))
                              (push s shift-specs)))))))
                  (when (and (>= rank 2) (not (find :paint specs :key #'first)))
                    (multiple-value-bind (rf rb) (get-q 0 t)
                      (when rf
                        (let ((s (determinize-paint-lens rank xvar xcol target 0 t elem-tp
                                                         rf rb ledger fbg-p fbg)))
                          (when s (push s specs)))))))))
            (let ((built-patches (mapcar (lambda (ps) (make-chart-patch-pick p ps xvar xcol))
                                         (nreverse patch-specs))))
              (dolist (pk built-patches)
                (cond ((getf pk :instant) (offer-lens-solution p (getf pk :instant) 4))
                      ((getf pk :has-tile) (push pk picks))))
              (dolist (sp (nreverse specs))
                (destructuring-bind (lkind rk spair counts rfibs rbgs wanted ret-tp) sp
                  (declare (ignore counts rfibs rbgs))
                  (if (and (eq :bool ret-tp) (every (lambda (x) (eq x t)) wanted))
                      (let* ((fib-tp (fiber-type-for elem-tp))
                             (qv (var '%q0 fib-tp)) (qtv (var '%qt0 (seq-of fib-tp)))
                             (bgv (var '%bg0 elem-tp))
                             (ans (reconstruct-lens-program p lkind rk spair xvar qv qtv bgv nil
                                                            (list (true)))))
                        (offer-lens-solution p ans 4))
                      (push (make-standard-lens-pick p sp xvar) picks))))
              (dolist (pk built-patches)
                (unless (or (getf pk :instant) (getf pk :has-tile))
                  (push pk picks))))
            (dolist (ss (nreverse shift-specs))
              (push (make-shift-lens-pick p ss xvar) picks)))))
      (nreverse picks))))

(defun obj-pick-mode (pick) (getf pick :mode))
(defun obj-pick-sub (pick) (getf pick :sub))
(defun obj-pick-cost (pick &optional (rank 2))
  (let ((sub (obj-pick-sub pick)))
    (subproblem-pid-cost sub (* (if (= rank 1) 4 1)
                                (cond ((getf pick :has-tile) 1)
                                      ((zerop (obj-pick-mode pick)) 1)
                                      (t 2))
                                (max 1 (problem-next-cost sub))))))
(defun obj-pick-bound (pick) (+ 3 (problem-lower-bound (obj-pick-sub pick))))

(defun step-one-lens-pick (p rank active n-alts budget)
  (let* ((pick (first (stable-sort (copy-list active) #'<
                                   :key (lambda (pk) (obj-pick-cost pk rank)))))
         (sub (obj-pick-sub pick))
         (pre (getf pick :pre-step))
         (ledger (search-ledger *search*))
         (slice (min budget (if pre 180000 45000)))
         (s0 (ledger-total ledger))
         (c0 (search-classes *search*))
         (t0 (if (and *use-anytime-pid* (cdr active)) (total-search-tries) 0))
         (log0 (if (and *use-anytime-pid* (cdr active)) (bb-log-cursor *blackboard*) 0))
         (stop-at (+ s0 slice)))
    (when pre
      (setf (getf pick :pre-step) nil)
      (when (null (problem-solution sub))
        (funcall pre (max 1 (- stop-at (ledger-total ledger))))))
    (when (null (problem-solution sub))
      (loop do (step-problem sub (max 1 (- stop-at (ledger-total ledger))))
               (when (and (null (problem-solution sub)) (problem-held sub)
                          (not (fit-strict (problem-held sub)))
                          (>= (problem-spent sub) (problem-confirm-limit sub)))
                 (finalize sub))
            while (and (active-p sub) (null (problem-solution sub))
                       (< (ledger-total ledger) stop-at)
                       (live-routes sub))))
    (when (and *use-anytime-pid* (cdr active))
      (update-subproblem-pick-pid sub
                                  (- (ledger-total ledger) s0)
                                  (- (search-classes *search*) c0)
                                  (- (total-search-tries) t0)
                                  (bb-step-signal-bonus *blackboard* log0)))
    (when (problem-solution sub)
      (let* ((sol (problem-solution sub))
             (adv (getf pick :advance)))
        (multiple-value-bind (next-sub ans next-pre) (funcall adv sol)
          (cond (next-sub
                 (setf (getf pick :sub) next-sub
                       (getf pick :pre-step) next-pre))
                (ans
                 (let* ((sub-vars (mapcar #'car (context-variables sub)))
                        (pvars (mapcar #'car (context-variables p)))
                        (raw-alts (and (search-alternates *search*)
                                       (fboundp 'single-substitutions)
                                       (remove-if-not
                                        (lambda (a) (subsetp (term-variables a) sub-vars :test #'eq))
                                        (funcall 'single-substitutions sol))))
                        (alt-tms (loop for a in (subseq raw-alts 0 (min 4 (length raw-alts)))
                                       for rtm = (nth-value 1 (funcall adv a))
                                       when (and rtm
                                                 (subsetp (term-variables rtm) pvars :test #'eq)
                                                 (satisfies-p p rtm))
                                         collect rtm))
                        (ordered (stable-sort (cons ans alt-tms) #'< :key #'term-size))
                        (best-ans (first ordered))
                        (rivals (remove-if (lambda (rv) (> (term-size rv) (term-size best-ans)))
                                           (rest ordered))))
                   (offer-lens-solution p best-ans (* (max 1 n-alts) (max 1 (place sub))) rivals)))))))
    (remove-if (lambda (pk)
                 (let ((s (obj-pick-sub pk)))
                   (or (problem-solution s) (closed-p s))))
               active)))

(defun try-fiber-separator-self (bb params cols widxs wanted ret-tp pos-val g-ops
                                 fib-sp vcols lcols old-dep m budget ledger)
  "Pose one bounded :SELF separator query over PARAMS/COLS on witness rows WIDXS; return
(VALUES SEP-PROG SCOL NEW-DEP) when a valid separator strictly increases dependency."
  (when (and params (>= budget 4000))
    (let* ((use-direct (and (eq :bool ret-tp) (<= (length widxs) 16)))
           (trows (loop for r in widxs
                        collect (cons (mapcar (lambda (c) (svref c r)) cols)
                                      (if use-direct
                                          (svref wanted r)
                                          (cell= (svref wanted r) pos-val)))))
           (stask (make-task :name 'why_fiber_sep :params params :returns :bool :rows trows))
           (sep-prog (bb-ask-self bb stask :budget budget :ledger ledger
                                  :grammar g-ops :library *library*
                                  :max-size 8 :use-evidence nil
                                  :tags '(:why :why-fiber-sep))))
      (when sep-prog
        (let* ((scol (eval-fiber-env-col sep-prog fib-sp vcols ledger))
               (new-dep (and scol (values-only-p scol)
                             (nth-value 1 (dependency wanted (cons scol lcols) m)))))
          (when (and new-dep (> new-dep old-dep))
            (values sep-prog scol new-dep)))))))

(defun reopen-parked-fiber-subproblem! (bb entry &key (budget 25000) ledger)
  "Stall-triggered Tier II shape/context-separator abduction on a dep < 1 parked fiber subproblem:
first tries an intrinsic %Q_CUR separator and falls back to relational (%Q_CUR, %Q_TAB) when needed.
Injects any dep-increasing separator into SUB, reopening SUB only once dep = 1 (re-parking up to 2
rounds when old-dep < new-dep < 1 so arithmetic enumeration never runs on underdetermined fibers)."
  (setf (getf entry :tried) t)
  (let* ((p (getf entry :parent))
         (sub (getf entry :sub))
         (q-var (getf entry :q-var))
         (q-col (getf entry :q-col))
         (qtab-var (getf entry :qtab-var))
         (qtab-col (getf entry :qtab-col))
         (vcols (getf entry :vcols))
         (wanted (getf entry :wanted))
         (ret-tp (getf entry :ret-tp))
         (fsubst-box (getf entry :fsubst-box))
         (old-dep (getf entry :dep 0))
         (fib-sp (problem-space sub))
         (m (space-n fib-sp))
         (lcols (mapcar #'cdr (problem-leaves sub))))
    (unless (and p sub (not (problem-solution p)) (>= m 2) (plusp budget))
      (return-from reopen-parked-fiber-subproblem! nil))
    (multiple-value-bind (groups count) (group-rows lcols m)
      (let ((rep (make-array count :initial-element nil))
            (widxs '())
            (pos-val nil))
        (dotimes (r m)
          (let* ((g (svref groups r))
                 (r0 (svref rep g)))
            (cond ((null r0) (setf (svref rep g) r))
                  ((not (cell= (svref wanted r0) (svref wanted r)))
                   (pushnew r0 widxs :test #'=)
                   (pushnew r widxs :test #'=)
                   (unless pos-val (setf pos-val (svref wanted r0)))))))
        (unless (and widxs pos-val) (return-from reopen-parked-fiber-subproblem! nil))
        (loop for r below m while (< (length widxs) 16)
              do (pushnew r widxs :test #'=))
        (setf widxs (sort widxs #'<))
        (let* ((g-ops (remove-if-not (lambda (nm) (gethash nm (kernel-opdefs *kernel*)))
                                     '(length at left right + - * mod = < both either not_b
                                       count_where filter map fold arg_min_or)))
               (rel-p (and qtab-var qtab-col
                           (some (lambda (r) (> (length (svref qtab-col r)) 1)) widxs)))
               (s0 (if ledger (ledger-total ledger) 0))
               (b1 (min 16000 (if rel-p (floor (* 2 budget) 3) (min 22000 budget)))))
          (multiple-value-bind (sep-prog scol new-dep)
              (multiple-value-bind (sp1 sc1 nd1)
                  (try-fiber-separator-self bb (list q-var) (list q-col) widxs wanted ret-tp pos-val
                                            g-ops fib-sp vcols lcols old-dep m b1 ledger)
                (if sp1
                    (values sp1 sc1 nd1)
                    (let ((rem (if ledger (max 0 (- budget (- (ledger-total ledger) s0))) (- budget b1))))
                      (when (and rel-p (>= rem 6000))
                        (try-fiber-separator-self bb (list q-var qtab-var) (list q-col qtab-col)
                                                  widxs wanted ret-tp pos-val g-ops
                                                  fib-sp vcols lcols old-dep m (min 14000 rem) ledger)))))
            (when sep-prog
              (let* ((fidx (length (car fsubst-box)))
                     (fv (var (intern (format nil "%LF~d" fidx) '#:lisploop2) :bool))
                     (bank (ensure-bank sub))
                     (new-lcols (append lcols (list scol)))
                     (rounds (1+ (or (getf entry :rounds) 0))))
                (setf (car fsubst-box) (append (car fsubst-box) (list (cons fv sep-prog)))
                      (problem-leaves sub) (append (problem-leaves sub) (list (cons fv scol)))
                      (bank-leaves bank) (append (bank-leaves bank) (list (cons (term-head fv) scol)))
                      (getf entry :dep) new-dep
                      (getf entry :rounds) rounds)
                (stage-or-enter-bank-leaf bank 2d0 fv scol nil nil)
                (cond ((= new-dep 1)
                       (let ((oroute (find :object (problem-routes p) :key #'route-name)))
                         (setf (problem-reason sub) nil
                               (problem-exhausted sub) nil
                               (problem-undetermined sub) nil
                               (problem-exhausted p) nil)
                         (when oroute (setf (route-status oroute) :open))))
                      (t
                       (publish-fiber-invariant-conflicts! fib-sp new-lcols wanted m)
                       (when (< rounds 2)
                         (setf (getf entry :tried) nil))))
                sep-prog))))))))

(defun object-space-route (p)
  (let ((bank (ensure-bank p))
        (rank (or (container-rank-and-elem (problem-type p)) 2))
        (checked nil) (active '()) (reserve '()) (parked '()) (n-alts 1))
    (flet ((promote-reopened! ()
             (when parked
               (let ((reopened (remove-if (lambda (pk) (closed-p (obj-pick-sub pk))) parked)))
                 (when reopened
                   (setf parked (remove-if-not (lambda (pk) (closed-p (obj-pick-sub pk))) parked)
                         active (append reopened active)))))))
      (make-route
       :name :object
       :cost (lambda ()
               (promote-reopened!)
               (let ((ready-lvl (if (= rank 1) 3 1)))
                 (cond ((not (hof-bank-ready-p p bank ready-lvl))
                        (max (if (= rank 1) 4000 0) (defer-behind-leaf-cost p (problem-n p))))
                       ((not checked) (if (= rank 1) 4000 (* 12 (problem-n p))))
                       (active (reduce #'min active :key (lambda (pk) (obj-pick-cost pk rank))))
                       ((and reserve (null (problem-held p)))
                        (reduce #'min reserve :key (lambda (pk) (obj-pick-cost pk rank))))
                       (t most-positive-fixnum))))
       :bound (lambda ()
                (promote-reopened!)
                (cond (active (reduce #'min active :key #'obj-pick-bound))
                      ((not checked) 4)
                      ((and reserve (null (problem-held p)))
                       (reduce #'min reserve :key #'obj-pick-bound))
                      (t most-positive-fixnum)))
       :step (lambda (budget)
               (block step
                 (unless (hof-bank-ready-p p bank (if (= rank 1) 3 1))
                   (return-from step :working))
                 (unless checked
                   (setf checked t)
                   (let* ((all (discover-quotient-lens-picks p (search-ledger *search*)))
                          (open-all (remove-if (lambda (pk) (closed-p (obj-pick-sub pk))) all)))
                     (setf n-alts (max 1 (length all))
                           parked (remove-if-not (lambda (pk) (closed-p (obj-pick-sub pk))) all)
                           active (remove 3 open-all :key #'obj-pick-mode :test #'=)
                           reserve (remove 3 open-all :key #'obj-pick-mode :test-not #'=))))
                 (promote-reopened!)
                 (when (and (null active) reserve (null (problem-held p)))
                   (setf active (shiftf reserve '())))
                 (if active
                     (setf active (step-one-lens-pick p rank active n-alts budget))
                     (charge (search-ledger *search*) :dependency 1))
                 (if (and (active-p p) (or active (and reserve (null (problem-held p)))))
                     :working :exhausted)))))))

(in-package #:lisploop2)

;;; 1-WL Relational Quotient & 2D Object-Space Layer
;;;
;;; References:
;;;   - docs/v2_kernel_assessment_and_experiments.md §4.3, §6.3, §7.4
;;;   - docs/arc_agi_2_deep_8pass_report.md §4.2 (compositional bbox coordinate pullbacks & rigid kinematics)
;;;   - docs/graph_isomorphism_20261211.md (1-WL colour refinement & McKay orbit-pruned space maps)
;;;   - docs/topological_synthesis.md (Connected components, spatial incidence, object quotients)
;;;   - docs/information_routing_and_experimentation.md §6.2 (CADET fiber determinization), §14.7 (Erlangen)
;;;
;;; Lifts 2D grid cells into quotient object spaces over an inferred modal vacuum background b_0
;;; (never hardcoding 0) under four level-agnostic quotient modes:
;;;   0 : 4-connected monochrome foreground components
;;;   1 : 8-connected monochrome foreground components
;;;   2 : 8-connected multi-color foreground components
;;;   3 : GROUP-ROWS color-equivalence quotient (:COLOR-QUOTIENT)
;;;
;;; Exposes five non-enumerated higher-order construct operators (outside *GRAMMAR*, so forward
;;; leaf-bank branching factor delta-b_fwd = 0 on every scalar and sequence problem):
;;;   (obj_select  mode pred         grid) : unaltered cropped subgrid of selected component
;;;   (obj_recolor mode mapper       grid) : 1-WL shape-isomorphic component recoloring
;;;   (obj_keep    mode pred         grid) : injective foreground sub-collection filtering
;;;   (obj_patch   mode pred mapper  grid) : local/ambient chart pullback (i, j, r, c) over selected bbox
;;;   (obj_move    mode dr-fn dc-fn  grid) : rigid shape-preserving 2D kinematics (r + dr, c + dc)

(defstruct obj2d
  color          ; integer color symbol (or -1 for multi-color component)
  mass           ; foreground pixel count
  min-r max-r    ; bounding-box row span [min-r..max-r]
  min-c max-c    ; bounding-box col span [min-c..max-c]
  h w            ; bounding-box height and width
  pixels         ; list of (r . c) coordinates in parent grid
  norm-mask      ; HxW 0/1 translation-invariant occupancy mask
  crop-grid)     ; HxW cropped subgrid extracted from parent grid

(defparameter *object-feature-count* 20
  "Cardinality of the per-object relational invariant tuple V0 : (:SEQ :INT), ordered from
highest Erlangen E(2) x S_{Sigma\\{b_0}} symmetry invariance down to raw canvas coordinates & ray metrics:
   0:color_freq 1:shape_freq 2:mass_rank_desc 3:mass_rank_asc
   4:color 5:mass 6:h_rank_desc 7:w_rank_desc
   8:h 9:w 10:area 11:hollow 12:touch_deg 13:ncolors
   14:min_r 15:min_c 16:up_clear 17:down_clear 18:left_clear 19:right_clear.")

(defun rect-2d-int-grid-p (grid &optional (max-dim 64))
  "Return (VALUES H W) when GRID is a non-empty rectangular 2D simple-vector of integers within MAX-DIM."
  (when (and (simple-vector-p grid) (<= 1 (length grid) max-dim))
    (let ((r0 (svref grid 0)))
      (when (and (simple-vector-p r0) (<= 1 (length r0) max-dim))
        (let ((h (length grid)) (w (length r0)))
          (when (every (lambda (row)
                         (and (simple-vector-p row) (= (length row) w)
                              (every #'integerp row)))
                       grid)
            (values h w)))))))

(defun infer-grid-modal-bg (grid &optional forced-bg)
  "Infer modal background symbol b_0 of rectangular 2D integer GRID (never hardcoding 0)."
  (if forced-bg
      forced-bg
      (grid-modal-atom grid)))

(defun make-obj2d-from-pixels (grid pix color)
  "Construct an OBJ2D record, normalized shape mask, and cropped subgrid from pixel list PIX."
  (let* ((min-r (reduce #'min pix :key #'car))
         (max-r (reduce #'max pix :key #'car))
         (min-c (reduce #'min pix :key #'cdr))
         (max-c (reduce #'max pix :key #'cdr))
         (oh (1+ (- max-r min-r)))
         (ow (1+ (- max-c min-c)))
         (nmask (coerce (loop for i below oh collect (make-array ow :initial-element 0))
                        'simple-vector))
         (crop (coerce (loop for i below oh
                             collect (subseq (svref grid (+ min-r i)) min-c (+ min-c ow)))
                       'simple-vector)))
    (dolist (rc pix)
      (setf (svref (svref nmask (- (car rc) min-r)) (- (cdr rc) min-c)) 1))
    (make-obj2d :color color :mass (length pix)
                :min-r min-r :max-r max-r :min-c min-c :max-c max-c
                :h oh :w ow :pixels pix :norm-mask nmask :crop-grid crop)))

(defun extract-color-quotient-objects (grid h w bg-sym)
  "Mode 3: pure color-equivalence quotient of non-BG-SYM pixels, ordered deterministically by color."
  (let ((by-c (make-hash-table :test 'eql)) (objs '()))
    (dotimes (r h)
      (dotimes (c w)
        (let ((v (svref (svref grid r) c)))
          (when (/= v bg-sym)
            (push (cons r c) (gethash v by-c))))))
    (maphash (lambda (cval pix)
               (push (make-obj2d-from-pixels grid (nreverse pix) cval) objs))
             by-c)
    (sort objs #'< :key #'obj2d-color)))

(defun bfs-grid-component (grid h w r0 c0 cval bg-sym vis dirs multicolor)
  "Flood-fill one 4- or 8-connected foreground component starting at (R0, C0)."
  (let ((q (list (cons r0 c0))) (pix '()) (same-c t))
    (setf (aref vis r0 c0) 1)
    (loop while q do
      (destructuring-bind (r . c) (pop q)
        (push (cons r c) pix)
        (unless (= (svref (svref grid r) c) cval) (setf same-c nil))
        (dolist (d dirs)
          (let ((nr (+ r (car d))) (nc (+ c (cdr d))))
            (when (and (< -1 nr h) (< -1 nc w) (zerop (aref vis nr nc)))
              (let ((nv (svref (svref grid nr) nc)))
                (when (and (/= nv bg-sym) (or multicolor (= nv cval)))
                  (setf (aref vis nr nc) 1)
                  (push (cons nr nc) q))))))))
    (values (nreverse pix) same-c)))

(defun extract-grid-objects (grid &key bg (mode 0) (max-dim 64))
  "Extract foreground OBJ2D components from 2D GRID under quotient MODE in {0, 1, 2, 3}.
Returns (VALUES OBJS BG-SYM), or (VALUES NIL 0) when GRID is not rectangular within MAX-DIM."
  (multiple-value-bind (h w) (rect-2d-int-grid-p grid max-dim)
    (unless (and h w (<= 0 mode 3))
      (return-from extract-grid-objects (values '() 0)))
    (let ((bg-sym (infer-grid-modal-bg grid bg)))
      (when (= mode 3)
        (return-from extract-grid-objects
          (values (extract-color-quotient-objects grid h w bg-sym) bg-sym)))
      (let ((vis (make-array (list h w) :element-type 'bit :initial-element 0))
            (multicolor (= mode 2))
            (dirs (if (>= mode 1)
                      '((-1 . -1) (-1 . 0) (-1 . 1) (0 . -1) (0 . 1) (1 . -1) (1 . 0) (1 . 1))
                      '((-1 . 0) (1 . 0) (0 . -1) (0 . 1))))
            (objs '()))
        (dotimes (r0 h (values (nreverse objs) bg-sym))
          (dotimes (c0 w)
            (let ((cval (svref (svref grid r0) c0)))
              (when (and (zerop (aref vis r0 c0)) (/= cval bg-sym))
                (multiple-value-bind (pix same-c)
                    (bfs-grid-component grid h w r0 c0 cval bg-sym vis dirs multicolor)
                  (push (make-obj2d-from-pixels grid pix (if same-c cval -1)) objs))))))))))

(defun objs-touching-4-p (a b)
  "True when OBJ2D components A and B share at least one 4-adjacent pixel pair."
  (and (<= (max 0 (- (max (obj2d-min-r a) (obj2d-min-r b))
                     (min (obj2d-max-r a) (obj2d-max-r b))))
           1)
       (<= (max 0 (- (max (obj2d-min-c a) (obj2d-min-c b))
                     (min (obj2d-max-c a) (obj2d-max-c b))))
           1)
       (some (lambda (pa)
               (some (lambda (pb)
                       (= 1 (+ (abs (- (car pa) (car pb))) (abs (- (cdr pa) (cdr pb))))))
                     (obj2d-pixels b)))
             (obj2d-pixels a))))

(defun count-crop-fg-colors (crop bg-sym)
  "Count distinct non-BG-SYM integer symbols inside cropped subgrid CROP."
  (let ((ht (make-hash-table :test 'eql)))
    (loop for row across crop do
      (loop for x across row when (/= x bg-sym) do (setf (gethash x ht) t)))
    (hash-table-count ht)))

(defun ray-dir-clearance (pix idx owner h w dr dc)
  "Maximal rigid lattice translation step d >= 0 along (DR, DC) through modal vacuum or self IDX."
  (let ((d 0))
    (loop
      (let ((nd (1+ d)))
        (unless (every (lambda (rc)
                         (let ((nr (+ (car rc) (* nd dr)))
                               (nc (+ (cdr rc) (* nd dc))))
                           (and (< -1 nr h) (< -1 nc w)
                                (let ((ow (aref owner nr nc)))
                                  (or (= ow -1) (= ow idx))))))
                       pix)
          (return d))
        (setf d nd)))))

(defun compute-object-clearances (objs grid bg-sym)
  "Compute 4-directional Euclidean free-flight clearances #(UP DOWN LEFT RIGHT) for each OBJ2D."
  (multiple-value-bind (h w) (and grid (rect-2d-int-grid-p grid))
    (if (not (and h w objs))
        (make-list (length objs) :initial-element #(0 0 0 0))
        (let ((owner (make-array (list h w) :element-type 'fixnum :initial-element -1)))
          (dotimes (r h)
            (dotimes (c w)
              (when (/= (svref (svref grid r) c) bg-sym)
                (setf (aref owner r c) -2))))
          (loop for o in objs for idx from 0 do
            (dolist (rc (obj2d-pixels o))
              (setf (aref owner (car rc) (cdr rc)) idx)))
          (loop for o in objs for idx from 0
                for pix = (obj2d-pixels o)
                collect (vector (ray-dir-clearance pix idx owner h w -1 0)
                                (ray-dir-clearance pix idx owner h w 1 0)
                                (ray-dir-clearance pix idx owner h w 0 -1)
                                (ray-dir-clearance pix idx owner h w 0 1)))))))

(defun compute-object-feature-vectors (objs bg-sym &optional grid)
  "Compute the 20-slot Erlangen-ordered relational, topological & ray-clearance vector (:SEQ :INT)
for each OBJ2D in OBJS (translation/palette-invariant relational ranks first, coordinates/rays last)."
  (let ((clears (compute-object-clearances objs grid bg-sym)))
    (loop for o in objs
          for cl in clears
          for area = (* (obj2d-h o) (obj2d-w o))
          collect
          (vector (count (obj2d-color o) objs :key #'obj2d-color :test #'=)
                  (count (obj2d-norm-mask o) objs :key #'obj2d-norm-mask :test #'cell=)
                  (1+ (count-if (lambda (b) (> (obj2d-mass b) (obj2d-mass o))) objs))
                  (1+ (count-if (lambda (b) (< (obj2d-mass b) (obj2d-mass o))) objs))
                  (obj2d-color o)
                  (obj2d-mass o)
                  (1+ (count-if (lambda (b) (> (obj2d-h b) (obj2d-h o))) objs))
                  (1+ (count-if (lambda (b) (> (obj2d-w b) (obj2d-w o))) objs))
                  (obj2d-h o)
                  (obj2d-w o)
                  area
                  (- area (obj2d-mass o))
                  (count-if (lambda (b) (and (not (eq o b)) (objs-touching-4-p o b))) objs)
                  (count-crop-fg-colors (obj2d-crop-grid o) bg-sym)
                  (obj2d-min-r o)
                  (obj2d-min-c o)
                  (svref cl 0)
                  (svref cl 1)
                  (svref cl 2)
                  (svref cl 3)))))

;;; --- First-class non-enumerated higher-order construct operators ---

(defun eval-obj-select-op (mode pred grid)
  (multiple-value-bind (h w) (rect-2d-int-grid-p grid)
    (unless (and h w (<= 0 mode 3))
      (return-from eval-obj-select-op (make-fault 'obj_select (list mode grid))))
    (when (> (incf *spent* (* h w)) *fuel*)
      (return-from eval-obj-select-op *fuel-out*))
    (multiple-value-bind (objs bg) (extract-grid-objects grid :mode mode)
      (when (or (null objs) (> (length objs) 1024))
        (return-from eval-obj-select-op (make-fault 'obj_select (list mode grid))))
      (let ((fvecs (compute-object-feature-vectors objs bg grid))
            (picked '()))
        (loop for o in objs for fv in fvecs do
          (let ((keep (apply-fn pred fv)))
            (when (status-p keep) (return-from eval-obj-select-op keep))
            (when keep (push (obj2d-crop-grid o) picked))))
        (if (and picked (every (lambda (g) (cell= g (first picked))) (rest picked)))
            (first picked)
            (make-fault 'obj_select (list mode grid)))))))

(defun eval-obj-recolor-op (mode mapper grid)
  (multiple-value-bind (h w) (rect-2d-int-grid-p grid)
    (unless (and h w (<= 0 mode 3))
      (return-from eval-obj-recolor-op (make-fault 'obj_recolor (list mode grid))))
    (when (> (incf *spent* (* h w)) *fuel*)
      (return-from eval-obj-recolor-op *fuel-out*))
    (multiple-value-bind (objs bg) (extract-grid-objects grid :mode mode)
      (when (or (null objs) (> (length objs) 1024))
        (return-from eval-obj-recolor-op (make-fault 'obj_recolor (list mode grid))))
      (let ((fvecs (compute-object-feature-vectors objs bg grid))
            (out (map 'simple-vector #'copy-seq grid)))
        (loop for o in objs for fv in fvecs do
          (let ((nc (apply-fn mapper fv)))
            (when (status-p nc) (return-from eval-obj-recolor-op nc))
            (unless (integerp nc)
              (return-from eval-obj-recolor-op (make-fault 'obj_recolor (list mode nc))))
            (dolist (rc (obj2d-pixels o))
              (setf (svref (svref out (car rc)) (cdr rc)) nc))))
        out))))

(defun eval-obj-keep-op (mode pred grid)
  (multiple-value-bind (h w) (rect-2d-int-grid-p grid)
    (unless (and h w (<= 0 mode 3))
      (return-from eval-obj-keep-op (make-fault 'obj_keep (list mode grid))))
    (when (> (incf *spent* (* h w)) *fuel*)
      (return-from eval-obj-keep-op *fuel-out*))
    (multiple-value-bind (objs bg) (extract-grid-objects grid :mode mode)
      (when (or (null objs) (> (length objs) 1024))
        (return-from eval-obj-keep-op (make-fault 'obj_keep (list mode grid))))
      (let ((fvecs (compute-object-feature-vectors objs bg grid))
            (kept '()))
        (loop for o in objs for fv in fvecs do
          (let ((keep (apply-fn pred fv)))
            (when (status-p keep) (return-from eval-obj-keep-op keep))
            (when keep (push o kept))))
        (if (null kept)
            (make-fault 'obj_keep (list mode grid))
            (let ((out (coerce (loop repeat h collect (make-array w :initial-element bg))
                               'simple-vector)))
              (dolist (o (nreverse kept) out)
                (dolist (rc (obj2d-pixels o))
                  (let ((r (car rc)) (c (cdr rc)))
                    (setf (svref (svref out r) c) (svref (svref grid r) c)))))))))))

(defun eval-obj-patch-op (mode pred mapper grid)
  (multiple-value-bind (h w) (rect-2d-int-grid-p grid)
    (unless (and h w (<= 0 mode 3))
      (return-from eval-obj-patch-op (make-fault 'obj_patch (list mode grid))))
    (when (> (incf *spent* (* h w)) *fuel*)
      (return-from eval-obj-patch-op *fuel-out*))
    (multiple-value-bind (objs bg) (extract-grid-objects grid :mode mode)
      (when (or (null objs) (> (length objs) 1024))
        (return-from eval-obj-patch-op (make-fault 'obj_patch (list mode grid))))
      (let ((fvecs (compute-object-feature-vectors objs bg grid))
            (picked '()))
        (loop for o in objs for fv in fvecs do
          (let ((keep (apply-fn pred fv)))
            (when (status-p keep) (return-from eval-obj-patch-op keep))
            (when keep
              (let* ((oh (obj2d-h o)) (ow (obj2d-w o))
                     (r0 (obj2d-min-r o)) (c0 (obj2d-min-c o))
                     (sub (make-array oh)))
                (when (> (incf *spent* (* oh ow)) *fuel*)
                  (return-from eval-obj-patch-op *fuel-out*))
                (dotimes (i oh)
                  (let ((row (make-array ow)))
                    (dotimes (j ow)
                      (let ((v (apply-fn mapper i j (+ r0 i) (+ c0 j))))
                        (when (status-p v) (return-from eval-obj-patch-op v))
                        (unless (integerp v)
                          (return-from eval-obj-patch-op (make-fault 'obj_patch (list mode v))))
                        (setf (svref row j) v)))
                    (setf (svref sub i) row)))
                (push sub picked)))))
        (if (and picked (every (lambda (g) (cell= g (first picked))) (rest picked)))
            (first picked)
            (make-fault 'obj_patch (list mode grid)))))))

(defun eval-obj-move-op (mode dr-fn dc-fn grid)
  (multiple-value-bind (h w) (rect-2d-int-grid-p grid)
    (unless (and h w (<= 0 mode 2))
      (return-from eval-obj-move-op (make-fault 'obj_move (list mode grid))))
    (when (> (incf *spent* (* h w)) *fuel*)
      (return-from eval-obj-move-op *fuel-out*))
    (multiple-value-bind (objs bg) (extract-grid-objects grid :mode mode)
      (when (or (null objs) (> (length objs) 128))
        (return-from eval-obj-move-op (make-fault 'obj_move (list mode grid))))
      (let ((fvecs (compute-object-feature-vectors objs bg grid))
            (out (coerce (loop repeat h collect (make-array w :initial-element bg))
                         'simple-vector)))
        (loop for o in objs for fv in fvecs do
          (let ((dr (apply-fn dr-fn fv)))
            (when (status-p dr) (return-from eval-obj-move-op dr))
            (let ((dc (apply-fn dc-fn fv)))
              (when (status-p dc) (return-from eval-obj-move-op dc))
              (unless (and (integerp dr) (integerp dc))
                (return-from eval-obj-move-op (make-fault 'obj_move (list mode dr dc))))
              (dolist (rc (obj2d-pixels o))
                (let ((nr (+ (car rc) dr)) (nc (+ (cdr rc) dc)))
                  (unless (and (< -1 nr h) (< -1 nc w))
                    (return-from eval-obj-move-op (make-fault 'obj_move (list mode nr nc))))
                  (setf (svref (svref out nr) nc) (svref (svref grid (car rc)) (cdr rc))))))))
        out))))

(defop obj_select (:int (:fn ((:seq :int)) :bool) (:seq (:seq :int))) (:seq (:seq :int))
  (mode pred grid)
  (eval-obj-select-op mode pred grid))

(defop obj_recolor (:int (:fn ((:seq :int)) :int) (:seq (:seq :int))) (:seq (:seq :int))
  (mode mapper grid)
  (eval-obj-recolor-op mode mapper grid))

(defop obj_keep (:int (:fn ((:seq :int)) :bool) (:seq (:seq :int))) (:seq (:seq :int))
  (mode pred grid)
  (eval-obj-keep-op mode pred grid))

(defop obj_patch (:int (:fn ((:seq :int)) :bool) (:fn (:int :int :int :int) :int) (:seq (:seq :int)))
  (:seq (:seq :int))
  (mode pred mapper grid)
  (eval-obj-patch-op mode pred mapper grid))

(defop obj_move (:int (:fn ((:seq :int)) :int) (:fn ((:seq :int)) :int) (:seq (:seq :int)))
  (:seq (:seq :int))
  (mode dr-fn dc-fn grid)
  (eval-obj-move-op mode dr-fn dc-fn grid))

;;; --- 1-WL Object Relational Space & Morphism Fiber Determinization ---

(defun build-object-relational-space (objs &key (include-color t) (include-pos nil))
  "Lift OBJ2D list OBJS into a store.lisp SPACE, initial unary columns, and 6 binary incidence
relations (same-row-band, same-col-band, touching-4, taller, more-massive, same-shape) for
WL-REFINE and FIND-SPACE-MAP (docs/graph_isomorphism_20261211.md; docs/topological_synthesis.md)."
  (let* ((n (length objs))
         (sp (make-space n :name :obj2d))
         (v (coerce objs 'simple-vector))
         (init (append (if include-color (list (map 'simple-vector #'obj2d-color v)) '())
                       (if include-pos
                           (list (map 'simple-vector #'obj2d-min-r v)
                                 (map 'simple-vector #'obj2d-min-c v))
                           '())
                       (list (map 'simple-vector #'obj2d-norm-mask v)
                             (map 'simple-vector #'obj2d-mass v)
                             (map 'simple-vector #'obj2d-h v)
                             (map 'simple-vector #'obj2d-w v)))))
    (flet ((mk-rel (pred)
             (let ((srcs '()) (dsts '()))
               (dotimes (i n)
                 (dotimes (j n)
                   (when (and (/= i j) (funcall pred (svref v i) (svref v j)))
                     (push i srcs) (push j dsts))))
               (cons (coerce (nreverse srcs) 'simple-vector)
                     (coerce (nreverse dsts) 'simple-vector)))))
      (values sp init
              (list (mk-rel (lambda (a b) (<= (max (obj2d-min-r a) (obj2d-min-r b))
                                              (min (obj2d-max-r a) (obj2d-max-r b)))))
                    (mk-rel (lambda (a b) (<= (max (obj2d-min-c a) (obj2d-min-c b))
                                              (min (obj2d-max-c a) (obj2d-max-c b)))))
                    (mk-rel #'objs-touching-4-p)
                    (mk-rel (lambda (a b) (> (obj2d-h a) (obj2d-h b))))
                    (mk-rel (lambda (a b) (> (obj2d-mass a) (obj2d-mass b))))
                    (mk-rel (lambda (a b) (cell= (obj2d-norm-mask a) (obj2d-norm-mask b)))))))))

(defun determinize-obj-select-mode (gcol target mode ledger)
  "When every training output grid TARGET[r] equals the cropped subgrid of >= 1 component of GCOL[r]
under quotient MODE, return (OBJ_SELECT MODE COUNTS ALL-FVECS WANTED-BOOL :BOOL)."
  (let ((n (length gcol))
        (counts (make-array (length gcol)))
        (all-fvecs '())
        (wanted '())
        (any-proper nil))
    (dotimes (r n)
      (let ((gin (svref gcol r)) (gout (svref target r)))
        (multiple-value-bind (h w) (rect-2d-int-grid-p gin 48)
          (unless (and h w) (return-from determinize-obj-select-mode nil))
          (charge ledger :dependency (* h w))
          (multiple-value-bind (objs bg) (extract-grid-objects gin :mode mode :max-dim 48)
            (unless (and (<= 1 (length objs) 600)
                         (some (lambda (o) (cell= gout (obj2d-crop-grid o))) objs))
              (return-from determinize-obj-select-mode nil))
            (when (or (> (length objs) 1)
                      (/= h (length gout))
                      (/= w (length (svref gout 0))))
              (setf any-proper t))
            (setf (svref counts r) (length objs))
            (dolist (fv (compute-object-feature-vectors objs bg gin))
              (push fv all-fvecs))
            (dolist (o objs)
              (push (and (cell= gout (obj2d-crop-grid o)) t) wanted))))))
    (when any-proper
      (list 'obj_select mode counts (nreverse all-fvecs)
            (coerce (nreverse wanted) 'simple-vector) :bool))))

(defun verify-recolored-grid-p (gin gout oin vout perm)
  "Verify that 1-WL object isomorphism PERM preserves masks/positions and reconstructs GOUT on GIN."
  (let ((painted (map 'simple-vector #'copy-seq gin))
        (tcolors '()))
    (loop for o in oin for i from 0
          for matched = (svref vout (svref perm i)) do
            (unless (and (>= (obj2d-color matched) 0)
                         (= (obj2d-min-r o) (obj2d-min-r matched))
                         (= (obj2d-min-c o) (obj2d-min-c matched))
                         (cell= (obj2d-norm-mask o) (obj2d-norm-mask matched)))
              (return-from verify-recolored-grid-p nil))
            (let ((nc (obj2d-color matched)))
              (push nc tcolors)
              (dolist (rc (obj2d-pixels o))
                (setf (svref (svref painted (car rc)) (cdr rc)) nc))))
    (when (cell= painted gout)
      (nreverse tcolors))))

(defun determinize-obj-recolor-mode (gcol target mode ledger)
  "Use 1-WL FIND-SPACE-MAP (:MODE :ISOMORPHISM) to align S_{in,r} -> S_{out,r} on each training row
and materialize the exact |fiber| = 1 target color column on (\bigsqcup_r S_{in,r})."
  (let ((n (length gcol))
        (counts (make-array (length gcol)))
        (all-fvecs '())
        (wanted '())
        (any-changed nil)
        (any-multi nil))
    (dotimes (r n)
      (let ((gin (svref gcol r)) (gout (svref target r)))
        (multiple-value-bind (h w) (rect-2d-int-grid-p gin 48)
          (multiple-value-bind (ho wo) (rect-2d-int-grid-p gout 48)
            (unless (and h w ho wo (= h ho) (= w wo))
              (return-from determinize-obj-recolor-mode nil))
            (unless (cell= gin gout) (setf any-changed t))
            (charge ledger :dependency (* h w))
            (multiple-value-bind (oin bg) (extract-grid-objects gin :mode mode :max-dim 48)
              (let ((oout (extract-grid-objects gout :bg bg :mode mode :max-dim 48)))
                (unless (and (<= 1 (length oin) 96) (= (length oin) (length oout)))
                  (return-from determinize-obj-recolor-mode nil))
                (if (>= (length oin) 2) (setf any-multi t))
                (multiple-value-bind (sp-in init-in rels-in)
                    (build-object-relational-space oin :include-color nil :include-pos t)
                  (multiple-value-bind (sp-out init-out rels-out)
                      (build-object-relational-space oout :include-color nil :include-pos t)
                    (let* ((res (find-space-map sp-in sp-out init-in init-out rels-in rels-out
                                                :mode :isomorphism :max-backtracks 256 :ledger ledger))
                           (perm (and (eq :isomorphic (getf res :status)) (getf res :map)))
                           (tcolors (and perm (verify-recolored-grid-p gin gout oin
                                                                       (coerce oout 'simple-vector) perm))))
                      (unless tcolors (return-from determinize-obj-recolor-mode nil))
                      (setf (svref counts r) (length oin))
                      (dolist (fv (compute-object-feature-vectors oin bg gin))
                        (push fv all-fvecs))
                      (dolist (c tcolors) (push c wanted)))))))))))
    (when (and any-changed (or any-multi (>= n 3)))
      (list 'obj_recolor mode counts (nreverse all-fvecs)
            (coerce (nreverse wanted) 'simple-vector) :int))))

(defun determinize-obj-keep-mode (gcol target mode ledger)
  "When GOUT[r] equals an exact non-empty in-place sub-collection of OIN[r] over modal vacuum BG
(certified injective on S_{out,r} -> S_{in,r}), materialize the exact Boolean keep column."
  (let ((n (length gcol))
        (counts (make-array (length gcol)))
        (all-fvecs '())
        (wanted '())
        (any-dropped nil))
    (dotimes (r n)
      (let ((gin (svref gcol r)) (gout (svref target r)))
        (multiple-value-bind (h w) (rect-2d-int-grid-p gin 48)
          (multiple-value-bind (ho wo) (rect-2d-int-grid-p gout 48)
            (unless (and h w ho wo (= h ho) (= w wo))
              (return-from determinize-obj-keep-mode nil))
            (charge ledger :dependency (* h w))
            (multiple-value-bind (oin bg) (extract-grid-objects gin :mode mode :max-dim 48)
              (unless (<= 2 (length oin) 600)
                (return-from determinize-obj-keep-mode nil))
              (let ((kept '()) (flags '())
                    (painted (coerce (loop repeat h collect (make-array w :initial-element bg))
                                     'simple-vector)))
                (dolist (o oin)
                  (let ((intact (every (lambda (rc)
                                         (let ((rr (car rc)) (cc (cdr rc)))
                                           (= (svref (svref gout rr) cc)
                                              (svref (svref gin rr) cc))))
                                       (obj2d-pixels o))))
                    (push intact flags)
                    (when intact
                      (push o kept)
                      (dolist (rc (obj2d-pixels o))
                        (let ((rr (car rc)) (cc (cdr rc)))
                          (setf (svref (svref painted rr) cc)
                                (svref (svref gin rr) cc)))))))
                (unless (and kept (cell= painted gout))
                  (return-from determinize-obj-keep-mode nil))
                (when (< (length kept) (length oin))
                  (setf any-dropped t)
                  (multiple-value-bind (sp-k init-k)
                      (build-object-relational-space (nreverse kept) :include-color t :include-pos t)
                    (multiple-value-bind (sp-in init-in)
                        (build-object-relational-space oin :include-color t :include-pos t)
                      (unless (eq :injective
                                  (getf (find-space-map sp-k sp-in init-k init-in '() '()
                                                        :mode :injective :max-backtracks 128 :ledger ledger)
                                        :status))
                        (return-from determinize-obj-keep-mode nil)))))
                (setf (svref counts r) (length oin))
                (dolist (fv (compute-object-feature-vectors oin bg gin))
                  (push fv all-fvecs))
                (dolist (fl (nreverse flags)) (push fl wanted))))))))
    (when any-dropped
      (list 'obj_keep mode counts (nreverse all-fvecs)
            (coerce (nreverse wanted) 'simple-vector) :bool))))

(defun pick-unique-patch-stars (row-dim-cands)
  "Select a unique (OBJ . FV) per training row when either |CANDS[r]| = 1 on all rows or a single
Erlangen invariant slot k in [0..13] takes a conserved constant value across all rows."
  (cond ((every (lambda (cs) (= 1 (length cs))) row-dim-cands)
         (mapcar #'first row-dim-cands))
        (t (loop for k below 14
                 for vals = (mapcar #'cdr
                                    (remove-if-not (lambda (of)
                                                     (= 1 (count (svref (cdr of) k) (first row-dim-cands)
                                                                 :key (lambda (x) (svref (cdr x) k)) :test #'=)))
                                                   (first row-dim-cands)))
                 thereis (loop for fv0 in vals
                               for cval = (svref fv0 k)
                               for picks = (loop for cs in row-dim-cands
                                                 for hits = (remove cval cs
                                                                    :key (lambda (of) (svref (cdr of) k))
                                                                    :test-not #'=)
                                                 when (= 1 (length hits)) collect (first hits))
                               when (= (length picks) (length row-dim-cands))
                                 return picks)))))

(defun determinize-obj-patch-mode (gcol target mode ledger)
  "When every training output grid TARGET[r] has dimensions matching a unique/invariant-distinguished
component bbox (H_out, W_out) = (h(o*), w(o*)) != (H_in, W_in) without already being a verbatim crop,
return (:PATCH MODE COUNTS ALL-FVECS WANTED-BOOL STARS)."
  (let ((n (length gcol))
        (counts (make-array (length gcol)))
        (row-objs '())
        (row-fvecs '())
        (row-cands '())
        (any-noncrop nil))
    (dotimes (r n)
      (let ((gin (svref gcol r)) (gout (svref target r)))
        (multiple-value-bind (h w) (rect-2d-int-grid-p gin 48)
          (multiple-value-bind (ho wo) (rect-2d-int-grid-p gout 48)
            (unless (and h w ho wo (or (/= h ho) (/= w wo)))
              (return-from determinize-obj-patch-mode nil))
            (charge ledger :dependency (* h w))
            (multiple-value-bind (objs bg) (extract-grid-objects gin :mode mode :max-dim 48)
              (unless (<= 1 (length objs) 600)
                (return-from determinize-obj-patch-mode nil))
              (let* ((fvecs (compute-object-feature-vectors objs bg gin))
                     (cands (loop for o in objs for fv in fvecs
                                  when (and (= (obj2d-h o) ho) (= (obj2d-w o) wo))
                                    collect (cons o fv))))
                (unless cands (return-from determinize-obj-patch-mode nil))
                (unless (some (lambda (of) (cell= gout (obj2d-crop-grid (car of)))) cands)
                  (setf any-noncrop t))
                (setf (svref counts r) (length objs))
                (push objs row-objs)
                (push fvecs row-fvecs)
                (push cands row-cands)))))))
    (when any-noncrop
      (let ((stars (pick-unique-patch-stars (nreverse row-cands))))
        (when stars
          (let ((all-fvecs '()) (wanted '()))
            (loop for objs in (nreverse row-objs)
                  for fvecs in (nreverse row-fvecs)
                  for st in stars do
                    (dolist (fv fvecs) (push fv all-fvecs))
                    (dolist (o objs) (push (and (eq o (car st)) t) wanted)))
            (list 'obj_patch mode counts (nreverse all-fvecs)
                  (coerce (nreverse wanted) 'simple-vector)
                  (mapcar #'car stars))))))))

(defun same-translated-pixels-p (gin gout a b)
  "True when component A on GIN translates rigidly to component B on GOUT preserving all pixel colors."
  (and (= (obj2d-color a) (obj2d-color b))
       (= (obj2d-mass a) (obj2d-mass b))
       (= (obj2d-h a) (obj2d-h b))
       (= (obj2d-w a) (obj2d-w b))
       (let ((dr (- (obj2d-min-r b) (obj2d-min-r a)))
             (dc (- (obj2d-min-c b) (obj2d-min-c a))))
         (every (lambda (rc)
                  (= (svref (svref gin (car rc)) (cdr rc))
                     (svref (svref gout (+ (car rc) dr)) (+ (cdr rc) dc))))
                (obj2d-pixels a)))))

(defun determinize-obj-move-mode (gcol target mode ledger)
  "When every GOUT[r] is an exact rigid translation of OIN[r] over modal vacuum BG, materialize
the exact |fiber| = 1 displacement columns (WANTED-DR, WANTED-DC) on (\bigsqcup_r S_{in,r})."
  (let ((n (length gcol))
        (counts (make-array (length gcol)))
        (all-fvecs '())
        (w-dr '())
        (w-dc '())
        (any-moved nil))
    (dotimes (r n)
      (let ((gin (svref gcol r)) (gout (svref target r)))
        (multiple-value-bind (h w) (rect-2d-int-grid-p gin 48)
          (multiple-value-bind (ho wo) (rect-2d-int-grid-p gout 48)
            (unless (and h w ho wo (= h ho) (= w wo))
              (return-from determinize-obj-move-mode nil))
            (charge ledger :dependency (* h w))
            (multiple-value-bind (oin bg) (extract-grid-objects gin :mode mode :max-dim 48)
              (let ((oout (extract-grid-objects gout :bg bg :mode mode :max-dim 48)))
                (unless (and (<= 1 (length oin) 32) (= (length oin) (length oout)))
                  (return-from determinize-obj-move-mode nil))
                (let ((vout (coerce oout 'simple-vector))
                      (used (make-array (length oout) :initial-element nil))
                      (painted (coerce (loop repeat h collect (make-array w :initial-element bg))
                                       'simple-vector))
                      (drs '()) (dcs '()))
                  (dolist (a oin)
                    (let ((j (loop for idx below (length vout)
                                   when (and (not (svref used idx))
                                             (same-translated-pixels-p gin gout a (svref vout idx)))
                                     return idx)))
                      (unless j (return-from determinize-obj-move-mode nil))
                      (setf (svref used j) t)
                      (let* ((b (svref vout j))
                             (dr (- (obj2d-min-r b) (obj2d-min-r a)))
                             (dc (- (obj2d-min-c b) (obj2d-min-c a))))
                        (when (or (/= dr 0) (/= dc 0)) (setf any-moved t))
                        (push dr drs) (push dc dcs)
                        (dolist (rc (obj2d-pixels a))
                          (setf (svref (svref painted (+ (car rc) dr)) (+ (cdr rc) dc))
                                (svref (svref gin (car rc)) (cdr rc)))))))
                  (unless (cell= painted gout)
                    (return-from determinize-obj-move-mode nil))
                  (setf (svref counts r) (length oin))
                  (dolist (fv (compute-object-feature-vectors oin bg gin))
                    (push fv all-fvecs))
                  (dolist (d (nreverse drs)) (push d w-dr))
                  (dolist (d (nreverse dcs)) (push d w-dc)))))))))
    (when any-moved
      (list 'obj_move mode counts (nreverse all-fvecs)
            (coerce (nreverse w-dr) 'simple-vector)
            (coerce (nreverse w-dc) 'simple-vector)))))

;;; --- Child Problem Construction & Multi-Stage Top-Down OBJECT-SPACE-ROUTE ---

(defun object-feature-vars ()
  (loop for k below *object-feature-count*
        collect (var (intern (format nil "%OBJF~d" k) '#:lisploop2) :int)))

(defun build-object-fn-lam (fvars sub-sol p)
  (let* ((v0 (bound-var 0 '(:seq :int)))
         (fsubst (loop for fv in fvars for k from 0
                       collect (cons fv (app 'at v0 (const k :int)))))
         (body (substitute-term sub-sol fsubst))
         (pvars (mapcar (lambda (cv) (term-head (car cv))) (context-variables p))))
    (canonical-term (lam (list v0) body) 0 (union pvars *reserved-inputs*))))

(defun build-object-term-from-sub (op-name mode xvar fvars sub-sol p)
  (let* ((fn-lam (build-object-fn-lam fvars sub-sol p))
         (pvars (mapcar (lambda (cv) (term-head (car cv))) (context-variables p))))
    (canonical-term (app op-name (const mode :int) fn-lam xvar) 0 (union pvars *reserved-inputs*))))

(defun seed-object-canvas-dims (bank home p xvar)
  "Seed parent grid height (LENGTH XVAR) and width (LENGTH (AT XVAR 0)) as scalar late-leaves on BANK."
  (let ((gcol (cdr (assoc xvar (context-variables p) :test #'eq))))
    (when (and gcol (values-only-p gcol) (every #'rect-2d-int-grid-p gcol))
      (let ((hcol (reindex home (map 'simple-vector #'length gcol)))
            (wcol (reindex home (map 'simple-vector (lambda (g) (length (svref g 0))) gcol)))
            (htm (app 'length xvar))
            (wtm (app 'length (app 'at xvar (const 0 :int)))))
        (when (non-constant-col-p hcol)
          (push (list 2d0 htm hcol nil nil) (bank-late-leaves bank)))
        (when (and (non-constant-col-p wcol) (not (col= wcol hcol)))
          (push (list 4d0 wtm wcol nil nil) (bank-late-leaves bank)))))))

(defun make-raw-object-feature-problem (p op-name mode counts all-fvecs wanted ret-tp xvar)
  (multiple-value-bind (obj-sp home) (explode (problem-space p) counts :name :objects)
    (let* ((fvars (object-feature-vars))
           (indexed-leaves
             (loop for fv in fvars for k from 0
                   for col = (map 'simple-vector (lambda (vec) (svref vec k)) all-fvecs)
                   when (non-constant-col-p col)
                     collect (list k fv col)))
           (use-leaves (or indexed-leaves
                           (list (list 0 (first fvars)
                                       (map 'simple-vector (lambda (vec) (svref vec 0)) all-fvecs)))))
           (leaves (mapcar (lambda (it) (cons (second it) (third it))) use-leaves))
           (v0 (bound-var 0 '(:seq :int)))
           (slot (hole '?obj ret-tp))
           (construct-tm (case op-name
                           ((obj_select obj_recolor obj_keep)
                            (app op-name (const mode :int) (lam (list v0) slot) xvar))
                           (t slot)))
           (sub (make-problem
                 :label (format nil "~(~a~)-~d" op-name mode)
                 :space obj-sp :leaves '()
                 :bound (pulled-leaves home (context-variables p))
                 :type ret-tp :target wanted
                 :depth (1+ (problem-depth p)) :hole slot
                 :construct (if (eq construct-tm slot) (problem-requirement p) (pull-back p construct-tm))
                 :home home)))
      (setf (problem-baseline sub) (max (or (problem-baseline sub) 0) (or (problem-baseline p) 0)))
      (let* ((*use-erlangen-sorts* nil)
             (bank (ensure-bank sub))
             (seeds (remove-duplicates
                     (append '(2 3 4 -1)
                             (if (eq :int ret-tp) (coerce wanted 'list) '()))
                     :test #'=)))
        (setf (problem-leaves sub) leaves
              (bank-leaves bank) (mapcar (lambda (lf) (cons (term-head (car lf)) (cdr lf))) leaves))
        (dolist (k seeds)
          (when (and (integerp k) (<= -32 k 32) (not (<= 0 k 1))
                     (not (bank-has-const-col-p bank :int k))
                     (not (find-if (lambda (lt) (and (eq :const (term-kind (second lt)))
                                                     (eql k (term-head (second lt)))))
                                   (bank-late-leaves bank))))
            (add-constant bank k :int)))
        (seed-object-canvas-dims bank home p xvar)
        (dolist (it (reverse use-leaves))
          (destructuring-bind (k fv col) it
            (let ((fcost (cond ((< k 4) 1.25d0) ((< k 14) 1.5d0) (t 1.75d0))))
              (push (list fcost fv col nil nil) (bank-late-leaves bank))))))
      (values sub fvars))))

(defun make-object-subproblem (p spec xvar)
  (destructuring-bind (op-name mode counts all-fvecs wanted ret-tp) spec
    (multiple-value-bind (sub fvars)
        (make-raw-object-feature-problem p op-name mode counts all-fvecs wanted ret-tp xvar)
      (list :mode mode
            :sub sub
            :advance (lambda (sol)
                       (values nil (build-object-term-from-sub op-name mode xvar fvars sol p)))))))

(defun make-patch-pixel-subproblem (p mode xvar stars)
  "Explode TARGET[r] across all (ho * wo) patch pixels with local chart (I, J) and ambient coordinates (R, C)."
  (let* ((target (problem-target p))
         (n (problem-n p))
         (pcounts (map 'simple-vector (lambda (o) (* (obj2d-h o) (obj2d-w o))) stars)))
    (multiple-value-bind (pix-sp home) (explode (problem-space p) pcounts :name :patch-pixels)
      (let* ((npix (space-n pix-sp))
             (icol (make-array npix)) (jcol (make-array npix))
             (rcol (make-array npix)) (ccol (make-array npix))
             (ycol (make-array npix))
             (vi (var '%pi :int)) (vj (var '%pj :int))
             (vr (var '%pr :int)) (vc (var '%pc :int))
             (k 0))
        (loop for row-idx below n for o in stars for gout across target do
          (let ((oh (obj2d-h o)) (ow (obj2d-w o))
                (r0 (obj2d-min-r o)) (c0 (obj2d-min-c o)))
            (dotimes (i oh)
              (dotimes (j ow)
                (setf (svref icol k) i
                      (svref jcol k) j
                      (svref rcol k) (+ r0 i)
                      (svref ccol k) (+ c0 j)
                      (svref ycol k) (svref (svref gout i) j))
                (incf k)))))
        (let* ((sub (make-problem
                     :label (format nil "obj_patch-pix-~d" mode)
                     :space pix-sp
                     :leaves (append (list (cons vr rcol) (cons vc ccol))
                                     (pulled-leaves home (problem-leaves p)))
                     :bound (append (list (cons vi icol) (cons vj jcol))
                                    (pulled-leaves home (problem-bound p)))
                     :type :int :target ycol
                     :depth (+ 4 (problem-depth p))
                     :hole (hole '?pix :int)
                     :construct (problem-requirement p)
                     :home home))
               (bank (ensure-bank sub)))
          (setf (problem-baseline sub) (max (or (problem-baseline sub) 0) (or (problem-baseline p) 0)))
          ;; Stagger local patch offsets (I, J) at integer cost 2.0d0 behind ambient (R, C) at 1.0d0
          ;; without fracturing bank levels into half-integers.
          (when (non-constant-col-p icol)
            (push (list 2d0 vi icol nil nil) (bank-late-leaves bank)))
          (when (non-constant-col-p jcol)
            (push (list 2d0 vj jcol nil nil) (bank-late-leaves bank)))
          (values sub (list vi vj vr vc)))))))

(defun try-patch-chart-pullbacks (pix-sub xvar pix-vars budget)
  "Test general 2D spatial coordinate pullbacks (AT (AT XVAR R-EXPR) C-EXPR) over pure spatial
ring expressions (+ - * / MOD) of (I, J, R, C, H, W, 0, 1) on PIX-SUB via PULLBACK-2D-SLICE-COL
and SOLVE-MAP-SUBPROBLEM (mirroring TRY-TABULATE-MAPS on 2D patch charts)."
  (destructuring-bind (vi vj vr vc) pix-vars
    (let* ((pix-sp (problem-space pix-sub))
           (npix (space-n pix-sp))
           (ycol (problem-target pix-sub))
           (home (problem-home pix-sub))
           (ledger (search-ledger *search*))
           (start (ledger-total ledger))
           (cap (min budget 250000))
           (all-vars (append (problem-leaves pix-sub) (problem-bound pix-sub)))
           (g-pos (cdr (assoc xvar all-vars :test #'eq)))
           (icol (cdr (assoc vi all-vars :test #'eq)))
           (jcol (cdr (assoc vj all-vars :test #'eq)))
           (rcol (cdr (assoc vr all-vars :test #'eq)))
           (ccol (cdr (assoc vc all-vars :test #'eq))))
      (when (and g-pos rcol ccol (plusp npix))
        (let ((cbank (make-bank pix-sp '(+ - * / mod) :types '(:int)))
              (cat (and *use-symmetry* (scope-sym-catalog)))
              (htm (app 'length xvar))
              (wtm (app 'length (app 'at xvar (const 0 :int))))
              (hcol (map 'simple-vector #'length g-pos))
              (wcol (map 'simple-vector (lambda (g) (length (svref g 0))) g-pos)))
          (when cat
            (setf (bank-skip-candidate cbank)
                  (lambda (op args) (symmetric-redundant-candidate-p cbank cat op args nil))))
          (add-leaf cbank vr rcol)
          (add-leaf cbank vc ccol)
          (add-leaf cbank htm hcol)
          (unless (col= wcol hcol) (add-leaf cbank wtm wcol))
          (add-constant cbank 0 :int)
          (add-constant cbank 1 :int)
          (dolist (k (harvest-l1-episode-constants (problem-root pix-sub)))
            (add-constant cbank k :int))
          (when (and icol (non-constant-col-p icol))
            (push (list 2d0 vi icol nil nil) (bank-late-leaves cbank)))
          (when (and jcol (non-constant-col-p jcol))
            (push (list 2d0 vj jcol nil nil) (bank-late-leaves cbank)))
          (enumerate cbank 5 ledger (min (floor (* 2 cap) 3) 60000))
          (let* ((coords (loop for cls across (bank-all cbank)
                               when (and (eq :int (cls-type cls)) (<= (cls-size cls) 5d0))
                                 collect cls))
                 (pairs '())
                 (valid-slices '())
                 (z0 (var '%pzp0 :int))
                 (z1 (var '%pzp1 :int)))
            ;; Axis-aligned & transposed chart candidates first, then bounded 2-axis pairs (up to size 5)
            (dolist (rc coords)
              (push (cons rc (find vc coords :key #'cls-term :test #'eq)) pairs)
              (push (cons (find vr coords :key #'cls-term :test #'eq) rc) pairs)
              (push (cons rc (find vr coords :key #'cls-term :test #'eq)) pairs)
              (push (cons (find vc coords :key #'cls-term :test #'eq) rc) pairs))
            (dolist (rc coords)
              (dolist (cc coords)
                (when (> (+ (cls-size rc) (cls-size cc)) 2d0)
                  (push (cons rc cc) pairs))))
            (let ((seen (make-hash-table :test 'equal)))
              (dolist (pr (nreverse pairs))
                (when (>= (- (ledger-total ledger) start) cap) (return))
                (let ((rc (car pr)) (cc (cdr pr)))
                  (when (and rc cc)
                    (let ((key (cons (cls-id rc) (cls-id cc))))
                      (unless (gethash key seen)
                        (setf (gethash key seen) t)
                        (let ((pcol (pullback-2d-slice-col g-pos (cls-col rc) (cls-col cc) npix)))
                          (when pcol
                            (let ((sl-tm (app 'at (app 'at xvar (cls-term rc)) (cls-term cc))))
                              (cond ((col= pcol ycol)
                                     (setf (problem-solution pix-sub) sl-tm
                                           (problem-evidence pix-sub) 16)
                                     (return-from try-patch-chart-pullbacks sl-tm))
                                    ((non-constant-col-p pcol)
                                     (unless (find pcol valid-slices :key #'cdr :test #'col=)
                                       (push (cons sl-tm pcol) valid-slices))
                                     (when (>= npix 8)
                                       (multiple-value-bind (groups ngroups) (group-rows (list pcol) npix)
                                         (declare (ignore groups))
                                         (charge ledger :dependency (* 2 npix))
                                         (when (and (< ngroups (min 16 (floor (* 2 npix) 3)))
                                                    (= 1 (nth-value 1 (dependency ycol (list pcol) npix))))
                                           (multiple-value-bind (msol mev)
                                               (solve-map-subproblem pix-sub 0 pix-sp
                                                                     (list (cons z0 pcol))
                                                                     all-vars :int ycol
                                                                     (min 60000 (max 4000 (- cap (- (ledger-total ledger) start))))
                                                                     home (list z0))
                                             (when msol
                                               (let ((ans (substitute-term msol (list (cons z0 sl-tm)))))
                                                 (setf (problem-solution pix-sub) ans
                                                       (problem-evidence pix-sub) mev)
                                                 (return-from try-patch-chart-pullbacks ans)))))))))))))))))
              ;; Stage-0 ZIP_WITH 2-slice functional dependency over non-individually-determining patch charts
              (let ((top-s (subseq (nreverse valid-slices) 0 (min 12 (length valid-slices)))))
                (loop for (s1 . rest) on top-s
                      while (< (- (ledger-total ledger) start) cap)
                      do (dolist (s2 rest)
                           (when (>= (- (ledger-total ledger) start) cap) (return))
                           (multiple-value-bind (groups ngroups)
                               (group-rows (list (cdr s1) (cdr s2)) npix)
                             (declare (ignore groups))
                             (charge ledger :dependency (* 2 npix))
                             (when (and (< 1 ngroups (min 36 (1+ (floor (* 2 npix) 3))))
                                        (= 1 (nth-value 1 (dependency ycol (list (cdr s1) (cdr s2)) npix))))
                               (multiple-value-bind (msol mev)
                                   (solve-map-subproblem pix-sub 0 pix-sp
                                                         (list (cons z0 (cdr s1)) (cons z1 (cdr s2)))
                                                         all-vars :int ycol
                                                         (min 80000 (max 6000 (- cap (- (ledger-total ledger) start))))
                                                         home (list z0 z1))
                                 (when msol
                                   (let ((ans (substitute-term msol (list (cons z0 (car s1))
                                                                          (cons z1 (car s2))))))
                                     (setf (problem-solution pix-sub) ans
                                           (problem-evidence pix-sub) mev)
                                     (return-from try-patch-chart-pullbacks ans))))))))))))))))

(defun build-obj-patch-term (mode pred-lam pix-vars pix-sol xvar p)
  (let* ((bvars (loop for d below 4 collect (bound-var d :int)))
         (body (substitute-term pix-sol (mapcar #'cons pix-vars bvars)))
         (pvars (mapcar (lambda (cv) (term-head (car cv))) (context-variables p))))
    (canonical-term (app 'obj_patch (const mode :int) pred-lam (lam bvars body) xvar)
                    0 (union pvars *reserved-inputs*))))

(defun make-obj-patch-pick (p spec xvar)
  (destructuring-bind (op-name mode counts all-fvecs wanted stars) spec
    (declare (ignore op-name))
    (if (every (lambda (x) (eq x t)) wanted)
        (let ((pred-lam (lam (list (bound-var 0 '(:seq :int))) (true))))
          (multiple-value-bind (pix-sub pix-vars) (make-patch-pixel-subproblem p mode xvar stars)
            (list :mode mode
                  :sub pix-sub
                  :pre-step (lambda (bud) (try-patch-chart-pullbacks pix-sub xvar pix-vars bud))
                  :advance (lambda (psol)
                             (values nil (build-obj-patch-term mode pred-lam pix-vars psol xvar p))))))
        (multiple-value-bind (pred-sub fvars)
            (make-raw-object-feature-problem p 'obj_patch mode counts all-fvecs wanted :bool xvar)
          (let ((pred-lam nil) (pix-vars nil))
            (list :mode mode
                  :sub pred-sub
                  :pre-step nil
                  :advance (lambda (sol)
                             (if (null pred-lam)
                                 (progn
                                   (setf pred-lam (build-object-fn-lam fvars sol p))
                                   (multiple-value-bind (psub pvars)
                                       (make-patch-pixel-subproblem p mode xvar stars)
                                     (setf pix-vars pvars)
                                     (values psub nil
                                             (lambda (bud)
                                               (try-patch-chart-pullbacks psub xvar pvars bud)))))
                                 (values nil (build-obj-patch-term mode pred-lam pix-vars sol xvar p))))))))))

(defun make-obj-move-pick (p spec xvar)
  (destructuring-bind (op-name mode counts all-fvecs w-dr w-dc) spec
    (declare (ignore op-name))
    (let ((zero-dr (every #'zerop w-dr))
          (zero-dc (every #'zerop w-dc))
          (zlam (lam (list (bound-var 0 '(:seq :int))) (const 0 :int)))
          (pvars (mapcar (lambda (cv) (term-head (car cv))) (context-variables p))))
      (cond (zero-dr
             (multiple-value-bind (dc-sub fvars)
                 (make-raw-object-feature-problem p 'obj_move mode counts all-fvecs w-dc :int xvar)
               (list :mode mode :sub dc-sub
                     :advance (lambda (dc-sol)
                                (values nil
                                        (canonical-term
                                         (app 'obj_move (const mode :int) zlam
                                              (build-object-fn-lam fvars dc-sol p) xvar)
                                         0 (union pvars *reserved-inputs*)))))))
            (zero-dc
             (multiple-value-bind (dr-sub fvars)
                 (make-raw-object-feature-problem p 'obj_move mode counts all-fvecs w-dr :int xvar)
               (list :mode mode :sub dr-sub
                     :advance (lambda (dr-sol)
                                (values nil
                                        (canonical-term
                                         (app 'obj_move (const mode :int)
                                              (build-object-fn-lam fvars dr-sol p) zlam xvar)
                                         0 (union pvars *reserved-inputs*)))))))
            (t
             (multiple-value-bind (dr-sub fvars1)
                 (make-raw-object-feature-problem p 'obj_move mode counts all-fvecs w-dr :int xvar)
               (let ((dr-lam nil) (fvars2 nil))
                 (list :mode mode :sub dr-sub
                       :advance (lambda (sol)
                                  (if (null dr-lam)
                                      (progn
                                        (setf dr-lam (build-object-fn-lam fvars1 sol p))
                                        (multiple-value-bind (dc-sub fv2)
                                            (make-raw-object-feature-problem p 'obj_move mode counts
                                                                             all-fvecs w-dc :int xvar)
                                          (setf fvars2 fv2)
                                          (values dc-sub nil)))
                                      (values nil
                                              (canonical-term
                                               (app 'obj_move (const mode :int) dr-lam
                                                    (build-object-fn-lam fvars2 sol p) xvar)
                                               0 (union pvars *reserved-inputs*)))))))))))))

(defun same-object-fiber-spec-p (a b)
  (and (eq (first a) (first b))
       (equalp (third a) (third b))
       (equalp (fifth a) (fifth b))
       (equalp (fourth a) (fourth b))))

(defun same-patch-stars-spec-p (a b)
  (equal (mapcar (lambda (o) (list (obj2d-min-r o) (obj2d-min-c o) (obj2d-h o) (obj2d-w o))) (sixth a))
         (mapcar (lambda (o) (list (obj2d-min-r o) (obj2d-min-c o) (obj2d-h o) (obj2d-w o))) (sixth b))))

(defun discover-object-subproblems (p ledger)
  "Determinize deduplicated 1-WL OBJ_SELECT, OBJ_RECOLOR, OBJ_KEEP, OBJ_PATCH, and OBJ_MOVE
subproblems across 2D grid input leaves and guard-admitted unary *LIBRARY* 2D coordinates of P."
  (let ((target (problem-target p))
        (picks '()))
    (dolist (lf (append (sequence-leaves p '(:seq :int))
                        (coord-sequence-leaves p '(:seq :int))))
      (let ((xvar (car lf)) (gcol (cdr lf)) (specs '()) (patch-specs '()) (move-specs '()))
        (when (and (values-only-p gcol)
                   (not (col= gcol target))
                   (every (lambda (g) (rect-2d-int-grid-p g 48)) gcol))
          (dolist (m '(0 1 2 3))
            (let ((s (determinize-obj-select-mode gcol target m ledger)))
              (when (and s (not (find s specs :test #'same-object-fiber-spec-p)))
                (push s specs))))
          (dolist (m '(0 1))
            (let ((s (determinize-obj-recolor-mode gcol target m ledger)))
              (when (and s (not (find s specs :test #'same-object-fiber-spec-p)))
                (push s specs))))
          (dolist (m '(0 1 2 3))
            (let ((s (determinize-obj-keep-mode gcol target m ledger)))
              (when (and s (not (find s specs :test #'same-object-fiber-spec-p)))
                (push s specs))))
          (dolist (m '(0 1 2 3))
            (let ((s (determinize-obj-patch-mode gcol target m ledger)))
              (when (and s (not (find s patch-specs :test #'same-patch-stars-spec-p)))
                (push s patch-specs))))
          (dolist (m '(0 1 2))
            (let ((s (determinize-obj-move-mode gcol target m ledger)))
              (when (and s (not (find s move-specs :test #'same-object-fiber-spec-p)))
                (push s move-specs))))
          (dolist (sp (nreverse specs))
            (destructuring-bind (op-name mode counts all-fvecs wanted ret-tp) sp
              (declare (ignore counts all-fvecs))
              (if (and (eq :bool ret-tp) (every (lambda (x) (eq x t)) wanted))
                  (let* ((v0 (bound-var 0 '(:seq :int)))
                         (pvars (mapcar (lambda (cv) (term-head (car cv))) (context-variables p)))
                         (ans (canonical-term (app op-name (const mode :int) (lam (list v0) (true)) xvar)
                                              0 (union pvars *reserved-inputs*))))
                    (when (satisfies-p p ans)
                      (offer p ans :alternatives 4)))
                  (push (make-object-subproblem p sp xvar) picks))))
          (dolist (ps (nreverse patch-specs))
            (push (make-obj-patch-pick p ps xvar) picks))
          (dolist (ms (nreverse move-specs))
            (push (make-obj-move-pick p ms xvar) picks)))))
    (nreverse picks)))

(defun object-space-eligible-p (p)
  "True when P is a root (:SEQ (:SEQ :INT)) problem with >= 2 rows and rectangular 2D integer grids."
  (and (null (problem-parent p))
       (>= (problem-n p) 2)
       (equal (problem-type p) '(:seq (:seq :int)))
       (problem-target p)
       (values-only-p (problem-target p))
       (every (lambda (g) (rect-2d-int-grid-p g 48)) (problem-target p))
       (some (lambda (lf)
               (and (values-only-p (cdr lf))
                    (not (col= (cdr lf) (problem-target p)))
                    (every (lambda (g) (rect-2d-int-grid-p g 48)) (cdr lf))))
             (append (sequence-leaves p '(:seq :int))
                     (coord-sequence-leaves p '(:seq :int))))))

(defun obj-pick-mode (pick) (getf pick :mode))
(defun obj-pick-sub (pick) (getf pick :sub))
(defun obj-pick-cost (pick)
  (let ((sub (obj-pick-sub pick)))
    (subproblem-pid-cost sub (* (if (zerop (obj-pick-mode pick)) 1 2)
                                (max 1 (problem-next-cost sub))))))
(defun obj-pick-bound (pick) (+ 3 (problem-lower-bound (obj-pick-sub pick))))

(defun step-one-object-pick (p active n-alts budget)
  (let* ((pick (first (stable-sort (copy-list active) #'< :key #'obj-pick-cost)))
         (sub (obj-pick-sub pick))
         (pre (getf pick :pre-step))
         (ledger (search-ledger *search*))
         (slice (min budget (if pre 180000 45000)))
         (s0 (ledger-total ledger))
         (c0 (search-classes *search*))
         (t0 (if (and *use-anytime-pid* (cdr active)) (total-search-tries) 0))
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
                                  (- (total-search-tries) t0)))
    (when (problem-solution sub)
      (multiple-value-bind (next-sub ans next-pre)
          (funcall (getf pick :advance) (problem-solution sub))
        (cond (next-sub
               (setf (getf pick :sub) next-sub
                     (getf pick :pre-step) next-pre))
              ((and ans (satisfies-p p ans))
               (offer p ans :alternatives (* (max 1 n-alts) (max 1 (place sub))))))))
    (remove-if (lambda (pk)
                 (let ((s (obj-pick-sub pk)))
                   (or (problem-solution s) (closed-p s))))
               active)))

(defun object-space-route (p)
  "Top-down 1-WL object-space route (:OBJECT) on rectangular 2D (:SEQ (:SEQ :INT)) root problems.
Connected-component quotients (modes 0..2) run in primary ACTIVE; non-local color-layer quotients
(mode 3) wait in RESERVE and wake only if connected components exhaust without holding a fit."
  (let ((bank (ensure-bank p))
        (checked nil)
        (active '())
        (reserve '())
        (n-alts 1))
    (make-route
     :name :object
     :cost (lambda ()
             (cond ((not (hof-bank-ready-p p bank 2))
                    (max 1500 (defer-behind-leaf-cost p (problem-n p))))
                   ((not checked) (max 1500 (* 32 (problem-n p))))
                   (active (reduce #'min active :key #'obj-pick-cost))
                   ((and reserve (null (problem-held p)))
                    (reduce #'min reserve :key #'obj-pick-cost))
                   (t most-positive-fixnum)))
     :bound (lambda ()
              (cond (active (reduce #'min active :key #'obj-pick-bound))
                    ((not checked) 4)
                    ((and reserve (null (problem-held p)))
                     (reduce #'min reserve :key #'obj-pick-bound))
                    (t most-positive-fixnum)))
     :step (lambda (budget)
             (block step
               (unless (hof-bank-ready-p p bank 2)
                 (return-from step :working))
               (unless checked
                 (setf checked t)
                 (let ((all (discover-object-subproblems p (search-ledger *search*))))
                   (setf n-alts (max 1 (length all))
                         active (remove 3 all :key #'obj-pick-mode :test #'=)
                         reserve (remove 3 all :key #'obj-pick-mode :test-not #'=))))
               (when (and (null active) reserve (null (problem-held p)))
                 (setf active (shiftf reserve '())))
               (if active
                   (setf active (step-one-object-pick p active n-alts budget))
                   (charge (search-ledger *search*) :dependency 1))
               (if (and (active-p p) (or active (and reserve (null (problem-held p)))))
                   :working :exhausted))))))

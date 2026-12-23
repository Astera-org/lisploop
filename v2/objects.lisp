(in-package #:lisploop2)

;;; 1-WL Relational Quotient & 2D Object-Space Layer
;;;
;;; References:
;;;   - docs/v2_kernel_assessment_and_experiments.md §4.3, §6.3, §7.4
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
;;; Exposes three non-enumerated higher-order construct operators (outside *GRAMMAR*, so forward
;;; leaf-bank branching factor delta-b_fwd = 0 on every scalar and sequence problem):
;;;   (obj_select  mode pred   grid) : (:int (:fn ((:seq :int)) :bool) (:seq (:seq :int))) -> (:seq (:seq :int))
;;;   (obj_recolor mode mapper grid) : (:int (:fn ((:seq :int)) :int)  (:seq (:seq :int))) -> (:seq (:seq :int))
;;;   (obj_keep    mode pred   grid) : (:int (:fn ((:seq :int)) :bool) (:seq (:seq :int))) -> (:seq (:seq :int))
;;;
;;; Inside OBJECT-SPACE-ROUTE, store.lisp's 1-WL refinement (WL-REFINE) and orbit-pruned morphism
;;; solver (FIND-SPACE-MAP :ISOMORPHISM / :INJECTIVE) determinize exact |fiber| = 1 target columns
;;; on the stacked object space (\bigsqcup_r S_{in,r}), which v2's standard synthesizer solves over
;;; the 16-slot relational invariant tuple V0 : (:SEQ :INT).

(defstruct obj2d
  color          ; integer color symbol (or -1 for multi-color component)
  mass           ; foreground pixel count
  min-r max-r    ; bounding-box row span [min-r..max-r]
  min-c max-c    ; bounding-box col span [min-c..max-c]
  h w            ; bounding-box height and width
  pixels         ; list of (r . c) coordinates in parent grid
  norm-mask      ; HxW 0/1 translation-invariant occupancy mask
  crop-grid)     ; HxW cropped subgrid extracted from parent grid

(defparameter *object-feature-count* 16
  "Cardinality of the per-object relational invariant tuple V0 : (:SEQ :INT), ordered from
highest Erlangen E(2) x S_{Sigma\\{b_0}} symmetry invariance down to raw canvas coordinates:
   0:color_freq 1:shape_freq 2:mass_rank_desc 3:mass_rank_asc
   4:color 5:mass 6:h_rank_desc 7:w_rank_desc
   8:h 9:w 10:area 11:hollow 12:touch_deg 13:ncolors
   14:min_r 15:min_c.")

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

(defun compute-object-feature-vectors (objs bg-sym)
  "Compute the 16-slot Erlangen-ordered relational & topological invariant vector (:SEQ :INT)
for each OBJ2D in OBJS (translation/palette-invariant relational ranks first, raw min_r/min_c last)."
  (loop for o in objs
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
                (obj2d-min-c o))))

;;; --- First-class non-enumerated higher-order construct operators ---

(defun eval-obj-select-op (mode pred grid)
  (multiple-value-bind (h w) (rect-2d-int-grid-p grid)
    (unless (and h w (<= 0 mode 3))
      (return-from eval-obj-select-op (make-fault 'obj_select (list mode grid))))
    (when (> (incf *spent* (* h w)) *fuel*)
      (return-from eval-obj-select-op *fuel-out*))
    (multiple-value-bind (objs bg) (extract-grid-objects grid :mode mode)
      (when (or (null objs) (> (length objs) 256))
        (return-from eval-obj-select-op (make-fault 'obj_select (list mode grid))))
      (let ((fvecs (compute-object-feature-vectors objs bg))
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
      (when (or (null objs) (> (length objs) 256))
        (return-from eval-obj-recolor-op (make-fault 'obj_recolor (list mode grid))))
      (let ((fvecs (compute-object-feature-vectors objs bg))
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
      (when (or (null objs) (> (length objs) 256))
        (return-from eval-obj-keep-op (make-fault 'obj_keep (list mode grid))))
      (let ((fvecs (compute-object-feature-vectors objs bg))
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

(defop obj_select (:int (:fn ((:seq :int)) :bool) (:seq (:seq :int))) (:seq (:seq :int))
  (mode pred grid)
  (eval-obj-select-op mode pred grid))

(defop obj_recolor (:int (:fn ((:seq :int)) :int) (:seq (:seq :int))) (:seq (:seq :int))
  (mode mapper grid)
  (eval-obj-recolor-op mode mapper grid))

(defop obj_keep (:int (:fn ((:seq :int)) :bool) (:seq (:seq :int))) (:seq (:seq :int))
  (mode pred grid)
  (eval-obj-keep-op mode pred grid))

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
under quotient MODE, return (:SELECT MODE COUNTS ALL-FVECS WANTED-BOOL)."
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
            (unless (and (<= 1 (length objs) 128)
                         (some (lambda (o) (cell= gout (obj2d-crop-grid o))) objs))
              (return-from determinize-obj-select-mode nil))
            (when (or (> (length objs) 1)
                      (/= h (length gout))
                      (/= w (length (svref gout 0))))
              (setf any-proper t))
            (setf (svref counts r) (length objs))
            (dolist (fv (compute-object-feature-vectors objs bg))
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
                      (dolist (fv (compute-object-feature-vectors oin bg))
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
              (unless (<= 2 (length oin) 128)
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
                (dolist (fv (compute-object-feature-vectors oin bg))
                  (push fv all-fvecs))
                (dolist (fl (nreverse flags)) (push fl wanted))))))))
    (when any-dropped
      (list 'obj_keep mode counts (nreverse all-fvecs)
            (coerce (nreverse wanted) 'simple-vector) :bool))))

;;; --- Child Problem Construction & Top-Down OBJECT-SPACE-ROUTE ---

(defun object-feature-vars ()
  (loop for k below *object-feature-count*
        collect (var (intern (format nil "%OBJF~d" k) '#:lisploop2) :int)))

(defun build-object-term-from-sub (op-name mode xvar fvars sub-sol p)
  (let* ((v0 (bound-var 0 '(:seq :int)))
         (fsubst (loop for fv in fvars for k from 0
                       collect (cons fv (app 'at v0 (const k :int)))))
         (body (substitute-term sub-sol fsubst))
         (pvars (mapcar (lambda (cv) (term-head (car cv))) (context-variables p)))
         (res (union pvars *reserved-inputs*)))
    (canonical-term (app op-name (const mode :int) (lam (list v0) body) xvar) 0 res)))

(defun make-object-subproblem (p spec xvar)
  (destructuring-bind (op-name mode counts all-fvecs wanted ret-tp) spec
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
             (sub (make-problem
                   :label (format nil "~(~a~)-~d" op-name mode)
                   :space obj-sp :leaves '()
                   :bound (pulled-leaves home (context-variables p))
                   :type ret-tp :target wanted
                   :depth (1+ (problem-depth p)) :hole slot
                   :construct (pull-back p (app op-name (const mode :int) (lam (list v0) slot) xvar))
                   :home home)))
        (setf (problem-baseline sub) (max (or (problem-baseline sub) 0) (or (problem-baseline p) 0)))
        ;; Initialize SUB's bank with 0/1 at cost 1.0d0 first, then stagger Erlangen-ordered
        ;; object features at dyadic costs (1.25d0 relational freq/rank, 1.5d0 intrinsic shape/color,
        ;; 1.75d0 raw min_r/min_c) so single-feature invariants enumerate strictly ahead of
        ;; accidental two-feature cross-equalities and gauge-dependent canvas coordinates.
        (let* ((*use-erlangen-sorts* nil)
               (bank (ensure-bank sub))
               (seeds (remove-duplicates
                       (append '(2 3 4)
                               (if (eq :int ret-tp) (coerce wanted 'list) '()))
                       :test #'=)))
          (setf (problem-leaves sub) leaves
                (bank-leaves bank) (mapcar (lambda (lf) (cons (term-head (car lf)) (cdr lf))) leaves))
          (dolist (k seeds)
            (when (and (integerp k) (not (<= -1 k 1))
                       (not (bank-has-const-col-p bank :int k))
                       (not (find-if (lambda (lt) (and (eq :const (term-kind (second lt)))
                                                       (eql k (term-head (second lt)))))
                                     (bank-late-leaves bank))))
              (add-constant bank k :int)))
          (dolist (it (reverse use-leaves))
            (destructuring-bind (k fv col) it
              (let ((fcost (cond ((< k 4) 1.25d0) ((< k 14) 1.5d0) (t 1.75d0))))
                (push (list fcost fv col nil nil) (bank-late-leaves bank))))))
        (list (lambda (sol) (build-object-term-from-sub op-name mode xvar fvars sol p))
              mode
              sub)))))

(defun same-object-fiber-spec-p (a b)
  (and (eq (first a) (first b))
       (equalp (third a) (third b))
       (equalp (fifth a) (fifth b))
       (equalp (fourth a) (fourth b))))

(defun discover-object-subproblems (p ledger)
  "Determinize deduplicated 1-WL OBJ_SELECT, OBJ_RECOLOR, and OBJ_KEEP subproblems across 2D grid
input leaves and guard-admitted unary *LIBRARY* 2D grid coordinates of root problem P."
  (let ((target (problem-target p))
        (picks '()))
    (dolist (lf (append (sequence-leaves p '(:seq :int))
                        (coord-sequence-leaves p '(:seq :int))))
      (let ((xvar (car lf)) (gcol (cdr lf)) (specs '()))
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
          (dolist (sp (nreverse specs))
            (destructuring-bind (op-name mode counts all-fvecs wanted ret-tp) sp
              (declare (ignore counts all-fvecs))
              (if (and (eq :bool ret-tp) (every (lambda (x) (eq x t)) wanted))
                  ;; Immediate 0-branch constant-T predicate (e.g. unique foreground object bbox crop)
                  (let* ((v0 (bound-var 0 '(:seq :int)))
                         (pvars (mapcar (lambda (cv) (term-head (car cv))) (context-variables p)))
                         (ans (canonical-term (app op-name (const mode :int) (lam (list v0) (true)) xvar)
                                              0 (union pvars *reserved-inputs*))))
                    (when (satisfies-p p ans)
                      (offer p ans :alternatives 4)))
                  (push (make-object-subproblem p sp xvar) picks)))))))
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

(defun obj-pick-mode (pick) (second pick))
(defun obj-pick-sub (pick) (third pick))
(defun obj-pick-cost (pick)
  (* (if (zerop (obj-pick-mode pick)) 1 2)
     (max 1 (problem-next-cost (obj-pick-sub pick)))))
(defun obj-pick-bound (pick) (+ 3 (problem-lower-bound (obj-pick-sub pick))))

(defun step-one-object-pick (p active n-alts budget)
  (let* ((pick (first (stable-sort (copy-list active) #'< :key #'obj-pick-cost)))
         (build (first pick))
         (sub (obj-pick-sub pick))
         (ledger (search-ledger *search*))
         (slice (min budget 25000))
         (stop-at (+ (ledger-total ledger) slice)))
    (loop do (step-problem sub (max 1 (- stop-at (ledger-total ledger))))
             (when (and (null (problem-solution sub)) (problem-held sub)
                        (not (fit-strict (problem-held sub)))
                        (>= (problem-spent sub) (problem-confirm-limit sub)))
               (finalize sub))
          while (and (active-p sub) (null (problem-solution sub))
                     (< (ledger-total ledger) stop-at)
                     (live-routes sub)))
    (when (problem-solution sub)
      (let ((ans (funcall build (problem-solution sub))))
        (when (and ans (satisfies-p p ans))
          (offer p ans :alternatives (* (max 1 n-alts) (max 1 (place sub)))))))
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
                    (max 12000 (defer-behind-leaf-cost p (problem-n p))))
                   ((not checked) (max 12000 (* 64 (problem-n p))))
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

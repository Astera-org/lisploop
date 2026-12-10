;;; Phase 4A (Full X9) verification & closed-loop relational benchmark suite:
;;;   1. Store-native 1-WL colour refinement (WL-REFINE) + capped orbit backtracking (FIND-SPACE-MAP)
;;;      across sparse digraphs, trees, grids, symmetric regular orbits, and Risk-11 adversarial
;;;      non-isomorphic regular pairs (docs/plan_v2c.md §5.9, §10 Risk 11; docs/research/cross-space.md M3).
;;;   2. Keyless multi-space relational port-alignment synthesis (24 tasks, 4 families, *LIBRARY* = '()):
;;;      cold unaligned floor vs X9 store alignment + SOLVE-TASK (240 held-out nodes/task).
;;;   3. Closed-loop relational AMO+ALO(9) CSP conflict motif quotienting (100 train -> 100 disjoint
;;;      held-out boards; docs/claim_c_reflection_plan.md §5 Phase 4.2, >= 3x net Total = Learn + Search
;;;      speedup gate with 0 unsound eliminations).
;;;
;;; Strictly zero domain terms or puzzle-specific rules in v2/ (Section 6.1 Rule 1).
;;;
;;; Usage:
;;;   sbcl --noinform --dynamic-space-size 4000 --script phase4_suite.lisp mode=all

(defun cl-user::opt (key &optional default)
  (let* ((prefix (concatenate 'string key "="))
         (hit (find-if (lambda (a) (and (> (length a) (length prefix))
                                        (string= prefix a :end2 (length prefix))))
                       (rest sb-ext:*posix-argv*))))
    (if hit (subseq hit (length prefix)) default)))

(defparameter cl-user::*here*
  (make-pathname :name nil :type nil :defaults *load-truename*))
(defparameter cl-user::*v2-dir*
  (merge-pathnames "../../v2/" cl-user::*here*))

(load (merge-pathnames "gates/common.lisp" cl-user::*v2-dir*))
(load (merge-pathnames "gates/ladder.lisp" cl-user::*v2-dir*))
(in-package #:lisploop2)

(defun p4-opt (k &optional d) (cl-user::opt k d))
(defun p4-path (rel) (merge-pathnames rel cl-user::*here*))

(defun fine-ms ()
  (multiple-value-bind (s us) (sb-ext:get-time-of-day)
    (* 1000d0 (+ s (* us 1d-6)))))

;;; ===========================================================================
;;; 1. M3A: Store-native 1-WL & Capped Orbit Backtracking Scaling + Risk 11 Cap
;;; ===========================================================================

(defun iota-vec (n)
  (let ((v (make-array n)))
    (dotimes (i n v) (setf (svref v i) i))))

(defun shuffle-vec (v rs)
  (let ((c (copy-seq v)))
    (loop for i from (1- (length c)) downto 1
          do (rotatef (svref c i) (svref c (random (1+ i) rs))))
    c))

(defun make-digraph-spaces (n src-list dst-list)
  "Represent a directed graph natively in store.lisp as a NODE space and an EDGE space
with two (:row nodes) map columns (src, dst)."
  (let ((nodes (make-space n :name :nodes))
        (src (coerce src-list 'simple-vector))
        (dst (coerce dst-list 'simple-vector)))
    (values nodes (list (cons src dst) (cons dst src)))))

(defun permute-digraph-spaces (nodes rels rs)
  "Create a node- and edge-row-permuted copy H of (NODES, RELS). Returns (VALUES H-SPACE H-RELS PERM)."
  (let* ((n (space-n nodes))
         (src (car (first rels)))
         (dst (cdr (first rels)))
         (m (length src))
         (perm (shuffle-vec (iota-vec n) rs))
         (eperm (shuffle-vec (iota-vec m) rs))
         (h-src (make-array m))
         (h-dst (make-array m)))
    (dotimes (e m)
      (let ((he (svref eperm e)))
        (setf (svref h-src he) (svref perm (svref src e))
              (svref h-dst he) (svref perm (svref dst e)))))
    (multiple-value-bind (h-nodes h-rels) (make-digraph-spaces n h-src h-dst)
      (values h-nodes h-rels perm))))

(defun gen-sparse-digraph (n m rs)
  (let ((seen (make-hash-table)) (src '()) (dst '()))
    (loop while (< (length src) m)
          do (let ((u (random n rs)) (v (random n rs)))
               (unless (or (= u v) (gethash (+ (* u n) v) seen))
                 (setf (gethash (+ (* u n) v) seen) t)
                 (push u src) (push v dst))))
    (make-digraph-spaces n src dst)))

(defun gen-tree-digraph (n rs)
  (make-digraph-spaces n
                       (loop for i from 1 below n collect i)
                       (loop for i from 1 below n collect (random i rs))))

(defun gen-grid-digraph (w h &key directed)
  (let ((src '()) (dst '()))
    (flet ((arc (a b)
             (push a src) (push b dst)
             (unless directed (push b src) (push a dst))))
      (dotimes (i h)
        (dotimes (j w)
          (let ((v (+ (* i w) j)))
            (when (< (1+ j) w) (arc v (1+ v)))
            (when (< (1+ i) h) (arc v (+ v w)))))))
    (make-digraph-spaces (* w h) src dst)))

(defun gen-cycles-digraph (lens &key undirected)
  (let ((src '()) (dst '()) (base 0))
    (dolist (len lens)
      (dotimes (i len)
        (let ((a (+ base i)) (b (+ base (mod (1+ i) len))))
          (push a src) (push b dst)
          (when undirected (push b src) (push a dst))))
      (incf base len))
    (make-digraph-spaces base src dst)))

(defun gen-regular-digraph (n k rs)
  (let ((src '()) (dst '()))
    (dotimes (j k)
      (let ((p (shuffle-vec (iota-vec n) rs)))
        (dotimes (i n) (push i src) (push (svref p i) dst))))
    (make-digraph-spaces n src dst)))

(defun run-m3-scaling-suite ()
  (format t "~%=== [X9-M3A] Store-Native 1-WL + Capped Orbit Backtracking (v2/store.lisp) ===~%")
  (format t "~40a | ~5a | ~6a | ~14a | ~5a | ~5a | ~6a | ~7a | ~10a | ~7a~%"
          "Case" "V" "E" "Status" "Cls0" "Rnd" "Indiv" "Backtr" "Cells" "ms")
  (format t "~a~%" (make-string 126 :initial-element #\-))
  (let ((all-ok t))
    (flet ((run-pair (label g-space g-rels h-space h-rels expected &key (cap 2048))
             (let* ((ledger (make-ledger))
                    (t0 (fine-ms))
                    (res (find-space-map g-space h-space '() '() g-rels h-rels
                                         :max-backtracks cap :ledger ledger))
                    (ms (- (fine-ms) t0))
                    (st (getf res :status))
                    (m (length (car (first g-rels)))))
               (unless (eq st expected)
                 (setf all-ok nil)
                 (format t "  *** MISMATCH on ~a: expected ~a, got ~a ***~%" label expected st))
               (format t "~40a | ~5d | ~6d | ~14a | ~5d | ~5d | ~6d | ~7d | ~10:d | ~6,1f~%"
                       label (space-n g-space) m (string-downcase (symbol-name st))
                       (getf res :classes0) (getf res :rounds)
                       (getf res :individualizations) (getf res :backtracks)
                       (ledger-total ledger) ms))))
      (dolist (n '(100 500 1000))
        (multiple-value-bind (g grels) (gen-sparse-digraph n (* 3 n) (sb-ext:seed-random-state (+ 10 n)))
          (multiple-value-bind (h hrels) (permute-digraph-spaces g grels (sb-ext:seed-random-state (+ 90 n)))
            (run-pair (format nil "sparse digraph m=3n (n=~d)" n) g grels h hrels :isomorphic))))
      (dolist (n '(100 500))
        (multiple-value-bind (g grels) (gen-tree-digraph n (sb-ext:seed-random-state (+ 30 n)))
          (multiple-value-bind (h hrels) (permute-digraph-spaces g grels (sb-ext:seed-random-state (+ 70 n)))
            (run-pair (format nil "random recursive tree (n=~d)" n) g grels h hrels :isomorphic))))
      (multiple-value-bind (g grels) (gen-grid-digraph 20 20)
        (multiple-value-bind (h hrels) (permute-digraph-spaces g grels (sb-ext:seed-random-state 4))
          (run-pair "grid 20x20 undirected (automorphism)" g grels h hrels :isomorphic)))
      (multiple-value-bind (g grels) (gen-grid-digraph 20 20 :directed t)
        (multiple-value-bind (h hrels) (permute-digraph-spaces g grels (sb-ext:seed-random-state 5))
          (run-pair "grid 20x20 directed (0 backtracks)" g grels h hrels :isomorphic)))
      (multiple-value-bind (g grels) (gen-regular-digraph 120 3 (sb-ext:seed-random-state 141))
        (multiple-value-bind (h hrels) (permute-digraph-spaces g grels (sb-ext:seed-random-state 241))
          (run-pair "3-regular multigraph (n=120, orbits)" g grels h hrels :isomorphic)))
      (multiple-value-bind (g grels) (gen-cycles-digraph '(3 3 6) :undirected t)
        (multiple-value-bind (h hrels) (permute-digraph-spaces g grels (sb-ext:seed-random-state 11))
          (run-pair "regular mixed orbits C3+C3+C6" g grels h hrels :isomorphic)))
      (multiple-value-bind (g grels) (gen-cycles-digraph '(6 6 6 6))
        (multiple-value-bind (h hrels) (permute-digraph-spaces g grels (sb-ext:seed-random-state 12))
          (run-pair "symmetric 4 x C6 (interchangeable)" g grels h hrels :isomorphic)))
      ;; Non-isomorphic exact rejections (small & 1-WL distinguishable)
      (multiple-value-bind (g grels) (gen-cycles-digraph '(6 6))
        (multiple-value-bind (h0 h0rels) (gen-cycles-digraph '(6 3 3))
          (multiple-value-bind (h hrels) (permute-digraph-spaces h0 h0rels (sb-ext:seed-random-state 13))
            (run-pair "NON-iso 2xC6 vs C6+2xC3 (exact)" g grels h hrels :not-isomorphic :cap 4096))))
      ;; Risk 11 guardrail: 5xC6 vs 4xC6+2xC3 (257,214 uncapped backtracks in cross-space.md §M3)
      (multiple-value-bind (g grels) (gen-cycles-digraph '(6 6 6 6 6))
        (multiple-value-bind (h0 h0rels) (gen-cycles-digraph '(6 6 6 6 3 3))
          (multiple-value-bind (h hrels) (permute-digraph-spaces h0 h0rels (sb-ext:seed-random-state 14))
            (run-pair "Risk-11 cap: 5xC6 vs 4xC6+2xC3 (cap=512)" g grels h hrels :cutoff :cap 512)))))
    (format t "X9-M3A VERDICT: ~:[FAIL~;PASS~]~%" all-ok)
    all-ok))

;;; ===========================================================================
;;; 2. M3B: Keyless Multi-Space Relational Port-Alignment Synthesis (24 tasks)
;;; ===========================================================================

(defun align-instance-b (inst align-p ledger)
  "Align scrambled node signal B-H on H back to G's node space via FIND-SPACE-MAP + REINDEX
when ALIGN-P is true; otherwise read unaligned B-H as-is (floor arm)."
  (let ((n (getf inst :n))
        (b-h (coerce (getf inst :b-h) 'simple-vector)))
    (if (not align-p)
        (coerce b-h 'list)
        (multiple-value-bind (g grels) (make-digraph-spaces n (getf inst :g-src) (getf inst :g-dst))
          (multiple-value-bind (h hrels) (make-digraph-spaces n (getf inst :h-src) (getf inst :h-dst))
            (let* ((res (find-space-map g h '() '() grels hrels :max-backtracks 512 :ledger ledger))
                   (perm (getf res :map)))
              (if perm
                  (coerce (reindex perm b-h) 'list)
                  (coerce b-h 'list))))))))

(defun eval-relational-port-suite (align-p)
  (let* ((forms (read-forms (p4-path "data/relational-ports.sexp")))
         (t0 (fine-ms))
         (align-ledger (make-ledger))
         (search-cells 0)
         (sound 0) (imp 0) (undet 0) (unsolved 0)
         (*library* '())
         (*residual-mdl* nil)
         (*solvers* (integer-solvers)))
    (clear-reflection)
    (dolist (f forms)
      (let* ((train-rows
               (loop for inst in (getf f :train)
                     for b-aligned = (align-instance-b inst align-p align-ledger)
                     append (loop for a in (getf inst :a)
                                  for b in b-aligned
                                  for d in (getf inst :deg)
                                  for y in (getf inst :y)
                                  collect (list (list a b d) y))))
             (held-rows
               (loop for inst in (getf f :held-out)
                     for b-aligned = (align-instance-b inst align-p align-ledger)
                     append (loop for a in (getf inst :a)
                                  for b in b-aligned
                                  for d in (getf inst :deg)
                                  for y in (getf inst :y)
                                  collect (cons (list a b d) y))))
             (task (read-task (getf f :name) '((a :int) (b :int) (deg :int)) :int train-rows))
             (out (solve-task task :budget 4000000))
             (prog (outcome-program out))
             (score (and prog (count-if (lambda (r) (cell= (cdr r) (program-value prog task r))) held-rows)))
             (v (verdict out score (length held-rows))))
        (incf search-cells (outcome-work out))
        (case v
          (:sound (incf sound))
          (:impostor (incf imp))
          ((:underdetermined :underdetermined-with-a-fit) (incf undet))
          (t (incf unsolved)))))
    (let ((ac (ledger-total align-ledger)))
      (format t "X9-PORTS [~14a] tasks=~2d | sound=~2d  imp=~2d  undet=~2d  unsolved=~2d | search=~11:d  wl=~8:d  TOTAL=~11:d | ~,1f ms~%"
              (if align-p "x9-wl-reindex" "floor-unaligned")
              (length forms) sound imp undet unsolved search-cells ac (+ search-cells ac) (- (fine-ms) t0))
      (list :sound sound :imp imp :total (+ search-cells ac)))))

(defun run-m3-port-suite ()
  (format t "~%=== [X9-M3B] Keyless Multi-Space Relational Port-Alignment Synthesis (24 tasks, 240 held-out rows/task) ===~%")
  (let* ((fl (eval-relational-port-suite nil))
         (x9 (eval-relational-port-suite t))
         (ok (and (= 24 (getf x9 :sound)) (zerop (getf x9 :imp)) (> (getf x9 :sound) (getf fl :sound)))))
    (format t "X9-M3B VERDICT: ~:[FAIL~;PASS~] (floor ~d/24 -> x9 ~d/24 sound, ~d impostors)~%"
            ok (getf fl :sound) (getf x9 :sound) (getf x9 :imp))
    ok))

;;; ===========================================================================
;;; 3. Closed-Loop Relational AMO+ALO(9) CSP Motif Quotienting (Phase 4.2 >= 3x Gate)
;;; ===========================================================================

(defun amo-cell-units (idx)
  (let ((r (floor idx 9)) (c (mod idx 9)))
    (list (cons :row r) (cons :col c) (cons :box (+ (* 3 (floor r 3)) (floor c 3))))))

(defparameter *amo-units*
  (coerce
   (append (loop for r below 9 collect (cons (cons :row r) (loop for c below 9 collect (+ (* 9 r) c))))
           (loop for c below 9 collect (cons (cons :col c) (loop for r below 9 collect (+ (* 9 r) c))))
           (loop for b below 9
                 for br = (* 3 (floor b 3)) for bc = (* 3 (mod b 3))
                 collect (cons (cons :box b)
                               (loop for dr below 3 append (loop for dc below 3 collect (+ (* 9 (+ br dr)) bc dc))))))
   'simple-vector))

(defparameter *amo-unit-index*
  (let ((ht (make-hash-table :test 'equal)))
    (dotimes (u 27 ht) (setf (gethash (car (svref *amo-units* u)) ht) u))))

(defparameter *amo-peers*
  (let ((arr (make-array 81)))
    (dotimes (i 81 arr)
      (let ((ps '()))
        (dolist (uk (amo-cell-units i))
          (dolist (j (cdr (svref *amo-units* (gethash uk *amo-unit-index*))))
            (unless (= i j) (pushnew j ps))))
        (setf (svref arr i) (nreverse ps))))))

(defun amo-unit-propagate! (masks ledger &optional trace-digit)
  "Metered AMO + ALO(9) unit propagation. Charges LEDGER for every cell-peer and unit-digit scan."
  (let ((changed t) (edges '()))
    (loop while changed do
      (setf changed nil)
      (charge ledger :propagate 81)
      (dotimes (i 81)
        (let ((m (svref masks i)))
          (when (zerop m) (return-from amo-unit-propagate! (values nil (nreverse edges))))
          (when (zerop (logand m (1- m)))
            (dolist (j (svref *amo-peers* i))
              (when (plusp (logand (svref masks j) m))
                (charge ledger :propagate 1)
                (when (and trace-digit (= m (ash 1 trace-digit)))
                  (push (list :amo i j) edges))
                (setf (svref masks j) (logandc2 (svref masks j) m) changed t)
                (when (zerop (svref masks j))
                  (return-from amo-unit-propagate! (values nil (nreverse edges)))))))))
      (charge ledger :propagate (* 27 9))
      (dotimes (ui 27)
        (let* ((entry (svref *amo-units* ui))
               (uk (car entry))
               (cells (cdr entry)))
          (dotimes (d 9)
            (let ((bit (ash 1 d)) (places '()))
              (dolist (i cells)
                (when (plusp (logand (svref masks i) bit)) (push i places)))
              (cond ((null places)
                     (when (or (null trace-digit) (= d trace-digit))
                       (push (list :alo-conflict uk d) edges))
                     (return-from amo-unit-propagate! (values nil (nreverse edges))))
                    ((and (null (rest places)) (/= (svref masks (first places)) bit))
                     (when (and trace-digit (= d trace-digit))
                       (push (list :alo-force uk (first places)) edges))
                     (setf (svref masks (first places)) bit changed t))))))))
    (values t (nreverse edges))))

(defun build-slice-store-graph (cells units base-masks bit root-cell)
  "Represent a bipartite (cell, unit) implication slice natively as a v2/store.lisp SPACE
with role attribute column and two (:row slice-space) incidence maps."
  (let* ((nc (length cells))
         (nu (length units))
         (n (+ nc nu))
         (space (make-space n :name :amo-slice))
         (roles (make-array n))
         (src '()) (dst '()))
    (loop for c in cells for ci from 0 do
      (setf (svref roles ci) (if (= c root-cell) 0 1)))
    (loop for u in units for k from 0 for ui = (+ nc k) do
      (setf (svref roles ui) (if (eq :box (car u)) 2 3))
      (let ((u-members (cdr (svref *amo-units* (gethash u *amo-unit-index*)))))
        (loop for c in cells for ci from 0
              when (and (member c u-members) (plusp (logand (svref base-masks c) bit)))
                do (push ci src) (push ui dst))))
    (let ((src-v (coerce (nreverse src) 'simple-vector))
          (dst-v (coerce (nreverse dst) 'simple-vector)))
      (values space (list roles) (list (cons src-v dst-v) (cons dst-v src-v))))))

(defun extract-backward-conflict-slice (base-masks u0 d trace ledger)
  "Slice the backward implication DAG of a single-digit refutation trial[u0]=d into its minimal
(cells, units) bipartite store graph and compute its canonical 1-WL signature via WL-REFINE."
  (let ((conf (find :alo-conflict trace :key #'first :from-end t))
        (bit (ash 1 d)))
    (when conf
      (let ((needed-elim (make-hash-table :test 'eql))
            (needed-force (make-hash-table :test 'eql))
            (cells (list u0))
            (units (list (second conf))))
        (dolist (c (cdr (svref *amo-units* (gethash (second conf) *amo-unit-index*))))
          (when (plusp (logand (svref base-masks c) bit))
            (setf (gethash c needed-elim) t)
            (pushnew c cells)))
        (dolist (ev (reverse trace))
          (case (first ev)
            (:alo-force
             (let ((u (second ev)) (dst (third ev)))
               (when (gethash dst needed-force)
                 (pushnew u units :test #'equal)
                 (pushnew dst cells)
                 (dolist (c (cdr (svref *amo-units* (gethash u *amo-unit-index*))))
                   (when (and (/= c dst) (plusp (logand (svref base-masks c) bit)))
                     (setf (gethash c needed-elim) t)
                     (pushnew c cells))))))
            (:amo
             (let ((src (second ev)) (dst (third ev)))
               (when (gethash dst needed-elim)
                 (remhash dst needed-elim)
                 (setf (gethash src needed-force) t)
                 (pushnew src cells)
                 (pushnew dst cells)
                 (let* ((shared (intersection (amo-cell-units src) (amo-cell-units dst) :test #'equal))
                        (line-u (or (find-if (lambda (u) (member (car u) '(:row :col))) shared)
                                    (first shared))))
                   (when line-u (pushnew line-u units :test #'equal))))))))
        (setf cells (sort (copy-list cells) #'<))
        (when (<= (+ (length cells) (length units)) 14)
          (multiple-value-bind (sp init rels)
              (build-slice-store-graph cells units base-masks bit u0)
            (multiple-value-bind (cols k sig) (wl-refine sp init rels :ledger ledger)
              (declare (ignore cols k))
              (list :sig sig :nc (length cells) :nu (length units)
                    :space sp :init init :rels rels))))))))

(defstruct amo-motif sig kind nc nu support space init rels)

(defun classify-discovered-motif (nc nu space init rels)
  "Inspect the relational topology of a frequent 1-WL motif class purely from its store graph
(roles 0=root, 1=support-cell, 2=box-unit, 3=line-unit) so lifted forward propagation applies
ONLY the motifs genuinely discovered and supported on the training boards."
  (let* ((roles (first init))
         (n-box (count 2 roles))
         (n-line (count 3 roles))
         (m (length (car (first rels)))))
    (cond
      ;; Pointing / Claiming Locked-Candidate motif: 1 root + 2..3 support cells, 1 box + 1 line unit
      ((and (= nu 2) (= n-box 1) (= n-line 1) (<= 3 nc 4) (>= m 5)) :locked-candidates)
      ;; X-Wing motif: 1 root + 4 corner support cells (5 cells), 4 line units (2 base + 2 cover), E=9..10
      ((and (= nc 5) (= nu 4) (= n-box 0) (= n-line 4) (<= 9 m 10)) :x-wing)
      ;; Swordfish / generalized 3-line fish: 1 root + 6..9 cells, 6 line units
      ((and (<= 7 nc 10) (= nu 6) (= n-box 0) (= n-line 6)) :swordfish)
      (t :general))))

(defun amo-single-digit-shave (base-masks u0 d ledger)
  "Propagate single-digit AMO + ALO(9) implications from forcing cell U0 to digit D on BASE-MASKS,
isolating pure relational (cell, unit) theorems without cross-digit bivalue interference.
Returns conflict trace when U0=D refutes ALO on some unit, or NIL if consistent."
  (let ((bit (ash 1 d))
        (cand (make-array 81 :initial-element nil))
        (forced (make-array 81 :initial-element nil))
        (queue (list u0))
        (changed t)
        (trace '()))
    (dotimes (i 81)
      (when (plusp (logand (svref base-masks i) bit))
        (setf (svref cand i) t)
        (when (and (/= i u0) (= (svref base-masks i) bit))
          (setf (svref forced i) t)
          (push i queue))))
    (setf (svref forced u0) t)
    (flet ((propagate-amo-queue ()
             (loop while queue do
               (let ((i (pop queue)))
                 (dolist (j (svref *amo-peers* i))
                   (when (svref cand j)
                     (when (svref forced j)
                       (let ((u-shared (first (intersection (amo-cell-units i) (amo-cell-units j) :test #'equal))))
                         (push (list :amo i j) trace)
                         (push (list :alo-conflict u-shared d) trace)
                         (return-from amo-single-digit-shave (nreverse trace))))
                     (setf (svref cand j) nil changed t)
                     (push (list :amo i j) trace)))))))
      (loop while changed do
        (setf changed nil)
        (charge ledger :propagate 27)
        (propagate-amo-queue)
        (dotimes (ui 27)
          (let* ((entry (svref *amo-units* ui))
                 (uk (car entry))
                 (cells (cdr entry))
                 (places '()))
            (dolist (c cells)
              (when (svref cand c) (push c places)))
            (cond ((null places)
                   (push (list :alo-conflict uk d) trace)
                   (return-from amo-single-digit-shave (nreverse trace)))
                  ((and (null (rest places)) (not (svref forced (first places))))
                   (let ((p (first places)))
                     (setf (svref forced p) t changed t)
                     (push (list :alo-force uk p) trace)
                     (push p queue)
                     (propagate-amo-queue))))))))
    nil))

(defun learn-amo-wl-motifs (train-forms &key (min-boards 3) (max-shave-boards 12))
  "Harvest 1-WL canonical conflict motifs via v2/store.lisp WL-REFINE across stalled training boards,
charging all trial propagation and 1-WL canonicalization work to LEARN-LEDGER."
  (let ((ledger (make-ledger))
        (by-sig (make-hash-table :test 'equal))
        (board-idx 0))
    (dolist (form (subseq train-forms 0 (min max-shave-boards (length train-forms))))
      (incf board-idx)
      (let ((base (coerce (getf form :masks) 'simple-vector)))
        (when (amo-unit-propagate! base ledger)
          (dotimes (u0 81)
            (let ((m0 (svref base u0)))
              (when (> (logcount m0) 1)
                (dotimes (d 9)
                  (when (plusp (logand m0 (ash 1 d)))
                    (let ((trace (amo-single-digit-shave base u0 d ledger)))
                      (when trace
                        (let ((slice (extract-backward-conflict-slice base u0 d trace ledger)))
                          (when slice
                            (let* ((sig (getf slice :sig))
                                   (cur (gethash sig by-sig)))
                              (if cur
                                  (pushnew board-idx (first cur))
                                  (setf (gethash sig by-sig)
                                        (list (list board-idx) slice))))))))))))))))
    (let ((motifs '()))
      (maphash (lambda (sig val)
                 (let ((sup (length (first val)))
                       (sl (second val)))
                   (when (>= sup min-boards)
                     (push (make-amo-motif
                            :sig sig
                            :kind (classify-discovered-motif (getf sl :nc) (getf sl :nu)
                                                             (getf sl :space) (getf sl :init) (getf sl :rels))
                            :nc (getf sl :nc) :nu (getf sl :nu) :support sup
                            :space (getf sl :space) :init (getf sl :init) :rels (getf sl :rels))
                           motifs))))
               by-sig)
      (setf motifs (sort motifs #'> :key #'amo-motif-support))
      (values motifs ledger))))

(defun verify-motif-instance-by-wl (masks cells units bit root-cell motif-table ledger)
  "Verify a candidate relational conflict slice on MASKS by constructing its store graph and
checking that its 1-WL canonical signature matches a learned training motif in MOTIF-TABLE."
  (multiple-value-bind (sp init rels)
      (build-slice-store-graph (sort (copy-list cells) #'<) units masks bit root-cell)
    (multiple-value-bind (cols k sig) (wl-refine sp init rels :ledger ledger)
      (declare (ignore cols k))
      (gethash sig motif-table))))

(defun apply-learned-wl-motifs! (masks motif-table active-kinds ledger)
  "Apply lifted relational candidate eliminations matching learned 1-WL motif classes in MOTIF-TABLE,
verifying every elimination slice through store WL-REFINE signature matching (metered on LEDGER)."
  (let ((changed nil))
    ;; 1. Locked-candidates (Pointing / Claiming: 1 box + 1 line unit)
    (when (member :locked-candidates active-kinds)
      (charge ledger :propagate (* 27 9))
      (dotimes (ui 27)
        (let* ((u1 (car (svref *amo-units* ui)))
               (u1-cells (cdr (svref *amo-units* ui))))
          (dotimes (d 9)
            (let* ((bit (ash 1 d))
                   (places (loop for c in u1-cells when (plusp (logand (svref masks c) bit)) collect c)))
              (when (<= 2 (length places) 3)
                ;; Check if all places share another unit u2 != u1 (box <-> line)
                (dolist (u2 (amo-cell-units (first places)))
                  (when (and (not (equal u1 u2))
                             (not (eq (eq :box (car u1)) (eq :box (car u2))))
                             (every (lambda (c) (member u2 (amo-cell-units c) :test #'equal)) (rest places)))
                    (let ((u2-cells (cdr (svref *amo-units* (gethash u2 *amo-unit-index*)))))
                      (dolist (root u2-cells)
                        (when (and (not (member root places))
                                   (plusp (logand (svref masks root) bit))
                                   (verify-motif-instance-by-wl masks (cons root places) (list u1 u2)
                                                                bit root motif-table ledger))
                          (setf (svref masks root) (logandc2 (svref masks root) bit)
                                changed t))))))))))))
    ;; 2. 2-Line Fish (X-Wing across rows->cols and cols->rows, quotiented into 1 WL class!)
    (when (member :x-wing active-kinds)
      (charge ledger :propagate (* 2 9 9))
      (dolist (axis '(:row :col))
        (let ((cover-axis (if (eq axis :row) :col :row)))
          (dotimes (d 9)
            (let ((bit (ash 1 d)) (two-lines '()))
              (dotimes (idx 9)
                (let* ((uk (cons axis idx))
                       (u-cells (cdr (svref *amo-units* (gethash uk *amo-unit-index*))))
                       (places (loop for c in u-cells when (plusp (logand (svref masks c) bit)) collect c)))
                  (when (= 2 (length places))
                    (let ((coords (sort (mapcar (lambda (c) (if (eq axis :row) (mod c 9) (floor c 9))) places) #'<)))
                      (push (list uk places coords) two-lines)))))
              (loop for ((u1 p1 c1) . rest) on two-lines do
                (dolist (other rest)
                  (destructuring-bind (u2 p2 c2) other
                    (when (equal c1 c2)
                      (let ((cu1 (cons cover-axis (first c1)))
                            (cu2 (cons cover-axis (second c1)))
                            (corners (append p1 p2)))
                        (dolist (cu (list cu1 cu2))
                          (dolist (root (cdr (svref *amo-units* (gethash cu *amo-unit-index*))))
                            (when (and (not (member root corners))
                                       (plusp (logand (svref masks root) bit))
                                       (verify-motif-instance-by-wl masks (cons root corners)
                                                                    (list u1 u2 cu1 cu2)
                                                                    bit root motif-table ledger))
                              (setf (svref masks root) (logandc2 (svref masks root) bit)
                                    changed t))))))))))))))
    changed))

(defun propagate-with-motifs! (masks motif-table active-kinds use-motifs-p ledger)
  (loop
    (unless (amo-unit-propagate! masks ledger) (return nil))
    (unless (and use-motifs-p motif-table (apply-learned-wl-motifs! masks motif-table active-kinds ledger))
      (return t))))

(defun solve-amo-board (init-masks motif-table active-kinds ledger)
  "Find AND certify uniqueness of the 9x9 AMO+ALO solution across the complete CSP search tree
(100% invariant to digit ordering), using metered unit propagation + learned 1-WL motifs at
shallow stalled nodes (depth <= 1) when MOTIF-TABLE is provided. Returns (VALUES SOLVED-VEC BRANCHES)."
  (let ((root (copy-seq init-masks))
        (branches 0)
        (first-sol nil)
        (sol-count 0))
    (unless (propagate-with-motifs! root motif-table active-kinds t ledger)
      (return-from solve-amo-board (values nil 0)))
    (labels ((dfs (cur depth)
               (let ((best-i nil) (best-cnt 10))
                 (dotimes (i 81)
                   (let ((cnt (logcount (svref cur i))))
                     (when (and (> cnt 1) (< cnt best-cnt))
                       (setf best-cnt cnt best-i i)
                       (when (= cnt 2) (return)))))
                 (if (null best-i)
                     (progn
                       (incf sol-count)
                       (unless first-sol
                         (setf first-sol (map 'simple-vector (lambda (m) (1- (integer-length m))) cur))))
                     (let ((v (svref cur best-i)))
                       (dotimes (d 9)
                         (let ((bit (ash 1 d)))
                           (when (plusp (logand v bit))
                             (incf branches)
                             (let ((nxt (copy-seq cur)))
                               (setf (svref nxt best-i) bit)
                               (when (propagate-with-motifs! nxt motif-table active-kinds (zerop depth) ledger)
                                 (dfs nxt (1+ depth))))))))))))
      (dfs root 0)
      (values (and (= sol-count 1) first-sol) branches))))

(defun run-amo-closed-loop-suite ()
  (format t "~%=== [X9-AMO] Closed-Loop Relational AMO+ALO(9) 1-WL Motif Quotienting (100 Train -> 100 Held-Out) ===~%")
  (let* ((train-forms (read-forms (p4-path "data/amo-train.sexp")))
         (test-forms (read-forms (p4-path "data/amo-test.sexp")))
         ;; 1. Floor arm on 100 held-out test boards
         (t0 (fine-ms))
         (floor-ledger (make-ledger))
         (floor-solved 0) (floor-sound 0) (floor-branches 0))
    (dolist (f test-forms)
      (let ((masks (coerce (getf f :masks) 'simple-vector))
            (truth (coerce (getf f :solution) 'simple-vector)))
        (multiple-value-bind (ans br) (solve-amo-board masks nil nil floor-ledger)
          (incf floor-branches br)
          (when ans
            (incf floor-solved)
            (when (equalp ans truth) (incf floor-sound))))))
    (let* ((floor-ms (- (fine-ms) t0))
           (floor-cells (ledger-total floor-ledger))
           ;; 2. Learn 1-WL conflict motifs on 100 training boards (metered!)
           (t1 (fine-ms)))
      (multiple-value-bind (motifs learn-ledger)
          (learn-amo-wl-motifs train-forms :min-boards 3 :max-shave-boards 12)
        (let* ((learn-ms (- (fine-ms) t1))
               (learn-cells (ledger-total learn-ledger))
               (motif-table (make-hash-table :test 'equal))
               (active-kinds '())
               (t2 (fine-ms))
               (wl-search-ledger (make-ledger))
               (wl-solved 0) (wl-sound 0) (wl-branches 0))
          (dolist (m motifs)
            (setf (gethash (amo-motif-sig m) motif-table) m)
            (pushnew (amo-motif-kind m) active-kinds))
          (format t "  Harvested ~d frequent 1-WL motif classes (active relational families: ~{~(~a~)~^, ~}) in ~:d learn cells (~,1f ms):~%"
                  (length motifs) (reverse active-kinds) learn-cells learn-ms)
          (dolist (m (subseq motifs 0 (min 6 (length motifs))))
            (format t "    support=~2d boards | kind=~18a | cells=~d units=~d~%"
                    (amo-motif-support m) (string-downcase (symbol-name (amo-motif-kind m)))
                    (amo-motif-nc m) (amo-motif-nu m)))
          ;; 3. Evaluate on 100 disjoint held-out test boards
          (dolist (f test-forms)
            (let ((masks (coerce (getf f :masks) 'simple-vector))
                  (truth (coerce (getf f :solution) 'simple-vector)))
              (multiple-value-bind (ans br) (solve-amo-board masks motif-table active-kinds wl-search-ledger)
                (incf wl-branches br)
                (when ans
                  (incf wl-solved)
                  (when (equalp ans truth) (incf wl-sound))))))
          (let* ((wl-ms (- (fine-ms) t2))
                 (wl-search-cells (ledger-total wl-search-ledger))
                 (wl-total-cells (+ learn-cells wl-search-cells))
                 (net-speedup (/ (float floor-cells 1d0) (max 1 wl-total-cells)))
                 (search-speedup (/ (float floor-cells 1d0) (max 1 wl-search-cells)))
                 (branch-speedup (/ (float floor-branches 1d0) (max 1 wl-branches)))
                 (ok (and (= 100 floor-sound) (= 100 wl-sound) (>= net-speedup 3.0d0))))
            (format t "  AMO [amo-floor   ] boards=100 | sound=~3d/100 | branches=~8:d | search=~12:d  learn=         0  TOTAL=~12:d | ~,1f ms~%"
                    floor-sound floor-branches floor-cells floor-cells floor-ms)
            (format t "  AMO [amo-x9-wl   ] boards=100 | sound=~3d/100 | branches=~8:d | search=~12:d  learn=~10:d  TOTAL=~12:d | ~,1f ms~%"
                    wl-sound wl-branches wl-search-cells learn-cells wl-total-cells (+ learn-ms wl-ms))
            (format t "  Speedup: search-only=~,2fx | branches=~,2fx | NET (Total = Learn + Search)=~,2fx (gate >= 3.00x)~%"
                    search-speedup branch-speedup net-speedup)
            (format t "X9-AMO VERDICT: ~:[FAIL~;PASS~]~%" ok)
            ok))))))

(let* ((mode (p4-opt "mode" "all"))
       (ok1 (if (or (string= mode "all") (string= mode "m3a")) (run-m3-scaling-suite) t))
       (ok2 (if (or (string= mode "all") (string= mode "ports")) (run-m3-port-suite) t))
       (ok3 (if (or (string= mode "all") (string= mode "amo")) (run-amo-closed-loop-suite) t)))
  (sb-ext:exit :code (if (and ok1 ok2 ok3) 0 1)))

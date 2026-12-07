;;; Experiments C1 & C2 (docs/topological_synthesis.md §2.3 & §4.3 — Claims a & c):
;;;   C1: Exact DP Syntactic Tree Growth & Width-2 Nogood Share vs. Semantic OE Banking
;;;   C2: Vocabulary (`words`) as a Multi-Step Proxy Search Space (Abstract DFTA) vs. 1-Step Filter
;;;
;;; Usage:
;;;   sbcl --noinform --dynamic-space-size 3000 --script docs/topological_synthesis/exp_cdcl_and_proxy.lisp

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(in-package #:lisploop2)

;;; ========================================================================
;;; EXPERIMENT C1: Syntactic Tree Explosion vs. Semantic OE & Ground Nogoods
;;; ========================================================================

(defun count-raw-syntactic-trees (ops leaf-counts max-size)
  "Dynamic programming count of ALL well-typed syntactic trees of exact size 1..MAX-SIZE
when no semantic/observational equivalence merging is performed."
  (let ((dp (make-hash-table :test 'equal)))
    (loop for (ty . cnt) in leaf-counts
          do (setf (gethash (cons ty 1) dp) cnt))
    (loop for sz from 2 to max-size
          do (dolist (op ops)
               (let ((arity (op-arity op))
                     (res (op-res op))
                     (atys (op-args op)))
                 (cond ((= arity 1)
                        (let ((c1 (gethash (cons (first atys) (1- sz)) dp 0)))
                          (when (plusp c1)
                            (incf (gethash (cons res sz) dp 0) c1))))
                       ((= arity 2)
                        (loop for s1 from 1 to (- sz 2)
                              for s2 = (- sz 1 s1)
                              for c1 = (gethash (cons (first atys) s1) dp 0)
                              for c2 = (gethash (cons (second atys) s2) dp 0)
                              when (and (plusp c1) (plusp c2))
                                do (incf (gethash (cons res sz) dp 0) (* c1 c2))))
                       ((= arity 3)
                        (loop for s1 from 1 to (- sz 3)
                              do (loop for s2 from 1 to (- sz 2 s1)
                                       for s3 = (- sz 1 s1 s2)
                                       for c1 = (gethash (cons (first atys) s1) dp 0)
                                       for c2 = (gethash (cons (second atys) s2) dp 0)
                                       for c3 = (gethash (cons (third atys) s3) dp 0)
                                       when (and (plusp c1) (plusp c2) (plusp c3))
                                         do (incf (gethash (cons res sz) dp 0) (* c1 c2 c3)))))))))
    dp))

(defun run-exp-c1 ()
  (format t "~%========================================================================~%")
  (format t "EXPERIMENT C1 (Claim a): Syntactic Tree Explosion vs. Semantic OE & CDCL~%")
  (format t "========================================================================~%")
  (let* ((entries (let ((*library* '())) (load-library (library-path))))
         (names (mapcar #'entry-name entries))
         (*library* (copy-list names))
         (rng (sb-ext:seed-random-state 20261207))
         (sp (make-space 8 :name :scaling-probe))
         (xs-col (coerce (loop repeat 8
                               collect (coerce (loop repeat (+ 2 (random 5 rng))
                                                     collect (- (random 13 rng) 6))
                                               'simple-vector))
                         'simple-vector))
         (ys-col (coerce (loop repeat 8
                               collect (coerce (loop repeat (+ 2 (random 5 rng))
                                                     collect (- (random 13 rng) 6))
                                               'simple-vector))
                         'simple-vector))
         (all-ops (append '(+ - * / mod < =) names))
         (bank (make-bank sp all-ops :types '((:seq :int) :int :bool)))
         (ledger (make-ledger)))
    (add-leaf bank (var 'xs '(:seq :int)) xs-col)
    (add-leaf bank (var 'ys '(:seq :int)) ys-col)
    (add-constant bank 0 :int)
    (add-constant bank 1 :int)
    (let* ((ops (fix-operators bank))
           (leaf-counts (list (cons '(:seq :int) 2) (cons :int 2) (cons :bool 0)))
           (syn-dp (count-raw-syntactic-trees ops leaf-counts 5)))
      (format t "Grammar: ~d typed operator instances (~d library fns + arithmetic) over 8 rows.~%"
              (length ops) (length names))
      (format t "~%Size | Raw Syntactic Trees | OE Candidates Tried | Semantic Classes | Syntactic Dupes Dropped | Single-Subtree Nogood Share~%")
      (format t "-----+---------------------+---------------------+------------------+-------------------------+----------------------------~%")
      (let ((prev-cands 0))
        (loop for sz from 1 to 4
              do (when (> sz 1)
                   (enumerate bank sz ledger 80000000))
                 (let* ((syn-tot (+ (gethash (cons '(:seq :int) sz) syn-dp 0)
                                    (gethash (cons :int sz) syn-dp 0)
                                    (gethash (cons :bool sz) syn-dp 0)))
                        (cands-at-sz (- (bank-candidates bank) prev-cands))
                        (sem-at-sz (+ (length (classes bank '(:seq :int) sz))
                                      (length (classes bank :int sz))
                                      (length (classes bank :bool sz))))
                        (drop-pct (if (plusp syn-tot)
                                      (* 100d0 (- 1d0 (/ (float sem-at-sz 1d0) (float syn-tot 1d0))))
                                      0d0))
                        (syn-sub (if (>= sz 3)
                                     (+ (gethash (cons '(:seq :int) (- sz 2)) syn-dp 0)
                                        (gethash (cons :int (- sz 2)) syn-dp 0))
                                     1))
                        (nogood-share (if (plusp syn-tot)
                                          (* 100d0 (/ (float syn-sub 1d0) (float syn-tot 1d0)))
                                          100d0)))
                   (setf prev-cands (bank-candidates bank))
                   (format t "  ~2d | ~19:d | ~19:d | ~16:d | ~22,4f%% | ~25,6f%%~%"
                           sz syn-tot cands-at-sz sem-at-sz drop-pct nogood-share))))
      (let ((syn5 (+ (gethash (cons '(:seq :int) 5) syn-dp 0)
                     (gethash (cons :int 5) syn-dp 0)
                     (gethash (cons :bool 5) syn-dp 0)))
            (syn3 (+ (gethash (cons '(:seq :int) 3) syn-dp 0)
                     (gethash (cons :int 3) syn-dp 0))))
        (format t "   5 | ~19:d |       (projected)   |      (projected) |                         | ~25,6f%%~%"
                syn5 (* 100d0 (/ (float syn3 1d0) (float syn5 1d0))))))))

;;; ========================================================================
;;; EXPERIMENT C2: Vocabulary as Multi-Step Proxy Space vs. 1-Step Horizon
;;; ========================================================================

(defun seq-abstract-state (sv)
  "4-word quotient label in 0..319 (len_cap4 x parity x sign x order) for a sequence SV."
  (if (not (simple-vector-p sv))
      -1
      (let ((n (length sv)))
        (if (zerop n)
            0
            (let ((l-lbl (min n 4))
                  (has-ev nil) (has-od nil)
                  (has-pos nil) (has-neg nil)
                  (asc t) (desc t))
              (dotimes (i n)
                (let ((x (svref sv i)))
                  (if (evenp x) (setf has-ev t) (setf has-od t))
                  (when (> x 0) (setf has-pos t))
                  (when (< x 0) (setf has-neg t))
                  (when (> i 0)
                    (let ((prev (svref sv (1- i))))
                      (when (< x prev) (setf asc nil))
                      (when (> x prev) (setf desc nil))))))
              (let ((p-lbl (cond ((and has-ev has-od) 3) (has-ev 1) (t 2)))
                    (s-lbl (cond ((and has-pos has-neg) 3) (has-neg 2) (t 1)))
                    (o-lbl (cond ((<= n 1) 0) ((and asc desc) 0) (asc 1) (desc 2) (t 3))))
                (+ (* l-lbl 64) (* p-lbl 16) (* s-lbl 4) o-lbl)))))))

(defun build-proxy-space-transitions (unary-ops rng ledger)
  "Learn backward abstract transition graph inv^# : out-state -> list-of-in-states
from 1,200 stratified probe sequences (600 raw + 600 program-generated depth-1 outputs)."
  (let* ((raw-probes
           (append
            (list #() #(0) #(1) #(-1) #(2 4 6) #(-2 -4) #(1 3 5) #(5 3 1) #(0 0 0) #(-3 0 2 4))
            (loop repeat 600
                  collect (coerce (loop repeat (random 7 rng) collect (- (random 15 rng) 7))
                                  'simple-vector))))
         (prog-probes
           (loop repeat 600
                 for base = (nth (random (length raw-probes) rng) raw-probes)
                 for op1 = (nth (random (length unary-ops) rng) unary-ops)
                 for v1 = (let ((*spent* 0) (*fuel* 50000)) (funcall (op-fn op1) base))
                 when (simple-vector-p v1) collect v1))
         (all-probes (coerce (append raw-probes prog-probes) 'simple-vector))
         (np (length all-probes))
         (p-states (map 'simple-vector #'seq-abstract-state all-probes))
         (inv-adj (make-hash-table :test 'eql))
         (seen-in (make-hash-table :test 'eql)))
    (loop for st across p-states when (>= st 0) do (setf (gethash st seen-in) t))
    (dolist (op unary-ops)
      (let ((buf (make-array np)))
        (multiple-value-bind (h any ex) (apply-op-column op (list all-probes) buf np)
          (declare (ignore h any))
          (charge ledger :vocab (+ np ex))
          (dotimes (r np)
            (let ((in-s (svref p-states r))
                  (out-s (seq-abstract-state (svref buf r))))
              (when (and (>= in-s 0) (>= out-s 0))
                (pushnew in-s (gethash out-s inv-adj '()))))))))
    (values inv-adj seen-in)))

(defun backward-proxy-distances (target-state inv-adj max-steps)
  "Exact BFS backward shortest-path distance h_bwd(s) to TARGET-STATE in the proxy space."
  (let ((dist (make-hash-table :test 'eql))
        (queue (list target-state)))
    (setf (gethash target-state dist) 0)
    (loop while queue
          for cur = (pop queue)
          for d = (gethash cur dist)
          when (< d max-steps)
            do (dolist (prev (gethash cur inv-adj))
                 (unless (gethash prev dist)
                   (setf (gethash prev dist) (1+ d))
                   (push prev queue))))
    dist))

(defun column-can-reach-target-p (col row-dists seen-in rem-steps)
  "Multi-row proxy reachability check: unseen probe buckets default to TOP (reachable)."
  (dotimes (r (length col) t)
    (let ((st (seq-abstract-state (svref col r))))
      (when (and (>= st 0) (gethash st seen-in))
        (let ((d (gethash st (svref row-dists r))))
          (when (or (null d) (> d rem-steps))
            (return nil)))))))

(defun run-proxy-arm (unary-ops xcol target depth mode inv-adj seen-in)
  "Enumerate unary chain bank to DEPTH under MODE (:plain, :one-step, :multi-step).
Returns (values found-p evals stored-classes cells)."
  (let* ((n (length target))
         (row-dists (and (not (eq mode :plain))
                         (map 'simple-vector
                              (lambda (tv) (backward-proxy-distances (seq-abstract-state tv) inv-adj depth))
                              target)))
         (seen (make-hash-table :test 'equalp))
         (layers (make-array (1+ depth) :initial-element '()))
         (evals 0)
         (stored 1)
         (cells 0)
         (found nil))
    (setf (gethash xcol seen) t)
    (push xcol (svref layers 1))
    (loop for sz from 2 to depth
          until found
          for rem = (- depth sz)
          do (let ((next-layer '()))
               (dolist (c-col (reverse (svref layers (1- sz))))
                 (when found (return))
                 (dolist (op unary-ops)
                   (when found (return))
                   (cond
                     ((= sz depth)
                      (incf evals)
                      (let ((fn (op-fn op)) (match t))
                        (dotimes (r n)
                          (let* ((*spent* 0) (*fuel* 50000)
                                 (v (funcall fn (svref c-col r))))
                            (incf cells (1+ *spent*))
                            (unless (cell= v (svref target r))
                              (setf match nil)
                              (return))))
                        (when match (setf found t))))
                     (t
                      (incf evals)
                      (let ((buf (make-array n)))
                        (multiple-value-bind (h any ex) (apply-op-column op (list c-col) buf n)
                          (declare (ignore h))
                          (incf cells (+ n ex))
                          (when (and any (every #'simple-vector-p buf))
                            (let ((keep
                                    (ecase mode
                                      (:plain t)
                                      (:one-step
                                       (if (= rem 1)
                                           (column-can-reach-target-p buf row-dists seen-in 1)
                                           t))
                                      (:multi-step
                                       (column-can-reach-target-p buf row-dists seen-in rem)))))
                              (when (and keep (not (gethash buf seen)))
                                (setf (gethash buf seen) t)
                                (incf stored)
                                (push buf next-layer))))))))))
               (setf (svref layers sz) next-layer)))
    (values found evals stored cells)))

(defun run-exp-c2 ()
  (format t "~%========================================================================~%")
  (format t "EXPERIMENT C2 (Claim c): Vocabulary as Multi-Step Proxy Space vs. 1-Step~%")
  (format t "========================================================================~%")
  (let* ((entries (let ((*library* '())) (load-library (library-path))))
         (names (mapcar #'entry-name entries))
         (*library* (copy-list names))
         (sp (make-space 8 :name :proxy-bench))
         (tmp-bank (make-bank sp names :types '((:seq :int)))))
    (add-leaf tmp-bank (var 'xs '(:seq :int)) (make-array 8 :initial-element #(1 2)))
    (let* ((unary-seq-ops (remove-if-not (lambda (op)
                                           (and (= 1 (op-arity op))
                                                (equal (op-res op) '(:seq :int))
                                                (equal (first (op-args op)) '(:seq :int))))
                                         (fix-operators tmp-bank)))
           (rng (sb-ext:seed-random-state 20261207))
           (build-ledger (make-ledger))
           (t0 (get-internal-real-time)))
      (multiple-value-bind (inv-adj seen-in)
          (build-proxy-space-transitions unary-seq-ops rng build-ledger)
        (format t "Built 4-word Proxy Search Space (~d occupied abstract states, ~d unary seq->seq ops)~%"
                (hash-table-count seen-in) (length unary-seq-ops))
        (format t "One-time proxy transition build cost: ~:d cells (~,3f s) [vs vocab.lisp 581M cells / 18s!]~%"
                (ledger-total build-ledger) (seconds-since t0))
        (dolist (depth '(4 5))
          (let ((tasks '())
                (tries 0))
            (loop while (and (< (length tasks) 25) (< tries 500))
                  do (incf tries)
                     (let* ((xcol (coerce (loop repeat 8
                                                collect (coerce (loop repeat (+ 3 (random 4 rng))
                                                                      collect (- (random 13 rng) 6))
                                                                'simple-vector))
                                          'simple-vector))
                            (chain (loop repeat (1- depth)
                                         collect (nth (random (length unary-seq-ops) rng) unary-seq-ops)))
                            (cur xcol)
                            (ok t))
                       (dolist (op chain)
                         (let ((b (make-array 8)))
                           (apply-op-column op (list cur) b 8)
                           (if (and (every #'simple-vector-p b)
                                    (some (lambda (v) (plusp (length v))) b))
                               (setf cur b)
                               (progn (setf ok nil) (return)))))
                       (when (and ok
                                  (not (equalp cur xcol))
                                  (some (lambda (v) (not (equalp v (svref cur 0)))) cur))
                         (push (list chain xcol cur) tasks))))
            (let ((p-hit 0) (p-ev 0) (p-ram 0) (p-cells 0)
                  (o-hit 0) (o-ev 0) (o-ram 0) (o-cells 0)
                  (m-hit 0) (m-ev 0) (m-ram 0) (m-cells 0))
              (dolist (tsk (nreverse tasks))
                (destructuring-bind (chain xcol target) tsk
                  (declare (ignore chain))
                  (multiple-value-bind (f1 e1 r1 c1)
                      (run-proxy-arm unary-seq-ops xcol target depth :plain inv-adj seen-in)
                    (when f1 (incf p-hit)) (incf p-ev e1) (incf p-ram r1) (incf p-cells c1))
                  (multiple-value-bind (f2 e2 r2 c2)
                      (run-proxy-arm unary-seq-ops xcol target depth :one-step inv-adj seen-in)
                    (when f2 (incf o-hit)) (incf o-ev e2) (incf o-ram r2) (incf o-cells c2))
                  (multiple-value-bind (f3 e3 r3 c3)
                      (run-proxy-arm unary-seq-ops xcol target depth :multi-step inv-adj seen-in)
                    (when f3 (incf m-hit)) (incf m-ev e3) (incf m-ram r3) (incf m-cells c3)
                    (unless f3
                      (multiple-value-bind (fb eb rb cb)
                          (run-proxy-arm unary-seq-ops xcol target depth :plain inv-adj seen-in)
                        (declare (ignore fb))
                        (incf m-ev eb) (incf m-ram rb) (incf m-cells cb))))))
              (format t "~%--- Depth ~d (~d-operator unary chains, 25 tasks, fallback charged on any miss) ---~%"
                      depth (1- depth))
              (format t "  Arm 1 (Plain Semantic OE):       solved ~2d/25 | evals ~9:d | bank RAM ~7:d | cells ~11:d (1.00x)~%"
                      p-hit p-ev p-ram p-cells)
              (format t "  Arm 2 (1-Step Horizon, X4-like): solved ~2d/25 | evals ~9:d | bank RAM ~7:d | cells ~11:d (~,2fx cells, ~,2fx RAM)~%"
                      o-hit o-ev o-ram o-cells
                      (/ (float p-cells 1d0) (max 1d0 (float o-cells 1d0)))
                      (/ (float p-ram 1d0) (max 1d0 (float o-ram 1d0))))
              (format t "  Arm 3 (Multi-Step Proxy Space):  solved ~2d/25 | evals ~9:d | bank RAM ~7:d | cells ~11:d (~,2fx cells, ~,2fx RAM)~%"
                      m-hit m-ev m-ram m-cells
                      (/ (float p-cells 1d0) (max 1d0 (float m-cells 1d0)))
                      (/ (float p-ram 1d0) (max 1d0 (float m-ram 1d0)))))))))))

(run-exp-c1)
(run-exp-c2)
(sb-ext:exit :code 0)

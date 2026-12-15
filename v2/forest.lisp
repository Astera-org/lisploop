(in-package #:lisploop2)

;;; Packed derivations for a one-row semantic quotient. See docs/v2_reflective_search/protocol.md
;;; "Refining a graph of expressions". A branch is a variable or (op . inputs).
;;; One edge into the class of v stands for every term obtained by choosing
;;; any derivation of each input. Recurrences like id(v) are well-founded
;;; under a decreasing node bound. Leaves with equal values still get
;;; separate edges. Ordinary witnesses require strict ground results.
;;; Demand search also retains faults and the VM's IF and TRY. All
;;; operators have positive integer prices. Each split reserves the same
;;; operator cost as forward enumeration, even for a nonminimal spelling.
;;; Supplied function values are opaque leaves. CELL= compares their
;;; names, including a closure's program and captured environment.
(defstruct derivations value cost best edges)
(defstruct forest ledger visit partitions unary-reader retain-faults
  (links 0) (visits 0) (calls 0) (splits 0) (classes 0) (merges 0))

(defvar *position-table* nil "Optional actions on positions, shared across packed witness searches.")
(declaim (ftype function position-reader))

(defun forest-link (forest node edge)
  (when (> (incf (forest-links forest)) *forest-limit*) (throw 'forest-limit :memory))
  (charge (forest-ledger forest) :pack)
  (push edge (derivations-edges node))
  nil)

(defun separating-row (p ledger)
  "Prefer a row refuting every same-typed input as an answer. Minimize
the description length of the inputs within each group. No exclusion
is based on bit length, which is only a proxy for execution cost."
  (let ((target (problem-target p)) best shortest copied)
    (dotimes (i (length target) best)
      (let ((bits 0) (alias nil))
        (loop for (tm . col) in (problem-leaves p)
              for tp = (term-type tm) for v = (svref col i) do
          (when (equal tp (problem-type p))
            (charge ledger :compare)
            (when (cell= v (svref target i)) (setf alias t)))
          ;; A closure has no literal code in this codec. It costs
          ;; one reference on every row, irrespective of its body.
          (if (fn-type-p tp)
              (progn (charge ledger :measure) (incf bits))
              (emit-value v tp (lambda (n value)
                                 (declare (ignore value))
                                 (charge ledger :measure)
                                 (incf bits n)))))
        (charge ledger :choice)
        (when (or (null best) (and copied (not alias)) (and (eq copied alias) (< bits shortest)))
          (setf best i copied alias shortest bits))))))

(defun first-quotient (forest p names row)
  (let* ((ledger (forest-ledger forest))
         (bank (make-bank (make-space 1 :name :support) names :types (list (problem-type p))))
         (nodes (make-hash-table))
         (wanted (svref (problem-target p) row)) args)
    (labels ((node (c)
               (or (gethash c nodes)
                   (setf (gethash c nodes)
                         (make-derivations :value (svref (cls-col c) 0) :cost (round (cls-size c))
                                           :best (cls-term c)))))
             (keep (c op inputs)
               (let* ((q (node c)) (edge (cons op (mapcar #'node inputs))))
                 (forest-link forest q edge)
                 (when (and (forest-visit forest) (equal (cls-type c) (problem-type p))
                            (cell= wanted (derivations-value q)))
                   (funcall (forest-visit forest) edge))
                 nil)))
      (charge ledger :witness (1+ (length (problem-leaves p))))
      (dolist (leaf (problem-leaves p))
        (let ((c (add-leaf bank (car leaf) (vector (svref (cdr leaf) row)))))
          (forest-link forest (node c) (car leaf))))
      ;; ON-EVALUATE and ON-NEW run while the same candidate is being
      ;; filed. Only retain links for evaluated, defined applications.
      (when *position-table*
        (setf (bank-unary-reader bank) (position-reader *position-table* ledger)
              (forest-unary-reader forest) (bank-unary-reader bank)))
      (setf (bank-on-evaluate bank)
            (lambda (op inputs col)
              (declare (ignore op))
              (when (fuel-out-p (svref col 0)) (throw 'forest-limit :fuel))
              (setf args inputs))
            (bank-on-new bank)
            (lambda (c)
              (keep c (term-head (cls-term c)) args)
              (and (not (forest-visit forest)) (equal (cls-type c) (problem-type p))
                   (cell= wanted (svref (cls-col c) 0)) :hit))
            (bank-on-collision bank) #'keep)
      (values bank nodes))))

(defun forest-apply (forest op children)
  (incf (forest-calls forest))
  ;; A surrounding program can catch faults. Preserve the first
  ;; failing argument, exactly as EV-STRICT-CALL would.
  (when (and (forest-retain-faults forest) (op-strict op))
    (let ((bad (find-if #'fault-p children :key #'derivations-value)))
      (when bad
        (charge (forest-ledger forest) :split)
        (return-from forest-apply (derivations-value bad)))))
  (let* ((*spent* 0) (*fuel* *cell-fuel*)
         (v (if (and (forest-unary-reader forest) (= (op-arity op) 1))
                (funcall (forest-unary-reader forest) op (derivations-value (first children)))
                (apply (op-fn op) (mapcar #'derivations-value children)))))
    (charge (forest-ledger forest) :split (1+ *spent*))
    (when (fuel-out-p v) (throw 'forest-limit :fuel))
    v))

(defun forest-program (node)
  (let ((best (derivations-best node)))
    (if (term-p best) best (app-op (car best) (mapcar #'forest-program (cdr best))))))

(defun unneeded-child-p (op pending chosen)
  ;; CHOSEN is a reversed prefix. If the VM cannot reach the next
  ;; child on this row, retain its entire previous derivation node.
  ;; Preserve the original cost constraint and every earlier split.
  (when chosen
    (if (op-strict op)
        (some (lambda (n) (fault-p (derivations-value n))) chosen)
        (let ((test (derivations-value (car (last chosen)))))
          (ecase (op-name op)
            (try (not (fault-p test)))
            (if (or (fault-p test) (if (cdr pending) (not test) test))))))))

(defun forest-choices (forest op inputs room divide emit)
  ;; Each child's allowance already reserves the minimum cost of
  ;; every other input. No eager product of sets of representatives.
  (let ((free (- room (round (price (op-name op))) (loop for child in inputs sum (derivations-cost child)))))
    (when (>= free 0)
      (labels ((walk (pending spare chosen)
                 (if pending
                     (let* ((first (car pending)) (bound (+ spare (derivations-cost first))))
                       (if (and (forest-retain-faults forest)
                                (unneeded-child-p op pending chosen))
                           (progn
                             (charge (forest-ledger forest) :bypass)
                             (walk (cdr pending) spare (cons first chosen)))
                           (dolist (part (funcall divide first bound))
                             (walk (cdr pending) (- bound (derivations-cost part)) (cons part chosen)))))
                     (let* ((args (reverse chosen)) (value (forest-apply forest op args)))
                       (when (or (not (status-p value))
                                 (and (forest-retain-faults forest) (fault-p value)))
                         (funcall emit value (- room spare) (cons op args)))))))
        (walk inputs free nil)))))

(defvar *partition-meter* nil)

(defun split-quotient (forest root row leaves want allowance &optional cache accept)
  "Split by a new row inside the previous inverse image. The memo is
private to that row and that graph, including the exact prior colors.
ACCEPT can classify a root from its value only. Keep the other
partitions intact. An excluded answer may be a needed child of a
successful expression. See the reflective search protocol under
'Before allocating the edges'."
  (let ((memo (or cache (make-hash-table :test 'equal))) (ledger (forest-ledger forest)))
    (incf (forest-splits forest))
    (labels ((divide (q room)
               (charge ledger :lookup)
               (let ((key (cons q room)))
                 (multiple-value-bind (cached seen) (gethash key memo)
                   (if seen cached (setf (gethash key memo) (expand q room))))))
             (expand (q room &optional accept-root)
               (let ((table (make-hash-table)) (out nil))
                 (flet ((emit (v cost edge)
                          (let* ((hash (cell-hash v))
                                 (n (find v (gethash hash table) :key #'derivations-value :test #'cell=)))
                            (if n
                                (incf (forest-merges forest))
                                (progn (incf (forest-classes forest))
                                       (setf n (make-derivations :value v))
                                       (push n (gethash hash table))
                                       (when (or (not accept-root) (funcall accept-root n))
                                         (setf (derivations-cost n) (1+ room))
                                         (push n out))))
                            (cond ((derivations-cost n)
                                   (when (< cost (derivations-cost n))
                                     (setf (derivations-cost n) cost (derivations-best n) edge))
                                   (forest-link forest n edge))
                                  (*partition-meter* (charge *partition-meter* :edges))))))
                   (dolist (e (reverse (derivations-edges q)))
                     (charge ledger :traverse)
                     (incf (forest-visits forest))
                     (if (term-p e)
                         (emit (svref (cdr (assoc e leaves)) row) 1 e)
                         (forest-choices forest (car e) (cdr e) room #'divide #'emit))))
                 (nreverse out))))
      (let ((parts (if (or cache accept) (expand root allowance accept) (divide root allowance))))
        (values (find want parts :key #'derivations-value :test #'cell=) parts)))))

(defun forest-data-p (type)
  (case (type-kind type)
    ((:int :bool :gf) t)
    (:seq (forest-data-p (second type)))
    (:tuple (every #'forest-data-p (rest type)))))

(defun forest-input-p (type)
  (if (fn-type-p type)
      (and (every #'forest-data-p (second type)) (forest-data-p (third type)))
      (forest-data-p type)))

(defun forest-supported-p (bank)
  (every (lambda (op)
           (let ((cost (price (op-name op))))
             (and (plusp cost) (= cost (round cost)) (plusp (op-arity op)) (op-strict op)
                  (forest-data-p (op-res op)) (every #'forest-input-p (op-args op)))))
         (fix-operators bank)))

(defun forest-levels (forest p bank nodes result max-size stream begin end)
  (let* ((ledger (forest-ledger forest)) (target (problem-target p))
         (leaves (problem-leaves p)) (rows (witness-result-rows result))
         (wanted (vector (svref target (first rows)))) (type (problem-type p))
         (caches (and stream
                      (or (forest-partitions forest)
                          (setf (forest-partitions forest) (make-array (length target) :initial-element nil))))))
    (labels ((check (q)
               (let* ((answer (forest-program q)) (miss (witness-mismatch answer leaves target ledger)))
                 (unless miss
                   (setf (witness-result-program result) answer)
                   (return-from forest-levels :fit))
                 (when (member miss rows) (return-from forest-levels :unverified))
                 (setf rows (append rows (list miss)) (witness-result-rows result) rows)))
             (enlarge (size)
               ;; Ranking does not close the level. All delayed edges
               ;; must be available before a larger parent is considered.
               (loop for step = (raw-enumerate bank size ledger (remaining-work ledger most-positive-fixnum))
                     unless (eq step :pass) return step))
             (root () (gethash (lookup bank wanted type) nodes))
             (probe-root (q size)
               (loop for k from 1 while q do
                 (when (= k (length rows)) (check q))
                 (let* ((r (nth k rows))
                        (cache (and caches
                                    (or (svref caches r)
                                        (setf (svref caches r) (make-hash-table :test 'equal))))))
                   (setf q (split-quotient forest q r leaves (svref target r) size cache)))))
             (handle-edge (edge)
               ;; A new root edge costs exactly the current level.
               ;; Children have strictly smaller costs. Their alternatives
               ;; under this bound are complete before the first such edge.
               (let ((size (round (cursor-size (bank-cursor bank)))))
                 (probe-root (make-derivations :cost size :best edge :edges (list edge)) size))))
      (unless (forest-supported-p bank) (return-from forest-levels :unsupported))
      (when caches
        (setf (forest-visit forest) #'handle-edge
              (bank-skip-op bank) (lambda (op size)
                                    (and (= size max-size) (not (equal (op-res op) type))))))
      (loop for size from begin to end do
        (when caches
          ;; Retain partitions for children between levels, including
          ;; across scheduler steps. Each has strictly less room than
          ;; the root, so no later edge can change the remembered
          ;; partition. Never cache the growing root at this level.
          ;; New programs can use old root edges with more expensive
          ;; inputs. Do this even if the current level has no new edges.
          (when (root) (probe-root (root) size)))
        (let ((step (enlarge size)))
          (when (or (eq step :hit) (and (null caches) (= size 1) (root))) (check (root)))
          (when (eq step :hit) (setf step (enlarge size)))
          (unless (eq step :done) (return-from forest-levels :cutoff)))
        (unless caches (probe-root (root) size)))
      (if (< end (floor max-size)) :paused :miss))))

(defstruct (packing (:constructor make-packing (graph)))
  graph bank nodes (next 1) estimate (result (make-witness-result)))

(defun start-packing (state p names paced)
  (let* ((graph (packing-graph state)) (ledger (forest-ledger graph)) (result (packing-result state)))
    (assert (and (plusp (problem-n p)) (values-only-p (problem-target p))
                 (every (lambda (lf) (eq :var (term-kind (car lf)))) (problem-leaves p))))
    (unless (and (forest-data-p (problem-type p))
                 (every (lambda (lf) (and (forest-input-p (term-type (car lf)))
                                          (values-only-p (cdr lf)))) (problem-leaves p)))
      (throw 'forest-limit :unsupported))
    (let ((row (if *choose-witness-row* (separating-row p ledger) 0)))
      (setf (witness-result-rows result) (list row)
            (witness-result-starts result) (if *choose-witness-row* (problem-n p) 1))
      (multiple-value-bind (bank nodes) (first-quotient graph p names row)
        (setf (packing-bank state) bank (packing-nodes state) nodes))
      (when paced (setf (bank-costs (packing-bank state)) (make-hash-table))))))

(defun predict-packing (state ledger)
  "Same typed products as PREDICTED-LEVEL-COST, over one row. Add
the price of retaining an edge. Size increments can introduce a new
way of spelling an old value even when no new class will be created."
  (let ((bank (packing-bank state)))
    (charge ledger :prediction (length (fix-operators bank)))
    (multiple-value-bind (terms cells) (level-candidates bank (packing-next state))
      (setf (packing-estimate state) (max 1 (+ terms cells))))))

(defun advance-packing (state p names budget max-size stream paced)
  "Advance a private bank through whole sizes. Only :PAUSED is
resumable. A cutoff anywhere inside a split discards the whole bank."
  (let* ((result (packing-result state)) (graph (packing-graph state))
         (ledger (forest-ledger graph)) (start (ledger-total ledger))
         (begin (packing-next state)) (end (if paced (min begin (floor max-size)) (floor max-size))))
    (assert (or (null (packing-bank state)) (eq :paused (witness-result-status result))))
    (setf (witness-result-status result)
          (catch 'forest-limit
            (with-work-limit (ledger budget :cutoff)
              (unless (packing-bank state) (start-packing state p names paced))
              (let ((status (forest-levels graph p (packing-bank state) (packing-nodes state)
                                           result max-size stream begin end)))
                (when (eq status :paused)
                  (setf (packing-next state) (1+ end))
                  (predict-packing state ledger))
                status))))
    (let ((bank (packing-bank state)))
      (when bank
        (setf (witness-result-candidates result) (+ (bank-candidates bank) (forest-calls graph))
              (witness-result-classes result) (+ (bank-size bank) (forest-classes graph))
              (witness-result-collisions result) (+ (bank-collisions bank) (forest-merges graph)))))
    (incf (witness-result-work result) (- (ledger-total ledger) start))
    (setf (forest-visit graph) nil)
    (values result graph)))

(defun forest-search (p names ledger budget &key (max-size *max-size*) (stream t))
  "Keep all observed spellings. Split only the inverse image of the
target, after an exact refutation. With STREAM false wait for complete
levels, a diagnostic control. No status justifies pruning a different bank."
  (advance-packing (make-packing (make-forest :ledger ledger)) p names budget max-size stream nil))

(defun paced-witness-route (p)
  ;; Charge a single cumulative limit, even when another route takes
  ;; over between sizes. Partial progress is visible in the derivation
  ;; record just like ordinary leaf enumeration. See the protocol's
  ;; 'Giving the scheduler a choice at each size'.
  (let* ((ledger (search-ledger *search*)) (state (make-packing (make-forest :ledger ledger)))
         (result (packing-result state)) limit ops event)
    (make-route
     :name :witness :bound (lambda () (max 2 (packing-next state)))
     :cost (lambda () (or (packing-estimate state) (witness-start-cost p)))
     :step
     (lambda (budget)
       (let ((*library* *witness-ops*) (old (witness-result-classes result)))
         (unless limit (setf ops (witness-operators p) limit (witness-limit budget)))
         (let ((prior (witness-result-work result)))
           (advance-packing state p ops (min budget (- limit prior)) (witness-size-limit) t t)
           (setf budget (min limit (+ prior budget))))
         (incf (search-classes *search*) (- (witness-result-classes result) old))
         (setf event (report-witness result ops (packing-graph state) event))
         (if (eq :paused (witness-result-status result))
             :working
             (progn
               (offer-witness p result)
               (continue-witness p ops ledger result budget)
               :exhausted)))))))

(defun forest-summary (forest)
  (when forest
    (list :links (forest-links forest) :traversals (forest-visits forest)
          :splits (forest-splits forest) :calls (forest-calls forest))))

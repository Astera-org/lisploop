;;; A read-only instrument over v2/: what could a backward-reachability bound on labels leave out
;;; of a search, at most?
;;;
;;; Nothing in the search is changed. Three functions of the kernel are wrapped so that every
;;; candidate a problem's bank evaluates, and every candidate the early comparison compares, is
;;; written down with its cost. When a task ends, each class of each bank is given its labels
;;; under an abstraction, and from them a lower bound H on the further cost at which a term built
;;; on the class could have the labels of the wanted column: the shortest path, backward from the
;;; target's labels, in the graph that probes of the operators draw between labels.
;;;
;;; A class of size s is NEEDED by no answer smaller than s + H. So a search that knew the size B
;;; of the answer would store the class only if s + H <= B, and would evaluate a candidate only if
;;; every class it is built on is stored. The instrument counts the cells of the search as it ran
;;; that such a filter keeps. That is a ceiling for any mechanism that reads these tables: one
;;; that does not know B does at least this work.
;;;
;;; For a bank that gave the answer of one of its problems, B is the size of that answer. For any
;;; other bank B is the frontier the search reached there, so the two searches have ruled out the
;;; same sizes.

(in-package #:lisploop2)

;;; --- 1. the record of a search ---

(defconstant +no-class+ #xFFFFFFFF)

(defstruct rec
  (lev (make-array 256 :element-type '(unsigned-byte 8) :adjustable t :fill-pointer 0))
  (cost (make-array 256 :element-type '(unsigned-byte 32) :adjustable t :fill-pointer 0))
  (args (make-array 768 :element-type '(unsigned-byte 32) :adjustable t :fill-pointer 0))
  (res (make-array 256 :element-type '(unsigned-byte 32) :adjustable t :fill-pointer 0))
  (pending 0)
  (bounded 0))   ; the cells of the candidates evaluated while a look-ahead was installed on the bank

(defvar *recs* (make-hash-table :test 'eq) "bank -> the candidates it evaluated")
(defvar *compares* (make-hash-table :test 'eq) "wanted column -> the candidates compared with it")
(defvar *last-search* nil)

(defun reset-record ()
  (clrhash *recs*) (clrhash *compares*) (setf *last-search* nil))

(defun push-args (rec args)
  (loop for k below 3
        do (vector-push-extend (let ((a (nth k args))) (if a (cls-id a) +no-class+)) (rec-args rec))))

(defun install-recorder ()
  (let ((orig (fdefinition 'new-shared-bank)))
    (setf (fdefinition 'new-shared-bank)
          (lambda (p terms)
            (let ((shared (funcall orig p terms)))
              (setf (gethash (shared-bank shared) *recs*) (make-rec))
              shared))))
  (let ((orig (fdefinition 'stage-candidate)))
    (setf (fdefinition 'stage-candidate)
          (lambda (bank op args)
            (prog1 (funcall orig bank op args)
              (let ((rec (gethash bank *recs*)))
                (when rec (setf (rec-pending rec) (bank-debt bank))))))))
  (let ((orig (fdefinition 'file-candidate)))
    (setf (fdefinition 'file-candidate)
          (lambda (bank)
            (let ((rec (gethash bank *recs*)))
              (when rec
                (destructuring-bind (op args hash any) (bank-staged bank)
                  (let ((old (and any (lookup bank (bank-buffer bank) (op-res op) hash))))
                    (vector-push-extend (round (cursor-size (bank-cursor bank))) (rec-lev rec))
                    (vector-push-extend (rec-pending rec) (rec-cost rec))
                    (when (bank-skip-op bank) (incf (rec-bounded rec) (rec-pending rec)))
                    (push-args rec args)
                    (vector-push-extend (cond ((not any) +no-class+) (old (cls-id old)) (t (bank-size bank)))
                                        (rec-res rec))))))
            (funcall orig bank))))
  (let ((orig (fdefinition 'candidate-matches-p)))
    (setf (fdefinition 'candidate-matches-p)
          (lambda (op args target n)
            (multiple-value-bind (fits rows extra) (funcall orig op args target n)
              (let ((rec (or (gethash target *compares*) (setf (gethash target *compares*) (make-rec)))))
                (vector-push-extend (round (+ (price (op-name op)) (reduce #'+ args :key #'cls-size)))
                                    (rec-lev rec))
                (vector-push-extend (+ rows extra) (rec-cost rec))
                (push-args rec args))
              (values fits rows extra)))))
  (let ((orig (fdefinition 'solve-rows)))
    (setf (fdefinition 'solve-rows)
          (lambda (task rows budget)
            (multiple-value-prog1 (funcall orig task rows budget)
              (setf *last-search* *search*))))))

;;; --- 2. features: what a value is seen as ---
;;;
;;; A feature gives each value of one kind a label, a number below its SIZE. +WILD+ is the label
;;; of a value the probes never showed, and it constrains nothing. Every type has the feature
;;; that gives every value the label 0: on it alone the bound is the reach of types
;;; (TYPE-REACH of synth.lisp).

(defconstant +wild+ 65535)

(defstruct feat name kind size fn (reads 1) (id 0))   ; FN: a column -> its labels. READS: label reads for one value

(defun kind-of (type)
  (cond ((equal type '(:seq :int)) :seq) ((eq type :int) :int) ((eq type :bool) :bool) (t :other)))

(defun make-labels (n &optional (initial +wild+))
  (make-array n :element-type '(unsigned-byte 16) :initial-element initial))

(defun constant-feature (kind)
  (make-feat :name "type" :kind kind :size 1 :reads 0 :fn (lambda (column) (make-labels (length column) 0))))

(defun value-feature (name kind size fn)
  "A feature written by hand: FN gives a value its label."
  (make-feat :name name :kind kind :size size
             :fn (lambda (column)
                   (let ((out (make-labels (length column))))
                     (dotimes (r (length column) out)
                       (let ((v (svref column r)))
                         (unless (status-p v) (setf (aref out r) (funcall fn v)))))))))

(defun word-value (term w)
  "The value of the word TERM, a term over W, on the value W."
  (ecase (term-kind term)
    (:var w)
    (:const (term-head term))
    (:app (let* ((op (term-head term))
                 (args (mapcar (lambda (a) (word-value a w)) (term-args term))))
            (or (and (op-strict op) (find-if #'status-p args))
                (let ((*spent* 0) (*fuel* 10000)) (apply (op-fn op) args)))))))

(defun term-feature (kind term cells size)
  "A feature that is a word of the kernel's kind: the term over W, and the table from its value
to a label (vocab.lisp)."
  (make-feat :name (format nil "~a" term) :kind kind :size size
             :fn (lambda (column)
                   (let* ((n (length column)) (out (make-labels n)))
                     (dotimes (r n out)
                       (let ((v (svref column r)))
                         (unless (status-p v)
                           (setf (aref out r) (gethash (cell-label-key (word-value term v)) cells +wild+)))))))))

(defun joint-feature (kind parts)
  "One feature that is all of PARTS together. Its labels are the tuples the probes show; the
table is filled while FILLING is true (the labelling of the probe values) and only read after."
  (let ((ids (make-hash-table :test 'equal)) (feat nil))
    (setf feat
          (make-feat :name (format nil "joint of ~d" (length parts)) :kind kind :size 0
                     :reads (reduce #'+ parts :key #'feat-reads)
                     :fn (lambda (column &optional filling)
                           (let* ((n (length column)) (out (make-labels n))
                                  (each (mapcar (lambda (p) (funcall (feat-fn p) column)) parts)))
                             (dotimes (r n out)
                               (let ((key (mapcar (lambda (labels) (aref labels r)) each)))
                                 (unless (member +wild+ key)
                                   (let ((id (or (gethash key ids)
                                                 (and filling
                                                      (setf (gethash key ids) (hash-table-count ids))))))
                                     (when id (setf (aref out r) id))))))
                             (when filling (setf (feat-size feat) (hash-table-count ids)))
                             out))))
    feat))

(defun hand-features ()
  "The four words of Experiment C2 for a sequence, and three of the same sort for an integer."
  (list
   (value-feature "length to 4" :seq 5 (lambda (s) (min (length s) 4)))
   (value-feature "parities present" :seq 4
                  (lambda (s) (let ((ev (some #'evenp s)) (od (some #'oddp s)))
                                (cond ((and ev od) 3) (ev 1) (od 2) (t 0)))))
   (value-feature "signs present" :seq 4
                  (lambda (s) (let ((pos (some #'plusp s)) (neg (some #'minusp s)))
                                (cond ((zerop (length s)) 0) ((and pos neg) 3) (neg 2) (t 1)))))
   (value-feature "order" :seq 4
                  (lambda (s) (let ((asc t) (desc t))
                                (loop for i from 1 below (length s)
                                      do (when (< (svref s i) (svref s (1- i))) (setf asc nil))
                                         (when (> (svref s i) (svref s (1- i))) (setf desc nil)))
                                (cond ((and asc desc) 0) (asc 1) (desc 2) (t 3)))))
   (value-feature "parity" :int 2 (lambda (x) (mod x 2)))
   (value-feature "sign" :int 3 (lambda (x) (cond ((minusp x) 0) ((zerop x) 1) (t 2))))
   (value-feature "size to 4" :int 5 (lambda (x) (min (abs x) 4)))))

(defun boolean-feature ()
  (value-feature "truth" :bool 2 (lambda (b) (if b 1 0))))

;;; --- 3. probes: the operators run as small programs run them ---

(defstruct obs op args res)

(defvar *probe-pool* nil
  "When set, (sequences . integers) drawn from the inputs of the tasks in hand: the made-up rows
are then drawn from them. When nil they are drawn as vocab.lisp draws them.")

(defun draw-base (state)
  "The four leaves of one made-up row: two sequences and two integers."
  (flet ((seq () (if *probe-pool*
                     (let ((pool (car *probe-pool*))) (svref pool (random (length pool) state)))
                     (probe-sequence state)))
         (int () (if (and *probe-pool* (plusp (length (cdr *probe-pool*))) (zerop (random 2 state)))
                     (let ((pool (cdr *probe-pool*))) (svref pool (random (length pool) state)))
                     (- (random 19 state) 9))))
    (list (cons (seq) '(:seq :int)) (cons (seq) '(:seq :int))
          (cons (int) :int) (cons (int) :int) (cons 0 :int) (cons 1 :int))))

(defun apply-cell (op args)
  "OP on the values ARGS, with fuel. Returns the value and the cells it cost."
  (let ((*spent* 0) (*fuel* 50000))
    (let ((v (apply (op-fn op) args)))
      (values v (1+ *spent*)))))

(defun sample-probes (ops &key (rows 300) (grow 12) (draws 4) (seed 20261207))
  "Observations of each of OPS: on each of ROWS made-up rows a pool of values is grown by two
rounds of GROW random applications, so its values are what terms of up to two operators give;
then each operator is applied DRAWS times to arguments from the pool of one row. An operator of
one argument is applied as well to every distinct value that any pool holds, at most 2,000 of
them. Returns the observations and the cells spent."
  (let ((state (sb-ext:seed-random-state seed)) (found '()) (cells 0)
        (distinct (make-hash-table :test 'equalp)))
    (labels ((pick (pool type)
               ;; an entry (value . type) of POOL of TYPE, or nil
               (let ((of-type (remove-if-not (lambda (e) (equal (cdr e) type)) pool)))
                 (and of-type (nth (random (length of-type) state) of-type))))
             (try-op (op pool)
               ;; OP on arguments drawn from POOL: its value, the arguments, and true; or nil
               (let ((entries (loop for type in (op-args op) collect (pick pool type))))
                 (unless (member nil entries)
                   (let ((args (mapcar #'car entries)))
                     (multiple-value-bind (v spent) (apply-cell op args)
                       (incf cells spent)
                       (values v args t)))))))
      (dotimes (r rows)
        (let ((pool (draw-base state)))
          (loop repeat 2
                do (let ((new '()))
                     (loop repeat grow
                           do (let ((op (nth (random (length ops) state) ops)))
                                (multiple-value-bind (v args ok) (try-op op pool)
                                  (declare (ignore args))
                                  (when (and ok (not (status-p v))) (push (cons v (op-res op)) new)))))
                     (setf pool (append pool new))))
          (dolist (e pool)
            (when (< (hash-table-count distinct) 2000)
              (setf (gethash (cons (car e) (cdr e)) distinct) t)))
          (dolist (op ops)
            (loop repeat draws
                  do (multiple-value-bind (v args ok) (try-op op pool)
                       (when (and ok (not (status-p v)))
                         (push (make-obs :op op :args args :res v) found)))))))
      (dolist (op ops)
        (when (= 1 (op-arity op))
          (loop for (value . type) being the hash-keys of distinct
                do (when (equal type (first (op-args op)))
                     (multiple-value-bind (v spent) (apply-cell op (list value))
                       (incf cells spent)
                       (unless (status-p v) (push (make-obs :op op :args (list value) :res v) found))))))))
    (values found cells)))

;;; --- 4. an abstraction: features for each kind, and the relations the probes show ---

(defstruct absn
  name
  feats        ; kind -> list of features, the constant one first
  rel          ; (op position feature-in feature-out) -> list of (a . b): a was seen to give b
  seen         ; (op position feature-in) -> hash set of the labels seen there
  tight        ; true: the other argument of a two-argument step is read from the bank (section 6b)
  (rel3 (make-hash-table))   ; KEY3 of (op position feature-in feature-out feature-of-the-other)
                             ; -> table from a * 65536 + b to the labels the other argument had
  (wcache (make-hash-table :test 'equal))
  build-cells)

(defun feats-of (absn type) (cdr (assoc (kind-of type) (absn-feats absn))))

(defun key3 (op k fi fo fs)
  (+ (* 64 (+ (* 64 (+ (* 64 (+ (* 4 (op-id op)) k)) (feat-id fi))) (feat-id fo))) (feat-id fs)))

(defun build-absn (name features observations &key tight)
  "The abstraction NAME with FEATURES, a list of features of any kinds, and its relations from
OBSERVATIONS. The values the observations hold are labelled once, by column."
  (let* ((constants (mapcar #'constant-feature '(:seq :int :bool :other)))
         (feats (loop for kind in '(:seq :int :bool :other)
                      collect (cons kind (cons (find kind constants :key #'feat-kind)
                                               (remove kind features :key #'feat-kind :test-not #'eq)))))
         (absn (make-absn :name name :feats feats :tight tight
                          :rel (make-hash-table :test 'equal) :seen (make-hash-table :test 'equal)))
         (pools (make-hash-table :test 'eq))   ; kind -> (table value -> index . list of values)
         (labels-of (make-hash-table :test 'eq)))   ; feature -> labels of the pooled values
    (let ((id -1))
      (loop for (nil . list) in feats do (dolist (f list) (setf (feat-id f) (incf id)))))
    (flet ((place (value type)
             (let* ((kind (kind-of type))
                    (pool (or (gethash kind pools)
                              (setf (gethash kind pools) (cons (make-hash-table :test 'equalp) nil)))))
               (or (gethash value (car pool))
                   (prog1 (setf (gethash value (car pool)) (hash-table-count (car pool)))
                     (push value (cdr pool)))))))
      (let ((placed (loop for o in observations
                          collect (cons (loop for a in (obs-args o) for type in (op-args (obs-op o))
                                              collect (place a type))
                                        (place (obs-res o) (op-res (obs-op o)))))))
        (maphash (lambda (kind pool)
                   (let ((column (coerce (reverse (cdr pool)) 'simple-vector)))
                     (dolist (f (cdr (assoc kind feats)))
                       (setf (gethash f labels-of)
                             (if (zerop (feat-size f))
                                 (funcall (feat-fn f) column t)   ; a joint feature fills its table
                                 (funcall (feat-fn f) column))))))
                 pools)
        (loop for o in observations for (places . out) in placed
              do (let ((op (obs-op o)))
                   (loop for at in places for type in (op-args op) for k from 0
                         do (dolist (fi (feats-of absn type))
                              (let ((a (aref (gethash fi labels-of) at)))
                                (unless (= a +wild+)
                                  (setf (gethash a (or (gethash (list op k fi) (absn-seen absn))
                                                       (setf (gethash (list op k fi) (absn-seen absn))
                                                             (make-hash-table))))
                                        t)
                                  (dolist (fo (feats-of absn (op-res op)))
                                    (let ((b (aref (gethash fo labels-of) out)))
                                      (unless (= b +wild+)
                                        (pushnew (cons a b) (gethash (list op k fi fo) (absn-rel absn))
                                                 :test #'equal)
                                        (when (and tight (= 2 (op-arity op)))
                                          (let ((other (nth (- 1 k) places)))
                                            (dolist (fs (feats-of absn (nth (- 1 k) (op-args op))))
                                              (let ((key (key3 op k fi fo fs)))
                                                (pushnew (aref (gethash fs labels-of) other)
                                                         (gethash (+ (* 65536 a) b)
                                                                  (or (gethash key (absn-rel3 absn))
                                                                      (setf (gethash key (absn-rel3 absn))
                                                                            (make-hash-table)))))))))))))))))))
      absn)))

;;; --- 5. the graph of one bank, and distances in it ---
;;;
;;; A node is a type, a feature of its kind, and a label. There is an edge from a node u to a
;;; node v when some operator, with u's value as one argument, was seen to give v's label; its
;;; cost is the operator's price and the sizes of the smallest classes of its other arguments,
;;; as TYPE-REACH counts a step. A label that the probes never showed as that argument of the
;;; operator may give anything. With IF-EDGES a conditional is a step as well: from a Boolean,
;;; and from a class of the goal's type to anything, since a branch need fit on some rows only.

(defstruct graph types offsets n w absn goal   ; W: n x n step costs, 255 for none
  (dists (make-hash-table)) (rows (make-hash-table :test 'equal)) masks)

(defun offset (graph type feature)
  (cdr (assoc (cons type feature) (graph-offsets graph) :test #'equal)))

(defun node (graph type feature label)
  (let ((entry (assoc (cons type feature) (graph-offsets graph) :test #'equal)))
    (and entry (< label (feat-size feature)) (+ (cdr entry) label))))

(defun bank-graph (absn bank goal if-edges &optional tight)
  "The graph of BANK's operators under ABSN toward a problem of type GOAL. Cached. With TIGHT the
edges that the probes showed through an operator of two arguments are left out: they are put in
row by row (section 6b)."
  (let ((smallest '()))
    (loop for c across (bank-all bank)
          do (let ((entry (assoc (cls-type c) smallest :test #'equal)) (size (round (cls-size c))))
               (cond ((null entry) (push (cons (cls-type c) size) smallest))
                     ((< size (cdr entry)) (setf (cdr entry) size)))))
    (ops-graph absn (fix-operators bank)
               (sort smallest #'string< :key (lambda (e) (format nil "~s" (car e))))
               goal if-edges tight)))

(defun ops-graph (absn ops smallest goal if-edges &optional tight)
  "The graph of the operators OPS under ABSN toward GOAL. SMALLEST is an alist from a type to the
size of the smallest term of that type. Cached."
  (let ((key (list (mapcar #'op-id ops) smallest goal if-edges tight)))
    (or (gethash key (absn-wcache absn))
        (setf (gethash key (absn-wcache absn))
              (let* ((types (remove-duplicates
                             (append (list goal) (mapcar #'car smallest)
                                     (loop for op in ops append (cons (op-res op) (copy-list (op-args op)))))
                             :test #'equal))
                     (offsets '()) (n 0))
                (dolist (type types)
                  (dolist (f (feats-of absn type))
                    (push (cons (cons type f) n) offsets)
                    (incf n (feat-size f))))
                (let* ((w (make-array (list n n) :element-type '(unsigned-byte 8) :initial-element 255))
                       (graph (make-graph :types types :offsets offsets :n n :w w :absn absn :goal goal)))
                  (flet ((size-of (type) (cdr (assoc type smallest :test #'equal)))
                         (edge (u v cost)
                           (when (and u v (< cost (aref w u v))) (setf (aref w u v) (min 254 cost)))))
                    (dolist (op ops)
                      (loop for type in (op-args op) for k from 0
                            do (let ((others (loop for other in (op-args op) for j from 0
                                                   unless (= j k) collect (size-of other))))
                                 (unless (member nil others)
                                   (let ((cost (+ (round (price (op-name op))) (reduce #'+ others))))
                                     (dolist (fi (feats-of absn type))
                                       (let ((seen (gethash (list op k fi) (absn-seen absn)))
                                             (from (offset graph type fi)))
                                         (dolist (fo (feats-of absn (op-res op)))
                                           (let ((to (offset graph (op-res op) fo)))
                                             (unless (and tight (= 2 (op-arity op)))
                                               (loop for (a . b) in (gethash (list op k fi fo) (absn-rel absn))
                                                     do (edge (+ from a) (+ to b) cost)))
                                             ;; a label never seen there may give anything
                                             (dotimes (a (feat-size fi))
                                               (unless (and seen (gethash a seen))
                                                 (dotimes (b (feat-size fo))
                                                   (edge (+ from a) (+ to b) cost)))))))))))))
                    (when (and if-edges (size-of goal))
                      (let ((from-guard (+ (round (price 'if)) (* 2 (size-of goal))))
                            (from-branch (and (size-of :bool)
                                              (+ (round (price 'if)) (size-of :bool) (size-of goal)))))
                        (dolist (fo (feats-of absn goal))
                          (dotimes (b (feat-size fo))
                            (let ((v (node graph goal fo b)))
                              (dolist (fi (feats-of absn :bool))
                                (dotimes (a (feat-size fi)) (edge (node graph :bool fi a) v from-guard)))
                              (when from-branch
                                (dolist (fi (feats-of absn goal))
                                  (dotimes (a (feat-size fi)) (edge (node graph goal fi a) v from-branch))))))))))
                  graph))))))

(defun distances-to (graph target)
  "The least cost from every node of GRAPH to the node TARGET: a vector, 255 for no path."
  (let ((key target))
    (or (gethash key (graph-dists graph))
        (setf (gethash key (graph-dists graph))
              (let* ((n (graph-n graph)) (w (graph-w graph))
                     (dist (make-array n :element-type '(unsigned-byte 8) :initial-element 255))
                     (done (make-array n :element-type 'bit :initial-element 0)))
                (setf (aref dist target) 0)
                (loop
                  (let ((best nil) (best-d 255))
                    (dotimes (v n)
                      (when (and (zerop (aref done v)) (< (aref dist v) best-d))
                        (setf best v best-d (aref dist v))))
                    (unless best (return))
                    (setf (aref done best) 1)
                    (dotimes (u n)
                      (let ((step (aref w u best)))
                        (when (and (< step 255) (zerop (aref done u)) (< (+ best-d step) (aref dist u)))
                          (setf (aref dist u) (+ best-d step)))))))
                dist)))))

;;; --- 6. the bound H for the classes of a bank, toward one problem ---
;;;
;;; A class that has the target's labels under every feature on every row may be the answer
;;; itself: its bound is 0. Any other class needs one step at least, and whatever the steps are,
;;; they take its label under ANY feature to the target's label under ANY feature, so the bound
;;; is the largest, over the rows and both choices of feature, of the least cost of a path of
;;; one step or more.

(defun step-distances-to (graph target)
  "The least cost of a path of one edge or more from every node of GRAPH to the node TARGET."
  (let ((key (- -1 target)))
    (or (gethash key (graph-dists graph))
        (setf (gethash key (graph-dists graph))
              (let* ((n (graph-n graph)) (w (graph-w graph)) (dist (distances-to graph target))
                     (out (make-array n :element-type '(unsigned-byte 8) :initial-element 255)))
                (dotimes (u n out)
                  (let ((best 255))
                    (dotimes (x n)
                      (let ((step (aref w u x)))
                        (when (and (< step 255) (< (aref dist x) 255) (< (+ step (aref dist x)) best))
                          (setf best (+ step (aref dist x))))))
                    (setf (aref out u) best))))))))

;;; A path of values shows, under ONE feature for each kind of value, a path in the graph that
;;; stays on the nodes of those features. So the bound is taken in each such part of the graph
;;; on its own, and the largest is kept. Taken in the whole graph it would be far too small: a
;;; path there may leave a word for the feature that tells nothing and come back to any label.

(defun graph-parts (graph)
  "For each choice of one feature for each kind: (the features . the bit vector of their nodes)."
  (or (graph-masks graph)
      (setf (graph-masks graph)
            (let ((choices (list '())))
              (loop for (nil . feats) in (absn-feats (graph-absn graph))
                    do (setf choices (loop for f in feats
                                           append (mapcar (lambda (rest) (cons f rest)) choices))))
              (loop for choice in choices
                    collect (let ((mask (make-array (graph-n graph) :element-type 'bit :initial-element 0)))
                              (loop for ((nil . f) . start) in (graph-offsets graph)
                                    do (when (member f choice :test #'eq)
                                         (fill mask 1 :start start :end (+ start (feat-size f)))))
                              (cons choice mask)))))))

(defun step-distances-in (graph target index mask)
  "As STEP-DISTANCES-TO, through the nodes of MASK only: the part of GRAPH numbered INDEX."
  (declare (type simple-bit-vector mask))
  (let ((key (+ target (* (graph-n graph) (1+ index)))))
    (or (gethash key (graph-dists graph))
        (setf (gethash key (graph-dists graph))
              (let* ((n (graph-n graph)) (w (graph-w graph))
                     (dist (make-array n :element-type '(unsigned-byte 8) :initial-element 255))
                     (done (make-array n :element-type 'bit :initial-element 0))
                     (out (make-array n :element-type '(unsigned-byte 8) :initial-element 255)))
                (declare (type (simple-array (unsigned-byte 8) (* *)) w))
                (setf (aref dist target) 0)
                (loop
                  (let ((best nil) (best-d 255))
                    (dotimes (v n)
                      (when (and (= 1 (sbit mask v)) (zerop (aref done v)) (< (aref dist v) best-d))
                        (setf best v best-d (aref dist v))))
                    (unless best (return))
                    (setf (aref done best) 1)
                    (dotimes (u n)
                      (when (and (= 1 (sbit mask u)) (zerop (aref done u)))
                        (let ((step (aref w u best)))
                          (when (and (< step 255) (< (+ best-d step) (aref dist u)))
                            (setf (aref dist u) (+ best-d step))))))))
                (dotimes (u n out)
                  (when (= 1 (sbit mask u))
                    (let ((best 255))
                      (dotimes (x n)
                        (when (= 1 (sbit mask x))
                          (let ((step (aref w u x)))
                            (when (and (< step 255) (< (aref dist x) 255) (< (+ step (aref dist x)) best))
                              (setf best (+ step (aref dist x)))))))
                      (setf (aref out u) best)))))))))

(defun row-bounds (graph target-labels r)
  "A vector by node: the largest, over the parts of GRAPH that hold the node, of the cost of a
path of one step or more, in that part, to the label the target has on row R under the part's
feature for the goal. TARGET-LABELS is a list of (feature . labels) for the goal's features."
  (let* ((n (graph-n graph)) (goal (graph-goal graph)) (kind (kind-of goal))
         (worst (make-array n :element-type '(unsigned-byte 8) :initial-element 0)))
    (loop for (choice . mask) in (graph-parts graph) for index from 0
          do (let* ((f (find kind choice :key #'feat-kind))
                    (labels (cdr (assoc f target-labels :test #'eq)))
                    (label (and labels (aref labels r)))
                    (start (and f (offset graph goal f))))
               (when (and label start (< label (feat-size f)))
                 (let ((dist (step-distances-in graph (+ start label) index mask)))
                   (dotimes (u n)
                     (when (and (= 1 (sbit mask u)) (> (aref dist u) (aref worst u)))
                       (setf (aref worst u) (aref dist u))))))))
    worst))

(defun reach-table (graph target-labels n)
  "For each row, the vector of ROW-BOUNDS. Rows on which the target has the same labels share one."
  (let ((per-row (make-array n)))
    (dotimes (r n per-row)
      (let ((key (loop for (nil . labels) in target-labels collect (aref labels r))))
        (setf (svref per-row r)
              (or (gethash key (graph-rows graph))
                  (setf (gethash key (graph-rows graph)) (row-bounds graph target-labels r))))))))

(defun same-labels-p (labelled target-labels n)
  "Do the two lists of (feature . labels), in step, agree on every row where both have a label?"
  (loop for (f . labels) in labelled for (g . wanted) in target-labels
        always (and (eq f g)
                    (dotimes (r n t)
                      (let ((a (aref labels r)) (b (aref wanted r)))
                        (unless (or (= a b) (>= a (feat-size f)) (>= b (feat-size f)))
                          (return nil)))))))

(defun class-bounds (absn bank problems if-edges)
  "For each of PROBLEMS, which have wanted columns: the vector, by class id, of the bound H of
each class of BANK toward it, 255 for a class that cannot reach it. The classes are labelled once."
  (let* ((classes (bank-all bank)) (count (length classes))
         (n (space-n (bank-space bank)))
         (graphs (mapcar (lambda (p) (bank-graph absn bank (problem-type p) if-edges)) problems))
         (wanted (mapcar (lambda (p)
                           (loop for f in (feats-of absn (problem-type p))
                                 collect (cons f (funcall (feat-fn f) (problem-target p)))))
                         problems))
         (tables (mapcar (lambda (graph labels) (reach-table graph labels n)) graphs wanted))
         (out (mapcar (lambda (p) (declare (ignore p))
                        (make-array count :element-type '(unsigned-byte 8) :initial-element 0))
                      problems)))
    (dotimes (i count)
      (let* ((c (aref classes i)) (type (cls-type c))
             (labelled (loop for f in (feats-of absn type)
                             collect (cons f (funcall (feat-fn f) (cls-col c))))))
        (loop for graph in graphs for table in tables for bounds in out
              for p in problems for target-labels in wanted
              do (let ((worst 0))
                   (unless (and (equal type (problem-type p))
                                (same-labels-p labelled target-labels n))
                     (loop for (f . labels) in labelled
                           do (let ((from (offset graph type f)))
                                (when from
                                  (dotimes (r n)
                                    (let ((label (aref labels r)))
                                      (when (< label (feat-size f))
                                        (let ((d (aref (the (simple-array (unsigned-byte 8) (*)) (svref table r))
                                                       (+ from label))))
                                          (when (> d worst) (setf worst d))))))))))
                   (setf (aref bounds i) worst)))))
    out))

;;; --- 6b. the same bound, with the other argument of a two-argument step read from the bank ---
;;;
;;; In the graph above the other argument of an operator may have any label, so one operator of
;;; two arguments joins nearly every label to every other at a cost of two nodes. Here an edge
;;; through such an operator is there on a row only when the probes showed it with a label that
;;; some class of the bank has on that row under every feature, and it costs the size of the
;;; smallest such class. A label that no class has there yet counts at the size of the largest
;;; class, since the first term with it is still to come. The graph then differs from row to
;;; row, so the bound is read on 16 rows at most.

(defparameter *tight-rows* 16)

(defun class-bounds-tight (absn bank problems if-edges)
  "As CLASS-BOUNDS."
  (let* ((classes (bank-all bank)) (count (length classes))
         (rows (loop for r below (min *tight-rows* (space-n (bank-space bank))) collect r))
         (m (length rows))
         (top (loop for c across classes maximize (round (cls-size c))))
         (smallest '())
         (labelled (make-array count))
         (avail (make-hash-table :test 'eq)))   ; feature -> m x size array: least size of a class with the label
    (flet ((sub (column) (map 'simple-vector (lambda (r) (svref column r)) rows)))
      (dotimes (i count)
        (let* ((c (aref classes i)) (size (round (cls-size c))) (col (sub (cls-col c)))
               (entry (assoc (cls-type c) smallest :test #'equal)))
          (cond ((null entry) (push (cons (cls-type c) size) smallest))
                ((< size (cdr entry)) (setf (cdr entry) size)))
          (setf (svref labelled i)
                (loop for f in (feats-of absn (cls-type c))
                      collect (let ((labels (funcall (feat-fn f) col))
                                    (table (or (gethash f avail)
                                               (setf (gethash f avail)
                                                     (make-array (list m (max 1 (feat-size f)))
                                                                 :element-type '(unsigned-byte 8)
                                                                 :initial-element 255)))))
                                (dotimes (r m)
                                  (let ((l (aref labels r)))
                                    (when (and (< l (feat-size f)) (< size (aref table r l)))
                                      (setf (aref table r l) size))))
                                (cons f labels))))))
      (loop for p in problems
            collect
            (let* ((goal (problem-type p))
                   (base (bank-graph absn bank goal if-edges t))
                   (n (graph-n base))
                   (wanted (loop for f in (feats-of absn goal)
                                 collect (cons f (funcall (feat-fn f) (sub (problem-target p))))))
                   (tables (make-array m))
                   (bounds (make-array count :element-type '(unsigned-byte 8) :initial-element 0)))
              (dotimes (r m)
                (let ((w (make-array (list n n) :element-type '(unsigned-byte 8))))
                  (replace (sb-ext:array-storage-vector w) (sb-ext:array-storage-vector (graph-w base)))
                  (dolist (op (fix-operators bank))
                    (when (= 2 (op-arity op))
                      (dotimes (k 2)
                        (let* ((type (nth k (op-args op))) (other (nth (- 1 k) (op-args op)))
                               (least (cdr (assoc other smallest :test #'equal)))
                               (price (round (price (op-name op)))))
                          (when least
                            (dolist (fi (feats-of absn type))
                              (let ((from (offset base type fi)))
                                (dolist (fo (feats-of absn (op-res op)))
                                  (let ((to (offset base (op-res op) fo)))
                                    (loop for (a . b) in (gethash (list op k fi fo) (absn-rel absn))
                                          do (let ((need least))
                                               ;; under each feature of the other argument, the
                                               ;; smallest class that has a label the probes showed
                                               (dolist (fs (feats-of absn other))
                                                 (let* ((seen (gethash (+ (* 65536 a) b)
                                                                       (gethash (key3 op k fi fo fs) (absn-rel3 absn))))
                                                        (table (gethash fs avail))
                                                        (best 255))
                                                   (dolist (label seen)
                                                     (let ((size (cond ((>= label (feat-size fs)) least)
                                                                       ((null table) top)
                                                                       ((= 255 (aref table r label)) top)
                                                                       (t (aref table r label)))))
                                                       (when (< size best) (setf best size))))
                                                   (when (and (< best 255) (> best need)) (setf need best))))
                                               (let ((cost (min 254 (+ price need))) (u (+ from a)) (v (+ to b)))
                                                 (when (< cost (aref w u v)) (setf (aref w u v) cost))))))))))))))
                  (setf (svref tables r)
                        (row-bounds (make-graph :types (graph-types base) :offsets (graph-offsets base)
                                                :n n :w w :absn absn :goal goal :masks (graph-parts base))
                                    wanted r))))
              (dotimes (i count bounds)
                (let* ((c (aref classes i)) (type (cls-type c)) (worst 0))
                  (unless (and (equal type goal) (same-labels-p (svref labelled i) wanted m))
                    (loop for (f . labels) in (svref labelled i)
                          do (let ((from (offset base type f)))
                               (when from
                                 (dotimes (r m)
                                   (let ((label (aref labels r)))
                                     (when (< label (feat-size f))
                                       (let ((d (aref (the (simple-array (unsigned-byte 8) (*)) (svref tables r))
                                                      (+ from label))))
                                         (when (> d worst) (setf worst d))))))))))
                  (setf (aref bounds i) worst))))))))

;;; --- 7. what a filter keeps of the search as it ran ---

(defun class-derivations (bank)
  "By class id: the ids of the classes that the class's own term is built on."
  (let* ((classes (bank-all bank)) (by-term (make-hash-table :test 'eq))
         (out (make-array (length classes))))
    (loop for c across classes do (setf (gethash (cls-term c) by-term) (cls-id c)))
    (loop for c across classes
          do (setf (svref out (cls-id c))
                   (and (eq :app (term-kind (cls-term c)))
                        (loop for a in (term-args (cls-term c))
                              collect (gethash a by-term)))))
    (values out by-term)))

(defun answer-in-bank (p by-term)
  "When the term P found (its solution, or a term it still holds that is no conditional) is a
class of the bank, or one operator applied to classes of it: its size and the ids of those
classes. Otherwise nil."
  (let ((term (or (problem-solution p)
                  (and (problem-held p) (not (fit-strict (problem-held p))) (held-term p)))))
    (when term
      (cond ((gethash term by-term) (values (round (term-size term)) (list (gethash term by-term))))
            ((and (eq :app (term-kind term)) (term-args term)
                  (every (lambda (a) (gethash a by-term)) (term-args term)))
             (values (round (term-size term)) (mapcar (lambda (a) (gethash a by-term)) (term-args term))))))))

(defun needs (classes derivations bound h horizon)
  "By class id: the size of the smallest answer that could hold the class, given the classes its
own term is built on: its size and its bound H, or what one of those classes needs if that is
more. With a HORIZON the bound is read only for a class within that many nodes of BOUND."
  (let* ((count (length classes))
         (f (make-array count :element-type '(unsigned-byte 16) :initial-element 0)))
    (dotimes (i count f)
      (let* ((size (round (cls-size (aref classes i))))
             (need (if (or (null horizon) (<= (- bound size) horizon))
                       (if (= 255 (aref h i)) 60000 (+ size (aref h i)))
                       size)))
        (dolist (a (svref derivations i))
          (when (and a (> (aref f a) need)) (setf need (aref f a))))
        (setf (aref f i) need)))))

(defun args-kept-p (args at f bound)
  (loop for k below 3
        for a = (aref args (+ (* 3 at) k))
        always (or (= a +no-class+) (<= (aref f a) bound))))

(defun filter-bank (rec frames per horizon pre count read-costs)
  "What a filter keeps of the work recorded for one bank. FRAMES is, for each problem, a list
(problem bound answer-here ids compares), and PER, in step with it, (bound needs h). A candidate
is kept when for some problem every class it is built on is stored. With PRE it must also be one
that a judge who is never wrong would not put off: its own result can still reach that problem's
target. Returns the cells kept of the enumeration and of the comparisons, the classes stored, how
many answers the filter would not have reached at their own size, by how many nodes at most, and
the label reads for the classes stored (READ-COSTS: by class id, the reads to label one)."
  (let ((kept-enum 0) (kept-compare 0) (stored 0) (lost 0) (late 0) (reads 0))
    (dotimes (i (length (rec-lev rec)))
      (when (and (loop for (b f) in per thereis (args-kept-p (rec-args rec) i f b))
                 (or (not pre)
                     (let ((res (aref (rec-res rec) i)) (level (aref (rec-lev rec) i)))
                       (and (< res count)
                            (loop for (b f h) in per
                                  thereis (and (/= 255 (aref h res))
                                               (or (and horizon (> (- b level) horizon))
                                                   (<= (+ level (aref h res)) b))))))))
        (incf kept-enum (aref (rec-cost rec) i))))
    (loop for frame in frames for (b f) in per
          do (let ((cmp (fifth frame)))
               (when cmp
                 (dotimes (i (length (rec-lev cmp)))
                   (when (args-kept-p (rec-args cmp) i f b)
                     (incf kept-compare (aref (rec-cost cmp) i)))))
               (when (third frame)
                 (let ((worst (loop for id in (fourth frame) maximize (aref f id))))
                   (when (> worst b)
                     (incf lost)
                     (setf late (max late (- (min worst 250) b))))))))
    (dotimes (i count)
      (when (loop for (b f) in per thereis (<= (aref f i) b))
        (incf stored)
        (incf reads (aref read-costs i))))
    (list kept-enum kept-compare stored lost late reads)))

(defun slack-histogram (classes frames bounds)
  "Counts of the classes, over the problems: at 6 * slack + bin, where the slack is the bound B
less the size of the class (0 to 6) and the bin its bound H (0 to 3, 4 for more, 5 for none)."
  (let ((hist (make-array 42 :initial-element 0)))
    (loop for frame in frames for h in bounds
          do (dotimes (i (length classes))
               (let* ((size (round (cls-size (aref classes i))))
                      (slack (max 0 (min 6 (- (second frame) size))))
                      (d (aref h i))
                      (bin (cond ((= d 255) 5) ((> d 4) 4) (t d))))
                 (incf (aref hist (+ (* slack 6) bin))))))
    (coerce hist 'list)))

(defun analyse-bank (shared absns if-edges)
  "What each of ABSNS would keep of the work of the bank of SHARED. Returns a plist."
  (let* ((bank (shared-bank shared)) (rec (gethash bank *recs*))
         (problems (remove-if-not #'problem-target (shared-problems shared)))
         (open (some (lambda (p) (null (problem-target p))) (shared-problems shared)))
         (classes (bank-all bank)) (count (length classes)))
    (multiple-value-bind (derivations by-term) (class-derivations bank)
      (let* ((staged (length (rec-lev rec)))
             (top (if (plusp staged) (reduce #'max (rec-lev rec)) 1))
             ;; for each problem: the bound B, whether the answer is of this bank, its classes
             (frames (loop for p in problems
                           collect (multiple-value-bind (size ids) (answer-in-bank p by-term)
                                     (let* ((cmp (gethash (problem-target p) *compares*))
                                            (compared (if (and cmp (plusp (length (rec-lev cmp))))
                                                          (reduce #'max (rec-lev cmp))
                                                          0)))
                                       (list p (or size (max (1+ top) compared)) (and size t) ids cmp)))))
             (enum (reduce #'+ (rec-cost rec)))
             (compare (loop for frame in frames
                            sum (let ((cmp (fifth frame))) (if cmp (reduce #'+ (rec-cost cmp)) 0)))))
        (list :rows (space-n (bank-space bank)) :classes count :problems (length problems)
              :open (and open t) :answer (and (some #'third frames) t)
              :labels (mapcar #'problem-label (shared-problems shared))
              :bounds (mapcar #'second frames) :top top
              :enum enum :compare compare :bounded (rec-bounded rec)
              :kept
              (unless (or open (null problems))
                (loop for absn in absns
                      collect
                      (let ((bounds (if (absn-tight absn)
                                        (class-bounds-tight absn bank problems if-edges)
                                        (class-bounds absn bank problems if-edges)))
                            (read-costs (map 'vector
                                             (lambda (c)
                                               (* (space-n (bank-space bank))
                                                  (reduce #'+ (feats-of absn (cls-type c)) :key #'feat-reads)))
                                             classes)))
                        (flet ((run (horizon pre)
                                 (filter-bank rec frames
                                              (loop for frame in frames for h in bounds
                                                    collect (list (second frame)
                                                                  (needs classes derivations (second frame) h horizon)
                                                                  h))
                                              horizon pre count read-costs)))
                          (list (absn-name absn)
                                :one-post (run 1 nil) :all-post (run nil nil)
                                :one-pre (run 1 t) :all-pre (run nil t)
                                :hist (slack-histogram classes frames bounds)))))))))))

(defun analyse-search (absns &key (if-edges t))
  "For the search just made: a list with one plist for each bank of a problem."
  (and *last-search*
       (loop for shared in (reverse (search-banks *last-search*))
             when (gethash (shared-bank shared) *recs*)
               collect (analyse-bank shared absns if-edges))))

;;; --- 8. words chosen by the kernel's own procedure, for each kind on its own ---

(defun choose-features (kind type observations &key (count 6) (repeat 0.3d0))
  "Up to COUNT words for values of KIND, chosen as vocab.lisp chooses its sequence words: the
candidates are the small terms of CANDIDATE-WORDS on the values the observations show, a
candidate's score is the mean, over the operators that take KIND to KIND, of the bits of the
result's label that the argument's label tells, and a candidate is passed over when a word
already chosen tells all but REPEAT of its label. Returns the features and the cells spent."
  (let ((pool (make-hash-table :test 'equalp)) (values '()) (pairs (make-hash-table :test 'equal)))
    (flet ((place (v) (or (gethash v pool)
                          (prog1 (setf (gethash v pool) (hash-table-count pool)) (push v values)))))
      (dolist (o observations)
        (let ((op (obs-op o)))
          (loop for a in (obs-args o) for arg-type in (op-args op) for k from 0
                do (when (eq kind (kind-of arg-type))
                     (let ((at (place a)))
                       (when (eq kind (kind-of (op-res op)))
                         (push (cons at (place (obs-res o))) (gethash (cons op k) pairs)))))))))
    (if (< (hash-table-count pool) 4)
        (values '() 0)
        (multiple-value-bind (candidates cells)
            (candidate-words (coerce (reverse values) 'simple-vector) type)
          (let* ((scored (sort (loop for (term groups table) in candidates
                                     collect (let ((bits '()))
                                               (maphash (lambda (key observed) (declare (ignore key))
                                                          (push (told-bits (loop for (in . out) in observed
                                                                                 collect (cons (svref groups in)
                                                                                               (svref groups out))))
                                                                bits))
                                                        pairs)
                                               (list (if bits (/ (reduce #'+ bits) (length bits)) 0d0)
                                                     term groups table)))
                               #'> :key #'first))
                 (chosen '()))
            (dolist (candidate scored)
              (when (>= (length chosen) count) (return))
              (destructuring-bind (score term groups table) candidate
                (declare (ignore term table))
                (unless (or (<= score 0d0)
                            (some (lambda (taken)
                                    (> (told-share (loop for a across (third taken) for b across groups
                                                         collect (cons a b)))
                                       (- 1d0 repeat)))
                                  chosen))
                  (push candidate chosen))))
            (values (loop for (score term groups table) in (reverse chosen)
                          collect (term-feature kind term table (1+ (reduce #'max groups))))
                    cells))))))

(defun vocabulary-features (vocabulary)
  "The words of a vocabulary of vocab.lisp as features: its sequence words, and the integer
words that go with them, each once."
  (let ((seen '()))
    (loop for word in (vocabulary-words vocabulary)
          append (append
                  (list (term-feature :seq (word-seq-term word) (word-seq-cells word) 15))
                  (let ((term (word-int-term word)))
                    (unless (or (null term) (consp term) (member term seen))
                      (push term seen)
                      (list (term-feature :int term (word-int-cells word) 15))))))))

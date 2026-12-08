;;; Words for multi-step reach, chosen from the library alone. Loaded after reach.lisp.
;;;
;;; A candidate word is a small term over one value W that gives the values a few labels. A set of
;;; words is judged as reach.lisp uses it: the words of a kind merged into one label, a graph
;;; between labels drawn from probes of the operators, and for a class and a wanted column the
;;; bound H, the least cost of a path from the labels of the one to the labels of the other.
;;;
;;; The judge is a search on tasks the library makes for itself. A play task is a bank as a search
;;; makes it, on made-up rows, enumerated to a few nodes with every candidate recorded. Some of
;;; its largest classes are taken in turn as the wanted column of a search bounded at their size
;;; R. In that search a class of size s is stored when the classes of its own term are awake, is
;;; labelled then, and sleeps when s + H > R; a candidate below R is evaluated when none of its
;;; arguments sleeps; a candidate of R nodes and of the wanted type is compared, row by row to the
;;; first row that differs, when none of its arguments sleeps. Two numbers come out:
;;;
;;;   cost   the cells of the candidates still evaluated or compared and the label reads of the
;;;          classes still stored, a read counted as a cell, over the cells with no filter;
;;;   loss   the share of the wanted columns that the search does not reach at their own size,
;;;          because a class of their own term sleeps.
;;;
;;; The probes that draw the graph and the play tasks come from different random draws, so the
;;; loss is measured on programs the graph has not seen. The words are chosen greedily: at each
;;; step the word that lowers the cost most, among those that keep the loss within EPSILON, and
;;; no word when none lowers it.

(in-package #:lisploop2)

(deftype label-vector () '(simple-array (unsigned-byte 16) (*)))
(deftype byte-vector () '(simple-array (unsigned-byte 8) (*)))
(deftype index-vector () '(simple-array fixnum (*)))

(defun kind-index (type)
  (ecase (kind-of type) (:seq 0) (:int 1) (:bool 2)))

(defparameter *kind-types* (vector '(:seq :int) :int :bool))

;;; --- 1. the values in hand, each with a number within its kind ---

(defstruct universe
  (index (vector (make-hash-table :test 'equalp) (make-hash-table :test 'equalp)
                 (make-hash-table :test 'equalp)))
  (held (vector (make-array 0 :adjustable t :fill-pointer 0) (make-array 0 :adjustable t :fill-pointer 0)
                (make-array 0 :adjustable t :fill-pointer 0))))

(defun place-value (u kind value)
  (let ((table (svref (universe-index u) kind)))
    (or (gethash value table)
        (prog1 (setf (gethash value table) (hash-table-count table))
          (vector-push-extend value (svref (universe-held u) kind))))))

(defun universe-count (u kind) (length (svref (universe-held u) kind)))
(defun universe-column (u kind) (coerce (svref (universe-held u) kind) 'simple-vector))

;;; --- 2. the probes as arrays: one entry for each argument of each observation ---

(defstruct edges slot au ru slot-cost slot-ak slot-rk)

(defun compile-observations (observations u)
  "A SLOT is an operator and an argument position. A step through it costs the operator's price
and one node for each other argument, as in a bank whose smallest terms are leaves."
  (let ((slots (make-hash-table :test 'equal)) (slot '()) (au '()) (ru '()) (costs '()) (aks '()) (rks '()))
    (dolist (o observations)
      (let* ((op (obs-op o)) (rk (kind-index (op-res op))) (r (place-value u rk (obs-res o))))
        (loop for a in (obs-args o) for type in (op-args op) for k from 0
              do (let* ((ak (kind-index type))
                        (s (or (gethash (cons op k) slots)
                               (prog1 (setf (gethash (cons op k) slots) (hash-table-count slots))
                                 (push (+ (round (price (op-name op))) (1- (op-arity op))) costs)
                                 (push ak aks) (push rk rks)))))
                   (push s slot) (push (place-value u ak a) au) (push r ru)))))
    (flet ((fix (list) (coerce (nreverse list) 'index-vector)))
      (make-edges :slot (fix slot) :au (fix au) :ru (fix ru)
                  :slot-cost (fix costs) :slot-ak (fix aks) :slot-rk (fix rks)))))

;;; --- 3. play tasks: banks as a search makes them ---

(defstruct ptask
  (rows 0 :type fixnum) (count 0 :type fixnum) (top 0 :type fixnum)
  size kind vals       ; by class: its size, its kind, and (class * rows + row) the number of its value, -1 for none
  own                  ; by class: the classes its own term is built on
  lev cost args res    ; by candidate, in the order of the enumeration (reach.lisp, REC)
  targets)             ; a list of (class, rows compared by class, cells with no filter)

(defun draw-some (list count state)
  "COUNT elements of LIST drawn evenly, or all of it."
  (let ((v (coerce list 'simple-vector)))
    (if (<= (length v) count)
        list
        (loop for i below count
              do (rotatef (svref v i) (svref v (+ i (random (- (length v) i) state))))
              collect (svref v i)))))

(defun make-play (names u &key (tasks 20) (rows 8) (top 4) (targets 10) (seed 20261208) (shape :library))
  "TASKS play tasks. Each is a bank as NEW-SHARED-BANK makes it, over the grammar and NAMES, on
ROWS made-up rows, enumerated to TOP nodes with every candidate recorded. With the SHAPE :LIBRARY
a row is two sequences and two integers (the leaves of OBSERVE-LIBRARY); with :ONE it is one
sequence. TARGETS of its classes of TOP nodes, of sequences or of integers, are drawn evenly to
be wanted columns. Returns the tasks and the cells."
  (let ((state (sb-ext:seed-random-state seed)) (out '()) (cells 0))
    (dotimes (i tasks)
      (let* ((space (make-space rows :name :play))
             (bank (make-bank space (append *grammar* names) :types (list (seq-of :int) :int :bool)))
             (ledger (make-ledger)) (rec (make-rec)))
        (flet ((column (make) (let ((v (make-array rows))) (dotimes (r rows v) (setf (svref v r) (funcall make))))))
          (add-leaf bank (var 'xs (seq-of :int)) (column (lambda () (probe-sequence state))))
          (when (eq shape :library)
            (add-leaf bank (var 'ys (seq-of :int)) (column (lambda () (probe-sequence state))))
            (add-leaf bank (var 'n :int) (column (lambda () (- (random 19 state) 9))))
            (add-leaf bank (var 'm :int) (column (lambda () (- (random 19 state) 9))))))
        (dolist (c (cdr (assoc :int *constants*))) (add-constant bank c :int))
        (setf (gethash bank *recs*) rec)
        (let ((*library* names)) (enumerate bank top ledger most-positive-fixnum))
        (remhash bank *recs*)
        (incf cells (ledger-total ledger))
        (let* ((classes (bank-all bank)) (count (length classes))
               (derivations (class-derivations bank))
               (size (make-array count :element-type 'fixnum))
               (kind (make-array count :element-type 'fixnum))
               (vals (make-array (* count rows) :element-type 'fixnum :initial-element -1))
               (staged (length (rec-lev rec)))
               (lev (coerce (rec-lev rec) 'index-vector)) (cost (coerce (rec-cost rec) 'index-vector))
               (args (coerce (rec-args rec) 'index-vector)) (res (coerce (rec-res rec) 'index-vector))
               (wanted (draw-some (loop for c across classes
                                        when (and (= top (round (cls-size c)))
                                                  (member (kind-of (cls-type c)) '(:seq :int)))
                                          collect (cls-id c))
                                  targets state)))
          (loop for c across classes
                do (let ((id (cls-id c)) (k (position (kind-of (cls-type c)) #(:seq :int :bool))))
                     (setf (aref size id) (round (cls-size c)) (aref kind id) (or k 3))
                     (when (and k (or (< (cls-size c) top) (member id wanted)))
                       (dotimes (r rows)
                         (let ((v (svref (cls-col c) r)))
                           (unless (status-p v) (setf (aref vals (+ (* id rows) r)) (place-value u k v))))))))
          (push (make-ptask
                 :rows rows :count count :top top :size size :kind kind :vals vals :own derivations
                 :lev lev :cost cost :args args :res res
                 :targets
                 (loop for target in wanted
                       collect
                       (let* ((wanted-class (aref classes target)) (column (cls-col wanted-class))
                              (compared (make-array count :element-type '(unsigned-byte 8) :initial-element 0))
                              (base 0))
                         ;; the comparison reads a candidate of the wanted type row by row to the first that differs
                         (loop for c across classes
                               do (when (equal (cls-type c) (cls-type wanted-class))
                                    (setf (aref compared (cls-id c))
                                          (or (dotimes (r rows)
                                                (unless (cell= (svref (cls-col c) r) (svref column r)) (return (1+ r))))
                                              rows))))
                         (dotimes (x staged)
                           (incf base (candidate-cells lev cost res compared x top rows)))
                         (list target compared base))))
                out))))
    (values (nreverse out) cells)))

(declaim (inline candidate-cells))
(defun candidate-cells (lev cost res compared x top rows)
  "What the candidate X costs a search bounded at TOP: its cells when it is smaller than TOP; when
it is of TOP nodes, the share of them that the comparison spends, none if it is of another type
than the wanted column. A candidate with no class is counted as compared on one row."
  (declare (type index-vector lev cost res) (type byte-vector compared) (type fixnum x top rows))
  (cond ((< (aref lev x) top) (aref cost x))
        ((= (aref res x) +no-class+) (ceiling (aref cost x) rows))
        (t (ceiling (* (aref cost x) (aref compared (aref res x))) rows))))

;;; --- 4. a set of words as labels of the universe ---

(defstruct wd name kind (labels nil) term cells feat (nodes 1))

(defun feature-word (feat u &key term cells)
  "The word of the feature FEAT with its labels on the values of U."
  (let ((kind (ecase (feat-kind feat) (:seq 0) (:int 1) (:bool 2))))
    (make-wd :name (feat-name feat) :kind kind :feat feat :term term :cells cells
             :labels (funcall (feat-fn feat) (universe-column u kind)))))

(defun merge-labels (base lab ntrain)
  "The labels of BASE and LAB taken together. A pair gets a number when a value below NTRAIN (a
value of the probes) shows it; any other pair is wild, as in JOINT-FEATURE."
  (declare (type label-vector base lab) (type fixnum ntrain))
  (let ((ids (make-hash-table)) (n (length base))
        (out (make-array (length base) :element-type '(unsigned-byte 16) :initial-element +wild+)))
    (dotimes (i n)
      (let ((a (aref base i)) (b (aref lab i)))
        (unless (or (= a +wild+) (= b +wild+))
          (let* ((key (+ (* a 64) b))
                 (id (or (gethash key ids)
                         (and (< i ntrain) (setf (gethash key ids) (hash-table-count ids))))))
            (when id (setf (aref out i) id))))))
    (values out (hash-table-count ids))))

(defstruct setup u ntrain edges plays type-h (max-states 700))

(defun set-labels (setup words)
  "For the words WORDS: the labels of each kind's values, the count of labels, the count of words."
  (let ((labs (make-array 3)) (counts (make-array 3)) (nwords (make-array 3 :initial-element 0)))
    (dotimes (kind 3)
      (let ((lab (make-array (universe-count (setup-u setup) kind) :element-type '(unsigned-byte 16)
                                                                 :initial-element 0))
            (count 1))
        (dolist (w words)
          (when (= kind (wd-kind w))
            (incf (svref nwords kind))
            (multiple-value-setq (lab count) (merge-labels lab (wd-labels w) (svref (setup-ntrain setup) kind)))))
        (setf (svref labs kind) lab (svref counts kind) count)))
    (values labs counts nwords)))

;;; --- 5. the graph between labels, and the least costs in it ---

(defun closure! (d n)
  "Least costs of the paths of one step or more, in place. 255 is no path."
  (declare (type byte-vector d) (type fixnum n) (optimize (speed 3) (safety 0)))
  (dotimes (k n d)
    (let ((kn (* k n)))
      (declare (type fixnum kn))
      (dotimes (i n)
        (let ((dik (aref d (+ (the fixnum (* i n)) k))) (in (* i n)))
          (declare (type fixnum in))
          (when (< dik 255)
            (dotimes (j n)
              (let ((s (+ dik (aref d (+ kn j)))))
                (when (< s (aref d (+ in j))) (setf (aref d (+ in j)) s))))))))))

(defun label-distances (edges labs counts)
  "For a wanted column of each kind 0 and 1: the matrix of the least cost of a path of one step
or more between two labels, with the conditional's steps toward that kind. Also the count of
nodes and where each kind's nodes start."
  (let* ((off (vector 0 (svref counts 0) (+ (svref counts 0) (svref counts 1))))
         (n (+ (svref counts 0) (svref counts 1) (svref counts 2)))
         (w (make-array (* n n) :element-type '(unsigned-byte 8) :initial-element 255))
         (slot (edges-slot edges)) (au (edges-au edges)) (ru (edges-ru edges))
         (cost (edges-slot-cost edges)) (ak (edges-slot-ak edges)) (rk (edges-slot-rk edges))
         (nslots (length cost))
         (seen (make-array (* nslots n) :element-type 'bit :initial-element 0)))
    (declare (type index-vector slot au ru cost ak rk) (type fixnum n nslots) (type byte-vector w))
    (dotimes (e (length slot))
      (let* ((s (aref slot e))
             (a (aref (the label-vector (svref labs (aref ak s))) (aref au e)))
             (b (aref (the label-vector (svref labs (aref rk s))) (aref ru e))))
        (unless (= a +wild+)
          (let ((u (+ (the fixnum (svref off (aref ak s))) a)))
            (setf (sbit seen (+ (* s n) u)) 1)
            (unless (= b +wild+)
              (let ((at (+ (* u n) (the fixnum (svref off (aref rk s))) b)))
                (when (< (aref cost s) (aref w at)) (setf (aref w at) (aref cost s)))))))))
    ;; a label never seen as that argument of the operator may give anything
    (dotimes (s nslots)
      (let ((c (aref cost s)))
        (loop for u from (svref off (aref ak s)) below (+ (svref off (aref ak s)) (svref counts (aref ak s)))
              do (when (zerop (sbit seen (+ (* s n) u)))
                   (loop for v from (svref off (aref rk s)) below (+ (svref off (aref rk s)) (svref counts (aref rk s)))
                         do (when (< c (aref w (+ (* u n) v))) (setf (aref w (+ (* u n) v)) c)))))))
    (let ((if-cost (+ (round (price 'if)) 2)) (dists (make-array 2)))
      (dotimes (g 2)
        (let ((d (copy-seq w)))
          (loop for v from (svref off g) below (+ (svref off g) (svref counts g))
                do (flet ((from (kind)
                            (loop for u from (svref off kind) below (+ (svref off kind) (svref counts kind))
                                  do (when (< if-cost (aref d (+ (* u n) v))) (setf (aref d (+ (* u n) v)) if-cost)))))
                     (from 2) (from g)))
          (setf (svref dists g) (closure! d n))))
      (values dists n off))))

;;; --- 6. the search on the play tasks ---

(defun simulate (setup labs nwords dists n off)
  "For every wanted column of every play task, the search bounded at its size with the filter on:
a class of size s is stored when the classes of its own term are awake, costs its label reads
then, and is awake when s + H is within the bound; a candidate is evaluated, or compared, when
its arguments are awake. Returns the cells kept, the cells with no filter, the label reads, the
wanted columns whose own term has a sleeping class, and their count."
  (declare (type fixnum n))
  (let ((kept 0) (base 0) (reads 0) (lost 0) (targets 0) (type-h (setup-type-h setup)))
    (declare (type fixnum kept base reads lost targets))
    (dolist (task (setup-plays setup))
      (let* ((count (ptask-count task)) (rows (ptask-rows task)) (top (ptask-top task))
             (size (ptask-size task)) (kind (ptask-kind task)) (vals (ptask-vals task)) (own (ptask-own task))
             (lev (ptask-lev task)) (cost (ptask-cost task)) (args (ptask-args task)) (res (ptask-res task))
             (awake (make-array count :element-type 'bit)))
        (declare (type index-vector size kind vals lev cost args res) (type fixnum count rows top)
                 (type simple-vector own))
        (loop for (target compared target-base) in (ptask-targets task)
              do (let* ((g (aref kind target)) (d (svref dists g)) (goal-labels (svref labs g))
                        (goal-off (svref off g)) (goal-at (* target rows)))
                   (declare (type byte-vector d compared) (type label-vector goal-labels)
                            (type fixnum g goal-off goal-at target target-base))
                   (fill awake 0)
                   (incf targets)
                   (incf base target-base)
                   (dotimes (c count)
                     (when (and (< (aref size c) top)
                                (every (lambda (a) (or (null a) (= 1 (sbit awake a)))) (svref own c)))
                       (let ((k (aref kind c)))
                         (if (= k 3)
                             (setf (sbit awake c) 1)
                             (let ((same (= k g)) (h (aref type-h k g))
                                   (lab (svref labs k)) (from (svref off k)) (at (* c rows)))
                               (declare (type label-vector lab) (type fixnum h from at))
                               (incf reads (* rows (the fixnum (svref nwords k))))
                               (dotimes (r rows)
                                 (let ((va (aref vals (+ at r))) (vb (aref vals (+ goal-at r))))
                                   (unless (or (minusp va) (minusp vb))
                                     (let ((a (aref lab va)) (b (aref goal-labels vb)))
                                       (unless (or (= a +wild+) (= b +wild+))
                                         (unless (= a b) (setf same nil))
                                         (let ((step (aref d (+ (* (+ from a) n) goal-off b))))
                                           (when (> step h) (setf h step))))))))
                               (when (or same (<= (+ (aref size c) h) top)) (setf (sbit awake c) 1)))))))
                   (dotimes (x (length lev))
                     (when (loop for j below 3
                                 always (let ((a (aref args (+ (* 3 x) j))))
                                          (or (= a +no-class+) (= 1 (sbit awake a)))))
                       (incf kept (candidate-cells lev cost res compared x top rows))))
                   (unless (every (lambda (a) (or (null a) (= 1 (sbit awake a)))) (svref own target)) (incf lost))))))
    (values kept base reads lost targets)))

(defstruct score cost loss kept reads states)

(defun evaluate-words (setup words)
  "The score of the set WORDS, or nil when the set has more labels than the limit of the setup.
The cost is the cells kept and the label reads, over the cells of the search with no filter."
  (multiple-value-bind (labs counts nwords) (set-labels setup words)
    (when (<= (reduce #'+ counts) (setup-max-states setup))
      (multiple-value-bind (dists n off) (label-distances (setup-edges setup) labs counts)
        (multiple-value-bind (kept base reads lost targets) (simulate setup labs nwords dists n off)
          (let ((kept-share (/ kept (float base 1d0))) (read-share (/ reads (float base 1d0))))
            (make-score :cost (+ kept-share read-share) :loss (/ lost (float targets 1d0))
                        :kept kept-share :reads read-share :states (coerce counts 'list))))))))

(defun type-bounds (setup)
  "The bound by types alone: by kind of column and kind of wanted column."
  (let ((labs (make-array 3)) (counts (vector 1 1 1)) (out (make-array '(3 2) :element-type 'fixnum)))
    (dotimes (kind 3)
      (setf (svref labs kind) (make-array (universe-count (setup-u setup) kind)
                                          :element-type '(unsigned-byte 16) :initial-element 0)))
    (multiple-value-bind (dists n off) (label-distances (setup-edges setup) labs counts)
      (dotimes (kind 3 out)
        (dotimes (g 2)
          (setf (aref out kind g) (aref (svref dists g) (+ (* (svref off kind) n) (svref off g)))))))))

;;; --- 7. the choice ---

(defun pmap (fn items threads)
  (let* ((v (coerce items 'simple-vector)) (out (make-array (length v))) (next 0)
         (lock (sb-thread:make-mutex)))
    (mapc #'sb-thread:join-thread
          (loop repeat (max 1 (min threads (length v)))
                collect (sb-thread:make-thread
                         (lambda ()
                           (loop (let ((i (sb-thread:with-mutex (lock) (prog1 next (incf next)))))
                                   (when (>= i (length v)) (return))
                                   (setf (svref out i) (funcall fn (svref v i)))))))))
    (coerce out 'list)))

(defun choose-words (setup candidates &key (epsilon 0d0) (threads 24) (stream t) (show 0))
  "Greedy: add the candidate that gives the least cost among those whose loss is within EPSILON,
while one lowers the cost. Returns the words in the order chosen, the score, and the path. With
SHOW, the best SHOW candidates of each step are printed, whatever their loss."
  (let ((chosen '()) (current (evaluate-words setup '())) (path '()))
    (loop
      (let* ((rest (remove-if (lambda (c) (member c chosen)) candidates))
             (scores (pmap (lambda (c) (evaluate-words setup (cons c chosen))) rest threads))
             (best nil))
        (loop for c in rest for s in scores
              do (when (and s (<= (score-loss s) epsilon)
                            (or (null best) (< (score-cost s) (score-cost (cdr best)))))
                   (setf best (cons c s))))
        (when stream
          (let ((over (count nil scores)))
            (when (plusp over) (format stream "    (~d candidates passed over: more labels than the limit)~%" over)))
          (loop for (c . s) in (sort (remove nil (mapcar #'cons rest scores) :key #'cdr) #'< :key (lambda (e) (score-cost (cdr e))))
                repeat show
                do (format stream "      ~,4f loss ~,4f  ~a~%" (score-cost s) (score-loss s) (wd-name c))))
        (cond ((and best (< (score-cost (cdr best)) (score-cost current)))
               (push (car best) chosen)
               (setf current (cdr best))
               (push (cons (car best) current) path)
               (when stream
                 (format stream "  + ~a ~a: cost ~,4f (kept ~,4f, reads ~,4f), loss ~,4f, labels ~a~%"
                         (svref #("seq" "int" "bool") (wd-kind (car best))) (wd-name (car best))
                         (score-cost current) (score-kept current) (score-reads current)
                         (score-loss current) (score-states current))
                 (finish-output stream)))
              (t (return)))))
    (values (reverse chosen) current (reverse path))))

;;; --- 8. candidate words ---

(defun library-words (values type names &key (max-cost 4) (max-labels 8))
  "As CANDIDATE-WORDS of vocab.lisp, with the functions NAMES in the grammar of words as well."
  (let* ((space (make-space (length values) :name :values))
         (grammar (if (seq-type-p type) '(length at + - * / mod < = try) '(+ - * / mod < =)))
         (bank (make-bank space (append grammar (set-difference names grammar))
                          :types (if (seq-type-p type) (list type :int :bool) (list :int :bool))))
         (ledger (make-ledger)) (seen (make-hash-table :test 'equalp)) (words '()))
    (add-leaf bank (var 'w type) values)
    (let ((*constants* *word-constants*) (*library* names))
      (dolist (c (cdr (assoc :int *word-constants*))) (add-constant bank c :int))
      (enumerate bank max-cost ledger most-positive-fixnum))
    (loop for c across (bank-all bank)
          do (when (and (member (cls-type c) '(:int :bool))
                        (every (lambda (cell) (or (status-p cell) (integerp cell) (symbolp cell))) (cls-col c)))
               (multiple-value-bind (groups count cells) (grouping (cls-col c))
                 (when (and (<= 2 count max-labels) (not (gethash groups seen)))
                   (setf (gethash groups seen) t)
                   (push (list (cls-term c) groups cells) words)))))
    (values (nreverse words) (ledger-total ledger) (bank-size bank))))

(defun term-nodes (term)
  (if (eq :app (term-kind term)) (1+ (reduce #'+ (term-args term) :key #'term-nodes)) 1))

(defun candidate-word (kind entry u)
  "The word of an entry (term grouping cells) of CANDIDATE-WORDS."
  (destructuring-bind (term groups cells) entry
    (let ((w (feature-word (term-feature kind term cells (1+ (reduce #'max groups))) u :term term :cells cells)))
      (setf (wd-nodes w) (term-nodes term))
      w)))

(defun sample-values (u kind ntrain count seed)
  "At most COUNT of the first NTRAIN values of KIND, drawn evenly."
  (let* ((state (sb-ext:seed-random-state seed))
         (all (subseq (universe-column u kind) 0 ntrain)))
    (if (<= ntrain count)
        all
        (let ((picked (make-array count)))
          (dotimes (i count picked)
            (let ((j (+ i (random (- ntrain i) state))))
              (rotatef (svref all i) (svref all j))
              (setf (svref picked i) (svref all i))))))))

(defun write-words (path words)
  "Each word as (:kind K :term SEXP :cells ((value . label) ...)), a Boolean's own truth as (:kind :bool)."
  (with-open-file (out path :direction :output :if-exists :supersede)
    (let ((*print-pretty* nil) (*package* (find-package '#:lisploop2)) (*print-case* :downcase))
      (dolist (w words)
        (format out "~s~%"
                (if (wd-term w)
                    (list :kind (svref #(:seq :int :bool) (wd-kind w)) :term (term->sexp (wd-term w))
                          :cells (sort (loop for value being the hash-keys of (wd-cells w) using (hash-value label)
                                             collect (cons value label))
                                       #'< :key #'cdr))
                    (list :kind (svref #(:seq :int :bool) (wd-kind w)) :name (wd-name w))))))))

(defun read-word-features (path)
  "The features of the words written at PATH: the words of a kind merged, as the hand words are."
  (let ((by-kind (list (list :seq) (list :int) (list :bool))))
    (dolist (form (read-forms path))
      (let* ((kind (getf form :kind)) (entry (assoc kind by-kind)))
        (setf (cdr entry)
              (append (cdr entry)
                      (list (if (getf form :term)
                                (let ((cells (make-hash-table)) (top 0))
                                  (loop for (value . label) in (getf form :cells)
                                        do (setf (gethash value cells) label top (max top label)))
                                  (term-feature kind
                                                (parse-term (getf form :term)
                                                            (list (cons 'w (svref *kind-types* (position kind #(:seq :int :bool))))))
                                                cells (1+ top)))
                                (boolean-feature)))))))
    (loop for (kind . feats) in by-kind
          when feats collect (joint-feature kind feats))))

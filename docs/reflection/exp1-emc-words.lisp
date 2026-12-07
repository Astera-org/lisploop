;;; Experiment 1 (docs/reflection.md §3.1):
;;; Bridging Neo's Equivalence Modulo Conflict (EMC) with vocab.lisp Words & Fiber Quotients.
;;;
;;; Usage:
;;;   sbcl --noinform --dynamic-space-size 3000 --script docs/reflection/exp1-emc-words.lisp [quick]
;;; ("quick" runs only the vocabulary + construct-level Word-EMC audit; default also runs
;;;  end-to-end search on all 136 integer-returning X4 held-out tasks.)

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(in-package #:lisploop2)

(defstruct btask name task held-out operators made-from held)

(defun load-x4-held-out (names)
  (let ((k -1))
    (loop for form in (read-forms-at (v2-file "gates/results/tasks/battery.sexp"))
          when (every (lambda (name) (member name names)) (getf form :uses))
            when (oddp (incf k))
              collect (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns)
                                              (getf form :rows)))
                             (types (mapcar #'term-type (task-params task))))
                        (make-btask :name (getf form :name) :task task
                                    :operators (getf form :operators) :made-from (getf form :made-from)
                                    :held t
                                    :held-out (loop for (inputs output) in (getf form :held-out)
                                                    collect (cons (mapcar #'read-value inputs types)
                                                                  (read-value output (task-returns task)))))))))

(defstruct agg-emc
  name
  length-words
  uncond-masks
  len-tables
  const-by-len-p    ; true when g(s) depends ONLY on (length s)
  elem-quotient)    ; nil, :none, :first, :last, :pos, :even

(defun length-only-word-p (seq-term)
  "True when SEQ-TERM over W only reads W through (LENGTH W), never (AT W ...)."
  (labels ((walk (tm)
             (case (term-kind tm)
               (:var nil)
               (:const t)
               (:app (let ((op (op-name (term-head tm))))
                       (if (eq op 'length)
                           (and (= 1 (length (term-args tm)))
                                (let ((arg (first (term-args tm))))
                                  (or (and (eq :var (term-kind arg)) (eq 'w (term-head arg)))
                                      (walk arg))))
                           (every #'walk (term-args tm)))))
               (t nil))))
    (if (consp seq-term) (every #'walk seq-term) (and seq-term (walk seq-term)))))

(defun build-agg-emc-table (vocab names)
  (let* ((words (vocabulary-words vocab))
         (k (length words))
         (len-words (loop for w in words for j from 0
                          when (length-only-word-p (word-seq-term w))
                            collect (cons j (word-seq-term w))))
         (state (sb-ext:seed-random-state 20261204))
         (n-probe 200)
         (probe-seqs (coerce (loop repeat n-probe
                                   collect (coerce (loop repeat (1+ (random 7 state))
                                                         collect (- (random 19 state) 9))
                                                   'simple-vector))
                             'simple-vector))
         (table (make-hash-table :test 'eq)))
    (dolist (name (let ((*library* names)) (aggregate-functions :int :int)))
      (let* ((uncond (make-array k :initial-element 0))
             (ltabs (make-hash-table :test 'eql))
             (op (let ((*library* names)) (find-op name (list (seq-of :int)) nil)))
             (outs (and op (map 'simple-vector (lambda (s) (funcall (op-fn op) s)) probe-seqs)))
             (valid-outs (and outs (notany #'status-p outs))))
        (dotimes (j k)
          (let ((vtab (gethash (cons name j) (vocabulary-tables vocab))))
            (if vtab
                (let ((union-mask 0) (vec (make-array 16 :initial-element +any-label+)))
                  (maphash (lambda (arg-label mask)
                             (setf union-mask (logior union-mask mask))
                             (when (< arg-label 16) (setf (svref vec arg-label) mask)))
                           vtab)
                  (setf (svref uncond j) union-mask)
                  (when (assoc j len-words) (setf (gethash j ltabs) vec)))
                (setf (svref uncond j) +any-label+))))
        (flet ((det-p (fn)
                 (and valid-outs
                      (= 1 (nth-value 1 (dependency outs (list (map 'simple-vector fn probe-seqs)) n-probe))))))
          (let ((const-len (det-p #'length))
                (eq-kind (cond ((det-p #'length) :none)
                               ((det-p (lambda (s) (svref s 0))) :first)
                               ((det-p (lambda (s) (svref s (1- (length s))))) :last)
                               ((det-p (lambda (s) (map 'simple-vector (lambda (v) (> v 0)) s))) :pos)
                               ((det-p (lambda (s) (map 'simple-vector (lambda (v) (mod v 2)) s))) :even)
                               (t nil))))
            (setf (gethash name table)
                  (make-agg-emc :name name :length-words len-words :uncond-masks uncond
                                :len-tables ltabs :const-by-len-p const-len
                                :elem-quotient eq-kind))))))
    table))

(defun agg-word-admits-p (vocab emc count-col target-col ledger)
  (let* ((words (vocabulary-words vocab))
         (n (length target-col))
         (dummy-seqs (and (agg-emc-length-words emc)
                          (map 'simple-vector
                               (lambda (len)
                                 (if (and (integerp len) (<= 0 len 64))
                                     (make-array len :initial-element 0)
                                     *none*))
                               count-col))))
    (when (and (agg-emc-const-by-len-p emc) (plusp n) (not (status-p (svref dummy-seqs 0))))
      (let ((op (find-op (agg-emc-name emc) (list (seq-of :int)) nil)))
        (when op
          (charge ledger :emc-guard n)
          (dotimes (r n)
            (unless (or (status-p (svref dummy-seqs r))
                        (cell= (funcall (op-fn op) (svref dummy-seqs r)) (svref target-col r)))
              (return-from agg-word-admits-p nil))))))
    (loop for w in words for j from 0
          for uncond = (svref (agg-emc-uncond-masks emc) j)
          for ltab = (gethash j (agg-emc-len-tables emc))
          always (dotimes (r n t)
                   (charge ledger :emc-guard 1)
                   (let ((want-label (value-label w (svref target-col r))))
                     (unless (= want-label +other+)
                       (let ((allowed
                               (if (and ltab (not (status-p (svref dummy-seqs r))))
                                   (let ((in-label (value-label w (svref dummy-seqs r))))
                                     (if (= in-label +other+) uncond (svref ltab in-label)))
                                   uncond)))
                         (unless (logbitp want-label allowed)
                           (return nil)))))))))

(defvar *emc-vocab* nil)
(defvar *emc-table* nil)
(defvar *emc-stats* (list 0 0 0))

(defun slice-quotient-key (col start end quotient)
  (case quotient
    (:none :const)
    (:first (if (< start end) (svref col start) :empty))
    (:last (if (< start end) (svref col (1- end)) :empty))
    (:pos (loop for i from start below end collect (let ((v (svref col i))) (if (integerp v) (> v 0) v))))
    (:even (loop for i from start below end collect (let ((v (svref col i))) (if (integerp v) (mod v 2) v))))
    (t (loop for i from start below end collect (svref col i)))))

(let ((orig-agg-route #'aggregate-route)
      (orig-meets #'meets-requirement-p)
      (prob-emc (make-hash-table :test 'eq :weakness :key)))
  (setf (fdefinition 'meets-requirement-p)
        (lambda (p class)
          (let ((info (and *emc-table* (gethash p prob-emc))))
            (if (null info)
                (funcall orig-meets p class)
                (destructuring-bind (starts quotient refuted-by-row) info
                  (incf (second *emc-stats*))
                  (let* ((col (cls-col class))
                         (r0 (car refuted-by-row))
                         (bad-set (cdr refuted-by-row))
                         (s0 (svref starts r0))
                         (e0 (svref starts (1+ r0)))
                         (key (slice-quotient-key col s0 e0 quotient)))
                    (charge (ledger-in-hand) :emc-probe 1)
                    (cond ((gethash key bad-set)
                           (incf (third *emc-stats*))
                           (count-try p)
                           nil)
                          (t
                           (count-try p)
                           (if (not (active-p p))
                               nil
                               (let ((name (term-head (problem-hole p)))
                                     (reader (problem-reader p))
                                     (req (problem-requirement p))
                                     (r -1))
                                 (dolist (env (requirement-rows p) t)
                                   (incf r)
                                   (multiple-value-bind (value work)
                                       (run-term req (acons name (funcall reader class r) env) :fuel 100000)
                                     (charge (ledger-in-hand) :check (max 1 work))
                                     (unless (eq value t)
                                       (when (= r r0) (setf (gethash key bad-set) t))
                                       (return nil))))))))))))))

  (setf (fdefinition 'aggregate-route)
        (lambda (p name count-term count-column &optional unnest (ways 1))
          (if (null *emc-table*)
              (funcall orig-agg-route p name count-term count-column unnest ways)
              (let* ((emc (gethash name *emc-table*))
                     (admitted (or (null emc)
                                   (agg-word-admits-p *emc-vocab* emc count-column
                                                      (problem-target p) (search-ledger *search*))))
                     (space (problem-space p))
                     (index (bound-var (problem-depth p) :int))
                     (base-route
                       (sub-route
                        (list :aggregate name) p (+ (price name) (price 'tabulate) (term-size count-term))
                        (lambda ()
                          (when (and (every #'integerp count-column) (notany #'minusp count-column)
                                     (plusp (reduce #'+ count-column)))
                            (multiple-value-bind (positions home index-column)
                                (if unnest (funcall unnest) (explode space count-column))
                              (let* ((starts (position-starts count-column))
                                     (slot (hole '?e :int))
                                     (sub (make-problem
                                           :label "element" :space positions :type :int :owner p :ways ways
                                           :leaves (cons (cons index index-column) (pulled-leaves home (problem-leaves p)))
                                           :depth (1+ (problem-depth p))
                                           :hole slot :rows (requirement-rows p)
                                           :reader (reader-under index starts)
                                           :requirement (pull-back p (app name (app 'tabulate count-term
                                                                                    (lam (list index) slot))))))
                                     (r0 (or (position-if #'plusp count-column) 0)))
                                (when emc
                                  (setf (gethash sub prob-emc)
                                        (list starts (agg-emc-elem-quotient emc)
                                              (cons r0 (make-hash-table :test 'equal)))))
                                sub))))
                        (lambda (sub)
                          (offer p (app name (app 'tabulate count-term (lam (list index) (problem-solution sub))))
                                 :place (place sub))))))
                (unless admitted
                  (incf (first *emc-stats*))
                  (let ((orig-cost (route-cost base-route)))
                    (setf (route-cost base-route)
                          (lambda ()
                            (let ((c (funcall orig-cost)))
                              (if (>= c (/ most-positive-fixnum 2000))
                                  most-positive-fixnum
                                  (* 1000 c)))))))
                base-route)))))

(let* ((quick-p (member "quick" (rest sb-ext:*posix-argv*) :test #'string=))
       (entries (let ((*library* '())) (load-library (v2-file "gates/library.sexp"))))
       (names (mapcar #'entry-name entries))
       (vocab (let ((*library* (copy-list names))) (build-vocabulary names)))
       (emc-tab (build-agg-emc-table vocab names))
       (all-tasks (load-x4-held-out names))
       (int-tasks (remove-if-not (lambda (bt) (eq :int (task-returns (btask-task bt)))) all-tasks)))
  (format t "=== Vocabulary built: ~:d cells, ~,2fs ===~%"
          (vocabulary-cells vocab) (vocabulary-seconds vocab))
  (dolist (note (vocabulary-notes vocab))
    (format t "  ~a~%" note))
  (format t "~%=== Aggregate functions & discovered input/output quotients ===~%")
  (maphash (lambda (name emc)
             (format t "  ~14a : length-words=~a  elem-quotient=~a  uncond-masks=~a~%"
                     name (mapcar #'car (agg-emc-length-words emc))
                     (agg-emc-elem-quotient emc)
                     (agg-emc-uncond-masks emc)))
           emc-tab)
  (unless quick-p
    (format t "~%=== End-to-End Search on all ~d Integer X4 Held-Out Tasks (50M budget) ===~%"
            (length int-tasks))
    (dolist (mode '(:baseline :emc))
      (setf *emc-stats* (list 0 0 0))
      (let ((sound 0) (imp 0) (undet 0) (unsolved 0) (cells 0)
            (t0 (get-internal-real-time)))
        (dolist (bt int-tasks)
          (compact-terms)
          (let* ((*library* (copy-list names))
                 (*emc-vocab* (and (eq mode :emc) vocab))
                 (*emc-table* (and (eq mode :emc) emc-tab))
                 (out (solve-task (btask-task bt) :budget 50000000))
                 (prog (outcome-program out))
                 (hits (and prog
                            (count-if (lambda (r) (cell= (cdr r) (program-value prog (btask-task bt) r)))
                                      (btask-held-out bt))))
                 (v (verdict out hits (length (btask-held-out bt)))))
            (incf cells (outcome-work out))
            (case v
              (:sound (incf sound))
              (:impostor (incf imp))
              ((:underdetermined :underdetermined-with-a-fit) (incf undet))
              (t (incf unsolved)))))
        (let ((secs (/ (- (get-internal-real-time) t0) (float internal-time-units-per-second))))
          (format t "  ~10a : sound ~3d | imp ~d | undet ~2d | unsolved ~2d | cells ~13:d | ~5,1fs~%"
                  mode sound imp undet unsolved cells secs)
          (when (eq mode :emc)
            (format t "               EMC stats: ~:d agg routes deferred by words; ~:d / ~:d (~,1f%) hole checks pruned by fiber-quotient EMC~%"
                    (first *emc-stats*) (third *emc-stats*) (second *emc-stats*)
                    (* 100.0 (/ (third *emc-stats*) (max 1 (second *emc-stats*)))))))))))

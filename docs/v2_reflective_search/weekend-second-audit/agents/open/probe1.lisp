;;; Differential probe: DEMAND-SEARCH against brute-force enumeration.
;;; sbcl --script probe1.lisp
(setf *compile-verbose* nil *load-verbose* nil)
(handler-bind ((warning #'muffle-warning))
  (load "/tmp/claude-1000/s/059147338321/scratchpad/work/v2/load.lisp"))
(in-package #:lisploop2)

(defun enum-terms (leaves ops bound)
  "All terms over LEAVES and OPS by exact cost, as a vector of lists."
  (let ((tab (make-array (1+ bound) :initial-element nil)))
    (dolist (x leaves) (push x (svref tab 1)))
    (loop for size from 2 to bound do
      (dolist (op ops)
        (let ((c (round (price (op-name op)))) (args (op-args op)))
          (labels ((rec (types room acc)
                     (if (null types)
                         (when (zerop room) (push (app-op op (reverse acc)) (svref tab size)))
                         (loop for s from 1 to (- room (length (cdr types))) do
                           (dolist (tm (svref tab s))
                             (when (equal (term-type tm) (car types))
                               (rec (cdr types) (- room s) (cons tm acc))))))))
            (rec args (- size c) nil)))))
    tab))

(defun fits-p (req h tm rows)
  (let ((filled (substitute-term req (list (cons h tm)))))
    (every (lambda (row) (eq t (run-term filled row :fuel 100000))) rows)))

(defun brute-min (req h type tab bound rows)
  (loop for size from 1 to bound do
    (dolist (tm (svref tab size))
      (when (and (equal (term-type tm) type) (fits-p req h tm rows))
        (return-from brute-min (values size tm)))))
  nil)

(defvar *rs* (sb-ext:seed-random-state 20261214))
(defun rnd (n) (random n *rs*))
(defun rint () (- (rnd 9) 4))
(defun rseq () (coerce (loop repeat (1+ (rnd 4)) collect (rint)) 'simple-vector))

(defun contexts ()
  "Each: (name leaves-fn requirement-fn row-maker). The hole is ?H of type :int."
  (let* ((h (hole '?h :int)) (s (var 's :int)) (x (var 'x :int)) (a (var 'a :int))
         (xs (var 'xs '(:seq :int))) (y (var 'y :int)) (ys (var 'ys '(:seq :int)))
         (zero (const 0 :int)) (one (const 1 :int)))
    (list
     (list :plain (list a one zero) (app '= h y) :scalar)
     (list :twice (list a one) (app '= (app 'if (app '< h zero) (app '+ h a) h) y) :scalar)
     (list :fold (list s x one) (app '= (app 'fold zero (lam (list s x) h) xs) y) :seq)
     (list :fold-len (list s x one (app 'length xs)) nil :skip)
     (list :try-fold (list s x one) (app '= (app 'try (app 'fold one (lam (list s x) h) xs) (const -1 :int)) y) :seq)
     (list :scan (list s x one) (app '= (app 'scan zero (lam (list s x) h) xs) ys) :seqs)
     (list :tab (list x a one) (app '= (app 'tabulate (const 3 :int) (lam (list x) h)) ys) :scalars)
     (list :guarded (list a one zero)
           (app '= (app 'if (app '< a zero) (app 'try (app '/ one h) zero) (app '+ h h)) y) :scalar))))

(defun make-row (kind)
  (ecase kind
    ((:scalar :scalars) (list (cons 'a (rint))))
    ((:seq :seqs) (list (cons 'xs (rseq))))))

(defun target-of (req h truth row kind)
  "Compute the left side of the equality with TRUTH in the hole."
  (declare (ignore kind))
  (let* ((lhs (first (term-args req)))
         (v (run-term (substitute-term lhs (list (cons h truth))) row :fuel 100000)))
    v))

(defun run-probe (trials bound names)
  (let ((agree 0) (disagree 0) (lost 0) (cheaper 0) (limits 0) (misses 0) (fits 0) (bad nil)
        (h (hole '?h :int)))
    (dolist (ctx (contexts))
      (destructuring-bind (name leaves req kind) ctx
        (unless (eq kind :skip)
          (let* ((types (remove-duplicates (cons :int (mapcar #'term-type leaves)) :test #'equal))
                 (ops (op-instances names (if (member 'if names) (cons :bool types) types) :bound bound))
                 (tab (enum-terms leaves ops bound))
                 (pool (loop for k from 1 to bound append
                         (remove-if-not (lambda (tm) (eq :int (term-type tm))) (svref tab k)))))
            (dotimes (i trials)
              (let* ((truth (nth (rnd (length pool)) pool))
                     (rows (loop repeat (+ 2 (rnd 4)) collect (make-row kind)))
                     (rows (loop for row in rows
                                 for v = (target-of req h truth row kind)
                                 unless (status-p v)
                                   collect (append row (list (cons (if (member kind '(:seqs :scalars)) 'ys 'y) v))))))
                (when rows
                  ;; Mutate one target a third of the time, to get misses.
                  (when (zerop (rnd 3))
                    (let* ((row (nth (rnd (length rows)) rows)) (cell (car (last row))))
                      (setf (cdr cell)
                            (if (integerp (cdr cell)) (+ (cdr cell) 1 (rnd 2))
                                (let ((v (copy-seq (cdr cell))))
                                  (when (plusp (length v))
                                    (incf (svref v (rnd (length v))) (1+ (rnd 2))))
                                  v)))))
                  (let* ((p (%make-problem :hole h :type :int :rows rows :requirement req))
                         (want (brute-min req h :int tab bound rows)))
                    (dolist (retain '(t nil))
                      (let* ((trial (demand-search p leaves names bound (make-ledger) 20000000 :retain retain))
                             (status (demand-trial-status trial)))
                        (cond ((eq status :fit)
                               (incf fits)
                               (cond ((null want) (incf disagree)
                                      (push (list name :fit-but-brute-miss (term->sexp (demand-trial-program trial))) bad))
                                     ((= want (demand-trial-cost trial)) (incf agree))
                                     ((< want (demand-trial-cost trial)) (incf cheaper)
                                      (push (list name :not-minimal want (demand-trial-cost trial)) bad))
                                     (t (incf disagree) (push (list name :below-brute want (demand-trial-cost trial)) bad)))
                               (unless (fits-p req h (demand-trial-program trial) rows)
                                 (push (list name :returned-nonfit) bad)))
                              ((eq status :miss)
                               (incf misses)
                               (if want
                                   (progn (incf lost)
                                          (push (list name :LOST want (term->sexp (nth-value 1 (brute-min req h :int tab bound rows)))
                                                      rows retain) bad))
                                   (incf agree)))
                              (t (incf limits)))))))))
            (format t "~a: pool ~d agree ~d lost ~d not-minimal ~d other ~d limits ~d (fits ~d misses ~d)~%"
                    name (length pool) agree lost cheaper disagree limits fits misses)))))
    (format t "TOTAL agree ~d lost ~d not-minimal ~d other ~d limits ~d~%" agree lost cheaper disagree limits)
    (dolist (b (subseq bad 0 (min 12 (length bad)))) (format t "  ~s~%" b))))

(let ((*kernel* (fresh-kernel)) (*library* nil))
  (format t "== ops (+ - /) bound 5~%")
  (run-probe 60 5 '(+ - /))
  (format t "== ops (+ / < if try) bound 6~%")
  (run-probe 25 6 '(+ / < if try)))

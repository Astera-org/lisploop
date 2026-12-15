;;; Probe 3: (a) INFER-ANSWERS (required.lisp) against a known hidden body:
;;;   with a true body, the status must not be :conflict and every reported
;;;   answer must equal the true body at that key; after a target is changed,
;;;   a :conflict must mean that no body of the pool fits.
;;; (b) fold-gap at 50M cells under the default grammar.
(setf *compile-verbose* nil *load-verbose* nil)
(handler-bind ((warning #'muffle-warning))
  (load "/tmp/claude-1000/s/059147338321/scratchpad/work/v2/load.lisp"))
(in-package #:lisploop2)

(defun answer-example* (pattern specs rows &optional (ledger (make-ledger)))
  ;; Copied from tests/required.lisp:5-12.
  (let* ((q (var 'goal (term-type pattern))) (slot (caar specs))
         (p (%make-problem :hole slot :label :callback :type (term-type slot)
                           :requirement (app '= pattern q)
                           :rows (loop for (env . value) in rows collect (acons 'goal value env)))))
    (make-demand-frame :problem p :ledger ledger :columns specs :inputs (second (car specs))
                       :trial (make-demand-trial) :graph (make-forest :ledger ledger :retain-faults t)
                       :retain t :tests (list (cons nil (make-demand-test))))))

(defun enum-terms (leaves ops bound)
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

(defvar *rs* (sb-ext:seed-random-state 77))
(defun rnd (n) (random n *rs*))
(defun rseq () (coerce (loop repeat (1+ (rnd 4)) collect (- (rnd 7) 3)) 'simple-vector))

(defun pool-of (leaves names type bound)
  (let* ((types (remove-duplicates (list* :int :bool (mapcar #'term-type leaves)) :test #'equal))
         (tab (enum-terms leaves (op-instances names types :bound bound) bound)))
    (loop for k from 1 to bound append
      (remove-if-not (lambda (tm) (equal type (term-type tm))) (svref tab k)))))

(defun probe-required ()
  (let* ((x (var 'x :int)) (a (var 'a :int)) (i (var 'i :int)) (xs (var 'xs '(:seq :int)))
         (zero (const 0 :int)) (one (const 1 :int)) (n (app 'length xs))
         (hi (hole 'h :int)) (hb (hole 'hb :bool))
         (cases
           (list
            (list :scan (app 'scan zero (lam (list a x) hi) xs) hi (list a x xs)
                  (pool-of (list a x one) '(+ - *) :int 5))
            (list :tabulate (app 'tabulate n (lam (list i) hi)) hi (list i xs)
                  (pool-of (list i one (app 'at xs i)) '(+ - *) :int 5))
            (list :where (app 'where n (lam (list i) hb)) hb (list i xs)
                  (pool-of (list i one zero (app 'at xs i)) '(< + =) :bool 4))
            (list :gather-where (app 'gather xs (app 'where n (lam (list i) hb))) hb (list i xs)
                  (pool-of (list i one zero (app 'at xs i)) '(< + =) :bool 4))
            (list :length-where (app 'length (app 'where n (lam (list i) hb))) hb (list i xs)
                  (pool-of (list i one zero (app 'at xs i)) '(< + =) :bool 4))
            (list :tuple (app 'tuple (app 'scan zero (lam (list a x) hi) xs)
                              (app 'fold zero (lam (list a x) hi) xs)) hi (list a x xs)
                  (pool-of (list a x one) '(+ - *) :int 5))
            (list :scan-under-if
                  (app 'if (app '< (app 'fold zero (lam (list a x) hi) xs) zero)
                       (app 'scan zero (lam (list a x) hi) xs) xs) hi (list a x xs)
                  (pool-of (list a x one) '(+ - *) :int 5)))))
    (dolist (c cases)
      (destructuring-bind (name pattern h inputs pool) c
        (let ((statuses (make-hash-table)) (wrong 0) (false-conflict 0) (answers 0)
              (mut-conflict 0) (mut-unsound 0) (mut-total 0) (bad nil))
          (dotimes (trial 150)
            (let* ((truth (nth (rnd (length pool)) pool))
                   (envs (loop repeat (1+ (rnd 3)) collect (list (cons 'xs (rseq)))))
                   (filled (substitute-term pattern (list (cons h truth))))
                   (rows (loop for env in envs for v = (run-term filled env :fuel 100000)
                               unless (status-p v) collect (cons env v))))
              (when rows
                (multiple-value-bind (status found)
                    (infer-answers pattern (answer-example* pattern (list (list h inputs)) rows))
                  (incf (gethash status statuses 0))
                  (when (eq status :conflict)
                    (incf false-conflict) (push (list name :false-conflict (term->sexp truth) rows) bad))
                  (when (listp found)
                    (dolist (pair found)
                      (incf answers)
                      (let* ((key (cdar pair))
                             (env (loop for v in inputs for k across key collect (cons (term-head v) k)))
                             (real (run-term truth env :fuel 100000)))
                        (unless (cell= real (cdr pair))
                          (incf wrong) (push (list name :wrong-answer (term->sexp truth) pair real) bad))))))
                ;; Now change one target and compare a :conflict with the pool.
                (let* ((row (nth (rnd (length rows)) rows)) (v (cdr row))
                       (changed
                         (cond ((integerp v) (+ v 1 (rnd 2)))
                               ((and (vectorp v) (plusp (length v)))
                                (let ((w (copy-seq v)) (k (rnd (length v))))
                                  (setf (svref w k) (+ (svref w k) 1 (rnd 2))) w))
                               ((consp v)
                                (let ((w (copy-seq (first v))))
                                  (if (plusp (length w))
                                      (progn (incf (svref w (rnd (length w))) 1) (list w (second v)))
                                      (list w (1+ (second v))))))
                               (t nil))))
                  (when changed
                    (let* ((rows2 (substitute (cons (car row) changed) row rows))
                           (status (infer-answers pattern (answer-example* pattern (list (list h inputs)) rows2))))
                      (incf mut-total)
                      (when (eq status :conflict)
                        (incf mut-conflict)
                        (let ((fit (find-if (lambda (tm)
                                              (let ((f (substitute-term pattern (list (cons h tm)))))
                                                (every (lambda (r) (cell= (cdr r) (run-term f (car r) :fuel 100000))) rows2)))
                                            pool)))
                          (when fit
                            (incf mut-unsound)
                            (push (list name :UNSOUND-CONFLICT (term->sexp fit) rows2) bad))))))))))
          (format t "~a: pool ~d statuses ~s answers ~d wrong ~d false-conflict ~d | changed ~d conflict ~d unsound ~d~%"
                  name (length pool)
                  (loop for k being the hash-keys of statuses using (hash-value v) collect (cons k v))
                  answers wrong false-conflict mut-total mut-conflict mut-unsound)
          (dolist (b (subseq bad 0 (min 4 (length bad)))) (format t "   ~s~%" b)))))))

(defun fold-gap-task ()
  (read-task 'gap '((xs (:seq :int))) :int
             (loop for xs in '((-5 -5 -5 2) (-5 0 -2 2) (-5 4 2 -2) (-2 -5 4 2)
                               (-2 2 -5 0) (-2 7 -2 2) (0 -2 2 0) (0 2 4 0)
                               (2 -5 -5 2) (2 0 -2 2) (2 4 2 -2) (4 -5 4 0)
                               (4 2 -5 0) (4 7 -2 2) (7 -2 2 0) (7 2 4 0))
                   for y in '(0 1 -1 2 -1 2 0 1 0 1 -1 1 -1 2 0 1) collect (list (list xs) y))))

(format t "== (a) required answers~%")
(let ((*kernel* (fresh-kernel)) (*library* nil)) (probe-required))

(format t "== (b) fold-gap, default grammar, 50M cells~%")
(dolist (mode '(nil t :select))
  (let* ((*kernel* (fresh-kernel)) (*library* nil)
         (*refine-requirements* mode) (*demand-meter* (make-ledger)))
    (let* ((task (fold-gap-task)) (out (solve-task task :budget 50000000)))
      (format t "refine ~a: ~a work ~d winner ~a demand-paid ~d hit ~d~%   ~a~%"
              mode (outcome-status out) (outcome-work out) (outcome-winner out)
              (ledger-count *demand-meter* :paid) (ledger-count *demand-meter* :hit)
              (and (outcome-program out) (term->sexp (outcome-program out)))))))

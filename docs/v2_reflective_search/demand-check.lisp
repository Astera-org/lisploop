;;; Differential test against explicit syntax. Run inside a frozen v2/
;;; directory. No candidate is collapsed in the reference enumerator.
(load "gates/common.lisp")
(in-package #:lisploop2)
(unless (fboundp 'demand-search) (load "demand.lisp"))

(defun direct-syntax (leaves spec type limit)
  ;; Enumerate node counts. Nonuniform prices can later remove some
  ;; expressions but can never admit a tree with more than LIMIT nodes.
  (let ((columns (make-array (1+ limit) :initial-element nil)))
    (setf (svref columns 1) leaves)
    (loop for n from 2 to limit do
      (flet ((add (name args)
               (let ((op (find-op name (mapcar #'term-type args) nil)))
                 (when op
                   (let ((tm (app-op op args)))
                     (when (<= (term-size tm) limit) (push tm (svref columns n))))))))
        (loop for (name arity) in spec do
          (ecase arity
            (1 (dolist (x (svref columns (1- n))) (add name (list x))))
            (2 (loop for i from 1 below (1- n) do
                 (dolist (x (svref columns i))
                   (dolist (y (svref columns (- n 1 i)))
                     (add name (list x y))))))
            (3 (loop for i from 1 below (- n 2) do
                 (loop for j from 1 below (- n 1 i) do
                   (dolist (x (svref columns i))
                     (dolist (y (svref columns j))
                       (dolist (z (svref columns (- n 1 i j)))
                         (add name (list x y z))))))))))))
    (stable-sort (loop for c across columns append (loop for tm in c when (equal (term-type tm) type) collect tm))
                 #'< :key #'term-size)))

(defun demand-context (kind)
  (let* ((s (var 's :int)) (x (var 'x :int)) (xs (var 'xs '(:seq :int)))
         (slot (hole '?body (if (eq kind :keep) :bool :int)))
         (z (const 0 :int)) (o (const 1 :int))
         (seqs '(#() #(0 0) #(1 -2 4) #(3 -2) #(-1 0 1 -2) #(2 3 1)))
         (envs (mapcar (lambda (v) (list (cons 'xs v))) seqs))
         (points (loop for (a b) in '((1 1) (0 0) (3 -1) (0 2) (-3 -2) (5 4))
                       collect (list (cons 's a) (cons 'x b))))
         (math '((+ 2) (- 2) (* 2) (/ 2) (mod 2)))
         (seq '((+ 2) (- 2) (at 2) (length 1))))
    (flet ((case-of (leaves ops rows &rest bodies) (values slot leaves ops rows bodies))
           (rec (start) (app 'fold start (lam (list s x) slot) xs)))
      (ecase kind
        (:straight (case-of (list s x) math points slot))
        (:guard (case-of (list s x) math points (app 'if (app '< s x) z slot)))
        (:divide (case-of (list s x o) math points (app 'try slot (const 17 :int))))
        (:fold (case-of (list s x) math envs (rec z)))
        (:both (case-of (list x s) math envs (rec z) (rec o)))
        (:caught (case-of (list x s) math envs (app 'try (rec o) (const 17 :int))))
        (:prefix (case-of (list s x) math envs (app 'scan z (lam (list s x) slot) xs)))
        (:lookup (case-of (list xs z o) seq envs (app 'try (app 'at xs slot) z)))
        (:keep (case-of (list x xs z o) (append seq '((< 2) (= 2))) envs
                        (app 'gather xs (app 'where (app 'length xs) (lam (list x) slot)))))
        (:positions (case-of (list x xs z) seq envs
                             (app 'tabulate (app 'length xs) (lam (list x) (app 'try slot o)))))))))

(defun fill-example (body slot term)
  (substitute-term body (list (cons slot term))))

(defun complete-answers (terms bodies slot rows)
  (let ((outputs (make-hash-table :test 'equalp)) (bad 0))
    (dolist (tm terms)
      (dolist (body bodies)
        (let* ((answer (fill-example body slot tm))
               (values (map 'simple-vector (lambda (env) (run-term answer env)) rows)))
          (if (some #'status-p values)
              (incf bad)
              (unless (gethash values outputs)
                (setf (gethash values outputs) (round (term-size tm))))))))
    (values outputs bad)))

(defun demand-problem (slot bodies rows outputs)
  (let* ((ty (term-type (car bodies))) (rhs (var 'y ty))
         (rules (loop for body in bodies for i from 0 collect (cons i (app '= rhs body)))))
    (%make-problem :label "reference" :type (term-type slot) :hole slot
                   :rows (loop for env in rows for v across outputs collect (acons 'y v env))
                   :requirement (cdar rules) :variants rules)))

(defun check-recovered (p tm i)
  (let* ((context (cdr (assoc i (problem-variants p))))
         (program (fill-example context (problem-hole p) tm)))
    (assert (every (lambda (env) (eq t (run-term program env))) (problem-rows p)))))

(defun requirement-row (&rest values)
  (loop for (value . rest) on values do
    (princ value) (when rest (write-char #\Tab)))
  (terpri))

(defun demand-differential (kind bound &optional grammar check-count)
  (multiple-value-bind (slot leaves spec rows bodies) (demand-context kind)
    (when grammar
      (setf spec grammar)
      (when (eq kind :keep) (setf leaves (list (first leaves) (third leaves)))))
    (let* ((terms (direct-syntax leaves spec (term-type slot) bound))
           (ty (term-type (first bodies)))
           (distinct (make-hash-table :test 'equalp))
           (tested 0) (dead 0) (checks 0) (bill 0) (cold 0) (warm 0))
      (when check-count
        (let* ((ledger (make-ledger)) (forest (make-forest :ledger ledger :retain-faults t))
               (q (demand-grammar forest leaves (mapcar #'car spec) (term-type slot) bound)))
          (loop for n from 0 to bound do
            (assert (= (count-if (lambda (tm) (<= (term-size tm) n)) terms) (grammar-count q n ledger))))))
      (multiple-value-bind (answers faulty) (complete-answers terms bodies slot rows)
        ;; Try every distinct attainable output and mutate one observation.
        ;; Also mutate the last one, to test long matching prefixes.
        (maphash (lambda (out cost)
                   (declare (ignore cost))
                   (setf (gethash out distinct) t)
                   (dolist (i (list 1 (1- (length out))))
                     (let ((other (copy-seq out)))
                       (setf (svref other i) (if (eq ty :int) (1+ (svref other i)) #(117))
                             (gethash other distinct) t))))
                 answers)
        (maphash
         (lambda (out ignored)
           (declare (ignore ignored))
           (let* ((p (demand-problem slot bodies rows out)) (cost (gethash out answers)))
             (incf tested)
             (unless cost (incf dead))
             (dolist (retain '(nil t))
               (let* ((ledger (make-ledger))
                      (trial (demand-search p leaves (mapcar #'car spec) bound ledger 100000000 :retain retain))
                      (tm (demand-trial-program trial)))
                 (assert (and (eq (demand-trial-status trial) (if cost :fit :miss))
                              (if tm (= (term-size tm) cost) (not cost)))
                         () "~s bound ~d price ~s goal ~s cost ~s got ~s" kind bound *prices* out cost trial)
                 (incf bill (ledger-total ledger))
                 (if retain (incf warm (demand-trial-tested trial)) (incf cold (demand-trial-tested trial)))
                 (when tm (check-recovered p tm (demand-trial-witness trial)))
                 (incf checks)))))
         distinct)
        (requirement-row kind (if *prices* "weighted" "unit") bound (length terms)
                         faulty (hash-table-count answers) tested dead checks cold warm bill)
        (finish-output)))))

(defun run-demand-checks ()
  (let ((*kernel* (fresh-kernel)) (*library* nil) (*print-pretty* nil))
    (requirement-row 'context 'price 'bound 'trees 'undefined 'outcomes 'tasks 'misses
                     'comparisons 'reset 'kept 'paid)
    (loop for *prices* in '(nil ((+ . 2) (/ . 2) (- . 3) (at . 2) (= . 3))) do
      (dolist (name '(:straight :guard :divide :fold :both :caught :prefix :lookup :keep :positions))
        (demand-differential name (if (second sb-ext:*posix-argv*) 7
                                      (if (member name '(:keep :lookup :positions)) 6 5)))))))

(defvar *only-demand-tools* nil)
(unless *only-demand-tools* (run-demand-checks))

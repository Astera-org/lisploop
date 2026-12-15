;;; Compare the complete cheapest class of a successful call trace with
;;; literal substitution in each program. This is stronger than checking
;;; that one representative works.
(load "gates/common.lisp")
(in-package #:lisploop2)
(defvar *only-joint-tools* t)
(load (merge-pathnames "joint-check.lisp" *load-truename*))
(in-package #:lisploop2)

(defun independent-trace (context rows answers specs bindings)
  (let ((events nil))
    (labels ((read-component (i leaves tm)
               (lambda (env)
                 (let ((args (map 'simple-vector (lambda (leaf) (ev leaf env)) leaves))
                       (answer (ev tm env)))
                   (push (list i args answer) events)
                   answer))))
      (let ((hooks (loop for (slot leaves) in specs for i from 0
                         collect (cons slot (read-component i leaves (cdr (assoc slot bindings)))))))
        (loop for env in rows for y across answers
              do (assert (cell= y (run-term context (append hooks env)))))))
    events))

(defun present-in-class (term graph)
  (loop for edge in (derivations-edges graph)
        thereis (if (term-p edge) (eq edge term)
                    (and (eq (term-head term) (car edge))
                         (every #'present-in-class (term-args term) (cdr edge))))))

(defun matching-term-p (program leaves args output)
  (let ((env (loop for leaf in leaves for arg across args
                   when (eq :var (term-kind leaf)) collect (cons (term-head leaf) arg))))
    (cell= output (run-term program env))))

(defun check-positive-class (kind context rows specs limit)
  (let ((spellings (loop for (h leaves grammar) in specs
                         collect (direct-syntax leaves grammar (term-type h) (- (1+ limit) (length specs)))))
        (checked 0) (queries 0) (groups 0) (overlap 0) (admitted 0) (unused 0)
        (named (loop for (h leaves grammar) in specs collect (list h leaves (mapcar #'car grammar)))))
    (multiple-value-bind (results undefined sizes) (cartesian-answers context rows specs limit)
      (declare (ignore undefined))
      (maphash
       (lambda (answers best)
         (let* ((p (joint-problem (caar specs) context rows answers))
                (ledger (make-ledger)) (graph (make-forest :ledger ledger :retain-faults t))
                (trial (make-demand-trial))
                (frame (make-demand-frame :trial trial :problem p :inputs (second (car named))
                                          :graph graph :ledger ledger :review t :retain t)))
           (assert (eq :fit (explore-demands frame (third (car named)) limit (rest named))))
           (assert (= best (demand-trial-cost trial)))
           (let* ((bindings (demand-trial-bindings trial))
                  (events (independent-trace context rows answers specs bindings)))
             (loop for terms in spellings for spec in specs for i from 0
                   for q in (demand-frame-survivors frame)
                   for leaves = (second spec) for slot = (first spec)
                   for observed = (remove i events :key #'car :test-not #'eql)
                   for support = (demand-support frame i) for n = (derivations-cost q)
                   for root = (matching-derivations graph q leaves support) do
               (incf groups)
               (incf queries (length support))
               (when (null observed) (incf unused))
               (assert (= n (term-size (cdr (assoc slot bindings)))))
               (assert (and (= (length support) (length (remove-duplicates observed :key #'second :test #'cell=)))
                            (loop for (nil args v) in observed always
                              (let ((hit (assoc args support :test #'cell=)))
                                (and hit (cell= v (cdr hit)))))))
               (let ((count 0))
                 (loop for tm in terms while (<= (term-size tm) n)
                       for same = (loop for (nil args v) in observed always
                                    (matching-term-p tm leaves args v)) do
                   (incf checked)
                   (assert (eq (not same) (not (present-in-class tm root))))
                   (when same
                     (incf count)
                     (let* ((new (acons slot tm (remove slot bindings :key #'first)))
                            (program (substitute-term context new)))
                       (loop for env in rows for y across answers
                             do (assert (cell= y (run-term program env)))))))
                 (assert (= count (grammar-count root n ledger)))
                 (when (> count 1) (incf overlap))
                 (incf admitted count))))))
       results)
      (requirement-row kind (if *prices* "weighted" "unit") limit (reduce #'+ sizes)
                       (hash-table-count results) groups queries unused checked admitted overlap)
      (finish-output))))

(let ((*kernel* (fresh-kernel)) (*library* nil))
  (requirement-row 'context 'cost 'bound 'assignments 'outputs 'groups 'queries 'unused 'tested 'retained 'ambiguous)
  (loop for *prices* in '(nil ((try . 2) (/ . 2) (< . 2))) do
    (dolist (kind '(:straight :guard :divide :fold :caught))
      (multiple-value-bind (slot leaves grammar rows bodies) (demand-context kind)
        (declare (ignore grammar))
        (check-positive-class kind (car bodies) rows
                              (list (list slot leaves '((+ 2) (/ 2) (try 2) (if 3) (< 2)))) 6)))
    (dolist (kind '(:same :fault :branch :repeat :unread :three :fold :scan :caught))
      (multiple-value-bind (body rows specs bound) (joint-context kind)
        (check-positive-class (list :joint kind) body rows specs bound)))))

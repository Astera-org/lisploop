;;; X6, plan_v2c §11.2. Run with make x6. No seeded library.
(load (merge-pathnames "common.lisp" *load-truename*))
(load (merge-pathnames "discovery.lisp" *load-truename*))
(in-package #:lisploop2)

(defun x6-functions (ledger &optional (arity 1))
  (let ((cols '(#(-11 -5 -3 -2 -1 0 1 2 4 8 15) #(3 0 8 -5 4 2 1 -3 0 -2 11))))
    (probe-closures (fn-type (make-list arity :initial-element :int) :int)
                    (subseq cols 0 arity) ledger :budget 1000000)))

(defun x6-variables ()
  (list (var 'p (fn-type '(:int) :int)) (var 'q (fn-type '(:int) :int)) (var 'xs (seq-of :int))))

(defun x6-grid (functions inputs)
  (let ((values (mapcar (lambda (tm) (make-closure tm nil)) functions)))
    (loop for f in values append
      (loop for g in values append
        (loop for xs in inputs collect (list f g xs))))))

(defun x6-code-check (a inst ledger)
  "Check estimated call lengths against the actual codec, and execute the
compiled abstraction. Uses are encoded with the final dictionary."
  (let ((*names-in-scope* (scope-names)))
    (loop for (id nil sexp n) in (abstraction-sites a)
          for i = (find id inst :key (lambda (s) (task-name (instance-task s))))
          for tk = (instance-task i)
          for scope = (task-params tk)
          for tm = (parse-term sexp (loop for v in scope collect (cons (term-head v) (term-type v)))
                               (task-returns tk))
          do (assert (= n (length (encode-term tm scope))))
             (assert (matches-instance-p tm i ledger))
             (format t "  ~a ~d bits ~s~%" id n sexp))))

(defun x6-joint-bits (selected instances)
  "Encode the chosen definitions in order and each task exactly once
under the final dictionary. Count the name-width change even for tasks
whose program did not change."
  (let ((*library* nil) (definitions 0) (sites nil))
    (dolist (a selected)
      (let* ((e (abstraction-entry a)) (name (entry-name e)) (*names-in-scope* (scope-names)))
        (incf definitions (definition-bits e (library-entry-ast name)))
        (push name *library*)
        (dolist (use (abstraction-sites a))
          (assert (not (assoc (first use) sites)))
          (push use sites))))
    (let ((*names-in-scope* (scope-names)))
      (+ definitions
         (loop for inst in instances
               for task = (instance-task inst) for scope = (task-params task)
               for use = (assoc (task-name task) sites)
               for code = (if use
                              (parse-term (third use)
                                          (loop for v in scope collect (cons (term-head v) (term-type v)))
                                          (task-returns task))
                              (instance-program inst))
               for bits = (encode-term code scope)
               do (assert (eq (canonical-term code) (decode-term bits (term-type code) scope)))
               sum (length bits))))))

;; From this point on, gold functions are for scoring and downstream
;; transfer only. No expected output or law reaches the discovery routines.
(defun x6-map-value (f xs)
  (let ((*spent* 0) (*fuel* 100000))
    (map 'simple-vector (lambda (x)
                          (let ((v (apply-fn f x)))
                            (when (status-p v) (return-from x6-map-value v))
                            v)) xs)))

(defun x6-map-p (a grid)
  (let* ((e (abstraction-entry a)) (types (mapcar #'second (entry-params e)))
         (op (find-op (entry-name e) types)))
    (and (equal types '((:fn (:int) :int) (:seq :int))) (equal (entry-returns e) '(:seq :int))
         (loop for (f nil xs) in grid always
           (let ((*spent* 0) (*fuel* 100000))
             (cell= (funcall (op-fn op) f xs) (x6-map-value f xs)))))))

(defun x6-transfer-rows (functions inputs kind)
  ;; These downstream tasks are created only after the law search ends.
  ;; The control uses the same inputs but combines the results in parallel.
  (loop for row in (x6-grid functions inputs)
        for (p q xs) = row
        for a = (x6-map-value p xs) for b = (x6-map-value q xs)
        for y = (case kind
                  (:pq (x6-map-value p b)) (:qp (x6-map-value q a))
                  (:sum (map 'simple-vector #'+ a b)))
        collect (cons row y)))

(defun x6-transfer (laws functions)
  (dolist (kind '(:pq :qp :sum))
    (let* ((tk (make-task :name 'anonymous :params (x6-variables) :returns (seq-of :int)
                          :rows (x6-transfer-rows (subseq functions 14 18)
                                                  '(#(2 -3 7) #(-2 5)) kind)))
           (check (x6-transfer-rows (subseq functions 18 24)
                                    '(#() #(4 0 -3 1) #(13 -7 8) #(5 5 5)) kind)))
      (dolist (arm '(:primitives :library :equations))
        (let* ((*library* (unless (eq arm :primitives) *library*))
               (*function-laws* (when (eq arm :equations) laws))
               (*record* (make-record)) (ledger (make-ledger))
               (out (solve-task tk :budget 1000000 :account ledger))
               (pr (outcome-program out))
               (judge (make-ledger))
               (status (cond ((not (eq :solved (outcome-status out))) :miss)
                             ((check-sample pr tk check judge :judge) :wrong)
                             (t :sound)))
               (w (svref (aref (record-problems *record*) 0) 12)))
          (assert (and (not (eq (outcome-status out) :unverified)) (<= (outcome-work out) 1000000)))
          (format t "Transfer ~a ~a ~a ~a ~d search ~d including checks ~d judge winner=~s program=~s~%"
                  kind arm (outcome-status out) status (outcome-work out) (ledger-total ledger)
                  (ledger-total judge) (unless (none-p w) (nth w *route-names*)) pr))))))

(defun x6-number-of-calls (tm names)
  (loop for a in (term-args tm) sum (x6-number-of-calls a names) into n
        finally (return (+ n (if (and (eq :app (term-kind tm)) (member (op-name (term-head tm)) names))
                                 1 0)))))

(defun x6-two-function-law-p (law names)
  "An operationally different use of a recovered abstraction on both
sides. Renaming arguments, wrapping an application and eta expansion
alone cannot change the number of calls to the abstraction."
  (let ((counts (loop for tm in (list (law-lhs law) (law-rhs law))
                      when (= 2 (count-if (lambda (v) (fn-type-p (term-type v))) (term-variables tm)))
                        collect (x6-number-of-calls tm names))))
    (and (tested-templates law) (= (length counts) 2)
         (every #'plusp counts) (/= (first counts) (second counts)))))

(defun x6-mixed-grid (binary unary initials inputs)
  (flet ((closures (terms) (mapcar (lambda (tm) (make-closure tm nil)) terms)))
    (loop for b in (closures binary) append
      (loop for f in (closures unary) append
        (loop for i in initials append (loop for xs in inputs collect (list b f i xs)))))))

(defun x6-outside-probes (arity)
  ;; A scorer-only distribution, disjoint from the first phase's
  ;; arithmetic enumerator. Include piecewise definitions and faults
  ;; whose locations are not confined to zero or to a single function.
  (loop for k from -6 below 6
        for b = (if (= arity 2) 'y (+ 17 k))
        for body = (if (evenp k)
                       (list 'if (list '< 'x k) (list '- b 'x)
                             (list 'mod (list '* b 'x) (+ k 11)))
                       (list '/ (list '+ b k) (list '- 'x k)))
        collect (parse-term (list 'lambda (if (= arity 2) '(x y) '(x)) body)
                            nil (fn-type (make-list arity :initial-element :int) :int))))

(defun x6-sensitive-p (frame vals)
  "Two defined results differ when only that one function argument changes."
  (let ((leaves (function-space-leaves frame))
        (keep (coerce (loop for v across vals for i from 0 unless (status-p v) collect i) 'simple-vector)))
    (loop for arg in leaves always
      (or (not (fn-type-p (term-type (car arg))))
          (multiple-value-bind (groups n)
              (group-rows (loop for other in leaves unless (eq arg other)
                                collect (reindex keep (cdr other))) (length keep))
            (conflicting-rows (reindex keep vals) groups n))))))

(defun x6-challenge (vars laws mixed)
  "Check laws in the independent row evaluator with no shared result
cache. Return the ones surviving both agreement and sensitivity."
  (let* ((unary (x6-outside-probes 1))
         (inputs (list #() #(77) #(-91 15) #(1 0 0 1) #(-2 2 -3 -1 5 6)
                       (coerce (loop for i from -10 to 10 collect i) 'simple-vector)))
         (rows (if mixed (x6-mixed-grid (x6-outside-probes 2) unary '(-6 1 9) inputs)
                   (x6-grid unary inputs)))
         (frame (function-rows vars rows)) (ids (mapcar #'term-head vars))
         (ledger (make-ledger)) (*verification-ledger* ledger)
         (kept nil))
    (loop for law in laws for id from 0 do
      (let* ((same t)
             (vals (map 'simple-vector
                        (lambda (row)
                          (let* ((env (pairlis ids row))
                                 (a (run-term (law-lhs law) env)) (b (run-term (law-rhs law) env)))
                            (unless (and (not (fuel-out-p a)) (not (fuel-out-p b)) (cell= a b))
                              (setf same nil))
                            a)) rows))
             (sensitive (x6-sensitive-p frame vals)))
        (format t "Row check ~d equality=~s sensitive=~s defined=~d faults=~d~%"
                id same sensitive (count-if-not #'status-p vals) (count-if #'fault-p vals))
        (when (and same sensitive) (push law kept))))
    (format t "Challenge rows ~d surviving ~d/~d. Judge ~d cells.~%"
            (length rows) (length kept) (length laws) (ledger-total ledger))
    (nreverse kept)))

(defun x6-mixed (total partial names)
  "A separate search on functions of different arities. In this run
the closure grammar contains only application and bound variables."
  (let* ((ledger (make-ledger))
         (bin (x6-functions ledger 2))
         (vars (list (var 'p (fn-type '(:int :int) :int)) (var 'q (fn-type '(:int) :int))
                     (var 'i :int) (var 'xs (seq-of :int))))
         (train (function-rows vars (x6-mixed-grid (subseq bin 0 4) (subseq total 0 4) '(0 5)
                                                   '(#(2 3 -1) #(-3 0) #(1) #(-1 4 0 7)))))
         (check (function-rows vars (x6-mixed-grid (subseq bin 4 10)
                                                   (append (subseq total 4 10) (subseq partial 0 3))
                                                   '(-2 3 8)
                                                   '(#() #(2) #(3 0 1) #(0 9 -4 5) #(-3 -2 -1 1 2))))))
    (format t "~%Mixed arities. Binary arguments ~s, training rows ~d, test rows ~d~%"
            (mapcar #'term->sexp (subseq bin 0 10))
            (space-n (function-space-space train)) (space-n (function-space-space check)))
    (multiple-value-bind (laws raw classes cutoff bank)
        (discover-function-laws train check names
                                '(((:int) (-9) (0) (1) (4)) ((:int :int) (1 2) (5 0) (0 0) (-2 3)))
                                ledger :body-ops '(call) :body-depth 6 :depth 9 :budget 24000000)
      (format t "Mixed observed ~d, tested ~d, classes ~d, cutoff ~s~%" raw (length laws) classes cutoff)
      (dolist (law laws) (format t "  ~s (~s)~%" law (law-grade law)))
      (format t "Mixed total ~s~%" ledger)
      (x6-challenge vars laws t)
      ;; The scoring challenge is never a selector for downstream proposals.
      (values laws bank train))))

(defun x6-experiment (&optional consumer)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*solvers* nil)
         (learn (make-ledger)) (probe (make-ledger)) (algebra (make-ledger))
         (instances (x6-instances learn))
         (base (abstract-instances instances learn :transfer nil))
         (proposals (abstract-instances instances learn))
         (pricing (make-ledger))
         (plan (multiple-value-list (dictionary-proposals proposals instances pricing)))
         (accepted (first plan))
         (options (scheme-options (third plan) pricing)))
    (dolist (a proposals)
      (format t "Candidate ~s solo-net=~d definition=~d uses=~d~%" (entry-program (abstraction-entry a))
              (abstraction-gain a) (abstraction-definition a) (length (abstraction-sites a))))
    ;; Extra spellings are proposals only. The compression account
    ;; charges the chosen definitions and their uses exactly once.
    (format t "Typed options ~d for ~d groups, ~d independent definition bits, ~d pricing and inference cells~%"
            (length options) (length (remove-duplicates options :key #'spelling-group))
            (reduce #'+ options :key #'spelling-bits) (ledger-total pricing))
    (format t "~d checked instances. Syntactic groups alone ~s~%" (length instances)
            (mapcar (lambda (a) (list (entry-name (abstraction-entry a)) (abstraction-gain a))) base))
    (dolist (a accepted)
      (let ((entry (abstraction-entry a)))
        (define-entry entry)
        (format t "Accepted ~a ~s~%" (entry-name entry) (entry-program entry))))
    (dolist (a accepted) (x6-code-check a instances probe))
    (let ((initial (x6-joint-bits nil instances)) (final (x6-joint-bits accepted instances)))
      (format t "Joint dictionary ~d -> ~d bits. Leave-one-out costs ~s~%" initial final
              (loop for a in accepted collect
                (list (entry-name (abstraction-entry a)) (- (x6-joint-bits (remove a accepted) instances) final))))
      (assert (= (second plan) (- initial final)))
      (assert (< final initial)))
    (multiple-value-bind (total partial) (x6-functions probe)
      (let* ((vars (x6-variables))
             (train-f (subseq total 0 6))
             (check-f (append (subseq total 6 14) (subseq partial 0 3)))
             (train-x '(#(-1 2 4) #(3 -5) #(-2 6 3 0) #(7)))
             (check-x '(#() #(0) #(-100 100) #(7 2 2 1 0) #(-11) #(8 3 -1 -1) #(4 -6 10) #(0 0 -2 4 6 -5)))
             (train (function-rows vars (x6-grid train-f train-x)))
             (fresh-grid (x6-grid check-f check-x))
             (fresh (function-rows vars fresh-grid))
             (names (function-operators)))
        (format t "Operators ~s~%Training functions ~s~%Independent functions ~s~%Training rows ~d, test rows ~d~%"
                names (mapcar #'term->sexp train-f) (mapcar #'term->sexp check-f)
                (space-n (function-space-space train)) (length fresh-grid))
        (multiple-value-bind (laws raw classes cutoff bank)
            (discover-function-laws train fresh names '(((:int) (-11) (-3) (0) (1) (5) (9))) algebra
                                    :budget 12000000)
          (format t "Observed ~d, tested ~d, classes ~d, cutoff ~s~%" raw (length laws) classes cutoff)
          (dolist (law laws)
            (assert (not (law-rules law)))
            (format t "  ~s (~s)~%" law (law-grade law)))
          (let* ((maps (remove-if-not (lambda (a) (x6-map-p a fresh-grid)) accepted))
                 (mnames (mapcar (lambda (a) (entry-name (abstraction-entry a))) maps))
                 (held (x6-challenge vars laws nil))
                 (passed (and (not cutoff) (some (lambda (law) (x6-two-function-law-p law mnames)) held))))
            (let ((all (x6-joint-bits accepted instances)))
              (format t "Map candidates and marginal savings ~s~%"
                      (loop for a in maps for net = (- (x6-joint-bits (remove a accepted) instances) all)
                            do (assert (plusp net))
                            collect (list (entry-name (abstraction-entry a)) net))))
            (format t "Acquisition ~s~%Checking ~s~%Algebra ~s~%" learn probe algebra)
            (x6-transfer laws total)
            (multiple-value-bind (mixed other mixed-train) (x6-mixed total partial names)
              (when (and passed consumer)
                (funcall consumer (append laws mixed) (list (cons train bank) (cons mixed-train other)))))
            (format t "X6 ~:[FAILED~;passed~]~%" passed)
            passed))))))

(defvar cl-user::*x6-load-only* nil)
(unless cl-user::*x6-load-only*
  (let ((args (rest sb-ext:*posix-argv*)))
    (cond ((null args) (sb-ext:exit :code (if (x6-experiment) 0 1)))
          ((equal (first args) "--depth")
           (load (merge-pathnames "x6-depth.lisp" *load-truename*)))
          (t (error "Unexpected X6 options ~s" args)))))


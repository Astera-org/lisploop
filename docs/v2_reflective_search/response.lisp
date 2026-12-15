(in-package #:lisploop2)

;;; Pulling an observation through a program can leave only a relation
;;; on its intermediate values. Treat every DISTINCT ground argument to
;;; the free function as a coordinate. Output expressions hold the exact
;;; offset and signed weights of these coordinates, conditional on the
;;; function being defined at every required call. These values never
;;; enter the concrete VM store, the law book or an ordinary bank.

(defstruct (response (:constructor response (offset weights))) offset weights)
(defstruct call-frame ledger (classes (make-hash-table :test 'equalp)) (arguments nil))
(defparameter *response-primitives*
  (append (gethash 'call (kernel-opdefs *kernel*)) *uniform-primitives*))

(defun checked-body (e ledger)
  "Require the current definition and the exact compiled term. Reuse
the structural comparison against the actual closure, with no retyping."
  (let* ((def (entry-definition e)) (name (entry-name e))
         (args (mapcar #'second (entry-params e)))
         (op (and def (find-op name args nil)))
         (*uniform-primitives* *response-primitives*))
    (charge ledger :inference)
    (when (and op (eq def (op-def op)) (opdef-instance-p def)
               (eq e (gethash name (kernel-library-entries *kernel*)))
               (in-scope-p def) (not (eq :replay (entry-origin e)))
               (equal args (opdef-args def)) (equal (entry-returns e) (op-res op)))
      (let ((tm (typed-syntax e args (entry-returns e) ledger)))
        (when (and tm (= (length args) (length (remove-duplicates (entry-params e) :key #'first)))
                   (funcall (opdef-instance-p def) (mapcar #'first (entry-params e)) tm :int))
          tm)))))

(defun response-offset-of (v)
  (if (integerp v) v (response-offset v)))

(defun coefficients (v)
  (when (response-p v) (response-weights v)))

(defun response-sum (a b sign ledger)
  ;; Merge sorted sparse columns. Charge every inspected coefficient.
  (let ((left (coefficients a)) (right (coefficients b)) (out nil)
        (constant (+ (response-offset-of a) (* sign (response-offset-of b)))))
    (loop while (or left right) do
      (charge ledger :coefficient)
      (cond ((or (not right) (and left (< (caar left) (caar right)))) (push (pop left) out))
            ((or (not left) (< (caar right) (caar left)))
             (push (cons (caar right) (* sign (cdr (pop right)))) out))
            (t (let* ((i (caar left)) (weight (+ (cdr (pop left)) (* sign (cdr (pop right))))))
                 (unless (zerop weight) (push (cons i weight) out))))))
    (if out (response constant (nreverse out)) constant)))

(defun scale-response (value factor ledger)
  ;; TIMES has a remaining-fuel guard on the product of word lengths.
  ;; With one such operand shorter than a word that test always passes.
  (unless (and (integerp factor) (< (integer-length factor) 64))
    (throw 'no-response nil))
  (if (zerop factor) 0
      (response (* factor (response-offset value))
                (loop for (i . w) in (response-weights value)
                      do (charge ledger :coefficient)
                      collect (cons i (* factor w))))))

(defun supplied-data-p (x ledger)
  ;; This predicate is also used on a list of arguments. Function
  ;; values, statuses and formal expressions are not input data.
  (charge ledger :coefficient)
  (cond ((or (integerp x) (eq x t) (null x)) t)
        ((simple-vector-p x) (loop for e across x always (supplied-data-p e ledger)))
        ((consp x) (and (supplied-data-p (car x) ledger) (supplied-data-p (cdr x) ledger)))))

(defun record-coordinate (frame args)
  "Only a direct application with concrete arguments is a free coordinate."
  (unless (supplied-data-p args (call-frame-ledger frame)) (throw 'no-response nil))
  (let* ((table (call-frame-classes frame))
         (id (or (gethash args table)
                 (progn (push args (call-frame-arguments frame))
                        (setf (gethash args table) (hash-table-count table))))))
    (response 0 (list (cons id 1)))))

(defun strict-response (op xs ledger)
  "Operators transporting elements can carry formal values. Positions,
extents, comparison results and other controls must remain concrete."
  (let ((a (first xs)) (b (second xs)) (name (op-name op)))
    (case name
      ((+ - *)
       (when (or (response-p a) (response-p b))
         (return-from strict-response
           (if (eq name '*)
               (if (response-p a) (scale-response a b ledger) (scale-response b a ledger))
               (response-sum a b (if (eq name '+) 1 -1) ledger)))))
      ((tuple left right length fold scan call))
      ((where tabulate) (unless (integerp a) (throw 'no-response nil)))
      (at (unless (integerp b) (throw 'no-response nil)))
      (gather (unless (supplied-data-p b ledger) (throw 'no-response nil)))
      (otherwise (unless (supplied-data-p xs ledger) (throw 'no-response nil))))
    (apply (op-fn op) xs)))

(declaim (ftype function response-eval))

(defun response-arguments (args env frame)
  (loop for arg in args for x = (response-eval arg env frame)
        when (status-p x) return x collect x))

(defun response-application (term env frame)
  (let* ((op (term-head term)) (args (term-args term)) (name (op-name op))
         (ledger (call-frame-ledger frame)))
    (charge ledger :response)
    (when (> (incf *spent*) *fuel*) (throw 'no-response nil))
    (unless (member (op-def op) *response-primitives*) (throw 'no-response nil))
    (case name
      (if (let ((c (response-eval (first args) env frame)))
            (cond ((status-p c) c)
                  ((or (null c) (eq c t)) (response-eval (if c (second args) (third args)) env frame))
                  (t (throw 'no-response nil)))))
      (try (let ((a (response-eval (first args) env frame)))
             (if (fault-p a) (response-eval (second args) env frame) a)))
      (otherwise
       ;; Inspect CALL syntax. The function hole is never executed as
       ;; an opaque closure and visitation order is not an alignment.
       (let* ((hole (and (eq name 'call) (eq (term-kind (car args)) :var)
                         (eq (cdr (assoc (term-head (car args)) env)) frame)))
              (xs (response-arguments (if hole (cdr args) args) env frame)))
         (cond ((status-p xs) xs)
               (hole (record-coordinate frame xs))
               (t (strict-response op xs ledger))))))))

(defun response-eval (tm env frame)
  (case (term-kind tm)
    (:const (unless (forest-data-p (term-type tm)) (throw 'no-response nil))
            (term-head tm))
    (:var (let ((binding (assoc (term-head tm) env)))
            (unless (and binding (not (eq (cdr binding) frame))) (throw 'no-response nil))
            (cdr binding)))
    (:lam (let ((params (mapcar #'term-head (term-head tm))))
            (make-fnval nil (length params)
                        (lambda (&rest xs)
                          (charge (call-frame-ledger frame) :response)
                          (response-eval (term-body tm) (pairlis params xs env) frame)))))
    (:app (response-application tm env frame))
    (otherwise (throw 'no-response nil))))

;;; An equation is (wanted . weights). Keep integer coefficients
;;; throughout. Normalize by gcd, orient by the first nonzero weight
;;; and substitute a known coordinate before testing the next row.

(defstruct (conditions-on-calls (:constructor conditions-on-calls (ledger)))
  ledger (pivots (make-hash-table)) (equations nil))

(defun canonical-equation (wanted weights ledger)
  (if (null weights)
      (unless (zerop wanted) (throw 'inconsistent t))
      (let ((divisor (loop with d = 0 for (k . c) in weights
                           do (charge ledger :coefficient) (setf d (gcd d c))
                           finally (return (if (minusp (cdar weights)) (- d) d)))))
        (unless (zerop (rem wanted divisor)) (throw 'inconsistent t))
        (cons (truncate wanted divisor)
              (if (= divisor 1) weights
                  (loop for (k . c) in weights collect (cons k (truncate c divisor))))))))

(defun constrain-response (system value wanted)
  (let ((ledger (conditions-on-calls-ledger system))
        (pivots (conditions-on-calls-pivots system)))
    (charge ledger :coefficient)
    (let ((eqn (canonical-equation (- wanted (response-offset-of value)) (coefficients value) ledger)))
      ;; Unimodular subtraction when a pivot is one, cross multiplication
      ;; otherwise. Never divide without checking exact divisibility.
      (loop while eqn for w = (cdr eqn) for index = (caar w) for old = (gethash index pivots) do
        (unless old
          (setf (gethash index pivots) eqn)
          (push eqn (conditions-on-calls-equations system))
          (return))
        (let* ((x (response (car eqn) w)) (y (response (car old) (cdr old)))
               (res (response-sum (scale-response x (cdadr old) ledger)
                                  (scale-response y (cdar w) ledger) -1 ledger)))
          (setf eqn (canonical-equation (response-offset-of res) (coefficients res) ledger)))))))

(defun constrain-fiber (system value wanted)
  (cond ((status-p value) (throw 'no-response nil))
        ((integerp wanted) (constrain-response system value wanted))
        ((= (length wanted) (length value))
         (loop for a across value for b across wanted do (constrain-response system a b)))
        (t (throw 'inconsistent t))))

(defun exact-call-target (system n)
  "Return an exact target when the equations have full column rank.
Otherwise keep the equations, including all free directions."
  (let ((pivots (conditions-on-calls-pivots system))
        (ledger (conditions-on-calls-ledger system)))
    (when (= n (hash-table-count pivots))
      (let ((target (make-array n)))
        (loop for k downfrom (1- n) to 0 for eqn = (gethash k pivots) do
          (charge ledger :coefficient)
          (let ((rhs (- (car eqn)
                        (loop for (j . w) in (cddr eqn) do (charge ledger :coefficient)
                              sum (* w (svref target j))))))
            (multiple-value-bind (v r) (truncate rhs (cdadr eqn))
              (unless (zerop r) (throw 'inconsistent t))
              (setf (svref target k) v))))
        target))))

(defun linear-projection (weights column ledger)
  (loop for (i . w) in weights do (charge ledger :project)
        sum (* w (svref column i))))

(defun fits-projection-p (system column ledger)
  (loop for (b . weights) in (conditions-on-calls-equations system) do (charge ledger :project)
        always (= b (linear-projection weights column ledger))))

(defstruct affine-site entry body type)

(defun affine-site-for (name ledger)
  ;; Candidate contexts are made from two-argument schemes with
  ;; a single function formal or from ground, unary operations.
  (let* ((e (gethash name (kernel-library-entries *kernel*)))
         (args (and e (mapcar #'second (entry-params e))))
         (ft (find-if #'fn-type-p args))
         (data (remove-if #'fn-type-p args)))
    (charge ledger :inference)
    (when (and (= 1 (length data)) (forest-data-p (car data))
               (if ft (and (= 2 (length args)) (eq (third ft) :int)
                           (every #'forest-data-p (second ft))) t))
      (let ((tm (checked-body e ledger)))
        (when tm (make-affine-site :entry e :body tm :type ft))))))

(defun affine-args (site value frame)
  (loop for (name type) in (entry-params (affine-site-entry site))
        collect (cons name (if (fn-type-p type) frame value))))

(defun affine-apply (site value frame)
  (when (status-p value) (throw 'no-response nil))
  (if site
      (let ((*spent* 0) (*fuel* 1000000))
        (unwind-protect
             (response-eval (affine-site-body site) (affine-args site value frame) frame)
          (charge (call-frame-ledger frame) :response-vm *spent*)))
      value))

(defun affine-relation (outer inner-column frame target)
  (let* ((ledger (call-frame-ledger frame)) (system (conditions-on-calls ledger)))
    (loop for x across inner-column for y across target
          do (constrain-fiber system (affine-apply outer x frame) y))
    (values system (exact-call-target system (hash-table-count (call-frame-classes frame))))))

(defun affine-operation (site data &optional function)
  (if site
      (apply #'app (entry-name (affine-site-entry site))
             (loop for (name type) in (entry-params (affine-site-entry site))
                   collect (if (fn-type-p type) function data)))
      data))


;;; The finite family T ; H(f,_) ; R. All three named operations come
;;; from the current model. T and R may also be identity. No names,
;;; selectors, reducers or higher-order templates are supplied here.

(defstruct inquiry terms classes binders)
(defstruct affine-job first inner posts frame input formal inquiry)
(defstruct affine-context root ledger method pending (size 5) (sites 0) (tried 0) (checks 0)
           (refutations 0) (unsupported 0) (exact 0) (relations 0) (freedoms 0) (columns 0))

(defun site-from (site)
  (second (find-if-not #'fn-type-p (entry-params (affine-site-entry site)) :key #'second)))

(defun site-to (site)
  (entry-returns (affine-site-entry site)))

(defun unary-sites (sites from to ledger)
  (let ((hits (loop for s in sites do (charge ledger :inference)
                    when (and (equal (site-from s) from) (equal (site-to s) to)) collect s)))
    (if (equal from to) (cons nil hits) hits)))

(defun affine-agenda (ctx names leaf)
  (let* ((ledger (affine-context-ledger ctx))
         (sites (remove nil (mapcar (lambda (n) (affine-site-for n ledger)) names)))
         (ground (remove-if #'affine-site-type sites))
         (higher (stable-sort (remove-if-not #'affine-site-type sites) #'<
                              :key (lambda (s) (length (second (affine-site-type s))))))
         (from (term-type (car leaf))) (to (problem-type (affine-context-root ctx))))
    (loop for h in higher for posts = (unary-sites ground (site-to h) to ledger)
          when posts append
            (loop for pre in (unary-sites ground from (site-from h) ledger)
                  do (incf (affine-context-sites ctx) (length posts)) (charge ledger :inference (length posts))
                  collect (make-affine-job :first pre :inner h :posts posts)))))

(defun concrete-column (site leaf ledger)
  (if (null site) (cdr leaf)
      (let* ((tm (affine-operation site (car leaf))) (col (cdr leaf))
             (nm (term-head (car leaf))))
        (map 'simple-vector
             (lambda (x)
               (multiple-value-bind (v work) (run-term tm (list (cons nm x)) :fuel 1000000)
                 (charge ledger :pre (max 1 work))
                 (when (status-p v) (throw 'no-response nil))
                 v))
             col))))

(defun open-affine-job (job leaf ledger)
  (let* ((frame (make-call-frame :ledger ledger))
         (column (concrete-column (affine-job-first job) leaf ledger))
         (h (affine-job-inner job))
         (formal (map 'simple-vector (lambda (x) (affine-apply h x frame)) column)))
    (unless (and (call-frame-arguments frame) (values-only-p formal)) (throw 'no-response nil))
    (setf (affine-job-frame job) frame (affine-job-formal job) formal
          (affine-job-input job) (affine-operation (affine-job-first job) (car leaf)))))

(defun body-inquiry (ctx job)
  (let* ((ledger (affine-context-ledger ctx))
         (types (second (affine-site-type (affine-job-inner job))))
         (args (fresh-binders types 0 *reserved-inputs*))
         (rows (reverse (call-frame-arguments (affine-job-frame job))))
         (n (length rows))
         (bank (make-bank (make-space n) *grammar*)))
    (charge ledger :inference (* n (length args)))
    (loop for v in args for j from 0
          do (add-leaf bank v (map 'simple-vector (lambda (r) (nth j r)) rows)))
    (loop for (tp . vals) in *constants* do
      (dolist (c vals) (add-constant bank (constant-entry-value c) tp)))
    (dolist (b '(nil t)) (add-constant bank b :bool))
    (unless (eq :done (enumerate bank (affine-context-size ctx) ledger
                                (remaining-work ledger most-positive-fixnum)))
      (charge ledger :inference (1+ (remaining-work ledger most-positive-fixnum)))
      (throw 'no-response nil))
    (let ((classes
            (loop for c across (bank-all bank) do (charge ledger :inference)
                  when (and (eq (cls-type c) :int)
                            (progn (charge ledger :inference n) (values-only-p (cls-col c))))
                    collect c)))
      (incf (affine-context-columns ctx) (length classes))
      (make-inquiry :terms bank :classes classes :binders args))))

(defun affine-program (job outer body)
  (let ((f (lam (inquiry-binders (affine-job-inquiry job)) body)))
    (affine-operation outer (affine-operation (affine-job-inner job) (affine-job-input job) f))))

(defun try-affine-body (ctx job outer body alternatives)
  (let ((p (affine-context-root ctx)) (term (affine-program job outer body)))
    (incf (affine-context-checks ctx))
    (charge (affine-context-ledger ctx) :attempt)
    (and (satisfies-p p term)
         (offer p term :alternatives (max 1 (* (affine-context-sites ctx) alternatives))))))

(defun response-leaves (ctx job outer system exact &optional upper)
  (let* ((ledger (affine-context-ledger ctx))
         (iq (or (affine-job-inquiry job) (setf (affine-job-inquiry job) (body-inquiry ctx job))))
         (classes (inquiry-classes iq)) (n (length classes))
         (method (affine-context-method ctx)))
    (loop for c in classes for col = (cls-col c)
          do (incf (affine-context-tried ctx)) (charge ledger :consider)
          thereis
          (and (cond ((member method '(:execute :replay)) t)
                     (exact (loop for v across col for y across exact do (charge ledger :project) always (= v y)))
                     (t (fits-projection-p system col ledger)))
               (try-affine-body ctx job outer (cls-term c) (or upper n))))))

(declaim (ftype function response-refinement))

(defun response-fit (ctx job outer system exact)
  (if (member (affine-context-method ctx) '(:execute :replay :project))
      (response-leaves ctx job outer system exact)
      (response-refinement ctx job outer system exact)))

(defun affine-test-post (ctx job outer)
  (let* ((frame (affine-job-frame job)) (target (problem-target (affine-context-root ctx)))
         (count (hash-table-count (call-frame-classes frame))))
    (if (eq :execute (affine-context-method ctx))
        (response-fit ctx job outer nil nil)
        (let ((result
                (catch 'inconsistent
                  (multiple-value-bind (system exact)
                      (affine-relation outer (affine-job-formal job) frame target)
                    (if exact (incf (affine-context-exact ctx))
                        (progn (incf (affine-context-relations ctx))
                               (incf (affine-context-freedoms ctx)
                                     (- count (hash-table-count (conditions-on-calls-pivots system))))))
                    (if (response-fit ctx job outer system exact) :found :miss)))))
          (when (eq t result) (incf (affine-context-refutations ctx)))
          (eq :found result)))))

(defun try-pending-joins (ctx)
  (let ((queue (nreverse (affine-context-pending ctx))))
    (setf (affine-context-pending ctx) nil)
    (some #'funcall queue)))

(defun affine-search (ctx names)
  (let* ((p (affine-context-root ctx)) (leaf (first (problem-leaves p)))
         (ledger (affine-context-ledger ctx)))
    (unless (and (= 1 (length (problem-leaves p))) (eq :var (term-kind (car leaf)))
                 (member (problem-type p) '(:int (:seq :int)) :test #'equal))
      (return-from affine-search nil))
    (loop for (job . rest) on (affine-agenda ctx names leaf) do
      (when (catch 'no-response (open-affine-job job leaf ledger) t)
        (dolist (post (affine-job-posts job))
          (let ((state (catch 'no-response (if (affine-test-post ctx job post) :found :miss))))
            (unless state (incf (affine-context-unsupported ctx)))
            (when (eq state :found) (return-from affine-search t)))))
      (unless (and rest (eq (affine-job-inner job) (affine-job-inner (car rest))))
        (when (try-pending-joins ctx) (return t))))))

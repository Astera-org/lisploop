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

(defun integer-observation-p (type)
  ;; Concrete lengths and tuple positions are constraints as well.
  (case (type-kind type)
    (:int t)
    (:seq (integer-observation-p (second type)))
    (:tuple (some #'integer-observation-p (cdr type)))))

(defun constrain-fiber (system value wanted)
  (charge (conditions-on-calls-ledger system) :coefficient)
  (cond ((status-p value) (throw 'no-response nil))
        ((integerp wanted) (constrain-response system value wanted))
        ((simple-vector-p wanted)
         (unless (= (length wanted) (length value)) (throw 'inconsistent t))
         (loop for a across value for b across wanted do (constrain-fiber system a b)))
        ((consp wanted)
         (loop for a in value for b in wanted do (constrain-fiber system a b)))
        ((not (eq value wanted)) (throw 'inconsistent t))))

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

(defun projected-column-p (eqns column ledger)
  (loop for (b . weights) in eqns do (charge ledger :project)
        always (= b (linear-projection weights column ledger))))

(defun fits-projection-p (system column ledger)
  (projected-column-p (conditions-on-calls-equations system) column ledger))

;;; The grammar is R(H(f, x, ...)), with the option to transform
;;; one data input. Only visible definitions supply H, R or a transform.
;;; There are no built-in selectors, reducers or prepared templates.

(defstruct affine-site entry body type slots)
(defstruct affine-job inner arguments posts frame formal inquiry alignment)
(defstruct inquiry
  "One finite body language, indexed by distinct typed argument tuples.
EMPTY contains only complete misses against this language. ATTEMPTS holds
the outcome of a single bounded ordinary search per determined target."
  terms classes binders index guards allowance
  (empty (make-hash-table :test 'equalp))
  (attempts (make-hash-table :test 'equalp)))
(defstruct affine-context root ledger (sites 0) (checks 0) (columns (make-hash-table :test 'eq))
  (bodies (make-hash-table :test 'equal)))

(defun affine-site-for (name ledger)
  ;; Ground operations must be unary. A higher-order operation must
  ;; have a single function parameter with an integer result.
  (let* ((e (gethash name (kernel-library-entries *kernel*)))
         (params (and e (entry-params e)))
         (ft (second (find-if #'fn-type-p params :key #'second)))
         (data (remove-if #'fn-type-p params :key #'second)))
    (charge ledger :inference (1+ (length params)))
    (when (and data (every (lambda (item) (forest-data-p (second item))) data)
               (forest-data-p (entry-returns e))
               (if ft (and (eq (third ft) :int) (every #'forest-data-p (second ft))
                           (= 1 (- (length params) (length data))))
                   (null (rest data))))
      (let ((tm (checked-body e ledger)))
        (when tm
          (make-affine-site :entry e :body tm :type ft
                            :slots (loop for (id tp) in data collect (var id tp))))))))

(defun affine-arguments (site data function)
  ;; The function formal can occur anywhere. DATA follows the order
  ;; of the remaining typed parameters, both for values and for terms.
  (loop for (id type) in (entry-params (affine-site-entry site))
        collect (if (fn-type-p type) function (pop data))))

(defun affine-apply (site data frame)
  (when (some #'status-p data) (throw 'no-response nil))
  (if site
      (let* ((*spent* 0) (*fuel* 1000000)
             (names (mapcar #'first (entry-params (affine-site-entry site))))
             (env (pairlis names (affine-arguments site data frame))))
        (unwind-protect
             (response-eval (affine-site-body site) env frame)
          (charge (call-frame-ledger frame) :response-vm *spent*)))
      (first data)))

(defun affine-operation (site data &optional function)
  (if site
      (apply #'app (entry-name (affine-site-entry site)) (affine-arguments site data function))
      (first data)))

(defun consumer-sites (ground from to ledger)
  (let ((hits (loop for s in ground do (charge ledger :inference)
                    when (and (equal from (term-type (car (affine-site-slots s))))
                              (equal to (entry-returns (affine-site-entry s)))) collect s)))
    (if (equal from to) (cons nil hits) hits)))

(defun affine-bindings (ctx h ground)
  "Use the same bounded injections as direct higher-order placement.
All data positions are distinct. A precomposition changes at most one."
  (let* ((p (affine-context-root ctx)) (ledger (affine-context-ledger ctx))
         (params (affine-site-slots h)) (vars (mapcar #'car (problem-leaves p))))
    (charge ledger :placement (1+ (* (length params) (length vars))))
    (let ((direct (injective-place-bindings params vars))
          (names (mapcar (lambda (s) (entry-name (affine-site-entry s))) ground)))
      (mapcar (lambda (bindings) (mapcar #'cdr bindings))
              (transformed-bindings p direct names ledger)))))

(defun affine-agenda (ctx names)
  ;; Establish the price of the site before using any output label.
  (let* ((ledger (affine-context-ledger ctx))
         (sites (remove nil (mapcar (lambda (n) (affine-site-for n ledger)) names)))
         (ground (remove-if #'affine-site-type sites))
         (higher (stable-sort (remove-if-not #'affine-site-type sites) #'<
                              :key (lambda (s) (length (second (affine-site-type s))))))
         (to (problem-type (affine-context-root ctx))))
    (loop for h in higher
          for posts = (consumer-sites ground (entry-returns (affine-site-entry h)) to ledger)
          when posts append
            (loop for args in (affine-bindings ctx h ground)
                  do (incf (affine-context-sites ctx) (length posts)) (charge ledger :inference (length posts))
                  collect (make-affine-job :arguments args :inner h :posts posts)))))

(defun observation-column (ctx tm)
  ;; Shared by all placements at this root. A failed operation cannot
  ;; supply data to a strict call on every row.
  (let* ((ledger (affine-context-ledger ctx)) (table (affine-context-columns ctx)))
    (charge ledger :placement)
    (multiple-value-bind (old hit) (gethash tm table)
      (if hit old
          (let* ((p (affine-context-root ctx))
                 (col (eval-on-space tm (problem-space p)
                                     (loop for (v . c) in (problem-leaves p) collect (cons (term-head v) c))
                                     ledger)))
            (setf (gethash tm table) (and col (values-only-p col) col)))))))

(defun open-affine-job (ctx job)
  (let* ((ledger (affine-context-ledger ctx))
         (frame (make-call-frame :ledger ledger))
         (columns (loop for tm in (affine-job-arguments job)
                        collect (or (observation-column ctx tm) (throw 'no-response nil))))
         (h (affine-job-inner job)))
    (charge ledger :placement (* (length columns) (length (first columns))))
    (let ((formal (apply #'map 'simple-vector (lambda (&rest xs) (affine-apply h xs frame)) columns)))
      (unless (and (call-frame-arguments frame) (values-only-p formal)) (throw 'no-response nil))
      (setf (affine-job-frame job) frame (affine-job-formal job) formal))))

(defun useful-guards (bank ledger)
  (loop for c across (bank-all bank) do (charge ledger :join)
        when (and (eq :bool (cls-type c))
                  (progn (charge ledger :join (* 2 (length (cls-col c))))
                         (values-only-p (cls-col c)))
                  (non-constant-col-p (cls-col c)))
          collect c))

(defun body-inquiry (ctx job)
  (let* ((ledger (affine-context-ledger ctx))
         (types (second (affine-site-type (affine-job-inner job))))
         (args (fresh-binders types 0 *reserved-inputs*))
         (rows (reverse (call-frame-arguments (affine-job-frame job))))
         (n (length rows))
         ;; The sublanguage is independent of the chosen library site.
         (*library* nil)
         (bank (make-bank (make-space n) *grammar*)))
    (charge ledger :inference (* n (length args)))
    (loop for v in args for j from 0
          do (add-leaf bank v (map 'simple-vector (lambda (r) (nth j r)) rows)))
    (loop for (tp . vals) in *constants* when (forest-data-p tp) do
      (dolist (c vals) (add-constant bank (constant-entry-value c) tp)))
    (dolist (b '(nil t)) (add-constant bank b :bool))
    (unless (eq :done (raw-enumerate bank (min *max-size* 5) ledger
                                (remaining-work ledger most-positive-fixnum)))
      (charge ledger :inference (1+ (remaining-work ledger most-positive-fixnum)))
      (throw 'no-response nil))
    (incf (search-classes *search*) (bank-size bank))
    (let ((classes
            (loop for c across (bank-all bank) do (charge ledger :inference)
                  when (and (eq (cls-type c) :int)
                            (progn (charge ledger :inference n) (values-only-p (cls-col c))))
                    collect c)))
      (make-inquiry :terms bank :classes classes :binders args))))

;;; A completed body language depends on the parameter types and the
;;; set of arguments, not their order of discovery. This index belongs
;;; to a single invocation of one root route, with fixed syntax, price
;;; settings, binders and limits. Failed or interrupted builds never
;;; enter it. Include every call, even one whose coefficient cancels.
(defun frame-alignment (frame index ledger)
  "Map coordinates in FRAME to coordinates of INDEX. Each was formed by
numbering distinct concrete calls, so equal size and inclusion suffice."
  (let* ((args (call-frame-arguments frame))
         (n (length args))
         (map (make-array n)))
    (when (= n (hash-table-count index))
      (loop for xs in args for i downfrom (1- n) do
        (charge ledger :frame)
        (setf (svref map i) (or (gethash xs index) (return-from frame-alignment nil))))
      map)))

(defun indexed-inquiry (ctx job)
  (let* ((ledger (affine-context-ledger ctx)) (frame (affine-job-frame job))
         (args (call-frame-arguments frame))
         (types (second (affine-site-type (affine-job-inner job))))
         (key (list types (length args)
                    (loop for xs in args do (charge ledger :frame) sum (cell-hash xs))))
         (table (affine-context-bodies ctx)))
    (loop for iq in (gethash key table)
          for order = (frame-alignment frame (inquiry-index iq) ledger)
          when order do
            (charge ledger :frame-hit)
            (unless (loop for i from 0 for k across order always (= i k))
              (charge ledger :permuted)
              (setf (affine-job-alignment job) order))
            (return-from indexed-inquiry iq))
    (let* ((start (ledger-total ledger)) (iq (body-inquiry ctx job)))
      ;; All calls to ordinary search share one construction's worth
      ;; of credit. It comes out of this route's existing allowance.
      (setf (inquiry-allowance iq) (- (ledger-total ledger) start)
            (inquiry-index iq) (call-frame-classes frame)
            (inquiry-guards iq) (useful-guards (inquiry-terms iq) ledger))
      (push iq (gethash key table))
      iq)))

(defun align-constraint (order eqns exact ledger)
  ;; Solve in the original coordinates. Transport only the membership
  ;; test into the shared bank. The original pivots remain untouched.
  (if (not order) (values eqns exact)
      (values
       (loop for (b . w) in eqns
             collect (cons b (loop for (i . c) in w do (charge ledger :frame)
                                    collect (cons (svref order i) c))))
       (when exact
         (let ((y (make-array (length order))))
           (loop for k across order for v across exact do
             (charge ledger :frame)
             (setf (svref y k) v))
           y)))))

(defun affine-program (job outer body)
  (let* ((f (lam (inquiry-binders (affine-job-inquiry job)) body))
         (first (affine-operation (affine-job-inner job) (affine-job-arguments job) f)))
    (affine-operation outer (list first))))

(defun observation-place (ctx job term pieces alternatives)
  ;; Count a site, a two-bit constructor (id, +, -, if), and the
  ;; actual argument expressions in that constructor's typed context.
  ;; The site determines the binders. No external task label is needed.
  ;; Retain the finite search count too, always using the higher price.
  (let* ((n (affine-context-sites ctx))
         (bits (if (eq *use-linear-pullbacks* :full)
                   (name-bits (affine-context-root ctx) term)
                   ;; The ordinary solver can introduce IF, TUPLE and
                   ;; GATHER even though they are not enumerated names.
                   (let* ((*library* nil) (*witness-ops* nil)
                          (*names-in-scope* (scope-names))
                          (vars (inquiry-binders (affine-job-inquiry job))))
                     (+ (index-width n) 2 (loop for x in pieces sum (term-bits x vars)))))))
    (max (* n alternatives) (ash 1 (ceiling bits)))))

(defun try-affine-body (ctx job outer body alternatives &optional (pieces (list body)))
  (let ((p (affine-context-root ctx)) (term (affine-program job outer body)))
    (incf (affine-context-checks ctx))
    (charge (affine-context-ledger ctx) :attempt)
    (and (satisfies-p p term)
         (let ((*names-in-scope* (scope-names)))
           (offer p term :strict t :place (observation-place ctx job term pieces alternatives))))))

(defun response-leaves (ctx job outer eqns exact alternatives)
  (let ((ledger (affine-context-ledger ctx)))
    (loop for c in (inquiry-classes (affine-job-inquiry job)) for col = (cls-col c)
          do (charge ledger :consider)
          thereis
          (and (if exact (loop for v across col for y across exact do (charge ledger :project) always (= v y))
                   (projected-column-p eqns col ledger))
               (try-affine-body ctx job outer (cls-term c) alternatives)))))

;;; A fixed partition induces two linear images. Columns agreeing in
;;; either image are interchangeable only on that side, for this
;;; partition and this consumer. Query exact complements on the other
;;; side. Keep the ordinary bank unchanged.

(defun masked-value (sign guard x y)
  (if sign (+ x (* sign y)) (if guard x y)))

(defun fits-pair-p (left right sign guard equations ledger)
  (loop for (b . weights) in equations do (charge ledger :join)
        always (= b (loop for (i . w) in weights do (charge ledger :join)
                          sum (* w (masked-value sign (and guard (svref guard i))
                                             (svref left i) (svref right i)))))))

(defun joined-body (left right sign guard)
  (let ((x (cls-term left)) (y (cls-term right)))
    (cond (guard (app 'if (cls-term guard) x y))
          ((minusp sign) (app '- x y))
          (t (app '+ x y)))))

(defun select-contribution (weights col guard side ledger)
  (loop for (i . w) in weights do (charge ledger :join)
        when (or (null guard) (eq (svref guard i) side)) sum (* w (svref col i))))

(defun pair-prefix (left right equations sign mask ledger callback)
  "One row is an index. An equal key is not a complete proof."
  (when (and left right)
    (let ((table (make-hash-table)) (weights (cdar equations)))
      (dolist (a (reverse left))
        (charge ledger :join)
        (push a (gethash (select-contribution weights (cls-col a) mask t ledger) table)))
      (dolist (b right)
        (let* ((v (select-contribution weights (cls-col b) mask nil ledger))
               (need (- (caar equations) (* (or sign 1) v))))
          (charge ledger :join)
          (dolist (a (gethash need table))
            (charge ledger :candidate)
            (when (and (fits-pair-p (cls-col a) (cls-col b) sign mask (cdr equations) ledger)
                       (funcall callback a b))
              (return-from pair-prefix t))))))))

(defun guard-subsystems (equations mask ledger)
  (let (a b coupled)
    (dolist (eqn equations)
      (let ((yes nil) (no nil))
        (loop for (i . w) in (cdr eqn) do
          (charge ledger :join)
          (if (svref mask i) (setf yes t) (setf no t))
          (when (and yes no) (return)))
        (cond ((and yes no) (push eqn coupled)) (yes (push eqn a)) (t (push eqn b)))))
    (values (nreverse a) (nreverse b) (nreverse coupled))))

(defun constrain-branch (classes eqns ledger)
  (if (not eqns) classes
      (loop for c in classes for column = (cls-col c)
            do (charge ledger :join)
            when (loop for (b . weights) in eqns always (= b (linear-projection weights column ledger)))
              collect c)))

(defun exact-branch (classes target mask side ledger)
  (loop for c in classes do (charge ledger :join)
        when (loop for x across (cls-col c) for y across target for b across mask
                   do (charge ledger :join)
                   always (or (not (eq b side)) (= x y)))
          collect c))

(defun independent-arms (left right ledger callback)
  (and left right
       (loop for b in right thereis
         (loop for a in left do (charge ledger :candidate) thereis (funcall callback a b)))))

(defun separated-pairs (classes equations exact guard ledger callback)
  (let ((mask (cls-col guard)))
    (if exact
        (let ((left (exact-branch classes exact mask t ledger)))
          (and left (independent-arms left (exact-branch classes exact mask nil ledger) ledger callback)))
        (multiple-value-bind (a b rest) (guard-subsystems equations mask ledger)
          (let* ((left (constrain-branch classes a ledger))
                 (right (and left (constrain-branch classes b ledger))))
            (if rest (pair-prefix left right rest nil mask ledger callback)
                (independent-arms left right ledger callback)))))))

(defun pair-plans (ctx job outer eqns exact guards alternatives)
  (let* ((ledger (affine-context-ledger ctx)) (classes (inquiry-classes (affine-job-inquiry job))))
    (flet ((try-pairs (sign guard)
             (flet ((accept (a b)
                      (let ((terms (list (cls-term a) (cls-term b))))
                        (try-affine-body ctx job outer (joined-body a b sign guard) alternatives
                                         (if guard (cons (cls-term guard) terms) terms)))))
               (if guard (separated-pairs classes eqns exact guard ledger #'accept)
                   (pair-prefix classes classes eqns sign nil ledger #'accept)))))
      (or (and (member '+ *grammar*) (try-pairs 1 nil))
          (and (member '- *grammar*) (try-pairs -1 nil))
          (some (lambda (g) (try-pairs nil g)) guards)))))

(defun attempt-refinement (ctx job outer eqns exact)
  (let* ((iq (affine-job-inquiry job)) (n (length (inquiry-classes iq)))
         (guards (inquiry-guards iq))
         (alternatives (+ n (* (+ 2 (length guards)) n n))))
    (or (response-leaves ctx job outer eqns exact alternatives)
        (pair-plans ctx job outer eqns exact guards alternatives))))

(defun match-refinement (ctx job outer eqns exact)
  ;; An empty intersection with this *specific* finite table is
  ;; independent of the parent. Failure to publish a match is not.
  (let* ((ledger (affine-context-ledger ctx)) (iq (affine-job-inquiry job))
         (empty (inquiry-empty iq)) (key (or exact eqns))
         (before (affine-context-checks ctx)))
    (charge ledger :frame (if exact (length exact) (loop for e in eqns sum (length e))))
    (cond ((gethash key empty) (charge ledger :empty-hit) nil)
          ((attempt-refinement ctx job outer eqns exact))
          (t (when (= before (affine-context-checks ctx))
               (setf (gethash key empty) t))
             nil))))

;;; A determined call table is also an ordinary synthesis question.
;;; The function can see just its own arguments, not any parent inputs.
;;; Give each distinct target one attempt. Its incumbent may be tried by
;;; another caller. A miss is merely spent time in this route.
(defun call-subproblem (iq target ledger)
  (let* ((bank (inquiry-terms iq))
         (args (inquiry-binders iq))
         (leaves (loop for arg in args for (name . col) in (bank-leaves bank)
                       do (assert (eq (term-head arg) name)) collect (cons arg col)))
         (budget (remaining-work ledger (inquiry-allowance iq)))
         (*library* nil) (*scope-policy* nil) (*witness-ops* nil) (*witness-basis* nil)
         (*names-in-scope* (scope-names)) (*vocabulary* nil) (*use-wake* nil)
         (*solvers* nil) (*law-solvers* nil) (*use-laws* nil) (*function-laws* nil)
         (*use-problem-memo* nil) (*use-route-policy* nil) (*use-scope-order* nil)
         (*use-linear-pullbacks* nil) (*use-clique-cuts* nil) (*use-dual-charts* nil)
         (*record* nil) (*stepping* nil) (*use-scope-guards* nil) (*refinement-fits* nil)
         ;; Discard interrupted cursors and their callbacks, even for
         ;; another target on exactly the same space. Keep the bill.
         (parent *search*)
         (*search* (make-search-state :ledger ledger :alternates (make-hash-table :test 'eq)))
         (before (ledger-total ledger))
         (hole (hole '?argument :int)))
    (when (plusp budget)
      (unwind-protect
           (with-work-limit (ledger budget nil)
             (charge ledger :subproblem)
             (let ((p (make-problem :label "call table" :space (bank-space bank)
                                    :leaves leaves :depth (length args) :projected t
                                    :hole hole :type :int :target target)))
               (when (bounded-root-pass p (remaining-work ledger budget))
                 (charge ledger :sub-body)
                 (cons (problem-solution p) (place p)))))
        (decf (inquiry-allowance iq) (- (ledger-total ledger) before))
        (incf (search-classes parent) (search-classes *search*))))))

(defun try-call-question (ctx job outer exact)
  (let* ((iq (affine-job-inquiry job)) (ledger (affine-context-ledger ctx))
         (attempts (inquiry-attempts iq)))
    (charge ledger :frame (length exact))
    (multiple-value-bind (fit known) (gethash exact attempts)
      (unless known
        (setf fit (call-subproblem iq exact ledger) (gethash exact attempts) fit))
      (when fit
        (charge ledger :sub-replay)
        (try-affine-body ctx job outer (car fit) (cdr fit))))))

(defun response-refinement (ctx job outer system exact)
  ;; A constant result allows any body. Require at least one constraint.
  (let ((eqns (conditions-on-calls-equations system)))
    (when eqns
      (unless (affine-job-inquiry job)
        (setf (affine-job-inquiry job) (indexed-inquiry ctx job)))
      (multiple-value-bind (rows target)
          (align-constraint (affine-job-alignment job) eqns exact (affine-context-ledger ctx))
        (or (match-refinement ctx job outer rows target)
            (and target (gethash target (inquiry-empty (affine-job-inquiry job)))
                 (try-call-question ctx job outer target)))))))

(defun affine-test-post (ctx job outer)
  (let* ((frame (affine-job-frame job)) (target (problem-target (affine-context-root ctx)))
         (system (conditions-on-calls (affine-context-ledger ctx))))
    ;; Distinguish unsupported syntax, mathematical inconsistency and
    ;; a candidate accepted for ordinary confirmation. None may veto
    ;; another site or the ordinary grammar.
    (eq :found
        (catch 'no-response
          (catch 'inconsistent
            (loop for x across (affine-job-formal job) for y across target
                  do (constrain-fiber system (affine-apply outer (list x) frame) y))
            (let ((exact (exact-call-target system (hash-table-count (call-frame-classes frame)))))
              (when (response-refinement ctx job outer system exact) :found)))))))

(defun affine-search (ctx names)
  (let ((table (affine-context-columns ctx)))
    (loop for (tm . col) in (problem-leaves (affine-context-root ctx))
          do (setf (gethash tm table) col)))
  (loop for job in (affine-agenda ctx names)
        thereis (and (catch 'no-response (open-affine-job ctx job) t)
                     (loop for site in (affine-job-posts job) thereis (affine-test-post ctx job site)))))

(defvar *linear-meter* nil "Optional list of local work, typed sites and parent replays.")

(defun observation-route (p)
  (make-route
   :name :observation :bound (constantly 3)
   :cost (lambda () (* (problem-n p) (+ (length *library*) (length *witness-ops*))))
   :step (lambda (budget)
           (let* ((ledger (search-ledger *search*))
                  (before (ledger-total ledger))
                  (ctx (make-affine-context :root p :ledger ledger)))
             (with-work-limit (ledger (floor budget 4) nil)
               (let* ((*library* (remove-duplicates (append *witness-ops* *library*) :from-end t))
                      (names (loop for n in (active-library) do (charge ledger :inference)
                                   unless (omit-from-bank-p p p n) collect n)))
                 (affine-search ctx names)))
             (when *linear-meter*
               (incf (car *linear-meter*) (- (ledger-total ledger) before))
               (incf (second *linear-meter*) (affine-context-sites ctx))
               (incf (third *linear-meter*) (affine-context-checks ctx)))
             :exhausted))))

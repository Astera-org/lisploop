(in-package #:lisploop2)

;;; What must an unknown body return? See the reflective-search
;;; protocol. This is a necessary-condition interpreter. On a
;;; successful execution each token below denotes ONE value. Different
;;; tokens need not be different. No token enters a concrete program,
;;; a VM column, or the search grammar.

(defstruct (answer-symbol (:constructor make-answer-symbol (id))) id)
(defstruct answer-world ledger columns (serial 0)
  (bodies (make-hash-table :test 'eq))
  (sites (make-hash-table :test 'equalp)) calls
  (selections (make-hash-table :test 'eq))
  (values (make-hash-table :test 'eq)))

(defun blank-answer (world &optional relation)
  (charge (answer-world-ledger world) :symbol)
  (let ((v (make-answer-symbol (incf (answer-world-serial world)))))
    (when relation (setf (gethash v (answer-world-selections world)) relation))
    v))

(defun known-data-p (x ledger)
  (charge ledger :known)
  (cond ((answer-symbol-p x) nil)
        ((simple-vector-p x) (every (lambda (v) (known-data-p v ledger)) x))
        ((consp x) (every (lambda (v) (known-data-p v ledger)) x))
        (t (or (integerp x) (eq x t) (null x)))))

(defun charge-key (x ledger)
  ;; A hash key can include captured arrays. Charge their traversal
  ;; even when the same vector was encountered on an earlier call.
  (charge ledger :key)
  (when (or (simple-vector-p x) (consp x))
    (map nil (lambda (v) (charge-key v ledger)) x)))

(defun answer-call (tm env world)
  ;; A slot reads ONLY its grammar inputs. A lexical parameter of
  ;; another closure or a row id is not an observable. Include all
  ;; captures allowed by the grammar, even on a repeated application.
  (let* ((columns (answer-world-columns world))
         (slot (or (position tm columns :key #'first) (throw 'no-analysis :scope)))
         (terms (second (nth slot columns)))
         (args (map 'simple-vector
                    (lambda (v)
                      (if (eq (term-kind v) :const) (term-head v)
                          (let ((hit (assoc (term-head v) env)))
                            (unless hit (throw 'no-analysis :scope))
                            (cdr hit))))
                    terms))
         (key (cons slot args)) (table (answer-world-sites world)))
    (charge-key args (answer-world-ledger world))
    (or (gethash key table)
        (let ((token (blank-answer world)))
          (push (cons key token) (answer-world-calls world))
          (setf (gethash key table) token)))))

(defun checked-answer (value)
  (cond ((fuel-out-p value) (throw 'no-analysis :fuel))
        ((status-p value) (throw 'no-analysis :fault))
        (t value)))

(defun answer-where (n fn world)
  ;; A Boolean token must never reach a Lisp truth test.
  (cond ((answer-symbol-p n) (blank-answer world))
        ((minusp n) (throw 'no-analysis :fault))
        (t
         (charge (answer-world-ledger world) :membership n)
         (let ((flags (make-array n)))
           (dotimes (i n)
             (setf (svref flags i) (checked-answer (apply-fn fn i))))
           (if (some #'answer-symbol-p flags)
               (blank-answer world (list :positions flags))
               (coerce (loop for v across flags for i from 0 when v collect i) 'simple-vector))))))

(defun answer-gather (xs idx world)
  (let ((shape (gethash idx (answer-world-selections world))))
    (if (and (simple-vector-p xs) (eq (first shape) :positions)
             (= (length xs) (length (second shape))))
        (blank-answer world (list :gather (second shape) xs))
        (blank-answer world))))

(defun answer-primitive (op args world)
  ;; SCAN, FOLD, CALL and TABULATE are the actual VM combinators.
  ;; They may copy, pass on or store unknown data. Operators which
  ;; inspect data are called only with concrete arguments.
  (let ((ledger (answer-world-ledger world)) (name (op-name op)))
    (case name
      (where (answer-where (first args) (second args) world))
      (t
       (if (case name
             ((call tuple) t)
             ((scan fold) (simple-vector-p (third args)))
             (tabulate (integerp (first args)))
             (length (simple-vector-p (first args)))
             ((left right) (consp (first args)))
             (at (and (simple-vector-p (first args)) (integerp (second args))))
             (gather (and (simple-vector-p (first args)) (simple-vector-p (second args))
                          (known-data-p (second args) ledger)))
             (t (known-data-p args ledger)))
           (checked-answer (apply (op-fn op) args))
           (if (eq name 'gather)
               (answer-gather (first args) (second args) world)
               (blank-answer world)))))))

(declaim (ftype function answer-eval))

(defun answer-definition (op args world depth)
  (let* ((def (op-def op)) (cache (answer-world-bodies world))
         (entry (gethash (op-name op) (kernel-library-entries *kernel*)))
         (body (or (gethash def cache)
                   (when (and entry (eq def (entry-definition entry)))
                     ;; Permit composed calls in the syntactic check,
                     ;; then check each executable before interpreting it.
                     (let ((*response-primitives* (append (remove-if-not #'opdef-library (opdef-requires def))
                                                          *response-primitives*)))
                       (setf (gethash def cache) (checked-body entry (answer-world-ledger world))))))))
    (unless (and body (not (member (op-name op) '(if try)))) (throw 'no-analysis :definition))
    (answer-eval body (pairlis (mapcar #'first (entry-params entry)) args) world depth)))

(defun answer-eval (tm env world &optional (depth 0))
  (charge (answer-world-ledger world) :interpret)
  (when (> depth 128) (throw 'no-analysis :depth))
  (let ((next (1+ depth)))
    (flet ((step-in (v) (answer-eval v env world next)))
      (ecase (term-kind tm)
        (:var (let ((hit (assoc (term-head tm) env)))
                (unless hit (throw 'no-analysis :scope))
                (cdr hit)))
        (:const (term-head tm))
        (:hole (answer-call tm env world))
        (:lam
         (let ((vars (mapcar #'term-head (term-head tm))))
           (make-fnval :abstract (length vars)
                       (lambda (&rest args)
                         (charge (answer-world-ledger world) :bind (length vars))
                         (answer-eval (term-body tm) (pairlis vars args env) world next)))))
        (:app
         (let* ((op (term-head tm)) (def (op-def op)) (parts (term-args tm)))
           (cond ((member def *response-primitives*)
                  (case (op-name op)
                    ;; An unknown branch or a handler may hide any
                    ;; number of failed calls. Infer nothing inside it.
                    (try (blank-answer world))
                    (if (let ((choice (step-in (first parts))))
                          (cond ((answer-symbol-p choice) (blank-answer world))
                                (choice (step-in (second parts)))
                                (t (step-in (third parts))))))
                    (t (answer-primitive op (mapcar #'step-in parts) world))))
                 ((opdef-library def) (answer-definition op (mapcar #'step-in parts) world next))
                 (t (throw 'no-analysis :definition)))))))))

(declaim (ftype function require-answer))

(defun require-positions (flags wanted world)
  (let ((ledger (answer-world-ledger world)))
    (unless (and (simple-vector-p wanted) (position-output-p wanted (length flags) ledger))
      (throw 'no-analysis :conflict))
    (loop with j = 0 for flag across flags for i from 0
          for take = (and (< j (length wanted)) (= (svref wanted j) i))
          do (require-answer flag take world) (when take (incf j)))))

(defun require-subsequence (xs flags wanted world)
  ;; Do not confuse a possible embedding with a necessary one.
  ;; A block of equal flags must move as a unit. Force its answer
  ;; if there are too many copies for all of them to be omitted or
  ;; too many for all to be retained. Leave other choices open.
  (let ((ledger (answer-world-ledger world)) (i 0) (groups (make-hash-table :test 'equalp))
        (before (make-hash-table :test 'equalp)) (after (make-hash-table :test 'equalp)))
    (when (and (simple-vector-p wanted) (known-data-p xs ledger))
      ;; The first pass can itself prove impossibility. Pay for
      ;; building the counts and checking order before that exit.
      (charge ledger :membership (* 2 (length xs)))
      (loop for x across xs for flag across flags do
        (incf (gethash x before 0))
        (incf (gethash (cons x flag) groups 0))
        (when (and (< i (length wanted)) (cell= x (svref wanted i))) (incf i)))
      (unless (= i (length wanted)) (throw 'no-analysis :conflict))
      (charge ledger :membership (+ (* 2 (length xs)) (length wanted)))
      (loop for x across wanted do (incf (gethash x after 0)))
      (loop for x across xs for flag across flags for count = (gethash x after 0)
            for group = (gethash (cons x flag) groups)
            do (when (> group count) (require-answer flag nil world))
               (when (> group (- (gethash x before) count)) (require-answer flag t world))))))

(defun require-answer (expr wanted world)
  (charge (answer-world-ledger world) :constrain)
  (cond ((answer-symbol-p expr)
         (let ((values (answer-world-values world)))
           (multiple-value-bind (old present) (gethash expr values)
             (when (and present (not (cell= old wanted))) (throw 'no-analysis :conflict))
             (unless present
               (setf (gethash expr values) wanted)
               (destructuring-bind (&optional kind flags xs) (gethash expr (answer-world-selections world))
                 (case kind
                   (:positions (require-positions flags wanted world))
                   (:gather (require-subsequence xs flags wanted world))))))))
        ((simple-vector-p expr)
         (unless (and (simple-vector-p wanted) (= (length expr) (length wanted)))
           (throw 'no-analysis :conflict))
         (loop for term across expr for v across wanted do (require-answer term v world)))
        ((consp expr)
         (unless (and (consp wanted) (= (length expr) (length wanted)))
           (throw 'no-analysis :conflict))
         (loop for term in expr for v in wanted do (require-answer term v world)))
        ((not (cell= expr wanted)) (throw 'no-analysis :conflict))))

(defun read-answer (value ledger facts)
  ;; A later call may take a previous result as an argument. Replace
  ;; it only when that result was itself required by the output.
  (charge ledger :resolve)
  (flet ((read-next (x) (read-answer x ledger facts)))
    (cond ((answer-symbol-p value)
           (if (hash-table-p facts)
               (multiple-value-bind (known present) (gethash value facts)
                 (unless present (throw 'incomplete nil))
                 known)
               (loop for (symbol . reply) in facts do
                 (charge ledger :resolve)
                 (when (eq symbol value) (return reply))
                 finally (error "Undefined question in call slice"))))
          ((simple-vector-p value) (map 'simple-vector #'read-next value))
          ((consp value) (mapcar #'read-next value))
          (t value))))

(defun forced-answers (world)
  ;; Distinct token arguments can denote the same concrete input.
  ;; Merge again after resolving them. NIL is a possible Boolean reply.
  (let ((table (make-hash-table :test 'equalp)) (ledger (answer-world-ledger world)) (out nil))
    (loop for ((i . args) . token) in (reverse (answer-world-calls world)) do
      (multiple-value-bind (value present) (gethash token (answer-world-values world))
        (when present
          (let ((inputs (catch 'incomplete (read-answer args ledger (answer-world-values world)))))
            (when inputs
              (let ((key (cons i inputs)))
                (charge-key inputs ledger)
                (multiple-value-bind (old found) (gethash key table)
                  (cond (found (unless (cell= old value) (throw 'no-analysis :conflict)))
                        (t (setf (gethash key table) value)
                           (push (cons key value) out))))))))))
    (values :complete (nreverse out))))

;;; A known result at a still-unknown input. A request contains
;;; only data and symbols from this placement. Each step gives
;;; (slot . input tuple) and its result symbol. The steps form a
;;; topological ordering, even when two calls share an input.
(defvar *dependent-meter* nil)

(defun dependent-request (world)
  (let ((ledger (answer-world-ledger world)) (table (answer-world-values world))
        (needed (make-hash-table :test 'eq)) start steps)
    ;; Calls are recorded in reverse execution order. Find the earliest
    ;; required output, then take its backward slice. The ordinary
    ;; observation pass already handled any directly forced inputs.
    (loop for earlier on (answer-world-calls world) do
      (charge ledger :slice)
      (when (nth-value 1 (gethash (cdar earlier) table)) (setf start earlier)))
    (when (cdr start)
      (labels ((need (x)
                 (charge ledger :slice)
                 (cond ((answer-symbol-p x) (setf (gethash x needed) t))
                       ((or (consp x) (simple-vector-p x)) (map nil #'need x)))))
        (need (cdar start))
        (loop for site in start while (plusp (hash-table-count needed)) do
          (charge ledger :slice)
          (when (remhash (cdr site) needed)
            (push site steps)
            (need (cdar site)))))
      ;; Some symbols represent opaque computations. Without a
      ;; defining call there is no question for the grammar to answer.
      (when (zerop (hash-table-count needed))
        (cons (gethash (cdar start) table) steps)))))

(defun response-query (columns key required ledger)
  (let ((terms (second (nth (car key) columns))))
    (charge ledger :prefix (+ 3 (length terms)))
    (make-demand-query :values key :required required
                       :leaves (loop for leaf in terms for x across (cdr key) collect (cons leaf (vector x))))))

(defstruct answer-tail wanted steps facts key token)

(defun resolve-request (request path columns ledger)
  ;; An unresolved edge carries a substitution, shared immutably
  ;; by the children. Only a child knows its answer. Two tokens
  ;; can name the same concrete key, so still consult this path.
  (let* ((edge (answer-tail-p request))
         (wanted (if edge (answer-tail-wanted request) (car request)))
         (steps (if edge (answer-tail-steps request) (cdr request)))
         facts)
    (when edge
      (charge ledger :condition 2)
      (unless (and path (cell= (answer-tail-key request) (caar path))
                   (not (status-p (cdar path))))
        (return-from resolve-request :open))
      (setf facts (acons (answer-tail-token request) (cdar path) (answer-tail-facts request))))
    (loop for (site . more) on steps
          for key = (cons (caar site) (read-answer (cdar site) ledger facts)) do
            (charge ledger :condition (+ 1 (length path)))
            (let ((reply (assoc key path :test #'cell=)))
              (cond ((null reply)
                     (when more (charge ledger :condition))
                     (return (values (if more :split :required)
                                     (response-query columns key (unless more (list wanted)) ledger)
                                     (when more (make-answer-tail :wanted wanted :steps more
                                                                  :facts facts :key key :token (cdr site))))))
                    ((status-p (cdr reply)) (return :open))
                    (more (push (cons (cdr site) (cdr reply)) facts))
                    ((cell= (cdr reply) wanted) (return :satisfied))
                    (t (return :conflict)))))))

(defun advance-request (frame mark path)
  (let* ((ledger (demand-frame-ledger frame)) (before (ledger-total ledger))
         (request (demand-test-request mark)))
    (multiple-value-bind (status query tail)
        (with-work-limit (ledger (floor (remaining-work ledger 800000) 8) :limited)
          (resolve-request request path (demand-frame-columns frame) ledger))
      (let ((cost (- (ledger-total ledger) before)))
        (when *answer-meter* (charge *answer-meter* :paid cost))
        (when *dependent-meter*
          (charge *dependent-meter* :paid cost)
          (charge *dependent-meter* status)))
      ;; Publish only the completed question. After a limit, a fault
      ;; or a satisfied condition, ordinary refinement can proceed.
      (setf (demand-test-request mark) tail)
      (cond (query (setf (demand-test-query mark) query))
            ((eq status :conflict)
             (when (demand-frame-negative frame)
               (setf (negative-search-rejected (demand-frame-negative frame)) t))
             (setf (demand-test-closed mark) t))))))

(defun unused-answer-root (frame)
  (let* ((tests (demand-frame-tests frame)) (target (cdar tests)))
    (unless (or (cdr tests) (demand-test-query target) (demand-test-closed target)
                (demand-test-request target) (demand-test-next target))
      target)))

(defun infer-answers (pattern frame &optional dependent)
  (let* ((p (demand-frame-problem frame)) (context (problem-requirement p))
         (args (term-args context)) (rhs (second args))
         (world (make-answer-world :ledger (demand-frame-ledger frame)
                                   :columns (demand-frame-columns frame))))
    (unless (and (eq (observed-primitive context) '=) (eq pattern (first args))
                 (eq (term-kind rhs) :var) (forest-data-p (term-type pattern)))
      (return-from infer-answers :scope))
    (catch 'no-analysis
      (dolist (row (requirement-rows p))
        (let* ((*spent* 0) (*fuel* +demand-fuel+) (target (assoc (term-head rhs) row)))
          (unless (and target (value-of-type-p (cdr target) (term-type pattern)))
            (throw 'no-analysis :scope))
          (require-answer (answer-eval pattern row world) (cdr target) world)))
      (multiple-value-bind (status facts) (forced-answers world)
        (if (and dependent (null facts))
            (let* ((bill (answer-world-ledger world)) (start (ledger-total bill)))
              (when *dependent-meter* (charge *dependent-meter* :considered))
              (unwind-protect (values status facts (dependent-request world))
                (when *dependent-meter* (charge *dependent-meter* :planning (- (ledger-total bill) start)))))
            (values status facts))))))

(defun enter-answers (frame answers)
  ;; Build the whole prefix off to the side. Publish once after all
  ;; charges. Never splice a prefix onto a recovered decision tree.
  (let* ((ledger (demand-frame-ledger frame)) (target (unused-answer-root frame))
         (root (make-demand-test)) (next root))
    (unless target (return-from enter-answers nil))
    (loop for (key . wanted) in answers
          do (setf (demand-test-query next)
                   (response-query (demand-frame-columns frame) key (list wanted) ledger)
                   next (follow-answer next wanted ledger)))
    (setf (demand-test-query target) (demand-test-query root)
          (demand-test-next target) (demand-test-next root))
    t))

(defun check-call-observations (pattern frame)
  ;; Setup competes inside the existing quarter. Give an interrupted
  ;; proof no effect on the surviving search.
  (let* ((ledger (demand-frame-ledger frame)) (before (ledger-total ledger))
         (limit (floor (remaining-work ledger 800000) 8))
         (n 0) (passed 0)
         (result
           (with-work-limit (ledger limit :limited)
             (multiple-value-bind (status answers request)
                 (infer-answers pattern frame (and (eq *required-answers* :dependent)
                                                   (unused-answer-root frame)))
               (when request
                 (when *dependent-meter* (charge *dependent-meter* :started))
                 (setf (demand-test-request (unused-answer-root frame)) request))
               (setf n (length answers))
               (when (and answers (not (eq *required-answers* :reject)))
                 (let ((prefix (ecase *required-answers*
                                 ((:first :dependent) (list (first answers)))
                                 (:all answers))))
                   (when (enter-answers frame prefix) (setf passed (length prefix)))))
               status))))
    (when *answer-meter*
      (charge *answer-meter* result)
      (charge *answer-meter* :answers n)
      (charge *answer-meter* :entered passed)
      (charge *answer-meter* :paid (- (ledger-total ledger) before)))
    (when (eq result :conflict) (throw 'forest-limit :disproved))))

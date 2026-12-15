(in-package #:lisploop2)

;;; Learn a regular tree grammar from previous solutions. See "A grammar
;;; after a failed composition search" in docs/v2_reflective_search/protocol.md.
;;; A transition in the derivation graph is a license to try an expression.
;;; It is never an equation. All choices use the existing composition
;;; budget and the existing VM and evidence checks.

(defstruct (program-grammar (:constructor %program-grammar (sources partition share &optional prepared)))
  (sources nil :read-only t) (partition nil :read-only t) (share nil :read-only t)
  (prepared nil :read-only t))

(defun program-grammar (programs &key (partition :types) (share 1/8))
  "Use only the syntax of these programs. A :SLOTS grammar remembers
the parent operation and argument index, a :TYPES grammar forgets both.
SHARE caps additional work as a fraction of the witness allowance."
  (check-type partition (member :slots :types))
  (check-type share (rational (0) 1))
  (%program-grammar (copy-list programs) partition share))

(defun agenda-grammar (a ledger &rest options)
  ;; Retrieve the bodies. No operation in the archive is thereby brought
  ;; into scope. Permissions are checked again when specializing.
  (let ((seen (make-hash-table)) programs)
    (dolist (pair (agenda-solutions a))
      (charge ledger :solutions)
      (let ((name (cdr pair)))
        (unless (gethash name seen)
          (setf (gethash name seen) t)
          (let ((body (library-entry-ast name)))
            (when body
              (charge ledger :solutions (max 1 (ceiling (term-size body))))
              (push body programs))))))
    (apply #'program-grammar programs options)))

;;; Record both enabled and disabled operator occurrences. A newly
;;; available operation could change a previously compiled language.
(defstruct grammar-record (seen (make-hash-table)) checks)

(defstruct grammar-access
  names ops (proofs (make-hash-table)) observations)

(defun production-visible-p (access op ledger)
  (let ((name (op-name op)) (d (op-def op)) (proofs (grammar-access-proofs access)))
    (and (member name (grammar-access-names access)) (current-definition-p d)
         (or (member d *response-primitives*)
             (and (opdef-library d) (not (replay-entry-name-p name))
                  (member name (grammar-access-ops access))
                  (or (gethash d proofs)
                      (setf (gethash d proofs)
                            (and (in-scope-p d)
                                 (or (observable-call-p op) (callback-proof-p d ledger))))))))))

(defun production-allowed-p (access op ledger)
  (let ((result (not (null (production-visible-p access op ledger))))
        (history (grammar-access-observations access)))
    (when history
      (charge ledger :receipt)
      ;; Preserve traversal order. An invalid permission can end a
      ;; check early, so even the receipt price must not depend on a hash.
      (unless (gethash op (grammar-record-seen history))
        (setf (gethash op (grammar-record-seen history)) t)
        (push (list* op result (price (op-name op))) (grammar-record-checks history))))
    result))

(defun usable-production-p (tm access ledger)
  ;; A transitive dependency may be licensed inside a definition
  ;; and still be unavailable as a separate edge. Check each occurrence.
  (labels ((walk (term terminal)
             (charge ledger :syntax)
             (and (forest-input-p (term-type term))
                  (case (term-kind term)
                    (:var t)
                    (:const (value-of-type-p (term-head term) (term-type term)))
                    (:lam (walk (term-body term) t))
                    (:app
                     (let* ((op (term-head term)) (name (op-name op)) (cost (price name)))
                       (and (production-allowed-p access op ledger)
                            (or terminal
                                (and (forest-data-p (op-res op)) (plusp (op-arity op))
                                     (or (op-strict op) (member name '(if try)))
                                     (plusp cost) (= cost (round cost))))
                            (loop for x in (term-args term) always (walk x terminal)))))))))
    (walk tm nil)))

(defun specialize-inputs (program params ledger accept)
  ;; A free variable has one binding throughout its original expression.
  ;; Two free variables may coincide. A whole lambda will be a terminal
  ;; referring to its lexical captures, never to a new bound variable.
  (labels ((walk (todo prefix)
             (charge ledger :mapping)
             (if todo
                 (dolist (p params)
                   (charge ledger :mapping)
                   (when (equal (term-type (first todo)) (term-type p))
                     (walk (rest todo) (acons (first todo) p prefix))))
                 (progn
                   (charge ledger :substitute (max 1 (ceiling (term-size program))))
                   ;; Reserve the entire new interface. A closure independent
                   ;; of U must have the same label whether U maps to V0 or
                   ;; V1 elsewhere in its source.
                   (funcall accept (rename-variables program 0 (mapcar #'term-head params) prefix))))))
    (walk (term-variables program) nil)))

(defun observed-grammar (model params type ops graph bound &optional history)
  ;; One state per key. An outgoing choice is a terminal or an
  ;; operation with one successor state per argument. The key ensures
  ;; that a given operation has the same successors in every occurrence
  ;; at this state. Sharing a state is exactly the proposed recombination.
  (let* ((ledger (forest-ledger graph)) (keys (make-hash-table :test 'equal))
         (seen (make-hash-table :test 'equal)) (rules (make-hash-table :test 'equal))
         (access (make-grammar-access :names (scope-names) :ops ops :observations history)) leaves states)
    (labels ((node (key)
               (charge ledger :state)
               (or (gethash key keys)
                   (let ((v (make-derivations :cost (1+ bound))))
                     (push (cons key v) states)
                     (setf (gethash key keys) v))))
             (address (child op i)
               (ecase (program-grammar-partition model)
                 (:slots (list op i))
                 (:types (term-type child))))
             (walk (tm key)
               (let* ((q (node key)) (ticket (cons q tm)))
                 (charge ledger :source)
                 (unless (gethash ticket seen)
                   (setf (gethash ticket seen) t)
                   (let* ((edge
                            (if (eq :app (term-kind tm))
                                (let ((op (term-head tm)))
                                  (cons op (loop for child in (term-args tm) for i from 0
                                                 collect (walk child (address child op i)))))
                                tm))
                          (pair (cons q (if (term-p edge) edge (car edge)))))
                     (unless (gethash pair rules)
                       (setf (gethash pair rules) t)
                       (when (term-p edge)
                         (unless (gethash edge seen)
                           (push edge leaves)
                           (setf (gethash edge seen) t)))
                       (forest-link graph q edge))))
                 q)))
      (let ((root (node :root)))
        (dolist (term (program-grammar-sources model))
          (charge ledger :source)
          (when (and (equal type (term-type term))
                     (usable-production-p term access ledger))
            (specialize-inputs term params ledger (lambda (x) (walk x :root)))))
        (least-production states ledger)
        (values root (nreverse leaves))))))

(defvar *production-meter* nil)

;;; PREPARE-GRAMMAR retains the syntax of a regular grammar. No
;;; targets, costs of solving past problems, environments or partitions
;;; on problem rows belong to a release.
(defstruct prepared-grammar params root terminals links observations bound owner)

(defun prepare-grammar (model ledger)
  "Prepare the interfaces of previously solved terms under the active
witness dictionary. The model being prepared remains unchanged."
  (let* ((table (make-hash-table :test 'equal))
         (bound (witness-size-limit))
         (*witness-ops* (policy-scope (scope-policy-witnesses *scope-policy*)))
         (*witness-basis* (policy-basis *scope-policy*))
         (*library* *witness-ops*) (*use-scope-guards* nil))
    (dolist (source (program-grammar-sources model))
      (charge ledger :interface (max 1 (ceiling (term-size source))))
      (let* ((params (term-variables source)) (type (term-type source))
             (key (cons type (mapcar #'term-type params))))
        (unless (nth-value 1 (gethash key table))
          (setf (gethash key table) nil)
          (let* ((p (%make-problem :type type :leaves (mapcar #'list params)))
                 (ops (witness-operators p)) (graph (make-forest :ledger ledger))
                 (history (make-grammar-record)))
            ;; A partial graph must never escape a limit.
            (catch 'forest-limit
              (multiple-value-bind (root leaves)
                  (observed-grammar model params type ops graph bound history)
                (setf (gethash key table)
                      (make-prepared-grammar
                       :params params :owner (kernel-opdefs *kernel*) :bound bound
                       :root root :terminals leaves :links (forest-links graph)
                       :observations (nreverse (grammar-record-checks history))))))))))
    (%program-grammar (program-grammar-sources model) (program-grammar-partition model)
                      (program-grammar-share model) table)))

(defun still-visible-p (prepared ops bound ledger)
  ;; Recheck even negative permissions against this task. This includes
  ;; changes to guards, dependencies, replay roles and compiled bodies.
  (and prepared (eq (kernel-opdefs *kernel*) (prepared-grammar-owner prepared))
       (= bound (prepared-grammar-bound prepared))
       (<= (prepared-grammar-links prepared) *forest-limit*)
       (loop with access = (make-grammar-access :names (scope-names) :ops ops)
             for (op enabled . cost) in (prepared-grammar-observations prepared)
             do (charge ledger :receipt)
             always (and (= (price (op-name op)) cost)
                         (eq (not (null (production-visible-p access op ledger))) enabled)))))

(defun grammar-at (model params type ops graph bound)
  (let ((table (program-grammar-prepared model)) (ledger (forest-ledger graph)))
    (when table
      (charge ledger :interface (1+ (length params)))
      (let ((found (gethash (cons type (mapcar #'term-type params)) table)))
        (when (still-visible-p found ops bound ledger)
          (setf (forest-links graph) (prepared-grammar-links found))
          (when *production-meter* (charge *production-meter* :shared))
          (return-from grammar-at
            (values (prepared-grammar-root found) (prepared-grammar-terminals found)
                    (prepared-grammar-params found))))))
    (observed-grammar model params type ops graph bound)))

(defun production-choices (root program ledger)
  ;; A prefix description independent of the target values. Knowing
  ;; the state, specify one outgoing edge, then encode its children
  ;; in order. Singleton choices cost zero bits. Count even unused
  ;; alternatives and expensive edges. A closure label includes its
  ;; entire body. No number of programs merged at a row goes for free.
  (let* ((edges (derivations-edges root))
         (arity (length edges))
         (branch (eq (term-kind program) :app))
         (head (if branch (term-head program) program)))
    (charge ledger :description (1+ arity))
    (let ((edge (find head edges :key (lambda (x) (if (term-p x) x (car x))))))
      (assert edge)
      (if branch
          (loop with price = arity
                for child in (cdr edge) for term in (term-args program)
                do (setf price (* price (production-choices child term ledger)))
                finally (return price))
          arity))))

(defun interpret-terminals (leaves env ledger)
  (loop for leaf in leaves do (charge ledger :terminal)
        collect (cons leaf (vector (ecase (term-kind leaf)
                                     (:var (cdr (assoc (term-head leaf) env)))
                                     (:const (term-head leaf))
                                     (:lam (make-closure leaf env)))))))

(defun refine-productions (graph p model ops result bound)
  (let* ((ledger (forest-ledger graph)) (inputs (problem-leaves p))
         (target (problem-target p)) (params (mapcar #'car inputs)) examples)
    (multiple-value-bind (root terminals former)
        (grammar-at model params (problem-type p) ops graph bound)
      (when (> (derivations-cost root) bound) (return-from refine-productions :miss))
      (labels ((observe (r)
                 (charge ledger :observation (1+ (length inputs)))
                 (let* ((env (loop for (nil . col) in inputs for v in (or former params)
                                   collect (cons (term-head v) (svref col r))))
                        (leaves (interpret-terminals terminals env ledger)))
                   (push r (witness-result-rows result))
                   (setf examples (append examples (list (list leaves (svref target r)
                                                                (make-hash-table :test 'equal)))))))
               (refine (size)
                 (loop with node = root for (leaves want memo) in examples do
                   (setf node (split-quotient graph node 0 leaves want size memo
                                             (lambda (q) (cell= want (derivations-value q)))))
                   (unless node (return))
                   finally (return node))))
        (setf (witness-result-starts result) (problem-n p))
        (observe (separating-row p ledger))
        (loop for size from (derivations-cost root) to bound do
          (loop for node = (refine size) while node do
            (charge ledger :decode size)
            (let* ((code (forest-program node))
                   (program (if (and former (not (equal former params)))
                                (progn
                                  (charge ledger :rename (max 1 (ceiling (term-size code))))
                                  (rename-variables code 0 (mapcar #'term-head params)
                                                    (mapcar #'cons former params)))
                                code))
                   (r (witness-mismatch program inputs target ledger)))
              (cond ((null r)
                     ;; The chosen syntax, including every closure, was
                     ;; replayed on all given rows. Account for selecting
                     ;; this language as well as picking its derivation.
                     (let ((choices (production-choices root code ledger)))
                       (setf (witness-result-candidates result) (* 2 choices)
                             (witness-result-program result) program))
                     (return-from refine-productions :fit))
                    ((member r (witness-result-rows result)) (throw 'forest-limit :unverified))
                    (t (observe r))))))
        :miss))))

(defun production-allowance (model cells)
  (floor (* cells (program-grammar-share model))))

(defun continue-witness (p ops ledger previous allowance)
  ;; Only a completed miss of an independent root grammar can have
  ;; a continuation. Share the same limit even when the first search
  ;; ran over several scheduler steps. No results survive interruption.
  (let ((model (and *scope-policy* (scope-policy-witness-only *scope-policy*)
                    (scope-policy-productions *scope-policy*))))
    (when (and model (null (problem-parent p)) (eq (witness-result-status previous) :miss)
               *use-packed-witnesses* *refine-witnesses* (forest-data-p (problem-type p)))
      (let* ((budget (min (- allowance (witness-result-work previous))
                          (production-allowance model allowance)
                          (or *production-reserve* allowance)))
             (start (ledger-total ledger)) (result (make-witness-result))
             (graph (make-forest :ledger ledger :retain-faults t)))
        (when (plusp budget)
          (setf (witness-result-status result)
                (catch 'forest-limit
                  (with-work-limit (ledger budget :cutoff)
                    (refine-productions graph p model ops result (witness-size-limit))))
                (witness-result-work result) (- (ledger-total ledger) start)
                (witness-result-rows result) (nreverse (witness-result-rows result))
                (witness-result-classes result) (forest-classes graph)
                (witness-result-collisions result) (forest-merges graph))
          (when *production-reserve*
            (decf *production-reserve* (witness-result-work result)))
          (incf (search-classes *search*) (forest-classes graph))
          (let ((event (report-witness result ops graph)))
            (nconc event (list :source :productions)))
          (let ((held (offer-witness p result)))
            (when *production-meter*
              (charge *production-meter* (witness-result-status result))
              (charge *production-meter* :paid (witness-result-work result))
              (when held (charge *production-meter* :offered)))
            held))))))

;;; Pricing and releasing syntax on the discovery agenda.
(defun compile-solution-history (a count ledger)
  ;; Solutions are prepended. Later additions cannot change a released
  ;; grammar before the new proposal is priced, even across restarts.
  (let* ((saved (copy-agenda a)) (history (agenda-solutions a))
         (*library* (deployed-names a)) (*scope-policy* (deployed-policy a)))
    (charge ledger :history (length history))
    (assert (and (agenda-composed a) (<= 1 count (length history))))
    (setf (agenda-solutions saved) (last history count))
    (prepare-grammar (agenda-grammar saved ledger) ledger)))

(defun propose-productions (shop ledger)
  "Compare the current prefix of the checked solution history to the
deployed policy. Also let the incumbent lose to disabling this route."
  (let* ((a (workshop-state shop)) (count (length (agenda-solutions a)))
         (old (agenda-grammar-through a)))
    (unless (and *learn-productions* (plusp count) (agenda-composed a))
      (return-from propose-productions (list :status :inactive)))
    (let ((before (current-model-price shop ledger)) withdrawal)
      (flet ((price (model)
               (let ((*scope-policy* (deployed-policy a model)))
                 (price-model shop ledger))))
        (when old
          (let* ((without (price nil)) (retire (adopt-model-p shop before without)))
            (setf withdrawal (model-comparison shop before without :mode :withdraw :through old))
            (when (or retire (= old count))
              (when retire
                (setf (agenda-grammar-through a) nil (workshop-productions shop) nil))
              (return-from propose-productions withdrawal))))
        (let* ((start (ledger-total ledger))
               (model (compile-solution-history a count ledger))
               (generation (- (ledger-total ledger) start))
               (after (price model)))
          (when (adopt-model-p shop before after)
            (setf (agenda-grammar-through a) count (workshop-productions shop) model))
          (model-comparison shop before after :mode :fit :through count
                            :generation generation :withdrawal withdrawal))))))


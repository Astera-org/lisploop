(in-package #:lisploop2)

;;; A Boolean context can read a proposed expression on arguments
;;; determined by its previous answers. Keep failed executions as a
;;; decision tree. Each terminal failure is a conjunction of equalities
;;; that also refutes any other expression with those observations.
;;; The grammar starts with one state per type and NO sampled column.
;;; See "Can a single failure rule out pairs of programs?" and
;;; "The value can move even if the rule examines it" in
;;; docs/v2_reflective_search.md for the proof and its limits.

(defstruct demand-test query next closed request)
(defstruct negative-search tests inputs rows grammar prices graph fuel (through 0) rejected)
(defstruct demand-trial program bindings witness cost status (tested 0) (rows 0) (observed 0)
  (new 0) (closed 0) (revisits 0) (skipped 0) (work 0) (level 0))
(defstruct demand-frame problem inputs columns ledger graph trial retain tests grammar select review history survivors continuation negative step-test)
(defstruct demand-query values leaves claim required (memo (make-hash-table :test 'equal)))

(defun production-cost (edge)
  (if (term-p edge) 1
      (+ (round (price (op-name (car edge)))) (loop for q in (cdr edge) sum (derivations-cost q)))))

(defun least-production (states ledger)
  ;; Every cycle consumes room, so unfolding under any bound is finite.
  (loop with changed = t while changed do
    (setf changed nil)
    (loop for (nil . q) in states do
      (dolist (edge (reverse (derivations-edges q)))
        (charge ledger :production)
        (let ((cost (production-cost edge)))
          (when (< cost (derivations-cost q))
            (setf (derivations-cost q) cost (derivations-best q) edge changed t)))))))

(defun observable-definition-p (d)
  ;; Allow the original pure primitives and compiled entries whose
  ;; transitive dependencies consist of those same kinds of operations.
  (or (member d *uniform-primitives*)
      (and (opdef-library d) (opdef-instance-p d)
           ;; The evaluator treats both names as special forms.
           (not (member (opdef-name d) '(if try))))))

(defun observable-call-p (op)
  (let ((def (op-def op)))
    (and (in-scope-p def) (observable-definition-p def)
         (every #'observable-definition-p (opdef-requires def)))))

(defun ground-production-p (op)
  (let ((cost (price (op-name op))))
    (and (or (op-strict op) (member (op-name op) '(if try)))
         (plusp (op-arity op))
         (plusp cost) (= cost (round cost))
         (forest-data-p (op-res op)) (every #'forest-data-p (op-args op))
         (observable-call-p op))))

;;; An entry can contain CALLs of one or more function arguments.
;;; Check each current compiled closure, including transitive calls.
;;; All observations are on data. No test of closure identity or
;;; foreign operation is available in this first-order fragment.
(defun callback-body-p (tm ledger)
  (charge ledger :scope)
  (case (term-kind tm)
    (:var (forest-input-p (term-type tm)))
    (:const (forest-data-p (term-type tm)))
    (:lam (and (forest-input-p (term-type tm)) (callback-body-p (term-body tm) ledger)))
    (:app (and (forest-data-p (term-type tm))
               (every (lambda (x) (callback-body-p x ledger)) (term-args tm))))))

(defun callback-proof-p (def ledger)
  ;; TERM-DEFINITIONS records the transitive set when compiling.
  ;; The extra names are local to this proof. A successful check
  ;; requires every one to pass the original instance test as well.
  (let* ((all (cons def (opdef-requires def)))
         (entries (remove-if-not #'opdef-library all)))
    (charge ledger :scope (length all))
    (let ((*response-primitives* (append entries *response-primitives*)))
      (and (every (lambda (d) (member d *response-primitives*)) all)
           (loop for d in entries for name = (opdef-name d)
                 for e = (gethash name (kernel-library-entries *kernel*)) always
             (and e (eq d (entry-definition e)) (not (member name '(if try)))
                  (forest-data-p (opdef-res d)) (every #'forest-input-p (opdef-args d))
                  (let ((body (checked-body e ledger)))
                    (and body (callback-body-p body ledger)))))))))

(defun callback-definition-p (op ledger)
  (and (opdef-library (op-def op)) (some #'fn-type-p (op-args op))
       (callback-proof-p (op-def op) ledger)))

(defun demand-context-p (tm slots ledger)
  ;; The context may branch, catch faults or bind a function. No test
  ;; may observe closure identity or compare or export a function.
  (charge ledger :scope)
  (case (term-kind tm)
    (:hole (member tm slots))
    (:lam (and (every (lambda (v) (forest-data-p (term-type v))) (term-head tm))
               (demand-context-p (term-body tm) slots ledger)))
    (:app (let ((op (term-head tm)))
            (and (forest-data-p (term-type tm))
                 ;; The VM can also apply a literal lambda whose body
                 ;; we check here. A callback from a row is opaque.
                 (if (eq (op-name op) 'call)
                     (and (member (op-def op) *response-primitives*)
                          (in-scope-p (op-def op))
                          (eq (term-kind (first (term-args tm))) :lam))
                     (or (and (observable-call-p op)
                              (or (member (op-def op) *uniform-primitives*)
                                  (every #'forest-data-p (op-args op))))
                         (callback-definition-p op ledger)))
                 (or (not (eq (op-name op) '=)) (forest-data-p (first (op-args op))))
                 (every (lambda (arg) (demand-context-p arg slots ledger)) (term-args tm)))))
    (t (forest-data-p (term-type tm)))))

;;; When the demonstrations permit it, prefer programs selecting a
;;; result from their inputs. A type marks where that value must come
;;; from. A guard can inspect the inputs at their original types.
(defun selected-inputs (op want actual ledger)
  ;; WANT contains at least one :OPAQUE. Erasing that mark throughout
  ;; an operator must give exactly the chosen concrete instance.
  (let ((def (op-def op)))
    (charge ledger :signature)
    (cond ((member def *uniform-primitives*)
           (let ((out (match-type (opdef-res def) want nil))
                 (in (match-type (opdef-args def) (op-args op) nil)))
             (unless (or (eq out :fail) (eq in :fail))
               (let ((args (substitute-type (opdef-args def) (append out in))))
                 (when (equal (subst actual :opaque args) (op-args op)) args)))))
          ((opdef-library def)
           (multiple-value-bind (proof kind proved) (uniform-proof (op-name op) ledger)
             (when (and (eq proved op) (member kind '(:read :move))
                        (equal (term-type proof) want)
                        (equal (op-args op) (list (seq-of actual))))
               '((:seq :opaque))))))))

(defun select-grammar (forest leaves ops actual node sources)
  ;; Only visit specializations reachable from the selected result.
  ;; Ordinary types use precisely the same nodes as before.
  (let ((seen nil) (stack nil) (ledger (forest-ledger forest)))
    (flet ((lookup (want)
             (let ((base (subst actual :opaque want)))
               (unless (or (equal base want) (member want seen :test #'equal))
                 (push want seen)
                 (push (cons want base) stack))
               (funcall node want))))
      (let ((root (lookup :opaque)))
        (loop while stack do
          (destructuring-bind (want . base) (pop stack)
            (charge ledger :select (+ (length leaves) (length ops)))
            (dolist (x leaves)
              (when (and (eq :var (term-kind x)) (equal (term-type x) base)
                         (or (eq sources t) (member x sources)))
                (forest-link forest (lookup want) x)))
            (dolist (op ops)
              (when (equal (op-res op) base)
                (let ((args (selected-inputs op want actual ledger)))
                  (when args
                    (forest-link forest (lookup want) (cons op (mapcar #'lookup args)))))))))
        root))))

(defun value-supplied-p (target value leaf type ledger)
  (charge ledger :origin)
  (unless (status-p leaf)
    (cond ((equal target type) (cell= value leaf))
          ((seq-type-p type)
           (loop for x across leaf thereis (value-supplied-p target value x (second type) ledger)))
          ((eq (type-kind type) :tuple)
           (loop for x in leaf for tp in (cdr type)
                 thereis (value-supplied-p target value x tp ledger))))))

(defun demand-grammar (forest leaves names type bound &optional ordinary select)
  (let* ((ledger (forest-ledger forest)) states
         (types (remove-duplicates (cons type (mapcar #'term-type leaves)) :test #'equal))
         ;; One node per edge is a lower bound on all admitted prices.
         (ops (if ordinary names (op-instances names types :bound bound :ledger ledger))))
    (charge ledger :grammar (+ (length leaves) (length names) (length ops)))
    (unless (and (every #'forest-data-p types)
                 (every (lambda (x) (and (member (term-kind x) '(:const :var))
                                          (= (term-size x) 1)
                                          (or (eq (term-kind x) :var)
                                              (value-of-type-p (term-head x) (term-type x))))) leaves)
                 (every #'ground-production-p ops))
      (throw 'forest-limit :unsupported))
    (flet ((node (tp)
             (or (cdr (assoc tp states :test #'equal))
                 (cdar (push (cons tp (make-derivations :cost (1+ bound))) states)))))
      (dolist (x leaves) (forest-link forest (node (term-type x)) x))
      (dolist (op ops)
        (forest-link forest (node (op-res op)) (cons op (mapcar #'node (op-args op)))))
      (let ((root (if select (select-grammar forest leaves ops type #'node select) (node type))))
        (least-production states ledger)
        root))))

(defun check-open-branch (claim child path ledger)
  (when (and claim (not (demand-test-closed child)) (not (demand-test-query child))
             (refutes-obligation-p claim path ledger))
    (setf (demand-test-closed child) t)))

(defun demand-call (context bindings frame)
  ;; The same hole may be called at different environments. Two
  ;; different holes may be called at identical environments.
  (let ((trial (demand-frame-trial frame)) (ledger (demand-frame-ledger frame))
        (specs (demand-frame-columns frame)) (rows (requirement-rows (demand-frame-problem frame)))
         past history)
    (labels ((reader (index inputs tm)
               (lambda (env)
                 (let ((args (demand-input inputs env)) (value (ev tm env)))
                   (incf (demand-trial-observed trial))
                   (charge ledger :observe (1+ (length inputs)))
                   (push (cons (cons index args) value) history)
                   value))))
      (let ((handlers (loop for (slot . tm) in bindings for spec in specs for i from 0
                            collect (cons slot (reader i (second spec) tm)))))
        (incf (demand-trial-tested trial))
        (dolist (row rows (values t past))
          (setf history nil)
          (incf (demand-trial-rows trial))
          (when (cdr specs) (charge ledger :bind (length (cdr specs))))
          (multiple-value-bind (value work cut claim)
              (let ((test (demand-frame-step-test frame)) (env (append handlers row)))
                (if (and test (eq context (step-test-context test)))
                    (check-steps test env (lambda () history) ledger row specs)
                    (run-term context env :fuel +demand-fuel+)))
            (charge ledger :check (max work 1))
            (when (or (fuel-out-p value) (find-if #'fuel-out-p history :key #'cdr))
              (throw 'forest-limit :fuel))
            (unless (eq value t)
              (return (values nil (nreverse (if cut (ldiff history cut) history))
                              (or claim (failed-row context row specs ledger)))))
            (when (demand-frame-review frame) (charge ledger :support) (push history past))))))))

(defun follow-answer (test output ledger)
  (let ((nodes (demand-test-next test)))
    (charge ledger :branch (1+ (length nodes)))
    (or (cdr (assoc output nodes :test #'cell=))
        (cdar (push (cons output (make-demand-test :request (demand-test-request test)))
                    (demand-test-next test))))))

(defun record-refutation (path test history frame &optional claim)
  ;; Enter the trace as a single path. If a call repeats an input
  ;; already constrained by the path it cannot split this class.
  (let ((trial (demand-frame-trial frame)) (ledger (demand-frame-ledger frame)) last)
    (loop for (args . value) in history do
      (charge ledger :support (1+ (length path)))
      (let ((old (assoc args path :test #'cell=)))
        (if old
            (assert (cell= value (cdr old)))
            (let* ((inputs (second (nth (car args) (demand-frame-columns frame))))
                   (leaves (loop for leaf in inputs for v across (cdr args) collect (cons leaf (vector v))))
                   (q (make-demand-query :values args :leaves leaves)))
              (charge ledger :index (1+ (length leaves)))
              (incf (demand-trial-new trial))
              (push (cons args value) path)
              (setf last q (demand-test-query test) q test (follow-answer test value ledger))))))
    (when (and last claim) (setf (demand-query-claim last) claim))
    (incf (demand-trial-closed trial))
    (when (demand-frame-negative frame)
      (setf (negative-search-rejected (demand-frame-negative frame)) t))
    (setf (demand-test-closed test) t)))

(defun root-cost (nodes)
  (loop for q in nodes sum (derivations-cost q)))

(defun demand-split (frame nodes mark path level stack)
  ;; A queue element denotes a product, restricted by one shared
  ;; price bound. No queue element or incoming edges need be saved
  ;; for a refuted answer. Do not consume any queued item until the
  ;; split has filled in every survivor, including its minimum cost.
  (let* ((query (demand-test-query mark)) (args (demand-query-values query))
         (i (car args)) (q (nth i nodes))
         (bound (+ (- level (root-cost nodes)) (derivations-cost q)))
         (forest (demand-frame-graph frame)) (ledger (forest-ledger forest))
         (memo (when (demand-frame-retain frame) (demand-query-memo query)))
         added)
    (when (cdr nodes) (charge ledger :project (length nodes)))
    (flet ((keep (part)
             (let* ((answer (derivations-value part)) (child (follow-answer mark answer ledger))
                    (prior (acons args answer path)))
               (when (demand-query-required query)
                 (charge ledger :answer)
                 (unless (cell= answer (first (demand-query-required query)))
                   ;; No concrete replay need fail if the required
                   ;; observations already rule out every completion.
                   (when (demand-frame-negative frame)
                     (setf (negative-search-rejected (demand-frame-negative frame)) t))
                   (setf (demand-test-closed child) t)))
               (check-open-branch (demand-query-claim query) child prior ledger)
               (cond ((demand-test-closed child)
                      (incf (demand-trial-skipped (demand-frame-trial frame)))
                      (when *partition-meter* (charge *partition-meter* :classes))
                      nil)
                     (t
                      (when (cdr nodes) (charge ledger :join (length nodes)))
                      (let ((next (copy-list nodes)))
                        (setf (nth i next) part)
                        (push (list next child prior) added))
                      t)))))
      (split-quotient forest q 0 (demand-query-leaves query) nil bound memo #'keep))
    (nreconc added stack)))

(declaim (ftype function advance-request))

(defun refine-demands (frame level state root context &optional (tail (list (list state root nil))))
  (let* ((specs (demand-frame-columns frame))
         (trial (demand-frame-trial frame)) (ledger (demand-frame-ledger frame))
         (stack tail))
    (loop while stack do
      (destructuring-bind (nodes mark path) (pop stack)
        (charge ledger :refine)
        (when (and (demand-test-request mark) (not (demand-test-query mark))
                   (not (demand-test-closed mark)))
          (advance-request frame mark path))
        (cond ((demand-test-closed mark) (incf (demand-trial-skipped trial)))
              ((demand-test-query mark) (incf (demand-trial-revisits trial)))
              (t
               (charge ledger :decode (root-cost nodes))
               (let ((bindings (loop for spec in specs for q in nodes collect (cons (first spec) (forest-program q)))))
                 (multiple-value-bind (fit history claim) (demand-call context bindings frame)
                   (when fit
                     (setf (demand-frame-history frame) history (demand-frame-survivors frame) nodes)
                     (when (and (demand-frame-review frame)
                                (or (not (eq :callback (problem-label (demand-frame-problem frame))))
                                    (eq *open-calls* :branch)))
                       (setf (demand-frame-continuation frame) stack))
                     (return-from refine-demands bindings))
                   (record-refutation path mark history frame claim)))))
        (when (demand-test-query mark)
          (setf stack (demand-split frame nodes mark path level stack)))))))

(defun confirm-demand (frame context bindings)
  (let* ((p (demand-frame-problem frame))
         (filled (substitute-term context bindings)))
    (dolist (row (requirement-rows p))
      (multiple-value-bind (ok work) (run-term filled row)
        (charge (demand-frame-ledger frame) :verify (max 1 work))
        (when (fuel-out-p ok) (throw 'forest-limit :fuel))
        (unless (eq ok t)
          (report-search-defect "A traced fit failed direct evaluation in ~a." (problem-label p))
          (throw 'forest-limit :unverified))))))

(defun demand-variants (p)
  (or (problem-variants p) (list (cons nil (problem-requirement p)))))

(declaim (ftype function try-demand-level))

;;; A rejected execution constrains a family of programs.
;;; The observed arguments are indexed by slot and
;;; ordered input. The class is empty for the entire old context once
;;; one of its rows fails. Reusing a *whole level* additionally needs
;;; identity of the search language and prices.
;;; The counters are a subset of charged work. Include the last
;;; fractional allowance before a limit exits the containing stage.
(defun refutation-charge (ledger &optional (amount 1))
  (when *refutation-meter*
    (charge *refutation-meter* :overhead (remaining-work ledger amount)))
  (charge ledger :refutation amount))

(defun rejection-key (tests inputs ledger)
  ;; The planner allocates fresh holes. Abstract those, keeping the
  ;; actual operators, constants, free variables and binder names.
  (let ((holes (mapcar #'first inputs)))
    (labels ((key (tm)
               (refutation-charge ledger)
               (ecase (term-kind tm)
                 ((:var :const) tm)
                 (:hole (list :hole (position tm holes) (term-type tm)))
                 (:lam (list :lam (term-head tm) (key (term-body tm))))
                 (:app (cons (term-head tm) (mapcar #'key (term-args tm)))))))
      (cons (loop for (h leaves) in inputs do (refutation-charge ledger (1+ (length leaves)))
                  collect (cons (term-type h) leaves))
            (loop for ((nil . context)) in tests collect (key context))))))

(defun earlier-rows-p (before after ledger)
  ;; Pulled requirements can have different row counts or environments
  ;; even when their parents differ only by an appended demonstration.
  (let ((tail after))
    (loop for row in before do
      (refutation-charge ledger (1+ (length row)))
      (unless (and tail (cell= row (pop tail))) (return nil))
      finally (return t))))

(defun pair-productions (left right ledger enqueue)
  ;; Matching labels alone cannot license changes of arity, prices
  ;; or child languages. Compare child states on the shared worklist.
  (let ((xs (derivations-edges left)) (ys (derivations-edges right)))
    (refutation-charge ledger (+ (length xs) (length ys)))
    (and (= (derivations-cost left) (derivations-cost right))
         (= (length xs) (length ys))
         (loop for x in xs for y in ys always
           (or (eq x y)
               (and (consp x) (consp y) (eq (car x) (car y))
                    (= (length (cdr x)) (length (cdr y)))
                    (progn
                      (refutation-charge ledger (length (cdr x)))
                      (mapc enqueue (cdr x) (cdr y))
                      t)))))))

(defun same-productions-p (a b ledger)
  ;; Compare the reachable cyclic grammars. The leaves and instantiated
  ;; operator objects belong to the same immutable kernel in this solve.
  (unless (= (length a) (length b)) (return-from same-productions-p nil))
  (let ((seen (make-hash-table :test 'eq)) (stack (mapcar #'cons a b)))
    (flet ((schedule (p q) (push (cons p q) stack)))
      (loop while stack for (left . right) = (pop stack)
            for prior = (gethash left seen) do
        (refutation-charge ledger)
        (if prior
            (unless (eq prior right) (return nil))
            (progn
              (setf (gethash left seen) right)
              (unless (pair-productions left right ledger #'schedule) (return nil))))
        finally (return t)))))

(defun drop-graph-memos (roots ledger)
  ;; A test can move without any cached forest. Consume the trees once
  ;; and never let a partition cache cross the grammar boundary.
  (let ((stack (mapcar #'cdr roots)))
    (loop while stack for node = (pop stack) for q = (demand-test-query node) do
      (refutation-charge ledger (1+ (length (demand-test-next node))))
      (when q
        (setf (demand-query-memo q) (make-hash-table :test 'equal))
        (loop for (nil . child) in (demand-test-next node) do (push child stack))))))

(defun advance-refutations (book ledger)
  ;; Index only after the teacher has actually extended the task.
  (let ((table (refutation-book-old book)))
    (clrhash table)
    (dolist (p (shiftf (refutation-book-fresh book) nil))
      (refutation-charge ledger)
      (when (negative-search-rejected p)
        (push p (gethash (rejection-key (negative-search-tests p) (negative-search-inputs p) ledger) table))
        (when *refutation-meter* (charge *refutation-meter* :published))))))

(defun take-refutation (table tests inputs rows ledger)
  ;; Consume the first matching history. No two new
  ;; searches may both extend the same old tree.
  (when (plusp (hash-table-count table))
    (let* ((key (rejection-key tests inputs ledger))
           (matches (gethash key table))
           (old (find-if (lambda (p) (earlier-rows-p (negative-search-rows p) rows ledger)) matches)))
      (when old
        (refutation-charge ledger (length matches))
        (setf (gethash key table) (remove old matches :count 1))
        old))))

(defun resume-refutation (frame proof old ledger)
  ;; An observed failure needs only agreement on the context and the
  ;; old rows. A price limit and a graph have separate requirements.
  (let ((grammar (negative-search-grammar proof)) (tests (negative-search-tests proof)))
    (setf (negative-search-rejected proof) t)
    (when grammar (refutation-charge ledger (length *prices*)))
    (let ((same (and grammar (eql *cell-fuel* (negative-search-fuel old))
                     (equal *prices* (negative-search-prices old))
                     (same-productions-p (negative-search-grammar old) grammar ledger))))
      (if (and same (negative-search-graph proof) (negative-search-graph old)
               (<= (forest-links (negative-search-graph old)) *forest-limit*))
          (progn
            ;; Keep the nodes to which the partition keys refer. Use
            ;; the new ledger and carry the resident size.
            (setf (demand-frame-grammar frame) (negative-search-grammar old)
                  (negative-search-grammar proof) (negative-search-grammar old)
                  (forest-links (demand-frame-graph frame)) (forest-links (negative-search-graph old)))
            (when *refutation-meter* (charge *refutation-meter* :graph)))
          (drop-graph-memos (negative-search-tests old) ledger))
      (refutation-charge ledger (length tests))
      (loop for pair in tests for (nil . node) in (negative-search-tests old) do (setf (cdr pair) node))
      (when *refutation-meter* (charge *refutation-meter* :matched))
      (when same
        (setf (negative-search-through proof) (negative-search-through old))
        (when *refutation-meter* (charge *refutation-meter* :same))))))

(defun reopen-failures (frame book)
  (let* ((tests (demand-frame-tests frame)) (inputs (demand-frame-columns frame))
         (ledger (demand-frame-ledger frame)) (grammar (demand-frame-grammar frame))
         (strong (member (refutation-book-mode book) '(:levels :graph)))
         (keep (eq :graph (refutation-book-mode book)))
         (rows (requirement-rows (demand-frame-problem frame)))
         (proof (make-negative-search :tests tests :inputs inputs :rows rows
                                      :grammar (and strong grammar)
                                      :graph (and keep (demand-frame-graph frame)) :fuel *cell-fuel*
                                      :prices (and strong (copy-tree *prices*))
                                      :through (1- (root-cost grammar))))
         (table (refutation-book-old book)))
    (refutation-charge ledger (if strong (1+ (length *prices*)) 1))
    (let ((old (take-refutation table tests inputs rows ledger)))
      (when old (resume-refutation frame proof old ledger)))
    (push proof (refutation-book-fresh book))
    (setf (demand-frame-negative frame) proof)))

(defun demand-level (frame k)
  (let ((proof (demand-frame-negative frame)))
    (unless proof (return-from demand-level (try-demand-level frame k)))
    (cond ((< k (root-cost (demand-frame-grammar frame))) nil)
          ((<= k (negative-search-through proof))
           (refutation-charge (demand-frame-ledger frame))
           (when *refutation-meter* (charge *refutation-meter* :skipped))
           nil)
          ((try-demand-level frame k) :fit)
          ;; Every variant finished. No cutoff or escape can reach here.
          ((= k (1+ (negative-search-through proof)))
           (setf (negative-search-through proof) k)
           nil))))

(defun prepare-demands (frame names bound &optional ordinary companions)
  (let* ((p (demand-frame-problem frame)) (slot (problem-hole p))
         (specs (cons (list slot (demand-frame-inputs frame) names) companions))
         (slots (mapcar #'first specs))
         (variants (if companions (list (cons nil (problem-requirement p))) (demand-variants p)))
         (ledger (demand-frame-ledger frame)))
    (unless (and (every (lambda (h) (and h (eq (term-kind h) :hole) (forest-data-p (term-type h)))) slots)
                 (= (length slots) (length (remove-duplicates slots)))
                 (equal (problem-type p) (term-type slot)) (problem-rows p)
                 (every (lambda (v) (and (eq (term-type (cdr v)) :bool)
                                         (demand-context-p (cdr v) slots ledger))) variants))
      (throw 'forest-limit :unsupported))
    (setf (demand-frame-columns frame) specs
          (demand-frame-tests frame)
          (loop for variant in variants collect (cons variant (make-demand-test)))
          (demand-frame-grammar frame)
          (loop for (h leaves ops) in specs collect
            (demand-grammar (demand-frame-graph frame) leaves ops (term-type h) bound ordinary
                            (demand-frame-select frame))))
    (when (and *refutation-book* ordinary (demand-frame-retain frame))
      (reopen-failures frame *refutation-book*))
    (demand-frame-grammar frame)))

(defun try-demand-level (frame k)
  (let ((trial (demand-frame-trial frame)) (grammar (demand-frame-grammar frame)))
    (setf (demand-trial-level trial) k)
    (when (>= k (root-cost grammar))
      (loop for ((witness . context) . test) in (demand-frame-tests frame)
            for root = (if (demand-frame-retain frame) test (make-demand-test))
            for bindings = (refine-demands frame k grammar root context)
            when bindings do
              (confirm-demand frame context bindings)
              (setf (demand-trial-cost trial) (loop for (nil . tm) in bindings sum (term-size tm))
                    (demand-trial-bindings trial) bindings
                    (demand-trial-witness trial) witness (demand-trial-program trial) (cdar bindings))
              (return :fit)))))

(defun explore-demands (frame names bound companions)
  (let ((grammar (prepare-demands frame names bound nil companions)))
    (loop for k from (root-cost grammar) to bound
          when (demand-level frame k) return :fit finally (return :miss))))

(defun demand-search (p leaves names bound ledger budget &key (retain t) companions select)
  "Answer P in the explicit bounded grammar of unit leaves, strict
ground operators, IF and TRY. Only :MISS rules out a fit within this grammar. A
time, cell or graph limit supplies no negative answer. P has a typed
hole, a Boolean requirement (or variants) and the environments of the
given rows. COMPANIONS is a list of additional (hole leaves names)
triples. BOUND is the sum limit across the slots. On a fit use the
trial bindings to substitute the entire assignment at once. No access
to a judge or to the bank's negative memo. SELECT requires each
expression to return a value from its variables (T allows all, a list
restricts sources to those variable terms). A miss is local to the
chosen grammar."
  (check-type bound (integer 0))
  (check-type budget (integer 0))
  (let* ((trial (make-demand-trial)) (graph (make-forest :ledger ledger :retain-faults t))
         (before (ledger-total ledger))
         (frame (make-demand-frame :trial trial :ledger ledger :problem p :inputs leaves :graph graph :retain retain :select select)))
    (setf (demand-trial-status trial)
          (catch 'forest-limit
            (with-work-limit (ledger budget :cutoff) (explore-demands frame names bound companions)))
          (demand-trial-work trial) (- (ledger-total ledger) before))
    (values trial graph)))

;;; Count the syntax reachable at this typed root. The comparison
;;; grammar and size bound do not depend on the observed replies.
(defun grammar-count (root limit ledger &optional companions)
  (let ((table (make-hash-table :test 'equal)))
    (labels ((amount (q n)
               (charge ledger :count)
               (when (< n (derivations-cost q)) (return-from amount 0))
               (let ((key (cons q n)))
                 (or (gethash key table)
                     (setf (gethash key table)
                           (loop for e in (derivations-edges q) do (charge ledger :count)
                                 sum (if (term-p e) 1
                                         (product (cdr e) (- n (round (price (op-name (car e))))))))))))
             (product (qs room)
               (if (null (cdr qs))
                   (amount (car qs) room)
                   (loop with prev = 0 for i from (derivations-cost (car qs)) below room
                         for k = (amount (car qs) i)
                         sum (* (- k prev) (product (cdr qs) (- room i))) do (setf prev k)))))
      (product (cons root companions) limit))))

(defun demand-leaves (p)
  ;; Take the original visible parameters even when some have equal
  ;; columns on the sample. Computed projections need a new binding.
  (let ((vars (mapcar #'car (problem-leaves p))))
    (when (every (lambda (v) (eq :var (term-kind v))) vars)
      (remove-duplicates
       (append vars
               (loop for (tp . entries) in *constants* append
                 (loop for entry in entries for x = (const (constant-entry-value entry) tp)
                       when (and (= (term-size x) 1) (bank-literal-p (problem-bank p) x)) collect x))
               (loop for value in (search-extra-constants *search*) for x = (const value :int)
                     when (= (term-size x) 1) collect x))))))

(defvar *demand-meter* nil "Optional counters for the open-requirement comparison.")

(defun conditional-productions (p ops leaves)
  (let ((types (remove-duplicates (list* :bool (problem-type p) (mapcar #'term-type leaves))
                                  :test #'equal)))
    (append ops (unless (find 'if ops :key #'op-name) (op-instances '(if) types)))))

(defun demand-operators (p inputs ledger)
  (let* ((ordinary (fix-operators (problem-bank p)))
         (guarded (member *refine-requirements* '(:guarded :joint :select)))
         (ops (if guarded (conditional-productions p ordinary inputs) ordinary)))
    (charge ledger :grammar (+ 1 (length ops) (length inputs)))
    (unless inputs (throw 'forest-limit :unsupported))
    (remove-if-not (lambda (op)
                     (and (not (replay-entry-name-p (op-name op)))
                          (or guarded (op-strict op))
                          (ground-production-p op))) ops)))

(defun explicit-origins (p ledger)
  (let ((base (problem-leaves (problem-root p))))
    (charge ledger :scope (1+ (length base)))
    (loop for (v . nil) in base when (eq (term-kind v) :var) collect v)))

(defun select-from-p (p ledger origins)
  (let ((ys (problem-target p)) (type (problem-type p)))
    (and origins ys (plusp (length ys)) (forest-data-p type)
         (loop for i from 0 for y across ys
               always (and (not (status-p y))
                           (loop for (v . column) in (problem-leaves p)
                                 thereis (progn
                                           (charge ledger :scope (length origins))
                                           (and (member v origins)
                                                (value-supplied-p type y (svref column i)
                                                                  (term-type v) ledger)))))))))

(defun fold-origins (p ledger)
  (let ((vars (explicit-origins p ledger)) (inputs (problem-variant-source p)))
    (when (and (member (first inputs) vars) (select-from-p (problem-owner p) ledger vars))
      (append (rest inputs) vars))))

(defun demand-start (frame limit)
  (let* ((p (demand-frame-problem frame)) (ledger (demand-frame-ledger frame))
         (h (problem-variant-hole p)) (outer (problem-owner p))
         (choose (and h (eq *refine-requirements* :select)))
         (sources (and choose (fold-origins p ledger)))
         (leaves (demand-leaves p)) (ops (demand-operators p leaves ledger))
         (other (when (and h (or sources (eq *refine-requirements* :joint)))
                  (let ((ambient (demand-leaves outer)))
                    (list (list h ambient (demand-operators outer ambient ledger)))))))
    ;; Empty input examples may refute every unit start. In that case a
    ;; single-expression route would leave an unbound hole in the caller.
    (when (and h (not other) (null (problem-variants p)))
      (throw 'forest-limit :unsupported))
    (when (and sources *demand-meter*) (charge *demand-meter* :selected))
    (setf (demand-frame-inputs frame) leaves (demand-frame-select frame) sources)
    (prepare-demands frame ops (if other (1+ limit) limit) t other)
    ;; Pay for the bank and the trace grammar. When the observations
    ;; choose the latter, include both alternatives even on a mismatch.
    (setf (problem-ways p) (* (if choose 3 2) (problem-ways p)))))

(defun demand-install (frame level)
  (let* ((p (demand-frame-problem frame)) (trial (demand-frame-trial frame))
         (roots (demand-frame-grammar frame))
         (n (grammar-count (first roots) level (demand-frame-ledger frame) (rest roots)))
         (tm (demand-trial-program trial))
         (other (second (demand-trial-bindings trial))))
    (when (and (reusable-call-p p tm)
               (or (not other) (reusable-call-p (problem-owner p) (cdr other))))
      ;; Commit the companion together with its instantiated requirement
      ;; for record readers. The price already covers the whole product.
      (when (and other (not (assoc (cdr other) (problem-variants p))))
        (push (cons (cdr other) (substitute-term (problem-requirement p) (list other))) (problem-variants p)))
      (setf (problem-memo-choices p) (* (problem-ways p) (length (demand-frame-tests frame)) n)
            (problem-witness p) (if other (cdr other) (demand-trial-witness trial))
            (problem-solution p) tm))))

(defun demand-step (frame k limit budget)
  (catch 'forest-limit
    (with-work-limit ((demand-frame-ledger frame) (floor budget 4) :cutoff)
      (when (= k 1) (demand-start frame limit))
      ;; The caller reserves a unit for its second argument. A joint
      ;; level spends the sum across both expressions, including it.
      (let ((level (if (cdr (demand-frame-grammar frame)) (1+ k) k)))
        (cond ((> k limit) :miss)
              ((demand-level frame level) (demand-install frame level) :fit)
              ((= k limit) :miss)
              (t :next))))))

;;; Recover alternatives that the failure partition alone need not
;;; inspect. For a determined task this is the whole matching column.
;;; For a context it is the narrower class with the same internal trace.
(defun demand-support (frame i)
  (let* ((ledger (demand-frame-ledger frame)) (seen (make-hash-table :test 'equalp)) out)
    (loop for row in (demand-frame-history frame) do
      (loop for ((j . args) . v) in row when (= i j) do
        (charge ledger :support (1+ (length args)))
        (unless (gethash args seen)
          (setf (gethash args seen) t)
          (push (cons args v) out))))
    out))

(defun trace-inputs (inputs args)
  (loop for x in inputs for v across args collect (cons x (vector v))))

(defun matching-derivations (graph root inputs support)
  (let ((cost (derivations-cost root)))
    (loop for (args . value) in support do
      (let ((part (split-quotient graph root 0 (trace-inputs inputs args) value cost)))
        (unless (and part (= cost (derivations-cost part)))
          (report-search-defect "A fitting expression disappeared in its own trace class")
          (throw 'forest-limit :unverified))
        (setf root part)))
    root))

(defun distinct-responses (graph node leaves tm env)
  (let ((ledger (forest-ledger graph)))
    (multiple-value-bind (y work) (run-term tm env)
      (charge ledger :review (max 1 work))
      (unless (status-p y)
        (multiple-value-bind (keep parts) (split-quotient graph node 0 leaves y (derivations-cost node))
          (unless keep
            (report-search-defect "A program disappeared on a local probe.")
            (throw 'forest-limit :unverified))
          (loop for part in parts
                unless (or (eq part keep) (status-p (derivations-value part))) collect part))))))

(defun separate-derivations (graph node inputs support tm client table meter)
  ;; No comparison on these local arguments decides acceptance.
  ;; FIND-RIVAL tests the substitutions at the task boundary.
  (let* ((ledger (forest-ledger graph)) (cost (derivations-cost node))
         (variables (remove-if-not (lambda (tm) (eq (term-kind tm) :var)) inputs))
         (n (max 1 (length support))) (retained 0))
    (charge ledger :probe (* 2 n (1+ (length inputs))))
    (let ((like (loop for leaf in inputs for k from 0
                      when (eq :var (term-kind leaf))
                      collect (cons (term-head leaf) (loop for (args . nil) in support collect (svref args k))))))
      (dolist (env (made-up-rows variables n :like like))
        (let ((leaves (trace-inputs inputs (demand-input inputs env))))
          (dolist (part (distinct-responses graph node leaves tm env))
            (charge ledger :decode cost)
            (let ((other (forest-program part)))
              (when (and (not (member other (gethash tm table))) (reusable-call-p client other))
                (push other (gethash tm table))
                (when meter (charge meter :retained))
                (when (>= (incf retained) *alternates-kept*)
                  (return-from separate-derivations :separated))))))))))

(defun trace-rivals (frame &optional tables (meter *demand-meter*))
  ;; The same trace comparison can belong to a requirement or to an
  ;; open call. Record retained alternatives with the caller's work.
  (let* ((p (demand-frame-problem frame)) (ledger (demand-frame-ledger frame))
         (trial (demand-frame-trial frame)) (graph (demand-frame-graph frame))
         (table (search-alternates *search*)))
    (loop for q in (demand-frame-survivors frame) for i from 0
          for (slot inputs) in (demand-frame-columns frame)
          for (nil . tm) in (demand-trial-bindings trial)
          when (> (grammar-count q (derivations-cost q) ledger) 1) do
      (let* ((support (demand-support frame i))
             (node (matching-derivations graph q inputs support)))
        (when (> (grammar-count node (derivations-cost node) ledger) 1)
          (separate-derivations graph node inputs support tm (if (= i 0) p (problem-owner p))
                                (if tables (cdr (assoc slot tables)) table) meter))))
    :reviewed))

(declaim (ftype function branch-at-support))

(defun visit-other-traces (frame level context emit)
  (loop repeat *alternates-kept* do
    (branch-at-support frame level)
    (let ((more (refine-demands frame level nil nil context (demand-frame-continuation frame))))
      (unless more (return))
      (confirm-demand frame context more)
      (funcall emit more)))
  :reviewed)

(defun other-requirement-traces (frame)
  ;; Stay in the same variant, but vary all its open slots together.
  ;; For a pair the parent route must compare assembled alternatives.
  (let* ((p (demand-frame-problem frame))
         (trial (demand-frame-trial frame))
         (prior (demand-trial-bindings trial)) (test (demand-trial-witness trial))
         (context (loop for ((w . q)) in (demand-frame-tests frame) when (eq w test) return q))
         (ledger (demand-frame-ledger frame)))
    (assert context)
    (visit-other-traces
     frame (demand-trial-level trial) context
     (lambda (more)
       (let ((tm (cdar more)) (outer (cdadr more)))
         (assert (= (loop for (nil . x) in more sum (term-size x))
                    (demand-trial-cost trial)))
         (when (and (reusable-call-p p tm)
                    (or (null outer) (reusable-call-p (problem-owner p) outer)))
           (charge ledger :review (length more))
           (if outer
               (push (cons tm outer) (problem-joint-rivals p))
               (pushnew tm (gethash (cdar prior) (search-alternates *search*))))
           (when *demand-meter* (charge *demand-meter* :different))))))))

(defun compare-survivors (frame allowance)
  (let* ((ledger (demand-frame-ledger frame)) (before (ledger-total ledger))
         (status (catch 'forest-limit
                   (with-work-limit (ledger allowance :cutoff)
                     (trace-rivals frame)
                     (other-requirement-traces frame)))))
    (when *demand-meter*
      (charge *demand-meter* :reviewed)
      (charge *demand-meter* :rival-cost (- (ledger-total ledger) before))
      (unless (eq status :reviewed) (charge *demand-meter* :stopped))
      (when (eq status :unverified) (charge *demand-meter* :unverified)))))

(defun demand-route (p ledger)
  "Deepen one cost at a time. Exhaustion here leaves any bank route open."
  (let* ((trial (make-demand-trial)) (graph (make-forest :ledger ledger :retain-faults t))
         (review (and (plusp *alternates-kept*) (search-alternates *search*)))
         (frame (make-demand-frame :trial trial :ledger ledger :problem p :graph graph
                                   :retain t :review review))
         (paid 0) (k 1) (limit (floor *max-size*)) (estimate (max 1 (length (problem-rows p)))))
    (make-route
     :name :demand :cost (lambda () estimate) :bound (lambda () k)
     :step
     (lambda (budget)
       (let* ((before (ledger-total ledger)) (tries (demand-trial-tested trial))
              (classes (forest-classes graph)) (status (demand-step frame k limit budget))
              (new (- (demand-trial-tested trial) tries))
              (work (- (ledger-total ledger) before)))
         (incf paid work)
         (when (and review (eq status :fit) (problem-solution p))
           (compare-survivors frame (min (max 0 (- (floor budget 2) work))
                                         (ceiling (* *confirm-ratio* paid))))
           (setf work (- (ledger-total ledger) before)))
         (incf (search-classes *search*) (- (forest-classes graph) classes))
         (incf (problem-tries p) new)
         (when *demand-meter*
           (charge *demand-meter* status)
           (charge *demand-meter* :paid work)
           (charge *demand-meter* :tested new)
           (when (= k 1) (charge *demand-meter* :opened))
           (when (problem-solution p) (charge *demand-meter* :hit)))
         (incf k)
         (setf estimate (max 1 work))
         (if (eq status :next) :working :exhausted))))))

;;; Use the ordinary library as a source of open requirements.
;;; A placement chooses only an entry and an assignment of variables
;;; to its data parameters. Every function body starts unknown.
(defvar *callback-meter* nil)
(defvar *observe-call-offer* nil
  "Optional read-only observer of a held solution, problem and source context.")
(defun call-size (plan)
  (+ (call-plan-fixed plan) (call-plan-level plan)))

(defun call-entry-p (e p)
  (and e (equal (problem-type p) (entry-returns e)) (entry-definition e)
       (some (lambda (s) (fn-type-p (second s))) (entry-params e)) (data-places-fit-p p e)))

(defun call-placements (p ledger)
  (let ((vars (mapcar #'car (problem-leaves p))) plans)
    (dolist (name *library* (nreverse plans))
      (charge ledger :placement)
      (let ((e (gethash name (kernel-library-entries *kernel*))))
        (when (and (call-entry-p e p) (in-scope-p (entry-definition e))
                   (not (eq (entry-origin e) :replay)) (not (omit-from-bank-p p p name)))
          (let* ((params (entry-params e))
                 (data (loop for (nm tp) in params unless (fn-type-p tp) collect (var nm tp))))
            (charge ledger :placement (+ (length params) (* 4 (length data) (length vars))))
            (dolist (subst (injective-place-bindings data vars))
              (push (make-call-plan :entry e :data subst :fixed (+ (price name) (length data))
                                    :level (- (length params) (length data))) plans))))))))

(defun call-contexts (ledger)
  ;; Both kinds of proposal must still pass the placement checks below.
  ;; A tested equation nominates programs. It never prunes the grammar.
  (if (listp *call-contexts*)
      *call-contexts*
      (loop for law in *function-laws*
            do (charge ledger :placement)
            append (let ((sides (tested-templates law)))
                     (when sides
                       (ecase *call-contexts*
                         (:short (list (first sides))) (:long (rest sides)) (:both sides)))))))

(defun context-parameters (p tm &optional (free (term-variables tm)))
  ;; Check again at placement in the actual (possibly guarded)
  ;; vocabulary. A single free name must not denote two formals.
  (when (and (equal (term-type tm) (problem-type p))
             (find-if #'fn-type-p free :key #'term-type)
             (= (length free) (length (remove-duplicates free :key #'term-head)))
             (every (lambda (v) (forest-input-p (term-type v))) free)
             (null (term-holes tm)) (subsetp (term-operators tm) (scope-names))
             (term-in-scope-p tm))
    free))

(defun eligible-call-contexts (p ledger)
  ;; Screening must precede the decision to reserve a second pass.
  ;; A search with no possible placement needs no such reservation.
  (when (and *call-contexts* (eq *open-calls* :branch) *use-hof-routes*
             (witness-problem-p p) (forest-data-p (problem-type p)))
    (let ((vars (remove-duplicates (mapcar #'car (problem-leaves p)))))
      (loop for tm in (call-contexts ledger) for free = (term-variables tm)
            do (charge ledger :placement (+ (length free) (length vars) 1))
            when (and (context-parameters p tm free)
                      (place-types-fit-p (remove-if #'fn-type-p (mapcar #'term-type free)) vars))
              collect tm))))

(defun open-side-plans (p ledger)
  (let ((vars (mapcar #'car (problem-leaves p))) (seen (make-hash-table :test 'eq))
        (plans nil))
    (dolist (tm (call-contexts ledger) (nreverse plans))
      (charge ledger :placement (1+ (ceiling (term-size tm))))
      (let ((free (unless (gethash tm seen) (context-parameters p tm))))
        (when (and free (reusable-call-p p tm))
          (setf (gethash tm seen) t)
          (let* ((data (remove-if #'fn-type-p free :key #'term-type))
                 (count (- (length free) (length data))))
            (charge ledger :placement (+ (length free) (* 4 (length data) (length vars))))
            (dolist (b (injective-place-bindings data vars))
              ;; Lower bound even for a parameter used more than once.
              (push (make-call-plan :template tm :data b :level count
                                    :fixed (- (term-size tm) count)) plans))))))))

(defun call-pattern (plan p ledger)
  ;; A definition binds its formals through a call. A context binds
  ;; its free variables by simultaneous substitution. Share the
  ;; generator, including one hole per distinct function parameter.
  (let* ((tm (call-plan-template plan)) (e (call-plan-entry plan))
         (vars (if tm (term-variables tm)
                   (loop for (name tp) in (entry-params e) collect (var name tp))))
         (op (when e (find-op (entry-name e) (mapcar #'term-type vars) nil)))
         (leaves (demand-leaves p))
         (reserved (loop for (v) in (problem-leaves p) collect (term-head v)))
         (args nil) (specs nil))
    (unless (and leaves (or tm (and op (eq (op-def op) (entry-definition e))))
                 (every #'forest-input-p (mapcar #'term-type vars)))
      (throw 'forest-limit :unsupported))
    (dolist (v vars)
      (let ((tp (term-type v)))
        (if (fn-type-p tp)
            (let* ((binders (fresh-binders (second tp) 0 reserved))
                   (h (hole (gensym "BODY") (third tp))) (terms (append binders leaves)))
              (push (lam binders h) args)
              (push (list h terms (demand-operators p terms ledger)) specs))
            (push (cdr (assoc v (call-plan-data plan))) args))))
    (setf args (nreverse args))
    (when tm (charge ledger :instantiate (1+ (ceiling (term-size tm)))))
    ;; Reserve even the unplaced task inputs. The hole can capture
    ;; any of them when its body is filled in later.
    (values (if tm
                (substitute-term (canonical-term tm 0 reserved) (pairlis vars args))
                (app-op op args))
            (nreverse specs)
            (pairlis (mapcar #'term-head vars) args))))

;;; A necessary observation of every possible implementation of
;;; the unknown calls. Only look through primitives of the original
;;; VM. For a concrete fragment use the VM with just the supplied
;;; data, so a missing argument cannot silently acquire a value.
(defun fixed-fragment (tm env ledger)
  (charge ledger :projection (ceiling (term-size tm)))
  (when (every (lambda (v) (assoc (term-head v) env)) (term-variables tm))
    (multiple-value-bind (x spent) (run-term tm env :fuel (remaining-work ledger *cell-fuel*))
      (charge ledger :projection (max spent 1))
      (unless (status-p x) (values x t)))))

(defun fixed-extent (tm env ledger)
  ;; If the argument evaluates normally, what is its length?
  (charge ledger :projection)
  (let ((args (term-args tm)))
    (case (observed-primitive tm)
      (scan (fixed-extent (third args) env ledger))
      (tabulate (fixed-fragment (first args) env ledger))
      (t (let ((v (fixed-fragment tm env ledger)))
           (when (simple-vector-p v) (length v)))))))

(defun position-output-p (v n ledger)
  (loop with prior = -1 for i across v do
    (charge ledger :projection)
    (unless (and (integerp i) (< prior i) (or (null n) (< i n))) (return nil))
    (setf prior i)
    finally (return t)))

(defun output-conflict-p (tm wanted env ledger)
  ;; Recursively compute only the observation required here. Both
  ;; alternatives must be impossible before rejecting a choice when
  ;; the guard depends on a missing function.
  (charge ledger :projection)
  (let ((args (term-args tm)))
    (flet ((rejects (x) (output-conflict-p x wanted env ledger)))
      (case (observed-primitive tm)
        (if (multiple-value-bind (b ok) (fixed-fragment (first args) env ledger)
              (if ok (rejects (if b (second args) (third args)))
                  (and (rejects (second args)) (rejects (third args))))))
        (try (and (rejects (first args)) (rejects (second args))))
        (tuple (or (output-conflict-p (first args) (first wanted) env ledger)
                   (output-conflict-p (second args) (second wanted) env ledger)))
        ((tabulate scan)
         (let ((n (fixed-extent tm env ledger)))
           (and n (/= n (length wanted)))))
        (length
         (let ((n (fixed-extent (first args) env ledger)))
           (and n (/= n wanted))))
        (where (not (position-output-p wanted (fixed-fragment (first args) env ledger) ledger)))
        (fold (and (eql 0 (fixed-extent (third args) env ledger)) (rejects (first args))))
        (t (multiple-value-bind (x known) (fixed-fragment tm env ledger)
             (and known (not (cell= wanted x)))))))))

(defun call-conflict-p (plan p ledger)
  (let* ((e (call-plan-entry plan)) (tm (or (call-plan-template plan) (checked-body e ledger)))
         (data (call-plan-data plan)) (inputs (problem-leaves p)))
    (charge ledger :projection (1+ (* (length inputs) (length data))))
    (when (and tm (null (problem-parent p)) (simple-vector-p (problem-target p))
               (equal (term-type tm) (problem-type p)) (witness-problem-p p)
               (every (lambda (d) (member d *response-primitives*)) (term-definitions tm)))
      ;; Return the same checked body for a possible step test. It
      ;; is used during this placement only. No cache spans a change
      ;; of definition, licensing or executable.
      (values
        (let ((columns (loop for (v . source) in data
                             for col = (cdr (assoc source inputs))
                             unless col do (return-from call-conflict-p nil)
                             collect (cons (term-head v) col))))
          (loop for y across (problem-target p) for i from 0 do
            (charge ledger :projection (1+ (length columns)))
            (let ((env (loop for (name . col) in columns collect (cons name (svref col i)))))
              (when (output-conflict-p tm y env ledger) (return t)))))
        tm))))

(defun placement-refuted-p (plan p ledger)
  (let ((before (ledger-total ledger)))
    (unwind-protect (call-conflict-p plan p ledger)
      (when *callback-meter* (charge *callback-meter* :projection (- (ledger-total ledger) before))))))

(defvar *answer-meter* nil)
(declaim (ftype function check-call-observations))
(defun open-call-plan (plan p ledger)
  (multiple-value-bind (refuted body) (placement-refuted-p plan p ledger)
    (when refuted (throw 'forest-limit :disproved))
    (multiple-value-bind (pattern specs bindings) (call-pattern plan p ledger)
      (let* ((slot (caar specs))
             (client (%make-problem :parent p :owner p :label :callback
                                    :type (term-type slot) :hole slot
                                    :requirement (pull-back p pattern) :rows (requirement-rows p)))
             (review (and (plusp *alternates-kept*) (search-alternates *search*)))
             (frame (make-demand-frame :ledger ledger :problem client :inputs (second (car specs))
                                       :trial (make-demand-trial) :retain t :review review
                                       :graph (make-forest :ledger ledger :retain-faults t))))
        (charge ledger :instantiate (* (problem-n p) (1+ (length (problem-leaves p)))))
        (prepare-demands frame (third (first specs)) (floor *max-size*) t (cdr specs))
        (when *required-answers* (check-call-observations pattern frame))
        (when (and body *observe-steps* (seq-type-p (problem-type p)))
          (setf (demand-frame-step-test frame)
                (forced-steps bindings pattern (problem-requirement client) ledger body)))
        (setf (call-plan-frame plan) frame (call-plan-pattern plan) pattern
              (call-plan-level plan) (root-cost (demand-frame-grammar frame)))))))

;;; Continue the same price level after one assignment first fits.
;;; Keep the as-yet unexamined search stack. Within the winning
;;; product, branch at the FIRST disagreement with its support.
;;; Because the first fit was attained at the minimum price of this
;;; product, the per-slot bounds are exact. The old review still
;;; considers alternatives in the remaining, identical trace.
(defun branch-at-support (frame level)
  (let* ((nodes (copy-list (demand-frame-survivors frame)))
         (ledger (demand-frame-ledger frame)) (graph (demand-frame-graph frame)))
    (assert (= (root-cost nodes) level))
    (loop for q in nodes for i from 0 for (nil inputs) in (demand-frame-columns frame)
          for cost = (derivations-cost q)
          when (> (grammar-count q cost ledger) 1) do
      (loop for (args . value) in (demand-support frame i) do
        (multiple-value-bind (keep parts)
            (split-quotient graph q 0 (trace-inputs inputs args) value cost)
          (unless (and keep (= cost (derivations-cost keep)))
            (report-search-defect "A fitting assignment disappeared during review.")
            (throw 'forest-limit :unverified))
          (dolist (alt parts)
            (unless (eq alt keep)
              (charge ledger :join (length nodes))
              (let ((other (copy-list nodes)))
                (setf (nth i other) alt)
                (push (list other (make-demand-test) nil) (demand-frame-continuation frame)))))
          (setf q keep (nth i nodes) keep)
          (when (and (cdr parts) (= (grammar-count keep cost ledger) 1)) (return)))))))

(defun distinct-traces (plan p program names ledger)
  (let* ((frame (call-plan-frame plan)) (level (call-plan-level plan))
         (context (problem-requirement (demand-frame-problem frame)))
         (before (ledger-total ledger)) (found nil)
         (status
           (catch 'forest-limit
             (with-work-limit (ledger (floor (remaining-work ledger most-positive-fixnum) 2) :cutoff)
               (visit-other-traces
                frame level context
                (lambda (more)
                  (let ((tm (substitute-term (call-plan-pattern plan) more)))
                    ;; Branch levels price each distinct body once. Using
                    ;; one twice can change the cost of the expanded term.
                    ;; Rival review checks the actual price of each term.
                    (unless (and (not (eq program tm))
                                 (or (call-plan-template plan) (= (term-size tm) (term-size program)))
                                 (current-hypothesis-p tm p names ledger) (satisfies-p p tm))
                      (report-search-defect "Different callback trace failed direct replay.")
                      (throw 'forest-limit :unverified))
                    (pushnew tm found))))))))
    (when *callback-meter*
      (charge *callback-meter* :separate (- (ledger-total ledger) before))
      (charge *callback-meter* :extra (length found))
      (unless (eq status :reviewed) (charge *callback-meter* :interrupted)))
    (unless (member status '(:reviewed :cutoff :fuel))
      (throw 'forest-limit status))
    found))

(defun call-rivals (plan p program names bindings ledger)
  ;; Different slots can have the same expression in different scopes.
  ;; Export only checked substitutions of the whole call.
  (let ((tables (loop for (h) in bindings collect (cons h (make-hash-table :test 'eq))))
        (out nil))
    (trace-rivals (call-plan-frame plan) tables *callback-meter*)
    (loop for (h . tm) in bindings for (nil . table) in tables do
      (dolist (other (gethash tm table))
        (let ((alt (substitute-term (call-plan-pattern plan) (acons h other bindings))))
          (when (and (not (eq program alt)) (current-hypothesis-p alt p names ledger) (satisfies-p p alt))
            (pushnew alt out)))))
    (when (eq *open-calls* :branch)
      (dolist (extra (distinct-traces plan p program names ledger)) (pushnew extra out)))
    (nreverse out)))

(defun offer-call (plan p ways ledger)
  (let* ((frame (call-plan-frame plan)) (trial (demand-frame-trial frame))
         (bindings (demand-trial-bindings trial)) (roots (demand-frame-grammar frame))
         (program (substitute-term (call-plan-pattern plan) bindings)) (names (scope-names)))
    (unless (current-hypothesis-p program p names ledger)
      (return-from offer-call :disabled))
    (let* ((count (grammar-count (car roots) (call-plan-level plan) ledger (cdr roots)))
           (alts (when (demand-frame-review frame) (call-rivals plan p program names bindings ledger))))
      (assert (and (plusp count) (>= (term-size program) (call-size plan))))
      (cond ((offer p program :strict t :place (* ways count))
             (when *observe-call-offer* (funcall *observe-call-offer* program p (call-plan-template plan)))
             (dolist (alt alts) (pushnew alt (gethash program (search-alternates *search*))))
             :held)
            (t :declined)))))

(defun try-call-plan (plan p ways ledger)
  (catch 'forest-limit
    (unless (call-plan-frame plan) (open-call-plan plan p ledger))
    (let ((level (call-plan-level plan)) (frame (call-plan-frame plan)))
      (cond ((> level (floor *max-size*)) :miss)
            ((demand-level frame level) (offer-call plan p ways ledger))
            (t (incf (call-plan-level plan)) :next)))))

(defun callback-plans (p ledger)
  ;; Build the competing list once. Every offer is priced against
  ;; that same set, even after some plans are exhausted.
  (let* ((sides (when (and *call-contexts* (eq *open-calls* :branch)) (open-side-plans p ledger)))
         (plans (nconc (call-placements p ledger) sides)) (ways (length plans)))
    (when *callback-meter*
      (when sides (charge *callback-meter* :sides (length sides)))
      (charge *callback-meter* :plans ways))
    (values plans ways)))

(defun callback-baseline (plan)
  ;; Reporting is cumulative per frame. Count just the work done by
  ;; this step even if the step is interrupted while building a graph.
  (let ((old (call-plan-frame plan)))
    (if old
        (let ((trial (demand-frame-trial old)))
          (values (demand-trial-tested trial) (demand-trial-observed trial)
                  (demand-trial-closed trial) (forest-classes (demand-frame-graph old))))
        (progn
          (when *callback-meter*
            (charge *callback-meter* :opened)
            (when (call-plan-template plan) (charge *callback-meter* :side-opened)))
          (values 0 0 0 0)))))

(defun account-call-step (plan status work tests seen closed classes)
  (when *callback-meter*
    (charge *callback-meter* status)
    (when (and plan (call-plan-template plan))
      (charge *callback-meter* :side-work work)
      (when (eq status :held) (charge *callback-meter* :side-held)))
    (charge *callback-meter* :paid work))
  (when (and plan (call-plan-frame plan))
    (let* ((frame (call-plan-frame plan)) (trial (demand-frame-trial frame)))
      (incf (search-classes *search*) (- (forest-classes (demand-frame-graph frame)) classes))
      (when *callback-meter*
        (charge *callback-meter* :tested (- (demand-trial-tested trial) tests))
        (charge *callback-meter* :observed (- (demand-trial-observed trial) seen))
        (charge *callback-meter* :closed (- (demand-trial-closed trial) closed))))))

(defun callback-route (p)
  ;; One quarter of the allowance on first use, shared over all
  ;; positions and cost levels. Interrupted plans cannot resume.
  (let ((ledger (search-ledger *search*)) (estimate (max 1 (problem-n p)))
        plans left ways)
    (make-route
     :name :callback :cost (lambda () estimate)
     :bound (lambda () (if plans (reduce #'min plans :key #'call-size) 1))
     :step
     (lambda (budget)
       (let* ((before (ledger-total ledger)) (plan nil) (tests 0) (seen 0) (closed 0) (classes 0)
              (status
                (with-work-limit (ledger (min budget (or left (setf left (floor budget 4)))) :cutoff)
                  (unless ways (multiple-value-setq (plans ways) (callback-plans p ledger)))
                  (charge ledger :schedule (length plans))
                  (setf plan (cheapest-step plans #'call-size))
                  (when plan (multiple-value-setq (tests seen closed classes) (callback-baseline plan)))
                  (if plan (try-call-plan plan p ways ledger) :empty)))
              (work (- (ledger-total ledger) before)))
         (decf left work)
         (setf estimate (max 1 work))
         (account-call-step plan status work tests seen closed classes)
         (unless (eq status :next) (setf plans (remove plan plans)))
         (if (and plans (plusp left) (not (eq status :cutoff))) :working :exhausted))))))

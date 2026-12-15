;;; Learn regular tree grammars from checked expressions. See
;;; "Can the transitions in a solved program serve as a grammar?"
;;; in protocol.md. This pilot uses the forest implementation of
;;; the frozen answerTail solver, independently of normal eligibility
;;; and ranking of *answers*. Operator permissions remain in force.
(in-package #:lisploop2)

(defstruct learned-grammar mode root leaves (roots (make-hash-table)) cost n rules programs)

(defun permitted-syntax-p (tm ledger)
  ;; Reject an entire term if a ground execution, terminal or closure
  ;; relies on a missing definition. The record of a rejected solution
  ;; may not relax the permissions of any other program.
  (let ((defs (term-definitions tm)))
    (charge ledger :definitions (1+ (length defs)))
    (and (every #'definition-enabled-p defs)
         (notany (lambda (d) (and (opdef-library d) (replay-entry-name-p (opdef-name d)))) defs)
         (null (term-holes tm)))))

(defun ground-patterns (programs params ledger)
  ;; A template is eligible if every *free* input can be supplied. A
  ;; substitution is shared everywhere, including under literal lambdas.
  (let ((seen (make-hash-table)) out)
    (dolist (program programs)
      (when (permitted-syntax-p program ledger)
        (labels ((visit (todo prefix)
                   (charge ledger :mapping)
                   (if todo
                       (dolist (p params)
                         (charge ledger :mapping)
                         (when (equal (term-type (first todo)) (term-type p))
                           (visit (rest todo) (acons (first todo) p prefix))))
                       (progn
                         (charge ledger :substitute (max 1 (ceiling (term-size program))))
                         (let ((term (substitute-free program prefix)))
                           (unless (gethash term seen)
                             (setf (gethash term seen) t)
                             (push term out)))))))
          (visit (term-variables program) nil))))
    (nreverse out)))

(defvar *check-embedded-calls* t)
(defvar *checked-operators* nil)

(defun observed-operation-p (op ledger)
  ;; The first pilot used only data-grammar permissions. A closed
  ;; application may use a callback internally. Use the existing
  ;; structural proof at the exact compiled definitions in that case.
  (or (observable-call-p op)
      (and *check-embedded-calls* (in-scope-p (op-def op))
           (let ((def (op-def op)))
             (charge ledger :eligibility)
             (or (member def *response-primitives*)
                 (and (opdef-library def)
                      (or (gethash def *checked-operators*)
                          (setf (gethash def *checked-operators*) (callback-proof-p def ledger)))))))))

(defun observer-edge-p (op ledger)
  (let ((cost (price (op-name op))))
    (and (or (op-strict op) (member (op-name op) '(if try)))
         (plusp (op-arity op)) (plusp cost) (= cost (round cost))
         (every #'forest-input-p (op-args op)) (forest-data-p (op-res op))
         (observed-operation-p op ledger))))

(defun grammar-eligible-p (tm ledger)
  ;; Admit a whole typed trace or skip it before adding *any* edges.
  (charge ledger :check)
  (case (term-kind tm)
    ((:var :lam :const) (forest-input-p (term-type tm)))
    (:app
     (and (or (observer-edge-p (term-head tm) ledger)
              (progn (charge ledger :excluded) nil))
          (loop for child in (term-args tm) always (grammar-eligible-p child ledger))))))

(defun learn-productions (programs params type mode size ledger)
  ;; Only the partition changes between treatments. Mixing children
  ;; in different operand places need not preserve their correlation.
  ;; That relaxes which programs can be proposed. The labels do not
  ;; say that anything may be substituted in an accepted answer.
  (let* ((*checked-operators* (make-hash-table))
         (by-key (make-hash-table :test 'equal))
         (seen (make-hash-table :test 'equal))
         (edges (make-hash-table :test 'equal))
         (terminals (make-hash-table)) leaves states
         (forest (make-forest :ledger ledger))
         (g (make-learned-grammar :mode mode))
         (templates (remove-if-not (lambda (tm) (grammar-eligible-p tm ledger))
                                   (ground-patterns programs params ledger))))
    (labels ((node (key)
               (charge ledger :state)
               (or (gethash key by-key)
                   (let ((v (make-derivations :cost (1+ size))))
                     (push (cons key v) states)
                     (setf (gethash key by-key) v))))
             (address (child op i)
               (ecase mode
                 (:exact child)
                 (:slots (list op i))
                 ((:types :names) (term-type child))))
             (walk (tm key)
               (let* ((q (node key)) (ticket (cons q tm)))
                 (charge ledger :source)
                 (unless (gethash ticket seen)
                   (setf (gethash ticket seen) t)
                   (let* ((branch (and (eq :app (term-kind tm)) (observer-edge-p (term-head tm) ledger)))
                          (edge
                            (if branch
                                (let ((op (term-head tm)))
                                  (cons op (loop for child in (term-args tm) for i from 0
                                                 collect (walk child (address child op i)))))
                                (progn
                                  (unless (member (term-kind tm) '(:lam :const :var))
                                    (throw 'forest-limit :permission))
                                  (unless (gethash tm terminals)
                                    (push tm leaves)
                                    (setf (gethash tm terminals) t))
                                  tm)))
                          (pair (cons q edge)))
                     (charge ledger :unique)
                     (unless (or (gethash pair edges)
                                 (and (eq mode :names)
                                      (if branch
                                          (not (and (opdef-library (op-def (car edge)))
                                                    (every #'forest-data-p (op-args (car edge)))))
                                          (not (eq :var (term-kind edge))))))
                       (setf (gethash pair edges) t)
                       (forest-link forest q edge))))
                 q)))
      (setf (learned-grammar-root g) (node :root))
      (dolist (term templates)
        (when (equal (term-type term) type)
          (setf (gethash term (learned-grammar-roots g)) t)
          (walk term :root)))
      (least-production states ledger)
      (setf (learned-grammar-n g) (length states)
            (learned-grammar-rules g) (forest-links forest)
            (learned-grammar-programs g) (length templates)
            (learned-grammar-cost g) (ledger-total ledger)
            (learned-grammar-leaves g) (if (eq mode :names) params (nreverse leaves)))
      g)))

(defun observe-terminals (leaves task example ledger)
  ;; No body is evaluated until a real VM operator applies it.
  (let ((env (row-environment task example)))
    (loop for leaf in leaves do (charge ledger :terminal)
          collect (cons leaf (vector (case (term-kind leaf)
                                       (:var (cdr (assoc (term-head leaf) env)))
                                       (:const (term-head leaf))
                                       (:lam (make-closure leaf env))))))))

(defun probe-language (grammar task ledger cap bound)
  (let* ((forest (make-forest :ledger ledger :retain-faults t))
         (root (learned-grammar-root grammar))
         (examples (task-rows task))
         (p (root-problem task examples #'%make-problem))
         (rows nil) (data nil) (tested 0) (level 0) answer)
    (labels ((insert (r)
               (let ((example (nth r examples)))
                 (charge ledger :choice (1+ r))
                 (push r rows)
                 (let ((leaves (observe-terminals (learned-grammar-leaves grammar) task example ledger)))
                   (setf data (append data (list (list leaves (cdr example) (make-hash-table :test 'equal))))))))
             (try-answers (size)
               ;; Only the first row has a reusable grammar between
               ;; levels. The later splits are restricted to derivations
               ;; that have survived the previous examples.
               (loop with node = root for (leaves want memo) in data do
                 (setf node (split-quotient forest node 0 leaves want size memo
                                           (lambda (q) (cell= want (derivations-value q)))))
                 (unless node (return))
                 finally (return node)))
             (search-grammar ()
               (insert (separating-row p ledger))
               (loop for size from (derivations-cost root) to bound do
                 (setf level size)
                 (loop for node = (try-answers size) while node do
                   (charge ledger :decode size)
                   (let* ((prog (forest-program node))
                          (fail (witness-mismatch prog (problem-leaves p) (problem-target p) ledger)))
                     (incf tested)
                     (cond ((null fail)
                            (setf answer prog)
                            (return-from search-grammar :fit))
                           ((member fail rows) (throw 'forest-limit :unverified))
                           (t (insert fail))))))
               :miss))
      (let ((stop (catch 'forest-limit (with-work-limit (ledger cap :limited) (search-grammar)))))
        (values answer (list stop level tested (length rows) (forest-links forest)
                             (forest-splits forest) (forest-visits forest) (forest-classes forest)
                             (forest-merges forest) (forest-calls forest)))))))


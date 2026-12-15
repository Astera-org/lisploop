(in-package #:lisploop2)

;;; Equations on function-valued spaces (plan_v2c §11.2 X6).
;;; No functional extensionality axiom. A free function variable is a
;;; column of closures. A body is a column on a larger space containing
;;; the bound arguments. Only applications are compared for a law.

(defstruct function-space space leaves)

(defun function-operators ()
  "All in-scope operators taking a function argument."
  (loop for nm in (scope-names)
        when (some (lambda (d) (and (in-scope-p d) (some #'fn-type-p (opdef-args d))))
                   (gethash nm (kernel-opdefs *kernel*))) collect nm))

(defun function-rows (variables rows)
  (assert (and (= (length variables) (length (remove-duplicates variables :key #'term-head)))
               rows (every (lambda (r) (and (= (length r) (length variables))
                                            (every (lambda (v x) (value-of-type-p x (term-type v)))
                                                   variables r))) rows)))
  (make-function-space
   :space (make-space (length rows) :name :functions)
   :leaves (loop for v in variables for k from 0
                 collect (cons v (map 'simple-vector (lambda (row) (nth k row)) rows)))))

(defun frame-column (tm frame ledger)
  (multiple-value-bind (col work)
      (term-column tm (function-space-space frame)
                   (loop for (v . c) in (function-space-leaves frame) collect (cons (term-head v) c))
                   (make-hash-table :test 'eq) t)
    (charge ledger :functions (max 1 work))
    col))

(defun probe-closures (type columns ledger &key (names *grammar*) (depth 5) (budget 200000))
  "Enumerate arguments for a function-valued input without a supplied
list of functions. Separate total-on-sample from partially defined."
  (let* ((args (fresh-binders (second type) 0 nil))
         (bank (make-bank (make-space (length (first columns))) names))
         (total nil) (partial nil))
    (assert (= (length args) (length columns)))
    (mapc (lambda (v col) (add-leaf bank v col)) args columns)
    (loop for (tp . vals) in *constants* do
      (dolist (c vals) (add-constant bank (constant-entry-value c) tp)))
    (enumerate bank depth ledger budget)
    (loop for cl across (bank-all bank) for tm = (cls-term cl) for col = (cls-col cl)
          when (and (equal (third type) (cls-type cl)) (subsetp args (term-variables tm)))
            do (cond ((non-constant-col-p col) (push (lam args tm) total))
                     ((and (some #'fault-p col) (some (complement #'status-p) col)
                           (notany #'fuel-out-p col))
                      (push (lam args tm) partial))))
    (values (nreverse total) (nreverse partial))))

(defun synthesized-closures (frame type arguments names depth ledger budget)
  "Lift the function input columns over independent argument tuples, then
enumerate the body. Keep one representative per observed column for
proposals. This quotient is tied to the finite argument sample."
  (let* ((outer (function-space-space frame)) (n (space-n outer))
         (vars (fresh-binders (second type) 0 (mapcar (lambda (pair) (term-head (car pair)))
                                                      (function-space-leaves frame))))
         (space (make-space (* n (length arguments)) :name :function-bodies))
         (bank (make-bank space names))
         (home (map 'simple-vector (lambda (i) (mod i n)) (iota-vector (space-n space)))))
    (loop for (v . col) in (function-space-leaves frame) when (fn-type-p (term-type v))
          do (add-leaf bank v (reindex home col)))
    (loop for v in vars for k from 0 do
      (add-leaf bank v (coerce (loop for tuple in arguments append (make-list n :initial-element (nth k tuple)))
                               'simple-vector)))
    (let ((cut (not (eq :done (enumerate bank depth ledger budget)))))
      (values
       (loop for c across (bank-all bank) for body = (cls-term c)
          when (and (equal (cls-type c) (third type)) (eq :app (term-kind body))
                    ;; Do not count wrapping an input function in a lambda
                    ;; which immediately calls it on its parameters.
                    (not (and (eq 'call (op-name (term-head body)))
                              (eq :var (term-kind (first (term-args body))))
                              (equal vars (rest (term-args body)))))
                    (intersection vars (term-variables body)))
            collect (lam vars body))
       cut))))

(defun add-closure-candidates (bank frame arguments names depth ledger budget)
  (let ((cut nil)
        (types (remove-duplicates (mapcar (lambda (lf) (term-type (car lf))) (function-space-leaves frame))
                                  :test #'equal)))
    (dolist (tp (remove-if-not #'fn-type-p types))
      (let ((tuples (cdr (assoc (second tp) arguments :test #'equal))))
        (when tuples
          (multiple-value-bind (terms limited) (synthesized-closures frame tp tuples names depth ledger budget)
            (when limited (setf cut t))
            (dolist (tm terms)
              (push (list (term-size tm) tm (frame-column tm frame ledger))
                    (bank-late-leaves bank)))))))
    cut))

(defun test-function-equation (law frame ledger)
  "Test both programs on a common typed frame. Timeouts and a table
of all faults cannot certify agreement or supply a counterexample."
  (let* ((left (law-lhs law)) (right (law-rhs law))
         (vars (equation-variables left right))
         (valid (and (equation-context-p left right vars)
                     (every (lambda (v) (assoc v (function-space-leaves frame))) vars)))
         (a (and valid (frame-column left frame ledger)))
         (b (and valid (frame-column right frame ledger))))
    (cond ((and a b (notany #'fuel-out-p a) (notany #'fuel-out-p b)
                (some (complement #'status-p) a) (col= a b))
           (setf (law-grade law) :tested (law-certificate law) (attest :tested :function-rows left right))
           t)
          (t
           (let ((refuted (and a b (loop for x across a for y across b
                                         thereis (not (or (fuel-out-p x) (fuel-out-p y) (cell= x y)))))))
             (setf (law-grade law) (if refuted :refuted :observed) (law-certificate law) nil)
             (values nil (if refuted :refuted :undecided)))))))

(defun functional-collision (old op args free)
  (let ((lhs (app-op op (mapcar #'cls-term args))) (rhs (cls-term old)))
    (when (and (not (eq lhs rhs)) (not (fn-type-p (term-type lhs)))
               (subsetp free (term-variables lhs)) (subsetp free (term-variables rhs))
               (notany #'fuel-out-p (cls-col old)))
      (if (term< lhs rhs) (make-law rhs lhs) (make-law lhs rhs)))))

(defun equation-key (law)
  ;; A permutation of same-typed function variables does not buy a
  ;; second discovery. Deduplicate only after independently testing it.
  (let* ((sides (list (law-lhs law) (law-rhs law)))
         (free (term-variables (first sides)))
         (bindings (loop for v in free for k from 0 collect (cons v (place-var k (term-type v))))))
    (mapcar (lambda (tm) (substitute-free tm bindings)) sides)))

(defun discover-function-laws (train fresh names argument-probes ledger
                               &key (body-ops *grammar*) (body-depth 5) (depth 7) (budget 5000000))
  "Search a typed grammar for non-degenerate collisions using *all* free
variables on both sides. Validate independently on FRESH. The grammar does
not specify a pair of terms, an operator order, or a law template."
  (let* ((bank (make-bank (function-space-space train) names))
         (free (mapcar #'car (function-space-leaves train)))
         (laws nil) (tested nil) (cutoff t) (partial nil))
    (assert (and (not (eq train fresh))
                 (equal free (mapcar #'car (function-space-leaves fresh)))))
    (with-work-limit (ledger budget nil)
      (dolist (lf (function-space-leaves train)) (add-leaf bank (car lf) (cdr lf)))
      (setf partial (add-closure-candidates bank train argument-probes body-ops body-depth ledger (floor budget 4)))
      (setf (bank-on-collision bank)
            (lambda (old op args)
              (let ((law (functional-collision old op args free)))
                (when law (push law laws)))
              nil))
      (unless (eq :done (enumerate bank depth ledger (floor budget 2))) (setf partial t))
      (dolist (law (reverse laws))
        (when (test-function-equation law fresh ledger)
          (pushnew law tested :key #'equation-key :test #'equal)))
      (setf cutoff partial))
    (values (nreverse tested) (length laws) (bank-size bank) cutoff bank)))

(defun tested-templates (law)
  (let ((terms (list (law-lhs law) (law-rhs law))) (cert (law-certificate law)))
    (and (eq :tested (law-grade law)) (certificate-current-p cert)
         (eq :tested (certificate-grade cert)) (equal (certificate-statement cert) terms)
         (every (lambda (tm) (and (subsetp (term-operators tm) (scope-names))
                                  (term-in-scope-p tm))) terms)
         (stable-sort terms #'term<))))

(defun direct-equations (p)
  ;; A job with only data cannot directly instantiate a free function.
  ;; Earlier an empty route could still compete for time. Pay for the
  ;; type screen once at the root. A possible match still needs the
  ;; current certificate, scope and permission at the point of use.
  (let ((inputs (remove-duplicates (mapcar #'car (problem-leaves p))))
        (ledger (search-ledger *search*)))
    (flet ((possible (tm)
             (and (equal (term-type tm) (problem-type p))
                  (<= (term-size tm) *max-size*)
                  (place-types-fit-p (mapcar #'term-type (term-variables tm)) inputs))))
      (loop for law in *function-laws*
            do (charge ledger :functions)
            when (or (possible (law-lhs law)) (possible (law-rhs law))) collect law))))

(defun function-law-route (p)
  "A tested class provides ordered, independently checked suggestions. No
member is eliminated. Keep the ordinary bank and all other routes live."
  (let ((leaves (mapcar #'car (problem-leaves p))) (pending :new))
    (make-route
     :name :equation :bound (constantly 1) :cost (lambda () (problem-n p))
     :step
     (lambda (budget)
       (declare (ignore budget))
       (when (eq pending :new)
         (setf pending
               (loop for law in *function-laws* append
                 (loop for tm in (tested-templates law)
                       when (equal (term-type tm) (problem-type p))
                         append (loop for b in (injective-place-bindings (term-variables tm) leaves)
                                      collect (substitute-free tm b)))))
         (charge (search-ledger *search*) :functions (length pending)))
       (let ((candidate (pop pending)))
         (when (and candidate (<= (term-size candidate) *max-size*)
                    (reusable-call-p p candidate) (satisfies-p p candidate))
           (offer p candidate :alternatives (* 8 (length *function-laws*)) :strict (top-conditional-p candidate)))
         (if pending :working :exhausted))))))


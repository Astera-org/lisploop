(in-package #:lisploop2)

;;; Infer a family of type-correct *proposals*. The equations here are on
;;; types and license no equation between programs. We never use a learned
;;; operation at another type without compiling its body at that type.
(defstruct scheme signature params program original)

(defun tree-size-of-code (x)
  (if (consp x) (+ (tree-size-of-code (car x)) (tree-size-of-code (cdr x))) 1))

(defun typed-syntax (e args out ledger)
  (let ((env (mapcar #'cons (mapcar #'first (entry-params e)) args)))
    (charge ledger :inference (tree-size-of-code (entry-program e)))
    (let ((tm (ignore-errors (parse-term (entry-program e) env out))))
      (and tm (equal out (term-type tm)) tm))))

(defun operator-scheme (op)
  ;; Fresh variables per application. Keep numeric overload resolution
  ;; fixed, including the interpretation of numeric constants.
  (let* ((def (op-def op)) (type (fn-type (opdef-args def) (opdef-res def)))
         (numeric (assoc '?n (match-type (opdef-args def) (op-args op) nil)))
         (env (and numeric (list numeric))))
    (labels ((fresh (tp)
               (cond ((type-variable-p tp)
                      (or (cdr (assoc tp env))
                          (cdar (push (cons tp (gensym "?")) env))))
                     ((consp tp) (mapcar #'fresh tp))
                     (t tp))))
      (fresh type))))

(defun principal-type (tm names ledger)
  "First order type unification over concrete lexical bindings and fixed
operator declarations. A conflict or an unknown form fails closed."
  (let ((subst nil)
        (params (loop for n in names collect (cons n (gensym "?")))))
    (labels ((resolve (x)
               (charge ledger :inference)
               (cond ((consp x) (mapcar #'resolve x))
                     ((and (type-variable-p x) (assoc x subst)) (resolve (cdr (assoc x subst))))
                     (t x)))
             (occurs (x y)
               (or (eq x y) (and (consp y) (some (lambda (part) (occurs x part)) y))))
             (bind-one (x y)
               (when (occurs x y) (return-from principal-type nil))
               (push (cons x y) subst))
             (unify (a b)
               (let ((x (resolve a)) (y (resolve b)))
                 (cond ((equal x y))
                       ((type-variable-p x) (bind-one x y))
                       ((type-variable-p y) (bind-one y x))
                       ((and (consp x) (consp y) (= (length x) (length y)))
                        (mapc #'unify x y))
                       (t (return-from principal-type nil)))))
             (walk (node env)
               (charge ledger :inference)
               (case (term-kind node)
                 (:var (or (cdr (assoc (term-head node) env)) (return-from principal-type nil)))
                 (:const (term-type node))
                 (:lam (let ((vars (loop for v in (term-head node) collect (cons (term-head v) (gensym "?")))))
                         (fn-type (mapcar #'cdr vars) (walk (term-body node) (append vars env)))))
                 (:app (let ((signature (operator-scheme (term-head node))))
                         (loop for arg in (term-args node) for pattern in (second signature)
                               do (unify (walk arg env) pattern))
                         (third signature)))
                 (otherwise (return-from principal-type nil)))))
      (resolve (fn-type (mapcar #'cdr params) (walk tm params))))))

(defun infer-scheme (entry ledger)
  (let* ((params (mapcar #'first (entry-params entry)))
         (args (mapcar #'second (entry-params entry))) (out (entry-returns entry))
         (tm (typed-syntax entry args out ledger))
         (sig (and tm (principal-type tm params ledger))))
    (when (and sig (= (length params) (length (remove-duplicates params)))
               (not (eq :fail (match-type sig (fn-type args out) nil))))
      (make-scheme :signature sig :params params :program (copy-tree (entry-program entry)) :original tm))))

(defun same-spelling-p (source proposed ledger)
  (charge ledger :inference)
  (and (eq (term-kind source) (term-kind proposed))
       (case (term-kind source)
         (:const (and (equal (term-type source) (term-type proposed))
                      (cell= (term-head source) (term-head proposed))))
         (:var (eq (term-head source) (term-head proposed)))
         (:lam (and (equal (mapcar #'term-head (term-head source))
                           (mapcar #'term-head (term-head proposed)))
                    (same-spelling-p (term-body source) (term-body proposed) ledger)))
         (:app (and (eq (op-def (term-head source)) (op-def (term-head proposed)))
                    (every (lambda (s p) (same-spelling-p s p ledger)) (term-args source) (term-args proposed)))))))

(defun scheme-entry (scheme signature name ledger)
  (charge ledger :inference)
  (when (and (ground-type-p signature) (not (eq :fail (match-type (scheme-signature scheme) signature nil))))
    (destructuring-bind (tag args out) signature
      (declare (ignore tag))
      (let* ((e (make-entry :name name :params (mapcar #'list (scheme-params scheme) args) :returns out
                            :program (copy-tree (scheme-program scheme)) :origin :abstract))
             (tm (typed-syntax e args out ledger)))
        (when (and tm (same-spelling-p (scheme-original scheme) tm ledger)) e)))))

(defun wider-type-p (broad narrow ledger)
  ;; MATCH-TYPE binds only the left side. Type variables on the right
  ;; are rigid atoms. Generated symbols are disjoint between derivations.
  (charge ledger :inference 2)
  (and (not (eq :fail (match-type broad narrow nil)))
       (eq :fail (match-type narrow broad nil))))

(defun grounded-signatures (scheme inputs output ledger &optional (limit 128))
  "Instantiate only where the visible types determine all parameters.
Each data argument uses a distinct input slot, as in PULLBACK-AST-FIBER.
A cap bounds matching even when many assignments lead to the same type."
  (let* ((sig (scheme-signature scheme)) (args (second sig))
         (data (remove-if #'fn-type-p args))
         (env (match-type (third sig) output nil)) (out nil))
    (labels ((extend (params types bindings)
               (when (and (not (eq :fail bindings)) (plusp limit))
                 (charge ledger :inference)
                 (if params
                     (loop for tail on types for x = (car tail) while (plusp limit) do
                       (charge ledger :inference)
                       (decf limit)
                       (extend (cdr params) (remove x types :count 1)
                               (match-type (car params) x bindings)))
                     (let ((type (partial-substitute sig bindings)))
                       (when (ground-type-p type) (pushnew type out :test #'equal)))))))
      (when (and (= 1 (count-if #'fn-type-p args)) data)
        (extend data inputs env))
      (nreverse out))))


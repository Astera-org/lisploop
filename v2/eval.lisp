(in-package #:lisploop2)

;;; The evaluator: the value of one term in one environment.
;;;
;;; This is the reference semantics of the object language, and it is how a finished program is
;;; run on a row: for the verification of every finished program at the root, and for held-out
;;; rows. The store evaluates by column instead (store.lisp). The two share only the cell
;;; functions of the operators, and a test contract requires that they agree.
;;;
;;; Metering. Every application costs one unit, counted in *SPENT* before the operator runs. An
;;; evaluation that would pass *FUEL* yields the out-of-fuel cell instead of a value. A status
;;; propagates through every strict operator, so a fault or a cut-off anywhere inside a term is
;;; the value of the whole term, unless a TRY or an IF branch that is not taken hides it.

(defun ev-strict-call (op args env)
  (let ((values '()))
    (dolist (arg args (apply (op-fn op) (nreverse values)))
      (let ((v (ev arg env)))
        (when (status-p v) (return v))
        (push v values)))))

(defun ev-app (term env)
  (when (> (incf *spent*) *fuel*) (return-from ev-app *fuel-out*))
  (let ((op (term-head term)) (args (term-args term)))
    (case (op-name op)
      (if (let ((g (ev (first args) env)))
            (cond ((status-p g) g)
                  (g (ev (second args) env))
                  (t (ev (third args) env)))))
      (try (let ((v (ev (first args) env)))
             (if (fault-p v) (ev (second args) env) v)))
      (t (ev-strict-call op args env)))))

(defun ev (term env)
  "The value of TERM, or a status. ENV is an alist from variable names to values."
  (ecase (term-kind term)
    (:const (term-head term))
    (:var (cdr (or (assoc (term-head term) env) (error "Unbound variable ~a" (term-head term)))))
    (:lam (let ((params (mapcar #'term-head (term-head term))) (body (term-body term)))
            (make-fnval (list term env) (length params)
                        (lambda (&rest values) (ev body (pairlis params values env))))))
    (:hole (let ((val (cdr (or (assoc (term-head term) env)
                               (error "A hole that is not filled has no value: ~a" term)))))
             (if (functionp val) (funcall val env) val)))
    (:app (ev-app term env))))

(defun make-closure (lam env)
  "The function cell for a lambda term LAM closed over ENV."
  (ev lam env))

(defun run-term (term env &key (fuel 1000000))
  "Evaluate TERM in ENV with a fuel limit. Returns the value or status, and the work spent."
  (let ((*spent* 0) (*fuel* fuel))
    (let ((value (ev term env)))
      (values value *spent*))))

;;; --- library functions: operators defined by a term ---
;;;
;;; Futamura's first projection for DEFINE-FUNCTION and DEFINE-ENTRY
;;; (docs/coarsening_physics_and_biology.md §3.4 Exp 1 & §4.2 Stage 1):
;;; lowers a parsed TERM to an SBCL native closure with inline *SPENT* / *FUEL* metering,
;;; exact STATUS-P / FAULT-P short-circuiting, and FNVAL closure naming.

(declaim (ftype function emit-compiled-term))

(defun emit-strict-call (fn rem smap eform &optional acc)
  (if (null rem)
      `(funcall ,fn ,@(reverse acc))
      (let ((v (gensym "A")))
        `(let ((,v ,(emit-compiled-term (first rem) smap eform)))
           (if (status-p ,v) ,v ,(emit-strict-call fn (rest rem) smap eform (cons v acc)))))))

(defun emit-compiled-term (tm smap eform)
  (ecase (term-kind tm)
    (:const `',(term-head tm))
    (:var (or (cdr (assoc (term-head tm) smap :test #'eq))
              (error "Unbound variable ~a" (term-head tm))))
    (:lam (let* ((ls (mapcar #'term-head (term-head tm)))
                 (lg (mapcar (lambda (s) (gensym (symbol-name s))) ls))
                 (nef `(pairlis ',ls (list ,@lg) ,eform))
                 (body (term-body tm)))
            `(make-fnval (list ',tm ,eform) ,(length ls)
                         (lambda ,lg
                           (declare (ignorable ,@lg))
                           ,(emit-compiled-term body (append (mapcar #'cons ls lg) smap) nef)))))
    (:app (let ((op (term-head tm)) (args (term-args tm)))
            `(if (> (incf *spent*) *fuel*)
                 *fuel-out*
                 ,(case (op-name op)
                    (if (let ((g (gensym "G")))
                          `(let ((,g ,(emit-compiled-term (first args) smap eform)))
                             (cond ((status-p ,g) ,g)
                                   (,g ,(emit-compiled-term (second args) smap eform))
                                   (t ,(emit-compiled-term (third args) smap eform))))))
                    (try (let ((v (gensym "V")))
                           `(let ((,v ,(emit-compiled-term (first args) smap eform)))
                              (if (fault-p ,v) ,(emit-compiled-term (second args) smap eform) ,v))))
                    (t (if (op-strict op)
                           (emit-strict-call (op-fn op) args smap eform)
                           `(funcall ,(op-fn op)
                                     ,@(mapcar (lambda (a) (emit-compiled-term a smap eform)) args))))))))))

(defun compile-term-fn (program params)
  "Compile parsed TERM over PARAMS into a cell-exact native closure (Stage 1, §4.2)."
  (let* ((pgs (loop for p in params collect (gensym (symbol-name p))))
         (smap (mapcar #'cons params pgs))
         (e0 `(pairlis ',params (list ,@pgs))))
    (handler-bind ((style-warning #'muffle-warning)
                   (sb-ext:compiler-note #'muffle-warning))
      (compile nil
               `(lambda ,pgs
                  (declare (ignorable ,@pgs))
                  ,(emit-compiled-term program smap e0))))))

(defun canonical-body-digest-sexp (body params types)
  "Alpha-canonicalize BODY's formal PARAMS to %D0, %D1, ... so semantic digests are parameter-name-invariant."
  (let ((subst (loop for p in params for tp in types for k from 0
                     collect (cons (var p tp) (var (intern (format nil "%D~d" k) '#:lisploop2) tp)))))
    (term->sexp (substitute-term body subst))))

(defun define-compiled-op (name params types body-sexp &key expected library)
  "Parse BODY-SEXP under any schematic type variables in TYPES/EXPECTED, compile natively (once when
ground, or per concrete BINDINGS when polymorphic), and install NAME with its deterministic digest."
  (let* ((*rigid-type-vars* (type-variables (cons expected types)))
         (body (parse-term body-sexp (mapcar #'cons params types) expected))
         (res-type (term-type body))
         (poly-p (not (every #'ground-type-p types)))
         (requires (term-definitions body))
         (cbody (canonical-body-digest-sexp body params types)))
    (unless (subsetp (type-variables res-type) (type-variables types))
      (error "Unbound return type variable in ~a: ~s -> ~s" name types res-type))
    (let ((def (if poly-p
                   (define-op name types res-type
                     (lambda (bindings)
                       (compile-term-fn (instantiate-term-types body bindings) params))
                     :library library :requires requires :body cbody)
                   (let ((fn (compile-term-fn body params)))
                     (define-op name types res-type
                       (lambda (bindings) (declare (ignore bindings)) fn)
                       :library library :requires requires :body cbody)))))
      (values body def requires))))

(defun define-function (name params types body-sexp)
  "Define the operator NAME as the function of PARAMS, of the given TYPES, whose value is the
term written BODY-SEXP. Applying it costs what evaluating its body costs."
  (values (define-compiled-op name params types body-sexp)))

(defun primitive-fnval (name &rest arg-types)
  "The function value that applies the operator NAME at ARG-TYPES: how a library function or a
primitive is passed as an argument. A strict operator passes a status through; IF and TRY, which
are not strict, see every argument as they do in a term."
  (let ((op (find-op name arg-types)))
    (make-fnval name (op-arity op)
                (if (op-strict op)
                    (lambda (&rest values)
                      (let ((bad (find-if #'status-p values)))
                        (or bad (apply (op-fn op) values))))
                    (op-fn op)))))

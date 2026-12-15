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

(defun make-closure (term env)
  "The function value of the lambda TERM in ENV."
  (let ((params (mapcar #'term-head (term-head term))) (body (term-body term)))
    (make-fnval (list term env) (length params)
                (lambda (&rest values) (ev body (pairlis params values env))))))

;;; --- energy: what an evaluation costs when the cost of an operation depends on its values ---
;;;
;;; The work counted above is one unit for each application, whatever it is applied to. On
;;; hardware the cost of an operation grows with the length of its operands: wires and gates are
;;; charged in proportion to the bits moved. The meter below counts that, in the bit-cost model
;;; (the logarithmic cost criterion of the random-access machine):
;;;   a constant or an integer variable   the bits of its value, each time it is read
;;;   + - < =                             the bits of the longer operand
;;;   * / mod                             the product of the bits of the two operands
;;;   at                                  the bits of an address into the sequence, and the bits
;;;                                       of the element moved
;;;   length                              the bits of the result
;;;   if                                  one, for the choice; only the branch taken is run
;;; A sequence costs the sum of its elements. What a loop does is counted as it is done, so a
;;; fold over a long sequence costs in proportion to its length. It is a meter for measurement
;;; (gates/energy.lisp): nothing in a search reads it.

(defvar *energy* nil "When a cons, the energy of what is evaluated is added to its car.")

(defun value-bits (value)
  "The bits it takes to hold VALUE: an integer's length and its sign, the sum over the elements
of a sequence or a tuple, and one for anything else."
  (cond ((integerp value) (1+ (integer-length (abs value))))
        ((simple-vector-p value) (let ((sum 0)) (loop for v across value do (incf sum (value-bits v))) sum))
        ((consp value) (reduce #'+ (mapcar #'value-bits value)))
        (t 1)))

(defun operation-energy (name args result)
  (case name
    ((+ - < =) (reduce #'max (mapcar #'value-bits args)))
    ((* / mod) (* (value-bits (first args)) (value-bits (second args))))
    (at (+ (max 1 (integer-length (length (first args)))) (value-bits result)))
    (length (value-bits result))
    (t 0)))

(defun term-energy (term env &key (fuel 1000000))
  "Evaluate TERM in ENV. Returns its value and the energy of the evaluation."
  (let ((*energy* (list 0)))
    (let ((value (run-term term env :fuel fuel)))
      (values value (car *energy*)))))

(defun ev-strict-call (op args env)
  (let ((values '()))
    (dolist (arg args)
      (let ((v (ev arg env)))
        (when (status-p v) (return-from ev-strict-call v))
        (push v values)))
    (setf values (nreverse values))
    (let ((result (apply (op-fn op) values)))
      (if *energy* (incf (car *energy*) (operation-energy (op-name op) values result)))
      result)))

(defun ev-app (term env)
  (when (> (incf *spent*) *fuel*) (return-from ev-app *fuel-out*))
  (let ((op (term-head term)) (args (term-args term)))
    (case (op-name op)
      (if (let ((g (ev (first args) env)))
            (if *energy* (incf (car *energy*)))
            (cond ((status-p g) g)
                  (g (ev (second args) env))
                  (t (ev (third args) env)))))
      (try (let ((v (ev (first args) env)))
             (if (fault-p v) (ev (second args) env) v)))
      (t (ev-strict-call op args env)))))

(defun ev (term env)
  "The value of TERM, or a status. ENV is an alist from variable names to values."
  (ecase (term-kind term)
    (:const (if *energy* (incf (car *energy*) (value-bits (term-head term))))
            (term-head term))
    (:var (let ((bound (or (assoc (term-head term) env)
                           (error "Unbound variable ~a" (term-head term)))))
            (if *energy* (incf (car *energy*) (if (integerp (cdr bound)) (value-bits (cdr bound)) 1)))
            (cdr bound)))
    (:lam (make-closure term env))
    ;; A synthesis requirement binds the typed hole itself. Direct VM
    ;; callers can still supply a named answer to an explicit hole.
    (:hole (let ((bound (or (assoc term env) (assoc (term-head term) env)
                            (error "A hole that is not filled has no value: ~a" term))))
             (if (functionp (cdr bound)) (funcall (cdr bound) env) (cdr bound))))
    (:app (ev-app term env))))

(defvar *verification-ledger* nil
  "Optional enclosing experiment account, active during the post-search checks.")

(defun run-term (term env &key (fuel 1000000))
  "Evaluate TERM in ENV with a fuel limit. Returns the value or status, and the work spent."
  (let ((*spent* 0) (*fuel* fuel))
    (let ((value (ev term env)))
      (when *verification-ledger* (charge *verification-ledger* :verify (1+ *spent*)))
      (values value *spent*))))

;;; --- library functions: operators defined by a term ---
;;;
;;; Futamura's first projection for DEFINE-FUNCTION and DEFINE-ENTRY
;;; (docs/coarsening_physics_and_biology.md §3.4 Exp 1 & §4.2 Stage 1):
;;; lowers a parsed TERM to an SBCL native closure with inline *SPENT* / *FUEL* metering,
;;; exact STATUS-P / FAULT-P short-circuiting, FNVAL closure naming, and *ENERGY* fallback.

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
                           (if *energy* (ev ',body ,nef) ,(emit-compiled-term body (append (mapcar #'cons ls lg) smap) nef))))))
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
                  (if *energy*
                      (ev ',program ,e0)
                      ,(emit-compiled-term program smap e0)))))))

(defun define-function (name params types body-sexp)
  "Define the operator NAME as the function of PARAMS, of the given TYPES, whose value is the
term written BODY-SEXP. Applying it costs what evaluating its body costs."
  (let* ((env (mapcar #'cons params types))
         (body (parse-term body-sexp env))
         (fn (compile-term-fn body params)))
    (define-op name types (term-type body)
      (lambda (bindings) (declare (ignore bindings)) fn)
      :requires (term-definitions body))
    body))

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
                    (op-fn op))
                op)))

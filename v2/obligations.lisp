(in-package #:lisploop2)

(defconstant +demand-fuel+ 100000)

(defstruct call-plan entry data pattern frame level fixed template)

(defun observed-primitive (tm)
  (when (and (eq (term-kind tm) :app)
             (member (op-def (term-head tm)) *response-primitives*))
    (op-name (term-head tm))))

(defun demand-input (inputs env)
  (map 'simple-vector
       (lambda (x)
         (case (term-kind x)
           (:const (term-head x))
           (:var (let ((entry (assoc (term-head x) env)))
                   (unless (and entry (value-of-type-p (cdr entry) (term-type x)))
                     (throw 'forest-limit :unsupported))
                   (cdr entry)))))
       inputs))

;;; A sequence equality can determine intermediate observations even
;;; when the function producing each of them calls several open slots.
;;; See "How much of a counterexample is necessary?" in the
;;; v2_reflective_search protocol.
(defvar *step-meter* nil)
(defstruct step-test context output target bindings step marker positions)

(defun forced-steps (bindings pattern context ledger tm)
  ;; Apply only to the exact ground root equality. No surrounding
  ;; recovery or condition may reinterpret the first mismatch.
  (let* ((lhs (first (term-args context))) (rhs (second (term-args context)))
         (op (when tm (observed-primitive tm))) (args (when tm (term-args tm)))
         (step (second args)))
    (when (and (eq (observed-primitive context) '=) (eq pattern lhs)
               (eq :var (term-kind rhs)) (member op '(tabulate where scan))
               (every (lambda (d) (member d *response-primitives*)) (term-definitions tm))
               (every (lambda (b) (member (term-kind (cdr b)) '(:lam :var))) bindings)
               (member (term-kind step) '(:lam :var))
               ;; Each call of STEP has known arguments if every
               ;; preceding output is correct. No callback may affect
               ;; the length, initial state or input sequence directly.
               (notany (lambda (a) (some (lambda (v) (fn-type-p (term-type v))) (term-variables a)))
                       (cons (first args) (cddr args))))
      (charge ledger :slice (+ (ceiling (term-size tm)) (length bindings)))
      (let* ((name (gensym "STEP")) (actual (copy-list args)))
        (setf (second actual) (var name (term-type step)))
        (make-step-test :context context :target (term-head rhs) :step step :marker name
                        :output (app-op (term-head tm) actual) :positions (eq op 'where)
                        :bindings bindings)))))

;;; A claim holds in every satisfying completion. All earlier
;;; answers required by the constructor would have to be correct,
;;; hence the inputs at this step are forced. Save data and terms
;;; only. No handler, closure environment or ledger escapes.
;;; A full requirement expects T. A forced intermediate observation
;;; can expect any ground value, including NIL.
(defstruct obligation test row columns inputs (wanted t))

(defun step-bindings (test env)
  (loop for (key . actual) in (step-test-bindings test)
        collect (cons key (ev actual env))))

(defun check-steps (test env replies ledger row columns)
  ;; Reuse the constructor and the original step function. Only a
  ;; necessary observation can fail here. CONFIRM-DEMAND verifies
  ;; each successful substitution in the original program.
  (let* ((desired (cdr (assoc (step-test-target test) env)))
         (local (step-bindings test env)) (fn (ev (step-test-step test) local))
         (where (step-test-positions test)) (index 0) (emitted 0) cut claim)
    (charge ledger :slice (1+ (length local)))
    (when *step-meter* (charge *step-meter* :rows))
    (flet ((observe (&rest inputs)
             ;; Each tabulated value or new accumulator is one output.
             ;; WHERE decides whether the input position is emitted.
             (let* ((more (< emitted (length desired)))
                    (next (and more (svref desired emitted)))
                    (wanted (if where (eql next index) next))
                    (prior (funcall replies))
                    (v (apply (fnval-fn fn) inputs)))
               (charge ledger :slice)
               (when *step-meter* (charge *step-meter* :seen))
               (cond ((fuel-out-p v) v)
                     ((and (or more where) (cell= v wanted))
                      (incf index)
                      (when (or (not where) v) (incf emitted))
                      v)
                     (t
                      (when *step-meter* (charge *step-meter* :mismatch))
                      (case *observe-steps*
                        (:slice (setf cut prior))
                        (:predicate
                         (when (or where more)
                           (charge ledger :claim (+ 1 (length inputs) (length columns)))
                           (setf claim (make-obligation :test test :row row :columns columns
                                                      :inputs inputs :wanted wanted)))))
                      ;; The constructor propagates this immediately.
                      ;; No TRY encloses it. No synthetic fault enters
                      ;; the list of replies from the unknown functions.
                      (make-fault 'step-observation nil))))))
      (let ((marked (make-fnval (fnval-name fn) (fnval-arity fn) #'observe)))
        ;; Charge the outer equality and library call too.
        (multiple-value-bind (out work)
            (run-term (step-test-output test) (acons (step-test-marker test) marked local)
                      :fuel (- +demand-fuel+ 2))
          (when (and cut *step-meter*) (charge *step-meter* :discarded (length cut)))
          (values (if (status-p out) out (cell= out desired)) (+ 2 work) cut claim))))))

(defun failed-row (context row columns ledger)
  ;; Keep the already checked Boolean term and the data. No evaluator
  ;; closure escapes its row. See "Reusing one row when an answer
  ;; changes" in docs/v2_reflective_search.md.
  (charge ledger :premise 3)
  (make-obligation :test context :row row :columns columns))

(defun refutes-obligation-p (claim path ledger)
  "Interpret a necessary check on a partial assignment. The first
unbound call leaves the class open. A handled fault can still satisfy
the requirement. Fuel exhaustion proves nothing."
  (let* ((test (obligation-test claim)) (step (step-test-p test))
         (columns (obligation-columns claim)) (kind (if step :claim :premise))
         (*spent* 0) (*fuel* +demand-fuel+) (escape (gensym)))
    (when (and step *step-meter*) (charge *step-meter* :replay))
    (flet ((reader (index inputs)
             (lambda (env)
               (charge ledger kind (+ 1 (length inputs) (length path)))
               (let* ((question (cons index (demand-input inputs env)))
                      (answer (assoc question path :test #'cell=)))
                 (unless answer (throw escape nil))
                 (cdr answer)))))
      (charge ledger kind (+ 1 (if step (length (step-test-bindings test)) 0) (length columns)))
      (unwind-protect
           (catch escape
             (let* ((handlers (loop for (slot inputs) in columns for i from 0
                                    collect (cons slot (reader i inputs))))
                    (env (nconc handlers (obligation-row claim)))
                    (value (if step
                               (apply #'apply-fn (ev (step-test-step test) (step-bindings test env))
                                      (obligation-inputs claim))
                               (ev test env))))
               (when (or (fault-p value)
                         (and (not (status-p value)) (not (cell= value (obligation-wanted claim)))))
                 (when (and step *step-meter*) (charge *step-meter* :excluded))
                 t)))
        (charge ledger kind *spent*)))))

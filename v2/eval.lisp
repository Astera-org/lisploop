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

(declaim (ftype function ev make-osr-ev-fnval emit-compiled-term ensure-adaptive-term-fn
                build-fast-node ensure-compiled-lam-maker update-jit-pid!))

(defun type-contains-fn-p (type)
  "True when TYPE contains a function type (:FN ...), so an FNVAL may escape in a return value."
  (when (consp type)
    (or (eq :fn (first type))
        (case (first type)
          ((:seq :term :fiber) (type-contains-fn-p (second type)))
          (:tuple (some #'type-contains-fn-p (rest type)))))))

(defun type-contains-fn-or-term-p (type)
  (when (consp type)
    (or (member (first type) '(:fn :term :row) :test #'eq)
        (case (first type)
          ((:seq :fiber) (type-contains-fn-or-term-p (second type)))
          (:tuple (some #'type-contains-fn-or-term-p (rest type)))))))

(defun term-needs-fnval-env-p (program)
  "True when an FNVAL built inside PROGRAM can escape as a value or be logged by EXPERIMENT."
  (or (type-contains-fn-p (term-type program))
      (some (lambda (d) (eq 'experiment (opdef-name d))) (term-definitions program))))

(defun term-has-local-const-p (tm)
  (ecase (term-kind tm)
    (:const (type-contains-fn-or-term-p (term-type tm)))
    (:var nil)
    (:hole t)
    (:lam (term-has-local-const-p (term-body tm)))
    (:app (some #'term-has-local-const-p (term-args tm)))))

(defun term-shareable-compiled-p (program)
  "True when PROGRAM's compiled closure needs no kernel-local TERM pointers or FNVAL alists."
  (and (null (term-holes program))
       (not (term-needs-fnval-env-p program))
       (not (term-has-local-const-p program))))

(defun term-ast-node-count (tm)
  (ecase (term-kind tm)
    ((:const :var :hole) 1)
    (:lam (1+ (term-ast-node-count (term-body tm))))
    (:app (1+ (loop for a in (term-args tm) sum (term-ast-node-count a))))))

(defun term-small-binder-free-p (tm &optional (limit 6))
  "True when TM has no lambdas and at most LIMIT AST nodes (cheaper to run directly in EV)."
  (let ((rem limit))
    (labels ((walk (node)
               (and (not (eq :lam (term-kind node)))
                    (>= (decf rem) 0)
                    (or (not (eq :app (term-kind node)))
                        (every #'walk (term-args node))))))
      (walk tm))))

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
            (if (and *use-jit-pid* (null (term-holes body)) (not (term-needs-fnval-env-p body))
                     (not (term-has-local-const-p body)))
                (make-osr-ev-fnval term params body env)
                (make-fnval (list term env) (length params)
                            (lambda (&rest values) (ev body (pairlis params values env)))))))
    (:hole (let ((val (cdr (or (assoc (term-head term) env)
                               (error "A hole that is not filled has no value: ~a" term)))))
             (if (functionp val) (funcall val env) val)))
    (:app (ev-app term env))))

(defun make-closure (lam env)
  "The function cell for a lambda term LAM closed over ENV."
  (if (and (null env) *kernel*)
      (let ((key (cons :closed-fnval (term-id lam)))
            (tbl (kernel-fnval-pools *kernel*)))
        (or (gethash key tbl)
            (setf (gethash key tbl) (ev lam nil))))
      (ev lam env)))

(defun run-term (term env &key (fuel 1000000))
  "Evaluate TERM in ENV with a fuel limit. Returns the value or status, and the work spent."
  (let ((*spent* 0) (*fuel* fuel))
    (let ((value (ev term env)))
      (when *kernel*
        (incf (jit-ev-cells (kernel-jit-state *kernel*)) *spent*))
      (values value *spent*))))

;;; --- Tier-2 Native Compiler + Alpha-Canonical De-Bruijn Cache ---
;;;
;;; Futamura's first projection for DEFINE-FUNCTION, DEFINE-ENTRY, and hot runtime terms
;;; (docs/coarsening_physics_and_biology.md §3.4 Exp 1 & §4.2 Stage 1):
;;; lowers a parsed TERM to an SBCL native closure with inline *SPENT* / *FUEL* metering,
;;; exact STATUS-P / FAULT-P short-circuiting, and zero PAIRLIS consing whenever no FNVAL escapes.

(defun emit-strict-call (fn rem smap eform need-env &optional acc)
  (if (null rem)
      `(funcall ,fn ,@(reverse acc))
      (let ((v (gensym "A")))
        `(let ((,v ,(emit-compiled-term (first rem) smap eform need-env)))
           (if (status-p ,v) ,v ,(emit-strict-call fn (rest rem) smap eform need-env (cons v acc)))))))

(defun term-has-lam-p (tm)
  (or (eq :lam (term-kind tm)) (some #'term-has-lam-p (term-args tm))))

(defun emit-compiled-term (tm smap eform &optional (need-env t))
  (ecase (term-kind tm)
    (:const `',(term-head tm))
    (:var (or (cdr (assoc (term-head tm) smap :test #'eq))
              (error "Unbound variable ~a" (term-head tm))))
    (:lam (let* ((ls (mapcar #'term-head (term-head tm)))
                 (lg (mapcar (lambda (s) (gensym (symbol-name s))) ls))
                 (body (term-body tm))
                 (nsmap (append (mapcar #'cons ls lg) smap)))
            (if (not need-env)
                `(make-fnval :closure ,(length ls)
                             (lambda ,lg
                               (declare (ignorable ,@lg))
                               ,(emit-compiled-term body nsmap nil nil)))
                `(make-fnval (list ',tm ,eform) ,(length ls)
                             (lambda ,lg
                               (declare (ignorable ,@lg))
                               ,(if (term-has-lam-p body)
                                    (let ((es (gensym "E")))
                                      `(let ((,es (pairlis ',ls (list ,@lg) ,eform)))
                                         (declare (ignorable ,es))
                                         ,(emit-compiled-term body nsmap es t)))
                                    (emit-compiled-term body nsmap nil nil)))))))
    (:app (let ((op (term-head tm)) (args (term-args tm)))
            `(if (> (incf *spent*) *fuel*)
                 *fuel-out*
                 ,(case (op-name op)
                    (if (let ((g (gensym "G")))
                          `(let ((,g ,(emit-compiled-term (first args) smap eform need-env)))
                             (cond ((status-p ,g) ,g)
                                   (,g ,(emit-compiled-term (second args) smap eform need-env))
                                   (t ,(emit-compiled-term (third args) smap eform need-env))))))
                    (try (let ((v (gensym "V")))
                           `(let ((,v ,(emit-compiled-term (first args) smap eform need-env)))
                              (if (fault-p ,v) ,(emit-compiled-term (second args) smap eform need-env) ,v))))
                    (t (if (op-strict op)
                           (emit-strict-call (op-fn op) args smap eform need-env)
                           `(funcall ,(op-fn op)
                                     ,@(mapcar (lambda (a) (emit-compiled-term a smap eform need-env))
                                               args))))))))))

(defun compile-term-fn (program params)
  "Compile parsed TERM over PARAMS into a cell-exact native closure (Stage 1, §4.2)."
  (let* ((pgs (loop for p in params collect (gensym (symbol-name p))))
         (smap (mapcar #'cons params pgs))
         (need-env (term-needs-fnval-env-p program))
         (keep-env (and need-env (term-has-lam-p program)))
         (e0 (if keep-env (gensym "E0") nil))
         (bform (emit-compiled-term program smap e0 need-env))
         (saved-spent *spent*)
         (saved-fuel *fuel*))
    (prog1
        (handler-bind ((style-warning #'muffle-warning)
                       (sb-ext:compiler-note #'muffle-warning))
          (compile nil
                   `(lambda ,pgs
                      (declare (ignorable ,@pgs))
                      ,(if keep-env
                           `(let ((,e0 (pairlis ',params (list ,@pgs))))
                              (declare (ignorable ,e0))
                              ,bform)
                           bform))))
      (setf *spent* saved-spent *fuel* saved-fuel))))

(defun cache-const-key (val)
  "Normalize vector/cons constant payloads so EQUAL hash lookups hit deterministically."
  (cond ((simple-vector-p val) (cons :vec (map 'list #'cache-const-key val)))
        ((consp val) (cons (cache-const-key (car val)) (cache-const-key (cdr val))))
        (t val)))

(defun de-bruijn-term-key (tm env-syms)
  "Alpha-canonical, kernel-independent structural key using lexical de-Bruijn indices and OPDEF digests."
  (ecase (term-kind tm)
    (:const (list :c (cache-const-key (term-head tm)) (term-type tm)))
    (:var (list :v (or (position (term-head tm) env-syms :test #'eq)
                       (error "Unbound variable ~a" (term-head tm)))))
    (:hole (list :h (term-head tm)))
    (:lam (let ((ls (mapcar #'term-head (term-head tm))))
            (list :l (mapcar #'term-type (term-head tm))
                  (de-bruijn-term-key (term-body tm) (append ls env-syms)))))
    (:app (let ((op (term-head tm)))
            (list* :a (op-name op) (opdef-digest (op-def op)) (op-args op)
                   (mapcar (lambda (a) (de-bruijn-term-key a env-syms)) (term-args tm)))))))

(defun compiled-term-cache-key (program params)
  (if (term-shareable-compiled-p program)
      (list :db (length params) (term-type program) (de-bruijn-term-key program params))
      (list :local params (term-id program)
            (loop for d in (term-definitions program :direct t) collect (opdef-digest d)))))

(defun lookup-compiled-term-fn (program params)
  (values (gethash (compiled-term-cache-key program params) (kernel-compiled-terms *kernel*))))

(defun ensure-compiled-term-fn (program params)
  "Return a cached cell-exact native closure for PROGRAM over PARAMS in *KERNEL*."
  (let ((key (compiled-term-cache-key program params))
        (tbl (kernel-compiled-terms *kernel*)))
    (or (gethash key tbl)
        (setf (gethash key tbl) (compile-term-fn program params)))))

(defun compile-lam-maker-fn (lam-tm env-syms)
  "Compile a native closure factory (LAMBDA (FRAME) (LAMBDA (A0 ...) BODY)) for mid-row lambda OSR."
  (let* ((fgs (gensym "FRAME"))
         (free-syms (mapcar #'term-head (term-variables lam-tm)))
         (seen '()) (bindings '()) (smap '()))
    (loop for sym in env-syms for idx fixnum from 0
          unless (member sym seen :test #'eq) do
            (push sym seen)
            (when (member sym free-syms :test #'eq)
              (let ((g (gensym (symbol-name sym))))
                (push `(,g (svref ,fgs ,idx)) bindings)
                (push (cons sym g) smap))))
    (let* ((ls (mapcar #'term-head (term-head lam-tm)))
           (lg (mapcar (lambda (s) (gensym (symbol-name s))) ls))
           (nsmap (append (mapcar #'cons ls lg) smap))
           (bform (emit-compiled-term (term-body lam-tm) nsmap nil nil))
           (saved-spent *spent*)
           (saved-fuel *fuel*))
      (prog1
          (handler-bind ((style-warning #'muffle-warning)
                         (sb-ext:compiler-note #'muffle-warning))
            (compile nil
                     `(lambda (,fgs)
                        (declare (ignorable ,fgs))
                        (let ,(nreverse bindings)
                          (declare (ignorable ,@(mapcar #'first bindings)))
                          (lambda ,lg
                            (declare (ignorable ,@lg))
                            ,bform)))))
        (setf *spent* saved-spent *fuel* saved-fuel)))))

(defun ensure-compiled-lam-maker (lam-tm env-syms)
  (let* ((key (list :lam-db (length env-syms) (term-type lam-tm) (de-bruijn-term-key lam-tm env-syms)))
         (tbl (kernel-compiled-terms *kernel*)))
    (or (gethash key tbl)
        (progn
          (when *kernel*
            (let ((js (kernel-jit-state *kernel*)))
              (incf (jit-compiles js))
              (incf (jit-win-compile-cost js) (* 900 (max 6 (term-ast-node-count lam-tm))))))
          (setf (gethash key tbl) (compile-lam-maker-fn lam-tm env-syms))))))

;;; --- Tier-1 Fast De-Bruijn Vector Closure Lowering + Micro-Macro JIT PID Controller ---

(defstruct (adaptive-entry (:conc-name aent-))
  key
  (ast-nodes 4 :type fixnum)
  (spent 0 :type fixnum)
  (post-compile-spent 0 :type fixnum)
  (compile-cost 3600 :type fixnum)
  fast-fn
  native-fn)

(defun note-jit-interp-cells! (js delta)
  (when (plusp delta)
    (incf (jit-fast-cells js) delta)
    (when (>= (incf (jit-win-interp-cells js) delta) 200000)
      (update-jit-pid! *kernel*))))

(defun note-jit-native-cells! (js delta)
  (when (plusp delta)
    (incf (jit-native-cells js) delta)
    (incf (jit-win-native-cells js) delta)))

(defun update-jit-pid! (&optional (kernel *kernel*))
  "Closed-loop ski-rental PID regulation of the Tier-2 compilation threshold THETA(t)."
  (when (and kernel (eq t *use-jit-pid*))
    (let* ((js (kernel-jit-state kernel))
           (wi (jit-win-interp-cells js))
           (wn (jit-win-native-cells js))
           (wc (jit-win-compile-cost js))
           (tot (+ wi wn wc)))
      (when (>= tot 60000)
        (let* ((drag (/ (float wi 1d0) (float (max 1 tot) 1d0)))
               (rec (jit-recent-entries js))
               (nrec (length rec))
               (cold (if (zerop nrec)
                         0
                         (count-if (lambda (e)
                                     (< (aent-post-compile-spent e)
                                        (max 16000 (* 600 (max 8 (aent-ast-nodes e))))))
                                   rec)))
               (cold-frac (if (zerop nrec) 0d0 (/ (float cold 1d0) (float nrec 1d0))))
               (cweight (min 1d0 (/ (float wc 1d0) (float (max 1 (+ wi wn)) 1d0))))
               (thrash (* cold-frac (+ 0.35d0 (* 0.65d0 cweight))))
               (err (- (- drag 0.22d0) (* 1.35d0 thrash)))
               (u (pid-update (jit-pid js) err -1.75d0 1.45d0))
               (next-th (max 300d0 (min 12000d0 (* (jit-base-threshold js) (exp (- u)))))))
          (setf (jit-threshold js) next-th
                (jit-win-interp-cells js) 0
                (jit-win-native-cells js) 0
                (jit-win-compile-cost js) 0
                (jit-recent-entries js) (subseq rec 0 (min 8 nrec)))))
      (jit-threshold js))))

(defun build-fast-lam-node (tm env-syms)
  (let* ((ls (mapcar #'term-head (term-head tm)))
         (arity (length ls))
         (plen (length env-syms))
         (flen (+ arity plen))
         (body (term-body tm))
         (bnodes (max 4 (term-ast-node-count body)))
         (bfn (build-fast-node body (append ls env-syms)))
         (lam-spent 0)
         (native-maker nil))
    (declare (type fixnum arity plen flen bnodes lam-spent))
    (case arity
      (1 (lambda (frame)
           (let ((fnv (make-fnval :closure 1 nil)))
             (setf (fnval-fn fnv)
                   (if native-maker
                       (funcall native-maker frame)
                       (lambda (a0)
                         (let* ((js (kernel-jit-state *kernel*))
                                (lim (the fixnum (max 16000 (round (* (jit-threshold js) bnodes))))))
                           (if (and (eq t *use-jit-pid*) (>= lam-spent lim))
                               (let ((cl (funcall (or native-maker
                                                      (setf native-maker (ensure-compiled-lam-maker tm env-syms)))
                                                  frame)))
                                 (incf (jit-osr-swaps js))
                                 (setf (fnval-fn fnv) cl)
                                 (funcall cl a0))
                               (let ((nf (make-array flen))
                                     (s0 *spent*))
                                 (setf (svref nf 0) a0)
                                 (when (plusp plen) (replace nf frame :start1 1))
                                 (prog1 (funcall bfn nf)
                                   (incf lam-spent (max 1 (- *spent* s0))))))))))
             fnv)))
      (2 (lambda (frame)
           (let ((fnv (make-fnval :closure 2 nil)))
             (setf (fnval-fn fnv)
                   (if native-maker
                       (funcall native-maker frame)
                       (lambda (a0 a1)
                         (let* ((js (kernel-jit-state *kernel*))
                                (lim (the fixnum (max 16000 (round (* (jit-threshold js) bnodes))))))
                           (if (and (eq t *use-jit-pid*) (>= lam-spent lim))
                               (let ((cl (funcall (or native-maker
                                                      (setf native-maker (ensure-compiled-lam-maker tm env-syms)))
                                                  frame)))
                                 (incf (jit-osr-swaps js))
                                 (setf (fnval-fn fnv) cl)
                                 (funcall cl a0 a1))
                               (let ((nf (make-array flen))
                                     (s0 *spent*))
                                 (setf (svref nf 0) a0 (svref nf 1) a1)
                                 (when (plusp plen) (replace nf frame :start1 2))
                                 (prog1 (funcall bfn nf)
                                   (incf lam-spent (max 1 (- *spent* s0))))))))))
             fnv)))
      (t (lambda (frame)
           (let ((fnv (make-fnval :closure arity nil)))
             (setf (fnval-fn fnv)
                   (if native-maker
                       (funcall native-maker frame)
                       (lambda (&rest vals)
                         (let* ((js (kernel-jit-state *kernel*))
                                (lim (the fixnum (max 16000 (round (* (jit-threshold js) bnodes))))))
                           (if (and (eq t *use-jit-pid*) (>= lam-spent lim))
                               (let ((cl (funcall (or native-maker
                                                      (setf native-maker (ensure-compiled-lam-maker tm env-syms)))
                                                  frame)))
                                 (incf (jit-osr-swaps js))
                                 (setf (fnval-fn fnv) cl)
                                 (apply cl vals))
                               (let ((nf (make-array flen))
                                     (s0 *spent*))
                                 (loop for i fixnum from 0 for v in vals do (setf (svref nf i) v))
                                 (when (plusp plen) (replace nf frame :start1 arity))
                                 (prog1 (funcall bfn nf)
                                   (incf lam-spent (max 1 (- *spent* s0))))))))))
             fnv))))))

(defun build-fast-strict-app (op args env-syms)
  (let ((ofn (op-fn op)))
    (case (length args)
      (0 (lambda (frame)
           (declare (ignore frame))
           (if (> (incf *spent*) *fuel*) *fuel-out* (funcall ofn))))
      (1 (let ((f0 (build-fast-node (first args) env-syms)))
           (lambda (frame)
             (if (> (incf *spent*) *fuel*)
                 *fuel-out*
                 (let ((v0 (funcall f0 frame)))
                   (if (status-p v0) v0 (funcall ofn v0)))))))
      (2 (let ((f0 (build-fast-node (first args) env-syms))
               (f1 (build-fast-node (second args) env-syms)))
           (lambda (frame)
             (if (> (incf *spent*) *fuel*)
                 *fuel-out*
                 (let ((v0 (funcall f0 frame)))
                   (if (status-p v0)
                       v0
                       (let ((v1 (funcall f1 frame)))
                         (if (status-p v1) v1 (funcall ofn v0 v1)))))))))
      (3 (let ((f0 (build-fast-node (first args) env-syms))
               (f1 (build-fast-node (second args) env-syms))
               (f2 (build-fast-node (third args) env-syms)))
           (lambda (frame)
             (if (> (incf *spent*) *fuel*)
                 *fuel-out*
                 (let ((v0 (funcall f0 frame)))
                   (if (status-p v0)
                       v0
                       (let ((v1 (funcall f1 frame)))
                         (if (status-p v1)
                             v1
                             (let ((v2 (funcall f2 frame)))
                               (if (status-p v2) v2 (funcall ofn v0 v1 v2)))))))))))
      (t (let ((afns (mapcar (lambda (a) (build-fast-node a env-syms)) args)))
           (lambda (frame)
             (if (> (incf *spent*) *fuel*)
                 *fuel-out*
                 (let ((vals '()))
                   (dolist (fn afns (apply ofn (nreverse vals)))
                     (let ((v (funcall fn frame)))
                       (when (status-p v) (return v))
                       (push v vals)))))))))))

(defun build-fast-node (tm env-syms)
  "Lower TM to pre-linked flat-vector de-Bruijn closures with exact *SPENT*/*FUEL* metering."
  (ecase (term-kind tm)
    (:const (let ((val (term-head tm)))
              (lambda (frame) (declare (ignore frame)) val)))
    (:var (let ((idx (or (position (term-head tm) env-syms :test #'eq)
                         (error "Unbound variable ~a" (term-head tm)))))
            (declare (type fixnum idx))
            (lambda (frame) (svref frame idx))))
    (:lam (build-fast-lam-node tm env-syms))
    (:app (let ((op (term-head tm)) (args (term-args tm)))
            (case (op-name op)
              (if (let ((gfn (build-fast-node (first args) env-syms))
                        (tfn (build-fast-node (second args) env-syms))
                        (efn (build-fast-node (third args) env-syms)))
                    (lambda (frame)
                      (if (> (incf *spent*) *fuel*)
                          *fuel-out*
                          (let ((g (funcall gfn frame)))
                            (cond ((status-p g) g)
                                  (g (funcall tfn frame))
                                  (t (funcall efn frame))))))))
              (try (let ((afn (build-fast-node (first args) env-syms))
                         (bfn (build-fast-node (second args) env-syms)))
                     (lambda (frame)
                       (if (> (incf *spent*) *fuel*)
                           *fuel-out*
                           (let ((v (funcall afn frame)))
                             (if (fault-p v) (funcall bfn frame) v))))))
              (t (if (op-strict op)
                     (build-fast-strict-app op args env-syms)
                     (let ((ofn (op-fn op))
                           (afns (mapcar (lambda (a) (build-fast-node a env-syms)) args)))
                       (lambda (frame)
                         (if (> (incf *spent*) *fuel*)
                             *fuel-out*
                             (apply ofn (mapcar (lambda (fn) (funcall fn frame)) afns))))))))))))

(defun compile-fast-term-fn (program params)
  "Lower PROGRAM over PARAMS into a Tier-1 flat-vector closure in microseconds (no SBCL COMPILE)."
  (if (or (term-holes program) (term-needs-fnval-env-p program))
      (lambda (&rest args) (ev program (pairlis params args)))
      (let ((plen (length params))
            (root-fn (build-fast-node program params)))
        (declare (type fixnum plen))
        (case plen
          (0 (lambda () (funcall root-fn #())))
          (1 (lambda (a0)
               (let ((f (make-array 1)))
                 (setf (svref f 0) a0)
                 (funcall root-fn f))))
          (2 (lambda (a0 a1)
               (let ((f (make-array 2)))
                 (setf (svref f 0) a0 (svref f 1) a1)
                 (funcall root-fn f))))
          (3 (lambda (a0 a1 a2)
               (let ((f (make-array 3)))
                 (setf (svref f 0) a0 (svref f 1) a1 (svref f 2) a2)
                 (funcall root-fn f))))
          (t (lambda (&rest args)
               (let ((f (make-array plen)))
                 (loop for i fixnum from 0 for v in args do (setf (svref f i) v))
                 (funcall root-fn f))))))))

(defun make-osr-ev-fnval (lam-tm params body env)
  "Tier-0 EV closure that preserves (LIST LAM-TM ENV) naming and hot-swaps FNVAL-FN in place on hot loops."
  (let ((fnv (make-fnval (list lam-tm env) (length params) nil))
        (lspent 0))
    (declare (type fixnum lspent))
    (setf (fnval-fn fnv)
          (lambda (&rest values)
            (if (< lspent 64)
                (let ((s0 *spent*))
                  (prog1 (ev body (pairlis params values env))
                    (let ((d (- *spent* s0)))
                      (incf lspent (max 1 d)))))
                (let* ((free-syms (mapcar #'term-head (term-variables lam-tm)))
                       (frame (map 'simple-vector
                                   (lambda (s)
                                     (cdr (or (assoc s env) (error "Unbound variable ~a" s))))
                                   free-syms))
                       (js (kernel-jit-state *kernel*))
                       (bnodes (max 4 (term-ast-node-count body)))
                       (cl (if (>= lspent (max 16000 (round (* (jit-threshold js) bnodes))))
                               (funcall (ensure-compiled-lam-maker lam-tm free-syms) frame)
                               (fnval-fn (funcall (build-fast-lam-node lam-tm free-syms) frame)))))
                  (incf (jit-osr-swaps js))
                  (setf (fnval-fn fnv) cl)
                  (apply cl values)))))
    fnv))

(defun make-adaptive-dispatcher (program params ent)
  (lambda (&rest args)
    (let* ((js (kernel-jit-state *kernel*))
           (nfn (aent-native-fn ent)))
      (if nfn
          (let ((s0 *spent*))
            (prog1 (apply nfn args)
              (let ((d (- *spent* s0)))
                (incf (aent-post-compile-spent ent) (max 0 d))
                (note-jit-native-cells! js d))))
          (let* ((lim (max 16000 (round (* (jit-threshold js) (aent-ast-nodes ent))))))
            (if (and (eq t *use-jit-pid*) (>= (aent-spent ent) lim))
                (let ((compiled (or (gethash (aent-key ent) (kernel-compiled-terms *kernel*))
                                    (progn
                                      (incf (jit-compiles js))
                                      (incf (jit-win-compile-cost js) (aent-compile-cost ent))
                                      (push ent (jit-recent-entries js))
                                      (setf (gethash (aent-key ent) (kernel-compiled-terms *kernel*))
                                            (compile-term-fn program params)))))
                      (s0 *spent*))
                  (setf (aent-native-fn ent) compiled)
                  (prog1 (apply compiled args)
                    (let ((d (- *spent* s0)))
                      (incf (aent-post-compile-spent ent) (max 0 d))
                      (note-jit-native-cells! js d))))
                (let ((s0 *spent*))
                  (prog1 (apply (aent-fast-fn ent) args)
                    (let ((d (- *spent* s0)))
                      (incf (aent-spent ent) (max 1 d))
                      (note-jit-interp-cells! js d))))))))))

(defun ensure-adaptive-term-fn (program params)
  "Return a metered Tier-1/Tier-2 adaptive closure for PROGRAM over PARAMS governed by JIT-PID."
  (when (null *use-jit-pid*)
    (return-from ensure-adaptive-term-fn
      (lambda (&rest args) (ev program (pairlis params args)))))
  (when (eq :eager *use-jit-pid*)
    (return-from ensure-adaptive-term-fn (ensure-compiled-term-fn program params)))
  (let* ((l1-key (cons (term-id program) params))
         (l1-tbl (kernel-fast-term-l1 *kernel*)))
    (or (gethash l1-key l1-tbl)
        (let* ((key (compiled-term-cache-key program params))
               (ftbl (kernel-fast-terms *kernel*))
               (ctbl (kernel-compiled-terms *kernel*))
               (ent (or (gethash key ftbl)
                        (let* ((n (max 4 (term-ast-node-count program)))
                               (pre (gethash key ctbl)))
                          (setf (gethash key ftbl)
                                (make-adaptive-entry :key key :ast-nodes n
                                                     :compile-cost (max 25000 (* 1600 n))
                                                     :fast-fn (unless pre (compile-fast-term-fn program params))
                                                     :native-fn pre))))))
          (setf (gethash l1-key l1-tbl) (make-adaptive-dispatcher program params ent))))))

(defun run-compiled-term (fn args &key (fuel 1000000))
  "Execute a compiled term closure FN on positional ARGS with inline *SPENT* / *FUEL* metering."
  (let ((*spent* 0) (*fuel* fuel))
    (let ((value (apply fn args)))
      (values value *spent*))))

(defun run-term-adaptive (term env &key (fuel 1000000))
  "Evaluate TERM in alist ENV using Tier-0 EV on holes/tiny terms and Tier-1/Tier-2 JIT-PID otherwise."
  (cond ((or (null *use-jit-pid*) (term-holes term))
         (run-term term env :fuel fuel))
        ((eq :eager *use-jit-pid*)
         (let* ((params (mapcar #'car env))
                (args (mapcar #'cdr env)))
           (run-compiled-term (ensure-compiled-term-fn term params) args :fuel fuel)))
        ((term-small-binder-free-p term 6)
         (run-term term env :fuel fuel))
        (t
         (let* ((params (mapcar #'car env))
                (args (mapcar #'cdr env))
                (fn (ensure-adaptive-term-fn term params)))
           (run-compiled-term fn args :fuel fuel)))))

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
  (let* ((op (find-op name arg-types))
         (key (cons :prim-fnval (op-id op)))
         (tbl (and *kernel* (kernel-fnval-pools *kernel*))))
    (or (and tbl (gethash key tbl))
        (let ((fnv (make-fnval name (op-arity op)
                               (if (op-strict op)
                                   (lambda (&rest values)
                                     (let ((bad (find-if #'status-p values)))
                                       (or bad (apply (op-fn op) values))))
                                   (op-fn op))
                               (copy-list arg-types))))
          (if tbl (setf (gethash key tbl) fnv) fnv)))))

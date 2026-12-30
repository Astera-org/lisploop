(in-package #:lisploop2)

;;; The library as a record that outlives a process.
;;;
;;; An entry is a function with a name, its parameters, and the term that defines it, together
;;; with where it came from. A function that a search found has the origin :FOUND. Nothing here
;;; writes an entry by hand. The file is plain Lisp data, one entry to a form, in the order in
;;; which the entries were made, so that an entry may call the ones before it.

;;; An entry (DEFSTRUCT ENTRY in ops.lisp) is a function with a name, its parameters, and the term
;;; that defines it, together with where it came from.

(defun entry-from-task (task program &key (origin :found) work evidence note)
  (make-entry :name (task-name task)
              :params (loop for v in (task-params task) collect (list (term-head v) (term-type v)))
              :returns (task-returns task)
              :program (term->sexp program)
              :dataset (task-dataset task)
              :origin origin :work work :evidence evidence :note note))

(defun parse-entry-program (entry &optional quiet-p)
  (let* ((params (mapcar #'first (entry-params entry)))
         (types (mapcar #'second (entry-params entry)))
         (ret (entry-returns entry))
         (*rigid-type-vars* (type-variables (cons ret types)))
         (env (mapcar #'cons params types)))
    (if quiet-p
        (ignore-errors (parse-term (entry-program entry) env ret))
        (parse-term (entry-program entry) env ret))))

(defun entry-specialized-ast (entry &optional arg-types)
  "Return the parsed TERM execution graph for ENTRY in the current *KERNEL*, optionally specialized to ARG-TYPES."
  (when (and entry (or (eq :prelude (entry-origin entry))
                       (let ((def (entry-definition entry)))
                         (and def (every #'current-definition-p (cons def (opdef-requires def)))))))
    (let* ((ptypes (mapcar #'second (entry-params entry))) (cached (entry-ast entry))
           (tm (if (eq *kernel* (car cached))
                   (cdr cached)
                   (cdr (setf (entry-ast entry) (cons *kernel* (parse-entry-program entry))))))
           (b (and arg-types (not (equal arg-types ptypes)) (match-type ptypes arg-types nil))))
      (cond ((null b) tm)
            ((not (eq b :fail)) (instantiate-term-types tm b))))))

(defun library-entry-ast (name &optional arg-types)
  (entry-specialized-ast (gethash name (kernel-library-entries *kernel*)) arg-types))

(defun compile-entry-guard-sexp (guard-sexp)
  "Parse and compile a Stage 3 scope guard S-expression over *GUARD-FEATURE-NAMES* (§4.4)."
  (when guard-sexp
    (let* ((env (loop for nm in *guard-feature-names* collect (cons nm :bool)))
           (tm (parse-term guard-sexp env :bool)))
      (compile-term-fn tm *guard-feature-names*))))

(defun captured-library-names (requires)
  "The names among the definitions REQUIRES that scope depends on: a library definition always,
and any other whose name is in *LIBRARY* without being an operator of the grammar."
  (remove-duplicates
   (loop for def in requires for name = (opdef-name def)
         when (or (opdef-library def) (and (member name *library*) (not (member name *grammar*))))
           collect name)))

;;; --- Principal rank-1 Hindley-Milner generalization over parsed TERM DAGs (§6.2 P1, §6.5) ---

(defun hm-deref (tp)
  (if (and (consp tp) (eq :uvar (first tp)) (third tp)) (hm-deref (third tp)) tp))

(defun hm-occurs-p (u tp)
  (let ((d (hm-deref tp)))
    (or (eq u d) (and (consp d) (not (eq :uvar (first d))) (some (lambda (p) (hm-occurs-p u p)) d)))))

(defun hm-var-sort (tv)
  (case (type-variable-sort tv)
    (:field :field)
    (:ring :ring)
    (:ord :ord)
    (:eq :eq)
    (t :any)))

(defun hm-join-sorts (s1 s2)
  "Join in the 5-sort value constraint semilattice (:ANY <= :EQ <= {:ORD, :RING <= :FIELD}),
where :ORD join :RING collapses to ground :INT and :ORD join :FIELD fails (NIL)."
  (cond ((eq s1 s2) s1)
        ((eq s1 :any) s2)
        ((eq s2 :any) s1)
        ((eq s1 :eq) s2)
        ((eq s2 :eq) s1)
        ((and (member s1 '(:ring :field)) (member s2 '(:ring :field))) :field)
        ((or (and (eq s1 :ord) (eq s2 :ring)) (and (eq s1 :ring) (eq s2 :ord))) :int)
        (t nil)))

(defun hm-constrain-sort (tp sort)
  "Constrain HM type TP (possibly containing :UVARs) to satisfy SORT."
  (let ((d (hm-deref tp)))
    (cond ((eq sort :any) t)
          ((and (consp d) (eq :uvar (first d)))
           (let ((j (hm-join-sorts (second d) sort)))
             (cond ((null j) nil)
                   ((eq j :int) (setf (third d) :int) t)
                   (t (setf (second d) j) t))))
          ((eq sort :eq)
           (case (type-kind d)
             ((:int :bool :gf :row :term) t)
             ((:seq :tuple) (every (lambda (p) (hm-constrain-sort p :eq)) (rest d)))
             (t nil)))
          ((eq sort :ord)
           (case (type-kind d)
             (:int t)
             (:tuple (every (lambda (p) (hm-constrain-sort p :ord)) (rest d)))
             (t nil)))
          (t (type-satisfies-sort-p d sort)))))

(defun hm-bind (u b)
  (when (not (hm-occurs-p u b))
    (let ((su (second u)))
      (cond ((and (consp b) (eq :uvar (first b)))
             (let ((j (hm-join-sorts su (second b))))
               (cond ((null j) nil)
                     ((eq j :int) (setf (third b) :int (third u) :int) t)
                     (t (setf (second b) j (third u) b) t))))
            ((hm-constrain-sort b su)
             (setf (third u) (hm-deref b)) t)))))

(defun hm-unify (t1 t2)
  (let ((a (hm-deref t1)) (b (hm-deref t2)))
    (cond ((eql a b) t)
          ((and (consp a) (eq :uvar (first a))) (hm-bind a b))
          ((and (consp b) (eq :uvar (first b))) (hm-bind b a))
          ((or (atom a) (atom b)) nil)
          (t (and (= (length a) (length b)) (every #'hm-unify a b))))))

(defun hm-skel (tp &optional const-p)
  "Principal HM type skeleton: unconstrained value variables start as (:UVAR :ANY NIL) so functions
discovered on nested containers like (:SEQ (:SEQ :INT)) generalize to their true principal rank-1
signature (:SEQ ?A) -> (:SEQ ?A) rather than baking in outer container nesting (IRAE.md §14.6, Appendix A.4)."
  (cond ((member (type-kind tp) '(:row :term :fiber)) tp)
        ((not const-p) (list :uvar :any nil))
        (t (case (type-kind tp)
             (:bool :bool)
             ((:int :gf) (list :uvar :ring nil))
             (t (if (atom tp) tp (mapcar (lambda (p) (hm-skel p t)) tp)))))))

(defun hm-infer-term (tm vtypes ok-box)
  (ecase (term-kind tm)
    ((:var :hole) (or (gethash tm vtypes) (setf (gethash tm vtypes) (hm-skel (term-type tm)))))
    (:const (if (and (seq-type-p (term-type tm)) (zerop (length (term-head tm))))
                (seq-of (list :uvar :any nil))
                (hm-skel (term-type tm) t)))
    (:lam (fn-type (mapcar (lambda (v) (hm-infer-term v vtypes ok-box)) (term-head tm))
                   (hm-infer-term (term-body tm) vtypes ok-box)))
    (:app (let* ((def (op-def (term-head tm)))
                 (ren (mapcar (lambda (v) (cons v (list :uvar (hm-var-sort v) nil)))
                              (type-variables (cons (opdef-res def) (opdef-args def))))))
            (mapc (lambda (a pat)
                    (unless (hm-unify pat (hm-infer-term a vtypes ok-box)) (setf (car ok-box) nil)))
                  (term-args tm) (substitute-type (opdef-args def) ren))
            (substitute-type (opdef-res def) ren)))))

(defun hm-fresh-tvar (sort counters)
  (let* ((slot (ecase sort (:any 0) (:eq 1) (:ord 2) (:ring 3) (:field 4)))
         (idx (incf (svref counters slot))))
    (ecase sort
      (:field (or (nth idx '(?f ?f1 ?f2 ?f3)) (intern (format nil "?F~d" idx) '#:lisploop2)))
      (:ring  (or (nth idx '(?n ?n1 ?n2 ?n3)) (intern (format nil "?N~d" idx) '#:lisploop2)))
      (:ord   (or (nth idx '(?o ?o1 ?o2 ?o3)) (intern (format nil "?O~d" idx) '#:lisploop2)))
      (:eq    (or (nth idx '(?e ?e1 ?e2 ?e3)) (intern (format nil "?E~d" idx) '#:lisploop2)))
      (:any   (or (nth idx '(?a ?b ?c ?d))    (intern (format nil "?A~d" idx) '#:lisploop2))))))

(defun hm-reify (tp orig next-fn)
  (let ((d (hm-deref tp)))
    (cond ((atom d) d)
          ((eq :uvar (first d)) (setf (third d) (if next-fn (funcall next-fn (second d)) orig)))
          (next-fn (mapcar (lambda (p) (hm-reify p nil next-fn)) d))
          ((and (consp orig) (= (length d) (length orig)))
           (mapcar (lambda (p o) (hm-reify p o nil)) d orig)))))

(defun infer-principal-from-term (base-prog param-vars orig-types orig-ret)
  (let* ((vtypes (make-hash-table :test 'eq)) (ok-box (list t)) (counters (vector -1 -1 -1 -1 -1))
         (inf-ret (hm-infer-term base-prog vtypes ok-box))
         (next-fn (lambda (sort) (hm-fresh-tvar sort counters)))
         (types (and (car ok-box)
                     (mapcar (lambda (pv)
                               (hm-reify (or (gethash pv vtypes) (hm-skel (term-type pv))) nil next-fn))
                             param-vars)))
         (any-poly (some (lambda (c) (>= c 0)) counters))
         (ret (and types any-poly (hm-reify inf-ret orig-ret nil))))
    (if (or (null ret) (eq :fail (match-type (cons ret types) (cons orig-ret orig-types) nil)))
        (values orig-types orig-ret)
        (values types ret))))

(defun eta-reduce-term (tm)
  "Collapse exact eta-wrappers (LAMBDA (U1 ... UK) (CALL F U1 ... UK)) -> F when U1..UK are not free in F."
  (case (term-kind tm)
    (:lam (let* ((bvars (term-head tm))
                 (body (eta-reduce-term (term-body tm))))
            (if (and (eq :app (term-kind body))
                     (eq 'call (op-name (term-head body)))
                     (let ((fn-tm (first (term-args body)))
                           (cargs (rest (term-args body))))
                       (and (= (length bvars) (length cargs))
                            (every #'eq bvars cargs)
                            (equal (term-type fn-tm) (term-type tm))
                            (null (intersection bvars (term-variables fn-tm) :test #'eq)))))
                (first (term-args body))
                (lam bvars body))))
    (:app (app-op (term-head tm) (mapcar #'eta-reduce-term (term-args tm))))
    (t tm)))

(defun inline-reflected-calls (tm &optional (depth 4))
  (if (<= depth 0)
      tm
      (case (term-kind tm)
        (:lam (lam (term-head tm) (inline-reflected-calls (term-body tm) depth)))
        (:app (let* ((op (term-head tm))
                     (args (mapcar (lambda (a) (inline-reflected-calls a depth)) (term-args tm)))
                     (nm (op-name op))
                     (sub-e (and (opdef-library (op-def op))
                                 (gethash nm (kernel-library-entries *kernel*))))
                     (sub-ast (and sub-e (eq :reflected (entry-note sub-e))
                                   (library-entry-ast nm (mapcar #'term-type args)))))
                (if (null sub-ast)
                    (app-op op args)
                    (inline-reflected-calls
                     (substitute-free (canonical-term sub-ast 10)
                                      (mapcar (lambda (sp a) (cons (var (first sp) (term-type a)) a))
                                              (entry-params sub-e) args))
                     (1- depth)))))
        (t tm))))

(defun entry-simp-key (program params types)
  "Canonical (PRINCIPAL-SIG . SIMPNF-SEXP) key of PROGRAM after eta-reduction and P5 SIMP-NORMALIZE."
  (let* ((norm (eta-reduce-term (simp-normalize (eta-reduce-term program))))
         (pvars (mapcar #'var params types))
         (ret (term-type norm)))
    (when (and (every #'ground-type-p types) (ground-type-p ret))
      (multiple-value-setq (types ret) (infer-principal-from-term norm pvars types ret)))
    (let* ((subst (loop for pv in pvars for k from 0
                        collect (cons pv (var (intern (format nil "%SP~d" k) '#:lisploop2) (term-type pv)))))
           (canon (canonical-term (substitute-free norm subst) 0)))
      (values (cons (cons ret types) (term->sexp canon)) norm))))

(defun entry-unfolded-simp-key (program params types)
  "Canonical SIMPNF key after unfolding :REFLECTED library calls and eta-reducing HOF wrappers."
  (entry-simp-key (inline-reflected-calls (eta-reduce-term program)) params types))

(defun trivial-in-scope-op-alias-p (norm pvars entry)
  (and (eq :app (term-kind norm))
       (let ((def (op-def (term-head norm))))
         (and (in-scope-p def)
              (or (opdef-library def) (eq :hof (entry-origin entry)))
              (equal (term-args norm) pvars)))))

(defun simp-redundant-entry-p (entry)
  "True when candidate ENTRY's body collapses under SIMP-NORMALIZE / eta-unfolding to a bare leaf,
a direct alias of an already-in-scope Stage-0 HOF or library operator, duplicates an in-scope
*LIBRARY* entry's SIMPNF, or matches an already Minton-retired SIMPNF (§6.2 P5, §6.4 #4)."
  (let ((prog (parse-entry-program entry t)))
    (when prog
      (let* ((pnames (mapcar #'first (entry-params entry)))
             (ptypes (mapcar #'second (entry-params entry)))
             (pvars (mapcar #'var pnames ptypes)))
        (multiple-value-bind (skey norm) (entry-simp-key prog pnames ptypes)
          (or (member (term-kind norm) '(:var :const))
              (trivial-in-scope-op-alias-p norm pvars entry)
              (let ((hit (gethash skey (kernel-simp-bodies *kernel*))))
                (and hit (not (eq hit (entry-name entry)))
                     (or (eq :retired hit) (member hit *library* :test #'eq)) t))
              (let ((unfolded (inline-reflected-calls (eta-reduce-term prog))))
                (or (trivial-in-scope-op-alias-p unfolded pvars entry)
                    (multiple-value-bind (ukey unorm) (entry-simp-key unfolded pnames ptypes)
                      (or (member (term-kind unorm) '(:var :const))
                          (trivial-in-scope-op-alias-p unorm pvars entry)
                          (let ((uhit (gethash ukey (kernel-simp-bodies *kernel*))))
                            (and uhit (not (eq uhit (entry-name entry)))
                                 (or (eq :retired uhit) (member uhit *library* :test #'eq)) t))))))))))))

(defun define-entry (entry)
  "Enter ENTRY's function in *LIBRARY* with dual representation, P5 SIMPNF body normalization,
and principal rank-1 polymorphic types (docs/information_routing_and_experimentation.md §6.2 P1/P5, §6.5)."
  (let* ((params (mapcar #'first (entry-params entry)))
         (orig-types (mapcar #'second (entry-params entry)))
         (orig-ret (entry-returns entry))
         (ground-p (and (every #'ground-type-p orig-types) (ground-type-p orig-ret)))
         (types orig-types) (ret orig-ret))
    (when (and ground-p (null (entry-seed-types entry)))
      (setf (entry-seed-types entry) (cons orig-ret orig-types)))
    (when (plusp (hash-table-count (kernel-simp-rules *kernel*)))
      (let* ((parsed (parse-entry-program entry t))
             (norm (and parsed (simp-normalize parsed))))
        (when (and norm (not (eq norm parsed)))
          (setf (entry-program entry) (term->sexp norm)))))
    (when ground-p
      (multiple-value-setq (types ret)
        (infer-principal-from-term (parse-entry-program entry) (mapcar #'var params orig-types) orig-types orig-ret)))
    (multiple-value-bind (program def requires)
        (handler-case (define-compiled-op (entry-name entry) params types (entry-program entry)
                                          :expected ret :library t)
          (error ()
            (setf types orig-types)
            (define-compiled-op (entry-name entry) params orig-types (entry-program entry)
                                :expected orig-ret :library t)))
      (setf (entry-params entry) (mapcar #'list params types)
            (entry-returns entry) (term-type program)
            (entry-ast entry) (cons *kernel* program)
            (entry-guard-fn entry) (compile-entry-guard-sexp (entry-guard entry))
            (entry-deps entry) (captured-library-names requires)
            (entry-definition entry) def
            (gethash (entry-simp-key program params types) (kernel-simp-bodies *kernel*)) (entry-name entry)
            (gethash (entry-unfolded-simp-key program params types) (kernel-simp-bodies *kernel*)) (entry-name entry)
            (gethash (entry-name entry) (kernel-library-entries *kernel*)) entry
            *library* (append (remove (entry-name entry) *library*) (list (entry-name entry))))
      (entry-name entry))))

(defun inline-library-calls (tm)
  (case (term-kind tm)
    (:lam (lam (term-head tm) (inline-library-calls (term-body tm))))
    (:app (let* ((op (term-head tm)) (args (mapcar #'inline-library-calls (term-args tm)))
                 (sub-e (and (opdef-library (op-def op)) (gethash (op-name op) (kernel-library-entries *kernel*))))
                 (sub-ast (and sub-e (library-entry-ast (op-name op) (mapcar #'term-type args)))))
            (if (null sub-ast)
                (app-op op args)
                (substitute-free (canonical-term sub-ast 10)
                                 (mapcar (lambda (sp a) (cons (var (first sp) (term-type a)) a))
                                         (entry-params sub-e) args)))))
    (t tm)))

(defun register-prelude-hof (entry &optional (target-kernel *kernel*))
  "Inline helper calls, generalize ENTRY's rank-1 polymorphic types, and install it as a Stage-0
:PRELUDE HOF in TARGET-KERNEL without adding its symbol to *LIBRARY* (§6.2 P4a, §6.3 #1)."
  (let* ((params (mapcar #'first (entry-params entry)))
         (types (mapcar #'second (entry-params entry)))
         (ret (entry-returns entry))
         (inlined (canonical-term (simp-normalize (inline-library-calls (parse-entry-program entry))) 0 params))
         (copy (copy-entry entry)))
    (when (and (every #'ground-type-p types) (ground-type-p ret))
      (multiple-value-setq (types ret)
        (infer-principal-from-term inlined (mapcar #'var params types) types ret)))
    (setf (entry-origin copy) :prelude
          (entry-program copy) (term->sexp inlined)
          (entry-params copy) (mapcar #'list params types)
          (entry-returns copy) ret
          (entry-definition copy) nil
          (entry-ast copy) nil
          (kernel-prelude-hofs target-kernel)
          (append (remove (entry-name copy) (kernel-prelude-hofs target-kernel) :key #'entry-name)
                  (list copy)))
    copy))

;;; --- Unified Polymorphically Typed Store Serialization (IRAE.md §10.4 Phase 3) ---
;;;
;;; Both prelude.sexp and library.sexp share one reader-safe (*READ-EVAL* = NIL) typed record stream
;;; dispatching on :KIND (:BUILTIN, :PRELUDE-HOF, :ENTRY, :LAW, :INSTANCE, :TRIAL, :MOTIF, :VOCAB,
;;; :META; untagged legacy plists default to :ENTRY). All terms and runtime cells serialize as pure
;;; typed sexps with zero raw kernel TERM or SPACE pointers on disk.

(declaim (ftype function store-term->sexp sexp->store-term store-cell->sexp sexp->store-cell))

(defun fnval->store-sexp (x)
  (let ((nm (fnval-name x)))
    (cond ((and (consp nm) (term-p (first nm)))
           (list :closure (store-term->sexp (first nm)) (store-cell->sexp (second nm))))
          ((fnval-types x)
           (list :fnval (fnval-arity x) (store-cell->sexp nm) (fnval-types x)))
          (t
           (list :fnval (fnval-arity x) (store-cell->sexp nm))))))

(defun restore-named-fnval (nm arity &optional arg-types)
  (let* ((resolved-types
           (or (and arg-types (find-op nm arg-types nil) arg-types)
               (and (symbolp nm)
                    (loop for def in (remove-if-not #'in-scope-p (gethash nm (kernel-opdefs *kernel*)))
                          when (= arity (length (opdef-args def)))
                            do (let ((gtps (mapcar #'default-vocab-type (opdef-args def))))
                                 (when (find-op nm gtps nil) (return gtps))))))))
    (if resolved-types
        (apply #'primitive-fnval nm resolved-types)
        (make-fnval nm arity (lambda (&rest args) (make-fault 'call args))))))

(defun store-sexp->fnval (s)
  (if (eq :closure (first s))
      (make-closure (sexp->store-term (second s)) (sexp->store-cell (third s)))
      (restore-named-fnval (sexp->store-cell (third s)) (second s) (fourth s))))

(defun store-cell->sexp (x)
  (cond ((or (null x) (eq x t) (numberp x) (stringp x)) x)
        ((symbolp x) (list :sym x))
        ((fnval-p x) (fnval->store-sexp x))
        ((fault-p x) (list :fault (fault-op x) (mapcar #'store-cell->sexp (fault-args x))))
        ((fuel-out-p x) '(:fuel-out))
        ((none-p x) '(:none))
        ((simple-vector-p x) (cons :vec (map 'list #'store-cell->sexp x)))
        ((consp x) (list :cons (store-cell->sexp (car x)) (store-cell->sexp (cdr x))))
        (t (error "Cannot serialize store cell ~s" x))))

(defun sexp->store-cell (s)
  (if (not (consp s))
      s
      (case (first s)
        (:sym (second s))
        ((:closure :fnval) (store-sexp->fnval s))
        (:fault (make-fault (second s) (mapcar #'sexp->store-cell (third s))))
        (:fuel-out *fuel-out*)
        (:none *none*)
        (:vec (coerce (mapcar #'sexp->store-cell (rest s)) 'simple-vector))
        (:cons (cons (sexp->store-cell (second s)) (sexp->store-cell (third s))))
        (t s))))

(defun store-term->sexp (tm)
  (when tm
    (list :tm (term-type tm)
          (mapcar (lambda (v) (list (term-head v) (term-type v))) (term-variables tm))
          (mapcar (lambda (h) (list (term-head h) (term-type h))) (term-holes tm))
          (term->sexp tm))))

(defun sexp->store-term (spec)
  (when spec
    (destructuring-bind (tag tp vars holes sx) spec
      (declare (ignore tag))
      (let* ((all (append vars holes))
             (*rigid-type-vars* (type-variables (cons tp (mapcar #'second all))))
             (parsed (parse-term sx (mapcar (lambda (vt) (cons (first vt) (second vt))) all) tp)))
        (if (null holes)
            parsed
            (substitute-term parsed
                             (mapcar (lambda (ht) (cons (var (first ht) (second ht))
                                                        (hole (first ht) (second ht))))
                                     holes)))))))

(defun store-cert->sexp (c)
  (when c
    (list :grade (certificate-grade c) :method (certificate-method c)
          :statement (mapcar #'store-term->sexp (certificate-statement c))
          :deps (certificate-dependencies c))))

(defun sexp->store-cert (s)
  (when s
    (make-certificate :grade (getf s :grade) :method (getf s :method)
                      :statement (mapcar #'sexp->store-term (getf s :statement))
                      :dependencies (getf s :deps) :definitions '())))

(defun store-solver->sexp (s)
  (when s
    (list :term (store-term->sexp (solver-term s)) :unknown (store-term->sexp (solver-unknown s))
          :result (store-term->sexp (solver-result s)) :share (solver-share s)
          :answer (store-term->sexp (solver-answer s)) :reading (store-term->sexp (solver-reading s))
          :guard (store-term->sexp (solver-guard s)) :uguard (store-term->sexp (solver-unique-guard s))
          :grade (solver-grade s) :cert (store-cert->sexp (solver-certificate s))
          :rows (solver-rows s) :work (solver-work s) :cands (solver-candidates s))))

(defun sexp->store-solver (s)
  (when s
    (make-solver :term (sexp->store-term (getf s :term)) :unknown (sexp->store-term (getf s :unknown))
                 :result (sexp->store-term (getf s :result)) :share (getf s :share)
                 :answer (sexp->store-term (getf s :answer)) :reading (sexp->store-term (getf s :reading))
                 :guard (sexp->store-term (getf s :guard)) :unique-guard (sexp->store-term (getf s :uguard))
                 :grade (getf s :grade) :certificate (sexp->store-cert (getf s :cert))
                 :rows (getf s :rows) :work (getf s :work) :candidates (getf s :cands))))

(defun store-op-fiber->sexp (f)
  (list :op-fiber :op (op-fiber-op f) :args (op-fiber-arg-types f) :res (op-fiber-res-type f)
        :pos (op-fiber-pos f) :u (store-term->sexp (op-fiber-unknown f))
        :ks (mapcar #'store-term->sexp (op-fiber-knowns f)) :r (store-term->sexp (op-fiber-result f))
        :cands (mapcar #'store-term->sexp (op-fiber-cand-terms f))
        :sols (mapcar #'store-solver->sexp (op-fiber-solvers f))
        :nneg (op-fiber-nonneg-out-p f) :orig (op-fiber-origin-elems-p f)
        :edef (store-cell->sexp (op-fiber-empty-default f)) :grade (op-fiber-grade f)))

(defun sexp->store-op-fiber (s)
  (let ((pl (rest s)))
    (make-op-fiber :op (getf pl :op) :arg-types (getf pl :args) :res-type (getf pl :res)
                   :pos (getf pl :pos) :unknown (sexp->store-term (getf pl :u))
                   :knowns (mapcar #'sexp->store-term (getf pl :ks))
                   :result (sexp->store-term (getf pl :r))
                   :cand-terms (mapcar #'sexp->store-term (getf pl :cands))
                   :solvers (mapcar #'sexp->store-solver (getf pl :sols))
                   :nonneg-out-p (getf pl :nneg) :origin-elems-p (getf pl :orig)
                   :empty-default (sexp->store-cell (getf pl :edef)) :grade (getf pl :grade))))

(defun store-hof-witness->sexp (w)
  (list :hof-witness :name (hof-witness-name w) :params (hof-witness-param-names w)
        :arity (hof-witness-f-arity w)
        :perm (hof-witness-perm-seq-idx w) :subseq (hof-witness-subseq-seq-idx w)
        :len (hof-witness-len-term w)
        :dmode (hof-witness-domain-mode w) :cnt (hof-witness-call-count-sexp w)
        :args (hof-witness-arg-sexps w) :srcs (hof-witness-source-specs w)
        :opmode (hof-witness-out-pos-mode w)
        :exact (hof-witness-exact-laws w) :cand (hof-witness-cand-law w)
        :ole (hof-witness-order-le-sexp w) :olt (hof-witness-order-lt-sexp w)
        :grade (hof-witness-grade w) :work (hof-witness-work w)))

(defun sexp->store-hof-witness (s)
  (let ((pl (rest s)))
    (make-hof-witness :name (getf pl :name) :param-names (getf pl :params)
                      :f-arity (getf pl :arity)
                      :perm-seq-idx (getf pl :perm) :subseq-seq-idx (getf pl :subseq)
                      :len-term (getf pl :len)
                      :domain-mode (getf pl :dmode) :call-count-sexp (getf pl :cnt)
                      :arg-sexps (getf pl :args) :source-specs (getf pl :srcs)
                      :out-pos-mode (getf pl :opmode)
                      :exact-laws (getf pl :exact) :cand-law (getf pl :cand)
                      :order-le-sexp (getf pl :ole) :order-lt-sexp (getf pl :olt)
                      :grade (getf pl :grade) :work (or (getf pl :work) 0))))

(defun law->store-form (l)
  (list :kind :law :type (term-type (law-lhs l))
        :lhs (store-term->sexp (law-lhs l)) :rhs (store-term->sexp (law-rhs l))
        :guard (store-term->sexp (law-guard l)) :grade (law-grade l)
        :cert (store-cert->sexp (law-certificate l))))

(defun sexp->store-law (form)
  (let ((l (make-law (sexp->store-term (getf form :lhs)) (sexp->store-term (getf form :rhs))
                     (getf form :grade) (sexp->store-term (getf form :guard)))))
    (setf (law-certificate l) (sexp->store-cert (getf form :cert)))
    l))

(defun store-data->sexp (x)
  (cond ((null x) nil)
        ((term-p x) (cons :term-val (store-term->sexp x)))
        ((law-p x) (cons :law (law->store-form x)))
        ((solver-p x) (cons :solver (store-solver->sexp x)))
        ((qsolver-p x)
         (list :qsolver :kind (qsolver-kind x) :op (qsolver-op x) :args (qsolver-arg-types x)
               :res (qsolver-res-type x) :pos (qsolver-pos x)
               :ans (store-term->sexp (qsolver-answer x)) :sol (store-solver->sexp (qsolver-solver x))))
        ((dual-chart-p x)
         (list :dual-chart :phi (dual-chart-phi x) :psi (store-term->sexp (dual-chart-psi x))
               :type (dual-chart-type x)))
        ((op-fiber-p x) (store-op-fiber->sexp x))
        ((hof-witness-p x) (store-hof-witness->sexp x))
        ((and (consp x) (eq :term (car x)) (term-p (second x)))
         (list* :hom :term (store-term->sexp (second x)) (cddr x)))
        ((consp x) (list :pair (store-data->sexp (car x)) (store-data->sexp (cdr x))))
        (t (list :cell (store-cell->sexp x)))))

(defun sexp->store-data (s)
  (when s
    (ecase (first s)
      (:term-val (sexp->store-term (rest s)))
      (:law (sexp->store-law (rest s)))
      (:solver (sexp->store-solver (rest s)))
      (:qsolver (let ((pl (rest s)))
                  (make-qsolver :kind (getf pl :kind) :op (getf pl :op) :arg-types (getf pl :args)
                                :res-type (getf pl :res) :pos (getf pl :pos)
                                :answer (sexp->store-term (getf pl :ans))
                                :solver (sexp->store-solver (getf pl :sol)))))
      (:dual-chart (let ((pl (rest s)))
                     (make-dual-chart :phi (getf pl :phi) :psi (sexp->store-term (getf pl :psi))
                                      :type (getf pl :type))))
      (:op-fiber (sexp->store-op-fiber s))
      (:hof-witness (sexp->store-hof-witness s))
      (:hom (let ((pl (rest s))) (list* :term (sexp->store-term (getf pl :term)) (cddr pl))))
      (:pair (cons (sexp->store-data (second s)) (sexp->store-data (third s))))
      (:cell (sexp->store-cell (second s))))))

(defun entry->store-form (e &optional (kind :entry))
  (if (member kind '(:builtin :prelude-hof))
      (list :kind kind :name (entry-name e) :params (entry-params e)
            :returns (entry-returns e) :program (entry-program e))
      (append (list :kind :entry :name (entry-name e) :params (entry-params e) :returns (entry-returns e)
                    :program (entry-program e) :origin (entry-origin e)
                    :work (entry-work e) :evidence (entry-evidence e) :note (entry-note e))
              (and (entry-seed-types e) (list :seed-types (entry-seed-types e)))
              (and (entry-dataset e) (list :dataset (entry-dataset e)))
              (and (not (eq :l3 (entry-tier e))) (list :tier (entry-tier e)))
              (and (not (zerop (entry-minton-utility e))) (list :minton-utility (entry-minton-utility e)))
              (and (entry-guard e) (list :guard (entry-guard e))))))

(defun collect-store-reflect-laws (kernel)
  "Collect live :TESTED or :CERTIFIED reflection laws from KERNEL-REFLECT-RULES in canonical order
so offline X6 functor/container laws persist across snapshots and SAVE-STORE (IRAE.md §14.3 Defect 11)."
  (let ((laws '()))
    (maphash (lambda (k rules)
               (declare (ignore k))
               (dolist (r rules)
                 (let ((l (rewrite-rule-law r)))
                   (when (current-tested-or-certified-law-p l) (pushnew l laws :test #'eq)))))
             (kernel-reflect-rules kernel))
    (sort laws #'canonical-cell< :key (lambda (l) (list (term->sexp (law-lhs l)) (term->sexp (law-rhs l)))))))

(defun collect-store-laws (kernel &optional include-reflect-p)
  (let ((laws (if include-reflect-p (copy-list (collect-store-reflect-laws kernel)) '())))
    (maphash (lambda (k rules)
               (declare (ignore k))
               (dolist (r rules)
                 (let ((l (rewrite-rule-law r)))
                   (when (current-law-p l) (pushnew l laws :test #'eq)))))
             (kernel-simp-rules kernel))
    (sort laws #'canonical-cell< :key (lambda (l) (list (term->sexp (law-lhs l)) (term->sexp (law-rhs l)))))))

(defun collect-store-instances (kernel)
  (let ((rows '()))
    (maphash (lambda (k row) (declare (ignore k)) (when (instance-current-p row) (push row rows)))
             (kernel-instances kernel))
    (sort rows #'canonical-cell<
          :key (lambda (r) (list (instance-row-trait r) (instance-row-name r) (instance-row-sig r))))))

(defun instance->store-form (r)
  (list :kind :instance :trait (instance-row-trait r) :name (instance-row-name r)
        :sig (instance-row-sig r) :grade (instance-row-grade r) :deps (instance-row-deps r)
        :scope-digest (instance-row-scope-digest r) :trial-id (store-cell->sexp (instance-row-trial-id r))
        :data (store-data->sexp (instance-row-data r))))

(defun trial->store-form (tr)
  (list :kind :trial :id (trial-record-id tr) :target (store-cell->sexp (trial-record-target tr))
        :rows (trial-record-rows tr) :leaves (store-cell->sexp (trial-record-leaves tr))
        :outcomes (store-cell->sexp (trial-record-outcomes tr))
        :fault-codes (store-cell->sexp (trial-record-fault-codes tr))
        :spent (trial-record-total-spent tr) :defined (trial-record-defined tr)))

(defun motif->store-form (m)
  (list :kind :motif :wl-sig (store-cell->sexp (conflict-motif-wl-sig m))
        :n (space-n (conflict-motif-space m)) :n-rows (conflict-motif-n-rows m)
        :init (store-cell->sexp (conflict-motif-init m))
        :rels (store-cell->sexp (conflict-motif-rels m))))

(defun vocab->store-form (voc)
  (when (and voc (vocabulary-words voc))
    (list :kind :vocab :library (vocabulary-library voc)
          :words (loop for w in (vocabulary-words voc)
                       collect (list :seq (store-term->sexp (word-seq-term w))
                                     :int (store-term->sexp (word-int-term w)))))))

(defun meta->store-form (kernel)
  (let ((counts (kernel-name-counts kernel))
        (has-why (plusp (hash-table-count (kernel-why-utility kernel))))
        (retired '()))
    (maphash (lambda (k v) (when (eq :retired v) (push k retired))) (kernel-simp-bodies kernel))
    (when (or counts has-why retired)
      (let ((wpairs '()))
        (maphash (lambda (k v) (push (cons k v) wpairs)) (kernel-why-utility kernel))
        (append (list :kind :meta
                      :name-counts (store-cell->sexp (sort (copy-list counts) #'canonical-cell< :key #'car))
                      :why-utility (store-cell->sexp (sort wpairs #'canonical-cell< :key #'car)))
                (and retired
                     (list :retired-bodies (store-cell->sexp (sort retired #'canonical-cell<)))))))))

(defun push-store-extras (forms kernel laws reflect-laws instances motifs vocab meta)
  (when laws
    (dolist (l (collect-store-laws kernel reflect-laws)) (push (law->store-form l) forms)))
  (when instances
    (dolist (r (collect-store-instances kernel)) (push (instance->store-form r) forms)))
  (when motifs
    (dolist (m (reverse (kernel-conflict-motifs kernel))) (push (motif->store-form m) forms)))
  (let ((vf (and vocab *vocabulary* (vocab->store-form *vocabulary*)))
        (mf (and meta (meta->store-form kernel))))
    (if vf (push vf forms))
    (if mf (push mf forms)))
  (nreverse forms))

(defun collect-store-forms (&key builtins prelude-hofs entries (kernel *kernel*)
                              laws reflect-laws instances trials motifs vocab meta)
  "Assemble canonical typed store sexp forms in dependency order (IRAE.md §10.4)."
  (let ((forms '()))
    (dolist (e builtins) (push (entry->store-form e :builtin) forms))
    (dolist (e prelude-hofs) (push (entry->store-form e :prelude-hof) forms))
    (dolist (e entries) (push (entry->store-form e :entry) forms))
    (when trials
      (loop for tr across (kernel-trials kernel) do (push (trial->store-form tr) forms)))
    (push-store-extras forms kernel laws reflect-laws instances motifs vocab meta)))

(defun save-store (path &key builtins prelude-hofs (entries :auto) (kernel *kernel*)
                          (laws t) (reflect-laws t) (instances t) (trials t) (motifs t) (vocab t) (meta t) header)
  "Persist a unified polymorphically typed store packet to PATH (IRAE.md §10.4)."
  (let* ((*kernel* kernel)
         (ent-list (if (eq entries :auto)
                       (loop for nm in *library*
                             for e = (gethash nm (kernel-library-entries kernel))
                             when e collect e)
                       entries))
         (forms (collect-store-forms :builtins builtins :prelude-hofs prelude-hofs :entries ent-list
                                     :kernel kernel :laws laws :reflect-laws reflect-laws
                                     :instances instances :trials trials
                                     :motifs motifs :vocab vocab :meta meta)))
    (with-open-file (out path :direction :output :if-exists :supersede)
      (let ((*package* (find-package '#:lisploop2)) (*print-case* :downcase) (*print-pretty* nil))
        (format out "~a~%" (or header ";;; Unified polymorphically typed store written by the kernel (IRAE.md §10.4)."))
        (dolist (f forms) (format out "~s~%" f))))
    (length forms)))

(defun load-store-law (form)
  (let ((l (sexp->store-law form)))
    (cond ((current-law-p l)
           (let ((table (kernel-simp-rules *kernel*)))
             (dolist (r (law-rules l) t)
               (let* ((from (rewrite-rule-from r))
                      (key (if (eq :app (term-kind from)) (op-name (term-head from)) :any)))
                 (pushnew r (gethash key table) :test #'equalp)))))
          ((current-tested-or-certified-law-p l)
           (register-reflect-law l)))))

(defun load-store-instance (form)
  (let* ((deps (getf form :deps))
         (ok (loop for (nm . dig) in deps
                   always (and (plusp (name-semantic-digest nm)) (eql dig (name-semantic-digest nm))))))
    (when ok
      (let ((data (sexp->store-data (getf form :data))))
        (record-instance (getf form :trait) (getf form :name) (getf form :sig) data
                         :grade (getf form :grade) :trial-id (sexp->store-cell (getf form :trial-id))
                         :scope-digest (getf form :scope-digest) :explicit-deps deps)))))

(defun load-store-trial (form)
  (vector-push-extend
   (make-trial-record :id (length (kernel-trials *kernel*))
                      :target (sexp->store-cell (getf form :target))
                      :rows (getf form :rows)
                      :leaves (sexp->store-cell (getf form :leaves))
                      :outcomes (sexp->store-cell (getf form :outcomes))
                      :fault-codes (sexp->store-cell (getf form :fault-codes))
                      :total-spent (getf form :spent) :defined (getf form :defined))
   (kernel-trials *kernel*)))

(defun load-store-motif (form)
  (push (make-conflict-motif :wl-sig (sexp->store-cell (getf form :wl-sig))
                             :space (make-space (getf form :n) :name :conflict-motif)
                             :n-rows (getf form :n-rows)
                             :init (sexp->store-cell (getf form :init))
                             :rels (sexp->store-cell (getf form :rels)))
        (kernel-conflict-motifs *kernel*)))

(defun load-store-meta (form)
  (let ((counts (or (and (getf form :name-counts) (sexp->store-cell (getf form :name-counts)))
                    (cdr (assoc :name-counts (sexp->store-cell (getf form :policy)) :test #'eq)))))
    (when counts
      (setf (kernel-name-counts *kernel*) counts)))
  (dolist (kv (sexp->store-cell (getf form :why-utility)))
    (setf (gethash (car kv) (kernel-why-utility *kernel*)) (cdr kv)))
  (dolist (rk (sexp->store-cell (getf form :retired-bodies)))
    (unless (gethash rk (kernel-simp-bodies *kernel*))
      (setf (gethash rk (kernel-simp-bodies *kernel*)) :retired))))

(defun load-store-vocab (form)
  (let ((lib (remove-if-not (lambda (nm) (plusp (name-semantic-digest nm))) (getf form :library))))
    (when lib (setf *vocabulary* (build-vocabulary lib :words (max 1 (length (getf form :words))) :rows 64)))))

(defun apply-store-form (form entries-box)
  (let ((nm (getf form :name)) (ps (getf form :params))
        (ret (getf form :returns)) (prog (getf form :program)))
    (ecase (or (getf form :kind) :entry)
      (:builtin
       (define-compiled-op nm (mapcar #'first ps) (mapcar #'second ps) prog :expected ret :library nil))
      (:prelude-hof
       (setf (kernel-prelude-hofs *kernel*)
             (append (remove nm (kernel-prelude-hofs *kernel*) :key #'entry-name)
                     (list (make-entry :name nm :params ps :returns ret :program prog :origin :prelude)))))
      (:entry
       (let ((entry (make-entry :name nm :params ps :returns ret :program prog
                                :origin (getf form :origin) :work (getf form :work)
                                :evidence (getf form :evidence) :note (getf form :note)
                                :seed-types (getf form :seed-types)
                                :dataset (getf form :dataset)
                                :tier (or (getf form :tier) :l3)
                                :minton-utility (or (getf form :minton-utility) 0)
                                :guard (getf form :guard))))
         (define-entry entry)
         (push entry (car entries-box))))
      (:law (load-store-law form))
      (:instance (load-store-instance form))
      (:trial (load-store-trial form))
      (:motif (load-store-motif form))
      (:vocab (load-store-vocab form))
      (:meta (load-store-meta form)))))

(defun load-store (path &key (kernel *kernel*))
  "Load a unified polymorphically typed store file (or legacy library.sexp) into KERNEL (IRAE.md §10.4)."
  (let ((*kernel* kernel) (*package* (find-package '#:lisploop2)) (*read-eval* nil)
        (entries-box (list '())) (nforms 0))
    (with-open-file (in path)
      (loop for form = (read in nil :eof) until (eq form :eof)
            do (incf nforms) (apply-store-form form entries-box)))
    (values (nreverse (car entries-box)) nforms)))

(defun save-library (path entries &key include-store)
  "Write ENTRIES (and, when INCLUDE-STORE is true, all live typed store laws/instances/trials/meta) to PATH."
  (save-store path :entries entries :laws include-store :instances include-store
              :trials include-store :motifs include-store :vocab include-store :meta include-store
              :header ";;; A library written by the kernel: one entry to a form, oldest first.")
  (length entries))

(defun load-library (path)
  "Read the entries (and any companion typed store records) of PATH, install each in order, and return entries."
  (values (load-store path)))

(defun save-stage0-prelude (path builtins hofs &key (laws t) (instances t))
  "Persist cold-synthesized Stage-0 built-ins, :PRELUDE HOFs, functor :LAWs, and base :INSTANCE solvers to PATH."
  (save-store path :builtins builtins :prelude-hofs hofs :entries '()
              :laws laws :reflect-laws nil :instances instances :trials nil :motifs nil :vocab nil :meta nil
              :header ";;; Stage-0 prelude cold-synthesized from *LIBRARY* = '() (verified by gates/prelude.lisp)."))

(defun load-stage0-prelude (path &optional (target-kernel *kernel*))
  "Install cold-synthesized Stage-0 built-ins, :PRELUDE HOFs, functor laws, and base solvers from PATH."
  (setf (kernel-prelude-hofs target-kernel) '())
  (load-store path :kernel target-kernel))

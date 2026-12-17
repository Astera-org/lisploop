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

(defun entry-current-p (entry)
  (or (eq :prelude (entry-origin entry))
      (let ((def (entry-definition entry)))
        (and def (every #'current-definition-p (cons def (opdef-requires def)))))))

(defun entry-specialized-ast (entry &optional arg-types)
  "Return the parsed TERM execution graph for ENTRY in the current *KERNEL*, optionally specialized to ARG-TYPES."
  (when (and entry (entry-current-p entry))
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
  "Parse and compile a Boolean Stage 3 scope guard S-expression over *GUARD-FEATURE-NAMES* (§4.4)."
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

(defun hm-bind (u b)
  (and (not (hm-occurs-p u b))
       (cond ((not (second u)) (setf (third u) b) t)
             ((and (consp b) (eq :uvar (first b))) (setf (second b) t (third u) b) t)
             ((numeric-type-p b) (setf (third u) b) t))))

(defun hm-unify (t1 t2)
  (let ((a (hm-deref t1)) (b (hm-deref t2)))
    (cond ((eql a b) t)
          ((and (consp a) (eq :uvar (first a))) (hm-bind a b))
          ((and (consp b) (eq :uvar (first b))) (hm-bind b a))
          ((or (atom a) (atom b)) nil)
          (t (and (= (length a) (length b)) (every #'hm-unify a b))))))

(defun hm-skel (tp &optional const-p)
  (case (type-kind tp)
    (:bool (if const-p :bool (list :uvar nil nil)))
    ((:int :gf) (list :uvar const-p nil))
    (:row tp)
    (t (if (atom tp) tp (mapcar (lambda (p) (hm-skel p const-p)) tp)))))

(defun hm-infer-term (tm vtypes ok-box)
  (ecase (term-kind tm)
    ((:var :hole) (or (gethash tm vtypes) (setf (gethash tm vtypes) (hm-skel (term-type tm)))))
    (:const (if (and (seq-type-p (term-type tm)) (zerop (length (term-head tm))))
                (seq-of (list :uvar nil nil))
                (hm-skel (term-type tm) t)))
    (:lam (fn-type (mapcar (lambda (v) (hm-infer-term v vtypes ok-box)) (term-head tm))
                   (hm-infer-term (term-body tm) vtypes ok-box)))
    (:app (let* ((def (op-def (term-head tm)))
                 (ren (mapcar (lambda (v) (cons v (list :uvar (numeric-type-variable-p v) nil)))
                              (type-variables (cons (opdef-res def) (opdef-args def))))))
            (mapc (lambda (a pat)
                    (unless (hm-unify pat (hm-infer-term a vtypes ok-box)) (setf (car ok-box) nil)))
                  (term-args tm) (substitute-type (opdef-args def) ren))
            (substitute-type (opdef-res def) ren)))))

(defun hm-reify (tp orig next-fn)
  (let ((d (hm-deref tp)))
    (cond ((atom d) d)
          ((eq :uvar (first d)) (setf (third d) (if next-fn (funcall next-fn (second d)) orig)))
          (next-fn (mapcar (lambda (p) (hm-reify p nil next-fn)) d))
          ((and (consp orig) (= (length d) (length orig)))
           (mapcar (lambda (p o) (hm-reify p o nil)) d orig)))))

(defun infer-principal-from-term (base-prog param-vars orig-types orig-ret)
  (let* ((vtypes (make-hash-table :test 'eq)) (ok-box (list t)) (na -1) (nn -1)
         (inf-ret (hm-infer-term base-prog vtypes ok-box))
         (next-fn (lambda (num-p)
                    (let ((idx (if num-p (incf nn) (incf na))))
                      (or (nth idx (if num-p '(?n ?n1 ?n2 ?n3) '(?a ?b ?c ?d ?e ?f)))
                          (intern (format nil "?~c~d" (if num-p #\N #\A) idx) '#:lisploop2)))))
         (types (and (car ok-box)
                     (mapcar (lambda (pv)
                               (hm-reify (or (gethash pv vtypes) (hm-skel (term-type pv))) nil next-fn))
                             param-vars)))
         (ret (and types (plusp (+ na nn 2)) (hm-reify inf-ret orig-ret nil))))
    (if (or (null ret) (eq :fail (match-type (cons ret types) (cons orig-ret orig-types) nil)))
        (values orig-types orig-ret)
        (values types ret))))

(defun entry-simp-key (program params types)
  "Canonical (PRINCIPAL-SIG . SIMPNF-SEXP) key of PROGRAM after head-indexed P5 SIMP-NORMALIZE."
  (let* ((norm (simp-normalize program))
         (pvars (mapcar #'var params types))
         (ret (term-type norm)))
    (when (and (every #'ground-type-p types) (ground-type-p ret))
      (multiple-value-setq (types ret) (infer-principal-from-term norm pvars types ret)))
    (let* ((subst (loop for pv in pvars for k from 0
                        collect (cons pv (var (intern (format nil "%SP~d" k) '#:lisploop2) (term-type pv)))))
           (canon (canonical-term (substitute-free norm subst) 0)))
      (values (cons (cons ret types) (term->sexp canon)) norm))))

(defun simp-redundant-entry-p (entry)
  "True when candidate ENTRY's body collapses under SIMP-NORMALIZE to a bare leaf or duplicates an
already-admitted in-scope *LIBRARY* entry's SIMPNF (§6.2 P5, §6.4 #4)."
  (let ((prog (parse-entry-program entry t)))
    (when prog
      (multiple-value-bind (skey norm)
          (entry-simp-key prog (mapcar #'first (entry-params entry)) (mapcar #'second (entry-params entry)))
        (or (member (term-kind norm) '(:var :const))
            (let ((hit (gethash skey (kernel-simp-bodies *kernel*))))
              (and hit (not (eq hit (entry-name entry))) (member hit *library* :test #'eq) t)))))))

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

(defun save-library (path entries)
  "Write ENTRIES to the file at PATH, replacing it."
  (with-open-file (out path :direction :output :if-exists :supersede)
    (let ((*package* (find-package '#:lisploop2)) (*print-case* :downcase) (*print-pretty* nil))
      (format out ";;; A library written by the kernel: one entry to a form, oldest first.~%")
      (dolist (e entries)
        (format out "~s~%"
                (append (list :name (entry-name e) :params (entry-params e) :returns (entry-returns e)
                              :program (entry-program e) :origin (entry-origin e)
                              :work (entry-work e) :evidence (entry-evidence e) :note (entry-note e))
                        (and (entry-guard e) (list :guard (entry-guard e))))))))
  (length entries))

(defun load-library (path)
  "Read the entries of the file at PATH, define each in order, and return them."
  (with-open-file (in path)
    ;; the file is data: the reader evaluates nothing in it
    (let ((*package* (find-package '#:lisploop2)) (*read-eval* nil))
      (loop for form = (read in nil :eof) until (eq form :eof)
            collect (let ((entry (make-entry :name (getf form :name) :params (getf form :params)
                                             :returns (getf form :returns) :program (getf form :program)
                                             :origin (getf form :origin) :work (getf form :work)
                                             :evidence (getf form :evidence) :note (getf form :note)
                                             :guard (getf form :guard))))
                      (define-entry entry)
                      entry)))))

(defun save-stage0-prelude (path builtins hofs)
  "Persist cold-synthesized Stage-0 built-ins and :PRELUDE HOFs to PATH as plain Lisp data."
  (with-open-file (out path :direction :output :if-exists :supersede)
    (let ((*package* (find-package '#:lisploop2)) (*print-case* :downcase) (*print-pretty* nil))
      (format out ";;; Stage-0 prelude cold-synthesized from *LIBRARY* = '() (verified by gates/prelude.lisp).~%")
      (dolist (e builtins)
        (format out "~s~%" (list :kind :builtin :name (entry-name e) :params (entry-params e)
                                 :returns (entry-returns e) :program (entry-program e))))
      (dolist (e hofs)
        (format out "~s~%" (list :kind :prelude-hof :name (entry-name e) :params (entry-params e)
                                 :returns (entry-returns e) :program (entry-program e)))))))

(defun load-stage0-prelude (path &optional (target-kernel *kernel*))
  "Install cold-synthesized Stage-0 built-ins, :PRELUDE HOFs, and functor laws from PATH."
  (let ((*kernel* target-kernel) (*package* (find-package '#:lisploop2)) (*read-eval* nil))
    (setf (kernel-prelude-hofs target-kernel) '())
    (with-open-file (in path)
      (loop for form = (read in nil :eof) until (eq form :eof) do
        (let ((nm (getf form :name)) (ps (getf form :params))
              (ret (getf form :returns)) (prog (getf form :program)))
          (ecase (getf form :kind)
            (:builtin
             (define-compiled-op nm (mapcar #'first ps) (mapcar #'second ps) prog
                                 :expected ret :library nil))
            (:prelude-hof
             (push (make-entry :name nm :params ps :returns ret :program prog :origin :prelude)
                   (kernel-prelude-hofs target-kernel)))))))
    (setf (kernel-prelude-hofs target-kernel) (nreverse (kernel-prelude-hofs target-kernel)))
    (register-stage0-functor-laws)))

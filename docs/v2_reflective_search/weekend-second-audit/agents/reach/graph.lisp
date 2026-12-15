;;; Static call graph and reachability classes of the kernel.
;;;   sbcl --noinform --non-interactive --load graph.lisp -- V2-DIR OUT-DIR
;;; Writes OUT-DIR/nodes.tsv, cuts.tsv, switch-tags.tsv, specials-read.tsv, roots.txt, graph-log.txt.
;;; See report.md for the method. Symbol level, with three refinements:
;;;   1. a reference to a DEFUN from a compiled DEFUN must also be among the compiled callees
;;;      (sb-introspect) or be quoted, which removes local variables named like functions;
;;;   2. a branch whose test is decided by the load-time value of special variables is dead;
;;;   3. a special variable keeps its load-time value only while no live reached code binds or
;;;      assigns it another value (a fixpoint).
(require :sb-introspect)
(require :sb-posix)
(setf *compile-verbose* nil *load-verbose* nil)
(defvar cl-user::*here* (make-pathname :name nil :type nil :defaults *load-truename*))
(let ((tail (member "--" sb-ext:*posix-argv* :test #'string=)))
  (defvar cl-user::*v2* (pathname (second tail)))
  (defvar cl-user::*out* (pathname (third tail))))
(handler-bind ((warning #'muffle-warning))
  (load (merge-pathnames "load.lisp" cl-user::*v2*)))
(load (merge-pathnames "lib.lisp" cl-user::*here*))
(in-package #:reach)

;;; ------------------------------------------------------------------ nodes

(defstruct node id origin kind name file line0 line1 form
  defines     ; alist (symbol . role), role in :function :macro :struct-fn :type :condition
  vars        ; specials this node defines, or assigns at toplevel
  attached    ; for a method on a CL generic function: the kernel type it specializes on
  callees     ; hash set of symbols the compiled function refers to as functions, or nil
  assigned    ; symbols assigned somewhere in the form
  aliases     ; LET variables that may carry a known value
  shadowed)   ; true when a later DEFUN of the same name replaces this one

(defvar *nodes* '())            ; kernel nodes
(defvar *fn-defs* (make-hash-table :test 'eq))    ; symbol -> list of (node . role)
(defvar *var-defs* (make-hash-table :test 'eq))   ; symbol -> list of nodes
(defvar *attached* (make-hash-table :test 'eq))   ; type symbol -> method nodes
(defvar *inline* (make-hash-table :test 'eq))
(defvar *next-id* 0)

(defun struct-functions (form)
  "The functions a DEFSTRUCT form defines, found by name and kept when fbound; and its parent."
  (let* ((head (second form)) (name (if (consp head) (car head) head))
         (options (and (consp head) (cdr head)))
         (conc (concatenate 'string (symbol-name name) "-")) (parent nil)
         (constructors '()) (default-constructor t)
         (predicate (intern (concatenate 'string (symbol-name name) "-P") (symbol-package name)))
         (copier (intern (concatenate 'string "COPY-" (symbol-name name)) (symbol-package name)))
         (extra '()))
    (dolist (o options)
      (let ((key (if (consp o) (car o) o)) (args (if (consp o) (cdr o) nil)))
        (case key
          (:conc-name (setf conc (if (and args (car args)) (string (car args)) "")))
          (:constructor (setf default-constructor nil) (when (and args (car args)) (push (car args) constructors)))
          (:predicate (setf predicate (car args)))
          (:copier (setf copier (car args)))
          (:include (setf parent (car args)))
          ((:print-function :print-object) (when (symbolp (car args)) (push (car args) extra))))))
    (when default-constructor
      (push (intern (concatenate 'string "MAKE-" (symbol-name name)) (symbol-package name)) constructors))
    (let* ((slots (loop for s in (cddr form) unless (stringp s) collect (if (consp s) (car s) s)))
           (accessors (loop for s in slots
                            collect (intern (concatenate 'string conc (symbol-name s)) (symbol-package name)))))
      (values name
              (remove-if-not (lambda (s) (and s (fboundp s)))
                             (append constructors (list predicate copier) accessors))
              parent extra))))

(defun make-kernel-node (top)
  (let* ((form (top-form top)) (head (and (consp form) (car form)))
         (node (make-node :id (incf *next-id*) :origin :kernel :file (top-file top)
                          :line0 (top-line0 top) :line1 (top-line1 top) :form form)))
    (flet ((defs (role &rest symbols)
             (dolist (s symbols) (push (cons s role) (node-defines node)))))
      (case head
        (defun (setf (node-kind node) :defun (node-name node) (second form)) (defs :function (second form)))
        (defgeneric (setf (node-kind node) :defgeneric (node-name node) (second form)) (defs :function (second form)))
        (defmacro (setf (node-kind node) :defmacro (node-name node) (second form)) (defs :macro (second form)))
        (defmethod
         (setf (node-kind node) :defmethod (node-name node) (second form))
         (let* ((ll (find-if #'listp (cddr form)))
                (spec (loop for p in ll until (member p lambda-list-keywords)
                            when (consp p) return (second p))))
           (if (eq (symbol-package (second form)) (find-package '#:lisploop2))
               (defs :function (second form))
               (setf (node-attached node) spec))))
        (defstruct
         (multiple-value-bind (name functions) (struct-functions form)
           (setf (node-kind node) :defstruct (node-name node) name)
           (dolist (f functions) (defs :struct-fn f))
           (defs :type name)))
        (define-condition (setf (node-kind node) :condition (node-name node) (second form)) (defs :condition (second form)))
        ((defvar defparameter defconstant)
         (setf (node-kind node) :defvar (node-name node) (second form) (node-vars node) (list (second form))))
        (declaim
         (setf (node-kind node) :declaim (node-name node) nil)
         (dolist (d (cdr form))
           (when (and (consp d) (eq (car d) 'inline))
             (dolist (s (cdr d)) (setf (gethash s *inline*) t)))))
        ((in-package defpackage) (setf (node-kind node) :package))
        (t (setf (node-kind node) :toplevel (node-name node) nil)
           ;; a toplevel SETF of specials is a late initial value: a variable node
           (when (and (eq head 'setf)
                      (loop for (place) on (cdr form) by #'cddr
                            always (and (symbolp place) (eq :special (sb-int:info :variable :kind place)))))
             (setf (node-kind node) :defvar
                   (node-vars node) (loop for (place) on (cdr form) by #'cddr collect place)
                   (node-name node) (first (node-vars node)))))))
    node))

(defun index-kernel-node (node)
  (dolist (d (node-defines node))
    (push (cons node (cdr d)) (gethash (car d) *fn-defs*)))
  (dolist (v (node-vars node)) (push node (gethash v *var-defs*)))
  (when (node-attached node) (push node (gethash (node-attached node) *attached*))))

(defun compiled-callees (symbol)
  "Names the compiled function calls, and the symbols among its constants: this SBCL compiles
#'F of a global function to a reference through the symbol F."
  (let ((table (make-hash-table :test 'eq)) (fn (fdefinition symbol)))
    (dolist (callee (ignore-errors (sb-introspect:find-function-callees fn)))
      (let ((name (ignore-errors (sb-kernel:%fun-name callee))))
        (when (symbolp name) (setf (gethash name table) t))))
    (ignore-errors
     (let ((code (sb-kernel:fun-code-header fn)))
       (loop for i from sb-vm:code-constants-offset below (sb-kernel:code-header-words code)
             for c = (sb-kernel:code-header-ref code i)
             do (cond ((symbolp c) (setf (gethash c table) t))
                      ((sb-kernel:fdefn-p c)
                       (let ((name (sb-kernel:fdefn-name c)))
                         (when (symbolp name) (setf (gethash name table) t))))))))
    table))

(defun load-kernel-nodes ()
  (dolist (path (kernel-files cl-user::*v2*))
    (dolist (top (read-tops path))
      (push (make-kernel-node top) *nodes*)))
  (setf *nodes* (nreverse *nodes*))
  (mapc #'index-kernel-node *nodes*)
  (dolist (n *nodes*) (when (eq (node-kind n) :defstruct) (index-struct-slots (node-form n))))
  ;; a name defined twice: the later DEFUN is the one that is fbound
  (maphash (lambda (symbol defs)
             (declare (ignore symbol))
             (let ((defuns (sort (remove :defun (mapcar #'car (remove :function defs :key #'cdr :test-not #'eq))
                                         :key #'node-kind :test-not #'eq)
                                 #'< :key #'node-id)))
               (dolist (n (butlast defuns)) (setf (node-shadowed n) t))))
           *fn-defs*)
  (dolist (n *nodes*)
    (multiple-value-bind (aliases assigned) (binding-tables (node-form n))
      (setf (node-aliases n) aliases (node-assigned n) assigned))
    (when (and (eq (node-kind n) :defun) (not (node-shadowed n)) (fboundp (node-name n)))
      (setf (node-callees n) (compiled-callees (node-name n))))))

(defun kernel-special-p (symbol) (and (symbolp symbol) (gethash symbol *var-defs*)))

;;; Structure slots, by slot name. A slot name keeps the default of every structure that has a
;;; slot of that name while no live reached code writes one: through an accessor used as a
;;; place, or by naming the keyword anywhere (a constructor argument, possibly passed on).
(defvar *slot-of* (make-hash-table :test 'eq))        ; accessor symbol -> slot keyword
(defvar *slot-default* (make-hash-table :test 'eq))   ; slot keyword -> abstract value
(defvar *struct-slots* (make-hash-table :test 'eq))   ; structure name -> list of (slot-symbol . init)

(defun literal-value (form)
  (cond ((or (null form) (eq form t) (keywordp form) (numberp form) (characterp form)) (cons :v form))
        ((and (consp form) (eq (car form) 'quote) (symbolp (second form))) (cons :v (second form)))
        (t :unknown)))

(defun join-values (a b)
  (cond ((equal a b) a)
        ((and (or (eq a :truthy) (and (consp a) (cdr a))) (or (eq b :truthy) (and (consp b) (cdr b)))) :truthy)
        (t :unknown)))

(defun index-struct-slots (form)
  (let* ((head (second form)) (name (if (consp head) (car head) head))
         (options (and (consp head) (cdr head)))
         (conc (concatenate 'string (symbol-name name) "-")) (parent nil) (boa nil)
         (own (loop for s in (cddr form) unless (stringp s)
                    collect (if (consp s) (cons (car s) (second s)) (cons s nil)))))
    (dolist (o options)
      (let ((key (if (consp o) (car o) o)) (args (if (consp o) (cdr o) nil)))
        (case key
          (:conc-name (setf conc (if (and args (car args)) (string (car args)) "")))
          (:constructor (when (cdr args) (setf boa t)))
          (:include (setf parent (car args))))))
    (let ((all (append (gethash parent *struct-slots*) own)))
      (setf (gethash name *struct-slots*) all)
      (dolist (slot all)
        (let* ((key (intern (symbol-name (car slot)) :keyword))
               (accessor (intern (concatenate 'string conc (symbol-name (car slot))) (symbol-package name)))
               (default (if boa :unknown (literal-value (cdr slot)))))
          (setf (gethash accessor *slot-of*) key)
          (multiple-value-bind (old seen) (gethash key *slot-default*)
            (setf (gethash key *slot-default*) (if seen (join-values old default) default))))))))

;;; ------------------------------------------------------------------ abstract values
;;; (:v . X) a known value; :truthy known to be non-nil; :unknown.

(defun known (x) (cons :v x))
(defun av-false-p (a) (and (consp a) (null (cdr a))))
(defun av-true-p (a) (or (eq a :truthy) (and (consp a) (cdr a) t)))
(defun av-join (a b)
  (cond ((equal a b) a)
        ((and (av-true-p a) (av-true-p b)) :truthy)
        (t :unknown)))
(defun av-of-value (v)
  (cond ((or (symbolp v) (numberp v) (characterp v)) (known v))
        (v :truthy)
        (t (known nil))))

(defvar *g* (make-hash-table :test 'eq))   ; special -> abstract value; absent is :unknown
(defvar *env* '())                         ; overlay alist (symbol . abstract value)

(defun lookup (symbol)
  (let ((o (assoc symbol *env*)))
    (cond (o (cdr o))
          ((kernel-special-p symbol) (gethash symbol *g* :unknown))
          (t :unknown))))

(defparameter *pure* '(eq eql equal = /= < > <= >= plusp minusp zerop member find elt nth first second third
                       car cdr length integerp numberp keywordp symbolp listp consp atom 1+ 1- + - * max min
                       list))

(defun aeval (form)
  (cond ((null form) (known nil))
        ((eq form t) (known t))
        ((keywordp form) (known form))
        ((symbolp form) (lookup form))
        ((or (numberp form) (characterp form) (stringp form)) (known form))
        ((atom form) :unknown)
        (t
         (case (car form)
           (quote (known (second form)))
           ((function lambda) :truthy)
           ((not null)
            (let ((a (aeval (second form))))
              (cond ((av-false-p a) (known t)) ((av-true-p a) (known nil)) (t :unknown))))
           (and (let ((last (known t)) (all-true t))
                  (dolist (x (cdr form) (if all-true last :unknown))
                    (let ((a (aeval x)))
                      (when (av-false-p a) (return (known nil)))
                      (unless (av-true-p a) (setf all-true nil))
                      (setf last a)))))
           (or (let ((all-false t))
                 (dolist (x (cdr form) (if all-false (known nil) :unknown))
                   (let ((a (aeval x)))
                     (cond ((av-true-p a) (return (if all-false a :truthy)))
                           ((not (av-false-p a)) (setf all-false nil)))))))
           (if (let ((c (aeval (second form))))
                 (cond ((av-false-p c) (aeval (fourth form)))
                       ((av-true-p c) (aeval (third form)))
                       (t (let ((a (aeval (third form))) (b (aeval (fourth form))))
                            (cond ((and (av-false-p a) (av-false-p b)) (known nil))
                                  ((and (av-true-p a) (av-true-p b)) (av-join a b))
                                  (t :unknown)))))))
           (when (let ((c (aeval (second form))) (v (aeval (car (last form)))))
                   (cond ((av-false-p c) (known nil))
                         ((av-true-p c) (if (cddr form) v (known nil)))
                         ((and (cddr form) (av-false-p v)) (known nil))
                         (t :unknown))))
           (unless (let ((c (aeval (second form))) (v (aeval (car (last form)))))
                     (cond ((av-true-p c) (known nil))
                           ((av-false-p c) (if (cddr form) v (known nil)))
                           ((and (cddr form) (av-false-p v)) (known nil))
                           (t :unknown))))
           (progn (aeval (car (last form))))
           (the (aeval (third form)))
           ((case ecase)
            (let ((k (aeval (second form))))
              (if (consp k)
                  (let ((clause (find-if (lambda (c) (clause-matches-p (car c) (cdr k))) (cddr form))))
                    (if clause (aeval (car (last clause))) (known nil)))
                  :unknown)))
           (cond (dolist (clause (cdr form) (known nil))
                   (let ((c (aeval (car clause))))
                     (cond ((av-false-p c))
                           ((av-true-p c) (return (if (cdr clause) (aeval (car (last clause))) c)))
                           (t (return :unknown))))))
           ((let let*) (aeval-let form))
           ((remove-if-not remove-if mapcar mapcan)
            (if (av-false-p (aeval (third form))) (known nil) :unknown))
           ((remove-duplicates copy-list reverse nreverse sort)
            (if (av-false-p (aeval (second form))) (known nil) :unknown))
           (remove (if (av-false-p (aeval (third form))) (known nil) :unknown))
           (intersection
            (if (or (av-false-p (aeval (second form))) (av-false-p (aeval (third form)))) (known nil) :unknown))
           ((append union nconc)
            (let ((args (mapcar #'aeval (cdr form))))
              (cond ((every #'av-false-p args) (known nil))
                    ((some #'av-true-p args) :truthy)
                    (t :unknown))))
           (t (if (member (car form) *pure*)
                  (let ((args (mapcar #'aeval (cdr form))))
                    (if (every #'consp args)
                        (multiple-value-bind (v err) (ignore-errors (apply (car form) (mapcar #'cdr args)))
                          (if (and (null v) err) :unknown
                              (if (or (symbolp v) (numberp v) (characterp v)) (known v) :truthy)))
                        :unknown))
                  (let ((slot (gethash (car form) *slot-of*)))
                    (if slot
                        (gethash slot *g* :unknown)
                        (summary-call (car form) (cdr form))))))))))

(defvar *assigned* nil)   ; symbols assigned somewhere in the toplevel form being read

(defun assigned-p (symbol) (and *assigned* (gethash symbol *assigned*)))

(defun kept-value (symbol a)
  "The value a binding of SYMBOL to A may be trusted to keep in its scope. A symbol that is
assigned only inside (when SYMBOL ...) keeps a nil."
  (case (assigned-p symbol)
    ((nil) a)
    (:guarded (if (av-false-p a) a :unknown))
    (t :unknown)))

(defun aeval-let (form)
  (if (not (listp (second form)))
      :unknown
      (let ((new-env *env*))
        (dolist (b (second form))
          (let* ((var (if (consp b) (car b) b))
                 (a (let ((*env* (if (eq (car form) 'let*) new-env *env*)))
                      (aeval (if (consp b) (second b) nil)))))
            (push (cons var (kept-value var a)) new-env)))
        (let ((*env* new-env)) (aeval (car (last form)))))))

(defvar *summary-stack* '())
(defvar *use-summaries* t)

(defun tree-has (tree symbols)
  (cond ((symbolp tree) (member tree symbols))
        ((consp tree) (or (tree-has (car tree) symbols) (tree-has (cdr tree) symbols)))
        ((typep tree 'sb-impl::comma) (tree-has (sb-impl::comma-expr tree) symbols))))

(defun function-body (form)
  "The body forms of a DEFUN form after its docstring and declarations."
  (let ((body (cdddr form)))
    (when (and (stringp (car body)) (cdr body)) (pop body))
    (loop while (and (consp (car body)) (eq (caar body) 'declare)) do (pop body))
    body))

(defun summary-call (name arg-forms)
  "The value of a call to the kernel function NAME, when its body decides it whatever the
arguments are, or from arguments that are known. Dynamic bindings of the caller carry over."
  (let* ((defs (and *use-summaries* (symbolp name) (gethash name *fn-defs*)))
         (node (and defs (null (cdr defs)) (eq (cdar defs) :function) (caar defs))))
    (if (or (null node) (not (eq (node-kind node) :defun)) (node-shadowed node)
            (>= (length *summary-stack*) 4) (member name *summary-stack*)
            (tree-has (function-body (node-form node)) '(return-from return throw go)))
        :unknown
        (let* ((form (node-form node)) (assigned (node-assigned node))
               (args (mapcar #'aeval arg-forms))
               (env (remove-if-not (lambda (e) (kernel-special-p (car e))) *env*))
               (mode :required) (plist-ok t))
          (flet ((bind (var a) (push (cons var (if (gethash var assigned) :unknown a)) env)))
            (declare (inline bind))
            (dolist (p (third form))
              (cond ((member p lambda-list-keywords)
                     (setf mode p)
                     (when (eq p '&key)
                       (setf plist-ok (loop for (k) on arg-forms by #'cddr always (keywordp k)))))
                    ((eq mode :required) (bind p (if args (pop args) :unknown)) (pop arg-forms))
                    ((eq mode '&optional)
                     (let ((var (if (consp p) (car p) p)))
                       (bind var (if arg-forms
                                     (pop args)
                                     (let ((*env* env)) (aeval (if (consp p) (second p) nil)))))
                       (pop arg-forms)))
                    ((eq mode '&key)
                     (let* ((spec (if (consp p) (car p) p)) (var (if (consp spec) (second spec) spec))
                            (key (if (consp spec) (car spec) (intern (symbol-name var) :keyword)))
                            (pos (and plist-ok (position key arg-forms))))
                       (bind var (cond ((not plist-ok) :unknown)
                                       ((and pos (evenp pos)) (nth (1+ pos) args))
                                       (t (let ((*env* env)) (aeval (if (consp p) (second p) nil))))))))
                    (t (bind (if (consp p) (car p) p) :unknown)))))
          (let ((*env* env) (*summary-stack* (cons name *summary-stack*)) (*assigned* assigned))
            (aeval (cons 'progn (function-body form))))))))

(defun clause-matches-p (keys value)
  (cond ((member keys '(t otherwise)) t)
        ((listp keys) (member value keys))
        (t (eql keys value))))

;;; ------------------------------------------------------------------ the walker

(defvar *occ*)        ; symbol -> bits: 1<<ctx for any occurrence, 16<<ctx for a live one
(defvar *events*)     ; (special . abstract value) at live bindings and assignments
(defvar *cuts*)       ; (test dead-forms note)
(defvar *prune* t)
(defvar *shadow* '()) ; names of local functions
(defvar *aliases* nil) ; symbols that may carry a known value as a local
(defvar *param-defaults*) ; (param init) where a parameter defaults to an expression on specials
(defvar *fn-name* nil)    ; the DEFUN being walked
(defvar *exit-ok* nil)    ; true in the DEFUN's own body, not inside a closure

(defconstant +car+ 0) (defconstant +fun+ 1) (defconstant +quote+ 2) (defconstant +arg+ 3)

(defvar *local-used* '())   ; (name . cell) for the local functions in scope; the cell is set on a live use

(defun note (symbol ctx live)
  (when (and symbol (symbolp symbol) (not (keywordp symbol)))
    (when (and live (member ctx (list +car+ +fun+)))
      (let ((cell (assoc symbol *local-used*)))
        (when cell (setf (cdr cell) t))))
    (unless (and (member ctx (list +car+ +fun+)) (member symbol *shadow*))
      (setf (gethash symbol *occ*)
            (logior (gethash symbol *occ* 0) (ash 1 ctx) (if live (ash 16 ctx) 0))))))

(defun comma-p (x) (typep x 'sb-impl::comma))

(defun slot-event (key value live)
  (when (and live (nth-value 1 (gethash key *slot-default*))) (push (cons key value) *events*)))

(defun accessors-in (place)
  "The slot names of the accessors called anywhere in the place form PLACE."
  (let ((found '()))
    (labels ((scan (x) (when (consp x)
                         (when (and (symbolp (car x)) (gethash (car x) *slot-of*))
                           (pushnew (gethash (car x) *slot-of*) found))
                         (loop for tail = x then (cdr tail) while (consp tail) do (scan (car tail))))))
      (scan place))
    found))

(defun note-keywords (args live)
  "A keyword among the arguments of a call may set the slot of that name."
  (when live
    (loop for tail on args
          do (when (and (keywordp (car tail)) (nth-value 1 (gethash (car tail) *slot-default*)))
               (slot-event (car tail) (if (cdr tail) (aeval (cadr tail)) :unknown) live)))))

(defun walk-data (x live)
  "Quoted data and backquote templates: every symbol counts as a designator; commas are code."
  (cond ((keywordp x) (slot-event x :unknown live))
        ((symbolp x) (note x +quote+ live))
        ((comma-p x) (walk (sb-impl::comma-expr x) live))
        ((consp x) (loop for tail = x then (cdr tail)
                         while (consp tail) do (walk-data (car tail) live)
                         finally (when tail (walk-data tail live))))
        ((simple-vector-p x) (map nil (lambda (e) (walk-data e live)) x)))
  nil)

(defun specials-in (form)
  (let ((found '()))
    (labels ((scan (x)
               (cond ((kernel-special-p x) (pushnew x found))
                     ((comma-p x) (scan (sb-impl::comma-expr x)))
                     ((consp x) (scan (car x)) (scan (cdr x))))))
      (scan form))
    found))

(defvar *alias-origin* nil)   ; local alias -> the specials its value came from

(defun provenance (form &optional (depth 0))
  "The specials behind FORM: those written in it, those behind its local aliases, and those in
the bodies of the kernel functions it calls (three levels)."
  (let ((found (specials-in form)))
    (labels ((scan (x)
               (cond ((and x (symbolp x) *alias-origin*)
                      (dolist (s (gethash x *alias-origin*)) (pushnew s found)))
                     ((comma-p x) (scan (sb-impl::comma-expr x)))
                     ((consp x)
                      (when (and (symbolp (car x)) (gethash (car x) *slot-of*)
                                 (nth-value 1 (gethash (gethash (car x) *slot-of*) *g*)))
                        (pushnew (gethash (car x) *slot-of*) found))
                      (when (and (symbolp (car x)) (< depth 3))
                        (let* ((defs (gethash (car x) *fn-defs*))
                               (node (and defs (null (cdr defs)) (eq (cdar defs) :function) (caar defs))))
                          (when (and node (eq (node-kind node) :defun))
                            (dolist (s (provenance (function-body (node-form node)) (1+ depth)))
                              (pushnew s found)))))
                      (scan (car x)) (scan (cdr x))))))
      (scan form))
    found))

(defun cut (test dead note)
  (when (and *prune* dead) (push (list test dead note (provenance test)) *cuts*)))

(defun walk-body (forms live)
  "Walk FORMS in order. Returns the test that made a definite exit from the function, or nil;
the forms after such an exit are dead."
  (let ((exit nil))
    (loop for tail on forms
          do (let ((e (walk (car tail) (and live (not exit)))))
               (when (and e live (not exit))
                 (setf exit e)
                 (when (cdr tail) (cut e (cdr tail) "after a definite exit")))))
    exit))

(defun walk-each (forms live)
  "Walk FORMS as independent expressions: no exit carries from one to the next."
  (dolist (f forms) (walk f live))
  nil)

(defun walk-lambda-list (ll live)
  "Walk the default forms of a lambda list. A special among the parameters is an unknown binding."
  (let ((mode :required))
    (dolist (p (if (listp ll) ll '()))
      (cond ((member p lambda-list-keywords) (setf mode p))
            ((symbolp p) (when (and live (kernel-special-p p)) (push (cons p :unknown) *events*)))
            ((consp p)
             (let ((var (if (consp (car p)) (second (car p)) (car p))))
               (when (and live (kernel-special-p var)) (push (cons var :unknown) *events*))
               (when (and (not (eq mode :required)) (cdr p))
                 (walk (second p) live)
                 (when (specials-in (second p)) (push (list var (second p)) *param-defaults*)))))))))

(defun walk-closure (lambda-list body live)
  (let ((*exit-ok* nil))
    (walk-lambda-list lambda-list live)
    (walk-body body live))
  nil)

(defun binding-var (b) (if (consp b) (car b) b))
(defun binding-init (b) (if (consp b) (second b) nil))

(defun walk-let (form live sequential)
  (let ((new-env *env*))
    (dolist (b (second form))
      (let ((var (binding-var b)) (init (binding-init b)))
        (let ((*env* (if sequential new-env *env*)))
          (walk init live)
          (let ((a (aeval init)))
            (cond ((kernel-special-p var)
                   (when live (push (cons var a) *events*))
                   (push (cons var (kept-value var a)) new-env))
                  ((and *aliases* (gethash var *aliases*))
                   (when *alias-origin* (setf (gethash var *alias-origin*) (provenance init)))
                   (push (cons var a) new-env))
                  (t (push (cons var :unknown) new-env)))))))
    (let ((*env* new-env)) (walk-body (cddr form) live))))

(defun walk-assignment (form live)
  (case (car form)
    ((setf setq psetf psetq)
     (loop for (place value) on (cdr form) by #'cddr
           do (when (consp place)
                (let ((exact (and (member (car form) '(setf setq)) (gethash (car place) *slot-of*))))
                  (dolist (key (accessors-in place))
                    (slot-event key (if (eq key exact) (aeval value) :unknown) live))))
              (cond ((kernel-special-p place)
                     (when live (push (cons place (aeval value)) *events*)))
                    ((and (consp place) (eq (car place) 'getf) (kernel-special-p (second place)))
                     (when live (push (cons (second place) :unknown) *events*))))))
    ((push pushnew)
     (dolist (key (accessors-in (third form))) (slot-event key :unknown live))
     (when (and live (kernel-special-p (third form))) (push (cons (third form) :truthy) *events*)))
    ((incf decf pop)
     (dolist (key (accessors-in (second form))) (slot-event key :unknown live))
     (when (and live (kernel-special-p (second form))) (push (cons (second form) :unknown) *events*)))
    ((shiftf rotatef remf)
     (dolist (arg (cdr form))
       (dolist (key (accessors-in arg)) (slot-event key :unknown live))
       (when (and live (kernel-special-p arg)) (push (cons arg :unknown) *events*))))
    (multiple-value-setq
     (dolist (v (second form))
       (when (and live (kernel-special-p v)) (push (cons v :unknown) *events*)))))
  (note (car form) +car+ live)
  (walk-each (cdr form) live))

(defun walk-loop (form live)
  (let ((prev nil))
    (dolist (x (cdr form))
      (cond ((and (consp x) (symbolp prev)
                  (member (symbol-name prev) '("FOR" "WITH" "AS" "AND" "INTO") :test #'string=))
             nil)                       ; a destructuring pattern
            (t (walk x live)))
      (setf prev x)))
  nil)

(defun walk (form live)
  "Record the symbols of FORM. Returns non-nil when FORM always leaves the function being walked."
  (cond
    ((symbolp form) (note form +arg+ live) nil)
    ((comma-p form) (walk (sb-impl::comma-expr form) live) nil)
    ((atom form) nil)
    ((consp (car form)) (walk (car form) live) (walk-each (cdr form) live))
    ((not (symbolp (car form))) (walk-each (cdr form) live))
    (t
     (let ((head (car form)))
       (case head
         (quote (walk-data (second form) live))
         (function (if (symbolp (second form)) (note (second form) +fun+ live) (walk (second form) live)) nil)
         (sb-int:quasiquote (walk-data (second form) live))
         (declare nil)
         (return-from
          (walk-each (cddr form) live)
          (and live *exit-ok* (eq (second form) *fn-name*) t))
         (error (note head +car+ live) (walk-each (cdr form) live) (and live *exit-ok* t))
         (when (walk (second form) live)
           (let* ((a (aeval (second form))) (dead (and live (av-false-p a)))
                  (exit (walk-body (cddr form) (and live (not dead)))))
             (when dead (cut (second form) (cddr form) "when"))
             (and exit (av-true-p a) (if (eq exit t) (second form) exit))))
         (unless (walk (second form) live)
           (let* ((a (aeval (second form))) (dead (and live (av-true-p a)))
                  (exit (walk-body (cddr form) (and live (not dead)))))
             (when dead (cut (second form) (cddr form) "unless"))
             (and exit (av-false-p a) (if (eq exit t) (second form) exit))))
         (if (walk (second form) live)
             (let ((a (aeval (second form))))
               (when (and live (av-false-p a)) (cut (second form) (list (third form)) "if, then arm"))
               (when (and live (av-true-p a) (cdddr form)) (cut (second form) (cdddr form) "if, else arm"))
               (let ((e1 (walk (third form) (and live (not (av-false-p a)))))
                     (e2 (walk-body (cdddr form) (and live (not (av-true-p a))))))
                 (cond ((av-true-p a) (and e1 (if (eq e1 t) (second form) e1)))
                       ((av-false-p a) (and e2 (if (eq e2 t) (second form) e2)))
                       (t (and e1 e2))))))
         (and (let ((cur live))
                (loop for tail on (cdr form)
                      do (walk (car tail) cur)
                         (when (and cur (av-false-p (aeval (car tail))) (cdr tail))
                           (cut (car tail) (cdr tail) "and")
                           (setf cur nil))))
              nil)
         (or (let ((cur live))
               (loop for tail on (cdr form)
                     do (walk (car tail) cur)
                        (when (and cur (av-true-p (aeval (car tail))) (cdr tail))
                          (cut (car tail) (cdr tail) "or")
                          (setf cur nil))))
             nil)
         (cond (let ((cur live) (exit nil))
                 (dolist (clause (cdr form))
                   (when (consp clause)
                     (walk (car clause) cur)
                     (let* ((a (aeval (car clause)))
                            (e (walk-body (cdr clause) (and cur (not (av-false-p a))))))
                       (when (and cur (av-false-p a) (cdr clause)) (cut (car clause) (cdr clause) "cond clause"))
                       (when (and cur (av-true-p a))
                         (let ((rest (cdr (member clause (cdr form)))))
                           (when rest (cut (car clause) rest "cond, later clauses")))
                         (when e (setf exit (if (eq e t) (car clause) e)))
                         (setf cur nil)))))
                 exit))
         ((case ecase ccase)
          (walk (second form) live)
          (let ((k (aeval (second form))) (taken nil))
            (dolist (clause (cddr form))
              (when (consp clause)
                (let ((on (cond ((not (consp k)) live)
                                (taken nil)
                                ((clause-matches-p (car clause) (cdr k)) (setf taken t) live)
                                (t nil))))
                  (when (and live (not on)) (cut (second form) (cdr clause) "case clause"))
                  (walk-body (cdr clause) on)))))
          nil)
         ((typecase etypecase ctypecase)
          (walk (second form) live)
          (dolist (clause (cddr form))
            (when (consp clause) (walk-data (car clause) live) (walk-body (cdr clause) live)))
          nil)
         ((let let*) (walk-let form live (eq head 'let*)))
         ((progn locally) (walk-body (cdr form) live))
         ((setf setq psetf psetq push pushnew incf decf pop multiple-value-setq shiftf rotatef remf)
          (walk-assignment form live))
         ((defun defmacro)
          (let ((*fn-name* (second form)) (*exit-ok* (eq head 'defun)))
            (walk-lambda-list (third form) live)
            (walk-body (cdddr form) live))
          nil)
         (lambda (walk-closure (second form) (cddr form) live))
         (macrolet
          (dolist (def (second form)) (walk-closure (second def) (cddr def) live))
          (let ((*shadow* (append (mapcar #'car (second form)) *shadow*))) (walk-body (cddr form) live)))
         ((flet labels)
          ;; the body first, to learn which local functions it uses; then those, and what they use
          (let* ((names (mapcar #'car (second form)))
                 (cells (mapcar (lambda (n) (cons n nil)) names))
                 (done '())
                 (exit (let ((*shadow* (append names *shadow*)) (*local-used* (append cells *local-used*)))
                         (walk-body (cddr form) live))))
            (let ((*shadow* (if (eq head 'flet) *shadow* (append names *shadow*)))
                  (*local-used* (if (eq head 'flet) *local-used* (append cells *local-used*))))
              (loop
                (let ((def (find-if (lambda (d) (and (cdr (assoc (car d) cells)) (not (member d done))))
                                    (second form))))
                  (unless def (return))
                  (push def done)
                  (walk-closure (second def) (cddr def) live)))
              (dolist (def (second form))
                (unless (member def done)
                  (when (and live *prune*)
                    (push (list (car def) (cddr def) "local function never used live" nil) *cuts*))
                  (walk-closure (second def) (cddr def) nil))))
            exit))
         (defmethod
          (let ((rest (cddr form)))
            (loop while (and rest (atom (car rest))) do (pop rest))
            (dolist (p (car rest))
              (when (and (consp p) (symbolp (second p))) (note (second p) +quote+ live)))
            (walk-closure nil (cdr rest) live)))
         (defstruct
          (let ((head2 (second form)))
            (when (consp head2)
              (dolist (o (cdr head2))
                (when (and (consp o) (member (car o) '(:include :print-function :print-object)))
                  (walk-data (second o) live))))
            (dolist (slot (cddr form))
              (when (consp slot) (walk (second slot) live))))
          nil)
         ((defvar defparameter defconstant) (walk (third form) live) nil)
         ((dolist dotimes)
          (walk-each (cdr (second form)) live)
          (let ((empty (and live (eq head 'dolist) (av-false-p (aeval (second (second form)))))))
            (when empty (cut (second (second form)) (cddr form) "dolist over an empty list"))
            (walk-body (cddr form) (and live (not empty))))
          nil)
         ((do do*)
          (dolist (b (second form)) (when (consp b) (walk-each (cdr b) live)))
          (walk-each (third form) live) (walk-body (cdddr form) live) nil)
         (multiple-value-bind
          (dolist (v (second form)) (when (and live (kernel-special-p v)) (push (cons v :unknown) *events*)))
          (walk (third form) live)
          (walk-body (cdddr form) live))
         (destructuring-bind
          (dolist (v (specials-in (second form))) (when live (push (cons v :unknown) *events*)))
          (walk (third form) live)
          (walk-body (cdddr form) live))
         (handler-case
          (walk (second form) live)
          (dolist (clause (cddr form))
            (when (consp clause)
              (walk-data (car clause) live)
              (walk-body (cddr clause) live)))
          nil)
         (handler-bind
          (dolist (b (second form)) (walk-data (car b) live) (walk-each (cdr b) live))
          (walk-body (cddr form) live)
          nil)
         ((with-open-file with-open-stream with-output-to-string with-input-from-string)
          (walk-each (cdr (second form)) live) (walk-body (cddr form) live) nil)
         (loop (walk-loop form live))
         ((remove-if-not remove-if mapcar mapcan mapc some every find-if count-if position-if)
          (note head +car+ live)
          (note-keywords (cdr form) live)
          (let ((empty (and live (cddr form) (every (lambda (l) (av-false-p (aeval l)))
                                                    (loop for a in (cddr form) until (keywordp a) collect a)))))
            (when empty (cut (third form) (list (second form)) "function over an empty list"))
            (walk (second form) (and live (not empty)))
            (walk-each (cddr form) live)))
         (t (note head +car+ live)
            (note-keywords (cdr form) live)
            (when (find :macro (gethash head *fn-defs*) :key #'cdr)
              (dolist (key (accessors-in (cdr form))) (slot-event key :unknown live)))
            (walk-each (cdr form) live)))))))

;;; Local aliases: a LET variable may carry a known value when the name is bound exactly once in
;;; the toplevel form, by a LET, and is never assigned or bound by any other construct.
(defun binding-tables (form)
  "Two tables for a toplevel form: the LET variables that may carry a known value, and every
symbol that is assigned somewhere in the form."
  (let ((lets (make-hash-table :test 'eq)) (taint (make-hash-table :test 'eq))
        (assigned (make-hash-table :test 'eq)) (guards '()))
    (labels ((taint-tree (x) (cond ((and x (symbolp x)) (setf (gethash x taint) t))
                                   ((consp x) (taint-tree (car x)) (taint-tree (cdr x)))))
             (assign (x)
               (when (and x (symbolp x))
                 (setf (gethash x taint) t)
                 (unless (eq (gethash x assigned) t)
                   (setf (gethash x assigned) (if (member x guards) :guarded t)))))
             (scan (x)
               (cond ((comma-p x) (scan (sb-impl::comma-expr x)))
                     ((and (consp x) (eq (car x) 'when) (symbolp (second x)) (second x)
                           (not (member (second x) guards)))
                      (push (second x) guards)
                      (scan (cons 'progn (cddr x)))
                      (pop guards))
                     ((consp x)
                      (let ((head (car x)))
                        (when (symbolp head)
                          (case head
                            ((let let*) (when (listp (second x))
                                          (dolist (b (second x))
                                            (let ((v (binding-var b))) (when (symbolp v) (incf (gethash v lets 0)))))))
                            ((setf setq psetf psetq)
                             (loop for (place) on (cdr x) by #'cddr
                                   do (cond ((symbolp place) (assign place))
                                            ((and (consp place) (member (car place) '(getf values)))
                                             (mapc #'assign (cdr place))))))
                            ((push pushnew) (assign (third x)))
                            ((incf decf pop) (assign (second x)))
                            (multiple-value-setq (when (listp (second x)) (mapc #'assign (second x))))
                            ((multiple-value-bind destructuring-bind lambda
                              dolist dotimes with-open-file with-output-to-string with-input-from-string)
                             (taint-tree (second x)))
                            ((defun defmacro) (taint-tree (third x)))
                            ((flet labels macrolet)
                             (when (listp (second x))
                               (dolist (d (second x)) (when (consp d) (taint-tree (second d))))))
                            ((do do*) (when (listp (second x))
                                        (dolist (b (second x)) (taint-tree (binding-var b)))))
                            (handler-case (dolist (c (cddr x)) (when (consp c) (taint-tree (second c)))))
                            (loop (loop for (a b) on (cdr x)
                                        do (when (and (symbolp a)
                                                      (member (symbol-name a) '("FOR" "WITH" "AS" "AND" "INTO")
                                                              :test #'string=))
                                             (taint-tree b)
                                             (when (symbolp b) (assign b)))))))
                        (loop for tail = x then (cdr tail) while (consp tail) do (scan (car tail))))))))
      (scan form))
    (let ((ok (make-hash-table :test 'eq)))
      (maphash (lambda (v n) (when (and (= n 1) (not (gethash v taint)) (not (kernel-special-p v)))
                               (setf (gethash v ok) t)))
               lets)
      (values ok assigned))))

(defstruct result occ events cuts param-defaults)

(defun walk-node (node &key (prune t) seed-env)
  (let ((*occ* (make-hash-table :test 'eq)) (*events* '()) (*cuts* '()) (*prune* prune)
        (*shadow* '()) (*param-defaults* '()) (*env* seed-env)
        (*aliases* (and prune (node-aliases node))) (*assigned* (node-assigned node))
        (*fn-name* nil) (*exit-ok* nil) (*summary-stack* '()) (*local-used* '())
        (*alias-origin* (and prune (make-hash-table :test 'eq))))
    (let ((*g* (if prune *g* (make-hash-table :test 'eq))))
      (walk (node-form node) t))
    ;; a macro can bind or assign any special its expansion names
    (when (eq (node-kind node) :defmacro)
      (dolist (v (specials-in (node-form node))) (push (cons v :unknown) *events*))
      (labels ((scan (x)
                 (cond ((comma-p x) (scan (sb-impl::comma-expr x)))
                       ((consp x)
                        (when (and (symbolp (car x)) (gethash (car x) *slot-of*))
                          (push (cons (gethash (car x) *slot-of*) :unknown) *events*))
                        (loop for tail = x then (cdr tail) while (consp tail) do (scan (car tail)))))))
        (scan (node-form node))))
    (make-result :occ *occ* :events *events* :cuts (reverse *cuts*) :param-defaults *param-defaults*)))

;;; ------------------------------------------------------------------ edges

(defun live-bits (bits) (ash bits -4))

(defun edge-allowed-p (node symbol role bits &optional (live t))
  (let ((b (if live (live-bits bits) (logand bits 15))) (any (logand bits 15)))
    (ecase role
      (:function
       (if (node-callees node)
           (or (and (gethash symbol (node-callees node))
                    (or (logtest b 3)
                        ;; a compiled callee that the walker saw in no call position
                        (and (not (logtest any 7)) (logtest b 8))))
               (logtest b 4)
               (and (gethash symbol *inline*) (logtest b 3)))
           (logtest b 7)))
      (:macro (if (eq (node-kind node) :defmacro) (logtest b 5) (logtest b 1)))
      (:struct-fn (logtest b 7))
      (:type (logtest b 4))
      (:condition (logtest b 5)))))

(defvar *manual-cuts*
  (with-open-file (s (merge-pathnames "manual-cuts.lisp" cl-user::*here*))
    (let ((*package* (find-package '#:lisploop2))) (read s))))

(defun manual-cut-p (node symbol)
  "True when a manual cut drops the reference from NODE to SYMBOL under the current values."
  (some (lambda (c)
          (and (eq (first c) (node-name node)) (eq (second c) symbol)
               (every (lambda (pair) (equal (gethash (first pair) *g* :unknown) (known (second pair))))
                      (third c))))
        *manual-cuts*))

(defun node-targets (node result &optional (live t))
  "The kernel nodes NODE refers to: functions, macros, structures and variables."
  (let ((out '()))
    (maphash (lambda (symbol bits)
               (dolist (def (gethash symbol *fn-defs*))
                 (when (and (not (eq (car def) node)) (edge-allowed-p node symbol (cdr def) bits live)
                            (not (and live *prune* (manual-cut-p node symbol))))
                   (pushnew (car def) out)))
               (when (plusp (if live (live-bits bits) (logand bits 15)))
                 (dolist (v (gethash symbol *var-defs*))
                   (unless (eq v node) (pushnew v out)))))
             (result-occ result))
    ;; a structure brings its print methods
    (dolist (d (node-defines node))
      (when (eq (cdr d) :type)
        (dolist (m (gethash (car d) *attached*)) (pushnew m out))))
    out))

(defun set-defaults (table &key free (slots t))
  "The load-time value of every kernel special, but for those in FREE."
  (clrhash table)
  (when slots (maphash (lambda (key v) (unless (eq v :unknown) (setf (gethash key table) v))) *slot-default*))
  (maphash (lambda (symbol nodes) (declare (ignore nodes))
             (when (and (boundp symbol) (not (member symbol free)))
               (setf (gethash symbol table) (av-of-value (symbol-value symbol)))))
           *var-defs*)
  table)

(defun reach (roots g &key (prune t))
  "Nodes reachable from ROOTS, with the specials as G says, to a fixpoint. Returns the set of
nodes, the results of the last walk, and the final G."
  (let ((*g* g) (*prune* prune))
    (loop
      (let ((seen (make-hash-table :test 'eq)) (results (make-hash-table :test 'eq))
            (queue (copy-list roots)) (changed nil))
        (dolist (r roots) (setf (gethash r seen) t))
        (loop while queue
              do (let* ((n (pop queue)) (r (walk-node n :prune prune)))
                   (setf (gethash n results) r)
                   (dolist (target (node-targets n r))
                     (unless (gethash target seen)
                       (setf (gethash target seen) n)      ; the node that first led here
                       (setf queue (nconc queue (list target)))))))
        (when prune
          (maphash (lambda (n r) (declare (ignore n))
                     (dolist (e (result-events r))
                       (let* ((cur (gethash (car e) g :unknown)) (new (av-join cur (cdr e))))
                         (unless (equal cur new)
                           (setf changed t)
                           (if (eq new :unknown) (remhash (car e) g) (setf (gethash (car e) g) new))))))
                   results))
        (unless changed (return (values seen results g)))))))

;;; ------------------------------------------------------------------ gates and tests

(defstruct gnode file kind name form line0)

(defun read-script-file (path)
  (handler-case
      (loop for top in (read-tops path)
            for form = (top-form top)
            for head = (and (consp form) (car form))
            collect (make-gnode :file (file-namestring path) :form form :line0 (top-line0 top)
                                :kind (case head
                                        ((defun defmacro) :def)
                                        ((in-package declaim defpackage) :skip)
                                        (t :top))
                                :name (and (member head '(defun defmacro)) (second form))))
    (error (e) (format t "could not read ~a: ~a~%" path e) nil)))

(defvar *script-cache* (make-hash-table :test 'equal))
(defun script-nodes (path)
  (multiple-value-bind (v hit) (gethash (namestring path) *script-cache*)
    (if hit v (setf (gethash (namestring path) *script-cache*) (read-script-file path)))))

(defun script-includes (path)
  "The files a script loads, by the string literals of its toplevel LOAD forms; never the kernel."
  (let ((found '()))
    (labels ((strings (x) (cond ((and (stringp x) (> (length x) 5)
                                      (string= ".lisp" (subseq x (- (length x) 5)))
                                      (not (search "load.lisp" x)))
                                 (push x found))
                                ((consp x) (strings (car x)) (strings (cdr x)))))
             (loads (x) (cond ((and (consp x) (eq (car x) 'load)) (strings x))
                              ((consp x) (loads (car x)) (loads (cdr x))))))
      (dolist (g (script-nodes path))
        (when (eq (gnode-kind g) :top) (loads (gnode-form g)))))
    (remove-duplicates (mapcar (lambda (s) (merge-pathnames s path)) found) :test #'equal)))

(defun script-closure (path)
  (let ((seen '()) (queue (list path)))
    (loop while queue
          do (let ((p (pop queue)))
               (unless (member (namestring p) seen :test #'string= :key #'namestring)
                 (when (probe-file p)
                   (push p seen)
                   (setf queue (append queue (script-includes p)))))))
    (nreverse seen)))

(defun script-walk (gnode &optional seed-env)
  (let ((*occ* (make-hash-table :test 'eq)) (*events* '()) (*cuts* '()) (*prune* nil) (*shadow* '())
        (*param-defaults* '()) (*env* seed-env) (*aliases* nil) (*assigned* nil)
        (*fn-name* nil) (*exit-ok* nil) (*use-summaries* nil)
        (*g* (make-hash-table :test 'eq)))
    (walk (gnode-form gnode) t)
    (values *occ* *events*)))

(defun kernel-refs (occ)
  "Kernel nodes that script code with the occurrences OCC refers to."
  (let ((out '()))
    (maphash (lambda (symbol bits)
               (dolist (def (gethash symbol *fn-defs*))
                 (when (ecase (cdr def)
                         ((:function :struct-fn) (logtest bits 7))
                         (:macro (logtest bits 1))
                         (:type (logtest bits 4))
                         (:condition (logtest bits 5)))
                   (pushnew (car def) out)))
               (dolist (v (gethash symbol *var-defs*)) (pushnew v out)))
             occ)
    out))

(defun script-roots (paths &key seed-env (closure t))
  "Kernel nodes referred to by the code that runs when the scripts PATHS are loaded: their
toplevel forms and the script functions those reach. With CLOSURE nil, every form of the files.
Returns the nodes, and the events on kernel specials in that code."
  (let* ((files (remove-duplicates (if closure (mapcan #'script-closure paths) (copy-list paths))
                                   :test #'equal :key #'namestring))
         (gnodes (mapcan (lambda (p) (copy-list (script-nodes p))) files))
         (local (make-hash-table :test 'eq)) (seen (make-hash-table :test 'eq))
         (queue (remove-if-not (lambda (g) (or (not closure) (eq (gnode-kind g) :top))) gnodes))
         (refs '()) (events '()) (redefined '()))
    (dolist (g gnodes) (when (gnode-name g) (push g (gethash (gnode-name g) local))))
    (dolist (g queue) (setf (gethash g seen) t))
    (loop while queue
          do (let ((g (pop queue)))
               (unless (eq (gnode-kind g) :skip)
                 (multiple-value-bind (occ ev) (script-walk g seed-env)
                   (setf events (append ev events))
                   (dolist (n (kernel-refs occ))
                     (if (and (node-name n) (gethash (node-name n) local)
                              (member (node-kind n) '(:defun :defmacro)))
                         (pushnew (node-name n) redefined)
                         (pushnew n refs)))
                   (maphash (lambda (symbol bits)
                              (when (logtest bits 7)
                                (dolist (l (gethash symbol local))
                                  (unless (gethash l seen) (setf (gethash l seen) t) (push l queue)))))
                            occ)))))
    (values refs events files redefined)))

;;; ------------------------------------------------------------------ the analysis

(defun nodes-named (&rest symbols)
  (loop for s in symbols
        append (or (mapcar #'car (gethash s *fn-defs*))
                   (error "no kernel function ~a" s))))

(defun gate (name) (merge-pathnames (format nil "gates/~a.lisp" name) cl-user::*v2*))

(defun set-of (table) (loop for n being the hash-keys of table collect n))

(defun x5-option-seed ()
  "The option variables of gates/x5.lisp at the defaults of x5.py: every flag and index 0."
  (let ((names '()))
    (labels ((scan (x) (cond ((and (consp x) (eq (car x) 'destructuring-bind) (listp (second x))
                                   (member 'lisploop2::transport (second x)))
                              (setf names (remove-if (lambda (s) (member s lambda-list-keywords)) (second x))))
                             ((consp x) (scan (car x)) (scan (cdr x))))))
      (dolist (g (script-nodes (gate "x5"))) (scan (gnode-form g))))
    (loop for n in names
          unless (member (symbol-name n) '("SEED" "PANEL" "BATCH" "BUDGET" "TRIAL" "SECONDS" "STEPS" "INTERVAL"
                                           "RESUME" "CELLS" "MARKS")
                         :test #'string=)
            collect (cons n (known 0)))))

(defun apply-events (g events)
  "Script bindings replace the load-time value: join the events of each special among themselves."
  (let ((seen (make-hash-table :test 'eq)))
    (dolist (e events)
      (let ((new (if (gethash (car e) seen) (av-join (gethash (car e) g :unknown) (cdr e)) (cdr e))))
        (setf (gethash (car e) seen) t)
        (if (eq new :unknown) (remhash (car e) g) (setf (gethash (car e) g) new))))
    g))

(defun free-all () (make-hash-table :test 'eq))

(defvar *log*)
(defun logf (control &rest args)
  (apply #'format *log* control args) (terpri *log*)
  (apply #'format t control args) (terpri))

(defun count-kind (set kind) (count-if (lambda (n) (eq (node-kind n) kind)) (set-of set)))

(defun main ()
  (ensure-directories-exist cl-user::*out*)
  (load-kernel-nodes)
  (with-open-file (*log* (merge-pathnames "graph-log.txt" cl-user::*out*) :direction :output :if-exists :supersede)
    (let* ((public-roots (script-roots (list (gate "public"))))
           ;; X4, default arm (plain): the calls on that arm's path, by hand
           (x4-roots (nodes-named 'lisploop2::load-library 'lisploop2::read-task 'lisploop2::read-value
                                  'lisploop2::compact-terms 'lisploop2::solve-task 'lisploop2::reset-tallies
                                  'lisploop2::program-value 'lisploop2::cell= 'lisploop2::ledger-counts
                                  'lisploop2::reorient 'lisploop2::scope-names))
           (load-roots (remove :toplevel *nodes* :key #'node-kind :test-not #'eq))
           (roots0 (remove-duplicates (append (nodes-named 'lisploop2::solve-task) public-roots x4-roots load-roots)))
           (free0 '(lisploop2::*library* lisploop2::*solvers* lisploop2::*stop-on-search-defect*))
           (g0 (set-defaults (make-hash-table :test 'eq) :free free0)))
      (logf "kernel nodes ~d (defun ~d, defmacro ~d, defmethod ~d, defstruct ~d, defvar ~d, toplevel ~d)"
            (length *nodes*) (count :defun *nodes* :key #'node-kind) (count :defmacro *nodes* :key #'node-kind)
            (count :defmethod *nodes* :key #'node-kind) (count :defstruct *nodes* :key #'node-kind)
            (count :defvar *nodes* :key #'node-kind) (count :toplevel *nodes* :key #'node-kind))
      (logf "shadowed (redefined later): ~a" (mapcar #'node-name (remove-if-not #'node-shadowed *nodes*)))
      (multiple-value-bind (r0 results0 g0) (reach roots0 g0)
        (logf "R0: ~d nodes, ~d defuns" (hash-table-count r0) (count-kind r0 :defun))
        ;; --- everything free from the same roots
        (let* ((r1 (reach roots0 (free-all) :prune nil))
               ;; --- X5
               (seed (x5-option-seed)))
          (logf "R0+R1 (no pruning): ~d nodes, ~d defuns" (hash-table-count r1) (count-kind r1 :defun))
          (multiple-value-bind (x5-train-roots x5-train-events) (script-roots (list (gate "x5")) :seed-env seed)
            (multiple-value-bind (x5-all-roots x5-all-events)
                (script-roots (list (gate "x5") (gate "x5-score") (gate "x5-account")))
              (let* ((g2a (apply-events (set-defaults (make-hash-table :test 'eq) :slots nil) x5-train-events))
                     (x5a-roots (append x5-train-roots load-roots))
                     (x5b-roots (append x5-all-roots load-roots))
                     (g2b (let ((g (set-defaults (make-hash-table :test 'eq) :slots nil)))
                            (dolist (e x5-all-events g) (remhash (car e) g)))))
                (logf "x5.lisp at x5.py defaults sets: ~{~a~^ ~}"
                      (loop for e in (remove-duplicates x5-train-events :key #'car :from-end t)
                            collect (format nil "~a=~a" (sym-name (car e))
                                            (let ((v (gethash (car e) g2a :unknown)))
                                              (if (consp v) (sym-name (cdr v)) v)))))
                (logf "specials bound in x5, x5-score, x5-account scripts (free in R2b): ~{~a~^ ~}"
                      (mapcar #'sym-name (remove-duplicates (mapcar #'car x5-all-events))))
                (multiple-value-bind (r2a results2a g2a) (reach x5a-roots g2a)
                  (declare (ignorable results2a))
                  (multiple-value-bind (r2b results2b g2b) (reach x5b-roots g2b)
                    (declare (ignorable results2b g2b))
                    (let* ((r2c (reach x5b-roots (free-all) :prune nil))
                           (gate-files (directory (merge-pathnames "gates/*.lisp" cl-user::*v2*)))
                           (test-files (directory (merge-pathnames "tests/*.lisp" cl-user::*v2*)))
                           (gate-roots (script-roots gate-files :closure nil))
                           (test-roots (script-roots test-files :closure nil))
                           (rg (reach gate-roots (free-all) :prune nil))
                           (rt (reach test-roots (free-all) :prune nil)))
                      (logf "R2a (x5.lisp, defaults): ~d nodes, ~d defuns" (hash-table-count r2a) (count-kind r2a :defun))
                      (logf "R2b (x5 scripts, options free): ~d nodes, ~d defuns" (hash-table-count r2b) (count-kind r2b :defun))
                      (logf "R2c (x5 scripts, all free): ~d nodes, ~d defuns" (hash-table-count r2c) (count-kind r2c :defun))
                      (logf "gates (all free): ~d nodes, ~d defuns; tests: ~d nodes, ~d defuns"
                            (hash-table-count rg) (count-kind rg :defun) (hash-table-count rt) (count-kind rt :defun))
                      (write-outputs roots0 public-roots x4-roots g0 r0 results0 r1 r2a g2a r2b r2c rg rt
                                     gate-roots test-roots free0 x5a-roots
                                     (remove-if-not (lambda (v) (and (kernel-special-p v) (nth-value 1 (gethash v g2a))))
                                                    (remove-duplicates (mapcar #'car x5-train-events)))))))))))))))

;;; ------------------------------------------------------------------ switch tags

(defun cut-switches (results)
  "Specials whose known value decided some pruned test in the walks RESULTS."
  (let ((found '()))
    (maphash (lambda (n r) (declare (ignore n))
               (dolist (c (result-cuts r))
                 (dolist (s (fourth c)) (pushnew s found))))
             results)
    found))

(defun all-cut-switches (g)
  "Specials that decide a pruned test in any kernel node at all, under G."
  (let ((*g* g) (found (remove-duplicates (loop for c in *manual-cuts* append (mapcar #'first (third c))))))
    (dolist (n *nodes* found)
      (unless (member (node-kind n) '(:package :declaim))
        (dolist (c (result-cuts (walk-node n)))
          (dolist (s (fourth c))
            (when (gethash s g) (pushnew s found))))))))

(defun copy-table (table)
  (let ((new (make-hash-table :test 'eq)))
    (maphash (lambda (k v) (setf (gethash k new) v)) table)
    new))

(defun unpruned-in-degree ()
  "For each kernel node, the kernel nodes that refer to it with no pruning."
  (let ((in (make-hash-table :test 'eq)))
    (dolist (n *nodes* in)
      (unless (member (node-kind n) '(:package :declaim))
        (dolist (target (node-targets n (walk-node n :prune nil) nil))
          (push n (gethash target in)))))))

(defun write-outputs (roots0 public-roots x4-roots g0 r0 results0 r1 r2a g2a r2b r2c rg rt gate-roots test-roots free0
                      x5a-roots x5-options)
  (let* ((out cl-user::*out*)
         (switches (sort (remove-if #'keywordp (all-cut-switches g0)) #'string< :key #'symbol-name))
         (unlock (make-hash-table :test 'eq))   ; node -> switches that alone unlock it
         (needs (make-hash-table :test 'eq))    ; node -> switches without which it stays unreached
         (in-degree (unpruned-in-degree))
         (x5-unlock (make-hash-table :test 'eq))
         (r2t (let ((g (copy-table g2a)))        ; the runner of x5.lisp with every option free
                (dolist (s x5-options) (remhash s g))
                (reach x5a-roots g)))
         (gate-direct (make-hash-table :test 'eq)) (test-direct (make-hash-table :test 'eq)))
    (dolist (n gate-roots) (setf (gethash n gate-direct) t))
    (dolist (n test-roots) (setf (gethash n test-direct) t))
    (logf "specials with a known load-time value that decide a test somewhere: ~d" (length switches))
    (dolist (s switches)
      ;; S alone made free
      (let ((g (copy-table g0)))
        (remhash s g)
        (let ((r (reach roots0 g)))
          (maphash (lambda (n v) (declare (ignore v)) (unless (gethash n r0) (push s (gethash n unlock)))) r)))
      ;; everything free but S
      (let ((g (make-hash-table :test 'eq)))
        (setf (gethash s g) (gethash s g0))
        (let ((r (reach roots0 g)))
          (maphash (lambda (n v) (declare (ignore v))
                     (unless (or (gethash n r0) (gethash n r)) (push s (gethash n needs))))
                   r1))))
    (dolist (s x5-options)
      (let ((g (copy-table g2a)))
        (remhash s g)
        (let ((r (reach x5a-roots g)))
          (maphash (lambda (n v) (declare (ignore v)) (unless (gethash n r2a) (push s (gethash n x5-unlock)))) r))))
    (with-open-file (s (merge-pathnames "roots.txt" out) :direction :output :if-exists :supersede)
      (format s "R0 roots: solve-task, and the kernel names gates/public.lisp refers to on load:~%~{  ~a~%~}"
              (sort (remove nil (mapcar (lambda (n) (and (node-name n) (sym-name (node-name n)))) public-roots)) #'string<))
      (format s "X4 plain arm, by hand:~%~{  ~a~%~}" (mapcar (lambda (n) (sym-name (node-name n))) x4-roots))
      (format s "Specials left free in R0 (set by the gates): ~{~a~^ ~}~%" (mapcar #'sym-name free0))
      (format s "Slot names that no live code in R0 writes, with the default they keep:~%~{  ~a~%~}"
              (sort (loop for key being the hash-keys of *slot-default*
                          when (nth-value 1 (gethash key g0))
                            collect (format nil "~(~a~) ~a" key (let ((v (gethash key g0))) (if (consp v) (sym-name (cdr v)) v))))
                    #'string<))
      (format s "Specials that reached code rebinds or assigns to another value, so unknown in R0:~%~{  ~a~%~}"
              (sort (loop for sym being the hash-keys of *var-defs*
                          when (and (boundp sym) (not (member sym free0))
                                    (not (equal (gethash sym g0 :unknown) (av-of-value (symbol-value sym)))))
                            collect (format nil "~a load-time ~a now ~a" (sym-name sym) (one-line (symbol-value sym) 40)
                                            (gethash sym g0 :unknown)))
                    #'string<)))
    ;; cuts, in R0's final walk
    (with-open-file (s (merge-pathnames "cuts.tsv" out) :direction :output :if-exists :supersede)
      (tsv s "switches" "file" "line0" "line1" "function" "how" "test" "functions_cut" "dead_code")
      (dolist (c *manual-cuts*)
        (let ((n (first (nodes-named (first c)))))
          (when (gethash n r0)
            (tsv s (format nil "~{~a~^ ~}" (mapcar (lambda (p) (sym-name (first p))) (third c)))
                 (node-file n) (node-line0 n) (node-line1 n) (sym-name (first c)) "manual"
                 (one-line (fourth c) 600) (sym-name (second c)) ""))))
      (dolist (n *nodes*)
        (let ((r (gethash n results0)))
          (when r
            (let ((live (let ((*g* g0) (*prune* t)) (node-targets n r t))))
              (dolist (c (result-cuts r))
                (let* ((dead-occ (let ((*occ* (make-hash-table :test 'eq)) (*events* nil) (*cuts* nil)
                                       (*prune* nil) (*shadow* nil) (*param-defaults* nil) (*env* nil)
                                       (*aliases* nil) (*assigned* nil) (*fn-name* nil) (*exit-ok* nil)
                                       (*use-summaries* nil) (*g* (make-hash-table :test 'eq)))
                                   (walk-each (second c) t) *occ*))
                       (lost (remove-if (lambda (target) (member target live))
                                        (node-targets n (make-result :occ dead-occ) t))))
                  (tsv s (format nil "~{~a~^ ~}" (mapcar #'sym-name (remove-if-not (lambda (v) (gethash v g0))
                                                                                    (fourth c))))
                       (node-file n) (node-line0 n) (node-line1 n) (sym-name (node-name n)) (third c)
                       (one-line (first c) 100)
                       (format nil "~{~a~^ ~}" (mapcar (lambda (x) (sym-name (node-name x)))
                                                        (remove :defvar lost :key #'node-kind)))
                       (one-line (second c) 160)))))))))
    ;; nodes
    (with-open-file (s (merge-pathnames "nodes.tsv" out) :direction :output :if-exists :supersede)
      (tsv s "id" "kind" "name" "file" "line0" "line1" "lines" "class" "unlocked_by" "needs" "in_r0" "in_r1"
           "in_x5_default" "in_x5_options" "in_x5_anyswitch" "in_gates" "in_tests" "gate_direct" "test_direct"
           "n_callers" "shadowed" "r0_via" "first_via" "in_x5_runner_options" "x5_unlocked_by")
      (dolist (n *nodes*)
        (unless (member (node-kind n) '(:package :declaim))
          (let* ((class (cond ((node-shadowed n) "R4")
                              ((gethash n r0) "R0") ((gethash n r1) "R1")
                              ((gethash n r2a) "R2a") ((gethash n r2b) "R2b") ((gethash n r2c) "R2c")
                              ((or (gethash n rg) (gethash n rt)) "R3")
                              (t "R4"))))
            (flet ((b (x) (if x 1 0))
                   (via (x) (cond ((node-p x) (if (node-name x) (sym-name (node-name x)) (format nil "toplevel:~a:~d" (node-file x) (node-line0 x))))
                                  (x "root") (t ""))))
              (tsv s (node-id n) (string-downcase (symbol-name (node-kind n)))
                   (if (node-name n) (sym-name (node-name n)) (one-line (node-form n) 50))
                   (node-file n) (node-line0 n) (node-line1 n) (1+ (- (node-line1 n) (node-line0 n))) class
                   (format nil "~{~a~^ ~}" (mapcar #'sym-name (sort (copy-list (gethash n unlock)) #'string< :key #'symbol-name)))
                   (format nil "~{~a~^ ~}" (mapcar #'sym-name (sort (copy-list (gethash n needs)) #'string< :key #'symbol-name)))
                   (b (gethash n r0)) (b (gethash n r1)) (b (gethash n r2a)) (b (gethash n r2b)) (b (gethash n r2c))
                   (b (gethash n rg)) (b (gethash n rt)) (b (gethash n gate-direct)) (b (gethash n test-direct))
                   (length (remove-duplicates (gethash n in-degree))) (b (node-shadowed n))
                   (via (gethash n r0))
                   (via (or (gethash n r0) (gethash n r1) (gethash n r2a) (gethash n r2b) (gethash n r2c)
                            (gethash n rg) (gethash n rt)))
                   (b (gethash n r2t))
                   (format nil "~{~a~^ ~}" (mapcar #'sym-name (sort (copy-list (gethash n x5-unlock)) #'string< :key #'symbol-name)))))))))
    ;; specials each function reads
    (with-open-file (s (merge-pathnames "specials-read.tsv" out) :direction :output :if-exists :supersede)
      (tsv s "function" "file" "line0" "specials")
      (dolist (n *nodes*)
        (when (member (node-kind n) '(:defun :defmacro :defmethod))
          (let ((vars (loop for sym being the hash-keys of (result-occ (walk-node n :prune nil))
                            when (kernel-special-p sym) collect (sym-name sym))))
            (when vars
              (tsv s (sym-name (node-name n)) (node-file n) (node-line0 n) (format nil "~{~a~^ ~}" (sort vars #'string<))))))))
    ;; the value of every special in each analysis
    (with-open-file (s (merge-pathnames "special-values.tsv" out) :direction :output :if-exists :supersede)
      (tsv s "special" "load_value" "r0_value" "x5_default_value" "decides_a_test")
      (dolist (sym (sort (loop for k being the hash-keys of *var-defs* collect k) #'string< :key #'symbol-name))
        (flet ((show (g) (let ((v (gethash sym g :unknown))) (if (consp v) (sym-name (cdr v)) (string-downcase (symbol-name v))))))
          (tsv s (sym-name sym) (if (boundp sym) (one-line (symbol-value sym) 60) "<unbound>")
               (show g0) (show g2a) (if (member sym switches) 1 0)))))
    ;; validation of the edge filter: compiled callees that the source walk does not explain
    (with-open-file (s (merge-pathnames "callee-check.tsv" out) :direction :output :if-exists :supersede)
      (tsv s "function" "file" "unexplained_compiled_callees" "source_refs_dropped_by_filter")
      (let ((unexplained 0) (dropped 0))
        (dolist (n *nodes*)
          (when (node-callees n)
            (let* ((r (walk-node n :prune nil)) (targets (node-targets n r nil))
                   (via-macro (loop for m in targets
                                    when (member (node-kind m) '(:defmacro))
                                      append (node-targets m (walk-node m :prune nil) nil)))
                   (missing (loop for sym being the hash-keys of (node-callees n)
                                  when (and (gethash sym *fn-defs*)
                                            (not (eq sym (node-name n)))
                                            (notany (lambda (def) (or (member (car def) targets)
                                                                      (member (car def) via-macro)))
                                                    (gethash sym *fn-defs*)))
                                    collect (sym-name sym)))
                   (drop (loop for sym being the hash-keys of (result-occ r) using (hash-value bits)
                               when (and (not (eq sym (node-name n)))
                                         (find :function (gethash sym *fn-defs*) :key #'cdr)
                                         (not (edge-allowed-p n sym :function bits nil)))
                                 collect (sym-name sym))))
              (incf unexplained (length missing)) (incf dropped (length drop))
              (when (or missing drop)
                (tsv s (sym-name (node-name n)) (node-file n) (format nil "~{~a~^ ~}" missing) (format nil "~{~a~^ ~}" drop))))))
        (logf "edge filter: ~d compiled callees unexplained by source or macros; ~d symbol-level references dropped as not calls"
              unexplained dropped)))
    ;; parameters defaulting to an expression on specials
    (with-open-file (s (merge-pathnames "param-defaults.tsv" out) :direction :output :if-exists :supersede)
      (tsv s "function" "file" "line0" "parameter" "default")
      (dolist (n *nodes*)
        (when (member (node-kind n) '(:defun :defmacro))
          (dolist (p (result-param-defaults (walk-node n :prune nil)))
            (tsv s (sym-name (node-name n)) (node-file n) (node-line0 n) (sym-name (first p)) (one-line (second p) 80))))))
    (logf "switches deciding tests: ~{~a~^ ~}" (mapcar #'sym-name switches))))

(main)
(sb-ext:exit :code 0)

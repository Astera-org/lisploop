#!/usr/bin/env -S sbcl --script
;;;; measure_complexity.lisp — Dependency-free Common Lisp complexity analyzer.
;;;;
;;;; Closes the main loopholes of syntactic per-function tools (such as cccc):
;;;;   1. Macro hiding: compiles and expands project-defined DEFMACROs before
;;;;      scoring, while leaving standard CL macros (COND, LOOP, DOLIST, ...)
;;;;      unexpanded so idiomatic Lisp is scored at the source level.
;;;;   2. Local-function nesting resets: FLET, LABELS, and LAMBDA inherit
;;;;      enclosing nesting depth (+1), and single-caller local FLET/LABELS
;;;;      bindings propagate their call-site nesting depth instead of resetting.
;;;;   3. Single-caller helper chains: top-level DEFUN helpers with fan-in = 1
;;;;      are folded into their sole caller with exact linear depth shifting
;;;;      (eff_cog += g.cog + call_depth * g.structural_count), so slicing a
;;;;      deep function into chained helpers cannot lower effective max.
;;;;   4. Opposing whole-program metrics: reports AST node count, raw
;;;;      cyclomatic sum (which penalizes splitting by +1/function), decision
;;;;      points (splitting-invariant), state mutations, and parameter traffic
;;;;      alongside effective cognitive/cyclomatic maxima.
;;;;
;;;; Usage:
;;;;   sbcl --script measure_complexity.lisp [OPTIONS] [DIR-OR-FILE ...]
;;;;   ./measure_complexity.lisp [OPTIONS] [DIR-OR-FILE ...]
;;;;
;;;; Options:
;;;;   --detail, -v  Show full breakdown (cyclomatic, mutations, raw vs eff, etc.).
;;;;   --json        Emit machine-readable JSON instead of text summary.
;;;;   --top N       Show top N functions by effective cognitive complexity.
;;;;   --table       Show every non-folded function (sorted by eff cognitive).
;;;;   --no-expand   Disable project-defined macro expansion.
;;;;   -h, --help    Print usage and exit.
;;;;
;;;; Defaults to analyzing v1/ and v2/ when no paths are given.

(defpackage #:measure-complexity
  (:use #:cl)
  (:export #:analyze-target #:main))

(in-package #:measure-complexity)

;;; ============================================================================
;;; 1. Data Structures
;;; ============================================================================

(defstruct fn-info
  "Metrics and call-graph metadata for one top-level callable unit."
  name                  ; symbol or (setf sym) or string label
  key                   ; canonical key for call-graph lookup (symbol or (setf sym))
  kind                  ; :defun :defmacro :defmethod :top-level
  file                  ; pathname string
  line                  ; 1-based start line in FILE
  lambda-list           ; raw lambda list (if applicable)
  body-forms            ; expanded body forms to analyze
  ;; Intraprocedural (local) metrics — after macro expansion & flet/lambda inheritance
  (ast-nodes 0 :type fixnum)
  (cyclomatic 1 :type fixnum)
  (cognitive 0 :type fixnum)
  (structural 0 :type fixnum)   ; count of nesting-sensitive increments (for exact folding)
  (mutations 0 :type fixnum)
  (param-count 0 :type fixnum)
  (call-arg-count 0 :type fixnum)
  (self-recursive nil :type boolean)
  ;; Direct calls & #'references to non-shadowed functions: list of (callee-key . depth)
  (calls nil :type list)
  ;; Interprocedural (call-graph) fields
  (fan-in 0 :type fixnum)
  (folded-into nil)             ; caller fn-info if folded as a single-caller helper
  (folded-count 0 :type fixnum) ; how many helpers were absorbed into this function
  ;; Effective metrics (after folding single-caller helper chains)
  (eff-ast-nodes 0 :type fixnum)
  (eff-cyclomatic 1 :type fixnum)
  (eff-cognitive 0 :type fixnum)
  (eff-structural 0 :type fixnum)
  (eff-mutations 0 :type fixnum))

(defstruct analysis-state
  "Per-directory analysis state kept isolated between targets."
  target
  (files nil :type list)
  (stub-packages (make-hash-table :test 'eq))
  (project-macros (make-hash-table :test 'eq))
  (macros-expanded 0 :type fixnum)
  (macros-unexpanded 0 :type fixnum)
  (functions nil :type list)          ; list of fn-info
  (fn-by-key (make-hash-table :test 'equal))
  (ambiguous-keys (make-hash-table :test 'equal))
  (read-errors nil :type list))

(defstruct walk-ctx
  "Mutable accumulator threaded through the AST walker for a single function."
  state                 ; parent analysis-state
  current-fn            ; fn-info being walked
  (expand-p t :type boolean)
  (exclude-macro nil)   ; macro name excluded while walking its own defmacro body
  (ast-nodes 0 :type fixnum)
  (cyclomatic 1 :type fixnum)
  (cognitive 0 :type fixnum)
  (structural 0 :type fixnum)
  (mutations 0 :type fixnum)
  (call-arg-count 0 :type fixnum)
  (self-recursive nil :type boolean)
  (calls nil :type list)
  ;; Stack/table of active lexical FLET/LABELS call-site depths (key -> max-depth).
  (local-call-depths (make-hash-table :test 'equal)))

;;; ============================================================================
;;; 2. Tolerant Safe Reader & Package Handling
;;; ============================================================================

(defun string-designator-name (x)
  "Convert a symbol or string designator to an uppercase package/symbol name string."
  (etypecase x
    (string x)
    (symbol (symbol-name x))
    (character (string x))))

(defun ensure-stub-package (name state)
  "Find package NAME or create an empty stub package recorded in STATE."
  (or (find-package name)
      (let ((pkg (make-package name :use nil)))
        (setf (gethash pkg (analysis-state-stub-packages state)) t)
        pkg)))

(defun handle-defpackage-form (form state)
  "Safely materialize a DEFPACKAGE form so IN-PACKAGE and shadowing work accurately."
  (let* ((pkg-name (string-designator-name (second form)))
         (options (cddr form))
         (existing (find-package pkg-name))
         (nicknames nil)
         (uses nil)
         (has-use nil)
         (shadows nil)
         (exports nil))
    (dolist (opt options)
      (when (consp opt)
        (let ((key (car opt)))
          (cond
            ((eq key :nicknames)
             (dolist (n (cdr opt))
               (push (string-designator-name n) nicknames)))
            ((eq key :use)
             (setf has-use t)
             (dolist (u (cdr opt))
               (let ((uname (string-designator-name u)))
                 (ensure-stub-package uname state)
                 (push uname uses))))
            ((eq key :shadow)
             (dolist (s (cdr opt))
               (push (string-designator-name s) shadows)))
            ((eq key :export)
             (dolist (e (cdr opt))
               (push (string-designator-name e) exports)))))))
    (unless has-use
      (setf uses (list "CL")))
    (let ((pkg (or existing
                   (make-package pkg-name :use nil))))
      ;; Remove from stub table if it was previously stubbed before package.lisp loaded.
      (remhash pkg (analysis-state-stub-packages state))
      (dolist (s shadows)
        (shadow (list s) pkg))
      (dolist (u (nreverse uses))
        (let ((upkg (find-package u)))
          (when upkg
            (handler-case (use-package upkg pkg)
              (package-error () nil)))))
      (dolist (n nicknames)
        (unless (find-package n)
          (ignore-errors
            (rename-package pkg (package-name pkg)
                            (adjoin n (package-nicknames pkg) :test #'string=)))))
      (dolist (e exports)
        (export (intern e pkg) pkg))
      pkg)))

(defun extract-missing-symbol-name (condition)
  "Extract the symbol name from an SBCL reader package-error condition, if present."
  (when (typep condition 'simple-condition)
    (let ((args (simple-condition-format-arguments condition)))
      (when (and (consp args) (stringp (first args)))
        (first args)))))

(defun recover-from-package-error (condition state)
  "Create a missing stub package or export a missing symbol from a stub package.
Returns T if recovery made progress and retrying READ makes sense."
  (let ((pkg-or-name (package-error-package condition)))
    (cond
      ((stringp pkg-or-name)
       (ensure-stub-package pkg-or-name state)
       t)
      ((packagep pkg-or-name)
       (let ((sym-name (extract-missing-symbol-name condition)))
         (when (and sym-name
                    (or (gethash pkg-or-name (analysis-state-stub-packages state))
                        (not (eq pkg-or-name (find-package :cl)))))
           (export (intern sym-name pkg-or-name) pkg-or-name)
           t)))
      (t nil))))

(defun build-line-offset-table (text)
  "Return a vector of character offsets where each line starts (1-indexed via binary search)."
  (let ((offsets (make-array 64 :adjustable t :fill-pointer 0)))
    (vector-push-extend 0 offsets)
    (dotimes (i (length text))
      (when (char= (char text i) #\Newline)
        (vector-push-extend (1+ i) offsets)))
    offsets))

(defun offset-to-line (offsets pos)
  "Map character offset POS to a 1-based line number using OFFSETS."
  (let ((lo 0)
        (hi (1- (length offsets))))
    (loop while (< lo hi)
          for mid = (ash (+ lo hi 1) -1)
          do (if (<= (aref offsets mid) pos)
                 (setf lo mid)
                 (setf hi (1- mid))))
    (1+ lo)))

(defun skip-ws-and-comments (stream)
  "Advance STREAM past whitespace and ';' line comments so file-position lands on the form."
  (loop
    (let ((ch (peek-char nil stream nil nil)))
      (cond
        ((null ch) (return))
        ((member ch '(#\Space #\Tab #\Newline #\Return #\Page))
         (read-char stream))
        ((char= ch #\;)
         (read-line stream nil nil))
        (t (return))))))

(defun read-file-forms (pathname default-pkg state)
  "Safely read all top-level forms from PATHNAME with *READ-EVAL* NIL.
Skips a leading '#!' shebang line if present.
Returns a list of (form line-number package) triples."
  (let* ((text (with-open-file (in pathname :direction :input :external-format :utf-8)
                 (let ((buf (make-string (file-length in))))
                   (let ((n (read-sequence buf in)))
                     (subseq buf 0 n)))))
         (offsets (build-line-offset-table text))
         (results nil)
         (*package* default-pkg)
         (*read-eval* nil))
    (with-input-from-string (stream text)
      ;; Skip leading Unix shebang line (e.g. #!/usr/bin/env -S sbcl --script).
      (when (and (>= (length text) 2)
                 (char= (char text 0) #\#)
                 (char= (char text 1) #\!))
        (read-line stream nil nil))
      (loop
        (skip-ws-and-comments stream)
        (let* ((pos (file-position stream))
               (line (offset-to-line offsets pos))
               (eof (load-time-value (gensym "EOF")))
               (form eof)
               (retries 0))
          (loop
            (handler-case
                (progn
                  (setf form (read stream nil eof))
                  (return))
              (package-error (c)
                (incf retries)
                (if (and (<= retries 32) (recover-from-package-error c state))
                    (file-position stream pos)
                    (progn
                      (push (format nil "~A:~D: ~A" (namestring pathname) line c)
                            (analysis-state-read-errors state))
                      (return-from read-file-forms (nreverse results)))))
              (error (c)
                (push (format nil "~A:~D: ~A" (namestring pathname) line c)
                      (analysis-state-read-errors state))
                (return-from read-file-forms (nreverse results)))))
          (when (eq form eof)
            (return))
          ;; Update package context for DEFPACKAGE and IN-PACKAGE as we scan.
          (when (consp form)
            (let ((head (car form)))
              (cond
                ((or (eq head 'cl:defpackage)
                     (and (symbolp head) (string-equal (symbol-name head) "DEFINE-PACKAGE")))
                 (handle-defpackage-form form state))
                ((eq head 'cl:in-package)
                 (let* ((name (string-designator-name (second form)))
                        (pkg (or (find-package name)
                                 (make-package name :use '(:cl)))))
                   (setf *package* pkg))))))
          (push (list form line *package*) results))))
    (nreverse results)))

;;; ============================================================================
;;; 3. Selective Project-Macro Compilation & Expansion
;;; ============================================================================

(defun strip-docstring-and-declarations (forms &key (keep-declarations nil))
  "Split FORMS into (values body-forms docstring).
Per CLHS 3.4.11, a leading string is a docstring only if at least one form follows."
  (let ((rest forms)
        (doc nil)
        (decls nil))
    (loop while (consp rest)
          for head = (car rest)
          do (cond
               ((and (stringp head) (null doc) (consp (cdr rest)))
                (setf doc head
                      rest (cdr rest)))
               ((and (consp head) (eq (car head) 'cl:declare))
                (push head decls)
                (setf rest (cdr rest)))
               (t (return))))
    (values (if keep-declarations (append (nreverse decls) rest) rest)
            doc)))

(defun strip-environment-param (lambda-list)
  "Remove &ENVIRONMENT VAR from a macro LAMBDA-LIST, returning (values clean-ll env-var)."
  (let ((clean nil)
        (env-var nil)
        (tail lambda-list))
    (loop while (consp tail)
          do (if (eq (car tail) '&environment)
                 (progn
                   (setf env-var (cadr tail)
                         tail (cddr tail)))
                 (progn
                   (push (car tail) clean)
                   (setf tail (cdr tail)))))
    (values (nreconc clean tail) env-var)))

(defun compile-project-macro (name lambda-list body pkg)
  "Compile a sandboxed expander closure (lambda (form) ...) for a project DEFMACRO.
Returns NIL if compilation fails."
  (handler-bind ((warning #'muffle-warning))
    (handler-case
        (let ((*package* pkg))
          (multiple-value-bind (clean-ll env-var)
              (strip-environment-param lambda-list)
            (multiple-value-bind (clean-body)
                (strip-docstring-and-declarations body :keep-declarations t)
              (let ((whole-var (when (and (consp clean-ll) (eq (car clean-ll) '&whole))
                                 (second clean-ll)))
                    (ll-no-whole (if (and (consp clean-ll) (eq (car clean-ll) '&whole))
                                     (cddr clean-ll)
                                     clean-ll)))
                (compile nil
                         `(lambda (form)
                            (let (,@(when whole-var `((,whole-var form)))
                                  ,@(when env-var `((,env-var nil))))
                              (destructuring-bind ,ll-no-whole (cdr form)
                                ,@clean-body))))))))
      (error () nil))))

(defun collect-project-macros (top-forms state)
  "Register all project-defined DEFMACROs from TOP-FORMS into STATE."
  (labels ((scan (form pkg)
             (when (consp form)
               (let ((head (car form)))
                 (cond
                   ((eq head 'cl:defmacro)
                    (let ((name (second form))
                          (ll (third form))
                          (body (cdddr form)))
                      (when (and (symbolp name)
                                 (not (eq (symbol-package name) (find-package :cl))))
                        (let ((expander (compile-project-macro name ll body pkg)))
                          (setf (gethash name (analysis-state-project-macros state))
                                (or expander :uncompilable))))))
                   ((member head '(cl:progn cl:locally))
                    (dolist (sub (cdr form)) (scan sub pkg)))
                   ((eq head 'cl:eval-when)
                    (dolist (sub (cddr form)) (scan sub pkg))))))))
    (dolist (entry top-forms)
      (scan (first entry) (third entry)))))

(defun maybe-expand-project-macro (form state &key (exclude nil) (max-depth 32))
  "Expand FORM while its head is a project-defined macro (never standard CL macros).
Returns (values expanded-form expanded-p)."
  (let ((current form)
        (did-expand nil)
        (depth 0)
        (table (analysis-state-project-macros state)))
    (loop
      (when (or (>= depth max-depth)
                (not (consp current))
                (not (symbolp (car current)))
                (eq (car current) exclude))
        (return (values current did-expand)))
      (let ((entry (gethash (car current) table)))
        (cond
          ((null entry)
           (return (values current did-expand)))
          ((functionp entry)
           (handler-case
               (let ((next (funcall entry current)))
                 (incf (analysis-state-macros-expanded state))
                 (setf current next
                       did-expand t)
                 (incf depth))
             (error ()
               (incf (analysis-state-macros-unexpanded state))
               (return (values current did-expand)))))
          (t
           (incf (analysis-state-macros-unexpanded state))
           (return (values current did-expand))))))))

;;; ============================================================================
;;; 4. Top-Level Function Extraction
;;; ============================================================================

(defun canonical-fn-key (name)
  "Return canonical lookup key for a DEFUN name (symbol or (setf sym)), or NIL."
  (cond
    ((symbolp name) name)
    ((and (consp name) (eq (car name) 'cl:setf) (consp (cdr name)) (symbolp (second name)))
     (list 'cl:setf (second name)))
    (t nil)))

(defun count-lambda-list-params (ll)
  "Count formal parameters in a CL lambda list (ignoring lambda-list keywords)."
  (let ((count 0)
        (keywords '(&optional &rest &body &key &allow-other-keys &aux &whole &environment)))
    (labels ((walk-ll (xs)
               (cond
                 ((null xs) nil)
                 ((symbolp xs)
                  (unless (member xs keywords :test #'eq)
                    (incf count)))
                 ((consp xs)
                  (let ((item (car xs)))
                    (cond
                      ((member item keywords :test #'eq) nil)
                      ((symbolp item) (incf count))
                      ((consp item) (incf count))))
                  (walk-ll (cdr xs))))))
      (walk-ll ll))
    count))

(defun extract-defmethod-parts (form)
  "Parse (defmethod name [qualifiers...] specialized-ll &body body).
Returns (values display-name lambda-list body)."
  (let* ((name (second form))
         (tail (cddr form))
         (qualifiers nil))
    (loop while (and (consp tail) (not (listp (car tail))))
          do (push (car tail) qualifiers)
             (setf tail (cdr tail)))
    (let* ((ll (car tail))
           (body (cdr tail))
           (specs (loop for item in (if (listp ll) ll nil)
                        while (not (member item '(&optional &rest &key &aux &allow-other-keys)))
                        collect (if (consp item) (second item) t)))
           (display (if qualifiers
                        (format nil "~A ~{~A ~}~A" name (nreverse qualifiers) specs)
                        (format nil "~A ~A" name specs))))
      (values display ll body))))

(defun form-has-code-p (form)
  "Return T if a non-DEFUN top-level FORM contains lambdas or control flow worth measuring."
  (let ((control-heads '(cl:if cl:when cl:unless cl:cond cl:case cl:ecase cl:ccase
                         cl:typecase cl:etypecase cl:ctypecase cl:and cl:or
                         cl:loop cl:dolist cl:dotimes cl:do cl:do*
                         cl:flet cl:labels cl:lambda cl:handler-case cl:restart-case)))
    (labels ((scan (x)
               (cond
                 ((not (consp x)) nil)
                 ((eq (car x) 'cl:quote) nil)
                 ((member (car x) control-heads :test #'eq) t)
                 (t (or (scan (car x)) (scan (cdr x)))))))
      (scan form))))

(defun top-level-label (form file line)
  "Construct a readable display name for a top-level executable form (e.g. expanded DEFOP)."
  (let ((head (and (consp form) (car form)))
        (arg1 (and (consp form) (consp (cdr form)) (second form))))
    (cond
      ((and (symbolp head) (consp arg1) (eq (car arg1) 'cl:quote) (symbolp (second arg1)))
       (format nil "~(~A~):~(~A~)" (symbol-name head) (symbol-name (second arg1))))
      ((and (symbolp head) (symbolp arg1) arg1)
       (format nil "~(~A~):~(~A~)" (symbol-name head) (symbol-name arg1)))
      (t
       (format nil "<top>@~A:~D" (file-namestring file) line)))))

(defun register-function (fn state)
  "Add FN to STATE's function list and unique-key table."
  (push fn (analysis-state-functions state))
  (let ((key (fn-info-key fn)))
    (when (and key (eq (fn-info-kind fn) :defun))
      (cond
        ((gethash key (analysis-state-ambiguous-keys state)) nil)
        ((gethash key (analysis-state-fn-by-key state))
         ;; Duplicate DEFUN name in same target — mark ambiguous so we don't mis-fold.
         (remhash key (analysis-state-fn-by-key state))
         (setf (gethash key (analysis-state-ambiguous-keys state)) t))
        (t
         (setf (gethash key (analysis-state-fn-by-key state)) fn))))))

(defun extract-functions-from-form (form file line state &key (expand-p t))
  "Extract callable units from a top-level FORM (after selective project-macro expansion)."
  (let* ((orig-form form)
         (expanded (if expand-p
                       (maybe-expand-project-macro form state)
                       form)))
    (when (consp expanded)
      (let ((head (car expanded)))
        (cond
          ((member head '(cl:defpackage cl:in-package cl:declaim cl:proclaim
                          cl:defstruct cl:defclass cl:define-condition cl:deftype
                          cl:defgeneric)
                   :test #'eq)
           nil)
          ((and (symbolp head) (string-equal (symbol-name head) "DEFINE-PACKAGE"))
           nil)
          ((member head '(cl:progn cl:locally) :test #'eq)
           (dolist (sub (cdr expanded))
             (extract-functions-from-form sub file line state :expand-p expand-p)))
          ((eq head 'cl:eval-when)
           (dolist (sub (cddr expanded))
             (extract-functions-from-form sub file line state :expand-p expand-p)))
          ((member head '(cl:let cl:let*) :test #'eq)
           ;; Handle let-over-lambda / let wrapping top-level defuns.
           (let ((has-defun (some (lambda (x) (and (consp x) (eq (car x) 'cl:defun)))
                                  (cddr expanded))))
             (if has-defun
                 (dolist (sub (cddr expanded))
                   (extract-functions-from-form sub file line state :expand-p expand-p))
                 (when (form-has-code-p expanded)
                   (register-function
                    (make-fn-info :name (top-level-label orig-form file line)
                                  :kind :top-level :file file :line line
                                  :body-forms (list expanded))
                    state)))))
          ((eq head 'cl:defun)
           (let* ((name (second expanded))
                  (ll (third expanded))
                  (body (strip-docstring-and-declarations (cdddr expanded))))
             (register-function
              (make-fn-info :name name
                            :key (canonical-fn-key name)
                            :kind :defun :file file :line line
                            :lambda-list ll
                            :param-count (count-lambda-list-params ll)
                            :body-forms body)
              state)))
          ((eq head 'cl:defmacro)
           (let* ((name (second expanded))
                  (ll (third expanded))
                  (body (strip-docstring-and-declarations (cdddr expanded))))
             (register-function
              (make-fn-info :name name
                            :key nil ; macros are expanded at call sites, not call-graph folded
                            :kind :defmacro :file file :line line
                            :lambda-list ll
                            :param-count (count-lambda-list-params ll)
                            :body-forms body)
              state)))
          ((eq head 'cl:defmethod)
           (multiple-value-bind (display ll body)
               (extract-defmethod-parts expanded)
             (register-function
              (make-fn-info :name display
                            :key nil ; generic dispatch is dynamic; never single-caller folded
                            :kind :defmethod :file file :line line
                            :lambda-list ll
                            :param-count (count-lambda-list-params ll)
                            :body-forms (strip-docstring-and-declarations body))
              state)))
          (t
           ;; Capture executable top-level forms (e.g. expanded DEFOP, DEFINE-MESSAGE-READER,
           ;; or DEFPARAMETER initforms containing control flow / lambdas).
           (when (form-has-code-p expanded)
             (register-function
              (make-fn-info :name (top-level-label orig-form file line)
                            :kind :top-level :file file :line line
                            :body-forms (list expanded))
              state))))))))

;;; ============================================================================
;;; 5. Intraprocedural AST & Complexity Walker
;;; ============================================================================

(defparameter *mutation-heads*
  '(cl:setf cl:setq cl:psetf cl:psetq cl:incf cl:decf cl:push cl:pop cl:pushnew
    cl:remhash cl:clrhash cl:rplaca cl:rplacd cl:vector-push cl:vector-push-extend
    cl:rotatef cl:shiftf cl:remf)
  "Standard Common Lisp state-mutating operators tracked by the mutation metric.")

(defparameter *loop-branch-keywords*
  '("WHEN" "UNLESS" "IF" "WHILE" "UNTIL" "ALWAYS" "NEVER" "THEREIS")
  "Extended LOOP clause keywords that introduce a control-flow branch.")

(defparameter *loop-skip-keywords*
  '("FOR" "AS" "WITH" "IN" "ON" "ACROSS" "FROM" "DOWNFROM" "UPFROM"
    "TO" "UPTO" "DOWNTO" "BELOW" "ABOVE" "BY" "THEN" "="
    "BEING" "EACH" "THE" "HASH-KEY" "HASH-KEYS" "HASH-VALUE" "HASH-VALUES"
    "SYMBOL" "SYMBOLS" "PRESENT-SYMBOL" "PRESENT-SYMBOLS"
    "EXTERNAL-SYMBOL" "EXTERNAL-SYMBOLS" "OF" "USING"
    "DO" "DOING" "COLLECT" "COLLECTING" "APPEND" "APPENDING"
    "NCONC" "NCONCING" "SUM" "SUMMING" "COUNT" "COUNTING"
    "MAXIMIZE" "MAXIMIZING" "MINIMIZE" "MINIMIZING" "INTO"
    "INITIALLY" "FINALLY" "NAMED" "REPEAT" "RETURN"
    "ELSE" "AND" "END" "OF-TYPE" "FIXNUM" "FLOAT" "T" "NIL")
  "Extended LOOP syntax keywords that should not be mistaken for function calls.")

(defun loop-kw-p (x names)
  "Check whether symbol X matches any loop keyword string in NAMES (package-insensitive)."
  (and (symbolp x) (member (symbol-name x) names :test #'string-equal)))

(defun add-structural! (ctx nesting)
  "Record one nesting-sensitive cognitive increment (+1 + NESTING) and +1 cyclomatic."
  (incf (walk-ctx-cognitive ctx) (1+ nesting))
  (incf (walk-ctx-structural ctx))
  (incf (walk-ctx-cyclomatic ctx)))

(defun add-flat-branch! (ctx &key (cyclomatic 1))
  "Record one flat (non-nesting) cognitive increment (+1) and CYCLOMATIC increment."
  (incf (walk-ctx-cognitive ctx))
  (incf (walk-ctx-cyclomatic ctx) cyclomatic))

(defun record-call! (ctx callee-key nesting local-fns arg-count)
  "Record a direct call or #'reference to CALLEE-KEY at NESTING, respecting LOCAL-FNS."
  (incf (walk-ctx-call-arg-count ctx) arg-count)
  (when callee-key
    (if (member callee-key local-fns :test #'equal)
        ;; Record each call-site nesting depth for enclosing FLET/LABELS bindings.
        (push nesting (gethash callee-key (walk-ctx-local-call-depths ctx)))
        (let ((self-key (fn-info-key (walk-ctx-current-fn ctx))))
          (if (and self-key (equal callee-key self-key))
              (unless (walk-ctx-self-recursive ctx)
                (setf (walk-ctx-self-recursive ctx) t)
                ;; SonarSource Cognitive Complexity: +1 flat for direct recursion.
                (incf (walk-ctx-cognitive ctx)))
              (push (cons callee-key nesting) (walk-ctx-calls ctx)))))))

(defun walk-progn (forms ctx nesting local-fns)
  "Walk a sequence of forms at NESTING."
  (dolist (f forms)
    (walk-expr f ctx nesting local-fns nil)))

(defun walk-quasiquote (template ctx nesting local-fns)
  "Walk a backquoted template, descending into SBCL's unquoted COMMA expressions."
  (cond
    #+sbcl
    ((sb-int:comma-p template)
     (walk-expr (sb-int:comma-expr template) ctx nesting local-fns nil))
    ((consp template)
     (incf (walk-ctx-ast-nodes ctx))
     (walk-quasiquote (car template) ctx nesting local-fns)
     (walk-quasiquote (cdr template) ctx nesting local-fns))
    ((null template) nil)
    (t (incf (walk-ctx-ast-nodes ctx)))))

(defun walk-if (args ctx nesting local-fns)
  "Walk (IF test then [else]). Chained else-if is scored as a flat +1 hybrid."
  (let ((test (first args))
        (then-arm (second args))
        (else-arm (third args)))
    (add-structural! ctx nesting)
    (walk-expr test ctx nesting local-fns nil)
    (walk-expr then-arm ctx (1+ nesting) local-fns nil)
    (when (cddr args)
      (walk-else-arm else-arm ctx nesting local-fns))))

(defun walk-else-arm (form ctx nesting local-fns)
  "Walk the else arm of IF; an immediate (IF ...) chain avoids double nesting penalty."
  (let ((expanded (if (walk-ctx-expand-p ctx)
                      (maybe-expand-project-macro form (walk-ctx-state ctx)
                                                  :exclude (walk-ctx-exclude-macro ctx))
                      form)))
    (if (and (consp expanded) (eq (car expanded) 'cl:if))
        (progn
          (incf (walk-ctx-ast-nodes ctx))
          ;; Else-if hybrid: +1 flat cognitive, +1 cyclomatic, bodies at nesting + 1.
          (add-flat-branch! ctx :cyclomatic 1)
          (walk-expr (second expanded) ctx nesting local-fns nil)
          (walk-expr (third expanded) ctx (1+ nesting) local-fns nil)
          (when (cdddr expanded)
            (walk-else-arm (fourth expanded) ctx nesting local-fns)))
        (walk-expr expanded ctx (1+ nesting) local-fns nil))))

(defun walk-cond (clauses ctx nesting local-fns)
  "Walk (COND (test body...) ...). First test is structural; later non-T tests are flat."
  (let ((first-p t))
    (dolist (clause clauses)
      (when (consp clause)
        (let* ((test (car clause))
               (body (cdr clause))
               (default-p (member test '(t cl:otherwise) :test #'eq)))
          (cond
            (default-p
             ;; Default T clause has no branch predicate; body runs at nesting + 1.
             (walk-progn body ctx (1+ nesting) local-fns))
            (first-p
             (setf first-p nil)
             (add-structural! ctx nesting)
             (walk-expr test ctx nesting local-fns nil)
             (walk-progn body ctx (1+ nesting) local-fns))
            (t
             (add-flat-branch! ctx :cyclomatic 1)
             (walk-expr test ctx nesting local-fns nil)
             (walk-progn body ctx (1+ nesting) local-fns))))))))

(defun walk-case (args ctx nesting local-fns)
  "Walk CASE/ECASE/CCASE/TYPECASE/ETYPECASE/CTYPECASE.
One structural cognitive increment for the dispatch; +1 cyclomatic per non-default arm."
  (let ((keyform (first args))
        (clauses (rest args)))
    (add-structural! ctx nesting)
    ;; Undo the +1 cyclomatic from add-structural! and add 1 per non-default arm below.
    (decf (walk-ctx-cyclomatic ctx))
    (walk-expr keyform ctx nesting local-fns nil)
    (let ((arms 0))
      (dolist (clause clauses)
        (when (consp clause)
          (let ((keys (car clause))
                (body (cdr clause)))
            (unless (member keys '(t cl:otherwise) :test #'eq)
              (incf arms))
            (walk-progn body ctx (1+ nesting) local-fns))))
      (incf (walk-ctx-cyclomatic ctx) (max 1 arms)))))

(defun walk-boolean-op (op args ctx nesting local-fns prev-bool-op)
  "Walk (AND ...) or (OR ...) with SonarSource boolean-sequence / switch tracking."
  (let ((n (length args)))
    (when (> n 1)
      (incf (walk-ctx-cyclomatic ctx) (1- n))
      ;; +1 cognitive when starting a boolean chain or switching between AND and OR.
      (unless (eq op prev-bool-op)
        (incf (walk-ctx-cognitive ctx)))))
  (dolist (sub args)
    (walk-expr sub ctx nesting local-fns op)))

(defun walk-loop (args ctx nesting local-fns)
  "Walk simple or extended LOOP, scoring internal WHEN/UNLESS/IF/WHILE/UNTIL clauses."
  (add-structural! ctx nesting)
  (let ((body-nesting (1+ nesting)))
    (if (and (consp args) (consp (car args)))
        ;; Simple loop: every element is a body form.
        (walk-progn args ctx body-nesting local-fns)
        ;; Extended loop: scan tokens, scoring branch keywords and walking sub-expressions.
        (let ((tail args)
              (cond-depth 0))
          (loop while (consp tail)
                for tok = (car tail)
                do (cond
                     ((loop-kw-p tok *loop-branch-keywords*)
                      (add-structural! ctx (+ body-nesting cond-depth))
                      (incf cond-depth)
                      (setf tail (cdr tail))
                      (when (consp tail)
                        (walk-expr (car tail) ctx (+ body-nesting (1- cond-depth)) local-fns nil)
                        (setf tail (cdr tail))))
                     ((loop-kw-p tok '("ELSE"))
                      (setf tail (cdr tail)))
                     ((loop-kw-p tok '("END"))
                      (setf cond-depth (max 0 (1- cond-depth)))
                      (setf tail (cdr tail)))
                     ((loop-kw-p tok '("FOR" "AS" "WITH"))
                      ;; Skip binding variable/destructuring pattern after FOR/AS/WITH.
                      (setf tail (cddr tail))
                      (setf cond-depth 0))
                     ((loop-kw-p tok '("NAMED" "INTO"))
                      (setf tail (cddr tail)))
                     ((loop-kw-p tok '("USING"))
                      ;; Skip USING ((hash-value v) ...) destructuring spec.
                      (setf tail (cddr tail)))
                     ((loop-kw-p tok *loop-skip-keywords*)
                      (when (loop-kw-p tok '("INITIALLY" "FINALLY"))
                        (setf cond-depth 0))
                      (setf tail (cdr tail)))
                     ((consp tok)
                      (walk-expr tok ctx (+ body-nesting cond-depth) local-fns nil)
                      (setf tail (cdr tail)))
                     (t
                      (incf (walk-ctx-ast-nodes ctx))
                      (setf tail (cdr tail)))))))))

(defun walk-bindings (bindings ctx nesting local-fns)
  "Walk LET/LET* binding initializers without mistaking variable names for calls."
  (when (listp bindings)
    (dolist (b bindings)
      (incf (walk-ctx-ast-nodes ctx))
      (when (and (consp b) (consp (cdr b)))
        (walk-expr (second b) ctx nesting local-fns nil)))))

(defun walk-do (args ctx nesting local-fns)
  "Walk (DO/DO* ((var init [step]) ...) (end-test result...) body...)."
  (let ((var-specs (first args))
        (end-clause (second args))
        (body (cddr args)))
    (add-structural! ctx nesting)
    (when (listp var-specs)
      (dolist (v var-specs)
        (when (consp v)
          (when (consp (cdr v))
            (walk-expr (second v) ctx nesting local-fns nil))
          (when (consp (cddr v))
            (walk-expr (third v) ctx (1+ nesting) local-fns nil)))))
    (when (consp end-clause)
      (walk-expr (first end-clause) ctx (1+ nesting) local-fns nil)
      (walk-progn (rest end-clause) ctx (1+ nesting) local-fns))
    (walk-progn (strip-docstring-and-declarations body) ctx (1+ nesting) local-fns)))

(defun collect-local-call-depths (forms target-names base-nesting state expand-p exclude-macro)
  "Lightweight pre-pass to find call-site nesting depths for local LABELS names.
Returns a hash table mapping local-name -> list of call-site nesting depths."
  (let ((depths (make-hash-table :test 'equal)))
    (labels ((note (name d)
               (when (and name (member name target-names :test #'equal))
                 (push d (gethash name depths))))
             (scan-seq (xs d)
               ;; Safe over improper/dotted lists (e.g. destructuring patterns).
               (loop while (consp xs)
                     do (scan (car xs) d)
                        (setf xs (cdr xs)))
               (when xs (scan xs d)))
             (scan-loop (args d)
               (if (and (consp args) (consp (car args)))
                   (scan-seq args (1+ d))
                   (let ((tail args)
                         (cd 0))
                     (loop while (consp tail)
                           for tok = (car tail)
                           do (cond
                                ((loop-kw-p tok *loop-branch-keywords*)
                                 (incf cd)
                                 (setf tail (cdr tail))
                                 (when (consp tail)
                                   (scan (car tail) (+ d cd))
                                   (setf tail (cdr tail))))
                                ((loop-kw-p tok '("END"))
                                 (setf cd (max 0 (1- cd)))
                                 (setf tail (cdr tail)))
                                ((loop-kw-p tok '("FOR" "AS" "WITH" "NAMED" "INTO" "USING"))
                                 (when (loop-kw-p tok '("FOR" "AS" "WITH"))
                                   (setf cd 0))
                                 (setf tail (cddr tail)))
                                ((loop-kw-p tok *loop-skip-keywords*)
                                 (setf tail (cdr tail)))
                                (t
                                 (scan tok (+ d 1 cd))
                                 (setf tail (cdr tail))))))))
             (scan-clauses (clauses d &key test-p)
               (dolist (cl (if (listp clauses) clauses nil))
                 (when (consp cl)
                   (when test-p (scan (car cl) d))
                   (scan-seq (cdr cl) (1+ d)))))
             (scan-bindings (bindings d)
               (dolist (b (if (listp bindings) bindings nil))
                 (when (and (consp b) (consp (cdr b)))
                   (scan (second b) d))))
             (scan (expr d)
               (let ((form (if expand-p
                               (maybe-expand-project-macro expr state :exclude exclude-macro)
                               expr)))
                 (when (consp form)
                   (let ((head (car form))
                         (args (cdr form)))
                     (case head
                       (cl:quote nil)
                       (cl:function
                        (let ((fn (and (consp args) (car args))))
                          (if (and (consp fn) (eq (car fn) 'cl:lambda))
                              (scan-seq (cddr fn) (1+ d))
                              (note (canonical-fn-key fn) d))))
                       ((cl:if cl:when cl:unless)
                        (when (consp args)
                          (scan (car args) d)
                          (scan-seq (cdr args) (1+ d))))
                       (cl:cond
                        (scan-clauses args d :test-p t))
                       ((cl:case cl:ecase cl:ccase cl:typecase cl:etypecase cl:ctypecase)
                        (when (consp args)
                          (scan (car args) d)
                          (scan-clauses (cdr args) d)))
                       ((cl:dolist cl:dotimes)
                        (when (consp args)
                          (when (consp (car args)) (scan-seq (cdar args) d))
                          (scan-seq (cdr args) (1+ d))))
                       ((cl:do cl:do*)
                        (scan-seq args (1+ d)))
                       (cl:loop
                        (scan-loop args d))
                       ((cl:let cl:let*)
                        (when (consp args)
                          (scan-bindings (car args) d)
                          (scan-seq (cdr args) d)))
                       (cl:lambda
                        (when (consp args) (scan-seq (cdr args) (1+ d))))
                       ((cl:flet cl:labels)
                        (when (consp args)
                          (dolist (def (if (listp (car args)) (car args) nil))
                            (when (and (consp def) (consp (cdr def)))
                              (scan-seq (cddr def) (1+ d))))
                          (scan-seq (cdr args) d)))
                       (otherwise
                        (note (canonical-fn-key head) d)
                        (scan-seq args d))))))))
      (scan-seq forms base-nesting))
    depths))

(defun compute-labels-depths (def-entries local-names depth-tbl nesting state expand-p exclude-macro)
  "Compute effective nesting depths and internal call maps for LABELS bindings.
Only single-caller acyclic edges propagate call-site depth; reused or mutually
recursive local helpers stay at NESTING + 1 so recursion cycles never pump depth.
Returns (values eff-depth-table inner-calls-table)."
  (let ((eff-depth (make-hash-table :test 'equal))
        (inner-calls (make-hash-table :test 'equal))
        ;; Map callee -> list of (caller-or-:body . depth)
        (incoming (make-hash-table :test 'equal))
        ;; Single-caller parent map: callee -> (parent . rel-depth) for acyclic chains
        (parent-of (make-hash-table :test 'equal)))
    (dolist (name local-names)
      (dolist (d (gethash name depth-tbl))
        (push (cons :body d) (gethash name incoming))))
    (dolist (entry def-entries)
      (let* ((lname (first entry))
             (lbody (third entry))
             (cmap (collect-local-call-depths lbody local-names 0
                                              state expand-p exclude-macro)))
        (setf (gethash lname inner-calls) cmap)
        (maphash (lambda (callee rel-ds)
                   (unless (equal callee lname)
                     (dolist (rd rel-ds)
                       (push (cons lname rd) (gethash callee incoming)))))
                 cmap)))
    ;; Identify acyclic single-caller local bindings (fan-in = 1).
    (labels ((reaches-p (start target)
               (let ((cur start)
                     (steps 0))
                 (loop while (and cur (not (eq cur :body)) (<= steps (length local-names)))
                       do (when (equal cur target) (return t))
                          (let ((edge (gethash cur parent-of)))
                            (setf cur (and edge (car edge))))
                          (incf steps))
                 nil)))
      (dolist (name local-names)
        (let ((edges (gethash name incoming)))
          (when (= (length edges) 1)
            (let* ((edge (first edges))
                   (caller (car edge)))
              (when (or (eq caller :body) (not (reaches-p caller name)))
                (setf (gethash name parent-of) edge)))))))
    ;; Resolve depths top-down along the acyclic single-caller forest.
    (labels ((resolve (name)
               (or (gethash name eff-depth)
                   (let ((edge (gethash name parent-of)))
                     (setf (gethash name eff-depth)
                           (cond
                             ((null edge) (1+ nesting))
                             ((eq (car edge) :body) (max (1+ nesting) (cdr edge)))
                             (t (max (1+ nesting) (+ (resolve (car edge)) (cdr edge))))))))))
      (dolist (name local-names)
        (resolve name)))
    (values eff-depth inner-calls)))

(defun walk-flet-or-labels (kind defs body ctx nesting local-fns)
  "Walk FLET or LABELS while closing the local-function nesting-reset loophole.
Walks the body first so outer FLET bindings observe their real call-site depths
through any nested constructs, and propagates depths along acyclic single-caller
LABELS chains without pumping mutual recursion cycles."
  (let* ((labels-p (eq kind 'cl:labels))
         (clean-body (strip-docstring-and-declarations body))
         (def-entries (loop for d in (if (listp defs) defs nil)
                            when (and (consp d) (consp (cdr d)))
                              collect (list (canonical-fn-key (first d))
                                            (second d)
                                            (strip-docstring-and-declarations (cddr d)))))
         (local-names (remove nil (mapcar #'first def-entries)))
         (extended-locals (append local-names local-fns))
         (depth-tbl (walk-ctx-local-call-depths ctx))
         (saved (mapcar (lambda (name)
                          (multiple-value-list (gethash name depth-tbl)))
                        local-names)))
    (dolist (name local-names)
      (remhash name depth-tbl))
    ;; 1. Walk main body first to observe actual call-site depths of local bindings.
    (walk-progn clean-body ctx nesting extended-locals)
    ;; 2. Compute effective nesting depths (single-caller acyclic propagation).
    (multiple-value-bind (eff-depth inner-calls)
        (if labels-p
            (compute-labels-depths def-entries local-names depth-tbl nesting
                                   (walk-ctx-state ctx)
                                   (walk-ctx-expand-p ctx)
                                   (walk-ctx-exclude-macro ctx))
            (let ((tbl (make-hash-table :test 'equal)))
              (dolist (name local-names)
                (let ((ds (gethash name depth-tbl)))
                  (setf (gethash name tbl)
                        (if (= (length ds) 1)
                            (max (1+ nesting) (first ds))
                            (1+ nesting)))))
              (values tbl nil)))
      ;; 3. Restore shadowed entries before walking FLET definitions (FLET sees outer scope).
      (unless labels-p
        (mapc (lambda (name prev)
                (if (second prev)
                    (setf (gethash name depth-tbl) (first prev))
                    (remhash name depth-tbl)))
              local-names saved))
      ;; 4. Walk each local function body at its effective nesting depth.
      (dolist (entry def-entries)
        (let* ((lname (first entry))
               (ll (second entry))
               (lbody (third entry))
               (fn-depth (gethash lname eff-depth (1+ nesting)))
               (inner-locals (if labels-p extended-locals local-fns)))
          (incf (walk-ctx-call-arg-count ctx) (count-lambda-list-params ll))
          ;; Detect direct self-recursion inside LABELS (+1 flat cognitive).
          (when (and labels-p lname inner-calls)
            (let ((c-map (gethash lname inner-calls)))
              (when (and c-map (gethash lname c-map))
                (incf (walk-ctx-cognitive ctx)))))
          (walk-progn lbody ctx fn-depth inner-locals)))
      ;; 5. Restore shadowed entries after LABELS definitions complete.
      (when labels-p
        (mapc (lambda (name prev)
                (if (second prev)
                    (setf (gethash name depth-tbl) (first prev))
                    (remhash name depth-tbl)))
              local-names saved)))))

(defun walk-handler-or-restart-case (args ctx nesting local-fns)
  "Walk (HANDLER-CASE/RESTART-CASE expr (type (var) body...) ...)."
  (walk-expr (first args) ctx nesting local-fns nil)
  (dolist (clause (rest args))
    (when (consp clause)
      (add-structural! ctx nesting)
      (walk-progn (strip-docstring-and-declarations (cddr clause))
                  ctx (1+ nesting) local-fns))))

(defun walk-with-form (head args ctx nesting local-fns)
  "Walk standard CL WITH-* binding macros without treating bound names as calls."
  (cond
    ((member head '(cl:with-open-file cl:with-input-from-string cl:with-output-to-string
                    cl:with-hash-table-iterator cl:with-package-iterator)
             :test #'eq)
     (when (consp (first args))
       (walk-progn (cdr (first args)) ctx nesting local-fns))
     (walk-progn (strip-docstring-and-declarations (rest args)) ctx nesting local-fns))
    ((member head '(cl:with-slots cl:with-accessors) :test #'eq)
     (walk-expr (second args) ctx nesting local-fns nil)
     (walk-progn (strip-docstring-and-declarations (cddr args)) ctx nesting local-fns))
    (t
     (walk-progn (rest args) ctx nesting local-fns))))

(defun walk-call (head args ctx nesting local-fns)
  "Walk a regular function call (or anonymous ((lambda ...) args...))."
  (cond
    ((and (consp head) (eq (car head) 'cl:lambda))
     (walk-expr head ctx nesting local-fns nil))
    ((symbolp head)
     (record-call! ctx head nesting local-fns (if (listp args) (length args) 0)))
    ((consp head)
     (walk-expr head ctx nesting local-fns nil)))
  (let ((tail args))
    (loop while (consp tail)
          do (walk-expr (car tail) ctx nesting local-fns nil)
             (setf tail (cdr tail)))
    (when tail
      (walk-expr tail ctx nesting local-fns nil))))

(defun walk-compound (head args ctx nesting local-fns prev-bool-op)
  "Dispatch a compound form (HEAD . ARGS) by its operator symbol."
  (incf (walk-ctx-ast-nodes ctx))
  (case head
    ;; Quoted data: count as 1 node, do not descend for control flow or calls.
    (cl:quote nil)
    #+sbcl
    (sb-int:quasiquote
     (walk-quasiquote (first args) ctx nesting local-fns))
    (cl:declare
     (decf (walk-ctx-ast-nodes ctx)))
    ;; #'fn or #'(lambda ...)
    (cl:function
     (let ((target (first args)))
       (if (and (consp target) (eq (car target) 'cl:lambda))
           (walk-expr target ctx nesting local-fns nil)
           (record-call! ctx (canonical-fn-key target) nesting local-fns 0))))
    ;; Anonymous lambda: inherits enclosing nesting + 1 (closes lambda loophole).
    (cl:lambda
     (incf (walk-ctx-call-arg-count ctx) (count-lambda-list-params (first args)))
     (walk-progn (strip-docstring-and-declarations (rest args)) ctx (1+ nesting) local-fns))
    ;; Branching forms
    (cl:if
     (walk-if args ctx nesting local-fns))
    ((cl:when cl:unless)
     (add-structural! ctx nesting)
     (walk-expr (first args) ctx nesting local-fns nil)
     (walk-progn (rest args) ctx (1+ nesting) local-fns))
    (cl:cond
     (walk-cond args ctx nesting local-fns))
    ((cl:case cl:ecase cl:ccase cl:typecase cl:etypecase cl:ctypecase)
     (walk-case args ctx nesting local-fns))
    ;; Boolean short-circuit operators
    ((cl:and cl:or)
     (walk-boolean-op head args ctx nesting local-fns prev-bool-op))
    ;; Loops
    ((cl:dolist cl:dotimes)
     (add-structural! ctx nesting)
     (when (consp (first args)) (walk-progn (cdr (first args)) ctx nesting local-fns))
     (walk-progn (strip-docstring-and-declarations (rest args)) ctx (1+ nesting) local-fns))
    ((cl:do cl:do*)
     (walk-do args ctx nesting local-fns))
    (cl:loop
     (walk-loop args ctx nesting local-fns))
    ;; Lexical bindings & local functions
    ((cl:let cl:let*)
     (walk-bindings (first args) ctx nesting local-fns)
     (walk-progn (strip-docstring-and-declarations (rest args)) ctx nesting local-fns))
    ((cl:multiple-value-bind cl:destructuring-bind)
     (walk-expr (second args) ctx nesting local-fns nil)
     (walk-progn (strip-docstring-and-declarations (cddr args)) ctx nesting local-fns))
    (cl:progv
     (walk-expr (first args) ctx nesting local-fns nil)
     (walk-expr (second args) ctx nesting local-fns nil)
     (walk-progn (cddr args) ctx nesting local-fns))
    ((cl:flet cl:labels)
     (walk-flet-or-labels head (first args) (rest args) ctx nesting local-fns))
    ((cl:symbol-macrolet cl:macrolet)
     (walk-progn (strip-docstring-and-declarations (rest args)) ctx nesting local-fns))
    ;; Standard WITH-* forms
    ((cl:with-open-file cl:with-input-from-string cl:with-output-to-string
      cl:with-slots cl:with-accessors cl:with-hash-table-iterator
      cl:with-package-iterator cl:with-standard-io-syntax cl:with-compilation-unit)
     (walk-with-form head args ctx nesting local-fns))
    ;; Error handling & non-local control transfers
    ((cl:handler-case cl:restart-case)
     (walk-handler-or-restart-case args ctx nesting local-fns))
    (cl:ignore-errors
     (add-structural! ctx nesting)
     (walk-progn args ctx (1+ nesting) local-fns))
    ((cl:handler-bind cl:restart-bind)
     (walk-bindings (first args) ctx nesting local-fns)
     (walk-progn (rest args) ctx nesting local-fns))
    ((cl:block cl:return-from cl:eval-when)
     (walk-progn (rest args) ctx nesting local-fns))
    (cl:throw
     (add-flat-branch! ctx :cyclomatic 0)
     (walk-progn args ctx nesting local-fns))
    (cl:go
     (add-flat-branch! ctx :cyclomatic 1))
    (cl:tagbody
     (dolist (item args)
       (when (consp item) (walk-expr item ctx nesting local-fns nil))))
    ((cl:progn cl:prog1 cl:prog2 cl:unwind-protect cl:catch cl:multiple-value-prog1 cl:values)
     (walk-progn args ctx nesting local-fns))
    (cl:locally
     (walk-progn (strip-docstring-and-declarations args) ctx nesting local-fns))
    (cl:the
     (walk-expr (second args) ctx nesting local-fns nil))
    ;; State mutations & ordinary calls
    (otherwise
     (if (member head *mutation-heads* :test #'eq)
         (progn
           (incf (walk-ctx-mutations ctx))
           (when (listp args) (walk-progn args ctx nesting local-fns)))
         (walk-call head args ctx nesting local-fns)))))

(defun walk-expr (expr ctx nesting local-fns prev-bool-op)
  "Recursively walk EXPR, updating CTX with AST size, complexity, mutations, and calls."
  (let ((form (if (walk-ctx-expand-p ctx)
                  (maybe-expand-project-macro expr (walk-ctx-state ctx)
                                              :exclude (walk-ctx-exclude-macro ctx))
                  expr)))
    (cond
      ((null form) nil)
      ((consp form)
       (walk-compound (car form) (cdr form) ctx nesting local-fns prev-bool-op))
      #+sbcl
      ((sb-int:comma-p form)
       (walk-expr (sb-int:comma-expr form) ctx nesting local-fns nil))
      (t
       (incf (walk-ctx-ast-nodes ctx))))))

(defun analyze-single-function (fn state &key (expand-p t))
  "Compute intraprocedural metrics and call sites for FN."
  (let ((ctx (make-walk-ctx :state state
                            :current-fn fn
                            :expand-p expand-p
                            :exclude-macro (when (eq (fn-info-kind fn) :defmacro)
                                             (fn-info-name fn)))))
    ;; Count formal parameters in AST nodes so extra helper signatures aren't free.
    (incf (walk-ctx-ast-nodes ctx) (fn-info-param-count fn))
    (walk-progn (fn-info-body-forms fn) ctx 0 nil)
    (setf (fn-info-ast-nodes fn) (walk-ctx-ast-nodes ctx)
          (fn-info-cyclomatic fn) (walk-ctx-cyclomatic ctx)
          (fn-info-cognitive fn) (walk-ctx-cognitive ctx)
          (fn-info-structural fn) (walk-ctx-structural ctx)
          (fn-info-mutations fn) (walk-ctx-mutations ctx)
          (fn-info-call-arg-count fn) (walk-ctx-call-arg-count ctx)
          (fn-info-self-recursive fn) (walk-ctx-self-recursive ctx)
          (fn-info-calls fn) (nreverse (walk-ctx-calls ctx)))))

;;; ============================================================================
;;; 6. Interprocedural Call Graph & Single-Caller Folding
;;; ============================================================================

(defun compute-call-graph-and-fold (state)
  "Compute fan-in across STATE's functions and fold single-caller DEFUN chains.
If helper G has fan-in = 1 (called from one site in caller P at depth D) and
folding does not create a cycle, G's metrics are folded into P with exact
linear depth shift:
  P.eff_cog += G.eff_cog + D * G.eff_structural
  P.eff_cyc += G.eff_cyc - 1"
  (let ((fns (analysis-state-functions state))
        (by-key (analysis-state-fn-by-key state))
        ;; Map callee fn-info -> list of (caller-fn . call-depth)
        (incoming (make-hash-table :test 'eq))
        ;; Map caller fn-info -> list of (callee-fn . call-depth) for foldable children
        (children (make-hash-table :test 'eq)))
    ;; 1. Initialize effective metrics to local metrics and tally incoming call sites.
    (dolist (fn fns)
      (setf (fn-info-eff-ast-nodes fn) (fn-info-ast-nodes fn)
            (fn-info-eff-cyclomatic fn) (fn-info-cyclomatic fn)
            (fn-info-eff-cognitive fn) (fn-info-cognitive fn)
            (fn-info-eff-structural fn) (fn-info-structural fn)
            (fn-info-eff-mutations fn) (fn-info-mutations fn)))
    (dolist (caller fns)
      (dolist (edge (fn-info-calls caller))
        (let ((callee (gethash (car edge) by-key)))
          (when (and callee (not (eq callee caller)))
            (incf (fn-info-fan-in callee))
            (push (cons caller (cdr edge)) (gethash callee incoming))))))
    ;; 2. Identify single-caller helpers (fan-in = 1, DEFUN only, acyclic).
    (labels ((reaches-p (start target)
               (let ((cur start)
                     (steps 0))
                 (loop while (and cur (<= steps (length fns)))
                       do (when (eq cur target) (return t))
                          (setf cur (fn-info-folded-into cur))
                          (incf steps))
                 nil)))
      (dolist (callee fns)
        (when (and (eq (fn-info-kind callee) :defun)
                   (= (fn-info-fan-in callee) 1))
          (let* ((edge (first (gethash callee incoming)))
                 (caller (car edge))
                 (depth (cdr edge)))
            (when (and caller
                       (not (eq caller callee))
                       (not (reaches-p caller callee)))
              (setf (fn-info-folded-into callee) caller)
              (push (cons callee depth) (gethash caller children)))))))
    ;; 3. Bottom-up DFS accumulation over the single-caller forest.
    (let ((done (make-hash-table :test 'eq)))
      (labels ((fold-node (fn)
                 (unless (gethash fn done)
                   (setf (gethash fn done) t)
                   (dolist (edge (gethash fn children))
                     (let ((child (car edge))
                           (depth (cdr edge)))
                       (fold-node child)
                       (incf (fn-info-eff-cognitive fn)
                             (+ (fn-info-eff-cognitive child)
                                (* depth (fn-info-eff-structural child))))
                       (incf (fn-info-eff-structural fn)
                             (fn-info-eff-structural child))
                       (incf (fn-info-eff-cyclomatic fn)
                             (1- (fn-info-eff-cyclomatic child)))
                       (incf (fn-info-eff-ast-nodes fn)
                             (fn-info-eff-ast-nodes child))
                       (incf (fn-info-eff-mutations fn)
                             (fn-info-eff-mutations child))
                       (incf (fn-info-folded-count fn)
                             (1+ (fn-info-folded-count child))))))))
        (dolist (fn fns)
          (fold-node fn))))))

;;; ============================================================================
;;; 7. Target Discovery & Driver
;;; ============================================================================

(defun directory-path-p (path-str)
  "Return T if PATH-STR refers to an existing directory."
  (let* ((trimmed (string-right-trim "/" path-str))
         (dir-probe (probe-file (if (string= trimmed "") "/" (concatenate 'string trimmed "/")))))
    (and dir-probe (null (pathname-name dir-probe)) (null (pathname-type dir-probe)))))

(defun collect-lisp-files (target)
  "Return sorted list of .lisp pathnames for directory or single file TARGET.
Places package.lisp first so DEFPACKAGE forms run before IN-PACKAGE."
  (if (directory-path-p target)
      (let* ((trimmed (string-right-trim "/" target))
             (pattern (merge-pathnames "*.lisp"
                                       (pathname (concatenate 'string trimmed "/"))))
             (files (directory pattern)))
        (sort files
              (lambda (a b)
                (let ((pa (string-equal (or (pathname-name a) "") "package"))
                      (pb (string-equal (or (pathname-name b) "") "package")))
                  (cond
                    ((and pa (not pb)) t)
                    ((and pb (not pa)) nil)
                    (t (string< (namestring a) (namestring b))))))))
      (let ((p (probe-file target)))
        (if p (list p) nil))))

(defun analyze-target (target &key (expand-p t))
  "Analyze all .lisp files in TARGET (directory or file) and return an ANALYSIS-STATE."
  (let* ((files (collect-lisp-files target))
         (state (make-analysis-state :target (string-right-trim "/" target)
                                     :files files))
         (default-pkg (make-package (gensym "MC-DEFAULT-") :use '(:cl)))
         (all-top-forms nil))
    (unless files
      (delete-package default-pkg)
      (return-from analyze-target state))
    (unwind-protect
        (progn
          ;; Phase 1: Read all top-level forms across files.
          (dolist (file files)
            (let ((forms (read-file-forms file default-pkg state)))
              (dolist (entry forms)
                (push (list (first entry) (second entry) (third entry) file) all-top-forms))))
          (setf all-top-forms (nreverse all-top-forms))
          ;; Phase 2: Compile project-defined macros (sandboxing expanders).
          (when expand-p
            (collect-project-macros all-top-forms state))
          ;; Phase 3: Extract top-level callable units (with selective macro expansion).
          (dolist (entry all-top-forms)
            (extract-functions-from-form (first entry) (fourth entry) (second entry)
                                         state :expand-p expand-p))
          (setf (analysis-state-functions state)
                (nreverse (analysis-state-functions state)))
          ;; Phase 4: Walk each function to compute intraprocedural metrics & calls.
          (dolist (fn (analysis-state-functions state))
            (analyze-single-function fn state :expand-p expand-p))
          ;; Phase 5: Fold single-caller helper chains across the call graph.
          (compute-call-graph-and-fold state))
      (ignore-errors (delete-package default-pkg)))
    state))

;;; ============================================================================
;;; 8. Summary Statistics & Output Formatting (Text & JSON)
;;; ============================================================================

(defun percentile (sorted-vec p)
  "Return the P-th percentile (0..100) from non-empty SORTED-VEC."
  (let ((n (length sorted-vec)))
    (if (zerop n)
        0
        (aref sorted-vec (min (1- n) (floor (* n p) 100))))))

(defun compute-summary (state)
  "Compute a plist of summary metrics from analyzed STATE."
  (let* ((all-fns (analysis-state-functions state))
         (roots (remove-if #'fn-info-folded-into all-fns))
         (n-total (length all-fns))
         (n-folded (- n-total (length roots)))
         (ast-sum (loop for f in all-fns sum (fn-info-ast-nodes f)))
         (cyc-sum (loop for f in all-fns sum (fn-info-cyclomatic f)))
         (raw-cog-sum (loop for f in all-fns sum (fn-info-cognitive f)))
         (raw-cog-max (loop for f in all-fns maximize (fn-info-cognitive f)))
         (raw-cyc-max (loop for f in all-fns maximize (fn-info-cyclomatic f)))
         (eff-cog-sum (loop for f in roots sum (fn-info-eff-cognitive f)))
         (eff-cog-max (loop for f in roots maximize (fn-info-eff-cognitive f)))
         (eff-cyc-max (loop for f in roots maximize (fn-info-eff-cyclomatic f)))
         (mut-sum (loop for f in all-fns sum (fn-info-mutations f)))
         (param-traffic (loop for f in all-fns
                              sum (+ (fn-info-param-count f) (fn-info-call-arg-count f))))
         (eff-cogs (sort (coerce (mapcar #'fn-info-eff-cognitive roots) 'vector) #'<)))
    (list :target (analysis-state-target state)
          :files (length (analysis-state-files state))
          :functions n-total
          :single-caller-helpers n-folded
          :macros-expanded (analysis-state-macros-expanded state)
          :macros-unexpanded (analysis-state-macros-unexpanded state)
          :ast-nodes ast-sum
          :cyclomatic-sum cyc-sum
          :decision-points (- cyc-sum n-total)
          :mutations mut-sum
          :param-traffic param-traffic
          :raw-cognitive-sum raw-cog-sum
          :raw-cognitive-max raw-cog-max
          :raw-max (max raw-cog-max raw-cyc-max)
          :eff-cognitive-sum eff-cog-sum
          :eff-cognitive-max eff-cog-max
          :eff-cognitive-p90 (percentile eff-cogs 90)
          :eff-cyclomatic-max eff-cyc-max
          :eff-max (max eff-cog-max eff-cyc-max)
          :read-errors (length (analysis-state-read-errors state)))))

(defun json-escape (str)
  "Escape STR for JSON string output."
  (with-output-to-string (out)
    (loop for ch across (princ-to-string str)
          do (case ch
               (#\" (write-string "\\\"" out))
               (#\\ (write-string "\\\\" out))
               (#\Newline (write-string "\\n" out))
               (#\Return (write-string "\\r" out))
               (#\Tab (write-string "\\t" out))
               (t (write-char ch out))))))

(defun print-json-summary (summary &key (detail nil))
  "Print SUMMARY plist as formatted JSON (3 core metrics by default, or all with DETAIL)."
  (format t "{~%")
  (format t "  \"target\": \"~A\",~%" (json-escape (getf summary :target)))
  (if detail
      (progn
        (format t "  \"files\": ~D,~%" (getf summary :files))
        (format t "  \"functions\": ~D,~%" (getf summary :functions))
        (format t "  \"single_caller_helpers\": ~D,~%" (getf summary :single-caller-helpers))
        (format t "  \"macros_expanded\": ~D,~%" (getf summary :macros-expanded))
        (format t "  \"macros_unexpanded\": ~D,~%" (getf summary :macros-unexpanded))
        (format t "  \"ast_nodes\": ~D,~%" (getf summary :ast-nodes))
        (format t "  \"cyclomatic_sum\": ~D,~%" (getf summary :cyclomatic-sum))
        (format t "  \"decision_points\": ~D,~%" (getf summary :decision-points))
        (format t "  \"mutations\": ~D,~%" (getf summary :mutations))
        (format t "  \"param_traffic\": ~D,~%" (getf summary :param-traffic))
        (format t "  \"raw_cognitive_sum\": ~D,~%" (getf summary :raw-cognitive-sum))
        (format t "  \"raw_max\": ~D,~%" (getf summary :raw-max))
        (format t "  \"eff_cognitive_sum\": ~D,~%" (getf summary :eff-cognitive-sum))
        (format t "  \"eff_cognitive_max\": ~D,~%" (getf summary :eff-cognitive-max))
        (format t "  \"eff_cognitive_p90\": ~D,~%" (getf summary :eff-cognitive-p90))
        (format t "  \"eff_cyclomatic_max\": ~D,~%" (getf summary :eff-cyclomatic-max))
        (format t "  \"eff_max\": ~D,~%" (getf summary :eff-max))
        (format t "  \"read_errors\": ~D~%" (getf summary :read-errors)))
      (progn
        (format t "  \"ast_nodes\": ~D,~%" (getf summary :ast-nodes))
        (format t "  \"eff_cog_sum\": ~D,~%" (getf summary :eff-cognitive-sum))
        (format t "  \"eff_max\": ~D~%" (getf summary :eff-max))))
  (format t "}~%"))

(defun print-function-table (state &key (top 0) (table nil))
  "Print ranked table of non-folded functions by effective cognitive complexity."
  (let* ((roots (remove-if #'fn-info-folded-into (analysis-state-functions state)))
         (ranked (sort (copy-list roots)
                       (lambda (a b)
                         (or (> (fn-info-eff-cognitive a) (fn-info-eff-cognitive b))
                             (and (= (fn-info-eff-cognitive a) (fn-info-eff-cognitive b))
                                  (> (fn-info-eff-cyclomatic a) (fn-info-eff-cyclomatic b)))))))
         (shown (if (and (not table) (plusp top))
                    (subseq ranked 0 (min top (length ranked)))
                    ranked)))
    (format t "~%  ~7A ~7A ~7A ~7A ~6A  ~A~%"
            "EffCog" "EffCyc" "RawCog" "Folded" "AST" "Function")
    (format t "  ~A~%" (make-string 74 :initial-element #\-))
    (dolist (fn shown)
      (format t "  ~7D ~7D ~7D ~7D ~6D  ~(~A~) [~(~A~)] ~A:~D~%"
              (fn-info-eff-cognitive fn)
              (fn-info-eff-cyclomatic fn)
              (fn-info-cognitive fn)
              (fn-info-folded-count fn)
              (fn-info-eff-ast-nodes fn)
              (fn-info-name fn)
              (fn-info-kind fn)
              (file-namestring (fn-info-file fn))
              (fn-info-line fn)))))

(defun print-text-summary (summary state &key (detail nil) (top 0) (table nil))
  "Print compact 3-integer summary by default, or full breakdown when DETAIL is true."
  (if detail
      (let* ((n-fns (getf summary :functions))
             (n-fold (getf summary :single-caller-helpers))
             (fold-pct (if (plusp n-fns) (* 100.0 (/ n-fold n-fns)) 0.0)))
        (format t "~A (~D files, ~D functions, ~D single-caller folded [~,1F%])~%"
                (getf summary :target) (getf summary :files) n-fns n-fold fold-pct)
        (format t "  whole-program : ast_nodes=~D  cyclomatic_sum=~D  decision_points=~D  mutations=~D  param_traffic=~D~%"
                (getf summary :ast-nodes)
                (getf summary :cyclomatic-sum)
                (getf summary :decision-points)
                (getf summary :mutations)
                (getf summary :param-traffic))
        (format t "  effective     : eff_max=~D  eff_cog_max=~D  eff_cyc_max=~D  eff_cog_sum=~D  eff_cog_p90=~D~%"
                (getf summary :eff-max)
                (getf summary :eff-cognitive-max)
                (getf summary :eff-cyclomatic-max)
                (getf summary :eff-cognitive-sum)
                (getf summary :eff-cognitive-p90))
        (format t "  unfolded/raw  : raw_max=~D  raw_cog_max=~D  raw_cog_sum=~D  macros_expanded=~D~@[ (unexpanded=~D)~]~%"
                (getf summary :raw-max)
                (getf summary :raw-cognitive-max)
                (getf summary :raw-cognitive-sum)
                (getf summary :macros-expanded)
                (when (plusp (getf summary :macros-unexpanded))
                  (getf summary :macros-unexpanded))))
      (progn
        (format t "~A~%" (getf summary :target))
        (format t "  ast_nodes   : ~D~%" (getf summary :ast-nodes))
        (format t "  eff_cog_sum : ~D~%" (getf summary :eff-cognitive-sum))
        (format t "  eff_max     : ~D~%" (getf summary :eff-max))))
  (when (analysis-state-read-errors state)
    (format t "  read_errors : ~D~%" (length (analysis-state-read-errors state)))
    (dolist (err (nreverse (copy-list (analysis-state-read-errors state))))
      (format t "    ! ~A~%" err)))
  (when (or table (plusp top))
    (print-function-table state :top top :table table)))

(defun print-usage ()
  "Print CLI usage help."
  (format t "Usage: sbcl --script measure_complexity.lisp [OPTIONS] [DIR-OR-FILE ...]~%")
  (format t "~%Default output reports 3 opposing integers per target:~%")
  (format t "  ast_nodes    Expanded AST node count (penalizes splitting, bloat, macros).~%")
  (format t "  eff_cog_sum  Whole-program cognitive complexity (splitting-invariant).~%")
  (format t "  eff_max      Worst-case effective complexity after single-caller folding.~%")
  (format t "~%Options:~%")
  (format t "  --detail, -v  Show full metric breakdown.~%")
  (format t "  --json        Emit JSON output (combine with --detail for all fields).~%")
  (format t "  --top N       Show top N functions by effective cognitive complexity.~%")
  (format t "  --table       Show all non-folded functions.~%")
  (format t "  --no-expand   Disable selective project-macro expansion.~%")
  (format t "  -h, --help    Show this help message.~%")
  (format t "~%Defaults to analyzing v1/ and v2/ when no paths are given.~%"))

(defun parse-cli-args (argv)
  "Parse CLI arguments into (values targets detail-p json-p top table-p expand-p help-p)."
  (let ((targets nil)
        (detail-p nil)
        (json-p nil)
        (top 0)
        (table-p nil)
        (expand-p t)
        (help-p nil)
        (i 0)
        (n (length argv)))
    (loop while (< i n)
          for arg = (nth i argv)
          do (cond
               ((or (string= arg "-h") (string= arg "--help"))
                (setf help-p t))
               ((or (string= arg "-v") (string= arg "--detail") (string= arg "--verbose"))
                (setf detail-p t))
               ((string= arg "--json")
                (setf json-p t))
               ((string= arg "--table")
                (setf table-p t))
               ((string= arg "--no-expand")
                (setf expand-p nil))
               ((string= arg "--top")
                (incf i)
                (when (< i n)
                  (setf top (or (parse-integer (nth i argv) :junk-allowed t) 10))))
               (t
                (push arg targets)))
             (incf i))
    (values (if targets (nreverse targets) (list "v1/" "v2/"))
            detail-p json-p top table-p expand-p help-p)))

(defun main ()
  "CLI entry point."
  (let ((argv #+sbcl (cdr sb-ext:*posix-argv*) #-sbcl nil))
    (multiple-value-bind (targets detail-p json-p top table-p expand-p help-p)
        (parse-cli-args argv)
      (when help-p
        (print-usage)
        (return-from main))
      (when json-p
        (when (> (length targets) 1) (format t "[~%")))
      (loop for target in targets
            for idx from 0
            do (let ((state (analyze-target target :expand-p expand-p)))
                 (if (null (analysis-state-files state))
                     (format *error-output* "Error: no .lisp files found in '~A'~%" target)
                     (let ((summary (compute-summary state)))
                       (if json-p
                           (progn
                             (when (plusp idx) (format t ",~%"))
                             (print-json-summary summary :detail detail-p))
                           (progn
                             (when (plusp idx) (terpri))
                             (print-text-summary summary state
                                                 :detail detail-p :top top :table table-p)))))))
      (when (and json-p (> (length targets) 1))
        (format t "]~%")))))

(main)

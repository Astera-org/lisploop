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

(defun library-entry-ast (name)
  "Return the parsed TERM execution graph for library entry NAME in the current *KERNEL*
(docs/coarsening_physics_and_biology.md section 4.2 Stage 1 & section 4.3 Stage 2)."
  (let ((entry (gethash name (kernel-library-entries *kernel*))))
    (when (and entry (current-definition-p (entry-definition entry))
               (every #'current-definition-p (opdef-requires (entry-definition entry))))
      (let ((cached (entry-ast entry)))
        (if (and cached (eq *kernel* (car cached)))
            (cdr cached)
            (let ((tm (parse-term (entry-program entry)
                                  (loop for (p tp) in (entry-params entry) collect (cons p tp))
                                  (entry-returns entry))))
              (setf (entry-ast entry) (cons *kernel* tm))
              tm))))))

(defun compile-entry-guard-sexp (guard-sexp)
  "Parse and compile a Boolean Stage 3 scope guard S-expression over *GUARD-FEATURE-NAMES* (§4.4)."
  (when guard-sexp
    (let* ((env (loop for nm in *guard-feature-names* collect (cons nm :bool)))
           (tm (parse-term guard-sexp env :bool)))
      (compile-term-fn tm *guard-feature-names*))))

(defun captured-library-names (requires)
  ;; DEFINE-FUNCTION can supply a library operation too, e.g. an experimental
  ;; seed. Capture that scope at definition time. A learned overload is always
  ;; a dependency even if its *name* is also the name of a primitive.
  (remove-duplicates
   (loop for def in requires for name = (opdef-name def)
         when (or (opdef-library def) (and (member name *library*) (not (member name *grammar*))))
           collect name)))

(declaim (ftype function uniform-instance-p))

(defun define-entry (entry)
  "Enter ENTRY's function in *LIBRARY* with dual representation (docs/coarsening_physics_and_biology.md
section 4.2 Stage 1 & section 4.4 Stage 3): native compiled closure forward via COMPILE-TERM-FN,
retained AST execution graph in KERNEL-LIBRARY-ENTRIES backward, and optional compiled scope guard."
  (let* ((params (mapcar #'first (entry-params entry)))
         (types (mapcar #'second (entry-params entry)))
         (program (parse-term (entry-program entry) (mapcar #'cons params types) (entry-returns entry)))
         (fn (compile-term-fn program params))
         (requires (term-definitions program)))
    (setf (entry-returns entry) (term-type program)
          (entry-ast entry) (cons *kernel* program)
          (entry-guard-fn entry) (compile-entry-guard-sexp (entry-guard entry))
          (entry-deps entry) (captured-library-names requires)
          (entry-definition entry)
          (define-op (entry-name entry) types (term-type program)
            (lambda (bindings) (declare (ignore bindings)) fn)
            :library t :requires requires
            ;; A mutable entry in a child kernel can disagree with the
            ;; closure it inherited. Check the actual compilation input.
            :instance-p (lambda (variables proof element)
                          (and (equal params variables) (uniform-instance-p proof program element))))
          (gethash (entry-name entry) (kernel-library-entries *kernel*)) entry)
    (setf *library* (append (remove (entry-name entry) *library*) (list (entry-name entry))))
    (entry-name entry)))

(defun entry-form (e)
  (append (list :name (entry-name e) :params (entry-params e) :returns (entry-returns e)
                :program (entry-program e) :origin (entry-origin e)
                :work (entry-work e) :evidence (entry-evidence e) :note (entry-note e))
          (and (entry-probe e) (list :probe (entry-probe e)))
          (and (entry-guard e) (list :guard (entry-guard e) :guard-source (entry-guard-source e)
                                     :guard-words (entry-guard-words e)))))

(defun form-entry (form)
  (make-entry :name (getf form :name) :params (getf form :params)
              :returns (getf form :returns) :program (getf form :program)
              :origin (getf form :origin) :work (getf form :work)
              :evidence (getf form :evidence) :note (getf form :note) :probe (getf form :probe)
              :guard (getf form :guard) :guard-source (getf form :guard-source)
              :guard-words (getf form :guard-words)))

(defun save-library (path entries)
  "Write ENTRIES to the file at PATH, replacing it."
  (with-open-file (out path :direction :output :if-exists :supersede)
    (let ((*package* (find-package '#:lisploop2)) (*print-case* :downcase) (*print-pretty* nil))
      (format out ";;; A library written by the kernel: one entry to a form, oldest first.~%")
      (dolist (e entries) (format out "~s~%" (entry-form e)))))
  (length entries))

(defun load-library (path)
  "Read the entries of the file at PATH, define each in order, and return them."
  (with-open-file (in path)
    ;; the file is data: the reader evaluates nothing in it
    (let ((*package* (find-package '#:lisploop2)) (*read-eval* nil))
      (loop for form = (read in nil :eof) until (eq form :eof)
            collect (let ((entry (form-entry form)))
                      (define-entry entry)
                      entry)))))

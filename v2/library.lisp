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
    (when entry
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

(defun define-entry (entry)
  "Enter ENTRY's function in *LIBRARY* with dual representation (docs/coarsening_physics_and_biology.md
section 4.2 Stage 1 & section 4.4 Stage 3): native compiled closure forward via COMPILE-TERM-FN,
retained AST execution graph in KERNEL-LIBRARY-ENTRIES backward, and optional compiled scope guard."
  (let* ((params (mapcar #'first (entry-params entry)))
         (types (mapcar #'second (entry-params entry)))
         (program (parse-term (entry-program entry) (mapcar #'cons params types) (entry-returns entry)))
         (fn (compile-term-fn program params)))
    (setf (entry-returns entry) (term-type program)
          (entry-ast entry) (cons *kernel* program)
          (entry-guard-fn entry) (compile-entry-guard-sexp (entry-guard entry))
          (entry-deps entry) (remove (entry-name entry)
                                     (remove-if (lambda (nm)
                                                  (or (member nm *grammar* :test #'eq)
                                                      (member nm '(if gather tuple left right call
                                                                   both either not_b)
                                                              :test #'eq)))
                                                (term-operators program)))
          (gethash (entry-name entry) (kernel-library-entries *kernel*)) entry)
    (define-op (entry-name entry) types (term-type program)
      (lambda (bindings) (declare (ignore bindings)) fn)
      :library t)
    (setf *library* (append (remove (entry-name entry) *library*) (list (entry-name entry))))
    (entry-name entry)))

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

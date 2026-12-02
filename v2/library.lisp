(in-package #:lisploop2)

;;; The library as a record that outlives a process.
;;;
;;; An entry is a function with a name, its parameters, and the term that defines it, together
;;; with where it came from. A function that a search found has the origin :FOUND. Nothing here
;;; writes an entry by hand. The file is plain Lisp data, one entry to a form, in the order in
;;; which the entries were made, so that an entry may call the ones before it.

(defstruct entry
  name
  params      ; list of (name type)
  returns     ; the result type
  program     ; the defining term, as written
  origin      ; :found for a function that a search returned
  work        ; the cells the search spent
  evidence    ; the bits by which the program beat the best description without it
  note)       ; anything the maker of the entry wants kept with it, such as a held-out score

(defun entry-from-task (task program &key (origin :found) work evidence note)
  (make-entry :name (task-name task)
              :params (loop for v in (task-params task) collect (list (term-head v) (term-type v)))
              :returns (task-returns task)
              :program (term->sexp program)
              :origin origin :work work :evidence evidence :note note))

(defun define-entry (entry)
  "Enter ENTRY's function in the library, so that searches may call it. Returns its name."
  (let* ((params (mapcar #'first (entry-params entry)))
         (types (mapcar #'second (entry-params entry)))
         (program (parse-term (entry-program entry) (mapcar #'cons params types) (entry-returns entry))))
    (define-op (entry-name entry) types (term-type program)
      (lambda (bindings) (declare (ignore bindings))
        (lambda (&rest values) (ev program (pairlis params values))))
      :library t)
    (setf *library* (append (remove (entry-name entry) *library*) (list (entry-name entry))))
    (entry-name entry)))

(defun save-library (path entries)
  "Write ENTRIES to the file at PATH, replacing it."
  (with-open-file (out path :direction :output :if-exists :supersede)
    (let ((*package* (find-package '#:lisploop2)) (*print-case* :downcase) (*print-pretty* nil))
      (format out ";;; A library written by the kernel: one entry to a form, oldest first.~%")
      (dolist (e entries)
        (format out "~s~%" (list :name (entry-name e) :params (entry-params e) :returns (entry-returns e)
                                 :program (entry-program e) :origin (entry-origin e)
                                 :work (entry-work e) :evidence (entry-evidence e) :note (entry-note e))))))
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
                                             :evidence (getf form :evidence) :note (getf form :note))))
                      (define-entry entry)
                      entry)))))

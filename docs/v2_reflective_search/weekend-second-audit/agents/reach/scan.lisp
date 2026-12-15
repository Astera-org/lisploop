;;; Census of toplevel forms of one kernel tree.
;;;   sbcl --noinform --non-interactive --load scan.lisp -- V2-DIR OUT-PREFIX
;;; Writes OUT-PREFIX-forms.tsv (every toplevel form), OUT-PREFIX-vars.tsv (defvar,
;;; defparameter, defconstant with the load-time value), OUT-PREFIX-structs.tsv.
(setf *compile-verbose* nil *load-verbose* nil)
(defvar cl-user::*here* (make-pathname :name nil :type nil :defaults *load-truename*))
(let ((tail (member "--" sb-ext:*posix-argv* :test #'string=)))
  (defvar cl-user::*v2* (pathname (second tail)))
  (defvar cl-user::*out* (third tail)))
(handler-bind ((warning #'muffle-warning))
  (load (merge-pathnames "load.lisp" cl-user::*v2*)))
(load (merge-pathnames "lib.lisp" cl-user::*here*))
(in-package #:reach)

(defun strip-doc (form)
  "FORM without its docstring, for comparing code and not documentation."
  (if (and (consp form) (member (car form) '(defun defmacro)) (stringp (fourth form)) (nthcdr 4 form))
      (append (subseq form 0 3) (nthcdr 4 form))
      (if (and (consp form) (member (car form) '(defvar defparameter defconstant)) (stringp (fourth form)))
          (subseq form 0 3)
          form)))

(defun full-print (x)
  (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil) (*print-case* :downcase)
        (*print-length* nil) (*print-level* nil) (*print-circle* nil))
    (prin1-to-string x)))

(defun form-kind (form)
  (if (consp form)
      (let ((head (car form)))
        (cond ((member head '(defun defmacro defmethod defgeneric defstruct defvar defparameter defconstant
                              declaim in-package defpackage define-condition deftype))
               (string-downcase (symbol-name head)))
              (t "toplevel")))
      "toplevel"))

(defun form-name (form)
  (if (consp form)
      (case (car form)
        ((defun defmacro defgeneric defvar defparameter defconstant define-condition deftype)
         (sym-name (second form)))
        (defmethod
         (let* ((rest (cddr form)) (quals (loop while (and rest (atom (car rest))) collect (pop rest)))
                (ll (car rest)))
           (format nil "~a~{ ~a~} ~a" (sym-name (second form)) (mapcar #'sym-name quals)
                   (sym-name (loop for p in ll until (member p lambda-list-keywords)
                                   collect (if (consp p) (second p) t))))))
        (defstruct (sym-name (if (consp (second form)) (car (second form)) (second form))))
        (t (one-line form 60)))
      (one-line form 60)))

(defun docstring-line (form)
  (let ((doc (and (consp form)
                  (case (car form)
                    ((defvar defparameter defconstant) (and (stringp (fourth form)) (fourth form)))
                    ((defun defmacro) (and (stringp (fourth form)) (nthcdr 4 form) (fourth form)))))))
    (if doc (one-line (subseq doc 0 (or (position #\Newline doc) (length doc))) 160) "")))

(defun comment-near (top)
  "The comment on the form's first line, or else the comment lines just before the form."
  (let* ((text (top-text top)) (start (top-start top))
         (eol (or (position #\Newline text :start start) (length text)))
         (semi (search ";" text :start2 start :end2 eol :from-end nil)))
    (flet ((clean (s) (one-line (string-trim " ;	" s) 160)))
      (or (and semi (not (find #\" text :start semi :end eol)) (clean (subseq text semi eol)))
          ;; the last comment line directly above
          (let* ((prev-end (and (plusp start) (position #\Newline text :end start :from-end t)))
                 (prev-start (and prev-end (plusp prev-end)
                                  (1+ (or (position #\Newline text :end prev-end :from-end t) -1))))
                 (line (and prev-start (string-trim " 	" (subseq text prev-start prev-end)))))
            (and line (plusp (length line)) (char= #\; (char line 0)) (clean line)))
          ""))))

(defun struct-info (form)
  (let* ((head (second form)) (name (if (consp head) (car head) head))
         (options (and (consp head) (cdr head)))
         (slots (remove-if #'stringp (cddr form))))
    (values name options
            (mapcar (lambda (s) (if (consp s) (car s) s)) slots))))

(defun numeric-literal-p (x) (and (realp x) (not (member x '(0 1 -1 2 1/2 0.0d0 1.0d0 1d0 0d0)))))

(defun literal-uses (form)
  "Calls of comparison and arithmetic operators in FORM with a numeric literal other than 0, 1,
-1, 2 and 1/2 as a direct argument: thresholds, shares and caps written into the code."
  (let ((found '()))
    (labels ((scan (x)
               (cond ((typep x 'sb-impl::comma) (scan (sb-impl::comma-expr x)))
                     ((consp x)
                      (when (and (member (car x) '(< > <= >= = /= min max * / floor ceiling round truncate
                                                   ash expt + - mod rem))
                                 (some #'numeric-literal-p (cdr x)))
                        (push x found))
                      (unless (eq (car x) 'quote)
                        (loop for tail = x then (cdr tail) while (consp tail) do (scan (car tail))))))))
      (scan form))
    (nreverse found)))

(defun parameter-defaults (form)
  "Optional and keyword parameters of a DEFUN form with a literal number as the default."
  (when (and (consp form) (eq (car form) 'defun) (listp (third form)))
    (loop for p in (third form)
          when (and (consp p) (realp (second p)))
            collect (list (if (consp (car p)) (second (car p)) (car p)) (second p)))))

(defun write-census (files)
  (with-open-file (forms (format nil "~a-forms.tsv" cl-user::*out*) :direction :output :if-exists :supersede)
    (with-open-file (vars (format nil "~a-vars.tsv" cl-user::*out*) :direction :output :if-exists :supersede)
      (with-open-file (structs (format nil "~a-structs.tsv" cl-user::*out*) :direction :output :if-exists :supersede)
        (with-open-file (literals (format nil "~a-literals.tsv" cl-user::*out*) :direction :output :if-exists :supersede)
          (tsv literals "file" "line0" "function" "kind" "text")
          (tsv forms "file" "line0" "line1" "kind" "name" "code_hash" "full_hash" "doc")
          (tsv vars "name" "file" "line" "kind" "init_form" "load_value" "doc_or_comment")
          (tsv structs "name" "file" "line0" "line1" "nslots" "options" "slots" "numeric_slot_defaults")
          (dolist (path files)
            (dolist (top (read-tops path))
              (let* ((form (top-form top)) (kind (form-kind form)))
                (tsv forms (top-file top) (top-line0 top) (top-line1 top) kind (form-name form)
                     (sxhash (full-print (strip-doc form))) (sxhash (full-print form))
                     (docstring-line form))
                (when (member kind '("defvar" "defparameter" "defconstant") :test #'string=)
                  (let ((sym (second form)))
                    (tsv vars (sym-name sym) (top-file top) (top-line0 top) kind
                         (if (cddr form) (one-line (third form) 120) "<unbound>")
                         (if (boundp sym) (one-line (symbol-value sym) 120) "<unbound>")
                         (let ((d (docstring-line form))) (if (plusp (length d)) d (comment-near top))))))
                (when (string= kind "defstruct")
                  (multiple-value-bind (name options slots) (struct-info form)
                    (tsv structs (sym-name name) (top-file top) (top-line0 top) (top-line1 top)
                         (length slots) (one-line options 120)
                         (format nil "~{~a~^ ~}" (mapcar #'sym-name slots))
                         (format nil "~{~a~^ ~}"
                                 (loop for s in (cddr form)
                                       when (and (consp s) (numeric-literal-p (second s)))
                                         collect (format nil "~a=~a" (sym-name (car s)) (second s)))))))
                (when (member kind '("defun" "defmacro") :test #'string=)
                  (dolist (p (parameter-defaults form))
                    (tsv literals (top-file top) (top-line0 top) (form-name form) "parameter default"
                         (format nil "~a = ~a" (sym-name (first p)) (second p))))
                  (dolist (u (literal-uses form))
                    (tsv literals (top-file top) (top-line0 top) (form-name form) "literal in code"
                         (one-line u 90))))))))))))

(multiple-value-bind (files extra) (kernel-files cl-user::*v2*)
  (when extra (format t "NOT IN load.lisp: ~a~%" extra))
  (write-census files))
(sb-ext:exit :code 0)

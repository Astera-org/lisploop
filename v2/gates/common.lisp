;;; Shared by the gate runners: load the kernel, and read the recorded baselines.
(setf *compile-verbose* nil *load-verbose* nil)
(defvar cl-user::*gates-directory* (make-pathname :name nil :type nil :defaults *load-truename*))
(handler-bind ((warning #'muffle-warning))
  (load (merge-pathnames "../load.lisp" cl-user::*gates-directory*)))
(in-package #:lisploop2)
(setf *print-pretty* nil *print-case* :downcase)

(defun baseline-path (name)
  (merge-pathnames (concatenate 'string "../../baselines/" name) cl-user::*gates-directory*))

(defun library-path ()
  "The pinned library file tracked under gates/library.sexp."
  (merge-pathnames "library.sexp" cl-user::*gates-directory*))

(defun read-forms (path)
  "Every form of the file at PATH, read with this kernel's symbols."
  (with-open-file (s path)
    (let ((*package* (find-package '#:lisploop2)) (*read-eval* nil))
      (loop for form = (read s nil :eof) until (eq form :eof) collect form))))

(defun vocabulary-options ()
  "What the command line says of the integer words of the vocabulary, in an argument of the form
words=SCORE,LABELS,PARTS: SCORE is share or bits, LABELS the most labels an integer word may
have, and PARTS is 2 when two-part words are candidates as well. Returns the keyword arguments
for BUILD-VOCABULARY, and a name for these options that can be part of a file name. With no such
argument both are nil, and the vocabulary is built as the plan has it."
  (let ((argument (find-if (lambda (a) (and (> (length a) 6) (string= "words=" (subseq a 0 6))))
                           sb-ext:*posix-argv*)))
    (when argument
      (let* ((text (subseq argument 6))
             (parts (loop for start = 0 then (1+ comma)
                          for comma = (position #\, text :start start)
                          collect (subseq text start comma)
                          while comma)))
        (values (list :int-score (intern (string-upcase (first parts)) :keyword)
                      :int-labels (parse-integer (second parts))
                      :int-parts (parse-integer (third parts)))
                (substitute #\- #\, text))))))

(defun count-applications (sexp counts)
  "Add to COUNTS, a hash table from a name to a number, one for each application written in the
program SEXP: each list that starts with a name, but for a LAMBDA, of which only the body is
read. Returns COUNTS."
  (when (consp sexp)
    (if (eq (first sexp) 'lambda)
        (count-applications (third sexp) counts)
        (progn (when (symbolp (first sexp)) (incf (gethash (first sexp) counts 0)))
               (dolist (part (rest sexp)) (count-applications part counts)))))
  counts)

(defun counts-alist (counts)
  "The hash table COUNTS as the alist that *NAME-COUNTS* takes, most used first."
  (sort (loop for name being the hash-keys of counts using (hash-value n) collect (cons name n))
        #'> :key #'cdr))

(defun seconds-since (start)
  (/ (- (get-internal-real-time) start) (float internal-time-units-per-second)))

(defun integer-solvers (&key (reach 6) (pad 6))
  "The solvers of + - * / on the integers, found from each operator's own table (gate X2): the
unknown in -REACH..REACH, uniqueness judged on a range wider by PAD on each side."
  (let ((inner (loop for v from (- reach) to reach collect v))
        (wide (loop for v from (- (+ reach pad)) to (+ reach pad) collect v)))
    (loop for name in '(+ - * /)
          append (loop for position below 2
                       for solver = (reorient name '(:int :int) position
                                              :ranges (if (= position 0) (list wide inner) (list inner wide))
                                              :inner inner :op-names '(+ - * / mod < = if)
                                              :constants '((:int 0 1)) :max-size 7 :budget 20000000)
                       when (solver-answer solver) collect solver))))

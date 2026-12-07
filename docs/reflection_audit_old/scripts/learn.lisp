;;; Shared by the experiment scripts: what is learned from a record of solved tasks.
;;;
;;; Everything here works on terms as they are written (s-expressions), read from the file that
;;; exp/census.lisp writes. Two written terms are the same term exactly when they are EQUAL,
;;; which is what the kernel's term table gives by EQ.
;;;
;;; The unit that is learned is a READING: a sub-term of an accepted answer, with the task's own
;;; parameters replaced by numbered places ($0, $1, ...) so that (at x0 v0) in one task and
;;; (at x1 v0) in another are one reading, (at $0 v0). A reading is kept for a KIND of problem:
;;; how the problem was posed (the operator of the construct) and which hole it fills.
(in-package #:lisploop2)

(defun read-census (path) (read-forms path))

(defun hole-symbol-p (x) (and (symbolp x) (char= #\? (char (symbol-name x) 0))))
(defun place-symbol-p (x) (and (symbolp x) (char= #\$ (char (symbol-name x) 0))))
(defun place-symbol (k) (intern (format nil "$~d" k) '#:lisploop2))

(defun sexp-holes (sexp)
  (cond ((hole-symbol-p sexp) (list sexp))
        ((consp sexp) (remove-duplicates (loop for part in sexp append (sexp-holes part)) :from-end t))
        (t '())))

(defun sexp-kind (construct requirement)
  "The kind of a problem, from its construct and its requirement as written: (ROOT), or the
operator of the construct, the holes of the requirement, and :PULLED-BACK where the requirement
is not of the form (= hole wanted). This is CONSTRUCT-KIND and PROBLEM-KIND of reflect.lisp, on
written terms and without the library's names."
  (let ((holes (sexp-holes requirement))
        (pulled (unless (hole-symbol-p (second requirement)) '(:pulled-back))))
    (if (null construct)
        (list 'root)
        (let ((inner (second construct)))
          (append (list (if (hole-symbol-p inner) :same-hole (first inner))) holes pulled)))))

(defun fillings (requirement answer)
  "What stands in ANSWER where REQUIREMENT has a hole: an alist from the hole to the sub-term."
  (cond ((hole-symbol-p requirement) (list (cons requirement answer)))
        ((and (consp requirement) (consp answer))
         (loop for a in requirement for b in answer append (fillings a b)))
        (t '())))

(defun sexp-size (sexp)
  "The nodes of a written term: a binder adds nothing, as in TERM-SIZE."
  (cond ((atom sexp) 1)
        ((eq 'lambda (first sexp)) (sexp-size (third sexp)))
        (t (1+ (reduce #'+ (mapcar #'sexp-size (rest sexp)))))))

(defun free-symbols (sexp &optional bound)
  "The symbols of SEXP in argument places that no lambda inside it binds."
  (cond ((symbolp sexp) (if (or (member sexp bound) (member sexp '(true false nil))) '() (list sexp)))
        ((atom sexp) '())
        ((eq 'lambda (first sexp)) (free-symbols (third sexp) (append (second sexp) bound)))
        (t (remove-duplicates (loop for part in (rest sexp) append (free-symbols part bound)) :from-end t))))

(defun generalise (sexp params)
  "SEXP with each of the task's parameters replaced by a place, numbered in the order in which
the parameters first occur. PARAMS is an alist from a parameter's name to its type. Returns the
reading and the list of the types of its places."
  (let ((seen '()))
    (labels ((walk (x)
               (cond ((and (symbolp x) (assoc x params))
                      (unless (member x seen) (setf seen (append seen (list x))))
                      (place-symbol (position x seen)))
                     ((consp x) (cons (first x) (mapcar #'walk (rest x))))
                     (t x))))
      (let ((reading (if (and (consp sexp) (eq 'lambda (first sexp)))
                         sexp
                         (walk sexp))))
        (values reading (mapcar (lambda (name) (cdr (assoc name params))) seen))))))

(defun closed-subterms (sexp &optional inner)
  "Every sub-term of SEXP that is an application and that stands on its own in the context of
SEXP: none of its free variables is bound by a lambda of SEXP around it. SEXP itself is one."
  (cond ((atom sexp) '())
        ((eq 'lambda (first sexp)) (closed-subterms (third sexp) (append (second sexp) inner)))
        (t (append (unless (intersection (free-symbols sexp) inner) (list sexp))
                   (loop for part in (rest sexp) append (closed-subterms part inner))))))

(defstruct reading sexp types kind tasks size)

(defun solved-problems (form)
  "The solved problems of one task's record: a list of (kind hole filling)."
  (loop for problem in (getf form :problems)
        when (and (= 1 (getf problem :outcome)) (getf problem :answer))
          append (let ((kind (sexp-kind (getf problem :construct) (getf problem :requirement))))
                   (loop for (hole . filling) in (fillings (getf problem :requirement) (getf problem :answer))
                         collect (list kind hole filling)))))

(defun learn-readings (census params-of &key leave-out (support 2) (by-kind t))
  "The readings that at least SUPPORT tasks share, for each kind of problem and hole. CENSUS is
the list of the tasks' records, PARAMS-OF a function from a task's name to its parameters, and
the task named LEAVE-OUT is not read. Returns a list of READINGs, the most shared first."
  (let ((table (make-hash-table :test 'equal)))
    (dolist (form census)
      (unless (eq (getf form :name) leave-out)
        (let ((params (funcall params-of (getf form :name))))
          (loop for (kind hole filling) in (solved-problems form)
                do (dolist (sub (remove-duplicates (closed-subterms filling) :test #'equal))
                     (multiple-value-bind (reading types) (generalise sub params)
                       (let ((key (list (and by-kind kind) (and by-kind hole) reading types)))
                         (pushnew (getf form :name) (gethash key table)))))))))
    (sort (loop for key being the hash-keys of table using (hash-value tasks)
                when (>= (length tasks) support)
                  collect (destructuring-bind (kind hole reading types) key
                            (make-reading :sexp reading :types types :kind (list kind hole)
                                          :tasks tasks :size (sexp-size reading))))
          #'> :key (lambda (r) (length (reading-tasks r))))))

(defun readings-for (readings kind hole)
  (remove-if-not (lambda (r) (or (equal (reading-kind r) '(nil nil))   ; learned with the kind ignored
                                 (equal (reading-kind r) (list kind hole))))
                 readings))

(defun write-census-form (stream name outcome verdict record)
  "One task's record as a form of the census file."
  (multiple-value-bind (problems columns) (derivation record)
    (let ((*print-pretty* nil) (*package* (find-package '#:lisploop2)) (program (outcome-program outcome)))
      (format stream "(:name ~(~a~) :status ~(~s~) :verdict ~(~s~) :work ~d :program ~(~s~)~% :problems (~%"
              name (outcome-status outcome) verdict (outcome-work outcome) (and program (term->sexp program)))
      (dotimes (r (space-n problems))
        (flet ((cell (name) (svref (column-named name columns) r))
               (written (cell) (if (none-p cell) nil (term->sexp cell))))
          (format stream "  (:row ~d :parent ~(~s~) :rows ~d :context ~d :spent ~d :outcome ~d~%   :construct ~(~s~)~%   :requirement ~(~s~)~%   :answer ~(~s~))~%"
                  r (if (none-p (cell 'parent)) nil (cell 'parent)) (cell 'rows) (cell 'context)
                  (cell 'spent) (cell 'outcome)
                  (written (cell 'construct)) (written (cell 'requirement)) (written (cell 'answer)))))
      (format stream " ))~%"))))

(defun instances (reading params)
  "READING with its places filled by the parameters PARAMS, in every way that respects the
types and gives each place its own parameter."
  (let ((results '()))
    (labels ((fill-in (x binding)
               (cond ((place-symbol-p x) (cdr (assoc x binding)))
                     ((consp x) (cons (first x) (mapcar (lambda (part) (fill-in part binding)) (rest x))))
                     (t x)))
             (choose (k types binding)
               (if (null types)
                   (push (fill-in (reading-sexp reading) binding) results)
                   (loop for (name . type) in params
                         do (when (and (equal type (first types)) (not (rassoc name binding)))
                              (choose (1+ k) (rest types) (acons (place-symbol k) name binding)))))))
      (choose 0 (reading-types reading) '()))
    (nreverse results)))

(defun size-over (sexp leaves)
  "The nodes of SEXP when each of its sub-terms that is one of LEAVES counts for one node."
  (cond ((member sexp leaves :test #'equal) 1)
        ((atom sexp) 1)
        ((eq 'lambda (first sexp)) (size-over (third sexp) leaves))
        (t (1+ (reduce #'+ (mapcar (lambda (part) (size-over part leaves)) (rest sexp)))))))

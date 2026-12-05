;;; Experiment 4: anti-unification over the answers of a census. No search is run.
;;;   sbcl --script exp/patterns.lisp CENSUS
;;; The accepted programs are stacked as the rows of an instance space, and every pair of them
;;; is anti-unified: the pattern keeps what the two share from the top down and has a hole where
;;; they differ, and the same pair of differing sub-terms gets the same hole. Each pattern is
;;; then matched against every program. Two tables:
;;;   A. patterns over whole programs. For each hole, the readings that all its fillings share
;;;      are listed: sub-terms that every filling contains. A hole with such readings is a
;;;      function of them, which is a problem over those readings as leaves.
;;;   B. patterns over every sub-term of every program: the functions that could be named.
;;; A pattern's saving is what the corpus shrinks by when the pattern is defined once and called:
;;; uses x (its own nodes - 1) - (its own nodes + its holes).
(load "@ROOT@/v2/gates/common.lisp")
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(load "@ROOT@/exp/tasks.lisp")
(load "@ROOT@/exp/learn.lisp")
(in-package #:lisploop2)

(defun au-hole (k) (intern (format nil "?~d" k) '#:lisploop2))

(defun anti-unify (a b)
  "The most specific pattern that the written terms A and B share. Returns the pattern and the
number of its holes."
  (let ((pairs '()))
    (labels ((hole-for (x y)
               (let ((found (assoc (cons x y) pairs :test #'equal)))
                 (cdr (or found (first (push (cons (cons x y) (au-hole (length pairs))) pairs))))))
             (walk (x y)
               (cond ((equal x y) x)
                     ((and (consp x) (consp y) (eq 'lambda (first x)) (eq 'lambda (first y))
                           (equal (second x) (second y)))
                      (list 'lambda (second x) (walk (third x) (third y))))
                     ((and (consp x) (consp y) (not (eq 'lambda (first x))) (eq (first x) (first y))
                           (= (length x) (length y)))
                      (cons (first x) (mapcar #'walk (rest x) (rest y))))
                     (t (hole-for x y)))))
      (let ((pattern (walk a b)))
        (values pattern (length pairs))))))

(defun match-written (pattern term &optional (bindings '()))
  "The bindings of PATTERN's holes under which it is TERM, as an alist, or :FAIL."
  (cond ((eq bindings :fail) :fail)
        ((hole-symbol-p pattern)
         (let ((bound (assoc pattern bindings)))
           (cond ((null bound) (acons pattern term bindings))
                 ((equal (cdr bound) term) bindings)
                 (t :fail))))
        ((atom pattern) (if (equal pattern term) bindings :fail))
        ((and (consp term) (= (length pattern) (length term)))
         (loop for p in pattern for x in term
               do (setf bindings (match-written p x bindings)))
         bindings)
        (t :fail)))

(defun spine-size (pattern)
  "The nodes of PATTERN that are its own: a hole counts nothing."
  (cond ((hole-symbol-p pattern) 0)
        ((atom pattern) 1)
        ((eq 'lambda (first pattern)) (spine-size (third pattern)))
        (t (1+ (reduce #'+ (mapcar #'spine-size (rest pattern)))))))

(defun pattern-table (corpus &key (least 2))
  "Every pattern that anti-unifying two terms of CORPUS gives, with the terms it matches. CORPUS
is a list of (term . name). Returns a list of (pattern holes uses saving matched), best first."
  (let ((patterns (make-hash-table :test 'equal)))
    (loop for (a . rest) on corpus
          do (dolist (b rest)
               (multiple-value-bind (pattern holes) (anti-unify (car a) (car b))
                 (when (and (plusp holes) (>= (spine-size pattern) 2))
                   (setf (gethash pattern patterns) holes)))))
    (let ((rows '()))
      (maphash (lambda (pattern holes)
                 (let* ((matched (loop for entry in corpus
                                       for bindings = (match-written pattern (car entry))
                                       unless (eq bindings :fail) collect (cons entry bindings)))
                        (uses (length matched)) (spine (spine-size pattern)))
                   (when (>= uses least)
                     (push (list pattern holes uses (- (* uses (1- spine)) (+ spine holes)) matched) rows))))
               patterns)
      (sort rows #'> :key #'fourth))))

(defun shared-readings (matched hole)
  "The sub-terms that every filling of HOLE among MATCHED contains."
  (let ((sets (loop for (nil . bindings) in matched
                    collect (remove-duplicates (closed-subterms (cdr (assoc hole bindings))) :test #'equal))))
    (remove-if (lambda (sub) (notevery (lambda (set) (member sub set :test #'equal)) (rest sets)))
               (first sets))))

(let* ((census (read-census (second sb-ext:*posix-argv*)))
       (task-forms (read-forms (results-path "tasks/library-tasks.sexp")))
       (params-of (lambda (name)
                    (loop for (param type) in (getf (find name task-forms :key (lambda (f) (getf f :name))) :params)
                          collect (cons param type))))
       (programs (loop for form in census
                       when (getf form :program)
                         collect (cons (generalise (getf form :program) (funcall params-of (getf form :name)))
                                       (getf form :name)))))
  (format t "~d programs, ~d nodes in all~%" (length programs)
          (reduce #'+ programs :key (lambda (p) (sexp-size (car p)))))
  ;; A
  (format t "~%A. Patterns over whole programs: uses, the pattern's own nodes, holes, saving~%")
  (let ((shown 0))
    (dolist (row (pattern-table programs))
      (destructuring-bind (pattern holes uses saving matched) row
        (when (and (plusp saving) (< shown 14))
          (incf shown)
          (format t "~%   ~2d uses  ~2d nodes  ~d holes  saves ~3d   ~(~s~)~%      in: ~(~{~a~^ ~}~)~%"
                  uses (spine-size pattern) holes saving pattern (mapcar (lambda (m) (cdr (car m))) matched))
          (dotimes (k holes)
            (let ((readings (shared-readings matched (au-hole k))))
              (format t "      ~(~a~): ~:[no shared reading~;every filling reads ~:*~(~{~s~^, ~}~)~]~%"
                      (au-hole k) readings)))))))
  ;; B
  (let* ((subterms (make-hash-table :test 'equal)))
    (dolist (form census)
      (when (getf form :program)
        (dolist (sub (remove-duplicates (closed-subterms (getf form :program)) :test #'equal))
          (pushnew (getf form :name)
                   (gethash (generalise sub (funcall params-of (getf form :name))) subterms)))))
    ;; bound variables are places too here: a function does not care what its arguments are called
    (let ((corpus (loop for sub being the hash-keys of subterms using (hash-value tasks)
                        collect (cons sub tasks))))
      (format t "~%~%B. Patterns over the ~d distinct sub-terms of the programs: tasks, nodes, holes, saving (at least 3 tasks)~%"
              (length corpus))
      (let ((rows (loop for (pattern holes nil nil matched) in (pattern-table corpus)
                        for tasks = (remove-duplicates (loop for ((nil . names)) in matched append names))
                        for spine = (spine-size pattern)
                        when (and (>= (length tasks) 3) (<= holes 3))
                          collect (list pattern holes (length tasks) spine
                                        (- (* (length tasks) (1- spine)) (+ spine holes)) tasks))))
        (loop for (pattern holes count spine saving tasks) in (sort rows #'> :key #'fifth)
              for k from 0 below 24
              do (format t "   ~2d tasks  ~2d nodes  ~d holes  saves ~3d   ~(~s~)~%      in: ~(~{~a~^ ~}~)~%"
                         count spine holes saving pattern (reverse tasks)))))))

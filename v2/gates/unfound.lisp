;;; Not a gate: why ten operators of the Python library are not found.
;;;
;;;   make tasks library
;;;   sbcl --dynamic-space-size 20000 --script gates/unfound.lisp
;;;
;;; For each of the ten, four questions are put, each by a run:
;;;   1. Can the kernel's language say it at all? A reference program is written here by hand,
;;;      for this diagnosis only, and checked on the task's rows and its 200 held-out rows.
;;;   2. What does the search do with the task as posed? Its verdict and its own notes.
;;;   3. Which single change lets the search find it? Each change is one switch:
;;;        constants     2, true and false are in scope beside 0 and 1
;;;        helper        the one found function that makes the answer short is in scope
;;;        no size order a term found ahead of its size is accepted like any other fit
;;;        all three     the three together
;;;   4. For dedup_adj and count_distinct: are they found on rows that show them? The library's
;;;      rows seldom have two equal neighbours. And is dedup_adj found when the positions that
;;;      survive are given as the output, which is what aligning the output to the input would
;;;      supply?
;;; The references and the changes are not part of the kernel.

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

(defun results-path (name)
  (merge-pathnames (concatenate 'string "results/" name) cl-user::*gates-directory*))

(defun read-task-file (path)
  (loop for form in (read-forms path)
        for task = (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows))
        for types = (mapcar #'term-type (task-params task))
        collect (make-spec :task task
                           :held-out (loop for (inputs output) in (getf form :held-out)
                                           collect (cons (mapcar #'read-value inputs types)
                                                         (read-value output (task-returns task)))))))

(defparameter *budget* 100000000)

;;; name, the helper function (or nil), and the reference program
(defparameter *unfound*
  '((half_all nil
     (tabulate (length x0) (lambda (i) (/ (- (at x0 i) (mod (at x0 i) 2)) 2))))
    (map_adj_min min
     (tabulate (- (length x0) (mod 1 (+ (length x0) 1)))
      (lambda (i) (if (< (at x0 i) (at x0 (+ i 1))) (at x0 i) (at x0 (+ i 1))))))
    (map_adj_max max
     (tabulate (- (length x0) (mod 1 (+ (length x0) 1)))
      (lambda (i) (if (< (at x0 i) (at x0 (+ i 1))) (at x0 (+ i 1)) (at x0 i)))))
    (zip_min min
     (tabulate (if (< (length x0) (length x1)) (length x0) (length x1))
      (lambda (i) (if (< (at x0 i) (at x1 i)) (at x0 i) (at x1 i)))))
    (zip_max max
     (tabulate (if (< (length x0) (length x1)) (length x0) (length x1))
      (lambda (i) (if (< (at x0 i) (at x1 i)) (at x1 i) (at x0 i)))))
    ;; without recursion: the element of rank i, where the rank of position j is the count of
    ;; positions that hold a smaller value, or an equal value further left
    (sort nil
     (tabulate (length x0)
      (lambda (i)
        (at x0 (at (where (length x0)
                          (lambda (j)
                            (= i (length (where (length x0)
                                                (lambda (k) (if (< (at x0 k) (at x0 j)) true
                                                                (if (= (at x0 k) (at x0 j)) (< k j) false))))))))
                   0)))))
    (sort_desc nil
     (tabulate (length x0)
      (lambda (i)
        (at x0 (at (where (length x0)
                          (lambda (j)
                            (= i (length (where (length x0)
                                                (lambda (k) (if (< (at x0 j) (at x0 k)) true
                                                                (if (= (at x0 k) (at x0 j)) (< k j) false))))))))
                   0)))))
    (concat nil
     (tabulate (+ (length x0) (length x1)) (lambda (i) (try (at x0 i) (at x1 (- i (length x0)))))))
    (dedup_adj nil
     (gather x0 (where (length x0) (lambda (j) (try (= (= (at x0 j) (at x0 (- j 1))) false) true)))))
    (count_distinct nil
     (length (where (length x0)
                    (lambda (j) (= 0 (length (where j (lambda (k) (= (at x0 k) (at x0 j))))))))))))

(defun nodes-in-scope (sexp)
  "The size of the written term when 0 and 1 are the only constants: any other number, and TRUE
and FALSE, have to be built, and the smallest term for each has three nodes."
  (cond ((consp sexp)
         (if (eq 'lambda (first sexp))
             (nodes-in-scope (third sexp))
             (+ 1 (reduce #'+ (mapcar #'nodes-in-scope (rest sexp))))))
        ((member sexp '(true false)) 3)
        ((and (integerp sexp) (not (member sexp '(0 1)))) 3)
        (t 1)))

(defun score (program spec)
  (count-if (lambda (row) (cell= (cdr row) (program-value program (spec-task spec) row)))
            (spec-held-out spec)))

(defun report (label spec outcome)
  (let* ((program (outcome-program outcome))
         (held (outcome-held outcome)))
    (format t "   ~22a ~15a ~12:d cells ~6,2f s~@[  held-out ~d/200~]~@[  margin ~,1f bits~]~@[~%~27t~a~]~@[~%~27theld at the root, not accepted: ~a~]~%"
            label (string-downcase (outcome-status outcome)) (outcome-work outcome) (outcome-seconds outcome)
            (and program (score program spec)) (and program (outcome-evidence outcome)) program held)))

(defun solve (spec &key constants helper (size-order t) (library '()))
  (let ((*constants* (if constants '((:int 0 1 2) (:bool t nil)) *constants*))
        (*library* (append library (and helper (list helper))))
        (*use-size-order* size-order))
    (compact-terms)
    (solve-task (spec-task spec) :budget *budget*)))

(format t "Why ten operators of the Python library are not found. Each run is one task alone, at ~:d cells.~%" *budget*)
(let* ((specs (read-task-file (results-path "tasks/library-tasks.sexp")))
       (entries (let ((*library* '())) (load-library (results-path "library.sexp")))))
  (declare (ignorable entries))
  (setf *solvers* (integer-solvers))
  (loop for (name helper reference) in *unfound*
        do (let* ((spec (find name specs :key (lambda (s) (task-name (spec-task s)))))
                  (task (spec-task spec))
                  (env (loop for v in (task-params task) collect (cons (term-head v) (term-type v))))
                  (program (parse-term reference env (task-returns task))))
             (format t "~%~a~%" (string-downcase name))
             (format t "   rows:~{ ~a~^;~}~%"
                     (loop for row in (subseq (task-rows task) 2 5)
                           collect (format nil "~{~a~^ ~} -> ~a" (car row) (cdr row))))
             (format t "   reference: fits the rows ~:[NO~;yes~], held-out ~d/200; ~d nodes as the kernel must build it~%~27t~(~s~)~%"
                     (fits-rows-p program task (task-rows task)) (score program spec)
                     (nodes-in-scope reference) reference)
             (let ((plain (solve spec)))
               (report "as posed" spec plain)
               (format t "~{~27tnote: ~a~%~}"
                       (mapcar (lambda (n) (if (> (length n) 230) (concatenate 'string (subseq n 0 230) " ...") n))
                               (let ((notes (outcome-notes plain)))
                                 (subseq notes 0 (min 4 (length notes)))))))
             (report "constants" spec (solve spec :constants t))
             (when helper (report (format nil "helper (~(~a~))" helper) spec (solve spec :helper helper)))
             (report "no size order" spec (solve spec :size-order nil))
             (report "all three" spec (solve spec :constants t :helper helper :size-order nil))))

  ;; dedup_adj and count_distinct again, on rows that show them. In the library's rows the values
  ;; run from -9 to 9, so two neighbours are seldom equal: of dedup_adj's ten rows, nine come out
  ;; unchanged. Here the values are 0, 1 and 2. Each is posed as the library poses it, and
  ;; dedup_adj also with the positions that survive as the output, which is what aligning the
  ;; output to the input would supply.
  (let* ((state (sb-ext:seed-random-state 20261201))
         (draw (lambda (shortest)
                 (coerce (loop repeat (+ shortest (random (- 7 shortest) state)) collect (random 3 state))
                         'simple-vector)))
         (given (append (list (vector) (vector 1)) (loop repeat 10 collect (funcall draw 2))))
         (held (loop repeat 200 collect (funcall draw 0)))
         (dedup (lambda (xs)
                  (coerce (loop for j below (length xs)
                                when (or (zerop j) (/= (svref xs j) (svref xs (1- j)))) collect (svref xs j))
                          'simple-vector)))
         (survivors (lambda (xs)
                      (coerce (loop for j below (length xs)
                                    when (or (zerop j) (/= (svref xs j) (svref xs (1- j)))) collect j)
                              'simple-vector)))
         (distinct (lambda (xs) (length (remove-duplicates (coerce xs 'list)))))
         (x0 (var 'x0 (seq-of :int))))
    (flet ((made (name returns function)
             (make-spec :task (make-task :name name :params (list x0) :returns returns
                                         :rows (loop for xs in given collect (cons (list xs) (funcall function xs))))
                        :held-out (loop for xs in held collect (cons (list xs) (funcall function xs))))))
      (format t "~%The two tasks whose rows hardly show them, posed again with the values 0, 1 and 2 (12 rows each)~%")
      (dolist (spec (list (made 'dedup_adj (seq-of :int) dedup)
                          (made 'dedup_positions (seq-of :int) survivors)
                          (made 'count_distinct :int distinct)))
        (format t "~%~a~%   rows:~{ ~a~^;~}~%" (string-downcase (task-name (spec-task spec)))
                (loop for row in (subseq (task-rows (spec-task spec)) 2 6)
                      collect (format nil "~{~a~^ ~} -> ~a" (car row) (cdr row))))
        (let ((plain (solve spec)))
          (report "as posed" spec plain)
          (format t "~{~27tnote: ~a~%~}"
                  (mapcar (lambda (n) (if (> (length n) 230) (concatenate 'string (subseq n 0 230) " ...") n))
                          (let ((notes (outcome-notes plain)))
                            (subseq notes 0 (min 4 (length notes)))))))
        (report "constants" spec (solve spec :constants t))
        (report "no size order" spec (solve spec :size-order nil))
        (report "constants, no size order" spec (solve spec :constants t :size-order nil)))))

  ;; the inverse row on all 61
  (format t "~%The inverse row on all 61 tasks, each alone:~%")
  (dolist (use '(t nil))
    (let* ((*use-inverses* use)
           (results (run-ladder specs :budget *budget* :ladder nil
                                      :label (format nil "inverse row ~:[off~;on~]" use))))
      (format t "~a~%   sound: ~{~(~a~)~^ ~}~%" (summary-line results)
              (loop for r in results when (eq :sound (result-verdict r)) collect (result-name r)))))

  ;; are the rows closed under a sub-call?
  (format t "~%Rows whose input, with its first or its last element removed, is the input of another row of the same task:~%")
  (dolist (name '(sort sum reverse running_sum))
    (let* ((task (spec-task (find name specs :key (lambda (s) (task-name (spec-task s))))))
           (inputs (mapcar (lambda (row) (first (car row))) (task-rows task))))
      (format t "   ~12a ~d of ~d rows~%" (string-downcase name)
              (count-if (lambda (xs)
                          (and (plusp (length xs))
                               (or (member (subseq xs 1) inputs :test #'equalp)
                                   (member (subseq xs 0 (1- (length xs))) inputs :test #'equalp))))
                        inputs)
              (length inputs)))))

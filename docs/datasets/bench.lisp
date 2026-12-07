;;; A read-only bench over v2/: run the search on a task file under a chosen scope of the
;;; library, with options that change the rows a task is given. Nothing under v2/ is written.
;;;
;;;   sbcl --noinform --dynamic-space-size 12000 --script bench.lisp tasks=FILE out=FILE [OPTION ...]
;;;
;;; A task form is a plist: :name :params :returns :rows :held-out, and optionally :uses
;;; (the library functions its truth was made from), :operators, :made-from, :family.
;;;   scope=all|none|only-used|minus-used
;;;               which of the 51 functions of gates/library.sexp are in scope for each task:
;;;               all of them (the default), none, only those in the task's :uses, or all
;;;               but those
;;;   extra-library=FILE
;;;               a second library file, whose functions are in scope beside the chosen ones
;;;               (its entries may call the 51 and each other)
;;;   budget=N    cells for each task (50,000,000)
;;;   filter=all|x4held|x4counts
;;;               x4held keeps the forms whose :uses are all in the library and then the
;;;               odd-numbered of those, which is the held-out half of experiment X4;
;;;               x4counts keeps the other half
;;;   shard=I/N   run the tasks whose place in the file is I modulo N (run.sh uses this)
;;;   extra-rows=N  move the first N held-out rows of each task into the rows it is given
;;;   noise=K     add 1 to one cell of the output of K of the given rows (drawn from a seed
;;;               made of the task's place in the file)
;;;   laws=1      switch the law route on, with the solvers the gates give it
;;;   ladder=1    each function the search accepts is in scope for the tasks after it
;;;   limit=N, max-size=N
;;;
;;; One line is written for each task:
;;;   name group verdict cells seconds score/held guess=N | made-from | program | held term
;;; where guess is the held-out score of the search's best guess: the program it returned, or
;;; else the term it still held when the budget ended.

(defparameter cl-user::*bench-directory* (make-pathname :name nil :type nil :defaults *load-truename*))
(load (merge-pathnames "../../v2/gates/common.lisp" cl-user::*bench-directory*))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

(defun arg (key &optional default)
  (let* ((prefix (concatenate 'string key "="))
         (found (find-if (lambda (a) (and (> (length a) (length prefix))
                                          (string= prefix (subseq a 0 (length prefix)))))
                         sb-ext:*posix-argv*)))
    (if found (subseq found (length prefix)) default)))

(defun int-arg (key default) (let ((a (arg key))) (if a (parse-integer a) default)))

(defun corrupt (output)
  "OUTPUT, as plain data, with 1 added to one cell: the integer itself, or the first element."
  (cond ((integerp output) (1+ output))
        ((and (consp output) (integerp (first output))) (cons (1+ (first output)) (rest output)))
        (t output)))

(defun noisy-rows (rows k seed)
  (let ((state (sb-ext:seed-random-state seed)) (rows (copy-list rows)) (done 0) (tries 0))
    (loop while (and (< done k) (< tries 1000))
          do (incf tries)
             (let* ((i (random (length rows) state)) (row (nth i rows))
                    (new (corrupt (second row))))
               (unless (or (equal new (second row)) (getf (cddr row) :noisy))
                 (setf (nth i rows) (list (first row) new :noisy t))
                 (incf done))))
    (mapcar (lambda (row) (list (first row) (second row))) rows)))

(let* ((entries (let ((*library* '())) (load-library (library-path))))
       (names (mapcar #'entry-name entries))
       (more (and (arg "extra-library")
                  (mapcar #'entry-name (let ((*library* (copy-list names)))
                                         (load-library (arg "extra-library"))))))
       (scope (arg "scope" "all"))
       (budget (int-arg "budget" 50000000))
       (extra (int-arg "extra-rows" 0))
       (noise (int-arg "noise" 0))
       (limit (int-arg "limit" nil))
       (filter (arg "filter" "all"))
       (shard (let ((s (arg "shard")))
                (and s (let ((slash (position #\/ s)))
                         (cons (parse-integer s :end slash) (parse-integer s :start (1+ slash)))))))
       (forms (read-forms (arg "tasks")))
       (forms (if (member filter '("x4held" "x4counts") :test #'string=)
                  (let ((k -1))
                    (loop for form in forms
                          when (every (lambda (name) (member name names)) (getf form :uses))
                            when (eq (oddp (incf k)) (string= filter "x4held")) collect form))
                  forms))
       (forms (if limit (subseq forms 0 (min limit (length forms))) forms))
       (ladder (arg "ladder"))    ; ladder=1: each function the search accepts is in scope for the tasks after it
       (learned '())
       (counts (list :sound 0 :impostor 0 :underdetermined 0 :unsolved 0 :other 0))
       (cells 0) (seconds 0) (index -1))
  (when (arg "max-size") (setf *max-size* (int-arg "max-size" 12)))
  (setf *solvers* (integer-solvers))
  ;; laws=1 switches the law route on, with the solvers the gates give it (gates/x4.lisp, arm laws)
  (when (arg "laws")
    (setf *law-solvers* (law-solvers names))
    (setf *use-laws* t))
  (with-open-file (out (arg "out") :direction :output :if-exists :supersede)
    (dolist (form forms)
      (incf index)
      (when (or (null shard) (= (car shard) (mod index (cdr shard))))
        (let* ((held-forms (getf form :held-out))
               (given (append (getf form :rows) (subseq held-forms 0 (min extra (length held-forms)))))
               (held-forms (nthcdr (min extra (length held-forms)) held-forms))
               (given (if (plusp noise) (noisy-rows given noise (+ 20261206 index)) given))
               (task (read-task (getf form :name) (getf form :params) (getf form :returns) given))
               (types (mapcar #'term-type (task-params task)))
               (held (loop for (inputs output) in held-forms
                           collect (cons (mapcar #'read-value inputs types)
                                         (read-value output (task-returns task)))))
               (uses (getf form :uses))
               (*library* (append
                           (cond ((string= scope "all") (copy-list names))
                                 ((string= scope "none") '())
                                 ((string= scope "only-used")
                                  (remove-if-not (lambda (n) (member n uses)) names))
                                 ((string= scope "minus-used")
                                  (remove-if (lambda (n) (member n uses)) names))
                                 (t (error "scope?")))
                           more (reverse learned))))
          (compact-terms)
          (let* ((outcome (solve-task task :budget budget))
                 (program (outcome-program outcome))
                 (score (and program
                             (count-if (lambda (row) (cell= (cdr row) (program-value program task row)))
                                       held)))
                 (verdict (verdict outcome score (length held)))
                 ;; the search's best guess: the program it returned, or else the term it
                 ;; still held when the budget ended
                 (guess (or program (outcome-held outcome)))
                 (guess-score (and guess
                                   (count-if (lambda (row)
                                               (cell= (cdr row) (ignore-errors (program-value guess task row))))
                                             held)))
                 (key (case verdict
                        ((:sound :impostor :unsolved) verdict)
                        ((:underdetermined :underdetermined-with-a-fit) :underdetermined)
                        (t :other))))
            (when (and ladder (eq :solved (outcome-status outcome)))
              (define-from-task task program)
              (push (task-name task) learned))
            (incf (getf counts key))
            (incf cells (outcome-work outcome))
            (incf seconds (outcome-seconds outcome))
            (format out "~(~a~) ~a ~(~a~) ~d ~,3f ~@[~d~]/~d guess=~d | ~a | ~a | ~a~%" (getf form :name)
                    (or (getf form :operators) (getf form :family) "-") verdict
                    (outcome-work outcome) (outcome-seconds outcome) score (length held)
                    (or guess-score 0)
                    (or (getf form :made-from) "") (or program "")
                    (or (outcome-held outcome) ""))
            (finish-output out))))))
  (format t "~a~@[ +~a~] scope=~a budget=~:d extra-rows=~d noise=~d~@[ shard=~a~]: sound ~d, impostors ~d, not determined ~d, unsolved ~d, other ~d; cells ~:d; ~,1f s~%"
          (file-namestring (arg "tasks")) (and more (file-namestring (arg "extra-library"))) scope budget extra noise (arg "shard")
          (getf counts :sound) (getf counts :impostor) (getf counts :underdetermined)
          (getf counts :unsolved) (getf counts :other) cells seconds))

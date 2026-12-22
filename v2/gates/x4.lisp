;;; Experiment X4 (plan_v2c.md section 11.2): does a vocabulary pay, inside the kernel?
;;;
;;;   make tasks library
;;;   sbcl --dynamic-space-size 20000 --script gates/x4.lisp [ARM ...] [TASKS [BUDGET]]
;;;
;;; The tasks are the composition battery (gates/make-tasks.py): each is 8 rows whose output a
;;; term of 2, 3 or 4 operators of the Python library computed from the inputs xs and ys. The
;;; kernel is shown the rows only. In scope are the functions it found for itself
;;; (gates/library.sexp), which stand as the "30 or more library entries" of the plan:
;;; a task uses two to four of them and the rest are distractors. Only tasks made with
;;; operators that the kernel found are scored, so that every task has an answer in scope.
;;;
;;; The tasks are split in two by their place in the file. The even ones are for whatever an
;;; arm learns from solved tasks (counts of use). The odd ones are held out, and the arms are
;;; compared on them.
;;;
;;; Arms built so far. A bank tries its operators in the order of the names it is given, the
;;; kernel's own first and then the library's, so the order of the library is a parameter.
;;;   plain      no guidance: the library in the order the kernel found it (arm 1 of the plan)
;;;   shuffled1, shuffled2
;;;              the same with the library in a random order, since the order alone changes
;;;              the work (the plan asks for arm 1 averaged over orders)
;;;   early      the plain arm with the early comparison: before a level is stored, each of
;;;              its candidates is compared with the target row by row, stopping at the first
;;;              row that differs (arm 2). A candidate is compared as soon as its arguments
;;;              exist: one that takes nothing from the level below it, before that level is
;;;              enumerated.
;;;   bylevel    the early comparison as it was first built: a level is compared only once the
;;;              level below it is complete
;;;   ordered    early, with the candidates that the verb tables admit compared first (arm 5)
;;;   labels     early, with the candidates that the verb tables exclude not compared at all;
;;;              a level that then shows no answer is enumerated in full, which is the
;;;              fallback (arm 6, in its first form: the filter acts at the last step only)
;;;   types      early, with each level enumerated in two passes: the candidates whose type no
;;;              operator takes to the target's type in one step wait, the level above is
;;;              compared on what is there, and only then are the others evaluated (arm 3, as
;;;              the look-ahead on types that the plan's Python runs call "types only")
;;;   tentative  the same in three passes: the candidates that the verb tables say no operator
;;;              could take to the target's labels wait for the second pass, and those of the
;;;              wrong type for the third (arm 6, in its second form: the tentative pass of
;;;              section 7.2, step 2, acting on the level below the last)
;;;   counts     the library ordered by how often each function is used in the programs that
;;;              the plain arm returned on the tasks kept for counts (arm 4). It needs
;;;              gates/results/x4-plain.txt, which the plain arm writes. Every program that
;;;              arm returned is counted, and the arm says how many of them were solved, how
;;;              many were impostors, and how many were not accepted.
;;;   names      early, with a fit measured by the flat code of its term and not by its place in
;;;              the search (*PRICE-BY-NAMES*). Not an arm of the plan: a measurement of the
;;;              evidence rule.
;;;   use        early, with a fit measured by the code of its term with each name priced by its
;;;              share of the uses in the programs that the plain arm returned on the tasks
;;;              kept for counts (the plan's price of a name, section 7.1, change 5). It needs
;;;              gates/results/x4-plain.txt. The counts enter the bits of a fit only: the
;;;              library keeps its order and the enumeration is that of the early arm.
;;;   laws       early, with the law route (*USE-LAWS*, law.lisp): a law of the task that has
;;;              the wanted value in it is looked for, and solved for that value with the
;;;              solvers of the integers and of the library (LAW-SOLVERS in common.lisp). Not
;;;              an arm of the plan. The solvers of the library are found once, before the
;;;              tasks, and their work is printed and not counted in any task. While the law
;;;              route is on, the level of a held term's own size is compared for rivals
;;;              before a term held under the size-order rule is accepted, which is the
;;;              default of *COMPARE-OWN-LEVEL*. So this arm makes that comparison.
;;;   laws-no-own
;;;              laws, without that comparison
;;;   own        early, with that comparison, which the default search does not make. Not an
;;;              arm of the plan.
;;; The plain arm runs every task. The others run the held-out tasks only.
;;; Each arm writes one line for each task to gates/results/x4-ARM.txt.
;;;
;;; An argument words=SCORE,LABELS,PARTS changes how the integer word of each word of the
;;; vocabulary is chosen (VOCABULARY-OPTIONS in common.lisp): for example words=bits,15,2. The
;;; arms then write to gates/results/x4-ARM-SCORE-LABELS-PARTS.txt.

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(cl-user::v2-load-gate-file cl-user::*gates-directory* "ladder" '("stage0-laws" "prelude"))
(in-package #:lisploop2)

(defun results-path (name)
  (merge-pathnames (concatenate 'string "results/" name) cl-user::*gates-directory*))

(defstruct btask name task held-out operators made-from held)   ; HELD: true for a held-out task

(defun read-battery (names)
  "The tasks of the battery that were made only with operators among NAMES, in file order."
  (let ((k -1))
    (loop for form in (read-forms (results-path "tasks/battery.sexp"))
          when (every (lambda (name) (member name names)) (getf form :uses))
            collect (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns)
                                            (getf form :rows)))
                           (types (mapcar #'term-type (task-params task))))
                      (make-btask :name (getf form :name) :task task
                                  :operators (getf form :operators) :made-from (getf form :made-from)
                                  :held (oddp (incf k))
                                  :held-out (loop for (inputs output) in (getf form :held-out)
                                                  collect (cons (mapcar #'read-value inputs types)
                                                                (read-value output (task-returns task)))))))))

(defun shuffled (names seed)
  (let ((state (sb-ext:seed-random-state seed)) (v (coerce names 'vector)))
    (loop for i from (1- (length v)) downto 1
          do (rotatef (aref v i) (aref v (random (1+ i) state))))
    (coerce v 'list)))

(defun symbols-in (sexp)
  (cond ((consp sexp) (loop for part in sexp append (symbols-in part)))
        ((symbolp sexp) (list sexp))
        (t '())))

(defun counted-programs ()
  "The programs the plain arm returned on the tasks kept for counts: a list of (verdict .
program), the program as it is read. The verdict is the fourth word of the task's line."
  (let ((*package* (find-package '#:lisploop2)) (*read-eval* nil) (found '()))
    (with-open-file (in (results-path "x4-plain.txt"))
      (loop for line = (read-line in nil) while line
            do (let ((program (subseq line (+ 2 (position #\| line :from-end t)))))
                 (when (and (search " counts " line) (plusp (length program)))
                   (let* ((words (with-input-from-string (s line)
                                   (loop repeat 4 collect (read s))))
                          (verdict (intern (string-upcase (fourth words)) :keyword)))
                     (push (cons verdict (read-from-string program)) found))))))
    (nreverse found)))

(defun counted-by-verdict ()
  "What the counts of use are counts of: a sentence that says how many of the counted programs
were solved, how many were impostors, and how many were not accepted."
  (let ((programs (counted-programs)))
    (flet ((with-verdict (verdict) (count verdict programs :key #'car)))
      (format nil "the ~d programs counted: ~d solved, ~d impostors, ~d not accepted (the rows did not decide)~@[, ~d other~]"
              (length programs) (with-verdict :sound) (with-verdict :impostor)
              (with-verdict :underdetermined-with-a-fit)
              (let ((other (count-if-not (lambda (v) (member v '(:sound :impostor :underdetermined-with-a-fit)))
                                         programs :key #'car)))
                (and (plusp other) other))))))

(defun by-counts (names)
  "NAMES ordered by how often each is called in the programs the plain arm returned on the
tasks kept for counts, most used first; names never used keep their order after the others."
  (let ((counts (make-hash-table)))
    (loop for (nil . program) in (counted-programs)
          do (dolist (symbol (symbols-in program))
               (when (member symbol names) (incf (gethash symbol counts 0)))))
    (values (stable-sort (copy-list names) #'> :key (lambda (name) (gethash name counts 0)))
            (count-if (lambda (name) (plusp (gethash name counts 0))) names))))

(defun use-counts ()
  "The count of applications of each name, the kernel's own operators and the library's, in the
programs the plain arm returned on the tasks kept for counts: an alist, as *NAME-COUNTS* takes."
  (let ((counts (make-hash-table)))
    (loop for (nil . program) in (counted-programs)
          do (count-applications program counts))
    (counts-alist counts)))

(defun library-order (arm names)
  (ecase arm
    ((:plain :early :early-nosym :bylevel :ordered :labels :types :tentative :wake :names :use :laws :own :laws-no-own)
     names)
    (:shuffled1 (shuffled names 20261201))
    (:shuffled2 (shuffled names 20261202))
    (:counts (by-counts names))))

(defun solve-with-arm (arm btask names budget)
  "The outcome of the search for BTASK under ARM, with the library NAMES in scope, in ARM's order."
  (let ((*library* (copy-list names))
        (*use-early-comparison* (cond ((eq arm :bylevel) :level)
                                      ((member arm '(:early :early-nosym :ordered :labels :types :tentative :wake :names :use
                                                     :laws :own :laws-no-own))
                                       t)))
        (*use-wake* (eq arm :wake))
        (*use-symmetry* (not (eq arm :early-nosym)))
        (*use-laws* (cond ((member arm '(:laws :laws-no-own)) t)
                          ((eq arm :early-nosym) nil)
                          (t *use-laws*)))
        (*compare-own-level* (case arm (:own t) (:laws-no-own nil) (t *compare-own-level*)))
        (*price-by-names* (case arm (:names t) (:use :use)))
        (*label-mode* (case arm (:ordered :order) (:labels :filter)))
        (*defer-mode* (case arm (:types :types) (:tentative :labels))))
    (reset-task-isolation)
    (solve-task (btask-task btask) :budget budget)))

(defun x4-opt (key)
  (let ((prefix (concatenate 'string key "=")))
    (dolist (arg (rest sb-ext:*posix-argv*))
      (when (and (> (length arg) (length prefix)) (string= prefix arg :end2 (length prefix)))
        (return (subseq arg (length prefix)))))))

(defun arguments ()
  (let ((arms '()) (numbers '()))
    (dolist (argument (rest sb-ext:*posix-argv*))
      (unless (find #\= argument)
        (let ((n (ignore-errors (parse-integer argument))))
          (cond (n (push n numbers))
                ((member argument '("plain" "early" "early-nosym" "bylevel" "ordered" "labels" "types" "tentative" "wake"
                                    "shuffled1" "shuffled2" "counts" "names" "use" "laws" "own"
                                    "laws-no-own")
                         :test #'string=)
                 (push (intern (string-upcase argument) :keyword) arms))))))
    (values (or (nreverse arms) '(:plain)) (nreverse numbers))))

(defun x4-arm-stem (arm)
  (format nil "x4-~(~a~)~@[-~a~]" arm
          (and (member arm '(:ordered :labels :tentative :wake))
               (nth-value 1 (vocabulary-options)))))

(defun x4-balanced-indexed-tasks (arm tasks)
  "Pair each task in TASKS with its original order index, then stable-sort descending by operator
count (4 -> 3 -> 2) so modulo shards share the heavy 4-operator searches evenly."
  (declare (ignore arm))
  (let ((indexed (loop for b in tasks for idx from 0 collect (cons idx b))))
    (stable-sort indexed #'> :key (lambda (pair) (btask-operators (cdr pair))))))

(defun x4-print-arm-summary (arm all-len run-len held-len names-len budget
                             rows kinds compared tasks-compared
                             label-counts defer-counts law-counts
                             vocab-info law-solver-info elapsed-s)
  (format t "Experiment X4. ~d tasks of the battery have every operator in scope; ~d are run, ~d of them held out.~%"
          all-len run-len held-len)
  (format t "In scope: the ~d functions the kernel found. Budget ~:d cells for each task.~%" names-len budget)
  (when vocab-info
    (format t "~%The vocabulary, built once: ~,1f s, ~:d cells~%~{   ~a~%~}"
            (getf vocab-info :seconds) (getf vocab-info :cells) (getf vocab-info :notes)))
  (when law-solver-info
    (format t "~%The solvers for the law route, found once: ~d, of which ~d are of library functions (~:d cells)~%"
            (getf law-solver-info :total) (getf law-solver-info :lib) (getf law-solver-info :work)))
  (when (eq arm :use)
    (let* ((entries (let ((*library* '())) (load-library (library-path))))
           (names (mapcar #'entry-name entries))
           (*name-counts* (use-counts))
           (*library* (copy-list names))
           (prices (use-prices)))
      (format t "~%use: ~d applications of ~d names in the programs of the tasks kept for counts. A name costs ~d bits flat. By use: ~{~(~a~)~^, ~}; a name never used ~,1f bits.~%"
              (reduce #'+ *name-counts* :key #'cdr) (length *name-counts*)
              (index-width (length (scope-names)))
              (loop for (name) in (subseq *name-counts* 0 (min 8 (length *name-counts*)))
                    collect (format nil "~a ~,1f" name (gethash name prices (gethash :unused prices))))
              (gethash :unused prices))
      (format t "   ~a~%" (counted-by-verdict))))
  (when (eq arm :counts)
    (let* ((entries (let ((*library* '())) (load-library (library-path))))
           (base-names (mapcar #'entry-name entries)))
      (multiple-value-bind (ordered used-n) (by-counts base-names)
        (format t "~%counts: ~d of the ~d functions are used in the programs of the tasks kept for counts; the first ten in order: ~{~(~a~)~^ ~}~%"
                used-n (length ordered) (subseq ordered 0 10))
        (format t "   ~a~%" (counted-by-verdict)))))
  (format t "~%arm ~(~a~): ~,1f s in all~%" arm elapsed-s)
  (format t "work on the held-out tasks, by kind:~{ ~(~a~) ~:d~^;~}~%" kinds)
  (when (member arm '(:ordered :labels))
    (format t "candidates the tables excluded ~:d, candidates compared ~:d, answers the tables excluded and the fallback found ~d~%"
            (first label-counts) (second label-counts) (third label-counts)))
  (when (member arm '(:early :types :tentative))
    (format t "candidates put off to a later pass ~:d; answers found between two passes of the level below ~d, and before that level was enumerated ~d~%"
            (first defer-counts) (second defer-counts) (third defer-counts)))
  (when (member arm '(:own :laws)) (print-own-level-counts compared tasks-compared))
  (when (member arm '(:laws :laws-no-own))
    (format t "laws seen ~:d, of which ~:d were solved for the wanted value and ~:d gave a term that met the rows~%"
            (first law-counts) (second law-counts) (third law-counts)))
  (format t "~28a ~6a ~6a ~10a ~9a ~9a ~16a ~9a ~8a~%" "tasks" "count" "sound" "impostors" "underdet." "unsolved"
          "cells" "seconds" "median s")
  (flet ((line (label chosen)
           (let ((times (sort (mapcar #'fourth chosen) #'<)))
             (format t "~28a ~6d ~6d ~10d ~9d ~9d ~16:d ~9,1f ~8,3f~%" label (length chosen)
                     (count :sound chosen :key #'second) (count :impostor chosen :key #'second)
                     (count-if (lambda (r) (member (second r) '(:underdetermined :underdetermined-with-a-fit))) chosen)
                     (count :unsolved chosen :key #'second)
                     (reduce #'+ chosen :key #'third) (reduce #'+ chosen :key #'fourth)
                     (if times (nth (floor (length times) 2) times) 0)))))
    (line "held out" (remove-if-not (lambda (r) (first r)) rows))
    (dolist (n '(2 3 4))
      (line (format nil "  made with ~d operators" n)
            (remove-if-not (lambda (r) (and (first r) (= n (fifth r)))) rows)))
    (line "for counts" (remove-if (lambda (r) (first r)) rows))))

(multiple-value-bind (arms numbers) (arguments)
  (let* ((shard-opt (x4-opt "shard"))
         (merge-opt (x4-opt "merge"))
         (entries (let ((*library* '())) (load-library (library-path))))
         (names (mapcar #'entry-name entries))
         (all (read-battery names))
         (tasks (if (first numbers) (subseq all 0 (min (first numbers) (length all))) all))
         (budget (or (second numbers) 50000000)))
    (cond
      ;; 1. Single parallel shard (`make -j` or GNU parallel): solve shard I/N for ARM
      (shard-opt
       (let* ((arm (first arms))
              (slash (position #\/ shard-opt))
              (s-idx (parse-integer shard-opt :end slash))
              (s-cnt (parse-integer shard-opt :start (1+ slash)))
              (stem (x4-arm-stem arm))
              (part-path (results-path (format nil "~a.part-~d" stem s-idx)))
              (arm-tasks (if (eq arm :plain) tasks (remove-if-not #'btask-held tasks)))
              (arm-names (library-order arm names))
              (vocab-info nil)
              (law-info nil)
              (kinds '())
              (compared (list 0 0 0 0))
              (tasks-compared 0))
         (ensure-directories-exist part-path)
         (setf *solvers* (integer-solvers))
         (when (member arm '(:ordered :labels :tentative :wake))
           (setf *vocabulary* (apply #'build-vocabulary names (vocabulary-options)))
           (when (zerop s-idx)
             (setf vocab-info (list :seconds (vocabulary-seconds *vocabulary*)
                                    :cells (vocabulary-cells *vocabulary*)
                                    :notes (vocabulary-notes *vocabulary*)))))
         (when (member arm '(:laws :laws-no-own))
           (multiple-value-bind (solvers work) (law-solvers names)
             (setf *law-solvers* solvers)
             (when (zerop s-idx)
               (setf law-info (list :total (length solvers)
                                    :lib (- (length solvers) (length *solvers*) 1)
                                    :work work)))))
         (when (eq arm :use)
           (setf *name-counts* (use-counts)))
         (reset-tallies)
         (with-open-file (out part-path :direction :output :if-exists :supersede)
           (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil)
                 (task-recs '()))
             (loop for (idx . b) in (x4-balanced-indexed-tasks arm arm-tasks)
                   for k from 0
                   when (= s-idx (mod k s-cnt)) do
                     (let* ((outcome (solve-with-arm arm b arm-names budget))
                            (program (outcome-program outcome))
                            (score (and program
                                        (count-if (lambda (row) (cell= (cdr row) (program-value program (btask-task b) row)))
                                                  (btask-held-out b))))
                            (verdict (verdict outcome score (length (btask-held-out b))))
                            (line-str (format nil "~(~a~) ~d ~:[counts~;held-out~] ~(~a~) ~d ~,3f | ~a | ~a"
                                              (btask-name b) (btask-operators b) (btask-held b) verdict
                                              (outcome-work outcome) (outcome-seconds outcome)
                                              (btask-made-from b) (or program ""))))
                       (let ((counts (own-level-notes outcome)))
                         (when (plusp (first counts)) (incf tasks-compared))
                         (setf compared (mapcar #'+ compared counts)))
                       (when (btask-held b)
                         (loop for (kind . amount) in (ledger-counts (kernel-last-ledger *kernel*))
                               do (incf (getf kinds kind 0) amount)))
                       (push (list :idx idx :held (btask-held b) :ops (btask-operators b)
                                   :verdict verdict :work (outcome-work outcome)
                                   :seconds (outcome-seconds outcome) :line line-str)
                             task-recs)))
             (prin1 (list :shard s-idx
                          :vocab vocab-info
                          :law-solvers law-info
                          :kinds kinds
                          :compared compared
                          :tasks-compared tasks-compared
                          :label-counts (copy-list (kernel-label-counts *kernel*))
                          :defer-counts (copy-list (kernel-defer-counts *kernel*))
                          :law-counts (copy-list (kernel-law-counts *kernel*))
                          :tasks (nreverse task-recs))
                    out)
             (terpri out)))))

      ;; 2. Merge completed shards for ARM(s), write x4-ARM.txt, and print summary
      (merge-opt
       (let ((s-cnt (parse-integer merge-opt)))
         (dolist (arm arms)
           (let* ((stem (x4-arm-stem arm))
                  (vocab-info nil) (law-info nil)
                  (kinds '())
                  (compared (list 0 0 0 0)) (tasks-compared 0)
                  (label-counts (list 0 0 0))
                  (defer-counts (list 0 0 0))
                  (law-counts (list 0 0 0))
                  (all-recs '()))
             (dotimes (i s-cnt)
               (let* ((part-path (results-path (format nil "~a.part-~d" stem i)))
                      (payload (first (read-forms part-path))))
                 (ignore-errors (delete-file part-path))
                 (when (getf payload :vocab) (setf vocab-info (getf payload :vocab)))
                 (when (getf payload :law-solvers) (setf law-info (getf payload :law-solvers)))
                 (loop for (k v) on (getf payload :kinds) by #'cddr
                       do (incf (getf kinds k 0) v))
                 (setf compared (mapcar #'+ compared (getf payload :compared))
                       tasks-compared (+ tasks-compared (getf payload :tasks-compared))
                       label-counts (mapcar #'+ label-counts (getf payload :label-counts))
                       defer-counts (mapcar #'+ defer-counts (getf payload :defer-counts))
                       law-counts (mapcar #'+ law-counts (getf payload :law-counts)))
                 (setf all-recs (nconc all-recs (copy-list (getf payload :tasks))))))
             (setf all-recs (sort all-recs #'< :key (lambda (r) (getf r :idx))))
             (with-open-file (out (results-path (format nil "~a.txt" stem))
                                  :direction :output :if-exists :supersede)
               (dolist (r all-recs)
                 (write-line (getf r :line) out)))
             (let ((rows (mapcar (lambda (r)
                                   (list (getf r :held) (getf r :verdict)
                                         (getf r :work) (getf r :seconds) (getf r :ops)))
                                 all-recs))
                   (total-search-s (reduce #'+ all-recs :key (lambda (r) (getf r :seconds)))))
               (x4-print-arm-summary arm (length all) (length tasks) (count-if #'btask-held tasks)
                                     (length names) budget rows kinds compared tasks-compared
                                     label-counts defer-counts law-counts vocab-info law-info
                                     total-search-s))))))

      ;; 3. Standalone direct invocation (`sbcl --script gates/x4.lisp [ARM ...] [TASKS [BUDGET]]`)
      (t
       (setf *solvers* (integer-solvers))
       (format t "Experiment X4. ~d tasks of the battery have every operator in scope; ~d are run, ~d of them held out.~%"
               (length all) (length tasks) (count-if #'btask-held tasks))
       (format t "In scope: the ~d functions the kernel found. Budget ~:d cells for each task.~%" (length names) budget)
       (when (intersection arms '(:ordered :labels :tentative :wake))
         (setf *vocabulary* (apply #'build-vocabulary names (vocabulary-options)))
         (format t "~%The vocabulary, built once: ~,1f s, ~:d cells~%~{   ~a~%~}" (vocabulary-seconds *vocabulary*)
                 (vocabulary-cells *vocabulary*) (vocabulary-notes *vocabulary*)))
       (when (intersection arms '(:laws :laws-no-own))
         (multiple-value-bind (solvers work) (law-solvers names)
           (setf *law-solvers* solvers)
           (format t "~%The solvers for the law route, found once: ~d, of which ~d are of library functions (~:d cells)~%"
                   (length solvers) (- (length solvers) (length *solvers*) 1) work)))
       (dolist (arm arms)
         (reset-tallies)
         (let ((rows '()) (t0 (get-internal-real-time)) (kinds '())
               (compared (list 0 0 0 0)) (tasks-compared 0)
               (names (library-order arm names))
               (tasks (if (eq arm :plain) tasks (remove-if-not #'btask-held tasks))))
           (when (eq arm :use)
             (setf *name-counts* (use-counts))
             (let* ((*library* (copy-list names)) (prices (use-prices)))
               (format t "~%use: ~d applications of ~d names in the programs of the tasks kept for counts. A name costs ~d bits flat. By use: ~{~(~a~)~^, ~}; a name never used ~,1f bits.~%"
                       (reduce #'+ *name-counts* :key #'cdr) (length *name-counts*)
                       (index-width (length (scope-names)))
                       (loop for (name) in (subseq *name-counts* 0 (min 8 (length *name-counts*)))
                             collect (format nil "~a ~,1f" name (gethash name prices (gethash :unused prices))))
                       (gethash :unused prices))
               (format t "   ~a~%" (counted-by-verdict))))
           (when (eq arm :counts)
             (format t "~%counts: ~d of the ~d functions are used in the programs of the tasks kept for counts; the first ten in order: ~{~(~a~)~^ ~}~%"
                     (nth-value 1 (by-counts names)) (length names) (subseq names 0 10))
             (format t "   ~a~%" (counted-by-verdict)))
           (with-open-file (out (results-path (format nil "~a.txt" (x4-arm-stem arm)))
                                :direction :output :if-exists :supersede)
             (dolist (b tasks)
               (let* ((outcome (solve-with-arm arm b names budget))
                      (program (outcome-program outcome))
                      (score (and program
                                  (count-if (lambda (row) (cell= (cdr row) (program-value program (btask-task b) row)))
                                            (btask-held-out b))))
                      (verdict (verdict outcome score (length (btask-held-out b)))))
                 (push (list (btask-held b) verdict (outcome-work outcome) (outcome-seconds outcome) (btask-operators b)) rows)
                 (let ((counts (own-level-notes outcome)))
                   (when (plusp (first counts)) (incf tasks-compared))
                   (setf compared (mapcar #'+ compared counts)))
                 (when (btask-held b)
                   (loop for (kind . amount) in (ledger-counts (kernel-last-ledger *kernel*))
                         do (incf (getf kinds kind 0) amount)))
                 (format out "~(~a~) ~d ~:[counts~;held-out~] ~(~a~) ~d ~,3f | ~a | ~a~%" (btask-name b)
                         (btask-operators b) (btask-held b) verdict (outcome-work outcome)
                         (outcome-seconds outcome) (btask-made-from b) (or program "")))))
           (setf rows (nreverse rows))
           (format t "~%arm ~(~a~): ~,1f s in all~%" arm (seconds-since t0))
           (format t "work on the held-out tasks, by kind:~{ ~(~a~) ~:d~^;~}~%" kinds)
           (when (member arm '(:ordered :labels))
             (format t "candidates the tables excluded ~:d, candidates compared ~:d, answers the tables excluded and the fallback found ~d~%"
                     (first (kernel-label-counts *kernel*)) (second (kernel-label-counts *kernel*)) (third (kernel-label-counts *kernel*))))
           (when (member arm '(:early :types :tentative))
             (format t "candidates put off to a later pass ~:d; answers found between two passes of the level below ~d, and before that level was enumerated ~d~%"
                     (first (kernel-defer-counts *kernel*)) (second (kernel-defer-counts *kernel*)) (third (kernel-defer-counts *kernel*))))
           (when (member arm '(:own :laws)) (print-own-level-counts compared tasks-compared))
           (when (member arm '(:laws :laws-no-own))
             (format t "laws seen ~:d, of which ~:d were solved for the wanted value and ~:d gave a term that met the rows~%"
                     (first (kernel-law-counts *kernel*)) (second (kernel-law-counts *kernel*)) (third (kernel-law-counts *kernel*))))
           (format t "~28a ~6a ~6a ~10a ~9a ~9a ~16a ~9a ~8a~%" "tasks" "count" "sound" "impostors" "underdet." "unsolved"
                   "cells" "seconds" "median s")
           (flet ((line (label chosen)
                    (let ((times (sort (mapcar #'fourth chosen) #'<)))
                      (format t "~28a ~6d ~6d ~10d ~9d ~9d ~16:d ~9,1f ~8,3f~%" label (length chosen)
                              (count :sound chosen :key #'second) (count :impostor chosen :key #'second)
                              (count-if (lambda (r) (member (second r) '(:underdetermined :underdetermined-with-a-fit))) chosen)
                              (count :unsolved chosen :key #'second)
                              (reduce #'+ chosen :key #'third) (reduce #'+ chosen :key #'fourth)
                              (if times (nth (floor (length times) 2) times) 0)))))
             (line "held out" (remove-if-not #'first rows))
             (dolist (n '(2 3 4))
               (line (format nil "  made with ~d operators" n)
                     (remove-if-not (lambda (r) (and (first r) (= n (fifth r)))) rows)))
             (line "for counts" (remove-if #'first rows)))))))))

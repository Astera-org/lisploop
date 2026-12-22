;;; The four task sets from outside, each as a gate on a record.
;;;
;;;   sbcl --script gates/public.lisp [SET ...] [record] [jobs=N] [every=K] [with=FORM] [label=NAME] [budget=N]
;;;
;;; The sets are lf250 (the List Function 250), eclist (DreamCoder's list tasks), sygus (the SyGuS
;;; strings by example) and 1darc (1D-ARC): 1,476 tasks that nobody here wrote. With no set named,
;;; all four are run. gates/make-public-tasks.py says what each is and how its rows are split, and
;;; `make public-tasks` fetches them and writes the task files.
;;;
;;; A task is solved alone, by the default search, from its rows and nothing else: no library
;;; function is in scope, and the solvers of the inverse row are those found from the operators'
;;; own tables, as in gate X3. The budget is 50 million cells a task on the two list sets and 20
;;; million on the strings and on 1D-ARC, which are the figures of docs/datasets/ and of the
;;; README. A program is sound when it is right on every held-out row.
;;;
;;; Each set has a record, gates/public/SET-record.sexp, under git: one line for each task with
;;; its verdict, its cells and the program returned. Cells are exact and repeat from run to run,
;;; and the number of processes changes nothing but the time. So a run is compared with the
;;; record task by task, and every difference is printed: verdicts that moved, programs that
;;; changed, cells that changed. A change that is meant to be mechanical leaves no difference.
;;;
;;; The gate of a set passes when the run has no fewer sound programs than the record, no more
;;; impostors, and no defect. Work may drift: a difference in cells is printed and fails nothing.
;;; When a change is meant to move the figures, `record` writes the record again, and the new
;;; record is committed with the change, so that its diff shows what moved.
;;;
;;;   record      write the record of each set run, in place of comparing with it
;;;   jobs=N      the processes to share a set among (8). Each is this script again, on the
;;;               tasks whose place among those run is I modulo N.
;;;   every=K     run each K-th task only, and compare those with their lines of the record: a
;;;               sample across every family, in a K-th of the time
;;;   with=FORM   a form evaluated in each process once the kernel is loaded, in its package.
;;;               This is how an arm or an ablation is run against the record:
;;;                 with='(setf *use-determined* nil)'
;;;   label=NAME  write the lines of the run to gates/results/public-SET-NAME.txt, and not to
;;;               gates/results/public-SET.txt
;;;   budget=N    cells for each task
;;;
;;; The lines of a run are written as docs/datasets/bench.lisp writes them, so the scripts there
;;; read them (summ.py gives the counts by family):
;;;   name family verdict cells seconds score/held guess=N | made-from | program | held term

(defparameter cl-user::*public-script* *load-truename*)
(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(cl-user::v2-load-gate-file cl-user::*gates-directory* "ladder" '("stage0-laws" "prelude"))
(in-package #:lisploop2)

(defparameter *public-sets*
  '(("lf250" 50000000 "the List Function 250")
    ("eclist" 50000000 "DreamCoder's list tasks")
    ("sygus" 20000000 "the SyGuS strings by example")
    ("1darc" 20000000 "1D-ARC"))
  "Each set from outside: its name, the cells for each of its tasks, and what it is.")

(defun option (key)
  "The VALUE of the argument KEY=VALUE of the command line, or nil."
  (let ((prefix (concatenate 'string key "=")))
    (dolist (argument (rest sb-ext:*posix-argv*))
      (when (and (> (length argument) (length prefix)) (string= prefix argument :end2 (length prefix)))
        (return (subseq argument (length prefix)))))))

(defun number-option (key default)
  (let ((value (option key))) (if value (parse-integer value) default)))

(defun public-file (control &rest arguments)
  (merge-pathnames (apply #'format nil control arguments) cl-user::*gates-directory*))

(defun tasks-path (set) (public-file "results/tasks/public/~a.sexp" set))
(defun record-path (set) (public-file "public/~a-record.sexp" set))
(defun run-path (set type) (public-file "results/public-~a~@[-~a~].~a" set (option "label") type))

(defun chosen-forms (set)
  "The tasks of SET that this run takes, each as (place . form) with its place in the file: all of
them, or each K-th under every=K."
  (let ((every (number-option "every" 1)))
    (loop for form in (read-forms (tasks-path set)) for place from 0
          when (zerop (mod place every)) collect (cons place form))))

(defun balanced-forms (set budget)
  "CHOSEN-FORMS ordered descending by recorded :CELLS (when a record exists under gates/public/)
so modulo sharding distributes long 20M/50M-cell searches evenly across shards instead of clustering
them into straggler shards. Each pair keeps its original file PLACE for deterministic sorting."
  (let ((forms (copy-list (chosen-forms set))))
    (if (not (probe-file (record-path set)))
        forms
        (let ((costs (make-hash-table :test 'equal)))
          (dolist (rec (read-forms (record-path set)))
            (setf (gethash (getf rec :name) costs) (or (getf rec :cells) budget)))
          (stable-sort forms #'>
                       :key (lambda (pair) (gethash (getf (cdr pair) :name) costs budget)))))))

;;; --- one process: the tasks of one shard, each solved and written as a line ---

(defun solve-form (place form budget)
  "Solve the task FORM alone and score it on its held-out rows. Returns what a line holds."
  (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows)))
         (types (mapcar #'term-type (task-params task)))
         (held (loop for (inputs output) in (getf form :held-out)
                     collect (cons (mapcar #'read-value inputs types)
                                   (read-value output (task-returns task)))))
         (outcome (solve-task task :budget budget))
         (program (outcome-program outcome))
         (score (and program
                     (count-if (lambda (row) (cell= (cdr row) (program-value program task row))) held)))
         ;; the search's best guess: the program it returned, or the term it still held
         (guess (or program (outcome-held outcome))))
    (list :place place :name (getf form :name) :family (getf form :family)
          :verdict (verdict outcome score (length held)) :cells (outcome-work outcome)
          :score score :held (length held)
          :guess (if guess
                     (count-if (lambda (row) (cell= (cdr row) (ignore-errors (program-value guess task row))))
                               held)
                     0)
          :program (and program (princ-to-string program))
          :held-term (and (outcome-held outcome) (princ-to-string (outcome-held outcome)))
          :seconds (outcome-seconds outcome))))

(defun run-shard (set budget index count)
  "Solve the tasks of SET whose balanced rank is INDEX modulo COUNT, and write a line
for each to this shard's file."
  (ensure-directories-exist (run-path set "txt"))
  (let ((*library* '()) (with (option "with")))
    (setf *solvers* (integer-solvers))
    (when with (eval (read-from-string with)))
    (with-open-file (out (run-path set (format nil "part-~d" index)) :direction :output :if-exists :supersede)
      (loop for (place . form) in (balanced-forms set budget) for k from 0
            when (= index (mod k count))
              ;; a full collection and motif reset before each task, so that one search does not
              ;; depend on what the searches before it left behind
              do (reset-task-isolation)
                 (prin1 (solve-form place form budget) out)
                 (terpri out)
                 (finish-output out)))))

;;; --- the process that runs sets: gather shard files (from Make or its own pool), compare ---

(defun gather-shards (set &optional shards)
  "Read and delete PART-0 .. PART-(K-1) for SET, returning lines sorted in task-file order."
  (let* ((k (if (and shards (plusp shards))
                shards
                (loop for i from 0
                      while (probe-file (run-path set (format nil "part-~d" i)))
                      count t)))
         (lines (loop for i below k
                      for part = (run-path set (format nil "part-~d" i))
                      when (probe-file part)
                        append (prog1 (read-forms part) (ignore-errors (delete-file part))))))
    (dotimes (i k)
      (let ((log (run-path set (format nil "log-~d" i))))
        (when (probe-file log) (ignore-errors (delete-file log)))))
    (values (sort lines #'< :key (lambda (line) (getf line :place))) k)))

(defun run-pooled-shards (set-shard-counts max-jobs)
  "Run all (SET . SHARDS) across requested sets in one rolling pool of MAX-JOBS processes with no
set-to-set barriers, starting larger sets first to avoid end-of-run stragglers."
  (let* ((kv-args (remove-if-not (lambda (a) (and (find #\= a)
                                                  (not (and (>= (length a) 5)
                                                            (string= "jobs=" a :end2 5)))))
                                 (rest sb-ext:*posix-argv*)))
         (ordered (stable-sort (copy-list set-shard-counts) #'> :key #'cdr))
         (pending (loop for (set . shards) in ordered
                        do (ensure-directories-exist (run-path set "txt"))
                        append (loop for i below shards
                                     collect (list set i shards))))
         (running '()))
    (loop while (or pending running) do
      (loop while (and pending (< (length running) max-jobs)) do
        (destructuring-bind (set i shards) (pop pending)
          (let ((proc (sb-ext:run-program
                       sb-ext:*runtime-pathname*
                       (append (list "--core" (sb-ext:native-namestring sb-ext:*core-pathname*)
                                     "--noinform" "--dynamic-space-size" "6000" "--script"
                                     (sb-ext:native-namestring cl-user::*public-script*) set)
                               kv-args
                               (list (format nil "shard=~d/~d" i shards)))
                       :wait nil :error :output :if-output-exists :supersede
                       :output (run-path set (format nil "log-~d" i)))))
            (push (list proc set i shards) running))))
      (let ((still '()))
        (dolist (item running)
          (destructuring-bind (proc set i shards) item
            (if (sb-ext:process-alive-p proc)
                (push item still)
                (unless (eql 0 (sb-ext:process-exit-code proc))
                  (format t "~a: process ~d of ~d stopped with code ~a; what it printed is in ~a~%"
                          set i shards (sb-ext:process-exit-code proc)
                          (run-path set (format nil "log-~d" i)))
                  (sb-ext:exit :code 2 :abort t)))))
        (setf running still))
      (when running (sleep 0.05)))))

(defun verdict-kind (line)
  "The verdict of LINE as the summary counts it."
  (case (getf line :verdict)
    ((:sound :impostor :unsolved) (getf line :verdict))
    ((:underdetermined :underdetermined-with-a-fit) :undetermined)
    (t :other)))

(defun tally (lines)
  "How many of LINES have each verdict, and their cells, as text."
  (flet ((n (kind) (count kind lines :key #'verdict-kind)))
    (format nil "sound ~d, impostors ~d, not determined ~d, unsolved ~d~[~:;, other ~:*~d~]; ~:d cells"
            (n :sound) (n :impostor) (n :undetermined) (n :unsolved) (n :other)
            (reduce #'+ lines :key (lambda (line) (getf line :cells))))))

(defun write-run (set lines forms)
  "Write LINES to the file of the run, as docs/datasets/bench.lisp writes them."
  (with-open-file (out (run-path set "txt") :direction :output :if-exists :supersede)
    (dolist (line lines)
      (format out "~(~a~) ~(~a~) ~(~a~) ~d ~,3f ~@[~d~]/~d guess=~d | ~a | ~a | ~a~%"
              (getf line :name) (or (getf line :family) "-") (getf line :verdict) (getf line :cells)
              (getf line :seconds) (getf line :score) (getf line :held) (getf line :guess)
              (or (getf (cdr (assoc (getf line :place) forms)) :made-from) "")
              (or (getf line :program) "") (or (getf line :held-term) "")))))

(defun write-record (set budget lines)
  (with-open-file (out (record-path set) :direction :output :if-exists :supersede)
    (multiple-value-bind (second minute hour day month year) (get-decoded-time)
      (declare (ignore second minute hour))
      (format out ";;; The record of ~a for gates/public.lisp: what the default search gives on each task, alone,~%;;; with no library in scope, at ~:d cells a task. Written by `make public-record`~%;;; on ~d-~2,'0d-~2,'0d: ~a.~%"
              (third (assoc set *public-sets* :test #'string=)) budget year month day (tally lines)))
    (dolist (line lines)
      (format out "~s~%" (loop for key in '(:name :family :verdict :cells :score :held :program)
                               append (list key (getf line key)))))))

(defun names-of (lines) (format nil "~{~(~a~)~^ ~}" (mapcar (lambda (line) (getf line :name)) lines)))

(defun compare-with-record (set lines)
  "Print how LINES differ from the record of SET, task by task. Returns true when the gate
passes: no fewer sound programs than the record has on the same tasks, no more impostors, and no
defect."
  (unless (probe-file (record-path set))
    (format t "  there is no record at ~a: `make public-record` writes one~%" (record-path set))
    (return-from compare-with-record nil))
  (let ((record (make-hash-table :test 'equal)) (pairs '()) (unknown '()))
    (dolist (old (read-forms (record-path set))) (setf (gethash (getf old :name) record) old))
    (dolist (line lines)
      (let ((old (gethash (getf line :name) record)))
        (if old (push (cons old line) pairs) (push line unknown))))
    (setf pairs (nreverse pairs))
    (let* ((before (mapcar #'car pairs))
           (same-verdict (remove-if-not (lambda (pair) (eq (getf (car pair) :verdict) (getf (cdr pair) :verdict)))
                                        pairs))
           (moved (remove-if (lambda (pair) (eq (getf (car pair) :verdict) (getf (cdr pair) :verdict))) pairs))
           (reprogrammed (remove-if (lambda (pair) (equal (getf (car pair) :program) (getf (cdr pair) :program)))
                                    same-verdict))
           (recosted (remove-if (lambda (pair) (or (member pair reprogrammed)
                                                   (= (getf (car pair) :cells) (getf (cdr pair) :cells))))
                                same-verdict))
           (reasons '()))
      (format t "  the record, on the same ~d tasks: ~a~%" (length before) (tally before))
      (when unknown
        (push (format nil "~d tasks are not in the record" (length unknown)) reasons)
        (format t "  not in the record (~d): ~a~%" (length unknown) (names-of unknown)))
      (if (not (or moved reprogrammed recosted unknown))
          (format t "  no difference: every task has the verdict, the program and the cells of the record~%")
          (let ((kinds '()))
            (dolist (pair moved)
              (pushnew (cons (getf (car pair) :verdict) (getf (cdr pair) :verdict)) kinds :test #'equal))
            (format t "  verdicts that moved: ~d~%" (length moved))
            (dolist (kind (sort kinds #'string< :key #'prin1-to-string))
              (let ((these (remove-if-not (lambda (pair) (and (eq (car kind) (getf (car pair) :verdict))
                                                              (eq (cdr kind) (getf (cdr pair) :verdict))))
                                          moved)))
                (format t "    ~(~a -> ~a~) (~d): ~a~%" (car kind) (cdr kind) (length these)
                        (names-of (mapcar #'cdr these)))))
            (format t "  the same verdict with another program: ~d~@[ (~a)~]~%" (length reprogrammed)
                    (and reprogrammed (names-of (mapcar #'cdr reprogrammed))))
            (format t "  the same verdict and program in other cells: ~d~@[, which took ~:d cells in the record and ~:d now~]~%"
                    (length recosted)
                    (and recosted (reduce #'+ recosted :key (lambda (pair) (getf (car pair) :cells))))
                    (and recosted (reduce #'+ recosted :key (lambda (pair) (getf (cdr pair) :cells)))))))
      (flet ((n (kind lines) (count kind lines :key #'verdict-kind)))
        (when (< (n :sound lines) (n :sound before))
          (push (format nil "sound programs fell from ~d to ~d" (n :sound before) (n :sound lines)) reasons))
        (when (> (n :impostor lines) (n :impostor before))
          (push (format nil "impostors rose from ~d to ~d" (n :impostor before) (n :impostor lines)) reasons))
        (when (plusp (count :defect lines :key (lambda (line) (getf line :verdict))))
          (push "a program was accepted that the evaluator does not confirm" reasons)))
      (format t "GATE public ~a: ~:[FAILED: ~{~a~^; ~}~;passed~]~%" set (null reasons) (reverse reasons))
      (null reasons))))

(defun finish-set (set recording shards elapsed-s)
  "Gather completed SHARDS for SET, write its run file, print its summary, and compare or record."
  (let* ((budget (number-option "budget" (second (assoc set *public-sets* :test #'string=))))
         (forms (chosen-forms set)))
    (multiple-value-bind (lines actual-shards) (gather-shards set shards)
      (write-run set lines forms)
      (format t "~%~a, ~a: ~d tasks~@[ (each ~:r)~] at ~:d cells~@[, with ~a~]~%  ~a; ~,1f s of search in ~d shards~@[, ~,1f s elapsed~]~%"
              set (third (assoc set *public-sets* :test #'string=)) (length lines)
              (let ((every (number-option "every" 1))) (and (> every 1) every)) budget (option "with")
              (tally lines) (reduce #'+ lines :key (lambda (line) (getf line :seconds))) actual-shards
              elapsed-s)
      (cond ((not recording) (compare-with-record set lines))
            (t (write-record set budget lines)
               (format t "  written to ~a~%" (record-path set))
               t)))))

(defun main ()
  (let* ((words (remove-if (lambda (a) (find #\= a)) (rest sb-ext:*posix-argv*)))
         (recording (member "record" words :test #'string=))
         (sets (or (remove "record" words :test #'string=) (mapcar #'first *public-sets*)))
         (shard (option "shard"))
         (merge (option "merge")))
    (dolist (set sets)
      (unless (assoc set *public-sets* :test #'string=)
        (error "~a is not one of the sets ~{~a~^, ~}" set (mapcar #'first *public-sets*))))
    (cond (shard
           (let ((slash (position #\/ shard)))
             (run-shard (first sets)
                        (number-option "budget" (second (assoc (first sets) *public-sets* :test #'string=)))
                        (parse-integer shard :end slash) (parse-integer shard :start (1+ slash)))))
          ((and recording (some #'option '("with" "every" "budget" "label")))
           (error "A record is of the default search on every task: record takes none of with=, every=, budget= and label="))
          (merge
           ;; Shards were executed externally (e.g. by `make -j` or GNU parallel); gather & score.
           (let* ((n (or (ignore-errors (parse-integer merge)) 0))
                  (passed (mapcar (lambda (set) (finish-set set recording n nil)) sets)))
             (finish-output)
             (sb-ext:exit :code (if (every #'identity passed) 0 1))))
          (t
           ;; Standalone mode: over-shard into 2x JOBS fine-grained balanced shards across all sets.
           (let* ((jobs (max 1 (number-option "jobs" 16)))
                  (counts (loop for set in sets
                                for nforms = (length (chosen-forms set))
                                collect (cons set (max 1 (min nforms (max jobs (ceiling nforms 20)))))))
                  (t0 (get-internal-real-time)))
             (run-pooled-shards counts jobs)
             (let* ((elapsed (seconds-since t0))
                    (passed (loop for (set . n) in counts
                                  collect (finish-set set recording n elapsed))))
               (finish-output)
               (sb-ext:exit :code (if (every #'identity passed) 0 1))))))))

(main)

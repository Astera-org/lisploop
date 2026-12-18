;;; Benchmark & panel for Exact Discrete Physics, Dynamical Invariants & Reversible/Spectral Lattices.
;;;
;;;   python3 -I gates/make-physics-tasks.py gates/results/tasks
;;;   sbcl --noinform --dynamic-space-size 8000 --script gates/physics.lisp [jobs=32] [budget=30000000]
;;;
;;; Evaluates 140 pure-I/O tasks across 9 physical families (elastic-momentum, work-energy-torque,
;;; circuits-gas-optics, symplectic-dynamics, continuity-flux, reversible-ca, spectral-lattice,
;;; coupled-two-field, and dissipative-controls) under up to 6 arms:
;;;   cold-nosym        : *LIBRARY* = '(), *USE-SYMMETRY* = nil
;;;   cold-sym          : *LIBRARY* = '(), *USE-SYMMETRY* = t
;;;   lib-nosym         : *LIBRARY* = gates/physics-lib.sexp (on :library tasks), *USE-SYMMETRY* = nil
;;;   lib-sym           : *LIBRARY* = gates/physics-lib.sexp (on :library tasks), *USE-SYMMETRY* = t
;;;   closed-loop-nosym : Pass 1 solves physics-stage0.sexp cold (*LIBRARY* = '()), promotes sound
;;;                       functions into *LIBRARY*, and runs Pass 2 with *USE-SYMMETRY* = nil
;;;   closed-loop-sym   : Same autonomously synthesized Stage-0 *LIBRARY*, Pass 2 with *USE-SYMMETRY* = t

(defparameter cl-user::*physics-script* *load-truename*)
(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

(defun popt (key &optional default)
  (let ((prefix (concatenate 'string key "=")))
    (dolist (arg (rest sb-ext:*posix-argv*) default)
      (when (and (> (length arg) (length prefix)) (string= prefix arg :end2 (length prefix)))
        (return (subseq arg (length prefix)))))))

(defun pint (key default)
  (let ((v (popt key))) (if v (parse-integer v) default)))

(defun pfile (control &rest args)
  (merge-pathnames (apply #'format nil control args) cl-user::*gates-directory*))

(defun split-csv (s)
  (let ((out '()) (start 0))
    (loop for i from 0 to (length s)
          when (or (= i (length s)) (char= (char s i) #\,))
            do (when (> i start) (push (subseq s start i) out))
               (setf start (1+ i)))
    (nreverse out)))

(defun physics-verdict-kind (v)
  (case v
    ((:sound :impostor :unsolved) v)
    ((:underdetermined :underdetermined-with-a-fit) :undetermined)
    (t :other)))

(defun solve-physics-form (idx form budget lib-names sym-p &key (score-held-out t) (cat-work 0))
  (reset-task-isolation)
  (let* ((use-lib-p (and lib-names (eq :library (getf form :scope))))
         (*library* (if use-lib-p (copy-list lib-names) '()))
         (*use-symmetry* sym-p)
         (before-laws (third (kernel-law-counts *kernel*)))
         (task (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows)))
         (types (mapcar #'term-type (task-params task)))
         (held (when score-held-out
                 (loop for (inputs output) in (getf form :held-out)
                       collect (cons (mapcar #'read-value inputs types)
                                     (read-value output (task-returns task))))))
         (outcome (solve-task task :budget budget))
         (program (outcome-program outcome))
         (score (and score-held-out program
                     (count-if (lambda (r) (cell= (cdr r) (program-value program task r))) held)))
         (verd (and score-held-out (physics-verdict-kind (verdict outcome score (length held)))))
         (by-law (> (third (kernel-law-counts *kernel*)) before-laws)))
    (list :idx idx
          :name (getf form :name)
          :family (getf form :family)
          :scope (getf form :scope)
          :status (outcome-status outcome)
          :verdict verd
          :by-law by-law
          :cells (outcome-work outcome)
          :cat-work cat-work
          :seconds (outcome-seconds outcome)
          :program (and program (term->sexp program))
          :params (getf form :params)
          :returns (getf form :returns))))

(defun run-physics-worker ()
  (let* ((arm (intern (string-upcase (popt "arm")) :keyword))
         (budget (pint "budget" 30000000))
         (limit (pint "limit" 0))
         (lib-file (popt "lib-file"))
         (out-file (popt "out"))
         (shard-str (popt "shard" "0/1"))
         (slash (position #\/ shard-str))
         (s-idx (parse-integer shard-str :end slash))
         (s-cnt (parse-integer shard-str :start (1+ slash)))
         (all-forms (read-forms (pfile "results/tasks/physics.sexp")))
         (forms (if (plusp limit) (subseq all-forms 0 (min limit (length all-forms))) all-forms))
         (sym-p (not (null (member arm '(:cold-sym :lib-sym :closed-loop-sym)))))
         (lib-names (if (and lib-file (plusp (length lib-file)) (probe-file lib-file))
                        (let ((*library* '()))
                          (mapcar #'entry-name (load-library lib-file)))
                        '())))
    (setf *solvers* (integer-solvers))
    (let ((cat-work 0)
          (charged-p nil))
      (when (and (= s-idx 0) sym-p lib-names)
        (let* ((*library* (copy-list lib-names))
               (before-work (scope-reorient-work))
               (cat (scope-sym-catalog)))
          (setf cat-work (- (scope-reorient-work) before-work))
          (format t "[CATALOG ~(~a~)] ops=~d law-solvers=~d dual-charts=~d qsolvers=~d work=~:d~%"
                  arm (length lib-names)
                  (length (sym-catalog-law-solvers cat))
                  (length (sym-catalog-dual-charts cat))
                  (length (sym-catalog-qsolvers cat))
                  cat-work)
          (finish-output)))
      (with-open-file (out out-file :direction :output :if-exists :supersede)
        (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil))
          (loop for form in forms for idx from 0
                when (= s-idx (mod idx s-cnt))
                  do (let ((cw (if charged-p 0 (prog1 cat-work (setf charged-p t)))))
                       (prin1 (solve-physics-form idx form budget lib-names sym-p :cat-work cw) out)
                       (terpri out)
                       (finish-output out))))))))

(defun write-stage0-entries (path entries)
  (with-open-file (out path :direction :output :if-exists :supersede)
    (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil))
      (dolist (e entries)
        (prin1 (list :name (entry-name e) :params (entry-params e) :returns (entry-returns e)
                     :program (entry-program e) :origin (entry-origin e)
                     :work (entry-work e) :note (entry-note e))
               out)
        (terpri out)))))

(defun synthesize-stage0-library (out-lib-path budget)
  "Solve physics-stage0.sexp cold (*LIBRARY* = '()) and promote every given-row-accepted (:SOLVED)
function to OUT-LIB-PATH with ZERO :HELD-OUT / :VERDICT inspection. Returns (VALUES COUNT TOTAL-FORMS TOTAL-CELLS PROGS)."
  (let* ((forms (read-forms (pfile "results/tasks/physics-stage0.sexp")))
         (entries '())
         (tot-cells 0))
    (setf *solvers* (integer-solvers))
    (loop for form in forms for idx from 0
          for res = (solve-physics-form idx form (min budget 25000000) '() t :score-held-out nil)
          do (incf tot-cells (getf res :cells))
             (when (and (eq :solved (getf res :status)) (getf res :program))
               (push (make-entry :name (getf form :name)
                                 :params (getf form :params)
                                 :returns (getf form :returns)
                                 :program (getf res :program)
                                 :origin :found
                                 :work (getf res :cells)
                                 :note "stage0; given-rows accepted")
                     entries)))
    (setf entries (nreverse entries))
    (write-stage0-entries out-lib-path entries)
    (values (length entries) (length forms) tot-cells
            (mapcar (lambda (e) (cons (entry-name e) (entry-program e))) entries))))

(defun run-arm-sharded (arm jobs budget limit lib-file workdir)
  (let* ((script (sb-ext:native-namestring cl-user::*physics-script*))
         (procs
           (loop for i below jobs
                 for part = (format nil "~a/~(~a~)-p~d.sexp" workdir arm i)
                 for log  = (format nil "~a/~(~a~)-p~d.log" workdir arm i)
                 collect (sb-ext:run-program
                          sb-ext:*runtime-pathname*
                          (list "--core" (sb-ext:native-namestring sb-ext:*core-pathname*)
                                "--noinform" "--dynamic-space-size" "4500"
                                "--script" script
                                "worker=1"
                                (format nil "arm=~(~a~)" arm)
                                (format nil "budget=~d" budget)
                                (format nil "limit=~d" limit)
                                (format nil "lib-file=~a" (or lib-file ""))
                                (format nil "shard=~d/~d" i jobs)
                                (format nil "out=~a" part))
                          :wait nil :error :output :if-output-exists :supersede :output log))))
    (mapc #'sb-ext:process-wait procs)
    (loop for pr in procs for i from 0
          unless (eql 0 (sb-ext:process-exit-code pr))
            do (format t "ERROR in arm ~(~a~) shard ~d (code ~a):~%~a~%"
                       arm i (sb-ext:process-exit-code pr)
                       (with-open-file (in (format nil "~a/~(~a~)-p~d.log" workdir arm i))
                         (let ((s (make-string (file-length in)))) (read-sequence s in) s)))
               (sb-ext:exit :code 2))
    (let ((log0 (format nil "~a/~(~a~)-p0.log" workdir arm)))
      (when (probe-file log0)
        (with-open-file (in log0)
          (loop for ln = (read-line in nil nil) while ln
                when (and (>= (length ln) 8) (string= "[CATALOG" ln :end2 8))
                  do (format t "~a~%" ln)))))
    (let ((rows (loop for i below jobs
                      append (read-forms (format nil "~a/~(~a~)-p~d.sexp" workdir arm i)))))
      (sort rows #'< :key (lambda (r) (getf r :idx))))))

(defun print-physics-summary (arms-rows stage0-cells)
  (let* ((first-rows (cdr (first arms-rows)))
         (families (remove-duplicates (mapcar (lambda (r) (getf r :family)) first-rows))))
    (format t "~%========================================================================================================~%")
    (format t "DISCRETE PHYSICS, DYNAMICAL INVARIANTS & REVERSIBLE/SPECTRAL LATTICE BENCHMARK (~d tasks)~%"
            (length first-rows))
    (format t "========================================================================================================~%")
    (format t "~20a | ~6a | ~4a | ~5a | ~6a | ~6a | ~15a | ~11a | ~9a~%"
            "Arm" "Sound" "Imp" "Undet" "Unsolv" "ByLaw" "Search Cells" "Stage0/Cat" "Speedup")
    (format t "--------------------------------------------------------------------------------------------------------~%")
    (let ((base-cells (max 1 (reduce #'+ first-rows :key (lambda (r) (getf r :cells))))))
      (dolist (pair arms-rows)
        (let* ((arm (car pair)) (rows (cdr pair))
               (snd (count :sound rows :key (lambda (r) (getf r :verdict))))
               (imp (count :impostor rows :key (lambda (r) (getf r :verdict))))
               (und (count :undetermined rows :key (lambda (r) (getf r :verdict))))
               (uns (count :unsolved rows :key (lambda (r) (getf r :verdict))))
               (law (count-if (lambda (r) (and (eq :sound (getf r :verdict)) (getf r :by-law))) rows))
               (scells (reduce #'+ rows :key (lambda (r) (getf r :cells))))
               (cat-cells (reduce #'+ rows :key (lambda (r) (or (getf r :cat-work) 0))))
               (extra (+ (if (member arm '(:closed-loop-nosym :closed-loop-sym)) stage0-cells 0)
                         cat-cells))
               (tot (+ scells extra)))
          (format t "~20a | ~6d | ~4d | ~5d | ~6d | ~6d | ~15:d | ~11:d | ~8,2fx~%"
                  (string-downcase (symbol-name arm)) snd imp und uns law scells extra
                  (/ (float base-cells 1d0) (max 1 tot))))))
    (format t "~%Per-Family Sound Solves (~d tasks):~%" (length first-rows))
    (format t "~24a | ~5a~{ | ~17a~}~%" "Family" "Tasks"
            (mapcar (lambda (p) (string-downcase (symbol-name (car p)))) arms-rows))
    (format t "~a~%" (make-string (+ 34 (* 20 (length arms-rows))) :initial-element #\-))
    (dolist (fam families)
      (let ((n (count fam first-rows :key (lambda (r) (getf r :family)))))
        (format t "~24a | ~5d" (string-downcase (symbol-name fam)) n)
        (dolist (pair arms-rows)
          (let* ((frows (remove fam (cdr pair) :key (lambda (r) (getf r :family)) :test-not #'eq))
                 (snd (count :sound frows :key (lambda (r) (getf r :verdict))))
                 (imp (count :impostor frows :key (lambda (r) (getf r :verdict))))
                 (mc (/ (reduce #'+ frows :key (lambda (r) (getf r :cells))) 1000000d0)))
            (format t " | ~2d/~2d (~5,1fM~@[ i=~d~])" snd n mc (and (plusp imp) imp))))
        (terpri)))))

(if (string= (popt "worker") "1")
    (run-physics-worker)
    (let* ((t0 (get-internal-real-time))
           (jobs (pint "jobs" 16))
           (budget (pint "budget" 30000000))
           (limit (pint "limit" 0))
           (arms-str (popt "arms" "cold-nosym,cold-sym,lib-nosym,lib-sym,closed-loop-nosym,closed-loop-sym"))
           (arms (mapcar (lambda (s) (intern (string-upcase s) :keyword)) (split-csv arms-str)))
           (workdir (namestring (pfile "results/phys-work-~d" (sb-unix:unix-getpid))))
           (phys-lib (namestring (pfile "physics-lib.sexp")))
           (s0-lib (format nil "~a/stage0-learned.sexp" workdir))
           (s0-cells 0)
           (arms-rows '()))
      (ensure-directories-exist (concatenate 'string workdir "/"))
      (unwind-protect
           (progn
             (when (intersection arms '(:closed-loop-nosym :closed-loop-sym))
               (format t "=== Stage 0: Autonomous Cold Synthesis of Elementary 1D Field Operators (*LIBRARY* = '()) ===~%")
               (multiple-value-bind (n-ok n-tot cells progs)
                   (synthesize-stage0-library s0-lib budget)
                 (setf s0-cells cells)
                 (format t "Stage-0 solved ~d/~d basis operators cold in ~:d cells:~%" n-ok n-tot cells)
                 (dolist (kv progs)
                   (format t "  ~16a := ~s~%" (string-downcase (symbol-name (car kv))) (cdr kv)))
                 (finish-output)))
             (dolist (arm arms)
               (let* ((lf (cond ((member arm '(:lib-nosym :lib-sym)) phys-lib)
                                ((member arm '(:closed-loop-nosym :closed-loop-sym)) s0-lib)
                                (t "")))
                      (ta (get-internal-real-time))
                      (rows (run-arm-sharded arm jobs budget limit lf workdir)))
                 (format t "[~(~a~)] done in ~,1f s (~d sound, ~d imp, ~:d cells)~%"
                         arm (seconds-since ta)
                         (count :sound rows :key (lambda (r) (getf r :verdict)))
                         (count :impostor rows :key (lambda (r) (getf r :verdict)))
                         (reduce #'+ rows :key (lambda (r) (getf r :cells))))
                 (finish-output)
                 (push (cons arm rows) arms-rows)))
             (print-physics-summary (nreverse arms-rows) s0-cells)
             (format t "~%Total elapsed: ~,1f s~%" (seconds-since t0)))
        (ignore-errors (sb-ext:delete-directory (concatenate 'string workdir "/") :recursive t)))))

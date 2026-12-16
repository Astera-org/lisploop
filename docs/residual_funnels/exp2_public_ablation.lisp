;;; Experiment 2: Parallel Multi-Suite Cold Public Benchmark Ablation (16 Workers)
;;; Evaluates every=4 (370 real external tasks across LF250, DreamCoder, SyGuS, 1D-ARC at full 50M/20M budgets)
;;; across 4 orthogonal arms:
;;;   0. base          : unmodified v2/ (*use-decode* t)
;;;   1. solver-res    : *use-decode* nil + *use-solver-residuals* t (retires 92-pt RESIDUAL-PROPOSALS)
;;;   2. +sub-funnels  : Arm 1 + *use-subspace-funnels* t (sparse TRY fault + IF guard subspace funnels)
;;;   3. +dense-funnels: Arm 2 + *use-dense-funnels* t (staged dense solver-residual subproblems)

(setf *compile-verbose* nil *load-verbose* nil)
(defparameter cl-user::*exp2-script* *load-truename*)
(defparameter cl-user::*rf-dir* (make-pathname :name nil :type nil :defaults *load-truename*))
(defparameter cl-user::*v2-dir* (merge-pathnames "../../v2/" cl-user::*rf-dir*))
(defparameter cl-user::*gates-directory* (merge-pathnames "gates/" cl-user::*v2-dir*))

(handler-bind ((warning #'muffle-warning))
  (load (merge-pathnames "gates/common.lisp" cl-user::*v2-dir*))
  (load (merge-pathnames "gates/ladder.lisp" cl-user::*v2-dir*))
  (load (merge-pathnames "overlay.lisp" cl-user::*rf-dir*)))

(in-package #:lisploop2)

(defun exp-opt (key &optional default)
  (let ((prefix (concatenate 'string key "=")))
    (dolist (a (rest sb-ext:*posix-argv*) default)
      (when (and (> (length a) (length prefix)) (string= prefix a :end2 (length prefix)))
        (return (subseq a (length prefix)))))))

(defun exp-int-opt (key default)
  (let ((v (exp-opt key))) (if v (parse-integer v) default)))

(defparameter *exp2-sets*
  '(("lf250"  50000000)
    ("eclist" 50000000)
    ("sygus"  20000000)
    ("1darc"  20000000)))

(defun configure-exp2-arm (arm)
  (cond
    ((string= arm "base")
     (setf *use-decode* t
           *use-solver-residuals* nil
           *use-subspace-funnels* nil
           *use-dense-funnels* nil))
    ((string= arm "solver-res")
     (setf *use-decode* nil
           *use-solver-residuals* t
           *use-subspace-funnels* nil
           *use-dense-funnels* nil))
    ((string= arm "sub-funnels")
     (setf *use-decode* nil
           *use-solver-residuals* t
           *use-subspace-funnels* t
           *use-dense-funnels* nil))
    ((string= arm "all-funnels")
     (setf *use-decode* nil
           *use-solver-residuals* t
           *use-subspace-funnels* t
           *use-dense-funnels* t))
    (t (error "Unknown arm ~a" arm))))

(defun exp2-tasks-path (set)
  (merge-pathnames (format nil "gates/results/tasks/public/~a.sexp" set) cl-user::*v2-dir*))

(defun exp2-out-path (name)
  (merge-pathnames (format nil "out/~a" name) cl-user::*rf-dir*))

(defun solve-one-public-form (place form budget)
  (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows)))
         (types (mapcar #'term-type (task-params task)))
         (held (loop for (inputs output) in (getf form :held-out)
                     collect (cons (mapcar #'read-value inputs types)
                                   (read-value output (task-returns task)))))
         (outcome (solve-task task :budget budget))
         (program (outcome-program outcome))
         (score (and program
                     (count-if (lambda (row) (cell= (cdr row) (program-value program task row))) held))))
    (list :place place :name (getf form :name) :family (getf form :family)
          :verdict (verdict outcome score (length held))
          :cells (outcome-work outcome)
          :refused (kernel-offers-refused *kernel*)
          :program (and program (princ-to-string program)))))

(defun run-exp2-worker (set arm every budget idx jobs)
  (let ((*library* '()))
    (setf *solvers* (integer-solvers))
    (configure-exp2-arm arm)
    (let ((forms (loop for f in (read-forms (exp2-tasks-path set)) for p from 0
                       when (zerop (mod p every)) collect (cons p f)))
          (part-file (exp2-out-path (format nil "w-~a-~a-~d.sexp" set arm idx))))
      (ensure-directories-exist part-file)
      (with-open-file (out part-file :direction :output :if-exists :supersede)
        (loop for (place . form) in forms for k from 0
              when (= idx (mod k jobs)) do
                (compact-terms)
                (clrhash *problem-funnels*)
                (clrhash *hora-near-misses*)
                (setf (kernel-offers-refused *kernel*) 0)
                (prin1 (solve-one-public-form place form budget) out)
                (terpri out)
                (finish-output out))))))

(defun run-exp2-set-arm (set budget arm every jobs)
  (ensure-directories-exist (exp2-out-path "dummy.txt"))
  (let ((procs (loop for i below jobs
                     collect (sb-ext:run-program
                              sb-ext:*runtime-pathname*
                              (list "--noinform" "--dynamic-space-size" "3500"
                                    "--script" (sb-ext:native-namestring cl-user::*exp2-script*)
                                    (format nil "worker=~d/~d" i jobs)
                                    (format nil "set=~a" set)
                                    (format nil "arm=~a" arm)
                                    (format nil "every=~d" every)
                                    (format nil "budget=~d" budget))
                              :wait nil :error :output :if-output-exists :supersede
                              :output (exp2-out-path (format nil "w-~a-~a-~d.log" set arm i))))))
    (mapc #'sb-ext:process-wait procs)
    (loop for p in procs for i from 0
          unless (zerop (sb-ext:process-exit-code p)) do
            (format t "~&Worker ~d failed on ~a/~a! See log.~%" i set arm)
            (sb-ext:exit :code 2))
    (let ((rows (loop for i below jobs
                      for pf = (exp2-out-path (format nil "w-~a-~a-~d.sexp" set arm i))
                      append (prog1 (read-forms pf)
                               (delete-file pf)
                               (delete-file (exp2-out-path (format nil "w-~a-~a-~d.log" set arm i)))))))
      (sort rows #'< :key (lambda (r) (getf r :place))))))

(defun summarize-arm-vs-base (set arm base-rows arm-rows)
  (let ((sound 0) (imp 0) (undet 0) (unsolved 0) (cells 0) (refused 0)
        (mut-base 0) (mut-arm 0) (mut-n 0) (gained '()) (lost '()))
    (loop for br in base-rows for ar in arm-rows do
      (let ((bv (getf br :verdict)) (av (getf ar :verdict))
            (bc (getf br :cells))   (ac (getf ar :cells)))
        (incf cells ac)
        (incf refused (or (getf ar :refused) 0))
        (case av
          (:sound (incf sound))
          (:impostor (incf imp))
          ((:underdetermined :underdetermined-with-a-fit) (incf undet))
          (t (incf unsolved)))
        (when (and (eq bv :sound) (eq av :sound))
          (incf mut-n) (incf mut-base bc) (incf mut-arm ac))
        (when (and (not (eq bv :sound)) (eq av :sound))
          (push (list (getf ar :name) (getf ar :program)) gained))
        (when (and (eq bv :sound) (not (eq av :sound)))
          (push (list (getf ar :name) av) lost))))
    (format t "~&  ~12a | sound ~3d | imp ~2d | undet ~2d | unsolv ~3d | ~8,2fM c | mut.spd ~5,3fx (n=~3d) | +~d/-~d | ref=~d~%"
            arm sound imp undet unsolved (/ cells 1d6)
            (if (plusp mut-arm) (/ (float mut-base 1d0) mut-arm) 1d0)
            mut-n (length gained) (length lost) refused)
    (when gained
      (format t "    +GAINED: ~{~a~^, ~}~%" (mapcar #'first (reverse gained))))
    (when lost
      (format t "    -LOST  : ~{~a~^, ~}~%" (mapcar (lambda (x) (format nil "~a(~a)" (first x) (second x))) (reverse lost))))
    (finish-output)
    (list :sound sound :imp imp :cells cells :gained (length gained) :lost (length lost)
          :mut-base mut-base :mut-arm mut-arm)))

(let ((wspec (exp-opt "worker")))
  (if wspec
      (let* ((slash (position #\/ wspec))
             (idx (parse-integer (subseq wspec 0 slash)))
             (jobs (parse-integer (subseq wspec (1+ slash)))))
        (run-exp2-worker (exp-opt "set") (exp-opt "arm")
                         (exp-int-opt "every" 4) (exp-int-opt "budget" 50000000) idx jobs))
      (let* ((every (exp-int-opt "every" 4))
             (jobs (exp-int-opt "jobs" 16))
             (arms '("base" "solver-res" "sub-funnels" "all-funnels"))
             (totals (make-hash-table :test 'equal)))
        (format t "~&=== EXP 2: Cold Public Ablation (every=~d, jobs=~d, full 50M/20M budgets) ===~%" every jobs)
        (dolist (sb *exp2-sets*)
          (destructuring-bind (set default-b) sb
            (let* ((budget (exp-int-opt "budget" default-b))
                   (t0 (get-internal-real-time))
                   (base-rows (run-exp2-set-arm set budget "base" every jobs)))
              (format t "~&--- Suite ~a (budget=~:d, tasks=~d) ---~%" (string-upcase set) budget (length base-rows))
              (dolist (arm arms)
                (let* ((rows (if (string= arm "base") base-rows (run-exp2-set-arm set budget arm every jobs)))
                       (st (summarize-arm-vs-base set arm base-rows rows))
                       (cur (gethash arm totals (list 0 0 0 0 0 0 0))))
                  (setf (gethash arm totals)
                        (list (+ (first cur) (getf st :sound))
                              (+ (second cur) (getf st :imp))
                              (+ (third cur) (getf st :cells))
                              (+ (fourth cur) (getf st :gained))
                              (+ (fifth cur) (getf st :lost))
                              (+ (sixth cur) (getf st :mut-base))
                              (+ (seventh cur) (getf st :mut-arm))))))
              (format t "  (~,1f s elapsed for ~a)~%" (seconds-since t0) set))))
        (format t "~&=== GRAND TOTAL ACROSS ALL 4 PUBLIC SUITES (every=~d) ===~%" every)
        (dolist (arm arms)
          (destructuring-bind (snd imp cls gn ls mb ma) (gethash arm totals)
            (format t "  ~12a | sound ~3d | imp ~2d | ~9,2fM cells | mut.spd ~5,3fx | net ~@d (+~d/-~d)~%"
                    arm snd imp (/ cls 1d6) (if (plusp ma) (/ (float mb 1d0) ma) 1d0)
                    (- gn ls) gn ls))))))

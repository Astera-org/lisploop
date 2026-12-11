;;; Parallel sharded Phase 2 benchmark & anti-smuggling suite for Claim (c).
;;; Strictly zero domain terms or task-shaped ASTs in harness (Section 4.1 Rule 1):
;;; loads only the sandboxed v2 kernel and data-only .sexp fixtures, and reports
;;; Total Cells = Learning (vocab + record + probe reorient) + Search (Section 4.1 Rule 5).
;;;
;;; Usage:
;;;   sbcl --noinform --dynamic-space-size 4000 --script phase2_suite.lisp mode=MODE [jobs=8] [shard=I/N] [out=PREFIX]

(defun cl-user::opt (key &optional default)
  (let* ((prefix (concatenate 'string key "="))
         (hit (find-if (lambda (a) (and (> (length a) (length prefix))
                                        (string= prefix a :end2 (length prefix))))
                       (rest sb-ext:*posix-argv*))))
    (if hit (subseq hit (length prefix)) default)))

(defparameter cl-user::*here*
  (make-pathname :name nil :type nil :defaults *load-truename*))
(defparameter cl-user::*v2-dir*
  (merge-pathnames "../../v2/" cl-user::*here*))

(load (merge-pathnames "gates/common.lisp" cl-user::*v2-dir*))
(load (merge-pathnames "gates/ladder.lisp" cl-user::*v2-dir*))
(in-package #:lisploop2)

(defun opt (k &optional d) (cl-user::opt k d))
(defun int-opt (k d) (let ((v (opt k))) (if v (parse-integer v) d)))

(defun p2-path (rel) (merge-pathnames rel cl-user::*here*))
(defun topo-data-path (rel)
  (merge-pathnames (concatenate 'string "../topological_synthesis/data/" rel) cl-user::*here*))
(defun gate-task-file (rel)
  (merge-pathnames rel cl-user::*v2-dir*))

(defun set-phase1-floor ()
  (setf *max-chart-size* 2
        *use-endomaps* nil
        *use-clique-cuts* nil
        *use-dual-charts* nil))

(defun x4-held-forms (names)
  (let ((forms (read-forms (gate-task-file "gates/results/tasks/battery.sexp")))
        (k -1))
    (loop for form in forms
          when (every (lambda (n) (member n names)) (getf form :uses))
            when (oddp (incf k)) collect form)))

(defun symmetry-held-forms ()
  (remove-if-not (lambda (f) (getf f :held))
                 (read-forms (gate-task-file "gates/results/tasks/symmetry.sexp"))))

(defun eval-one-task-form (form lib-names budget &key params rows-key held-key)
  (let* ((p-spec (or params (getf form :params)))
         (g-rows (getf form (or rows-key :rows)))
         (h-rows (getf form (or held-key :held-out)))
         (task (read-task (getf form :name) p-spec (getf form :returns) g-rows))
         (types (mapcar #'term-type (task-params task)))
         (held (loop for (ins out-v) in h-rows
                     collect (cons (mapcar #'read-value ins types)
                                   (read-value out-v (task-returns task)))))
         (*library* (copy-list lib-names)))
    (compact-terms)
    (let* ((outcome (solve-task task :budget budget))
           (prog (outcome-program outcome))
           (score (and prog (count-if (lambda (r) (cell= (cdr r) (program-value prog task r :fuel 1000000)))
                                      held)))
           (v (verdict outcome score (length held)))
           (kind (case v
                   ((:sound :impostor :unsolved) v)
                   ((:underdetermined :underdetermined-with-a-fit) :undetermined)
                   (t :other))))
      (values kind (outcome-work outcome) task outcome prog))))

(defun load-scope-entries (&optional extra-sexp)
  (let ((*library* '()))
    (let ((base (load-library (library-path)))
          (more (and extra-sexp (load-library extra-sexp))))
      (mapcar #'entry-name (append base more)))))

(defun mode-spec (mode)
  "Returns plist (:dataset :arm :extra-lib :budget :use-record :ladder)."
  (cond
    ;; 1. X4 clean 8-row overhead & non-regression check (339 tasks)
    ((string= mode "x4-floor")
     (list :dataset :x4 :arm :floor :budget 50000000 :use-record t))
    ((string= mode "x4-dual-only")
     (list :dataset :x4 :arm :dual-only :budget 50000000 :use-record t))
    ((string= mode "x4-p2")
     (list :dataset :x4 :arm :p2 :budget 50000000 :use-record t))
    ;; 2. Held-out Symmetry panel (227 tasks: recur 8, reflect 9, period 6, blunt 30, ...)
    ((string= mode "sym-floor")
     (list :dataset :symmetry :arm :floor :budget 50000000 :use-record nil))
    ((string= mode "sym-p2")
     (list :dataset :symmetry :arm :p2 :budget 50000000 :use-record nil))
    ;; 3. Factor-zipadd (80 tasks)
    ((string= mode "zipadd-floor")
     (list :dataset :zipadd :arm :floor :budget 50000000 :use-record nil))
    ((string= mode "zipadd-ladder1")
     (list :dataset :zipadd :arm :floor :budget 50000000 :use-record nil :ladder t))
    ((string= mode "zipadd-p2")
     (list :dataset :zipadd :arm :p2 :budget 50000000 :use-record nil))
    ((string= mode "zipadd-ceiling")
     (list :dataset :factor-ceiling :arm :ceiling :budget 25000000 :use-record nil))
    ;; 4. Factor-concat (80 tasks, + concat-op.sexp fixture)
    ((string= mode "concat-floor")
     (list :dataset :concat :arm :floor :extra-lib (p2-path "data/concat-op.sexp") :budget 50000000))
    ((string= mode "concat-ladder1")
     (list :dataset :concat :arm :floor :extra-lib (p2-path "data/concat-op.sexp")
           :budget 50000000 :ladder t))
    ((string= mode "concat-p2")
     (list :dataset :concat :arm :p2 :extra-lib (p2-path "data/concat-op.sexp") :budget 50000000))
    ((string= mode "concat-ceiling")
     (list :dataset :factor-ceiling :arm :ceiling :budget 25000000 :use-record nil))
    ;; 5. Suite C2 make_spectral (40 spectral/diff + 40 controls, + spectral-ops.sexp fixture)
    ((string= mode "spectral-floor")
     (list :dataset :spectral :arm :floor :extra-lib (p2-path "data/spectral-ops.sexp") :budget 15000000))
    ((string= mode "spectral-ladder1")
     (list :dataset :spectral :arm :floor :extra-lib (p2-path "data/spectral-ops.sexp")
           :budget 15000000 :ladder t))
    ((string= mode "spectral-p2")
     (list :dataset :spectral :arm :p2 :extra-lib (p2-path "data/spectral-ops.sexp") :budget 15000000))
    ((string= mode "spectral-ceiling")
     (list :dataset :spectral :arm :spectral-oracle :extra-lib (p2-path "data/spectral-ops.sexp")
           :budget 15000000))
    ;; 6. Suite C4/B2 make_serial (40 serial + 40 diamond)
    ((string= mode "serial-floor")
     (list :dataset :serial :arm :serial-floor :budget 15000000))
    ((string= mode "serial-ladder1")
     (list :dataset :serial :arm :serial-floor :budget 15000000 :ladder t))
    ((string= mode "serial-p2")
     (list :dataset :serial :arm :p2 :budget 15000000))
    ((string= mode "serial-ceiling")
     (list :dataset :serial :arm :serial-oracle :budget 15000000))
    (t (error "Unknown Phase 2 suite mode: ~a" mode))))

(defun dataset-forms (dataset names)
  (ecase dataset
    (:x4 (x4-held-forms names))
    (:symmetry (symmetry-held-forms))
    (:zipadd (read-forms (topo-data-path "factor-zipadd.sexp")))
    (:concat (read-forms (topo-data-path "factor-concat.sexp")))
    (:spectral (read-forms (p2-path "data/spectral.sexp")))
    (:serial (read-forms (p2-path "data/serial.sexp")))
    (:factor-ceiling
     (loop for fa in (read-forms (topo-data-path "factor-a.sexp"))
           for fb in (read-forms (topo-data-path "factor-b.sexp"))
           collect (list :name (getf fa :name) :family 'factored :fa fa :fb fb)))))

(defun configure-arm (arm)
  (ecase arm
    (:floor (set-phase1-floor))
    (:serial-floor (setf *max-chart-size* 2))
    (:dual-only (set-phase1-floor) (setf *use-dual-charts* t))
    (:p2 (setf *max-chart-size* 4 *use-endomaps* t *use-clique-cuts* t *use-dual-charts* t))
    (:ceiling (set-phase1-floor))
    (:spectral-oracle (setf *use-dual-charts* t))
    (:serial-oracle (set-phase1-floor))))

(defun run-shard (mode out-file shard-idx shard-count)
  (let* ((spec (mode-spec mode))
         (dataset (getf spec :dataset))
         (arm (getf spec :arm))
         (budget (getf spec :budget))
         (use-rec (getf spec :use-record))
         (ladder-p (getf spec :ladder))
         (names (load-scope-entries (getf spec :extra-lib)))
         (forms (dataset-forms dataset names)))
    (setf *solvers* (integer-solvers))
    (configure-arm arm)
    (let* ((oracle-charts (and (eq arm :spectral-oracle)
                               (let ((*library* (copy-list names))) (scope-dual-charts))))
           (*vocabulary* (and use-rec (build-vocabulary names)))
           (*record* (and use-rec (make-record)))
           (live-names (copy-list names)))
      (when (eq arm :spectral-oracle)
        (clrhash *kernel-reorient-cache*))
      (with-open-file (out out-file :direction :output :if-exists :supersede)
        (loop for form in forms for idx from 0
              when (= shard-idx (mod idx shard-count))
                do (let ((fam (or (getf form :family) dataset)))
                     (cond
                       ;; Factored ceiling: task solved iff both independent subterms A(xs) and B(ys) are sound
                       ((eq dataset :factor-ceiling)
                        (multiple-value-bind (ka wa) (eval-one-task-form (getf form :fa) live-names budget)
                          (multiple-value-bind (kb wb) (eval-one-task-form (getf form :fb) live-names budget)
                            (let ((verdict (cond ((and (eq ka :sound) (eq kb :sound)) :sound)
                                                 ((or (eq ka :impostor) (eq kb :impostor)) :impostor)
                                                 ((or (eq ka :undetermined) (eq kb :undetermined)) :undetermined)
                                                 (t :unsolved))))
                              (prin1 (list :idx idx :name (getf form :name) :family fam
                                           :verdict verdict :search-cells (+ wa wb))
                                     out)
                              (terpri out)))))
                       ;; Serial oracle ceiling: true scalar bottleneck Z supplied directly
                       ((eq arm :serial-oracle)
                        (multiple-value-bind (kind work)
                            (eval-one-task-form form '() budget :params '((z :int))
                                                :rows-key :z-rows :held-key :z-held)
                          (prin1 (list :idx idx :name (getf form :name) :family fam
                                       :verdict kind :search-cells work)
                                 out)
                          (terpri out)))
                       ;; Standard / Phase 2 / Spectral oracle / Symmetry task
                       (t
                        (let* ((task-lib (if (eq dataset :symmetry)
                                             (if (eq :library (getf form :scope)) live-names '())
                                             live-names))
                               (ochart (and (eq arm :spectral-oracle) (getf form :oracle-chart)))
                               (*dual-charts* (if (eq arm :spectral-oracle)
                                                  (let ((hit (and ochart
                                                                  (find ochart oracle-charts
                                                                        :key #'dual-chart-phi))))
                                                    (if hit (list hit) '()))
                                                  :auto)))
                          (multiple-value-bind (kind work task outcome prog)
                              (eval-one-task-form form task-lib budget)
                            (when (and ladder-p (eq :solved (outcome-status outcome)) prog)
                              (let ((*library* live-names))
                                (define-from-task task prog)
                                (setf live-names *library*)))
                            (prin1 (list :idx idx :name (getf form :name) :family fam
                                         :verdict kind :search-cells work)
                                   out)
                            (terpri out)))))))
        (when *record* (derivation *record*))
        ;; Ensure static scope reorient work is accounted once on shard 0 (or all on sequential ladder=1)
        (when (and (= shard-idx 0) (not (eq arm :spectral-oracle)) (not (eq arm :serial-oracle))
                   live-names (not (eq dataset :symmetry)))
          (let ((*library* (copy-list live-names)))
            (when *use-clique-cuts* (scope-qsolvers))
            (when *use-dual-charts* (scope-dual-charts))))
        (let ((vocab-c (if (and (= shard-idx 0) *vocabulary*) (vocabulary-cells *vocabulary*) 0))
              (rec-c (if *record* (record-work *record*) 0))
              (reorient-c (if (or (= shard-count 1) (= shard-idx 0)) (scope-reorient-work) 0)))
          (prin1 (list :meta t :vocab-cells vocab-c :record-cells rec-c :reorient-cells reorient-c)
                 out)
          (terpri out))))))

(defun print-subset-line (label subset)
  (when subset
    (let* ((n (length subset))
           (cells (reduce #'+ subset :key (lambda (r) (getf r :search-cells))))
           (mean (round cells (max 1 n))))
      (flet ((cnt (k) (count k subset :key (lambda (r) (getf r :verdict)))))
        (format t "   [~16a] n=~3d | sound=~3d  imp=~2d  undet=~2d  unsolved=~3d | search=~13:d (mean=~9:d/task)~%"
                label n (cnt :sound) (cnt :impostor) (cnt :undetermined) (cnt :unsolved)
                cells mean)))))

(defun run-master (mode jobs out-prefix)
  (let* ((spec (mode-spec mode))
         (dataset (getf spec :dataset))
         (eff-jobs (if (getf spec :ladder) 1 jobs))
         (t0 (get-internal-real-time))
         (script (sb-ext:native-namestring *load-truename*))
         (procs (loop for i below eff-jobs
                      collect (sb-ext:run-program
                               sb-ext:*runtime-pathname*
                               (list "--noinform" "--dynamic-space-size" "4000" "--script" script
                                     (format nil "mode=~a" mode)
                                     (format nil "shard=~d/~d" i eff-jobs)
                                     (format nil "out=~a.part-~d" out-prefix i))
                               :wait nil :output (format nil "~a.log-~d" out-prefix i)
                               :error :output :if-output-exists :supersede))))
    (mapc #'sb-ext:process-wait procs)
    (loop for p in procs for i from 0
          unless (zerop (sb-ext:process-exit-code p))
            do (error "Mode ~a shard ~d failed (exit ~a); see ~a.log-~d"
                      mode i (sb-ext:process-exit-code p) out-prefix i))
    (let ((rows '()) (vocab-cells 0) (record-cells 0) (reorient-cells 0))
      (dotimes (i eff-jobs)
        (let ((part (format nil "~a.part-~d" out-prefix i))
              (logf (format nil "~a.log-~d" out-prefix i)))
          (dolist (item (read-forms part))
            (if (getf item :meta)
                (progn (incf vocab-cells (getf item :vocab-cells))
                       (incf record-cells (getf item :record-cells))
                       (incf reorient-cells (getf item :reorient-cells)))
                (push item rows)))
          (delete-file part)
          (delete-file logf)))
      (setf rows (sort rows #'< :key (lambda (r) (getf r :idx))))
      (let* ((search-cells (reduce #'+ rows :key (lambda (r) (getf r :search-cells))))
             (learn-cells (+ vocab-cells record-cells reorient-cells))
             (total-cells (+ search-cells learn-cells)))
        (flet ((cnt (k) (count k rows :key (lambda (r) (getf r :verdict)))))
          (format t "P2 [~16a] tasks=~3d | sound=~3d  imp=~2d  undet=~2d  unsolved=~3d | search=~13:d  learn=~9:d (reorient=~:d, vocab=~:d, rec=~:d)  TOTAL=~13:d | ~,1fs~%"
                  mode (length rows) (cnt :sound) (cnt :impostor) (cnt :undetermined) (cnt :unsolved)
                  search-cells learn-cells reorient-cells vocab-cells record-cells total-cells
                  (seconds-since t0)))
        (case dataset
          (:symmetry
           (dolist (fam '(recur reflect period blunt peel scale offset affine cancel
                          branch fold scan gather select permute conserve))
             (print-subset-line (string-downcase (symbol-name fam))
                                (remove-if-not (lambda (r) (string-equal (symbol-name fam)
                                                                         (symbol-name (getf r :family))))
                                               rows))))
          (:spectral
           (print-subset-line "spectral-40"
                              (remove-if (lambda (r) (string-equal "CONTROL" (symbol-name (getf r :family))))
                                         rows))
           (print-subset-line "spectral-wht"
                              (remove-if-not (lambda (r) (string-equal "SPECTRAL-WHT" (symbol-name (getf r :family))))
                                             rows))
           (print-subset-line "spectral-diff"
                              (remove-if-not (lambda (r) (string-equal "SPECTRAL-DIFF" (symbol-name (getf r :family))))
                                             rows))
           (print-subset-line "control-40"
                              (remove-if-not (lambda (r) (string-equal "CONTROL" (symbol-name (getf r :family))))
                                             rows)))
          (:serial
           (print-subset-line "serial-40"
                              (remove-if-not (lambda (r) (string-equal "SERIAL" (symbol-name (getf r :family))))
                                             rows))
           (print-subset-line "diamond-40"
                              (remove-if-not (lambda (r) (string-equal "DIAMOND" (symbol-name (getf r :family))))
                                             rows))))))))

(let ((mode (opt "mode"))
      (shard (opt "shard"))
      (jobs (int-opt "jobs" 8))
      (out (opt "out" "/home/tlh24/lisploop/docs/claim_c_phase2/results/p2")))
  (ensure-directories-exist out)
  (if shard
      (let ((slash (position #\/ shard)))
        (run-shard mode out (parse-integer shard :end slash) (parse-integer shard :start (1+ slash))))
      (run-master mode jobs out)))

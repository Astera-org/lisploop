;;; Parallel sharded X4 & unified-ledger benchmark runner for Claim (c) Phase 1.
;;; Zero domain terms in harness (Section 4.1 Rule 1): loads only the sandboxed v2 kernel and
;;; standard pinned gates/library.sexp + battery.sexp fixtures, and reports Total Cells =
;;; Vocabulary/Record Learning + Search under Section 4.1 Rule 5.
;;;
;;; Usage:
;;;   sbcl --noinform --dynamic-space-size 4000 --script x4_suite.lisp mode=MODE [jobs=8] [shard=I/N] [out=FILE]
;;; Modes:
;;;   clean8-p1       8-row X4 held-out (339 tasks), Phase 1 + *RECORD* + *VOCABULARY* unified ledger
;;;   clean8-arm6     8-row X4 held-out (339 tasks), Phase 1 arm 6 (tentative) + unified vocab ledger
;;;   noisy32-floor   32-row 1-cell-noisy X4 held-out, unmodified v2 behavior (*residual-mdl* nil, *strict-conditionals-only* nil)
;;;   noisy32-p1      32-row 1-cell-noisy X4 held-out, Phase 1 defaults
;;;   clean32-p1      32-row clean X4 held-out ceiling, Phase 1 defaults

(defun cl-user::opt (key &optional default)
  (let* ((prefix (concatenate 'string key "="))
         (hit (find-if (lambda (a) (and (> (length a) (length prefix))
                                        (string= prefix a :end2 (length prefix))))
                       (rest sb-ext:*posix-argv*))))
    (if hit (subseq hit (length prefix)) default)))

(defparameter cl-user::*sbx-v2*
  (merge-pathnames "_sandbox/v2/" (make-pathname :name nil :type nil :defaults *load-truename*)))

(load (merge-pathnames "gates/common.lisp" cl-user::*sbx-v2*))
(load (merge-pathnames "gates/ladder.lisp" cl-user::*sbx-v2*))
(in-package #:lisploop2)

(defun opt (k &optional d) (cl-user::opt k d))
(defun int-opt (k d) (let ((v (opt k))) (if v (parse-integer v) d)))

(defun corrupt-output (output)
  (cond ((integerp output) (1+ output))
        ((and (consp output) (integerp (first output))) (cons (1+ (first output)) (rest output)))
        (t output)))

(defun deterministic-noisy-rows (rows k seed)
  (let ((state (sb-ext:seed-random-state seed)) (rows (copy-list rows)) (done 0) (tries 0))
    (loop while (and (< done k) (< tries 1000))
          do (incf tries)
             (let* ((i (random (length rows) state)) (row (nth i rows))
                    (new (corrupt-output (second row))))
               (unless (or (equal new (second row)) (getf (cddr row) :noisy))
                 (setf (nth i rows) (list (first row) new :noisy t))
                 (incf done))))
    (mapcar (lambda (row) (list (first row) (second row))) rows)))

(defun x4-held-forms (names)
  (let ((forms (read-forms (merge-pathnames "gates/results/tasks/battery.sexp" cl-user::*sbx-v2*)))
        (k -1))
    (loop for form in forms
          when (every (lambda (n) (member n names)) (getf form :uses))
            when (oddp (incf k)) collect form)))

(defun configure-mode (mode names)
  (declare (ignore names))
  (cond ((string= mode "clean8-floor")
         (setf *residual-mdl* nil *strict-conditionals-only* nil
               *min-determined-rows* 1 *min-determined-share* 0)
         (values 0 0 nil nil))
        ((string= mode "clean8-p1")
         (values 0 0 t nil))
        ((string= mode "clean8-arm6-floor")
         (setf *defer-mode* :labels
               *residual-mdl* nil *strict-conditionals-only* nil
               *min-determined-rows* 1 *min-determined-share* 0)
         (values 0 0 nil t))
        ((string= mode "clean8-arm6")
         (setf *defer-mode* :labels)
         (values 0 0 t t))
        ((string= mode "noisy32-floor")
         (setf *residual-mdl* nil *strict-conditionals-only* nil
               *min-determined-rows* 1 *min-determined-share* 0)
         (values 24 1 nil nil))
        ((string= mode "noisy32-p1")
         (values 24 1 t nil))
        ((string= mode "clean32-p1")
         (values 24 0 t nil))
        (t (error "Unknown mode ~a" mode))))

(defun run-x4-shard (mode out-file shard-idx shard-count)
  (let* ((entries (let ((*library* '())) (load-library (library-path))))
         (names (mapcar #'entry-name entries))
         (forms (x4-held-forms names)))
    (setf *solvers* (integer-solvers))
    (multiple-value-bind (extra noise use-record use-vocab) (configure-mode mode names)
      (let* ((*vocabulary* (and (or use-vocab use-record) (build-vocabulary names)))
             (*record* (and use-record (make-record)))
             (vocab-cells (if (and (= shard-idx 0) *vocabulary*) (vocabulary-cells *vocabulary*) 0)))
        (with-open-file (out out-file :direction :output :if-exists :supersede)
          (loop for form in forms for idx from 0
                when (= shard-idx (mod idx shard-count))
                  do (let* ((held-all (getf form :held-out))
                            (given (append (getf form :rows) (subseq held-all 0 (min extra (length held-all)))))
                            (held-rest (nthcdr (min extra (length held-all)) held-all))
                            (given (if (plusp noise)
                                       (deterministic-noisy-rows given noise (+ 20261206 idx))
                                       given))
                            (task (read-task (getf form :name) (getf form :params) (getf form :returns) given))
                            (types (mapcar #'term-type (task-params task)))
                            (held (loop for (ins out-v) in held-rest
                                        collect (cons (mapcar #'read-value ins types)
                                                      (read-value out-v (task-returns task)))))
                            (*library* (copy-list names)))
                       (compact-terms)
                       (let* ((outcome (solve-task task :budget 50000000))
                              (prog (outcome-program outcome))
                              (score (and prog (count-if (lambda (r) (cell= (cdr r) (program-value prog task r)))
                                                         held)))
                              (v (verdict outcome score (length held)))
                              (kind (case v
                                      ((:sound :impostor :unsolved) v)
                                      ((:underdetermined :underdetermined-with-a-fit) :undetermined)
                                      (t :other))))
                         (prin1 (list :idx idx :name (getf form :name) :verdict kind
                                      :search-cells (outcome-work outcome))
                                out)
                         (terpri out))))
          (when *record* (derivation *record*))
          (prin1 (list :meta t :vocab-cells vocab-cells
                       :record-cells (if *record* (record-work *record*) 0)
                       :problems-recorded (if *record* (length (record-problems *record*)) 0))
                 out)
          (terpri out))))))

(defun run-x4-master (mode jobs out-prefix)
  (let* ((t0 (get-internal-real-time))
         (script (sb-ext:native-namestring *load-truename*))
         (procs (loop for i below jobs
                      collect (sb-ext:run-program
                               sb-ext:*runtime-pathname*
                               (list "--noinform" "--dynamic-space-size" "4000" "--script" script
                                     (format nil "mode=~a" mode)
                                     (format nil "shard=~d/~d" i jobs)
                                     (format nil "out=~a.part-~d" out-prefix i))
                               :wait nil :output (format nil "~a.log-~d" out-prefix i)
                               :error :output :if-output-exists :supersede))))
    (mapc #'sb-ext:process-wait procs)
    (loop for p in procs for i from 0
          unless (zerop (sb-ext:process-exit-code p))
            do (error "Mode ~a shard ~d failed with exit ~a" mode i (sb-ext:process-exit-code p)))
    (let ((rows '()) (vocab-cells 0) (record-cells 0) (probs 0))
      (dotimes (i jobs)
        (let ((part (format nil "~a.part-~d" out-prefix i))
              (logf (format nil "~a.log-~d" out-prefix i)))
          (dolist (item (read-forms part))
            (if (getf item :meta)
                (progn (incf vocab-cells (getf item :vocab-cells))
                       (incf record-cells (getf item :record-cells))
                       (incf probs (getf item :problems-recorded)))
                (push item rows)))
          (delete-file part)
          (delete-file logf)))
      (let* ((search-cells (reduce #'+ rows :key (lambda (r) (getf r :search-cells))))
             (learning-cells (+ vocab-cells record-cells))
             (total-cells (+ search-cells learning-cells)))
        (flet ((cnt (k) (count k rows :key (lambda (r) (getf r :verdict)))))
          (format t "X4 [~14a] tasks=~d | sound=~3d  imp=~2d  undet=~2d  unsolved=~3d | search=~:d  learn=~:d (vocab=~:d, rec=~:d, probs=~:d)  TOTAL=~:d | ~,1fs~%"
                  mode (length rows) (cnt :sound) (cnt :impostor) (cnt :undetermined) (cnt :unsolved)
                  search-cells learning-cells vocab-cells record-cells probs total-cells
                  (seconds-since t0)))))))

(let ((mode (opt "mode"))
      (shard (opt "shard"))
      (jobs (int-opt "jobs" 8))
      (out (opt "out" "/home/tlh24/lisploop/docs/claim_c_phase1/results/x4")))
  (ensure-directories-exist out)
  (if shard
      (let ((slash (position #\/ shard)))
        (run-x4-shard mode out (parse-integer shard :end slash) (parse-integer shard :start (1+ slash))))
      (run-x4-master mode jobs out)))

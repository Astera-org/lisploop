;;; Measure 1D-ARC determined-index wasted double-confirmations before vs. after Phase 1's
;;; minimum determined-row support guard (>= 3 rows and >= 1/4 share).
;;; Runs sharded across JOBS workers so all 900 tasks complete in ~25s.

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

(defun run-1darc-det-shard (guard-on out-file idx count)
  (let* ((*library* '())
         (*min-determined-rows* (if guard-on 3 1))
         (*min-determined-share* (if guard-on 1/4 0))
         (*strict-conditionals-only* guard-on)
         (forms (read-forms (merge-pathnames "gates/results/tasks/public/1darc.sexp" cl-user::*sbx-v2*)))
         (posed 0) (wasted 0))
    (setf *solvers* (integer-solvers))
    (loop for form in forms for k from 0
          when (= idx (mod k count))
            do (let* ((*record* (make-record))
                      (task (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows)))
                      (out (solve-task task :budget 20000000)))
                 (incf wasted (count-if (lambda (n) (search "rows that determine it and not every row" n))
                                        (outcome-notes out)))
                 (dotimes (r (length (record-problems *record*)))
                   (let ((req (svref (aref (record-problems *record*) r) 2))
                         (con (svref (aref (record-problems *record*) r) 1)))
                     ;; index, determined has construct (= (at ...) wanted) and solved-form requirement (= ?j wanted)
                     (when (and (not (none-p con))
                                (eq :hole (term-kind (first (term-args req))))
                                (eq :app (term-kind (first (term-args con))))
                                (eq 'at (op-name (term-head (first (term-args con))))))
                       (incf posed))))))
    (with-open-file (out out-file :direction :output :if-exists :supersede)
      (prin1 (list :posed posed :wasted wasted) out)
      (terpri out))))

(defun run-1darc-det-master (guard-on jobs prefix)
  (let* ((script (sb-ext:native-namestring *load-truename*))
         (procs (loop for i below jobs
                      collect (sb-ext:run-program
                               sb-ext:*runtime-pathname*
                               (list "--noinform" "--dynamic-space-size" "4000" "--script" script
                                     (format nil "guard=~d" (if guard-on 1 0))
                                     (format nil "shard=~d/~d" i jobs)
                                     (format nil "out=~a.part-~d" prefix i))
                               :wait nil :output (format nil "~a.log-~d" prefix i)
                               :error :output :if-output-exists :supersede))))
    (mapc #'sb-ext:process-wait procs)
    (let ((posed 0) (wasted 0))
      (dotimes (i jobs)
        (let* ((part (format nil "~a.part-~d" prefix i))
               (logf (format nil "~a.log-~d" prefix i))
               (res (first (read-forms part))))
          (incf posed (getf res :posed))
          (incf wasted (getf res :wasted))
          (delete-file part)
          (delete-file logf)))
      (format t "1D-ARC determined-index audit [guard=~a]: posed=~d, failed-on-other-rows (wasted)=~d~%"
              guard-on posed wasted))))

(let ((shard (opt "shard"))
      (guard (= 1 (int-opt "guard" 1)))
      (jobs (int-opt "jobs" 8))
      (out (opt "out" "/home/tlh24/lisploop/docs/claim_c_phase1/results/det1d")))
  (ensure-directories-exist out)
  (if shard
      (let ((slash (position #\/ shard)))
        (run-1darc-det-shard guard out (parse-integer shard :end slash) (parse-integer shard :start (1+ slash))))
      (run-1darc-det-master guard jobs out)))

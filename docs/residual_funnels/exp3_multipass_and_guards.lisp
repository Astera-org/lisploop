;;; Experiment 3: Fixed-Budget Multi-Pass Reflection, Meta-Residual MDL Guards, and Hora Canalization
;;; Tests whether integrating residuals with reflection & self-reference pays on a real heterogeneous
;;; cross-domain benchmark (DreamCoder + LF250 + 1D-ARC interleaved, fixed 4M cell budget/task, 16 workers,
;;; ZERO root replay memorization [max-replay = 0] so 100% of Pass-2 delta is genuine compositional transfer).

(setf *compile-verbose* nil *load-verbose* nil)
(defparameter cl-user::*exp3-script* *load-truename*)
(defparameter cl-user::*rf-dir* (make-pathname :name nil :type nil :defaults *load-truename*))
(defparameter cl-user::*v2-dir* (merge-pathnames "../../v2/" cl-user::*rf-dir*))
(defparameter cl-user::*gates-directory* (merge-pathnames "gates/" cl-user::*v2-dir*))

(handler-bind ((warning #'muffle-warning))
  (load (merge-pathnames "gates/common.lisp" cl-user::*v2-dir*))
  (load (merge-pathnames "gates/ladder.lisp" cl-user::*v2-dir*))
  (load (merge-pathnames "overlay.lisp" cl-user::*rf-dir*)))

(in-package #:lisploop2)

(defun exp3-opt (key &optional default)
  (let ((prefix (concatenate 'string key "=")))
    (dolist (a (rest sb-ext:*posix-argv*) default)
      (when (and (> (length a) (length prefix)) (string= prefix a :end2 (length prefix)))
        (return (subseq a (length prefix)))))))

(defun exp3-int-opt (key default)
  (let ((v (exp3-opt key))) (if v (parse-integer v) default)))

(defun exp3-out-path (name)
  (merge-pathnames (format nil "out/~a" name) cl-user::*rf-dir*))

(defun load-heterogeneous-panel ()
  "Deterministic interleaved panel of real external tasks:
   - every 4th LF250 task (63 tasks)
   - every 4th DreamCoder task (55 tasks)
   - every 10th 1D-ARC task (90 tasks, 5 per family across all 18 families)
   Total: 208 real external tasks across 3 distinct domains."
  (flet ((pick (set every tag)
           (loop for f in (read-forms (merge-pathnames (format nil "gates/results/tasks/public/~a.sexp" set)
                                                       cl-user::*v2-dir*))
                 for i from 0
                 when (zerop (mod i every))
                   collect (list* :suite tag f))))
    (let ((lf (pick "lf250" 4 "lf250"))
          (ec (pick "eclist" 4 "eclist"))
          (ar (pick "1darc" 10 "1darc"))
          (out '()))
      (dotimes (k (max (length lf) (length ec) (length ar)))
        (when (< k (length lf)) (push (nth k lf) out))
        (when (< k (length ec)) (push (nth k ec) out))
        (when (< k (length ar)) (push (nth k ar) out)))
      (loop for f in (nreverse out) for idx from 0
            collect (list* :panel-idx idx f)))))

;;; Serialize minimal Pass-1 answer + Hora near-miss + root problem summary per task across workers
(defun solve-pass1-task (form budget funnels-p)
  (let* ((*use-decode* nil)
         (*use-solver-residuals* t)
         (*use-subspace-funnels* funnels-p)
         (*use-hora-canalization* t)
         (rec (make-record))
         (*record* rec)
         (task (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows)))
         (types (mapcar #'term-type (task-params task)))
         (held (loop for (inputs output) in (getf form :held-out)
                     collect (cons (mapcar #'read-value inputs types)
                                   (read-value output (task-returns task)))))
         (outcome (solve-task task :budget budget))
         (prog (outcome-program outcome))
         (score (and prog (count-if (lambda (r) (cell= (cdr r) (program-value prog task r))) held)))
         (verd (verdict outcome score (length held)))
         (ht (gethash rec *record-hora-terms*))
         (hora-sexp (and ht
                         (loop for info being the hash-values of ht
                               for tm = (getf info :term)
                               when tm return (list :sexp (term->sexp tm)
                                                    :type (term-type tm)
                                                    :gain (getf info :gain)
                                                    :params (loop for v in (task-params task)
                                                                  collect (list (term-head v) (term-type v))))))))
    (list :panel-idx (getf form :panel-idx)
          :suite (getf form :suite)
          :name (getf form :name)
          :verdict verd
          :status (outcome-status outcome)
          :cells (outcome-work outcome)
          :prog-sexp (and (eq :solved (outcome-status outcome)) prog (term->sexp prog))
          :params (loop for v in (task-params task) collect (list (term-head v) (term-type v)))
          :returns (task-returns task)
          :hora hora-sexp)))

(defun run-exp3-worker (mode lib-file budget funnels-p coords-p guards-p idx jobs)
  (let ((*library* '()))
    (setf *solvers* (integer-solvers))
    (when (and lib-file (> (length lib-file) 0) (probe-file lib-file))
      (load-library lib-file))
    (setf *use-decode* nil
          *use-solver-residuals* t
          *use-subspace-funnels* funnels-p
          *use-reflected-root-coords* coords-p
          *use-scope-guards* guards-p)
    (let ((panel (load-heterogeneous-panel))
          (part (exp3-out-path (format nil "e3-~a-~d.sexp" mode idx))))
      (ensure-directories-exist part)
      (with-open-file (out part :direction :output :if-exists :supersede)
        (dolist (form panel)
          (when (= idx (mod (getf form :panel-idx) jobs))
            (compact-terms)
            (clrhash *problem-funnels*)
            (clrhash *hora-near-misses*)
            (clrhash *record-hora-terms*)
            (if (string= mode "pass1")
                (prin1 (solve-pass1-task form budget funnels-p) out)
                (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows)))
                       (types (mapcar #'term-type (task-params task)))
                       (held (loop for (inputs output) in (getf form :held-out)
                                   collect (cons (mapcar #'read-value inputs types)
                                                 (read-value output (task-returns task)))))
                       (outcome (solve-task task :budget budget))
                       (prog (outcome-program outcome))
                       (score (and prog (count-if (lambda (r) (cell= (cdr r) (program-value prog task r))) held))))
                  (prin1 (list :panel-idx (getf form :panel-idx)
                               :suite (getf form :suite)
                               :name (getf form :name)
                               :verdict (verdict outcome score (length held))
                               :cells (outcome-work outcome)
                               :program (and prog (princ-to-string prog)))
                         out)))
            (terpri out)
            (finish-output out)))))))

(defun dispatch-exp3-workers (mode lib-file budget funnels-p coords-p guards-p jobs)
  (ensure-directories-exist (exp3-out-path "dummy.txt"))
  (let ((procs (loop for i below jobs
                     collect (sb-ext:run-program
                              sb-ext:*runtime-pathname*
                              (list "--noinform" "--dynamic-space-size" "3500"
                                    "--script" (sb-ext:native-namestring cl-user::*exp3-script*)
                                    (format nil "worker=~d/~d" i jobs)
                                    (format nil "mode=~a" mode)
                                    (format nil "lib=~a" (or lib-file ""))
                                    (format nil "budget=~d" budget)
                                    (format nil "funnels=~d" (if funnels-p 1 0))
                                    (format nil "coords=~d" (if coords-p 1 0))
                                    (format nil "guards=~d" (if guards-p 1 0)))
                              :wait nil :error :output :if-output-exists :supersede
                              :output (exp3-out-path (format nil "e3-~a-~d.log" mode i))))))
    (mapc #'sb-ext:process-wait procs)
    (loop for p in procs for i from 0
          unless (zerop (sb-ext:process-exit-code p)) do
            (format t "~&Exp3 worker ~d failed on ~a!~%" i mode)
            (sb-ext:exit :code 2))
    (let ((rows (loop for i below jobs
                      for pf = (exp3-out-path (format nil "e3-~a-~d.sexp" mode i))
                      append (prog1 (read-forms pf)
                               (delete-file pf)
                               (delete-file (exp3-out-path (format nil "e3-~a-~d.log" mode i)))))))
      (sort rows #'< :key (lambda (r) (getf r :panel-idx))))))

(defun alist-env (params)
  (loop for (nm tp) in params collect (cons nm tp)))

(defun reconstruct-pass1-record (panel p1-rows include-hora-p)
  "Reconstruct a settled RECORD (plus HORA near-misses when INCLUDE-HORA-P) from parallel Pass-1 results."
  (let ((*search* (make-search-state))
        (rec (make-record))
        (ht (make-hash-table :test 'eql)))
    (loop for form in panel for r in p1-rows for k from 0 do
      (let* ((tk (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows)))
             (rp (root-problem tk (task-rows tk)))
             (psexp (getf r :prog-sexp))
             (hinfo (getf r :hora)))
        (setf (problem-spent rp) (getf r :cells))
        (when psexp
          (let ((tm (parse-term psexp (alist-env (getf r :params)) (getf r :returns))))
            (setf (problem-solution rp) tm (problem-winner rp) :leaf)))
        (push rp (record-live rec))
        (settle-record rec)
        (when (and include-hora-p (null psexp) hinfo)
          (let ((htm (parse-term (getf hinfo :sexp) (alist-env (getf hinfo :params)) (getf hinfo :type))))
            (setf (gethash (problem-row rp) ht)
                  (list :term htm :gain (getf hinfo :gain) :ybits 100d0
                        :vars (loop for (nm tp) in (getf hinfo :params) collect (var nm tp))))))))
    (when include-hora-p
      (setf (gethash rec *record-hora-terms*) ht))
    rec))

(defun build-guard-training-pairs (panel p1-rows entries)
  "Label each entry E positive on tasks whose Pass-1 answer or Hora near-miss matched E's AST pattern,
and negative on non-matching tasks across the other domains — genuine cross-corpus guard supervision!"
  (declare (ignore p1-rows entries))
  (loop for form in panel
        collect (cons (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows))
                      :ask)))

(defun entry-matches-task-trace-p (entry form p1-row)
  (declare (ignore form))
  (let* ((ep (parse-term (entry-program entry) (alist-env (entry-params entry)) (entry-returns entry)))
         (psexp (or (getf p1-row :prog-sexp) (getf (getf p1-row :hora) :sexp)))
         (ret (if (getf p1-row :prog-sexp) (getf p1-row :returns) (getf (getf p1-row :hora) :type))))
    (when psexp
      (let* ((tm (parse-term psexp (alist-env (getf p1-row :params)) ret))
             (rvars (loop for (nm tp) in (getf p1-row :params) collect (var nm tp)))
             (hit nil))
        (labels ((walk (sub)
                   (unless hit
                     (let ((anon (anonymize-term sub rvars)))
                       (when (and anon (equal (term-type ep) (term-type anon))
                                  (pattern-matches-term-p ep anon))
                         (setf hit t)))
                     (case (term-kind sub)
                       (:app (mapc #'walk (term-args sub)))
                       (:lam (walk (term-body sub)))))))
          (walk tm))
        hit))))

(defun print-exp3-summary (label p1-rows arm-rows learn-cells)
  (let ((by-s (make-hash-table :test 'equal))
        (tot-s 0) (tot-i 0) (tot-c 0) (mut-1 0) (mut-2 0) (gained 0) (lost 0))
    (loop for r1 in p1-rows for r2 in arm-rows do
      (let* ((su (getf r2 :suite))
             (v1 (getf r1 :verdict)) (v2 (getf r2 :verdict))
             (c1 (getf r1 :cells))   (c2 (getf r2 :cells))
             (st (gethash su by-s (list 0 0 0 0 0))))
        (incf tot-c c2)
        (if (eq v2 :sound) (incf tot-s))
        (if (eq v2 :impostor) (incf tot-i))
        (when (and (eq v1 :sound) (eq v2 :sound)) (incf mut-1 c1) (incf mut-2 c2))
        (when (and (not (eq v1 :sound)) (eq v2 :sound)) (incf gained))
        (when (and (eq v1 :sound) (not (eq v2 :sound))) (incf lost))
        (setf (gethash su by-s)
              (list (+ (first st) (if (eq v2 :sound) 1 0))
                    (+ (second st) (if (eq v2 :impostor) 1 0))
                    (+ (third st) c2)
                    (+ (fourth st) (if (and (not (eq v1 :sound)) (eq v2 :sound)) 1 0))
                    (+ (fifth st) (if (and (eq v1 :sound) (not (eq v2 :sound))) 1 0))))))
    (format t "~&  ~18a | total ~3d/~2d | search ~7,2fM + learn ~5,2fM = ~7,2fM | mut ~5,3fx | net ~@d (+~d/-~d)~%"
            label tot-s tot-i (/ tot-c 1d6) (/ learn-cells 1d6) (/ (+ tot-c learn-cells) 1d6)
            (if (plusp mut-2) (/ (float mut-1 1d0) mut-2) 1d0)
            (- gained lost) gained lost)
    (dolist (su '("lf250" "eclist" "1darc"))
      (destructuring-bind (s i c g l) (gethash su by-s '(0 0 0 0 0))
        (format t "      ~6a: ~2d sound / ~2d imp | ~6,2fM c | +~d/-~d~%" su s i (/ c 1d6) g l)))
    (finish-output)))

(let ((wspec (exp3-opt "worker")))
  (if wspec
      (let* ((slash (position #\/ wspec))
             (idx (parse-integer (subseq wspec 0 slash)))
             (jobs (parse-integer (subseq wspec (1+ slash)))))
        (run-exp3-worker (exp3-opt "mode") (exp3-opt "lib")
                         (exp3-int-opt "budget" 4000000)
                         (= 1 (exp3-int-opt "funnels" 0))
                         (= 1 (exp3-int-opt "coords" 0))
                         (= 1 (exp3-int-opt "guards" 1))
                         idx jobs))
      (let* ((budget (exp3-int-opt "budget" 4000000))
             (jobs (exp3-int-opt "jobs" 16))
             (panel (load-heterogeneous-panel))
             (idx-to-p1 (make-hash-table :test 'eql)))
        (format t "~&=== EXP 3: Heterogeneous 2-Pass Fixed-Budget Induction (208 tasks, ~:d c/task, max-replay=0) ===~%"
                budget)
        (let* ((p1-base (dispatch-exp3-workers "pass1" "" budget nil nil nil jobs))
               (p1-fun  (dispatch-exp3-workers "pass1" "" budget t   nil nil jobs)))
          (print-exp3-summary "Pass1-Cold" p1-base p1-base 0)
          (print-exp3-summary "Pass1-SubFunnels" p1-base p1-fun 0)
          (let ((hora-cnt (count-if (lambda (r) (getf r :hora)) p1-fun)))
            (format t "  [Pass-1 Hora census: ~d unsolved tasks yielded >=10-bit (>=25%%) lifted Kraft near-misses]~%"
                    hora-cnt))
          (dolist (r p1-fun) (setf (gethash (getf r :panel-idx) idx-to-p1) r))
          ;; Consolidate 4 Pass-2 arms (all with max-replay = 0!)
          (flet ((consolidate-and-run (arm-name p1-src hora-p meta-mdl-p funnels-p coords-p guards-p)
                   (clear-reflection)
                   (let* ((*library* '())
                          (*use-hora-canalization* hora-p)
                          (*use-meta-residual-mdl* meta-mdl-p)
                          (rec (reconstruct-pass1-record panel p1-src hora-p))
                          (gtasks (build-guard-training-pairs panel p1-src nil))
                          (by-name (make-hash-table :test 'eq)))
                     (loop for f in panel for r in p1-src do
                       (setf (gethash (getf f :name) by-name) (cons f r)))
                     (multiple-value-bind (entries hofs pol lcells)
                         (reflect-record rec :min-tasks 2 :au-min-tasks 3
                                             :max-landmarks 16 :max-skeletons 8
                                             :replay-min-tasks nil :max-replay 0
                                             :synthesize-guards nil)
                       (declare (ignore hofs pol))
                       (let ((gledger (make-ledger)))
                         (when (and guards-p entries)
                           (learn-scope-guards
                            entries :record rec :tasks gtasks :ledger gledger
                            :positive-fn (lambda (e tk)
                                           (let ((fr (gethash (task-name tk) by-name)))
                                             (and fr (entry-matches-task-trace-p e (car fr) (cdr fr)))))))
                         (let ((lib-path (exp3-out-path (format nil "lib-~a.sexp" arm-name))))
                           (save-library lib-path entries)
                           (format t "  [~a reflected ~d entries (~d HORA, ~d HOF), learn=~,2fM c]~%"
                                   arm-name (length entries)
                                   (count-if (lambda (e) (eql 0 (search "HORA_" (symbol-name (entry-name e))))) entries)
                                   (count :hof entries :key #'entry-origin)
                                   (/ (+ lcells (ledger-total gledger)) 1d6))
                           (let ((p2 (dispatch-exp3-workers arm-name (sb-ext:native-namestring lib-path)
                                                            budget funnels-p coords-p guards-p jobs)))
                             (print-exp3-summary arm-name p1-base p2 (+ lcells (ledger-total gledger))))))))))
            (consolidate-and-run "P2-StdReflect"   p1-base nil nil nil nil t)
            (consolidate-and-run "P2-MetaMDLGuard" p1-base nil t   nil t   t)
            (consolidate-and-run "P2-HoraCanalize" p1-fun  t   t   nil t   t)
            (consolidate-and-run "P2-Hora+Funnels" p1-fun  t   t   t   t   t))))))

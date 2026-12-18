;;; Stage-5 Heterogeneous Multi-Pass Induction Gate (IRAE.md §5.1, §9 Stage 5)
;;;
;;;   make -C v2 multipass-quick
;;;   make -C v2 multipass
;;;   sbcl --noinform --dynamic-space-size 6000 --script gates/multipass.lisp [quick] [every=K] [budget=B] [jobs=N]
;;;
;;; Evaluates fixed-budget (B = const) multi-pass inductive depth collapse across a single
;;; deterministically interleaved heterogeneous stream spanning 6 domains:
;;;   LF250 + DreamCoder (eclist) + SyGuS + 1D-ARC (Stage-1 + families) + Symmetry + Physics (Stage-0 + tasks).
;;;
;;; Pass 1 (`pass1-cold`) runs strictly cold (*LIBRARY* = '(), *VOCABULARY* = nil) at per-task cap B.
;;; Inter-pass consolidation runs strictly on Pass-1 training-row derivations (zero held-out access):
;;;   1. Store reflection (landmarks, Plotkin anti-unification, 1-hole HOFs) + Stage-0 building blocks,
;;;      deduplicated by principal-type simpNF;
;;;   2. Behavioral RUN-EXPERIMENT + two-part Kraft/Minton :PROBLEMS scope guards;
;;;   3. Relational REORIENT over EXPERIMENT :TRIALS (:INSTANCES 4-rung lattice, solvers, dual charts,
;;;      quotient/prefix solvers, homomorphisms, :OP-FIBER predictors);
;;;   4. Store-MI *VOCABULARY* / Knuth WAKE verb tables.
;;;
;;; Pass 2 runs at the EXACT SAME per-task cap B across three parallel arms:
;;;   - `plain-lib`    : standing control (same *LIBRARY*, guards/wake/memo/symmetry OFF; §5.1 #5)
;;;   - `pass2-struct` : novel structural transfer (*LIBRARY* + guards + :INSTANCES + wake, root :MEMO OFF; §5.1 #2)
;;;   - `pass2-full`   : full persistent kernel (*LIBRARY* + guards + :INSTANCES + wake + :MEMO; §5.1 #4)

(defparameter cl-user::*multipass-script* *load-truename*)
(defvar cl-user::*x7-library-only* t)
(load (merge-pathnames "x7.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(in-package #:lisploop2)

(defun mp-sample (forms every &optional (offset 0))
  (if (<= every 1)
      forms
      (loop for f in forms for i from 0
            when (= (mod offset every) (mod i every)) collect f)))

(defun mp-tag-domain (forms domain &key stage0)
  (mapcar (lambda (f)
            (append (list :mp-domain domain :mp-stage0 stage0) f))
          forms))

(defun mp-interleave-lists (lists)
  (let ((ptrs (copy-list lists))
        (out '()))
    (loop while (some #'identity ptrs) do
      (dotimes (i (length ptrs))
        (when (nth i ptrs)
          (push (pop (nth i ptrs)) out))))
    (nreverse out)))

(defun mp-build-corpus (quick-p every)
  "Construct deterministically interleaved 6-domain task corpus."
  (let* ((ev (if (> every 1) every (if quick-p 15 5)))
         (s1-ev (if quick-p 2 1))
         (lf250 (mp-tag-domain (mp-sample (read-forms (x7-file "results/tasks/public/lf250.sexp")) ev) :lf250))
         (eclist (mp-tag-domain (mp-sample (read-forms (x7-file "results/tasks/public/eclist.sexp")) ev) :eclist))
         (sygus (mp-tag-domain (mp-sample (read-forms (x7-file "results/tasks/public/sygus.sexp")) ev) :sygus))
         (arc-s1 (mp-tag-domain (mp-sample (x7-stage1-boundary-forms) s1-ev) :1darc :stage0 :landmark))
         (arc-main (mp-tag-domain (mp-sample (read-forms (x7-file "results/tasks/public/1darc.sexp"))
                                             (if quick-p (* 2 ev) ev))
                                  :1darc))
         (sym-all (remove-if (lambda (f) (eq :library (getf f :scope)))
                             (read-forms (x7-file "results/tasks/symmetry.sexp"))))
         (sym (mp-tag-domain (mp-sample sym-all ev) :symmetry))
         (phys-s0 (mp-tag-domain (read-forms (x7-file "results/tasks/physics-stage0.sexp"))
                                 :physics :stage0 :found))
         (phys-main (mp-tag-domain (mp-sample (read-forms (x7-file "results/tasks/physics.sexp"))
                                              (max 2 (floor ev 2)))
                                   :physics)))
    (mp-interleave-lists
     (list lf250 eclist sygus (append arc-s1 arc-main) sym (append phys-s0 phys-main)))))

(defun mp-stage0-candidates (forms pass1-rows root-pids)
  "Extract solved Stage-0 curriculum candidates strictly from given-row acceptance (:PROGRAM non-nil,
zero :HELD-OUT or :VERDICT inspection!)."
  (let ((by-idx (make-hash-table :test 'eql))
        (entries '()))
    (dolist (r pass1-rows) (setf (gethash (getf r :idx) by-idx) r))
    (loop for form in forms for idx from 0
          for s0 = (getf form :mp-stage0)
          for row = (and s0 (gethash idx by-idx))
          for prog = (and row (getf row :program))
          when (and prog (eq :found s0)) do
            (let* ((task (read-task (getf form :name) (getf form :params)
                                    (getf form :returns) (getf form :rows)))
                   (env (loop for v in (task-params task) collect (cons (term-head v) (term-type v))))
                   (tm (ignore-errors (parse-term prog env (task-returns task)))))
              (when (and tm (> (term-size tm) 2d0))
                (let ((e (entry-from-task task tm :origin :found :note :reflected))
                      (rpid (nth idx root-pids)))
                  (setf (entry-work e) (and rpid (list rpid))
                        (entry-evidence e) 3d0)
                  (push e entries)))))
    (nreverse entries)))

(defun mp-consolidate-pass1 (forms pass1-rows snap-path)
  "Run inter-pass reflection, Stage-0 promotion, scope-guard synthesis, Relational REORIENT, and
vocabulary construction inside an isolated FRESH-KERNEL, returning total consolidation cells."
  (let* ((*kernel* (fresh-kernel))
         (*library* '())
         (*solvers* (integer-solvers))
         (merged-rec (x7-merge-records (mapcar (lambda (r) (getf r :record)) pass1-rows)
                                       (copy-list forms)))
         (root-pids (sort (loop for k being the hash-keys of (record-roots merged-rec) collect k) #'<))
         (train-memo (loop for r in pass1-rows
                           when (getf r :program)
                             collect (cons (getf r :idx) (getf r :program)))))
    (multiple-value-bind (ref-entries hofs policy ref-cells)
        (reflect-record merged-rec :min-tasks 2 :au-min-tasks 3
                                   :max-landmarks 16 :max-skeletons 12
                                   :synthesize-guards nil :install nil :clear t)
      (declare (ignore hofs))
      (let* ((s0-raw (mp-stage0-candidates forms pass1-rows root-pids))
             (all-raw (append ref-entries
                              (remove-if (lambda (e)
                                           (or (simp-redundant-entry-p e)
                                               (member (entry-name e) ref-entries :key #'entry-name :test #'eq)))
                                         s0-raw)))
             (guard-ledger (make-ledger)))
        (clear-reflection)
        (maphash (lambda (k v) (setf (gethash k (kernel-route-policy *kernel*)) v)) policy)
        (dolist (e all-raw) (define-entry e))
        (learn-scope-guards all-raw :record merged-rec :ledger guard-ledger)
        (let* ((sym-before (scope-reorient-work))
               (cat (let ((*use-symmetry* t)) (scope-sym-catalog)))
               (sym-cells (- (scope-reorient-work) sym-before))
               (voc (build-vocabulary *library*))
               (vcells (vocabulary-cells voc))
               (total-learn (+ ref-cells (ledger-total guard-ledger) sym-cells vcells)))
          (x7-write-snapshot snap-path all-raw policy total-learn train-memo)
          (values total-learn
                  (length all-raw)
                  (count :hof all-raw :key #'entry-origin)
                  (length (sym-catalog-law-solvers cat))
                  (length (sym-catalog-dual-charts cat))
                  (length (sym-catalog-qsolvers cat))
                  vcells))))))

(defun mp-call-with-arm (arm thunk)
  (let* ((*targetless-route-prior* 4)
         (*use-problem-memo* (eq arm :pass2-full))
         (*use-scope-order*  (not (eq arm :plain-lib)))
         (*use-route-policy* (not (eq arm :plain-lib)))
         (*use-hof-routes*   t)
         (*use-scope-guards* (not (eq arm :plain-lib)))
         (*use-wake*         (not (eq arm :plain-lib)))
         (*use-symmetry*     (not (eq arm :plain-lib)))
         (*use-laws*         (if (eq arm :plain-lib) nil :auto))
         (*use-dual-charts*  (if (eq arm :plain-lib) nil :auto))
         (*use-clique-cuts*  (if (eq arm :plain-lib) nil :auto)))
    (funcall thunk)))

(defun mp-worker ()
  (let* ((mode (x7-opt "mp-worker"))
         (quick-p (x7-flag-p "quick"))
         (every (x7-int-opt "every" 1))
         (budget (x7-int-opt "budget" (if quick-p 12000000 20000000)))
         (shard-str (x7-opt "shard" "0/1"))
         (slash (position #\/ shard-str))
         (s-idx (parse-integer shard-str :end slash))
         (s-cnt (parse-integer shard-str :start (1+ slash)))
         (out-path (x7-opt "out"))
         (snap-path (x7-opt "snap"))
         (arm (intern (string-upcase (x7-opt "arm" "pass1-cold")) :keyword))
         (forms (mp-build-corpus quick-p every))
         (*kernel* (fresh-kernel))
         (*library* '())
         (*solvers* (integer-solvers)))
    (cond
      ((string= mode "pass1")
       (let ((*targetless-route-prior* 4)
             (*use-problem-memo* nil)
             (rows '()))
         (loop for form in forms for idx from 0
               when (= s-idx (mod idx s-cnt)) do
                 (compact-terms)
                 (push (append (list :domain (getf form :mp-domain))
                               (x7-solve-one idx form budget :capture-record t))
                       rows))
         (with-open-file (out out-path :direction :output :if-exists :supersede)
           (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil))
             (dolist (r (nreverse rows)) (prin1 r out) (terpri out))))))
      ((string= mode "pass2")
       (multiple-value-bind (learn-cells train-memo loaded) (x7-load-snapshot snap-path)
         (declare (ignore learn-cells loaded))
         (let ((*vocabulary* (and (not (eq arm :plain-lib)) *library* (build-vocabulary *library*))))
           (mp-call-with-arm
            arm
            (lambda ()
              (when *use-symmetry* (scope-sym-catalog))
              (when *use-problem-memo*
                (x7-seed-memo-from-train train-memo forms (make-ledger)))
              (let ((rows '()))
                (loop for form in forms for idx from 0
                      when (= s-idx (mod idx s-cnt)) do
                        (compact-terms)
                        (push (append (list :domain (getf form :mp-domain))
                                      (x7-solve-one idx form budget :capture-record nil))
                              rows))
                (with-open-file (out out-path :direction :output :if-exists :supersede)
                  (let ((*package* (find-package '#:lisploop2)) (*print-pretty* nil))
                    (dolist (r (nreverse rows)) (prin1 r out) (terpri out)))))))))))))

(defun mp-launch-shards (script-args tag njobs workdir)
  (let ((outs '()) (cmds '()))
    (dotimes (i njobs)
      (let ((out (format nil "~a/~a.part-~d.sexp" workdir tag i))
            (log (format nil "~a/~a.log-~d.txt" workdir tag i)))
        (push out outs)
        (push (list (format nil "~a/~d" tag i)
                    (append script-args
                            (list (format nil "shard=~d/~d" i njobs)
                                  (format nil "out=~a" out)))
                    log)
              cmds)))
    (values (nreverse cmds) (nreverse outs))))

(defun mp-summarize (arm rows learn-cells base-map)
  (let ((sum (x7-summarize-arm arm rows learn-cells base-map))
        (gained 0) (lost 0)
        (by-dom (make-hash-table :test 'eq)))
    (dolist (r rows)
      (let* ((b (gethash (getf r :idx) base-map))
             (s-now (eq :sound (getf r :verdict)))
             (s-base (and b (eq :sound (getf b :verdict))))
             (dom (getf r :domain))
             ( cell (or (gethash dom by-dom) (setf (gethash dom by-dom) (list 0 0 0)))))
        (incf (third cell))
        (if s-now (incf (first cell)))
        (if (eq :impostor (getf r :verdict)) (incf (second cell)))
        (if (and s-now (not s-base)) (incf gained))
        (if (and s-base (not s-now)) (incf lost))))
    (append sum (list :gained gained :lost lost :by-domain by-dom))))

(defun mp-run-suite (quick-p every budget jobs workdir)
  (let* ((forms (mp-build-corpus quick-p every))
         (nforms (length forms))
         (njobs (max 1 (min nforms (max jobs (ceiling nforms 10)))))
         (common-args (append (list (format nil "every=~d" every)
                                    (format nil "budget=~d" budget))
                              (and quick-p (list "quick"))))
         (snap-path (format nil "~a/pass1-consolidated.sexp" workdir)))
    (format t "Stage-5 Heterogeneous Multi-Pass Induction Benchmark (IRAE.md §5.1, §9 Stage 5)~%")
    (format t "Tasks: ~d interleaved (6 domains) | Fixed Cap B: ~:d cells/task | Workers: ~d~@[ | QUICK~]~%~%"
            nforms budget jobs quick-p)
    (finish-output)
    ;; 1. Pass 1 Cold
    (multiple-value-bind (p1-cmds p1-outs)
        (mp-launch-shards (cons "mp-worker=pass1" common-args) "pass1" njobs workdir)
      (let ((cl-user::*x7-script* cl-user::*multipass-script*))
        (x7-run-pool p1-cmds jobs))
      (let* ((p1-rows (x7-collect-cold-rows p1-outs "pass1" njobs workdir))
             (base-map (let ((ht (make-hash-table :test 'eql)))
                         (dolist (r p1-rows ht) (setf (gethash (getf r :idx) ht) r)))))
        ;; 2. Inter-pass Consolidation
        (multiple-value-bind (learn-cells n-ent n-hof n-sol n-dc n-qs vcells)
            (mp-consolidate-pass1 forms p1-rows snap-path)
          (format t "Consolidation: ~d entries (~d HOFs), ~d solvers, ~d dual-charts, ~d qsolvers, vocab ~:d c | Total Learn: ~:d cells~%~%"
                  n-ent n-hof n-sol n-dc n-qs vcells learn-cells)
          (finish-output)
          ;; 3. Pass 2 Parallel Arms (plain-lib, pass2-struct, pass2-full)
          (let ((all-p2-cmds '())
                (arm-outs '())
                (arms '(:plain-lib :pass2-struct :pass2-full)))
            (dolist (arm arms)
              (let ((tag (string-downcase (symbol-name arm))))
                (multiple-value-bind (cmds outs)
                    (mp-launch-shards (append (list "mp-worker=pass2"
                                                    (format nil "arm=~a" tag)
                                                    (format nil "snap=~a" snap-path))
                                              common-args)
                                      tag njobs workdir)
                  (push (cons arm outs) arm-outs)
                  (setf all-p2-cmds (nconc all-p2-cmds cmds)))))
            (let ((cl-user::*x7-script* cl-user::*multipass-script*))
              (x7-run-pool all-p2-cmds jobs))
            (let* ((p1-sum (mp-summarize :pass1-cold p1-rows 0 base-map))
                   (p2-sums (loop for arm in arms
                                  for outs = (cdr (assoc arm arm-outs))
                                  for tag = (string-downcase (symbol-name arm))
                                  for rows = (x7-collect-cold-rows outs tag njobs workdir)
                                  for lcells = (if (eq arm :plain-lib) 0 learn-cells)
                                  collect (mp-summarize arm rows lcells base-map))))
              (cons p1-sum p2-sums))))))))

(defun mp-print-table (sums)
  (let* ((p1 (first sums))
         (p1-tot (max 1 (getf p1 :total-cells)))
         (doms '(:lf250 :eclist :sygus :1darc :symmetry :physics)))
    (format t "~14a ~6a ~5a ~9a ~14a ~11a ~14a ~8a ~7a~%"
            "arm" "sound" "imp" "+G/-L" "search cells" "learn cells" "total cells" "vs p1" "mut.spd")
    (dolist (s sums)
      (let* ((tot (getf s :total-cells))
             (pct (* 100d0 (/ (- tot p1-tot) (float p1-tot 1d0)))))
        (format t "~14a ~6d ~5d ~9a ~14:d ~11:d ~14:d ~+7,1f% ~6,2fx~%"
                (string-downcase (symbol-name (getf s :arm)))
                (getf s :sound) (getf s :impostors)
                (format nil "+~d/-~d" (getf s :gained) (getf s :lost))
                (getf s :search-cells) (getf s :learn-cells) tot pct (getf s :mutual-ratio))))
    (format t "~%By domain (sound/imp of N):~%  ~14a~{ ~12a~}~%"
            "arm" (mapcar (lambda (d) (string-downcase (symbol-name d))) doms))
    (dolist (s sums)
      (let ((bd (getf s :by-domain)))
        (format t "  ~14a" (string-downcase (symbol-name (getf s :arm))))
        (dolist (d doms)
          (destructuring-bind (snd imp cnt) (gethash d bd '(0 0 0))
            (format t " ~12a" (format nil "~d/~d(~d)" snd imp cnt))))
        (terpri)))))

(cond
  ((x7-opt "mp-worker") (mp-worker))
  (t
   (let* ((t0 (get-internal-real-time))
          (quick-p (x7-flag-p "quick"))
          (every (x7-int-opt "every" 1))
          (budget (x7-int-opt "budget" (if quick-p 12000000 20000000)))
          (jobs (x7-int-opt "jobs" 16))
          (workdir (namestring (x7-file "results/mp-work-~d" (sb-unix:unix-getpid))))
          (sums nil))
     (ensure-directories-exist (concatenate 'string workdir "/"))
     (unwind-protect
          (setf sums (mp-run-suite quick-p every budget jobs workdir))
       (ignore-errors (sb-ext:delete-directory (concatenate 'string workdir "/") :recursive t)))
     (mp-print-table sums)
     (let* ((p1 (find :pass1-cold sums :key (lambda (s) (getf s :arm))))
            (plain (find :plain-lib sums :key (lambda (s) (getf s :arm))))
            (p2s (find :pass2-struct sums :key (lambda (s) (getf s :arm))))
            (p2f (find :pass2-full sums :key (lambda (s) (getf s :arm))))
            (zero-defects (every (lambda (s) (zerop (getf s :defects))) sums))
            (struct-beats-cold (> (getf p2s :sound) (getf p1 :sound)))
            (struct-beats-plain (>= (getf p2s :sound) (getf plain :sound)))
            (full-beats-cold (> (getf p2f :sound) (getf p1 :sound)))
            (net-ledger (- (getf p1 :total-cells) (getf p2f :total-cells)))
            (passed (and zero-defects struct-beats-cold struct-beats-plain full-beats-cold (plusp net-ledger))))
       (format t "~%GATE MULTIPASS~%")
       (format t "  defects across all arms: ~:[NON-ZERO~;0~]~%" zero-defects)
       (format t "  pass2-struct > pass1-cold sound (~d vs ~d): ~:[no~;yes~]~%"
               (getf p2s :sound) (getf p1 :sound) struct-beats-cold)
       (format t "  pass2-struct >= plain-lib sound (~d vs ~d): ~:[no~;yes~]~%"
               (getf p2s :sound) (getf plain :sound) struct-beats-plain)
       (format t "  pass2-full > pass1-cold sound (~d vs ~d): ~:[no~;yes~]~%"
               (getf p2f :sound) (getf p1 :sound) full-beats-cold)
       (format t "  net total ledger saving (Pass1 - [Pass2Full + Learn]): ~+:d cells~%" net-ledger)
       (format t "  total elapsed: ~,1f s~%" (seconds-since t0))
       (format t "  ~a~%" (if passed "passed" "FAILED"))
       (sb-ext:exit :code (if passed 0 1))))))

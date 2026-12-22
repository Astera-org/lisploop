;;;; CLI trace recorder for v2viz: records .v2trace files from v2's benchmark datasets
;;;; (lf250, eclist, sygus, 1darc, arc2d, physics, symmetry) without modifying v2/.
;;;;
;;;; Usage:
;;;;   sbcl --noinform --script viz/record_traces.lisp [presets | dataset=NAME task=NAME budget=N out=PATH sym=t/nil laws=auto/t/nil]
;;;;
;;;; Examples:
;;;;   sbcl --noinform --script viz/record_traces.lisp presets
;;;;   sbcl --noinform --script viz/record_traces.lisp dataset=lf250 task=c001 budget=5000000
;;;;   sbcl --noinform --script viz/record_traces.lisp dataset=physics task=phys-mom-2body-u2 sym=nil out=viz/traces/phys_nosym.v2trace

(load (merge-pathnames "tap.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))

(in-package #:lisploop2-viz)

(defun cli-opt (key &optional default)
  (let ((prefix (concatenate 'string key "=")))
    (dolist (arg (rest sb-ext:*posix-argv*) default)
      (when (and (> (length arg) (length prefix))
                 (string= prefix arg :end2 (length prefix)))
        (return (subseq arg (length prefix)))))))

(defun parse-switch (val default)
  (cond ((null val) default)
        ((string-equal val "t") t)
        ((string-equal val "true") t)
        ((string-equal val "nil") nil)
        ((string-equal val "false") nil)
        ((string-equal val "auto") :auto)
        (t default)))

(defun record-named-task (dataset task-name out-path &key (budget 5000000) switches)
  (let* ((forms (read-dataset-forms dataset))
         (key (string-downcase task-name))
         (form (or (find key forms
                         :key (lambda (f) (string-downcase (princ-to-string (getf f :name))))
                         :test #'string=)
                   (error "Task ~a not found in dataset ~a (~d forms)" task-name dataset (length forms)))))
    (apply-switch-bindings
     switches
     (lambda ()
       (multiple-value-bind (task held fam mf) (build-task-from-form form dataset)
         (format t "~&[record] ~a/~a (budget=~:d) -> ~a ... " dataset task-name budget out-path)
         (finish-output)
         (multiple-value-bind (out hscore htot)
             (record-task-trace task out-path :budget budget :family fam :made-from mf :held-out held)
           (format t "~(~a~) work=~:d held=~a/~a prog=~a~%"
                   (ll2-call "OUTCOME-STATUS" out)
                   (ll2-call "OUTCOME-WORK" out)
                   hscore htot
                   (term-str (ll2-call "OUTCOME-PROGRAM" out) 96))
           (finish-output)
           out))))))

(defun pick-interesting-task (dataset predicates)
  "Find the first task in DATASET whose name or family matches PREDICATES."
  (let ((forms (read-dataset-forms dataset)))
    (or (find-if (lambda (f)
                   (let ((nm (string-downcase (princ-to-string (getf f :name))))
                         (fam (string-downcase (princ-to-string (or (getf f :family) "")))))
                     (some (lambda (pat) (or (search pat nm) (search pat fam))) predicates)))
                 forms)
        (first forms))))

(defun run-presets ()
  "Record a curated multi-dataset showcase across lf250, eclist, sygus, 1darc, arc2d, and physics."
  (let* ((tdir (merge-pathnames "traces/" *viz-root*))
         (specs
           (list
            ;; 1. Lisp datasets first (user priority)
            (list "lf250"   "c001"               "lf250_c001.v2trace"          4000000 nil)
            (list "lf250"   "c008"               "lf250_c008.v2trace"          6000000 nil)
            (list "eclist"  "ec001"              "eclist_ec001.v2trace"        4000000 nil)
            (list "eclist"  "ec012"              "eclist_ec012.v2trace"        6000000 nil)
            (list "sygus"   (string-downcase (princ-to-string (getf (first (read-dataset-forms "sygus")) :name)))
                            "sygus_0.v2trace"                                  6000000 nil)
            ;; 2. 1D-ARC & 2D-ARC spatial / Hora residual tasks
            (list "1darc"   (string-downcase (princ-to-string
                                              (getf (pick-interesting-task "1darc" '("move-1p" "denoising" "flip")) :name)))
                            "1darc_sample.v2trace"                             8000000 nil)
            (list "arc2d"   (string-downcase (princ-to-string
                                              (getf (pick-interesting-task "arc2d" '("6150a2bd" "3c9b0459" "ed36ccf7" "67a3c6ac" "007bbfb7")) :name)))
                            "arc2d_sample.v2trace"                             6000000 nil)
            ;; 3. Physics conservation law pair (sym vs nosym for Ghost Diff mode!)
            (list "physics" "phys-mom-2body-u2"  "physics_mom_sym.v2trace"     6000000 '((:sym . t) (:laws . :auto)))
            (list "physics" "phys-mom-2body-u2"  "physics_mom_nosym.v2trace"   6000000 '((:sym . nil) (:laws . nil))))))
    (ensure-directories-exist tdir)
    (dolist (spec specs)
      (destructuring-bind (ds nm fname bud sw) spec
        (record-named-task ds nm (namestring (merge-pathnames fname tdir))
                           :budget bud :switches sw)))))

(let ((args (rest sb-ext:*posix-argv*)))
  (cond
    ((or (null args) (member "presets" args :test #'string-equal))
     (run-presets))
    ((member "server" args :test #'string-equal)
     (let ((port (parse-integer (or (cli-opt "port") "7420"))))
       (start-viz-server :port port)))
    (t
     (let* ((ds (or (cli-opt "dataset") "lf250"))
            (nm (or (cli-opt "task")
                    (string-downcase (princ-to-string (getf (first (read-dataset-forms ds)) :name)))))
            (bud (parse-integer (or (cli-opt "budget") "6000000")))
            (out (or (cli-opt "out")
                     (namestring (merge-pathnames (format nil "traces/~a_~a.v2trace" ds nm) *viz-root*))))
            (sw (remove nil
                        (list (when (cli-opt "sym") (cons :sym (parse-switch (cli-opt "sym") t)))
                              (when (cli-opt "laws") (cons :laws (parse-switch (cli-opt "laws") :auto)))
                              (when (cli-opt "endomaps") (cons :endomaps (parse-switch (cli-opt "endomaps") t)))
                              (when (cli-opt "dual") (cons :dual (parse-switch (cli-opt "dual") :auto)))
                              (when (cli-opt "project") (cons :project (parse-switch (cli-opt "project") t)))
                              (when (cli-opt "hora") (cons :hora (parse-switch (cli-opt "hora") t)))))))
       (record-named-task ds nm out :budget bud :switches sw)))))

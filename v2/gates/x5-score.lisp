;;; Frozen X5 controls, plan_v2c §11.2. One independent process per arm.
;;; The runner in x5.py never loads this file or its test rows.
(load (merge-pathnames "common.lisp" *load-truename*))
(load (merge-pathnames "discovery.lisp" *load-truename*))
(load (merge-pathnames "x5-account.lisp" *load-truename*))
(in-package #:lisploop2)

(defun x5-live-names (a)
  ;; Even a control which never installs the archive can report its
  ;; exclusions. Both views are already closed under dependencies.
  (let ((active (append (agenda-active a) (agenda-composed a))))
    (remove-if-not (lambda (nm) (member nm active)) (archive-names a))))

(defun x5-open-arm (a arm omit)
  "Return the permitted dictionary, effective search views and model flags."
  (let* ((full (member arm '(:full :no-words :no-guards :no-theory :no-policy :omit
                             :dense :rebuild :no-conflicts :no-order :no-degree :relations :no-relations
                             :select-inputs :no-requirements :guarded-requirements :open-calls :same-trace :no-calls
                             :required-off :required-reject :required-first :required-all :required-dependent :no-contexts :no-productions)))
         (policy (or (eq arm :policy) (and full (not (eq arm :no-policy)))))
         (general (agenda-active a)) (witness (agenda-composed a))
         (all (x5-live-names a))
         (scope (ecase arm
                  ((:cold :empty :policy) nil)
                  (:general general)
                  (:witness witness)
                  (:omit (assert (member omit all)) (dictionary-minus all omit))
                  (:no-contexts
                   (let ((*library* (remove-if (lambda (n) (eq :context (entry-origin (archive-entry n)))) all)))
                     (active-library)))
                  ((:replay :flat :library :wake :full :no-words :no-guards :no-theory :no-policy
                    :dense :rebuild :no-conflicts :no-order :no-degree :relations :no-relations
                    :select-inputs :no-requirements :guarded-requirements :open-calls :same-trace :no-calls
                    :required-off :required-reject :required-first :required-all :required-dependent :no-productions) all)))
         (views (case arm
                  ((:cold :empty :policy :general :replay :flat) nil)
                  (:witness (make-scope-policy :witnesses witness))
                  (t (deployed-policy a)))))
    ;; Each process owns a fresh copy of every archive definition. Root
    ;; replay can compare a stored call with the target, but cannot use
    ;; the result as an argument, coordinate, HOF or aggregate.
    (when (eq arm :replay)
      (dolist (nm scope) (setf (entry-origin (archive-entry nm)) :replay)))
    (unless policy (load-agenda-policy nil))
    (values scope views policy
            (and full (not (eq arm :no-words))) (and full (not (eq arm :no-guards)))
            (and full (not (eq arm :no-theory))) (and full (not (eq arm :no-productions))))))

(defun x5-control (shop arm omit fn)
  (let* ((a (workshop-state shop)) (v (agenda-vocab a)))
    (multiple-value-bind (scope views policy words guards theory syntax) (x5-open-arm a arm omit)
      (when syntax (setf (scope-policy-productions views) (workshop-productions shop)))
      (let* ((*library* scope) (*scope-policy* views)
             (*refine-witnesses* (not (eq arm :dense)))
             (*use-packed-witnesses* (and *use-packed-witnesses* (not (eq arm :rebuild))))
             (*use-conflict-cuts* (not (eq arm :no-conflicts)))
             ;; Compare using a capability on a frozen model to training
             ;; the model with it. Replay never enters a composite call.
             (*open-calls* (case arm
                             ((:open-calls :required-reject :required-first :required-all :required-dependent) :branch)
                             (:same-trace t)
                             ((:no-calls :replay) nil)
                             (t *open-calls*)))
             (*required-answers* (case arm
                                   (:required-off nil) (:required-reject :reject)
                                   (:required-first :first) (:required-all :all)
                                   (:required-dependent :dependent)
                                   (t *required-answers*)))
             (*refine-requirements* (case arm
                                      (:select-inputs :select)
                                      (:no-requirements nil)
                                      (:guarded-requirements :guarded)
                                      (t *refine-requirements*)))
             (*use-linear-pullbacks* (case arm
                                       ((:no-relations :replay) nil)
                                       (:relations t)
                                       (t *use-linear-pullbacks*)))
             (*use-order-transport* (and *use-order-transport* (not (eq arm :no-order))))
             (*use-degree-transport* (and *use-degree-transport* (not (eq arm :no-degree))))
             (*use-problem-memo* :task) (*use-route-policy* policy) (*use-scope-order* policy)
             (*use-hof-routes* (not (eq arm :replay))) (*use-replay* t)
             (*use-scope-guards* guards) (*use-early-comparison* t)
             (*vocabulary* (cond ((eq arm :wake) (build-vocabulary scope :seed (agenda-seed a)))
                                 ((and words v)
                                  (if (or omit (and (eq arm :no-contexts) (not (equal scope (deployed-names a)))))
                                      (build-vocabulary scope :seed (getf v :seed))
                                      (workshop-vocabulary shop)))))
             (*use-wake* (and *vocabulary* t))
             (*solvers* (and theory (mapcar #'restore-solver (agenda-inverses a))))
             (*law-solvers* *solvers*) (*use-laws* (and *solvers* t))
             (*function-laws* (and theory (mapcar #'restore-equation (agenda-equations a)))))
        (with-orientations ((and theory (agenda-orientations a)))
          (funcall fn))))))

(defun x5-given (path checking limit)
  ;; Strip the task label as well as the test rows at the call boundary.
  (with-open-file (in (supply-path (format nil "x5/~a.sexp" path)))
    (loop for i from 0 while (or (zerop limit) (< i limit))
          for row = (read in nil nil) while row
          for task = (examples-from row)
          for tests = (task-rows (examples-from row checking))
          do (assert (and (= 32 (length (task-rows task))) (= 200 (length tests))))
             (setf (task-name task) i)
          collect (list (getf row :name) task tests))))

(defun x5-test-program (p arm)
  "Reject any program that used an omitted operator, even through a wrapper."
  (when p
    (assert (term-in-scope-p p))
    (let ((ops (intersection *library* (term-operators p))))
      (when (and (eq arm :replay) ops)
        (assert (and (eq :app (term-kind p)) (member (op-name (term-head p)) *library*)
                     (every (lambda (a) (member (term-kind a) '(:var :const))) (term-args p)))))
      ops)))

(defun x5-test-one (s row arm budget)
  (destructuring-bind (name task checks) row
    (let* ((account (make-ledger)) (start (get-internal-run-time)) (allocated (sb-ext:get-bytes-consed))
           (*linear-meter* (list 0 0 0)) (*production-meter* (make-ledger))
           (*demand-meter* (make-ledger)) (*callback-meter* (make-ledger)) (*answer-meter* (make-ledger))
           (time (get-internal-real-time))
           (out (solve-task task :budget budget :account account))
           (seconds (seconds-since time))
           (cpu (/ (- (get-internal-run-time) start) (float internal-time-units-per-second 1d0)))
           (bytes (- (sb-ext:get-bytes-consed) allocated))
           (work (outcome-work out)) (charged (ledger-total account)) (p (outcome-program out))
           (status (outcome-status out)) (ops (x5-test-program p arm))
           (events (outcome-witnesses out))
           (verdict (if (eq status :solved) (x5-assess p task checks account) :miss)))
      (assert (and (<= 0 (first *linear-meter*) work budget) (<= work charged) (not (eq status :unverified))
                   (<= (+ (ledger-count *demand-meter* :paid) (ledger-count *callback-meter* :paid)) work)
                   (<= (ledger-count *answer-meter* :paid) (ledger-count *callback-meter* :paid))
                   (<= (ledger-count *production-meter* :paid) work)
                   (zerop (ledger-count *production-meter* :unverified))
                   (zerop (ledger-count *callback-meter* :unverified))
                   (zerop (ledger-count *demand-meter* :unverified))
                   (not (eq verdict :missing)) (zerop (kernel-offers-refused *kernel*))))
      (apply #'x5-row s name verdict status (outcome-winner out) work (- charged work)
              (ledger-count account :judge) seconds cpu bytes
              (x5-bool (some (lambda (note) (search "plain reserve" note)) (outcome-notes out)))
              (outcome-wake-banks out)
              (length events) (loop for w in events sum (getf w :cells))
              (mapcar (lambda (w) (getf w :rows)) events)
              (first *linear-meter*) (second *linear-meter*) (third *linear-meter*)
              (x5-names ops) (and p (term->sexp p))
              (x5-meter-values (ledger-counts *demand-meter*) (ledger-counts *callback-meter*)
                               (ledger-counts *answer-meter*) (ledger-counts *production-meter*))))))

(defun x5-test (dest diagnostic limit arm budget restore-time restore-work base prep)
  (let ((prepare (seconds-since prep)))
    (with-open-file (s (merge-pathnames "setup.tsv" dest) :direction :output :if-exists :supersede)
      (x5-row s 'restore-seconds 'restore-cells 'prepare-seconds 'vocab-cells 'names 'removed)
      (x5-row s restore-time restore-work prepare
              (if *vocabulary* (vocabulary-cells *vocabulary*) 0)
              (x5-names *library*) (x5-names (set-difference base *library*))))
    (with-open-file (s (merge-pathnames "tasks.tsv" dest) :direction :output :if-exists :supersede)
      (apply #'x5-row s 'task 'verdict 'status 'winner 'search 'verification 'judge 'seconds 'cpu 'allocated
             'reserve 'wake-banks 'witness 'witness-cells 'rows 'observation-cells 'sites 'replays 'used 'program
             (x5-meter-header))
      (dolist (stream (if diagnostic '("validation") '("transfer" "shift")))
        (let ((data (x5-given stream (if diagnostic :judging :held-out) limit)))
          (loop for row in data for i from 0 do
            (when (zerop (mod i 32)) (compact-terms))
            (x5-test-one s row arm budget)
            (finish-output s)))))))

(destructuring-bind (file digest dir arm-name omitted toggles packed cap n probe split relations select calls &optional (required "off"))
    (rest sb-ext:*posix-argv*)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*vocabulary* nil) (*read-eval* nil)
         (*record* nil) (*print-length* nil) (*print-level* nil)
         (*use-order-transport* (equal toggles "1")) (*use-degree-transport* *use-order-transport*)
         (*use-packed-witnesses* (equal packed "1"))
         (*stage-witnesses* (equal split "1"))
         (*use-linear-pullbacks* (equal relations "1"))
         (*open-calls* (and (equal calls "1") :branch))
         (*required-answers* (unless (equal required "off") (intern (string-upcase required) :keyword)))
         (*refine-requirements* (and (equal select "1") :select))
         (arm (intern (string-upcase arm-name) :keyword)) (path (pathname file)) (dest (pathname dir))
         (diagnostic (equal probe "1")) (omit (unless (equal omitted "-") (intern (string-upcase omitted))))
         (t0 (get-internal-real-time)) (a (first (read-forms path))) (shop (make-workshop :state a))
         (restore (make-ledger)))
    (assert (member *required-answers* '(nil :reject :first :all :dependent)))
    (assert (and (= (agenda-version a) 1) (equal digest (agenda-identity a))
                 (eq (eq arm :omit) (not (null omit)))))
    (case arm
      (:cold (assert (zerop (hash-table-count (kernel-library-entries *kernel*)))))
      (:policy (load-agenda-policy (agenda-policy a)))
      (t (restore-workshop shop restore)
         (assert (equal (x5-live-names a) (deployed-names a)))))
    (if (eq arm :info)
        (let ((birth (x5-journal a (merge-pathnames "events.sexp" path) dest)))
          (x5-dictionary a birth dest)
          (unless diagnostic (x5-retention a dest)))
        (let ((prep (get-internal-real-time)) (restore-time (seconds-since t0)))
          (x5-control shop arm omit
                      (lambda ()
                        (x5-test dest diagnostic (parse-integer n) arm (parse-integer cap)
                                 restore-time (ledger-total restore) (x5-live-names a) prep)))))))

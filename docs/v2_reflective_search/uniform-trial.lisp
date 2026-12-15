;;; Reproduce the proposal result in the kernel, then measure full solving.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-data.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)

(defun uniform-names (scope model)
  (remove-if-not (lambda (n) (ground-entry-p (archive-entry n)))
                 (ecase scope
                   (:active (deployed-names model))
                   (:roots (remove-if (lambda (n) (entry-deps (archive-entry n))) (archive-names model))))))

(defun uniform-task (case proposal ledger)
  (let ((tk (validation-task case)))
    (if proposal
        (let* ((*search* (make-search-state :ledger ledger))
               (p (root-problem tk (task-rows tk))) (result (forest-search p *library* ledger 1250000)))
          (values (witness-result-status result) 'proposal (witness-result-program result)
                  (ledger-total ledger) (witness-result-candidates result) (witness-result-classes result)
                  (witness-result-rows result) ledger))
        (let* ((*scope-policy* (make-scope-policy :witnesses *library*))
               (*use-packed-witnesses* t) (*use-problem-memo* :task) (*use-scope-guards* nil)
               (r (solve-task tk :budget 2000000 :account ledger)))
          (assert (and (not (eq (outcome-status r) :unverified))
                       (zerop (kernel-offers-refused *kernel*)) (<= (outcome-work r) 2000000)))
          (values (outcome-status r) (outcome-winner r) (outcome-program r) (outcome-work r)
                  nil nil nil (kernel-last-ledger *kernel*))))))

(defun uniform-case (id panel case proposal arm setup &optional wide)
  (let* ((start (get-internal-run-time)) (bill (make-ledger)) (judge (make-ledger)))
    (multiple-value-bind (status winner tm price candidates classes rows ledger)
        (uniform-task case proposal bill)
      (let* ((us (round (* 1000000 (- (get-internal-run-time) start)) internal-time-units-per-second))
             (tk (validation-task case)))
        (when tm (assert (fits-rows-p tm tk (task-rows tk))))
        (flet ((test (rs)
                 (cond ((or (null rs) (not (member status '(:fit :solved)))) 0)
                       ((check-sample tm tk rs judge) -1) (t 1))))
          (let* ((one (test (validation-checks case))) (two (test wide)))
            (x5-row t panel id arm (length *library*) (ledger-total setup) status winner price
                    (ledger-total bill) (ledger-total judge) us candidates classes rows
                    (ledger-count ledger :index) (ledger-count ledger :specialize) (ledger-count ledger :move)
                    one two (and tm (term->sexp tm)))))))))

(defun uniform-transfer (names element bill)
  (loop for name in names for i from 0
        for label = (intern (format nil "TRANSFER~d" i) '#:lisploop2)
        for entry = (retype-entry name element label bill)
        when entry collect (define-entry entry)))

(defun uniform-carrier (element rows)
  (let ((ty (seq-of element)))
    (read-task 'anonymous (list (list 'x ty)) ty (loop for (xs y) in rows collect (list (list xs) y)))))

(defun uniform-run (scope model mode arm data &optional element)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*solvers* nil) (*record* nil) (*vocabulary* nil)
         (setup (make-ledger)) (proposal (eq mode :proposal)))
    (dolist (e (agenda-entries model)) (define-entry (form-entry e)))
    (let ((names (uniform-names scope model)))
      (setf *library* (if element (uniform-transfer names element setup) names)))
    (let ((*position-table* (when (eq arm :table) (make-position-table *library* setup))))
      (x5-row *error-output* (if element (type-kind element) mode) scope arm (ledger-total setup)
              (if *position-table* (hash-table-count *position-table*) 0) (x5-names *library*))
      (when proposal
        (loop for c across (x5-validation) for i from 0 do
          (uniform-case i 'early c t arm setup)
          (when (zerop (mod i 16)) (compact-terms) (finish-output))))
      (loop for r in data for i from 0 do
        (if element
            (destructuring-bind (kind given ordinary wide) r
              (assert (equal kind element))
              (uniform-case i (type-kind element)
                            (make-validation :task (uniform-carrier kind given)
                                             :checks (task-rows (uniform-carrier kind ordinary)))
                            nil arm setup (task-rows (uniform-carrier kind wide))))
            (uniform-case i 'new (make-validation :task (examples-from r)
                                                  :checks (task-rows (examples-from r :judging)))
                          proposal arm setup))
        (when (zerop (mod i 16)) (compact-terms) (finish-output))))))

(destructuring-bind (state bank method arg path) (rest sb-ext:*posix-argv*)
  (let* ((mode (intern (string-upcase method) :keyword)) (arm (intern (string-upcase arg) :keyword))
         (scope (intern (string-upcase bank) :keyword)) (a (first (read-forms state))) (data (read-forms path)))
    (assert (and (member arm '(:base :table)) (member mode '(:carrier :solve :proposal))))
    (x5-row t 'panel 'id 'arm 'grammar 'setup 'status 'winner 'search 'charged 'judge 'cpu-us
            'candidates 'classes 'rows 'index 'specialize 'move 'ordinary 'wide 'program)
    (if (eq mode :carrier)
        (loop for element in (remove-duplicates (mapcar #'car data) :test #'equal :from-end t) do
          (uniform-run scope a mode arm (remove element data :key #'car :test-not #'equal) element))
        (uniform-run scope a mode arm data))))

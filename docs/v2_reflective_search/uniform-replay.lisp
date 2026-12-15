(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-data.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)

(defun typed-replay (case names i panel arm setup)
  (let* ((ledger (make-ledger)) (tk (validation-task case)) (judge (make-ledger))
         (*search* (make-search-state :ledger ledger)) (p (root-problem tk (task-rows tk)))
         (start (get-internal-run-time))
         (r (forest-search p names ledger 1250000))
         (us (round (* 1000000 (- (get-internal-run-time) start)) internal-time-units-per-second))
         (tm (witness-result-program r)) (score (cond ((not tm) 0)
                  ((check-sample tm tk (validation-checks case) judge) -1) (t 1))))
    (when tm (assert (fits-rows-p tm tk (task-rows tk))))
    (x5-row t panel i arm (length names) (ledger-total setup) (witness-result-status r) 'proposal
            (ledger-total ledger) (ledger-total ledger) (ledger-total judge) us
            (witness-result-candidates r) (witness-result-classes r) (witness-result-rows r)
            (ledger-count ledger :index) (ledger-count ledger :specialize) (ledger-count ledger :move)
            score 0 (and tm (term->sexp tm)))))

;;; Distinguish which definitions the proposal grammar may *call*
;;; from what must be in scope for the implementation of a call.
(destructuring-bind (state bank method arg path) (rest sb-ext:*posix-argv*)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*vocabulary* nil) (*record* nil)
         (model (first (read-forms state))) (arm (intern (string-upcase arg) :keyword))
         (scope (intern (string-upcase bank) :keyword)) (setup (make-ledger)))
    (assert (and (eq scope :active) (equal method "closure")))
    (dolist (e (agenda-entries model)) (define-entry (form-entry e)))
    (setf *library* (deployed-names model))
    (let* ((names (remove-if-not (lambda (n) (ground-entry-p (archive-entry n))) *library*))
           (*position-table* (when (eq arm :table) (make-position-table names setup))))
      (x5-row *error-output* 'closure scope arm (ledger-total setup)
              (if *position-table* (hash-table-count *position-table*) 0) (x5-names names))
      (x5-row t 'panel 'id 'arm 'grammar 'setup 'status 'winner 'search 'charged 'judge 'cpu-us
              'candidates 'classes 'rows 'index 'specialize 'move 'ordinary 'wide 'program)
      (loop for panel in '(early new)
            for cases in (list (x5-validation)
                               (map 'vector (lambda (r) (make-validation :task (examples-from r)
                                      :checks (task-rows (examples-from r :judging)))) (read-forms path))) do
        (loop for c across cases for i from 0 do
          (typed-replay c names i panel arm setup)
          (when (zerop (mod i 16)) (compact-terms) (finish-output)))))))

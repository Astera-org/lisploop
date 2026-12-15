(load (merge-pathnames "natural.lisp" *load-truename*))
(in-package #:lisploop2)

(defun control-carrier (a element ledger seed)
  (let* ((active (archive-scope a :active)) (roots (archive-scope a :roots))
         (pool (install-carrier roots element ledger)) (prng (agenda-prng a (+ 99071 seed))))
    (loop for n in active
          for e = (specialize-element (archive-entry n) element 'cardinality ledger)
          when e collect
            (let* ((eligible (remove-if-not (lambda (x) (equal (entry-returns (archive-entry x))
                                                              (entry-returns e))) pool))
                   (choice (nth (random (length eligible) prng) eligible)))
              (charge ledger :control (1+ (length pool)))
              (setf pool (remove choice pool))
              choice))))

(defun carrier-names (a element mode ledger)
  (case mode
    (:cold nil)
    (:active (archive-scope a :active))
    (:roots (archive-scope a :roots))
    (:lift-active (install-carrier (archive-scope a :active) element ledger))
    (:lift-roots (install-carrier (archive-scope a :roots) element ledger))
    (otherwise (assert (typep mode '(integer 0 7))) (control-carrier a element ledger mode))))

(defun carrier-task (element rows)
  (let ((ty (seq-of element)))
    (read-task 'anonymous (list (list 'x ty)) ty
               (loop for (xs y) in rows collect (list (list xs) y)))))

(defun score-carrier (row id mode setup)
  (destructuring-bind (element given ordinary wide) row
    (let* ((ledger (make-ledger)) (judge (make-ledger))
           (problem (carrier-task element given))
           (start (get-internal-run-time))
           (result (solve-task problem :budget 2000000 :account ledger))
           (usecs (round (* 1000000 (- (get-internal-run-time) start)) internal-time-units-per-second))
           (tm (outcome-program result))
           (status (outcome-status result)))
      (assert (and (not (eq status :unverified)) (zerop (kernel-offers-refused *kernel*))
                   (<= (outcome-work result) 2000000)))
      (flet ((test (rows)
               (cond ((not (eq :solved status)) 0)
                     ((check-sample tm problem (task-rows (carrier-task element rows)) judge) -1)
                     (t 1))))
        (let ((first (test ordinary)) (second (test wide)))
          (x5-row t id (type-kind element) mode (length *library*) (ledger-total setup)
                  status (outcome-winner result) (outcome-work result) (ledger-total ledger)
                  (ledger-total judge) usecs first second (and tm (term->sexp tm))))))))

(defun carrier-run (archive rows mode n)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*solvers* nil) (*record* nil) (*vocabulary* nil)
         (element (caar rows)) (setup (make-ledger)))
    (unless (eq mode :cold)
      (dolist (e (agenda-entries archive)) (define-entry (form-entry e))))
    (setf *library* (carrier-names archive element mode setup))
    (let ((*scope-policy* (and *library* (make-scope-policy :witnesses *library*)))
          (*use-packed-witnesses* t) (*use-problem-memo* :task))
      (x5-row *error-output* (type-kind element) mode (ledger-total setup) (x5-names *library*))
      (loop for row in rows for id from 0 while (< id n) do
        (assert (equal element (car row)))
        (score-carrier row id mode setup)
        (finish-output) (when (zerop (mod id 10)) (compact-terms))))))

(destructuring-bind (state data arm &optional (take "60")) (rest sb-ext:*posix-argv*)
  (let* ((mode (if (digit-char-p (char arm 0)) (parse-integer arm) (intern (string-upcase arm) :keyword)))
         (a (unless (eq mode :cold) (first (read-forms state)))) (all (read-forms data)))
    (assert (= 180 (length all)))
    (x5-row t 'id 'carrier 'mode 'names 'setup 'status 'winner 'search 'charged 'judge 'cpu-us
            'ordinary 'wide 'program)
    (loop for start from 0 below 180 by 60 do
      (carrier-run a (subseq all start (+ start 60)) mode (parse-integer take)))))

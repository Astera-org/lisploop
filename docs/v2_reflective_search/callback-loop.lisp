;;; Small acquisition and use example, following tests/bindings.lisp.
;;; The input symbol V0 is deliberate. The program has its own binders.
(load "gates/common.lisp")
(in-package #:lisploop2)

(defun examples-of-scan ()
  (let* ((rng (sb-ext:seed-random-state 82103))
         (env '((v0 :seq :int))) (v (var 'v0 '(:seq :int)))
         (inputs (loop for i below 22 collect
                   (coerce (loop repeat (+ 2 (mod i 6)) collect (- (random 23 rng) 11)) 'simple-vector))))
    (loop for body in '(x (- 0 x) (+ x 1) (- x 1) (+ s x) (- s x) (- x s) (* x x)
                       (+ x x) (- (length v0) x))
          for id from 0
          for code = (list 'scan 0 (list 'lambda '(s x) (list 'if '(< x 0) body 's)) 'v0)
          for tm = (parse-term code env '(:seq :int))
          for rows = (loop for xs in inputs collect (cons (list xs) (run-term tm (list (cons 'v0 xs)))))
          for task = (make-task :name id :params (list v) :returns '(:seq :int) :rows (subseq rows 0 16))
          collect (accepted-instance :task task :program tm :checks (nthcdr 16 rows)))))

(defun additional-rows ()
  (let ((state (sb-ext:seed-random-state 731821)))
    (loop for i below 200 for n = (random 17 state)
          for xs = (coerce (loop repeat n collect (- (random 43 state) 21)) 'simple-vector)
          for value = 0 collect
            (cons (list xs)
                  (map 'simple-vector (lambda (x) (if (minusp x) (setf value (- n x)) value)) xs)))))

(defun serve-example (task checks mode)
  (let* ((*record* nil) (*refine-requirements* nil)
         (*open-calls* (unless (eq mode :cold) mode)) (*callback-meter* (make-ledger))
         (account (make-ledger)) (judge (make-ledger))
         (out (solve-task task :budget 500000 :account account))
         (tm (outcome-program out)))
    (assert (and (eq :solved (outcome-status out)) (null (check-sample tm task checks judge :judge))
                 (zerop (kernel-offers-refused *kernel*))))
    (format t "service ~a winner ~a search ~d paid ~d call ~d judge ~d program ~s~%"
            mode (outcome-winner out) (outcome-work out) (ledger-total account)
            (ledger-count *callback-meter* :paid) (ledger-total judge) tm)))

(let* ((*kernel* (fresh-kernel)) (*library* nil) (*record* (make-record))
       (*use-problem-memo* :task) (*refine-requirements* :guarded)
       (items (examples-of-scan)) (target (car (last items))) (task (instance-task target))
       (paid (make-ledger)) (judge (make-ledger)))
  (dolist (item (butlast items))
    (let ((out (solve-task (instance-task item) :budget 500000 :account paid)))
      (assert (and (eq :solved (outcome-status out)) (matches-instance-p (outcome-program out) item judge)))
      (format t "fit ~a search ~d ~s~%" (task-name (instance-task item))
              (outcome-work out) (outcome-program out))))
  (assert (= 9 (length (accepted-instances *record*))))
  (format t "acquisition ~d judge ~d~%" (ledger-total paid) (ledger-total judge))
  (multiple-value-bind (dict stats) (learn-callbacks *record* paid)
    (assert (and (= 1 (length dict)) (null *library*)))
    (let* ((entry (abstraction-entry (first dict))) (checks (append (instance-checks target) (additional-rows))))
      (format t "dictionary ~s total ~d definition ~s checks ~d~%"
              stats (ledger-total paid) (entry-program entry) (length checks))
      (let ((*library* nil)) (serve-example task checks :cold))
      (define-entry entry)
      (dolist (mode '(nil t :branch)) (serve-example task checks mode)))))

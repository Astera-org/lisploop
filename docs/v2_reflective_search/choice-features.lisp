;;; Inputs for a problem about two search procedures. The caller keeps
;;; external identifiers. Deriving features never reads a check or oracle.
(in-package #:lisploop2)

(defparameter *choice-names*
  (append (subseq *guard-feature-names* 0 6)
          '(ground_match ground_full function_match open_goal incomplete unused)
          *guard-word-names*))

(defun choice-tasks (typed compose)
  (append
   (loop for set in '("validation" "transfer" "shift") append
     (loop for form in (read-forms (supply-path (format nil "x5/~a.sexp" set)))
           for tk = (examples-from form)
           do (setf (task-name tk) 'goal)
           collect (cons (getf form :name) tk)))
   (loop for path in (list typed compose) for mark in '("typed" "compose") append
     (loop for (id sig . data) in (read-forms path)
           for params = (loop for type in (second sig) for j from 0
                              collect (list (intern (format nil "X~d" j)) type))
           collect (cons (format nil "~a-~5,'0d" mark id)
                         (read-task 'goal params (third sig) (getf data :given)))))))

(defun choice-type (tk)
  (fn-type (mapcar #'term-type (task-params tk)) (task-returns tk)))

(defun matching-ground (sig names ledger)
  ;; Read only declared types of closed ground entries. No guard or
  ;; claim of semantic applicability is inferred by matching a signature.
  (let ((any nil))
    (dolist (n names any)
      (let* ((e (archive-entry n)) (types (mapcar #'second (entry-params e)))
             (in (second sig)))
        (charge ledger :interface (1+ (* (length types) (+ (length types) (length in)))))
        (when (and (ground-entry-p e) (not (entry-deps e)) (equal (third sig) (entry-returns e))
                   (every (lambda (tp) (<= (count tp types :test #'equal) (count tp in :test #'equal))) types))
          (setf any (ash 1 6))
          (when (= (length types) (length in)) (return (ash 3 6))))))))

(defun choice-interface (sig names scope ledger)
  (let ((observed (matching-ground sig names ledger))
        (higher (loop for n in (scope-policy-general scope) do (charge ledger :interface)
                      thereis (hof-entry-spec (archive-entry n)))))
    (logior (or observed 0) (if higher (ash 1 8) 0))))

(defun choice-pull (p ledger)
  ;; This is a bounded feasibility test, not a negative certificate.
  ;; A hit is a consistent subproblem. The subproblem can still be hard.
  (let* ((*witness-ops* (scope-policy-witnesses *scope-policy*))
         (*library* (scope-policy-general *scope-policy*))
         (*use-scope-guards* nil) (*use-route-policy* nil) (*use-scope-order* nil)
         (*search* (make-search-state :ledger ledger :alternates (make-hash-table :test 'eq)))
         (table (make-hash-table :test 'eq)))
    (with-work-limit (ledger 100000 (ash 1 10))
      (multiple-value-bind (front rest) (plan-hof-entries p ledger)
        (loop for (e . moves) in (append front rest) do
          (dolist (move moves)
            (when (pullback-ast-fiber p e ledger (list move) table)
              (return-from choice-pull (ash 1 9)))))
        0))))

(defun choice-profile (task interface names book)
  (let* ((ledger (make-ledger)) (*library* names) (*vocabulary* book)
         (*search* (make-search-state :ledger ledger :alternates (make-hash-table :test 'eq)))
         (p (root-problem task (task-rows task)))
         (bits (problem-signature p ledger))
         (word-work (ledger-total ledger))
         (profile (logior (ldb (byte 6 1) bits) interface (logandc2 bits #xfff)))
         (full (logior profile (choice-pull p ledger))))
    (values full (+ 30 (problem-n p)) word-work (- (ledger-total ledger) word-work))))

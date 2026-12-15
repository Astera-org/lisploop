;;; Diagnostic only. Rival search occurs before independent judging.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-data.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)

(defun counterfactual-probe (answer term rows ledger)
  (loop for env in rows for i from 0 do
    (multiple-value-bind (a x) (run-term answer env)
      (charge ledger :probe (1+ x))
      (multiple-value-bind (b y) (run-term term env)
        (charge ledger :probe (1+ y))
        (when (and (not (status-p a)) (not (status-p b)) (not (cell= a b))) (return i))))))

(defun altered-terms (answer tk how ledger yield)
  (labels ((alternatives (inputs result operator)
             (let ((types (mapcar #'term-type inputs)))
               (dolist (name *library*)
                 (charge ledger :choice)
                 (let ((op (archive-entry name)))
                   (when (and (equal result (entry-returns op))
                              (equal types (mapcar #'second (entry-params op))))
                     (funcall operator (apply #'app name inputs)))))))
           (change (sub)
             (lambda (alt)
               (charge ledger :build (max 1 (ceiling (term-size answer))))
               (funcall yield (substitute-term answer (list (cons sub alt)))))))
    (ecase how
      (:same
       (let ((nodes (collect-subterms answer)))
         (charge ledger :build (hash-table-count nodes))
         (loop for sub being the hash-keys of nodes when (eq (term-kind sub) :app) do
           (alternatives (term-args sub) (term-type sub) (change sub)))))
      (:before
       (dolist (v (task-params tk))
         (when (member v (term-variables answer))
           (alternatives (list v) (term-type v) (change v)))))
      (:after (alternatives (list answer) (term-type answer) yield)))))

(defun counterfactual-alteration (tk answer how)
  (let* ((ledger (make-ledger)) (rows (task-probe-rows tk 200)) (tries 0) (collision 0)
         (status
           (catch 'rival
             (with-work-limit (ledger 1250000 :cutoff)
               (charge ledger :probe (* 200 (length (task-params tk))))
               (altered-terms
                answer tk how ledger
                (lambda (term)
                  (when (and (not (eq term answer))
                             (or (not (eq how :same)) (<= (term-size term) (term-size answer))))
                    (incf tries)
                    (unless (check-sample term tk (task-rows tk) ledger :verify)
                      (incf collision)
                      (let ((hit (counterfactual-probe answer term rows ledger)))
                        (when hit (throw 'rival (list hit (term->sexp term)))))))))
               :complete))))
    (list (cond ((eq status :cutoff) :cutoff) ((eq status :complete) :none) (t :rival))
          (ledger-total ledger) tries collision (and (listp status) status))))

(defun rival-trial (tk checks sample i)
  (let* ((account (make-ledger)) (o (solve-task tk :budget 5000000 :account account))
         (p (and (eq :solved (outcome-status o)) (outcome-program o)))
         (results (loop for kind in '(:same :before :after)
                        append (if p (counterfactual-alteration tk p kind) '(:skip 0 0 0 nil))))
         (l (make-ledger)) (status (x5-assess p tk checks l)))
    (apply #'x5-row t sample i (task-name tk) status (outcome-status o) (outcome-winner o)
           (outcome-work o) (ledger-total account) (ledger-total l) (and p (term->sexp p)) results)))

(destructuring-bind (n support) (rest sb-ext:*posix-argv*)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*vocabulary* nil)
         (*use-packed-witnesses* t) (*joint-dictionary* t) (*use-problem-memo* :task)
         (shop (x5-workshop (parse-integer n) "rivals" 24 24 5000000 1000000 nil))
         (a (workshop-state shop)))
    (let* ((*use-order-transport* (equal support "both")) (*use-degree-transport* *use-order-transport*))
      (loop until (agenda-campaign a) do (assert (discovery-step shop))))
    (let* ((*library* (campaign-scope (agenda-campaign a)))
           (*scope-policy* (make-scope-policy :witnesses *library*))
           (*use-wake* nil) (*use-route-policy* nil) (*use-scope-order* nil)
           (*use-scope-guards* nil) (*solvers* nil) (*law-solvers* nil) (*use-laws* nil)
           (*use-clique-cuts* nil) (*use-dual-charts* nil) (*function-laws* nil))
      (format *error-output* "~s~%" (list :definitions (length *library*) :cells (ledger-total (agenda-ledger a))))
      (x5-row t 'sample 'id 'task 'verdict 'status 'winner 'search 'paid 'judge 'program
              'same 'same-work 'same-tried 'same-agree 'same-rival
              'before 'before-work 'before-tried 'before-agree 'before-rival
              'after 'after-work 'after-tried 'after-agree 'after-rival)
      (loop for case across (workshop-validation shop) for i from 0 do
        (rival-trial (validation-task case) (validation-checks case) :validation i))
      (finish-output)
      (loop for n from (agenda-catalog-size a) for i below 384 for case = (aref (workshop-cases shop) n) do
        (rival-trial (learning-case-task case) (learning-case-checks case) :stream i)
        (when (zerop (mod i 32)) (finish-output) (compact-terms))))))

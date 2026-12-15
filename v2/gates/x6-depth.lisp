;;; Orthogonal transfer experiment invoked from x6.lisp --depth.
;;; SOLVE receives just the examples. JUDGE runs in another process.
(in-package #:lisploop2)
(load (merge-pathnames "x5-account.lisp" *load-truename*))

(defun depth-terms (laws &optional which)
  (remove-duplicates
   (loop for law in laws for pair = (tested-templates law)
         do (assert (= (length pair) 2))
         append (if which (list (nth which pair)) pair))
   :from-end t :test #'equal :key #'term->sexp))

(defun depth-name (term n like)
  (let ((task (make-task :name (intern (format nil "EQN~d" n))
                         :params (term-variables like) :returns (term-type term))))
    (entry-from-task task term :origin :experiment)))

(defun depth-extend (terms &optional (like terms))
  "Measure every definition in the actual preceding grammar."
  (loop with total = 0 for tm in terms for slot in like for n from 0 for e = (depth-name tm n slot)
        do (let ((*names-in-scope* (scope-names)))
             (incf total (definition-bits e tm)))
           (define-entry e)
        finally (format t "Experimental definitions ~d bits ~d~%" (length terms) total)))

(defun depth-options (ref bank used paid)
  (let ((vars (term-variables ref)))
    (loop for c across (bank-all bank) for tm = (cls-term c)
          do (charge paid :selection)
          when (and (equal (term-type ref) (term-type tm))
                    (not (member c used))
                    (subsetp vars (term-variables tm))
                    (some (complement #'status-p) (cls-col c))
                    (notany #'fuel-out-p (cls-col c)))
            collect c)))

(defun depth-sample (terms banks seed nearest)
  "Randomize within each free-variable signature without replacement.
Law membership is measured independently after each draw."
  (let ((state (sb-ext:seed-random-state seed))
        (paid (make-ledger)) (diagnostics (make-ledger)) (used nil))
    (dolist (ref terms)
      (let* ((vars (term-variables ref))
             (pair (find-if (lambda (p) (subsetp vars (mapcar #'car (function-space-leaves (car p))))) banks))
             (frame (car pair)) (choices (depth-options ref (cdr pair) used paid)))
        (assert (and choices (= (length vars) (length (function-space-leaves frame)))))
        (flet ((distance (c) (abs (- (term-size ref) (cls-size c)))))
          (let* ((d (reduce #'min choices :key #'distance))
                 (pool (if nearest (remove d choices :test #'/= :key #'distance) choices))
                 (draw (nth (random (length pool) state) pool)))
            (charge paid :selection (length choices))
            (push draw used)
            (format t "Draw choices ~d pool ~d target ~d size ~d law ~d~%"
                    (length choices) (length pool) (round (term-size ref)) (round (cls-size draw))
                    (x5-bool
                     (some (lambda (tm) (and (equal (term-type tm) (term-type ref))
                                              (subsetp vars (term-variables tm))
                                              (col= (cls-col draw) (frame-column tm frame diagnostics))))
                           terms)))))))
    (format t "Selection ~d diagnostics ~d~%" (ledger-total paid) (ledger-total diagnostics))
    (mapcar #'cls-term (nreverse used))))

(defun depth-offers (terms task)
  ;; All type-correct injections fit. No input type occurs more than twice.
  (loop for tm in terms when (equal (term-type tm) (task-returns task))
        append (loop for binding in (injective-place-bindings (term-variables tm) (task-params task))
                     collect (term->sexp (substitute-free tm binding)))))

(defun depth-policy (general &optional (include-primitives t))
  (make-scope-policy :general general :witnesses *library*
                     :basis (when include-primitives
                              (remove-if-not (lambda (n) (member n *grammar*)) (function-operators)))))

(defun depth-training (data score)
  (let ((given (read-forms data)) (checks (read-forms score)))
    (assert (= (length given) (length checks)))
    (loop for a in given for b in checks for tk = (examples-from a)
          do (assert (= (task-name tk) (getf b :name)))
             (setf (task-name tk) 'anonymous)
          collect (make-validation :task tk :checks (task-rows (examples-from b))))))

(defun depth-select (laws data score dest)
  "In the second experiment, all rows of the first are development data."
  (let ((general *library*) (cases (depth-training data score)) (start (get-internal-run-time)))
    (depth-extend (depth-terms laws 0))
    (let* ((*scope-policy* (depth-policy general)) (*use-packed-witnesses* t)
           (additions (mapcar #'archive-entry (nthcdr (length general) *library*))))
      (multiple-value-bind (kept ledger) (vet-entries-counterfactually additions cases)
        (save-library (merge-pathnames "chosen.sexp" dest) kept)
        (format t "Selection ~s cases ~d ~s CPU ticks ~d per ~d~%"
                (mapcar #'entry-name kept) (length cases) ledger
                (- (get-internal-run-time) start) internal-time-units-per-second)))))

(defun depth-restore (path terms)
  (let ((kept (read-forms path)))
    (loop for tm in terms for n from 0 for entry = (depth-name tm n tm)
          when (equal (entry-form entry) (first kept))
            do (define-entry entry) (pop kept))
    (assert (null kept))))

(defun depth-solve (arm data dest laws banks option)
  (let* ((blank (member arm '(:primitives :raw)))
         (*kernel* (if blank (fresh-kernel) *kernel*))
         (*library* (unless blank *library*))
         (general *library*)
         (*function-laws* (when (eq arm :equations) laws))
         (*use-packed-witnesses* (not (member arm '(:rebuild :dense))))
         (*refine-witnesses* (not (eq arm :dense)))
         (*scope-policy* nil)
         (terms (depth-terms *function-laws*))
         (started (get-internal-run-time)))
    (when (member arm '(:short :long :packedshort :basisshort :dense :rebuild))
      (depth-extend (depth-terms laws (if (eq arm :long) 1 0))))
    (when (eq arm :vetted)
      (depth-restore option (depth-terms laws 0)))
    (when (member arm '(:uniform :nearest :basisuniform :basisnearest))
      (let ((like (depth-terms laws 0)))
        (depth-extend (depth-sample like banks (parse-integer option)
                                    (member arm '(:nearest :basisnearest))) like)))
    (unless (member arm '(:primitives :library :equations :short :long :uniform :nearest))
      (setf *scope-policy* (depth-policy general (not (member arm '(:packed :packedshort))))))
    (save-library (merge-pathnames "entries.sexp" dest) (mapcar #'archive-entry *library*))
    (format t "Setup CPU ticks ~d per ~d~%" (- (get-internal-run-time) started)
            internal-time-units-per-second)
    (with-open-file (out (merge-pathnames "answers.sexp" dest) :direction :output)
      (loop for form in (read-forms data) for id from 0
            for task = (examples-from form) do
        (assert (and (= id (task-name task)) (= (length (task-rows task)) 24)))
        (setf (task-name task) 'anonymous)
        (let* ((ledger (make-ledger)) (*record* (make-record))
               (start (get-internal-run-time))
               (ans (solve-task task :budget 1000000 :account ledger))
               (ticks (- (get-internal-run-time) start))
               (program (outcome-program ans)))
          (assert (<= (outcome-work ans) 1000000))
          (format out "~s~%"
                  (list id (outcome-status ans) (outcome-work ans) (ledger-total ledger)
                        (/ ticks (float internal-time-units-per-second 1d0))
                        (outcome-winner ans) (and program (term->sexp program))
                        (depth-offers terms task))))))))

(defun depth-parse (form task)
  (parse-term form (loop for v in (task-params task) collect (cons (term-head v) (term-type v)))
              (task-returns task)))

(defun depth-judge-one (out decoded train score names)
  (destructuring-bind (id status search total cpu winner code offers) decoded
    (let* ((task (examples-from train)) (test (examples-from score))
           (charge (make-ledger)) (class-cost (make-ledger))
           (solved (eq status :solved))
           (tm (and solved (depth-parse code task)))
           (uses (and tm (intersection (term-operators tm) names)))
           (nested (and uses (loop for arg in (term-args tm)
                                   thereis (intersection (term-operators arg) names))))
           (whole (loop for a in offers for offer = (depth-parse a task)
                        thereis (not (check-sample offer task (append (task-rows task) (task-rows test))
                                                    class-cost :judge))))
           (verdict (cond ((not solved) :miss)
                          ((check-sample tm task (task-rows task) charge :judge)
                           (error "Given rows failed on ~a" id))
                          ((check-sample tm task (task-rows test) charge :judge) :wrong)
                          (t :sound))))
      (assert (and (= id (task-name task) (task-name test))
                   (equal (getf train :params) (getf score :params))
                   (equal (getf train :returns) (getf score :returns))
                   (= 200 (length (task-rows test))) (<= search total)))
      (x5-row out id status verdict search (- total search) total
              (ledger-total charge) (format nil "~,6f" cpu) winner
              (x5-bool whole) (ledger-total class-cost) (x5-names uses) (x5-bool nested) code))))

(defun depth-judge (data dest score)
  (let* ((*kernel* (fresh-kernel)) (*library* nil)
         (entries (load-library (merge-pathnames "entries.sexp" dest)))
         (names (loop for e in entries when (eq :experiment (entry-origin e)) collect (entry-name e)))
         (answers (read-forms (merge-pathnames "answers.sexp" dest)))
         (train (read-forms data)) (test (read-forms score)))
    (assert (= (length answers) (length train) (length test)))
    (with-open-file (out (merge-pathnames "table.tsv" dest) :direction :output)
      (apply #'x5-row out '(id status verdict search verify total judge cpu winner whole
                              classification uses nested code))
      (mapc (lambda (ans tk extra) (depth-judge-one out ans tk extra names)) answers train test))))

(unless cl-user::*x6-load-only*
  (destructuring-bind (mode data dest option &optional extra) (cddr sb-ext:*posix-argv*)
    (cond ((equal mode "judge") (depth-judge data dest option))
          ((equal mode "select")
           (assert (x6-experiment (lambda (laws banks) (declare (ignore banks))
                                    (depth-select laws data option dest)))))
          ((equal mode "solve")
           (let ((arm (intern (string-upcase option) :keyword)))
             (assert (member arm '(:primitives :library :equations :short :long :uniform :nearest
                                   :packed :packedshort :basis :basisshort :raw :rebuild :dense :vetted
                                   :basisuniform :basisnearest)))
             (assert (x6-experiment (lambda (laws banks)
                                      (depth-solve arm data dest laws banks extra))))))
          (t (error "Unknown X6 transfer mode")))))

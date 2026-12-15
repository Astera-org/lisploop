;;; Optional one-question experiment. One script, four distinct processes.
;;; Only LABEL sees the recipe. Only SCORE sees held examples.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-account.lisp")
(load (merge-pathnames "ambiguity.lisp" *load-truename*))
(in-package #:lisploop2)

(defparameter +ask-limit+ 1000000)

(defun ask-solve (task limit)
  (let* ((ledger (make-ledger)) (*record* (make-record))
         (out (solve-task task :budget limit :account ledger)))
    (assert (<= (outcome-work out) limit))
    (values (and (eq (outcome-status out) :solved) (outcome-program out))
            (outcome-work out) (- (ledger-total ledger) (outcome-work out)))))

(defun blind-questions (tasks dest)
  (let* ((ledger (make-ledger)) (pool (varied-closures tasks ledger)))
    (format t "Pool ~s~%" ledger)
    (with-open-file (saved (merge-pathnames "initial.sexp" dest) :direction :output)
      (with-open-file (requests (merge-pathnames "requests.sexp" dest) :direction :output)
        (loop for tk in tasks for id from 0 do
          (assert (= (task-name tk) id))
          (setf (task-name tk) 'anonymous)
          (multiple-value-bind (answer work verify) (ask-solve tk +ask-limit+)
            (let* ((left (- +ask-limit+ work)) (cost (min left (* 16 (length (task-params tk)))))
                   (test (when answer (ambiguity tk answer left +ask-limit+ pool)))
                   (fixed (when (and answer (> left cost)) (explain-row tk (first (challenge-rows tk pool)))))
                   (adapt (second (sixth test))))
              (format saved "~s~%" (list id work verify (and answer (term->sexp answer))
                                         (first test) (or (second test) 0) (if answer cost 0)))
              (format requests "~s~%"
                      (list id (loop for v in (task-params tk) collect (cons (term-head v) (term-type v)))
                            (task-returns tk)
                            (when fixed (list (- left cost) fixed))
                            (when adapt (list (- left (second test)) adapt)))))))))))

(defun ask-env (args signature)
  (pairlis (mapcar #'car signature) (mapcar #'read-value args (mapcar #'cdr signature))))

(defun label-request (request tm signature)
  ;; The reference is expensive. A cutoff uses up the remaining allowance.
  (when request
    (destructuring-bind (left inputs) request
      (multiple-value-bind (value work) (run-term tm (ask-env inputs signature) :fuel (max 0 (1- left)))
        (cond ((or (fuel-out-p value) (>= work left)) (list :budget left))
              ((status-p value) (list :unavailable (1+ work)))
              (t (list :label (1+ work) inputs value)))))))

(defun answer-questions (requests references out)
  (assert (= (length requests) (length references)))
  (with-open-file (labels out :direction :output)
    (loop for (id signature type fixed adaptive) in requests
          for (key expr) in references for tm = (parse-term expr signature type)
          do (assert (= id key))
             (format labels "~s~%" (list id (label-request fixed tm signature)
                                        (label-request adaptive tm signature))))))

(defun revise-answer (tk signature old left response)
  ;; A wrong prediction removes the incumbent. No proposed rival can
  ;; enter the submission except through the usual charged synthesizer.
  (destructuring-bind (status fee &optional inputs value) response
    (let ((available (- left fee)))
      (when (or (not (eq status :label)) (zerop available))
        (return-from revise-answer (values old 0 0 0 (if (zerop available) :budget status))))
      (let ((env (ask-env inputs signature)))
        (multiple-value-bind (guess work) (run-term old env :fuel (1- available))
          (when (or (fuel-out-p guess) (>= work available))
            (return-from revise-answer (values old available 0 0 :budget)))
          (when (cell= guess value)
            (return-from revise-answer (values old (1+ work) 0 0 :agree)))
          (let* ((new (copy-task tk)) (cap (- available (1+ work)))
                 (example (cons (mapcar (lambda (v) (cdr (assoc (term-head v) env))) (task-params tk)) value)))
            (setf (task-rows new) (append (task-rows tk) (list example)))
            (when (zerop cap) (return-from revise-answer (values nil (1+ work) 0 0 :refuted)))
            (multiple-value-bind (answer retry verify) (ask-solve new cap)
              (values answer (1+ work) retry verify (if answer :revised :refuted)))))))))

(defun submit (out tk saved labels)
  (destructuring-bind (id work checks code decision extra fixed-cost) saved
    (assert (= id (task-name tk) (first labels)))
    (setf (task-name tk) 'anonymous)
    (let* ((sig (loop for v in (task-params tk) collect (cons (term-head v) (term-type v))))
           (tm (and code (parse-term code sig (task-returns tk)))))
      (dolist (arm '(:plain :abstain :fixed :adaptive))
        (let* ((cost (ecase arm (:plain 0) (:fixed fixed-cost) ((:abstain :adaptive) extra)))
               (response (case arm (:fixed (second labels)) (:adaptive (third labels))))
               (fee (or (second response) 0)))
          (multiple-value-bind (answer check retry verify status)
              (cond (response (revise-answer tk sig tm (- +ask-limit+ work cost) response))
                    ((and (eq arm :abstain) (eq decision :rival)) (values nil 0 0 0 :withheld))
                    (t (values tm 0 0 0 :skip)))
            (assert (<= (+ work cost fee check retry) +ask-limit+))
            (format out "~s~%" (list id arm work (+ checks verify) cost decision (x5-bool response)
                                    fee check retry status (and answer (term->sexp answer))))))))))

(defun score-questions (given test submissions dest)
  (assert (and (= (length test) (length given)) (= (* 4 (length test)) (length submissions))))
  (with-open-file (out dest :direction :output)
    (x5-row out 'id 'arm 'search 'verify 'selection 'decision 'asked 'oracle 'prediction 'retry
            'response 'verdict 'judge 'program)
    (loop for tk in given for held in test
          for env = (loop for v in (task-params tk) collect (cons (term-head v) (term-type v)))
          do (dolist (arm '(:plain :abstain :fixed :adaptive))
               (let* ((record (pop submissions)) (code (car (last record))) (judge (make-ledger))
                      (tm (and code (parse-term code env (task-returns tk)))))
                 (assert (and (= (first record) (task-name tk) (task-name held))
                              (eq arm (second record)) (= 200 (length (task-rows held)))))
                 (when tm (assert (null (check-sample tm tk (task-rows tk) judge :judge))))
                 (let ((label (cond ((null tm) :miss)
                                    ((check-sample tm tk (task-rows held) judge :judge) :wrong)
                                    (t :sound))))
                   (apply #'x5-row out (append (butlast record) (list label (ledger-total judge) code)))))))))

(destructuring-bind (action place arg) (rest sb-ext:*posix-argv*)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*solvers* nil)
         (action (intern (string-upcase action) :keyword))
         (entries (unless (eq action :label) (load-library arg)))
         (*witness-basis* (remove-if-not (lambda (n) (member n *grammar*)) (function-operators)))
         (*use-packed-witnesses* t)
         (*scope-policy* (make-scope-policy :general (loop for e in entries
                                                          unless (eq :experiment (entry-origin e))
                                                            collect (entry-name e))
                                           :witnesses *library* :basis *witness-basis*)))
    (flet ((file (key) (merge-pathnames key place)))
      (let ((tasks (unless (eq action :label)
                     (mapcar #'examples-from (read-forms (file "train.sexp"))))))
        (ecase action
          (:choose (blind-questions tasks place))
          (:label (answer-questions (read-forms (file "requests.sexp")) (read-forms arg) (file "labels.sexp")))
          (:revise
           (let ((saved (read-forms (file "initial.sexp"))) (labels (read-forms (file "labels.sexp"))))
             (assert (= (length tasks) (length saved) (length labels)))
             (with-open-file (out (file "submitted.sexp") :direction :output)
               (mapc (lambda (tk old new) (submit out tk old new)) tasks saved labels))))
          (:score (score-questions tasks (mapcar #'examples-from (read-forms (file "score.sexp")))
                                   (read-forms (file "submitted.sexp")) (file "table.tsv"))))))))

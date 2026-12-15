;;; Choose with the model acquired on the paired trials, then run a
;;; single search. Instantiate terms only inside the selected kernel.
(load (merge-pathnames "archive-model.lisp" *load-truename*))
(load (merge-pathnames "archive-panels.lisp" *load-truename*))
(load (merge-pathnames "orders-panel.lisp" *load-truename*))
(load (merge-pathnames "choice-features.lisp" *load-truename*))
(in-package #:lisploop2)

(defun select-orders (sig panel source rule ledger)
  (cond
    (rule
     ;; Run the guard for each input and charge on every call. Its
     ;; six features are constant within a signature.
     (let ((decisions
             (loop for (nil nil form) in panel
                   for task = (examples-from form)
                   for key = (scope-key task ledger)
                   collect (if (choose-scope-p rule key ledger) :archive :native))))
       (assert (every (lambda (p) (eq p (first decisions))) decisions))
       (first decisions)))
    ((matching-ground sig (transfer-source-ground source) ledger) :joined)
    (t :archive)))

(defun live-scoring (key a lessons panel budget)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*vocabulary* nil) (*solvers* nil) (*record* nil)
         (*use-problem-memo* :task) (shop (make-workshop :state a))
         (setup (make-ledger)) (observing (make-ledger)) (fitting (make-ledger))
         (transport (char-equal (char key 0) #\t))
         (rule (when lessons (learn-scope-choice lessons fitting))))
    (x5-row t 'state 'view 'task 'sig 'size 'verdict 'status 'winner 'search 'verify 'judge 'cpu-us 'setup 'program)
    (cond (rule (let ((*use-order-transport* transport) (*use-degree-transport* transport))
                  (restore-workshop shop setup)))
          (t (loop for form in (agenda-entries a) do (define-entry (form-entry form)))))
    (x5-row *error-output* 'policy (if rule (scope-choice-program rule) :match)
            (ledger-total fitting) (ledger-total setup))
    (let ((source (workshop-transfer shop setup)))
      (dolist (sig (remove-duplicates (mapcar #'first panel) :test #'equal :from-end t))
        (let* ((trials (remove-if-not (lambda (row) (equal (first row) sig)) panel))
               (view (select-orders sig trials source rule observing)))
          (ecase view
            (:native
             (let ((*use-order-transport* transport) (*use-degree-transport* transport))
               (with-workshop-model (shop) (return-score trials key view setup budget))))
            ((:archive :joined)
             (let ((env (specialize-transfer source (second sig) (third sig) setup :retain (eq view :joined))))
               (with-transfer-view (env)
                 (assert (equal *library* (active-library)))
                 (return-score trials key view setup budget)))))
          (x5-row *error-output* 'use sig view (length trials) (ledger-total observing) (ledger-total setup)))))))

(destructuring-bind (key file lessons kind data &optional cap) (rest sb-ext:*posix-argv*)
  (let* ((*read-eval* nil) (*print-length* nil) (*print-level* nil)
         (learn (unless (equal lessons "direct") (read-forms lessons)))
         (panel (cond ((equal kind "x5") (return-sample '("transfer" "shift")))
                      ((equal kind "typed") (typed-panel data nil))
                      ((equal kind "orders") (orders-panel data))
                      (t (error "Bad sample"))))
         (budget (cond ((equal kind "x5") 5000000) ((equal kind "typed") 2000000) (t 3000000))))
    (assert (or (null learn) (= (length learn) 24)))
    (live-scoring key (first (read-forms file)) learn
                  (if cap (subseq panel 0 (parse-integer cap)) panel) budget)))

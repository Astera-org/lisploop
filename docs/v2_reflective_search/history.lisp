;;; No second learner. Only the checkpoint and the X5 training cases.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-data.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)
(load (merge-pathnames "scheme-judge.lisp" *load-truename*))

(load (merge-pathnames "transfer-setup.lisp" *load-truename*))
(when (and (joint-mode-p (intern (string-upcase (fourth sb-ext:*posix-argv*)) :keyword))
           (not (fboundp 'dictionary-proposals)))
  (load (merge-pathnames "joint.lisp" *load-truename*)))

(defun score-signature (rows mode sig cost)
  (x5-row *error-output* 'specialize sig cost (history-names))
  (loop for row in rows when (equal (second row) sig) do
    (scheme-score row mode nil cost)
    (setf cost 0)
    (compact-terms)))

(defun history-distribution (key a mode sample)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*solvers* nil) (*vocabulary* nil)
         (*record* nil) (*use-problem-memo* :task)
         (ledger (make-ledger)) (start (get-internal-run-time)) (shop (make-workshop :state a))
         (sigs (remove-duplicates (mapcar #'second sample) :test #'equal :from-end t)))
    (x5-row t 'id 'mode 'oracle 'names 'setup 'status 'winner 'charged 'rounds 'extra 'query
            'ordinary 'longer 'judge 'cpu-us 'program)
    (flet ((initial (n m)
             (x5-row *error-output* 'acquisition (ledger-total ledger) 'higher n 'roots m
                     'prepare (round (* 1000000 (- (get-internal-run-time) start)) internal-time-units-per-second))))
      (ecase mode
        (:native
         (restore-workshop shop ledger)
         (let* ((*use-order-transport* (char-equal #\t (char key 0)))
                (*use-degree-transport* *use-order-transport*))
           (with-workshop-model (shop)
             (initial (length (agenda-active a)) (length (agenda-composed a)))
             (dolist (sig sigs) (score-signature sample mode sig 0)))))
        ((:active :archive :catalog :prefix :thin :joint :joint80 :broad :broad80)
         (loop for form in (agenda-entries a) do (define-entry (form-entry form)))
         (multiple-value-bind (options roots) (history-options mode a ledger)
           (initial (length options) (length roots))
           (dolist (sig sigs)
             ;; Instantiate once for all requests of the same types. Task
             ;; variables are built inside this fork in SCHEME-GOAL.
             (let* ((*kernel* (fresh-kernel)) (*library* (copy-list *library*))
                    (before (ledger-total ledger))
                    (*scope-policy* (install-transfer-scope options roots (second sig) (third sig) ledger))
                    (*library* (append (scope-policy-witnesses *scope-policy*)
                                       (scope-policy-general *scope-policy*)))
                    (*witness-sites* :both) (*local-witness-size* 2) (*use-packed-witnesses* t))
               (assert (equal *library* (active-library)))
               (score-signature sample mode sig (- (ledger-total ledger) before))))))))))
(destructuring-bind (key file mode data) (rest sb-ext:*posix-argv*)
  (history-distribution key (first (read-forms file)) (intern (string-upcase mode) :keyword) (read-forms data)))

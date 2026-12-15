;;; The full kernel, including its normal evidence threshold and rival
;;; check. No program is scored until the solver returns.
(load "gates/common.lisp")
(in-package #:lisploop2)
(defvar *only-requirement-functions* t)
(load (merge-pathnames "failure-scale.lisp" *load-truename*))

(defparameter *receipt-fields*
  (append '(:opened :paid :tested :hit :fit :next :miss :cutoff :fuel :unverified :unsupported :memory)
          (when (intersection '("review" "rivals" "extended" "select") sb-ext:*posix-argv* :test #'equal)
            '(:reviewed :rival-cost :retained :stopped))
          (when (member "select" sb-ext:*posix-argv* :test #'equal) '(:selected))))

(defun demand-outcome (task out bill)
  (declare (ignore task))
  (append (list (or *refine-requirements* :off) (outcome-winner out)
                (ledger-count bill :enumerate) (ledger-count bill :count))
          (mapcar (lambda (name) (ledger-count *demand-meter* name)) *receipt-fields*)
          (list (or (outcome-program out) :none))))

(defun compare-demands (file role panel budget &rest methods)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*use-problem-memo* :task)
         (*library* (when (equal role "lib") (mapcar #'entry-name (load-library (library-path)))))
         (*case-report* #'demand-outcome)
         (forms (read-forms (format nil "gates/results/tasks/~a.sexp" file))))
    (assert (member role '("lib" "cold") :test #'equal))
    (assert (member panel '("first" "rest" "all") :test #'equal))
    (apply #'put-row 'suite 'dictionary 'i 'name 'verdict 'work 'paid 'checks
           'plain 'plain-attempts 'plain-work 'block 'block-attempts 'block-work 'step 'step-attempts 'step-work
           'method 'winner 'enumeration 'counting (append (mapcar (lambda (name) (format nil "d-~(~a~)" name)) *receipt-fields*) '(program)))
    (loop for f in forms for i from 1
          when (or (equal panel "all") (equal (if (<= i 40) "first" "rest") panel)) do
            (loop for option in (or methods '("off" "feedback" "all"))
                  for *refine-requirements* = (ecase (intern (string-upcase option) :keyword)
                                               (:off nil) (:feedback :feedback) (:all t)
                                               (:guarded :guarded) (:strict :strict) (:eager :eager)
                                               (:select :select) (:joint :joint) (:joint-local :joint-local) (:local :local)
                                               (:source :source) (:source-full :source-full)
                                               (:source-ambient :source-ambient) (:source-control :source-control)
                                               (:direct :direct) (:independent :independent) (:root :root)
                                               (:rivals :rivals) (:review :review) (:extended :extended)
                                               (:shadow :shadow) (:shadow-all :shadow-all)
                                               (:priority :priority) (:skip :skip) (:only :only))
                  for *demand-meter* = (make-ledger)
                  do (requirement-case file i f role (parse-integer budget)))
            (finish-output))))

(defvar *only-service-tools* nil)
(unless *only-service-tools* (apply #'compare-demands (cdr sb-ext:*posix-argv*)))

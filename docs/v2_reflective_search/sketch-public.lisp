;;; Use the normal public examples and held-out checks without making
;;; either the suite or the library condition a feature of retrieval.
(load "gates/common.lisp")
(in-package #:lisploop2)
(defvar *only-sketch-runs* t)
(load (merge-pathnames "sketch-test.lisp" *load-truename*))

(defun public-sketch-case (file role i f intervention book)
  (let* ((method (sketch-control intervention))
         (*use-prefix-fold* (and (eq method intervention) *use-prefix-fold*))
         (*refine-requirements* (case method ((:joint :guarded) method) (t :select)))
         (*sketch-count* 1)
         (*sketch-select* (case method ((:wide :closed) method) (t :score)))
         (*sketch-sharing* (when (eq method :root) :root))
         (*sketch-book* (case method ((:off :joint :guarded) nil) (:closed *closed-programs*) (t book)))
         (*sketch-meter* (make-ledger)) (*sketch-offers* nil) (*demand-meter* (make-ledger))
         (*case-report*
           (lambda (task out bill)
             (declare (ignore bill))
             (let* ((key (cons (task-returns task) (mapcar #'term-type (task-params task))))
                    (item (second (assoc (outcome-program out) *sketch-offers*))))
               (append
                (list intervention (outcome-winner out) (ledger-count *demand-meter* :paid)
                      (or (outcome-program out) :none)
                      (if item (length (sketch-slots item)) 0) key
                      (if (gethash key (sketch-book-classes book)) 1 0))
                (mapcar (lambda (name) (ledger-count *sketch-meter* name)) *sketch-fields*))))))
    (requirement-case file i f role 3000000)))

(defun public-sketches (file role &rest teachers)
  (let* ((*kernel* (fresh-kernel)) (*use-problem-memo* :task) (*library* nil) (*print-pretty* nil)
         (memory (mapcan #'read-sketch-instances teachers))
         (bill (make-ledger)) (*closed-programs* (learn-closed-programs memory bill))
         (book (learn-sketches memory bill))
         (*library* (when (equal role "lib") (mapcar #'entry-name (load-library (library-path)))))
         (tasks (read-forms (format nil "gates/results/tasks/~a.sexp" file))))
    (assert (= (ledger-total bill) (+ 3615821 17388929)))
    (assert (member role '("cold" "lib") :test #'equal))
    (apply #'put-row 'suite 'dictionary 'i 'name 'verdict 'work 'paid 'checks
           'plain 'plain-attempts 'plain-work 'block 'block-attempts 'block-work 'step 'step-attempts 'step-work
           'method 'winner 'demands 'program 'slots 'signature 'eligible
           (mapcar (lambda (name) (format nil "s-~(~a~)" name)) *sketch-fields*))
    (loop for task in tasks for i from 1 do
      (dolist (arm '(:off :root :grid :grid-joint :grid-guarded :grid-root :grid-first :grid-wide :grid-closed))
        (public-sketch-case file role i task arm book))
      (finish-output))
    (assert (zerop (kernel-offers-refused *kernel*)))))

(apply #'public-sketches (cdr sb-ext:*posix-argv*))

;;; A learned library re-enters through LOAD-LIBRARY. Neither the
;;; original instances nor the extractor need to be present in memory.
(load "gates/common.lisp")
(in-package #:lisploop2)
(defvar *only-recurrence-tools* t)
(load (merge-pathnames "recurrences.lisp" *load-truename*))

(defparameter *call-fields*
  '(:paid :held :declined :unsupported :disabled :fuel :cutoff :unverified
    :empty :next :miss :plans :opened :tested :observed :closed :separate :extra :interrupted))

(defun lifted-slots (nm)
  (count-if (lambda (arg) (fn-type-p (second arg))) (entry-params (archive-entry nm))))

(defun lift-method (name)
  (let* ((s (symbol-name name)) (at (position #\- s))
         (arm (if at (intern (subseq s (1+ at)) :keyword) name)))
    (values arm (and at (intern (subseq s 0 at) :keyword)))))

(defun lift-scope (arm names)
  (ecase arm
    (:cold nil)
    ((:passive :full) names)
    ((:single :previous) (remove-if-not (lambda (n) (= (lifted-slots n) 1)) names))
    ((:multi :parallel) (remove-if-not (lambda (n) (> (lifted-slots n) 1)) names))))

(defun lift-check (program task form frame judge)
  (if program
      (loop for r in (task-rows (rec-task form frame))
            count (multiple-value-bind (y work) (run-term program (row-environment task r))
                    (charge judge :judge (max 1 work)) (cell= (cdr r) y)))
      0))

(defun review-parts (mode)
  (let* ((s (symbol-name mode)) (pos (position #\- s))
         (strategy (and pos (intern (subseq s 0 pos) :keyword))))
    (if (member strategy '(:branch :complete))
        (values strategy (intern (subseq s (1+ pos)) :keyword))
        (values t mode))))

(defun lift-score (form mode empty ready names budget)
  (multiple-value-bind (arm style) (lift-method (nth-value 1 (review-parts mode)))
    (let* ((*kernel* (fresh-kernel (if (eq arm :cold) empty ready)))
           (*library* (lift-scope arm names)) (*use-problem-memo* :task)
           (*work-by-reader* (make-array 9 :initial-element 0))
           (*refine-requirements* style)
           (*open-calls* (and (member arm '(:single :multi :full)) (review-parts mode)))
           (*demand-meter* (make-ledger)) (*callback-meter* (make-ledger))
           (account (make-ledger)) (judge (make-ledger))
           (task (rec-task form :rows)) (out (solve-task task :budget budget :account account))
           (p (outcome-program out)) (near (lift-check p task form :test judge))
           (far (lift-check p task form :wide judge))
           (use (and p (remove-if-not (lambda (x) (member x names)) (term-operators p))))
           (name (and p (eq (term-kind p) :app) (op-name (term-head p))))
           (width (if (member name names) (lifted-slots name) 0)))
      (assert (and (eq style (and (eq style :select) :select))
                   (zerop (kernel-offers-refused *kernel*))
                   (not (eq (outcome-status out) :unverified))
                   (or (null p) (every #'definition-enabled-p (term-definitions p)))
                   (subsetp use *library*) (or *open-calls* (zerop (ledger-total *callback-meter*)))
                   ;; A provisional fit may be withheld at timeout.
                   ;; WIDTH and USED describe only the returned term.
                   (or (not (eq (outcome-winner out) :callback))
                       (and (plusp (ledger-count *callback-meter* :held))
                            (or (plusp width)
                                (and (null p) (not (eq (outcome-status out) :solved))
                                     (outcome-held out) (eq (term-kind (outcome-held out)) :app)
                                     (member (op-name (term-head (outcome-held out))) *library*)))))
                   (zerop (ledger-count *callback-meter* :unverified))
                   (<= (+ (ledger-count *callback-meter* :paid) (ledger-count *demand-meter* :paid))
                       (outcome-work out) budget)
                   (<= (outcome-work out) (ledger-total account))))
      (apply #'put-row (or (getf form :case) (getf form :kind)) (getf form :id) mode
             (verdict out (+ near far) 192) (outcome-work out) (ledger-total account)
             near far (ledger-total judge) (outcome-winner out) (ledger-count *demand-meter* :paid)
             (if p (term->sexp p) :none) (length *library*) (or use :none)
             (if (plusp width) name :none) width
             (mapcar (lambda (key) (ledger-count *callback-meter* key)) *call-fields*)))))

(defun lift-service (lib file k n cells &rest names)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*read-eval* nil) (*print-pretty* nil)
         (empty (fresh-kernel)) (entries (mapcar #'entry-name (load-library lib)))
         (part (parse-integer k)) (num (parse-integer n)) (budget (parse-integer cells))
         (methods (loop for m in names collect (intern (string-upcase m) :keyword))))
    (assert (equal entries (active-library)))
    (apply #'put-row 'suite 'id 'method 'verdict 'work 'paid 'near 'far 'judge 'winner 'demands
           'program 'scope 'used 'name 'width
           (mapcar (lambda (x) (format nil "c-~(~a~)" x)) *call-fields*))
    (loop for f in (read-forms file)
          when (= (mod (1- (getf f :id)) num) part) do
            (dolist (m methods) (lift-score f m empty *kernel* entries budget))
            (finish-output))))

(apply #'lift-service (cdr sb-ext:*posix-argv*))

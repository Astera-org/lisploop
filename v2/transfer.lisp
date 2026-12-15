(in-package #:lisploop2)

;;; Separate the scope in which a definition was learned from another
;;; in which its syntax may suggest a program. Neither confidence nor
;;; the truth of a sample equality transfers along with the type.
(defstruct transfer-source kernel names options ground)
(defstruct transfer-view kernel policy relations)

(defun prepare-transfer (names ledger)
  "Snapshot closed, enabled proposals in the present scope, in order.
Subsequent changes to the parent do not revise an existing source."
  (let* ((*kernel* (fresh-kernel))
         (closed (loop for n in (remove-duplicates names :from-end t)
                       for e = (gethash n (kernel-library-entries *kernel*))
                       do (charge ledger :install)
                       when (and e (not (entry-deps e)) (entry-definition e)
                                 (not (eq :replay (entry-origin e)))
                                 (definition-enabled-p (entry-definition e)))
                         collect n)))
    (make-transfer-source :kernel *kernel* :names closed :options (installed-options closed ledger)
                          :ground (remove-if-not (lambda (n) (ground-entry-p (archive-entry n))) closed))))

(defun workshop-transfer (shop ledger)
  "Take the complete proposal archive in a restored workshop, including
undelivered proposals. Their only role is to supply candidates."
  (let ((*library* (archive-names (workshop-state shop))))
    (prepare-transfer *library* ledger)))

;;; Specialize an intermediate type only when the current witness
;;; library already supplies a unary consumer of it. Existing direct
;;; specializations remain earlier in the common grammar.
(defun consumer-specializations (policy options inputs output ledger)
  (let (more)
    (when (and inputs (integer-observation-p output))
      (dolist (nm (scope-policy-witnesses policy))
        (charge ledger :inference)
        (let* ((e (archive-entry nm)) (params (entry-params e))
               (mid (second (first params))))
          (when (and (= 1 (length params)) (equal output (entry-returns e))
                     (not (equal mid output)) (integer-observation-p mid) (forest-data-p mid))
            (pushnew mid more :test #'equal))))
      (dolist (mid (nreverse more))
        (let ((higher (install-specializations options inputs mid ledger)))
          (setf (scope-policy-general policy)
                (remove-duplicates (append (scope-policy-general policy) higher) :from-end t)))))))

(defun specialize-transfer (source inputs output ledger &key retain relations)
  "Prepare once for this signature, then read and solve tasks in the view.
Retaining original ground operators is a scheduling choice. RELATIONS
specializes additional producers at the types consumed by visible unary
operations and enables linear pullbacks in this view (T or :FULL)."
  (check-type relations (member nil t :full))
  (let* ((*kernel* (fresh-kernel (transfer-source-kernel source)))
         (*library* (transfer-source-names source))
         (policy (install-transfer-scope (transfer-source-options source) (transfer-source-ground source)
                                         inputs output ledger :retain retain)))
    (when relations
      (consumer-specializations policy (transfer-source-options source) inputs output ledger))
    (make-transfer-view :kernel *kernel* :policy policy :relations relations)))

(defmacro with-transfer-view ((view &key (size 2)) &body body)
  "Use this kernel for the entire task, including parsing and checking.
For external use return program text, never a term from this kernel."
  (let ((v (gensym)))
    `(let* ((,v ,view) (*kernel* (transfer-view-kernel ,v))
            (*scope-policy* (transfer-view-policy ,v))
            (*use-linear-pullbacks* (transfer-view-relations ,v))
            (*library* (append (scope-policy-witnesses *scope-policy*)
                               (scope-policy-general *scope-policy*)))
            (*vocabulary* nil) (*use-wake* nil) (*record* nil) (*use-problem-memo* :task)
            (*use-scope-guards* nil) (*solvers* nil) (*use-laws* nil)
            (*law-solvers* nil) (*function-laws* nil)
            (*use-packed-witnesses* t) (*local-witness-size* ,size) (*witness-sites* :both))
       ,@body)))

;;; The two alternatives below are search policies. A guard selects
;;; which to try. Its prediction cannot certify or exclude a program.
(defstruct scope-choice default program function)

(defun scope-key (task ledger)
  "Use the six type and arity bits. No words, labels or check rows."
  (let ((types (mapcar #'term-type (task-params task))))
    ;; Retain the price of the full signature reader used in calibration.
    (charge ledger :policy (+ (length *guard-feature-names*) (length (task-rows task))))
    (type-profile (task-returns task) (remove-if-not #'seq-type-p types) (member :int types))))

(defun choice-columns (key)
  (check-type key (unsigned-byte 6))
  (loop for i below (length *guard-feature-names*) collect (logbitp i key)))

(defun learn-scope-choice (observations ledger &key (budget 1000000))
  "OBSERVATIONS are (scope-key . signed trial gain) pairs. Positive gain
favors the second view. Learn from the total benefit of each class.
Use the global sign when all labels agree or synthesis fails."
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*scope-policy* nil) (*vocabulary* nil)
         (*solvers* nil) (*use-laws* nil) (stub (make-entry :name 'choice))
         (rows (loop for (key . value) in observations
                     do (charge ledger :policy) collect (cons (choice-columns key) value)))
         (program (synthesize-guard-for-entry stub rows budget ledger :signed t)))
    (make-scope-choice :default (plusp (loop for row in rows sum (cdr row)))
                       :program program :function (entry-guard-fn stub))))

(defun choose-scope-p (choice key ledger)
  (charge ledger :policy)
  (let ((fn (scope-choice-function choice)))
    (if fn
        (let* ((*spent* 0) (*fuel* 100000) (result (apply fn (choice-columns key))))
          (charge ledger :policy (+ *spent* (length *guard-feature-names*)))
          (if (member result '(t nil)) result (scope-choice-default choice)))
        (scope-choice-default choice))))

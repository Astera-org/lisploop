(in-package #:lisploop2)

;;; Experimental scope control by measured utility. A context is a task's
;;; input sample. A coordinate is a VM word applied to one input (or to
;;; elements reached by flattening a sequence), followed by a symmetric
;;; reduction. No task names, output examples or suite information here.
;;; See docs/v2_reflective_search/protocol.md, "Calibrating the library
;;; decision on diverse tasks".

(defun context-sources (tasks)
  ;; (argument position, original type, nesting depth, resulting type)
  (let ((sources nil))
    (dolist (tk tasks)
      (loop for var in (task-params tk) for i from 0 for type = (term-type var)
            when (probeable-vocab-type-p type) do
              (loop for d from 0 for tp = type then (second tp) do
                (pushnew (list i type d tp) sources :test #'equal)
                (unless (seq-type-p tp) (return)))))
    (nreverse sources)))

(defun context-observations (source task ledger)
  (destructuring-bind (i type depth value-type) source
    (declare (ignore value-type))
    (charge ledger :context)
    (let ((var (nth i (task-params task))))
      (when (and var (equal type (term-type var)))
        (loop for row in (task-rows task) collect
          (let ((items (list (nth i (car row)))))
            (dotimes (j depth)
              (setf items (loop for xs in items do (charge ledger :context (length xs))
                                append (coerce xs 'list))))
            items))))))

(defun read-context-word (term groups ledger)
  (loop for group in groups collect
    (loop for v in group collect
      (multiple-value-bind (label work) (run-term term (list (cons 'w v)))
        (charge ledger :context (1+ work))
        label))))

(defun word-statistic (op groups ledger)
  ;; The observations are grouped by original example. Equality across
  ;; all cells is different from sharing any one symbol across examples.
  (when groups
    (let ((cells (loop for group in groups append (copy-list group))))
      (charge ledger :context (+ (length cells) (length groups)))
      (when (and cells (notany #'status-p cells))
        (ecase op
          (:defined t)
          (:same (every (lambda (v) (cell= (first cells) v)) (rest cells)))
          (:any (some #'identity cells))
          (:all (every #'identity cells))
          (:vary (every (lambda (g) (some (lambda (v) (not (cell= v (car g)))) (cdr g))) groups))
          (:shared
           (let ((count 0) (seen (make-hash-table :test 'equalp)))
             (dolist (g groups)
               (dolist (v g)
                 (when (= count (gethash v seen 0)) (setf (gethash v seen) (1+ count))))
               (incf count))
             (loop for n being the hash-values of seen thereis (= count n)))))))))

(defun context-features (tasks ledger)
  (let ((seen (make-hash-table :test 'equalp)) (out nil) (*library* nil) (*vocabulary* nil))
    (dolist (source (context-sources tasks))
      (let* ((groups (loop for tk in tasks collect (context-observations source tk ledger)))
             (cells (coerce (loop for gs in groups append (loop for g in gs append (copy-list g)))
                            'simple-vector)))
        (multiple-value-bind (words cost)
            (candidate-words cells (fourth source) :max-cost 3 :max-labels (length cells))
          (charge ledger :context cost)
          (loop for (word) in words
                for rows = (loop for gs in groups collect (read-context-word word gs ledger))
                do (dolist (op (append '(:defined :same)
                                      (when (plusp (third source)) '(:vary :shared))
                                      (when (eq :bool (term-type word)) '(:all :any))))
                     (let ((col (map 'simple-vector (lambda (gs) (word-statistic op gs ledger)) rows)))
                       (when (and (non-constant-col-p col) (not (gethash col seen)))
                         (setf (gethash col seen) t)
                         (push (cons (list source (term->sexp word) op) col) out))))))))
    (nreverse out)))

(defun context-partition (columns gains ledger)
  ;; A best action is constant on each fibre. Its total advantage is the
  ;; sum of the positive group totals. Score both singletons and pairs,
  ;; preferring smaller supports on ties. No bank of programs per task.
  (let ((best nil) (score (max 0 (reduce #'+ gains))))
    (flet ((assess (keys)
             (charge ledger :context (* (+ 2 (length keys)) (length gains)))
             (multiple-value-bind (ids k) (group-rows (mapcar #'cdr keys) (length gains))
               (let ((sums (make-array k :initial-element 0)))
                 (loop for g across ids for gain across gains do (incf (svref sums g) gain))
                 (let ((value (loop for v across sums sum (max 0 v))))
                   (when (> value score) (setf score value best keys)))))))
      (dolist (col columns) (assess (list col)))
      (loop for (col . tail) on columns do
        (dolist (right tail) (assess (list col right)))))
    (values best score)))

(defun context-args (n)
  (loop for i below n collect (bound-name i)))

(defun learn-context-guard (tasks with without budget ledger)
  "Call the kernel's signed guard learner on a projection of task
space. Return a portable description, never a cross-kernel term."
  (assert (and (= (length tasks) (length with) (length without))
               (complete-trials-p with) (complete-trials-p without)))
  (let* ((gains (map 'simple-vector (lambda (a b) (trial-gain a b budget)) with without))
         (columns (context-features tasks ledger)))
    (multiple-value-bind (keys score) (context-partition columns gains ledger)
      (let* ((e (make-entry :name 'context))
             (*guard-feature-names* (context-args (length keys)))
             (obs (loop for g across gains for i from 0 unless (zerop g)
                        collect (cons (loop for key in keys collect (svref (cdr key) i)) g))))
        (when keys (synthesize-guard-for-entry e obs 100000 ledger :signed t))
        (values (when (entry-guard e) (list :features (mapcar #'car keys) :program (entry-guard e)))
                (list :features (length columns) :effects (length obs) :score score
                      :constant (max 0 (reduce #'+ gains)) :selected (mapcar #'car keys)))))))

(defun context-reader (feature)
  (destructuring-bind (source sexp reduction) feature
    (let ((term (parse-term sexp (list (cons 'w (fourth source))))))
      (lambda (task ledger)
        (unless (every #'in-scope-p (term-definitions term)) (error "Inactive context word"))
        (let ((groups (context-observations source task ledger)))
          (word-statistic reduction (read-context-word term groups ledger) ledger))))))

(defun open-context-guard (description)
  "Return a metered Boolean function on tasks in the current kernel.
An absent model disables the optional cohort. Stale words are an error
in this offline experiment, which must always run on the original kernel."
  (if (null description)
      (lambda (task ledger) (declare (ignore task ledger)) nil)
      (let* ((readers (mapcar #'context-reader (getf description :features)))
             (*guard-feature-names* (context-args (length readers)))
             (guard (compile-entry-guard-sexp (getf description :program))))
        (lambda (task ledger)
          (let* ((args (loop for f in readers collect (funcall f task ledger)))
                 (*spent* 0) (*fuel* *cell-fuel*)
                 (answer (apply guard args)))
            (charge ledger :context (1+ *spent*))
            (eq t answer))))))

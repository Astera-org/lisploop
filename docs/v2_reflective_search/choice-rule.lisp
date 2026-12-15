(in-package #:lisploop2)
;;; Empirical utility of a view on existing tasks. The paired cost term
;;; applies only when both answers pass the calibration rows.
(defstruct chooser view method default table guard formula)

(defun mask-for-view (view)
  (ecase view
    (:flags #x3f)
    (:types #x1ff)
    (:pull #x7ff)
    (:words (logior #x3f (lognot #xfff)))
    (:full -1)))

(defun observed-key (view sig bits)
  (case view
    (:global nil)
    (:signature sig)
    (otherwise (logand bits (mask-for-view view)))))

(defun choice-bools (bits)
  (loop for k below (length *choice-names*) collect (logbitp k bits)))

(defun choose-fit (view method lessons ledger)
  "A lesson is (type, profile, signed utility difference) on a disclosed
calibration problem. A positive sign means try the archive. No other
task data reach SOLVE-TASK here."
  (let* ((sums (make-hash-table :test #'equal)) (total 0)
         (choice (make-chooser :view view :method method))
         (obs (loop for (sig bits value) in lessons for k = (observed-key view sig bits) do
                (charge ledger :policy)
                (incf total value)
                (incf (gethash k sums 0) value)
                when (eq method :solve)
                  collect (cons (choice-bools k) value))))
    (setf (chooser-default choice) (plusp total))
    (ecase method
      (:constant (assert (eq view :global)))
      (:table (setf (chooser-table choice) sums))
      (:solve
       (let* ((*guard-feature-names* *choice-names*) (stub (make-entry :name 'switch))
              ;; A rule using words is local to one feature file. The
              ;; offline fit never installs this stub in the library.
              (program (synthesize-guard-for-entry stub obs 1000000 ledger :signed t)))
         (when program
           (setf (chooser-formula choice) program (chooser-guard choice) (entry-guard-fn stub))))))
    choice))

(defun choose-run (rule sig bits ledger)
  (let ((key (observed-key (chooser-view rule) sig bits)))
    (charge ledger :policy)
    (cond ((chooser-table rule)
           (multiple-value-bind (fee seen) (gethash key (chooser-table rule))
             (if seen (plusp fee) (chooser-default rule))))
          ((chooser-guard rule)
           (let* ((*spent* 0) (*fuel* 100000)
                  (y (apply (chooser-guard rule) (choice-bools key))))
             (charge ledger :policy (+ *spent* (length *choice-names*)))
             (assert (member y '(t nil)))
             y))
          (t (chooser-default rule)))))

(defun choose-label (choice &optional (other :native))
  (or (chooser-formula choice)
      (if (chooser-table choice) (hash-table-count (chooser-table choice))
          (if (chooser-default choice) :archive other))))

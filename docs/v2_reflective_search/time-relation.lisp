;;; Measure the cost of each stage of the relation route. Hooks are local
;;; to this diagnostic process. Totals include unfinished work at cutoff.
(load (merge-pathnames "archive-model.lisp" *load-truename*))
(load (merge-pathnames "orders-panel.lisp" *load-truename*))
(in-package #:lisploop2)
(defvar *stages* '(affine-agenda open-affine-job affine-test-post response-refinement
                   body-inquiry response-leaves pair-plans try-affine-body))
(defvar *totals* nil)

(defun watch (name)
  (let ((original (symbol-function name)))
    (setf (symbol-function name)
          (lambda (&rest args)
            (let* ((ledger (affine-context-ledger (car args)))
                   (before (ledger-total ledger)) (row (assoc name *totals*)))
              (incf (second row))
              (unwind-protect (apply original args)
                (incf (third row) (- (ledger-total ledger) before))))))))

(defun time-relation (row key budget)
  (destructuring-bind (sig id form role) row
    (declare (ignore sig role))
    (let* ((*totals* (loop for s in *stages* collect (list s 0 0)))
           (*linear-meter* (list 0 0 0)) (task (examples-from form)))
      (setf (task-name task) id)
      (let ((out (solve-task task :budget budget)))
        (apply #'x5-row t key (getf form :name) (outcome-status out) (outcome-winner out)
               (outcome-work out) (append *linear-meter* (loop for x in *totals* append (cdr x))))))))

(destructuring-bind (state file sample cap &rest indices) (rest sb-ext:*posix-argv*)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (ledger (make-ledger))
         (a (first (read-forms file)))
         (rows (orders-panel sample))
         (panel (if indices (loop for s in indices collect (nth (parse-integer s) rows)) rows)))
    (mapc #'watch *stages*)
    (apply #'x5-row t 'state 'id 'status 'winner 'work 'route 'sites 'checks
           (loop for s in *stages* append (list (format nil "~(~a~)_n" s) s)))
    (loop for form in (agenda-entries a) do (define-entry (form-entry form)))
    (let* ((*library* (archive-names a)) (source (prepare-transfer *library* ledger)))
      (dolist (sig (remove-duplicates (mapcar #'first panel) :test #'equal :from-end t))
        (let ((view (specialize-transfer source (second sig) (third sig) ledger :retain t :relations t)))
          (with-transfer-view (view)
            (loop for row in panel when (equal (first row) sig) do
              (compact-terms)
              (time-relation row state (parse-integer cap))
              (finish-output))))))))

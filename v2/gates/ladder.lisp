;;; The 16-spec ladder: reading the specs, running them in order, and scoring on held-out rows.
;;; Shared by gate X3 and by the measurements that run the same tasks under other conditions.
;;;
;;; The specs and their rows are those of the present kernel's bootstrap, as recorded in
;;; ../baselines/x3/x3-specs.lisp. Held-out scoring uses both of the recorded procedures: the 200
;;; inputs of plan_v2c_audit/verify-review, and the one hand-written input of the Stage 0 harness.
;;; A program is sound when it is right on all 201.

(in-package #:lisploop2)

(defstruct spec task held-out)

(defun read-specs ()
  "The sixteen specs in the order of the ladder, each with its 201 held-out rows."
  (let ((held-out (read-forms (baseline-path "x3/x3-heldout.lisp"))))
    (loop for form in (read-forms (baseline-path "x3/x3-specs.lisp"))
          for name = (getf form :name)
          for task = (read-task name (getf form :params) (getf form :returns) (getf form :rows))
          for types = (mapcar #'term-type (task-params task))
          for more = (getf (find name held-out :key (lambda (f) (getf f :name))) :rows)
          collect (make-spec
                   :task task
                   :held-out (loop for (inputs output) in (cons (getf form :harness-held-out-case) more)
                                   collect (cons (mapcar #'read-value inputs types)
                                                 (read-value output (task-returns task))))))))

(defun held-out-score (program spec)
  (count-if (lambda (row) (cell= (cdr row) (program-value program (spec-task spec) row :fuel 1000000)))
            (spec-held-out spec)))

(defstruct result name outcome score verdict)

(defun verdict (outcome score total)
  "How the gate counts an outcome."
  (let ((program (outcome-program outcome)))
    (ecase (outcome-status outcome)
      (:solved (if (= score total) :sound :impostor))
      (:solved-with-residual :solved-with-residual)
      (:underdetermined (if program :underdetermined-with-a-fit :underdetermined))
      (:partial :rejected-by-fuzzing)
      (:unsolved :unsolved)
      (:unverified :defect))))

(defun run-ladder (specs &key (budget 400000000) (ladder t) (label "") (library '()))
  "Solve the specs in order. With LADDER each solved function joins the library for the specs
after it; without, every spec starts from LIBRARY alone. LIBRARY names functions that are in
scope from the start. Returns a list of RESULTs."
  (let ((*library* (copy-list library)) (results '()) (t0 (get-internal-real-time)))
    (dolist (spec specs)
      ;; a full collection and a term table of the right size before each spec, so that the
      ;; time of one search does not depend on what the searches before it left behind
      (compact-terms)
      (let* ((task (spec-task spec))
             (outcome (solve-task task :budget budget))
             (program (outcome-program outcome))
             (total (length (spec-held-out spec)))
             (score (and program (held-out-score program spec))))
        (push (make-result :name (task-name task) :outcome outcome :score score
                           :verdict (verdict outcome score total))
              results)
        (when (and ladder (eq :solved (outcome-status outcome)))
          (define-from-task task program))))
    (setf results (nreverse results))
    (format t "~%--- ~a: budget ~:d cells per spec, ~:[each spec alone~;ladder~]; ~,1f s ---~%"
            label budget ladder (seconds-since t0))
    results))

(defun count-verdict (results verdict) (count verdict results :key #'result-verdict))

(defun summary-line (results)
  (format nil "sound ~d, underdetermined ~d (with a fit ~d), unsolved ~d, impostors ~d, defects ~d; work ~:d"
          (count-verdict results :sound)
          (+ (count-verdict results :underdetermined) (count-verdict results :underdetermined-with-a-fit))
          (count-verdict results :underdetermined-with-a-fit)
          (count-verdict results :unsolved) (count-verdict results :impostor)
          (count-verdict results :defect)
          (reduce #'+ results :key (lambda (r) (outcome-work (result-outcome r))))))

(defun print-details (results)
  (dolist (r results)
    (let ((o (result-outcome r)))
      (format t "~%~a: ~a~@[, held-out ~d/201~]~@[, evidence ~,1f bits~]; work ~:d, ~,2f s~%~@[   ~a~%~]~@[   held, not accepted: ~a~%~]~{   note: ~a~%~}"
              (result-name r) (result-verdict r) (result-score r) (outcome-evidence o)
              (outcome-work o) (outcome-seconds o) (outcome-program o) (outcome-held o)
              (outcome-notes o)))))

(defun print-table (results)
  (format t "~%~14a ~28a ~9a ~14a ~9a~%" "spec" "outcome" "held-out" "work (cells)" "seconds")
  (dolist (r results)
    (let ((o (result-outcome r)))
      (format t "~14a ~28a ~9a ~14:d ~9,2f~%" (result-name r) (result-verdict r)
              (if (result-score r) (format nil "~d/201" (result-score r)) "-")
              (outcome-work o) (outcome-seconds o)))))

;;; Not a gate: what a step of a search costs, beside what its route predicted.
;;;
;;;   sbcl --dynamic-space-size 8000 --script gates/predictions.lisp [ARM [TASKS]]
;;;
;;; The scheduler gives the next step to the route that predicts the cheapest one, so a
;;; prediction that is low for one kind of step and right for another sends work the wrong way.
;;; This runs the held-out tasks of the X4 battery in ARM (early, the default search; types; or
;;; tentative), TASKS of them or all, and looks at every step that did its work itself, which
;;; is every step with no step of a sub-problem inside it. For each such step it keeps what the
;;; route predicted, what the step spent, and what the cells were spent on, by the categories of
;;; the ledger. The steps are grouped by what their problem is asked for, by route, and by what
;;; the step did: enumerate a level, compare a level with the target, or neither.
;;;
;;; gates/record.lisp prints spent over predicted by problem and route, from the record. This
;;; script adds what the step did, which the record does not hold, and that is where the
;;; predictions were uneven until 3 December 2026: an enumeration cost about 14 times what was
;;; predicted, and a comparison between 0.8 and 3 times. Nothing in the kernel is changed:
;;; STEP-PROBLEM and RECORD-STEP are wrapped.
(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

(defun results-path (name)
  (merge-pathnames (concatenate 'string "results/" name) cl-user::*gates-directory*))

(defun read-battery (names)   ; as in gates/anatomy.lisp
  (let ((k -1))
    (loop for form in (read-forms (results-path "tasks/battery.sexp"))
          when (every (lambda (name) (member name names)) (getf form :uses))
            collect (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns)
                                            (getf form :rows)))
                           (types (mapcar #'term-type (task-params task))))
                      (list :name (getf form :name) :task task :held (oddp (incf k))
                            :held-out (loop for (inputs output) in (getf form :held-out)
                                            collect (cons (mapcar #'read-value inputs types)
                                                          (read-value output (task-returns task)))))))))

(defparameter *categories* '(:enumerate :compare :check :split :decode :inverse :label :dependency :verify))
(defvar *frames* '() "one for each step in progress, innermost first")
(defvar *sums* (make-hash-table :test 'equal) "group -> (steps predicted spent . cells by category)")

(defstruct frame problem counts nested)

(defun kind-name (p)
  "What P is asked for: the holes of its requirement, whether the requirement was pulled back
through a construct, and whether P has a wanted column."
  (let ((kind (problem-kind (problem-requirement p))))
    (format nil "~{~(~a~)~^ ~}~:[~;, pulled back~]~:[, no wanted column~;~]"
            (remove :pulled-back kind) (member :pulled-back kind) (problem-target p))))

(sb-int:encapsulate 'step-problem 'predictions
  (lambda (f p budget)
    (let ((frame (make-frame :problem p
                             :counts (copy-alist (ledger-counts (search-ledger *search*))))))
      ;; the step that this one is inside did not do all of its work itself
      (when *frames* (setf (frame-nested (first *frames*)) t))
      (let ((*frames* (cons frame *frames*)))
        (funcall f p budget)))))

(sb-int:encapsulate 'record-step 'predictions
  (lambda (f p route predicted spent classes ended)
    (let ((frame (first *frames*)))
      (when (and frame (eq p (frame-problem frame)) (not (frame-nested frame)))
        (let* ((ledger (search-ledger *search*))
               (cells (loop for category in *categories*
                            collect (- (ledger-count ledger category)
                                       (or (cdr (assoc category (frame-counts frame))) 0))))
               (name (cond ((null route) :none)
                           ((consp (route-name route)) (first (route-name route)))
                           (t (route-name route))))
               (did (cond ((plusp (first cells)) "enumerate")
                          ((plusp (second cells)) "compare")
                          (t "neither")))
               (key (list (kind-name p) name did))
               (values (list* 1 (min (or predicted 0) 100000000) spent cells))
               (sum (or (gethash key *sums*)
                        (setf (gethash key *sums*) (make-list (length values) :initial-element 0)))))
          (map-into sum #'+ sum values))))
    (funcall f p route predicted spent classes ended)))

(let* ((arm (intern (string-upcase (or (second sb-ext:*posix-argv*) "early")) :keyword))
       (limit (and (third sb-ext:*posix-argv*) (parse-integer (third sb-ext:*posix-argv*))))
       (entries (let ((*library* '())) (load-library (results-path "library.sexp"))))
       (names (mapcar #'entry-name entries))
       (tasks (remove-if-not (lambda (b) (getf b :held)) (read-battery names)))
       (*record* (make-record)) (total 0) (sound 0))
  (when limit (setf tasks (subseq tasks 0 (min limit (length tasks)))))
  (setf *solvers* (integer-solvers))
  (when (eq arm :tentative) (setf *vocabulary* (build-vocabulary names)))
  (dolist (b tasks)
    (let* ((outcome (let ((*library* (copy-list names)) (*use-early-comparison* t)
                          (*defer-mode* (case arm (:types :types) (:tentative :labels))))
                      (compact-terms)
                      (solve-task (getf b :task) :budget 50000000)))
           (program (outcome-program outcome))
           (score (and program
                       (count-if (lambda (row) (cell= (cdr row) (program-value program (getf b :task) row)))
                                 (getf b :held-out)))))
      (incf total (outcome-search-work outcome))
      (when (eq :sound (verdict outcome score (length (getf b :held-out)))) (incf sound))))
  (format t "Arm ~(~a~), ~d held-out tasks of the X4 battery: ~d sound, ~:d cells of search.~%"
          arm (length tasks) sound total)
  (format t "~%The steps that did their own work, by what the problem is asked for, the route, and what the step did.~%")
  (format t "Left out: a group that spent under 100,000 cells in all.~%")
  (format t "Columns: steps, cells predicted, cells spent, spent over predicted; then the cells spent, by the ledger's categories:~%   ~{~(~a~)~^ ~}~%~%"
          *categories*)
  (let ((keys '()) (accounted 0))
    (maphash (lambda (key sum) (push key keys) (incf accounted (third sum))) *sums*)
    (dolist (key (sort keys #'string< :key (lambda (k) (format nil "~{~a~^ / ~}" k))))
      (destructuring-bind (steps predicted spent &rest cells) (gethash key *sums*)
        (when (>= spent 100000)
          (format t "   ~62a ~7:d ~14:d ~14:d ~8@a | ~{~:d~^ ~}~%"
                  (format nil "~{~a~^ / ~(~a~) / ~a~}" key) steps predicted spent
                  (if (plusp predicted) (format nil "~,2f" (/ spent predicted)) "-") cells))))
    (format t "~%Cells in these steps: ~:d of the ~:d of the searches.~%" accounted total)))

;;; Not a gate: the 61 operators of the Python library of plan section 8.7, posed to the kernel
;;; as tasks, and the ones it solves saved as a library.
;;;
;;;   python3 gates/make-tasks.py gates/results/tasks
;;;   sbcl --dynamic-space-size 20000 --script gates/library.lisp [BUDGET]
;;;
;;; Each task is 10 rows of inputs and output. The kernel is not shown the Python definitions.
;;; The tasks are run twice: each alone from the primitives, and as a ladder in the library's
;;; own order, where each function that is solved may be called by the tasks after it. Then a
;;; third schedule, in passes: each task alone first, and then the tasks still without an
;;; answer again, with everything found so far in scope, until a pass finds nothing. Every
;;; program is scored on 200 held-out rows. The functions that the passes find are written to
;;; gates/results/library.sexp, each with its held-out score kept as a note. The score is this
;;; measurement's knowledge and not the kernel's: the kernel saves what it accepted.

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

(defun results-path (name)
  (merge-pathnames (concatenate 'string "results/" name) cl-user::*gates-directory*))

(defun read-task-file (path)
  "The tasks of a file written by gates/make-tasks.py, as SPECs with their held-out rows."
  (loop for form in (read-forms path)
        for task = (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows))
        for types = (mapcar #'term-type (task-params task))
        collect (make-spec :task task
                           :held-out (loop for (inputs output) in (getf form :held-out)
                                           collect (cons (mapcar #'read-value inputs types)
                                                         (read-value output (task-returns task)))))))

(defparameter *budget*
  (or (ignore-errors (parse-integer (car (last sb-ext:*posix-argv*)))) 100000000)
  "Cells for each task: the last argument of the command line when it is a number.")

(defun short-verdict (r)
  (ecase (result-verdict r)
    (:sound "sound") (:impostor "IMPOSTOR") (:unsolved "unsolved")
    (:underdetermined "underdet.") (:underdetermined-with-a-fit "underdet.+fit")
    (:rejected-by-fuzzing "fuzz-rejected") (:defect "DEFECT")))

(format t "The 61 operators of the Python library, posed as tasks; budget ~:d cells for each~%" *budget*)
(let* ((specs (read-task-file (results-path "tasks/library-tasks.sexp"))))
  (setf *solvers* (integer-solvers))
  (let ((alone (run-ladder specs :budget *budget* :ladder nil :label "each task alone, from the primitives"))
        (ladder (run-ladder specs :budget *budget* :label "as a ladder, in the library's order")))
    (format t "~%~15a | ~14a ~12a ~7a | ~14a ~12a ~7a  ~a~%" "task" "alone" "cells" "s" "ladder" "cells" "s"
            "program found in the ladder")
    (loop for a in alone for b in ladder
          do (format t "~15a | ~14a ~12:d ~7,2f | ~14a ~12:d ~7,2f  ~a~%" (string-downcase (result-name a))
                     (short-verdict a) (outcome-work (result-outcome a)) (outcome-seconds (result-outcome a))
                     (short-verdict b) (outcome-work (result-outcome b)) (outcome-seconds (result-outcome b))
                     (or (outcome-program (result-outcome b)) "")))
    (format t "~%each alone: ~a~%as a ladder: ~a~%" (summary-line alone) (summary-line ladder))
    (format t "terms that a route offered and that did not meet their requirement: ~d~%" (kernel-offers-refused *kernel*))
    ;; In passes. The first pass is each task alone. Each later pass takes the tasks still
    ;; without an answer, in order, with every function found so far in scope. It stops when a
    ;; pass finds nothing. An answer is what the kernel accepted: it does not see held-out rows.
    (let* ((answers (make-hash-table)) (order '()) (names '()) (pass 1) (passes '()))
      (flet ((keep (spec result)
               (when (eq :solved (outcome-status (result-outcome result)))
                 (let ((name (task-name (spec-task spec))))
                   (setf (gethash name answers) (list spec result pass))
                   (push name order)
                   (let ((*library* '()))
                     (define-from-task (spec-task spec) (outcome-program (result-outcome result))))
                   (setf names (append names (list name)))))))
        (loop for spec in specs for r in alone do (keep spec r))
        (push (list 1 (length specs) (length order)) passes)
        (loop
          (let* ((remaining (remove-if (lambda (s) (gethash (task-name (spec-task s)) answers)) specs))
                 (before (length order)))
            (when (null remaining) (return))
            (incf pass)
            (let ((results (run-ladder remaining :budget *budget* :library names
                                                 :label (format nil "pass ~d: the ~d tasks without an answer, with the ~d functions found so far in scope"
                                                                pass (length remaining) (length names)))))
              (loop for spec in remaining for r in results do (keep spec r))
              (push (list pass (length remaining) (- (length order) before)) passes)
              (dolist (r results)
                (when (outcome-program (result-outcome r))
                  (format t "   ~15a ~14a ~12:d cells  ~a~%" (string-downcase (result-name r)) (short-verdict r)
                          (outcome-work (result-outcome r)) (outcome-program (result-outcome r)))))
              (when (= before (length order)) (return))))))
      (setf order (nreverse order))
      (format t "~%In passes: ~{~{pass ~d tried ~d tasks and answered ~d~}~^; ~}.~%" (reverse passes))
      (let* ((kept (mapcar (lambda (name) (gethash name answers)) order))
             (sound (count-if (lambda (k) (eq :sound (result-verdict (second k)))) kept))
             (missing (loop for s in specs unless (gethash (task-name (spec-task s)) answers)
                            collect (string-downcase (task-name (spec-task s))))))
        (format t "answered: ~d of ~d, of which ~d are sound on every held-out row~%" (length kept) (length specs) sound)
        (format t "answered and not sound: ~{~a~^, ~}~%"
                (or (loop for k in kept unless (eq :sound (result-verdict (second k)))
                          collect (format nil "~(~a~) (~d/~d)" (result-name (second k)) (result-score (second k))
                                          (length (spec-held-out (first k)))))
                    '("none")))
        (format t "without an answer: ~{~a~^, ~}~%" (or missing '("none")))
        ;; the library the kernel keeps: every answer, in the order found, with its score as a note
        (let ((entries (loop for (spec r found-in) in kept
                             for o = (result-outcome r)
                             collect (entry-from-task (spec-task spec) (outcome-program o)
                                                      :work (outcome-work o) :evidence (outcome-evidence o)
                                                      :note (format nil "pass ~d; held-out ~d/~d" found-in
                                                                    (result-score r) (length (spec-held-out spec)))))))
          (save-library (results-path "library.sexp") entries)
          (format t "~%~d functions saved to gates/results/library.sexp~%" (length entries))
          ;; the saved file defines the same functions when it is read back
          (let* ((*library* '()) (loaded (load-library (results-path "library.sexp"))))
            (format t "read back: ~d entries, and each gives its task's rows again: ~a~%" (length loaded)
                    (every (lambda (entry)
                             (let* ((spec (find (entry-name entry) specs :key (lambda (s) (task-name (spec-task s)))))
                                    (task (spec-task spec))
                                    (call (parse-term (cons (entry-name entry) (mapcar #'term-head (task-params task)))
                                                      (loop for v in (task-params task)
                                                            collect (cons (term-head v) (term-type v))))))
                               (fits-rows-p call task (task-rows task))))
                           loaded))))))))

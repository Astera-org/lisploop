;;; Not a gate: the panel for symmetry and reorientation, with the law route off and on.
;;;
;;;   make symmetry-tasks
;;;   sbcl --dynamic-space-size 8000 --script gates/symmetry.lisp [ARM] [own|no-own] [all] [BUDGET]
;;;
;;; The tasks are written by gates/make-symmetry-tasks.py, whose head says what each family is
;;; for. A task has 8 rows, or a few more in the fold and branch families, and each program is
;;; scored on 100 held-out rows. A task made from library functions is solved with the 51
;;; functions of gates/library.sexp in scope, and the others with no library at all.
;;;
;;; The tasks are split in two by their groups, as the battery is split. The held-out half is
;;; run. With the word "all" both halves are run, and the table is of both.
;;;
;;; Arms:
;;;   off    the default search
;;;   law    the default search with the law route (*USE-LAWS*, law.lisp), a term from a law
;;;          sized by the law for the size-order rule, which is the route's default
;;;   term   the same, with such a term sized by its own nodes
;;; The solvers that the law route is given are found once, before the tasks (LAW-SOLVERS in
;;; common.lisp): those of the integers for every task, and those of the library's functions
;;; for a task that has the library in scope. Their work is printed and is counted in no task.
;;;
;;; While the law route is on, a term held under the size-order rule has the level of its own
;;; size compared for rivals before it is accepted (*COMPARE-OWN-LEVEL*, whose default this is).
;;; So the arms law and term make that comparison, and the arm off does not. The word "own"
;;; makes it in any arm, and the word "no-own" in none. Where it is made, a line says what the
;;; comparisons came to.
;;;
;;; Each arm writes one line for each task to gates/results/symmetry-ARM.txt, or with one of
;;; those two words to gates/results/symmetry-ARM-own.txt or symmetry-ARM-no-own.txt.

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

(defun results-path (name)
  (merge-pathnames (concatenate 'string "results/" name) cl-user::*gates-directory*))

(defstruct ptask name family held library task held-out made-from)

(defun read-panel ()
  "The tasks of the panel, in file order."
  (loop for form in (read-forms (results-path "tasks/symmetry.sexp"))
        collect (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns)
                                        (getf form :rows)))
                       (types (mapcar #'term-type (task-params task))))
                  (make-ptask :name (getf form :name) :family (getf form :family)
                              :held (getf form :held) :library (eq :library (getf form :scope))
                              :task task :made-from (getf form :made-from)
                              :held-out (loop for (inputs output) in (getf form :held-out)
                                              collect (cons (mapcar #'read-value inputs types)
                                                            (read-value output (task-returns task))))))))

(defun arguments ()
  (let ((arm :off) (all nil) (budget 50000000) (own *compare-own-level*))
    (dolist (argument (rest sb-ext:*posix-argv*))
      (let ((n (ignore-errors (parse-integer argument))))
        (cond (n (setf budget n))
              ((string= argument "all") (setf all t))
              ((string= argument "own") (setf own t))
              ((string= argument "no-own") (setf own nil))
              ((member argument '("off" "auto" "law" "term") :test #'string=)
               (setf arm (intern (string-upcase argument) :keyword))))))
    (values arm all budget own)))

(multiple-value-bind (arm all budget own) (arguments)
  (let* ((entries (let ((*library* '())) (load-library (library-path))))
         (names (mapcar #'entry-name entries))
         (panel (read-panel))
         (tasks (if all panel (remove-if-not #'ptask-held panel)))
         (integer (integer-solvers))
         (plain '()) (with-library '())
         (rows '()) (families '()) (t0 (get-internal-real-time))
         (compared (list 0 0 0 0)) (tasks-compared 0)
         ;; is a held term's own level compared in this run? By default, in the arms with the law route
         (comparing (if (eq own :with-laws) (not (eq arm :off)) own))
         (word (case own ((t) "-own") ((nil) "-no-own") (t ""))))
    (setf *solvers* integer *compare-own-level* own)
    (format t "The panel for symmetry and reorientation: ~d tasks, of which ~d are run (~:[the held-out half~;both halves~]).~%"
            (length panel) (length tasks) all)
    (format t "Budget ~:d cells for each task. Arm ~(~a~), ~:[without~;with~] a held term's own level compared.~%"
            budget arm comparing)
    (when (member arm '(:law :term))
      (multiple-value-bind (solvers work) (law-solvers names integer)
        (setf with-library solvers
              plain (subseq solvers 0 (1+ (length integer))))
        (format t "The solvers for the law route, found once: ~d for a task with no library, and ~d more of library functions (~:d cells)~%"
                (length plain) (- (length solvers) (length plain)) work)))
    (when (eq arm :auto)
      (let ((*library* (copy-list names)))
        (let ((cat (scope-sym-catalog)))
          (format t "Unified sym-catalog built automatically: ~d conservation solvers, ~d dual charts, ~d qsolvers, ~d homomorphisms (~:d cells)~%"
                  (length (sym-catalog-law-solvers cat))
                  (length (sym-catalog-dual-charts cat))
                  (length (sym-catalog-qsolvers cat))
                  (length (sym-catalog-analogies cat))
                  (scope-reorient-work)))))
    (reset-tallies)
    (with-open-file (out (results-path (format nil "symmetry-~(~a~)~a.txt" arm word))
                         :direction :output :if-exists :supersede)
      (dolist (p tasks)
        (compact-terms)
        (let* ((before (copy-list (kernel-law-counts *kernel*)))
               (*library* (if (ptask-library p) (copy-list names) '()))
               (*use-symmetry* (not (eq arm :off)))
               (*use-laws* (case arm (:off nil) (:auto :auto) (t t)))
               (*law-size* (if (eq arm :term) :term :law))
               (*law-solvers* (if (member arm '(:law :term))
                                  (if (ptask-library p) with-library plain)
                                  '()))
               (outcome (solve-task (ptask-task p) :budget budget))
               (program (outcome-program outcome))
               (score (and program
                           (count-if (lambda (row)
                                       (cell= (cdr row) (program-value program (ptask-task p) row)))
                                     (ptask-held-out p))))
               (verdict (verdict outcome score (length (ptask-held-out p))))
               (verdict (case verdict
                          ((:underdetermined :underdetermined-with-a-fit) :undetermined)
                          (t verdict)))
               (fitting (- (third (kernel-law-counts *kernel*)) (third before))))
          (unless (member (ptask-family p) families) (push (ptask-family p) families))
          (let ((counts (own-level-notes outcome)))
            (when (plusp (first counts)) (incf tasks-compared))
            (setf compared (mapcar #'+ compared counts)))
          (push (list (ptask-family p) verdict (outcome-work outcome) (outcome-seconds outcome)
                      (plusp fitting))
                rows)
          (format out "~(~a~) ~(~a~) ~:[kept~;held-out~] ~(~a~) ~d ~,3f ~d | ~a | ~a~%"
                  (ptask-name p) (ptask-family p) (ptask-held p) verdict (outcome-work outcome)
                  (outcome-seconds outcome) fitting (ptask-made-from p) (or program "")))))
    (format t "~%arm ~(~a~), own level ~:[not ~;~]compared: ~,1f s in all~%" arm comparing (seconds-since t0))
    (when comparing (print-own-level-counts compared tasks-compared))
    (unless (eq arm :off)
      (format t "laws seen ~:d, of which ~:d were solved for the wanted value and ~:d gave a term that met the rows~%"
              (first (kernel-law-counts *kernel*)) (second (kernel-law-counts *kernel*))
              (third (kernel-law-counts *kernel*))))
    (format t "~%~18a ~6a ~6a ~9a ~11a ~9a ~9a ~16a ~8a~%" "family" "tasks" "sound" "impostor"
            "not determ." "unsolved" "by a law" "cells" "seconds")
    (flet ((line (label chosen)
             (format t "~18a ~6d ~6d ~9d ~11d ~9d ~9d ~16:d ~8,1f~%" label (length chosen)
                     (count :sound chosen :key #'second) (count :impostor chosen :key #'second)
                     (count :undetermined chosen :key #'second)
                     (count :unsolved chosen :key #'second)
                     (count-if #'fifth chosen)
                     (reduce #'+ chosen :key #'third) (reduce #'+ chosen :key #'fourth))))
      (dolist (family (reverse families))
        (line (string-downcase family) (remove family rows :key #'first :test-not #'eq)))
      (line "in all" rows))
    (let ((other (remove-if (lambda (r) (member (second r) '(:sound :impostor :undetermined :unsolved)))
                            rows)))
      (when other
        (format t "~%~d tasks had another verdict:~{ ~(~a~)~}~%" (length other)
                (remove-duplicates (mapcar #'second other)))))))

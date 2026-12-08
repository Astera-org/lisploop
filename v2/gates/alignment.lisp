;;; Not a gate: what the aligned selection route buys.
;;;
;;;   make tasks
;;;   sbcl --dynamic-space-size 20000 --script gates/alignment.lisp
;;;
;;; The route gives the predicate "which positions survive" a wanted column, by aligning the
;;; output to the input: where every alignment agrees, and after that leftmost (synth.lisp,
;;; ALIGNED-ROUTE; before 7 December 2026 leftmost alone). It is switched on and off on the
;;; 16-spec ladder, on the 61 library tasks each alone, and on dedup_adj posed on rows that have
;;; equal neighbours (values 0, 1 and 2), where the conditional it finds is sized as a tree and
;;; by its distinct sub-terms.

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

(defun results-path (name)
  (merge-pathnames (concatenate 'string "results/" name) cl-user::*gates-directory*))

(defun read-task-file (path)
  (loop for form in (read-forms path)
        for task = (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows))
        for types = (mapcar #'term-type (task-params task))
        collect (make-spec :task task
                           :held-out (loop for (inputs output) in (getf form :held-out)
                                           collect (cons (mapcar #'read-value inputs types)
                                                         (read-value output (task-returns task)))))))

(format t "The aligned selection route, on and off~%")
(let ((ladder (read-specs))
      (library (read-task-file (results-path "tasks/library-tasks.sexp"))))
  (setf *solvers* (integer-solvers))
  (let ((runs (loop for use in '(nil t)
                    collect (let ((*use-alignment* use))
                              (list use
                                    (run-ladder ladder :label (format nil "ladder, alignment ~:[off~;on~]" use))
                                    (run-ladder library :budget 100000000 :ladder nil
                                                        :label (format nil "library, alignment ~:[off~;on~]" use)))))))
    (loop for (use on-ladder on-library) in runs
          do (format t "~%alignment ~:[off~;on~]~%   ladder:  ~a~%   library: ~a~%" use
                     (summary-line on-ladder) (summary-line on-library)))
    (format t "~%Tasks whose verdict or work changes by more than a tenth with the route on:~%")
    (loop for a in (append (second (first runs)) (third (first runs)))
          for b in (append (second (second runs)) (third (second runs)))
          for wa = (outcome-work (result-outcome a)) for wb = (outcome-work (result-outcome b))
          unless (and (eq (result-verdict a) (result-verdict b)) (< (abs (- wa wb)) (* 0.1 (max wa 1))))
            do (format t "   ~15a ~(~a~) ~:d cells -> ~(~a~) ~:d cells  ~a~%" (string-downcase (result-name b))
                       (result-verdict a) wa (result-verdict b) wb
                       (or (outcome-program (result-outcome b)) "")))))

;;; dedup_adj on rows that show it
(let* ((state (sb-ext:seed-random-state 20261201))
       (draw (lambda (shortest)
               (coerce (loop repeat (+ shortest (random (- 7 shortest) state)) collect (random 3 state))
                       'simple-vector)))
       (given (append (list (vector) (vector 1)) (loop repeat 10 collect (funcall draw 2))))
       (held (loop repeat 200 collect (funcall draw 0)))
       (dedup (lambda (xs)
                (coerce (loop for j below (length xs)
                              when (or (zerop j) (/= (svref xs j) (svref xs (1- j)))) collect (svref xs j))
                        'simple-vector)))
       (task (make-task :name 'dedup_adj :params (list (var 'x0 (seq-of :int))) :returns (seq-of :int)
                        :rows (loop for xs in given collect (cons (list xs) (funcall dedup xs))))))
  (format t "~%dedup_adj on 12 rows with the values 0, 1 and 2, at 400,000,000 cells:~%")
  (dolist (setting '((nil :tree) (t :tree) (t :dag)))
    (let* ((*use-alignment* (first setting)) (*size-measure* (second setting)) (*library* '())
           (outcome (progn (compact-terms) (solve-task task :budget 400000000)))
           (program (outcome-program outcome)))
      (format t "   alignment ~:[off~;on ~], conditionals sized as a ~(~a~): ~(~a~), ~:d cells, ~,1f s~@[, held-out ~d/200~]~%~@[      ~a~%~]~{      note: ~a~%~}"
              (first setting) (second setting) (outcome-status outcome) (outcome-work outcome)
              (outcome-seconds outcome)
              (and program (count-if (lambda (xs) (cell= (funcall dedup xs) (program-value program task (cons (list xs) nil))))
                                     held))
              program
              (mapcar (lambda (n) (if (> (length n) 220) (subseq n 0 220) n))
                      (remove-if-not (lambda (n) (search "keep" n)) (outcome-notes outcome)))))))

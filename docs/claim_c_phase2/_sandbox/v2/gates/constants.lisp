;;; Not a gate: what a constant should count for.
;;;
;;;   make tasks
;;;   sbcl --dynamic-space-size 20000 --script gates/constants.lisp
;;;
;;; The constants in scope have been 0 and 1, each one node. With 2 beside them at one node,
;;; HALF_ALL of the Python library is found and four other tasks return impostors, because a
;;; special case on the number 2 is then smaller than the right program. Here a constant may
;;; count for more than one node, in the order of the zigzag code of the integers
;;; (0, -1, 1, -2, 2, -3, 3, ...): it enters the search when everything smaller has been tried.
;;; Each setting is run on the 16-spec ladder and on the 61 library tasks, each alone.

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

(defparameter *settings*
  '(("0 and 1, one node each"                          ((:int 0 1)))
    ("0, 1 and 2, one node each"                       ((:int 0 1 2)))
    ("0, 1 at one node; -1, 2 at one and a half"       ((:int 0 1 (-1 . 1.5d0) (2 . 1.5d0))))
    ("0, 1 at one node; -1, 2 at two"                  ((:int 0 1 (-1 . 2) (2 . 2))))
    ("0, 1 at one; -1, 2 at two; -2, 3 at three"       ((:int 0 1 (-1 . 2) (2 . 2) (-2 . 3) (3 . 3))))))

(format t "What a constant counts for~%")
(let ((ladder (read-specs))
      (library (read-task-file (results-path "tasks/library-tasks.sexp"))))
  (setf *solvers* (integer-solvers))
  (let ((runs (loop for (label constants) in *settings*
                    collect (let ((*constants* constants))
                              (list label
                                    (run-ladder ladder :label (format nil "ladder; ~a" label))
                                    (run-ladder library :budget 100000000 :ladder nil
                                                        :label (format nil "library; ~a" label)))))))
    (format t "~%~46a | ~6a ~9a ~14a | ~6a ~9a ~9a ~14a~%" "constants" "ladder" "" "" "library" "" "" "")
    (format t "~46a | ~6a ~9a ~14a | ~6a ~9a ~9a ~14a~%" "" "sound" "impostors" "cells" "sound" "impostors" "unsolved" "cells")
    (loop for (label on-ladder on-library) in runs
          do (flet ((work (results) (reduce #'+ results :key (lambda (r) (outcome-work (result-outcome r))))))
               (format t "~46a | ~6d ~9d ~14:d | ~6d ~9d ~9d ~14:d~%" label
                       (count-verdict on-ladder :sound) (count-verdict on-ladder :impostor) (work on-ladder)
                       (count-verdict on-library :sound) (count-verdict on-library :impostor)
                       (count-verdict on-library :unsolved) (work on-library))))
    (loop for (label on-ladder on-library) in runs
          do (format t "~%~a~%" label)
             (let ((half (find 'half_all on-library :key #'result-name)))
               (format t "   half_all: ~(~a~)~@[  ~a~]~%" (result-verdict half) (outcome-program (result-outcome half))))
             (dolist (r (append on-ladder on-library))
               (when (eq :impostor (result-verdict r))
                 (format t "   impostor: ~(~a~), held-out ~d  ~a~%" (result-name r) (result-score r)
                         (outcome-program (result-outcome r))))))
    (format t "~%Tasks that are sound with 0 and 1 alone and not sound in a later setting:~%")
    (loop for (label on-ladder on-library) in (rest runs)
          do (loop for a in (append (second (first runs)) (third (first runs)))
                   for b in (append on-ladder on-library)
                   when (and (eq :sound (result-verdict a)) (not (eq :sound (result-verdict b))))
                     do (format t "   ~a: ~(~a~) is ~(~a~)~@[  ~a~]~%" label (result-name b) (result-verdict b)
                                (first (last (outcome-notes (result-outcome b)))))))))

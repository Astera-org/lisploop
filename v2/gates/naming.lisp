;;; Not a gate: the effect of pricing names on what a search accepts.
;;;
;;;   sbcl --dynamic-space-size 20000 --script gates/naming.lisp
;;;
;;; The evidence rule accepts a fit only if describing it takes fewer bits than the best
;;; description of the outputs without it. There are two ways to measure the fit. By its place:
;;; one bit and the logarithm of the count of candidates compared before it. By its names: the
;;; code of its term, in which each operator costs the bits to name one of those in scope.
;;; The ladder of X3 is run under each, with no distractors, with 20 and with 40 in scope.
;;; Nothing else differs between the two runs of a pair.

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(load (merge-pathnames "distractor-functions.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

(defun short-verdict (r)
  (ecase (result-verdict r)
    (:sound "sound") (:impostor "IMPOSTOR") (:unsolved "unsolved")
    (:underdetermined "underdet.") (:underdetermined-with-a-fit "underdet.+fit")
    (:rejected-by-fuzzing "fuzz-rejected") (:defect "DEFECT")))

(format t "The measure of a fit: by its place in the order of search, or by the price of its names~%")
(let* ((specs (read-specs))
       (names (define-distractors))
       (runs '()))
  (setf *solvers* (integer-solvers))
  (dolist (count '(0 20 40))
    (dolist (by-names '(nil t))
      (let ((*price-by-names* by-names))
        (push (list count by-names
                    (run-ladder specs :library (subseq names 0 count)
                                      :label (format nil "~d distractors, fit measured by its ~:[place~;names~]"
                                                     count by-names)))
              runs))))
  (setf runs (nreverse runs))
  (format t "~%~12a ~8a ~6a ~13a ~9a ~10a ~14a ~8a~%" "distractors" "measure" "sound" "underdeterm." "unsolved"
          "impostors" "cells" "seconds")
  (loop for (count by-names results) in runs
        do (format t "~12d ~8a ~6d ~13d ~9d ~10d ~14:d ~8,1f~%" count (if by-names "names" "place")
                   (count-verdict results :sound)
                   (+ (count-verdict results :underdetermined) (count-verdict results :underdetermined-with-a-fit))
                   (count-verdict results :unsolved) (count-verdict results :impostor)
                   (reduce #'+ results :key (lambda (r) (outcome-work (result-outcome r))))
                   (reduce #'+ results :key (lambda (r) (outcome-seconds (result-outcome r))))))
  (format t "~%By spec. Each cell is the verdict, and for a program its margin of evidence in bits.~%")
  (format t "~14a~{ ~18a~}~%" "spec"
          (loop for (count by-names) in runs collect (format nil "~d, ~:[place~;names~]" count by-names)))
  (loop for k below (length specs)
        do (format t "~14a~{ ~18a~}~%" (string-downcase (task-name (spec-task (nth k specs))))
                   (loop for (nil nil results) in runs
                         for r = (nth k results) for o = (result-outcome r)
                         collect (format nil "~a~@[ ~,1f~]" (short-verdict r)
                                         (and (outcome-program o) (outcome-evidence o))))))
  (format t "~%Programs that fit their rows and fail held-out, whether returned or reported with a doubt:~%")
  (loop for (count by-names results) in runs
        do (dolist (r results)
             (let ((o (result-outcome r)))
               (when (and (outcome-program o) (result-score r) (< (result-score r) 201))
                 (format t "   ~d distractors, ~:[place~;names~]: ~a ~a  ~a  held-out ~d/201~@[, margin ~,1f bits~]~%"
                         count by-names (string-downcase (result-name r)) (short-verdict r)
                         (outcome-program o) (result-score r) (outcome-evidence o)))))))

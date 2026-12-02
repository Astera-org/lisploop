;;; Not a gate: the effect of pricing names on what a search accepts.
;;;
;;;   sbcl --dynamic-space-size 20000 --script gates/naming.lisp
;;;
;;; The evidence rule accepts a fit only if describing it takes fewer bits than the best
;;; description of the outputs without it. There are three ways to measure the fit.
;;;   place   one bit and the logarithm of the count of candidates compared before it
;;;   names   the code of its term, in which each operator costs the bits to pick one of the
;;;           names in scope
;;;   use     the same code with each name priced by its share of the uses in accepted programs
;;;           (the plan's price, section 7.1, change 5). The accepted programs are here the
;;;           definitions of the functions that the kernel found for the library tasks
;;;           (gates/results/library.sexp, which `make library` writes). Every name in scope
;;;           starts with one use, so a distractor, which no program uses, has a price.
;;; The ladder of X3 is run under each, with no distractors, with 20 and with 40 in scope.
;;; Nothing else differs between the runs of one count of distractors. The counts are read
;;; when a task starts and enter nothing but the bits of a fit: the enumeration is the same.

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(load (merge-pathnames "distractor-functions.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

(defun short-verdict (r)
  (ecase (result-verdict r)
    (:sound "sound") (:impostor "IMPOSTOR") (:unsolved "unsolved")
    (:underdetermined "underdet.") (:underdetermined-with-a-fit "underdet.+fit")
    (:rejected-by-fuzzing "fuzz-rejected") (:defect "DEFECT")))

(defun measure-name (measure) (case measure ((nil) "place") ((t) "names") (t "use")))

(defun library-counts ()
  "The count of applications of each name in the definitions of the library the kernel found."
  (let ((counts (make-hash-table)))
    (dolist (form (read-forms (merge-pathnames "results/library.sexp" cl-user::*gates-directory*)))
      (count-applications (getf form :program) counts))
    (counts-alist counts)))

(format t "The measure of a fit: by its place in the order of search, by the flat price of its names, or by names priced by use~%")
(let* ((specs (read-specs))
       (names (define-distractors))
       (counts (library-counts))
       (runs '()))
  (setf *solvers* (integer-solvers))
  (format t "~%Counts of use, from the definitions of the library: ~d applications of ~d names.~%~{~(~a~)~^, ~}~%"
          (reduce #'+ counts :key #'cdr) (length counts)
          (loop for (name . n) in counts collect (format nil "~a ~d" name n)))
  (let ((*library* '()) (*name-counts* counts))
    (let ((prices (use-prices)))
      (format t "With no distractor in scope a name costs ~d bits flat. By use: ~{~(~a~)~^, ~}; a name never used ~,1f.~%"
              (index-width (length (scope-names)))
              (loop for name in '(+ at length tabulate scan fold if *)
                    collect (format nil "~a ~,1f" name (gethash name prices)))
              (gethash :unused prices))))
  (dolist (count '(0 20 40))
    (dolist (measure '(nil t :use))
      (let ((*price-by-names* measure) (*name-counts* counts))
        (push (list count measure
                    (run-ladder specs :library (subseq names 0 count)
                                      :label (format nil "~d distractors, fit measured by ~a"
                                                     count (measure-name measure))))
              runs))))
  (setf runs (nreverse runs))
  (format t "~%~12a ~8a ~6a ~13a ~9a ~10a ~14a ~8a~%" "distractors" "measure" "sound" "underdeterm." "unsolved"
          "impostors" "cells" "seconds")
  (loop for (count measure results) in runs
        do (format t "~12d ~8a ~6d ~13d ~9d ~10d ~14:d ~8,1f~%" count (measure-name measure)
                   (count-verdict results :sound)
                   (+ (count-verdict results :underdetermined) (count-verdict results :underdetermined-with-a-fit))
                   (count-verdict results :unsolved) (count-verdict results :impostor)
                   (reduce #'+ results :key (lambda (r) (outcome-work (result-outcome r))))
                   (reduce #'+ results :key (lambda (r) (outcome-seconds (result-outcome r))))))
  (format t "~%By spec. Each cell is the verdict, and for a program its margin of evidence in bits.~%")
  (format t "~14a~{ ~18a~}~%" "spec"
          (loop for (count measure) in runs collect (format nil "~d, ~a" count (measure-name measure))))
  (loop for k below (length specs)
        do (format t "~14a~{ ~18a~}~%" (string-downcase (task-name (spec-task (nth k specs))))
                   (loop for (nil nil results) in runs
                         for r = (nth k results) for o = (result-outcome r)
                         collect (format nil "~a~@[ ~,1f~]" (short-verdict r)
                                         (and (outcome-program o) (outcome-evidence o))))))
  (format t "~%Programs that fit their rows and fail held-out, whether returned or reported with a doubt:~%")
  (loop for (count measure results) in runs
        do (dolist (r results)
             (let ((o (result-outcome r)))
               (when (and (outcome-program o) (result-score r) (< (result-score r) 201))
                 (format t "   ~d distractors, ~a: ~a ~a  ~a  held-out ~d/201~@[, margin ~,1f bits~]~%"
                         count (measure-name measure) (string-downcase (result-name r)) (short-verdict r)
                         (outcome-program o) (result-score r) (outcome-evidence o)))))))

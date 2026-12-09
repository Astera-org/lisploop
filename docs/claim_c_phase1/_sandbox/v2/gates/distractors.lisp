;;; Not a gate: what plain search costs on the 16-spec ladder when library functions that the
;;; specs were not written for are in scope. A first look at the setting of experiment X4
;;; (plan_v2c.md section 11.2), which asks for "30 or more distractor library entries in scope".
;;;
;;;   sbcl --dynamic-space-size 20000 --script gates/distractors.lisp
;;;
;;; The forty functions below were written by hand for this measurement, in the kernel's own
;;; term language. They are not part of the kernel and nothing in the kernel loads this file.
;;; Where X4's distractors should really come from is an open decision.

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(load (merge-pathnames "distractor-functions.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

(format t "Plain search on the 16-spec ladder, with and without distractor functions in scope~%")
(let* ((specs (read-specs))
       (names (define-distractors)))
  (format t "~d distractors, each shown on the sequence (3 -1 4 0 2) and the integer 2:~%" (length names))
  (loop for (name params types body) in *distractor-definitions*
        do (format t "   ~12a ~a~%" name
                   (run-term (parse-term (cons name params) (mapcar #'cons params (mapcar #'read-type types)))
                             (mapcar (lambda (p type) (cons p (sample-value (read-type type)))) params types))))
  (setf *solvers* (integer-solvers))
  (let* ((none (run-ladder specs :label "no distractors (the run of gate X3)"))
         (half (run-ladder specs :label "the first 20 distractors in scope" :library (subseq names 0 20)))
         (all (run-ladder specs :label (format nil "all ~d distractors in scope" (length names)) :library names)))
    (format t "~%~14a | ~12a ~13a ~7a | ~12a ~13a ~7a | ~12a ~13a ~7a ~6a~%" "spec"
            "none" "cells" "s" "20 in scope" "cells" "s" "40 in scope" "cells" "s" "x cells")
    (loop for a in none for b in half for c in all
          do (flet ((short (r) (ecase (result-verdict r)
                                 (:sound "sound") (:impostor "IMPOSTOR") (:unsolved "unsolved")
                                 (:underdetermined "underdet.") (:underdetermined-with-a-fit "underdet.+fit")
                                 (:rejected-by-fuzzing "fuzz-rejected") (:defect "DEFECT")))
                    (work (r) (outcome-work (result-outcome r)))
                    (secs (r) (outcome-seconds (result-outcome r))))
               (format t "~14a | ~12a ~13:d ~7,2f | ~12a ~13:d ~7,2f | ~12a ~13:d ~7,2f ~6,1f~%" (result-name a)
                       (short a) (work a) (secs a) (short b) (work b) (secs b) (short c) (work c) (secs c)
                       (/ (work c) (max 1 (work a))))))
    (dolist (run (list (cons "no distractors" none) (cons "20 distractors" half) (cons "40 distractors" all)))
      (format t "~%~a: ~a~%" (car run) (summary-line (cdr run))))
    (format t "~%Programs found with all ~d in scope, and the distractors each one calls:~%" (length names))
    (dolist (r all)
      (let ((program (outcome-program (result-outcome r))))
        (format t "   ~14a ~a~@[   calls ~{~a~^, ~}~]~@[   (held-out ~d/201)~]~@[   evidence ~,1f bits~]~%"
                (result-name r) (or program (result-verdict r)) (uses program names) (result-score r)
                (and program (outcome-evidence (result-outcome r))))))
    (format t "~%Notes on the specs that are not sound with all ~d in scope:~%" (length names))
    (dolist (r all)
      (unless (eq :sound (result-verdict r))
        (format t "   ~a (~(~a~)):~%~{      ~a~%~}" (result-name r) (result-verdict r)
                (outcome-notes (result-outcome r)))))))

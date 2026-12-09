;;; Gate X3 (plan_v2c.md section 11.2): the 16-spec ladder.
;;;
;;;   sbcl --dynamic-space-size 16000 --script gates/x3.lisp [quick]
;;;
;;; The specs and their rows are those of the present kernel's bootstrap, as recorded in
;;; ../baselines/x3/x3-specs.lisp. They are given as plain rows of inputs and output: no operator
;;; whitelist, no recursion schema, and no use of the fact that the rows are closed under the
;;; library's recursion. The grammar is every operator of this kernel, and every function of the
;;; ladder that this kernel has itself solved before the spec in hand.
;;;
;;; Held-out scoring uses both of the recorded procedures: the 200 inputs of
;;; plan_v2c_audit/verify-review, and the one hand-written input of the Stage 0 harness. A
;;; program is sound when it is right on all 201. Reading the specs, running them in order and
;;; scoring them are in ladder.lisp, which other measurements on the same tasks share.

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

(defparameter *quick* (member "quick" sb-ext:*posix-argv* :test #'string=))
(defvar *gate-passed* nil "Set by the gate's own run; the exit code of the script.")
(defparameter *impostors-accepted-for-now* '(sum-all seq-corr)
  "The specs whose impostor does not fail the gate while the size-order rule is off, which is the
default since 7 December 2026. The owner ruled that day that the gate is marked as passing for
now. Each of the two returns a program that fits its rows and fails held-out; with the rule
strict neither does. An impostor on any other spec fails the gate as before, and so does one of
these two when the rule is on.")

;;; ---------------------------------------------------------------------------------------------

(defun impostors (results)
  (loop for r in results when (eq :impostor (result-verdict r)) collect (result-name r)))

(format t "Gate X3: the 16-spec ladder~%")
(format t "kernel: ~a~%" (lisp-implementation-version))

(let ((specs (read-specs)) (t0 (get-internal-real-time)))
  (format t "specs ~d; rows per spec ~{~d~^ ~}; held-out rows per spec ~d~%" (length specs)
          (mapcar (lambda (s) (length (task-rows (spec-task s)))) specs)
          (length (spec-held-out (first specs))))

  ;; the solvers of the inverse row come from the operators' own tables (gate X2)
  (setf *solvers* (integer-solvers))
  (format t "solvers found from operator tables for the inverse row: ~d (~,2f s)~%~{   ~a~%~}"
          (length *solvers*) (seconds-since t0)
          (mapcar (lambda (s) (format nil "~a = c, for ~a: ~a" (solver-term s) (solver-unknown s) (solver-answer s)))
                  *solvers*))

  ;; 1. the gate's own run
  (let ((main (run-ladder specs :budget 400000000 :label "1. the gate's run")))
    (print-table main)
    (format t "~%~a~%" (summary-line main))
    (print-details main)
    (let ((sound (count-verdict main :sound))
          (claimed (+ (count-verdict main :underdetermined)
                      (count-verdict main :underdetermined-with-a-fit))))
      (format t "~%GATE X3~%")
      (format t "  held-out-sound programs: ~d of 16~%" sound)
      (format t "  reported as underdetermined by their rows: ~d (~{~a~^, ~})~%" claimed
              (loop for r in main
                    when (member (result-verdict r) '(:underdetermined :underdetermined-with-a-fit))
                      collect (result-name r)))
      (format t "  sound, counting a correct report of underdetermination as sound: ~d of 16 (the gate asks for 14; today's kernel has 7 to 10)~%"
              (+ sound claimed))
      (format t "  programs returned as answers that fit the rows and fail held-out: ~d~@[ (~{~(~a~)~^, ~})~]~%"
              (count-verdict main :impostor) (impostors main))
      (format t "  terms that a route offered and that did not meet their requirement: ~d~%" (kernel-offers-refused *kernel*))
      (format t "  conditionals accepted: ~d~:[, each confirmed like any other fit (the size-order rule is off)~;, each only after every smaller term without one was ruled out~]~%"
              (count-if (lambda (r)
                          (let ((p (outcome-program (result-outcome r))))
                            (and p (eq :solved (outcome-status (result-outcome r)))
                                 (search "(if " (format nil "~a" p)))))
                        main)
              *use-size-order*)
      ;; The gate asks for 14 of 16, "where a spec correctly reported as underdetermined by its
      ;; rows counts as sound". Whether a report is correct is not checked here: the count below
      ;; takes every such report as correct, which is the owner's reading (README, "Gate X3").
      ;; An impostor fails the gate, except one that the owner accepts for now
      ;; (*IMPOSTORS-ACCEPTED-FOR-NOW*).
      (let ((accepted (and (not *use-size-order*)
                           (intersection (impostors main) *impostors-accepted-for-now* :test #'string-equal))))
        (setf *gate-passed* (and (>= (+ sound claimed) 14)
                                 (null (set-difference (impostors main) accepted :test #'string-equal))
                                 (zerop (count-verdict main :defect)) (zerop (kernel-offers-refused *kernel*))))
        (format t "  ~:[FAILED~;passed~]~@[ for now, by the owner's ruling of 7 December 2026 that accepts the impostors of ~{~(~a~)~^ and ~} while the size-order rule is off~], taking each report of underdetermination as correct; with sound programs alone the count is ~d of 16~%"
                *gate-passed* (and *gate-passed* accepted) sound))))

  (unless *quick*
    ;; 2. how the count moves with the budget
    (format t "~%~%=== 2. Budget ===~%")
    (dolist (budget '(1000000 10000000 100000000 1000000000))
      (let ((results (run-ladder specs :budget budget :label (format nil "budget ~:d" budget))))
        (format t "~a~%" (summary-line results))
        (format t "   by spec: ~{~a~^ ~}~%"
                (mapcar (lambda (r) (format nil "~(~a~):~a" (result-name r)
                                            (ecase (result-verdict r)
                                              (:sound "ok") (:impostor "IMPOSTOR") (:unsolved "-")
                                              (:underdetermined "u") (:underdetermined-with-a-fit "u+")
                                              (:rejected-by-fuzzing "fz") (:defect "DEFECT"))))
                        results))))

    ;; 3. what each mechanism contributes
    (format t "~%~%=== 3. Ablations, at 400,000,000 cells ===~%")
    (flet ((ablate (label thunk)
             (let ((results (funcall thunk)))
               (format t "~a~%   ~a~%   not sound in this run: ~{~a~^; ~}~%" label (summary-line results)
                       (or (loop for r in results
                                 unless (member (result-verdict r) '(:sound))
                                   collect (format nil "~(~a~) ~(~a~)~@[ ~d/201~]" (result-name r)
                                                   (result-verdict r) (result-score r)))
                           '("nothing"))))))
      (ablate "each spec alone, with an empty library"
              (lambda () (run-ladder specs :ladder nil :label "no ladder")))
      (ablate "without projecting a requirement onto the columns that determine it"
              (lambda () (let ((*use-projection* nil)) (run-ladder specs :label "no projection of requirements"))))
      (ablate "without the inverse row"
              (lambda () (let ((*use-inverses* nil)) (run-ladder specs :label "no inverse row"))))
      (ablate "without the decode row"
              (lambda () (let ((*use-decode* nil)) (run-ladder specs :label "no decode row"))))
      (ablate "without the index row"
              (lambda () (let ((*use-index* nil)) (run-ladder specs :label "no index row"))))
      (ablate "without the scan row"
              (lambda () (let ((*use-scan* nil)) (run-ladder specs :label "no scan row"))))
      (ablate "without the evidence rule"
              (lambda () (let ((*use-evidence* nil)) (run-ladder specs :label "no evidence rule"))))
      (ablate "accepting the first fit, without confirming it against smaller terms"
              (lambda () (let ((*confirm-ratio* 0)) (run-ladder specs :label "no confirmation"))))
      (ablate "without the early comparison: a candidate is compared only once its level is stored"
              (lambda () (let ((*use-early-comparison* nil)) (run-ladder specs :label "no early comparison"))))
      (ablate "with each level in passes, ranked by type (this one adds a mechanism, and is off by default)"
              (lambda () (let ((*defer-mode* :types)) (run-ladder specs :label "passes by type")))))

    ;; 4. what the size-order rule costs, with and without the look-ahead. The rule is off by
    ;; default since 7 December 2026, so it is switched on for this section.
    (let ((*use-size-order* t))
      (format t "~%~%=== 4. The size-order rule and the look-ahead ===~%")
      (format t "With TRY in the grammar no spec of the ladder needs a conditional, so the rule is measured in two other ways.~%")
      (format t "~%(a) Five small tasks whose answer is a conditional, over + - * / mod < =. 'found' is the work at which the conditional first fitted and was held; 'accepted' is the work at which every smaller term without a conditional had been ruled out.~%")
      (flet ((rows-of (function inputs) (loop for input in inputs collect (list input (apply function input))))
             (stamp (outcome what)
               ;; the work recorded in the note that says the conditional was held, or accepted
               (let ((note (find-if (lambda (n) (search what n)) (outcome-notes outcome))))
                 (and note (parse-integer (remove #\, (subseq note (+ 4 (search ": at " note))
                                                              (search " cells" note))))))))
        (let ((pairs '((3 5) (5 3) (-2 4) (4 -2) (0 0) (7 7) (-3 -8) (-8 -3) (1 2) (2 1) (6 -6) (-6 6)
                       (9 1) (0 5) (5 0) (-1 -1)))
              (*grammar* '(+ - * / mod < =)) (*library* '()) (*solvers* '()))
          (format t "~10a ~38a ~9a ~12a ~8a ~14a ~8a~%" "task" "answer" "found" "accepted" "ratio" "no look-ahead" "saving")
          (loop for (name params rows)
                  in (list (list 'magnitude '((x0 :int)) (rows-of #'abs '((3) (-2) (0) (7) (-5) (1) (-1) (-9) (4) (-6))))
                           (list 'larger '((x0 :int) (x1 :int)) (rows-of #'max pairs))
                           ;; how far x0 falls short of x1. (This row was once CLAMP-LOW, the
                           ;; greater of x0 and x1 written another way: the same task as LARGER.)
                           (list 'shortfall '((x0 :int) (x1 :int)) (rows-of (lambda (x goal) (if (< x goal) (- goal x) 0)) pairs))
                           (list 'gap '((x0 :int) (x1 :int)) (rows-of (lambda (p q) (abs (- p q))) pairs))
                           (list 'safe-div '((x0 :int) (x1 :int))
                                 (rows-of (lambda (p q) (if (zerop q) 0 (floor p q))) pairs)))
                do (let* ((on (solve-task (read-task name params :int rows) :budget 400000000))
                          (off (let ((*use-lookahead* nil))
                                 (solve-task (read-task name params :int rows) :budget 400000000)))
                          (found (stamp on "is held under")) (accepted (stamp on "is accepted")))
                     (format t "~10a ~38a ~9:d ~12:d ~7,1fx ~14:d ~7,2fx~%" name (outcome-program on)
                             found accepted (/ accepted (max 1 found)) (stamp off "is accepted")
                             (/ (stamp off "is accepted") (max 1 accepted)))))))
      (format t "~%(b) shift-seq with TRY out of the grammar, alone, at 1,000,000,000 cells.~%")
      (let ((*grammar* (remove 'try *grammar*))
            (spec (find 'shift-seq specs :key (lambda (s) (task-name (spec-task s))))))
        (dolist (lookahead '(t nil))
          (let* ((*use-lookahead* lookahead) (*library* '())
                 (outcome (solve-task (spec-task spec) :budget 1000000000)))
            (format t "look-ahead ~:[off~;on~]: ~a, ~:d cells, ~,1f s~%~{   ~a~%~}" lookahead
                    (outcome-status outcome) (outcome-work outcome) (outcome-seconds outcome)
                    (remove-if-not (lambda (n) (or (search "held" n) (search "most a task may store" n)))
                                   (outcome-notes outcome))))))))
  (format t "~%total time ~,1f s~%" (seconds-since t0)))
(finish-output)
(sb-ext:exit :code (if *gate-passed* 0 1))

;;; Independent frames for constructing distinct problems, fitting
;;; eight observations and judging a returned program. The generator
;;; runs outside the learner. The reference pays only for execution.
(load "gates/common.lisp")
(in-package #:lisploop2)
(defvar *only-demand-tools* t)
(load (merge-pathnames "demand-check.lisp" *load-truename*))

(defvar *frame-random*)

(defun input-pool (kind)
  (let ((set (make-hash-table :test 'equalp)) (rows nil))
    (flet ((z () (- (random 15 *frame-random*) 7)))
      (loop until (= (length rows) 72) do
        (let ((r (if (member kind '(:straight :guard :divide))
                     (list (cons 's (z)) (cons 'x (z)))
                     (list (cons 'xs (coerce (loop repeat (random 7 *frame-random*) collect (z)) 'simple-vector))))))
          (unless (gethash r set)
            (setf (gethash r set) t)
            (push r rows)))))
    (nreverse rows)))

(defun target-stream (terms contexts slot pool)
  (let* ((all (coerce (loop for tm in terms append (loop for body in contexts for v from 0
                             collect (cons v tm))) 'simple-vector))
         (seen (make-hash-table :test 'equalp)) selected)
    (loop for i downfrom (1- (length all)) above 0 do
      (rotatef (svref all i) (svref all (random (1+ i) *frame-random*))))
    (loop for (v . tm) across all while (< (length selected) 64)
          for body = (fill-example (nth v contexts) slot tm)
          for out = (map 'simple-vector (lambda (r) (run-term body r)) pool)
          unless (some #'status-p out) do
            (let ((frame (subseq out 0 32)))
              (unless (gethash frame seen)
                (setf (gethash frame seen) t)
                (push (list v tm (subseq out 32 40) (subseq out 40)) selected))))
    (nreverse selected)))

(defun direct-first (p terms)
  (let ((work 0) (tested 0))
    (dolist (tm terms)
      (loop for (v . context) in (problem-variants p)
            for program = (fill-example context (problem-hole p) tm) do
        (incf tested)
        (when (every (lambda (row)
                       (multiple-value-bind (ok paid) (run-term program row)
                         (incf work (max 1 paid))
                         (eq ok t))) (problem-rows p))
          (return-from direct-first (values tm v work tested)))))
    (error "No solution in generative grammar")))

(defun trial-score (p tm start)
  (let ((program (fill-example (cdr (assoc start (problem-variants p))) (problem-hole p) tm)))
    (count-if (lambda (env) (eq (run-term program env) t)) (problem-rows p))))

(defun one-context-test (kind id leaves spec terms task check truth true-start)
  (multiple-value-bind (tm start paid tested) (direct-first task terms)
    (let ((size (round (term-size tm)))
          (score (trial-score check tm start)))
      (assert (= 8 (trial-score task tm start)))
      (loop for keep in '(nil t) for ledger = (make-ledger) do
        (multiple-value-bind (out forest) (demand-search task leaves (mapcar #'car spec) 7 ledger 100000000 :retain keep)
          (let ((proposed (demand-trial-program out)) (v (demand-trial-witness out)))
            (assert (and (eq (demand-trial-status out) :fit) (= (term-size proposed) size)
                         (= 8 (trial-score task proposed v))) ()
                    "Unexpected cost or proposal for ~a ~a, expected ~a at ~a got ~s" kind id tm size out)
            (requirement-row kind id (if keep 'keep 'reset) size score (trial-score check proposed v)
                             paid (ledger-total ledger) (ledger-count ledger :check) (ledger-count ledger :verify)
                             tested (demand-trial-tested out) (demand-trial-observed out) (demand-trial-new out)
                             (demand-trial-closed out) (demand-trial-skipped out) (forest-links forest)
                             (forest-calls forest) true-start truth start tm v proposed)))))))

(defun sample-context (kind)
  (multiple-value-bind (slot leaves spec old bodies) (demand-context kind)
    (declare (ignore old))
    (let ((terms (direct-syntax leaves spec (term-type slot) 7))
          (inputs (input-pool kind)))
      (loop for (v truth given hidden) in (target-stream terms bodies slot inputs)
            for id from 1
            for task = (demand-problem slot bodies (subseq inputs 32 40) given)
            for check = (demand-problem slot bodies (subseq inputs 40) hidden)
            do (one-context-test kind id leaves spec terms task check truth v))
      (finish-output))))

(defun run-context-sample ()
  (let ((*kernel* (fresh-kernel)) (*library* nil) (*frame-random* (sb-ext:seed-random-state 20261217))
        (*print-pretty* nil))
    (requirement-row 'context 'id 'method 'minimum 'reference-score 'score 'reference-paid 'paid 'check 'verify
                     'reference-trials 'trials 'queries 'new 'refutations 'skips 'edges 'calls
                     'true-start 'truth 'reference-start 'reference 'start 'proposal)
    (mapc #'sample-context '(:straight :guard :divide :fold :both :caught :prefix :lookup :keep :positions))))

(run-context-sample)

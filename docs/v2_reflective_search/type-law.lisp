;;; Count all complete trees up to each bound, then run the real parser
;;; on nontrivial columns. See "Which productions can still contribute
;;; to the requested output?" in protocol.md.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)
(setf *print-pretty* nil *print-case* :downcase *read-eval* nil)

(defparameter *finite-leaves*
  '((x :int) (y :int) (b :bool) (s (:seq :int)) (f (:fn (:int) :int))))
(defparameter *finite-goals* '(:int :bool (:seq :int) (:tuple :int :bool)))
(defun finite-grammar ()
  (flet ((add (name params type body)
           (define-entry (make-entry :name name :params params :returns type :program body))))
    (add 'up-z '((v :int)) :int '(+ v 1))
    (add 'join-z '((v :int) (w :int)) :int '(+ v w))
    (add 'test-z '((v :int)) :bool '(< v 1))
    (add 'flag-z '((b :bool)) :int '(if b 1 0))
    (add 'read-z '((s (:seq :int))) :int '(length s))
    (add 'copy-z '((v :int)) '(:seq :int) '(tabulate 2 (lambda (i) v)))
    (add 'pair-z '((v :int) (b :bool)) '(:tuple :int :bool) '(tuple v b))
    (add 'use-z '((p (:tuple :int :bool))) :bool '(right p))
    (add 'fn-z '((f (:fn (:int) :int)) (v :int)) :int '(call f v))))

(defun finite-count (ops inputs goal bound skip)
  ;; The finite grammar has only unary and binary productions.
  ;; Count exact-size trees by convolution, without merging values,
  ;; using the concrete typed productions. No distance calculation.
  (let ((memo (make-hash-table :test 'equal)))
    (labels ((trees (tp n)
               (let ((key (cons n tp)))
                 (or (gethash key memo)
                     (setf (gethash key memo)
                           (if (= n 1) (count tp inputs :test #'equal)
                               (loop for op in ops
                                     when (and (equal tp (op-res op))
                                               (not (and skip (funcall skip op n))))
                                       sum (join op (- n (round (price (op-name op)))))))))))
             (join (op n)
               (destructuring-bind (a &optional b) (op-args op)
                 (cond (b (loop for i from 1 below n sum (* (trees a i) (trees b (- n i)))))
                       ((plusp n) (trees a n))
                       (t 0)))))
      (loop for i from 1 to bound sum (trees goal i)))))

(defun finite-task (goal)
  (let ((fn '(lambda (v) (- 2 v))))
    (read-task 0 *finite-leaves* goal
               (loop for x from -2 to 3 for y in '(-2 1 4 1 5 0) for b = (evenp x)
                     for s in '(() () (2) (1 0 1) (5 8) (3 5 5 0))
                     for target = (cond ((eq goal :int) (+ x y 1))
                                        ((eq goal :bool) (not b))
                                        ((seq-type-p goal) (list (1+ x) (1+ x)))
                                        (t (list (+ x y) b)))
                     collect (list (list x y b s fn) target)))))

(defun finite-run (task names)
  (let* ((ledger (make-ledger)) (*search* (make-search-state :ledger ledger))
         (p (root-problem task (task-rows task)))
         (result (forest-search p names ledger 1000000 :max-size 6))
         (tm (witness-result-program result)))
    (assert (member (witness-result-status result) '(:fit :miss)))
    (when tm (assert (fits-rows-p tm task (task-rows task))))
    (list (witness-result-status result) (witness-result-rows result)
          (and tm (term->sexp tm)))))

(let* ((*kernel* (fresh-kernel)) (*library* nil)
       (tests (mapcar #'finite-task *finite-goals*))
       (all (mapcar #'second *finite-leaves*))
       (proof (fboundp 'context-limits))
       (bill (make-ledger)) (cases 0) (total 0) (empty 0))
  (finite-grammar)
  (dotimes (mask (ash 1 (length *library*)))
    (let* ((names (loop for n in *library* for i from 0 when (logbitp i mask) collect n))
           (ops (op-instances names all)))
      (dolist (costs (list nil '((join-z . 2) (copy-z . 3) (up-z . 2) (use-z . 2) (fn-z . 3))))
        (let ((*prices* costs))
          (loop for goal in *finite-goals* for task in tests do
            (when proof
              (dolist (inputs (list all (list :int) (list :bool '(:seq :int))))
                (loop for cap from 2 to 8 do
                  (let* ((skip (funcall 'context-limits ops goal cap bill))
                         (before (finite-count ops inputs goal cap nil))
                         (after (finite-count ops inputs goal cap skip)))
                    ;; The filtered language is a subset. Equality of
                    ;; finite counts proves equality of complete sets.
                    (assert (= before after))
                    (incf cases) (incf total before)
                    (when (zerop before) (incf empty))))))
            (x5-row t mask (if costs 2 1) goal (finite-run task names)))))))
  (when proof (format *error-output* "cases ~d empty ~d trees ~d~%" cases empty total)))


;;; Counting candidates across a higher-order call. The third input
;;; permits another assignment, then fails the length check.
(load "gates/common.lisp")
(in-package #:lisploop2)

(let* ((*kernel* (fresh-kernel)) (*library* nil) (*record* nil) (*search* (make-search-state))
       (tk (read-task 'anonymous '((x (:seq :int)) (y (:seq :int)) (z (:seq :int))) '(:seq :int)
                      '((((1 2) (8 7) (0)) (1 2)) (((3 4) (6 5) nil) (3 4))
                        (((6 7) (3 2) (2 1 5)) (6 7)) (((5 8 0) (8 4 9) (4)) (5 8 0)))))
       (entry (make-entry :name 'apply-one :params '((f (:fn (:int) :int)) (s (:seq :int)))
                          :program '(tabulate (length s) (lambda (i) (call f (at s i))))))
       (name (define-entry entry))
       (root (root-problem tk (task-rows tk)))
       (hits (pullback-ast-fiber root entry))
       (p (cdar hits)) (leaf (caar (problem-leaves p))))
  (assert (eq name 'apply-one))
  (assert (offer p leaf :alternatives 128))
  (finalize p)
  (format t "Bindings ~d, compatible subproblems ~d, offered choices 128, place at parent ~d~%"
          (length (injective-place-bindings (list (var 's '(:seq :int))) (task-params tk)))
          (length hits) (place p))
  (let* ((other (root-problem tk (task-rows tk)))
         (route (hof-library-route other)) (*stepping* other))
    (loop repeat 200 until (or (problem-held other) (eq :exhausted (funcall (route-step route) 50000))))
    (let ((held (problem-held other)))
      (format t "Root charge in bits ~a for ~a~%"
              (and held (- (problem-baseline other) (fit-evidence held)))
              (and held (term->sexp (fit-term held)))))))

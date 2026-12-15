;;; The mere presence of a policy must not spend a route's allowance.
;;; See "When a policy has nothing to say" in v2_reflective_search.md.
(load "load.lisp")
(in-package #:lisploop2)

(let* ((*kernel* (fresh-kernel)) (*library* nil) (*use-packed-witnesses* t)
       (*use-route-policy* t) (*use-scope-order* t) (*use-problem-memo* :task)
       (policy (kernel-route-policy *kernel*))
       (task (read-task 'step '((x :int)) :int
                        (loop for i from -8 to 8 collect (list (list i) (+ 6 i))))))
  (setf *print-pretty* nil)
  (define-entry (make-entry :name 'product :params '((x :int) (y :int)) :returns :int :program '(* x y)))
  (define-entry (make-entry :name 'diff :params '((x :int) (y :int)) :returns :int :program '(- x y)))
  (define-entry (make-entry :name 'sum :params '((x :int) (y :int)) :returns :int :program '(+ x y)))
  (define-entry (make-entry :name 'succ :params '((x :int)) :returns :int :program '(+ x 1)))
  (let* ((*scope-policy* (make-scope-policy :witness-only t :witnesses *library*))
         (base (solve-task task :budget 10000)) (cost (outcome-search-work base))
         (*search* (make-search-state)) (p (root-problem task (task-rows task)))
         (r (make-route :name :fold :cost (constantly 7) :targetless (constantly t))))
    (assert (eq (outcome-status base) :solved))
    (setf (problem-held p) (make-fit :size (1+ *max-size*) :term (outcome-program base)))
    (dolist (mode '(:absent :irrelevant :active))
      (case mode
        (:irrelevant (setf (gethash :unreachable policy) t))
        (:active (setf (gethash (cons nil :fold) policy) 17)))
      (format t "~a cost while holding large fit ~d~%" mode (effective-route-cost p r))
      (dolist (budget (list cost (1+ cost) (* 2 cost)))
        (let ((out (solve-task task :budget budget)))
          (format t "  ~d ~a ~a cells ~d witness ~a~%"
                  budget (outcome-status out)
                  (and (outcome-program out) (term->sexp (outcome-program out)))
                  (outcome-search-work out)
                  (let ((log (first (outcome-witnesses out))))
                    (list (getf log :status) (getf log :cells)))))))))

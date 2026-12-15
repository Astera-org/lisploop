;;; Positive memo answers carry the credit of the original problem.
(load "load.lisp")
(in-package #:lisploop2)

(defun flag-sample ()
  (let ((inputs '(() (t) (nil) (t nil nil nil) (nil nil t t) (nil nil nil t)
                  (t t t t) (nil t t t) (t t nil t) (nil t nil t) (t nil t t) (t t t nil))))
    (read-task 'flags '((xs (:seq :bool))) :bool
               (loop for x in inputs collect (list (list x) (car (last x)))))))

(defun verify-memo-credit ()
  (let* ((*kernel* (fresh-kernel)) (*record* nil) (*library* nil)
         (*grammar* '(= fold)) (*price-by-names* t) (*names-in-scope* (scope-names))
         (*use-problem-memo* t) (*use-prefix-fold* t)
         (ledger (make-ledger))
         (*search* (make-search-state :ledger ledger :alternates (make-hash-table :test 'eq)))
         (task (flag-sample)) (root (root-problem task (task-rows task)))
         (leaf (car (problem-leaves root))) (xs (car leaf)) (col (cdr leaf))
         (*stepping* root) (acc (bound-var 0 :bool)) (x (bound-var 1 :bool))
         (prev (prefix-fold-endomap root xs col))
         (p (make-prefix-fold-step root xs col prev acc x))
         (q (make-problem :label "local" :space (problem-space p) :depth 2 :type :bool
                          :leaves (problem-leaves p) :target (problem-target p)))
         (cold (copy-problem q)) (code (name-bits p x)))
    (assert (= (problem-n p) 2))
    (assert (<= (problem-baseline q) code))
    (assert (< code (problem-baseline p)))
    (assert (not (try-problem-memo p)))
    (assert (offer p x :place 1))
    (finalize p)
    (store-problem-memo p)
    (assert (not (offer cold x :place 1)))
    (format t "prefix ~a local ~a name ~a credit ~a independent ~a reused ~a~%"
            (problem-baseline p) (problem-baseline q) code (problem-evidence p)
            (or (held-term cold) :none) (and (try-problem-memo q) (problem-solution q)))
    (format t "mode aliases ~s~%"
            (let ((a (build-problem-memo-key p ledger)) (*use-prefix-fold* nil))
              (memo-keys-equal-p a (build-problem-memo-key p ledger))))))

(verify-memo-credit)

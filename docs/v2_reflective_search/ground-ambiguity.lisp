;;; Diagnostic only. Rival search occurs before independent judging.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-data.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)

(load (merge-pathnames "ambiguity.lisp" *load-truename*))

(defun ground-test (task sample i)
  (let* ((answer (solve-task task :budget 5000000))
         (tm (and (eq :solved (outcome-status answer)) (outcome-program answer))))
    (ambiguity-test task tm sample i (outcome-work answer) 5000000)))

(destructuring-bind (n support) (rest sb-ext:*posix-argv*)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*vocabulary* nil)
         (*use-packed-witnesses* t) (*joint-dictionary* t) (*use-problem-memo* :task)
         (shop (x5-workshop (parse-integer n) "rivals" 24 24 5000000 1000000 nil))
         (a (workshop-state shop)))
    (let* ((*use-order-transport* (equal support "both")) (*use-degree-transport* *use-order-transport*))
      (loop until (agenda-campaign a) do (assert (discovery-step shop))))
    (let* ((*library* (campaign-scope (agenda-campaign a)))
           (*scope-policy* (make-scope-policy :witnesses *library*))
           (*use-wake* nil) (*use-route-policy* nil) (*use-scope-order* nil)
           (*use-scope-guards* nil) (*solvers* nil) (*law-solvers* nil) (*use-laws* nil)
           (*use-clique-cuts* nil) (*use-dual-charts* nil) (*function-laws* nil))
      (format *error-output* "~s~%" (list :definitions (length *library*) :cells (ledger-total (agenda-ledger a))))
      (ambiguity-header)
      (loop for case across (workshop-validation shop) for i from 0 do
        (ground-test (validation-task case) :validation i))
      (finish-output)
      (loop for n from (agenda-catalog-size a) for i below 384 for case = (aref (workshop-cases shop) n) do
        (ground-test (learning-case-task case) :stream i)
        (when (zerop (mod i 32)) (finish-output) (compact-terms))))))

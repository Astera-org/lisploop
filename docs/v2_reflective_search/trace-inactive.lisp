;;; Observe the router in a disposable process. Keep its original
;;; price as the return value. Check both orders and the underlying
;;; panel results before attributing a difference to a price.
(defvar cl-user::*load-absent-only* t)
(load (merge-pathnames "inactive.lisp" *load-truename*))
(in-package #:lisploop2)

(defvar *choice-trace*)
(defun watch-choices (plain p r)
  (let ((cost (funcall plain p r)))
    (when (null (problem-parent p))
      (push (list (ledger-total (search-ledger *search*)) (route-name r) cost) *choice-trace*))
    cost))

(defun inspect-stage (a v targets)
  (let* ((*choice-trace* nil) (*open-calls* nil) (*use-hof-routes* nil)
         (*library* (deployed-names a))
         (trial (scoped-trial a (list v) 1000000 targets (make-ledger))))
    (list (car trial) (nreverse *choice-trace*))))

(defun why-position (file identity)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*record* nil)
         (*use-order-transport* t) (*use-degree-transport* t) (*use-packed-witnesses* t)
         (*stage-witnesses* t) (*refine-requirements* :select)
         (a (first (read-forms file)))
         (shop (x5-workshop (agenda-seed a) identity 24 24 5000000 1000000 a))
         (v (nth 45 (workshop-panel shop))) (control (list (four-input-control a t)))
         (plain #'effective-route-cost))
    (assert (= (agenda-seed a) 45247))
    (unwind-protect
        (progn
          (setf (symbol-function 'effective-route-cost)
                (lambda (p r) (watch-choices plain p r)))
          (let* ((base (inspect-stage a v nil)) (plus (inspect-stage a v control))
                 (diff (mismatch (second base) (second plus) :test #'equal)))
            (assert (and (equal plus (inspect-stage a v control)) (equal base (inspect-stage a v nil))))
            (loop for label in '(:base :unasked) for run in (list base plus)
                  for prices = (second run)
                  do (x5-row *standard-output* label (caar run) (cdar run) (length prices)
                             (or diff :none) (if diff (nth diff prices) :same)))))
      (setf (symbol-function 'effective-route-cost) plain))))

(apply #'why-position (rest sb-ext:*posix-argv*))

;;; Replay the actual scalar cache using the original panel order.
;;; Arguments are transport, packed, split, then any number of states.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-data.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)
(defvar *confirm-model* nil)

(defun price-recheck (state)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*vocabulary* nil) (*record* nil)
         (a (first (read-forms state))) (shop (make-workshop :state a :validation (x5-validation)))
         (old (agenda-model-price a)) (bill (make-ledger))
         (*confirm-model* (> (length old) (workshop-panel-size shop))))
    (when old
      (restore-workshop shop)
      (setf (agenda-model-price a) nil)
      (let ((new (with-workshop-model (shop) (price-model shop bill)))
            (panel (append (workshop-panel shop :model)
                           (when *confirm-model* (workshop-panel shop :deployment)))))
        (assert (= (length old) (length new) (length panel)))
        (loop for (x . c) in old for (y . d) in new for tk in panel do
          (x5-row t (pathname-name state) (position tk (workshop-validation shop)) x c y d))))))

(destructuring-bind (transport packed split &rest files) (rest sb-ext:*posix-argv*)
  (let ((*use-order-transport* (string= transport "1"))
        (*use-degree-transport* (string= transport "1"))
        (*use-packed-witnesses* (string= packed "1"))
        (*stage-witnesses* (string= split "1")))
    (declare (special *stage-witnesses* *use-packed-witnesses*))
    (x5-row t 'hour 'id 'status 'price 'rechecked 'actual)
    (mapc #'price-recheck files)))

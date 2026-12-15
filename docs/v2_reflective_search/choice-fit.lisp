;;; Separate calibration from scoring. Input for deployment contains
;;; only the type and flags of a problem, plus an opaque record key.
(load "gates/common.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)
(load (merge-pathnames "choice-features.lisp" *load-truename*))
(load (merge-pathnames "choice-rule.lisp" *load-truename*))

(defvar *base-choice* :native)

(defun price-chooser (size view method training inputs)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*record* nil)
         (cost (make-ledger)) (model (choose-fit view method training cost)))
    (x5-row *error-output* size view method (x5-bool (chooser-default model))
            (ledger-total cost) (choose-label model *base-choice*))
    (loop for (id sig bits) in inputs
          for before = (ledger-total cost)
          for act = (choose-run model sig bits cost)
          do (x5-row t size view method id (if act :archive *base-choice*) (- (ledger-total cost) before)))))

(destructuring-bind (data apply-to before) (rest sb-ext:*posix-argv*)
  (let ((*base-choice* (ecase (intern (string-upcase before) :keyword) (:native :native) (:bank :bank)))
        (*read-eval* nil) (inputs (read-forms apply-to)))
    (x5-row t 'n 'features 'method 'task 'view 'decision)
    (x5-row *error-output* 'n 'features 'method 'default 'fit 'model)
    (loop for (n . training) in (read-forms data) do
      (assert (= n (length training)))
      (price-chooser n :global :constant training inputs)
      (price-chooser n :signature :table training inputs)
      (dolist (view '(:flags :types :pull :words :full))
        (dolist (method '(:table :solve))
          (price-chooser n view method training inputs))))))

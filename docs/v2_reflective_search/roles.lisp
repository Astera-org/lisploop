;;; Loaded after the scoring functions of the frozen version. No editing
;;; of the training state on disk. Every comparison starts in a new VM.
(in-package #:lisploop2)

(defun use-role (a b)
  (assert (and (equal (agenda-identity a) (agenda-identity b))
               (= (agenda-seed a) (agenda-seed b))))
  (let ((v (agenda-vocab a)))
    (when v
      ;; RESTORE-WORKSHOP checks the original scope on restore. Save
      ;; the seed and rebuild once on the selected support instead.
      (setf (agenda-vocab a) nil))
    v))

(destructuring-bind (file general composed arm-name panel dir) (rest sb-ext:*posix-argv*)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*vocabulary* nil) (*read-eval* nil)
         (*record* nil) (*print-length* nil) (*print-level* nil)
         (*use-order-transport* nil) (*use-degree-transport* nil)
         (*use-packed-witnesses* t) (*stage-witnesses* t)
         (arm (intern (string-upcase arm-name) :keyword))
         (t0 (get-internal-real-time)) (a (first (read-forms file)))
         (g (first (read-forms general))) (w (first (read-forms composed)))
         (v (use-role a g))
         (shop (make-workshop :state a)) (restore (make-ledger)))
    (assert (and (equal (agenda-identity a) (agenda-identity w))
                 (= (agenda-seed a) (agenda-seed w))))
    (setf (agenda-active a) (agenda-active g)
          (agenda-composed a) (agenda-composed w))
    (restore-workshop shop restore)
    (assert (equal (x5-live-names a) (deployed-names a)))
    (when (and v (eq arm :full))
      (let* ((*library* (deployed-names a))
             (voc (build-vocabulary *library* :seed (getf v :seed))))
        (charge restore :vocabulary (vocabulary-cells voc))
        (when (equal *library* (getf v :scope))
          (assert (equalp (word-dictionary voc) (getf v :dictionary))))
        (setf (agenda-vocab a) v (workshop-vocabulary shop) voc)))
    (let ((prep (get-internal-real-time)) (restore-time (seconds-since t0)))
      (x5-control shop arm nil
                  (lambda ()
                    (x5-test (pathname dir) (equal panel "validation") 0 arm 5000000
                             restore-time (ledger-total restore) (x5-live-names a) prep))))))

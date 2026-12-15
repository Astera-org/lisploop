;;; Reference implementation for constructing and checking labels.
(in-package #:lisploop2)

(defun teacher-code (f)
  (if (getf f :case)
      (list (ecase (getf f :case) (:last 'fold) (:trace 'scan))
            (getf f :start) (list 'lambda '(s x) (getf f :body)) 'xs)
      (let ((start (getf f :left)) (step (list 'lambda '(s x) (getf f :right))))
        (ecase (getf f :kind)
          (:fold (list 'fold start step 'xs))
          (:call (list 'call step start 'y))
          (:each (list 'tabulate '(length xs) (list 'lambda '(i) (list 'call step start '(at xs i)))))))))

(in-package #:lisploop2)

(defun orders-panel (path)
  (loop for form in (read-forms path) for id from 0
        for sig = (fn-type (mapcar #'second (getf form :params)) (getf form :returns))
        do (assert (and (= id (getf form :name)) (= 16 (length (getf form :rows)))
                        (= 96 (length (getf form :checks)))))
           (setf (getf form :name) (format nil "orders-~5,'0d" id))
        collect (list sig 'goal form :checks)))

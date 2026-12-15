(in-package #:lisploop2)

(defun return-sig (form)
  (fn-type (mapcar #'second (getf form :params)) (getf form :returns)))

(defun return-sample (sets)
  (loop for file in sets append
    (loop for form in (read-forms (supply-path (format nil "x5/~a.sexp" file)))
          for role = (if (equal file "validation") :judging :held-out)
          for index from 0 do (assert (and (= 32 (length (getf form :rows)))
                                            (= 200 (length (getf form role)))))
          collect (list (return-sig form) index form role))))


(defun source-form (row calibration)
  (destructuring-bind (id sig &rest data) row
    (let* ((args (second sig))
           (params (loop for tp in args for i from 0 collect (list (intern (format nil "X~d" i)) tp)))
           (checks (if calibration (getf data :query) (append (getf data :ordinary) (getf data :longer))))
           (label (format nil "~a-~5,'0d" (if calibration "typed" "compose") id)))
      (assert (and (= 16 (length (getf data :given))) (= (if calibration 32 96) (length checks))))
      (list sig id (list :params params :returns (third sig) :rows (getf data :given)
                         :name label :checks checks) :checks))))

(defun typed-panel (sample calibration)
  (loop for form in (read-forms sample) collect (source-form form calibration)))

;;; Training reads only three files without names, recipes or final test rows.
(in-package #:lisploop2)

(defun x5-cases (filename offset)
  (with-open-file (in (supply-path filename))
    (let ((*read-eval* nil))
      (loop for row = (read in nil) while row
            for id from offset for task = (examples-from row)
            do (assert (and (getf row :more-rows) (getf row :judging)
                            (not (getf row :held-out)) (not (getf row :made-from))))
               (setf (task-name task) id)
            collect (make-learning-case :task task
                                        :oracle (task-rows (examples-from row :more-rows))
                                        :checks (task-rows (examples-from row :judging)))))))

(defun x5-validation ()
  (coerce (loop for row in (read-forms (supply-path "x5/validation.sexp"))
                for tk = (examples-from row)
                do (assert (and (getf row :judging) (not (getf row :held-out))))
                collect (make-validation :task tk :checks (task-rows (examples-from row :judging))))
          'vector))

(defun x5-workshop (seed identity panel-size batch-size budget trial-budget checkpoint)
  (let* ((catalog (x5-cases "x5/catalog.sexp" 0)) (n (length catalog))
         (cases (coerce (append catalog (x5-cases "x5/stream.sexp" n)) 'vector))
         (validation (x5-validation))
         (a (or checkpoint (initial-agenda seed identity n (length cases)))))
    (assert (and (= 1 (agenda-version a)) (equal identity (agenda-identity a))
                 (= seed (agenda-seed a)) (= n (agenda-catalog-size a))
                 (<= (* 3 panel-size) (length validation))))
    (restore-workshop
     (make-workshop :state a :cases cases :validation validation :panel-size panel-size
                    :batch-size batch-size :case-budget budget :trial-budget trial-budget))))

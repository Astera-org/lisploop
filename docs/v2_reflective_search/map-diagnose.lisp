;;; Compare a diagnostic replay to the original solver in the same
;;; executable. No trace fields or check examples can alter an answer.
(defvar cl-user::*load-map-rows-only* t)
(load (merge-pathnames "map-trials.lisp" *load-truename*))
(in-package #:lisploop2)

(defun position-replay (f n)
  (with-output-to-string (out) (solve-map-case out f n 1000000 nil)))

(defun trace-map-choices (f n)
  (let ((maps #'try-tabulate-maps) (read #'try-one-pullback) (small #'solve-map-subproblem)
        (before nil) (after nil) (enabled nil) (term nil))
    (flet ((paid () (ledger-total (search-ledger *search*))))
      (unwind-protect
          (progn
            (setf (symbol-function 'try-tabulate-maps)
                  (lambda (&rest args) (meter-maps maps args)))
            (setf before (position-replay f n))
            (setf (symbol-function 'try-tabulate-maps)
                  (lambda (&rest args)
                    (let ((prior enabled))
                      (setf enabled t)
                      (unwind-protect (meter-maps maps args) (setf enabled prior))))
                  (symbol-function 'try-one-pullback)
                  (lambda (&rest args)
                    (let ((prior term))
                      (setf term (cls-term (nth 10 args)))
                      (unwind-protect (apply read args) (setf term prior))))
                  (symbol-function 'solve-map-subproblem)
                  (lambda (&rest args)
                    (let ((start (paid)) (answer :interrupted))
                      (unwind-protect
                          (multiple-value-bind (p ev count) (apply small args)
                            (setf answer (and p (term->sexp p)))
                            (values p ev count))
                        (when enabled
                          (x5-row *standard-output* f n (and term (term->sexp term))
                                  (space-n (third args)) start (car (last args))
                                  (- (paid) start) answer))))))
            (setf after (position-replay f n)))
        (setf (symbol-function 'try-tabulate-maps) maps
              (symbol-function 'try-one-pullback) read
              (symbol-function 'solve-map-subproblem) small)))
    (assert (string= before after))
    (write-string after *standard-output*)))

(trace-map-choices :mirror 24)
(trace-map-choices :negative 6)

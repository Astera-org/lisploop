;;; Compare the byte streams under two releases. The :FN test checks
;;; selection of opaque identities only. No function is executed here.
(load "gates/common.lisp")
(in-package #:lisploop2)

(defun nested-source (n)
  (let ((rng (sb-ext:seed-random-state 419516)))
    (loop repeat n collect
      (map 'simple-vector
           (lambda (r)
             (declare (ignore r))
             (coerce (loop repeat 4 collect
                       (coerce (loop repeat 6 collect (- (random 15 rng) 7))
                               'simple-vector)) 'simple-vector))
           #(0 1 2)))))

(defun compare-draws (seeds)
  (let* ((*kernel* (fresh-kernel)) (*print-pretty* nil)
         (vars (list (var 'a :int) (var 'b :bool) (var 'g (gf 7))
                     (var 'h (fn-type '(:int) :bool))
                     (var 'j '(:seq (:tuple :int (:seq :int))))
                     (var 'u '(:seq (:seq (:seq :int)))) (var 'v '(:tuple :bool :int))))
         (observed (list (cons 'h '(f0 f1 f2)) (cons 'u (nested-source 12))
                         (cons 'a (list (- (ash 1 93)) -9 0 21 (ash 1 129)))
                         (cons 'j '(#() #((0 #(-19)) (2 #()) (3 #(1 6))) #((15 #(3)))))
                         (cons 'v '((nil 0) (t 1))))))
    (dolist (seed seeds)
      (dolist (like (list observed '((h f0) (u #() #(#()))) '((h f1 f2))))
        (let ((rng (sb-ext:seed-random-state seed)))
          (loop repeat 25 do
            (loop for v in vars do
              (format t "~s~%" (made-up-value (term-type v) rng (cdr (assoc (term-head v) like))))))
          (format t "~s~%" (random (ash 1 66) rng)))
        (dolist (row (made-up-rows vars 40 :like like :seed seed)) (format t "~s~%" row))))
    ;; Profile the generator alone. Do not time formatting.
    (let ((inputs (list (sixth vars))))
      (dotimes (i 4)
        (sb-ext:gc :full t)
        (let ((start (get-internal-run-time)) (allocated (sb-ext:get-bytes-consed)))
          (dotimes (j 12)
            (assert (= 200 (length (made-up-rows inputs 200 :like observed :seed (+ 991 j))))))
          (format *error-output* "~d ~d ~d~%" i
                  (round (* 1000000 (- (get-internal-run-time) start)) internal-time-units-per-second)
                  (- (sb-ext:get-bytes-consed) allocated)))))))

(compare-draws (loop for i below 32 collect (+ 1949 (* i 4787))))


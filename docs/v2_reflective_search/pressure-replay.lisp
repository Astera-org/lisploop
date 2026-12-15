;;; A matched, offline driver for a continuation on the independent
;;; X5 snapshot. Read no answers or previous timing measurements.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-data.lisp")
(in-package #:lisploop2)

(defun pressure-tail (shop n collect out)
  (let ((threshold (floor (sb-ext:dynamic-space-size) 5)))
    (loop repeat n do
      (let* ((bytes (sb-ext:get-bytes-consed)) (event (discovery-step shop))
             (before (sb-kernel:dynamic-usage)) (start (get-internal-run-time))
             (trigger (and collect (> before threshold))))
        (assert event)
        (when trigger (compact-terms))
        (let ((time (- (get-internal-run-time) start))
              (after (sb-kernel:dynamic-usage)) (allocated (- (sb-ext:get-bytes-consed) bytes)))
          (write event :stream out :readably t)
          (terpri out)
          (finish-output out)
          (format t "~d ~d ~d ~d ~d ~d~%" (getf event :step) before after allocated
                  (if trigger 1 0) (round (* 1000000 time) internal-time-units-per-second))
          (finish-output))))))

(destructuring-bind (file digest output count mode) (rest sb-ext:*posix-argv*)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*read-eval* nil)
         (*record* nil) (*vocabulary* nil) (*print-length* nil) (*print-level* nil)
         (*use-order-transport* t) (*use-degree-transport* t)
         (*use-packed-witnesses* t) (*stage-witnesses* t)
         (*placement-order* '(:witness :general)) (*acquisition-policy* :roots)
         (before (first (read-forms file)))
         (shop (x5-workshop 4057 digest 24 24 5000000 1000000 before)))
    (with-open-file (out output :direction :output :if-exists :error)
      (pressure-tail shop (parse-integer count) (equal mode "collect") out))))

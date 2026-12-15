;;; Same fields in the two service clients. The original solver
;;; has no deferred questions. Preserve its exact file format.
(in-package #:lisploop2)
(defvar *dependent-meter* nil)
(defparameter *required-tallies*
  '(:complete :conflict :limited :definition :depth :fault :fuel :scope :answers :entered :paid))
(defparameter *dependent-tallies*
  '(:considered :planning :started :split :required :satisfied :conflict :open :limited :paid))

(defun answer-titles ()
  (append *required-tallies*
          (when (eq *required-answers* :dependent)
            (assert (fboundp 'resolve-request))
            (loop for k in *dependent-tallies* collect (format nil "d-~(~a~)" k)))))

(defun answer-counts ()
  (append (loop for k in *required-tallies* collect (ledger-count *answer-meter* k))
          (when (eq *required-answers* :dependent)
            (loop for k in *dependent-tallies* collect (ledger-count *dependent-meter* k)))))


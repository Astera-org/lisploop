;;; Overlay on the WORKING copy: the confirmation clock as at HEAD (2e896cd).
(in-package #:lisploop2)
(defun set-confirm-limit (p)
  (let ((again (* *confirm-ratio* (max (problem-spent p) (problem-n p)))))
    (setf (fit-find-spent (problem-held p)) (problem-spent p)
          (fit-own (problem-held p)) again
          (problem-confirm-limit p) (+ (problem-spent p) again))))
(defun execute-route-step (p route budget before classes held sol)
  (let* ((step-budget
           (if (and (confirming-under-policy-p p) (not (funcall (route-own route))))
               (min budget (max (problem-n p) (- (policy-confirm-cap p route) (problem-spent p))))
               budget))
         (raw-predicted (if *record* (funcall (route-cost route))))
         (predicted (if *trace-steps* (effective-route-cost p route)))
         (prev-end (search-step-end *search*))
         (status (progn
                   (if (search-wakes *search*)
                       (setf (search-step-end *search*)
                             (min (or prev-end most-positive-fixnum) (+ before step-budget))))
                   (unwind-protect
                        (catch 'kw-step-pause (funcall (route-step route) step-budget))
                     (setf (search-step-end *search*) prev-end))))
         (spent (- (ledger-total (search-ledger *search*)) before)))
    (if *record*
        (record-step p route raw-predicted spent (- (search-classes *search*) classes) (eq status :exhausted)))
    (incf (problem-spent p) (max 1 spent))
    (when (and (problem-held p) (not (eq held (problem-held p))))
      (setf (problem-winner p) route)
      (set-confirm-limit p))
    (if (and (problem-solution p) (not (eq sol (problem-solution p))))
        (setf (problem-winner p) route))
    (if (eq status :exhausted) (setf (route-status route) :exhausted))
    (settle p)))

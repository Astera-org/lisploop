(in-package #:lisploop2)

;;; Lexicographic ranking of examples is independent of the rest of
;;; the solver. Every row of the original task still has to match.
(defvar *choice-words* nil)

(defun input-costs (p ledger)
  (let ((v (make-array (problem-n p) :initial-element 0)))
    (loop for (tm . xs) in (problem-leaves p) do
      (loop for x across xs for j from 0 do
        (emit-value x (term-type tm)
                    (lambda (width value)
                      (declare (ignore value))
                      (charge ledger :measure)
                      (incf (svref v j) width)))))
    v))

(defun matching-leaves (p ledger)
  (let ((hits (make-array (problem-n p) :initial-element 0)))
    (loop for (tm . xs) in (problem-leaves p) when (equal (term-type tm) (problem-type p)) do
      (loop for x across xs for y across (problem-target p) for j from 0 do
        (charge ledger :compare)
        (when (cell= x y) (incf (svref hits j)))))
    hits))

(defun possible-under-words (name n i inputs output ledger)
  (loop for j from 0 below (length (vocabulary-words *choice-words*))
        for index = (+ i (* n j))
        for want = (svref output index)
        for table = (gethash (cons name j) (vocabulary-tables *choice-words*))
        always (progn
                 (charge ledger :table)
                 (or (null table) (= want +other+)
                     (let ((codes (mapcar (lambda (xs) (svref xs index)) inputs)))
                       (or (member +other+ codes)
                           (logbitp want (gethash (labels-key codes) table +any-label+))))))))

(defun direct-explanations (p names ledger)
  (let ((hits (matching-leaves p ledger)) (n (problem-n p)) (type (problem-type p)))
    (flet ((profile (tp col)
             (multiple-value-bind (v cost) (column-signature *choice-words* col tp)
               (charge ledger :profile cost)
               v)))
      (let* ((args (loop for (tm . col) in (problem-leaves p)
                         for tp = (term-type tm) collect (cons tp (profile tp col))))
             (target (profile type (problem-target p))))
        (dolist (op (op-instances names (cons type (mapcar #'car args))))
          (when (equal type (op-res op))
            (let ((choices (loop for tp in (op-args op)
                                 collect (loop for (arg . vec) in args when (equal tp arg) collect vec))))
              (dolist (inputs (cartesian-product choices))
                (charge ledger :bind)
                (dotimes (i n)
                  (when (possible-under-words (op-name op) n i inputs target ledger)
                    (incf (svref hits i))))))))))
    hits))

(defun pick-graph-row (p names policy i ledger)
  (case policy
    (:rotate (charge ledger :choice) (mod (1+ i) (problem-n p)))
    (otherwise
     (let* ((bits (input-costs p ledger))
            (high (reduce #'max bits))
            (hits (ecase policy
                    (:small nil)
                    (:separate (matching-leaves p ledger))
                    (:words (direct-explanations p names ledger))))
            (best nil) (best-index nil))
       (loop for width across bits for j from 0
             for rank = (ecase policy
                          (:small width)
                          (:separate (if (zerop (svref hits j)) width (+ width high)))
                          (:words (* width (1+ (svref hits j)))))
             do (charge ledger :choice)
                (when (or (null best) (< rank best)) (setf best rank best-index j)))
       best-index))))

(defun reorder-graph-rows (p j ledger)
  (when (plusp j)
    (let* ((n (problem-n p)) (ids (concatenate 'simple-vector (list j) (remove j (iota-vector n)))))
      (charge ledger :move (* n (1+ (length (problem-leaves p)))))
      ;; This is a private root used only for this isolated proposal.
      (setf (problem-target p) (reindex ids (problem-target p))
            (problem-leaves p) (loop for (tm . xs) in (problem-leaves p)
                                     collect (cons tm (reindex ids xs)))))))

(defun choose-forest (i p names mode ledger budget size)
  (with-work-limit (ledger budget (make-witness-result))
    (let ((row (pick-graph-row p names mode i ledger)))
      (reorder-graph-rows p row ledger)
      (format *error-output* "~d ~d ~d~%" i row (ledger-total ledger))
      (forest-search p names ledger (remaining-work ledger budget) :max-size size))))

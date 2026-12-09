;;; Experiment A: is the hand-written determinization (only-position, kept-positions) what the
;;; store's own DEPENDENCY gives on the table of the operator, as REORIENT builds it for + - * / ?
;;; And can the kernel's own search then write the answer term and the guard of the solver?
;;;
;;;   sbcl --script exp_a_determinize.lisp SNAPSHOT/v2/gates/common.lisp [budget]
;;;
;;; Reads the kernel and changes nothing in it.

(load (second sb-ext:*posix-argv*))
(in-package #:lisploop2)
(setf *library* '())
(setf *solvers* (integer-solvers))
(defparameter *budget* (let ((b (third sb-ext:*posix-argv*))) (if b (parse-integer b) 20000000)))

(defvar *seed* 20261208)
(defun rnd (n)
  (setf *seed* (mod (+ (* *seed* 1103515245) 12345) 2147483648))
  (mod (ash *seed* -8) n))
(defun pool (count min-len max-len values)
  "COUNT different sequences of MIN-LEN to MAX-LEN integers below VALUES."
  (let ((seen (make-hash-table :test 'equalp)) (out '()))
    (loop while (< (length out) count)
          do (let ((s (coerce (loop repeat (+ min-len (rnd (1+ (- max-len min-len)))) collect (rnd values))
                              'simple-vector)))
               (unless (gethash s seen) (setf (gethash s seen) t) (push s out))))
    (nreverse out)))
(defun column (f rows) (map 'simple-vector f rows))
(defun plain (v) (if (vectorp v) (map 'list #'plain v) v))

(defun search-for (name params returns rows held)
  "Pose ROWS (each (inputs . output), kernel values) as a task, and score what is found on HELD."
  (let* ((task (read-task name params returns
                          (loop for (inputs . output) in rows
                                collect (list (mapcar #'plain inputs) (plain output)))))
         (outcome (progn (compact-terms) (solve-task task :budget *budget*)))
         (program (outcome-program outcome))
         (score (and program
                     (count-if (lambda (row) (cell= (cdr row) (ignore-errors (program-value program task row))))
                               held))))
    (format t "  ~a: ~(~a~), ~:d cells, ~,1f s~%    program ~a~%    right on ~a of ~d other rows of the table~%"
            name (outcome-status outcome) (outcome-work outcome) (outcome-seconds outcome)
            (or program (outcome-held outcome) "none") score (length held))
    (finish-output)))

(defun spread (rows count)
  "COUNT of ROWS, evenly spaced, and the rest."
  (let* ((n (length rows)) (step (max 1 (floor n count)))
         (taken (loop for row in rows for i from 0 when (and (zerop (mod i step)) (< (floor i step) count)) collect row)))
    (values taken (set-difference rows taken))))

;;; --- 1. at, solved for its index ---

(let* ((rows (loop for xs in (pool 60 1 6 4)
                   append (loop for j below (length xs) collect (list xs j (aref xs j)))))
       (n (length rows)))
  (multiple-value-bind (mask share)
      (dependency (column #'second rows) (list (column #'first rows) (column #'third rows)) n)
    (let ((agree (loop for (xs nil c) in rows for m across mask
                       count (eq (and m t) (not (none-p (only-position c xs)))))))
      (format t "~%1. c = (at k u), solved for u. Table: ~d rows (60 sequences, every index).~%" n)
      (format t "  dependency of u on (k, c): share ~,3f. Rows where its mask agrees with ONLY-POSITION: ~d of ~d~%"
              share agree n)
      (let ((determined (loop for (xs j c) in rows for m across mask when m collect (cons (list xs c) j)))
            (all (loop for (xs nil c) in rows for m across mask collect (cons (list xs c) (and m t)))))
        (multiple-value-bind (taken rest) (spread determined 12)
          (search-for 'at-answer '((k (:seq :int)) (c :int)) :int taken rest))
        (multiple-value-bind (taken rest) (spread all 16)
          (search-for 'at-guard '((k (:seq :int)) (c :int)) :bool taken rest))))))

;;; --- 2. gather under where, solved for what is kept: one row for each position of k ---

(defun increasing-subsets (n)
  (if (zerop n) (list '())
      (let ((rest (increasing-subsets (1- n))))
        (append rest (mapcar (lambda (s) (append s (list (1- n)))) rest)))))

(let* ((table (loop for xs in (pool 40 1 5 3)
                    append (loop for kept in (increasing-subsets (length xs))
                                 collect (list xs kept (coerce (loop for j in kept collect (aref xs j)) 'simple-vector)))))
       ;; the table unnested over the positions of k
       (rows (loop for (xs kept y) in table
                   append (loop for i below (length xs) collect (list xs y i (and (member i kept) t)))))
       (n (length rows)))
  (multiple-value-bind (mask share)
      (dependency (column #'fourth rows) (list (column #'first rows) (column #'second rows) (column #'third rows)) n)
    (let ((agree (loop for (xs y i nil) in rows for m across mask
                       count (eq (and m t) (not (none-p (aref (kept-positions y xs t) i)))))))
      (format t "~%2. c = (gather k (where (length k) keep)), solved for keep at each position i of k.~%")
      (format t "  Table: ~d rows of (k, kept), ~d rows unnested over positions.~%" (length table) n)
      (format t "  dependency of keep on (k, c, i): share ~,3f. Rows where its mask agrees with KEPT-POSITIONS: ~d of ~d~%"
              share agree n)
      (let ((determined (loop for (xs y i keep) in rows for m across mask when m collect (cons (list xs y i) keep)))
            (all (loop for (xs y i nil) in rows for m across mask collect (cons (list xs y i) (and m t)))))
        (multiple-value-bind (taken rest) (spread determined 24)
          (search-for 'keep-answer '((k (:seq :int)) (c (:seq :int)) (i :int)) :bool taken rest))
        (multiple-value-bind (taken rest) (spread all 24)
          (search-for 'keep-guard '((k (:seq :int)) (c (:seq :int)) (i :int)) :bool taken rest))))))

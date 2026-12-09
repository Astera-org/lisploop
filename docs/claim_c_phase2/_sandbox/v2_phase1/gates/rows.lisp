;;; Not a gate: what the decode, index and scan rows of the refinement table buy, each on small
;;; tasks made for it.
;;;
;;;   sbcl --dynamic-space-size 8000 --script gates/rows.lisp
;;;
;;; The 16 specs of gate X3 can all be solved without these three rows, so the ladder says
;;; little about them. Each task below is solved twice, with the row and without it, and each
;;; program returned is scored on 200 held-out inputs against the function the task was made
;;; from. There is no baseline for these tasks: the present kernel was not run on them.
;;; The task DIFFERENCES is a control: its answer is a tabulate, and it shows what the scan row
;;; costs where it cannot help.

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(in-package #:lisploop2)

(defun vec (&rest elements) (coerce elements 'simple-vector))

(defun running (function xs)
  "The sequence of the values FUNCTION(accumulator, element) takes along XS, starting from the first element."
  (let ((out (make-array (length xs))) (acc nil))
    (dotimes (i (length xs) out)
      (setf acc (if (zerop i) (svref xs 0) (funcall function acc (svref xs i))))
      (setf (svref out i) acc))))

;;; Each task: its name, the row it was made for, its parameters and result type, the function
;;; it is made from, the inputs of its rows, and the kind of held-out input to draw.
(defparameter *row-tasks*
  (list
   (list 'add-7 :decode '((x0 (:seq :int))) '(:seq :int)
         (lambda (xs) (map 'simple-vector (lambda (x) (+ x 7)) xs))
         '((()) ((3)) ((1 3)) ((4 -1 3)) ((2 2 -5 0))) :seq)
   (list 'times-5 :decode '((x0 :int)) :int
         (lambda (x) (* x 5))
         '((1) (2) (-3) (0) (7)) :int)
   (list 'zip-add :decode '((x0 (:seq :int)) (x1 (:seq :int))) '(:seq :int)
         (lambda (xs ys) (map 'simple-vector #'+ xs ys))
         '((() ()) ((3) (4)) ((1 3) (5 -5)) ((4 1 3) (1 1 1)) ((2 -2) (7 0))) :two-seqs)
   (list 'element :index '((x0 (:seq :int)) (x1 :int)) :int
         (lambda (xs i) (svref xs i))
         '(((3 4) 0) ((1 3) 1) ((4 1 3) 2) ((5 6 -7 8) 3) ((2 9) 0) ((6 -5 4) 1)) :seq-and-index)
   (list 'backwards :index '((x0 (:seq :int))) '(:seq :int)
         #'reverse
         '((()) ((3)) ((1 3)) ((4 -1 3)) ((5 6 7 8)) ((2 9))) :seq)
   (list 'rotate :index '((x0 (:seq :int)) (x1 :int)) '(:seq :int)
         (lambda (xs k) (let ((n (length xs)))
                          (coerce (loop for i below n collect (svref xs (mod (+ i k) n))) 'simple-vector)))
         '(((3 4) 0) ((1 3) 1) ((4 1 3) 2) ((5 6 -7 8) 1) ((2 9 4) 1) ((6 5 4 3 2) 3) ((7) 0) ((1 2 3) 0))
         :seq-and-index)
   (list 'running-sum :scan '((x0 (:seq :int))) '(:seq :int)
         (lambda (xs) (running #'+ xs))
         '((()) ((3)) ((1 3)) ((4 -1 3)) ((5 6 7 8)) ((2 9))) :seq)
   (list 'running-max :scan '((x0 (:seq :int))) '(:seq :int)
         (lambda (xs) (running #'max xs))
         '((()) ((3)) ((1 3)) ((4 1 3)) ((5 2 7 6)) ((2 9 1)) ((8 3)) ((-4 -7 -2)) ((-6))) :seq)
   (list 'differences :tabulate '((x0 (:seq :int))) '(:seq :int)
         (lambda (xs) (coerce (loop for i below (length xs)
                                    collect (if (zerop i) (svref xs 0) (- (svref xs i) (svref xs (1- i)))))
                              'simple-vector))
         '((()) ((3)) ((1 3)) ((4 1 3)) ((5 6 7 8)) ((2 9))) :seq)))

(defun random-seq (state &optional (shortest 0))
  (coerce (loop repeat (+ shortest (random (- 8 shortest) state)) collect (- (random 19 state) 9))
          'simple-vector))

(defun held-out-inputs (kind count)
  "COUNT inputs of the given kind, as lists of kernel values, the same for every run."
  (let ((state (sb-ext:seed-random-state 20261130)))
    (loop repeat count
          collect (ecase kind
                    (:int (list (- (random 41 state) 20)))
                    (:seq (list (random-seq state)))
                    (:two-seqs (let ((xs (random-seq state)))
                                 (list xs (coerce (loop repeat (length xs) collect (- (random 19 state) 9))
                                                  'simple-vector))))
                    (:seq-and-index (let ((xs (random-seq state 1)))
                                      (list xs (random (length xs) state))))))))

(defun as-data (value) (if (vectorp value) (coerce value 'list) value))

(defun make-row-task (name params returns function inputs)
  (read-task name params returns
             (loop for input in inputs
                   for values = (mapcar (lambda (v) (if (listp v) (coerce v 'simple-vector) v)) input)
                   collect (list input (as-data (apply function values))))))

(defun sound-count (program task function held-out)
  (count-if (lambda (inputs)
              (cell= (apply function inputs) (program-value program task (cons inputs nil))))
            held-out))

(format t "What three rows of the refinement table buy. Each task is solved with the row and without it, at up to 400,000,000 cells, and each program is scored on 200 held-out inputs.~%")
(setf *solvers* (integer-solvers))
(loop for (name row params returns function inputs kind) in *row-tasks*
      do (let ((held-out (held-out-inputs kind 200)))
           (format t "~%~a (made for the ~(~a~) row; ~d rows)~%" name row (length inputs))
           (dolist (use '(t nil))
             (let* ((*library* '())
                    (*use-decode* (if (eq row :decode) use *use-decode*))
                    (*use-index* (if (eq row :index) use *use-index*))
                    (*use-scan* (if (member row '(:scan :tabulate)) use *use-scan*))
                    (task (make-row-task name params returns function inputs))
                    ;; The search is run twice and the faster time is printed. The first search
                    ;; of a process to reach a given size also pays for the heap to grow, and
                    ;; that made whichever setting ran first look two to three times slower.
                    (outcome (let ((first (progn (compact-terms) (solve-task task :budget 400000000)))
                                   (second (progn (compact-terms) (solve-task task :budget 400000000))))
                               (assert (= (outcome-work first) (outcome-work second)))
                               (if (< (outcome-seconds first) (outcome-seconds second)) first second)))
                    (program (outcome-program outcome)))
               (format t "   ~:[without the ~(~a~) row~;with every row   ~*~]: ~a, ~:d cells, ~,2f s~@[, held-out ~d/200~]~%      ~a~%"
                       use (if (eq row :tabulate) :scan row) (outcome-status outcome) (outcome-work outcome)
                       (outcome-seconds outcome)
                       (and program (sound-count program task function held-out))
                       (or program "no program"))))))

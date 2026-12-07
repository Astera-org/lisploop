;;; Experiment 2 (docs/reflection.md §3.2):
;;; CADET-Style Incremental Determinization (*none* + Unique-Consequence Subspaces)
;;; vs. v2's default search (leftmost alignment + target-less forward checking).
;;;
;;; Usage:
;;;   sbcl --noinform --dynamic-space-size 3000 --script docs/reflection/exp2-cadet-determinize.lisp

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(in-package #:lisploop2)

(defun rightmost-alignment (short long)
  "The positions of LONG whose elements, in order, are SHORT: each as far right as it can be."
  (let ((k (1- (length short))) (found '()))
    (loop for j downfrom (1- (length long)) to 0
          do (when (and (>= k 0) (cell= (svref long j) (svref short k)))
               (push j found)
               (decf k)))
    found))

(defun select-unique-consequences (wanted-seq input-seq ledger)
  "Exact CADET determinization for selection: returns a vector over positions of INPUT-SEQ holding
T where a position is in EVERY valid alignment, NIL where it is in NO valid alignment, and *NONE*
where alignments disagree. Computed in 2 linear passes via [L[k], R[k]] intervals."
  (let* ((n (length input-seq))
         (m (length wanted-seq))
         (left (coerce (leftmost-alignment wanted-seq input-seq) 'simple-vector))
         (right (coerce (rightmost-alignment wanted-seq input-seq) 'simple-vector))
         (out (make-array n :initial-element nil)))
    (charge ledger :determinize (* 2 n))
    (dotimes (j n out)
      (let ((forced-true nil) (can-be-true nil))
        (dotimes (k m)
          (let ((lk (svref left k)) (rk (svref right k)))
            (when (and (= lk j) (= rk j)) (setf forced-true t can-be-true t))
            (when (and (<= lk j rk) (cell= (svref input-seq j) (svref wanted-seq k)))
              (setf can-be-true t))))
        (setf (svref out j)
              (cond (forced-true t)
                    ((not can-be-true) nil)
                    (t *none*)))))))

(defun index-unique-consequences (target-col seq-col ledger)
  "Exact CADET determinization for (AT xs ?j) = target: returns a vector over rows holding j0 when
TARGET-COL[r] occurs at a unique index j0 in SEQ-COL[r], and *NONE* when it occurs multiple times."
  (let* ((n (length target-col))
         (out (make-array n :initial-element *none*)))
    (dotimes (r n out)
      (let ((want (svref target-col r))
            (xs (svref seq-col r))
            (hits '()))
        (charge ledger :determinize (length xs))
        (dotimes (j (length xs))
          (when (cell= want (svref xs j)) (push j hits)))
        (when (= 1 (length hits))
          (setf (svref out r) (first hits)))))))

(defvar *use-determinize* nil)

(defun determinized-index-route (p leaf)
  (destructuring-bind (xs . column) leaf
    (let ((target (problem-target p))
          (space (problem-space p))
          (slot (hole '?j :int)))
      (sub-route
       :det-index p (+ (price 'at) (term-size xs))
       (lambda ()
         (let* ((det (index-unique-consequences target column (search-ledger *search*)))
                (mask (map 'simple-vector (lambda (v) (not (none-p v))) det)))
           (when (>= (count t mask) 3)
             (multiple-value-bind (sub-space back) (subspace space mask :name :det-index)
               (make-problem
                :label "index, determinized" :space sub-space :type :int
                :leaves (pulled-leaves back (problem-leaves p))
                :bound (pulled-leaves back (problem-bound p))
                :depth (problem-depth p) :hole slot
                :construct (pull-back p (app 'at xs slot))
                :target (reindex back det))))))
       (lambda (sub)
         (offer p (app 'at xs (problem-solution sub))
                :strict t :evidence (or (problem-evidence sub) 0)))))))

(defun determinized-select-route (p leaf unnest)
  (destructuring-bind (xs . column) leaf
    (let ((target (problem-target p))
          (index (bound-var (problem-depth p) :int)))
      (sub-route
       :det-select p (+ (price 'gather) (price 'where) (price 'length) (* 2 (term-size xs)))
       (lambda ()
         (multiple-value-bind (positions home index-column) (funcall unnest)
           (when (plusp (space-n positions))
             (let* ((per-row (map 'simple-vector
                                  (lambda (w s)
                                    (select-unique-consequences w s (search-ledger *search*)))
                                  target column))
                    (det (map 'simple-vector #'svref (reindex home per-row) index-column))
                    (mask (map 'simple-vector (lambda (v) (not (none-p v))) det))
                    (slot (hole '?keep :bool)))
               (when (and (< (count t mask) (space-n positions))
                          (>= (count t mask) 4))
                 (multiple-value-bind (det-space back) (subspace positions mask :name :det-select)
                   (make-problem
                    :label "keep, determinized" :space det-space :type :bool
                    :leaves (pulled-leaves back (cons (cons index index-column)
                                                      (pulled-leaves home (problem-leaves p))))
                    :bound (pulled-leaves back (pulled-leaves home (problem-bound p)))
                    :depth (1+ (problem-depth p)) :hole slot
                    :construct (pull-back p (app 'gather xs (app 'where (app 'length xs)
                                                                 (lam (list index) slot))))
                    :target (reindex back det))))))))
       (lambda (sub)
         (offer p (app 'gather xs (app 'where (app 'length xs)
                                       (lam (list index) (problem-solution sub))))
                :evidence (or (problem-evidence sub) 0)))))))

(let ((orig-make-routes #'make-routes))
  (setf (fdefinition 'make-routes)
        (lambda (p)
          (let ((routes (funcall orig-make-routes p)))
            (when (and *use-determinize* (problem-target p) (values-only-p (problem-target p)))
              (let ((type (problem-type p)) (target (problem-target p)))
                (dolist (leaf (sequence-leaves p type))
                  (when (every (lambda (y s) (find y s :test #'cell=)) target (cdr leaf))
                    (setf routes (append routes (list (determinized-index-route p leaf))))))
                (when (and (seq-type-p type) (< (problem-depth p) 2) (equal (second type) :int))
                  (dolist (leaf (sequence-leaves p :int))
                    (when (every #'subsequence-p target (cdr leaf))
                      (let* ((made nil)
                             (lengths (map 'simple-vector #'length (cdr leaf)))
                             (unnest (lambda ()
                                       (values-list
                                        (or made (setf made (multiple-value-list
                                                             (explode (problem-space p) lengths
                                                                      :name :det-positions))))))))
                        (setf routes (append routes (list (determinized-select-route p leaf unnest))))))))))
            routes))))

(defun make-det-tasks ()
  (let ((rng (sb-ext:seed-random-state 20261204)))
    (flet ((rand-seq (min-len max-len &optional (span 4))
             (loop repeat (+ min-len (random (1+ (- max-len min-len)) rng))
                   collect (- (random (1+ (* 2 span)) rng) span)))
           (build-task (name params ret fn row-gen &key (rows 8) (held 200))
             (let* ((train (loop repeat rows for ins = (funcall row-gen)
                                 collect (list ins (apply fn ins))))
                    (test (loop repeat held for ins = (funcall row-gen)
                                collect (list ins (apply fn ins))))
                    (tk (read-task name params ret train))
                    (types (mapcar #'term-type (task-params tk))))
               (list name tk
                     (loop for (ins out) in test
                           collect (cons (mapcar #'read-value ins types)
                                         (read-value out (task-returns tk))))))))
      (list
       (build-task 'drop_first_2 '((xs (:seq :int))) '(:seq :int)
                   (lambda (xs) (subseq xs (min 2 (length xs))))
                   (lambda () (list (rand-seq 3 7 3))))
       (build-task 'drop_first_3 '((xs (:seq :int))) '(:seq :int)
                   (lambda (xs) (subseq xs (min 3 (length xs))))
                   (lambda () (list (rand-seq 4 8 3))))
       (build-task 'second_half '((xs (:seq :int))) '(:seq :int)
                   (lambda (xs) (subseq xs (floor (length xs) 2)))
                   (lambda () (list (rand-seq 4 8 3))))
       (build-task 'keep_after_k '((xs (:seq :int)) (k :int)) '(:seq :int)
                   (lambda (xs k)
                     (loop for x in xs for j from 0 when (< k j) collect x))
                   (lambda () (list (rand-seq 4 8 3) (random 4 rng))))
       (build-task 'keep_gt_first '((xs (:seq :int))) '(:seq :int)
                   (lambda (xs) (loop for x in xs when (> x (first xs)) collect x))
                   (lambda () (list (rand-seq 4 8 4))))
       (build-task 'keep_gt_index '((xs (:seq :int))) '(:seq :int)
                   (lambda (xs) (loop for x in xs for j from 0 when (> x j) collect x))
                   (lambda () (list (rand-seq 4 8 4))))
       (build-task 'last_elem '((xs (:seq :int))) ':int
                   (lambda (xs) (car (last xs)))
                   (lambda () (list (rand-seq 3 7 3))))
       (build-task 'penultimate '((xs (:seq :int))) ':int
                   (lambda (xs) (nth (- (length xs) 2) xs))
                   (lambda () (list (rand-seq 3 7 3))))
       (build-task 'third_from_end '((xs (:seq :int))) ':int
                   (lambda (xs) (nth (- (length xs) 3) xs))
                   (lambda () (list (rand-seq 4 8 3))))
       (build-task 'fourth_from_end '((xs (:seq :int))) ':int
                   (lambda (xs) (nth (- (length xs) 4) xs))
                   (lambda () (list (rand-seq 5 9 3))))
       (build-task 'mid_elem '((xs (:seq :int))) ':int
                   (lambda (xs) (nth (floor (length xs) 2) xs))
                   (lambda () (list (rand-seq 3 8 3))))
       (build-task 'ctrl_add_len '((xs (:seq :int))) ':int
                   (lambda (xs) (+ (first xs) (length xs)))
                   (lambda () (list (rand-seq 2 7 4))))
       (build-task 'ctrl_inc_all '((xs (:seq :int))) '(:seq :int)
                   (lambda (xs) (mapcar #'1+ xs))
                   (lambda () (list (rand-seq 2 7 4))))))))

(let ((suite (make-det-tasks))
      (*solvers* (base-integer-solvers)))
  (format t "=== Experiment 2: CADET Partial Determinization (budget 20M cells, no library) ===~%")
  (format t "~18a | ~24a | ~24a | ~a~%" "Task" "v2 Default" "CADET Determinized" "Speedup / Program")
  (format t "~95,,,'-a~%" "")
  (let ((base-sound 0) (base-imp 0) (base-cells 0)
        (det-sound 0) (det-imp 0) (det-cells 0))
    (dolist (item suite)
      (destructuring-bind (name tk held-out) item
        (flet ((run-arm (det-flag)
                 (compact-terms)
                 (let* ((*library* '())
                        (*use-determinize* det-flag)
                        (out (solve-task tk :budget 20000000))
                        (prog (outcome-program out))
                        (hits (and prog
                                   (count-if (lambda (r) (cell= (cdr r) (program-value prog tk r)))
                                             held-out)))
                        (v (verdict out hits (length held-out))))
                   (list v (outcome-work out) prog))))
          (destructuring-bind (v0 w0 p0) (run-arm nil)
            (declare (ignore p0))
            (destructuring-bind (v1 w1 p1) (run-arm t)
              (when (eq v0 :sound) (incf base-sound))
              (when (eq v0 :impostor) (incf base-imp))
              (incf base-cells w0)
              (when (eq v1 :sound) (incf det-sound))
              (when (eq v1 :impostor) (incf det-imp))
              (incf det-cells w1)
              (format t "~18a | ~10a ~12:d | ~10a ~12:d | ~6,1fx  ~a~%"
                      name v0 w0 v1 w1 (/ (float w0) (max 1 w1)) (or p1 "-")))))))
    (format t "~95,,,'-a~%" "")
    (format t "TOTAL (~2d tasks)   | sound ~2d imp ~d ~10:d | sound ~2d imp ~d ~10:d | ~6,2fx overall~%"
            (length suite) base-sound base-imp base-cells det-sound det-imp det-cells
            (/ (float base-cells) (max 1 det-cells)))))

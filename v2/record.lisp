(in-package #:lisploop2)

;;; The record of a search, as spaces of the store (plan section 7.4).
;;;
;;; While *RECORD* holds a RECORD, MAKE-PROBLEM adds each problem as it is posed and STEP-PROBLEM
;;; adds each step as it ends. DERIVATION gives what was written as two spaces.
;;;
;;; The problems: one row for each problem posed, in the order they were posed. This is the
;;; derivation space of the plan. Its columns:
;;;   parent       (:row problems)  the problem in whose step this one was posed. A root has none.
;;;   construct    (:term :bool)    how it was posed: the parent's requirement with the construct
;;;                                 chosen there in its hole. A root has none.
;;;   requirement  (:term :bool)    what it must make true: a term with holes
;;;   rows         :int             the rows of its space
;;;   context      :int             the size of its context: the number of its leaves
;;;   spent        :int             the work spent under it
;;;   classes      :int             the classes that were stored during its steps: the sum of
;;;                                 CLASSES over them, gathered along the map PROBLEM
;;;   outcome      :int             0 the search ended with it still open, 1 solved, 2 every route
;;;                                 came to an end, 3 closed as not determined by its rows
;;;   answer       (:term :bool)    the requirement with the accepted term in its hole. An
;;;                                 unsolved problem has none.
;;;   bits         :int             the bits of the best description of its wanted column: the
;;;                                 best one found without an answer, less the evidence of the
;;;                                 answer once there is one. A problem without a wanted column
;;;                                 has none.
;;;
;;; The steps: one row for each step of the scheduler, in the order the steps ended. The step of
;;; a problem contains the steps of the sub-problem that its route advanced, so the work of a
;;; search is the sum of SPENT over the steps of its root problem. Its columns:
;;;   problem      (:row problems)  the problem it was a step of
;;;   route        :int             the route that was stepped, as its number in *ROUTE-NAMES*.
;;;                                 There is none where making the routes closed the problem.
;;;   predicted    :int             what the route said the step would cost. As for ROUTE.
;;;   spent        :int             what it cost
;;;   classes      :int             the classes stored during it
;;;   ended        :bool            true when the route had nothing left to try after it
;;;
;;; PARENT and PROBLEM are maps (store.lisp). PARENT is an endomap, and it is not total. A cell
;;; that has nothing to hold is a fault, as it is anywhere in the store.

(defparameter *route-names*
  '(:leaf :tabulate :scan :fold :aggregate :aligned :select :where :index :tuple :reorient)
  "The names of the routes, in the order of their numbers in the record of a search.")

(defstruct record
  "What searches have written. LIVE and FRESH are the problems and the steps of the search in
hand, most recent first. SETTLE-RECORD turns them into rows of cells and adds those to PROBLEMS
and STEPS, after which the record no longer holds a problem or its banks."
  (live '()) (fresh '())
  (problems (make-array 0 :adjustable t :fill-pointer 0))
  (steps (make-array 0 :adjustable t :fill-pointer 0)))

(defun record-problem (p) (push p (record-live *record*)))

(defun record-step (p route predicted spent classes ended)
  (push (list p route predicted spent classes ended) (record-fresh *record*)))

(defun no-cell (column) "The cell of a row that has nothing to hold in COLUMN." (make-fault column nil))

(defun problem-cells (p)
  "The row of the problem P: its cells, in the order of the columns of the problems, without the
one that is computed from the steps."
  (let ((baseline (problem-baseline p)) (evidence (problem-evidence p)) (parent (problem-parent p)))
    (vector (or (and parent (problem-row parent)) (no-cell 'parent))
            (or (problem-construct p) (no-cell 'construct))
            (problem-requirement p)
            (problem-n p)
            (length (problem-leaves p))
            (problem-spent p)
            (cond ((problem-solution p) 1) ((problem-undetermined p) 3) ((problem-exhausted p) 2) (t 0))
            (if (problem-solution p) (solved-requirement p) (no-cell 'answer))
            (cond ((null baseline) (no-cell 'bits))
                  ((and (problem-solution p) evidence) (ceiling (- baseline evidence)))
                  (t (ceiling baseline))))))

(defun route-number (route)
  (let ((name (route-name route)))
    (or (position (if (consp name) (first name) name) *route-names*)
        (error "The route ~s has no number in *ROUTE-NAMES*" name))))

(defun settle-record (record)
  "Turn the problems and the steps of the search in hand into rows of cells. A problem that an
earlier search wrote and this one stepped again has its row written again."
  (let ((rows (record-problems record)))
    (dolist (p (reverse (record-live record)))
      (setf (problem-row p) (length rows))
      (vector-push-extend nil rows))
    (dolist (step (reverse (record-fresh record)))
      (destructuring-bind (p route predicted spent classes ended) step
        (pushnew p (record-live record))
        (vector-push-extend (vector (problem-row p)
                                    (if route (route-number route) (no-cell 'route))
                                    (if route predicted (no-cell 'predicted))
                                    spent classes ended)
                            (record-steps record))))
    (dolist (p (record-live record))
      (setf (aref rows (problem-row p)) (problem-cells p)))
    (setf (record-live record) '() (record-fresh record) '())
    record))

(defun derivation (record)
  "The record as two spaces (see the head of this file). Returns the space of the problems, its
columns, the space of the steps, and its columns. Each set of columns is an alist from a variable
to its column, as the leaves of a problem are, so that a bank or a problem can be given them."
  (settle-record record)
  (let ((problems (make-space (length (record-problems record)) :name :problems))
        (steps (make-space (length (record-steps record)) :name :steps)))
    (flet ((columns (rows names types)
             (loop for name in names for type in types for k from 0
                   collect (cons (var name type)
                                 (map 'simple-vector (lambda (row) (svref row k)) rows)))))
      (let* ((of-steps (columns (record-steps record)
                                '(problem route predicted spent classes ended)
                                (list (row-of problems) :int :int :int :int :bool)))
             (of-problems (columns (record-problems record)
                                   '(parent construct requirement rows context spent outcome answer bits)
                                   (list (row-of problems) (term-of :bool) (term-of :bool) :int :int :int :int
                                         (term-of :bool) :int)))
             ;; each problem gathers the classes of its steps along the map, and they are added up
             (classes (map 'simple-vector (lambda (counts) (reduce #'+ counts))
                           (collect-along (cdr (first of-steps)) (space-n problems)
                                          (cdr (fifth of-steps))))))
        (values problems
                (append (subseq of-problems 0 6) (list (cons (var 'classes :int) classes))
                        (subseq of-problems 6))
                steps of-steps)))))

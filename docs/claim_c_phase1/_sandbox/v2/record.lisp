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
;;;   path         :int             its coded parent (construct . hole) chain in RECORD-PATHS (0 at root)
;;;   sig          :int             30-bit universal IO and *VOCABULARY* word-invariant bitmask
;;;   reason       :int             why it closed, as its number in *REASON-NAMES*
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
;;; that has nothing to hold is NONE (values.lisp). It is not a fault: nothing failed there.

(defparameter *route-names*
  '(:leaf :tabulate :scan :fold :aggregate :aligned :select :where :index :tuple :project :law)
  "The names of the routes, in the order of their numbers in the record of a search. A new route
is added at the end, so that the others keep their numbers.")

(defparameter *reason-names*
  '(:solved :empty-fiber :word-refuted :underdetermined :cutoff)
  "Why a problem in :PROBLEMS closed or ended, in the order of its numbers in REASON.")

(defstruct record
  "What searches have written. LIVE and FRESH are the problems and the steps of the search in
hand, most recent first. SETTLE-RECORD turns them into rows of cells and adds those to PROBLEMS
and STEPS, after which the record no longer holds a problem or its banks."
  (live '()) (fresh '())
  (problems (make-array 0 :adjustable t :fill-pointer 0))
  (steps (make-array 0 :adjustable t :fill-pointer 0))
  (paths (make-array 1 :adjustable t :fill-pointer 1 :initial-element '()))
  (path-ids (let ((table (make-hash-table :test 'equal))) (setf (gethash '() table) 0) table))
  (work 0))

(defun record-problem (p) (push p (record-live *record*)))

(defun record-step (p route predicted spent classes ended)
  (push (list p route predicted spent classes ended) (record-fresh *record*)))

(defun library-op-p (op)
  (or (opdef-library (op-def op)) (member (op-name op) *library*)))

(defun problem-step-tag (p)
  "One link (construct-kind . hole-name) of P's parent chain."
  (let* ((construct (or (problem-construct p) (problem-requirement p)))
         (inner (first (term-args construct)))
         (how (cond ((eq :hole (term-kind inner)) :same-hole)
                    ((not (eq :app (term-kind inner))) (term-kind inner))
                    ((library-op-p (term-head inner)) :aggregate)
                    (t (op-name (term-head inner))))))
    (cons how (term-head (problem-hole p)))))

(defun problem-path-chain (p)
  (if (null (problem-parent p))
      '()
      (append (problem-path-chain (problem-parent p)) (list (problem-step-tag p)))))

(defun intern-problem-path (p record)
  (let* ((chain (problem-path-chain p))
         (table (record-path-ids record)))
    (or (gethash chain table)
        (let ((id (length (record-paths record))))
          (vector-push-extend chain (record-paths record))
          (setf (gethash chain table) id)))))

(defun problem-reason-code (p)
  (position (cond ((problem-solution p) :solved)
                  ((problem-undetermined p) :underdetermined)
                  ((member (problem-reason p) '(:word-refuted :empty-fiber)) (problem-reason p))
                  ((and (problem-exhausted p) (zerop (problem-tries p))) :empty-fiber)
                  (t :cutoff))
            *reason-names*))

(defun seq-len-match-p (target xs delta)
  (and (some (lambda (s) (> (length s) (max 0 (- delta)))) xs)
       (every (lambda (y s) (= (length y) (max 0 (+ (length s) delta)))) target xs)))

(defun pack-flags (flags &optional (offset 0))
  (let ((bits 0))
    (loop for flag in flags for k from offset when flag do (setf bits (logior bits (ash 1 k))))
    bits))

(defun word-invariant-bits (tsig lsig n j)
  "Universal word-homogeneity, non-zero-bucket, and IO-conservation bits for word J across N rows."
  (let* ((start (* j n)) (end (+ start n)))
    (if (find +other+ tsig :start start :end end)
        0
        (pack-flags (list (and (>= n 2) (= n (count (svref tsig start) tsig :start start :end end)))
                          (not (find 0 tsig :start start :end end))
                          (and lsig (not (mismatch tsig lsig :start1 start :end1 end :start2 start :end2 end))))
                    (+ 12 (* 3 j))))))

(defun primary-vocab-leaf (p type)
  (find-if (lambda (l)
             (and (values-only-p (cdr l))
                  (member (term-type (car l)) (list type (seq-of :int)) :test #'equal)))
           (problem-leaves p)))

(defun metered-col-sig (col type record)
  (multiple-value-bind (sig work) (column-signature *vocabulary* col type)
    (when record (incf (record-work record) work))
    sig))

(defun vocab-signature-bits (p target type n record)
  (if (not (and *vocabulary* (plusp n) (member type (list :int (seq-of :int)) :test #'equal)))
      0
      (let* ((tsig (metered-col-sig target type record))
             (leaf (primary-vocab-leaf p type))
             (lsig (and leaf (metered-col-sig (cdr leaf) (term-type (car leaf)) record)))
             (bits 0))
        (dotimes (j (min 6 (length (vocabulary-words *vocabulary*))) bits)
          (setf bits (logior bits (word-invariant-bits tsig lsig n j)))))))

(defun target-relation-flags (p target type seqs)
  (cond ((seq-type-p type)
         (list (some (lambda (xs) (seq-len-match-p target xs 0)) seqs)
               (some (lambda (xs) (seq-len-match-p target xs -1)) seqs)
               (and (rest seqs)
                    (every (lambda (y a b) (= (length y) (min (length a) (length b))))
                           target (first seqs) (second seqs)))
               (some (lambda (xs) (every #'subsequence-p target xs))
                     (mapcar #'cdr (sequence-leaves p (second type))))
               nil))
        ((eq type :int)
         (list nil nil nil nil
               (some (lambda (xs) (every (lambda (y s) (find y s :test #'cell=)) target xs))
                     (mapcar #'cdr (sequence-leaves p :int)))))
        (t '())))

(defun problem-signature (p &optional record)
  "30-bit universal structural IO and *VOCABULARY* word-invariant bitmask of (leaves, target)."
  (let* ((type (problem-type p)) (target (problem-target p))
         (has-target (and target (values-only-p target)))
         (seqs (mapcar #'cdr (sequence-leaves p)))
         (has-int (some (lambda (l) (eq :int (term-type (car l))))
                        (remove-if-not (lambda (l) (values-only-p (cdr l))) (problem-leaves p))))
         (base (pack-flags (list has-target (eq type :int) (eq type :bool) (seq-type-p type)
                                 seqs (rest seqs) has-int))))
    (if (not has-target)
        base
        (logior base
                (pack-flags (target-relation-flags p target type seqs) 7)
                (vocab-signature-bits p target type (problem-n p) record)))))

(defun problem-cells (p &optional (record *record*))
  "The row of the problem P: its cells, in the order of the columns of the problems, without the
one that is computed from the steps."
  (let ((baseline (problem-baseline p)) (evidence (problem-evidence p)) (parent (problem-parent p)))
    (vector (or (and parent (problem-row parent)) *none*)
            (or (problem-construct p) *none*)
            (problem-requirement p)
            (problem-n p)
            (length (problem-leaves p))
            (problem-spent p)
            (cond ((problem-solution p) 1) ((problem-undetermined p) 3) ((problem-exhausted p) 2) (t 0))
            (if (problem-solution p) (solved-requirement p) *none*)
            (cond ((null baseline) *none*)
                  ((and (problem-solution p) evidence) (ceiling (- baseline evidence)))
                  (t (ceiling baseline)))
            (if record (intern-problem-path p record) 0)
            (problem-signature p record)
            (problem-reason-code p))))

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
                                    (if route (route-number route) *none*)
                                    (if route predicted *none*)
                                    spent classes ended)
                            (record-steps record))))
    (dolist (p (record-live record))
      (setf (aref rows (problem-row p)) (problem-cells p record)))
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
                                   '(parent construct requirement rows context spent outcome answer bits path sig reason)
                                   (list (row-of problems) (term-of :bool) (term-of :bool) :int :int :int :int
                                         (term-of :bool) :int :int :int :int)))
             ;; each problem gathers the classes of its steps along the map, and they are added up
             (classes (map 'simple-vector (lambda (counts) (reduce #'+ counts))
                           (collect (cdr (first of-steps)) (space-n problems) (cdr (fifth of-steps))))))
        (values problems
                (append (subseq of-problems 0 6) (list (cons (var 'classes :int) classes))
                        (subseq of-problems 6))
                steps of-steps)))))

;;; The rows of each library task, by a rule: enough for the task to be determined, and no more
;;; than that beyond a floor of ten.
;;;
;;;   python3 gates/make-tasks.py gates/results/tasks
;;;   sbcl --dynamic-space-size 8000 --script gates/sufficiency.lisp [MARGIN]
;;;
;;; A benchmark task has a truth: here a program in the kernel's language (gates/references.sexp).
;;; The rows suffice when the truth is a shorter description of the outputs than the best
;;; description that does not use it, by a margin. The margin in bits is the logarithm of the
;;; odds against a program that short fitting by accident: 12 bits is one false positive in
;;; about four thousand.
;;;
;;;   the truth          the code of its term (codec.lisp), with the operators it uses in scope
;;;   without the truth  the outputs written out, or a term of up to three nodes together with
;;;                      the corrections that turn its column into the outputs
;;;
;;; This reads the supply of rows that make-tasks.py drew (tasks/library-supply.sexp) and writes
;;; tasks/library-tasks.sexp: each task keeps its first ten rows, and is given further rows,
;;; drawn the same way, until the margin is reached. It prints what it did for each task.
;;;
;;; That rule does not see a wrong program as short as the truth that the rows happen not to
;;; exclude: the description without the truth is a small term with corrections, and such a
;;; rival is neither. So there is a second clause. A variant of the truth is the truth with one
;;; sub-term replaced by a parameter of the task or by a small constant of the same type. Every
;;; variant that is a different function, as far as the rows drawn for this rule can show, must
;;; be contradicted by some given row; rows are added until each is. Two of the impostors that
;;; searches returned are variants of this kind: a length with (length x1) replaced by 2, and a
;;; scan started from 4 in place of the first element.
;;;
;;; The rows drawn for this rule are the rows a task may be given and 200 judging rows, which
;;; make-tasks.py draws for the purpose. The held-out rows are not read here. They score the
;;; program that a search returns, so they take no part in choosing the rows it is given: until
;;; 2 December 2026 this rule judged by them, and the outside audit objected.

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(in-package #:lisploop2)

(defun results-path (name)
  (merge-pathnames (concatenate 'string "results/" name) cl-user::*gates-directory*))

(defparameter *wanted-margin*
  (or (ignore-errors (parse-integer (car (last sb-ext:*posix-argv*)))) 12))
(defparameter *floor* 10 "The fewest rows a task is given.")

(defun replacements (term params)
  "What may stand in for the sub-term TERM in a variant of the truth: the task's parameters of its
type; for an integer the constants from -2 to 4; for a truth value the two of them."
  (let ((type (term-type term)))
    (remove term
            (append (remove-if-not (lambda (v) (equal type (term-type v))) params)
                    (cond ((eq type :int) (loop for c from -2 to 4 collect (const c :int)))
                          ((eq type :bool) (list (true) (false)))
                          (t '()))))))

(defun variants (truth params)
  "The truth with one occurrence of one sub-term replaced, for each occurrence and each of its
replacements. A sub-term that occurs twice gives variants for each place by itself: the length
(if (< (length x1) (length x0)) (length x1) (length x0)) with only its second (length x1)
replaced by 2 is one of them."
  (let ((out '()))
    (labels ((walk (term rebuild)
               ;; REBUILD gives the whole truth with TERM's place taken by its argument
               (unless (eq :lam (term-kind term))
                 (dolist (r (replacements term params)) (push (funcall rebuild r) out)))
               (case (term-kind term)
                 (:app (let ((args (term-args term)))
                         (loop for k from 0 below (length args)
                               do (let ((k k))
                                    (walk (nth k args)
                                          (lambda (new)
                                            (funcall rebuild
                                                     (app-op-retyped
                                                      (term-head term)
                                                      (loop for b in args for j from 0
                                                            collect (if (= j k) new b))))))))))
                 (:lam (walk (term-body term)
                             (lambda (new) (funcall rebuild (lam (term-head term) new))))))))
      (walk truth #'identity))
    (remove truth (remove-duplicates out))))

(defun symbols-in (sexp)
  (cond ((consp sexp) (reduce #'union (mapcar #'symbols-in sexp) :initial-value '()))
        ((symbolp sexp) (list sexp))
        (t '())))

(let* ((supply (read-forms (results-path "tasks/library-supply.sexp")))
       (references (read-forms (merge-pathnames "references.sexp" cl-user::*gates-directory*)))
       (names (mapcar (lambda (form) (getf form :name)) supply))
       (lines '()) (given-rows (make-hash-table)))
  ;; define each reference in the file's order, so that one may call those before it
  (let ((*library* '()))
    (dolist (reference references)
      (let ((form (find (getf reference :name) supply :key (lambda (f) (getf f :name)))))
        (define-entry (make-entry :name (getf reference :name)
                                  :params (loop for (name type) in (getf form :params)
                                                collect (list name (read-type type)))
                                  :returns (read-type (getf form :returns))
                                  :program (getf reference :program))))))
  (dolist (form supply)
    (let* ((name (getf form :name))
           (truth-sexp (getf (find name references :key (lambda (r) (getf r :name))) :program))
           (candidates (append (getf form :rows) (getf form :more-rows)))
           (judging (or (getf form :judging)
                        (error "~a has no judging rows: make the task files again (make tasks)" name)))
           (task (read-task name (getf form :params) (getf form :returns)
                            (append candidates judging)))
           (returns (task-returns task))
           (*library* (intersection names (symbols-in truth-sexp)))
           (*names-in-scope* (scope-names))
           (truth (parse-term truth-sexp
                              (loop for v in (task-params task) collect (cons (term-head v) (term-type v)))
                              returns))
           (truth-bits (term-bits truth (task-params task)))
           (outputs (map 'simple-vector #'cdr (task-rows task)))
           ;; the small terms on the task's inputs, with their columns over every row there is.
           ;; One that is right on all of them is the truth written another way, and is left out.
           (pool (let* ((*registry* (list '())) (*ledger* (make-ledger)) (*task-problems* '())
                        (*task-notes* '()) (*alternates* nil) (*classes-stored* 0) (*library* '())
                        (root (root-problem task (task-rows task)))
                        (bank (ensure-bank root)))
                   (enumerate bank 3 *ledger* most-positive-fixnum)
                   (loop for c across (bank-all bank)
                         when (and (equal returns (cls-type c)) (not (col= (cls-col c) outputs)))
                           collect (cons (term-bits (cls-term c) (task-params task)) (cls-col c))))))
      (flet ((margin (n)
               (let ((target (subseq outputs 0 n)))
                 (- (reduce #'min
                            (cons (column-bits target returns)
                                  (loop for (bits . column) in pool
                                        collect (+ bits (correction-bits target (subseq column 0 n) returns)))))
                    truth-bits))))
        (let* ((reached (loop for n from *floor* to (length candidates)
                              when (>= (margin n) *wanted-margin*) return n))
               (by-margin (or reached (length candidates)))
               ;; the second clause: the first row that contradicts each variant
               (by-variants 0) (never 0)
               (rows (progn
                       (dolist (variant (variants truth (task-params task)))
                         (let ((d (position-if (lambda (row)
                                                 (not (cell= (cdr row) (program-value variant task row))))
                                               (task-rows task))))
                           (cond ((null d))                              ; the same function on every row
                                 ((< d (length candidates)) (setf by-variants (max by-variants (1+ d))))
                                 (t (incf never)))))                     ; only a judging row shows it
                       (max by-margin by-variants))))
          (setf (gethash name given-rows) rows)
          (push (list name truth-bits (margin *floor*) rows (margin rows) (and reached t)
                      by-margin by-variants never)
                lines)))))
  (setf lines (nreverse lines))
  (format t "The rows of each library task, for a margin of ~d bits and a floor of ~d rows~%" *wanted-margin* *floor*)
  (format t "~%~16a ~12a ~18a ~10a ~12a ~6a ~12a~%" "task" "truth, bits" "margin of 10 rows"
          "by margin" "by variants" "rows" "margin")
  (dolist (line lines)
    (destructuring-bind (name bits at-floor rows margin reached by-margin by-variants never) line
      (when (or (> rows *floor*) (not reached) (plusp never))
        (format t "~16a ~12d ~18,1f ~10d ~12d ~6d ~12,1f~:[  MARGIN NOT REACHED~;~]~[~:;  ~:*~d variants differ only on judging rows~]~%"
                (string-downcase name) bits at-floor by-margin by-variants rows margin reached never))))
  (format t "~%Tasks given more rows by the margin: ~d; by the variants: ~d.~%"
          (count-if (lambda (l) (> (seventh l) *floor*)) lines)
          (count-if (lambda (l) (> (eighth l) (max *floor* (seventh l)))) lines))
  (format t "~%~d of ~d tasks keep their ~d rows. ~d are given more, ~d rows in all where there were ~d.~%"
          (count *floor* lines :key #'fourth) (length lines) *floor*
          (count-if (lambda (l) (> (fourth l) *floor*)) lines)
          (reduce #'+ lines :key #'fourth) (* *floor* (length lines)))
  ;; the task file
  (with-open-file (out (results-path "tasks/library-tasks.sexp") :direction :output :if-exists :supersede)
    (let ((*package* (find-package '#:lisploop2)) (*print-case* :downcase) (*print-pretty* nil))
      (format out ";;; One task for each operator of seqlib.py. Written by gates/sufficiency.lisp from the supply~%")
      (format out ";;; of gates/make-tasks.py: the first ~d rows, and further rows until the margin is ~d bits.~%"
              *floor* *wanted-margin*)
      (dolist (form supply)
        (let ((rows (gethash (getf form :name) given-rows)))
          (format out "~s~%" (list :name (getf form :name) :params (getf form :params) :returns (getf form :returns)
                                   :rows (subseq (append (getf form :rows) (getf form :more-rows)) 0 rows)
                                   :held-out (getf form :held-out)))))))
  (format t "written: gates/results/tasks/library-tasks.sexp~%"))

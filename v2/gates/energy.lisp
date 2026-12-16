;;; Not a gate: would pricing a program by its energy have told the wrong programs from the right?
;;;
;;;   make tasks
;;;   sbcl --dynamic-space-size 8000 --script gates/energy.lisp
;;;
;;; Energy is the cost of running a program when each operation costs by the length of its
;;; operands (eval.lisp, the bit-cost model): a large constant costs more than a small one, a
;;; multiplication more than an addition, and an access by the bits of its address. Each case
;;; below is a wrong program that some search of this kernel returned or held, with the task's
;;; truth beside it (gates/references.sexp). Both fit every given row. A measure "prefers the
;;; truth" when it gives the truth the smaller number, which is what a rule that accepts the
;;; smaller of two fits needs of it. Four measures are compared on the same pairs:
;;;   nodes    the size of the term as a tree
;;;   graph    its distinct sub-terms
;;;   bits     the code of the term (codec.lisp), where a constant costs its zigzag length
;;;   energy   summed over the given rows

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

(defun results-path (name)
  (merge-pathnames (concatenate 'string "results/" name) cl-user::*gates-directory*))

;;; --- RAM logarithmic bit-cost meter (relocated from eval.lisp; Tier III measurement harness) ---

(defvar *energy* nil)

(defun value-bits (value)
  (cond ((integerp value) (1+ (integer-length (abs value))))
        ((simple-vector-p value) (let ((sum 0)) (loop for v across value do (incf sum (value-bits v))) sum))
        ((consp value) (reduce #'+ (mapcar #'value-bits value)))
        (t 1)))

(defun operation-energy (name args result)
  (case name
    ((+ - < =) (reduce #'max (mapcar #'value-bits args)))
    ((* / mod) (* (value-bits (first args)) (value-bits (second args))))
    (at (+ (max 1 (integer-length (length (first args)))) (value-bits result)))
    (length (value-bits result))
    (t 0)))

(defun ev-energy (term env)
  (ecase (term-kind term)
    (:const (incf (car *energy*) (value-bits (term-head term))) (term-head term))
    (:var (let ((v (cdr (or (assoc (term-head term) env) (error "Unbound ~a" (term-head term))))))
            (incf (car *energy*) (if (integerp v) (value-bits v) 1)) v))
    (:lam (let ((ps (mapcar #'term-head (term-head term))) (body (term-body term)))
            (make-fnval (list term env) (length ps)
                        (lambda (&rest vals) (ev-energy body (pairlis ps vals env))))))
    (:app (if (> (incf *spent*) *fuel*)
              *fuel-out*
              (let ((op (term-head term)) (args (term-args term)))
                (case (op-name op)
                  (if (let ((g (ev-energy (first args) env)))
                        (incf (car *energy*))
                        (cond ((status-p g) g) (g (ev-energy (second args) env)) (t (ev-energy (third args) env)))))
                  (try (let ((v (ev-energy (first args) env)))
                         (if (fault-p v) (ev-energy (second args) env) v)))
                  (t (let ((vals '()))
                       (dolist (a args)
                         (let ((v (ev-energy a env)))
                           (when (status-p v) (return-from ev-energy v))
                           (push v vals)))
                       (setf vals (nreverse vals))
                       (let* ((e (gethash (op-name op) (kernel-library-entries *kernel*)))
                              (ast (and e (library-entry-ast (op-name op) (op-args op)))))
                         (if ast
                             (ev-energy ast (pairlis (mapcar #'first (entry-params e)) vals nil))
                             (let ((res (apply (op-fn op) vals)))
                               (incf (car *energy*) (operation-energy (op-name op) vals res))
                               res)))))))))))

(defun term-energy (term env &key (fuel 1000000))
  (let ((*energy* (list 0)) (*spent* 0) (*fuel* fuel))
    (values (ev-energy term env) (car *energy*))))

;;; the task, where the wrong program came from, and the wrong program
(defparameter *cases*
  '((zip_sub "2 in scope at one node"
     (tabulate (if (= 2 (length x0)) 2 (length x1)) (lambda (v0) (- (at x0 v0) (at x1 v0)))))
    (zip_mul "2 in scope, at one node or two"
     (tabulate (if (< (length x1) (length x0)) 2 (length x0)) (lambda (v0) (* (at x0 v0) (at x1 v0)))))
    (running_min "2 in scope, at one node or two"
     (scan (+ 2 2) (lambda (v0 v1) (if (< v1 v0) v1 v0)) x0))
    (take3 "conditionals sized as a graph"
     (tabulate (if (< 1 (length x0)) (+ 1 (+ 1 1)) (length x0)) (lambda (v0) (at x0 v0))))
    (zip_min "no size-order rule"
     (tabulate (mod (length x0) (+ 1 (length x1))) (lambda (v0) (if (< (at x1 v0) (at x0 v0)) (at x1 v0) (at x0 v0)))))
    (half_all "no size-order rule"
     (scan (+ 1 (length x0)) (lambda (v0 v1) (if (= v0 (- v1 v0)) v0 (/ (- v1 1) (+ 1 1)))) x0))
    (half_all "conditionals sized by path"
     (tabulate (length x0) (lambda (v0) (if (< (length x0) (at x0 v0)) (+ 1 (+ 1 (mod 1 (length x0)))) (/ (- (at x0 v0) 1) (+ 1 1))))))
    (max_el "conditionals sized by path"
     (if (< (try (at x0 1) 1) (length x0)) (at x0 (mod (+ 1 (+ 1 1)) (- (length x0) 1))) (try (at x0 (mod 1 (length x0))) 0)))
    (count_even "conditionals sized as a graph"
     (if (= 1 (- (length x0) (+ 1 (+ 1 1)))) (- (mod (length x0) (at x0 1)) 1) (/ (length x0) (+ 1 1))))))

(defun symbols-in (sexp)
  (cond ((consp sexp) (reduce #'union (mapcar #'symbols-in sexp) :initial-value '()))
        ((symbolp sexp) (list sexp))
        (t '())))

(defun measures (term task names)
  "The four measures of TERM on TASK's rows."
  (let* ((*library* (intersection names (symbols-in (term->sexp term))))
         (*names-in-scope* (scope-names)))
    (list (nodes (term-size term)) (term-dag-size term) (term-bits term (task-params task))
          (loop for row in (task-rows task)
                sum (nth-value 1 (term-energy term (row-environment task row)))))))

(format t "Wrong programs beside the truth, under four measures. Smaller is preferred.~%")
(let* ((forms (read-forms (results-path "tasks/library-tasks.sexp")))
       (references (read-forms (merge-pathnames "references.sexp" cl-user::*gates-directory*)))
       (names (mapcar (lambda (form) (getf form :name)) forms))
       (wins (list 0 0 0 0)) (ties (list 0 0 0 0)) (count 0))
  (let ((*library* '()))
    (dolist (reference references)
      (let ((form (find (getf reference :name) forms :key (lambda (f) (getf f :name)))))
        (define-entry (make-entry :name (getf reference :name)
                                  :params (loop for (name type) in (getf form :params) collect (list name (read-type type)))
                                  :returns (read-type (getf form :returns))
                                  :program (getf reference :program))))))
  (format t "~%~12a ~7a | ~6a ~6a ~6a ~8a | ~6a ~6a ~6a ~8a | ~a~%" "task" "rows" "nodes" "graph" "bits" "energy"
          "nodes" "graph" "bits" "energy" "the wrong program, and how it arose")
  (format t "~12a ~7a | ~28a | ~28a |~%" "" "" "the truth" "the wrong program")
  (flet ((compare (name task truth wrong origin)
           (cond ((not (fits-rows-p wrong task (task-rows task)))
                  (format t "~12a the wrong program no longer fits the task's rows; left out~%" (string-downcase name)))
                 (t (let ((a (measures truth task names)) (b (measures wrong task names)))
                      (incf count)
                      (loop for x in a for y in b for k from 0
                            do (cond ((< x y) (incf (nth k wins))) ((= x y) (incf (nth k ties)))))
                      (format t "~12a ~7d | ~{~6d ~6d ~6d ~8d~} | ~{~6d ~6d ~6d ~8d~} | ~a  (~a)~%" (string-downcase name)
                              (length (task-rows task)) a b wrong origin))))))
    (loop for (name origin wrong-sexp) in *cases*
          do (let* ((form (find name forms :key (lambda (f) (getf f :name))))
                    (task (read-task name (getf form :params) (getf form :returns) (getf form :rows)))
                    (env (loop for v in (task-params task) collect (cons (term-head v) (term-type v))))
                    (truth (parse-term (getf (find name references :key (lambda (r) (getf r :name))) :program)
                                       env (task-returns task))))
               (compare name task truth (parse-term wrong-sexp env (task-returns task)) origin)))
    ;; one from the ladder: the term found through an inverse that is right for + and - and wrong for *
    (let* ((spec (find 'map-adjacent (read-specs) :key (lambda (s) (task-name (spec-task s)))))
           (task (spec-task spec))
           (env (loop for v in (task-params task) collect (cons (term-head v) (term-type v))))
           (length '(- (length x0) (mod 1 (+ (length x0) 1)))))
      (compare 'map-adjacent task
               (parse-term `(tabulate ,length (lambda (v0) (call x1 (at x0 (+ v0 1)) (at x0 v0)))) env (task-returns task))
               (parse-term `(tabulate ,length (lambda (v0) (+ (at x0 (+ v0 1)) (call x1 0 (at x0 v0))))) env (task-returns task))
               "found through an inverse")))
  (format t "~%Of ~d pairs, the measure prefers the truth, ties, or prefers the wrong program:~%" count)
  (loop for label in '("nodes" "graph" "bits" "energy") for w in wins for tie in ties
        do (format t "   ~8a truth ~d, tie ~d, wrong ~d~%" label w tie (- count w tie))))

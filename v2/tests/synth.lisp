(in-package #:lisploop2)

;;; Contracts of the synthesizer (Stage B): each row of the refinement table finds what it should
;;; from plain rows, every program returned is confirmed by the evaluator, a conditional is
;;; accepted only in size order, and a task whose rows do not determine an answer is reported
;;; as such and not answered.

(defmacro with-fresh-library (&body body)
  (let ((le (gensym)) (rp (gensym)) (pm (gensym)))
    `(let ((*library* '())
           (*solvers* '())
           (,le (kernel-library-entries *kernel*))
           (,rp (kernel-route-policy *kernel*))
           (,pm (kernel-problem-memo *kernel*)))
       (unwind-protect
            (progn (setf (kernel-library-entries *kernel*) (copy-table ,le)
                         (kernel-route-policy *kernel*) (make-hash-table :test 'equal)
                         (kernel-problem-memo *kernel*) (make-hash-table :test 'eql))
                   ,@body)
         (setf (kernel-library-entries *kernel*) ,le
               (kernel-route-policy *kernel*) ,rp
               (kernel-problem-memo *kernel*) ,pm)))))

(defun solved-program (name params returns rows &rest keys)
  "Solve the task and return its program, having checked that the evaluator confirms it."
  (let* ((task (read-task name params returns rows))
         (outcome (apply #'solve-task task keys)))
    (values (and (eq :solved (outcome-status outcome))
                 (fits-rows-p (outcome-program outcome) task (task-rows task))
                 (outcome-program outcome))
            outcome task)))

(defun run-on (program task &rest inputs)
  (values (run-term program (loop for v in (task-params task) for value in inputs
                                  collect (cons (term-head v) value)))))

(deftest test-leaf-and-tabulate
  (with-fresh-library
    ;; a leaf of the context is found without any search
    (check-equal 'x0 (term->sexp (solved-program 'same '((x0 (:seq :int))) '(:seq :int)
                                                 '(((()) ()) (((3)) (3)) (((1 3)) (1 3))))))
    ;; a position-wise function is a tabulate: the length on the rows, the element on positions
    (multiple-value-bind (program outcome task)
        (solved-program 'add-k '((x0 (:seq :int)) (x1 :int)) '(:seq :int)
                        '(((() 2) ()) (((3) 1) (4)) (((1 3) 5) (6 8)) (((4 1 3) 0) (4 1 3)) (((2 2) 7) (9 9))))
      (check program)
      (check (plusp (outcome-evidence outcome)))
      (check-equal (vector 15 6 9) (run-on program task (vector 10 1 4) 5)))))

(deftest test-select-and-where
  (with-fresh-library
    ;; elements kept by a test: no alignment of output to input is computed
    (multiple-value-bind (program outcome task)
        (solved-program 'above '((x0 (:seq :int)) (x1 :int)) '(:seq :int)
                        '(((() 1) ()) (((3) 1) (3)) (((-2 3) 0) (3)) (((4 -2 3) 3) (4)) (((5 1 7 2) 2) (5 7))
                          (((1 2 3) 0) (1 2 3)) (((6 6) 6) ())))
      (declare (ignorable outcome))
      (check program)
      (check (search "where" (format nil "~a" program)))
      (check-equal (vector 9 8) (run-on program task (vector 9 0 8 -1) 3)))
    ;; a list of positions
    (multiple-value-bind (program outcome task)
        (solved-program 'places '((x0 (:seq :int)) (x1 :int)) '(:seq :int)
                        '(((() 1) ()) (((3) 3) (0)) (((2 3) 3) (1)) (((3 2 3) 3) (0 2)) (((1 1 1) 1) (0 1 2))
                          (((5 4) 9) ()) (((7 5 7 7) 7) (0 2 3))))
      (declare (ignorable outcome))
      (check program)
      (check-equal (vector 1 3) (run-on program task (vector 0 4 0 4) 4)))))

(deftest test-fold-and-aggregate
  (with-fresh-library
    ;; the accumulator is not observed: step functions are run through the fold and compared
    (multiple-value-bind (program outcome task)
        (solved-program 'total '((x0 (:seq :int))) :int
                        '(((()) 0) (((3)) 3) (((2 3)) 5) (((4 2 3)) 9)))
      (declare (ignorable outcome))
      (check-equal '(fold 0 (lambda (v0 v1) (+ v0 v1)) x0) (and program (term->sexp program)))
      (check-equal 21 (run-on program task (vector 1 2 3 4 5 6)))
      ;; once in the library, the function serves as an aggregate over a space of positions
      (define-from-task task program)
      (multiple-value-bind (program2 outcome2 task2)
          (solved-program 'sum-squares '((x0 (:seq :int))) :int
                          '(((()) 0) (((3)) 9) (((2 3)) 13) (((4 2 3)) 29) (((1 1 5)) 27)))
        (declare (ignorable outcome2))
        (check program2)
        (check-equal 14 (and program2 (run-on program2 task2 (vector 1 2 3))))))))

(defparameter *abs-rows*
  '(((3) 3) ((-2) 2) ((0) 0) ((7) 7) ((-5) 5) ((1) 1) ((-1) 1) ((-9) 9) ((4) 4) ((-6) 6)))

(deftest test-size-order-rule
  (with-fresh-library
    (let ((*grammar* '(+ - * < =)))
      ;; the answer needs a conditional; it is accepted, and only in size order
      (multiple-value-bind (program outcome task) (solved-program 'magnitude '((x0 :int)) :int *abs-rows*)
        (check program)
        (check (search "(if " (format nil "~a" program)))
        (check-equal 12 (run-on program task -12))
        (check-equal 12 (run-on program task 12))
        ;; the look-ahead changes the cost and not the answer
        (let ((*use-lookahead* nil))
          (multiple-value-bind (program2 outcome2) (solved-program 'magnitude '((x0 :int)) :int *abs-rows*)
            (check (eq program program2))
            (check (<= (outcome-work outcome) (outcome-work outcome2))
                   "the look-ahead does not add work"))))
      ;; with too small a budget to rule out the smaller terms, the conditional is held, not returned
      (let ((outcome (solve-task (read-task 'magnitude '((x0 :int)) :int *abs-rows*) :budget 300)))
        (check (null (outcome-program outcome)))
        (check-equal :unsolved (outcome-status outcome))))))

(deftest test-rows-that-do-not-determine-an-answer
  (with-fresh-library
    ;; three small outputs: any fit would be expected by chance, so the search stops and says so
    (let ((outcome (solve-task (read-task 'riddle '((x0 (:seq :int)) (x1 (:seq :int))) :int
                                          '((((3 4 1) (4 1)) 1) (((5 2) (5 0)) 0) (((3 1 4 1 5) (4 1 5 0 0)) 2))))))
      (check-equal :underdetermined (outcome-status outcome))
      (check (null (outcome-program outcome)))
      (check (outcome-notes outcome)))
    ;; a parameter with one value on every row: its role cannot be seen
    (let ((outcome (solve-task (read-task 'offset '((x0 :int) (x1 :int)) :int
                                          '(((1 5) 6) ((2 5) 7) ((9 5) 14) ((-3 5) 2) ((0 5) 5))))))
      (check-equal :underdetermined (outcome-status outcome))
      (check (search "same value in every row" (format nil "~{~a~}" (outcome-notes outcome)))))
    ;; two programs of one size fit and differ on made-up rows: x0 + x0, x0 + x1 and x1 + x1
    (let ((outcome (solve-task (read-task 'twice '((x0 :int) (x1 :int)) :int
                                          '(((1 1) 2) ((2 2) 4) ((3 3) 6) ((7 7) 14) ((-4 -4) -8))))))
      (check-equal :underdetermined (outcome-status outcome))
      (check (outcome-rival outcome)))))

(deftest test-a-rival-of-the-level-that-the-early-comparison-answered
  (with-fresh-library
    ;; On these rows x0 - x1 and x0 mod x1 are the same column, and each is three nodes. The
    ;; early comparison finds one of them before the level is stored. It then compares the rest
    ;; of the level, so the other is on record as its rival, and the made-up rows tell them apart.
    ;; The decode row is off: it would propose x0 - x1 from the class of x0, ahead of its size,
    ;; and a term found that way is accepted without its own level being compared.
    (let* ((*grammar* '(+ - * mod < =)) (*use-decode* nil)
           (task (read-task 'difference '((x0 :int) (x1 :int)) :int
                            '(((5 3) 2) ((7 4) 3) ((9 5) 4) ((10 6) 4) ((11 7) 4) ((8 5) 3) ((13 9) 4) ((6 5) 1)))))
      (let ((outcome (solve-task task :budget 20000000)))
        (check-equal :underdetermined (outcome-status outcome))
        (check (outcome-rival outcome))
        (check (equal '((- x0 x1) (mod x0 x1))
                      (sort (list (term->sexp (outcome-program outcome))
                                  (and (outcome-rival outcome) (term->sexp (outcome-rival outcome))))
                            #'string< :key #'prin1-to-string))))
      ;; without the rule the first fit is returned and no rival of its level is seen
      (let* ((*finish-the-level* nil) (outcome (solve-task task :budget 20000000)))
        (check-equal :solved (outcome-status outcome))
        (check (null (outcome-rival outcome)))))))

(deftest test-a-problem-counts-its-own-candidates
  ;; A problem that serves another one, here the element of an aggregate route, counts the
  ;; candidates compared with its own requirement. They do not count toward the problem it
  ;; serves, and the evidence rule closes the serving problem and leaves the other open.
  (let* ((*search* (make-search-state)) (*record* nil)
         (space (make-space 3))
         (xs (var 'x0 (seq-of :int)))
         (leaves (list (cons xs (vector (vector 1 2) (vector 3) (vector 4 5 6)))))
         (owner (make-problem :label "owner" :space space :leaves leaves :type :int
                              :target (vector 3 3 15)))
         (slot (hole '?e :int))
         (served (make-problem :label "served" :space space :leaves leaves :type :int
                               :owner owner :ways 4 :hole slot :rows (requirement-rows owner)
                               :requirement (pull-back owner slot))))
    (check-equal 0 (problem-tries owner))
    (dotimes (k 5) (count-try served))
    (check-equal 5 (problem-tries served))
    (check-equal 0 (problem-tries owner) "the candidates of a serving problem counted toward its owner")
    (check-equal 20 (place served) "a fit there is one of 4 routes times 5 candidates")
    ;; the owner's description is its three outputs written out; a place past it closes SERVED
    (setf (problem-tries served) (ceiling (expt 2 (problem-baseline owner))))
    (count-try served)
    (check (problem-undetermined served))
    (check (not (closed-p owner)) "the evidence rule closed the owner for a serving problem's candidates")
    (check (not (active-p served)))
    ;; the owner still counts and closes on its own candidates
    (setf (problem-tries owner) (ceiling (expt 2 (problem-baseline owner))))
    (count-try owner)
    (check (problem-undetermined owner))))

(deftest test-a-slot-without-an-answer-ends-the-tuple-route-only
  ;; the second slot is three unrelated outputs, which the evidence rule closes. The tuple
  ;; route then ends, and the problem itself is left open for its other routes.
  (let* ((*library* '()) (*solvers* '()) (*grammar* '(+ - *))
         (*search* (make-search-state)) (*record* nil)
         (space (make-space 3))
         (x (var 'x0 :int))
         (p (make-problem :label "pair" :space space :leaves (list (cons x (vector 1 2 3)))
                          :type '(:tuple :int :int)
                          :target (vector (list 2 0) (list 3 1) (list 4 0))))
         (route (tuple-route p)))
    (loop repeat 200000
          until (eq :exhausted (funcall (route-step route) 100000)))
    (check (some #'problem-undetermined (search-problems *search*)) "no slot was closed by the evidence rule")
    (check (not (problem-undetermined p)) "one slot closed the whole problem")
    (check (not (closed-p p)))
    ;; Nothing in scope gives a pair, so the leaf route of the pair has no candidate at any
    ;; size and ends at its first step. The problem then ends, and the task is reported as not
    ;; determined because a slot was.
    (check (not (producible-p (ensure-bank p) '(:tuple :int :int))))
    (check (producible-p (ensure-bank p) :int))
    (check-equal :exhausted (funcall (route-step (leaf-route p (search-ledger *search*))) 100000)))
  (with-fresh-library
    (let* ((*grammar* '(+ - *))
           (outcome (solve-task (read-task 'pair '((x0 :int)) '(:tuple :int :int)
                                           '(((1) (2 0)) ((2) (3 1)) ((3) (4 0))))
                                :budget 2000000)))
      (check-equal :underdetermined (outcome-status outcome))
      (check (< (outcome-work outcome) 1000000) "the search went on after its routes had nothing left"))))

(deftest test-projection-of-a-requirement
  (with-fresh-library
    ;; a distractor in the library that reads the elements
    (let ((product (read-task 'product '((x0 (:seq :int))) :int
                              '(((()) 1) (((3)) 3) (((2 3)) 6) (((4 2 3)) 24)))))
      (define-from-task product (parse-term '(fold 1 (lambda (v0 v1) (* v0 v1)) x0) '((x0 . (:seq :int))))))
    ;; The output depends on the length alone, and every length is seen twice. With the
    ;; projection route taken alone the problem is solved on the lengths, and its answer
    ;; cannot read the elements.
    (let ((rows '(((()) 0) (((9)) 0) (((4 9)) 1) (((1 4 9)) 2) (((5)) 0) (((2 5)) 1) (((1 2 5)) 2) ((()) 0))))
      (let ((*use-projection* :alone))
        (multiple-value-bind (program outcome task) (solved-program 'pairs '((x0 (:seq :int))) :int rows)
          (declare (ignorable outcome))
          (check program)
          (check (not (search "product" (string-downcase (format nil "~a" program)))))
          (check-equal 4 (run-on program task (vector 1 1 1 1 1)))
          (check-equal 0 (run-on program task (vector 0)))))
      ;; As one route among the others, which is the default, its answer is a conditional on
      ;; the length, found ahead of its size. By default such a term is confirmed like any
      ;; other fit, and it is the answer.
      (let* ((task (read-task 'pairs '((x0 (:seq :int))) :int rows))
             (outcome (solve-task task)))
        (check-equal :solved (outcome-status outcome))
        (check (not (search "product" (string-downcase (format nil "~a" (outcome-program outcome))))))
        (check-equal 4 (run-on (outcome-program outcome) task (vector 1 1 1 1 1)))
        (check (find-if (lambda (note) (search "as a function of (length x0)" note)) (outcome-notes outcome))
               "the requirement was not projected"))
      ;; With the size-order rule strict the route does not have the last word. The conditional
      ;; is held, a smaller term that reads the elements through the distractor fits the rows
      ;; as well, and by the size order that one is taken. It is not returned as the answer: a
      ;; rival of its size fits too, and the task is reported as not determined.
      (let* ((*use-size-order* t)
             (outcome (solve-task (read-task 'pairs '((x0 (:seq :int))) :int rows))))
        (check-equal :underdetermined (outcome-status outcome))
        (check (outcome-rival outcome))
        (check (find-if (lambda (note) (search "as a function of (length x0)" note)) (outcome-notes outcome))
               "the requirement was not projected")))))

(deftest test-the-projection-route-is-one-route-among-the-others
  ;; The rows of TEST-PROJECTION-OF-A-REQUIREMENT support solving the problem on the length
  ;; alone. The route that does so stands beside the leaf route and the rest, and making the
  ;; routes stores no level of the bank: the test for it waits until the leaf route has.
  (let* ((*library* '()) (*solvers* '())
         (*search* (make-search-state)) (*record* nil)
         (task (read-task 'pairs '((x0 (:seq :int))) :int
                          '(((()) 0) (((9)) 0) (((4 9)) 1) (((1 4 9)) 2) (((5)) 0) (((2 5)) 1) (((1 2 5)) 2) ((()) 0))))
         (root (root-problem task (task-rows task)))
         (routes (make-routes root))
         (names (mapcar #'route-name routes)))
    (check (member :leaf names))
    (check (member :project names))
    (check (member :fold names) "the projection route displaced the others")
    (check (< (bank-done (problem-bank root)) 2) "making the routes enumerated the bank")
    (check-equal 0 (search-classes *search*))
    ;; the search goes through that route all the same: its problem is posed
    (setf (problem-routes root) routes)
    (advance root 10000000)
    (check (problem-solution root))
    (check (find-if #'problem-projected (search-problems *search*)) "the requirement was not projected")))

(deftest test-a-problem-under-a-projection-binds-the-inputs
  ;; The output counts down from the length of x0, and every length is seen twice with other
  ;; elements, so the projection route poses the problem on (length x0) alone. Under it the
  ;; tabulate route poses an element on the space of the output's positions. The leaves there
  ;; are the index and the term (length x0), and x0 is no leaf. A term over (length x0) is
  ;; still run by the evaluator when it is offered, so the rows of the element must bind x0.
  ;; (Until 3 December 2026 they did not, and the evaluator stopped with a Lisp error.)
  (let* ((*library* '()) (*solvers* '()) (*use-projection* :alone)
         (*search* (make-search-state)) (*record* nil)
         (task (read-task 'countdown '((x0 (:seq :int))) '(:seq :int)
                          '(((()) ()) (((9)) (1)) (((4 9)) (2 1)) (((1 4 9)) (3 2 1))
                            (((5)) (1)) (((2 5)) (2 1)) (((1 2 5)) (3 2 1)) ((()) ()))))
         (root (root-problem task (task-rows task))))
    (setf (problem-routes root) (make-routes root))
    (advance root 10000000)
    (check (problem-solution root))
    (check-equal (vector 4 3 2 1)
                 (run-term (problem-solution root) (list (cons 'x0 (vector 7 7 7 7)))))
    (check (find-if (lambda (q)
                      (and (problem-parent q) (problem-projected (problem-parent q))
                           (not (eq (problem-space q) (problem-space (problem-parent q))))))
                    (search-problems *search*))
           "no problem was posed on a space of its own under the projection")
    ;; Every problem of the search: the variables of its leaves, or of its requirement when
    ;; it has no wanted column, have a value on its rows.
    (dolist (q (search-problems *search*))
      (let ((rows (requirement-rows q)))
        (when rows
          (check (subsetp (mapcar #'term-head
                                  (if (problem-target q)
                                      (loop for (term) in (problem-leaves q)
                                            append (term-variables term))
                                      (term-variables (problem-requirement q))))
                          (mapcar #'car (first rows)))
                 (format nil "the rows of ~a leave a variable without a value"
                         (problem-label q))))))))

(deftest test-decode-row
  (with-fresh-library
    (flet ((mentions (program word) (search word (string-downcase (format nil "~a" program)))))
      ;; a constant that is not among the leaves is read off the residual of a near miss
      (multiple-value-bind (program outcome task)
          (solved-program 'add-7 '((x0 (:seq :int))) '(:seq :int)
                          '(((()) ()) (((3)) (10)) (((1 3)) (8 10)) (((4 1 3)) (11 8 10))))
        (declare (ignorable outcome))
        (check program)
        (check (mentions program "7") "the constant 7 is not in the program")
        (check (not (mentions program "decode")))
        (check-equal (vector 7 9) (run-on program task (vector 0 2))))
      ;; on integers the correction is written with + or with *
      (check-equal '(+ x0 7)
                   (term->sexp (solved-program 'plus-7 '((x0 :int)) :int
                                               '(((1) 8) ((2) 9) ((-3) 4) ((0) 7) ((7) 14)))))
      (check-equal '(* x0 5)
                   (term->sexp (solved-program 'times-5 '((x0 :int)) :int
                                               '(((1) 5) ((2) 10) ((-3) -15) ((0) 0) ((7) 35)))))
      ;; on sequences it is written with tabulate, and counts for every node of that. The
      ;; constant 7 is not listed in *CONSTANTS*, so it counts by the bits of its code: 2 nodes.
      ;; The scan row is off here because it finds a smaller term for this task.
      (let* ((*use-scan* nil)
             (program (solved-program 'add-7 '((x0 (:seq :int))) '(:seq :int)
                                      '(((()) ()) (((3)) (10)) (((1 3)) (8 10)) (((4 1 3)) (11 8 10))))))
        (check-equal '(tabulate (length x0) (lambda (v0) (+ (at x0 v0) 7)))
                     (and program (term->sexp program)))
        (check-equal 9 (and program (nodes (term-size program)))))
      ;; the residual may be one integer for each row, when that is a class already
      (multiple-value-bind (program outcome task)
          (solved-program 'add-k '((x0 (:seq :int)) (x1 :int)) '(:seq :int)
                          '(((() 2) ()) (((3) 1) (4)) (((1 3) 5) (6 8)) (((4 1 3) 0) (4 1 3))
                            (((2 2) 7) (9 9))))
        (declare (ignorable outcome))
        (check program)
        (check (not (mentions program "decode")))
        (check-equal (vector 6 8) (run-on program task (vector 1 3) 5)))
      ;; or a sequence. These rows show two sequences of one length only, so they do not say
      ;; which of the two lengths the answer has. An operator that added two sequences in one
      ;; node, which the row once returned, hid that question.
      ;; The search now says that the rows do not decide, and the program it holds fits them.
      (let* ((task (read-task 'zip-add '((x0 (:seq :int)) (x1 (:seq :int))) '(:seq :int)
                              '(((() ()) ()) (((3) (4)) (7)) (((1 3) (5 5)) (6 8))
                                (((4 1 3) (1 1 1)) (5 2 4)) (((2 2) (7 0)) (9 2)))))
             (outcome (solve-task task))
             (program (outcome-program outcome)))
        (check-equal :underdetermined (outcome-status outcome))
        (check (and program (fits-rows-p program task (task-rows task))))
        (check (not (mentions program "decode")))
        (check-equal (vector 5 7) (and program (run-on program task (vector 1 2) (vector 4 5)))))
      ;; the row can be switched off, and the task is then solved the long way
      (let ((*use-decode* nil))
        (multiple-value-bind (program outcome task)
            (solved-program 'add-1 '((x0 (:seq :int))) '(:seq :int)
                            '(((()) ()) (((3)) (4)) (((1 3)) (2 4)) (((4 1 3)) (5 2 4))))
          (declare (ignorable outcome))
          (check program)
          (check (not (mentions program "decode")))
          (check-equal (vector 1 3) (run-on program task (vector 0 2))))))))

(deftest test-index-and-scan-rows
  (with-fresh-library
    ;; (at xs ?j): the index is found by asking where in xs the wanted value is
    (check-equal '(at x0 x1)
                 (term->sexp (solved-program 'element '((x0 (:seq :int)) (x1 :int)) :int
                                             '((((3 4) 0) 3) (((1 3) 1) 3) (((4 1 3) 2) 3) (((5 6 7 8) 3) 8)
                                               (((2 9) 0) 2) (((6 5 4) 1) 5)))))
    ;; under a tabulate it is the plan's gather row
    (multiple-value-bind (program outcome task)
        (solved-program 'backwards '((x0 (:seq :int))) '(:seq :int)
                        '(((()) ()) (((3)) (3)) (((1 3)) (3 1)) (((4 1 3)) (3 1 4)) (((5 6 7 8)) (8 7 6 5))
                          (((2 9)) (9 2))))
      (declare (ignorable outcome))
      (check program)
      (check-equal (vector 5 4 3 2 1) (run-on program task (vector 1 2 3 4 5))))
    ;; (scan ?init (lambda (acc x) ?step) xs): the accumulator is observed as the previous output
    (multiple-value-bind (program outcome task)
        (solved-program 'running-sum '((x0 (:seq :int))) '(:seq :int)
                        '(((()) ()) (((3)) (3)) (((1 3)) (1 4)) (((4 1 3)) (4 5 8)) (((5 6 7 8)) (5 11 18 26))
                          (((2 9)) (2 11))))
      (declare (ignorable outcome))
      (check-equal '(scan 0 (lambda (v0 v1) (+ v0 v1)) x0) (and program (term->sexp program)))
      (check-equal (vector 1 3 6 10) (run-on program task (vector 1 2 3 4))))
    ;; SCAN is strict in its start. Here the start that suits every row with an output is the
    ;; first element, which has no value on the empty row: it must not be accepted as it stands.
    (let* ((task (read-task 'running-max '((x0 (:seq :int))) '(:seq :int)
                            '(((()) ()) (((3)) (3)) (((1 3)) (1 3)) (((4 1 3)) (4 4 4)) (((5 2 7 6)) (5 5 7 7))
                              (((-4 -7 -2)) (-4 -4 -2)) (((-6)) (-6)))))
           (outcome (solve-task task :budget 3000000)))
      (check (not (eq :unverified (outcome-status outcome))))
      (check (or (null (outcome-program outcome))
                 (fits-rows-p (outcome-program outcome) task (task-rows task)))))))

;;; Where a requirement determines its hole, the hole is asked for on those rows (*USE-DETERMINED*).

(defun every-way-of-taking (short long)
  "Each increasing list of positions of LONG whose elements, in order, are SHORT."
  (labels ((walk (k from)
             (if (= k (length short))
                 (list '())
                 (loop for j from from below (length long)
                       when (cell= (svref long j) (svref short k))
                         append (mapcar (lambda (rest) (cons j rest)) (walk (1+ k) (1+ j)))))))
    (walk 0 0)))

(deftest test-the-positions-that-an-output-determines
  ;; the index: a position is determined where the wanted value stands once
  (check-equal 1 (only-position 3 (vector 1 3 2)))
  (check (none-p (only-position 3 (vector 3 1 3))))
  (check (none-p (only-position 9 (vector 1 2))))
  ;; selection: (1 2) is taken from (1 2 2 3) in two ways. Both keep the 1 and drop the 3, and
  ;; they differ on the two 2s
  (check-equal (vector t *none* *none* nil) (kept-positions (vector 1 2) (vector 1 2 2 3) t))
  (check-equal (vector) (kept-positions (vector) (vector) t))
  ;; the leftmost way alone, which is what the route asked before and falls back to
  (check-equal (vector t t nil nil) (kept-positions (vector 1 2) (vector 1 2 2 3) nil))
  ;; against every way written out, on sequences of few values so that most have several ways
  (let ((state (sb-ext:seed-random-state 7)) (several 0))
    (dotimes (trial 2000)
      (let* ((long (coerce (loop repeat (random 8 state) collect (random 3 state)) 'simple-vector))
             (short (coerce (loop for x across long when (zerop (random 2 state)) collect x) 'simple-vector))
             (ways (every-way-of-taking short long))
             (kept (kept-positions short long t)))
        (when (rest ways) (incf several))
        (check (loop for j below (length long)
                     always (let ((in (count-if (lambda (way) (member j way)) ways)))
                              (eq (svref kept j) (cond ((= in (length ways)) t) ((zerop in) nil) (t *none*))))))))
    (check (> several 500))))

(deftest test-a-problem-on-the-rows-that-determine-its-hole
  (with-fresh-library
    (let* ((*search* (make-search-state))
           (space (make-space 4))
           (x (var 'x :int))
           (leaves (list (cons x (vector 10 11 12 13))))
           (keys (list :label "part" :type :int)))
      ;; two rows of four are determined: the problem is on those two, with the leaf moved to them
      (let ((p (apply #'determined-problem space (vector 5 *none* 7 *none*) leaves '() keys)))
        (check-equal 2 (problem-n p))
        (check-equal (vector 5 7) (problem-target p))
        (check-equal (vector 10 12) (cdr (first (problem-leaves p)))))
      ;; every row: the problem is on the space itself, and so in its bank
      (let ((p (apply #'determined-problem space (vector 5 6 7 8) leaves '() keys)))
        (check (eq space (problem-space p)))
        (check (eq leaves (problem-leaves p))))
      ;; no row: there is nothing to ask
      (check (null (apply #'determined-problem space (make-array 4 :initial-element *none*) leaves '() keys))))))

(deftest test-the-index-is-asked-for-where-it-is-determined
  (with-fresh-library
    ;; The fourth element from the end. On the second, fifth and seventh rows the wanted value
    ;; stands at several positions, so those rows do not say which. The others give ?j a wanted
    ;; column, and the offset from the length is read off it. The answer holds on every row.
    (let ((rows '((((4 4 4 4 9 1 2 3)) 9) (((1 2 1 2 1 2)) 1) (((7 5 3 1)) 7) (((0 8 6 2 5)) 8)
                  (((3 3 9 3 3 3)) 9) (((2 6 4 1 7 5 8)) 1) (((5 1 5 1 5)) 1) (((9 2 8 3 7 4)) 8))))
      (multiple-value-bind (program outcome task)
          (solved-program 'fourth-last '((x0 (:seq :int))) :int rows :budget 100000)
        (declare (ignorable outcome))
        (check-equal '(at x0 (+ (length x0) -4)) (and program (term->sexp program)))
        (check-equal 6 (and program (run-on program task (vector 5 6 6 6 6)))))
      ;; checked forward alone, the index has to be spelled out, which that budget does not reach
      (let ((*use-determined* nil))
        (check (null (solved-program 'fourth-last '((x0 (:seq :int))) :int rows :budget 100000)))))
    ;; A term that fits the rows that determine the index and fails on another is not offered,
    ;; and that is no defect. It is noted, and the route goes on with the problem that has no
    ;; wanted column, which looks at every row.
    (let* ((*search* (make-search-state))
           (refused (kernel-offers-refused *kernel*))
           (task (read-task 'first-or-next '((x0 (:seq :int))) :int
                            '((((5 7)) 5) (((4 9 2)) 4) (((8 1)) 8) (((1 6 6)) 6) (((2 7 7 3)) 7) (((9 0 3)) 9)
                              (((3 8 8)) 8))))
           (program (solve-rows task (task-rows task) 2000000))
           (labels (mapcar #'problem-label (search-problems *search*))))
      (check (and program (fits-rows-p program task (task-rows task))))
      (check (find-if (lambda (note) (search "fits the 4 rows that determine it and not every row" note))
                      (search-notes *search*)))
      (check (member "index, determined" labels :test #'string=))
      (check (member "index" labels :test #'string=))
      (check-equal refused (kernel-offers-refused *kernel*)))))

(deftest test-selection-is-asked-for-where-it-is-determined
  (with-fresh-library
    ;; All but the first element. Where the first value comes again, the leftmost way of taking
    ;; the output keeps the first position, which is the one that was dropped. What is asked on
    ;; the positions that every way keeps or drops is true of the predicate the rows were made
    ;; from; what the leftmost way asks is not.
    (flet ((asked (use)
             (let* ((*search* (make-search-state)) (*use-determined* use)
                    (task (read-task 'rest '((x0 (:seq :int))) '(:seq :int)
                                     '((((3 3 5)) (3 5)) (((1 2 3 4)) (2 3 4)) (((7 7 7)) (7 7)) (((4 9)) (9))
                                       (((6)) ()) (((2 8 2 8 1)) (8 2 8 1)) (((5 5 0 5)) (5 0 5)))))
                    (program (solve-rows task (task-rows task) 2000000))
                    (keep (find (if use "keep, determined" "keep, aligned") (search-problems *search*)
                                :key #'problem-label :test #'string=)))
               (values (and program (run-term program (list (cons 'x0 (vector 1 1 1 4)))))
                       (problem-n keep)
                       (every (lambda (wanted j) (eq wanted (plusp j)))
                              (problem-target keep) (cdr (first (problem-leaves keep))))))))
      (multiple-value-bind (value positions true) (asked t)
        (check-equal (vector 1 1 4) value)
        (check-equal 15 positions "of 22: the other seven could go either way")
        (check true))
      (multiple-value-bind (value positions true) (asked nil)
        (check-equal (vector 1 1 4) value "the route that checks forward still finds it")
        (check-equal 22 positions)
        (check (not true))))
    ;; The first element alone, on rows where its value comes again at once. No way of taking
    ;; the output keeps a later position, and the first two could each be the one kept: what is
    ;; determined is all "drop", and the predicate found on it keeps nothing, which is wrong.
    ;; The route then asks by the leftmost way, which is the right one here.
    (let* ((*search* (make-search-state))
           (task (read-task 'first '((x0 (:seq :int))) '(:seq :int)
                            '((((3 3 5)) (3)) (((7 7)) (7)) (((2 2 2 4)) (2)) (((5 5 1)) (5)) (((6 6 0 6)) (6))
                              (((1 1)) (1)))))
           (program (solve-rows task (task-rows task) 2000000))
           (labels (mapcar #'problem-label (search-problems *search*))))
      (check-equal (vector 9) (and program (run-term program (list (cons 'x0 (vector 9 9 8))))))
      (check (find-if (lambda (note) (search "keep, determined" note)) (search-notes *search*)))
      (check (member "keep, aligned" labels :test #'string=)))))

(deftest test-one-bank-for-a-space-and-its-leaves
  (with-fresh-library
    ;; the two slots of a tuple are two requirements on one space with one set of leaves:
    ;; they are enumerated in one bank, with the root's own search
    (let* ((*search* (make-search-state))
           (task (read-task 'both '((x0 :int) (x1 :int)) '(:tuple :int :int)
                            '(((1 5) (6 5)) ((2 2) (4 4)) ((9 1) (10 9)) ((-3 4) (1 -12)) ((0 7) (7 0)) ((6 6) (12 36)))))
           (program (solve-rows task (task-rows task) 10000000))
           (slots (remove-if-not (lambda (p) (search "slot" (problem-label p))) (search-problems *search*)))
           (root (find "root" (search-problems *search*) :key #'problem-label :test #'string=)))
      (check program)
      (check-equal 2 (length slots))
      (check (and (problem-bank (first slots)) (eq (problem-bank (first slots)) (problem-bank (second slots)))))
      (check (eq (problem-bank root) (problem-bank (first slots))))
      (check-equal (list 7 12) (values (run-term program '((x0 . 3) (x1 . 4))))))))

(deftest test-a-library-function-is-in-scope-only-while-the-library-names-it
  (with-fresh-library
    ;; a function entered from a task may have the name of a primitive, as the spec SCAN of the
    ;; ladder has. A bank takes it only while the library names it, so that one search does not
    ;; see what an earlier search in the same process defined.
    (let ((task (read-task 'left '((x0 :int)) :int '(((1) 2) ((5) 6) ((-3) -2)))))
      (define-from-task task (parse-term '(+ x0 1) '((x0 . :int))))
      (check (find 'left (op-instances '(+ left) '(:int)) :key #'op-name))
      (let ((*library* '()))
        (check (not (find 'left (op-instances '(+ left) '(:int)) :key #'op-name))))
      ;; a stored program that calls it runs whatever is in scope
      (let ((*library* '()))
        (check-equal 8 (values (run-term (parse-term '(left x0) '((x0 . :int))) '((x0 . 7)))))))))

(deftest test-requirements-are-terms
  (with-fresh-library
    (flet ((problems-of (name params returns rows)
             (let* ((*search* (make-search-state))
                    (task (read-task name params returns rows)))
               (check (solve-rows task (task-rows task) 20000000))
               (search-problems *search*)))
           (labelled (label problems)
             (remove-if-not (lambda (p) (string= label (problem-label p))) problems)))
      (let* ((selecting (problems-of 'keep-positive '((x0 (:seq :int))) '(:seq :int)
                                     '(((()) ()) (((3 -1 4)) (3 4)) (((-2 -5)) ()) (((1 2)) (1 2))
                                       (((0 7 -3 9)) (7 9)) (((-6 5)) (5)))))
             (folding (problems-of 'total '((x0 (:seq :int))) :int
                                   '(((()) 0) (((3 4)) 7) (((1 -3 5)) 3) (((6)) 6) (((2 2 2 2)) 8)))))
        ;; a problem with a wanted column has the solved form
        (check-equal '(= ?h wanted) (term->sexp (problem-requirement (first (labelled "root" selecting)))))
        ;; any other requirement is its parent's with a construct in the hole: a pullback
        (check (find '(= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
                     (labelled "keep" selecting)
                     :key (lambda (p) (term->sexp (problem-requirement p))) :test #'equal))
        ;; a requirement may have two holes: the start and the step of a fold are coupled
        (check (find '(= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
                     (labelled "step" folding)
                     :key (lambda (p) (term->sexp (problem-requirement p))) :test #'equal))
        ;; every solved problem's requirement, with its solution in the hole, is true on every row
        (dolist (p (append selecting folding))
          (when (problem-solution p)
            (check (every (lambda (env) (eq t (values (run-term (solved-requirement p) env))))
                          (requirement-rows p))
                   (format nil "~a: ~a" (problem-label p) (problem-requirement p)))))
        ;; and a term that does not meet a requirement is refused when it is offered
        (let ((root (first (labelled "root" folding))))
          (check (satisfies-p root (parse-term '(fold 0 (lambda (a e) (+ a e)) x0) '((x0 . (:seq :int))))))
          (check (not (satisfies-p root (parse-term '(length x0) '((x0 . (:seq :int))))))))))))

(deftest test-synthesis-is-resumable
  (with-fresh-library
    (let* ((task (read-task 'running-sum '((x0 (:seq :int))) '(:seq :int)
                            '(((()) ()) (((3)) (3)) (((1 3)) (1 4)) (((4 1 3)) (4 5 8))
                              (((5 6 7 8)) (5 11 18 26)) (((2 9)) (2 11)))))
           (whole (let ((*search* (make-search-state))) (solve-rows task (task-rows task) 10000000))))
      ;; the same search cut into small slices of budget gives the same program
      (let* ((*search* (make-search-state)) (root (root-problem task (task-rows task))) (calls 0))
        (loop until (or (closed-p root) (> calls 100000))
              do (advance root 40) (incf calls))
        (check (> calls 3))
        (check (eq whole (problem-solution root)))))))

(deftest test-a-level-in-passes
  ;; With the early comparison a level may be enumerated in passes (*DEFER-MODE*). The first
  ;; holds the candidates that one more operator could take to the target, by type or by the
  ;; verb tables; the level above is compared after each pass. The answer does not change, and
  ;; one found between two passes costs less.
  (define-function 't2-rev '(s) (list (seq-of :int))
    '(tabulate (length s) (lambda (i) (at s (- (- (length s) 1) i)))))
  (define-function 't2-dbl '(s) (list (seq-of :int))
    '(tabulate (length s) (lambda (i) (+ (at s i) (at s i)))))
  (define-function 't2-inc '(s) (list (seq-of :int)) '(tabulate (length s) (lambda (i) (+ (at s i) 1))))
  (define-function 't2-sum '(s) (list (seq-of :int)) '(fold 0 (lambda (a e) (+ a e)) s))
  (let ((*library* '(t2-rev t2-dbl t2-inc t2-sum)) (*solvers* '())
        ;; reverse, double, add one: three functions deep, so the answer has four nodes
        (rows '((((3 1 4)) (9 3 7)) (((2 7)) (15 5)) (((5)) (11)) (((1 1 9 2)) (5 19 3 3))
                (((0 -3 6)) (13 -5 1)) (((4 4 -1 0 2)) (5 1 -1 9 9)) (((8 -8)) (-15 17))))
        ;; double, add one, sum
        (sums '((((3 1 4)) 19) (((2 7)) 20) (((5)) 11) (((1 1 9 2)) 30)
                (((0 -3 6)) 9) (((4 4 -1 0 2)) 23) (((8 -8)) 2))))
    (flet ((solve (rows returns)
             (multiple-value-bind (program outcome task)
                 (solved-program 'three-steps '((x0 (:seq :int))) returns rows)
               (list (and program (term-size program))
                     (and program (run-on program task (vector 10 20)))
                     (outcome-search-work outcome)))))
      (let* ((plain (let ((*use-early-comparison* nil)) (solve rows '(:seq :int))))
             (level (let ((*use-early-comparison* :level)) (solve rows '(:seq :int))))
             (early (let ((*use-early-comparison* t)) (solve rows '(:seq :int))))
             (types (progn (reset-tallies)
                           (let ((*use-early-comparison* t) (*defer-mode* :types)) (solve rows '(:seq :int))))))
        (check-equal 4 (first plain))
        (check-equal (vector 41 21) (second plain))
        (dolist (other (list level early types))
          (check-equal (first plain) (first other))
          (check-equal (second plain) (second other)))
        ;; the integer-valued candidates of the level below waited, and were never evaluated
        (check (plusp (first (kernel-defer-counts *kernel*))))
        (check (plusp (second (kernel-defer-counts *kernel*))) "the answer was found between two passes")
        (check (< (third types) (third early))))
      ;; with the verb tables: the same answers, for a sequence and for an integer
      (let ((*vocabulary* (build-vocabulary *library* :words 3 :rows 48)))
        (check (vocabulary-words *vocabulary*))
        ;; LENGTH is the kernel's own, and has tables as the library's functions have
        (check (fast-tables *vocabulary* 'length 1))
        (check (fast-tables *vocabulary* 't2-rev 1))
        (let ((*use-early-comparison* t) (*defer-mode* :labels))
          (check-equal (list 4 (vector 41 21)) (subseq (solve rows '(:seq :int)) 0 2))
          (check-equal (list 4 62) (subseq (solve sums :int) 0 2)))
        ;; the labels of a column read by column are those read cell by cell
        (loop for (column type) in (list (list (vector (vector 1 2 3) (vector) (vector -4 0) (vector 7)) (seq-of :int))
                                         (list (vector 0 3 -2 5) :int))
              do (let ((slow (column-labels *vocabulary* column))
                       (fast (column-signature *vocabulary* column type))
                       (n (length column)))
                   (check (loop for labels in slow for j from 0
                                always (loop for r below n
                                             always (= (svref labels r) (svref fast (+ (* j n) r))))))))))))

(deftest test-the-early-comparison-runs-ahead
  ;; A candidate is compared as soon as its arguments exist. A term of two parts takes nothing
  ;; from the level below it, so it is found before that level is enumerated.
  (define-function 't2-rev '(s) (list (seq-of :int))
    '(tabulate (length s) (lambda (i) (at s (- (- (length s) 1) i)))))
  (define-function 't2-sum '(s) (list (seq-of :int)) '(fold 0 (lambda (a e) (+ a e)) s))
  (define-function 't2-mul '(s u) (list (seq-of :int) (seq-of :int))
    '(tabulate (length s) (lambda (i) (* (at s i) (at u i)))))
  (let ((*library* '(t2-rev t2-sum t2-mul)) (*solvers* '())
        ;; each element times its mirror image: (t2-mul x0 (t2-rev x0)), four nodes, with
        ;; arguments of one and two nodes and none of three
        (rows '((((3 1 4)) (12 1 12)) (((2 7)) (14 14)) (((5)) (25)) (((1 1 9 2)) (2 9 9 2))
                (((0 -3 6)) (0 9 0)) (((4 4 -1 0 2)) (8 0 1 0 8)) (((8 -8)) (-64 -64)))))
    (flet ((solve ()
             (multiple-value-bind (program outcome task)
                 (solved-program 'mirror-product '((x0 (:seq :int))) '(:seq :int) rows)
               (list (and program (term-size program))
                     (and program (run-on program task (vector 10 20 5)))
                     (outcome-search-work outcome)))))
      (let* ((level (let ((*use-early-comparison* :level)) (solve)))
             (ahead (progn (reset-tallies) (let ((*use-early-comparison* t)) (solve)))))
        (check-equal 4 (first level))
        (check-equal (vector 50 400 50) (second level))
        (check-equal (first level) (first ahead))
        (check-equal (second level) (second ahead))
        (check (plusp (third (kernel-defer-counts *kernel*))) "the answer was found before the level below it was enumerated")
        (check (< (third ahead) (third level)))))))

(deftest test-aggregate-routes-share-one-bank
  ;; There is one aggregate route for each library function that takes a sequence to an
  ;; integer. They differ only in that function: the element terms they try are the same, on
  ;; the same positions. So they share one space of positions and one bank (section 7.2).
  (define-function 't2-sum '(s) (list (seq-of :int)) '(fold 0 (lambda (a e) (+ a e)) s))
  (define-function 't2-count '(s) (list (seq-of :int)) '(fold 0 (lambda (a e) (+ a 1)) s))
  (let* ((*library* '(t2-sum t2-count)) (*solvers* '())
         (*search* (make-search-state))
         ;; the sum of the squares
         (task (read-task 'squares '((x0 (:seq :int))) :int
                          '((((3 1 4)) 26) (((2 7)) 53) (((5)) 25) (((1 1 9 2)) 87)
                            (((0 -3 6)) 45) (((8 -8)) 128) (((2 2 2)) 12))))
         (program (solve-rows task (task-rows task) 10000000))
         (banks (remove nil (mapcar #'problem-bank
                                    (remove-if-not (lambda (p) (string= "element" (problem-label p)))
                                                   (search-problems *search*))))))
    (check program)
    (check-equal 14 (values (run-term program (list (cons 'x0 (vector 1 2 3))))))
    (check (>= (length banks) 2) "both aggregate routes made an element problem")
    (check (every (lambda (bank) (eq bank (first banks))) banks))))

(deftest test-the-inverse-row-reads-an-argument
  ;; (t6-zip-add (t6-rev xs) (t6-inc ys)), with xs the longer on some rows and ys on others. The
  ;; exact inverse asks for a class whose column is (t6-zip-sub target k), and neither argument
  ;; is that: each is longer than the target on some row. The reading asks for a class that
  ;; begins as that column does, and the two classes are then checked forward.
  (t6-define-truncating-functions)
  (define-function 't6-rev '(s) (list (seq-of :int))
    '(tabulate (length s) (lambda (i) (at s (- (- (length s) 1) i)))))
  (define-function 't6-inc '(s) (list (seq-of :int)) '(tabulate (length s) (lambda (i) (+ (at s i) 1))))
  (let* ((*library* '(t6-zip-add t6-zip-sub t6-take t6-rev t6-inc))
         (read (list (t6-solver 0 t) (t6-solver 1 t)))
         (exact (list (t6-solver 0 t :reading-budget 0) (t6-solver 1 t :reading-budget 0)))
         (rows '((((1 2 3 4) (10 20)) (15 24)) (((5 0 -1) (2 3 4 9)) (2 4 10))
                 (((2 8) (1 1 1 1)) (10 4)) (((-3 4 2 1) (5 -2 0)) (7 1 5))
                 (((0 1 2) (9 8)) (12 10)) (((7 3 1 0 2) (4 5 6)) (7 6 8))
                 (((4) (3 3 3)) (8)) (((6 -2 5) (1)) (7)))))
    (flet ((solve (solvers budget)
             (let* ((*solvers* solvers)
                    (task (read-task 'zip-of-two '((xs (:seq :int)) (ys (:seq :int))) '(:seq :int) rows))
                    (outcome (solve-task task :budget budget)))
               (list (outcome-status outcome)
                     (and (outcome-program outcome)
                          (run-on (outcome-program outcome) task (vector 1 2 3) (vector 10 20)))
                     (outcome-search-work outcome)))))
      (let ((none (solve '() 200000)) (with (solve read 200000)) (without (solve exact 200000)))
        ;; the same answer each way; with the reading it is put together from its two arguments
        ;; of two nodes, held under the size-order rule as before, and accepted when the sizes
        ;; below its own are done, without the enumeration of its own
        (dolist (found (list none with without))
          (check-equal :solved (first found))
          (check-equal (vector 14 23) (second found)))
        (check (< (third with) (third none)))
        ;; the exact inverse finds nothing here, and costs its probes
        (check (>= (third without) (third none))))
      ;; work that reaches the two arguments and not the term of five nodes
      (check-equal :solved (first (solve read 30000)))
      (check-equal :unsolved (first (solve '() 30000))))))

(deftest test-the-names-of-inputs-are-free
  ;; A task may name its inputs as the kernel names its own variables: V0 and V1 are what a
  ;; construct binds, and WANTED is the right side of a requirement. The answer and its cost are
  ;; those of the same task under other names (weekend-second-audit.md section 9.2).
  (flet ((solved (params type rows)
           (let* ((*kernel* (fresh-kernel)) (*library* nil)
                  (out (solve-task (read-task 'names params type rows) :budget 100000)))
             (check-equal :solved (outcome-status out))
             (check-equal 0 (kernel-offers-refused *kernel*))
             (list (term->sexp (outcome-program out)) (outcome-work out)))))
    (let ((rows (loop for (xs k) in '(((1 2 3) 10) ((4 5) 1) ((7 7 7 2) 3) ((0) 5) ((9 8 7 6 5) 2)
                                      ((3 1) 4) ((2 2 2) 7) ((5 6 7) 0))
                      collect (list (list (coerce xs 'simple-vector) k)
                                    (map 'simple-vector (lambda (x) (+ x k)) xs)))))
      (destructuring-bind (program work) (solved '((v0 (:seq :int)) (v1 :int)) '(:seq :int) rows)
        (check-equal '(tabulate (length v0) (lambda (v2) (+ (at v0 v2) v1))) program)
        (check-equal work (second (solved '((xs (:seq :int)) (k :int)) '(:seq :int) rows)))))
    (let ((rows (loop for x from -4 to 4
                      append (loop for k from 0 to 2 collect (list (list x k) (+ x k))))))
      (destructuring-bind (program work) (solved '((wanted :int) (k :int)) :int rows)
        (check-equal '(+ wanted k) program)
        (check-equal work (second (solved '((x :int) (k :int)) :int rows)))))))

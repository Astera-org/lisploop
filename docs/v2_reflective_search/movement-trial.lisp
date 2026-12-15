(load (merge-pathnames "natural.lisp" *load-truename*))
(load (merge-pathnames "movement.lisp" *load-truename*))
(in-package #:lisploop2)

(defun example-task (element rows)
  (let ((ty (seq-of element)))
    (read-task 'anonymous (list (list 'x ty)) ty (loop for (xs y) in rows collect (list (list xs) y)))))

(defun propose-move (task dictionary mode budget)
  (let* ((bill (make-ledger)) (review (make-ledger)) (verify (make-ledger))
         (graph (movement-search dictionary mode task 11 bill budget))
         (q (routes-first graph))
         (term (when q (path-term q (car (task-params task))))))
    (when term (assert (not (check-sample term task (task-rows task) verify))))
    (multiple-value-bind (kind n other) (check-equal-words task graph term review 500000)
      (assert (<= (ledger-total bill) budget))
      (assert (<= (ledger-total review) 500000))
      (values term (list (routes-status graph) (and q (path-class-level q))
                         (routes-first-work graph) (ledger-total bill) (ledger-total verify)
                         (routes-states graph) (routes-edges graph) (routes-transitions graph)
                         (routes-pruned graph) (routes-unions graph) (routes-ties graph)
                         (shortest-count graph) kind n (ledger-total review) (and other (term->sexp other)))))))

(defun trial-answer (row id scope mode dictionary bill budget)
  (destructuring-bind (element given ordinary wide) row
    (let ((judge (make-ledger)) (task (example-task element given))
          (start (get-internal-run-time)))
      (multiple-value-bind (term fields) (propose-move task dictionary mode budget)
        (let ((usecs (round (* 1000000 (- (get-internal-run-time) start)) internal-time-units-per-second)))
          (flet ((check (rs)
                   (cond ((null term) 0)
                         ((check-sample term task (task-rows (example-task element rs)) judge) -1)
                         (t 1))))
            (let ((one (check ordinary)) (two (check wide)))
              (apply #'x5-row t id (type-kind element) scope mode (length dictionary) (ledger-total bill)
                     (append fields (list usecs one two (ledger-total judge) (and term (term->sexp term))))))))))))

(defun movement-trial (archive rows scope mode budget)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*solvers* nil) (*record* nil)
         (element (caar rows)) (bill (make-ledger)))
    (dolist (entry (agenda-entries archive)) (define-entry (form-entry entry)))
    (let ((actions (motion-dictionary (archive-scope archive scope) element bill)))
      (x5-row *error-output* (type-kind element) scope mode (ledger-total bill)
              (x5-names (mapcar (lambda (a) (op-name (motion-source a))) actions)))
      (loop for row in rows for id from 0 do
        (assert (equal (car row) element))
        (trial-answer row id scope mode actions bill budget)
        (finish-output)
        (when (zerop (mod id 10)) (compact-terms))))))

(defun trial-key (arg)
  (intern (string-upcase arg) :keyword))

(destructuring-bind (state data bank variant &optional (cap "500000")) (rest sb-ext:*posix-argv*)
  (let* ((scope (trial-key bank)) (mode (trial-key variant))
         (a (first (read-forms state))) (all (read-forms data)))
    (x5-row t 'id 'carrier 'scope 'mode 'names 'setup 'status 'depth 'first 'search 'verify
            'states 'edges 'transitions 'pruned 'unions 'ties 'paths 'review 'length 'extra
            'rival 'cpu-us 'ordinary 'wide 'judge 'program)
    (loop for rest = all then (nthcdr n rest) while rest
          for n = (or (position (caar rest) rest :key #'car :test-not #'equal) (length rest)) do
      (movement-trial a (subseq rest 0 n) scope mode (parse-integer cap)))))

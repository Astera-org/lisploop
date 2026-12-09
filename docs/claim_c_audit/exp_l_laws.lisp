;;; Experiment L: what would the laws of laws.lisp do to the terms of the record?
;;; A law book is collected from one bank over three integers; every sound program of the four
;;; public records is rewritten by its rules, inside lambdas as well. Counted: the programs that
;;; change, their nodes before and after, and the distinct programs before and after.
;;;
;;;   sbcl --script exp_l_laws.lisp COMMON.LISP MAX-SIZE TASKS-DIR RECORD-DIR
;;;
;;; Reads the kernel and changes nothing in it.

(load (second sb-ext:*posix-argv*))
(in-package #:lisploop2)
(defparameter *max* (parse-integer (third sb-ext:*posix-argv*)))
(defparameter *tasks-dir* (fourth sb-ext:*posix-argv*))
(defparameter *record-dir* (fifth sb-ext:*posix-argv*))

(defvar *seed* 20261208)
(defun rnd (n) (setf *seed* (mod (+ (* *seed* 1103515245) 12345) 2147483648)) (mod (ash *seed* -8) n))

(defparameter *book*
  (let* ((n 64) (space (make-space n :name :probe))
         (variables (list (var 'a :int) (var 'b :int) (var 'c :int)))
         (bank (make-bank space '(+ - * / mod < = if try))))
    (dolist (v variables)
      (add-leaf bank v (coerce (loop repeat n collect (- (rnd 15) 5)) 'simple-vector)))
    (add-constant bank 0 :int) (add-constant bank 1 :int)
    (let* ((book (collect-laws bank)) (ledger (make-ledger)) (t0 (get-internal-real-time))
           (end (enumerate bank *max* ledger most-positive-fixnum)))
      (format t "law book to size ~d: ~(~a~), ~d classes, ~d collisions, ~d laws kept, ~d rules, ~:d cells, ~,1f s~%"
              *max* end (bank-size bank) (law-book-collisions book) (length (law-book-laws book))
              (length (law-book-rules book)) (ledger-total ledger)
              (/ (- (get-internal-real-time) t0) internal-time-units-per-second 1.0))
      book)))

(defun normalize (term rules)
  "TERM rewritten by RULES until none applies, inside lambdas as well."
  (let ((term (case (term-kind term)
                (:app (app-op-retyped (term-head term) (mapcar (lambda (a) (normalize a rules)) (term-args term))))
                (:lam (lam (term-head term) (normalize (term-body term) rules)))
                (t term))))
    (let ((new (and (eq :app (term-kind term)) (rewrite-at-root term rules))))
      (if new (normalize new rules) term))))

(defun count-nodes (term)
  (1+ (loop for a in (term-args term) sum (count-nodes a))))

(let ((rules (law-book-rules *book*))
      (all-before (make-hash-table :test 'eq)) (all-after (make-hash-table :test 'eq))
      (t0 (get-internal-real-time)) (rewrites 0))
  (dolist (set '("lf250" "eclist" "sygus" "1darc"))
    (let ((tasks (make-hash-table :test 'equal))
          (before (make-hash-table :test 'eq)) (after (make-hash-table :test 'eq))
          (count 0) (changed 0) (broken 0) (nodes-before 0) (nodes-after 0) (failed 0) (examples '()))
      (dolist (form (read-forms (format nil "~a/~a.sexp" *tasks-dir* set)))
        (setf (gethash (getf form :name) tasks) form))
      (dolist (line (read-forms (format nil "~a/~a-record.sexp" *record-dir* set)))
        (when (eq :sound (getf line :verdict))
          (let* ((form (gethash (getf line :name) tasks))
                 (env (loop for (name type) in (getf form :params) collect (cons name (read-type type))))
                 (term (ignore-errors
                        (parse-term (let ((*package* (find-package '#:lisploop2))) (read-from-string (getf line :program)))
                                    env (read-type (getf form :returns))))))
            (if (null term)
                (incf failed)
                (let ((new (normalize term rules)))
                  (incf count) (incf rewrites)
                  (incf nodes-before (count-nodes term)) (incf nodes-after (count-nodes new))
                  (setf (gethash term before) t (gethash new after) t
                        (gethash term all-before) t (gethash new all-after) t)
                  (unless (eq term new)
                    (incf changed)
                    ;; does the rewritten program still give the rows of its task, held-out ones too?
                    (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns)
                                            (append (getf form :rows) (getf form :held-out)))))
                      (unless (every (lambda (row) (cell= (cdr row) (ignore-errors (program-value new task row))))
                                     (task-rows task))
                        (incf broken)))
                    (when (< (length examples) 3) (push (format nil "~a  ->  ~a" term new) examples))))))))
      (format t "~a: ~d sound programs read~@[ (~d not read)~]; ~d changed by the rules, of which ~d no longer give their task's rows; nodes ~d -> ~d; distinct programs ~d -> ~d~%~{    ~a~%~}"
              set count (and (plusp failed) failed) changed broken nodes-before nodes-after
              (hash-table-count before) (hash-table-count after) (reverse examples))))
  (format t "all four: distinct programs ~d -> ~d; ~d programs normalized in ~,2f s~%"
          (hash-table-count all-before) (hash-table-count all-after) rewrites
          (/ (- (get-internal-real-time) t0) internal-time-units-per-second 1.0)))

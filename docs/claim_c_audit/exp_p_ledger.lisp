;;; Experiment P: what the record of a search says about where its cells went, and what a route
;;; policy that knew the answer's path could have saved at most.
;;;
;;;   sbcl --script exp_p_ledger.lisp COMMON.LISP ARM SET BUDGET I N TASKS RECORD OUT
;;;
;;; ARM ledger: every task of the shard is solved by the default search with *RECORD* on. A line
;;;   gives its cells, the cells of each (route, wanted column or not) with the cells of
;;;   sub-problems taken out, and the cells on the answer's path.
;;; ARM scope: the tasks that are sound in the record are solved again with *GRAMMAR* cut to the
;;;   operators of the recorded program. An oracle: a ceiling for a policy that narrows scope.
;;;
;;; ARM budget: the tasks that are unsolved in the record are solved again at BUDGET cells, to see
;;;   what more cells buy.
;;;
;;; Reads the kernel and changes nothing in it.

(destructuring-bind (common arm set budget i n tasks record out) (rest sb-ext:*posix-argv*)
  (defparameter cl-user::*a* (list arm set (parse-integer budget) (parse-integer i) (parse-integer n) tasks record out))
  (load common))
(in-package #:lisploop2)
(setf *library* '())
(setf *solvers* (integer-solvers))

(defun hole-fill (requirement answer)
  "The term that ANSWER has where REQUIREMENT has its hole."
  (cond ((eq requirement answer) nil)
        ((eq (term-kind requirement) :hole) answer)
        (t (loop for a in (term-args requirement) for b in (term-args answer)
                 for f = (and (term-p a) (term-p b) (hole-fill a b))
                 when f return f))))

(defun subterms (term &optional (seen (make-hash-table :test 'eq)))
  (unless (gethash term seen)
    (setf (gethash term seen) t)
    (dolist (a (term-args term)) (when (term-p a) (subterms a seen))))
  seen)

(defun read-ledger (final)
  "From *RECORD*: total cells, an alist ((route . wanted) . cells), the cells on the path of the
program FINAL, and the number of root problems."
  (multiple-value-bind (problems pcols steps scols) (derivation *record*)
    (let* ((np (space-n problems)) (ns (space-n steps))
           (parent (column-named 'parent pcols)) (requirement (column-named 'requirement pcols))
           (answer (column-named 'answer pcols)) (outcome (column-named 'outcome pcols))
           (bits (column-named 'bits pcols))
           (sp (column-named 'problem scols)) (sr (column-named 'route scols)) (ss (column-named 'spent scols))
           (subs (make-array ns :initial-element '())) (exclusive (make-array ns))
           (fill (make-array np :initial-element nil)) (on (make-array np :initial-element nil))
           (winners (make-array np :initial-element '()))
           (unclaimed '()) (ledger '()) (kinds '()) (total 0) (anomalies 0))
      ;; each step takes the steps of its problem's children that no step has taken yet
      (dotimes (s ns)
        (let ((p (svref sp s)) (mine '()) (rest '()))
          (dolist (u unclaimed)
            (if (eql p (svref parent (svref sp u))) (push u mine) (push u rest)))
          (setf unclaimed (cons s (nreverse rest)) (svref subs s) mine
                (svref exclusive s) (- (svref ss s) (loop for u in mine sum (svref ss u))))
          (when (minusp (svref exclusive s)) (incf anomalies))))
      (dolist (u unclaimed)
        (if (none-p (svref parent (svref sp u))) (incf total (svref ss u)) (incf anomalies)))
      ;; the ledger
      (dotimes (s ns)
        (let* ((p (svref sp s))
               (key (cons (if (none-p (svref sr s)) :setup (nth (svref sr s) *route-names*))
                          (not (none-p (svref bits p)))))
               (cell (assoc key ledger :test #'equal)))
          (if cell (incf (cdr cell) (svref exclusive s)) (push (cons key (svref exclusive s)) ledger))))
      ;; the same cells by what the step's problem was asked for (PROBLEM-KIND: the names of its holes)
      (dotimes (s ns)
        (let* ((key (format nil "~(~{~a~^+~}~)" (problem-kind (svref requirement (svref sp s)))))
               (cell (assoc key kinds :test #'string=)))
          (if cell (incf (cdr cell) (svref exclusive s)) (push (cons key (svref exclusive s)) kinds))))
      ;; the problems on the path of FINAL
      (dotimes (p np)
        (when (and (eql 1 (svref outcome p)) (not (none-p (svref answer p))))
          (setf (svref fill p) (hole-fill (svref requirement p) (svref answer p)))))
      (let ((inside (and final (subterms final))))
        (dotimes (p np)   ; parents come before their children
          (when (and inside (svref fill p) (gethash (svref fill p) inside)
                     (if (none-p (svref parent p)) (eq (svref fill p) final) (svref on (svref parent p))))
            (setf (svref on p) t))))
      (dotimes (s ns)
        (when (and (svref on (svref sp s)) (not (none-p (svref sr s)))
                   (some (lambda (u) (svref on (svref sp u))) (svref subs s)))
          (pushnew (svref sr s) (svref winners (svref sp s)))))
      (dotimes (p np)
        (when (and (svref on p) (null (svref winners p)))
          (setf (svref winners p) (list (position :leaf *route-names*)))))
      (labels ((path-cells (s)
                 (let ((p (svref sp s)))
                   (if (and (svref on p) (or (none-p (svref sr s)) (member (svref sr s) (svref winners p))))
                       (+ (svref exclusive s) (loop for u in (svref subs s) sum (path-cells u)))
                       0))))
        (values total ledger
                (loop for u in unclaimed
                      when (none-p (svref parent (svref sp u)))
                        ;; a root that is not the one FINAL came from is counted whole
                        sum (if (svref on (svref sp u)) (path-cells u) (svref ss u)))
                (count-if #'none-p parent) anomalies
                (loop for p below np when (and (svref on p) (none-p (svref parent p)))
                      collect (mapcar (lambda (r) (nth r *route-names*)) (svref winners p)))
                kinds)))))

(defun held-rows (form task)
  (let ((types (mapcar #'term-type (task-params task))))
    (loop for (inputs output) in (getf form :held-out)
          collect (cons (mapcar #'read-value inputs types) (read-value output (task-returns task))))))

(defun operators-of (sexp)
  (cond ((atom sexp) '())
        ((eq (first sexp) 'lambda) (operators-of (third sexp)))
        (t (adjoin (first sexp) (reduce #'union (mapcar #'operators-of (rest sexp)) :initial-value '())))))

(destructuring-bind (arm set budget i n tasks record out) cl-user::*a*
  (declare (ignorable set))
  (let ((recorded (make-hash-table :test 'equal)))
    (dolist (line (read-forms record)) (setf (gethash (getf line :name) recorded) line))
    (with-open-file (o out :direction :output :if-exists :supersede)
      (loop for form in (read-forms tasks) for place from 0
            for old = (gethash (getf form :name) recorded)
            when (and (= i (mod place n)) (or (string= arm "ledger")
                          (and (string= arm "scope") (eq :sound (getf old :verdict)))
                          (and (string= arm "budget") (eq :unsolved (getf old :verdict))))
                      ;; SKIP names tasks to leave out: a search that overflows the stack cannot be caught
                      (not (search (format nil " ~(~a~) " (getf form :name))
                                   (format nil " ~a " (or (sb-ext:posix-getenv "SKIP") "")))))
              do (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows)))
                        (held (held-rows form task)))
                   (compact-terms)
                   (cond
                     ((string= arm "ledger")
                      (let* ((*record* (make-record))
                             (outcome (solve-task task :budget budget))
                             (program (outcome-program outcome)))
                        (multiple-value-bind (total ledger path roots anomalies root-winners kinds) (read-ledger program)
                          (format o "~(~a~) ~(~a~) recorded=~(~a~) cells=~d recorded-cells=~d total=~d path=~d roots=~d anomalies=~d winners=~(~a~) |~{ ~(~a~)~} |~{ ~a~}~%"
                                  (getf form :name) (or (getf form :family) "-") (getf old :verdict)
                                  (outcome-work outcome) (getf old :cells) total (if program path -1) roots anomalies
                                  (substitute #\_ #\Space (princ-to-string root-winners))
                                  (loop for ((route . wanted) . cells) in ledger
                                        collect (format nil "~a/~:[open~;wanted~]=~d" route wanted cells))
                                  (loop for (kind . cells) in kinds
                                        when (plusp cells) collect (format nil "~a=~d" kind cells))))))
                     (t
                      (let* ((ops (and (string= arm "scope")
                                       (operators-of (let ((*package* (find-package '#:lisploop2)))
                                                       (read-from-string (getf old :program))))))
                             (*grammar* (if (string= arm "scope")
                                            (remove-if-not (lambda (op) (member op ops)) *grammar*)
                                            *grammar*))
                             (outcome (solve-task task :budget budget))
                             (program (outcome-program outcome))
                             (score (and program
                                         (count-if (lambda (row) (cell= (cdr row) (ignore-errors (program-value program task row))))
                                                   held))))
                        (format o "~(~a~) ~(~a~) status=~(~a~) cells=~d recorded-cells=~d score=~a held=~d same=~a grammar=~d | ~a~%"
                                (getf form :name) (or (getf form :family) "-") (outcome-status outcome)
                                (outcome-work outcome) (getf old :cells) score (length held)
                                (if (and program (equal (princ-to-string program) (getf old :program))) 1 0)
                                (length *grammar*) (or program "")))))
                   (finish-output o))))))

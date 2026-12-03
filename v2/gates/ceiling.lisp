;;; Not a gate: what putting off the level below the answer could save (plan section 7.2, step 2).
;;;
;;;   sbcl --dynamic-space-size 20000 --script gates/x4.lisp bylevel
;;;   sbcl --dynamic-space-size 20000 --script gates/ceiling.lisp [words=SCORE,LABELS,PARTS]
;;;
;;; For each held-out task that the early comparison, made level by level, solved soundly with a
;;; term found by enumeration, a bank is built as the search builds it and enumerated to the
;;; level below the answer. Every candidate of that level is then judged, before it is evaluated, by the test of
;;; the tentative pass: could one more operator take its result to the target? First by its type
;;; alone, then by the verb tables as well. The script reports what share of that level's work
;;; lies in candidates the test would put off, and whether the answer can still be put together
;;; from the classes that are left. It changes nothing in the search: it is the ceiling of what
;;; a search that puts those candidates off can save.

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(in-package #:lisploop2)

(defun results-path (name)
  (merge-pathnames (concatenate 'string "results/" name) cl-user::*gates-directory*))

(defun early-lines ()
  "The tasks of the arm that compares level by level, as (name operators verdict cells program-text)."
  (with-open-file (in (results-path "x4-bylevel.txt"))
    (let ((*package* (find-package '#:lisploop2)))
      (loop for line = (read-line in nil) while line
            collect (let* ((bar (position #\| line))
                           (head (with-input-from-string (s (subseq line 0 bar))
                                   (loop for x = (read s nil :eof) until (eq x :eof) collect x)))
                           (program (subseq line (+ 2 (position #\| line :from-end t)))))
                      (list (first head) (second head) (fourth head) (fifth head) program))))))

(defun has-lambda-p (term)
  (or (eq :lam (term-kind term))
      (and (member (term-kind term) '(:app :lam)) (some #'has-lambda-p (term-args term)))))

(defstruct tally (count 0) (cells 0))
;; Not named TALLY: that is a function of the kernel (reflect.lisp).
(defun add-cells (tally cells) (incf (tally-count tally)) (incf (tally-cells tally) cells))

(defun measure (task program vocabulary)
  "Enumerate the bank of TASK's root to the level below PROGRAM and judge that level. Returns a
plist, or nil when PROGRAM is not a term that enumeration finds at a level above the second."
  (let* ((rows (task-rows task)) (type (task-returns task)) (answer (term-size program))
         (level (- answer 1)))
    (when (and (eq :app (term-kind program)) (not (has-lambda-p program)) (>= level 2))
      (let* ((space (make-space (length rows) :name (task-name task)))
             (n (space-n space))
             (target (map 'simple-vector #'cdr rows))
             (bank (make-bank space (append *grammar* *library*) :types (list type :int :bool)))
             (ledger (make-ledger)))
        (loop for v in (task-params task) for k from 0
              do (add-leaf bank v (map 'simple-vector (lambda (row) (nth k (car row))) rows)))
        (loop for (ctype . entries) in *constants*
              do (dolist (entry entries) (add-constant bank (constant-entry-value entry) ctype)))
        (enumerate bank (- level 1) ledger most-positive-fixnum)
        (let* ((below (ledger-total ledger))
               (consumers (loop for op in (fix-operators bank)
                                when (and (= 1 (op-arity op)) (equal type (op-res op)))
                                  collect (cons op 0)))
               (by-type (aim-at consumers nil target type))
               (by-labels (aim-at consumers vocabulary target type))
               (signatures (make-hash-table :test 'eq))
               (kept-by-type (make-hash-table)) (kept-by-labels (make-hash-table))
               (all (make-tally)) (off-type (make-tally)) (off-labels (make-tally))
               (library (make-tally)) (reads 0) (labelled 0) (last below) (groups '())
               (views (make-hash-table :test 'eq)))
          (flet ((signature (c)
                   (or (gethash c signatures)
                       (multiple-value-bind (s work) (column-signature vocabulary (cls-col c) (cls-type c))
                         (incf labelled work)
                         (setf (gethash c signatures) s)))))
            (setf (bank-on-evaluate bank)
                  (lambda (op args buffer)
                    (let* ((cost (- (ledger-total ledger) last))
                           (view (or (gethash op views)
                                     (setf (gethash op views) (aim-view by-labels vocabulary op))))
                           (type-keeps (not (eq :put-off (aim-view by-type nil op))))
                           (labels-keep (and type-keeps
                                             (or (eq view :keep)
                                                 (multiple-value-bind (reach count)
                                                     (labels-reach-p view (mapcar #'signature args) n)
                                                   (incf reads count)
                                                   reach))))
                           (class (and (some (lambda (v) (not (status-p v))) buffer)
                                       (let ((old (lookup bank buffer (op-res op))))
                                         (cond ((null old) (bank-size bank))
                                               ((= (cls-size old) level) (cls-id old)))))))
                      (setf last (ledger-total ledger))
                      (add-cells all cost)
                      (incf (getf groups (intern (format nil "~:[OWN~;LIBRARY~]-~a"
                                                         (member (op-name op) *library*)
                                                         (cond ((seq-type-p (op-res op)) "SEQUENCE")
                                                               ((eq :int (op-res op)) "INTEGER")
                                                               (t "OTHER")))
                                                 :keyword)
                                  0)
                            cost)
                      (when (consp view) (add-cells library cost))
                      (cond ((not type-keeps) (add-cells off-type cost))
                            ((not labels-keep) (add-cells off-labels cost)))
                      (when class
                        (when type-keeps (setf (gethash class kept-by-type) t))
                        (when labels-keep (setf (gethash class kept-by-labels) t))))))
            (enumerate bank level ledger most-positive-fixnum)
            (setf (bank-on-evaluate bank) nil))
          ;; can the answer be put together from what the first pass would have stored?
          (flet ((found-among (kept)
                   (let ((cursor (make-cursor :size answer
                                              :ops (remove-if-not (lambda (op) (equal type (op-res op)))
                                                                  (fix-operators bank)))))
                     (loop
                       (multiple-value-bind (op args) (next-candidate bank cursor)
                         (cond ((null op) (return nil))
                               ((and (every (lambda (c) (or (< (cls-size c) level) (gethash (cls-id c) kept)))
                                            args)
                                     (candidate-matches-p op args target n))
                                (return t))))))))
            (list :level level :below below
                  :all (tally-cells all) :candidates (tally-count all)
                  :library (tally-cells library)
                  :off-type (tally-cells off-type) :off-type-count (tally-count off-type)
                  :off-labels (tally-cells off-labels) :off-labels-count (tally-count off-labels)
                  :reads reads :labelled labelled :groups groups
                  :found-without (found-among (make-hash-table))
                  :found-type (found-among kept-by-type)
                  :found-labels (found-among kept-by-labels))))))))

(let* ((entries (let ((*library* '())) (load-library (results-path "library.sexp"))))
       (names (mapcar #'entry-name entries))
       (*library* (copy-list names))
       (vocabulary (apply #'build-vocabulary names (vocabulary-options)))
       (forms (make-hash-table)))
  (dolist (form (read-forms (results-path "tasks/battery.sexp")))
    (setf (gethash (getf form :name) forms) form))
  (format t "The ceiling of putting off the level below the answer, on the held-out tasks that the early comparison, made level by level, solved soundly.~%")
  (format t "The vocabulary: ~,1f s, ~:d cells~%~{   ~a~%~}" (vocabulary-seconds vocabulary)
          (vocabulary-cells vocabulary) (vocabulary-notes vocabulary))
  (let ((measured '()) (skipped 0) (t0 (get-internal-real-time)))
    (loop for (name operators verdict cells text) in (early-lines)
          do (when (eq verdict 'sound)
               (let* ((form (gethash name forms))
                      (task (read-task name (getf form :params) (getf form :returns) (getf form :rows)))
                      (program (parse-term (let ((*package* (find-package '#:lisploop2))) (read-from-string text))
                                           (mapcar (lambda (v) (cons (term-head v) (term-type v))) (task-params task))
                                           (task-returns task)))
                      (result (progn (compact-terms) (measure task program vocabulary))))
                 (if result
                     (push (list* :name name :operators operators :cells cells
                                  :kind (if (seq-type-p (task-returns task)) :seq :int) result)
                           measured)
                     (incf skipped)))))
    (setf measured (nreverse measured))
    (format t "~d tasks measured in ~,1f s; ~d passed over (the answer has a lambda, or lies at the second level).~%"
            (length measured) (seconds-since t0) skipped)
    (flet ((total (key chosen) (reduce #'+ chosen :key (lambda (m) (getf m key))))
           (share (part whole) (if (zerop whole) 0 (* 100.0 (/ part whole)))))
      (format t "~%~22a ~6a ~14a ~14a ~9a ~9a ~9a ~11a ~11a~%" "tasks" "count" "search cells" "level below"
              "by type" "by labels" "both" "found/type" "found/both")
      (flet ((line (label chosen)
               (let ((cells (total :cells chosen)) (all (total :all chosen))
                     (off-type (total :off-type chosen)) (off-labels (total :off-labels chosen)))
                 (format t "~22a ~6d ~14:d ~14:d ~8,1f% ~8,1f% ~8,1f% ~11d ~11d~%" label (length chosen) cells all
                         (share off-type all) (share off-labels all) (share (+ off-type off-labels) all)
                         (count-if (lambda (m) (getf m :found-type)) chosen)
                         (count-if (lambda (m) (getf m :found-labels)) chosen)))))
        (line "all" measured)
        (line "  a sequence wanted" (remove :int measured :key (lambda (m) (getf m :kind))))
        (line "  an integer wanted" (remove :seq measured :key (lambda (m) (getf m :kind))))
        (dolist (k '(2 3 4))
          (line (format nil "  made with ~d operators" k)
                (remove-if-not (lambda (m) (= k (getf m :operators))) measured))))
      (let* ((cells (total :cells measured)) (all (total :all measured))
             (saved-type (reduce #'+ measured :key (lambda (m) (if (getf m :found-type) (getf m :off-type) 0))))
             (saved-both (reduce #'+ measured
                                 :key (lambda (m) (if (getf m :found-labels)
                                                      (+ (getf m :off-type) (getf m :off-labels))
                                                      0)))))
        (dolist (kind '(:seq :int))
          (let ((chosen (remove kind measured :test-not #'eq :key (lambda (m) (getf m :kind)))) (sums '()))
            (dolist (m chosen)
              (loop for (group cells) on (getf m :groups) by #'cddr do (incf (getf sums group 0) cells)))
            (format t "~%Where ~:[an integer~;a sequence~] is wanted: the bank below that level took ~:d cells, and that level ~:d, made of~%"
                    (eq kind :seq) (total :below chosen) (total :all chosen))
            (loop for (group cells) on sums by #'cddr
                  do (format t "   ~28a ~14:d  ~5,1f%~%" (string-downcase group) cells (share cells (total :all chosen))))))
        (format t "~%The level below the answer is ~,1f% of the cells of these searches.~%" (share all cells))
        (format t "Of that level, the cells in candidates of library functions, which are the ones the tables can judge: ~,1f%.~%"
                (share (total :library measured) all))
        (let ((free (remove-if-not (lambda (m) (getf m :found-without)) measured)))
          (format t "Answers that take no argument from the level below them: ~d tasks. That level took ~:d cells there, ~,1f% of these searches, and such an answer can be compared before any of it is enumerated.~%"
                  (length free) (total :all free) (share (total :all free) cells))
          (let ((others (remove-if (lambda (m) (getf m :found-without)) measured)))
            (format t "On the other ~d tasks, put off by type and labels where the answer is still found: ~:d cells, ~,1f% of these searches.~%"
                    (length others)
                    (reduce #'+ others :key (lambda (m) (if (getf m :found-labels)
                                                            (+ (getf m :off-type) (getf m :off-labels))
                                                            0)))
                    (share (reduce #'+ others :key (lambda (m) (if (getf m :found-labels)
                                                                   (+ (getf m :off-type) (getf m :off-labels))
                                                                   0)))
                           cells))))
        (format t "Put off by type, where the answer is still found: ~:d cells, ~,1f% of these searches.~%"
                saved-type (share saved-type cells))
        (format t "Put off by type and labels, where the answer is still found: ~:d cells, ~,1f% of these searches.~%"
                saved-both (share saved-both cells))
        (format t "The cost of the label test: ~:d table reads, and ~:d cells to label the classes below that level.~%"
                (total :reads measured) (total :labelled measured))
        (let ((more (sort (remove-if-not (lambda (m) (> (getf m :all) (getf m :cells))) measured)
                          #'> :key (lambda (m) (- (getf m :all) (getf m :cells))))))
          (format t "Tasks where that level, enumerated in full as here, is more than the whole search spent: ~d, with ~:d cells in that level and ~:d in their searches. The three largest: ~{~(~a~)~^, ~}~%"
                  (length more) (total :all more) (total :cells more)
                  (loop for m in more repeat 3
                        collect (format nil "~a (level ~:d, search ~:d)" (getf m :name) (getf m :all) (getf m :cells)))))
        (format t "Tasks where the labels put off a class that the answer needs: ~{~(~a~)~^ ~}~%"
                (loop for m in measured
                      when (and (getf m :found-type) (not (getf m :found-labels))) collect (getf m :name)))))))

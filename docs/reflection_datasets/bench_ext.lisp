;;; Benchmark harness for out-of-tree patched kernel (/tmp/rds_work/k1/v2).
;;; Mirrors docs/datasets/bench.lisp line-for-line in output format and cell accounting, while
;;; adding switches for the out-of-tree extensions and guarded witness libraries:
;;;   kernel-dir=DIR       path to k0/v2 or k1/v2
;;;   two-mode=1           enable *TWO-MODE-RESIDUALS*
;;;   residual-mdl=1       enable *RESIDUAL-MDL* (and *TWO-MODE-RESIDUALS*)
;;;   staged=1             enable *USE-STAGED-RESIDUALS*
;;;   prefix-inv=1         enable *USE-PREFIX-INVERSES*
;;;   det=1                enable *USE-DETERMINIZE*
;;;   endomap=1            enable *USE-ENDOMAP*
;;;   guarded-lib=FILE     load learned library entries with :guard tags (:same-len, :shrink-len,
;;;                        :grow-len, :subseq, :scalar, :any) and include only entries whose guard
;;;                        holds on the current task's given rows (preventing ladder=1 bloat).

(defun cl-user::cli-arg (key &optional default)
  (let* ((prefix (concatenate 'string key "="))
         (found (find-if (lambda (a) (and (> (length a) (length prefix))
                                          (string= prefix (subseq a 0 (length prefix)))))
                         sb-ext:*posix-argv*)))
    (if found (subseq found (length prefix)) default)))

(defparameter cl-user::*target-v2-dir*
  (let ((kd (cl-user::cli-arg "kernel-dir")))
    (if kd
        (pathname (if (char= #\/ (char kd (1- (length kd)))) kd (concatenate 'string kd "/")))
        (merge-pathnames "../../v2/" (make-pathname :name nil :type nil :defaults *load-truename*)))))

(load (merge-pathnames "gates/common.lisp" cl-user::*target-v2-dir*))
(load (merge-pathnames "gates/ladder.lisp" cl-user::*target-v2-dir*))
(in-package #:lisploop2)

(defun arg (key &optional default) (cl-user::cli-arg key default))
(defun int-arg (key default) (let ((a (arg key))) (if a (parse-integer a) default)))

(defun corrupt (output)
  (cond ((integerp output) (1+ output))
        ((and (consp output) (integerp (first output))) (cons (1+ (first output)) (rest output)))
        (t output)))

(defun noisy-rows (rows k seed)
  (let ((state (sb-ext:seed-random-state seed)) (rows (copy-list rows)) (done 0) (tries 0))
    (loop while (and (< done k) (< tries 1000))
          do (incf tries)
             (let* ((i (random (length rows) state)) (row (nth i rows))
                    (new (corrupt (second row))))
               (unless (or (equal new (second row)) (getf (cddr row) :noisy))
                 (setf (nth i rows) (list (first row) new :noisy t))
                 (incf done))))
    (mapcar (lambda (row) (list (first row) (second row))) rows)))

(defun guard-matches-task-p (guard task)
  "Cheap O(rows) base-value trigger check for guarded witness admission."
  (let ((rows (task-rows task))
        (ret (task-returns task))
        (p1-type (and (task-params task) (term-type (first (task-params task))))))
    (case guard
      (:scalar (eq ret :int))
      (:same-len (and (equal ret '(:seq :int)) (equal p1-type '(:seq :int))
                      (every (lambda (r) (= (length (cdr r)) (length (first (car r))))) rows)))
      (:shrink-len (and (equal ret '(:seq :int)) (equal p1-type '(:seq :int))
                        (every (lambda (r) (<= (length (cdr r)) (length (first (car r))))) rows)
                        (some (lambda (r) (< (length (cdr r)) (length (first (car r))))) rows)))
      (:grow-len (and (equal ret '(:seq :int)) (equal p1-type '(:seq :int))
                      (every (lambda (r) (>= (length (cdr r)) (length (first (car r))))) rows)
                      (some (lambda (r) (> (length (cdr r)) (length (first (car r))))) rows)))
      (:subseq (and (equal ret '(:seq :int)) (equal p1-type '(:seq :int))
                    (every (lambda (r) (subsequence-p (cdr r) (first (car r)))) rows)))
      (t t))))

(defun sexp-node-count (s)
  (cond ((atom s) 1)
        ((eq (first s) 'lambda) (sexp-node-count (third s)))
        (t (1+ (reduce #'+ (mapcar #'sexp-node-count (rest s)) :initial-value 0)))))

(defun load-guarded-library (path base-names)
  "Load library entries from PATH, set tiny unfolded-size tie-breaker prices in *PRICES* so
distinct-complexity macros never masquerade as equal-size rivals, and return (name . guard) alist."
  (let* ((*library* (copy-list base-names))
         (forms (read-forms path))
         (guards '()))
    (dolist (entry (load-library path))
      ;; Add 1/64th node per unfolded AST node so smaller true abstractions strictly beat larger ones
      (push (cons (entry-name entry) (+ 1d0 (* 0.015625d0 (sexp-node-count (entry-program entry)))))
            *prices*))
    (dolist (f forms (nreverse guards))
      (push (cons (getf f :name) (or (getf f :guard) :any)) guards))))

(let* ((entries (let ((*library* '())) (load-library (library-path))))
       (names (mapcar #'entry-name entries))
       (more (and (arg "extra-library")
                  (mapcar #'entry-name (let ((*library* (copy-list names)))
                                         (load-library (arg "extra-library"))))))
       (guarded (and (arg "guarded-lib")
                     (load-guarded-library (arg "guarded-lib") (append names more))))
       (scope (arg "scope" "all"))
       (budget (int-arg "budget" 50000000))
       (extra (int-arg "extra-rows" 0))
       (noise (int-arg "noise" 0))
       (limit (int-arg "limit" nil))
       (filter (arg "filter" "all"))
       (shard (let ((s (arg "shard")))
                (and s (let ((slash (position #\/ s)))
                         (cons (parse-integer s :end slash) (parse-integer s :start (1+ slash)))))))
       (forms (read-forms (arg "tasks")))
       (forms (cond ((member filter '("x4held" "x4counts") :test #'string=)
                     (let ((k -1))
                       (loop for form in forms
                             when (every (lambda (name) (member name names)) (getf form :uses))
                               when (eq (oddp (incf k)) (string= filter "x4held")) collect form)))
                    ((string= filter "symheld")
                     (remove-if-not (lambda (form) (getf form :held)) forms))
                    ((member filter '("even" "odd") :test #'string=)
                     (loop for form in forms for idx from 0
                           when (eq (evenp idx) (string= filter "even")) collect form))
                    (t forms)))
       (forms (if limit (subseq forms 0 (min limit (length forms))) forms))
       (ladder (arg "ladder"))
       (learned '())
       (counts (list :sound 0 :impostor 0 :underdetermined 0 :unsolved 0 :other 0))
       (cells 0) (seconds 0) (index -1))
  (when (arg "max-size") (setf *max-size* (int-arg "max-size" 12)))
  (setf *solvers* (integer-solvers))
  (when (arg "laws")
    (setf *law-solvers* (law-solvers names))
    (setf *use-laws* t))
  (when (boundp '*two-mode-residuals*)
    (when (or (arg "two-mode") (arg "residual-mdl")) (setf (symbol-value '*two-mode-residuals*) t))
    (when (arg "residual-mdl") (setf (symbol-value '*residual-mdl*) t))
    (when (arg "staged") (setf (symbol-value '*use-staged-residuals*) t))
    (when (arg "prefix-inv") (setf (symbol-value '*use-prefix-inverses*) t))
    (when (arg "det") (setf (symbol-value '*use-determinize*) t))
    (when (arg "endomap") (setf (symbol-value '*use-endomap*) t)))
  (with-open-file (out (arg "out") :direction :output :if-exists :supersede)
    (dolist (form forms)
      (incf index)
      (when (or (null shard) (= (car shard) (mod index (cdr shard))))
        (let* ((held-forms (getf form :held-out))
               (given (append (getf form :rows) (subseq held-forms 0 (min extra (length held-forms)))))
               (held-forms (nthcdr (min extra (length held-forms)) held-forms))
               (given (if (plusp noise) (noisy-rows given noise (+ 20261206 index)) given))
               (task (read-task (getf form :name) (getf form :params) (getf form :returns) given))
               (types (mapcar #'term-type (task-params task)))
               (held (loop for (inputs output) in held-forms
                           collect (cons (mapcar #'read-value inputs types)
                                         (read-value output (task-returns task)))))
               (uses (getf form :uses))
               (active-guarded (loop for (gname . gkind) in guarded
                                     when (guard-matches-task-p gkind task) collect gname))
               (*library* (append
                           (cond ((string= scope "all") (copy-list names))
                                 ((string= scope "none") '())
                                 ((string= scope "only-used")
                                  (remove-if-not (lambda (n) (member n uses)) names))
                                 ((string= scope "minus-used")
                                  (remove-if (lambda (n) (member n uses)) names))
                                 (t (error "scope?")))
                           more active-guarded (reverse learned))))
          (when (fboundp (find-symbol "CLEAR-EXTENSION-SEARCH-CACHES" '#:lisploop2))
            (funcall (find-symbol "CLEAR-EXTENSION-SEARCH-CACHES" '#:lisploop2)))
          (compact-terms)
          (let* ((outcome (handler-case
                              (sb-ext:with-timeout 15
                                (solve-task task :budget budget))
                            (sb-ext:timeout ()
                              (make-outcome :status :unsolved :work budget :search-work budget :seconds 15.0))))
                 (program (outcome-program outcome))
                 (score (and program
                             (count-if (lambda (row) (cell= (cdr row) (program-value program task row)))
                                       held)))
                 (verdict (verdict outcome score (length held)))
                 (guess (or program (outcome-held outcome)))
                 (guess-score (and guess
                                   (count-if (lambda (row)
                                               (cell= (cdr row) (ignore-errors (program-value guess task row))))
                                             held)))
                 (key (case verdict
                        ((:sound :impostor :unsolved) verdict)
                        ((:underdetermined :underdetermined-with-a-fit) :underdetermined)
                        (t :other))))
            (when (and ladder (eq :solved (outcome-status outcome)))
              (define-from-task task program)
              (push (task-name task) learned))
            (incf (getf counts key))
            (incf cells (outcome-work outcome))
            (incf seconds (outcome-seconds outcome))
            (format out "~(~a~) ~a ~(~a~) ~d ~,3f ~@[~d~]/~d guess=~d | ~a | ~a | ~a~%" (getf form :name)
                    (or (getf form :operators) (getf form :family) "-") verdict
                    (outcome-work outcome) (outcome-seconds outcome) score (length held)
                    (or guess-score 0)
                    (or (getf form :made-from) "") (or program "")
                    (or (outcome-held outcome) ""))
            (finish-output out))))))
  (format t "~a scope=~a budget=~:d extra-rows=~d noise=~d: sound ~d, impostors ~d, not determined ~d, unsolved ~d; cells ~:d; ~,1f s~%"
          (file-namestring (arg "tasks")) scope budget extra noise
          (getf counts :sound) (getf counts :impostor) (getf counts :underdetermined)
          (getf counts :unsolved) cells seconds))

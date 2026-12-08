;;; Run the default search of a kernel on a task file with the instrument of reach.lisp, and
;;; write for each task what each abstraction would keep of its work.
;;;
;;;   sbcl --noinform --dynamic-space-size 16000 --script reach_bench.lisp kernel=DIR tasks=FILE out=FILE [OPTION ...]
;;;
;;;   kernel=DIR    the v2/ directory to load (a snapshot: nothing in it is written)
;;;   scope=all|none   the 51 functions of gates/library.sexp in scope, or none
;;;   filter=all|x4held   as docs/datasets/bench.lisp
;;;   budget=N, shard=I/N, limit=N
;;;   absn=LIST     comma-separated: types, hand, handj, learned, learnedj, kernel6
;;;                 (j: the features of a kind merged into one; kernel6: the words that
;;;                 BUILD-VOCABULARY chooses for the 51)
;;;   domain=kernel|tasks   where the made-up rows of the probes come from: drawn as vocab.lisp
;;;                 draws them, or from the inputs of the tasks of the file
;;;   probe-rows=N  made-up rows (300)
;;;   if=0          leave the conditional out of the graph (default: in)
;;;   plain=1       no instrument at all: the search only, to check that the cells agree
;;;   arm=types|tentative   with plain=1: arm 3 of X4 (each level in passes by type) or arm 6
;;;                 (passes by type and by the verb tables of a vocabulary built for the scope)
;;;   probe-cost=N per-operator=N   for arm=tentative: the vocabulary's probes come from a bank
;;;                 enumerated to size N (the kernel's own is 5), N samples for each operator (8)

(defun cl-user::cmd-arg (key &optional default)
  (let* ((prefix (concatenate 'string key "="))
         (found (find-if (lambda (a) (and (> (length a) (length prefix))
                                          (string= prefix (subseq a 0 (length prefix)))))
                         sb-ext:*posix-argv*)))
    (if found (subseq found (length prefix)) default)))

(defparameter cl-user::*here* (make-pathname :name nil :type nil :defaults *load-truename*))
(load (merge-pathnames "gates/common.lisp" (pathname (cl-user::cmd-arg "kernel"))))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(load (merge-pathnames "reach.lisp" cl-user::*here*))
(in-package #:lisploop2)

(defun arg (key &optional default) (cl-user::cmd-arg key default))
(defun int-arg (key default) (let ((a (arg key))) (if a (parse-integer a) default)))
(defun split-commas (text)
  (loop for start = 0 then (1+ comma)
        for comma = (position #\, text :start start)
        collect (subseq text start comma) while comma))

(load (merge-pathnames "pool.lisp" cl-user::*here*))

(let* ((entries (let ((*library* '())) (load-library (library-path))))
       (names (mapcar #'entry-name entries))
       (scope (arg "scope" "all"))
       (budget (int-arg "budget" 50000000))
       (limit (int-arg "limit" nil))
       (filter (arg "filter" "all"))
       (plain (arg "plain"))
       (if-edges (not (equal (arg "if") "0")))
       (shard (let ((s (arg "shard")))
                (and s (let ((slash (position #\/ s)))
                         (cons (parse-integer s :end slash) (parse-integer s :start (1+ slash)))))))
       (forms (read-forms (arg "tasks")))
       (forms (if (string= filter "x4held")
                  (let ((k -1))
                    (loop for form in forms
                          when (every (lambda (name) (member name names)) (getf form :uses))
                            when (oddp (incf k)) collect form))
                  forms))
       (forms (if limit (subseq forms 0 (min limit (length forms))) forms))
       (*library* (cond ((string= scope "all") (copy-list names))
                        ((string= scope "none") '())
                        (t (error "scope?"))))
       (absns '()) (index -1) (cells 0) (seconds 0)
       (counts (list :sound 0 :impostor 0 :underdetermined 0 :unsolved 0 :other 0)))
  (setf *solvers* (integer-solvers))
  ;; size-order=0|1 sets *USE-SIZE-ORDER*; without it the kernel's own default stands.
  (when (arg "size-order") (setf *use-size-order* (string= (arg "size-order") "1")))
  (when (arg "arm")
    (cond ((string= (arg "arm") "types") (setf *defer-mode* :types))
          ((string= (arg "arm") "tentative")
           (let ((orig (fdefinition 'observe-library))
                 (extra (append (and (arg "probe-cost") (list :max-cost (int-arg "probe-cost" 5)))
                                (and (arg "per-operator") (list :per-operator (int-arg "per-operator" 8))))))
             (setf (fdefinition 'observe-library)
                   (lambda (names &rest keys) (apply orig names (append extra keys)))))
           (setf *vocabulary* (build-vocabulary (copy-list *library*)) *defer-mode* :labels)
           (format t "the vocabulary: ~:d cells, ~,1f s~%~{   ~a~%~}"
                   (vocabulary-cells *vocabulary*) (vocabulary-seconds *vocabulary*) (vocabulary-notes *vocabulary*)))
          (t (error "arm?"))))
  (unless plain
    (install-recorder)
    (let* ((ops (op-instances (append *grammar* *library*) (list (seq-of :int) :int :bool)))
           (t0 (get-internal-real-time)))
      (when (string= (arg "domain" "kernel") "tasks") (setf *probe-pool* (task-pool forms)))
      (multiple-value-bind (observations probe-cells)
          (sample-probes ops :rows (int-arg "probe-rows" 300))
        (format t "~d operators; ~:d observations in ~:d cells (~,1f s)~%"
                (length ops) (length observations) probe-cells (seconds-since t0))
        (let ((learned nil))
          (flet ((learned ()
                   (or learned
                       (setf learned
                             (multiple-value-bind (seq-feats seq-cells)
                                 (choose-features :seq (seq-of :int) observations)
                               (multiple-value-bind (int-feats int-cells)
                                   (choose-features :int :int observations)
                                 (format t "words chosen in ~:d cells: on sequences ~{~a~^, ~}; on integers ~{~a~^, ~}~%"
                                         (+ seq-cells int-cells)
                                         (mapcar #'feat-name seq-feats) (mapcar #'feat-name int-feats))
                                 (append seq-feats int-feats)))))))
            (dolist (full (split-commas (arg "absn" "types,hand,handj,learned,learnedj")))
              (let* ((tight (char= #\+ (char full (1- (length full)))))
                     (name (if tight (subseq full 0 (1- (length full))) full))
                     (features
                      (cond ((string= name "types") '())
                            ((string= name "hand") (cons (boolean-feature) (hand-features)))
                            ((string= name "handj")
                             (let ((h (hand-features)))
                               (list (boolean-feature)
                                     (joint-feature :seq (remove :seq h :key #'feat-kind :test-not #'eq))
                                     (joint-feature :int (remove :int h :key #'feat-kind :test-not #'eq)))))
                            ((string= name "learned") (cons (boolean-feature) (copy-list (learned))))
                            ((string= name "learnedj")
                             (let ((h (learned)))
                               (list (boolean-feature)
                                     (joint-feature :seq (remove :seq h :key #'feat-kind :test-not #'eq))
                                     (joint-feature :int (remove :int h :key #'feat-kind :test-not #'eq)))))
                            ((string= name "kernel6")
                             (let ((v (build-vocabulary names)))
                               (format t "the kernel's vocabulary: ~:d cells, ~,1f s~%~{   ~a~%~}"
                                       (vocabulary-cells v) (vocabulary-seconds v) (vocabulary-notes v))
                               (cons (boolean-feature) (vocabulary-features v))))
                            (t (error "absn ~a?" name)))))
                (let ((absn (build-absn full features observations :tight tight)))
                  (format t "~a: ~{~a~^; ~}~%" full
                          (loop for (kind . feats) in (absn-feats absn)
                                collect (format nil "~(~a~) ~{~d~^+~}" kind (mapcar #'feat-size feats))))
                  (setf absns (append absns (list absn))))))))
        (finish-output))))
  (with-open-file (out (arg "out") :direction :output :if-exists :supersede)
    (dolist (form forms)
      (incf index)
      (when (or (null shard) (= (car shard) (mod index (cdr shard))))
        (let* ((held-forms (getf form :held-out))
               (task (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows)))
               (types (mapcar #'term-type (task-params task)))
               (held (loop for (inputs output) in held-forms
                           collect (cons (mapcar #'read-value inputs types)
                                         (read-value output (task-returns task))))))
          (compact-terms)
          (reset-record)
          (let* ((outcome (solve-task task :budget budget))
                 (program (outcome-program outcome))
                 (score (and program
                             (count-if (lambda (row) (cell= (cdr row) (program-value program task row)))
                                       held)))
                 (verdict (verdict outcome score (length held)))
                 (key (case verdict
                        ((:sound :impostor :unsolved) verdict)
                        ((:underdetermined :underdetermined-with-a-fit) :underdetermined)
                        (t :other)))
                 (t1 (get-internal-real-time))
                 (banks (and (not plain) (analyse-search absns :if-edges if-edges))))
            (incf (getf counts key))
            (incf cells (outcome-work outcome))
            (incf seconds (outcome-seconds outcome))
            (let ((*print-pretty* nil))
              (format out "~s~%"
                      (list :name (getf form :name) :verdict key :cells (outcome-work outcome)
                            :size (and program (round (term-size program)))
                            :seconds (outcome-seconds outcome) :analysis (seconds-since t1)
                            :ledger (ledger-counts (kernel-last-ledger *kernel*))
                            :program (and program (format nil "~a" program))
                            :banks banks)))
            (finish-output out))))))
  (format t "~a scope=~a budget=~:d~@[ shard=~a~]: sound ~d, impostors ~d, not determined ~d, unsolved ~d, other ~d; cells ~:d; ~,1f s~%"
          (file-namestring (arg "tasks")) scope budget (arg "shard")
          (getf counts :sound) (getf counts :impostor) (getf counts :underdetermined)
          (getf counts :unsolved) (getf counts :other) cells seconds))

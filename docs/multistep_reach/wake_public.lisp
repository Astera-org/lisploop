;;; The wake-up store in the default search, for gates/public.lisp:
;;;
;;;   sbcl --script v2/gates/public.lisp SET ... jobs=N label=NAME absn=NAME [words=FILE] \
;;;        with='(load "/path/to/wake_public.lisp")'
;;;
;;;   absn=none    the wrappers of wake.lisp with no bank given a wake-up state: must give the record
;;;   absn=types   the bound by types alone
;;;   absn=handj   the hand words, those of a kind merged
;;;   absn=words   the words of words=FILE (a file that words_bench.lisp wrote), merged. A word may
;;;                be written with a function of the library, so the library's definitions are
;;;                loaded; none is put in scope.
;;;
;;; The graph of labels is drawn from probes of the operators in scope, which here are the
;;; grammar's alone.

(in-package #:lisploop2)

(let ((here (make-pathname :name nil :type nil :defaults *load-truename*)))
  (dolist (file '("reach.lisp" "pool.lisp" "words.lisp" "wake.lisp" "wake_plus.lisp"))
    (load (merge-pathnames file here))))

(let ((name (or (option "absn") "none"))
      (plus (equal (option "plus") "1")))
  (install-wake)
  (when plus
    (install-wake-plus)
    (setf *wake-knuth* (not (equal (option "knuth") "0"))
          *wake-preeval* (not (equal (option "preeval") "0"))
          *wake-pre-compare* (and *wake-preeval* (not (equal (option "precompare") "0")))
          *wake-charge-table-reads* (not (equal (option "table-reads") "0"))))
  (unless (string= name "none")
    (when (string= name "words") (let ((*library* '())) (load-library (library-path))))
    (let ((ops (op-instances (append *grammar* *library*) (list (seq-of :int) :int :bool))))
      (multiple-value-bind (observations probe-cells) (sample-probes ops :rows 300)
        (flet ((merged (h)
                 (list (boolean-feature)
                       (joint-feature :seq (remove :seq h :key #'feat-kind :test-not #'eq))
                       (joint-feature :int (remove :int h :key #'feat-kind :test-not #'eq)))))
          (setf *wake-absn*
                (build-absn name
                            (cond ((string= name "types") '())
                                  ((string= name "handj") (merged (hand-features)))
                                  ((string= name "words") (read-word-features (option "words")))
                                  (t (error "absn ~a?" name)))
                            observations))
          (when (and plus *wake-knuth*)
            (setf *wake-kbundle*
                  (build-kbundle name
                                 (cond ((string= name "types") (list (boolean-feature)))
                                       ((string= name "handj") (cons (boolean-feature) (hand-features)))
                                       ((string= name "words")
                                        (cons (boolean-feature) (read-atomic-word-features (option "words"))))
                                       (t (error "absn ~a?" name)))
                                 observations ops)))
          (format t "~a~:[~; (plus)~]: ~d operators, ~:d probe cells; ~{~a~^; ~}~%" name plus (length ops) probe-cells
                  (loop for (kind . feats) in (absn-feats *wake-absn*)
                        collect (format nil "~(~a~) ~{~d~^+~}" kind (mapcar #'feat-size feats)))))))))

;;; With WAKE_COUNTS=PREFIX in the environment, a line for each task is written to PREFIX.SET.SHARD:
;;; its cells, the counts of wake.lisp (and wake_plus.lisp when plus=1), and the ledger by kind of work.
(let ((orig (fdefinition 'solve-task)) (prefix (sb-ext:posix-getenv "WAKE_COUNTS")))
  (when prefix
    (setf (fdefinition 'solve-task)
          (lambda (task &rest keys)
            (reset-wake-counts)
            (reset-plus-counts)
            (let ((outcome (apply orig task keys)))
              (with-open-file (out (format nil "~a.~a.~a" prefix
                                           (find-if-not (lambda (a) (find #\= a)) (rest sb-ext:*posix-argv*)
                                                        :from-end t)
                                           (substitute #\- #\/ (or (option "shard") "0")))
                                   :direction :output :if-exists :append :if-does-not-exist :create)
                (let ((*print-pretty* nil))
                  (format out "~s~%" (list :name (task-name task) :cells (outcome-work outcome)
                                           :wake (coerce *wake-counts* 'list)
                                           :plus (and *wake-knuth* (coerce *plus-counts* 'list))
                                           :banks (bank-shares)
                                           :ledger (ledger-counts (kernel-last-ledger *kernel*))))))
              outcome)))))

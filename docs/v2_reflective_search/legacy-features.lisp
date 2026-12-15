;;; Run under both the original kernel and the scoring kernel. The only
;;; row set this probe reads into a task is the set of demonstrations.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)

(defun annotate-legacy (a old key)
  ;; The bridge is solely a counterfactual on this panel. It is never
  ;; imported by the learner. Only the two annotated snapshots need it.
  (let ((first (getf (agenda-vocab old) :dictionary))
        (next (getf (agenda-vocab a) :dictionary)))
    (assert (and first next (equal (agenda-active a) (agenda-active old))
                 (equal (agenda-composed a) (agenda-composed old))
                 (equalp (agenda-entries a) (agenda-entries old))))
    (loop for e in (agenda-entries a) for words = (getf e :guard-words) when words
          collect
          (let ((valid (equalp first words)))
            (when valid (setf (getf e :guard-words) next))
            (list (getf e :name) valid key)))))

(defun test-annotation (row entries ledger)
  (let* ((task (examples-from row))
         (*search* (make-search-state :ledger ledger))
         (root (progn (setf (task-name task) nil) (root-problem task (task-rows task))))
         (dictionary (word-dictionary *vocabulary*)))
    (assert (= 32 (length (task-rows task))))
    (loop for (name valid key) in entries for e = (archive-entry name)
          for features = (problem-guard-features root e ledger (entry-guard-words e))
          for actual = (let ((*fuel* 10000) (*spent* 0)) (apply (entry-guard-fn e) features))
          for allowed = (entry-admitted-on-root-p root name)
          do (assert (and (eq valid (equalp dictionary (entry-guard-words e)))
                          (eq allowed (or (not valid) (eq actual t)))))
             (x5-row t key (getf row :name) name (if (member name *library*) 1 0)
                     (if valid 1 0) (pack-flags features) actual allowed))))

(destructuring-bind (key original current &optional output) (rest sb-ext:*posix-argv*)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*read-eval* nil)
         (*print-level* nil) (*print-length* nil)
         (old (first (read-forms original))) (a (first (read-forms current)))
         (entries (annotate-legacy a old key))
         (shop (make-workshop :state a)) (ledger (make-ledger)))
    (assert entries)
    (restore-workshop shop ledger)
    (with-workshop-model (shop)
      (assert (and *vocabulary* (equalp (word-dictionary *vocabulary*) (getf (agenda-vocab a) :dictionary))))
      (x5-row t 'state 'id 'entry 'active 'eligible 'features 'value 'admitted)
      (dolist (file '("x5/transfer.sexp" "x5/shift.sexp"))
        (with-open-file (in (supply-path file))
          (loop for row = (read in nil) while row do (test-annotation row entries ledger)))))
    (format *error-output* "~a ~d annotations. ~d cells including restore.~%" key (length entries) (ledger-total ledger))
    (when output
      (with-open-file (s output :direction :output :if-exists :error)
        (write a :readably t :stream s) (terpri s)))))

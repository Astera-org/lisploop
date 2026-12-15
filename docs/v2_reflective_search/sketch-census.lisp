;;; Only solver-produced expressions from the earlier training panels.
(load "gates/common.lisp")
(in-package #:lisploop2)
(defvar *only-recurrence-tools* t)
(load (merge-pathnames "recurrences.lisp" *load-truename*))
(unless (fboundp 'learn-sketches) (load "sketch.lisp"))

(defun read-sketch-instances (path)
  (loop for f in (read-forms path)
        for task = (rec-task f :rows)
        for env = (loop for x in (task-params task) collect (cons (term-head x) (term-type x)))
        for tm = (parse-term (getf f :solution) env (task-returns task))
        do (assert (= 16 (length (task-rows task))))
        collect (accepted-instance :task task :program tm
                                   :checks (append (task-rows (rec-task f :test))
                                                   (task-rows (rec-task f :wide))))))

(defun census (tasks)
  (let* ((ledger (make-ledger))
         (book (learn-sketches tasks ledger)))
    (format *error-output* "Instances ~d. Charged ~d ~s~%" (length tasks) (ledger-total ledger) (ledger-counts ledger))
    (put-row 'signature 'rank 'support 'fixed 'score 'holes 'body 'languages)
    (loop for key being the hash-keys of (sketch-book-classes book) using (hash-value items) do
      (loop for s in items for i from 1 do
        (put-row key i (if (fboundp 'sketch-support) (funcall 'sketch-support s)
                           (length (funcall 'sketch-members s))) (sketch-fixed s) (sketch-score s)
                 (length (sketch-slots s)) (term->sexp (sketch-body s))
                 (loop for (nil leaves ops) in (sketch-slots s)
                       collect (list (mapcar #'term->sexp leaves) ops)))))))

(defvar *only-sketch-tools* nil)
(unless *only-sketch-tools*
  (let ((*kernel* (fresh-kernel)) (*library* nil) (*print-pretty* nil))
    (census (mapcan #'read-sketch-instances (cdr sb-ext:*posix-argv*)))))

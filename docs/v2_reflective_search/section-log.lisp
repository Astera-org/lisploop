;;; Extract proposal prices from the journal and identify their origin in
;;; the checkpoint. This is a read-only process after training.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)

(defun section-log (id path)
  (let* ((*kernel* (fresh-kernel)) (*library* nil)
         (a (first (read-forms (merge-pathnames "state.sexp" path))))
         (first (first (read-forms (merge-pathnames "pass1.sexp" path))))
         (forms (loop for e in (agenda-entries a) when (eq (getf e :note) :section) collect e))
         (events (read-forms (merge-pathnames "events.sexp" path))) (seen nil))
    (dolist (entry (agenda-entries a)) (define-entry (form-entry entry)))
    (assert (= (length events) (agenda-steps a)))
    (loop for e in events for k from 1 for d = (getf e :details)
          do (assert (= k (getf e :step)))
          when (eq (getf e :job) :abstract) do
            (let ((selected 0))
              (loop for (term ids gross net chosen) in (getf d :sections) do
                (assert (and (cdr ids) (= (length ids) (length (remove-duplicates ids)))
                             (plusp gross) (> gross net)))
                (when chosen (incf selected))
                (let* ((form (find-if (lambda (r)
                                        (and (member (getf r :name) (getf d :proposed))
                                             (equal (getf r :program) term) (equal ids (getf r :work))))
                                      forms))
                       (name (getf form :name)))
                  (when name (assert chosen) (assert (not (member name seen))) (push name seen))
                  (x5-row t id k (if (> k (agenda-steps first)) 'second 'first)
                          (x5-names ids) gross net (x5-bool chosen) name
                          (x5-bool (member name (deployed-names a))) term)))
              (assert (<= selected 8))))
    (assert (= (length forms) (length seen)))))

(let ((*read-eval* nil) (*print-pretty* nil) (*print-length* nil) (*print-level* nil))
  (x5-row t 'run 'step 'phase 'support 'gross 'net 'selected 'name 'active 'program)
  (loop for (id path) on (rest sb-ext:*posix-argv*) by #'cddr do (section-log id (pathname path))))

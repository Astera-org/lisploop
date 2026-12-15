;;; Re-price any already frozen X5 checkpoint. No use of examples or
;;; judging rows. Run from the matching v2 directory after X5 scoring.
(load "gates/common.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)

(defun definition-births (a path)
  (let ((rows (make-hash-table)) (defs (agenda-entries a)))
    (with-open-file (s (merge-pathnames "events.sexp" path))
      (loop for step from 1 to (agenda-steps a) for e = (read s) for data = (getf e :details)
            for job = (getf e :job) for prior = 0 then n for n = (getf e :archive) do
              (assert (= step (getf e :step)))
              (loop repeat (- n prior) for name = (getf (pop defs) :name) do
                (when (eq job :solve)
                  (assert (and (eq name (getf data :learned)) (eq :consistent (getf data :status)))))
                (setf (gethash name rows)
                      (list step job (getf data :regime) (getf data :winner)
                            (when (eq job :solve) (car (getf e :payload))))))))
    (assert (not defs))
    rows))

(defun count-dictionary (a births which)
  ;; Fit the code to exactly the indicated dictionary, in order of
  ;; appearance. Encode before defining. A forward reference would fail.
  (let* ((*kernel* (fresh-kernel)) (*library* nil)
         (deployed (union (agenda-active a) (agenda-composed a)))
         (chosen (ecase which (:archive t) (:deployed deployed)
                   (:general (agenda-active a)) (:witness (agenda-composed a))))
         (structural nil))
    (dolist (form (agenda-entries a))
      (let* ((e (form-entry form)) (nm (entry-name e)))
        (when (or (eq t chosen) (member nm chosen))
          (let* ((env (loop for (p tp) in (entry-params e) collect (cons p tp)))
                 (params (loop for (p . tp) in env collect (var p tp)))
                 (tp (entry-returns e))
                 (*names-in-scope* (scope-names))
                 (tm (parse-term (entry-program e) env tp))
                 (code (encode-term tm params))
                 (decoded (decode-term code tp params))
                 (cost (definition-bits e tm)))
            (assert (equal (term->sexp (canonical-term tm 0 (mapcar #'car env))) (term->sexp decoded)))
            (assert (= cost (+ 1 (signature-bits e) (length code))))
            (define-entry e)
            (destructuring-bind (step job regime winner id) (gethash nm births)
              (unless (eq job :solve) (push nm structural))
              (x5-row t which nm step job (entry-origin e) regime winner id
                      (x5-bool (and id (< id (agenda-catalog-size a))))
                      (1+ (signature-bits e)) (length code) cost (x5-names (entry-deps e))
                      (x5-bool (intersection structural (entry-deps e)))
                      (x5-bool (and (eq job :solve) (eq regime :plain) (eq winner :leaf)
                                    (null (entry-deps e)) (binder-free-p tm)))))))))))

(let* ((path (pathname (second sb-ext:*posix-argv*))) (a (first (read-forms path)))
       (births (definition-births a path)))
  (x5-row t 'scope 'name 'step 'job 'kind 'regime 'winner 'task 'catalog 'signature 'body 'bits
          'deps 'derived-dependency 'plain-leaf)
  (dolist (scope '(:deployed :general :witness :archive))
    (count-dictionary a births scope)))

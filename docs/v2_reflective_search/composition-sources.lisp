;;; Decode G numbers without examining the transfer task labels.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)

(x5-row t 'base 'id 'count 'kind 'operation 'params 'output 'body)
(dolist (path (rest sb-ext:*posix-argv*))
  (let* ((*kernel* (fresh-kernel)) (*library* nil)
         (archive (first (read-forms path))) (ledger (make-ledger)))
    (loop for form in (agenda-entries archive) do (define-entry (form-entry form)))
    (let ((roots (remove-if-not (lambda (n) (let ((e (archive-entry n)))
                                             (and (ground-entry-p e) (not (entry-deps e)))))
                                (archive-names archive))))
      (loop for n in roots for k from 0 for e = (archive-entry n) do
        (x5-row t (agenda-seed archive) k (length roots)
                (or (nth-value 1 (uniform-proof n ledger)) '-) n
                (entry-params e) (entry-returns e) (entry-program e))))))

(let* ((*kernel* (fresh-kernel)) (*library* nil)
       (options (learn-supply-options (make-ledger))))
  (loop for o in options for scheme = (spelling-scheme o) for k from 0 do
    (x5-row t 'higher k (length options) 'option (spelling-source o)
            (scheme-params scheme) '- (scheme-program scheme))))

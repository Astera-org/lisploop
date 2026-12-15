;;; Price each ground cut on the fixed final cohort. No transfer outcomes.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-data.lisp")
(load "gates/x5-account.lisp")
(load (merge-pathnames "cuts.lisp" *load-truename*))
(in-package #:lisploop2)

(defun examine-cuts (path)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*record* nil) (*vocabulary* nil)
         (a (first (read-forms path)))
         (shop (x5-workshop (agenda-seed a) (agenda-identity a) 24 24 5000000 1000000 a))
         (ledger (make-ledger)) (instances (archive-instances shop (recent-ids a 80)))
         (*library* (dictionary-scope a (append (agenda-active a) (mapcar #'car (agenda-factors a))
                                               (loop for i in instances append
                                                 (intersection (archive-names a)
                                                               (term-operators (instance-program i)))))))
         (pool (context-pool a instances ledger)))
    (format *error-output* "~a ~d instances ~d candidates ~d cells~%"
            path (length instances) (length pool) (ledger-total ledger))
    (loop for r in pool for e = (getf r :entry) do
      (x5-row t (pathname-name path) (getf r :support) (getf r :definition) (getf r :width)
              (getf r :gross) (getf r :net) (getf r :estimate)
              (x5-bool (member e (choose-contexts pool :net)))
              (x5-bool (member e (choose-contexts pool :gross)))
              (x5-names (entry-work e)) (entry-program e)))))

(x5-row t 'phase 'support 'definition 'width 'gross 'net 'estimate 'paid 'saved 'roots 'program)
(mapc #'examine-cuts (cdr sb-ext:*posix-argv*))

(defvar cl-user::*load-isolated-only* t)
(load (merge-pathnames "isolated.lisp" *load-truename*))
(in-package #:lisploop2)

(destructuring-bind (file identity mode budget output metrics) (rest sb-ext:*posix-argv*)
  (with-open-file (stream metrics :direction :output :if-exists :error)
    (let* ((columns '(:plans :opened :disproved :projection :tested :closed :held :cutoff :paid))
           (*trial-metrics*
             (lambda (kind targets bill)
               (apply #'x5-row stream kind (x5-names targets)
                      (mapcar (lambda (k) (ledger-count bill k)) columns))
               (finish-output stream))))
      (apply #'x5-row stream 'kind 'names columns)
      (measure-isolated file identity mode budget output))))

(load (merge-pathnames "archive-model.lisp" *load-truename*))
(load (merge-pathnames "archive-panels.lisp" *load-truename*))
(in-package #:lisploop2)

(destructuring-bind (key file mode budget &rest sets) (rest sb-ext:*posix-argv*)
  (let ((*read-eval* nil) (*print-length* nil) (*print-level* nil))
    (score-container key (unless (equal mode "cold") (first (read-forms file)))
                     (intern (string-upcase mode) :keyword)
                     (return-sample sets) (parse-integer budget))))

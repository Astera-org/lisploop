(load (merge-pathnames "archive-model.lisp" *load-truename*))
(load (merge-pathnames "orders-panel.lisp" *load-truename*))
(in-package #:lisploop2)

(destructuring-bind (key file mode sample) (rest sb-ext:*posix-argv*)
  (let ((*read-eval* nil) (*print-level* nil) (*print-length* nil))
    (score-container key (unless (equal mode "cold") (first (read-forms file)))
                     (intern (string-upcase mode) :keyword) (orders-panel sample) 3000000)))

;;; The two modes of access use different copies of a single original
;;; state. The scoring export restores dictionary metadata on old states.
(load (merge-pathnames "relation-trials.lisp" *load-truename*))
(load (merge-pathnames "archive-panels.lisp" *load-truename*))
(in-package #:lisploop2)

(defun service-test (key file mode n)
  (let* ((*kernel* (fresh-kernel)) (*library* nil)
         (agenda (first (read-forms file))) (ledger (make-ledger))
         (whole (return-sample '("transfer" "shift")))
         (panel (if (plusp n) (subseq whole 0 n) whole)))
    (apply #'x5-row t '(state mode id winner review truth cells verify judge us setup names route sites
                        checks reuse permuted empty calls bodies replayed wake higher program))
    (if (member mode '(:deployed :serving))
        (let* ((shop (make-workshop :state agenda))
               (*use-order-transport* (char-equal (char key 0) #\t))
               (*use-degree-transport* *use-order-transport*))
          (restore-workshop shop ledger)
          (with-workshop-model (shop)
            (dolist (row panel)
              (compact-terms)
              (score-relation key mode row 5000000 ledger))))
        (relation-study key agenda panel 5000000 mode))))

(destructuring-bind (key file mode limit) (rest sb-ext:*posix-argv*)
  (let ((*read-eval* nil) (*print-length* nil) (*print-level* nil)
        (*group-counters* t) (*child-counters* t) (*service-counters* t))
    (service-test key file (intern (string-upcase mode) :keyword) (parse-integer limit))))

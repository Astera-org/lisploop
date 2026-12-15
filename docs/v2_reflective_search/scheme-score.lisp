(in-package #:lisploop2)

(defun data-types-of (sig)
  (labels ((visit (tp)
             (case (type-kind tp)
               (:seq (cons (second tp) (visit (second tp))))
               (:tuple (mapcan #'visit (cdr tp))))))
    (remove-duplicates (mapcan #'visit (append (second sig) (list (third sig)))) :test #'equal)))

(defun ground-copies (roots types ledger)
  (let ((id -1))
    (loop for tp in types append
      (loop for n in roots for label = (intern (format nil "G~d" (incf id)))
            for e = (retype-entry n tp label ledger)
            when e collect
              (progn (charge ledger :install (tree-size-of-code (entry-program e)))
                     (define-entry e))))))

(load (merge-pathnames "scheme-judge.lisp" *load-truename*))

(defun scheme-run (rows mode oracle archive &optional placement)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*solvers* nil) (*record* nil) (*vocabulary* nil)
         (*use-problem-memo* :task)
         (setup (make-ledger)) (learn (make-ledger)) (infer (make-ledger))
         (families (unless (eq mode :cold)
                     (learn-options mode learn infer)))
         (roots (when archive
                  (loop for form in (agenda-entries archive) do (define-entry (form-entry form)))
                  (remove-if-not (lambda (n) (let ((e (archive-entry n)))
                                               (and (ground-entry-p e) (not (entry-deps e)))))
                                 (archive-names archive)))))
    (x5-row *error-output* 'acquisition (ledger-total learn) 'inference (ledger-total infer) 'roots (length roots))
    (x5-row t 'id 'mode 'oracle 'names 'setup 'status 'winner 'charged 'rounds 'extra 'query
            'ordinary 'longer 'judge 'cpu-us 'program)
    (loop for sig in (remove-duplicates (mapcar #'second rows) :test #'equal :from-end t) do
      (let* ((*kernel* (fresh-kernel)) (*library* (copy-list *library*))
             (start (ledger-total setup))
             (lower (ground-copies roots (data-types-of sig) setup))
             (higher (higher-copies families mode sig setup))
             (cost (- (ledger-total setup) start)))
        (setf *library* (append lower higher))
        (x5-row *error-output* 'specialize sig cost (trial-library))
        (flet ((measure ()
                 (loop for row in rows when (equal (second row) sig) do
                   (scheme-score row mode oracle cost)
                   (setf cost 0)
                   (compact-terms))))
          (if placement (funcall placement lower higher #'measure) (measure)))))))

(destructuring-bind (data mode question &optional archive site size) (rest sb-ext:*posix-argv*)
  (when site (load (merge-pathnames "scheme-placement.lisp" *load-truename*)))
  (scheme-run (read-forms data) (intern (string-upcase mode) :keyword)
              (unless (equal question "-") (intern (string-upcase question) :keyword))
              (when archive (first (read-forms archive)))
              (when site (funcall (symbol-function 'scheme-placement) site size))))

(in-package #:lisploop2)

;;; A pair of programs can share an internal computation even when
;;; their arguments are different expressions. Abstract the common
;;; section above a cut, using the same typed frontiers as reflection.
;;; The section is a proposal. It confers no permission to rewrite
;;; another program, to enter the vocabulary, or to restrict a search.

(defstruct section-site instance path arguments)

(defun strict-section-p (pattern)
  ;; A new call evaluates its arguments before entering the body. Do
  ;; not extract an argument under a lazy guard or across a binder.
  (case (term-kind pattern)
    (:app (and (op-strict (term-head pattern)) (every #'strict-section-p (term-args pattern))))
    ((:var :const) t)))

(defun section-pattern (body basis)
  "Require every input and reconstruct the *same* typed graph. In
particular a cut must not hide a member entirely behind another."
  (let* ((params (loop for x in basis for i from 0 collect (place-var i (term-type x))))
         (pattern (substitute-term body (mapcar #'cons basis params))))
    (when (and (strict-section-p pattern) (equal params (term-variables pattern))
               (eq body (substitute-term pattern (mapcar #'cons params basis))))
      pattern)))

(defun section-sites (instance ledger visit)
  "Report a first path to each shared node of the strict outer body."
  (let ((seen (make-hash-table :test 'eq)))
    (labels ((walk (body path)
               (charge ledger :instance)
               (when (and (eq :app (term-kind body)) (op-strict (term-head body))
                          (not (gethash body seen)))
                 (setf (gethash body seen) t)
                 (dolist (args (typed-frontiers body ledger))
                   (charge ledger :instance (+ (length args) (ceiling (* 2 (term-size body)))))
                   (let ((term (section-pattern body args)))
                     (when (and term (> (term-size term) (1+ (length args))))
                       (funcall visit term (make-section-site :instance instance :path (reverse path)
                                                              :arguments args)))))
                 (loop for child in (term-args body) for i from 0 do (walk child (cons i path))))))
      (walk (instance-program instance) nil))))

(defun known-sections (agenda ledger)
  ;; Aliases waste the proposal allowance. Test the typed graph, not
  ;; whether a different function happens to agree on some examples.
  (let ((table (make-hash-table :test 'eq)) (*library* (archive-names agenda)))
    (dolist (nm *library* table)
      (let* ((e (archive-entry nm)) (body (library-entry-ast nm)))
        (when body
          (charge ledger :instance (1+ (ceiling (term-size body))))
          (when (binder-free-p body)
            (let ((bindings (loop for (k type) in (entry-params e) for i from 0
                                  collect (cons (var k type) (place-var i type)))))
              (when (equal (mapcar #'car bindings) (term-variables body))
                (setf (gethash (substitute-term body bindings) table) t)))))))))

(defun replace-section (term path replacement)
  ;; Replace exactly one occurrence, including in a DAG. Pricing every
  ;; use of a shared node would give duplicate credit on the same task.
  (if path
      (let* ((args (copy-list (term-args term))) (i (first path)))
        (setf (nth i args) (replace-section (nth i args) (rest path) replacement))
        (app-op (term-head term) args))
      replacement))

(defun checked-section-gain (site name ledger)
  "Price both spellings at the new width and execute the *actual*
call in the whole program, including the enclosing computation."
  (let* ((i (section-site-instance site)) (task (instance-task i))
         (orig (instance-program i)) (params (task-params task))
         (call (apply #'app name (section-site-arguments site)))
         (new (replace-section orig (section-site-path site) call))
         (old-bits (term-bits orig params)) (new-bits (term-bits new params)))
    (charge ledger :instance (+ old-bits new-bits))
    (when (and (> old-bits new-bits) (matches-instance-p new i ledger))
      (- old-bits new-bits))))

(defun section-support (entry sites ledger)
  ;; Compile in an isolated kernel. Only a single offer is being priced.
  ;; No temporary operator or term from it can escape to the learner.
  (let* ((*kernel* (fresh-kernel)) (*library* (copy-list *library*))
         (name (define-entry (copy-entry entry))) (*names-in-scope* (scope-names))
         (costs nil))
    (dolist (site sites costs)
      (let* ((id (task-name (instance-task (section-site-instance site))))
             (prior (assoc id costs :test #'equal))
             (gain (checked-section-gain site name ledger)))
        (when gain
          (if prior (setf (cdr prior) (max (cdr prior) gain))
              (push (cons id gain) costs)))))))

(defun section-price (term sites names extension ledger)
  (let* ((params (term-variables term))
         (entry (make-entry :name (fresh-reflected-name "SECTION_" 0)
                            :params (mapcar (lambda (v) (list (term-head v) (term-type v))) params)
                            :returns (term-type term) :program (term->sexp term)
                            :origin :found :note :section))
         (definition (let ((*names-in-scope* names)) (definition-bits entry term))))
    (charge ledger :instance definition)
    (let ((sites (section-support entry sites ledger)))
      (when (cdr sites)
        (let ((gross (reduce #'+ sites :key #'cdr)))
          (setf (entry-work entry) (mapcar #'car sites)
                (entry-evidence entry) (float (length sites) 1d0))
          (list :entry entry :definition definition :width extension
                :gross gross :net (- gross definition extension)))))))

(defun repeated-sections (agenda instances ledger)
  (let* ((table (make-hash-table :test 'eq)) (ordered nil)
         (known (known-sections agenda ledger)) (names (scope-names))
         (extension (if (= (index-width (length names)) (index-width (1+ (length names))))
                        0
                        (- (corpus-bits instances (cons :candidate names)) (corpus-bits instances names)))))
    (charge ledger :instance (1+ (abs extension)))
    (dolist (i instances)
      (section-sites i ledger
                     (lambda (tm site)
                       (charge ledger :instance)
                       (unless (gethash tm known)
                         (unless (gethash tm table) (push tm ordered))
                         (push site (gethash tm table))))))
    (loop for term in (nreverse ordered) for group = (gethash term table)
          for score = (and (cdr group) (section-price term group names extension ledger))
          when score collect score)))

(defun section-proposals (agenda instances ledger objective &optional (cap 8))
  "NET includes the typed definition and the cost of a wider codebook.
GROSS can pay for a trial on site savings alone. Prices are for
individual proposals and must not be added across overlapping sites."
  (check-type objective (member :net :gross))
  (let* ((pool (repeated-sections agenda instances ledger))
         (ranked (stable-sort (remove-if-not (lambda (r) (plusp (getf r objective))) (copy-list pool))
                              #'> :key (lambda (r) (getf r objective))))
         (chosen (loop for r in ranked repeat cap collect (getf r :entry))))
    (values chosen
            (loop for r in pool for e = (getf r :entry)
                  collect (list (entry-program e) (entry-work e) (getf r :gross) (getf r :net)
                                (not (null (member e chosen))))))))

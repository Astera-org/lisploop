;;; A proposal is local to the current immutable operator graph.
;;; Each occurrence records the input cut and the exact term it replaces.
(in-package #:lisploop2)

(defun strict-context-p (pattern)
  ;; A compiled entry evaluates its arguments before entering its body.
  ;; Pulling a potential fault across a lazy operator can change a result.
  (case (term-kind pattern)
    (:app (and (op-strict (term-head pattern)) (every #'strict-context-p (term-args pattern))))
    ((:var :const) t)))

(defun context-cut (body basis)
  "Abstract the union of paths above BASIS. Never silently drop a
shadowed member of an overlapping cut. Require exact reconstruction."
  (let* ((params (loop for x in basis for i from 0 collect (place-var i (term-type x))))
         (pattern (substitute-term body (mapcar #'cons basis params))))
    (when (and (strict-context-p pattern) (equal params (term-variables pattern))
               (eq body (substitute-term pattern (mapcar #'cons params basis))))
      pattern)))

(defun ground-sites (instances ledger)
  (let ((sites nil))
    (dolist (instance instances)
      (let* ((task (instance-task instance)) (params (task-params task))
             (root (instance-program instance))
             (parts (loop for part being the hash-keys of (collect-subterms root) collect part)))
        (charge ledger :instance (length parts))
        (dolist (body (stable-sort parts #'string< :key (lambda (tm) (prin1-to-string (term->sexp tm)))))
          (when (and (eq :app (term-kind body)) (subsetp (term-variables body) params))
            (dolist (basis (typed-frontiers body ledger))
              (charge ledger :instance (+ (length basis) (ceiling (* 2 (term-size body)))))
              (let ((term (context-cut body basis)))
                (when (and term (> (term-size term) (1+ (length basis))))
                  (push (list term (task-name task) body basis params) sites))))))))
    (nreverse sites)))

(defun known-contexts (agenda ledger)
  ;; Eliminate aliases before applying the proposal limit. Compare typed,
  ;; ordered, anonymized bodies, never the answers on a finite sample.
  (let ((table (make-hash-table :test 'eq)) (*library* (archive-names agenda)))
    (dolist (nm *library* table)
      (let* ((e (archive-entry nm)) (body (library-entry-ast nm)))
        (charge ledger :instance (1+ (ceiling (term-size body))))
        (when (binder-free-p body)
          (let ((bindings (loop for (k type) in (entry-params e) for i from 0
                                collect (cons (var k type) (place-var i type)))))
            (when (equal (mapcar #'car bindings) (term-variables body))
              (setf (gethash (substitute-term body bindings) table) t))))))))

(defun context-accounts (term sites names extension ledger)
  ;; Give a distinct name to the candidate. It is a monomorphic definition
  ;; with no overload choices. Only its ordinal needs space at the call.
  (let* ((params (term-variables term))
         (entry (make-entry :name (fresh-reflected-name "CUT_" 0)
                            :params (mapcar (lambda (v) (list (term-head v) (term-type v))) params)
                            :returns (term-type term) :program (term->sexp term)
                            :origin :found :note :context))
         (definition (let ((*names-in-scope* names)) (definition-bits entry term)))
         (*names-in-scope* (cons (entry-name entry) names))
         (call (+ 2 (index-width (length *names-in-scope*))))
         (costs nil))
    (dolist (s sites)
      (destructuring-bind (tm id body args scope) s
        (declare (ignore tm))
        (let* ((old (term-bits body scope))
               (new (+ call (loop for a in args sum (term-bits a scope))))
               (prior (assoc id costs)))
          (charge ledger :instance (+ old new))
          (when (> (- old new) (if prior (cdr prior) 0))
            (setf costs (acons id (- old new) (remove prior costs)))))))
    (when (cdr costs)
      (let ((gross (reduce #'+ costs :key #'cdr)) (n (length costs)))
        (setf (entry-work entry) (mapcar #'car costs) (entry-evidence entry) (float n 1d0))
        (list :entry entry :support n :definition definition :width extension
              :gross gross :net (- gross definition extension)
              :estimate (entry-mdl-gain n (term-size term) (length params)))))))

(defun context-pool (agenda instances ledger)
  (let* ((sites (ground-sites instances ledger))
         (parts (map 'simple-vector #'first sites))
         (n (length sites)) (seen (known-contexts agenda ledger))
         (names (scope-names))
         (extension (if (= (index-width (length names)) (index-width (1+ (length names))))
                        0
                        (- (corpus-bits instances (cons :candidate names)) (corpus-bits instances names)))))
    (charge ledger :instance (+ n (abs extension)))
    (when (plusp n)
      (multiple-value-bind (groups count) (group-rows (list parts) n)
        (let ((buckets (make-array count :initial-element nil)))
          (loop for site in sites for k across groups do (push site (svref buckets k)))
          (loop for group across buckets for term = (caar group)
                for score = (and (cdr group) (not (gethash term seen))
                                 (context-accounts term group names extension ledger))
                when score collect score))))))

(defun choose-contexts (pool objective &optional (cap 8))
  (loop for r in (stable-sort (remove-if-not (lambda (r) (plusp (getf r objective))) (copy-list pool))
                              #'> :key (lambda (r) (getf r objective)))
        repeat cap collect (getf r :entry)))

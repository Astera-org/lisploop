;;; Offline audit of a released type grammar. Find a minimum cover
;;; of each accepted program's transitions by checked solution bodies.
;;; Grant every deployed composition name, including names the original
;;; task guard may have hidden. Thus the minimum is a lower bound.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)
(setf *read-eval* nil *print-pretty* nil *print-case* :downcase)

(defun used-edges (tm)
  (let (edges)
    (labels ((visit (x root)
               (let ((op (and (eq (term-kind x) :app) (term-head x))))
                 (pushnew (cons (if root :root (term-type x)) (or op x)) edges :test #'equal)
                 (when op (dolist (child (term-args x)) (visit child nil))))))
      (visit tm t))
    (nreverse edges)))

(defun interface-bodies (a params type ledger)
  ;; Count a source once even if it admits several input bindings.
  ;; Within a binding, preserve all equalities of original input uses.
  (let* ((*witness-ops* (policy-scope (scope-policy-witnesses *scope-policy*)))
         (*witness-basis* (policy-basis *scope-policy*))
         (*library* *witness-ops*) (*use-scope-guards* nil)
         (problem (%make-problem :type type :leaves (mapcar #'list params)))
         (access (make-grammar-access :names (scope-names) :ops (witness-operators problem)))
         (seen (make-hash-table)) bodies)
    (loop for (nil . name) in (reverse (agenda-solutions a)) for i from 1
          unless (gethash name seen) do
            (setf (gethash name seen) t)
            (let ((tm (library-entry-ast name)) edges labels)
              (when (and tm (equal (term-type tm) type) (usable-production-p tm access ledger))
                (specialize-inputs tm params ledger
                                   (lambda (code)
                                     (pushnew code labels)
                                     (setf edges (union (used-edges code) edges :test #'equal))))
                (when edges (push (list i name labels edges) bodies)))))
    (nreverse bodies)))

(defun minimum-support (choices goal)
  ;; A program of grammar size nine uses at most nine different
  ;; transitions. Memoize by the mask still needed. A step must
  ;; supply the first missing edge and may supply other edges too.
  (let ((memo (make-hash-table)))
    (labels ((cover (mask)
               (when (plusp mask)
                 (or (gethash mask memo)
                     (setf (gethash mask memo)
                           (let ((first (logand mask (- mask))) best)
                             (loop for (set . name) in choices when (logtest first set) do
                               (let ((alternative (cons name (cover (logandc2 mask set)))))
                                 (when (or (null best) (< (length alternative) (length best)))
                                   (setf best alternative))))
                             (assert best)
                             best))))))
      (cover goal))))

(defun support-of (tm through sources)
  (let* ((edges (used-edges tm)) (goal (1- (ash 1 (length edges))))
         (found 0) prior whole available)
    (loop for (i name labels body) in sources
          for mask = (loop for edge in edges for bit from 0
                           when (member edge body :test #'equal) sum (ash 1 bit))
          while (<= i through)
          when (plusp mask) do
            (when (and (null whole) (member tm labels)) (setf whole name))
            (setf found (logior found mask))
            (when (and (null prior) (= goal found)) (setf prior i))
            (unless (assoc mask available) (push (cons mask name) available)))
    (assert (and prior (= goal found)))
    (let ((support (minimum-support (nreverse available) goal)))
      (assert (or (null whole) (= 1 (length support))))
      (values whole (length edges) prior support))))

(defun trace-origins (a input out data)
  (let* ((tables (make-hash-table :test 'equal)) (ledger (make-ledger))
         (base (merge-pathnames "gates/results/tasks/x5/" (truename ".")))
         (specs (make-hash-table)))
    (dolist (stream data)
      (with-open-file (file (merge-pathnames stream base))
        (loop for row = (read file nil nil) while row do
          (setf (gethash (getf row :name) specs) (list (getf row :params) (getf row :returns))))))
    (x5-row out 'arm 'task 'through 'exact 'edges 'needed 'first 'bodies 'calls 'cost)
    (with-open-file (file input)
      (loop for (arm task choice program) = (read file nil nil) while arm do
        (destructuring-bind (interface type) (gethash task specs)
          (let* ((key (gethash task specs))
                 (through (if (eq choice :model) (funcall (symbol-function 'agenda-grammar-through) a) choice))
                 (params (loop for (name kind) in interface collect (var name kind)))
                 (sources (or (gethash key tables)
                              (setf (gethash key tables) (interface-bodies a params type ledger))))
                 (code (parse-term program (loop for (name kind) in interface collect (cons name kind)) type))
                 (tm (canonical-term code 0 (mapcar #'term-head params))))
            (assert (and (<= 1 through (length (agenda-solutions a)))
                         (subsetp (term-variables tm) params)))
            (multiple-value-bind (whole edges earliest support) (support-of tm through sources)
              (x5-row out arm task through whole edges (length support) earliest (x5-names support)
                      (x5-names (intersection *library* (term-operators tm))) (ceiling (term-size tm))))))))))

(destructuring-bind (checkpoint digest calls input output &rest inputs) (cdr sb-ext:*posix-argv*)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*open-calls* (when (equal calls "1") :branch))
         (*refine-requirements* :select) (*stage-witnesses* t) (*use-packed-witnesses* t)
         (a (first (read-forms checkpoint))) (shop (make-workshop :state a)))
    (assert (equal digest (agenda-identity a)))
    (when (equal (pathname-name (pathname checkpoint)) "h08")
      (let ((early (first (read-forms (merge-pathnames "h01.sexp" (pathname checkpoint))))))
        (assert (and (equal digest (agenda-identity early))
                     (equal (agenda-solutions early)
                            (last (agenda-solutions a) (length (agenda-solutions early))))))))
    (restore-workshop shop)
    (with-workshop-model (shop)
      (with-open-file (out output :direction :output :if-exists :error)
        (trace-origins a input out inputs)))))


(in-package #:lisploop2)

;;; Infer a family of type-correct *proposals*. The equations here are on
;;; types and license no equation between programs. We never use a learned
;;; operation at another type without compiling its body at that type.
(defstruct scheme signature params program original)

(defun typed-syntax (e args out ledger)
  (let ((env (mapcar #'cons (mapcar #'first (entry-params e)) args)))
    (charge ledger :inference (tree-size-of-code (entry-program e)))
    (let ((tm (ignore-errors (parse-term (entry-program e) env out))))
      (and tm (equal out (term-type tm)) (term-in-scope-p tm) tm))))

(defun operator-scheme (op)
  ;; Fresh variables per application. Keep numeric overload resolution
  ;; fixed, including the interpretation of numeric constants.
  (let* ((def (op-def op)) (type (fn-type (opdef-args def) (opdef-res def)))
         (numeric (assoc '?n (match-type (opdef-args def) (op-args op) nil)))
         (env (and numeric (list numeric))))
    (labels ((fresh (tp)
               (cond ((type-variable-p tp)
                      (or (cdr (assoc tp env))
                          (cdar (push (cons tp (gensym "?")) env))))
                     ((consp tp) (mapcar #'fresh tp))
                     (t tp))))
      (fresh type))))

(defun principal-type (tm names ledger)
  "First order type unification over concrete lexical bindings and fixed
operator declarations. A conflict or an unknown form fails closed."
  (let ((subst nil)
        (params (loop for n in names collect (cons n (gensym "?")))))
    (labels ((resolve (x)
               (charge ledger :inference)
               (cond ((consp x) (mapcar #'resolve x))
                     ((and (type-variable-p x) (assoc x subst)) (resolve (cdr (assoc x subst))))
                     (t x)))
             (occurs (x y)
               (charge ledger :inference)
               (or (eq x y) (and (consp y) (some (lambda (part) (occurs x part)) y))))
             (bind-one (x y)
               (when (occurs x y) (return-from principal-type nil))
               (push (cons x y) subst))
             (unify (a b)
               (let ((x (resolve a)) (y (resolve b)))
                 (cond ((equal x y))
                       ((type-variable-p x) (bind-one x y))
                       ((type-variable-p y) (bind-one y x))
                       ((and (consp x) (consp y) (= (length x) (length y)))
                        (mapc #'unify x y))
                       (t (return-from principal-type nil)))))
             (walk (node env)
               (charge ledger :inference)
               (case (term-kind node)
                 (:var (or (cdr (assoc (term-head node) env)) (return-from principal-type nil)))
                 (:const (term-type node))
                 (:lam (let ((vars (loop for v in (term-head node) collect (cons (term-head v) (gensym "?")))))
                         (when (/= (length vars) (length (remove-duplicates vars :key #'car)))
                           (return-from principal-type nil))
                         (fn-type (mapcar #'cdr vars) (walk (term-body node) (append vars env)))))
                 (:app (let ((signature (operator-scheme (term-head node))))
                         (loop for arg in (term-args node) for pattern in (second signature)
                               do (unify (walk arg env) pattern))
                         (third signature)))
                 (otherwise (return-from principal-type nil)))))
      (resolve (fn-type (mapcar #'cdr params) (walk tm params))))))

(defun scheme-syntax (tm ledger)
  ;; A TERM belongs to one kernel. Across forks keep the binding
  ;; structure and immutable declarations, never its nodes or IDs.
  (charge ledger :inference)
  (ecase (term-kind tm)
    (:const (list :const (term-type tm) (term-head tm)))
    (:var (list :var (term-head tm)))
    (:lam (list :lam (mapcar #'term-head (term-head tm)) (scheme-syntax (term-body tm) ledger)))
    (:app (list :app (op-def (term-head tm))
                (loop for a in (term-args tm) collect (scheme-syntax a ledger))))))

(defun infer-scheme (entry ledger)
  "Derive the signatures available to an uninstalled abstraction. Its
source is program text, never a claim about a compiled closure."
  (when (eq (entry-origin entry) :replay) (return-from infer-scheme nil))
  (let* ((params (mapcar #'first (entry-params entry)))
         (args (mapcar #'second (entry-params entry))) (out (entry-returns entry))
         (tm (typed-syntax entry args out ledger))
         (sig (and tm (principal-type tm params ledger))))
    (when (and sig (= (length params) (length (remove-duplicates params)))
               (not (eq :fail (match-type sig (fn-type args out) nil))))
      (make-scheme :signature sig :params params :program (copy-tree (entry-program entry))
                   :original (scheme-syntax tm ledger)))))

(defun same-spelling-p (source proposed ledger)
  (charge ledger :inference)
  (destructuring-bind (kind head &optional body) source
    (and (eq kind (term-kind proposed))
         (case kind
           (:const (and (equal head (term-type proposed)) (cell= body (term-head proposed))))
           (:var (eq head (term-head proposed)))
           (:lam (and (equal head (mapcar #'term-head (term-head proposed)))
                      (same-spelling-p body (term-body proposed) ledger)))
           (:app (and (eq head (op-def (term-head proposed)))
                      (= (length body) (length (term-args proposed)))
                      (every (lambda (s p) (same-spelling-p s p ledger))
                             body (term-args proposed))))))))

(defun scheme-entry (scheme signature name ledger)
  "Reparse a specialization as a new proposal. No guard, price, use
history, proof of equivalence or fitted equation is inherited."
  (charge ledger :inference)
  (when (and (ground-type-p signature) (not (eq :fail (match-type (scheme-signature scheme) signature nil)))
             (every #'forest-input-p (second signature)) (forest-data-p (third signature)))
    (destructuring-bind (tag args out) signature
      (declare (ignore tag))
      (let* ((e (make-entry :name name :params (mapcar #'list (scheme-params scheme) args) :returns out
                            :program (copy-tree (scheme-program scheme)) :origin :abstract))
             (tm (typed-syntax e args out ledger)))
        (when (and tm (same-spelling-p (scheme-original scheme) tm ledger)) e)))))

(defun wider-type-p (broad narrow ledger)
  ;; MATCH-TYPE binds only the left side. Type variables on the right
  ;; are rigid atoms. Generated symbols are disjoint between derivations.
  (charge ledger :inference 2)
  (and (not (eq :fail (match-type broad narrow nil)))
       (eq :fail (match-type narrow broad nil))))

(defun grounded-signatures (scheme inputs output ledger &optional (limit 128))
  "Instantiate only where the visible types determine all parameters.
Each data argument uses a distinct input slot, as in PULLBACK-AST-FIBER.
A cap bounds matching even when many assignments lead to the same type."
  (let* ((sig (scheme-signature scheme)) (args (second sig))
         (data (remove-if #'fn-type-p args))
         (env (match-type (third sig) output nil)) (out nil))
    (labels ((extend (params types bindings)
               (when (and (not (eq :fail bindings)) (plusp limit))
                 (charge ledger :inference)
                 (if params
                     (loop for x in types while (plusp limit) do
                       (charge ledger :inference)
                       (decf limit)
                       (extend (cdr params) (remove x types :count 1)
                               (match-type (car params) x bindings)))
                     (let ((type (partial-substitute sig bindings)))
                       (when (ground-type-p type) (pushnew type out :test #'equal)))))))
      (when (and (= 1 (count-if #'fn-type-p args)) data)
        (extend data inputs env))
      (nreverse out))))

;;; The unit of credit remains a covered program. Keep a spelling with a
;;; strictly wider type as an alternative implementation, without claiming
;;; its saving a second time. Group by checked applications, never by name.
(defstruct spelling source scheme group support gain bits)

(defun extends-group-p (owner scheme options ledger)
  ;; A higher-scoring alternative can already cover this type. Two
  ;; incomparable extensions of the same original may both be useful.
  (let ((proposed (scheme-signature scheme)))
    (and (wider-type-p proposed (scheme-signature (spelling-scheme owner)) ledger)
         (loop for old in options
               always (or (/= (spelling-group owner) (spelling-group old))
                          (progn (charge ledger :inference)
                                 (eq :fail (match-type (scheme-signature (spelling-scheme old)) proposed nil))))))))

(defun same-support-p (owner sites owners)
  ;; Every support ID has at most one owner. Equal cardinality and
  ;; inclusion are both necessary to share the owner's credit.
  (and (= (length sites) (length (spelling-support owner)))
       (every (lambda (id) (eq owner (gethash id owners))) sites)))

(defun supported-spelling (a rank sites owner options ledger)
  "Infer the type after checking support. For shared support require
a strict extension that existing spellings of the group cannot supply."
  (let* ((e (abstraction-entry a)) (scheme (infer-scheme e ledger)))
    (when (and scheme (or (not owner) (extends-group-p owner scheme options ledger)))
      (make-spelling :source (entry-name e) :scheme scheme :support sites
                     :gain (abstraction-gain a) :bits (abstraction-definition a)
                     :group (if owner (spelling-group owner) rank)))))

(defun scheme-options (proposals ledger &key (mode :wider))
  "Select type variants among the given options. For a priced dictionary
use the third value of DICTIONARY-PROPOSALS. :WIDER retains broader
typings over identical support. :ALL keeps every positive proposal."
  (check-type mode (member :selected :wider :all))
  (let ((owners (make-hash-table)) (out nil))
    (loop for a in (stable-sort (copy-list proposals) #'> :key #'abstraction-gain)
          for rank from 0
          for sites = (remove-duplicates (mapcar #'first (abstraction-sites a)))
          for owner = (loop for id in sites thereis (gethash id owners))
          while (plusp (abstraction-gain a))
          do (charge ledger :inference (1+ (length sites)))
          when (and sites (or (not owner) (and (eq mode :wider) (same-support-p owner sites owners))))
            do (let ((option (supported-spelling a rank sites owner out ledger)))
                 (when option
                   (push option out)
                   (unless (or owner (eq mode :all))
                     (dolist (id sites) (setf (gethash id owners) option))))))
    (nreverse out)))

(defun compressed-options (instances ledger typing mode)
  "Select variants of a jointly priced dictionary. :ALL is the control
retaining every independently profitable spelling, even with overlaps."
  (let* ((offers (abstract-instances instances ledger))
         (choices (if (eq mode :all) offers
                      (nth-value 2 (dictionary-proposals offers instances typing)))))
    (scheme-options choices typing :mode mode)))

(defun specialize-options (options inputs output ledger)
  "Propose ground entries in saving order. Keep only the best compatible
version per application group. Never replace an existing operator. The
caller chooses a scope and can validate a proposal before admitting it."
  (let ((counter 0) (covered nil) (result nil))
    (dolist (spelling options (nreverse result))
      (let ((group (spelling-group spelling)) (scheme (spelling-scheme spelling)))
        (charge ledger :inference)
        (unless (member group covered)
          (dolist (sig (grounded-signatures scheme inputs output ledger))
            (multiple-value-bind (name next) (fresh-reflected-name "SPECIALIZED_" counter)
              (setf counter next)
              (let ((e (scheme-entry scheme sig name ledger)))
                (when e
                  (setf (entry-note e) (list :specialized (spelling-source spelling)))
                  (pushnew group covered)
                  (push e result))))))))))


(defun installed-options (names ledger)
  "Offer each eligible, in-scope definition once. No estimated compression
or evidence is transferred from an installed program."
  (loop for n in (remove-duplicates names :from-end t) for rank from 0
        for e = (gethash n (kernel-library-entries *kernel*))
        for scheme = (progn (charge ledger :inference)
                            (and e (hof-entry-spec e) (infer-scheme e ledger)))
        when scheme collect (make-spelling :source n :scheme scheme :group rank)))

(defun sequence-elements (inputs output)
  ;; Also capture sequence parameters of the projected function problem.
  (labels ((visit (tp)
             (case (type-kind tp)
               (:seq (cons (second tp) (visit (second tp))))
               (:tuple (mapcan #'visit (cdr tp)))
               (:fn (mapcan #'visit (append (second tp) (list (third tp))))))))
    (remove-duplicates (mapcan #'visit (append inputs (list output))) :test #'equal)))

(defun retained-ground (names ledger)
  ;; An existing closed definition needs no transport theorem at its
  ;; own declared type. Only currently enabled names can be retained.
  (let ((declared (make-hash-table)) (old nil))
    (dolist (name names)
      (charge ledger :install)
      (let ((e (gethash name (kernel-library-entries *kernel*))))
        (when (and e (ground-entry-p e) (null (entry-deps e))
                   (entry-definition e) (definition-enabled-p (entry-definition e)))
          (push name old)
          (when (= (length (entry-params e)) 1)
            (setf (gethash name declared) (second (first (entry-params e))))))))
    (values (nreverse old) declared)))

(defun specialize-ground (names inputs output ledger &optional retained)
  (let ((counter 0))
    (loop for tp in (sequence-elements inputs output) append
      (loop for n in names for proposed =
        (multiple-value-bind (name next) (fresh-reflected-name "ELEMENT_" counter)
          (setf counter next)
          (charge ledger :retype)
          (unless (and retained (equal (seq-of tp) (gethash n retained)))
            (retype-entry n tp name ledger)))
        when proposed collect proposed))))

(defun install-specializations (options inputs output ledger &key ground retain)
  "Extend this kernel with new definitions for a task signature. Return
the two lists of names. Finish billing before any name becomes visible."
  (let ((names (remove-duplicates ground :from-end t)))
    (multiple-value-bind (old declared) (when retain (retained-ground names ledger))
      (let ((higher (specialize-options options inputs output ledger))
            (lower (specialize-ground names inputs output ledger declared)))
        (dolist (e (append higher lower))
          (charge ledger :install (tree-size-of-code (entry-program e))))
        (values (mapcar #'define-entry higher) (append old (mapcar #'define-entry lower)))))))

(defun install-transfer-scope (options ground inputs output ledger &key retain)
  "Install in a private kernel with a local *LIBRARY*. Reuse the returned
scope across tasks of this signature. INPUTS and OUTPUT are types. No
observations or signatures of the reference programs are needed.
With RETAIN also keep closed names at their original types."
  (multiple-value-bind (higher lower)
      (install-specializations options inputs output ledger :ground ground :retain retain)
    (let ((requires (loop for n in higher append
                      (entry-deps (gethash n (kernel-library-entries *kernel*))))))
      (make-scope-policy :general (remove-duplicates (append higher requires) :from-end t)
                         :witnesses lower :compose-inputs t))))


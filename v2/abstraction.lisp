(in-package #:lisploop2)

;;; X6. The cost of an abstraction is measured on accepted programs. A
;;; representative is interchangeable only on this instance's own examples
;;; and checks. Do not install a rewrite when the observation is finite.
(defstruct (instance (:constructor accepted-instance)) task program checks (variants nil))
(defstruct abstraction entry before after definition sites)

(defun abstraction-gain (a) (- (abstraction-before a) (abstraction-after a)))

(defun matches-instance-p (program instance ledger)
  (let ((task (instance-task instance)))
    (and (null (check-sample program task (task-rows task) ledger :instance))
         (null (check-sample program task (instance-checks instance) ledger :instance)))))

(defun alternative-representatives (instance ledger &key (attempts 2) (budget 100000))
  "Search other representatives by increasing the cost of existing applications
in turn. Neither the alternatives nor an operator whitelist are prescribed."
  (let* ((base (instance-program instance)) (*record* nil) (*use-problem-memo* nil)
         (heads (reverse (term-operators base))))
    (loop for name in heads repeat attempts
          for candidate = (let* ((*prices* (acons name (+ 3 (price name)) *prices*))
                                 (trial (solve-task (instance-task instance) :budget budget :account ledger)))
                            (and (eq :solved (outcome-status trial)) (outcome-program trial)))
          when (and candidate (not (eq base candidate)) (matches-instance-p candidate instance ledger))
            do (pushnew candidate (instance-variants instance))))
  instance)

(defun instance-roots (instance)
  ;; Use the task's variable order for all representatives. Re-ordering
  ;; arguments is a valid abstraction, re-ordering the labels is not.
  (let* ((task (instance-task instance)) (params (task-params task))
         (places (loop for v in params for k from 0 collect (place-var k (term-type v))))
         (bindings (mapcar #'cons params places)))
    (loop for tm in (cons (instance-program instance) (instance-variants instance))
          for anon = (substitute-free tm bindings)
          collect (list anon (place-specs-of-anon anon) (task-name task)))))

(defun signature-bits (entry)
  (let ((bits 0))
    (emit-type (fn-type (mapcar #'second (entry-params entry)) (entry-returns entry))
               (lambda (width value) (declare (ignore value)) (incf bits width)))
    bits))

(defun definition-bits (entry term)
  ;; One extension bit. The next ordinal in the dictionary is implicit.
  (+ 1 (signature-bits entry)
     (term-bits term (loop for (name type) in (entry-params entry) collect (var name type)))))

(defun corpus-bits (instances names)
  (let ((*names-in-scope* names))
    (loop for i in instances sum (term-bits (instance-program i) (task-params (instance-task i))))))

(defun check-abstract-call (instance entry definition site ledger)
  (destructuring-bind (id orig arg dvars) site
    (declare (ignore orig))
    (let* ((params (task-params (instance-task instance)))
           (args (cons arg (loop for v in dvars
                                 collect (nth (parse-integer (symbol-name (term-head v)) :start 1) params))))
           (bindings (loop for (name tp) in (entry-params entry) for a in args
                           collect (cons (var name tp) a)))
           (expanded (substitute-free definition bindings))
           ;; A fresh, monomorphic operator costs the application tag,
           ;; its name, zero overload/type bits, then the actual arguments.
           (cost (+ 2 (index-width (length *names-in-scope*))
                    (loop for a in args sum (term-bits a params))))
           (gain (- (term-bits (instance-program instance) params) cost)))
      (when (and (plusp gain) (matches-instance-p expanded instance ledger))
        (list id gain (cons (entry-name entry) (mapcar #'term->sexp args)) cost)))))

(defun score-abstraction (entry candidates instances ledger
                          &optional (scope (scope-names)) (before (corpus-bits instances scope))
                                    (wider (corpus-bits instances (cons (entry-name entry) scope))))
  "Charge a full typed definition plus the change to the entire codebook.
For a task with several equivalent representatives credit only one site."
  (let* ((env (loop for (n tp) in (entry-params entry) collect (cons n tp)))
         (tm (parse-term (entry-program entry) env (entry-returns entry)))
         (price (let ((*names-in-scope* scope)) (definition-bits entry tm)))
         (*names-in-scope* (cons (entry-name entry) scope))
         (sites nil))
    (dolist (site candidates)
      (charge ledger :instance)
      (let* ((i (find (first site) instances :key (lambda (x) (task-name (instance-task x)))))
             (call (check-abstract-call i entry tm site ledger))
             (old (assoc (first site) sites)))
        (when (and call (or (null old) (> (second call) (second old))))
          (setf sites (cons call (remove old sites))))))
    (make-abstraction :entry entry :before before :definition price :sites sites
                      :after (- (+ price wider) (reduce #'+ sites :key #'second)))))

(defun candidate-sites (entry info groups)
  ;; Different syntax can expose the same function-valued argument. Transfer
  ;; a complete application, not an alleged equivalence between the two
  ;; operators. Even a target-dependent coincidence is safe on rechecking.
  (if (null groups)
      (getf info :sites)
      (loop with signature = (mapcar #'second (entry-params entry))
            for other in groups
            when (and (equal (getf other :type) (entry-returns entry))
                      (equal (mapcar #'second (getf other :params)) signature))
              append (getf other :sites))))

(defun abstract-instances (instances ledger &key (min-tasks 2) (cap 32) canonicalize (transfer t))
  "Rank one-function abstractions by net bits. The caller may consider
a negative-gain proposal for validation, but must pay for it separately."
  (let ((roots (mapcan #'instance-roots instances)))
    (charge ledger :instance (length roots))
    (multiple-value-bind (entries infos)
        (extract-hof-entries roots min-tasks cap ledger (make-hash-table :test 'equal)
                             (make-hash-table :test 'equal) :canonicalize canonicalize)
      (when entries
        ;; A fresh operator has no overloads or prior occurrences. For
        ;; each width pay for one pass over the programs, once per batch.
        (let* ((scope (scope-names)) (before (corpus-bits instances scope))
               (wider (if (= (index-width (length scope)) (index-width (1+ (length scope)))) before
                          (corpus-bits instances (cons (gensym) scope)))))
          (charge ledger :dictionary (length instances))
          (stable-sort (loop for e in entries for info in infos
                             for candidates = (candidate-sites e info (when transfer infos))
                             collect (score-abstraction e candidates instances ledger scope before wider))
                       #'> :key #'abstraction-gain))))))


;;; A fixed-width dictionary charges *every* name use for crossing a
;;; boundary. See docs/v2_reflective_search.md, “When a new name
;;; changes every old price”. Definitions only use the old library.
;;; Each lot is a checked definition and its specific replacements.
(defstruct lot offer sites slope mask profit)

(defun padded-names (scope n)
  ;; No program can refer to a padding symbol. The only effect on
  ;; encoding is the field width, even for names in quoted values.
  (append scope (loop repeat (- n (length scope)) collect (gensym))))

(defun offer-slope (a wider ledger)
  ;; Extra bits in a definition for one extra bit per name, as measured
  ;; by the codec. This includes names under functions and constants.
  (let* ((*names-in-scope* wider)
         (e (abstraction-entry a))
         (env (loop for (n tp) in (entry-params e) collect (cons n tp)))
         (tm (parse-term (entry-program e) env (entry-returns e))))
    (charge ledger :dictionary (tree-size-of-code (entry-program e)))
    (- (definition-bits e tm) (abstraction-definition a))))

(defun site-at-width (entry site inst ledger)
  (let* ((params (task-params (instance-task inst)))
         (env (loop for x in params collect (cons (term-head x) (term-type x))))
         (old (term-bits (instance-program inst) params))
         (bits (+ 2 (index-width (length *names-in-scope*))
                  (loop for x in (cdr (third site)) for (nil tp) in (entry-params entry)
                        sum (term-bits (parse-term x env tp) params)))))
    (charge ledger :dictionary (tree-size-of-code (third site)))
    (when (> old bits) (list (first site) (- old bits) (third site) bits))))

(defun priced-lots (offers slopes instances scope ledger)
  (let ((*names-in-scope* scope) (index (make-hash-table)) (result nil))
    (loop for inst in instances for k from 0 for id = (task-name (instance-task inst)) do
      (assert (not (gethash id index)))
      (setf (gethash id index) (cons inst (ash 1 k))))
    (loop for a in offers for slope in slopes for mask = 0 for sites = nil do
      (dolist (site (abstraction-sites a))
        (destructuring-bind (inst . bit) (gethash (first site) index)
          ;; Reserve the checked group even if a wider dictionary
          ;; makes some of its replacements unprofitable.
          (assert (not (logtest bit mask)))
          (setf mask (logior mask bit))
          (let ((use (site-at-width (abstraction-entry a) site inst ledger)))
            (when use (push use sites)))))
      (let* ((cost (abstraction-definition a)) (profit (- (reduce #'+ sites :key #'second) cost)))
        (when (plusp profit)
          (push (make-lot :offer a :mask mask :slope slope :profit profit
                          :sites (nreverse sites)) result))))
    ;; Two independent definitions can exchange positions. Earlier
    ;; widths never cost more. Put the steeper one first.
    (stable-sort (nreverse result) #'> :key #'lot-slope)))

(defun lot-surcharge (item n depth)
  (* (lot-slope item) (- (index-width (+ n depth)) (index-width n))))

;;; A lot consumes a set of support sites. Once it is taken, the
;;; intersection graph describes every exclusion in the suffix.
;;; Search the graph by profit but emit and price definitions in their
;;; original order. See "Choosing compatible definitions" in
;;; docs/v2_reflective_search.md.
(defun first-set-bit (mask)
  (1- (integer-length (logand mask (- mask)))))

(defun conflicting-lots (lots order ledger)
  ;; Invert the incidence relation once. Even a site made unprofitable
  ;; by a change of name width still reserves its place in LOT-MASK.
  (let ((sites (make-hash-table :test 'eql)) (graph (make-array (length order))))
    (loop for i across order for k from 0 for mask = (lot-mask (aref lots i)) do
      (charge ledger :dictionary (1+ (* 2 (logcount mask))))
      (loop for rest = mask then (logand rest (1- rest)) until (zerop rest)
            for id = (first-set-bit rest)
            do (setf (gethash id sites) (logior (ash 1 k) (gethash id sites 0)))))
    (loop for i across order for k from 0 for mask = (lot-mask (aref lots i))
          for neighbors = (ash 1 k) do
      (loop for rest = mask then (logand rest (1- rest)) until (zerop rest)
            do (setf neighbors (logior neighbors (gethash (first-set-bit rest) sites))))
      (setf (aref graph k) neighbors))
    graph))

(defun room-for-gain-p (live room need profits graph ledger)
  ;; Greedily partition LIVE into cliques of conflicting lots. At most
  ;; one profit can be earned from each. The maxima are decreasing,
  ;; so the first ROOM cliques suffice even if there are more lots.
  (loop repeat room while (and (plusp live) (plusp need)) do
    (charge ledger :dictionary)
    (decf need (aref profits (first-set-bit live)))
    (loop with common = live while (and (plusp common) (plusp need))
          for k = (first-set-bit common) do
      (charge ledger :dictionary)
      (setf live (logandc2 live (ash 1 k))
            common (logand common live (aref graph k)))))
  (not (plusp need)))

(defun packed-gain (lots mask n tax ledger)
  ;; Adding earlier definitions can only increase a later surcharge.
  ;; An unprofitable member therefore also rules out every superset.
  (loop with saved = (- tax)
        for rest = mask then (logand rest (1- rest)) until (zerop rest)
        for item = (aref lots (first-set-bit rest)) for depth from 0
        for gain = (- (lot-profit item) (lot-surcharge item n depth))
        do (charge ledger :dictionary)
           (unless (plusp gain) (return nil))
           (incf saved gain)
        finally (return saved)))

(defun earlier-subset-p (mask winner)
  ;; The previous depth-first search took an item before skipping it.
  ;; Two distinct equal optima cannot be a proper prefix of one another,
  ;; since each appended item has positive net value.
  (and winner (/= mask winner) (logbitp (first-set-bit (logxor mask winner)) mask)))

(defun pack-lots (items n width tax ledger &optional (threshold 0))
  ;; Pay for sorting and indexing before materializing the graph.
  (charge ledger :dictionary (* (length items) (+ 2 (index-width (length items)))))
  (let* ((size (length items)) (capacity (- (ash 1 width) n))
         (lots (coerce items 'vector))
         (positions (loop for i below size collect i))
         (order (coerce (stable-sort positions #'> :key (lambda (i) (lot-profit (aref lots i)))) 'vector))
         (profits (map 'vector (lambda (i) (lot-profit (aref lots i))) order))
         (graph (conflicting-lots lots order ledger))
         (best threshold) winner)
    (labels ((visit (live mask depth saved)
               (charge ledger :dictionary)
               (when (and (= (index-width (+ n depth)) width)
                          (or (> saved best) (and (= saved best) (earlier-subset-p mask winner))))
                 (setf best saved winner mask))
               (when (and (plusp live) (< depth capacity)
                          (room-for-gain-p live (- capacity depth)
                                           (+ (- best saved) (if winner 0 1)) profits graph ledger))
                 (let* ((k (first-set-bit live))
                        (pick (logior mask (ash 1 (aref order k))))
                        (gain (packed-gain lots pick n tax ledger)))
                   (when gain (visit (logandc2 live (aref graph k)) pick (1+ depth) gain))
                   (visit (logand live (1- live)) mask depth saved)))))
      (visit (1- (ash 1 size)) 0 0 (- tax)))
    (if winner
        (values (loop for item in items for i from 0 when (logbitp i winner) collect item) best)
        (values nil 0))))

(defun joint-code (offers instances ledger)
  "Maximize savings on disjoint groups of previously checked calls.
This can take exponential work. Call through DICTIONARY-PROPOSALS."
  (unless offers (return-from joint-code (values nil 0 nil)))
  (let* ((scope (scope-names)) (n (length scope)) (original (corpus-bits instances scope))
         (wider (padded-names scope (1+ (ash 1 (index-width n)))))
         (slopes (loop for a in offers collect (offer-slope a wider ledger)))
         (winner nil) (saved 0) (priced nil))
    (loop for width from (index-width (1+ n)) to (index-width (+ n (length offers))) do
      (let* ((labels (padded-names scope (ash 1 width)))
             (tax (- (corpus-bits instances labels) original))
             (items (priced-lots offers slopes instances labels ledger)))
        (charge ledger :dictionary (1+ (length instances)))
        (multiple-value-bind (selected gain) (pack-lots items n width tax ledger saved)
          (when (> gain saved) (setf saved gain winner selected priced items)))))
    (values winner saved priced)))

(defun select-dictionary (offers instances ledger)
  (multiple-value-bind (group saved priced) (joint-code offers instances ledger)
    (let ((n (length (scope-names))) (accepted nil) (eligible nil))
      (loop for primary in group for k from 0 do
        (flet ((net (item) (- (lot-profit item) (lot-surcharge item n k))))
          (dolist (item (cons primary (remove primary priced)))
            (charge ledger :dictionary)
            (let ((gain (+ saved (- (net item) (net primary)))))
              (when (and (plusp gain) (plusp (net item))
                         (= (lot-mask item) (lot-mask primary))
                         ;; A change of width can drop an unprofitable use.
                         (not (set-exclusive-or (lot-sites item) (lot-sites primary) :key #'car)))
                (let ((a (copy-abstraction (lot-offer item))))
                  (setf (abstraction-sites a) (lot-sites item)
                        (abstraction-after a) (- (abstraction-before a) gain))
                  (push a eligible)
                  (when (eq item primary) (push a accepted))))))))
      (values (nreverse accepted) saved (nreverse eligible)))))

(defun dictionary-proposals (offers instances ledger &optional (limit 1000000))
  "Return the dictionary, its total saving and candidates for transfer.
Every alternative has to pay for itself when substituted at that slot.
The alternate prices are counterfactuals and cannot be summed. On
cutoff return no dictionary. The caller can try another policy."
  (with-work-limit (ledger limit (values nil 0 nil))
    (select-dictionary offers instances ledger)))

(defun accepted-instances (record)
  "Reconstruct tasks on their training rows only, using the final program
after the evaluator, rival and optional hold-back tests have all run."
  (loop for id below (length (record-problems record))
        for root = (gethash id (record-roots record))
        for tm = (gethash id (record-accepted record))
        when (and tm root)
          collect (let* ((leaves (problem-leaves root))
                         (contract (gethash id (record-contracts record)))
                         (task (make-task :name id :params (mapcar #'car leaves) :returns (problem-type root)
                                          :domain (car contract) :rectangles (copy-list (cdr contract))
                                          :rows (loop for y across (problem-target root) for r from 0
                                                      collect (cons (loop for lf in leaves collect (svref (cdr lf) r))
                                                                    y)))))
                    (accepted-instance :task task :program tm))))

(defun support-case (i ledger)
  ;; For a provisional work estimate only. The labeler is an *accepted
  ;; program*, never a benchmark oracle. Actual admission may additionally
  ;; require independent validation tasks (see VALIDATION.LISP).
  (let* ((tk (instance-task i)) (params (task-params tk))
         (*verification-ledger* ledger)
         (envs (task-probe-rows tk 16))
         (extra (loop for env in envs for out = (run-term (instance-program i) env)
                      unless (status-p out)
                        collect (cons (loop for v in params collect (cdr (assoc (term-head v) env))) out)))
         (copy (copy-task tk)))
    ;; The support trial runs in a fresh kernel. Its free variables
    ;; must be the very terms used by its input predicate.
    (setf (task-params copy) (loop for v in params collect (var (term-head v) (term-type v))))
    (when (task-domain tk)
      (when (or (< (length envs) 16) (null extra)) (return-from support-case nil))
      (setf (task-domain copy) (substitute-free (task-domain tk) (pairlis params (task-params copy)))))
    (make-validation :task copy :checks (or extra (task-rows tk)))))

(defun reduces-support-work-p (e sites instances ledger)
  "If description savings alone do not pay for this definition, measure
re-solving distinct observed applications, including the unsuccessful arm."
  (let ((distinct (remove-duplicates sites :test #'equal :key (lambda (s) (second (third s))))))
    (when (cdr distinct)
      (let* ((*kernel* (fresh-kernel)) (*library* (copy-list *library*))
             (cases (loop for (id) in distinct repeat 3
                          collect (support-case (find id instances :key (lambda (i) (task-name (instance-task i))))
                                                ledger)))
             (without (and (every #'identity cases) (validation-trials cases *library* 150000 ledger))))
        (unless without (return-from reduces-support-work-p nil))
        (define-entry (fork-entry e))
        (utility-improves-p (validation-trials cases *library* 150000 ledger) without)))))

(defun record-abstractions (record min-tasks cap ledger seen)
  "Do not count a shared application twice when syntax differs. Allow a
provisional speedup on observed tasks to nominate an entry for validation."
  (let* ((instances (accepted-instances record))
         (proposals (abstract-instances instances ledger :min-tasks min-tasks :cap cap))
         (claimed nil))
    (loop for a in proposals for e = (abstraction-entry a)
          for sites = (remove-if (lambda (s) (member (car s) claimed)) (abstraction-sites a))
          for net = (- (abstraction-gain a)
                       (loop for s in (abstraction-sites a) unless (member s sites) sum (second s)))
          when (and (>= (length sites) min-tasks) (not (gethash (entry-program e) seen))
                    (or (plusp net) (reduces-support-work-p e sites instances ledger)))
            do (setf (gethash (entry-program e) seen) t
                     (entry-work e) (mapcar #'car sites)
                     claimed (append (entry-work e) claimed))
            and collect e)))


(defun ground-arguments (ledger)
  "Small closed terms generated under today's grammar and price schedule."
  (let ((bank (make-bank (make-space 1) *grammar*)))
    (dolist (spec *constants*)
      (dolist (c (cdr spec)) (add-constant bank (constant-entry-value c) (car spec))))
    (enumerate bank 3 ledger 10000)
    (loop for c across (bank-all bank) when (values-only-p (cls-col c)) collect (cls-term c))))

(defun match-abstract-instance (pattern instance candidates ledger)
  "A second spelling of a root may match after specialization. Check the
whole application, without citing any equality outside this finite space."
  (let ((tk (instance-task instance)))
    (when (equal (term-type pattern) (task-returns tk))
      (let* ((args (append (task-params tk) candidates))
             (bindings (injective-place-bindings (term-variables pattern) args 32)))
        (loop for b in bindings for tm = (substitute-free pattern b)
              when (and (subsetp (task-params tk) (term-variables tm))
                        (matches-instance-p tm instance ledger))
                return tm)))))

(defun augment-au-support (pattern ids instances cache ledger minimum)
  ;; This is an instance-space join. Use the cheapest syntactic hits
  ;; first. On a new match also try to refute the specialization against
  ;; fresh inputs of the accepted program. No hidden tests enter here.
  (let ((ground (or (gethash :ground cache) (setf (gethash :ground cache) (ground-arguments ledger)))))
    (loop for i in instances for tk = (instance-task i) for id = (task-name tk)
          until (>= (length ids) minimum)
          unless (member id ids) do
            (let ((tm (match-abstract-instance pattern i ground ledger)))
              (when (and tm (let* ((*verification-ledger* ledger) (envs (task-probe-rows tk 16)))
                              (and (= (length envs) 16)
                                   (every (lambda (env)
                                            (cell= (run-term tm env) (run-term (instance-program i) env)))
                                          envs))))
                (push id ids))))
    ids))


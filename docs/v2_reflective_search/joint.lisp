(in-package #:lisploop2)

;;; A fixed-width dictionary charges *every* name use for crossing a
;;; boundary. The offers refer only to older names.
;;; The search below is conditional on the calls checked by extraction.
(defstruct lot offer sites intercept slope mask profit)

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
  (let* ((*names-in-scope* scope) (ids (mapcar (lambda (i) (task-name (instance-task i))) instances))
         (result nil))
    (assert (= (length ids) (length (remove-duplicates ids))))
    (loop for a in offers for slope in slopes for mask = 0 for sites = nil do
      (dolist (site (abstraction-sites a))
        (let* ((p (position (first site) ids))
               (use (site-at-width (abstraction-entry a) site (nth p instances) ledger)))
          ;; Reserve the checked group even if a wider dictionary
          ;; makes some of its replacements unprofitable.
          (assert (not (logbitp p mask)))
          (setf mask (logior mask (ash 1 p)))
          (when use (push use sites))))
      (let* ((cost (abstraction-definition a)) (profit (- (reduce #'+ sites :key #'second) cost)))
        (when (plusp profit)
          (push (make-lot :offer a :mask mask :intercept cost :slope slope :profit profit
                          :sites (nreverse sites)) result))))
    ;; Two independent definitions can exchange positions. Earlier
    ;; widths never cost more. Put the steeper one first.
    (stable-sort (nreverse result) #'> :key #'lot-slope)))

(defun lot-surcharge (item n depth)
  (* (lot-slope item) (- (index-width (+ n depth)) (index-width n))))

(defun pack-lots (items n width tax ledger)
  ;; Fixed final name width makes the usage charges additive for
  ;; disjoint supports. The tax is charged only once. The upper bound
  ;; ignores every overlap and every future definition surcharge.
  ;; A nonpositive addition need never be kept. Removing it leaves
  ;; disjoint groups disjoint and shortens or preserves every code.
  (let ((best 0) (winner nil))
    (labels ((visit (todo picked depth used saved bound)
               (charge ledger :dictionary)
               (when (and (> saved best) (= width (index-width (+ n depth))))
                 (setf best saved winner (reverse picked)))
               (when (and todo (> (+ saved bound) best) (< (+ n depth) (ash 1 width)))
                 (let* ((lot (first todo)) (tail (- bound (lot-profit lot)))
                        (gain (- (lot-profit lot) (lot-surcharge lot n depth))))
                   (when (and (plusp gain) (not (logtest used (lot-mask lot))))
                     (visit (rest todo) (cons lot picked) (1+ depth)
                            (logior used (lot-mask lot)) (+ saved gain) tail))
                   (visit (rest todo) picked depth used saved tail)))))
      (visit items nil 0 0 (- tax) (reduce #'+ items :key #'lot-profit)))
    (values winner best)))

(defun joint-code (offers instances ledger)
  "Disjoint subsets of checked sites. Return charged definitions, saving
over the initial corpus, and alternatives at the winning width."
  (let* ((scope (scope-names)) (n (length scope)) (original (corpus-bits instances scope))
         (wider (padded-names scope (1+ (ash 1 (index-width n)))))
         (slopes (loop for a in offers collect (offer-slope a wider ledger)))
         (winner nil) (saved 0) (priced nil))
    (loop for k from 1 to (length offers) for width = (index-width (+ n k))
          unless (and (> k 1) (= width (index-width (+ n k -1)))) do
      (let* ((labels (padded-names scope (+ n k)))
             (tax (- (corpus-bits instances labels) original))
             (items (priced-lots offers slopes instances labels ledger)))
        (charge ledger :dictionary (1+ (length instances)))
        (multiple-value-bind (selected gain) (pack-lots items n width tax ledger)
          (when (> gain saved) (setf saved gain winner selected priced items)))))
    (values winner saved priced)))

(defun typed-lots (chosen saved priced ledger &key wider)
  "Offer the selected definitions in code order. For an alternative
charge the whole dictionary as if it replaced one definition in place.
Return extra storage in the original namespace, separate from savings."
  (let ((n (length (scope-names))) (options nil) (extra 0))
    (loop for primary in chosen for k from 0 do
      (let ((owner nil))
        (labels ((net (item) (- (lot-profit item) (lot-surcharge item n k)))
                 (consider (item)
                   (charge ledger :inference)
                   (let* ((gain (+ saved (- (net item) (net primary))))
                          (e (abstraction-entry (lot-offer item)))
                          (scheme (when (and (plusp gain) (plusp (net item))) (infer-scheme e ledger))))
                     (when (and scheme (or (not owner) (extends-group-p owner scheme options ledger)))
                       (let ((choice (make-spelling :source (entry-name e) :scheme scheme :group k
                                                   :gain gain :bits (+ (lot-intercept item) (lot-surcharge item n k))
                                                   :support (mapcar #'first (lot-sites item)))))
                         (push choice options)
                         (if owner (incf extra (lot-intercept item)) (setf owner choice)))))))
          (consider primary)
          (when (and owner wider)
            (dolist (item (stable-sort (remove-if-not (lambda (x) (and (not (eq x primary))
                                                                        (= (lot-mask x) (lot-mask primary))))
                                                      (copy-list priced))
                                       #'> :key #'net))
              (consider item))))))
    (values (nreverse options) extra)))

(defun joint-options (shop ids ledger wider)
  (let* ((instances (archive-instances shop ids))
         (*library* (archive-scope (workshop-state shop) instances)))
    (dolist (i instances)
      (assert (matches-instance-p (instance-program i) i ledger)))
    (multiple-value-bind (chosen saved priced)
        (joint-code (abstract-instances instances ledger) instances ledger)
      (typed-lots chosen saved priced ledger :wider wider))))

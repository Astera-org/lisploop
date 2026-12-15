(in-package #:lisploop2)

;;; Position sets. A pointwise answer can depend on observations
;;; elsewhere on the same section of an array. Discover a set by
;;; holding all coordinates but one fixed, then tabulate an ordinary
;;; function of its statistics. No new operations are installed.

(defstruct decision positive negative left right)

(defun disjoint-arms (a b wanted origins ledger)
  "Which observations distinguish two proposed values? Both arms
must be necessary in at least two independent examples in this route."
  (let* ((n (length wanted)) (yes (make-array n :element-type 'bit :initial-element 0))
         (no (copy-seq yes)) (left nil) (right nil) (more-left nil) (more-right nil))
    (charge ledger :arms (* 2 n))
    (loop for x across (cdr a) for y across (cdr b) for v across wanted
          for row across origins for i from 0 do
      (cond ((not (cell= v y))
             (unless (cell= v x) (return-from disjoint-arms nil))
             (setf (sbit yes i) 1)
             (cond ((null left) (setf left row)) ((/= row left) (setf more-left t))))
            ((not (cell= v x))
             (setf (sbit no i) 1)
             (cond ((null right) (setf right row)) ((/= row right) (setf more-right t))))))
    (when (and more-left more-right)
      (make-decision :positive yes :negative no :left (car a) :right (car b)))))

(defun decision-arms (readings wanted origins ledger)
  ;; If the second arm is constant, its value is forced by the
  ;; first disagreement. For two constants use the first target.
  (let ((n (length wanted)) (options nil))
    (flet ((literal (v)
             (charge ledger :arms n)
             (cons (const v :int) (make-array n :initial-element v)))
           (try (x y)
             (let ((req (disjoint-arms x y wanted origins ledger)))
               (when req (push req options)))))
      (when (plusp n)
        (loop for (a . more) on (append readings (list (literal (svref wanted 0)))) do
          (dolist (b more) (try a b))
          (charge ledger :arms n)
          (let ((i (mismatch (cdr a) wanted :test #'cell=)))
            (when i (try a (literal (svref wanted i)))))))
      (nreverse (remove-duplicates options :key (lambda (q) (list (decision-left q) (decision-right q)))
                                   :test #'equal)))))

(defun section-bits (cells start stride length value ledger)
  (let ((bits 0))
    (charge ledger :sites (* length (1+ (ceiling length 64))))
    (loop for i below length for r from start by stride when (= value (svref cells r))
          do (setf bits (logior bits (ash 1 i))))
    bits))

(defun section-columns (cells pos sizes steps query ledger)
  "A section has one flat start and stride. In this fixed axis
the start identifies the section uniquely. Compute its inverse
image once per query value. The table never leaves this frame."
  (let ((seen (make-hash-table :test 'equal)))
    (charge ledger :sites (* 2 (length pos)))
    (map 'simple-vector
         (lambda (r i n stride val)
           (let ((key (cons (- r (* i stride)) val)))
             (or (gethash key seen)
                 (setf (gethash key seen) (section-bits cells (car key) stride n val ledger)))))
         (iota-vector (length pos)) pos sizes steps query)))

(defun section-measures (bits pos sizes invert ledger)
  (let* ((n (length bits)) (count (make-array n)) (low (make-array n)) (high (make-array n))
         (before (make-array n)) (after (make-array n)))
    (charge ledger :sites (* 5 n))
    (loop for mask across bits for i across pos for len across sizes for r from 0
          do (charge ledger :sites (* (if invert 7 5) (ceiling len 64)))
             (let* ((set (if invert (logxor mask (1- (ash 1 len))) mask))
                    (size (logcount set)) (rank (logcount (logand set (1- (ash 1 i))))))
               (setf (svref count r) size (svref before r) rank
                     (svref after r) (- size rank (if (logbitp i set) 1 0))
                     (svref high r) (1- (integer-length set))
                     (svref low r) (if (zerop set) len (1- (integer-length (logand set (- set))))))))
    (list count low high before after)))

(defun section-terms (read bound current j key invert depth)
  ;; The empty set has endpoints N and -1. Each expression is
  ;; independently executable, including its cost on unseen shapes.
  (let* ((same (app '= read key)) (test (if invert (app '= same (false)) same))
         (all (app 'where bound (lam (list j) test))))
    (list (app 'length all)
          (when (member 'try *grammar*) (app 'try (app 'at all (const 0 :int)) bound))
          (when (member 'fold *grammar*)
            (let ((a (bound-var depth :int)) (b (bound-var (1+ depth) :int)))
              (app 'fold (const -1 :int) (lam (list a b) b) all)))
          (app 'length (app 'where current (lam (list j) test)))
          (when (member '< *grammar*)
            (let ((later (app 'if (app '< current j) test (false))))
              (app 'length (app 'where bound (lam (list j) later))))))))

(defun section-readings (xs inputs vars coords home cells queries ledger)
  (let ((steps (make-array (length cells) :initial-element 1)) (out nil)
        (j (bound-var (length vars) :int)))
    (loop for d downfrom (1- (length vars)) to 0
          for pos = (nth d coords) for v = (nth d vars)
          for (bound . lengths) = (nth d inputs) for sizes = (reindex home lengths)
          for term = (reduce (lambda (a i) (app 'at a i)) (substitute j v vars) :initial-value xs)
          do (charge ledger :sites (* 3 (length cells)))
             (push (cons v pos) out)
             (push (cons bound sizes) out)
             (dolist (q queries)
               (let ((bits (section-columns cells pos sizes steps (cdr q) ledger)))
                 (dolist (invert '(nil t))
                   (loop for tm in (section-terms term bound v j (car q) invert (1+ (length vars)))
                         for col in (section-measures bits pos sizes invert ledger)
                         when tm do (push (cons tm col) out)))))
             (map-into steps #'* steps sizes))
    (nreverse out)))

(defun minimal-readings (readings ledger)
  "Drop strictly more expensive spellings on these rows. Ties stay
separate for rival review. This table is local to one invocation."
  (let ((seen (make-hash-table :test 'equalp)) (out nil))
    (charge ledger :sites (* (length readings) (integer-length (length readings))))
    (loop for leaf in (stable-sort (copy-list readings) #'< :key (lambda (x) (term-size (car x))))
          for col = (cdr leaf) for size = (term-size (car leaf)) do
      (charge ledger :sites (length col))
      (let ((old (gethash col seen)))
        (unless (and old (< old size))
          (setf (gethash col seen) size)
          (push leaf out))))
    (nreverse out)))

(defun site-literals (cells wanted home ledger)
  ;; A query label must occur in every example. Use first-observed
  ;; order, with 0 and 1 only through the caller's ordinary constants.
  (let ((present (make-hash-table)) (seen (make-hash-table)) (out nil) (n 0))
    (flet ((note (v)
             (unless (gethash v seen)
               (setf (gethash v seen) t)
               (push v out))))
      (charge ledger :sites (* 3 (length cells)))
      (loop for v across cells for r across home do
        (note v)
        (when (= r (gethash v present 0)) (incf (gethash v present 0)))
        (setf n (max n (1+ r))))
      (map nil #'note wanted)
      (dolist (entry (cdr (assoc :int *constants*))) (note (constant-entry-value entry)))
      (let ((literals nil) (queries nil))
        (dolist (v (nreverse out))
          (charge ledger :sites (length cells))
          (push (cons (const v :int) (make-array (length cells) :initial-element v)) literals)
          (when (= n (gethash v present 0)) (push (car literals) queries)))
        (values (nreverse literals) (nreverse queries))))))

;;; The order type of two integer columns is one of three outcomes.
;;; If the SAME outcome occurs on forced rows of opposite signs,
;;; neither equality, inequality nor a reversal can separate them.
;;; Check a witness for all these comparisons before building a term.
(defun comparison-outcome (x y i)
  (let ((a (svref x i)) (b (svref y i)))
    (cond ((= a b) 1) ((< a b) 2) (t 4))))

(defun compare-on-forced (x y yes no ledger)
  (let ((a 0) (b 0))
    (dotimes (i (max (length yes) (length no)) (values a b))
      (when (< i (length yes))
        (charge ledger :order)
        (setf a (logior a (comparison-outcome x y (svref yes i)))))
      (when (< i (length no))
        (charge ledger :order)
        (setf b (logior b (comparison-outcome x y (svref no i)))))
      (when (logtest a b) (return nil)))))

(defun comparison-guard (x y state)
  (case state
    (1 (when (member '= *grammar*) (app '= x y)))
    (2 (when (member '< *grammar*) (app '< x y)))
    (4 (when (member '< *grammar*) (app '< y x)))))

(defun simple-decisions (pool requests ledger)
  ;; POOL is ordered by expanded size. A hit bounds all later operands.
  (let ((answers nil) (best most-positive-fixnum)
        (price (+ (price 'if) (min (price '=) (price '<)))))
    (dolist (req requests)
      (let* ((a (decision-left req)) (b (decision-right req))
             (lower (+ price (term-size a) (term-size b)))
             (yes (active-rows (decision-positive req))) (no (active-rows (decision-negative req))))
        (charge ledger :order (* 2 (length (decision-positive req))))
        (flet ((emit (x y state left right)
                 (let ((guard (comparison-guard x y state)))
                   (when guard
                     (charge ledger :order 2)
                     (let* ((tm (app 'if guard left right)) (cost (term-size tm)))
                       (when (< cost best) (setf answers nil best cost))
                       (when (= cost best) (push tm answers)))))))
          (loop for ((x . xs) . more) on pool for part = (+ lower (term-size x))
                while (<= (+ part (term-size x)) best) do
            (loop for (y . ys) in more while (<= (+ part (term-size y)) best)
                  do (charge ledger :order)
                     (unless (and (eq (term-kind x) :const) (eq (term-kind y) :const))
                       (multiple-value-bind (p q) (compare-on-forced xs ys yes no ledger)
                         (when p
                           (emit x y p a b)
                           (emit x y q b a)))))))))
    (nreverse answers)))

(defun order-support (x y where ledger)
  (let ((mask 0))
    (loop for i across where do
      (charge ledger :order)
      (setf mask (logior mask (comparison-outcome x y i)))
      (when (= 7 mask) (return)))
    mask))

(defun oriented-comparisons (x y all none ledger admit)
  ;; A literal of a conjunction must be constant on the positives.
  ;; Record just one positive row and its projection to the negatives.
  ;; If the negatives also see a constant, the literal either admits
  ;; everything or was already considered by SIMPLE-DECISIONS.
  (let ((support (order-support (cdr x) (cdr y) all ledger)))
    (unless (= 7 support)
      (let* ((n (length none))
             (bits (make-array (1+ n) :element-type 'bit :initial-element 0))
             (masks (vector nil bits (copy-seq bits) nil (copy-seq bits))))
        (charge ledger :order (+ n (* 3 (ceiling (1+ n) 64))))
        (loop for i across none for p from 1
              for state = (comparison-outcome (cdr x) (cdr y) i)
              do (setf (sbit (svref masks state) p) 1))
        (dolist (state '(1 2 4))
          (when (or (= support state) (not (logtest support state)))
            (let* ((guard (comparison-guard (car x) (car y) state))
                   (side (svref masks state)))
              (charge ledger :order (+ 1 (* 2 (ceiling (1+ n) 64))))
              (when (and guard (position 0 side :start 1) (position 1 side :start 1))
                (when (= support state) (setf (sbit side 0) 1))
                (funcall admit guard side)))))))))

(defun point-comparator-p (x)
  (let ((term (car x)))
    (or (member (term-kind term) '(:var :const))
        (member (op-name (term-head term)) '(at))
        (and (eq 'length (op-name (term-head term)))
             (not (member 'where (term-operators term)))))))

(defun decision-gates (pool positive negative project ledger)
  (let ((yes (active-rows positive)) (no (active-rows negative)) names sides)
    (charge ledger :order (* 2 (length positive)))
    (flet ((keep (term mask)
             (charge ledger :order (1+ (ceiling (length mask) 64)))
             (push term names)
             (push mask sides)
             (push (bit-not mask) sides)))
      ;; Inspect each syntax tree once, including nested index terms.
      (loop for (x . others) on pool
            for (plain . flags) on (mapcar #'point-comparator-p pool) do
        (loop for y in others for simple in flags do
          (charge ledger :order)
          ;; In this second level each atom tests a reading against
          ;; a coordinate, a length, the input value or a literal.
          (when (and (or plain simple)
                     (not (and (eq (term-kind (car x)) :const) (eq (term-kind (car y)) :const))))
            (oriented-comparisons x y yes no ledger #'keep)))))
    (let ((pos (make-array (1+ (length no)) :element-type 'bit :initial-element 0)))
      (setf (sbit pos 0) 1)
      (values (make-gate-set :terms (coerce (nreverse names) 'simple-vector)
                             :sides (coerce (nreverse sides) 'simple-vector) :project project)
              pos (bit-not pos)))))

(defun decision-bodies (pool requests mode ledger)
  (let ((single (simple-decisions pool requests ledger)) (answers nil) (size most-positive-fixnum))
    (when (or single (eq mode :position-single)) (return-from decision-bodies single))
    (flet ((attempt (yes no a b)
             (multiple-value-bind (gates pos neg)
                 (decision-gates pool yes no (not (eq mode :position-direct)) ledger)
               (map-gate-covers
                gates pos neg ledger
                (lambda (i j)
                  (charge ledger :sites 5)
                  (let* ((term (gate-conditional gates i j a b)) (cost (term-size term)))
                    (when (< cost size) (setf answers nil size cost))
                    (when (= cost size) (push term answers))))))))
      (dolist (q requests)
        (attempt (decision-positive q) (decision-negative q) (decision-left q) (decision-right q))
        (attempt (decision-negative q) (decision-positive q) (decision-right q) (decision-left q))))
    (nreverse answers)))

(defun propose-positions (p vars inputs bodies ledger)
  (let* ((extents (mapcar #'car inputs))
         (terms (loop for b in bodies do (charge ledger :sites (* 3 (length vars)))
                      collect (tabulate-indices extents vars b)))
         (first (car terms)) (alts (search-alternates *search*))
         (*names-in-scope* (scope-names)))
    (when (and first (satisfies-p p first))
      (when (and alts (cdr terms))
        (setf (gethash first alts) (union (cdr terms) (gethash first alts))))
      (offer p first :strict t :place (ash 1 (ceiling (name-bits p first)))))))

(defun position-answer (p leaf inputs vars coords home wanted mode ledger)
  (let* ((xs (car leaf)) (n (length home)) (cells (reindex home (cdr leaf))))
    (charge ledger :sites (* (1+ (length inputs)) n))
    (dolist (pos coords) (setf cells (element-column cells pos)))
    (let* ((tm (reduce (lambda (v i) (app 'at v i)) vars :initial-value xs))
           (current (cons tm cells))
           (requests (decision-arms (list current) wanted home ledger)))
      (when requests
        (multiple-value-bind (literals keys) (site-literals cells wanted home ledger)
          (let* ((features (section-readings xs inputs vars coords home cells (cons current keys) ledger))
                 (pool (minimal-readings (append (cons current literals) features) ledger))
                 (bodies (decision-bodies pool requests mode ledger)))
            (propose-positions p vars inputs bodies ledger)))))))

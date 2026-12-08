;;; The wake-up store: experiment 2 of docs/multistep_reach.md, section 7.
;;;
;;; The rounds of ida_bench.lisp make the search again for each bound R on the size of the
;;; answer. Here the search is made once. A bank that serves a problem with a wanted column keeps
;;; a bound: the level that is being compared with that column. A class of size s whose labels
;;; are H away from the wanted labels (reach.lisp) is asleep while s + H exceeds the bound. A
;;; class asleep is stored, so a term that denotes its column still falls into it, and the
;;; problems of the bank have seen it; but it is in no index, so no candidate is built on it and
;;; none that takes it is compared. When the bound rises, the classes it now admits are woken,
;;; and the levels already stored are caught up: every candidate of those levels that takes a
;;; class woken now, and no class still asleep, is evaluated and stored. What is stored once the
;;; catch-up is over is what the round R of the restarted search stores.
;;;
;;; The kernel compares the candidates of a level with the wanted column before it stores the
;;; level, and before that the candidates of the level after it that take nothing from it. A
;;; catch-up keeps that order for what it wakes (*WAKE-COMPARE*): for each stored level it compares
;;; the candidates of the level above that take a class new in the catch-up and nothing from the
;;; level, stores the level's own, and compares those of the level above that do take from it.
;;; The comparisons are with the wanted column of every problem that has compared that level
;;; already, so the last of them are of the level that is not yet stored. Under a bound that is
;;; never too large no such candidate can fit. The bound of reach.lisp is drawn from probes and
;;; is at times too large: the class that the answer takes is then woken a level late, and
;;; without these comparisons the answer is met only when its whole level is stored.
;;;
;;; Nothing in the kernel is edited. Four of its functions are wrapped:
;;;   NEW-SHARED-BANK      a bank made for a problem with a wanted column gets a wake-up state
;;;   ENUMERATE            before a level is begun the bound is raised to the level after it
;;;   NEXT-CANDIDATE       a comparison of a level above the bound raises the bound to it first
;;;   MAKE-ROUTES          each route's step says where its budget ends, and can be ended
;;;
;;; The work of a catch-up is charged as the kernel charges it, enumeration and comparison,
;;; candidate by candidate, within the budget of the step in hand, and can be stopped and gone on
;;; with. A catch-up that a comparison set off and that the step's budget cuts short, or in which
;;; a problem takes a term, ends the step there: the comparison goes on from the same candidate
;;; in the next step, as one that its own budget cut short does. Label reads are charged to the
;;; ledger as :LABEL, one for each row and word of each class judged, so the cells of a search
;;; hold them.
;;;
;;; What is set by hand: nothing beyond what the bound of reach.lisp has. A class that a smaller
;;; term reaches later than a larger one did is given the smaller term and its size (WAKE-SHRINK).

(in-package #:lisploop2)

(defvar *wake-absn* nil "The abstraction whose bound puts classes to sleep. Nil: no bank is given a wake-up state.")
(defvar *wakes* (make-hash-table :test 'eq :weakness :key) "bank -> its wake-up state")
(defvar *step-end* nil "The ledger total at which the route step in hand must stop, or nil.")
(defvar *wake-audit* nil "When true, the store is checked against its definition after every catch-up and level.")
(defvar *wake-compare* t
  "When true, a catch-up compares what it woke before it stores it, level by level.")
(defvar *plain-next-candidate* nil)
(defvar *last-bank* nil "The bank last looked up in *WAKES*, and what was found for it.")
(defvar *last-wk* nil)
(defvar *plain-enumerate* nil)

;;; counts for the task in hand: label reads, classes judged, put to sleep, woken, candidates of
;;; catch-ups, their cells, classes given a smaller term (and of those the ones that were awake),
;;; steps ended by a catch-up, bounds raised with a level half enumerated, banks whose filter was switched
;;; off, what the audit missed, comparisons of catch-ups, and the terms these gave that were taken
(defvar *wake-counts* (make-array 14 :initial-element 0))
(defmacro wake-count (name)
  `(aref *wake-counts* ,(position name '(:reads :judged :slept :woken :caught :caught-cells :shrunk
                                           :shrunk-awake :pauses :mid-level :off :audit-missing
                                           :compared :taken))))
(defvar *banks-made* '() "Every bank made in the task in hand.")
(defun reset-wake-counts () (fill *wake-counts* 0) (setf *banks-made* '()))

(defun bank-shares ()
  "The cells of enumeration in the banks of the task in hand, as a list: in banks with a wake-up
state in force, in banks whose state was switched off, in banks that never had one; and how many
banks of each."
  (let ((cells (list 0 0 0)) (banks (list 0 0 0)))
    (dolist (bank *banks-made* (append cells banks))
      (let* ((wk (gethash bank *wakes*)) (k (cond ((null wk) 2) ((wk-off wk) 1) (t 0))))
        (incf (nth k cells) (bank-cells bank))
        (incf (nth k banks))))))

(defstruct (wake-aim (:conc-name wa-))
  problem goal graph table wanted
  (seen 0))            ; the highest level that the problem's route has begun to compare

(defstruct wk
  bank shared absn n buffer
  (aims '())           ; one for each problem of the bank that has a wanted column
  (known '())          ; the problems of the bank that have been looked at
  off                  ; true once some problem of the bank has no wanted column: no class sleeps
  (bound 1d0 :type double-float)   ; a class is awake when its size and its H do not exceed this
  (h (make-array 256 :initial-element nil))        ; class id -> H, the least over the aims
  (labels (make-array 256 :initial-element nil))   ; class id -> its labels, a list of (feature . labels)
  (asleep (make-hash-table :test 'eq))             ; the classes asleep
  (queue '())          ; the same classes, and some woken since: gone through when the bound rises
  catch)               ; the catch-up in hand

(defstruct (catch-up (:conc-name cu-))
  top                  ; the highest level to bring up to date
  level                ; the stored level in hand
  (stages '()) stage   ; what is left to do for it, and what is being done: CATCH-UP-STAGES
  (ops '()) op (splits '()) cursor
  marks                ; vector of an index -> how many of its classes were awake before this catch-up
  staged (debt 0)      ; a candidate evaluated and not yet paid for: (op args hash any level)
  pending)             ; a candidate not yet compared: (op args level)

(defun wake-ledger () (search-ledger *search*))

(defun grow (vector id)
  (if (< id (length vector)) vector (replace (make-array (* 2 (1+ id)) :initial-element nil) vector)))

(defun index-vector (bank type size)
  "The index of BANK for TYPE and SIZE, made if it is absent; SIZE becomes a level of the bank."
  (let* ((size (float size 1d0)) (key (cons type size)))
    (unless (member size (bank-levels bank))
      (setf (bank-levels bank) (sort (cons size (copy-list (bank-levels bank))) #'<)
            (bank-next bank) nil))
    (or (gethash key (bank-by bank))
        (setf (gethash key (bank-by bank)) (make-array 16 :adjustable t :fill-pointer 0)))))

;;; --- the bound of a class ---

(defun wake-aim-for (wk p)
  "The aim of WK's bank at the wanted column of P: the label graph of the bank's operators toward
P's type, and for each row the bounds of every label toward the label wanted there."
  (let* ((bank (wk-bank wk)) (absn (wk-absn wk)) (goal (problem-type p)) (sizes '()))
    (loop for c across (bank-all bank)
          do (let ((entry (assoc (cls-type c) sizes :test #'equal)) (size (round (cls-size c))))
               (cond ((null entry) (push (cons (cls-type c) size) sizes))
                     ((< size (cdr entry)) (setf (cdr entry) size)))))
    ;; a type that has no class yet is counted at one node: no more than it will cost
    (dolist (type (list (seq-of :int) :int :bool))
      (unless (assoc type sizes :test #'equal) (push (cons type 1) sizes)))
    (let* ((smallest (sort sizes #'string< :key (lambda (e) (format nil "~s" (car e)))))
           (graph (ops-graph absn (fix-operators bank) smallest goal t))
           (wanted (loop for f in (feats-of absn goal)
                         collect (cons f (funcall (feat-fn f) (problem-target p))))))
      (make-wake-aim :problem p :goal goal :graph graph :wanted wanted
                :table (reach-table graph wanted (wk-n wk))))))

(defun wake-bound (aim labelled type n)
  "The bound H of a class of TYPE with the labels LABELLED toward AIM."
  (let ((graph (wa-graph aim)) (table (wa-table aim)) (h 0))
    (unless (and (equal type (wa-goal aim)) (same-labels-p labelled (wa-wanted aim) n))
      (loop for (f . labels) in labelled
            do (let ((from (offset graph type f)))
                 (when from
                   (dotimes (r n)
                     (let ((label (aref labels r)))
                       (when (< label (feat-size f))
                         (let ((d (aref (the (simple-array (unsigned-byte 8) (*)) (svref table r))
                                        (+ from label))))
                           (when (> d h) (setf h d))))))))))
    h))

(defun charge-reads (wk type)
  (let ((reads (* (wk-n wk) (reduce #'+ (feats-of (wk-absn wk) type) :key #'feat-reads))))
    (incf (wake-count :reads) reads)
    (charge (wake-ledger) :label reads)))

(defun class-h (wk c) (or (svref (wk-h wk) (cls-id c)) 0))

(defun awake-p (wk c) (not (gethash c (wk-asleep wk))))

(defun put-to-sleep (wk c)
  "Take C, which NEW-CLASS has just put last in its index, out of it."
  (let ((vector (gethash (cons (cls-type c) (cls-size c)) (bank-by (wk-bank wk)))))
    (assert (eq c (aref vector (1- (length vector)))))
    (decf (fill-pointer vector))
    (setf (gethash c (wk-asleep wk)) t)
    (push c (wk-queue wk))
    (incf (wake-count :slept))))

(defun wake-judge (wk c)
  "Label the new class C and work out its bound. Put it to sleep when the bound in force excludes it."
  (unless (wk-off wk)
    (let* ((type (cls-type c)) (id (cls-id c))
           (labelled (loop for f in (feats-of (wk-absn wk) type)
                           collect (cons f (funcall (feat-fn f) (cls-col c)))))
           (h (loop for aim in (wk-aims wk) minimize (wake-bound aim labelled type (wk-n wk)))))
      (incf (wake-count :judged))
      (charge-reads wk type)
      (setf (wk-h wk) (grow (wk-h wk) id) (wk-labels wk) (grow (wk-labels wk) id))
      (setf (svref (wk-h wk) id) h (svref (wk-labels wk) id) labelled)
      (when (> (+ (cls-size c) h) (wk-bound wk)) (put-to-sleep wk c)))))

;;; --- waking, and the catch-up ---

(defun wake-pass (wk)
  "Wake every class that the bound in force admits. When any was woken, begin a catch-up of the
levels already stored. Returns true when one was begun."
  (assert (null (wk-catch wk)))
  (let* ((bank (wk-bank wk)) (marks (make-hash-table :test 'eq)) (woken 0) (bound (wk-bound wk)))
    (maphash (lambda (key vector) (declare (ignore key)) (setf (gethash vector marks) (length vector)))
             (bank-by bank))
    (setf (wk-queue wk)
          (delete-if (lambda (c)
                       (cond ((awake-p wk c) t)   ; woken since it was put here
                             ((<= (+ (cls-size c) (class-h wk c)) bound)
                              (remhash c (wk-asleep wk))
                              (vector-push-extend c (index-vector bank (cls-type c) (cls-size c)))
                              (incf woken)
                              t)))
                     (wk-queue wk)))
    (incf (wake-count :woken) woken)
    (when (plusp woken)
      (when (bank-cursor bank) (incf (wake-count :mid-level)))
      (setf (bank-next bank) nil
            (wk-catch wk) (make-catch-up :top (bank-done bank) :marks marks))
      t)))

(defun wake-raise (wk bound)
  "Raise the bound of WK to BOUND. Returns true when a catch-up was begun."
  (when (> bound (wk-bound wk))
    (setf (wk-bound wk) (float bound 1d0))
    (wake-pass wk)))

(defun wake-notice (wk)
  "Take account of the problems that have come to share the bank since the last look. One with a
wanted column is one more aim, and a class is as far as its nearest aim. One without switches the
filter off: it may want any class. Returns true when a catch-up was begun."
  (let ((problems (shared-problems (wk-shared wk))))
    (unless (or (wk-off wk) (eq problems (wk-known wk)))
      (let ((new (remove-if (lambda (p) (member p (wk-known wk))) problems)) (bank (wk-bank wk)))
        (setf (wk-known wk) problems)
        (dolist (p new)
          (cond ((find p (wk-aims wk) :key #'wa-problem))
                ((null (problem-target p))
                 (setf (wk-off wk) t)
                 (incf (wake-count :off))
                 (fill (wk-h wk) 0))
                (t (let ((aim (wake-aim-for wk p)))
                     (push aim (wk-aims wk))
                     (loop for c across (bank-all bank)
                           do (let ((labelled (svref (wk-labels wk) (cls-id c))))
                                (when labelled
                                  (charge-reads wk (cls-type c))
                                  (setf (svref (wk-h wk) (cls-id c))
                                        (min (class-h wk c)
                                             (wake-bound aim labelled (cls-type c) (wk-n wk)))))))))))
        (and (wk-queue wk) (null (wk-catch wk)) (wake-pass wk))))))

(defun delta-blocks (vectors marks)
  "The candidates over VECTORS that take a class new in this catch-up, as blocks for a cursor
(WINDOW-BLOCKS of store.lisp): sorted by the first argument that is new, the arguments before it
old and those after it any."
  (let* ((k (length vectors))
         (olds (map 'simple-vector (lambda (v) (min (length v) (gethash v marks 0))) vectors)))
    (loop for pivot below k
          when (and (< (svref olds pivot) (length (svref vectors pivot)))
                    (loop for q below pivot always (plusp (svref olds q))))
            collect (let ((starts (make-array k :initial-element 0))
                          (limits (map 'simple-vector #'length vectors)))
                      (loop for q below pivot do (setf (svref limits q) (svref olds q)))
                      (setf (svref starts pivot) (svref olds pivot))
                      (list vectors starts limits)))))

(defun catch-up-stages (wk level)
  "What a catch-up does for LEVEL, which is stored, in the order in which the kernel goes through
a level: the level above it is compared without it, its own candidates are stored, and the level
above is compared with it. A comparison is for the problems that have compared that level."
  (let* ((bank (wk-bank wk))
         (above (and *wake-compare* (null (bank-cursor bank)) (level-above bank level)))
         (goals (and above (loop for aim in (wk-aims wk)
                                 when (>= (wa-seen aim) above) collect (wa-goal aim)))))
    (append (and goals (list (list :compare above :without level goals)))
            (list (list :store level))
            (and goals (list (list :compare above :with level goals))))))

(defun catch-up-next (wk cu)
  "The next candidate of the catch-up: an operator, its argument classes, its level, and :STORE
or :COMPARE. Nil when the catch-up is over."
  (let ((bank (wk-bank wk)))
    (loop
      (destructuring-bind (&optional kind level part below goals) (cu-stage cu)
        (cond ((cu-cursor cu)
               (multiple-value-bind (op args) (funcall *plain-next-candidate* bank (cu-cursor cu))
                 (cond ((null op) (setf (cu-cursor cu) nil))
                       ((and (eq kind :store) (bank-skip-candidate bank)
                             (funcall (bank-skip-candidate bank) op args))
                        (incf (bank-pruned bank)))
                       (t (return (values op args level kind))))))
              ((cu-splits cu)
               (let* ((split (pop (cu-splits cu))) (op (cu-op cu))
                      (vectors (map 'simple-vector (lambda (type size) (classes bank type size))
                                    (op-args op) split)))
                 (unless (or (some (lambda (v) (zerop (length v))) vectors)
                             (and part (not (eq (eq part :with) (and (member below split :test #'=) t)))))
                   (let ((blocks (delta-blocks vectors (cu-marks cu))))
                     (when blocks
                       (setf (cu-cursor cu) (make-cursor :size level :op op :blocks blocks)))))))
              ((cu-ops cu)
               (let ((op (pop (cu-ops cu))))
                 (cond ((and (eq kind :store) (bank-skip-op bank) (funcall (bank-skip-op bank) op level))
                        (incf (bank-skipped bank)))
                       ((or (eq kind :store) (member (op-res op) goals :test #'equal))
                        (setf (cu-op cu) op
                              (cu-splits cu) (level-splits (bank-levels bank)
                                                           (- level (price (op-name op)))
                                                           (op-arity op)))))))
              ((cu-stages cu)
               (setf (cu-stage cu) (pop (cu-stages cu))
                     (cu-ops cu) (copy-list (fix-operators bank))))
              (t (let ((next (if (cu-level cu)
                                 (least-cost-above bank (cu-level cu) (bank-levels bank))
                                 (first (bank-levels bank)))))
                   (when (or (null next) (> next (cu-top cu))) (return nil))
                   (setf (cu-level cu) (float next 1d0)
                         (cu-stages cu) (catch-up-stages wk next)))))))))

(defun wake-shrink (wk cu c level term)
  "The class C, stored at a larger size, has the smaller TERM at LEVEL: a term that needed a class
which was asleep when C was stored. C takes the term and the size. It is then new at LEVEL, so
what was built on it is built again at its new cost."
  (let* ((bank (wk-bank wk))
         (vector (gethash (cons (cls-type c) (cls-size c)) (bank-by bank)))
         (place (and vector (awake-p wk c) (position c vector))))
    (incf (wake-count :shrunk))
    (when place
      (incf (wake-count :shrunk-awake))
      (replace vector vector :start1 place :start2 (1+ place))
      (decf (fill-pointer vector))
      (let ((mark (gethash vector (cu-marks cu))))
        (when (and mark (< place mark)) (decf (gethash vector (cu-marks cu))))))
    (setf (cls-size c) (float level 1d0) (cls-term c) term)
    (cond ((<= (+ level (class-h wk c)) (wk-bound wk))
           (remhash c (wk-asleep wk))
           (vector-push-extend c (index-vector bank (cls-type c) level)))
          (t (assert (null place))))))   ; a class that was awake at a larger size is awake at a smaller

(defun wake-file (wk cu)
  "File the staged candidate of the catch-up, which is paid for. Returns what a hook returned."
  (destructuring-bind (op args hash any level) (cu-staged cu)
    (setf (cu-staged cu) nil)
    (let* ((bank (wk-bank wk)) (buffer (wk-buffer wk)) (alternates (search-alternates *search*)))
      (incf (bank-cells bank) (wk-n wk))
      (when (bank-on-evaluate bank) (funcall (bank-on-evaluate bank) op args buffer))
      (cond ((not any) (incf (bank-dropped bank)) nil)
            (t (let ((old (lookup bank buffer (op-res op) hash)))
                 (cond ((null old)
                        (let ((c (new-class bank (copy-seq buffer) hash (op-res op) level
                                            (app-op op (mapcar #'cls-term args)))))
                          (and (bank-on-new bank) (funcall (bank-on-new bank) c))))
                       ((< level (cls-size old))
                        (incf (bank-collisions bank))
                        (wake-shrink wk cu old level (app-op op (mapcar #'cls-term args)))
                        nil)
                       (t (incf (bank-collisions bank))
                          ;; as the bank's own hook does for a term of the class's own size
                          (when (and alternates (= level (cls-size old))
                                     (< (length (gethash (cls-term old) alternates)) *alternates-kept*))
                            (push (app-op op (mapcar #'cls-term args)) (gethash (cls-term old) alternates)))
                          nil))))))))

(defun wake-compare (wk op args level ledger)
  "Compare a candidate of LEVEL, which is not yet stored, with the wanted column of each problem
that has compared that level, as the kernel's comparison of a level does. Returns true when a
problem took the term."
  (let ((taken nil))
    (dolist (aim (wk-aims wk) taken)
      (let ((p (wa-problem aim)))
        (when (and (>= (wa-seen aim) level) (equal (op-res op) (wa-goal aim)) (active-p p))
          (count-try p)
          (incf (wake-count :compared))
          (multiple-value-bind (fits rows extra)
              (candidate-matches-p op args (problem-target p) (problem-n p))
            (charge ledger :compare (+ rows extra))
            (when (and fits (offer p (app-op op (mapcar #'cls-term args))))
              (incf (wake-count :taken))
              (setf taken t))))))))

(defun wake-catch-up (wk ledger limit)
  "Go on with the catch-up of WK until the ledger reaches LIMIT. Returns :DONE when it is over,
:CUTOFF when the limit came first, or the true value that a hook returned, or :TAKEN when a
problem took a term that was compared."
  (let* ((cu (wk-catch wk)) (bank (wk-bank wk)) (n (wk-n wk)))
    (loop
      (when (cu-staged cu)
        (let ((pay (min (cu-debt cu) (max 0 (- limit (ledger-total ledger))))))
          (charge ledger :enumerate pay)
          (incf (wake-count :caught-cells) pay)
          (decf (cu-debt cu) pay)
          (when (plusp (cu-debt cu)) (return :cutoff)))
        (let ((stop (wake-file wk cu)))
          (when stop (return stop))))
      (when (cu-pending cu)
        (when (>= (ledger-total ledger) limit) (return :cutoff))
        (destructuring-bind (op args level) (shiftf (cu-pending cu) nil)
          (when (wake-compare wk op args level ledger) (return :taken))))
      (multiple-value-bind (op args level kind) (catch-up-next wk cu)
        (cond ((null op)
               (setf (wk-catch wk) nil (bank-next bank) nil)
               (when *wake-audit* (wake-audit wk))
               (return :done))
              ((eq kind :compare) (setf (cu-pending cu) (list op args level)))
              (t (multiple-value-bind (hash any extra)
                     (apply-op-column op (mapcar #'cls-col args) (wk-buffer wk) n)
                   (incf (bank-candidates bank))
                   (incf (wake-count :caught))
                   (when (bank-costs bank)
                     (let ((entry (or (gethash op (bank-costs bank))
                                      (setf (gethash op (bank-costs bank)) (cons 0 0)))))
                       (incf (car entry) (+ n extra))
                       (incf (cdr entry) n)))
                   (setf (cu-staged cu) (list op args hash any level)
                         (cu-debt cu) (+ n extra)))))))))

;;; --- a check of the store against its definition ---

(defun wake-audit (wk)
  "Every candidate of a level already complete that takes awake classes only must denote a column
that the bank holds, at no more than the candidate's cost. Counts those that do not. Evaluates
every such candidate again, and charges nothing: for small tasks."
  (let* ((bank (wk-bank wk)) (n (wk-n wk)) (buffer (make-array n :initial-element nil)) (missing 0))
    (dolist (level (bank-levels bank))
      (when (and (> level 1) (<= level (bank-done bank))
                 (not (and (bank-cursor bank) (= level (cursor-size (bank-cursor bank))))))
        (let ((cursor (make-cursor :size level :ops (copy-list (fix-operators bank)))))
          (loop
            (multiple-value-bind (op args) (funcall *plain-next-candidate* bank cursor)
              (unless op (return))
              (multiple-value-bind (hash any) (apply-op-column op (mapcar #'cls-col args) buffer n)
                (when any
                  (let ((old (lookup bank buffer (op-res op) hash)))
                    (unless (and old (<= (cls-size old) level))
                      (incf missing))))))))))
    (incf (wake-count :audit-missing) missing)
    missing))

;;; --- the wrappers ---

(defun wake-bank (shared p)
  "Give the bank of SHARED, made for the problem P, a wake-up state."
  (let* ((bank (shared-bank shared)) (n (space-n (bank-space bank)))
         (wk (make-wk :bank bank :shared shared :absn *wake-absn* :n n
                      :buffer (make-array n :initial-element nil)))
         (old (bank-on-new bank)))
    (setf (gethash bank *wakes*) wk *last-bank* nil)
    (push (wake-aim-for wk p) (wk-aims wk))
    ;; the leaves and the constants: each is last in its index only as it is made, so they are
    ;; judged with nothing asleep and taken out of the indexes together
    (let ((classes (coerce (bank-all bank) 'list)))
      (clrhash (bank-by bank))
      (dolist (c classes)
        (vector-push-extend c (index-vector bank (cls-type c) (cls-size c)))
        (wake-judge wk c)))
    (setf (bank-on-new bank) (lambda (c) (wake-judge wk c) (and old (funcall old c))))
    wk))

(defun wake-enumerate (bank max-size ledger budget)
  (let ((wk (gethash bank *wakes*)))
    (if (null wk)
        (funcall *plain-enumerate* bank max-size ledger budget)
        (let ((limit (+ (ledger-total ledger) budget)))
          (loop
            (when (wk-catch wk)
              (let ((result (wake-catch-up wk ledger limit)))
                (unless (eq result :done) (return result))))
            (let* ((in-hand (and (bank-cursor bank) (cursor-size (bank-cursor bank))))
                   (next (or in-hand (next-level bank)))
                   (to (if (and next (< next max-size)) next max-size)))
              (cond ((wake-notice wk))
                    ;; a level is begun under the bound of the level that is compared after it
                    ((and next (not in-hand) (<= next max-size)
                          (wake-raise wk (or (level-above bank next) (1+ next)))))
                    (t (let ((result (funcall *plain-enumerate* bank to ledger
                                              (max 0 (- limit (ledger-total ledger))))))
                         (when (and *wake-audit* (eq result :done) (null (wk-catch wk))) (wake-audit wk))
                         (when (or (not (eq result :done)) (>= to max-size)) (return result)))))))))))

(defvar *last-cursor* nil "The comparison cursor last asked for a candidate.")

(defun wake-of (bank)
  (if (eq bank *last-bank*)
      *last-wk*
      (setf *last-bank* bank *last-wk* (gethash bank *wakes*))))

(defun wake-next-candidate (bank cursor)
  (let ((wk (and (not (eq cursor (bank-cursor bank))) (wake-of bank))))
    (when (and wk (not (cursor-every cursor)))
      (let ((ledger (wake-ledger)))
        (loop
          (when (wk-catch wk)
            (let ((result (wake-catch-up wk ledger (or *step-end* most-positive-fixnum))))
              (unless (eq result :done)
                (incf (wake-count :pauses))
                (when *step-end* (throw 'wake-step :working)))))
          (unless (or (wk-catch wk) (wake-notice wk) (wake-raise wk (cursor-size cursor))) (return))))
      ;; the problem in hand has now begun to compare the cursor's level
      (unless (eq cursor *last-cursor*)
        (setf *last-cursor* cursor)
        (let ((aim (find *stepping* (wk-aims wk) :key #'wa-problem)))
          (when (and aim (> (cursor-size cursor) (wa-seen aim)))
            (setf (wa-seen aim) (cursor-size cursor))))))
    (funcall *plain-next-candidate* bank cursor)))

(defun install-wake ()
  "Wrap the four functions. With *WAKE-ABSN* nil the wrappers change nothing."
  (setf *plain-next-candidate* (fdefinition 'next-candidate)
        *plain-enumerate* (fdefinition 'enumerate))
  (setf (fdefinition 'next-candidate) #'wake-next-candidate
        (fdefinition 'enumerate) #'wake-enumerate)
  (let ((orig (fdefinition 'new-shared-bank)))
    (setf (fdefinition 'new-shared-bank)
          (lambda (p terms)
            (let ((shared (funcall orig p terms)))
              (push (shared-bank shared) *banks-made*)
              (when (and *wake-absn* (problem-target p)) (wake-bank shared p))
              shared))))
  (let ((orig (fdefinition 'make-routes)))
    (setf (fdefinition 'make-routes)
          (lambda (p)
            (let ((routes (funcall orig p)))
              (dolist (route routes routes)
                (let ((step (route-step route)))
                  (setf (route-step route)
                        (lambda (budget)
                          (let ((*step-end* (+ (ledger-total (wake-ledger)) budget)))
                            (catch 'wake-step (funcall step budget))))))))))))

(in-package #:lisploop2)

;;; Universal Propagator & Compositional Question-Response Blackboard.
;;;
;;; Unifies cross-branch information routing, active experimentation, CEGIS counterexamples,
;;; dynamic pre-enumeration wake observables, deferral stage wakeups, L1/Erlangen coordinates,
;;; DIP conflict separators, Hora/coordinate stepping frames, and reentrant messages-to-self
;;; into one causal message DAG reifiable as an ordinary Store SPACE (:MESSAGES).
;;;
;;; Every message is built strictly from the Store's four nouns (SPACE, COLUMN/MAP, TERM [with or
;;; without holes], and Lawvere [0, +inf] bit-costs) and linked by PARENT (:ROW :MESSAGES) to the
;;; :QUESTION (:EXPAND, :EXPERIMENT, :CEGIS, :VERB-PROBE, :ORACLE, or :SELF) that produced it.

(defparameter *message-kind-names*
  '(:question :noun :observable :frame :conflict)
  "Closed five-kind ontology of the propagator blackboard.")

(defparameter *message-subkind-names*
  '(:none :expand :experiment :cegis :verb-probe :oracle :self
    :l1-const :l1-term :cat :dip-sep :verified
    :word :stage :hora :coord :skeleton :coboundary :witness
    :near-chart-hora :why-fiber-sep :why-obs)
  "Canonical subkind tags coded into the :SUBKIND column of BLACKBOARD-SPACE.")

(defvar *max-reentrant-depth* 2
  "Maximum nesting depth for reentrant :SELF synthesis messages.")

(defvar *use-self-observables* nil
  "When true, problems may pose bounded :SELF messages to abduce target-observable invariants.")

(defstruct (prop-msg (:conc-name pmsg-))
  (id 0 :type fixnum)
  (parent *none*)
  (kind :noun :type symbol)
  (subkind :none :type symbol)
  space
  term
  col
  map
  target
  (bits 0d0 :type double-float)
  (spent 0 :type fixnum)
  (outcome 0 :type fixnum)
  owner
  (tags '()))

(defstruct (blackboard (:conc-name bb-))
  parent
  (inherit-parent t :type boolean)
  (depth 0 :type fixnum)
  (log (make-array 0 :adjustable t :fill-pointer 0))
  (nouns '())
  (observables '())
  (frames '())
  (tried-frames '())
  (conflicts (make-hash-table :test 'eq))
  (witnesses (make-hash-table :test 'eq))
  (problem-qids (make-hash-table :test 'eq))
  (esort nil)
  (stages '())
  (woken-stages '())
  (seeded-roots (make-hash-table :test 'eq))
  (wake-ext (make-hash-table :test 'equal))
  (task-memo (make-hash-table :test 'eql))
  (near-charts '())
  (why-stages '())
  (parked-fibers '())
  (parked-laws '())
  (woken-lib-ops '())
  (lib-wake-spent nil)
  (exp-cache (make-hash-table :test 'equal))
  (vbundle nil)
  (vbundle-key nil))

(defvar *blackboard* nil
  "Active episode propagator blackboard (shared across explosions and HOLD-BACK/:ORACLE restarts).")

(defvar *active-question* *none*
  "Dynamically scoped causal :QUESTION message ID on the active *BLACKBOARD*.")

(defvar *bb-pushing-nouns* nil
  "Reentrancy guard for live :NOUN pushes into open shared banks.")

(defvar *bb-noun-push-queue* '()
  "Iterative drain queue of (BB . MSG) pairs published while pushing :NOUNs live.")

;; Forward special proclamations for dynamic variables defined later in v2/load.lisp
;; so propagator.fasl compiles every binding in CALL-WITH-REENTRANT-FRAME as dynamic.
(defvar *search*)
(defvar *constants*)
(defvar *vocabulary*)
(defvar *max-size*)
(defvar *categorical-const-cost*)
(defvar *use-erlangen-sorts*)
(defvar *use-evidence*)
(defvar *use-hora-residuals*)
(defvar *use-live-hora-repair*)
(defvar *use-hof-routes*)
(defvar *use-object-spaces*)
(defvar *use-scope-guards*)
(defvar *use-problem-memo*)
(defvar *use-wake*)
(defvar *use-size-order*)
(defvar *record*)

(declaim (ftype function solve-task problem-space problem-root problem-parent problem-home
                problem-n problem-type problem-target problem-leaves problem-hole
                problem-fiber problem-solution problem-spent problem-root-map problem-dataset
                problem-proj-map problem-lifter problem-guards mark-problem-reason
                active-p closed-p column-bits
                problem-bank bank-all cls-type record-chart-conflicts
                has-exploded-ancestor-p cardinal-hole-problem-p context-variables
                non-constant-col-p values-only-p ensure-blackboard cls-term cls-col cls-size
                hora-liftable-problem-p lift-approx-to-root root-hora-context
                valid-lifted-hora-term-p
                score-lifted-hora-stone op-reflected-p search-banks search-problems
                problem-shared shared-bank shared-problems shared-costs shared-pruned
                kw-bank-state kw-attach-bank kw-refresh-bank-vbundle
                entry-admitted-on-root-p reopen-parked-fiber-subproblem!
                record-messages record-problems record-roots ledger-in-hand
                bb-push-noun-to-open-banks! bb-push-observable-to-open-banks!))

(defun bb-reset-episode-stages! (bb)
  "Reset per-attempt reserve stage wakeups, tried-frame marks, and per-root stall diagnostics
before a HOLD-BACK or :ORACLE restart while preserving episode :NOUNs, :OBSERVABLE words, and log."
  (when bb
    (setf (bb-woken-stages bb) '()
          (bb-tried-frames bb) '()
          (bb-near-charts bb) '()
          (bb-why-stages bb) '()
          (bb-parked-fibers bb) '()
          (bb-parked-laws bb) '()
          (bb-woken-lib-ops bb) '()
          (bb-lib-wake-spent bb) nil)
    (clrhash (bb-problem-qids bb))
    (clrhash (bb-seeded-roots bb)))
  bb)

(defun bb-append-msg (bb kind subkind &key space term col map target (bits 0d0)
                                        (spent 0) (outcome 0) owner tags (parent nil parent-p))
  "Append a PROP-MSG to BB's causal log, defaulting PARENT to *ACTIVE-QUESTION*."
  (let* ((id (length (bb-log bb)))
         (par (if parent-p parent *active-question*))
         (msg (make-prop-msg :id id :parent par :kind kind :subkind subkind
                             :space space :term term :col col :map map :target target
                             :bits (float bits 1d0) :spent spent :outcome outcome
                             :owner owner :tags tags)))
    (vector-push-extend msg (bb-log bb))
    msg))

(defun subkind-code (sym)
  (or (position sym *message-subkind-names* :test #'eq) 0))

(defun kind-code (sym)
  (or (position sym *message-kind-names* :test #'eq) 0))

(defun blackboard-space (&optional (bb *blackboard*))
  "Reify BB's message log as an authentic Store SPACE (:MESSAGES) with (:ROW :MESSAGES) causal
parent morphisms and (:TERM ?A) payloads so store operations and reentrant synthesis read it natively."
  (let* ((log (if bb (bb-log bb) #()))
         (n (length log))
         (sp (make-space n :name :messages))
         (par-c (make-array n :initial-element *none*))
         (kind-c (make-array n :initial-element 0))
         (sub-c (make-array n :initial-element 0))
         (tm-c (make-array n :initial-element *none*))
         (rows-c (make-array n :initial-element 0))
         (bits-c (make-array n :initial-element 0))
         (spent-c (make-array n :initial-element 0))
         (out-c (make-array n :initial-element 0)))
    (dotimes (i n)
      (let* ((m (aref log i))
             (p (pmsg-parent m)))
        (setf (svref par-c i) (if (and (integerp p) (< -1 p n)) p *none*)
              (svref kind-c i) (kind-code (pmsg-kind m))
              (svref sub-c i) (subkind-code (pmsg-subkind m))
              (svref tm-c i) (or (pmsg-term m) *none*)
              (svref rows-c i) (if (pmsg-space m) (space-n (pmsg-space m)) 0)
              (svref bits-c i) (round (* 100d0 (pmsg-bits m)))
              (svref spent-c i) (pmsg-spent m)
              (svref out-c i) (pmsg-outcome m))))
    (values sp
            (list (cons (var 'parent (row-of sp)) par-c)
                  (cons (var 'kind :int) kind-c)
                  (cons (var 'subkind :int) sub-c)
                  (cons (var 'term (term-of '?a)) tm-c)
                  (cons (var 'rows :int) rows-c)
                  (cons (var 'bits :int) bits-c)
                  (cons (var 'spent :int) spent-c)
                  (cons (var 'outcome :int) out-c)))))

;;; --- 1. :NOUN Messages (Constants, Closed Root Coordinates, Erlangen Palette, DIP Separators) ---

(defun bb-find-noun (bb term space subkind)
  (find-if (lambda (m)
             (and (eq term (pmsg-term m))
                  (eq space (pmsg-space m))
                  (eq subkind (pmsg-subkind m))))
           (bb-nouns bb)))

(defun bb-publish-noun (bb term &key (subkind :l1-term) space col (bits nil bits-p) tags)
  "Publish a closed coordinate/constant/predicate TERM onto BB as a :NOUN message and push live
into active open shared banks when publishing onto the current episode *BLACKBOARD*."
  (when (and bb (term-p term))
    (or (bb-find-noun bb term space subkind)
        (let* ((cost (if bits-p (float bits 1d0) (float (term-size term) 1d0)))
               (msg (bb-append-msg bb :noun subkind :space space :term term :col col
                                   :bits cost :outcome 1 :tags tags)))
          (setf (bb-nouns bb) (nconc (bb-nouns bb) (list msg)))
          (bb-push-noun-to-open-banks! bb msg)
          msg))))

(defun bb-space-nouns (bb space &key subkind)
  "Return :NOUN messages on BB matching SPACE (or universal NIL space) and optional SUBKIND."
  (when bb
    (remove-if-not (lambda (m)
                     (and (or (null (pmsg-space m)) (eq space (pmsg-space m)))
                          (or (null subkind) (eq subkind (pmsg-subkind m)))))
                   (bb-nouns bb))))

(defun bb-bank-has-const-p (bank type val)
  (let ((n (space-n (bank-space bank))))
    (and (plusp n)
         (or (lookup bank (make-array n :initial-element val) type)
             (find-if (lambda (lt)
                        (and (eq :const (term-kind (second lt)))
                             (equal type (term-type (second lt)))
                             (cell= val (term-head (second lt)))))
                      (bank-late-leaves bank))))))

(defun bb-noun-priority (m)
  (let ((tags (pmsg-tags m)))
    (cond ((or (eq :verified (pmsg-subkind m)) (member :verified tags :test #'eq)) 0)
          ((member :abduced-invariant tags :test #'eq) 1)
          ((or (member :hora-frame tags :test #'eq) (member :coord-frame tags :test #'eq)) 3)
          (t 2))))

(defun bb-effective-esort (bb)
  "Active Erlangen sort plist on BB, walking read-only BB-PARENT while INHERIT-PARENT is true."
  (loop for cur = bb then (and (bb-inherit-parent cur) (bb-parent cur))
        while cur
        when (bb-esort cur) return (bb-esort cur)))

(defun bb-effective-nouns (bb)
  "Active :NOUN messages on BB together with inherited universal (:L1-CONST, :CAT) nouns from
ancestor blackboards (while INHERIT-PARENT is true), prioritized with verified/abduced nouns first."
  (when bb
    (let ((own (copy-list (bb-nouns bb))))
      (loop for cur = bb then (bb-parent cur)
            while (and cur (bb-inherit-parent cur) (bb-parent cur))
            for par = (bb-parent cur) do
              (dolist (m (bb-nouns par))
                (when (and (member (pmsg-subkind m) '(:l1-const :cat) :test #'eq)
                           (not (find-if (lambda (x)
                                           (and (eq (pmsg-term m) (pmsg-term x))
                                                (eq (pmsg-subkind m) (pmsg-subkind x))))
                                         own)))
                  (setf own (nconc own (list m))))))
      (stable-sort own #'< :key #'bb-noun-priority))))

(defun bb-stage-const-noun (bank m cat-p)
  (let* ((tm (pmsg-term m))
         (val (term-head tm))
         (tp (term-type tm)))
    (unless (bb-bank-has-const-p bank tp val)
      (let ((bn (bank-base-n bank))
            (bits (if cat-p (pmsg-bits m) (float (constant-size val tp) 1d0))))
        (stage-or-enter-bank-leaf bank bits tm (constant-column (bank-space bank) val)
                                  (and bn (make-array bn :initial-element val))
                                  cat-p)))))

(defun col-group-invariant-p (col groups first-row)
  (and col (= (length col) (length groups))
       (loop for r below (length groups)
             for r0 = (svref first-row (svref groups r))
             always (cell= (svref col r) (svref col r0)))))

(defun eval-bb-term-col (tm sp vcols &optional (category :propagate))
  "Evaluate TM on SP using VCOLS and bill returned TERM-COLUMN work to the active search ledger."
  (multiple-value-bind (col work) (term-column tm sp vcols)
    (let ((ledger (and (fboundp 'ledger-in-hand) (ledger-in-hand))))
      (when ledger (charge ledger category work)))
    col))

(defun bb-pull-term-col-to-problem (m p root rmap rleaves)
  "Pull a :NOUN expression M onto P's space via identity, PROBLEM-HOME, quotient PROBLEM-PROJ-MAP,
or PROBLEM-ROOT-MAP."
  (let ((msp (pmsg-space m))
        (tm (pmsg-term m))
        (sp (problem-space p)))
    (cond ((eq msp sp)
           (or (pmsg-col m)
               (let ((pvars (loop for (v . c) in (context-variables p) collect (cons (term-head v) c))))
                 (eval-bb-term-col tm sp pvars))))
          ((and (problem-parent p) (eq msp (problem-space (problem-parent p))) (problem-home p)
                (pmsg-col m) (= (length (pmsg-col m)) (space-n msp)))
           (reindex (problem-home p) (pmsg-col m)))
          ((and (problem-parent p) (problem-proj-map p)
                (eq msp (problem-space (problem-parent p))))
           (let* ((pm (problem-proj-map p))
                  (groups (car pm))
                  (first-row (cdr pm))
                  (pcol (or (and (pmsg-col m) (= (length (pmsg-col m)) (length groups)) (pmsg-col m))
                            (let ((pvars (loop for (v . c) in (context-variables (problem-parent p))
                                               collect (cons (term-head v) c))))
                              (eval-bb-term-col tm msp pvars)))))
             (when (and (values-only-p pcol) (col-group-invariant-p pcol groups first-row))
               (reindex first-row pcol))))
          ((and rmap rleaves
                (subsetp (mapcar #'term-head (term-variables tm)) (mapcar #'car rleaves)))
           (let ((rcol (if (and (eq msp (problem-space root)) (pmsg-col m)
                                (= (length (pmsg-col m)) (problem-n root)))
                           (pmsg-col m)
                           (eval-bb-term-col tm (problem-space root) rleaves))))
             (when (and (values-only-p rcol) (non-constant-col-p rcol))
               (values (reindex rmap rcol) rcol)))))))

(defun bb-pull-nouns-into-bank (bb bank p &key root bbase bmap int-consts-only include-root-consts)
  "Universal :NOUN receiver: pull applicable :NOUN messages from BB (and parent BB) along
hyperdoctrine morphisms into BANK with live mid-search entry when BITS <= BANK-DONE."
  (unless bb (return-from bb-pull-nouns-into-bank 0))
  (let ((added 0)
        (bn (space-n (bank-space bank)))
        (nouns (bb-effective-nouns bb)))
    (when int-consts-only
      (dolist (m nouns)
        (when (and (eq :l1-const (pmsg-subkind m)) (< added 4))
          (if (bb-stage-const-noun bank m nil) (incf added))))
      (return-from bb-pull-nouns-into-bank added))
    (let* ((eff-root (or root (problem-root p)))
           (same-sp (eq (bank-space bank) (problem-space p)))
           (exploded-p (has-exploded-ancestor-p p))
           (len-hole-p (or (eq :length (cdr (assoc :hole-role (and (fboundp 'problem-guards)
                                                                   (funcall 'problem-guards p))
                                                   :test #'eq)))
                           (and (problem-hole p) (eq '?n (term-head (problem-hole p))))))
           (card-p (cardinal-hole-problem-p p))
           (rmap (and same-sp exploded-p (problem-root-map p)))
           (rleaves (and rmap (loop for (tm . col) in (context-variables eff-root)
                                    collect (cons (term-head tm) col))))
           (c-cnt 0)
           (t-cnt 0))
      ;; 1. Spatial/episode integer constants (:L1-CONST) on exploded banks (or root banks on stall)
      (when (and (or exploded-p include-root-consts (and (bb-parent bb) (bb-inherit-parent bb)))
                 (not len-hole-p))
        (dolist (m nouns)
          (when (and (eq :l1-const (pmsg-subkind m)) (< c-cnt 4))
            (when (bb-stage-const-noun bank m nil)
              (incf c-cnt) (incf added)))))
      ;; 2. Categorical Erlangen palette constants (:CAT) on non-cardinal holes
      (when (and (or (bb-effective-esort bb) *categorical-const-cost*) (not card-p))
        (dolist (m nouns)
          (when (eq :cat (pmsg-subkind m))
            (if (bb-stage-const-noun bank m t) (incf added)))))
      ;; 3. Same-space abduced/verified :NOUNs (e.g. :SELF length/coordinate predictors on ROOT)
      (when same-sp
        (dolist (m nouns)
          (when (and (member (pmsg-subkind m) '(:l1-term :verified) :test #'eq)
                     (eq (pmsg-space m) (problem-space p))
                     (< t-cnt 4))
            (let* ((tm (pmsg-term m))
                   (col (bb-pull-term-col-to-problem m p eff-root nil nil)))
              (when (and col (= (length col) bn) (values-only-p col)
                         (stage-or-enter-bank-leaf bank (pmsg-bits m) tm col nil))
                (incf t-cnt) (incf added))))))
      ;; 4. Closed scalar root coordinates (:L1-TERM) pulled back onto exploded spaces via REINDEX
      (when rmap
        (dolist (m nouns)
          (when (and (eq :l1-term (pmsg-subkind m)) (< t-cnt 4))
            (let ((tm (pmsg-term m)))
              (multiple-value-bind (col rcol)
                  (bb-pull-term-col-to-problem m p eff-root rmap rleaves)
                (when (and col (= (length col) bn) (values-only-p col) (non-constant-col-p col)
                           (stage-or-enter-bank-leaf bank (pmsg-bits m) tm col
                                                     (and bmap (eq bbase eff-root) rcol)))
                  (incf t-cnt) (incf added)))))))
      ;; 5. Group-invariant parent :L1-TERM coordinates pulled onto quotient PROJECTED-PROBLEM
      (when (and same-sp (problem-proj-map p) (problem-parent p))
        (dolist (m nouns)
          (when (and (eq :l1-term (pmsg-subkind m))
                     (eq (pmsg-space m) (problem-space (problem-parent p)))
                     (< t-cnt 4))
            (let* ((tm (pmsg-term m))
                   (col (bb-pull-term-col-to-problem m p eff-root nil nil)))
              (when (and col (= (length col) bn) (values-only-p col) (non-constant-col-p col)
                         (stage-or-enter-bank-leaf bank (pmsg-bits m) tm col nil))
                (incf t-cnt) (incf added)))))))
    added))

(defun bb-bank-staged-l1-const-count (bb bank)
  (count-if (lambda (m)
              (and (eq :l1-const (pmsg-subkind m))
                   (bb-bank-has-const-p bank (term-type (pmsg-term m)) (term-head (pmsg-term m)))))
            (bb-effective-nouns bb)))

(defun bb-push-one-noun-to-shared! (bb m sh p)
  "Push a single newly published :NOUN message M live into open shared bank SH for active problem P."
  (let* ((bank (shared-bank sh))
         (bn (space-n (bank-space bank)))
         (subk (pmsg-subkind m))
         (eff-root (problem-root p))
         (same-sp (eq (bank-space bank) (problem-space p)))
         (exploded-p (has-exploded-ancestor-p p))
         (len-hole-p (or (eq :length (cdr (assoc :hole-role (problem-guards p) :test #'eq)))
                         (and (problem-hole p) (eq '?n (term-head (problem-hole p))))))
         (card-p (cardinal-hole-problem-p p)))
    (case subk
      (:l1-const
       (when (and (or exploded-p (and (bb-parent bb) (bb-inherit-parent bb)))
                  (not len-hole-p)
                  (< (bb-bank-staged-l1-const-count bb bank) 4))
         (bb-stage-const-noun bank m nil)))
      (:cat
       (when (and (or (bb-effective-esort bb) *categorical-const-cost*) (not card-p))
         (bb-stage-const-noun bank m t)))
      ((:l1-term :verified)
       (let ((tm (pmsg-term m)))
         (cond
           ((and same-sp (eq (pmsg-space m) (problem-space p)))
            (let ((col (bb-pull-term-col-to-problem m p eff-root nil nil)))
              (when (and col (= (length col) bn) (values-only-p col))
                (stage-or-enter-bank-leaf bank (pmsg-bits m) tm col nil))))
           ((and (eq :l1-term subk) same-sp (problem-proj-map p) (problem-parent p)
                 (eq (pmsg-space m) (problem-space (problem-parent p))))
            (let ((col (bb-pull-term-col-to-problem m p eff-root nil nil)))
              (when (and col (= (length col) bn) (values-only-p col) (non-constant-col-p col))
                (stage-or-enter-bank-leaf bank (pmsg-bits m) tm col nil))))
           ((and (eq :l1-term subk) same-sp exploded-p)
            (let* ((rmap (problem-root-map p))
                   (rleaves (and rmap (loop for (v . c) in (context-variables eff-root)
                                            collect (cons (term-head v) c)))))
              (when rmap
                (multiple-value-bind (col rcol)
                    (bb-pull-term-col-to-problem m p eff-root rmap rleaves)
                  (when (and col (= (length col) bn) (values-only-p col) (non-constant-col-p col))
                    (let ((bcol (and (bank-base-map bank)
                                     (eql (bank-base-n bank) (problem-n eff-root))
                                     (equalp (bank-base-map bank) rmap)
                                     rcol)))
                      (stage-or-enter-bank-leaf bank (pmsg-bits m) tm col bcol)))))))))))))

(defun bb-push-noun-to-open-banks! (bb msg)
  "Push newly published :NOUN message MSG live into active open shared banks using a flat queue
so nested FINALIZE -> BB-PUBLISH-SOLVED-NOUNS! calls never recurse reentrantly."
  (when (and *search* (eq bb *blackboard*)
             (member (pmsg-subkind msg) '(:l1-const :l1-term :verified :cat) :test #'eq))
    (if *bb-pushing-nouns*
        (setf *bb-noun-push-queue* (nconc *bb-noun-push-queue* (list (cons bb msg))))
        (let ((*bb-pushing-nouns* t)
              (*bb-noun-push-queue* (list (cons bb msg))))
          (loop while *bb-noun-push-queue* do
            (destructuring-bind (qbb . qmsg) (pop *bb-noun-push-queue*)
              (dolist (sh (search-banks *search*))
                (unless (shared-pruned sh)
                  (let ((p0 (or (find-if #'active-p (shared-problems sh))
                                (find-if (lambda (q)
                                           (and (eq sh (problem-shared q)) (active-p q)))
                                         (search-problems *search*)))))
                    (when (and p0 (bb-push-one-noun-to-shared! qbb qmsg sh p0))
                      (setf (shared-costs sh) '())))))))))))

;;; --- 2. :OBSERVABLE Messages (Dynamic Executable Words & Soft Deferral Stages) ---

(defun infer-observable-input-type (term explicit-type)
  (or explicit-type
      (let ((wv (find 'w (term-variables term) :key #'term-head :test #'eq)))
        (and wv (term-type wv)))
      (let ((v0 (first (term-variables term))))
        (and v0 (term-type v0)))))

(defun canonicalize-observable-var (term input-type)
  "Normalize single free variable of TERM to 'W of INPUT-TYPE so VALUE-LABEL / WORD evaluation
speaks one canonical variable name across senders."
  (let ((fvs (term-variables term))
        (wvar (var 'w input-type)))
    (cond ((or (null fvs) (member wvar fvs :test #'eq)) term)
          ((null (cdr fvs)) (substitute-term term (list (cons (first fvs) wvar))))
          (t term))))

(defun bb-publish-observable (bb term &key space type target (bits 1d0) (subkind :word) tags (push t))
  "Publish an executable quotient TERM w : TYPE -> A (or deferral stage tag) onto BB.
Marks BB-VBUNDLE dirty so WAKE compiles w's operator verb tables lazily on demand."
  (unless bb (return-from bb-publish-observable nil))
  (when (eq subkind :stage)
    (unless (or (member term (bb-stages bb) :test #'eq)
                (member term (bb-woken-stages bb) :test #'eq))
      (push term (bb-stages bb))
      (return-from bb-publish-observable
        (bb-append-msg bb :observable :stage :space space :target term :bits bits :tags tags)))
    (return-from bb-publish-observable nil))
  (let* ((itp (infer-observable-input-type term type))
         (ctm (and itp (term-p term) (canonicalize-observable-var term itp))))
    (when (and itp ctm)
      (let ((hit (find-if (lambda (m)
                            (and (eq :word (pmsg-subkind m))
                                 (eq ctm (pmsg-term m))
                                 (eq space (pmsg-space m))
                                 (equal itp (getf (pmsg-tags m) :input-type))))
                          (bb-observables bb))))
        (if hit
            (progn
              (when (and target (null (pmsg-target hit))) (setf (pmsg-target hit) target))
              hit)
            (let ((msg (bb-append-msg bb :observable :word :space space :term ctm
                                      :target target :bits bits :outcome 1
                                      :tags (list* :input-type itp tags))))
              (setf (bb-observables bb) (nconc (bb-observables bb) (list msg))
                    (bb-vbundle bb) nil
                    (bb-vbundle-key bb) nil)
              (when push (bb-push-observable-to-open-banks! bb itp))
              msg))))))

(defun bb-push-observable-to-open-banks! (bb itp)
  "Refresh or attach dynamic Wake verb tables on active open banks matching input type ITP
whenever Wake is enabled, *LIBRARY* is active, a bank already has Wake attached, or its target is non-exact."
  (when (and *search* (eq bb *blackboard*) (fboundp 'kw-refresh-bank-vbundle))
    (dolist (sh (search-banks *search*))
      (unless (shared-pruned sh)
        (let* ((bank (shared-bank sh))
               (p0 (or (find-if #'active-p (shared-problems sh))
                       (find-if (lambda (q)
                                  (and (eq sh (problem-shared q)) (active-p q)))
                                (search-problems *search*)))))
          (when (and p0 (equal itp (problem-type p0))
                     (or *use-wake* *library* (not (problem-target p0)) (kw-bank-state bank)))
            (let ((*blackboard* bb))
              (kw-refresh-bank-vbundle sh p0))))))))

(defun bb-word-observables (bb)
  "Active :WORD :OBSERVABLE messages on BB, inheriting space-free universal executable words
from read-only BB-PARENT when INHERIT-PARENT is true."
  (when bb
    (let ((out (remove :word (bb-observables bb) :key #'pmsg-subkind :test-not #'eq)))
      (loop for cur = bb then (bb-parent cur)
            while (and cur (bb-inherit-parent cur) (bb-parent cur))
            for par = (bb-parent cur) do
              (dolist (m (bb-observables par))
                (when (and (eq :word (pmsg-subkind m))
                           (null (pmsg-space m))
                           (null (pmsg-target m))
                           (not (find-if (lambda (x)
                                           (and (eq (pmsg-term m) (pmsg-term x))
                                                (equal (getf (pmsg-tags m) :input-type)
                                                       (getf (pmsg-tags x) :input-type))))
                                         out)))
                  (setf out (nconc out (list m))))))
      out)))

(defun bb-stage-asleep-p (bb stage)
  (and bb (member stage (bb-stages bb) :test #'eq) t))

(defun bb-stage-woken-p (bb stage)
  (and bb (member stage (bb-woken-stages bb) :test #'eq) t))

(defun bb-wake-stage! (bb stage)
  "Transition reserve stage STAGE (:CAT-SORT or :GUARDED-LIB) from asleep to woken on BB."
  (when (and bb (not (member stage (bb-woken-stages bb) :test #'eq)))
    (push stage (bb-woken-stages bb))
    (setf (bb-stages bb) (remove stage (bb-stages bb) :test #'eq))
    t))

;;; --- 3. :FRAME Messages (Multi-Stone Hora Subspace Near-Misses & Child Coordinate Stones) ---

(defun bb-publish-frame (bb owner space term bits &key (subkind :hora) map target (max-per-owner 4) tags)
  "Publish a partial program / near-miss :FRAME message onto BB, retaining up to MAX-PER-OWNER
distinct terms per (OWNER, SUBKIND) ranked by BITS (defeating 1-slot ratcheting, #x10)."
  (when (and bb (term-p term))
    (let* ((key (or owner space))
           (fbits (float bits 1d0))
           (existing (find-if (lambda (m)
                                (and (eq key (pmsg-owner m))
                                     (eq subkind (pmsg-subkind m))
                                     (eq term (pmsg-term m))))
                              (bb-frames bb))))
      (when existing
        (when (< fbits (pmsg-bits existing))
          (setf (pmsg-bits existing) fbits))
        (return-from bb-publish-frame existing))
      (let* ((mine (remove-if-not (lambda (m)
                                    (and (eq key (pmsg-owner m))
                                         (eq subkind (pmsg-subkind m))))
                                  (bb-frames bb)))
             (worst (and (>= (length mine) max-per-owner)
                         (reduce (lambda (a b) (if (> (pmsg-bits a) (pmsg-bits b)) a b)) mine))))
        (when (and worst (>= fbits (pmsg-bits worst)))
          (return-from bb-publish-frame nil))
        (when worst
          (setf (bb-frames bb) (delete worst (bb-frames bb) :test #'eq)))
        (let ((msg (bb-append-msg bb :frame subkind :space space :term term :map map
                                  :target target :bits fbits :outcome 1
                                  :owner key :tags tags)))
          (push msg (bb-frames bb))
          msg)))))

(defun bb-frames-for-owner (bb owner &key subkind)
  "Return :FRAME messages for OWNER (and optional SUBKIND) sorted ascending by BITS."
  (when bb
    (sort (remove-if-not (lambda (m)
                           (and (eq owner (pmsg-owner m))
                                (or (null subkind) (eq subkind (pmsg-subkind m)))))
                         (bb-frames bb))
          #'< :key #'pmsg-bits)))

(defun bb-worst-frame-bits (bb owner &key (subkind :hora) (max-per-owner 4))
  "When OWNER already holds MAX-PER-OWNER frames of SUBKIND, return the worst (highest) BITS
among them for fast early-cutoff pruning without locking out runner-up frames."
  (when bb
    (let ((cnt 0) (worst nil))
      (dolist (m (bb-frames bb))
        (when (and (eq owner (pmsg-owner m)) (eq subkind (pmsg-subkind m)))
          (incf cnt)
          (if (or (null worst) (> (pmsg-bits m) worst))
              (setf worst (pmsg-bits m)))))
      (and (>= cnt max-per-owner) worst))))

(defun bb-mark-frame-tried! (bb term)
  (when (and bb term) (pushnew term (bb-tried-frames bb) :test #'eq)))

(defun bb-frame-tried-p (bb term)
  (and bb (member term (bb-tried-frames bb) :test #'eq) t))

(defun bb-log-cursor (&optional (bb *blackboard*))
  "Monotonic O(1) cursor into BB's causal message log for per-step live route/pick productivity."
  (if bb (length (bb-log bb)) 0))

(defun bb-step-signal-bonus (bb from-idx)
  "Live intra-episode yield credit in [0, 1] from :FRAME (:HORA/:COORD), :NOUN (L1 cache),
:OBSERVABLE (:WORD), and :CONFLICT messages appended to BB during a single search step."
  (if (and bb (integerp from-idx))
      (let* ((log (bb-log bb))
             (end (length log))
             (bonus 0d0))
        (when (< from-idx end)
          (loop for i from from-idx below end
                for m = (aref log i)
                for k = (pmsg-kind m)
                for sk = (pmsg-subkind m) do
                  (incf bonus
                        (case k
                          (:frame (case sk (:hora 0.35d0) (:coord 0.25d0) (otherwise 0d0)))
                          (:noun (case sk
                                   ((:l1-term :verified) 0.25d0)
                                   ((:l1-const :dip-sep) 0.15d0)
                                   (otherwise 0d0)))
                          (:observable (if (eq :word sk) 0.25d0 0d0))
                          (:conflict (if (member sk '(:coboundary :witness) :test #'eq) 0.10d0 0d0))
                          (otherwise 0d0)))))
        (min 1d0 bonus))
      0d0))

;;; --- 4. :CONFLICT Messages (Coboundary Row Collisions & CEGIS / CEGAR Counterexample Witnesses) ---

(defun bb-conflict-applies-to-p (entry p)
  "True when scoped coboundary conflict ENTRY = (CANON OWNER SCOPE-TP SCOPE-TGT) applies to P.
Unscoped conflicts apply to every problem on SPACE; target/owner-scoped conflicts apply only to
OWNER or siblings solving the exact same (TYPE, TARGET) so root conflicts never refute ?N or IF guards."
  (destructuring-bind (canon owner scope-tp scope-tgt) entry
    (declare (ignore canon))
    (cond ((and (null owner) (null scope-tp) (null scope-tgt)) t)
          ((eq p owner) t)
          ((and scope-tp (not (equal scope-tp (problem-type p)))) nil)
          (scope-tgt
           (and (problem-target p)
                (= (length scope-tgt) (length (problem-target p)))
                (col= scope-tgt (problem-target p))))
          (t t))))

(defun bb-conflict-entry-same-p (e1 e2)
  (and (equalp (first e1) (first e2))
       (eq (second e1) (second e2))
       (equal (third e1) (third e2))
       (let ((t1 (fourth e1)) (t2 (fourth e2)))
         (if (and t1 t2)
             (and (= (length t1) (length t2)) (col= t1 t2))
             (eq t1 t2)))))

(defun bb-conflict-same-scope-p (e1 e2)
  (and (eq (second e1) (second e2))
       (equal (third e1) (third e2))
       (let ((t1 (fourth e1)) (t2 (fourth e2)))
         (if (and t1 t2)
             (and (= (length t1) (length t2)) (col= t1 t2))
             (eq t1 t2)))))

(defun bb-publish-conflict (bb space rows-vec &optional (forb :all-equal)
                            &key (max-coboundary 16) owner target tags)
  "Publish either a :WITNESS counterexample row vector (FORB = :WITNESS) or a scoped coboundary
relational nogood (FORB = :ALL-EQUAL or value vector) onto BB for SPACE, pushing live to compatible
active problems on SPACE."
  (unless (and bb space rows-vec) (return-from bb-publish-conflict nil))
  (let ((rvec (if (simple-vector-p rows-vec) rows-vec (coerce rows-vec 'simple-vector))))
    (when (zerop (length rvec)) (return-from bb-publish-conflict nil))
    (cond
      ((eq forb :witness)
       (let ((cur (gethash space (bb-witnesses bb)))
             (added nil))
         (loop for r across rvec
               when (and (integerp r) (< -1 r (space-n space)) (not (member r cur :test #'=)))
                 do (push r cur) (setf added t))
         (when added
           (setf (gethash space (bb-witnesses bb)) (nreverse cur))
           (bb-append-msg bb :conflict :witness :space space :map rvec :outcome 2 :tags tags))))
      (t
       (let* ((canon (canon-fiber-conflict (cons rvec forb)))
              (scope-tp (and owner (problem-type owner)))
              (scope-tgt (or target (and owner (problem-target owner))))
              (entry (list canon owner scope-tp scope-tgt))
              (cur (gethash space (bb-conflicts bb)))
              (scope-cnt (count-if (lambda (e) (bb-conflict-same-scope-p e entry)) cur)))
         (when (and (< scope-cnt max-coboundary)
                    (not (find-if (lambda (e) (bb-conflict-entry-same-p e entry)) cur)))
           (setf (gethash space (bb-conflicts bb)) (append cur (list entry)))
           (let ((msg (bb-append-msg bb :conflict :coboundary :space space :map (car canon)
                                     :target (cdr canon) :owner owner :outcome 2 :tags tags)))
             (when *search*
               (dolist (q (search-problems *search*))
                 (when (and (eq space (problem-space q))
                            (not (closed-p q))
                            (bb-conflict-applies-to-p entry q))
                   (bb-sync-problem-conflicts! bb q))))
             msg)))))))

(defun bb-witness-rows (bb space)
  "Previously refuted CEGIS / CEGAR witness row indices on SPACE."
  (and bb space (gethash space (bb-witnesses bb))))

(defun bb-space-conflicts (bb space &optional p)
  "Coboundary/tuple relational conflicts recorded on SPACE (filtered to P's scope when P is given)."
  (let ((entries (and bb space (gethash space (bb-conflicts bb)))))
    (if p
        (loop for e in entries when (bb-conflict-applies-to-p e p) collect (first e))
        (mapcar #'first entries))))

(defun bb-sync-problem-conflicts! (bb p)
  "Universal :CONFLICT receiver: synchronize compatible coboundary conflicts on P's SPACE into
(PROBLEM-FIBER P), propagating relational domain cuts (persisting deduced exact cells) and checking
learned 1-WL conflict motifs."
  (let ((fib (and bb p (not (closed-p p)) (problem-fiber p)))
        (confs (and bb p (not (closed-p p)) (bb-space-conflicts bb (problem-space p) p)))
        (added nil))
    (when (and fib confs (not (fiber-empty-p fib)))
      (dolist (c confs)
        (unless (member c (fiber-conflicts fib) :test #'equalp)
          (push c (fiber-conflicts fib))
          (setf added t)))
      (when added
        (let* ((had-ex (not (null (fiber-exact fib))))
               (ex-v (or (fiber-exact fib)
                         (make-array (space-n (problem-space p)) :initial-element *none*)))
               (cs-v (fiber-candidates fib)))
          (cond ((not (propagate-fiber-conflicts (fiber-conflicts fib) ex-v cs-v))
                 (setf (fiber-empty-p fib) t))
                ((and (not had-ex) (some (complement #'none-p) ex-v))
                 (setf (fiber-exact fib) ex-v))))
        (when (and (not (fiber-empty-p fib))
                   (fiber-refuted-by-conflict-motif-p fib (and *search* (search-ledger *search*))))
          (setf (fiber-empty-p fib) t))
        (when (fiber-empty-p fib)
          (mark-problem-reason p :empty-fiber)
          (setf (problem-exhausted p) t))))
    fib))

;;; --- 5. :QUESTION Protocols (Experiments, CEGIS, Search Expansion, & Reentrant Messages-to-Self) ---

(defun bb-call-with-question (bb subkind ledger fn &key space term map target (budget 0d0) owner tags)
  "Execute (FUNCALL FN QMSG) inside a causal :QUESTION frame on BB, metering LEDGER spent delta and
linking any child messages emitted during FN back to QMSG via *ACTIVE-QUESTION*."
  (if (null bb)
      (funcall fn nil)
      (let* ((qmsg (bb-append-msg bb :question subkind :space space :term term :map map
                                  :target target :bits (float budget 1d0) :owner owner :tags tags))
             (*active-question* (pmsg-id qmsg))
             (s0 (if ledger (ledger-total ledger) 0)))
        (unwind-protect
             (multiple-value-prog1 (funcall fn qmsg)
               (when ledger (setf (pmsg-spent qmsg) (max 0 (- (ledger-total ledger) s0))))
               (when (zerop (pmsg-outcome qmsg)) (setf (pmsg-outcome qmsg) 1)))
          (when ledger (setf (pmsg-spent qmsg) (max 0 (- (ledger-total ledger) s0))))))))

(defun bb-note-expand-question (bb p &key map (budget 0d0))
  "Register a search subproblem P as an :EXPAND question on BB linked to its parent's question."
  (when (and bb p)
    (let* ((par (problem-parent p))
           (par-qid (or (and par (gethash par (bb-problem-qids bb))) *active-question*))
           (qmsg (bb-append-msg bb :question :expand :parent par-qid
                                :space (problem-space p) :term (problem-requirement p)
                                :map map :target (problem-target p)
                                :bits (float budget 1d0))))
      (setf (gethash p (bb-problem-qids bb)) (pmsg-id qmsg))
      qmsg)))

(defun bb-settle-expand-question! (bb p)
  "Record settled answer, spent work, and outcome code on P's :EXPAND question node in BB."
  (let ((qid (and bb p (gethash p (bb-problem-qids bb)))))
    (when (and qid (< -1 qid (length (bb-log bb))))
      (let ((qmsg (aref (bb-log bb) qid)))
        (setf (pmsg-spent qmsg) (problem-spent p)
              (pmsg-outcome qmsg) (if (problem-solution p) 1 3))
        (when (problem-solution p)
          (setf (pmsg-term qmsg) (problem-solution p)))))))

(defun bb-ask-experiment (bb subject space leaves &key (subkind :experiment) (fuel 10000)
                                                    (ledger nil ledger-p)
                                                    (charge-tag :experiment)
                                                    (persist nil) term tags
                                                    publish-noun publish-faults)
  "Pose an interventional :EXPERIMENT question on BB with per-BB memoization (when PERSIST is NIL
and SUBJECT/TERM has canonical identity), optional causal :NOUN/:CONFLICT propagation, and metered
RUN-EXPERIMENT execution linked under *ACTIVE-QUESTION*."
  (let* ((eff-ledger (if ledger-p ledger (and *search* (search-ledger *search*))))
         (eff-term (or term (and (term-p subject) subject)))
         (subj-key (cond ((term-p eff-term) eff-term)
                         ((op-p subject) subject)
                         (t nil)))
         (ckey (and bb subj-key (not persist) (not (eq subkind :oracle))
                    (list subj-key space (mapcar #'car leaves) (mapcar #'cdr leaves))))
         (cached (and ckey (gethash ckey (bb-exp-cache bb)))))
    (when (and cached (or (>= (fifth cached) fuel)
                          (not (some #'fuel-out-p (first cached)))))
      (return-from bb-ask-experiment
        (values (first cached) (second cached) (third cached) 0 (sixth cached) *none*)))
    (bb-call-with-question
     bb subkind eff-ledger
     (lambda (qmsg)
       (multiple-value-bind (outs fks spents tot tid)
           (let ((*inside-bb-experiment* t))
             (run-experiment subject space leaves :fuel fuel :ledger eff-ledger
                             :charge-tag charge-tag :persist persist :term term))
         (when qmsg
           (setf (pmsg-target qmsg) outs
                 (pmsg-spent qmsg) tot
                 (pmsg-outcome qmsg) (if (every #'status-p outs) 2 1)))
         (when ckey
           (setf (gethash ckey (bb-exp-cache bb)) (list outs fks spents tot fuel qmsg)))
         (when (and bb publish-faults (some #'status-p outs) (not (every #'status-p outs)))
           (let ((frows (loop for v across outs for r from 0 when (status-p v) collect r)))
             (when frows
               (bb-publish-conflict bb space frows :witness :tags (cons :experiment-fault tags)))))
         (when (and bb publish-noun (term-p eff-term)
                    (values-only-p outs) (non-constant-col-p outs))
           (bb-publish-noun bb eff-term :subkind :l1-term :space space :col outs
                            :tags (cons :experiment tags)))
         (values outs fks spents tot qmsg tid)))
     :space space :term eff-term :budget fuel :tags tags)))

(defun bb-ask-cegis (bb space cand target vcols ledger &key tags)
  "Pose a compositional :CEGIS verification question on SPACE:
   - When CAND matches TARGET on every row, replies with (:NOUN :VERIFIED) and returns NIL;
   - When CAND mismatches on rows CE-ROWS, replies with (:CONFLICT :WITNESS) and returns CE-ROWS."
  (bb-call-with-question
   bb :cegis ledger
   (lambda (qmsg)
     (multiple-value-bind (col work)
         (term-column cand space vcols (make-hash-table :test 'eq) t)
       (when ledger (charge ledger :compare work))
       (let ((ce (loop for r below (space-n space)
                       unless (cell= (svref col r) (svref target r))
                         collect r)))
         (cond (ce
                (when qmsg (setf (pmsg-outcome qmsg) 2))
                (bb-publish-conflict bb space ce :witness :tags (cons :cegis tags))
                (values ce qmsg))
               (t
                (when qmsg (setf (pmsg-outcome qmsg) 1))
                (bb-publish-noun bb cand :subkind :verified :space space :col col :tags tags)
                (values nil qmsg))))))
   :space space :term cand :target target :budget (space-n space) :tags tags))

(defun call-with-reentrant-frame (outer-bb ledger charge-kind fn
                                  &key (grammar *grammar*) (constants *constants*)
                                    (library '()) (vocabulary nil)
                                    (max-size *max-size*) (use-evidence nil)
                                    (use-hora nil) (use-hof nil)
                                    (use-guards nil)
                                    (use-erlangen nil)
                                    (use-object-spaces nil)
                                    (inherit-parent t)
                                    (cat-const-cost (and use-erlangen *categorical-const-cost*)))
  "Execute FN inside a clean, leak-free reentrant meta-synthesis membrane sharing LEDGER billing
while isolating *SEARCH*, *BLACKBOARD*, *RECORD*, memo tables, and KERNEL-LAST-LEDGER."
  (let* ((depth (if outer-bb (1+ (bb-depth outer-bb)) 1))
         (saved-last (kernel-last-ledger *kernel*)))
    (when (> depth *max-reentrant-depth*)
      (return-from call-with-reentrant-frame nil))
    (unwind-protect
         (let* ((*blackboard* (make-blackboard :parent outer-bb :inherit-parent inherit-parent
                                               :depth depth))
                (*active-question* *none*)
                (*search* nil)
                (*grammar* grammar)
                (*constants* constants)
                (*library* library)
                (*vocabulary* vocabulary)
                (*max-size* max-size)
                (*categorical-const-cost* cat-const-cost)
                (*use-erlangen-sorts* use-erlangen)
                (*use-evidence* use-evidence)
                (*use-hora-residuals* use-hora)
                (*use-live-hora-repair* nil)
                (*use-hof-routes* use-hof)
                (*use-object-spaces* use-object-spaces)
                (*use-scope-guards* use-guards)
                (*use-problem-memo* nil)
                (*use-self-observables* nil)
                (*record* nil))
           (multiple-value-bind (prog out) (funcall fn)
             (when (and ledger out (plusp (outcome-work out)))
               (charge ledger charge-kind (outcome-work out)))
             (values prog out)))
      (setf (kernel-last-ledger *kernel*) saved-last))))

(defun bb-ask-self (bb task &key (budget 50000) ledger (charge-kind :reflect)
                              (grammar *grammar*) (constants *constants*)
                              (library '()) (vocabulary nil) (max-size *max-size*)
                              (use-evidence nil) (use-hora nil) (use-hof nil)
                              (use-guards nil) (use-erlangen nil)
                              (use-object-spaces nil)
                              (inherit-parent t)
                              (cat-const-cost (and use-erlangen *categorical-const-cost*))
                              (check-rivals nil) (probes 0)
                              publish-as publish-space observable-term tags)
  "Send a reentrant :SELF synthesis question to the kernel over TASK, metering work on LEDGER and
optionally publishing the synthesized program back onto outer BB as :NOUN, :OBSERVABLE, or :FRAME."
  (when (and bb (>= (bb-depth bb) *max-reentrant-depth*))
    (return-from bb-ask-self (values nil nil nil)))
  (let ((eff-ledger (or ledger (and *search* (search-ledger *search*)))))
    (bb-call-with-question
     bb :self eff-ledger
     (lambda (qmsg)
       (multiple-value-bind (prog out)
           (call-with-reentrant-frame
            bb eff-ledger charge-kind
            (lambda ()
              (let ((o (solve-task task :budget budget :check-rivals check-rivals :probes probes)))
                (values (and o (outcome-program o)) o)))
            :grammar grammar :constants constants :library library :vocabulary vocabulary
            :max-size max-size :use-evidence use-evidence :use-hora use-hora
            :use-hof use-hof :use-guards use-guards :use-erlangen use-erlangen
            :use-object-spaces use-object-spaces :inherit-parent inherit-parent
            :cat-const-cost cat-const-cost)
         (when qmsg (setf (pmsg-outcome qmsg) (if prog 1 3)))
         (when (and bb prog)
           (case publish-as
             (:noun (bb-publish-noun bb prog :subkind :l1-term :space publish-space :tags tags))
             (:observable
              (if observable-term
                  (bb-publish-observable bb observable-term :space publish-space :tags tags)
                  (bb-publish-observable bb prog :space publish-space :tags tags)))
             (:frame (bb-publish-frame bb publish-space publish-space prog (term-size prog)
                                       :subkind :skeleton :tags tags))))
         (values prog out qmsg)))
     :space publish-space :budget budget :tags tags)))

(defun bb-abduce-target-observable! (bb p obs-term &key (budget 12000) ledger
                                                     (grammar '(+ - * mod length at < =))
                                                     require-non-constant)
  "Message-to-self invariant abduction:
   1. Pose (:QUESTION :EXPERIMENT) evaluating OBS-TERM w(Y) on P's target column;
   2. If w(Y) is well-defined, pose a reentrant (:QUESTION :SELF) to synthesize f(X) = w(Y);
   3. When f(X) is found, publish f(X) as a :NOUN on P's space AND publish (OBS-TERM, w(Y))
      as a dynamic :OBSERVABLE so WAKE prunes unreachable candidates pre-enumeration."
  (let* ((target (and p (problem-target p)))
         (tp (and p (problem-type p)))
         (sp (and p (problem-space p)))
         (eff-ledger (or ledger (and *search* (search-ledger *search*)))))
    (unless (and bb p target (values-only-p target) (plusp (space-n sp)))
      (return-from bb-abduce-target-observable! nil))
    (let* ((ctm (canonicalize-observable-var obs-term tp))
           (obs-col (bb-ask-experiment bb ctm sp (list (cons 'w target))
                                       :subkind :experiment :fuel 4000 :ledger eff-ledger
                                       :tags '(:why :why-obs))))
      (unless (and obs-col (values-only-p obs-col)
                   (or (not require-non-constant) (non-constant-col-p obs-col)))
        (return-from bb-abduce-target-observable! nil))
      (let* ((pvars (loop for (tm) in (problem-leaves p) when (eq :var (term-kind tm)) collect tm))
             (pcols (mapcar (lambda (v) (cdr (assoc v (problem-leaves p) :test #'eq))) pvars)))
        (unless (and pvars (every #'values-only-p pcols))
          (return-from bb-abduce-target-observable! nil))
        (let* ((in-rows (loop for r below (space-n sp)
                              collect (mapcar (lambda (c) (svref c r)) pcols)))
               (mtask (make-task :name 'self_obs :params pvars :returns (term-type ctm)
                                 :rows (map 'list #'cons in-rows obs-col)))
               (g-active (remove-if-not (lambda (nm) (gethash nm (kernel-opdefs *kernel*))) grammar)))
          (multiple-value-bind (pred-prog)
              (bb-ask-self bb mtask :budget budget :ledger eff-ledger
                           :grammar g-active :max-size 6 :use-evidence nil
                           :inherit-parent nil :tags '(:why :why-obs))
            (when pred-prog
              (bb-publish-noun bb pred-prog :subkind :l1-term :space sp :col obs-col
                               :tags '(:abduced-invariant))
              (bb-publish-observable bb ctm :space sp :type tp :target obs-col
                                     :tags (list :predictor pred-prog))
              pred-prog)))))))

(defun record-messages-space (record)
  "Merge all settled root :MESSAGES logs in RECORD into one Store SPACE (:RECORD-MESSAGES) with
columns (KIND SUBKIND ROWS BITS SPENT OUTCOME ROOT_SOLVED) for offline :SELF policy synthesis."
  (let ((kinds '()) (subs '()) (rows '()) (bits '()) (spents '()) (outs '()) (solveds '())
        (prows (and record (record-problems record))))
    (when record
      (maphash
       (lambda (rid minfo)
         (let ((rsol (and prows (< -1 rid (length prows))
                          (= 1 (svref (aref prows rid) 6)) t))
               (msp (getf minfo :space))
               (mcols (getf minfo :cols)))
           (cond
             ((and msp mcols (plusp (space-n msp)))
              (let ((kc (column-named 'kind mcols))
                    (sc (column-named 'subkind mcols))
                    (rc (column-named 'rows mcols))
                    (bc (column-named 'bits mcols))
                    (spc (column-named 'spent mcols))
                    (oc (column-named 'outcome mcols)))
                (dotimes (i (space-n msp))
                  (push (svref kc i) kinds)
                  (push (svref sc i) subs)
                  (push (svref rc i) rows)
                  (push (svref bc i) bits)
                  (push (svref spc i) spents)
                  (push (svref oc i) outs)
                  (push rsol solveds))))
             ((getf minfo :why-stages)
              (let* ((rp (gethash rid (record-roots record)))
                     (rn (if rp (problem-n rp) 0))
                     (ws (or (getf minfo :why-spent) 0)))
                (dolist (st (getf minfo :why-stages))
                  (push 0 kinds)
                  (push (subkind-code st) subs)
                  (push rn rows)
                  (push 0 bits)
                  (push ws spents)
                  (push (if rsol 1 3) outs)
                  (push rsol solveds)))))))
       (record-messages record)))
    (let* ((n (length kinds))
           (sp (make-space n :name :record-messages)))
      (values sp
              (list (cons (var 'kind :int) (coerce (nreverse kinds) 'simple-vector))
                    (cons (var 'subkind :int) (coerce (nreverse subs) 'simple-vector))
                    (cons (var 'rows :int) (coerce (nreverse rows) 'simple-vector))
                    (cons (var 'bits :int) (coerce (nreverse bits) 'simple-vector))
                    (cons (var 'spent :int) (coerce (nreverse spents) 'simple-vector))
                    (cons (var 'outcome :int) (coerce (nreverse outs) 'simple-vector))
                    (cons (var 'root_solved :bool) (coerce (nreverse solveds) 'simple-vector)))))))

(defun synthesize-message-space-classifier (msp mcols feature-names outs
                                            &key (budget 15000) ledger
                                              (grammar '(= < both either not_b))
                                              (bb *blackboard*))
  "Synthesize an executable Boolean TERM over Store SPACE MSP / MCOLS predicting OUTS via :SELF."
  (let ((n (and msp (space-n msp))))
    (when (and n (>= n 4) (cdr (remove-duplicates outs)))
      (let ((fvars (loop for nm in feature-names
                         for hit = (find nm mcols :key (lambda (pair) (term-head (car pair))) :test #'eq)
                         when hit collect hit)))
        (when fvars
          (let* ((params (mapcar #'car fvars))
                 (cols (mapcar #'cdr fvars))
                 (rows (loop for i below n
                             collect (cons (mapcar (lambda (c) (svref c i)) cols) (nth i outs))))
                 (obs-ints '())
                 (tk (make-task :name 'bb_self_reflect :params params :returns :bool :rows rows))
                 (g-active (remove-if-not (lambda (nm) (gethash nm (kernel-opdefs *kernel*))) grammar)))
            (dolist (fv fvars)
              (when (and (eq :int (term-type (car fv)))
                         (member (term-head (car fv)) '(kind subkind rows outcome) :test #'eq))
                (loop for v across (cdr fv)
                      when (and (integerp v) (<= 0 v 64))
                        do (pushnew v obs-ints :test #'=))))
            (let* ((int-cs (remove-duplicates
                            (append '(0 1 2 3 4) (subseq (sort obs-ints #'<) 0 (min 8 (length obs-ints))))
                            :test #'=))
                   (consts (list (cons :int int-cs) '(:bool nil t))))
              (values (bb-ask-self bb tk :budget budget :ledger ledger
                                   :grammar g-active :constants consts
                                   :max-size 5 :use-evidence nil :inherit-parent nil)))))))))

(defun bb-synthesize-message-classifier (bb feature-names target-fn &key (budget 15000) ledger
                                                                      (grammar '(= < both either not_b)))
  "Self-referential reflection directly over (BLACKBOARD-SPACE BB): synthesize an executable TERM
over message columns (KIND, SUBKIND, ROWS, BITS, SPENT, OUTCOME) predicting (FUNCALL TARGET-FN MSG)."
  (unless (and bb (>= (length (bb-log bb)) 4))
    (return-from bb-synthesize-message-classifier nil))
  (multiple-value-bind (msp mcols) (blackboard-space bb)
    (let ((outs (loop for i below (space-n msp)
                      collect (and (funcall target-fn (aref (bb-log bb) i)) t))))
      (synthesize-message-space-classifier msp mcols feature-names outs
                                           :budget budget :ledger ledger :grammar grammar :bb bb))))

;;; --- 6. Deliberate Stall-Triggered "Why?" Diagnostics (Residual-Robust Near-Charts & Observables) ---

(defun modal-clean-row-count (target groups count)
  "Total rows across COUNT chart groups agreeing with their group's strict-majority output."
  (let ((buckets (make-array count :initial-element '()))
        (clean 0))
    (loop for y across target for g across groups do (push y (svref buckets g)))
    (dotimes (g count clean)
      (let ((ys (svref buckets g)))
        (when ys
          (multiple-value-bind (ym mc) (modal-group-output ys)
            (when (and ym (> (* 2 mc) (length ys)))
              (incf clean mc))))))))

(defun bb-record-near-chart! (bb p classes groups count share)
  "Cache up to 4 high-agreement (>= 2/3 modal clean rows, SHARE >= 1/2) compressing near-charts on BB
so a stalled search can ask :SELF for the clean majority quotient law and repair residuals via Hora."
  (when (and bb p *use-live-hora-repair* *use-hora-residuals*
             (< share 1) (>= share 1/2) (>= (problem-n p) 6)
             (<= count (max 2 (floor (problem-n p) 2)))
             (hora-liftable-problem-p p))
    (let* ((n (problem-n p))
           (mclean (modal-clean-row-count (problem-target p) groups count))
           (zterms (mapcar #'cls-term classes)))
      (when (and (>= (* 3 mclean) (* 2 n))
                 (not (find-if (lambda (e)
                                 (and (eq p (getf e :problem))
                                      (equal zterms (getf e :terms))))
                               (bb-near-charts bb))))
        (let* ((eff-share (/ (float mclean 1d0) (float n 1d0)))
               (score (- (float mclean 1d0) count
                         (* 0.25d0 (reduce #'+ classes :key #'cls-size))))
               (entry (list :problem p :terms zterms :cols (mapcar #'cls-col classes)
                            :groups groups :count count :share eff-share :score score :tried nil))
               (sorted (sort (cons entry (copy-list (bb-near-charts bb)))
                             #'> :key (lambda (e) (getf e :score)))))
          (setf (bb-near-charts bb) (subseq sorted 0 (min 4 (length sorted))))
          entry)))))

(defun bb-has-untried-near-chart-p (bb root)
  (and bb root
       (some (lambda (e)
               (and (not (getf e :tried))
                    (eq root (problem-root (getf e :problem)))))
             (bb-near-charts bb))
       t))

(defun bb-parked-law-informative-p (left right col)
  "MDL / coincidence gate for non-invertible conserved homomorphisms LEFT(Y) = RIGHT(X):
rejects low-entropy small-N coincidences (especially 3-4 row :BOOL collisions)."
  (let* ((tp (term-type left))
         (n (and col (length col)))
         (const-p (eq :const (term-kind right))))
    (cond ((or (null col) (not (values-only-p col)) (< n 2)) nil)
          (const-p
           (and (>= n 3)
                (or (not (eq :bool tp)) (>= n 5))))
          ((not (non-constant-col-p col)) nil)
          ((eq :bool tp)
           (and (>= n 5)
                (<= (term-size right) 4d0)
                (< (+ (term-size left) (term-size right)) (column-bits col :bool))))
          (t
           (< (term-size right) (+ 2d0 (column-bits col tp)))))))

(defun bb-park-conserved-law! (bb p y left right &optional col)
  "Park a non-invertible conserved equation LEFT(Y) = RIGHT(X) discovered by LAW-ROUTE onto BB
at zero forward-bank drag (with MDL coincidence gating); promoted to :NOUN + :OBSERVABLE on stall."
  (when (and bb p (< (length (bb-parked-laws bb)) 6)
             (equal (list y) (term-variables left)))
    (let* ((obs-w (substitute-term left (list (cons y (var 'w (problem-type p))))))
           (eff-col (or col
                        (and (problem-target p) (values-only-p (problem-target p))
                             (eval-bb-term-col obs-w (problem-space p)
                                               (list (cons 'w (problem-target p))) :law)))))
      (when (and (bb-parked-law-informative-p left right eff-col)
                 (not (find-if (lambda (e) (and (eq p (first e)) (eq obs-w (second e))))
                               (bb-parked-laws bb))))
        (push (list p obs-w right eff-col) (bb-parked-laws bb))))))

(defun bb-scan-one-problem-near-charts! (bb q ledger)
  (let ((bank (problem-bank q))
        (n (problem-n q))
        (target (problem-target q)))
    (when (and bank target (values-only-p target) (>= n 6) (hora-liftable-problem-p q))
      (let* ((eligible (remove-if-not (lambda (c)
                                        (and (<= 2 (cls-size c) 3)
                                             (member (type-kind (cls-type c)) '(:int :gf))
                                             (values-only-p (cls-col c))
                                             (non-constant-col-p (cls-col c))))
                                      (coerce (bank-all bank) 'list)))
             (cands (subseq eligible 0 (min 24 (length eligible)))))
        (dolist (c cands)
          (let ((cols (list (cls-col c))))
            (multiple-value-bind (groups count) (group-rows cols n)
              (when ledger (charge ledger :dependency (* 2 n)))
              (when (and (>= count 2) (<= (* 2 count) n))
                (let ((share (nth-value 1 (dependency target cols n))))
                  (when (and (< share 1) (>= share 1/2))
                    (record-chart-conflicts q groups count n)
                    (bb-record-near-chart! bb q (list c) groups count share)))))))))))

(defun bb-scan-bank-near-charts! (bb root ledger)
  "On stall or exhaustion, scan already-evaluated size-<=3 scalar classes in ROOT and up to 2
liftable exploded/fiber child banks for high-agreement compressing near-charts."
  (when (and bb root (not (member :why-chart-scan (bb-why-stages bb) :test #'eq)))
    (push :why-chart-scan (bb-why-stages bb))
    (bb-scan-one-problem-near-charts! bb root ledger)
    (when *search*
      (let ((scanned 0))
        (dolist (q (search-problems *search*))
          (when (>= scanned 2) (return))
          (when (and (not (eq q root))
                     (eq root (problem-root q))
                     (>= (problem-n q) 6)
                     (problem-bank q)
                     (hora-liftable-problem-p q))
            (incf scanned)
            (bb-scan-one-problem-near-charts! bb q ledger)))))))

(defun modal-group-output (vals)
  "Return (VALUES MODE-VAL MODE-COUNT) across non-status cells in VALS."
  (let ((best nil) (best-c 0))
    (dolist (v vals (values best best-c))
      (unless (status-p v)
        (let ((c (count v vals :test #'cell=)))
          (when (> c best-c) (setf best v best-c c)))))))

(defun near-chart-quotient-rows (cols target groups count)
  "Extract strict-majority quotient rows ((Z_0 ... Z_{k-1}) . Y_MODE) across COUNT chart groups,
omitting tied/ambiguous collision groups so :SELF synthesizes the uncorrupted majority regime law."
  (let ((n (length target))
        (rep (make-array count :initial-element nil))
        (buckets (make-array count :initial-element '()))
        (rows '()))
    (dotimes (r n)
      (let ((g (svref groups r)))
        (unless (svref rep g) (setf (svref rep g) r))
        (push (svref target r) (svref buckets g))))
    (dotimes (g count)
      (let ((r0 (svref rep g))
            (ys (svref buckets g)))
        (when (and r0 ys)
          (multiple-value-bind (ym mc) (modal-group-output ys)
            (when (and (> mc 0) (> (* 2 mc) (length ys)))
              (push (cons (mapcar (lambda (c) (svref c r0)) cols) ym) rows))))))
    (let ((clean (nreverse rows)))
      (when (and (>= (length clean) 3)
                 (cdr (remove-duplicates (mapcar #'cdr clean) :test #'cell=)))
        clean))))

(defun bb-abduce-near-chart-frame! (bb root &key (budget 45000) ledger)
  "Ask a deliberate level-crossing :SELF question on the sharpest untried near-chart under ROOT:
solve the clean quotient task Z -> Y_clean, lift M_1(X) = g(Z(X)) to ROOT, verify Kraft compression
via BB-ASK-EXPERIMENT, and publish M_1(X) as a (:FRAME :HORA) stone for HORA-PID residual repair."
  (let* ((eff-ledger (or ledger (and *search* (search-ledger *search*))))
         (entry (and bb root
                     (find-if (lambda (e)
                                (and (not (getf e :tried))
                                     (eq root (problem-root (getf e :problem)))))
                              (bb-near-charts bb)))))
    (unless entry (return-from bb-abduce-near-chart-frame! nil))
    (setf (getf entry :tried) t)
    (let* ((p (getf entry :problem))
           (zterms (getf entry :terms))
           (qrows (near-chart-quotient-rows (getf entry :cols) (problem-target p)
                                            (getf entry :groups) (getf entry :count))))
      (unless qrows (return-from bb-abduce-near-chart-frame! nil))
      (let* ((zvars (loop for zt in zterms for i from 0
                          collect (var (intern (format nil "%ZC~d" i) '#:lisploop2)
                                       (term-type zt))))
             (qtask (make-task :name 'why_near_chart :params zvars :returns (problem-type p)
                               :dataset (problem-dataset root) :rows qrows))
             (qprog (bb-ask-self bb qtask :budget budget :ledger eff-ledger
                                 :library *library* :max-size (min *max-size* 9)
                                 :use-evidence nil :tags '(:why :why-near-chart))))
        (when (and qprog (not (eq :const (term-kind qprog))))
          (let ((local-m1 (substitute-free qprog (mapcar #'cons zvars zterms)))
                (rvars (loop for (tm) in (problem-leaves root)
                             when (eq :var (term-kind tm)) collect tm)))
            (multiple-value-bind (r rtm) (lift-approx-to-root p local-m1)
              (when (valid-lifted-hora-term-p root rvars r rtm)
                (multiple-value-bind (base-bits vcols leaf-cols) (root-hora-context root)
                  (let ((gain (score-lifted-hora-stone root rtm vcols leaf-cols base-bits nil)))
                    (when gain
                      (bb-publish-frame bb root (problem-space root) rtm
                                        (max 1d0 (- base-bits gain))
                                        :subkind :hora :tags '(:why-near-chart))
                      (pushnew :near-chart-hora (bb-why-stages bb) :test #'eq)
                      rtm)))))))))))

(defun bb-candidate-stall-observables (root)
  "Up to 2 structural or *LIBRARY* homomorphism target observables w(Y) for a stalled ROOT."
  (let* ((tp (problem-type root))
         (wvar (var 'w tp))
         (out '()))
    (cond
      ((seq-type-p tp)
       (when (gethash 'length (kernel-opdefs *kernel*))
         (push (app 'length wvar) out)
         (when (and (seq-type-p (second tp)) (gethash 'at (kernel-opdefs *kernel*)))
           (push (app 'length (app 'at wvar (const 0 :int))) out)))
       (dolist (nm *library*)
         (when (>= (length out) 3) (return))
         (let ((op (find-op nm (list tp) nil)))
           (when (and op (member (op-res op) '(:int :bool) :test #'eq)
                      (or (not *use-scope-guards*) (entry-admitted-on-root-p root nm)))
             (push (app-op op (list wvar)) out)))))
      ((eq :int tp)
       (when (gethash 'mod (kernel-opdefs *kernel*))
         (push (app 'mod wvar (const 2 :int)) out))
       (when (gethash '< (kernel-opdefs *kernel*))
         (push (app '< wvar (const 0 :int)) out))))
    (let ((rev (nreverse out)))
      (subseq rev 0 (min 2 (length rev))))))

(defun bb-stage-live-observables-and-nouns! (bb root)
  "Pull newly abduced :L1-TERM / :L1-CONST nouns into existing shared banks in-place (entering
small leaves immediately when <= BANK-DONE) and attach/refresh dynamic Wake when eligible."
  (when (and bb *search*)
    (dolist (sh (search-banks *search*))
      (let ((bank (shared-bank sh))
            (p0 (or (find-if #'active-p (shared-problems sh))
                    (first (shared-problems sh))
                    (find sh (search-problems *search*) :key #'problem-shared :test #'eq))))
        (when p0
          (when (plusp (bb-pull-nouns-into-bank bb bank p0 :root root :include-root-consts t))
            (setf (shared-costs sh) '()))
          (when (and (bb-word-observables bb) (fboundp 'kw-refresh-bank-vbundle)
                     (or *use-wake* *library* (not (problem-target p0)) (kw-bank-state bank)))
            (let ((*blackboard* bb))
              (kw-refresh-bank-vbundle sh p0))))))))

(defun bb-has-untried-parked-fiber-p (bb root)
  (and bb root
       (some (lambda (e)
               (and (not (getf e :tried))
                    (eq root (problem-root (getf e :parent)))))
             (bb-parked-fibers bb))
       t))

(defun bb-has-pending-why-diagnostic-p (bb root frac budget)
  (and bb root
       (or (and (kernel-why-mechanism-enabled-p :near-chart-hora -50000000 root budget)
                (or (bb-has-untried-near-chart-p bb root)
                    (and *use-live-hora-repair* *use-hora-residuals*
                         (>= frac 0.35d0)
                         (not (member :why-chart-scan (bb-why-stages bb) :test #'eq)))))
           (and (>= frac 0.25d0)
                (bb-has-untried-parked-fiber-p bb root)
                (kernel-why-mechanism-enabled-p :why-fiber-sep -50000000 root budget))
           (and (>= frac 0.35d0)
                (not (member :why-obs (bb-why-stages bb) :test #'eq))
                (kernel-why-mechanism-enabled-p :why-obs -50000000 root budget)
                (progn
                  (when (and (null (bb-parked-laws bb))
                             (eq *use-laws* :auto) *use-symmetry*
                             (fboundp 'install-law-projection-watcher)
                             (fboundp 'root-homomorphism-eligible-p)
                             (root-homomorphism-eligible-p root))
                    (install-law-projection-watcher root))
                  (or (bb-parked-laws bb) (>= budget 400000)))))))

(defun bb-promote-parked-laws! (bb root ledger)
  (when (and (null (bb-parked-laws bb))
             (eq *use-laws* :auto) *use-symmetry*
             (fboundp 'install-law-projection-watcher)
             (fboundp 'root-homomorphism-eligible-p)
             (root-homomorphism-eligible-p root))
    (install-law-projection-watcher root))
  (let ((promoted nil) (pushed-types '()))
    (dolist (entry (shiftf (bb-parked-laws bb) '()))
      (destructuring-bind (p obs-w right-x col) entry
        (when (and (eq root (problem-root p)) (problem-target p) (values-only-p (problem-target p)))
          (let ((ocol (or col
                          (bb-ask-experiment bb obs-w (problem-space p)
                                             (list (cons 'w (problem-target p)))
                                             :fuel 4000 :ledger ledger :tags '(:why :parked-law)))))
            (when (and ocol (values-only-p ocol))
              (bb-publish-noun bb right-x :subkind :l1-term :space (problem-space p) :col ocol
                               :tags '(:abduced-invariant :parked-law))
              (bb-publish-observable bb obs-w :space (problem-space p) :type (problem-type p)
                                     :target ocol :tags (list :predictor right-x :parked-law t)
                                     :push nil)
              (pushnew (problem-type p) pushed-types :test #'equal)
              (setf promoted :parked-law))))))
    (dolist (itp pushed-types promoted)
      (bb-push-observable-to-open-banks! bb itp))))

(defun bb-ask-why-stalled! (bb root &key (budget 40000) ledger)
  "Deliberate stall-triggered & Minton-accounted diagnostic loop wired into ADVANCE-ANYTIME-PID:
   1. Near-chart Hora quotient abduction across ROOT and liftable exploded/fiber child banks;
   2. Reentrant :SELF shape-separator abduction on dep < 1 parked quotient-fiber subproblems;
   3. Zero-drag parked LAW-ROUTE homomorphism promotion + target-observable abduction pushed live."
  (unless (and bb root (plusp budget)) (return-from bb-ask-why-stalled! nil))
  (let ((eff-ledger (or ledger (and *search* (search-ledger *search*)))))
    ;; 1. Near-chart Hora quotient abduction
    (when (and *use-live-hora-repair* *use-hora-residuals*
               (kernel-why-mechanism-enabled-p :near-chart-hora -50000000 root budget))
      (unless (bb-has-untried-near-chart-p bb root)
        (bb-scan-bank-near-charts! bb root eff-ledger))
      (when (and (bb-has-untried-near-chart-p bb root) (>= budget 15000))
        (let ((m1 (or (bb-abduce-near-chart-frame! bb root :budget (min 45000 budget) :ledger eff-ledger)
                      (and (bb-has-untried-near-chart-p bb root) (>= budget 30000)
                           (bb-abduce-near-chart-frame! bb root :budget (floor budget 2) :ledger eff-ledger)))))
          (when m1 (return-from bb-ask-why-stalled! :near-chart-hora)))))
    ;; 2. Parked dep < 1 quotient-fiber shape-separator abduction
    (when (and (bb-has-untried-parked-fiber-p bb root)
               (>= budget 15000)
               (kernel-why-mechanism-enabled-p :why-fiber-sep -50000000 root budget))
      (pushnew :why-fiber-sep (bb-why-stages bb) :test #'eq)
      (let ((entry (find-if (lambda (e)
                              (and (not (getf e :tried))
                                   (eq root (problem-root (getf e :parent)))))
                            (bb-parked-fibers bb))))
        (when (and entry (fboundp 'reopen-parked-fiber-subproblem!)
                   (reopen-parked-fiber-subproblem! bb entry :budget (min 25000 budget)
                                                    :ledger eff-ledger))
          (return-from bb-ask-why-stalled! :why-fiber-sep))))
    ;; 3. Parked non-invertible homomorphism laws (O(1) Tier-1) + :SELF target-observable fallback (Tier-2)
    (when (and (not (member :why-obs (bb-why-stages bb) :test #'eq))
               (>= budget 15000)
               (kernel-why-mechanism-enabled-p :why-obs -50000000 root budget)
               (problem-target root)
               (values-only-p (problem-target root)))
      (push :why-obs (bb-why-stages bb))
      (let ((found (bb-promote-parked-laws! bb root eff-ledger)))
        (when (and (null found) (>= budget 20000))
          (let ((cands (bb-candidate-stall-observables root)))
            (dolist (obs cands)
              (when (bb-abduce-target-observable!
                     bb root obs :budget (min 12000 (floor budget (max 1 (length cands))))
                     :ledger eff-ledger :require-non-constant t)
                (setf found :observable)))))
        (when found (bb-stage-live-observables-and-nouns! bb root))
        found))))

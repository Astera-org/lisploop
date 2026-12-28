(in-package #:lisploop2)

;;; A kernel: the tables that outlive a search.
;;;
;;; What the kernel knows, apart from the state of the one search in hand, is in one KERNEL: the
;;; operators that are defined, the terms that have been built, and a few counts. *KERNEL* is the
;;; kernel in force, and every function of this directory reads its tables through it. (Until
;;; the owner's ruling of 2 December 2026 each table was a variable of the process, so a process
;;; had one kernel and no more.)
;;;
;;; Two kernels share nothing that either of them changes. So a piece of code can bind *KERNEL*
;;; to a kernel of its own (FRESH-KERNEL), define functions and build terms there, and leave the
;;; kernel it came from as it was; and two threads that each bind a kernel of their own do not
;;; disturb each other. A term belongs to the kernel it was built in: "two terms are the same
;;; term exactly when they are EQ" holds within one kernel, and a term must not be handed from
;;; one kernel to another.
;;;
;;; The state of one search is the other struct of this kind, SEARCH-STATE (synth.lisp).

;;; The table that stores each term once. It holds its terms weakly: a term stays in it for as
;;; long as something else refers to the term, and is dropped when nothing does. Without that
;;; the table keeps the smallest term of every class of every bank ever made, and a process
;;; that solves many tasks runs out of memory.
;;;
;;; The table has its own hash function. The key of an application is the list of the
;;; operator's number and its arguments' numbers, and the hash that comes with EQUALP reads only
;;; the first four elements of a list. Every application of a three-argument operator that
;;; differed only in its last argument then fell in one chain: on a spec that calls a
;;; two-argument function, 57% of the run was spent comparing keys.
(defun term-key-hash (key)
  (let ((h (sxhash (first key))))
    (dolist (e (rest key) h)
      (setf h (sb-int:mix h (if (typep e 'fixnum) (sxhash e) (sb-int:psxhash e)))))))

(defun make-term-table ()
  (make-hash-table :test 'equalp :hash-function #'term-key-hash :weakness :value))

(defvar *use-jit-pid* t
  "Compilation policy: T = closed-loop Tier-0 -> Tier-1 -> Tier-2 JIT-PID + OSR;
NIL = pure Tier-0 EV interpreter (theta = infinity); :EAGER = eager SBCL COMPILE (theta = 0).")

(defstruct (pid (:constructor make-pid (&key (kp 0.6d0) (ki 0.15d0) (kd 0.25d0) (cap 3.0d0))))
  "Discrete closed-loop PID controller with integral anti-windup for anytime search adaptation."
  (kp 0.6d0 :type double-float)
  (ki 0.15d0 :type double-float)
  (kd 0.25d0 :type double-float)
  (cap 3.0d0 :type double-float)
  (int 0d0 :type double-float)
  (prev 0d0 :type double-float)
  (has-prev nil :type boolean)
  (out 0d0 :type double-float))

(defun pid-update (ctrl err &optional (lo -1d0) (hi 2d0))
  "Advance discrete PID controller CTRL on scalar error ERR, clamping output to [LO, HI]."
  (let* ((e (float err 1d0))
         (d (if (pid-has-prev ctrl) (- e (pid-prev ctrl)) 0d0))
         (ni (max (- (pid-cap ctrl)) (min (pid-cap ctrl) (+ (pid-int ctrl) e))))
         (u (+ (* (pid-kp ctrl) e) (* (pid-ki ctrl) ni) (* (pid-kd ctrl) d))))
    (setf (pid-int ctrl) ni
          (pid-prev ctrl) e
          (pid-has-prev ctrl) t
          (pid-out ctrl) (max (float lo 1d0) (min (float hi 1d0) u)))))

(defstruct (jit-state (:conc-name jit-))
  "Per-kernel micro-macro JIT telemetry and closed-loop ski-rental threshold state."
  (threshold 1800d0 :type double-float)
  (base-threshold 1800d0 :type double-float)
  (ev-cells 0 :type fixnum)
  (fast-cells 0 :type fixnum)
  (native-cells 0 :type fixnum)
  (compiles 0 :type fixnum)
  (osr-swaps 0 :type fixnum)
  (win-interp-cells 0 :type fixnum)
  (win-native-cells 0 :type fixnum)
  (win-compile-cost 0 :type fixnum)
  (recent-entries '())
  (pid (make-pid :kp 0.55d0 :ki 0.15d0 :kd 0.25d0 :cap 2.0d0)))

(defstruct (kernel (:constructor %make-kernel))
  ;; the operators (ops.lisp)
  (opdefs (make-hash-table :test 'eq))     ; name -> list of definitions, one per overload
  (ops (make-hash-table :test 'equal))     ; (name . argument types) -> operator
  (op-count 0 :type fixnum)
  (versions (make-hash-table :test 'eq))   ; name -> how many times the operator has been defined
  ;; the terms (terms.lisp)
  (terms (make-term-table))                ; the key of a term -> the term
  (term-count 0 :type fixnum)
  ;; the spaces (store.lisp): the number given to the last one made
  (space-count 0 :type fixnum)
  ;; Tallies over every search made in this kernel. A gate sets them to zero and reads them.
  (offers-refused 0)             ; terms that a route offered and that did not meet their requirement
  ;; Candidates put off to a later pass, answers found between two passes of the level below
  ;; them, and answers found before the level below them was enumerated at all (synth.lisp).
  (defer-counts (list 0 0 0))
  ;; Candidates that the verb tables excluded, candidates compared, and answers that the tables
  ;; had excluded and the fallback found (vocab.lisp, synth.lisp).
  (label-counts (list 0 0 0))
  ;; Laws that the law route saw, laws that it could solve for the wanted value, and terms so
  ;; found that met their requirement (law.lisp).
  (law-counts (list 0 0 0))
  ;; the ledger of the last SOLVE-TASK, for reading its work by kind
  last-ledger
  ;; Dual-representation *LIBRARY* entries (compiled forward native closures + inspectable ASTs +
  ;; Stage 3 compiled scope guards) and cross-task search policy/memo tables
  ;; (library.lisp, reflect.lisp, synth.lisp; docs/coarsening_physics_and_biology.md §4.2-§4.4).
  ;; Kept per-kernel so FRESH-KERNEL and worker threads share no mutable tables.
  (library-entries (make-hash-table :test 'eq))
  (route-policy (make-hash-table :test 'equal))
  (problem-memo (make-hash-table :test 'eql))
  ;; Stage 2 (P2 & P5): relational :TRIALS and version-tracked :INSTANCES catalogs, plus
  ;; head-indexed conditional SIMP rewrite rules and SIMPNF body deduplication table.
  (trials (make-array 0 :adjustable t :fill-pointer 0))
  (instances (make-hash-table :test 'equal))
  (instance-work 0 :type fixnum)
  (simp-rules (make-hash-table :test 'eq))
  (reflect-rules (make-hash-table :test 'eq))
  (fnval-pools (make-hash-table :test 'equal))
  (simp-bodies (make-hash-table :test 'equal))
  ;; Stage 3 (§6.3 #1-2): Stage-0 polymorphic HOF combinators available to P4a PULLBACK-AST-FIBER.
  (prelude-hofs '())
  ;; Stage 5 (§7.2 #7, §8.1 #1): 1-WL indexed, VERIFY-SPACE-MAP-certified unsat conflict motifs.
  (conflict-motifs '())
  ;; Per-kernel Tier-2 native compiled term cache and Tier-1 adaptive de-Bruijn vector caches (eval.lisp).
  (compiled-terms (make-hash-table :test 'equal))
  (fast-terms (make-hash-table :test 'equal))
  (fast-term-l1 (make-hash-table :test 'equal))
  (jit-state (make-jit-state))
  ;; Per-mechanism Minton (saved - spent) utility accounting for stall-triggered WHY-PID expansions.
  (why-utility (make-hash-table :test 'eq))
  ;; Self-synthesized executable :MESSAGES admission policy learned over RECORD-MESSAGES-SPACE.
  (message-policy nil))

(defmethod print-object ((k kernel) stream)
  (print-unreadable-object (k stream :type t :identity t)
    (format stream "ops=~d terms=~d" (kernel-op-count k) (kernel-term-count k))))

(defvar *kernel* (%make-kernel) "The kernel in force.")

(declaim (ftype function subkind-code problem-n))

(defun kernel-message-policy-admits-p (mech &optional root budget)
  "Evaluate the kernel's self-synthesized :MESSAGES policy on (SUBKIND, ROWS, BITS) before
posing diagnostic mechanism MECH on ROOT; defaults to T when no policy is installed or on fault."
  (let ((pol (kernel-message-policy *kernel*)))
    (if (or (null pol) (null root))
        t
        (let* ((fn (getf pol :fn))
               (sk (if (fboundp 'subkind-code) (subkind-code mech) 0))
               (rows (if (fboundp 'problem-n) (problem-n root) 0))
               (bits (round (* 100d0 (float (or budget 0) 1d0))))
               (*spent* 0) (*fuel* 500))
          (let ((ans (ignore-errors (funcall fn sk rows bits))))
            (not (null ans)))))))

(defun kernel-why-mechanism-enabled-p (mech &optional (floor -50000000) root budget)
  (and (>= (gethash mech (kernel-why-utility *kernel*) 0) floor)
       (kernel-message-policy-admits-p mech root budget)))

(defun update-kernel-why-utility! (mech delta)
  (incf (gethash mech (kernel-why-utility *kernel*) 0) delta))
(defvar *vocabulary* nil "The vocabulary that a search may read, or nil.")
(defvar *label-mode* nil)
(defvar *use-wake* nil
  "When true and *VOCABULARY* (with a nondegenerate VBUNDLE) and *LIBRARY* are in force without a
1-step *LABEL-MODE* or (*DEFER-MODE* :LABELS) override, use the multi-step wake-sleep store.")

(defstruct word
  seq-term seq-cells
  int-term int-cells
  (by-type '()))

(defstruct vocabulary
  words tables library
  (fast (make-hash-table :test 'eq))
  vbundle cells seconds notes)

(defun reset-tallies (&optional (kernel *kernel*))
  "Set the tallies of KERNEL back to zero."
  (setf (kernel-offers-refused kernel) 0
        (kernel-defer-counts kernel) (list 0 0 0)
        (kernel-label-counts kernel) (list 0 0 0)
        (kernel-law-counts kernel) (list 0 0 0))
  kernel)

(defun copy-table (table &optional (copy-value #'identity))
  "A table with TABLE's keys, each holding COPY-VALUE of TABLE's value."
  (let ((copy (make-hash-table :test (hash-table-test table) :size (max 16 (hash-table-count table)))))
    (maphash (lambda (key value) (setf (gethash key copy) (funcall copy-value value))) table)
    copy))

(defvar *reintern-kernel-hook* nil
  "Hook bound by evidence.lisp to re-intern parent TERM structs into a child FRESH-KERNEL (IRAE.md §10.1 #1).")

(defun copy-shareable-compiled-terms (table)
  "Copy kernel-independent alpha-canonical (:DB / :LAM-DB) native closures into a child kernel."
  (let ((copy (make-hash-table :test 'equal :size (max 16 (hash-table-count table)))))
    (maphash (lambda (key fn)
               (when (and (consp key) (member (first key) '(:db :lam-db) :test #'eq))
                 (setf (gethash key copy) fn)))
             table)
    copy))

(defun fresh-kernel (&optional (from *kernel*))
  "A kernel that starts with every operator that is defined in FROM, and with no terms. What is
defined in it afterwards is not defined in FROM, and the other way round. Its terms are numbered
on from FROM's, so that no term built in it has the number of a term that a definition copied
from FROM holds."
  (let ((fresh (%make-kernel :opdefs (copy-table (kernel-opdefs from))
                             :ops (copy-table (kernel-ops from))
                             :op-count (kernel-op-count from)
                             :versions (copy-table (kernel-versions from))
                             :term-count (kernel-term-count from)
                             :space-count (kernel-space-count from)
                             ;; Entries are annotated in place (guards, AST caches), so each kernel has its own.
                             :library-entries (copy-table (kernel-library-entries from) #'fork-entry)
                             :trials (let* ((src (kernel-trials from)) (n (length src))
                                            (dst (make-array n :adjustable t :fill-pointer n)))
                                       (replace dst src))
                             :instances (copy-table (kernel-instances from))
                             :instance-work (kernel-instance-work from)
                             :simp-rules (copy-table (kernel-simp-rules from) #'copy-list)
                             :reflect-rules (copy-table (kernel-reflect-rules from) #'copy-list)
                             :simp-bodies (copy-table (kernel-simp-bodies from))
                             :prelude-hofs (mapcar #'fork-entry (kernel-prelude-hofs from))
                             :conflict-motifs (copy-list (kernel-conflict-motifs from))
                             :compiled-terms (copy-shareable-compiled-terms (kernel-compiled-terms from))
                             :jit-state (make-jit-state)
                             :why-utility (copy-table (kernel-why-utility from))
                             :message-policy (copy-list (kernel-message-policy from)))))
    (when *reintern-kernel-hook* (funcall *reintern-kernel-hook* fresh))
    fresh))

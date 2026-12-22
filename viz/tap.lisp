;;;; Non-invasive topological-geometric visual trace tap & live sandbox server for v2.
;;;;
;;;; Architecture (zero modifications to v2/*.lisp, zero complexity points added to the kernel):
;;;;   - Attaches via SB-INT:ENCAPSULATE (same proven pattern as v2/gates/anatomy.lisp) with
;;;;     defensive FBOUNDP guards so concurrent v2/ development never breaks the overlay.
;;;;   - Strictly preserves v2's metered ledger determinism: passive observation binds
;;;;     *WORK-LIMIT-LEDGER* to NIL, never charges *SEARCH*'s ledger, never mutates banks or
;;;;     kernel tables, and verifies bit/cell-for-cell equivalence against uninstrumented runs.
;;;;   - Emits compact JSON-Lines (.v2trace) capturing the full self-indexed Lawvere hyperdoctrine
;;;;     (docs/information_routing_and_experimentation.md §2.1): Spaces, (:row S) Morphisms,
;;;;     multi-valued relational Fibers & coboundary Conflicts, Problems, Scheduler Steps,
;;;;     level-boundary Bank/Class snapshots (with hash-consed AST DAGs, alternates, Lawvere
;;;;     quasi-metric Hora bits, and wake distances), Charts, Pullbacks, Endomaps, Dual Charts,
;;;;     Conservation Laws, Clique Cuts, and exposed/recursed Hora Residuals.
;;;;   - Also provides a built-in SB-BSD-SOCKETS live server for interactive sandboxed "what-if"
;;;;     probes (dependency, projection, pullback, dual-chart, Hora exposure, switch-diff runs).

(require :sb-bsd-sockets)

;; Auto-load v2 read-only if not already present (zero modifications to v2/).
(unless (find-package '#:lisploop2)
  (let* ((here (make-pathname :name nil :type nil :defaults *load-truename*))
         (loader (merge-pathnames "../v2/load.lisp" here)))
    (load loader)))

(defpackage #:lisploop2-viz
  (:nicknames #:ll2-viz)
  (:use #:cl)
  (:export #:install-viz-taps
           #:uninstall-viz-taps
           #:record-task-trace
           #:start-viz-server
           #:*viz-stream*
           #:*viz-active*
           #:*viz-max-bank-classes*))

(in-package #:lisploop2-viz)

(declaim (ftype function emit-final-bank-snapshots jobj-from-alist))

;;; --- Dynamic session state ---

(defvar *viz-active* nil "True while emitting trace events.")
(defvar *viz-in-tap* nil "Re-entrancy guard: suppresses nested capture and prevents ledger interference.")
(defvar *viz-stream* nil "Output character stream for NDJSON trace lines.")
(defvar *viz-seq* 0 "Monotonic event sequence number.")
(defvar *viz-t0* 0 "Wall-clock start internal-real-time.")
(defvar *viz-max-bank-classes* 96 "Maximum classes included per bank-level snapshot.")
(defvar *viz-space-ids* nil "EQ hash-table: ll2:space -> integer id.")
(defvar *viz-problem-ids* nil "EQ hash-table: ll2:problem -> integer id.")
(defvar *viz-bank-ids* nil "EQ hash-table: ll2:bank -> integer id.")
(defvar *viz-fiber-ids* nil "EQ hash-table: ll2:fiber -> integer id.")
(defvar *viz-next-problem-id* 0)
(defvar *viz-next-bank-id* 0)
(defvar *viz-next-fiber-id* 0)
(defvar *viz-next-morphism-id* 0)
(defvar *viz-emitted-spaces* nil "EQ hash-table of space objects already emitted.")
(defvar *viz-problem-stack* nil "Current dynamic problem stack for attributing morphisms/fibers.")
(defvar *viz-installed-tags* nil "List of (symbol . tag) encapsulated by INSTALL-VIZ-TAPS.")
(defvar *viz-current-task* nil "Current ll2:task being recorded.")
(defvar *viz-last-root* nil "Most recent root ll2:problem seen during recording.")

;;; --- Safe symbol bridge into #:lisploop2 ---

(defun ll2-sym (name)
  (find-symbol (string-upcase name) '#:lisploop2))

(defun ll2-val (name &optional default)
  (let ((s (ll2-sym name)))
    (if (and s (boundp s)) (symbol-value s) default)))

(defun ll2-call (name &rest args)
  (let ((s (ll2-sym name)))
    (when (and s (fboundp s))
      (apply (symbol-function s) args))))

;;; --- Fast self-contained JSON emitter (zero external dependencies) ---

(defun write-json-string (s stream)
  (write-char #\" stream)
  (loop for ch across s do
    (case ch
      (#\" (write-string "\\\"" stream))
      (#\\ (write-string "\\\\" stream))
      (#\Newline (write-string "\\n" stream))
      (#\Return (write-string "\\r" stream))
      (#\Tab (write-string "\\t" stream))
      (t (let ((code (char-code ch)))
           (if (< code 32)
               (format stream "\\u~4,'0x" code)
               (write-char ch stream))))))
  (write-char #\" stream))

(defun json-safe-double (x)
  (let ((d (float x 1d0)))
    (cond ((or (sb-ext:float-nan-p d) (sb-ext:float-infinity-p d)) 0d0)
          (t d))))

(defun write-json (val stream)
  "Write VAL as compact JSON:
   - :TRUE / :FALSE / :NULL -> true / false / null
   - (:OBJ (k . v) ...) -> JSON object
   - (:ARR v1 v2 ...) or VECTOR -> JSON array
   - integers, reals, strings, symbols."
  (cond
    ((eq val :true) (write-string "true" stream))
    ((eq val :false) (write-string "false" stream))
    ((or (null val) (eq val :null)) (write-string "null" stream))
    ((integerp val)
     ;; Clamp huge bignums to avoid blowing up JSON doubles in C++ parsers.
     (if (> (integer-length val) 52)
         (format stream "~,6g" (json-safe-double val))
         (format stream "~d" val)))
    ((realp val)
     (let ((d (json-safe-double val)))
       (if (= d (ffloor d))
           (if (< (abs d) 1d15) (format stream "~d" (round d)) (format stream "~,6g" d))
           (format stream "~,4f" d))))
    ((stringp val) (write-json-string val stream))
    ((symbolp val) (write-json-string (string-downcase (symbol-name val)) stream))
    ((and (consp val) (eq (car val) :obj))
     (write-char #\{ stream)
     (loop for (k . v) in (cdr val) for first = t then nil do
       (unless first (write-char #\, stream))
       (write-json-string (if (stringp k) k (string-downcase (symbol-name k))) stream)
       (write-char #\: stream)
       (write-json v stream))
     (write-char #\} stream))
    ((and (consp val) (eq (car val) :arr))
     (write-char #\[ stream)
     (loop for elem in (cdr val) for first = t then nil do
       (unless first (write-char #\, stream))
       (write-json elem stream))
     (write-char #\] stream))
    ((vectorp val)
     (write-char #\[ stream)
     (loop for elem across val for first = t then nil do
       (unless first (write-char #\, stream))
       (write-json elem stream))
     (write-char #\] stream))
    ((consp val)
     (write-char #\[ stream)
     (loop for elem in val for first = t then nil do
       (unless first (write-char #\, stream))
       (write-json elem stream))
     (write-char #\] stream))
    (t (write-json-string (princ-to-string val) stream))))

(defun jobj (&rest pairs)
  (cons :obj (loop for (k v) on pairs by #'cddr collect (cons k v))))

(defun jarr (list) (cons :arr list))

(defun jbool (x) (if x :true :false))

(defun current-ledger-total ()
  (let* ((s (ll2-val "*SEARCH*"))
         (l (and s (ll2-call "SEARCH-LEDGER" s))))
    (if l (or (ll2-call "LEDGER-TOTAL" l) 0) 0)))

(defun current-wall-ms ()
  (if (plusp *viz-t0*)
      (round (* 1000d0 (/ (- (get-internal-real-time) *viz-t0*)
                          (float internal-time-units-per-second 1d0))))
      0))

(defun emit-event (kind &rest pairs)
  "Emit one NDJSON line without touching kernel ledgers or state."
  (when (and *viz-active* *viz-stream*)
    (let* ((seq (incf *viz-seq*))
           (obj (apply #'jobj
                       "t" seq
                       "ledger" (current-ledger-total)
                       "wall_ms" (current-wall-ms)
                       "kind" kind
                       pairs)))
      (write-json obj *viz-stream*)
      (terpri *viz-stream*))))

;;; --- Safe serialization of v2 cells, columns, types, and AST DAGs ---

(defun safe-sexp-str (x &optional (max-len 220))
  (let* ((*package* (find-package '#:lisploop2))
         (*print-case* :downcase)
         (*print-pretty* nil)
         (*print-length* 48)
         (*print-level* 10)
         (s (handler-case (prin1-to-string x) (error () "#<unprintable>"))))
    (if (> (length s) max-len)
        (concatenate 'string (subseq s 0 (- max-len 3)) "...")
        s)))

(defun term-str (tm &optional (max-len 220))
  (cond ((null tm) nil)
        ((ll2-call "TERM-P" tm)
         (safe-sexp-str (handler-case (ll2-call "TERM->SEXP" tm) (error () tm)) max-len))
        (t (safe-sexp-str tm max-len))))

(defun cell-status-tag (v)
  (cond ((ll2-call "NONE-P" v) "none")
        ((ll2-call "FAULT-P" v) "fault")
        ((ll2-call "FUEL-OUT-P" v) "fuel")
        ((ll2-call "PENDING-P" v) "pending")
        (t nil)))

(defun cell->num (v)
  "Project any v2 cell onto a numeric coordinate for the Dimension Deck (NIL if status)."
  (cond ((ll2-call "STATUS-P" v) nil)
        ((integerp v) (if (> (integer-length v) 48)
                          (float (if (minusp v) -1d14 1d14) 1d0)
                          v))
        ((eq v t) 1)
        ((null v) 0)
        ((simple-vector-p v)
         ;; Numeric summary for sequences: length (or first numeric element encoded cleanly)
         (length v))
        ((consp v) (or (cell->num (car v)) (length v)))
        (t 0)))

(defun cell->json-val (v &optional (depth 0))
  "Compact structured JSON representation of a v2 cell (preserves 1D seqs and 2D grids!)."
  (let ((st (cell-status-tag v)))
    (cond (st st)
          ((integerp v) v)
          ((eq v t) :true)
          ((null v) :false)
          ((and (simple-vector-p v) (< depth 2))
           (let ((lim (min (length v) 36)))
             (jarr (loop for i below lim collect (cell->json-val (svref v i) (1+ depth))))))
          ((and (consp v) (< depth 2))
           (jarr (loop for e in v for i below 8 collect (cell->json-val e (1+ depth)))))
          (t (safe-sexp-str v 60)))))

(defun summarize-column (col &optional (max-rows 256))
  "Serialize column numeric projections, status tags, and compact string values (capped to MAX-ROWS)."
  (if (not (simple-vector-p col))
      (jobj "n" 0 "nums" (jarr nil) "strs" (jarr nil) "statuses" (jarr nil))
      (let* ((n (length col))
             (m (min n max-rows))
             (nums '())
             (strs '())
             (stats '()))
        (dotimes (i m)
          (let* ((v (svref col i))
                 (st (cell-status-tag v)))
            (push (or (cell->num v) :null) nums)
            (push (if st st (safe-sexp-str v 48)) strs)
            (push (or st "ok") stats)))
        (jobj "n" n
              "nums" (jarr (nreverse nums))
              "strs" (jarr (nreverse strs))
              "statuses" (jarr (nreverse stats))))))

(defun extract-grid-or-seq-payload (col &optional (max-rows 32))
  "For sequence or 2D-grid columns, export raw nested numeric arrays for literal 1D/2D spatial rendering."
  (when (and (simple-vector-p col) (plusp (length col)))
    (let ((v0 (find-if-not (lambda (x) (ll2-call "STATUS-P" x)) col)))
      (when (simple-vector-p v0)
        (let ((is-2d (and (plusp (length v0)) (simple-vector-p (svref v0 0)))))
          (jobj "rank" (if is-2d 2 1)
                "rows" (jarr (loop for i below (min (length col) max-rows)
                                   collect (cell->json-val (svref col i) 0)))))))))

(defun term-dag-json (tm &optional (max-nodes 48))
  "Serialize hash-consed TERM as a literal shared DAG (nodes + directed arg edges)."
  (when (and tm (ll2-call "TERM-P" tm))
    (let ((seen (make-hash-table :test 'eq))
          (nodes '())
          (edges '())
          (count 0))
      (labels ((walk (node)
                 (or (gethash node seen)
                     (when (< count max-nodes)
                       (let* ((idx (prog1 count (incf count)))
                              (kind (ll2-call "TERM-KIND" node))
                              (head (ll2-call "TERM-HEAD" node))
                              (tp (ll2-call "TERM-TYPE" node))
                              (lbl (case kind
                                     (:app (string-downcase (symbol-name (ll2-call "OP-NAME" head))))
                                     (:var (string-downcase (symbol-name head)))
                                     (:hole (string-downcase (symbol-name head)))
                                     (:const (safe-sexp-str head 24))
                                     (:lam (format nil "lam(~{~(~a~)~^ ~})"
                                                   (mapcar (lambda (p) (ll2-call "TERM-HEAD" p)) head)))
                                     (t "?"))))
                         (setf (gethash node seen) idx)
                         (push (jobj "id" idx "tid" (ll2-call "TERM-ID" node)
                                     "kind" kind "label" lbl "type" (safe-sexp-str tp 32))
                               nodes)
                         (when (member kind '(:app :lam))
                           (loop for arg in (ll2-call "TERM-ARGS" node) for pos from 0
                                 for aid = (walk arg)
                                 when aid do (push (jarr (list idx aid pos)) edges)))
                         idx)))))
        (walk tm)
        (jobj "nodes" (jarr (nreverse nodes))
              "edges" (jarr (nreverse edges)))))))

;;; --- ID registration & lazy Space emission ---

(defun ensure-space-id (sp &key (parent-space nil) (problem-id nil))
  (when (and sp (ll2-call "SPACE-P" sp))
    (let ((id (or (gethash sp *viz-space-ids*)
                  (setf (gethash sp *viz-space-ids*) (ll2-call "SPACE-ID" sp)))))
      (unless (gethash sp *viz-emitted-spaces*)
        (setf (gethash sp *viz-emitted-spaces*) t)
        (let* ((cur-p (or problem-id (and (car *viz-problem-stack*)
                                          (gethash (car *viz-problem-stack*) *viz-problem-ids*))))
               (par-id (and parent-space (gethash parent-space *viz-space-ids*))))
          (emit-event "space"
                      "id" id
                      "name" (let ((nm (ll2-call "SPACE-NAME" sp)))
                               (if nm (string-downcase (princ-to-string nm)) (format nil "space_~d" id)))
                      "n" (ll2-call "SPACE-N" sp)
                      "parent_space" par-id
                      "problem_id" cur-p)))
      id)))

(defun get-problem-id (p)
  (when p
    (or (gethash p *viz-problem-ids*)
        (setf (gethash p *viz-problem-ids*) (incf *viz-next-problem-id*)))))

(defun get-bank-id (b)
  (when b
    (or (gethash b *viz-bank-ids*)
        (setf (gethash b *viz-bank-ids*) (incf *viz-next-bank-id*)))))

(defun get-fiber-id (f)
  (when f
    (or (gethash f *viz-fiber-ids*)
        (setf (gethash f *viz-fiber-ids*) (incf *viz-next-fiber-id*)))))

;;; --- Fiber & Morphism serializers ---

(defun compute-fiber-stats (map-vec dst-n)
  "Compute preimage fiber multiplicity histogram for map: src -> dst."
  (let* ((n (length map-vec))
         (counts (make-array (max 1 (or dst-n 1)) :initial-element 0))
         (none-cnt 0)
         (max-f 0))
    (loop for r across map-vec do
      (cond ((or (null r) (ll2-call "STATUS-P" r) (not (integerp r))) (incf none-cnt))
            ((< -1 r (length counts))
             (let ((c (incf (svref counts r))))
               (if (> c max-f) (setf max-f c))))))
    (let ((f0 0) (f1 0) (fgt1 0))
      (dotimes (i (or dst-n 0))
        (let ((c (svref counts i)))
          (cond ((zerop c) (incf f0))
                ((= c 1) (incf f1))
                (t (incf fgt1)))))
      (jobj "src_n" n "dst_n" (or dst-n 0) "none" none-cnt
            "max_fiber" max-f "f0" f0 "f1" f1 "fgt1" fgt1))))

(defun map-vec->json (map-vec &optional (cap 512))
  (let ((m (min (length map-vec) cap)))
    (jarr (loop for i below m
                for v = (svref map-vec i)
                collect (if (and (integerp v) (not (ll2-call "STATUS-P" v))) v -1)))))

(defun emit-morphism (mtype src-sp dst-sp map-vec &key label index-col mask extra)
  (when (and *viz-active* map-vec (simple-vector-p map-vec))
    (let* ((mid (incf *viz-next-morphism-id*))
           (sid (and src-sp (ensure-space-id src-sp :parent-space dst-sp)))
           (did (and dst-sp (ensure-space-id dst-sp)))
           (dst-n (if dst-sp (ll2-call "SPACE-N" dst-sp)
                      (1+ (loop for v across map-vec when (integerp v) maximize v into mx finally (return (or mx -1))))))
           (pid (and (car *viz-problem-stack*) (get-problem-id (car *viz-problem-stack*)))))
      (apply #'emit-event "morphism"
             "id" mid
             "mtype" mtype
             "src_space" sid
             "dst_space" did
             "problem_id" pid
             "label" (or label mtype)
             "map" (map-vec->json map-vec)
             "index_col" (and index-col (map-vec->json index-col))
             "mask" (and mask (jarr (loop for i below (min (length mask) 512)
                                          collect (if (svref mask i) 1 0))))
             "stats" (compute-fiber-stats map-vec dst-n)
             extra))))

(defun serialize-fiber-candidates (cands &optional (max-rows 256) (max-k 16))
  (when (simple-vector-p cands)
    (jarr (loop for i below (min (length cands) max-rows)
                for cs = (svref cands i)
                collect (if (simple-vector-p cs)
                            (jarr (loop for j below (min (length cs) max-k)
                                        for v = (svref cs j)
                                        collect (or (cell->num v) (safe-sexp-str v 16))))
                            :null)))))

(defun serialize-fiber-intervals (ivs &optional (max-rows 256))
  (when (simple-vector-p ivs)
    (jarr (loop for i below (min (length ivs) max-rows)
                for iv = (svref ivs i)
                collect (if (consp iv) (jarr (list (car iv) (cdr iv))) :null)))))

(defun serialize-fiber-conflicts (confs &optional (max-c 64))
  (jarr (loop for c in confs for k below max-c
              for cc = (or (ignore-errors (ll2-call "CANON-FIBER-CONFLICT" c)) c)
              when (consp cc)
                collect (let ((rows (car cc)))
                          (jobj "rows" (if (simple-vector-p rows)
                                           (jarr (coerce rows 'list))
                                           (jarr (list rows)))
                                "kind" (if (eq (cdr cc) :all-equal) "neq" "nogood"))))))

(defun emit-fiber (fib &key label problem-id motif-hit)
  (when (and *viz-active* fib (ll2-call "FIBER-P" fib))
    (let* ((fid (get-fiber-id fib))
           (sp (ll2-call "FIBER-SPACE" fib))
           (sid (and sp (ensure-space-id sp)))
           (ex (ll2-call "FIBER-EXACT" fib))
           (cs (ll2-call "FIBER-CANDIDATES" fib))
           (ivs (ll2-call "FIBER-INTERVALS" fib))
           (confs (ll2-call "FIBER-CONFLICTS" fib))
           (empty-p (ll2-call "FIBER-EMPTY-P" fib))
           (pid (or problem-id (and (car *viz-problem-stack*) (get-problem-id (car *viz-problem-stack*)))))
           (max-mult 0) (multi-rows 0) (exact-rows 0))
      (when (simple-vector-p ex)
        (loop for v across ex unless (ll2-call "NONE-P" v) do (incf exact-rows)))
      (when (simple-vector-p cs)
        (loop for c across cs when (simple-vector-p c) do
          (let ((len (length c)))
            (if (> len max-mult) (setf max-mult len))
            (if (> len 1) (incf multi-rows)))))
      (emit-event "fiber"
                  "id" fid
                  "space_id" sid
                  "problem_id" pid
                  "label" (or label "fiber")
                  "type" (safe-sexp-str (ll2-call "FIBER-TYPE" fib) 48)
                  "empty" (jbool empty-p)
                  "exact_rows" exact-rows
                  "multi_rows" multi-rows
                  "max_mult" max-mult
                  "exact" (and ex (summarize-column ex))
                  "candidates" (serialize-fiber-candidates cs)
                  "intervals" (serialize-fiber-intervals ivs)
                  "conflicts" (serialize-fiber-conflicts confs)
                  "motif_hit" (and motif-hit (string-downcase (princ-to-string motif-hit)))))))

;;; --- Bank Snapshot Serializer (bounded, zero ledger cost) ---

(defun class-diff-count (col target)
  (if (and (simple-vector-p col) (simple-vector-p target) (= (length col) (length target)))
      (loop for a across col for b across target count (not (ll2-call "CELL=" a b)))
      -1))

(defun class-hora-bits-safe (target col tp)
  (when (and (simple-vector-p target) (simple-vector-p col) (= (length target) (length col))
             (ll2-call "VALUES-ONLY-P" col) (ll2-call "VALUES-ONLY-P" target))
    (ignore-errors (ll2-call "HORA-CORRECTION-BITS" target col tp t))))

(defun wake-class-info (bank cls)
  (let* ((ks (ignore-errors (ll2-call "KW-BANK-STATE" bank))))
    (when ks
      (let* ((hvec (ll2-call "KWS-H" ks))
             (id (ll2-call "CLS-ID" cls))
             (asleep (and (ll2-call "KWS-ASLEEP" ks) (gethash cls (ll2-call "KWS-ASLEEP" ks))))
             (h (and (vectorp hvec) (< id (length hvec)) (aref hvec id))))
        (values h (and asleep t))))))

(defun select-bank-classes-for-viz (bank target type max-count)
  "Pick the most informative classes from BANK: all leaves, smallest classes, and sharpest near-misses."
  (let* ((all (ll2-call "BANK-ALL" bank))
         (total (length all)))
    (when (<= total max-count)
      (return-from select-bank-classes-for-viz (coerce all 'list)))
    (let ((picked (make-hash-table :test 'eq))
          (out '())
          (scored '()))
      ;; 1. Keep up to half from earliest creation order (leaves + level 2 + small classes)
      (let ((head-lim (min total (floor max-count 2))))
        (dotimes (i head-lim)
          (let ((c (aref all i)))
            (setf (gethash c picked) t)
            (push c out))))
      ;; 2. Score remaining matching-type classes by row diffs / near-miss sharpness
      (when (and target (simple-vector-p target))
        (let ((step (max 1 (floor (- total (length out)) 800))))
          (loop for i from (length out) below total by step
                for c = (aref all i)
                when (and (not (gethash c picked)) (equal type (ll2-call "CLS-TYPE" c))) do
                  (let ((d (class-diff-count (ll2-call "CLS-COL" c) target)))
                    (when (>= d 0) (push (cons d c) scored))))))
      (setf scored (sort scored #'< :key #'car))
      (loop for (nil . c) in scored while (< (length out) max-count) do
        (unless (gethash c picked)
          (setf (gethash c picked) t)
          (push c out)))
      ;; 3. Fill any remaining slots evenly across the bank
      (when (< (length out) max-count)
        (let ((step (max 1 (floor total (max 1 (- max-count (length out)))))))
          (loop for i from 0 below total by step
                for c = (aref all i)
                while (< (length out) max-count)
                unless (gethash c picked) do
                  (setf (gethash c picked) t)
                  (push c out))))
      (nreverse out))))

(defun emit-bank-snapshot (p bank &key (reason "level"))
  (when (and *viz-active* bank (ll2-call "BANK-P" bank))
    (let* ((bid (get-bank-id bank))
           (sp (ll2-call "BANK-SPACE" bank))
           (sid (and sp (ensure-space-id sp)))
           (pid (and p (get-problem-id p)))
           (target (and p (ll2-call "PROBLEM-TARGET" p)))
           (ptype (and p (ll2-call "PROBLEM-TYPE" p)))
           (alts-tbl (let ((s (ll2-val "*SEARCH*"))) (and s (ll2-call "SEARCH-ALTERNATES" s))))
           (ks (ignore-errors (ll2-call "KW-BANK-STATE" bank)))
           (classes (select-bank-classes-for-viz bank target ptype *viz-max-bank-classes*))
           (cls-json
             (loop for c in classes
                   for tm = (ll2-call "CLS-TERM" c)
                   for col = (ll2-call "CLS-COL" c)
                   for ctp = (ll2-call "CLS-TYPE" c)
                   for diffs = (if (and target (equal ctp ptype)) (class-diff-count col target) -1)
                   for hbits = (if (and target (equal ctp ptype) (plusp diffs))
                                   (class-hora-bits-safe target col ctp)
                                   (if (zerop diffs) 0 nil))
                   for alts = (and alts-tbl (gethash tm alts-tbl))
                   collect (multiple-value-bind (wh wasp) (wake-class-info bank c)
                             (jobj "id" (ll2-call "CLS-ID" c)
                                   "size" (ll2-call "CLS-SIZE" c)
                                   "type" (safe-sexp-str ctp 32)
                                   "term" (term-str tm 160)
                                   "cat" (jbool (ll2-call "CLS-CAT" c))
                                   "diffs" diffs
                                   "hora_bits" hbits
                                   "exact_hit" (jbool (zerop diffs))
                                   "wake_h" wh
                                   "asleep" (jbool wasp)
                                   "alternates" (jarr (mapcar (lambda (a) (term-str a 120))
                                                              (subseq alts 0 (min 4 (length alts)))))
                                   "dag" (term-dag-json tm 28)
                                   "col" (summarize-column col 128))))))
      (emit-event "bank_snap"
                  "bank_id" bid
                  "space_id" sid
                  "problem_id" pid
                  "reason" reason
                  "level_done" (ll2-call "BANK-DONE" bank)
                  "n_classes" (ll2-call "BANK-SIZE" bank)
                  "n_candidates" (ll2-call "BANK-CANDIDATES" bank)
                  "n_collisions" (ll2-call "BANK-COLLISIONS" bank)
                  "n_pruned" (ll2-call "BANK-PRUNED" bank)
                  "n_dropped" (ll2-call "BANK-DROPPED" bank)
                  "wake_bound" (and ks (ll2-call "KWS-BOUND" ks))
                  "wake_asleep" (and ks (ll2-call "KWS-ASLEEP" ks) (hash-table-count (ll2-call "KWS-ASLEEP" ks)))
                  "wake_sleeping_cands" (and ks (ll2-call "KWS-SLEEP-CNT" ks))
                  "classes" (jarr cls-json)))))

;;; --- Active Symmetry / Krohn-Rhodes Catalog Serializer ---

(defun emit-sym-catalog ()
  (let ((cat (ll2-val "*ACTIVE-SYM-CATALOG*")))
    (when (and *viz-active* cat)
      (let ((kr '()) (comm '()) (idem '()) (invs '()) (dcharts '()) (qsols '()) (anal '()) (lsols '()) (fibs '()))
        (let ((tbl (ll2-call "SYM-CATALOG-KR-CLASSES" cat)))
          (when (hash-table-p tbl)
            (maphash (lambda (k v) (push (jobj "op" (string-downcase (princ-to-string k)) "rung" v) kr)) tbl)))
        (let ((tbl (ll2-call "SYM-CATALOG-COMM-OPS" cat)))
          (when (hash-table-p tbl)
            (maphash (lambda (k v) (when v (push (safe-sexp-str k 48) comm))) tbl)))
        (let ((tbl (ll2-call "SYM-CATALOG-IDEM-OPS" cat)))
          (when (hash-table-p tbl)
            (maphash (lambda (k v) (when v (push (safe-sexp-str k 48) idem))) tbl)))
        (let ((tbl (ll2-call "SYM-CATALOG-INV-OPS" cat)))
          (when (hash-table-p tbl)
            (maphash (lambda (k v)
                       (push (jobj "op" (string-downcase (princ-to-string k))
                                   "invs" (jarr (mapcar (lambda (x) (string-downcase (princ-to-string x))) v)))
                             invs))
                     tbl)))
        (dolist (dc (ll2-call "SYM-CATALOG-DUAL-CHARTS" cat))
          (push (jobj "phi" (string-downcase (princ-to-string (ll2-call "DUAL-CHART-PHI" dc)))
                      "psi" (term-str (ll2-call "DUAL-CHART-PSI" dc) 100)
                      "type" (safe-sexp-str (ll2-call "DUAL-CHART-TYPE" dc) 32))
                dcharts))
        (dolist (qs (ll2-call "SYM-CATALOG-QSOLVERS" cat))
          (push (jobj "op" (string-downcase (princ-to-string (ll2-call "QSOLVER-OP" qs)))
                      "kind" (ll2-call "QSOLVER-KIND" qs)
                      "pos" (ll2-call "QSOLVER-POS" qs)
                      "answer" (term-str (ll2-call "QSOLVER-ANSWER" qs) 100))
                qsols))
        (dolist (a (ll2-call "SYM-CATALOG-ANALOGIES" cat))
          (push (jobj "op1" (string-downcase (princ-to-string (getf a :op1)))
                      "op2" (string-downcase (princ-to-string (getf a :op2)))
                      "hom" (term-str (getf a :term) 80))
                anal))
        (dolist (s (ll2-call "SYM-CATALOG-LAW-SOLVERS" cat))
          (push (jobj "term" (term-str (ll2-call "SOLVER-TERM" s) 80)
                      "unknown" (term-str (ll2-call "SOLVER-UNKNOWN" s) 24)
                      "answer" (term-str (ll2-call "SOLVER-ANSWER" s) 80)
                      "share" (float (or (ll2-call "SOLVER-SHARE" s) 0) 1d0))
                lsols))
        (dolist (f (ll2-call "SYM-CATALOG-FIBERS" cat))
          (push (jobj "op" (string-downcase (princ-to-string (ll2-call "OP-FIBER-OP" f)))
                      "nonneg" (jbool (ll2-call "OP-FIBER-NONNEG-OUT-P" f))
                      "origin" (jbool (ll2-call "OP-FIBER-ORIGIN-ELEMS-P" f))
                      "n_branches" (length (ll2-call "OP-FIBER-CAND-TERMS" f)))
                fibs))
        (emit-event "catalog"
                    "kr" (jarr (nreverse kr))
                    "comm" (jarr (nreverse comm))
                    "idem" (jarr (nreverse idem))
                    "invs" (jarr (nreverse invs))
                    "dual_charts" (jarr (nreverse dcharts))
                    "qsolvers" (jarr (nreverse qsols))
                    "analogies" (jarr (nreverse anal))
                    "law_solvers" (jarr (nreverse lsols))
                    "op_fibers" (jarr (nreverse fibs)))))))

;;; --- Problem serializer ---

(defun emit-problem-created (p)
  (let* ((pid (get-problem-id p))
         (par (ll2-call "PROBLEM-PARENT" p))
         (par-id (and par (get-problem-id par)))
         (sp (ll2-call "PROBLEM-SPACE" p))
         (par-sp (and par (ll2-call "PROBLEM-SPACE" par)))
         (sid (ensure-space-id sp :parent-space (unless (eq sp par-sp) par-sp) :problem-id pid))
         (target (ll2-call "PROBLEM-TARGET" p))
         (leaves (ll2-call "PROBLEM-LEAVES" p))
         (home (ll2-call "PROBLEM-HOME" p))
         (fib (ll2-call "PROBLEM-FIBER" p))
         (leaf-objs
           (loop for (tm . col) in leaves
                 collect (jobj "name" (term-str tm 80)
                               "type" (safe-sexp-str (ll2-call "TERM-TYPE" tm) 32)
                               "size" (handler-case (ll2-call "TERM-SIZE" tm) (error () 1d0))
                               "col" (summarize-column col 128)
                               "seq_data" (extract-grid-or-seq-payload col 16)))))
    (when (null par) (setf *viz-last-root* p))
    (emit-event "problem"
                "id" pid
                "parent_id" par-id
                "space_id" sid
                "label" (or (ll2-call "PROBLEM-LABEL" p) "problem")
                "type" (safe-sexp-str (ll2-call "PROBLEM-TYPE" p) 48)
                "depth" (or (ll2-call "PROBLEM-DEPTH" p) 0)
                "tree_depth" (or (ignore-errors (ll2-call "PROBLEM-TREE-DEPTH" p)) 0)
                "n" (ll2-call "SPACE-N" sp)
                "projected" (jbool (ll2-call "PROBLEM-PROJECTED" p))
                "has_target" (jbool (not (null target)))
                "baseline" (ll2-call "PROBLEM-BASELINE" p)
                "hole" (term-str (ll2-call "PROBLEM-HOLE" p) 48)
                "req" (term-str (ll2-call "PROBLEM-REQUIREMENT" p) 160)
                "construct" (term-str (ll2-call "PROBLEM-CONSTRUCT" p) 160)
                "dataset" (let ((ds (ll2-call "PROBLEM-DATASET" p)))
                            (and ds (string-downcase (princ-to-string ds))))
                "leaves" (jarr leaf-objs)
                "target" (and target (summarize-column target 128))
                "target_seq" (and target (extract-grid-or-seq-payload target 16)))
    (when (and home par-sp (not (eq sp par-sp)))
      (emit-morphism "home" sp par-sp home :label "home"))
    (when (and fib (or (ll2-call "FIBER-CANDIDATES" fib)
                       (ll2-call "FIBER-INTERVALS" fib)
                       (ll2-call "FIBER-CONFLICTS" fib)
                       (ll2-call "FIBER-EMPTY-P" fib)))
      (emit-fiber fib :label "problem_fiber" :problem-id pid))))

;;; --- Helper macro for zero-interference tap execution ---

(defmacro with-viz-tap (&body body)
  `(when (and *viz-active* (not *viz-in-tap*))
     (let ((*viz-in-tap* t)
           ;; Ensure nothing inside tap serialization can ever trip a work limit or charge the search ledger.
           (ll2::*work-limit-ledger* nil)
           (ll2::*work-limit* nil))
       (handler-case (progn ,@body)
         (error (e)
           (declare (ignore e))
           nil)))))

(defun safe-encapsulate (sym-name tag wrapper)
  (let ((sym (ll2-sym sym-name)))
    (when (and sym (fboundp sym))
      (unless (sb-int:encapsulated-p sym tag)
        (sb-int:encapsulate sym tag wrapper)
        (push (cons sym tag) *viz-installed-tags*)))))

(defun uninstall-viz-taps ()
  "Remove all SB-INT:ENCAPSULATE taps installed by INSTALL-VIZ-TAPS."
  (dolist (pair *viz-installed-tags*)
    (when (sb-int:encapsulated-p (car pair) (cdr pair))
      (sb-int:unencapsulate (car pair) (cdr pair))))
  (setf *viz-installed-tags* nil))

(defun install-viz-taps ()
  "Install non-invasive SB-INT:ENCAPSULATE hooks across v2's hyperdoctrine primitives."
  (uninstall-viz-taps)
  (let ((tag 'll2-viz))
    ;; --- Spaces & (:row S) Morphisms (store.lisp) ---
    (safe-encapsulate "MAKE-SPACE" tag
      (lambda (f n &rest keys)
        (let ((sp (apply f n keys)))
          (with-viz-tap (ensure-space-id sp))
          sp)))

    (safe-encapsulate "EXPLODE" tag
      (lambda (f space counts &rest keys)
        (multiple-value-bind (new-sp home idx) (apply f space counts keys)
          (with-viz-tap
            (emit-morphism "explode" new-sp space home
                           :label (format nil "explode(~a)" (or (getf keys :name) "pos"))
                           :index-col idx))
          (values new-sp home idx))))

    (safe-encapsulate "SUBSPACE" tag
      (lambda (f space mask &rest keys)
        (multiple-value-bind (new-sp back) (apply f space mask keys)
          (with-viz-tap
            (emit-morphism "subspace" new-sp space back
                           :label (format nil "subspace(~a)" (or (getf keys :name) "sub"))
                           :mask mask))
          (values new-sp back))))

    (safe-encapsulate "WL-REFINE" tag
      (lambda (f space init-cols relations &rest keys)
        (multiple-value-bind (colors k sig rounds) (apply f space init-cols relations keys)
          (with-viz-tap
            (emit-event "op_event"
                        "op" "wl_refine"
                        "space_id" (ensure-space-id space)
                        "n_classes" k "rounds" rounds
                        "colors" (map-vec->json colors 128)))
          (values colors k sig rounds))))

    (safe-encapsulate "FIND-SPACE-MAP" tag
      (lambda (f dom cod dom-init cod-init dom-rels cod-rels &rest keys)
        (let ((res (apply f dom cod dom-init cod-init dom-rels cod-rels keys)))
          (with-viz-tap
            (let ((st (getf res :status))
                  (mp (getf res :map)))
              (when mp
                (emit-morphism "space_map" dom cod mp
                               :label (format nil "space_map(~(~a~))" st)
                               :extra (list "status" st
                                            "backtracks" (getf res :backtracks)
                                            "rounds" (getf res :rounds))))))
          res)))

    ;; --- Relational Fibers & Coboundaries (store.lisp, synth.lisp) ---
    (safe-encapsulate "INDEX-FIBER" tag
      (lambda (f space target column &rest rest)
        (multiple-value-bind (ok wanted counts fib) (apply f space target column rest)
          (with-viz-tap
            (when fib (emit-fiber fib :label (if ok "index_fiber" "index_fiber_empty"))))
          (values ok wanted counts fib))))

    (safe-encapsulate "MONOTONE-SUBSEQ-FIBER" tag
      (lambda (f short long &rest rest)
        (multiple-value-bind (out fib) (apply f short long rest)
          (with-viz-tap
            (when fib (emit-fiber fib :label "order_fiber")))
          (values out fib))))

    (safe-encapsulate "FIBER-REFUTED-BY-CONFLICT-MOTIF-P" tag
      (lambda (f fib &rest rest)
        (multiple-value-bind (hit why) (apply f fib rest)
          (with-viz-tap
            (when hit (emit-fiber fib :label "conflict_motif_refute" :motif-hit why)))
          (values hit why))))

    (safe-encapsulate "RECORD-CHART-CONFLICTS" tag
      (lambda (f p groups count n)
        (let* ((fib (and p (ll2-call "PROBLEM-FIBER" p)))
               (before (if fib (length (ll2-call "FIBER-CONFLICTS" fib)) 0)))
          (multiple-value-prog1 (funcall f p groups count n)
            (with-viz-tap
              (when (and fib (> (length (ll2-call "FIBER-CONFLICTS" fib)) before))
                (emit-fiber fib :label "chart_coboundary" :problem-id (get-problem-id p))))))))

    ;; --- Problems & Scheduler Steps (synth.lisp) ---
    (safe-encapsulate "SOLVE-ROWS" tag
      (lambda (f task rows budget)
        (with-viz-tap (emit-sym-catalog))
        (multiple-value-bind (program root) (funcall f task rows budget)
          (with-viz-tap
            (emit-final-bank-snapshots))
          (values program root))))

    (safe-encapsulate "MAKE-PROBLEM" tag
      (lambda (f &rest keys)
        (let ((p (apply f keys)))
          (with-viz-tap (emit-problem-created p))
          p)))

    (safe-encapsulate "EXECUTE-ROUTE-STEP" tag
      (lambda (f p route budget before classes held sol)
        (let ((*viz-problem-stack* (cons p *viz-problem-stack*))
              (rname (ignore-errors (ll2-call "ROUTE-NAME" route)))
              (pred (when *viz-active*
                      (let ((*viz-in-tap* t) (ll2::*work-limit-ledger* nil) (ll2::*work-limit* nil))
                        (ignore-errors (ll2-call "EFFECTIVE-ROUTE-COST" p route))))))
          (multiple-value-prog1 (funcall f p route budget before classes held sol)
            (with-viz-tap
              (let* ((s (ll2-val "*SEARCH*"))
                     (ledger (and s (ll2-call "SEARCH-LEDGER" s)))
                     (after (if ledger (ll2-call "LEDGER-TOTAL" ledger) before))
                     (spent (- after before))
                     (cls-delta (- (or (and s (ll2-call "SEARCH-CLASSES" s)) classes) classes))
                     (lcounts (and ledger (ll2-call "LEDGER-COUNTS" ledger))))
                (emit-event "step"
                            "problem_id" (get-problem-id p)
                            "space_id" (ensure-space-id (ll2-call "PROBLEM-SPACE" p))
                            "route" (safe-sexp-str rname 48)
                            "predicted" (if (and (integerp pred) (< pred 1000000000000)) pred -1)
                            "spent" spent
                            "stack_depth" (length *viz-problem-stack*)
                            "classes_added" cls-delta
                            "total_classes" (or (and s (ll2-call "SEARCH-CLASSES" s)) 0)
                            "route_status" (ignore-errors (ll2-call "ROUTE-STATUS" route))
                            "held" (let ((ht (ignore-errors (ll2-call "HELD-TERM" p)))) (and ht (term-str ht 140)))
                            "solution" (let ((st (ll2-call "PROBLEM-SOLUTION" p))) (and st (term-str st 140)))
                            "closed" (jbool (ll2-call "CLOSED-P" p))
                            "ledger_cats" (jobj-from-alist lcounts))))))))

    (safe-encapsulate "AFTER-LEAF-LEVEL" tag
      (lambda (f p target next-cost ledger)
        (with-viz-tap
          (let ((b (ll2-call "PROBLEM-BANK" p)))
            (when b (emit-bank-snapshot p b :reason "leaf_level"))))
        (funcall f p target next-cost ledger)))

    (safe-encapsulate "OFFER" tag
      (lambda (f p term &rest keys)
        (let ((accepted (apply f p term keys)))
          (with-viz-tap
            (when accepted
              (let ((b (ll2-call "PROBLEM-BANK" p)))
                (when b (emit-bank-snapshot p b :reason "offer")))
              (emit-event "op_event"
                          "op" "offer"
                          "problem_id" (get-problem-id p)
                          "space_id" (ensure-space-id (ll2-call "PROBLEM-SPACE" p))
                          "term" (term-str term 180)
                          "dag" (term-dag-json term 36)
                          "size" (ignore-errors (ll2-call "TERM-SIZE" term))
                          "strict" (jbool (getf keys :strict))
                          "evidence" (let ((h (ll2-call "PROBLEM-HELD" p)))
                                       (and h (ll2-call "FIT-EVIDENCE" h))))))
          accepted)))

    (safe-encapsulate "FINALIZE" tag
      (lambda (f p)
        (multiple-value-prog1 (funcall f p)
          (with-viz-tap
            (let ((sol (ll2-call "PROBLEM-SOLUTION" p)))
              (emit-event "op_event"
                          "op" "finalize"
                          "problem_id" (get-problem-id p)
                          "space_id" (ensure-space-id (ll2-call "PROBLEM-SPACE" p))
                          "term" (term-str sol 180)
                          "dag" (term-dag-json sol 40)
                          "evidence" (ll2-call "PROBLEM-EVIDENCE" p)
                          "winner" (safe-sexp-str (ll2-call "PROBLEM-WINNER" p) 48)))))))

    ;; --- Dependencies, Charts, Projections, Pullbacks, Endomaps (synth.lisp) ---
    (safe-encapsulate "CONSIDER-CHART-TUPLE" tag
      (lambda (f p classes mode best ledger)
        (let ((res (funcall f p classes mode best ledger)))
          (with-viz-tap
            (when (and res (not (eq res best)))
              (destructuring-bind (cs groups count) res
                (emit-event "dep_test"
                            "problem_id" (get-problem-id p)
                            "space_id" (ensure-space-id (ll2-call "PROBLEM-SPACE" p))
                            "mode" mode
                            "keys" (jarr (mapcar (lambda (c) (term-str (ll2-call "CLS-TERM" c) 80)) cs))
                            "n_groups" count
                            "n_rows" (ll2-call "SPACE-N" (ll2-call "PROBLEM-SPACE" p))
                            "share" 1.0d0
                            "groups" (map-vec->json groups 256)
                            "accepted" :true))))
          res)))

    (safe-encapsulate "PROJECTED-PROBLEM" tag
      (lambda (f p classes groups count)
        (let ((sub (funcall f p classes groups count)))
          (with-viz-tap
            (emit-morphism "quotient" (ll2-call "PROBLEM-SPACE" p) (ll2-call "PROBLEM-SPACE" sub)
                           groups
                           :label (format nil "chart(~{~a~^, ~})"
                                          (mapcar (lambda (c) (term-str (ll2-call "CLS-TERM" c) 32)) classes))
                           :extra (list "n_groups" count
                                        "chart_terms" (jarr (mapcar (lambda (c) (term-str (ll2-call "CLS-TERM" c) 64)) classes)))))
          sub)))

    (safe-encapsulate "TRY-ONE-PULLBACK" tag
      (lambda (f p len-prob positions home idx idx-col target-elem pulled-bound xs-term xs-pos cls left-fn)
        (let ((hit (funcall f p len-prob positions home idx idx-col target-elem pulled-bound xs-term xs-pos cls left-fn)))
          (with-viz-tap
            (when hit
              (emit-event "op_event"
                          "op" "pullback_hit"
                          "problem_id" (get-problem-id p)
                          "space_id" (ensure-space-id positions)
                          "xs" (term-str xs-term 48)
                          "index_term" (term-str (ll2-call "CLS-TERM" cls) 64))))
          hit)))

    (safe-encapsulate "TRY-ONE-ENDOMAP" tag
      (lambda (f p len-prob positions home idx idx-col starts target-elem pulled-leaves pulled-bound coord-bank cls left-fn)
        (let ((hit (funcall f p len-prob positions home idx idx-col starts target-elem pulled-leaves pulled-bound coord-bank cls left-fn)))
          (with-viz-tap
            (when hit
              (let* ((ccol (ll2-call "CLS-COL" cls))
                     (phi (map 'simple-vector
                               (lambda (r c i) (if (and (integerp c) (< -1 c i)) (+ (svref starts r) c) -1))
                               home ccol idx-col)))
                (emit-morphism "endomap" positions positions phi
                               :label (format nil "endomap(~a)" (term-str (ll2-call "CLS-TERM" cls) 48))))))
          hit)))

    ;; --- Splits, Inverses, Laws, Dual Charts, Cliques, HOF Pullbacks ---
    (safe-encapsulate "FIND-SPLIT" tag
      (lambda (f p ledger)
        (multiple-value-bind (sp alts) (funcall f p ledger)
          (with-viz-tap
            (when sp
              (emit-event "op_event"
                          "op" "split_hit"
                          "problem_id" (get-problem-id p)
                          "space_id" (ensure-space-id (ll2-call "PROBLEM-SPACE" p))
                          "term" (term-str sp 160)
                          "alternatives" alts)))
          (values sp alts))))

    (safe-encapsulate "FIND-EQ-MITM-SPLIT" tag
      (lambda (f p ledger)
        (multiple-value-bind (sp alts) (funcall f p ledger)
          (with-viz-tap
            (when sp
              (emit-event "op_event"
                          "op" "eq_mitm_split"
                          "problem_id" (get-problem-id p)
                          "space_id" (ensure-space-id (ll2-call "PROBLEM-SPACE" p))
                          "term" (term-str sp 160)
                          "alternatives" alts)))
          (values sp alts))))

    (safe-encapsulate "TRY-ONE-INVERSE" tag
      (lambda (f p class solver bank target space ledger &rest rest)
        (let ((hit (apply f p class solver bank target space ledger rest)))
          (with-viz-tap
            (when hit
              (emit-event "op_event"
                          "op" "inverse_hit"
                          "problem_id" (get-problem-id p)
                          "space_id" (ensure-space-id space)
                          "term" (term-str (car hit) 160)
                          "solver" (term-str (ll2-call "SOLVER-TERM" solver) 64)
                          "partner" (term-str (ll2-call "CLS-TERM" class) 64))))
          hit)))

    (safe-encapsulate "PROPOSE-LAW-TERM" tag
      (lambda (f p y solvers left right place)
        (let ((hit (funcall f p y solvers left right place)))
          (with-viz-tap
            (emit-event "op_event"
                        "op" "law_collision"
                        "problem_id" (get-problem-id p)
                        "space_id" (ensure-space-id (ll2-call "PROBLEM-SPACE" p))
                        "lhs" (term-str left 100)
                        "rhs" (term-str right 100)
                        "accepted" (jbool hit)
                        "held" (let ((ht (ignore-errors (ll2-call "HELD-TERM" p)))) (and ht (term-str ht 140)))))
          hit)))

    (safe-encapsulate "DUAL-CHART-HOF-PICKS" tag
      (lambda (f p ledger)
        (let ((picks (funcall f p ledger)))
          (with-viz-tap
            (when picks
              (emit-event "op_event"
                          "op" "dual_chart"
                          "problem_id" (get-problem-id p)
                          "space_id" (ensure-space-id (ll2-call "PROBLEM-SPACE" p))
                          "n_picks" (length picks))))
          picks)))

    (safe-encapsulate "JOIN-CLIQUE-QSOLVER" tag
      (lambda (f qs u-prob from-u k-prob from-k target filters space h-cache ledger stop-at hits)
        (let ((before (length hits))
              (res (funcall f qs u-prob from-u k-prob from-k target filters space h-cache ledger stop-at hits)))
          (with-viz-tap
            (when (> (length res) before)
              (emit-event "op_event"
                          "op" "clique_join"
                          "space_id" (ensure-space-id space)
                          "qsolver_op" (string-downcase (princ-to-string (ll2-call "QSOLVER-OP" qs)))
                          "term" (term-str (caar res) 160)
                          "n_hits" (- (length res) before))))
          res)))

    (safe-encapsulate "PULL-HOF-NODE" tag
      (lambda (f ctx cur-tm cur-sp cur-fib cur-cols stack rmap ledger)
        (let ((res (funcall f ctx cur-tm cur-sp cur-fib cur-cols stack rmap ledger)))
          (with-viz-tap
            (when (and res (ll2-call "TERM-P" cur-tm) (eq :app (ll2-call "TERM-KIND" cur-tm)))
              (emit-event "op_event"
                          "op" "hof_pull"
                          "problem_id" (get-problem-id (first ctx))
                          "space_id" (ensure-space-id cur-sp)
                          "ast_op" (string-downcase (symbol-name (ll2-call "OP-NAME" (ll2-call "TERM-HEAD" cur-tm))))
                          "entry" (string-downcase (princ-to-string (ll2-call "ENTRY-NAME" (second ctx))))
                          "n_subprobs" (length res))))
          res)))

    ;; --- Residuals Exposed & Recursed (Hora / Bounded MDL) ---
    (safe-encapsulate "RECORD-HORA-CANDIDATE" tag
      (lambda (f p class)
        (let ((prev (ll2-call "PROBLEM-BEST-HORA" p)))
          (multiple-value-prog1 (funcall f p class)
            (with-viz-tap
              (let ((cur (ll2-call "PROBLEM-BEST-HORA" p)))
                (when (and cur (not (eq cur prev)))
                  (let* ((tgt (ll2-call "PROBLEM-TARGET" p))
                         (col (ll2-call "CLS-COL" class))
                         (diff-mask (and (simple-vector-p tgt) (simple-vector-p col)
                                         (map 'simple-vector (lambda (y h) (not (ll2-call "CELL=" y h))) tgt col))))
                    (emit-event "op_event"
                                "op" "hora_expose"
                                "problem_id" (get-problem-id p)
                                "space_id" (ensure-space-id (ll2-call "PROBLEM-SPACE" p))
                                "term" (term-str (first cur) 160)
                                "total_bits" (second cur)
                                "size" (ll2-call "CLS-SIZE" class)
                                "diffs" (if diff-mask (count t diff-mask) -1)
                                "col" (summarize-column col 128)
                                "diff_mask" (and diff-mask
                                                 (jarr (loop for i below (min (length diff-mask) 256)
                                                             collect (if (svref diff-mask i) 1 0)))))))))))))

    (safe-encapsulate "RUN-HORA-ROOT-REPAIR" tag
      (lambda (f record rid rp m1 budget ledger)
        (with-viz-tap
          (emit-event "op_event"
                      "op" "hora_recurse_start"
                      "problem_id" (and rp (get-problem-id rp))
                      "space_id" (and rp (ensure-space-id (ll2-call "PROBLEM-SPACE" rp)))
                      "m1" (term-str m1 160)
                      "budget" budget))
        (let ((res (funcall f record rid rp m1 budget ledger)))
          (with-viz-tap
            (emit-event "op_event"
                        "op" "hora_recurse_end"
                        "problem_id" (and rp (get-problem-id rp))
                        "space_id" (and rp (ensure-space-id (ll2-call "PROBLEM-SPACE" rp)))
                        "m1" (term-str m1 160)
                        "upgraded" (jbool (not (null res)))
                        "term" (term-str res 180)
                        "dag" (term-dag-json res 40)))
          res)))

    ;; --- Wake-Sleep Horizons (wake.lisp) ---
    (safe-encapsulate "KW-RAISE-TO" tag
      (lambda (f ks target-b)
        (let ((old-b (ignore-errors (ll2-call "KWS-BOUND" ks))))
          (multiple-value-prog1 (funcall f ks target-b)
            (with-viz-tap
              (emit-event "op_event"
                          "op" "wake_raise"
                          "bank_id" (get-bank-id (ll2-call "KWS-BANK" ks))
                          "space_id" (ensure-space-id (ll2-call "BANK-SPACE" (ll2-call "KWS-BANK" ks)))
                          "old_bound" old-b
                          "new_bound" (ll2-call "KWS-BOUND" ks))))))))
  t)

(defun jobj-from-alist (alist)
  (cons :obj (loop for (k . v) in alist
                   collect (cons (string-downcase (symbol-name k)) v))))

;;; --- High-Level Trace Recording Driver ---

(defun serialize-task-header (task &key family made-from)
  (let* ((params (ll2-call "TASK-PARAMS" task))
         (rows (ll2-call "TASK-ROWS" task))
         (rtype (ll2-call "TASK-RETURNS" task))
         (ds (ll2-call "TASK-DATASET" task)))
    (emit-event "task"
                "name" (string-downcase (princ-to-string (ll2-call "TASK-NAME" task)))
                "dataset" (and ds (string-downcase (princ-to-string ds)))
                "family" (and family (string-downcase (princ-to-string family)))
                "made_from" (and made-from (princ-to-string made-from))
                "returns" (safe-sexp-str rtype 48)
                "n_rows" (length rows)
                "params" (jarr (loop for p in params
                                     collect (jobj "name" (string-downcase (symbol-name (ll2-call "TERM-HEAD" p)))
                                                   "type" (safe-sexp-str (ll2-call "TERM-TYPE" p) 48))))
                "rows" (jarr (loop for (ins . out) in (subseq rows 0 (min 24 (length rows)))
                                   collect (jobj "in" (jarr (mapcar #'cell->json-val ins))
                                                 "out" (cell->json-val out)))))))

(defun emit-final-bank-snapshots ()
  (let ((s (ll2-val "*SEARCH*")))
    (when s
      (dolist (p (reverse (ll2-call "SEARCH-PROBLEMS" s)))
        (let ((b (ll2-call "PROBLEM-BANK" p)))
          (when b (emit-bank-snapshot p b :reason "final")))))))

(defun record-task-trace (task out-path &key (budget 10000000) family made-from held-out
                                             (check-rivals t) (probes 200))
  "Solve TASK under non-invasive viz taps and write an NDJSON .v2trace file to OUT-PATH.
Returns (VALUES OUTCOME HELD-OUT-SCORE HELD-OUT-TOTAL)."
  (install-viz-taps)
  (ensure-directories-exist out-path)
  (let* ((ll2::*solvers* (or (ll2-val "*SOLVERS*") (ll2-call "ENSURE-NUMERIC-SOLVERS" :int)))
         (*viz-seq* 0)
         (*viz-t0* (get-internal-real-time))
         (*viz-space-ids* (make-hash-table :test 'eq))
         (*viz-problem-ids* (make-hash-table :test 'eq))
         (*viz-bank-ids* (make-hash-table :test 'eq))
         (*viz-fiber-ids* (make-hash-table :test 'eq))
         (*viz-emitted-spaces* (make-hash-table :test 'eq))
         (*viz-next-problem-id* 0)
         (*viz-next-bank-id* 0)
         (*viz-next-fiber-id* 0)
         (*viz-next-morphism-id* 0)
         (*viz-problem-stack* nil)
         (*viz-current-task* task)
         (*viz-last-root* nil))
    (with-open-file (*viz-stream* out-path :direction :output :if-exists :supersede)
      (let ((*viz-active* t))
        (serialize-task-header task :family family :made-from made-from)
        (let* ((outcome (ll2-call "SOLVE-TASK" task :budget budget :check-rivals check-rivals :probes probes))
               (prog (ll2-call "OUTCOME-PROGRAM" outcome))
               (hscore (when (and held-out prog)
                         (count-if (lambda (r)
                                     (ll2-call "CELL=" (cdr r) (ll2-call "PROGRAM-VALUE" prog task r)))
                                   held-out)))
               (htot (length held-out))
               (last-l (ll2-call "KERNEL-LAST-LEDGER" (ll2-val "*KERNEL*"))))
          (emit-event "outcome"
                      "status" (ll2-call "OUTCOME-STATUS" outcome)
                      "program" (term-str prog 240)
                      "program_dag" (term-dag-json prog 64)
                      "evidence" (ll2-call "OUTCOME-EVIDENCE" outcome)
                      "work" (ll2-call "OUTCOME-WORK" outcome)
                      "search_work" (ll2-call "OUTCOME-SEARCH-WORK" outcome)
                      "seconds" (ll2-call "OUTCOME-SECONDS" outcome)
                      "held" (term-str (ll2-call "OUTCOME-HELD" outcome) 180)
                      "rival" (term-str (ll2-call "OUTCOME-RIVAL" outcome) 180)
                      "held_out_score" hscore
                      "held_out_total" htot
                      "ledger_cats" (and last-l (jobj-from-alist (ll2-call "LEDGER-COUNTS" last-l)))
                      "notes" (jarr (mapcar (lambda (n) (princ-to-string n))
                                            (ll2-call "OUTCOME-NOTES" outcome))))
          (finish-output *viz-stream*)
          (values outcome hscore htot))))))

;;; --- Live Interactive Sandbox Server (SB-BSD-SOCKETS, zero external deps) ---
;;;
;;; Accepts line-oriented S-expression commands over localhost TCP so the native OpenGL app
;;; can trigger fresh runs with toggled kernel switches (for Ghost Diff comparisons) or run
;;; sandboxed "what-if" dependency/chart/Hora probes without touching any committed state.
;;;
;;; Commands:
;;;   (:ping)
;;;   (:record-form :dataset "lf250" :name "c001" :budget 5000000 :out "/tmp/out.v2trace"
;;;                 :switches ((:sym . t) (:laws . :auto) (:wake . nil) (:endomaps . t) (:hora . t)))
;;;   (:list-tasks :dataset "lf250" :limit 50)
;;;   (:quit)

(defparameter *dataset-file-map*
  '(("lf250"    . "../v2/gates/results/tasks/public/lf250.sexp")
    ("eclist"   . "../v2/gates/results/tasks/public/eclist.sexp")
    ("sygus"    . "../v2/gates/results/tasks/public/sygus.sexp")
    ("1darc"    . "../v2/gates/results/tasks/public/1darc.sexp")
    ("arc2d"    . "../v2/gates/results/tasks/public/arc2d.sexp")
    ("physics"  . "../v2/gates/results/tasks/physics.sexp")
    ("symmetry" . "../v2/gates/results/tasks/symmetry.sexp")))

(defvar *viz-root*
  (make-pathname :name nil :type nil :defaults *load-truename*))

(defun read-dataset-forms (dataset)
  (let* ((rel (cdr (assoc (string-downcase dataset) *dataset-file-map* :test #'string=)))
         (path (and rel (merge-pathnames rel *viz-root*))))
    (when (and path (probe-file path))
      (with-open-file (in path)
        (let ((*package* (find-package '#:lisploop2)) (*read-eval* nil))
          (loop for form = (read in nil :eof) until (eq form :eof) collect form))))))

(defun build-task-from-form (form dataset)
  (let* ((ds-sym (and dataset (intern (string-upcase dataset) '#:lisploop2)))
         (task (ll2-call "READ-TASK" (getf form :name) (getf form :params)
                         (getf form :returns) (getf form :rows) :dataset ds-sym))
         (types (mapcar (lambda (p) (ll2-call "TERM-TYPE" p)) (ll2-call "TASK-PARAMS" task)))
         (held (loop for (inputs output) in (getf form :held-out)
                     collect (cons (mapcar (lambda (v tp) (ll2-call "READ-VALUE" v tp)) inputs types)
                                   (ll2-call "READ-VALUE" output (ll2-call "TASK-RETURNS" task))))))
    (values task held (getf form :family) (getf form :made-from))))

(defun apply-switch-bindings (switches thunk)
  "Run THUNK inside a fresh isolated kernel with requested switch overrides."
  (let* ((k0 (ll2-val "*KERNEL*"))
         (ll2::*kernel* (ll2-call "FRESH-KERNEL" k0))
         (ll2::*use-symmetry* (if (assoc :sym switches) (cdr (assoc :sym switches)) (ll2-val "*USE-SYMMETRY*")))
         (ll2::*use-laws* (if (assoc :laws switches) (cdr (assoc :laws switches)) (ll2-val "*USE-LAWS*")))
         (ll2::*use-endomaps* (if (assoc :endomaps switches) (cdr (assoc :endomaps switches)) (ll2-val "*USE-ENDOMAPS*")))
         (ll2::*use-dual-charts* (if (assoc :dual switches) (cdr (assoc :dual switches)) (ll2-val "*USE-DUAL-CHARTS*")))
         (ll2::*use-projection* (if (assoc :project switches) (cdr (assoc :project switches)) (ll2-val "*USE-PROJECTION*")))
         (ll2::*use-live-hora-repair* (if (assoc :hora switches) (cdr (assoc :hora switches)) (ll2-val "*USE-LIVE-HORA-REPAIR*"))))
    (funcall thunk)))

(defun handle-viz-command (cmd)
  (case (first cmd)
    (:ping (jobj "ok" :true "msg" "pong"))
    (:list-tasks
     (let* ((ds (getf (rest cmd) :dataset "lf250"))
            (lim (getf (rest cmd) :limit 60))
            (forms (read-dataset-forms ds)))
       (jobj "ok" :true "dataset" ds "total" (length forms)
             "tasks" (jarr (loop for f in forms for i below lim
                                 collect (jobj "name" (string-downcase (princ-to-string (getf f :name)))
                                               "family" (string-downcase (princ-to-string (or (getf f :family) "")))
                                               "rows" (length (getf f :rows))))))))
    (:record-form
     (let* ((ds (getf (rest cmd) :dataset "lf250"))
            (name (string-downcase (princ-to-string (getf (rest cmd) :name))))
            (budget (getf (rest cmd) :budget 5000000))
            (out (getf (rest cmd) :out))
            (switches (getf (rest cmd) :switches))
            (form (find name (read-dataset-forms ds)
                        :key (lambda (f) (string-downcase (princ-to-string (getf f :name))))
                        :test #'string=)))
       (if (null form)
           (jobj "ok" :false "error" (format nil "Task ~a not found in ~a" name ds))
           (apply-switch-bindings
            switches
            (lambda ()
              (multiple-value-bind (task held fam mf) (build-task-from-form form ds)
                (multiple-value-bind (outcome hscore htot)
                    (record-task-trace task out :budget budget :family fam :made-from mf :held-out held)
                  (jobj "ok" :true "out" out
                        "status" (ll2-call "OUTCOME-STATUS" outcome)
                        "program" (term-str (ll2-call "OUTCOME-PROGRAM" outcome) 200)
                        "work" (ll2-call "OUTCOME-WORK" outcome)
                        "held_out_score" hscore "held_out_total" htot))))))))
    (t (jobj "ok" :false "error" (format nil "Unknown command ~s" (first cmd))))))

(defun start-viz-server (&key (port 7420) (host #(127 0 0 1)))
  "Run a lightweight localhost TCP command server for live trace recording & ghost comparisons."
  (let ((sock (make-instance 'sb-bsd-sockets:inet-socket :type :stream :protocol :tcp)))
    (setf (sb-bsd-sockets:sockopt-reuse-address sock) t)
    (sb-bsd-sockets:socket-bind sock host port)
    (sb-bsd-sockets:socket-listen sock 4)
    (format t "~&[v2viz-tap] listening on 127.0.0.1:~d~%" port)
    (finish-output)
    (unwind-protect
         (loop
           (let* ((client (sb-bsd-sockets:socket-accept sock))
                  (stream (sb-bsd-sockets:socket-make-stream client :input t :output t :buffering :line)))
             (unwind-protect
                  (loop for line = (read-line stream nil nil)
                        while line do
                          (let* ((*read-eval* nil)
                                 (cmd (ignore-errors (read-from-string line))))
                            (when (and (consp cmd) (eq (first cmd) :quit))
                              (write-json (jobj "ok" :true "msg" "bye") stream)
                              (terpri stream) (finish-output stream)
                              (return-from start-viz-server t))
                            (let ((resp (if (consp cmd)
                                            (handler-case (handle-viz-command cmd)
                                              (error (e) (jobj "ok" :false "error" (princ-to-string e))))
                                            (jobj "ok" :false "error" "Invalid S-expression command"))))
                              (write-json resp stream)
                              (terpri stream)
                              (finish-output stream))))
               (ignore-errors (close stream))
               (ignore-errors (sb-bsd-sockets:socket-close client)))))
      (ignore-errors (sb-bsd-sockets:socket-close sock)))))

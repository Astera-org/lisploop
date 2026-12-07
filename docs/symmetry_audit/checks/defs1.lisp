;;; Experiment 1: Ends-Means Reorientation (Library Inverse Discovery + Bidirectional Search)
;;;
;;; Measures:
;;;   1A. Automatic discovery of inverses for the 51 functions in v2/gates/library.sexp
;;;       from probe tables using the store's own dependency test and bank enumeration.
;;;   1B. Effect of ends-means backward targets (depth 1 and depth 2 meet-in-the-middle)
;;;       on the ACTUAL X4 held-out battery (339 tasks), with all backward evaluations,
;;;       replay guards, and discovery cells honestly charged.
;;;   1C. Effect on deeper 5-op compositions and asymmetric-inverse tasks (where f(y) = h(x)
;;;       is much shorter than y = f^-1(h(x))).

(load "@S@/k0/v2/gates/common.lisp")
(load "@S@/k0/v2/gates/ladder.lisp")
(in-package #:lisploop2)

(defun results-path (name)
  (merge-pathnames (concatenate 'string "results/" name) cl-user::*gates-directory*))

;;; --- 1A. Automatic discovery of library inverses from probe tables ---

(defstruct lib-inv
  op            ; forward operator name (symbol)
  arg-type      ; input type of op
  ret-type      ; output type of op
  inverse       ; term in variable C that computes input U from output C
  exact-p       ; true if inverse(op(x)) = x AND op(inverse(y)) = y on all fuzz probes
  left-inv-p    ; true if inverse(op(x)) = x on all fuzz probes (injective on domain)
  share         ; dependency share on probe table
  work)

(defun make-seq-probes (count seed)
  (let ((state (sb-ext:seed-random-state seed))
        (out (list (vector) (vector 0) (vector 1) (vector -1) (vector 2 -2))))
    (loop repeat (- count (length out))
          do (let ((len (1+ (random 6 state))))
               (push (coerce (loop repeat len collect (- (random 15 state) 7)) 'simple-vector) out)))
    (coerce (nreverse out) 'simple-vector)))

(defun make-int-probes (count seed)
  (let ((state (sb-ext:seed-random-state seed))
        (out (list 0 1 -1 2 -2 3 -3 5 -5 10 -10)))
    (loop repeat (- count (length out))
          do (push (- (random 41 state) 20) out))
    (coerce (nreverse out) 'simple-vector)))

(defun discover-library-inverses (lib-names &key (max-size 4) (budget 5000000))
  "Discover unary inverses for functions in LIB-NAMES from probe tables alone.
Returns (VALUES inverses total-work seconds)."
  (let* ((*library* (copy-list lib-names))
         (t0 (get-internal-real-time))
         (ledger (make-ledger))
         (seq-probes (make-seq-probes 40 20261203))
         (int-probes (make-int-probes 40 20261204))
         (fuzz-seqs (make-seq-probes 200 20261205))
         (fuzz-ints (make-int-probes 200 20261206))
         (inv-ops (remove-duplicates (append '(+ - * / mod) lib-names)))
         (found '()))
    (dolist (name lib-names)
      (let* ((defs (remove-if-not #'in-scope-p (gethash name (kernel-opdefs *kernel*))))
             (def (first defs)))
        (when (and def (= 1 (length (opdef-args def)))
                   (member (first (opdef-args def)) '(:int (:seq :int)) :test #'equal)
                   (member (opdef-res def) '(:int (:seq :int)) :test #'equal))
          (let* ((arg-type (first (opdef-args def)))
                 (ret (opdef-res def))
                 (xs (if (eq arg-type :int) int-probes seq-probes))
                 (n (length xs))
                 (space (make-space n :name (list :inv-probe name)))
                 (u-var (var 'u arg-type))
                 (c-var (var 'c ret)))
            (multiple-value-bind (ys work)
                (term-column (app name u-var) space (list (cons 'u xs)))
              (charge ledger :enumerate work)
              (when (values-only-p ys)
                (multiple-value-bind (mask share) (dependency xs (list ys) n)
                  (charge ledger :dependency n)
                  (when (>= share 0.9)
                    (multiple-value-bind (sub back)
                        (if (= share 1) (values space nil) (subspace space mask))
                      (let* ((xs-sub (if back (reindex back xs) xs))
                             (ys-sub (if back (reindex back ys) ys))
                             (bank (make-bank sub inv-ops)))
                        (add-leaf bank c-var ys-sub)
                        (add-constant bank 0 :int)
                        (add-constant bank 1 :int)
                        (let ((cls (find-column bank xs-sub arg-type max-size ledger budget)))
                          (when cls
                            (let* ((inv-term (cls-term cls))
                                   (fxs (if (eq arg-type :int) fuzz-ints fuzz-seqs))
                                   (fys (if (eq ret :int) fuzz-ints fuzz-seqs))
                                   (fn (length fxs))
                                   (fspace (make-space fn :name :fuzz)))
                              (multiple-value-bind (op-fxs w1)
                                  (term-column (app name u-var) fspace (list (cons 'u fxs)))
                                (multiple-value-bind (roundtrip w2)
                                    (term-column inv-term fspace (list (cons 'c op-fxs)))
                                  (multiple-value-bind (inv-fys w3)
                                      (term-column inv-term fspace (list (cons 'c fys)))
                                    (multiple-value-bind (right-rt w4)
                                        (if (values-only-p inv-fys)
                                            (term-column (app name u-var) fspace (list (cons 'u inv-fys)))
                                            (values nil 0))
                                      (charge ledger :verify (+ w1 w2 w3 w4))
                                      (let ((left-ok (and (values-only-p roundtrip) (col= roundtrip fxs)))
                                            (right-ok (and right-rt (values-only-p right-rt) (col= right-rt fys))))
                                        (when left-ok
                                          (push (make-lib-inv :op name :arg-type arg-type :ret-type ret
                                                              :inverse inv-term
                                                              :exact-p (and left-ok right-ok)
                                                              :left-inv-p left-ok
                                                              :share share
                                                              :work (ledger-total ledger))
                                                found))))))))))))))))))))
    (values (nreverse found) (ledger-total ledger) (seconds-since t0))))

;;; --- Helper: load X4 battery tasks ---

(defstruct btask name task held-out operators made-from held)

(defun read-battery (names)
  (let ((k -1))
    (loop for form in (read-forms (results-path "tasks/battery.sexp"))
          when (every (lambda (name) (member name names)) (getf form :uses))
            collect (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns)
                                            (getf form :rows)))
                           (types (mapcar #'term-type (task-params task))))
                      (make-btask :name (getf form :name) :task task
                                  :operators (getf form :operators) :made-from (getf form :made-from)
                                  :held (oddp (incf k))
                                  :held-out (loop for (inputs output) in (getf form :held-out)
                                                  collect (cons (mapcar #'read-value inputs types)
                                                                (read-value output (task-returns task)))))))))

;;; --- 1B. Bidirectional Ends-Means Search ---

(defstruct btarget
  col hash type depth wrapper)

(defun build-backward-targets (target ret-type space inverses max-depth ledger)
  "Build backward target tables:
   BY-COL: col-hash -> list of BTARGETs
   BY-ROW0: (type-hash . cell-hash-of-row0) -> list of BTARGETs (for O(1) 1-row early rejection)
   TYPES: list of target types present.
Charges all inverse and replay-guard evaluations to LEDGER."
  (let ((by-col (make-hash-table :test 'eql))
        (by-row0 (make-hash-table :test 'equal))
        (types '())
        (frontier '())
        (total 0))
    (labels ((add-bt (col type depth wrapper)
               (let* ((h (col-hash col))
                      (existing (gethash h by-col)))
                 (unless (find-if (lambda (bt) (and (equal (btarget-type bt) type)
                                                    (col= (btarget-col bt) col)))
                                  existing)
                   (let ((bt (make-btarget :col col :hash h :type type :depth depth :wrapper wrapper)))
                     (push bt (gethash h by-col))
                     (push bt (gethash (cons type (cell-hash (svref col 0))) by-row0))
                     (pushnew type types :test #'equal)
                     (incf total)
                     bt)))))
      (let ((root-bt (add-bt target ret-type 0 #'identity)))
        (setf frontier (list root-bt)))
      (loop for d from 1 to max-depth
            do (let ((next '()))
                 (dolist (bt frontier)
                   (let ((bcol (btarget-col bt))
                         (btype (btarget-type bt))
                         (bwrap (btarget-wrapper bt)))
                     (dolist (inv inverses)
                       (when (equal (lib-inv-ret-type inv) btype)
                         (let ((u-var (var 'u (lib-inv-arg-type inv))))
                           (multiple-value-bind (pre w1)
                               (term-column (lib-inv-inverse inv) space (list (cons 'c bcol)))
                             (charge ledger :inverse w1)
                             (when (values-only-p pre)
                               ;; Replay guard: op(pre) == bcol on all rows
                               (multiple-value-bind (replay w2)
                                   (term-column (app (lib-inv-op inv) u-var) space (list (cons 'u pre)))
                                 (charge ledger :inverse w2)
                                 (when (and (values-only-p replay) (col= replay bcol))
                                   (let* ((op-name (lib-inv-op inv))
                                          (new-wrap (lambda (h) (funcall bwrap (app op-name h))))
                                          (added (add-bt pre (lib-inv-arg-type inv) d new-wrap)))
                                     (when added (push added next))))))))))))
                 (setf frontier (nreverse next)))))
    (values by-col by-row0 types total)))

(defun lookup-btarget (by-col col type)
  (let ((bucket (gethash (col-hash col) by-col)))
    (find-if (lambda (bt) (and (equal (btarget-type bt) type)
                               (col= (btarget-col bt) col)))
             bucket)))

(defun candidate-matching-btargets (op args by-row0 n)
  "Check OP applied to ARGS row-by-row against all backward targets matching row 0.
Stops at the first row where no backward target survives (exact same short-circuiting
and metering as CANDIDATE-MATCHES-P in store.lisp).
Returns (VALUES matched-btargets rows-evaled extra-work)."
  (let* ((fn (op-fn op))
         (rtype (op-res op))
         (columns (mapcar #'cls-col args))
         (strict (op-strict op))
         (*spent* 0) (*fuel* 0))
    (declare (type function fn))
    ;; Row 0
    (setf *fuel* *cell-fuel*)
    (let* ((cells0 (mapcar (lambda (col) (svref col 0)) columns))
           (v0 (or (and strict (find-if #'status-p cells0)) (apply fn cells0)))
           (cands (remove-if-not (lambda (bt) (cell= v0 (svref (btarget-col bt) 0)))
                                 (gethash (cons rtype (cell-hash v0)) by-row0))))
      (when (null cands)
        (return-from candidate-matching-btargets (values nil 1 *spent*)))
      ;; Remaining rows 1..n-1
      (loop for r from 1 below n
            do (setf *fuel* (+ *spent* *cell-fuel*))
               (let* ((cells (mapcar (lambda (col) (svref col r)) columns))
                      (v (or (and strict (find-if #'status-p cells)) (apply fn cells))))
                 (setf cands (remove-if-not (lambda (bt) (cell= v (svref (btarget-col bt) r))) cands))
                 (when (null cands)
                   (return-from candidate-matching-btargets (values nil (1+ r) *spent*)))))
      (values cands n *spent*))))

(defun solve-task-bidirectional (task inverses &key (back-depth 1) (budget 50000000) (fallback-to-v2 t)
                                                    (max-fwd-size 4) (probes 200))
  "Bidirectional ends-means leaf search over library INVERSES (depth BACK-DEPTH),
falling back to standard v2 SOLVE-TASK if no bidirectional leaf match is found."
  (let* ((t0 (get-internal-real-time))
         (*search* (make-search-state))
         (ledger (search-ledger *search*))
         (rows (task-rows task))
         (n (length rows))
         (space (make-space n :name (task-name task)))
         (params (task-params task))
         (ret-type (task-returns task))
         (target (map 'simple-vector #'cdr rows))
         (leaves (loop for v in params for k from 0
                       collect (cons v (map 'simple-vector (lambda (r) (nth k (car r))) rows)))))
    (multiple-value-bind (by-col by-row0 btypes ntargets)
        (build-backward-targets target ret-type space inverses back-depth ledger)
      (let* ((baseline (column-bits target ret-type))
             (ops (remove-duplicates (append *grammar* *library*)))
             (bank (make-bank space ops))
             (hits '())
             (tries 0))
        (dolist (leaf leaves) (add-leaf bank (car leaf) (cdr leaf)))
        (loop for (type . values) in *constants*
              do (dolist (v values) (add-constant bank v type)))
        (fix-operators bank)
        ;; Check leaves against backward targets
        (loop for c across (bank-all bank)
              do (incf tries)
                 (let ((bt (lookup-btarget by-col (cls-col c) (cls-type c))))
                   (when bt
                     (let ((prog (funcall (btarget-wrapper bt) (cls-term c))))
                       (push (list (term-size prog) tries prog) hits)))))
        ;; Step through forward levels 2..max-fwd-size
        (let ((match-ops (remove-if-not (lambda (op) (member (op-res op) btypes :test #'equal))
                                        (bank-operators bank))))
          (loop for lvl from 2 to max-fwd-size
                while (and (null hits) (< (ledger-total ledger) budget))
                do ;; Early comparison at LVL against ALL backward targets using row-0 index!
                   (let ((cursor (make-cursor :size (as-cost lvl) :ops match-ops)))
                     (loop
                       (multiple-value-bind (op args) (next-candidate bank cursor)
                         (unless op (return))
                         (incf tries)
                         (multiple-value-bind (matched rows-ev extra)
                             (candidate-matching-btargets op args by-row0 n)
                           (charge ledger :compare (+ rows-ev extra))
                           (dolist (bt matched)
                             (let* ((term (app-op op (mapcar #'cls-term args)))
                                    (prog (funcall (btarget-wrapper bt) term)))
                               (push (list (term-size prog) tries prog) hits)))))
                       (when (>= (ledger-total ledger) budget) (return))))
                   ;; If no hit and we will search deeper, store LVL in bank
                   (when (and (null hits) (< lvl max-fwd-size) (< (ledger-total ledger) budget))
                     (enumerate bank lvl ledger (- budget (ledger-total ledger))))))
        ;; Process hits: pick smallest, enforce evidence rule, verify on all rows, rival-check ties
        (let ((bidir-work (ledger-total ledger)))
          (when hits
            (let* ((min-sz (reduce #'min hits :key #'first))
                   (min-hits (remove-if-not (lambda (h) (= (first h) min-sz)) hits))
                   (best-progs (remove-duplicates (mapcar #'third min-hits) :test #'eq))
                   (first-tries (reduce #'min min-hits :key #'second))
                   (evidence (- baseline (log (max 1 (* first-tries ntargets)) 2)))
                   (winner (first best-progs)))
              (when (and (> evidence 0) (fits-rows-p winner task rows))
                (let* ((probe-envs (task-probe-rows task probes))
                       (rival (loop for alt in (rest best-progs)
                                    when (some (lambda (env)
                                                 (not (cell= (run-term winner env) (run-term alt env))))
                                               probe-envs)
                                      return alt)))
                  (return-from solve-task-bidirectional
                    (make-outcome :status (if rival :underdetermined :solved)
                                  :program winner
                                  :evidence evidence
                                  :rival rival
                                  :work bidir-work
                                  :search-work bidir-work
                                  :seconds (seconds-since t0)
                                  :notes (list (format nil "bidirectional hit at size ~d (~d ties)"
                                                       (round min-sz) (length best-progs)))))))))
          ;; Fallback to standard v2 solve-task with remaining budget
          (if (and fallback-to-v2 (< bidir-work budget))
              (let ((fb (solve-task task :budget (- budget bidir-work))))
                (incf (outcome-work fb) bidir-work)
                (incf (outcome-search-work fb) bidir-work)
                (incf (outcome-seconds fb) (seconds-since t0))
                fb)
              (make-outcome :status :unsolved :work bidir-work :search-work bidir-work
                            :seconds (seconds-since t0))))))))

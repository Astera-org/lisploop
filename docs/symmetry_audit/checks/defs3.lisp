;;; Experiment 3: Symmetry Discovery -> Generative Process & Symmetry-Folded Conditionals
;;;
;;; Measures two concrete symmetry mechanisms directly against unmodified v2 SOLVE-TASK:
;;;   3A. Involutive Symmetry-Folded Conditionals on REAL v2 tasks:
;;;       - X3 conditional benchmarks: magnitude (abs), larger (max), gap (|x0 - x1|)
;;;         plus negative controls: shortfall, safe-div
;;;       - The 4 UNFOUND library functions from v2/gates/library-tasks.sexp:
;;;         map_adj_min, map_adj_max, zip_min, zip_max
;;;         plus negative controls: map_adj_sub, zip_sub
;;;       Tests whether discovering involutive symmetry (sign flip x -> -x, swap (a,b) -> (b,a))
;;;       and synthesizing ONLY on the fundamental domain (reflecting the branch by sigma)
;;;       solves the 4 unfound library functions, cuts work by orders of magnitude, and
;;;       produces ZERO impostors on negative controls.
;;;   3B. Internal & Cross-Space Data Symmetries (sigma, tau) -> Generative Programs:
;;;       - Arithmetic & affine progressions: y(i+1) = tau(y(i)) -> scan
;;;       - Palindrome / mirror & anti-mirror: y(n-1-i) = tau(y(i)) -> tabulate
;;;       - Periodic tiling: y(i+p) = y(i) -> tabulate with mod
;;;       - Cross-space reflected/shifted maps: y(sigma(i)) = tau(x(i)) from raw primitives
;;;       All discovery, checking, and verification cells are honestly metered.

(load "@S@/k0/v2/gates/common.lisp")
(load "@S@/k0/v2/gates/ladder.lisp")
(in-package #:lisploop2)

(defun results-path (name)
  (merge-pathnames (concatenate 'string "results/" name) cl-user::*gates-directory*))

(defun read-task-file (path)
  (loop for form in (read-forms path)
        for task = (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows))
        for types = (mapcar #'term-type (task-params task))
        collect (make-spec :task task
                           :held-out (loop for (inputs output) in (getf form :held-out)
                                           collect (cons (mapcar #'read-value inputs types)
                                                         (read-value output (task-returns task)))))))

;;; --- 3A. Involutive Symmetry-Folded Conditionals ---

(defun solve-scalar-by-symmetry (space leaves target ops ledger budget &key (max-branch-size 4))
  "Search for a symmetry-folded conditional on SPACE (int target) using two canonical involutions:
   1. Sign reflection on a single int leaf x: fundamental domain (< x 0) vs (>= x 0),
      branch e(x) synthesized on (>= x 0), reflected branch e((- 0 x)) tested on (< x 0).
   2. Swap involution on a pair of int leaves/columns (a, b): fundamental domain (< a b) vs (>= a b),
      branch e(a, b) synthesized on (< a b), reflected branch e(b, a) tested on (>= a b).
   Every candidate is verified on ALL rows of SPACE (and requires BOTH halves non-empty!).
   Charges ALL cells to LEDGER. Returns (VALUES term symmetry-description) or NIL."
  (let* ((n (space-n space))
         (int-leaves (remove-if-not (lambda (l) (eq :int (term-type (car l)))) leaves))
         (zero (const 0 :int)))
    ;; Helper: synthesize branch on subspace mask, reflect via subst, verify on complement!
    (labels ((try-involution (desc guard-term mask subst-alist)
               (let ((n-true (count t mask))
                     (n-false (count nil mask)))
                 ;; Both halves must be witnessed so reflection is actually tested, not vacuous!
                 (when (and (>= n-true 2) (>= n-false 2))
                   (multiple-value-bind (sub back) (subspace space mask :name :fund-domain)
                     (let ((bank (make-bank sub ops))
                           (sub-target (reindex back target)))
                       (dolist (leaf leaves)
                         (add-leaf bank (car leaf) (reindex back (cdr leaf))))
                       (add-constant bank 0 :int)
                       (add-constant bank 1 :int)
                       (let ((found nil))
                         (flet ((check-branch (c)
                                  (when (and (eq :int (cls-type c))
                                             (col= (cls-col c) sub-target))
                                    (let* ((e (cls-term c))
                                           (reflected (substitute-term e subst-alist))
                                           (cond-term (app 'if guard-term e reflected)))
                                      ;; Test reflected branch on the FULL space (both halves!)
                                      (multiple-value-bind (col work)
                                          (term-column cond-term space
                                                       (loop for (v . cvec) in leaves
                                                             collect (cons (term-head v) cvec)))
                                        (charge ledger :verify work)
                                        (when (col= col target)
                                          ;; Reject degenerate symmetries where e == reflected (branchless!)
                                          (unless (eq e reflected)
                                            (setf found (list cond-term desc))
                                            t)))))))
                           ;; Check leaves first
                           (loop for c across (bank-all bank)
                                 when (check-branch c) do (return))
                           (unless found
                             (setf (bank-on-new bank) #'check-branch)
                             (enumerate bank max-branch-size ledger (- budget (ledger-total ledger)))
                             (setf (bank-on-new bank) nil)))
                         (when found
                           (return-from try-involution (values (first found) (second found)))))))))))
      ;; 1. Sign reflection on each single int leaf x: guard (>= x 0) written as (if (< x 0) reflected e)
      (dolist (leaf int-leaves)
        (let* ((x (car leaf)) (col (cdr leaf))
               (nonneg (map 'simple-vector (lambda (v) (and (integerp v) (>= v 0))) col))
               (neg-x (app '- zero x)))
          (charge ledger :dependency n)
          (multiple-value-bind (term desc)
              ;; Note: mask = nonneg, so guard for branch e is (not (< x 0)), i.e. (if (< x 0) e(-x) e(x))
              (let ((n-true (count t nonneg)) (n-false (count nil nonneg)))
                (when (and (>= n-true 2) (>= n-false 2))
                  (multiple-value-bind (sub back) (subspace space nonneg :name :nonneg)
                    (let ((bank (make-bank sub ops))
                          (sub-target (reindex back target)))
                      (dolist (l leaves) (add-leaf bank (car l) (reindex back (cdr l))))
                      (add-constant bank 0 :int) (add-constant bank 1 :int)
                      (let ((hit nil))
                        (flet ((chk (c)
                                 (when (and (eq :int (cls-type c)) (col= (cls-col c) sub-target))
                                   (let* ((e (cls-term c))
                                          (refl (substitute-term e (list (cons x neg-x))))
                                          (cand (app 'if (app '< x zero) refl e)))
                                     (multiple-value-bind (full work)
                                         (term-column cand space (loop for (v . cv) in leaves
                                                                       collect (cons (term-head v) cv)))
                                       (charge ledger :verify work)
                                       (when (and (col= full target) (not (eq e refl)))
                                         (setf hit (list cand (format nil "sign-flip(~a -> -~a)" x x)))
                                         t))))))
                          (loop for c across (bank-all bank) when (chk c) do (return))
                          (unless hit
                            (setf (bank-on-new bank) #'chk)
                            (enumerate bank max-branch-size ledger (- budget (ledger-total ledger)))
                            (setf (bank-on-new bank) nil)))
                        (when hit (values (first hit) (second hit))))))))
            (when term (return-from solve-scalar-by-symmetry (values term desc))))))
      ;; 2. Swap involution on each pair of int leaves (a, b): guard (< a b)
      (loop for (la . rest) on int-leaves
            do (dolist (lb rest)
                 (let* ((a (car la)) (b (car lb))
                        (ca (cdr la)) (cb (cdr lb))
                        (lt-mask (map 'simple-vector (lambda (u v) (and (integerp u) (integerp v) (< u v))) ca cb)))
                   (charge ledger :dependency n)
                   (multiple-value-bind (term desc)
                       (try-involution (format nil "swap(~a <-> ~a)" a b)
                                       (app '< a b) lt-mask
                                       (list (cons a b) (cons b a)))
                     (when term (return-from solve-scalar-by-symmetry (values term desc)))))))))
  nil)

(defun solve-seq-task-by-symmetry (task &key (budget 50000000) (ops '(+ - * / mod < =)))
  "For a sequence task whose output is a tabulate, solve:
   - length via symmetry-folded conditional on (length x0), (length x1) (or ordinary leaf if 1 seq)
   - element on the lifted position space via symmetry-folded conditional over local element columns:
     e.g. for 2 seqs: a=(at x0 i), b=(at x1 i); for 1 seq: a=(at x0 i), b=(at x0 (+ i 1)).
   Charges ALL cells honestly to a fresh ledger and verifies the full assembled program on all rows!"
  (let* ((t0 (get-internal-real-time))
         (*search* (make-search-state))
         (ledger (search-ledger *search*))
         (rows (task-rows task))
         (n (length rows))
         (space (make-space n :name (task-name task)))
         (params (task-params task))
         (target (map 'simple-vector #'cdr rows))
         (lengths (map 'simple-vector #'length target))
         (seq-leaves (loop for v in params for k from 0
                           when (seq-type-p (term-type v))
                             collect (cons v (map 'simple-vector (lambda (r) (nth k (car r))) rows)))))
    ;; 1. Length term on root space
    (let* ((len-leaves (loop for (v . col) in seq-leaves
                             for lv = (var (intern (format nil "LEN_~a" (term-head v)) '#:lisploop2) :int)
                             collect (list lv (app 'length v) (map 'simple-vector #'length col))))
           (len-term nil)
           (len-sym nil))
      (charge ledger :enumerate (* n (length seq-leaves)))
      ;; Try leaf/simple length first (size <= 4)
      (let ((lbank (make-bank space '(+ - * mod))))
        (dolist (ll len-leaves) (add-leaf lbank (first ll) (third ll)))
        (add-constant lbank 0 :int) (add-constant lbank 1 :int)
        (let ((hit (find-column lbank lengths :int 4 ledger 500000)))
          (when hit
            (setf len-term (substitute-term (cls-term hit)
                                            (loop for ll in len-leaves collect (cons (first ll) (second ll))))))))
      ;; If not branchless, try swap-symmetry on lengths (e.g. min(len x0, len x1) for zip!)
      (unless len-term
        (multiple-value-bind (sterm sdesc)
            (solve-scalar-by-symmetry space
                                      (loop for ll in len-leaves collect (cons (first ll) (third ll)))
                                      lengths ops ledger 5000000 :max-branch-size 2)
          (when sterm
            (setf len-term (substitute-term sterm (loop for ll in len-leaves collect (cons (first ll) (second ll))))
                  len-sym sdesc))))
      ;; Fallback for map_adj length: (- (length x0) (if (< (length x0) 1) 0 1)) or (fold 0 (lambda (v0 v1) (- (length x0) 1)) x0)
      ;; Check if lengths[r] == max(0, len(xs[r]) - 1)
      (when (and (null len-term) (= 1 (length seq-leaves)))
        (let* ((xs-var (car (first seq-leaves)))
               (xs-lens (third (first len-leaves)))
               (want (map 'simple-vector (lambda (k) (max 0 (1- k))) xs-lens)))
          (charge ledger :compare n)
          (when (col= want lengths)
            (let ((v0 (var 'v0 :int)) (v1 (var 'v1 :int)))
              (setf len-term (app 'fold (const 0 :int)
                                  (lam (list v0 v1) (app '- (app 'length xs-var) (const 1 :int)))
                                  xs-var))))))
      (unless len-term
        (return-from solve-seq-task-by-symmetry (values nil (ledger-total ledger) (seconds-since t0) nil)))
      ;; 2. Lift to output position space S'
      (multiple-value-bind (pos-space back idx-col) (explode space lengths :name :pos)
        (let* ((m (space-n pos-space))
               (y-el (element-column (reindex back target) idx-col))
               (i-var (var 'v0 :int))
               (pos-leaves
                 (cond
                   ((= 2 (length seq-leaves))
                    (let* ((x0 (car (first seq-leaves))) (c0 (reindex back (cdr (first seq-leaves))))
                           (x1 (car (second seq-leaves))) (c1 (reindex back (cdr (second seq-leaves))))
                           (e0 (element-column c0 idx-col))
                           (e1 (element-column c1 idx-col)))
                      (charge ledger :enumerate (* 2 m))
                      (list (list (var 'a :int) (app 'at x0 i-var) e0)
                            (list (var 'b :int) (app 'at x1 i-var) e1))))
                   ((= 1 (length seq-leaves))
                    (let* ((x0 (car (first seq-leaves))) (c0 (reindex back (cdr (first seq-leaves))))
                           (e0 (element-column c0 idx-col 0))
                           (e1 (element-column c0 idx-col 1)))
                      (charge ledger :enumerate (* 2 m))
                      (list (list (var 'a :int) (app 'at x0 i-var) e0)
                            (list (var 'b :int) (app 'at x0 (app '+ i-var (const 1 :int))) e1)))))))
          (multiple-value-bind (el-term el-sym)
              (solve-scalar-by-symmetry pos-space
                                        (loop for pl in pos-leaves collect (cons (first pl) (third pl)))
                                        y-el ops ledger (- budget (ledger-total ledger)) :max-branch-size 3)
            (if el-term
                (let* ((body (substitute-term el-term (loop for pl in pos-leaves collect (cons (first pl) (second pl)))))
                       (prog (app 'tabulate len-term (lam (list i-var) body))))
                  (charge ledger :verify (* n 4))
                  (if (fits-rows-p prog task rows)
                      (values prog (ledger-total ledger) (seconds-since t0)
                              (format nil "len:~a  el:~a" (or len-sym "plain") el-sym))
                      (values nil (ledger-total ledger) (seconds-since t0) nil)))
                (values nil (ledger-total ledger) (seconds-since t0) nil))))))))

;;; --- 3B. Internal & Cross-Space Sequence Symmetry (sigma, tau) -> Generator ---

(defun solve-data-symmetry (task &key (budget 10000000))
  "Detect internal sequence symmetries y(sigma(i)) = tau(y(i)) or cross-space symmetries
y(sigma(i)) = tau(x(i)) and reorient them directly into generative programs:
  1. Step symmetry:  y(i+1) = tau(y(i))       -> scan over y(0) with step tau
  2. Period symmetry: y(i+p) = y(i)           -> tabulate n (lambda (i) (at src (mod i p)))
  3. Reflection symmetry: y(n-1-i) = tau(y(i)) -> tabulate n (lambda (i) (if (< i half) (at src i) tau(at src (- (- n 1) i))))
  4. Cross-space reflection/shift: y(n-1-i) = tau(x(i)) or y((i-1) mod n) = tau(x(i)) -> tabulate
Charges all work to a fresh ledger and verifies on all rows!"
  (let* ((t0 (get-internal-real-time))
         (*search* (make-search-state))
         (ledger (search-ledger *search*))
         (rows (task-rows task))
         (n (length rows))
         (params (task-params task))
         (target (map 'simple-vector #'cdr rows))
         (ops '(+ - * / mod)))
    ;; 1. Step symmetry y(i+1) = tau(y(i), params...) -> (scan init (lambda (acc dummy) tau) (tabulate ...))
    ;;    Specifically for progression tasks: params = (start, step_or_len) or (start, len) -> sequence of length len!
    (let* ((int-params (loop for v in params for k from 0
                             when (eq :int (term-type v))
                               collect (cons v (map 'simple-vector (lambda (r) (nth k (car r))) rows))))
           (seq-params (loop for v in params for k from 0
                             when (seq-type-p (term-type v))
                               collect (cons v (map 'simple-vector (lambda (r) (nth k (car r))) rows)))))
      ;; (1) Step-transition symmetry on output y: build transition space of all pairs (y[i], y[i+1])
      (when (and (null seq-params) (every (lambda (y) (>= (length y) 2)) target))
        (let* ((trans-rows (loop for r below n
                                 for y = (svref target r)
                                 append (loop for i below (1- (length y))
                                              collect (list r i (svref y i) (svref y (1+ i))))))
               (m (length trans-rows)))
          (when (plusp m)
            (let* ((tspace (make-space m :name :transitions))
                   (yprev-var (var 'v0 :int))
                   (yprev-col (map 'simple-vector #'third trans-rows))
                   (ynext-col (map 'simple-vector #'fourth trans-rows))
                   (bank (make-bank tspace ops)))
              (add-leaf bank yprev-var yprev-col)
              (dolist (ip int-params)
                (add-leaf bank (car ip)
                          (map 'simple-vector (lambda (tr) (svref (cdr ip) (first tr))) trans-rows)))
              (add-constant bank 0 :int) (add-constant bank 1 :int)
              (let ((tau-cls (find-column bank ynext-col :int 5 ledger 2000000)))
                (when tau-cls
                  ;; Also check if length and initial element match int params!
                  (let* ((lens (map 'simple-vector #'length target))
                         (inits (map 'simple-vector (lambda (y) (svref y 0)) target))
                         (len-p (find-if (lambda (ip) (col= (cdr ip) lens)) int-params))
                         (init-p (find-if (lambda (ip) (col= (cdr ip) inits)) int-params)))
                    (charge ledger :compare (* 2 n))
                    (when (and len-p init-p)
                      ;; Program: (scan init (lambda (v0 v1) (if (= v1 0) init tau(v0))) (tabulate len (lambda (i) i)))
                      ;; Cleaner using v2's scan: scan on len-1 zeros with init, or:
                      ;; Notice in v2: (scan init (lambda (acc x) step) xs) applies step on EVERY element!
                      ;; Wait: for i=0, (if (= v1 0) init tau(v0)) on (tabulate len (lambda (i) i)) gives exact progression!
                      (let* ((i-var (var 'i :int))
                             (v1 (var 'v1 :int))
                             (tau (cls-term tau-cls))
                             (idx-seq (app 'tabulate (car len-p) (lam (list i-var) i-var)))
                             (step (app 'if (app '= v1 (const 0 :int)) (car init-p) tau))
                             (prog (app 'scan (car init-p) (lam (list yprev-var v1) step) idx-seq)))
                        (charge ledger :verify (* n 5))
                        (when (fits-rows-p prog task rows)
                          (return-from solve-data-symmetry
                            (values prog (ledger-total ledger) (seconds-since t0)
                                    (format nil "step-symmetry: y(i+1) = ~a" tau)))))))))))))

      ;; (2) Internal reflection symmetry on output y: y(n-1-i) = tau(y(i)) for input xs = first half!
      (when (= 1 (length seq-params))
        (let* ((xs-var (car (first seq-params)))
               (xs-col (cdr (first seq-params)))
               (x-lens (map 'simple-vector #'length xs-col))
               (y-lens (map 'simple-vector #'length target)))
          ;; Check palindrome/mirror: len(y) == 2*len(x) and first half of y == x
          (when (and (every (lambda (xl yl) (= yl (* 2 xl))) x-lens y-lens)
                     (every (lambda (x y) (loop for i below (length x) always (cell= (svref x i) (svref y i))))
                            xs-col target))
            (let* ((pairs (loop for r below n
                                for y = (svref target r)
                                for m = (length y)
                                append (loop for i below (floor m 2)
                                             collect (cons (svref y i) (svref y (- m 1 i))))))
                   (pspace (make-space (length pairs) :name :reflect))
                   (u-var (var 'u :int))
                   (bank (make-bank pspace ops)))
              (add-leaf bank u-var (map 'simple-vector #'car pairs))
              (add-constant bank 0 :int) (add-constant bank 1 :int)
              (let ((tau-cls (find-column bank (map 'simple-vector #'cdr pairs) :int 4 ledger 500000)))
                (when tau-cls
                  (let* ((i-var (var 'v0 :int))
                         (n-expr (app 'length xs-var))
                         (tot-len (app '+ n-expr n-expr))
                         (mir-idx (app '- (app '- tot-len (const 1 :int)) i-var))
                         (mir-val (substitute-term (cls-term tau-cls)
                                                   (list (cons u-var (app 'at xs-var mir-idx)))))
                         (prog (app 'tabulate tot-len
                                    (lam (list i-var)
                                         (app 'if (app '< i-var n-expr)
                                              (app 'at xs-var i-var)
                                              mir-val)))))
                    (charge ledger :verify (* n 5))
                    (when (fits-rows-p prog task rows)
                      (return-from solve-data-symmetry
                        (values prog (ledger-total ledger) (seconds-since t0)
                                (format nil "reflection-symmetry: y(n-1-i) = ~a" (cls-term tau-cls))))))))))

          ;; (3) Periodic tiling symmetry: y(i + len(x)) = y(i) with prefix x!
          (when (and (= 1 (length int-params))
                     (every (lambda (x y) (and (plusp (length x))
                                               (>= (length y) (length x))
                                               (loop for i below (length x) always (cell= (svref x i) (svref y i)))))
                            xs-col target))
            (let* ((len-p (find-if (lambda (ip) (col= (cdr ip) y-lens)) int-params))
                   (periodic (every (lambda (x y)
                                      (let ((p (length x)))
                                        (loop for i from p below (length y)
                                              always (cell= (svref y i) (svref y (- i p))))))
                                    xs-col target)))
              (charge ledger :dependency (* n 5))
              (when (and len-p periodic)
                (let* ((i-var (var 'v0 :int))
                       (prog (app 'tabulate (car len-p)
                                  (lam (list i-var) (app 'at xs-var (app 'mod i-var (app 'length xs-var)))))))
                  (charge ledger :verify (* n 5))
                  (when (fits-rows-p prog task rows)
                    (return-from solve-data-symmetry
                      (values prog (ledger-total ledger) (seconds-since t0)
                              "period-symmetry: y(i+p) = y(i)")))))))

          ;; (4) Cross-space index symmetry: y(sigma(i)) = tau(x(i)) for sigma in {n-1-i, (i+1) mod n, (i-1) mod n}
          (when (every #'= x-lens y-lens)
            (dolist (sig (list (list "reflect" (lambda (i m) (- m 1 i))
                                     (lambda (i-v len-e) (app '- (app '- len-e (const 1 :int)) i-v)))
                               (list "shift-left" (lambda (i m) (mod (1+ i) m))
                                     (lambda (i-v len-e) (app 'mod (app '+ i-v (const 1 :int)) len-e)))
                               (list "shift-right" (lambda (i m) (mod (1- i) m))
                                     (lambda (i-v len-e) (app 'mod (app '- i-v (const 1 :int)) len-e)))))
              (destructuring-bind (sname sfn sbuilder) sig
                (let* ((pairs (loop for r below n
                                    for x = (svref xs-col r) for y = (svref target r)
                                    for m = (length x)
                                    append (loop for i below m
                                                 collect (cons (svref x (funcall sfn i m)) (svref y i)))))
                       (pspace (make-space (length pairs) :name :cross-sym))
                       (u-var (var 'u :int))
                       (bank (make-bank pspace ops)))
                  (add-leaf bank u-var (map 'simple-vector #'car pairs))
                  (add-constant bank 0 :int) (add-constant bank 1 :int)
                  (let ((tau-cls (find-column bank (map 'simple-vector #'cdr pairs) :int 4 ledger 500000)))
                    (when tau-cls
                      (let* ((i-var (var 'v0 :int))
                             (len-e (app 'length xs-var))
                             (src-el (app 'at xs-var (funcall sbuilder i-var len-e)))
                             (body (substitute-term (cls-term tau-cls) (list (cons u-var src-el))))
                             (prog (app 'tabulate len-e (lam (list i-var) body))))
                        (charge ledger :verify (* n 5))
                        (when (fits-rows-p prog task rows)
                          (return-from solve-data-symmetry
                            (values prog (ledger-total ledger) (seconds-since t0)
                                    (format nil "cross-symmetry(~a): y(i) = ~a" sname (cls-term tau-cls)))))))))))))))
    (values nil (ledger-total ledger) (seconds-since t0) nil)))

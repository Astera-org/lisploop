;;; Experiments A1 & A2 (docs/topological_synthesis.md §3.3 & §3.4 — Claim b):
;;;   A1: Conservation-Inferred Dual Spaces (Parseval Energy Audit -> Walsh-Hadamard Transport)
;;;   A2: Intrinsic Object-Interval Endpoint Coordinates (L, R) on 1D-ARC Floating Objects
;;;
;;; Usage:
;;;   sbcl --noinform --dynamic-space-size 3000 --script docs/topological_synthesis/exp_dual_topology.lisp

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(in-package #:lisploop2)

;;; ========================================================================
;;; EXPERIMENT A1: Time <-> Frequency (Walsh-Hadamard) Dual-Space Transport
;;; ========================================================================

(defun define-chart-ops ()
  "Define exact integer 4-point Walsh-Hadamard transform wht4, scale inverse div4_all,
and finite-difference diff_chart in memory as metered object-language library functions."
  (define-function 'wht4 '(u) (list (seq-of :int))
    '(tabulate 4
       (lambda (i)
         (if (< i 2)
             (if (< i 1)
                 (+ (+ (at u 0) (at u 1)) (+ (at u 2) (at u 3)))
                 (+ (- (at u 0) (at u 1)) (- (at u 2) (at u 3))))
             (if (< i 3)
                 (- (+ (at u 0) (at u 1)) (+ (at u 2) (at u 3)))
                 (- (- (at u 0) (at u 1)) (- (at u 2) (at u 3))))))))
  (define-function 'div4_all '(u) (list (seq-of :int))
    '(tabulate (length u) (lambda (i) (/ (at u i) 4))))
  (define-function 'diff_chart '(u) (list (seq-of :int))
    '(tabulate (length u)
       (lambda (i)
         (if (= i 0) (at u 0) (- (at u i) (at u (- i 1))))))))

(defun sum-sq-vec (v)
  (loop for x across v sum (* x x)))

(defun discover-conserved-charts (candidate-ops probe-vecs ledger)
  "Audit candidate unary sequence transforms on PROBE-VECS for:
   (1) Parseval energy conservation: sum_sq(Phi(u)) / sum_sq(u) = const c > 0
   (2) Exact pullback inverse Psi such that Psi(Phi(u)) = u on all probe rows."
  (let* ((n (length probe-vecs))
         (sp (make-space n :name :chart-probe))
         (ucol (coerce probe-vecs 'simple-vector))
         (u-energy (map 'simple-vector #'sum-sq-vec ucol))
         (charts '()))
    (dolist (op-sym candidate-ops (nreverse charts))
      (let ((op-inst (find-op op-sym '((:seq :int)) nil)))
        (when op-inst
          (let ((out-buf (make-array n)))
            (multiple-value-bind (h any extra) (apply-op-column op-inst (list ucol) out-buf n)
              (declare (ignore h))
              (charge ledger :probe (+ n extra))
              (when (and any (every #'simple-vector-p out-buf))
                (let* ((ratios (loop for r below n
                                     for e0 = (svref u-energy r)
                                     for e1 = (sum-sq-vec (svref out-buf r))
                                     when (plusp e0) collect (/ e1 e0)))
                       (parseval-c (and ratios
                                        (every (lambda (q) (= q (first ratios))) ratios)
                                        (first ratios)))
                       (cvar (var 'c '(:seq :int)))
                       (ibank (make-bank sp (append '(wht4 div4_all diff_chart) *library*)
                                         :types '((:seq :int)))))
                  (add-leaf ibank cvar (copy-seq out-buf))
                  (let ((inv-cls (find-column ibank ucol '(:seq :int) 3 ledger 500000)))
                    (when inv-cls
                      (push (list :phi op-sym
                                  :psi-term (cls-term inv-cls)
                                  :parseval parseval-c)
                            charts))))))))))))

(defun fiber-determinicity-score (seq-inputs target-col ledger)
  "Explode matching-length sequences to position fibers and compute functional
dependency share of target[r, i] on {input_1[r, i], ..., input_m[r, i]}."
  (let ((lengths (map 'simple-vector #'length target-col)))
    (unless (every (lambda (col)
                     (loop for s across col for l across lengths
                           always (and (simple-vector-p s) (= (length s) l))))
                   seq-inputs)
      (return-from fiber-determinicity-score 0))
    (let ((sp (make-space (length target-col))))
      (multiple-value-bind (pos home idx) (explode sp lengths)
        (let ((t-elem (element-column (reindex home target-col) idx))
              (in-elems (mapcar (lambda (col) (element-column (reindex home col) idx))
                                seq-inputs)))
          (charge ledger :dependency (space-n pos))
          (nth-value 1 (dependency t-elem in-elems (space-n pos))))))))

(defun run-exp-a1 ()
  (format t "~%========================================================================~%")
  (format t "EXPERIMENT A1 (Claim b): Conservation-Inferred Dual Spaces (Time <-> Freq)~%")
  (format t "========================================================================~%")
  (let* ((entries (let ((*library* '())) (load-library (library-path))))
         (base-names (mapcar #'entry-name entries)))
    (define-chart-ops)
    (let* ((*library* (append '(wht4 div4_all diff_chart) base-names))
           (*solvers* (integer-solvers))
           (rng (sb-ext:seed-random-state 20261207))
           (probes (loop repeat 30
                         collect (coerce (loop repeat 4 collect (- (random 11 rng) 5))
                                         'simple-vector)))
           (disc-ledger (make-ledger))
           (charts (discover-conserved-charts
                    '(wht4 diff_chart reverse shift1 inc_all sq_all filter_pos)
                    probes disc-ledger)))
      (format t "Discovered ~d invertible charts (and Parseval conservation laws) in ~:d cells:~%"
              (length charts) (ledger-total disc-ledger))
      (dolist (ch charts)
        (format t "  Phi=~12a | Parseval E(Phi(u))/E(u) = ~6a | Discovered Psi(c) = ~a~%"
                (getf ch :phi) (or (getf ch :parseval) "none") (getf ch :psi-term)))
      (labels ((rand4 ()
                 (coerce (loop repeat 4 collect (- (random 9 rng) 4)) 'simple-vector))
               (dyadic-conv (a b)
                 (coerce (loop for i below 4
                               collect (loop for j below 4
                                             sum (* (svref a j) (svref b (logxor i j)))))
                         'simple-vector))
               (build-task (tname arity fn)
                 (let ((given '()) (held '()))
                   (dotimes (r 10)
                     (let* ((ins (loop repeat arity collect (rand4)))
                            (y (apply fn ins)))
                       (push (list (mapcar (lambda (v) (coerce v 'list)) ins) (coerce y 'list)) given)))
                   (dotimes (r 200)
                     (let* ((ins (loop repeat arity collect (rand4)))
                            (y (apply fn ins)))
                       (push (cons ins y) held)))
                   (values (read-task tname
                                      (if (= arity 1) '((xs (:seq :int))) '((xs (:seq :int)) (ys (:seq :int))))
                                      '(:seq :int)
                                      (nreverse given))
                           (nreverse held)))))
        (let ((tasks
                (list
                 (list 'dyadic-convolution 2 #'dyadic-conv)
                 (list 'dyadic-autocorrelation 1 (lambda (a) (dyadic-conv a a)))
                 (list 'spectral-diff-conv 2
                       (lambda (a b)
                         (let ((c1 (dyadic-conv a b)) (c2 (dyadic-conv b b)))
                           (coerce (loop for i below 4 collect (- (svref c1 i) (svref c2 i)))
                                   'simple-vector))))
                 (list 'double-accum-quadratic 1
                       (lambda (a)
                         (let ((s 0))
                           (coerce (loop for x across a do (incf s (+ (* x x) (* 2 x))) collect s)
                                   'simple-vector)))))))
          (dolist (tspec tasks)
            (destructuring-bind (tname arity fn) tspec
              (multiple-value-bind (task held) (build-task tname arity fn)
                (compact-terms)
                (let* ((*library* (copy-list base-names))
                       (*use-laws* nil)
                       (out-def (solve-task task :budget 15000000))
                       (p-def (outcome-program out-def))
                       (sc-def (and p-def (count-if (lambda (r) (cell= (cdr r) (program-value p-def task r))) held)))
                       (v-def (verdict out-def sc-def (length held))))
                  (compact-terms)
                  (let* ((*library* (copy-list base-names))
                         (*law-solvers* (law-solvers base-names))
                         (*use-laws* t)
                         (out-law (solve-task task :budget 15000000))
                         (p-law (outcome-program out-law))
                         (sc-law (and p-law (count-if (lambda (r) (cell= (cdr r) (program-value p-law task r))) held)))
                         (v-law (verdict out-law sc-law (length held))))
                    (compact-terms)
                    (let* ((ledger (make-ledger))
                           (rows (task-rows task))
                           (in-cols (loop for k below arity
                                          collect (map 'simple-vector (lambda (r) (nth k (car r))) rows)))
                           (t-col (map 'simple-vector #'cdr rows))
                           (primal-dep (fiber-determinicity-score in-cols t-col ledger))
                           (best-chart nil)
                           (best-dep primal-dep)
                           (best-in-dual nil)
                           (best-t-dual nil))
                      (dolist (ch charts)
                        (let* ((phi (getf ch :phi))
                               (op-inst (find-op phi '((:seq :int)) nil))
                               (n (length rows))
                               (d-ins (mapcar (lambda (col)
                                                (let ((b (make-array n)))
                                                  (multiple-value-bind (h any ex)
                                                      (apply-op-column op-inst (list col) b n)
                                                    (declare (ignore h any))
                                                    (charge ledger :probe (+ n ex))
                                                    b)))
                                              in-cols))
                               (d-targ (let ((b (make-array n)))
                                         (multiple-value-bind (h any ex)
                                             (apply-op-column op-inst (list t-col) b n)
                                           (declare (ignore h any))
                                           (charge ledger :probe (+ n ex))
                                           b)))
                               (dep (fiber-determinicity-score d-ins d-targ ledger)))
                          (when (> dep best-dep)
                            (setf best-dep dep
                                  best-chart ch
                                  best-in-dual d-ins
                                  best-t-dual d-targ))))
                      (let ((dual-prog nil))
                        (when (and best-chart (= best-dep 1))
                          (let* ((phi (getf best-chart :phi))
                                 (psi (getf best-chart :psi-term))
                                 (n (length rows))
                                 (sp-d (make-space n))
                                 (d-lens (map 'simple-vector #'length best-t-dual)))
                            (multiple-value-bind (f-pos f-home f-idx) (explode sp-d d-lens)
                              (declare (ignore f-pos))
                              (let* ((f-targ (element-column (reindex f-home best-t-dual) f-idx))
                                     (f-ins (mapcar (lambda (c) (element-column (reindex f-home c) f-idx))
                                                    best-in-dual))
                                     (f-rows (loop for p below (length f-targ)
                                                   collect (cons (mapcar (lambda (ic) (svref ic p)) f-ins)
                                                                 (svref f-targ p))))
                                     (f-params (loop for k below arity
                                                     collect (var (intern (format nil "Z~d" k) '#:lisploop2)
                                                                  :int)))
                                     (f-task (make-task :name 'dual-fiber
                                                        :params f-params
                                                        :returns :int
                                                        :rows f-rows))
                                     (*library* '())
                                     (d-out (solve-task f-task :budget 1000000)))
                                (incf (ledger-total ledger) (outcome-work d-out))
                                (when (outcome-program d-out)
                                  (let* ((kv (var 'v0 :int))
                                         (phi-p0 (app phi (first (task-params task))))
                                         (sub-in (loop for fp in f-params
                                                       for orig-p in (task-params task)
                                                       collect (cons fp (app 'at (app phi orig-p) kv))))
                                         (elem-dual (substitute-term (outcome-program d-out) sub-in))
                                         (seq-dual (app 'tabulate (app 'length phi-p0)
                                                        (lam (list kv) elem-dual))))
                                    (setf dual-prog
                                          (substitute-term psi (list (cons (var 'c '(:seq :int)) seq-dual))))))))))
                        (let ((sc-dual (and dual-prog
                                            (let ((*library* (append '(wht4 div4_all diff_chart) base-names)))
                                              (count-if (lambda (r) (cell= (cdr r) (program-value dual-prog task r)))
                                                        held)))))
                          (format t "~%Task ~a:~%" tname)
                          (format t "  Fiber determinicity: primal=~,3f -> dual(~a)=~,3f~%"
                                  (float primal-dep) (and best-chart (getf best-chart :phi)) (float best-dep))
                          (format t "  1. Primal v2 default (15M): verdict=~10a cells=~10:d held=~@[~d~]/~d~%"
                                  v-def (outcome-work out-def) sc-def (length held))
                          (format t "  2. Primal v2 laws=1  (15M): verdict=~10a cells=~10:d held=~@[~d~]/~d~%"
                                  v-law (outcome-work out-law) sc-law (length held))
                          (format t "  3. Dual-Space Transport:    verdict=~10a cells=~10:d held=~@[~d~]/~d~%"
                                  (if (and sc-dual (= sc-dual (length held))) :sound :unsolved)
                                  (ledger-total ledger) sc-dual (length held))
                          (when dual-prog
                            (format t "     Synthesized primal program via dual pullback: ~a~%" dual-prog)))))))))))))))

;;; ========================================================================
;;; EXPERIMENT A2: Endpoint Object-Interval Coordinates (L, R) on 1D-ARC
;;; ========================================================================

(defun run-exp-a2 ()
  (format t "~%========================================================================~%")
  (format t "EXPERIMENT A2 (Claim b/c): Intrinsic Object-Chart Space on 1D-ARC Families~%")
  (format t "========================================================================~%")
  (let* ((*library* '())
         (*solvers* (integer-solvers))
         (rng (sb-ext:seed-random-state 20261207)))
    (labels ((make-1darc-case (kind)
               (flet ((sample-row ()
                        (let* ((w 16)
                               (olen (+ 3 (random 5 rng)))
                               (l (+ 1 (random (- w olen 3) rng)))
                               (r (+ l olen -1))
                               (col (+ 1 (random 8 rng)))
                               (xs (make-array w :initial-element 0))
                               (ys (make-array w :initial-element 0)))
                          (ecase kind
                            (:in-place-flip
                             (loop for j from l to r
                                   do (setf (svref xs j) (+ 1 (mod (+ col (* 2 (- j l))) 9))))
                             (when (= (svref xs l) (svref xs r))
                               (setf (svref xs r) (+ 1 (mod (svref xs l) 9))))
                             (loop for j from l to r
                                   do (setf (svref ys j) (svref xs (- (+ l r) j)))))
                            (:in-place-fill
                             (setf (svref xs l) col (svref xs r) col)
                             (loop for j from l to r do (setf (svref ys j) col)))
                            (:in-place-hollow
                             (loop for j from l to r do (setf (svref xs j) col))
                             (setf (svref ys l) col (svref ys r) col))
                            (:recolor-by-span
                             (loop for j from l to r do (setf (svref xs j) col))
                             (loop for j from l to r do (setf (svref ys j) (- (1+ r) l))))
                            (:translate-right-2
                             (loop for j from l to r
                                   do (setf (svref xs j) (+ 1 (mod (+ col (- j l)) 9))))
                             (loop for j from l to r
                                   when (< (+ j 2) w)
                                     do (setf (svref ys (+ j 2)) (svref xs j)))))
                          (cons xs ys))))
                 (let ((given (loop repeat 6 for (x . y) = (sample-row)
                                    collect (list (list (coerce x 'list)) (coerce y 'list))))
                       (held (loop repeat 200 for (x . y) = (sample-row)
                                   collect (cons (list x) y))))
                   (values (read-task kind '((xs (:seq :int))) '(:seq :int) given) held)))))
      (let* ((xs-v (var 'xs '(:seq :int)))
             (jv (var 'v1 :int))
             (nz-term (app 'where (app 'length xs-v)
                           (lam (list jv) (app '< (const 0 :int)
                                               (app '* (app 'at xs-v jv) (app 'at xs-v jv))))))
             (l-term (app 'try (app 'at nz-term (const 0 :int)) (app 'length xs-v)))
             (r-term (app 'try (app 'at nz-term (app '- (app 'length nz-term) (const 1 :int)))
                          (const -1 :int))))
        (dolist (kind '(:in-place-flip :in-place-fill :in-place-hollow :recolor-by-span :translate-right-2))
          (multiple-value-bind (task held) (make-1darc-case kind)
            (compact-terms)
            (let* ((out-base (solve-task task :budget 15000000))
                   (p-base (outcome-program out-base))
                   (sc-base (and p-base (count-if (lambda (r) (cell= (cdr r) (program-value p-base task r))) held)))
                   (v-base (verdict out-base sc-base (length held))))
              (compact-terms)
              (let* ((ledger (make-ledger))
                     (rows (task-rows task))
                     (n (length rows))
                     (sp (make-space n :name :arc-root))
                     (xcol (map 'simple-vector (lambda (r) (first (car r))) rows))
                     (ycol (map 'simple-vector #'cdr rows))
                     (lens (map 'simple-vector #'length ycol)))
                (multiple-value-bind (pos home idx) (explode sp lens :name :arc-pos)
                  (let* ((npos (space-n pos))
                         (xs-pos (reindex home xcol))
                         (xi-col (element-column xs-pos idx))
                         (yi-col (element-column (reindex home ycol) idx))
                         (primal-dep (progn (charge ledger :dependency npos)
                                            (nth-value 1 (dependency yi-col (list idx xi-col) npos))))
                         (l-col-root (map 'simple-vector
                                          (lambda (xv)
                                            (multiple-value-bind (val w)
                                                (run-term l-term (list (cons 'xs xv)) :fuel 50000)
                                              (charge ledger :chart w) val))
                                          xcol))
                         (r-col-root (map 'simple-vector
                                          (lambda (xv)
                                            (multiple-value-bind (val w)
                                                (run-term r-term (list (cons 'xs xv)) :fuel 50000)
                                              (charge ledger :chart w) val))
                                          xcol))
                         (iv (var 'v0 :int))
                         (u-term (app '- iv l-term))
                         (v-term (app '- r-term iv))
                         (xm-term (app 'try (app 'at xs-v (app '+ l-term v-term)) (const 0 :int)))
                         (xs2-term (app 'try (app 'at xs-v (app '- iv (const 2 :int))) (const 0 :int)))
                         (cl-term (app 'try (app 'at xs-v l-term) (const 0 :int)))
                         (l-var (var 'l_bnd :int))
                         (r-var (var 'r_bnd :int))
                         (l-pos (reindex home l-col-root))
                         (r-pos (reindex home r-col-root))
                         (proxy-leaf-terms
                           (list (cons (app 'at xs-v iv) (app 'at xs-v iv))
                                 (cons u-term (app '- iv l-var))
                                 (cons v-term (app '- r-var iv))
                                 (cons xm-term (app 'try (app 'at xs-v (app '+ l-var (app '- r-var iv))) (const 0 :int)))
                                 (cons xs2-term (app 'try (app 'at xs-v (app '- iv (const 2 :int))) (const 0 :int)))
                                 (cons cl-term (app 'try (app 'at xs-v l-var) (const 0 :int)))))
                         (chart-leaves
                           (loop for (full-tm . eval-tm) in proxy-leaf-terms
                                 collect (multiple-value-bind (col w)
                                             (term-column eval-tm pos
                                                          (list (cons 'xs xs-pos) (cons 'v0 idx)
                                                                (cons 'l_bnd l-pos) (cons 'r_bnd r-pos)))
                                           (charge ledger :chart w)
                                           (cons full-tm col))))
                         (chart-dep (progn (charge ledger :dependency npos)
                                           (nth-value 1 (dependency yi-col (mapcar #'cdr chart-leaves) npos))))
                         (proxy-vars (loop for k below (length chart-leaves)
                                           collect (var (intern (format nil "C~d" k) '#:lisploop2) :int)))
                         (sub-p-rows (loop for r below npos
                                           collect (cons (mapcar (lambda (lf) (svref (cdr lf) r)) chart-leaves)
                                                         (svref yi-col r))))
                         (sub-task (make-task :name 'chart-fiber
                                              :params proxy-vars
                                              :returns :int
                                              :rows sub-p-rows))
                         (sub-out (solve-task sub-task :budget 1500000))
                         (chart-prog nil))
                    (incf (ledger-total ledger) (outcome-work sub-out))
                    (when (outcome-program sub-out)
                      (let* ((subst-map (pairlis proxy-vars (mapcar #'car chart-leaves)))
                             (elem-body (substitute-term (outcome-program sub-out) subst-map)))
                        (setf chart-prog (app 'tabulate (app 'length xs-v) (lam (list iv) elem-body)))))
                    (let ((sc-chart (and chart-prog
                                         (count-if (lambda (r) (cell= (cdr r) (program-value chart-prog task r)))
                                                   held))))
                      (format t "~%1D-ARC Family ~a:~%" kind)
                      (format t "  Fiber determinicity: raw-pixel=~,3f -> object-chart=~,3f~%"
                              (float primal-dep) (float chart-dep))
                      (format t "  1. Raw Pixel Topology (15M): verdict=~10a cells=~10:d held=~@[~d~]/~d~%"
                              v-base (outcome-work out-base) sc-base (length held))
                      (format t "  2. Intrinsic Object Chart:   verdict=~10a cells=~10:d held=~@[~d~]/~d~%"
                              (if (and sc-chart (= sc-chart (length held))) :sound :unsolved)
                              (ledger-total ledger) sc-chart (length held)))))))))))))

(run-exp-a1)
(run-exp-a2)
(sb-ext:exit :code 0)

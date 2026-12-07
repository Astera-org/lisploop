;;; Experiment A2b (docs/topological_synthesis.md §3.4 — Claims b & c):
;;; Signed Quadratic Level-Set Geometry (Exterior / Boundary / Open Interior) on 1D-ARC Families
;;;
;;; Usage:
;;;   sbcl --noinform --dynamic-space-size 3000 --script docs/topological_synthesis/exp_1darc_sdf.lisp

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(in-package #:lisploop2)

(defun run-1darc-levelset ()
  (format t "~%========================================================================~%")
  (format t "EXPERIMENT A2b: Signed Level-Set Geometry (Exterior / Boundary / Interior)~%")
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
                       (yi-col (element-column (reindex home ycol) idx))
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
                       (l-var (var 'l_bnd :int))
                       (r-var (var 'r_bnd :int))
                       (l-pos (reindex home l-col-root))
                       (r-pos (reindex home r-col-root))
                       ;; Signed level-set & intrinsic coordinates of the object interval [L, R]:
                       ;;   d_box(i) = (i - L + 1) * (R - i + 1):
                       ;;     <= 0 < span on exterior (i < L or i > R)
                       ;;     = span      on boundary (i = L or i = R)
                       ;;     > span      on open interior (L < i < R)
                       (dbox-full (app '* (app '+ (app '- iv l-term) (const 1 :int))
                                          (app '+ (app '- r-term iv) (const 1 :int))))
                       (dbox-eval (app '* (app '+ (app '- iv l-var) (const 1 :int))
                                          (app '+ (app '- r-var iv) (const 1 :int))))
                       (span-full (app '+ (app '- r-term l-term) (const 1 :int)))
                       (span-eval (app '+ (app '- r-var l-var) (const 1 :int)))
                       (xm-full (app 'try (app 'at xs-v (app '- (app '+ l-term r-term) iv)) (const 0 :int)))
                       (xm-eval (app 'try (app 'at xs-v (app '- (app '+ l-var r-var) iv)) (const 0 :int)))
                       (xs2-full (app 'try (app 'at xs-v (app '- iv (const 2 :int))) (const 0 :int)))
                       (cl-full (app 'try (app 'at xs-v l-term) (const 0 :int)))
                       (cl-eval (app 'try (app 'at xs-v l-var) (const 0 :int)))
                       (proxy-leaf-terms
                         (list (cons (app 'at xs-v iv) (app 'at xs-v iv))
                               (cons dbox-full dbox-eval)
                               (cons span-full span-eval)
                               (cons xm-full xm-eval)
                               (cons xs2-full xs2-full)
                               (cons cl-full cl-eval)))
                       (chart-leaves
                         (loop for (full-tm . eval-tm) in proxy-leaf-terms
                               collect (multiple-value-bind (col w)
                                           (term-column eval-tm pos
                                                        (list (cons 'xs xs-pos) (cons 'v0 idx)
                                                              (cons 'l_bnd l-pos) (cons 'r_bnd r-pos)))
                                         (charge ledger :chart w)
                                         (cons full-tm col))))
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
                    (format t "  ~18a -> verdict=~8a | cells=~7:d | held=~@[~d~]/~d | chart-expr=~a~%"
                            kind
                            (if (and sc-chart (= sc-chart (length held))) :sound :unsolved)
                            (ledger-total ledger) sc-chart (length held)
                            (outcome-program sub-out))))))))))))

(run-1darc-levelset)
(sb-ext:exit :code 0)

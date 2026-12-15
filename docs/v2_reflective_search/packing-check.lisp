(load "load.lisp")
(in-package #:lisploop2)
;; Freeze the previous splitter to test exact tie behavior.
(defun old-pack-lots (items n width tax ledger)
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

(defun enumerated-packing (items n width tax)
  ;; Enumerate Boolean vectors in inverse lexicographic order,
  ;; recomputing each value without using either search.
  (let ((size (length items)) (best 0) answer)
    (loop for bits downfrom (1- (ash 1 size)) to 1
          when (= width (index-width (+ n (logcount bits)))) do
      (loop with saved = (- tax) with used = 0 with depth = 0 with chosen = nil
            for x in items for k downfrom (1- size) when (logbitp k bits) do
        (let ((gain (- (lot-profit x)
                       (* (lot-slope x) (- (index-width (+ n depth)) (index-width n))))))
          (when (or (logtest (lot-mask x) used) (not (plusp gain))) (return))
          (incf depth)
          (setf used (logior used (lot-mask x)))
          (push x chosen)
          (incf saved gain))
        finally (when (> saved best) (setf best saved answer (nreverse chosen)))))
    (list answer best)))

(defun check-packing (items n width tax ledger)
  (let* ((truth (enumerated-packing items n width tax))
         (old (multiple-value-list (old-pack-lots items n width tax ledger)))
         (new (multiple-value-list (pack-lots items n width tax ledger)))
         (v (second truth)))
    (assert (and (equal truth old) (equal truth new)))
    (dolist (t0 (list v (max 0 (1- v)) (1+ v)))
      (assert (equal (if (> v t0) truth '(nil 0))
                     (multiple-value-list (pack-lots items n width tax ledger t0)))))
    v))

(defun all-triples ()
  (let* ((ledger (make-ledger)) (cases 0)
         (pool (loop for mask from 1 to 3 append
                 (loop for profit from 1 to 3 append
                   (loop for slope from 0 to 2 by 2 collect
                     (make-lot :profit profit :slope slope :mask mask))))))
    (dolist (x pool)
      (dolist (y pool)
        (dolist (z pool)
          (let ((items (list x y z)))
            (dolist (n '(1 2 3 4))
              (loop for width from (index-width (1+ n)) to (index-width (+ 3 n)) do
                (check-packing items n width 1 ledger)
                (incf cases)))))))
    (format t "Exhaustive triples ~d~%" cases)))

(defun larger-graphs (total)
  (let ((ledger (make-ledger)) (rng (sb-ext:seed-random-state 20261214)) (checks 0) (wins 0))
    (loop for k below total for size = (random 13 rng) for n = (random 18 rng)
          for tax = (random 32 rng) for degree = (1+ (random 9 rng))
          for items = (loop repeat size collect
                          (make-lot :mask (ash (random (ash 1 degree) rng) (* 31 (random 4 rng)))
                                    :profit (1+ (random 17 rng)) :slope (random 13 rng))) do
      (loop for width from (index-width (1+ n)) to (index-width (+ n size)) do
        (when (plusp (check-packing items n width tax ledger)) (incf wins))
        (incf checks)))
    (format t "Generated panels ~d  widths ~d  profitable ~d~%" total checks wins)))

(all-triples)
(larger-graphs 10000)

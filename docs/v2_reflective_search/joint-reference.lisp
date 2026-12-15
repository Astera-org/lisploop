;;; Independent price check, including orders hidden by sorting the search.
(load "gates/common.lisp")
(in-package #:lisploop2)
(unless (fboundp 'dictionary-proposals) (load (merge-pathnames "joint.lisp" *load-truename*)))

;;; Each source program and replacement is given by (fixed . references)
;;; with a bit per possible use. Competing offers can share recipients.
(defstruct sample-code decl calls)

(defun code-length-at (cost width)
  (+ (car cost) (* (cdr cost) width)))

(defun savings (code source width)
  (loop for pair in (sample-code-calls code) for i = (car pair)
        sum (max 0 (- (code-length-at (aref source i) width) (code-length-at (cdr pair) width)))))

(defun recipient-set (code)
  (loop for (i) in (sample-code-calls code) sum (ash 1 i)))

(defun fake-pricing (items n source ledger)
  (let ((base (index-width n)))
    (loop for width from (index-width (1+ n)) to (index-width (+ n (length items)))
          for tax = (loop for old across source sum (* (cdr old) (- width base)))
          for choices = (loop for code in items for decl = (sample-code-decl code)
                              for profit = (- (savings code source width) (code-length-at decl base))
                              when (plusp profit)
                                collect (make-lot :profit profit :slope (cdr decl)
                                                  :mask (recipient-set code)))
          maximize (nth-value 1 (pack-lots (sort choices #'> :key #'lot-slope) n width tax ledger)))))

(defun brute-price (items n source)
  ;; Enumerate *every ordered subset*, then assign replacements under
  ;; that width and pay every original expression without a replacement.
  (let ((original (loop for old across source sum (code-length-at old (index-width n))))
        (programs (make-array (length source))) (best 0) (tries 0))
    (labels ((price (stack cost width)
               (incf tries)
               (map-into programs (lambda (old) (code-length-at old width)) source)
               (loop with used = nil for code in stack do
                 (loop for (i . replacement) in (sample-code-calls code)
                       for proposed = (code-length-at replacement width) do
                         (when (member i used) (return-from price))
                         (push i used)
                         (setf (aref programs i) (min proposed (aref programs i)))))
               (setf best (max best (- original cost (reduce #'+ programs)))))
             (visit (left stack cost scope)
               (price stack cost (index-width scope))
               (dolist (code left)
                 (visit (remove code left) (cons code stack)
                        (+ cost (code-length-at (sample-code-decl code) (index-width scope))) (1+ scope)))))
      (visit items nil 0 n)
      (values best tries))))

(let ((rng (sb-ext:seed-random-state 310773)) (ledger (make-ledger))
      (tried 0) (positive 0) (samples 10000))
  (flet ((cost () (cons (1+ (random 64 rng)) (1+ (random 10 rng)))))
    (dotimes (i samples)
      (let* ((n (1+ (random 35 rng))) (m (1+ (random 10 rng)))
             (programs (map-into (make-array m) #'cost))
             (offers (loop repeat (1+ (random 6 rng))
                           collect (make-sample-code :decl (cost)
                                      :calls (loop for j below m when (zerop (random 3 rng))
                                                   collect (cons j (cost)))))))
        (multiple-value-bind (reference count) (brute-price offers n programs)
          (incf tried count)
          (when (plusp reference) (incf positive))
          (assert (= reference (fake-pricing offers n programs ledger)))))))
  (format t "Verified ~d catalogs, ~d positive. Compared ~d ordered subsets to ~d search nodes.~%"
          samples positive tried (ledger-total ledger)))

;;; Forty functions written by hand, in the kernel's own term language, to stand as distractors
;;; in measurements. They are not part of the kernel and nothing in the kernel loads this file.

(in-package #:lisploop2)

(defparameter *distractor-definitions*
  '(;; a sequence to a sequence
    (rev (s) ((:seq :int)) (tabulate (length s) (lambda (i) (at s (- (- (length s) i) 1)))))
    (neg-all (s) ((:seq :int)) (tabulate (length s) (lambda (i) (- 0 (at s i)))))
    (sq-all (s) ((:seq :int)) (tabulate (length s) (lambda (i) (* (at s i) (at s i)))))
    (dec-all (s) ((:seq :int)) (tabulate (length s) (lambda (i) (- (at s i) 1))))
    (abs-all (s) ((:seq :int)) (tabulate (length s) (lambda (i) (if (< (at s i) 0) (- 0 (at s i)) (at s i)))))
    (parities (s) ((:seq :int)) (tabulate (length s) (lambda (i) (mod (at s i) 2))))
    (tail (s) ((:seq :int)) (tabulate (- (length s) 1) (lambda (i) (at s (+ i 1)))))
    (init (s) ((:seq :int)) (tabulate (- (length s) 1) (lambda (i) (at s i))))
    (prefix-sums (s) ((:seq :int)) (scan 0 (lambda (a x) (+ a x)) s))
    (running-max (s) ((:seq :int)) (scan (at s 0) (lambda (a x) (if (< a x) x a)) s))
    (diffs (s) ((:seq :int)) (tabulate (- (length s) 1) (lambda (i) (- (at s (+ i 1)) (at s i)))))
    (every-other (s) ((:seq :int)) (tabulate (/ (+ (length s) 1) 2) (lambda (i) (at s (* i 2)))))
    (positives (s) ((:seq :int)) (gather s (where (length s) (lambda (j) (< 0 (at s j))))))
    (nonzeros (s) ((:seq :int)) (gather s (where (length s) (lambda (j) (if (= 0 (at s j)) false true)))))
    (rotate1 (s) ((:seq :int)) (tabulate (length s) (lambda (i) (at s (mod (+ i 1) (length s))))))
    (mirror (s) ((:seq :int))
     (tabulate (* 2 (length s))
      (lambda (i) (if (< i (length s)) (at s i) (at s (- (- (* 2 (length s)) i) 1))))))
    ;; a sequence to an integer
    (max-all (s) ((:seq :int)) (fold (at s 0) (lambda (a x) (if (< a x) x a)) s))
    (min-all (s) ((:seq :int)) (fold (at s 0) (lambda (a x) (if (< x a) x a)) s))
    (head (s) ((:seq :int)) (at s 0))
    (final (s) ((:seq :int)) (at s (- (length s) 1)))
    (count-pos (s) ((:seq :int)) (length (where (length s) (lambda (j) (< 0 (at s j))))))
    (count-neg (s) ((:seq :int)) (length (where (length s) (lambda (j) (< (at s j) 0)))))
    (sum-sq (s) ((:seq :int)) (fold 0 (lambda (a x) (+ a (* x x))) s))
    (alt-sum (s) ((:seq :int)) (fold 0 (lambda (a x) (- x a)) s))
    (span (s) ((:seq :int)) (- (max-all s) (min-all s)))
    ;; integers to an integer
    (max2 (a b) (:int :int) (if (< a b) b a))
    (min2 (a b) (:int :int) (if (< a b) a b))
    (absdiff (a b) (:int :int) (if (< a b) (- b a) (- a b)))
    (sq (a) (:int) (* a a))
    (magnitude (a) (:int) (if (< a 0) (- 0 a) a))
    (sgn (a) (:int) (if (< a 0) -1 (if (< 0 a) 1 0)))
    (half (a) (:int) (/ a 2))
    ;; a sequence and an integer to a sequence
    (take (s n) ((:seq :int) :int) (tabulate n (lambda (i) (at s i))))
    (drop (s n) ((:seq :int) :int) (tabulate (- (length s) n) (lambda (i) (at s (+ i n)))))
    (scale (s k) ((:seq :int) :int) (tabulate (length s) (lambda (i) (* k (at s i)))))
    (append1 (s x) ((:seq :int) :int) (tabulate (+ (length s) 1) (lambda (i) (try (at s i) x))))
    ;; two sequences to a sequence
    (zip-mul (s r) ((:seq :int) (:seq :int)) (tabulate (length s) (lambda (i) (* (at s i) (at r i)))))
    (zip-sub (s r) ((:seq :int) (:seq :int)) (tabulate (length s) (lambda (i) (- (at s i) (at r i)))))
    (zip-max (s r) ((:seq :int) (:seq :int))
     (tabulate (length s) (lambda (i) (if (< (at s i) (at r i)) (at r i) (at s i)))))
    (concat (s r) ((:seq :int) (:seq :int))
     (tabulate (+ (length s) (length r))
      (lambda (i) (if (< i (length s)) (at s i) (at r (- i (length s)))))))))

(defun define-distractors ()
  "Define every distractor as a library function, and return their names in order."
  (loop for (name params types body) in *distractor-definitions*
        do (define-function name params (mapcar #'read-type types) body)
        collect name))

(defun sample-value (type)
  (cond ((equal type :int) 2) (t (vector 3 -1 4 0 2))))

(defun uses (program names)
  "The names among NAMES that the written form of PROGRAM calls."
  (let ((found '()))
    (labels ((walk (sexp)
               (when (consp sexp)
                 (when (member (first sexp) names) (pushnew (first sexp) found))
                 (mapc #'walk (rest sexp)))))
      (walk (and program (term->sexp program))))
    (nreverse found)))

(in-package #:lisploop2)

;;; The codec's contract (plan section 9): a term decodes to itself, each term has one code, and
;;; a code that the encoder would not write is rejected.

(defparameter *codec-scope*
  (list (var 'x :int) (var 'y :int) (var 'xs '(:seq :int)) (var 'b :bool)
        (var 'f '(:fn (:int :int) :int))))

(defparameter *codec-terms*
  '((+ x (* y 2))
    (if (< x y) (- y x) 0)
    (if b x -17)
    (= b (< x 1))
    (at xs (mod x (length xs)))
    (try (/ x y) 1000000)
    (call f x (at xs 0))
    (tabulate (length xs) (lambda (v0) (+ (at xs v0) x)))
    (fold 0 (lambda (v0 v1) (+ v0 v1)) xs)
    (scan x (lambda (v0 v1) (call f v0 v1)) xs)
    (where (length xs) (lambda (v0) (< y (at xs v0))))
    (tabulate x (lambda (v0) (fold v0 (lambda (v1 v2) (+ v1 (* v2 v0))) xs)))
    (tabulate x (lambda (v0) (= v0 y)))))

(defun codec-env () (mapcar (lambda (v) (cons (term-head v) (term-type v))) *codec-scope*))

(deftest test-codec-round-trip
  (dolist (sexp *codec-terms*)
    (let* ((term (parse-term sexp (codec-env)))
           (bits (encode-term term *codec-scope*)))
      (check (eq term (canonical-term term)) (format nil "~s is written with canonical names" sexp))
      (check-equal (length bits) (term-bits term *codec-scope*) "the counter and the encoder agree")
      (check (eq term (decode-term bits (term-type term) *codec-scope*))
             (format nil "~s does not decode to itself" sexp)))))

(deftest test-codec-canonical
  (let* ((term (parse-term '(+ x (* y 2)) (codec-env)))
         (bits (encode-term term *codec-scope*)))
    ;; a truncated code and a code with trailing bits are both rejected
    (check (handler-case (progn (decode-term (subseq bits 0 (1- (length bits))) :int *codec-scope*) nil)
             (error () t)))
    (check (handler-case (progn (decode-term (concatenate 'simple-bit-vector bits #*0) :int *codec-scope*) nil)
             (error () t)))
    ;; a term decoded at the wrong type is rejected
    (check (handler-case (progn (decode-term bits :bool *codec-scope*) nil) (error () t))))
  ;; names of bound variables cost nothing, and renaming them gives the canonical term
  (let ((a (parse-term '(tabulate x (lambda (i) (+ i y))) (codec-env)))
        (b (parse-term '(tabulate x (lambda (v0) (+ v0 y))) (codec-env))))
    (check (not (eq a b)))
    (check (eq b (canonical-term a)))
    (check-equal (term-bits a *codec-scope*) (term-bits b *codec-scope*)))
  ;; a larger integer costs more bits, and the cost grows with the logarithm
  (flet ((bits (n) (term-bits (const n :int) nil)))
    (check (< (bits 0) (bits 5) (bits 1000) (bits 1000000)))
    (check (< (bits 1000000) 50)))
  ;; every integer in a range has its own code
  (let ((codes (loop for n from -40 to 40 collect (encode-term (const n :int) nil))))
    (check-equal 81 (length (remove-duplicates codes :test #'equal)))
    (check (loop for n from -40 to 40 for code in codes
                 always (eq (const n :int) (decode-term code :int nil))))))

(deftest test-hygienic-substitution
  ;; A binder is renamed away from a variable put into its body, and the decoder does the same for
  ;; the variables in scope, so a term with a free V0 under a lambda keeps its meaning through
  ;; substitution and through its code (weekend-second-audit.md section 9.2, branch weekend-astra).
  (let ((*kernel* (fresh-kernel)) (*library* nil))
    (let* ((x (var 'x :int)) (free (var 'v0 :int))
           (original (lam (list free) (app '- x free)))
           (tm (substitute-free original (list (cons x free))))
           (round (decode-term (encode-term tm (list free)) (term-type tm) (list free))))
      (check-equal (list free) (term-variables tm))
      (check (eq tm round))
      (check-equal 5 (run-term (app 'call round (const 4 :int)) '((v0 . 9))))
      ;; renaming the binders of a term leaves a free variable named like a binder alone
      (let ((captured (lam (list (var 'i :int)) (app '+ (var 'i :int) free))))
        (check-equal (list free) (term-variables (canonical-term captured))))
      ;; a construct binds by depth, skipping the names of the task's inputs
      (let ((*reserved-inputs* '(v0 v2)))
        (check-equal 'v1 (term-head (bound-var 0 :int)))
        (check-equal 'v3 (term-head (bound-var 1 :int)))))))

(deftest test-codec-type-conditioned-isolation
  ;; Type-conditioned application and function-constant coding (IRAE.md §10.2):
  ;; adding store operators whose return types cannot unify with :INT (:BOOL predicates, (:SEQ ?A)
  ;; transforms, (:TUPLE :INT :BOOL) builders, or (:TERM ?A) meta-ops) adds 0 bits to :INT terms,
  ;; while LEAST-BITS remains a valid lower bound across all internal subterm types.
  (let ((*kernel* (fresh-kernel)) (*library* '()))
    (let* ((scope (list (var 'x :int) (var 'y :int) (var 'xs '(:seq :int)) (var 'b :bool)))
           (env (mapcar (lambda (v) (cons (term-head v) (term-type v))) scope))
           (*names-in-scope* (scope-names))
           (int-tm (parse-term '(+ x (* y 2)) env))
           (cond-tm (parse-term '(if (< x y) (- y x) 0) env))
           (base-int-bits (term-bits int-tm scope))
           (base-cond-bits (term-bits cond-tm scope)))
      (dotimes (i 12)
        (let ((bp (intern (format nil "CODEC_PRED_~d" i) '#:lisploop2))
              (sp (intern (format nil "CODEC_SEQ_~d" i) '#:lisploop2)))
          (define-entry (make-entry :name bp :params '((a :int)) :returns :bool :program '(< 0 a)))
          (define-entry (make-entry :name sp :params '((s (:seq :int))) :returns '(:seq :int)
                                    :program '(tabulate (length s) (lambda (v0) (at s v0)))))))
      (let ((*names-in-scope* (scope-names)))
        (check-equal base-int-bits (term-bits int-tm scope)
                     ":BOOL and (:SEQ ?A) store growth bled bits into an :INT arithmetic term")
        (check (eq int-tm (decode-term (encode-term int-tm scope) :int scope)))
        (check (eq cond-tm (decode-term (encode-term cond-tm scope) :int scope)))
        ;; :BOOL child (< x y) inside COND-TM grew with the 12 new :BOOL predicates, while :INT stayed isolated
        (check (> (term-bits cond-tm scope) base-cond-bits))
        (check (<= (least-bits (nodes (term-size int-tm))) (term-bits int-tm scope)))
        (check (<= (least-bits (nodes (term-size cond-tm))) (term-bits cond-tm scope)))
        (let ((*name-prices* (let ((*name-counts* '((+ . 50) (< . 25) (if . 40)))) (use-prices))))
          (check (<= (least-bits (nodes (term-size cond-tm)))
                     (+ (term-bits cond-tm scope) (use-adjustment cond-tm)))))))))

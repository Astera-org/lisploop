;;; A second parser for a small explicit set of selector grammars.
(load "gates/common.lisp")
(in-package #:lisploop2)
(defvar *only-demand-tools* t)
(load (merge-pathnames "demand-check.lisp" *load-truename*))

(defun selector-spelling (tm &optional component)
  ;; Follow the result-producing operands of these specific functions.
  ;; Do not call MATCH-TYPE, UNIFORM-PROOF or SELECTED-INPUTS.
  (case (term-kind tm)
    (:var t)
    (:app
     (let ((args (term-args tm)))
       (case (op-name (term-head tm))
         (if (every (lambda (x) (selector-spelling x component)) (cdr args)))
         (try (every (lambda (x) (selector-spelling x component)) args))
         ((at sample-first) (selector-spelling (first args) :item))
         ;; Rearrangement preserves the origin of an element, unlike
         ;; the stronger requirement of selecting a whole sequence.
         (sample-two (and (eq component :item) (selector-spelling (first args) :item)))
         (left (selector-spelling (first args) 0))
         (right (selector-spelling (first args) 1))
         (tuple (and component (selector-spelling (nth component args)))))))))

(defun selector-derivation (tm q)
  (loop for edge in (derivations-edges q)
        thereis (if (term-p edge) (eq edge tm)
                    (and (eq (car edge) (term-head tm))
                         (every #'selector-derivation (term-args tm) (cdr edge))))))

(defun fixed-ops-only (tm ops)
  (or (not (eq :app (term-kind tm)))
      (and (member (term-head tm) ops)
           (every (lambda (child) (fixed-ops-only child ops)) (term-args tm)))))

(defun selector-example (kind)
  (let ((s (var 's :int)) (x (var 'x :int)) (xs (var 'xs '(:seq :int)))
        (zero (const 0 :int)) (b (var 'b :bool))
        (rows (loop for n in '(-1 0 1 2) for m in '(2 0 -1 2)
                    for seq in '(#(33 -1) #(4 6 8) #() #(22))
                    collect (list (cons 's n) (cons 'x m) (cons 'b (minusp n))
                                  (cons 'xs seq) (cons 'pair (list n m))))))
    (ecase kind
      (:guard (values (list s x zero) '((< 2) (if 3) (* 2)) rows :int 8))
      (:bool (values (list b (false) s x) '((= 2) (< 2) (if 3) (not_b 1)) rows :bool 6))
      (:lookup (values (list s x xs zero) '((at 2) (length 1) (try 2) (+ 2)) rows :int 6))
      (:tuple (values (list x (var 'pair '(:tuple :int :int)) zero) '((tuple 2) (left 1) (right 1) (+ 2))
                      rows :int 6 (mapcar (lambda (f) (apply #'find-op f))
                                          '((tuple (:int :int)) (left ((:tuple :int :int)))
                                            (right ((:tuple :int :int))) (+ (:int :int))))))
      (:library (values (list x xs zero) '((sample-first 1) (sample-two 1) (sample-shift 1) (try 2) (at 2))
                        rows :int 7))
      (:whole (values (list b xs (var 'ys '(:seq :int)))
                      '((if 3) (try 2) (sample-two 1))
                      (mapcar (lambda (env) (acons 'ys #(5 6 7) env)) rows) '(:seq :int) 6)))))

(defun input-parts (v type wanted)
  (cond ((equal type wanted) (list v))
        ((seq-type-p type) (loop for x across v append (input-parts x (second type) wanted)))
        ((eq :tuple (type-kind type)) (loop for x in v for tp in (cdr type) append (input-parts x tp wanted)))))

(defun check-selection (kind)
  (multiple-value-bind (leaves syntax rows type bound ops) (selector-example kind)
    (let* ((ledger (make-ledger)) (graph (make-forest :ledger ledger :retain-faults t))
           (root (demand-grammar graph leaves (or ops (mapcar #'car syntax)) type bound ops t))
           (terms (direct-syntax leaves syntax type bound))
           (all (if ops (remove-if-not (lambda (tm) (fixed-ops-only tm ops)) terms) terms))
           (sizes (make-array (1+ bound) :initial-element 0)) (ok 0) (fault 0))
      (dolist (tm all)
        (let* ((wanted (selector-spelling tm)) (found (selector-derivation tm root)))
          (assert (eq (not wanted) (not found)) () "Disagree ~a ~s" kind (term->sexp tm))
          (when found
            (incf (svref sizes (round (term-size tm))))
            (dolist (env rows)
              (let ((output (run-term tm env)))
                (if (status-p output) (incf fault)
                    (progn
                      (assert (loop for v in leaves thereis
                                (and (eq :var (term-kind v))
                                     (member output (input-parts (cdr (assoc (term-head v) env))
                                                                 (term-type v) type) :test #'cell=))))
                      (incf ok))))))))
      (loop with n = 0 for i from 0 to bound do
        (incf n (svref sizes i))
        (assert (= n (grammar-count root i ledger))))
      (assert (plusp ok))
      (requirement-row kind (if *prices* "weighted" "unit") bound (length all) (reduce #'+ sizes) ok fault))))

(defun selector-miss ()
  (let* ((x (var 'x :int)) (zero (const 0 :int)) (h (hole '?out :int))
         (p (demand-problem h (list h) '(((x . 1)) ((x . -3))) #(0 0))))
    (dolist (selected '(t nil))
      (let* ((expected (if selected :miss :fit))
             (trial (demand-search p (list x zero) '(+ - < if) 5 (make-ledger) 500000 :select selected)))
        (assert (eq (demand-trial-status trial) expected))))))

(let ((*kernel* (fresh-kernel)) (*library* nil))
  (define-entry (make-entry :name 'sample-first :params '((xs (:seq :int))) :returns :int
                            :program '(at xs 0)))
  (define-entry (make-entry :name 'sample-two :params '((xs (:seq :int))) :returns '(:seq :int)
                            :program '(tabulate 2 (lambda (i) (at xs (- 1 i))))))
  (define-entry (make-entry :name 'sample-shift :params '((xs (:seq :int))) :returns :int
                            :program '(+ 1 (at xs 0))))
  (requirement-row 'kind 'price 'bound 'terms 'admitted 'checked 'fault)
  (loop for *prices* in '(nil ((sample-first . 3) (+ . 2) (< . 2) (try . 2) (= . 2) (left . 2))) do
    (dolist (kind '(:guard :bool :lookup :tuple :library :whole))
      (check-selection kind))
    (selector-miss)))

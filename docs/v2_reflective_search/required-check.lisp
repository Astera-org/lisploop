;;; Compare necessary observations to all satisfying programs from a
;;; small finite language. This independent oracle does not implement
;;; tokens. Substitute concrete programs and run the actual VM.
(load "load.lisp")
(in-package #:lisploop2)
(setf *print-pretty* nil *print-case* :downcase)

(defun evidence-frame (term specs given bill)
  (let* ((target (var 'goal (term-type term)))
         (p (%make-problem :label :callback :requirement (app '= term target)
                           :rows (loop for (env . value) in given collect (acons 'goal value env)))))
    (make-demand-frame :problem p :columns specs :ledger bill)))

(defun check-answers (pattern specs given bodies)
  (let* ((ledger (make-ledger)) (frame (evidence-frame pattern specs given ledger)))
    (multiple-value-bind (status answers) (infer-answers pattern frame)
      (unless (eq status :complete)
        (error "An actual fit failed on ~s: ~s ~s" pattern given status))
      (loop for ((i . inputs) . wanted) in answers
            for leaves = (second (nth i specs))
            for env = (loop for v in leaves for x across inputs when (eq :var (term-kind v))
                             collect (cons (term-head v) x))
            for actual = (run-term (nth i bodies) env)
            do (assert (cell= actual wanted)))
      (values (length answers) (ledger-total ledger)))))

(defun small-completions (sets &optional prefix)
  (if (null sets) (list (reverse prefix))
      (loop for v in (first sets) append (small-completions (rest sets) (cons v prefix)))))

(defvar *answer-oracle* #'check-answers)

(defun check-completions (name pattern specs families environments)
  (let ((total 0) (faults 0) (points 0) (paid 0))
    (dolist (bodies (small-completions families))
      (let* ((term (substitute-term pattern (pairlis (mapcar #'first specs) bodies)))
             (rows (loop for env in environments for v = (run-term term env)
                         if (status-p v) do (incf faults) else collect (cons env v))))
        (when rows
          (multiple-value-bind (n cells) (funcall *answer-oracle* pattern specs rows bodies)
            (incf total) (incf points n) (incf paid cells)))))
    (assert (plusp total))
    (format t "~a~c~d~c~d~c~d~c~d~%" name #\Tab total #\Tab points #\Tab faults #\Tab paid)))

(defun vectors-of (n)
  (if (zerop n) '(#())
      (loop for x in '(-1 0 1) append
        (loop for xs in (vectors-of (1- n)) collect (concatenate 'simple-vector (vector x) xs)))))

(defun small-body-checks ()
  (let* ((xs (var 'xs '(:seq :int))) (x (var 'x :int)) (s (var 's :int)) (i (var 'i :int))
         (u (var 'u :int)) (zero (const 0 :int)) (one (const 1 :int))
         (k (hole 'k :int)) (h (hole 'h :int)) (g (hole 'g :bool))
         (sources (list u xs zero one))
         (math (append (list x) sources))
         (numbers (remove xs math))
         (unary (append numbers (list (app 'length xs))
                        (loop for op in '(+ - * / mod) append
                          (loop for a in numbers append
                            (loop for b in numbers collect (app op a b))))))
         (binary (cons s (loop for op in '(+ - * / mod) append
                           (loop for a in numbers append (list (app op s a) (app op a s))))))
         (predicates (list (true) (false) (app '< x u) (app '= u x) (app '< zero x)
                           (app '< (app '/ u x) x)))
         (rows (loop for a in '(-1 2) append
                 (loop for n from 0 to 3 append
                   (loop for v in (vectors-of n) collect (list (cons 'u a) (cons 'xs v))))))
         (p (lam (list x) k)) (step (lam (list s x) h)) (pred (lam (list x) g))
         (n (app 'length xs)) (y (app 'at xs i))
         (scan (app 'scan u step xs))
         (self (app 'tabulate n (lam (list i) (app 'call p y))))
         (keep (app 'where n (lam (list i) (app 'call pred y))))
         (selected (app 'gather xs keep))
         (ps (list k math)) (fs (list h (cons s math))) (gs (list g math)))
    (format t "case~cprograms~crequired~cfaults~cwork~%" #\Tab #\Tab #\Tab #\Tab)
    (flet ((measure (label tm &rest groups)
             (check-completions label tm groups
                                (loop for spec in groups collect
                                  (cond ((eq spec fs) binary) ((eq spec ps) unary) (t predicates))) rows)))
      (measure 'tabulate self ps)
      (measure 'step scan fs)
      (measure 'reduce (app 'fold u step xs) fs)
      (measure 'first (app 'at self zero) ps)
      (measure 'pair (app 'tuple selected keep) gs)
      (measure 'select selected gs)
      (measure 'positions keep gs)
      (measure 'conditional (app 'if (app 'call pred u) self xs) gs ps)
      (measure 'caught (app 'try self xs) ps)
      (measure 'compound (app 'scan u step self) fs ps)
      (measure 'observed (app 'tuple self (app 'scan u step self)) fs ps)
      (measure 'twice (app 'tabulate n (lam (list i) (app 'call p (app 'call p y)))) ps)
      (measure 'filtered (app 'scan u step selected) fs gs)
      (measure 'choice (app 'where n (lam (list i) (app 'call pred (app 'call p y)))) gs ps)
      (measure 'copy (app 'tabulate n (lam (list i) (app 'if (app 'call pred y) y u))) gs)
      (measure 'nested (app 'tabulate n (lam (list i) self)) ps)
      (measure 'doubled (app 'tuple scan (app 'fold u step xs)) fs)
      (measure 'middle (app 'tuple (app 'call p u) (app 'call p (app 'call p u))) ps))))
(unless (boundp 'cl-user::*required-load-only*) (small-body-checks))

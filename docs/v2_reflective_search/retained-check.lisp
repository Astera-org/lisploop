;;; Independent finite comparison of the answers carried between
;;; CEGIS rounds. Enumeration builds all syntax trees with ordinary
;;; term constructors. No forest code runs when building the oracle.
(load "gates/common.lisp")
(in-package #:lisploop2)

(defun tiny-ops ()
  (append (loop for f in '(+ - / try <) collect (find-op f '(:int :int)))
          (list (find-op 'if '(:bool :int :int)))))

(defun tiny-expressions (leaves bound)
  (let ((ints (make-array (1+ bound) :initial-element nil))
        (tests (make-array (1+ bound) :initial-element nil)))
    (setf (svref ints 1) leaves)
    (loop for n from 2 to bound do
      (loop for i from 1 below (1- n)
            for j = (- n i 1) do
        (dolist (x (svref ints i))
          (dolist (y (svref ints j))
            (dolist (op '(+ - / try))
              (push (app op x y) (svref ints n)))
            (push (app '< x y) (svref tests n))))
        (loop for k from 1 below j do
          (dolist (p (svref tests i))
            (dolist (x (svref ints k))
              (dolist (y (svref ints (- j k)))
                (push (app 'if p x y) (svref ints n))))))))
    (loop for xs across ints append xs)))

(defun tiny-body (tag a b)
  (let ((x (var 'x :int)) (z (const 0 :int)) (one (const 1 :int))
        (i (var 'i :int)))
    (ecase tag
      (:single a)
      (:repeated (app '+ a a))
      (:branch (app 'if (app '< x z) (app '/ one a) a))
      (:constant (app 'if (app '< x z) a (app 'try (app '/ x z) one)))
      (:positions
       (app 'at (app 'tabulate (const 3 :int) (lam (list i) a)) (app '+ one x)))
      (:both (app 'if (app '< a x) b (app 'try (app '/ one b) a)))
      (:independent (app 'try a b)))))

(defun tiny-rows (answers)
  (loop for y in answers for x from -1 collect (list (cons 'x x) (cons 'y y))))

(defun tiny-leaves (tag)
  (list (var (if (eq tag :positions) 'i 'x) :int) (const 0 :int) (const 1 :int)))

(defun pair-case-p (tag) (member tag '(:both :independent)))

(defun tiny-oracle (tag)
  ;; The requirement compares (try body 9) with a label. A fault is
  ;; therefore a value in the relation, not a filtered-out program.
  (let* ((paired (pair-case-p tag)) (xs (tiny-expressions (tiny-leaves tag) 6))
         (labels (make-hash-table :test 'equal))
         (rows (tiny-rows '(0 0 0))) (count 0) (faults 0)
         (ys (if paired (tiny-expressions (tiny-leaves tag) 6) '(nil))))
    (dolist (a xs)
      (dolist (b ys)
        (let ((cost (round (+ (term-size a) (if b (term-size b) 0)))))
          (if (> cost (if paired 7 6)) (return)
              (progn
                (incf count)
                (let* ((tm (tiny-body tag a b)) (values nil))
                  (dolist (row rows)
                    (let ((y (run-term tm row)))
                      (when (fault-p y) (incf faults) (setf y 9))
                      (assert (integerp y))
                      (setf values (append values (list y)))
                      (setf (gethash values labels) (min cost (gethash values labels 1000)))))))))))
    (values labels count faults)))

(defun tiny-frame (h predicate rows leaves ops ledger cap &optional companions)
  (let* ((p (%make-problem :hole h :type :int :rows rows :requirement predicate))
         (frame (make-demand-frame :trial (make-demand-trial) :ledger ledger :problem p
                                   :inputs leaves :retain t
                                   :graph (make-forest :ledger ledger :retain-faults t))))
    (prepare-demands frame ops cap t companions)
    frame))

(defun tiny-price (frame cap)
  (loop for k from 1 to cap
        when (demand-level frame k) return (round (demand-trial-cost (demand-frame-trial frame)))))

(defun tiny-ask (tag labels)
  (let* ((a (hole (gensym) :int)) (b (hole (gensym) :int))
         (body (tiny-body tag a b)) (pred (app '= (var 'y :int) (app 'try body (const 9 :int))))
         (leaves (tiny-leaves tag)) (ops (tiny-ops))
         (extra (when (pair-case-p tag) (list (list b leaves ops))))
         (cap (if extra 7 6)) (bill (make-ledger))
         (frame (tiny-frame a pred (tiny-rows labels) leaves ops bill cap extra)))
    (tiny-price frame cap)))

(defun tiny-proof (tag)
  (multiple-value-bind (table count faults) (tiny-oracle tag)
    (dolist (mode '(nil :traces :levels :graph))
      (let* ((*refutation-meter* (make-ledger)) (fits 0) (misses 0) (ys '(-1 0 1 2 9)))
        (dolist (u ys)
          (dolist (v ys)
            (dolist (w ys)
              (let ((*refutation-book* (and mode (make-refutation-book :mode mode))))
                (dolist (labels (list (list u) (list u v) (list u v w)))
                  (when (and mode (cdr labels)) (advance-refutations *refutation-book* (make-ledger)))
                  (let ((best (gethash labels table)) (actual (tiny-ask tag labels)))
                    (assert (eql best actual) () "~s / ~s ~s, wanted ~s got ~s" tag mode labels best actual)
                    (if actual (incf fits) (incf misses))))))))
        (assert (= 375 (+ fits misses)))
        (format t "~(~a~)~c~(~a~)~c~d~c~d~c~d~c~d" tag #\Tab (or mode :fresh) #\Tab count
                #\Tab faults #\Tab fits #\Tab misses)
        (dolist (k '(:published :matched :same :skipped :graph :overhead))
          (format t "~c~d" #\Tab (ledger-count *refutation-meter* k)))
        (terpri)
        (finish-output)))))

(defun proof-main ()
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*record* nil) (*print-pretty* nil))
    (format t "~{~(~a~)~^~c~}~%" (loop for k in '(case mode programs faults fits misses published matched same skipped graph overhead)
                                     collect k unless (eq k 'overhead) collect #\Tab))
    (mapc #'tiny-proof '(:single :repeated :branch :constant :positions :both :independent))))

(defvar cl-user::*only-refutation-tools* nil)
(unless cl-user::*only-refutation-tools* (proof-main))

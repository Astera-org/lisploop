;;; Test independence, ordering and price with several simultaneous holes.
(load "gates/common.lisp")
(in-package #:lisploop2)
(defvar *only-jump-tools* t)
(load (merge-pathnames "jump-check.lisp" *load-truename*))

(defun controlled-answers (specs body rows bound)
  (let ((p (joint-problem (caar specs) body rows (make-array (length rows) :initial-element t))))
    (values p (if (< (length specs) 6)
                  (gethash (make-array (length rows) :initial-element t)
                           (cartesian-answers body rows specs bound))
                  :large))))

(defun scale-trial (label n order expected specs body rows bound &optional negative)
  (multiple-value-bind (p reference) (controlled-answers specs body rows bound)
    (assert (or (eq reference :large) (eql reference expected)))
    (loop with signature for (name *share-questions* *jump-demands*) in *experiments* do
      (multiple-value-bind (r bill) (try-product p specs bound 600000000)
        (let ((answer (jump-signature r)))
          (if signature
              (unless negative (assert (equalp signature answer)))
              (setf signature answer))
          (unless negative
            (assert (eq (car answer) (if expected :fit :miss)))
            (when expected
              (assert (= expected (demand-trial-cost r)))
              (let ((tm (substitute-term body (demand-trial-bindings r))))
                (dolist (row rows) (assert (eq t (run-term tm row)))))))
          (apply #'requirement-row label n order bound name (first answer) (second answer)
                 (jump-counters r bill))
          (finish-output))))))

(defun price-trap (reverse negative)
  ;; Row 0 requires a value other than 1. A and B see exactly the
  ;; same inputs. The more expensive A must not close the cheaper
  ;; sibling when B misses at its reduced allowance.
  (let* ((a (hole '?a :int)) (b (hole '?b :int))
         (x (var 'x :int)) (one (const 1 :int))
         (body (app 'if (app '= x (const 0 :int)) (app '= (app '= a one) (false))
                    (app '= b (const 2 :int))))
         (ops (if reverse '((+ 2) (- 2)) '((- 2) (+ 2))))
         (specs (list (list a (list one) ops) (list b (list one) '((+ 2)))))
         (*prices* '((- . 2))))
    (scale-trial :price 2 (if reverse :plus :minus) 6 specs body
                 (list (list (cons 'x 0)) (list (cons 'x 1))) 6 negative)))

(defun scale-design (k linked label reverse)
  ;; k choices with values 0, 1 and the given parameter z (2). The last slot can return
  ;; only 0 or 1 for one unit, and can compute 2 for three units.
  (let* ((zero (const 0 :int)) (one (const 1 :int)) (two (const 2 :int))
         (x (var 'x :int))
         (holes (loop for i from 0 to k collect (hole (intern (format nil "?H~D" i)) :int)))
         (specs (append (loop for h in holes repeat k collect (list h (list zero one (var 'z :int)) nil))
                        (list (list (car (last holes)) (list zero one) '((+ 2))))))
         (rows (loop for i from 0 to k collect (list (cons 'x i) (cons 'z 2))))
         (bound (+ k (if (eq label :deeper) 3 1)))
         (body (app '= (car (last holes)) (if (eq label :easy) one two))))
    (loop for i downfrom (1- k) to 0 for h = (nth i holes) do
      (let ((value (if linked (app '+ h (nth (1+ i) holes)) h)))
        (setf body (app 'if (app '= x (const i :int)) (app '< zero value) body))))
    (scale-trial (list label (if linked :chain :independent)) (1+ k)
                 (if reverse :first :last) (unless (eq label :missing) bound)
                 specs body (if reverse (reverse rows) rows) bound)))

(let ((*kernel* (fresh-kernel)) (*library* nil) (*print-pretty* nil)
      (negative (equal (second sb-ext:*posix-argv*) "negative")))
  (jump-header '(family holes order bound method status cost))
  (dolist (rev '(nil t)) (price-trap rev negative))
  (unless (second sb-ext:*posix-argv*)
    (loop for k from 1 to 9 do
      (dolist (kind '(:easy :missing :deeper))
        (dolist (linked '(nil t))
          (dolist (rev '(nil t)) (scale-design k linked kind rev)))))))

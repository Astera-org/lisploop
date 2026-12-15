(load "load.lisp")
(in-package #:lisploop2)

;;; Reference calculation uses the written dependency DAG. Never ask
;;; the compiler to tell us which definitions ought to be enabled.
;;; See "Which definitions should the solver be allowed to call directly?"
;;; in protocol.md. Values for input 7 appear in the last column.
(defparameter *graph*
  '((f0 (+ x 1) nil 8)
    (f1 (- x 1) nil 6)
    (f2 (f0 (f0 x)) (f0) 9)
    (f3 (f1 (f1 x)) (f1) 5)
    (f4 (+ (f0 x) (f1 x)) (f0 f1) 14)
    (f5 (+ (f2 (f3 x)) (f4 x)) (f2 f3 f4) 21)))

(defun reference-names (present private)
  (let ((ok nil))
    (loop for (n nil parents) in *graph* do
      (when (and (member n present) (subsetp parents ok)) (push n ok)))
    (remove-if (lambda (n) (member n private)) (reverse ok))))

(let* ((*kernel* (fresh-kernel)) (*library* nil) (*grammar* '(+ - call)) (*names-in-scope* nil)
       (names (mapcar #'car *graph*)) (x (var 'x :int)) (bill (make-ledger))
       (type '(:fn (:int) :int)) (states 0) (distinct 0) (terms 0) (omissions 0))
  (loop for (n program) in *graph* do
    (define-entry (make-entry :name n :params '((x :int)) :returns :int :program program)))
  (let* ((heads (mapcar (lambda (n) (app n x)) names))
         (lits (mapcar (lambda (n) (const (primitive-fnval n :int) type)) names))
         (codes (mapcar (lambda (tm) (encode-term tm (list x))) heads)))
    ;; Three states for every node. A private request for an unlicensed
    ;; node must fail before reaching the continuation.
    (dotimes (i (expt 3 (length names)))
      (let* ((digits (loop for j below (length names) collect (mod (floor i (expt 3 j)) 3)))
             (present (loop for n in names for d in digits unless (zerop d) collect n))
             (private (loop for n in names for d in digits when (= d 2) collect n))
             (eligible (reference-names present nil))
             (allowed (reference-names present private))
             (*library* present))
        (incf states)
        (assert (equal (active-library) eligible))
        (cond
          ((not (subsetp private eligible))
           (let (entered)
             (assert (eq :denied
                         (handler-case
                             (call-with-private-definitions private bill (lambda () (setf entered t)))
                           (error () :denied))))
             (assert (not entered))))
          (t
           (incf distinct)
           (call-with-private-definitions
            private bill
            (lambda ()
              (assert (equal (active-library) allowed))
              (assert (equal (policy-scope names) allowed))
              (assert (equal (mapcar #'op-name (op-instances names '(:int))) allowed))
              (dolist (omit names)
                (incf omissions)
                (assert (equal (dictionary-minus *library* omit)
                               (reference-names (remove omit present) private))))
              (loop for (n nil nil answer) in *graph* for tm in heads for lit in lits
                    for bits in codes for expect = (not (null (member n allowed))) do
                (incf terms)
                (assert (eq expect (term-in-scope-p tm)))
                (assert (eq expect (term-in-scope-p lit)))
                (assert (eq expect (not (null (ignore-errors (encode-term lit nil))))))
                (assert (eq expect (not (null (ignore-errors (encode-term tm (list x)))))))
                (assert (eq expect (eq tm (ignore-errors (decode-term bits :int (list x))))))
                (when expect
                  (assert (= answer (run-term tm '((x . 7)))))
                  (assert (= answer (run-term (app 'call lit x) '((x . 7)))))))))
           (assert (equal (active-library) eligible)))))))
  (format t "states ~d admitted ~d rejected ~d term pairs ~d revocations ~d installation ~d~%"
          states distinct (- states distinct) terms omissions (ledger-total bill)))


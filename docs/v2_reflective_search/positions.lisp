(in-package #:lisploop2)

;;; Loaded immediately after the pristine kernel, before any experiment.
;;; These are trusted VM signatures, independent of any learned dictionary.
;;; A definition with the same printed operator name is never sufficient.
(defparameter *position-definitions*
  (loop for symbol in '(+ - * / mod < = if try length at tabulate where fold scan gather)
        append (copy-list (gethash symbol (kernel-opdefs *kernel*)))))

(defun uniform-use-p (a b)
  "Check a typing derivation over an uninterpreted element type. Erasing
:opaque must give exactly the original derivation. Equality is the one
polymorphic observer. It cannot consume elements or captured closures."
  (and (eq (term-kind a) (term-kind b))
       (equal (term-type a) (subst :int :opaque (term-type b)))
       (case (term-kind a)
         (:var (eq (term-head a) (term-head b)))
         (:const (and (equal (term-type a) (term-type b))
                      (cell= (term-head a) (term-head b))))
         (:lam (and (equal (mapcar #'term-head (term-head a)) (mapcar #'term-head (term-head b)))
                    (uniform-use-p (term-body a) (term-body b))))
         (:app (let* ((op (term-head b)) (def (op-def op)))
                 (and (member def *position-definitions*) (eq def (op-def (term-head a)))
                      (or (not (eq '= (op-name op)))
                          (member (first (op-args op)) '(:int :bool)))
                      (= (length (term-args a)) (length (term-args b)))
                      (every #'uniform-use-p (term-args a) (term-args b))))))))

(defun position-result (entry ledger)
  ;; Restricted to the first test language, one input of type [integer].
  (let ((name (entry-name entry)) (params (entry-params entry)))
    (when (and (= (length params) 1) (equal '(:seq :int) (second (first params))))
      (let ((tm (library-entry-ast name)))
        (when tm
          (charge ledger :typing (ceiling (* 4 (term-size tm))))
          (let ((fresh (ignore-errors (parse-term (entry-program entry)
                                         (list (cons (caar params) '(:seq :opaque)))))))
            (when (and fresh (uniform-use-p tm fresh))
              (let ((ty (term-type fresh)))
                (cond ((equal ty '(:seq :opaque)) :move)
                      ((eq ty :opaque) :read)
                      ((member ty '(:int :bool (:seq :int)) :test #'equal) :fixed))))))))))

(defconstant +shape-slots+ 257)

(defun start-projections (names ledger)
  (let ((ids (make-hash-table)))
    (charge ledger :create (length names))
    (dolist (n names)
      (let* ((e (archive-entry n)) (kind (position-result e ledger)))
        (when kind
          (charge ledger :create +shape-slots+)
          (setf (gethash (entry-definition e) ids)
                (cons kind (make-array +shape-slots+ :initial-element nil)))
          (x5-row *error-output* n kind (entry-program e)))))
    (make-history :ids ids)))

(defun read-position (kind x y ledger)
  (ecase kind
    (:fixed y)
    (:read (charge ledger :move) (svref x y))
    (:move (charge ledger :move (length y)) (map 'simple-vector (lambda (i) (svref x i)) y))))

(defun projection-reader (model arm early stats bill)
  (let ((epoch (incf (history-epoch model)))
        (observe (eq arm :observe)) (write (or early (not (eq arm :frozen))))
        (ids (history-ids model)))
    (charge bill :index)
    (lambda (op x phase)
      (block project
        (charge bill :index)
        (let ((slot (gethash (op-def op) ids)))
          (unless slot (return-from project (funcall (op-fn op) x)))
          (ecase phase (:first (incf (trials-first stats))) (:split (incf (trials-refine stats))))
          (charge bill :index 2)
          (let* ((len (length x)) (idx (mod len +shape-slots+)) (old (svref (cdr slot) idx))
                 (fuel (- *fuel* *spent*))
                 (hit (and old (or (not (eq arm :local)) (= epoch (transition-problem old)))
                           (eq (transition-op old) op) (= (transition-fuel old) fuel)
                           (= len (transition-argument old))))
                 (entry (when hit old)))
            (when hit
              (incf (trials-hits stats))
              (when (= epoch (transition-problem old)) (incf (trials-intra stats)))
              (when (and (not early) (transition-early old)) (incf (trials-from-early stats)))
              (incf (trials-cost stats) (transition-cost old)))
            (when (and write (not hit))
              (charge bill :specialize (1+ len))
              (let* ((*spent* 0) (*fuel* fuel)
                     (v (funcall (op-fn op) (iota-vector len))))
                (charge bill :specialize *spent*)
                (unless (status-p v)
                  (charge bill :index)
                  (incf (trials-writes stats))
                  (unless old (incf (history-population model)))
                  (setf entry (make-transition :op op :argument len :fuel fuel :value v :cost *spent*
                                               :problem epoch :early early)
                        (svref (cdr slot) idx) entry))))
            (unless entry (return-from project (funcall (op-fn op) x)))
            (let ((v (read-position (car slot) x (transition-value entry) bill)))
              (when observe
                (let* ((start *spent*) (actual (funcall (op-fn op) x)))
                  (assert (and (cell= v actual) (= (- *spent* start) (transition-cost entry))))
                  (return-from project actual)))
              v)))))))

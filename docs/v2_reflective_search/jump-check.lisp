;;; Exact differential test for independent uses of call traces.
(load "gates/common.lisp")
(in-package #:lisploop2)
(defvar *only-joint-tools* t)
(load (merge-pathnames "joint-check.lisp" *load-truename*))

(defparameter *experiments*
  '((:tree nil nil) (:memo t nil) (:root :root nil)
    (:jump nil t) (:memo-jump t t) (:root-jump :root t)))

(defun jump-signature (trial)
  (list (demand-trial-status trial) (demand-trial-cost trial)
        (demand-trial-witness trial)
        (loop for (nil . x) in (demand-trial-bindings trial) collect (term->sexp x))))

(defun try-product (p specs bound &optional (limit 100000000))
  (let ((bill (make-ledger)))
    (flet ((ops (xs) (mapcar #'car xs)))
      (let ((r (demand-search p (second (car specs)) (ops (third (car specs))) bound bill limit
                              :companions (loop for (h leaves sig) in (cdr specs)
                                                collect (list h leaves (ops sig))))))
        (assert (= (demand-trial-work r) (ledger-total bill)))
        (assert (<= (ledger-total bill) limit))
        (values r bill)))))

(defun jump-counters (r bill)
  (list (ledger-total bill) (demand-trial-tested r) (demand-trial-rows r) (demand-trial-observed r)
        (demand-trial-new r) (demand-trial-reused r) (demand-trial-closed r) (demand-trial-skipped r)
        (demand-trial-jumps r) (demand-trial-bypassed r) (demand-trial-unsafe r)
        (ledger-count bill :resolve) (ledger-count bill :hash) (ledger-count bill :traverse)))

(defun jump-header (names)
  (apply #'requirement-row (append names '(work tried rows observed new reused closed skipped jumps bypassed
                                         price-dependent resolve hashing traverse))))

(defun jump-exact (kind)
  (multiple-value-bind (context rows specs bound) (joint-context kind)
    (when *prices* (incf bound))
    (multiple-value-bind (answers bad sizes) (cartesian-answers context rows specs bound)
      (declare (ignore bad))
      (joint-counts (loop for (h leaves ops) in specs collect (list h leaves (mapcar #'car ops))) sizes)
      (let ((all (joint-mutations answers)) (signatures (make-hash-table :test 'equalp)))
        (loop for (name *share-questions* *jump-demands*) in *experiments* do
          (let ((totals nil))
            (maphash
             (lambda (values unused)
               (declare (ignore unused))
               (let* ((p (joint-problem (caar specs) context rows values))
                      (cost (gethash values answers)))
                 (multiple-value-bind (r bill) (try-product p specs bound)
                   (let ((signature (jump-signature r)) (counts (jump-counters r bill)))
                     (assert (eq (car signature) (if cost :fit :miss)))
                     (if cost
                         (progn
                           (assert (= cost (demand-trial-cost r)))
                           (let ((filled (substitute-term context (demand-trial-bindings r))))
                             (loop for env in rows for v across values
                                   do (assert (cell= v (run-term filled env))))))
                         (assert (null (demand-trial-bindings r))))
                     (if (eq name :tree)
                         (setf (gethash values signatures) signature)
                         (assert (equalp signature (gethash values signatures))))
                     (setf totals (if totals (mapcar #'+ totals counts) counts))))))
             all)
            (apply #'requirement-row kind (if *prices* "weighted" "unit") name
                   (hash-table-count all) (hash-table-count answers) totals)
            (finish-output)))))))

(defun jump-suite ()
  (jump-header '(context price method tasks solutions))
  (loop for *prices* in '(nil ((/ . 2) (try . 2) (< . 2) (at . 3))) do
    (dolist (kind '(:same :fault :branch :repeat :unread :three :fold :scan :caught))
      (jump-exact kind))))

(defvar *only-jump-tools* nil)
(unless *only-jump-tools*
  (let ((*kernel* (fresh-kernel)) (*library* nil) (*print-pretty* nil))
    (if (second sb-ext:*posix-argv*)
        (let ((*share-questions* :root) (*jump-demands* t)
              (sb-ext:*posix-argv* (list (first sb-ext:*posix-argv*))))
          (run-demand-checks))
        (jump-suite))))

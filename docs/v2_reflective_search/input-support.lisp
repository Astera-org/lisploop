;;; One-class control for unseen task families. Run from v2, with load-only.
;;; Only demonstrations enter the learning half.
(load "gates/x7.lisp")
(in-package #:lisploop2)

(defun independent-collisions (col ledger)
  ;; Count an unordered pair once, when its later row is visited.
  ;; No self pairs, nor pairs within a demonstration. The numerator is
  ;; sum_v sum_{a<b} multiplicity(a,v) * multiplicity(b,v).
  (let ((counts (make-hash-table :test 'equalp)) (n 0) (total 0) (hits 0))
    (loop for xs across col do
      (charge ledger :label (+ 1 (* 2 (length xs))))
      (incf total (* n (length xs)))
      (incf n (length xs))
      (loop for x across xs do (incf hits (gethash x counts 0)))
      (loop for x across xs do (incf (gethash x counts 0))))
    (when (plusp total) (/ hits total))))

(defun collision-density (root ledger)
  (loop for (tm . col) in (sequence-leaves root)
        when (member (type-kind (second (term-type tm))) '(:int :gf :bool))
          maximize (or (independent-collisions col ledger) 0)))

(defun fit-support (rec entries ledger)
  (let* ((structural (remove :replay entries :key #'entry-origin))
         (ids (remove-duplicates (loop for e in structural when (listp (entry-work e))
                                       append (copy-list (entry-work e))))))
    (loop for id in ids for p = (gethash id (record-roots rec))
          minimize (or (and p (collision-density p ledger)) 0))))

(defun support-fit (&optional (estimator #'fit-support))
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*solvers* (integer-solvers))
         (forms (x7-stage1-boundary-forms))
         (records
           (x7-call-with-arm
            :cold-p4
            (lambda ()
              (loop for f in forms
                    for tk = (read-task 'training (getf f :params) (getf f :returns) (getf f :rows))
                    collect (let ((*record* (make-record)))
                              (solve-task tk :budget 5000000)
                              (x7-serialize-record *record*))))))
         (rec (x7-merge-records records forms))
         (ledger (make-ledger)))
    (multiple-value-bind (entries pol cost scope) (x7-reflect-for-arm :full rec nil)
      (let ((limit (funcall estimator rec entries ledger)))
        (format t "Model over training supports ~s, ~d cells.~%" limit (ledger-total ledger))
        (x7-write-snapshot (x7-opt "snapshot") entries pol (+ cost (ledger-total ledger)) nil scope)
        (with-open-file (out (x7-opt "model") :direction :output :if-exists :supersede)
          (prin1 limit out))))))

(defun support-test ()
  (let ((*kernel* (fresh-kernel)) (*library* nil) (limit (first (read-forms (x7-opt "model")))))
    (multiple-value-bind (cost memo entries) (x7-load-snapshot (x7-opt "snapshot"))
      (declare (ignore memo))
      (let ((lms (remove-if (lambda (e) (member (entry-origin e) '(:replay :hof))) entries)))
        (assert (and lms limit))
        (format t "Learning ~d cells, ~d ground definitions~%" cost (length lms))
        (dolist (suite '("1darc-xfer" "eclist" "lf250"))
          (let* ((forms (getf (x7-suite-spec suite nil 1) :forms))
                 (n (length forms)) (old 0) (both 0) (density 0) (ledger (make-ledger)))
            (loop for form in forms for p = (x7-form-root-problem form) do
              (let ((use (some (lambda (e) (entry-admitted-on-root-p p (entry-name e))) lms))
                    (pass (>= (or (collision-density p ledger) 0) limit)))
                (when use (incf old))
                (when pass (incf density))
                (when (and use pass) (incf both))))
            (format t "~a ~d tasks, ~d original, ~d density, ~d both (~,2f%), ~d extra cells.~%"
                    suite n old density both (* 100d0 (/ both n)) (ledger-total ledger))))))))

(cond ((x7-flag-p "fit") (support-fit))
      ((x7-flag-p "profile") (support-test)))

(defun support-solve (k scope names with idx form budget)
  ;; No cross-task history. A separate process could evaluate each action.
  (let ((*kernel* (fresh-kernel k))
        (*scope-policy* (and with scope)) (*library* (and with names)))
    ;; FRESH-KERNEL intentionally discards the parent's routing prior.
    (when with
      (setf (kernel-route-policy *kernel*) (copy-table (kernel-route-policy k))))
    (x7-call-with-arm
     (if with :full :cold-p4)
     (lambda ()
       (let ((*use-problem-memo* :task))
         (x7-solve-one idx form budget))))))

(defun print-support-row (s items)
  (loop for (item . tail) on items do (princ item s)
        when tail do (write-char #\Tab s))
  (terpri s))

(defun support-worker ()
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*solvers* (integer-solvers))
         (cold *kernel*) (*kernel* (fresh-kernel))
         (limit (first (read-forms (x7-opt "model"))))
         (shard (x7-int-opt "shard" 0)) (n (x7-int-opt "n" 1)))
    (multiple-value-bind (cost memo entries scope) (x7-load-snapshot (x7-opt "snapshot"))
      (declare (ignore memo entries cost))
      (with-open-file (s (x7-opt "out") :direction :output :if-exists :error)
        (print-support-row s '(suite idx task family density admit charged action verdict search checked
                                fallback seconds program))
        (dolist (suite '("eclist" "lf250" "1darc-xfer"))
          (let ((spec (x7-suite-spec suite nil 1)))
            (loop for form in (getf spec :forms) for idx from 0 when (= shard (mod idx n)) do
              (let* ((ledger (make-ledger)) (root (x7-form-root-problem form))
                     (rho (or (collision-density root ledger) 0))
                     (admit (>= rho limit))
                     (work (ledger-total ledger)) (left (- (getf spec :budget) work)))
                (dolist (with '(nil t))
                  (let ((row (support-solve (if with *kernel* cold) scope *library* with idx form left)))
                    (assert (<= 0 (getf row :cells) left))
                    (assert (not (member (getf row :verdict) '(:unverified :defect))))
                    (print-support-row s (list suite idx (getf row :name) (getf row :family) rho
                                               (if admit 1 0) work (if with 1 0) (getf row :verdict)
                                               (getf row :cells) (getf row :checked-work) (getf row :fallback)
                                               (getf row :seconds) (getf row :program))))))
              (finish-output s))))))))

(when (x7-flag-p "paired") (support-worker))


(defun predictive-worker (reader scoring)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*solvers* (integer-solvers))
         (cold *kernel*) (*kernel* (fresh-kernel))
         (model (funcall reader (first (read-forms (x7-opt "model")))))
         (shard (x7-int-opt "shard" 0)) (n (x7-int-opt "n" 1))
         (dry (x7-flag-p "diagnose")))
    (multiple-value-bind (cost memo entries scope) (x7-load-snapshot (x7-opt "snapshot"))
      (declare (ignore memo cost))
      (with-open-file (s (x7-opt "out") :direction :output :if-exists :error)
        (print-support-row s '(suite idx task family bits weak proposed admit charged action verdict
                                search checked fallback seconds program))
        (dolist (suite '("eclist" "lf250" "1darc-xfer"))
          (let* ((spec (x7-suite-spec suite nil 1)) (primary 0) (weak 0) (combined 0) (work 0))
            (loop for form in (getf spec :forms) for idx from 0 when (= shard (mod idx n)) do
              (let* ((ledger (make-ledger)) (root (x7-form-root-problem form))
                     (scores (multiple-value-list (funcall scoring root model ledger)))
                     (bits (first scores)) (small (second scores))
                     (used (ledger-total ledger)) (left (- (getf spec :budget) used)))
                (incf work used)
                (when (plusp bits)
                  (incf primary)
                  (when (and dry (some (lambda (e) (and (not (member (entry-origin e) '(:hof :replay)))
                                                        (entry-admitted-on-root-p root (entry-name e)))) entries))
                    (incf combined)))
                (when (plusp small) (incf weak))
                (unless dry
                  (assert (plusp left))
                  (dolist (with '(nil t))
                    (let ((row (support-solve (if with *kernel* cold) scope *library* with idx form left)))
                      (assert (<= 0 (getf row :cells) left))
                      (assert (not (member (getf row :verdict) '(:unverified :defect))))
                      (print-support-row s (list suite idx (getf row :name) (getf row :family) bits small
                                                 (if (plusp small) 1 0) (if (plusp bits) 1 0)
                                                 used (if with 1 0) (getf row :verdict) (getf row :cells)
                                                 (getf row :checked-work) (getf row :fallback)
                                                 (getf row :seconds) (getf row :program))))))
                (finish-output s)))
            (format t "~a primary ~d weak ~d combined ~d charged ~d~%" suite primary weak combined work)))))))

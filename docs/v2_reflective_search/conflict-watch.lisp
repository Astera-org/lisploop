;;; Check the use of remembered row pairs in a full X5 scoring invocation.
;;; See "Checking the use of conflicts in released searches" in protocol.md.
;;; Read the exact worker under its own path, and enable SBCL TRACE before
;;; its command-line form. Do not redefine any function, select tasks,
;;; substitute inputs or change the work cap. The observer gets no vote.
(in-package #:cl-user)
(defvar *watch-main*)
(let* ((*load-truename* (truename "gates/x5-score.lisp"))
       (*load-pathname* *load-truename*))
  (with-open-file (in *load-truename*)
    (loop for form = (read in nil :end) until (eq form :end) do
      (assert (not (boundp '*watch-main*)))
      (if (and (consp form) (eq (first form) 'destructuring-bind))
          (setf *watch-main* form)
          (eval form)))))
(in-package #:lisploop2)

(defvar *watch-stack* nil)
(defvar *watch-table*)
(defvar *watch-used*)
(defvar *watch-counts*)

(defun watch-pair (p pair)
  (let* ((i (conflict-left pair)) (j (conflict-right pair))
         (target (problem-target p)))
    (assert (and (member pair (problem-conflicts p))
                 (< -1 i (problem-n p)) (< -1 j (problem-n p))
                 (not (cell= (svref target i) (svref target j)))))
    (incf (gethash pair *watch-used* 0))
    (values i j)))

(defun watch-support (frame i j)
  ;; Early releases used a guard column and polarity. Later releases
  ;; pass the exact support as a bit vector, possibly from deeper tests.
  (let ((mask (third frame)))
    (if (typep mask 'bit-vector)
        (assert (= 1 (bit mask i) (bit mask j)))
        (let ((column (cls-col mask)) (side (fourth frame)))
          (assert (and (eq side (svref column i)) (eq side (svref column j))))))))

(defun watch-rejection (args pair)
  (let* ((enclosing (first *watch-stack*)) (role (first enclosing))
         (p (second enclosing)) (columns (second args)))
    (assert (member pair (first args)))
    (multiple-value-bind (i j) (watch-pair p pair)
      (assert (and columns (every (lambda (col) (cell= (svref col i) (svref col j))) columns)))
      (ecase role
        ((check-coordinates check-columns)
         (incf (gethash (if (cdr columns) :joint :single) *watch-counts* 0)))
        (supported-coordinate
         (watch-support enclosing i j)
         (incf (gethash :guarded *watch-counts* 0)))))))

(defun watch-reading (args pair)
  (destructuring-bind (p sequences indices ledger) args
    (declare (ignore ledger))
    (flet ((reading (i)
             (let ((v (svref sequences i)) (k (svref indices i)))
               (assert (and (integerp k) (< -1 k (length v))))
               (svref v k))))
      (multiple-value-bind (i j) (watch-pair p pair)
        (assert (cell= (reading i) (reading j)))
        (incf (gethash :address *watch-counts* 0))))))

(defun watch-answer (row)
  (let ((n (hash-table-count *watch-used*)))
    (apply #'x5-row *watch-table* (first row) n
           (loop for k in '(:entered :left :interrupted :single :joint :guarded :address)
                 collect (gethash k *watch-counts* 0)))
    (finish-output *watch-table*)))

(defun watch-cuts (depth name event frame values)
  (declare (ignore depth frame))
  (if (eq event :enter)
      (progn
        (when (eq name 'x5-test-one)
          (assert (null *watch-stack*))
          (setf *watch-used* (make-hash-table) *watch-counts* (make-hash-table)))
        (when (member name '(missed-pair address-conflict-p))
          (incf (gethash :entered *watch-counts* 0)))
        (push (cons name values) *watch-stack*))
      (let ((call (pop *watch-stack*)))
        (assert (eq (first call) name))
        (cond ((eq name 'x5-test-one)
               (assert (eq event :exit))
               (watch-answer (third call)))
              ((member name '(missed-pair address-conflict-p))
               (ecase event
                 (:non-local-exit (incf (gethash :interrupted *watch-counts* 0)))
                 (:exit
                  (incf (gethash :left *watch-counts* 0))
                  (when (first values)
                    (if (eq name 'missed-pair)
                        (watch-rejection (rest call) (first values))
                        (watch-reading (rest call) (first values)))))))))))

(with-open-file (*watch-table* (merge-pathnames "cuts.tsv" (fourth sb-ext:*posix-argv*))
                               :direction :output :if-exists :error)
  (x5-row *watch-table* 'task 'used 'entered 'completed 'interrupted 'single 'joint 'guarded 'address)
  (if (fboundp 'check-columns)
      (trace :report watch-cuts x5-test-one check-columns supported-coordinate missed-pair address-conflict-p)
      (trace :report watch-cuts x5-test-one check-coordinates supported-coordinate missed-pair))
  (eval cl-user::*watch-main*)
  (assert (null *watch-stack*)))

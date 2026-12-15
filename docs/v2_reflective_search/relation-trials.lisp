;;; Compare scopes and synthesis strategies in the actual scheduler.
;;; No truth or recipe reaches the solve or the specialization pass.
(load (merge-pathnames "archive-model.lisp" *load-truename*))
(load (merge-pathnames "orders-panel.lisp" *load-truename*))
(in-package #:lisploop2)
;; This variable selects the count-only control in the earlier prototype.
;; :FULL and :SITE are evaluated with the integrated kernel.
(defvar *linear-price* :code)
;; In the frame-sharing experiment report hits paid on this root only.
(defvar *group-method* nil)
(defvar *group-counters* nil)
(defvar *child-counters* nil)
(defvar *service-counters* nil)

(defun score-relation (key mode row budget ledger)
  (destructuring-bind (sig id form role) row
    (declare (ignore sig))
    (let* ((task (examples-from form))
           (bill (make-ledger)) (judge (make-ledger))
           (*group-method* (case mode (:serving :augment)
                             ((:frame :both :quick :native :augment) mode)))
           (*linear-meter* (make-list (cond (*child-counters* 9) (*group-counters* 6) (t 3)) :initial-element 0))
           (*use-linear-pullbacks* (case mode ((:direct :scope :deployed) nil) (:full :full) (t t)))
           (*linear-price* (if (eq mode :order) :order :code))
           (start (get-internal-run-time)))
      (setf (task-name task) id)
      (let* ((out (solve-task task :budget budget :account bill))
             (tm (outcome-program out))
             (status (outcome-status out))
             (us (round (* 1000000 (- (get-internal-run-time) start)) internal-time-units-per-second))
             (verdict (if (eq status :solved)
                          (x5-assess tm task (task-rows (examples-from form role)) judge) :miss))
             (work (outcome-work out)))
        (assert (and (<= (first *linear-meter*) work budget) (<= work (ledger-total bill))
                     (or *use-linear-pullbacks* (zerop (first *linear-meter*)))
                     (or (null tm) (every #'definition-enabled-p (term-definitions tm)))
                     (not (eq :unverified status)) (not (eq :missing verdict))
                     (zerop (kernel-offers-refused *kernel*))))
        (apply #'x5-row t key mode (getf form :name) (outcome-winner out) status verdict work
               (- (ledger-total bill) work) (ledger-total judge) us (ledger-total ledger)
               (length *library*) (append *linear-meter*
                 (when *service-counters*
                   (list (or (outcome-wake-banks out) 0)
                         (count-if (lambda (nm)
                                     (hof-entry-spec (archive-entry nm))) *library*)))
                 (list (and tm (term->sexp tm)))))
        (finish-output)))))

(defun relation-study (key a panel budget mode)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (ledger (make-ledger))
         (extend (not (member mode '(:direct :existing)))))
    (loop for form in (agenda-entries a) do (define-entry (form-entry form)))
    (let* ((*library* (archive-names a)) (source (prepare-transfer *library* ledger)))
      (dolist (sig (remove-duplicates (mapcar #'first panel) :test #'equal :from-end t))
        (let ((view (specialize-transfer source (second sig) (third sig) ledger :retain t :relations extend)))
          (with-transfer-view (view)
            (assert (equal *library* (active-library)))
            (loop for row in panel when (equal (first row) sig) do
              (compact-terms)
              (score-relation key mode row budget ledger))))))))

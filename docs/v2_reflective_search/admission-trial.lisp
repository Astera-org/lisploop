;;; Fixed-state comparisons at nomination time. The original campaign
;;; already priced both views. It has yet to vote on the first group.
(defvar cl-user::*load-isolated-only* t)
(load (merge-pathnames "isolated.lisp" *load-truename*))
(in-package #:lisploop2)

(defun price-original-placement (a items d out panel cap reproduce)
  (let* ((batch (agenda-campaign a)) (prior (campaign-base batch))
         (new (getf d :proposed)) (wide (add-to-view a prior :general new))
         (proposed (remove-if (lambda (n) (member n (first prior))) (first wide)))
         (seen (make-hash-table))
         (*trial-observer*
           (lambda (kind rows calls)
             (when (eq :wide kind)
               (let ((groups (loop for ops in calls
                                   for names = (remove-if-not (lambda (name) (member name ops)) proposed)
                                   when names collect (cons :general names))))
                 (dolist (nm items)
                   (setf (gethash nm seen)
                         (list (agenda-steps a) (count-if (lambda (g) (member nm (cdr g))) groups))))
                 (when reproduce
                   (assert (equal groups (remove-if-not (lambda (g) (eq :general (car g)))
                                                        (getf d :groups)))))))
             (when (and reproduce (member kind '(:base :wide)))
               (let* ((base-p (eq :base kind))
                      (summary (if base-p (getf d :initial) (second (assoc :general (getf d :views)))))
                      (original (if base-p (campaign-baseline batch)
                                    (cdr (assoc (cons cap wide) (campaign-prices batch) :test #'equal)))))
                 (assert (and (equal rows original) (equal (trial-summary rows) summary))))))))
    (assert (and (= 64 (length panel)) (eq (campaign-stage batch) :groups)
                 (equal prior (list (agenda-active a) (agenda-composed a)))
                 (subsetp items proposed) (every (lambda (n) (eq :lifted (entry-note (archive-entry n)))) items)))
    (let ((before (write-arm out a panel seen :base nil cap nil)))
      (write-arm out a panel seen :wide new cap before)
      (write-arm out a panel seen :all-lifted items cap before)
      (dolist (nm items) (write-arm out a panel seen :lifted (list nm) cap before)))))

(defun replay-admission (file identity mode output)
  (let* ((*kernel* (fresh-kernel)) (*record* nil) (*library* nil)
         (*use-order-transport* t) (*use-degree-transport* t) (*use-packed-witnesses* t)
         (*stage-witnesses* t) (*fixed-module-panel* t) (*refine-requirements* :select)
         (*open-calls* :branch) (*infer-callbacks* t))
    (destructuring-bind (a items d) (read-forms file)
      (let* ((shop (x5-workshop (agenda-seed a) identity 24 24 5000000 1000000 a))
             (panel (workshop-panel shop)))
        (with-open-file (out output :direction :output :if-exists :error)
          (x5-row out 'seed 'cap 'consumer 'kind 'names 'campaign 'nominations 'active 'width 'passes
                  'work 'callback 'demand 'seconds 'verdicts 'costs 'uses)
          (with-workshop-model (shop)
            (dolist (cap '(1000000 5000000))
              (price-original-placement a items d out panel cap
                                        (and (= cap 1000000) (equal mode "original"))))))))))

(apply #'replay-admission (rest sb-ext:*posix-argv*))

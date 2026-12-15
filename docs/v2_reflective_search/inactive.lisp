;;; Negative controls. All learning has stopped. A controller can
;;; change the schedule even when there is no legal direct placement.
(defvar cl-user::*load-isolated-only* t)
(load (merge-pathnames "isolated.lisp" *load-truename*))
(in-package #:lisploop2)

(defun four-input-control (a boolean)
  (let* ((id (if boolean 'unasked 'unplaceable))
         (op (make-entry :name id :origin :hof :note :control
                         :params '((update (:fn (:int) :int)) (a (:seq :int)) (b (:seq :int))
                                   (c (:seq :int)) (d (:seq :int)))
                         :returns (seq-of (if boolean :bool :int))
                         :program (if boolean
                                      '(tabulate (length a) (lambda (i) (< (call update i) 0)))
                                      '(tabulate (length a) (lambda (i) (call update i))))))
         (name (define-entry op)))
    (setf (agenda-entries a) (append (agenda-entries a) (list (entry-form op))))
    name))

(defun extra-input-entries (a)
  ;; Only the two-sequence signature in the observed alignment proposals.
  (loop for name in (archive-names a) for e = (archive-entry name)
        when (and (eq :lifted (entry-note e))
                  (equal (mapcar #'second (entry-params e))
                         '((:fn (:int) :int) (:seq :int) (:seq :int))))
          collect name))

(defun measure-absent (file identity budget output)
  (let* ((*kernel* (fresh-kernel)) (*record* nil) (*library* nil)
         (*use-order-transport* t) (*use-degree-transport* t)
         (*use-packed-witnesses* t) (*stage-witnesses* t)
         (*refine-requirements* :select)
         (a (first (read-forms file))) (seen (original-nominations a (pathname file)))
         (shop (x5-workshop (agenda-seed a) identity 24 24 5000000 1000000 a))
         (panel (workshop-panel shop)) (cap (parse-integer budget))
         (actual (extra-input-entries a))
         (control (four-input-control a nil)) (other (four-input-control a t)))
    (assert (and (= 64 (length panel)) (= 1 (length actual))
                 (every (lambda (nm) (notany (lambda (x) (fn-type-p (second x)))
                                              (entry-params (archive-entry nm)))) (deployed-names a))))
    (dolist (v panel)
      (assert (and (equal '((:seq :int)) (mapcar #'term-type (task-params (validation-task v))))
                   (not (equal '(:seq :bool) (task-returns (validation-task v)))))))
    (with-open-file (out output :direction :output :if-exists :error)
      (x5-row out 'seed 'cap 'consumer 'kind 'names 'campaign 'nominations 'active 'width 'passes
              'work 'callback 'demand 'seconds 'verdicts 'costs 'uses)
      (let* ((*open-calls* nil) (base (write-arm out a panel seen :base nil cap nil)))
        (loop for label in '(:enabled :traditional :inactive)
              for *open-calls* in '(:branch nil nil) for *use-hof-routes* in '(t t nil) do
                (dolist (name (list (car actual) control other))
                  (let ((*library* (deployed-names a)))
                    (write-arm out a panel seen label (list name) cap base))))))))

(defvar cl-user::*load-absent-only* nil)
(unless cl-user::*load-absent-only* (apply #'measure-absent (rest sb-ext:*posix-argv*)))

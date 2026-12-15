;;; Distinguish hits on the address pair, on the filled column and
;;; a conflict found while forming a new quotient. Compare also
;;; branches for which the column was never needed.
(defvar cl-user::*load-map-rows-only* t)
(load (merge-pathnames "map-trials.lisp" *load-truename*))
(in-package #:lisploop2)

(defvar *mapping-stats*)
(defvar *current-element* nil)
(defvar *mapping-ledger* nil)

(defun count-columns (fn args)
  (multiple-value-bind (groups n conflict) (apply fn args)
    (when (eq *current-element* (first args))
      (charge *mapping-stats* :asked)
      (when conflict (charge *mapping-stats* (if groups :new :late))))
    (values groups n conflict)))

(defun count-address (fn args)
  (when *current-element* (charge *mapping-stats* :tests))
  (let ((miss (apply fn args)))
    (when (and *current-element* miss) (charge *mapping-stats* :early))
    miss))

(defun collect-uses (out)
  (let ((maps #'try-tabulate-maps) (pull #'try-one-pullback) (address #'address-conflict-p) (columns #'check-columns))
    (unwind-protect
        (progn
          (setf (symbol-function 'try-tabulate-maps)
                (lambda (&rest args)
                  (setf *mapping-ledger* (search-ledger *search*))
                  (meter-maps maps args))
                (symbol-function 'try-one-pullback)
                (lambda (&rest args)
                  (let ((*current-element* (sixth args)))
                    (charge *mapping-stats* :tries)
                    (apply pull args)))
                (symbol-function 'address-conflict-p) (lambda (&rest args) (count-address address args))
                (symbol-function 'check-columns) (lambda (&rest args) (count-columns columns args)))
          (x5-row out 'family 'rows 'cap 'tries 'tests 'early 'asked 'new 'late 'mask 'hits)
          (dolist (f '(:clock :stride :length :even-odd :mirror :negative :pad :running :point :reverse))
            (dolist (n '(6 24))
              (dolist (cap '(1000000 5000000))
                (let ((*mapping-stats* (make-ledger)) (*mapping-ledger* nil))
                  (solve-map-case *standard-output* f n cap nil)
                  (when *mapping-ledger*
                    (charge *mapping-stats* :mask (ledger-count *mapping-ledger* :pad-mask))
                    (charge *mapping-stats* :hits (ledger-count *mapping-ledger* :pad-hit)))
                  (apply #'x5-row out f n cap
                         (mapcar (lambda (k) (ledger-count *mapping-stats* k))
                                 '(:tries :tests :early :asked :new :late :mask :hits))))))))
      (setf (symbol-function 'try-tabulate-maps) maps
            (symbol-function 'try-one-pullback) pull
            (symbol-function 'address-conflict-p) address
            (symbol-function 'check-columns) columns))))

(with-open-file (stream (second sb-ext:*posix-argv*) :direction :output :if-exists :error)
  (x5-row *standard-output* 'family 'rows 'cap 'hint 'verdict 'paid 'winner 'attempts 'first 'maps 'excess 'program)
  (collect-uses stream))

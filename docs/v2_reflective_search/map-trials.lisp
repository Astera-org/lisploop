;;; Known answers from independent recurrences and index transforms.
;;; A separate set of rows checks the accepted program. Count calls to
;;; the original map procedure, restoring its binding even on failure.
(load "gates/common.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)

(defun map-clock (stride n seed d)
  (let ((y (make-array n)))
    (loop for i below n do
      (setf (svref y i)
            (if (< i stride) (+ seed i)
                (+ d (* 2 (svref y (- i stride)))))))
    (coerce y 'list)))

(defun map-answers (family xs s d)
  (let ((n (length xs)))
    (case family
      ((:clock :length) (map-clock 1 n s d))
      ((:stride :even-odd) (map-clock 2 n s d))
      (:mirror (append xs (reverse xs)))
      (:negative (append xs (mapcar #'- (reverse xs))))
      (:pad (append xs (make-list (1- n) :initial-element 0)))
      (:running (loop with prior = 0 for x in xs collect (incf prior x)))
      (:point (mapcar (lambda (x) (+ 1 (* x x))) xs))
      (:reverse (reverse xs))
      (t (error "Unknown trial")))))

(defun sample-map-cases (family rows offset)
  (let ((clock (member family '(:clock :stride))) (arguments (member family '(:length :even-odd)))
        (rng (sb-ext:seed-random-state (+ 20270331 offset))))
    (flet ((draw () (- (random 23 rng) 11)))
      (read-task 'mapping (cond (clock '((n :int) (s :int) (d :int)))
                                (arguments '((xs (:seq :int)) (s :int) (d :int)))
                                (t '((xs (:seq :int)))))
                 '(:seq :int)
                 (loop for i below rows
                       for n = (+ (if (zerop offset) 2 1) (mod i (if (zerop offset) 6 11)))
                       for s = (draw) for d = (draw) for xs = (loop repeat n collect (draw))
                       collect (list (cond (clock (list n s d)) (arguments (list xs s d)) (t (list xs)))
                                     (map-answers family xs s d)))))))

(defun absent-mapping ()
  (define-entry
   (make-entry :name 'unused
               :params '((f (:fn (:int) :int)) (a (:seq :int)) (b (:seq :int)))
               :program '(tabulate (length a) (lambda (i) (call f (at b i))))
               :returns '(:seq :int) :origin :hof)))

(defvar *map-attempts*)
(defun meter-maps (proc args)
  (let* ((ledger (search-ledger *search*)) (before (ledger-total ledger))
         (item (list before 0 (min (floor (car (last args)) 3) 1000000))))
    (push item *map-attempts*)
    (unwind-protect (apply proc args)
      (setf (second item) (- (ledger-total ledger) before)))))

(defun solve-map-case (out family n cap hint)
  (let* ((*kernel* (fresh-kernel)) (*record* nil) (*library* nil)
         (*map-attempts* nil) (*open-calls* :branch)
         (task (sample-map-cases family n 0))
         (tests (sample-map-cases family 96 1)))
    (when hint (absent-mapping))
    (let* ((result (solve-task task :budget cap))
           (program (outcome-program result))
           (verdict (cond ((not (eq :solved (outcome-status result))) :miss)
                          ((fits-rows-p program task (task-rows tests)) :checked)
                          (t :wrong))))
      (assert (and (zerop (kernel-offers-refused *kernel*)) (<= (outcome-work result) cap)))
      (x5-row out family n cap (x5-bool hint) verdict (outcome-work result)
              (outcome-winner result) (length *map-attempts*)
              (or (caar (last *map-attempts*)) -1)
              (reduce #'+ *map-attempts* :key #'second :initial-value 0)
              (loop for (nil work limit) in *map-attempts* sum (max 0 (- work limit)))
              (and program (term->sexp program)))
      (finish-output out))))

(defvar cl-user::*load-map-rows-only* nil)
(unless cl-user::*load-map-rows-only*
  (let ((fn #'try-tabulate-maps))
    (unwind-protect
        (progn
          (setf (symbol-function 'try-tabulate-maps)
                (lambda (&rest args) (meter-maps fn args)))
          (x5-row *standard-output* 'family 'rows 'cap 'hint 'verdict 'paid 'winner 'attempts 'first 'maps 'excess 'program)
          (dolist (f '(:clock :stride :length :even-odd :mirror :negative :pad :running :point :reverse))
            (dolist (n '(6 24))
              (dolist (cap '(1000000 5000000))
                (dolist (hint '(nil t)) (solve-map-case *standard-output* f n cap hint))))))
      (setf (symbol-function 'try-tabulate-maps) fn))))

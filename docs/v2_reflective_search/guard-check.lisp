;;; Independent comparison with bounded syntax including IF and TRY.
(load "gates/common.lisp")
(in-package #:lisploop2)
(defvar *only-demand-tools* t)
(load (merge-pathnames "demand-check.lisp" *load-truename*))

(let ((*kernel* (fresh-kernel)) (*library* nil) (*print-pretty* nil)
      (*divide-unused* (equal "eager" (second sb-ext:*posix-argv*))))
  (requirement-row 'context 'price 'bound 'trees 'undefined 'outcomes 'tasks 'misses
                   'comparisons 'reset 'kept 'paid)
  (loop for *prices* in '(nil ((+ . 2) (try . 2) (< . 2))) do
    (dolist (kind '(:straight :guard :fold :both :prefix :caught :keep :divide))
      (demand-differential kind (if (eq kind :divide) 7 8)
                           '((+ 2) (/ 2) (< 2) (if 3) (try 2)) t))))

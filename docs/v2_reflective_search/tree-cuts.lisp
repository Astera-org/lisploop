;;; Emit bank columns and reserve the fields labelled "generator" for
;;; recovery scoring. No ordering or proposal reads a generator field.
(defvar cl-user::*tree-functions-only* t)
(load (merge-pathnames "trees.lisp" *load-truename*))
(in-package #:lisploop2)

(defun tree-columns (seed depth coding)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*project-guards* t)
         (ledger (make-ledger)) (*search* (make-search-state :ledger ledger))
         (task (tree-table seed depth coding nil))
         (p (root-problem task (task-rows task)))
         (bank (guard-bank (ensure-bank p) ledger)))
    (flet ((emit (kind name col)
             (tree-row seed depth coding kind name
                       (format nil "~{~d~^,~}" (loop for v across col collect
                                                (case v ((t) 1) ((nil) 0) (otherwise v)))))))
      (emit :target 'y (problem-target p))
      (dolist (c (cheap-chart-classes bank 3))
        (when (values-only-p (cls-col c))
          (when (eq (cls-type c) :bool)
            (emit :guard (term->sexp (cls-term c)) (cls-col c)))
          (when (and (<= (cls-size c) 2) (not (seq-type-p (cls-type c))))
            (emit :key (term->sexp (cls-term c)) (cls-col c)))))
      (loop for (x) in (tree-names 'a depth) for (y) in (tree-names 'b depth) do
        (let* ((col (cdr (assoc (var x (if (eq coding :given) :bool :int)) (problem-leaves p))))
               (mask (if (eq coding :given) col
                         (map 'simple-vector #'< col (cdr (assoc (var y :int) (problem-leaves p)))))))
          (emit :generator x mask))))))

(tree-row 'seed 'depth 'coding 'kind 'name 'values)
(dolist (coding '(:given :comparison))
  (dolist (depth '(2 3))
    (dotimes (seed 8)
      (tree-columns seed depth coding))))

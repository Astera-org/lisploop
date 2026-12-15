;;; Independent exhaustive reference. Two inputs coincide on the
;;; first row. Every smaller expression may be hidden under an alias.
(load "gates/common.lisp")
(in-package #:lisploop2)
(defvar *forest-limit* 400000)
(unless (fboundp 'forest-search)
  (load (or (sb-ext:posix-getenv "FOREST_LISP")
            (error "Set FOREST_LISP to the packed derivation source for a pre-forest kernel."))))

(defvar *stream-edges* nil)
(defvar *split-changes* nil)
(setf *split-changes*
      (loop for word in (rest sb-ext:*posix-argv*) unless (string= word "weighted")
            collect (intern (string-upcase word) :keyword)))

(defun forest-trees (spec vars size)
  (when (= 1 size) (return-from forest-trees vars))
  (loop for (op n) in spec append
    (ecase n
      (1 (loop for x in (forest-trees spec vars (1- size)) collect (app op x)))
      (2 (loop for a from 1 to (- size 2)
               for b = (- size a 1) append
                 (loop for x in (forest-trees spec vars a) append
                   (loop for y in (forest-trees spec vars b) collect (app op x y))))))))

(defun forest-correctness (spec inputs bound)
  (let* ((types '((x :int) (y :int))) (table (make-hash-table :test 'equal))
         (count 0) (faulty 0) (queries 0)
         (vars (list (var 'x :int) (var 'y :int)))
         (names (mapcar #'car spec)))
    (loop for size from 1 to bound do
      (dolist (tm (forest-trees spec vars size))
        (let ((cost (round (term-size tm))))
          ;; Syntax size is independent of order. Every price is at
          ;; least one, so this visits every spelling inside the bound.
          (when (<= cost bound)
            (let ((col (loop for (a b) in inputs collect (run-term tm (list (cons 'x a) (cons 'y b))))))
              (incf count)
              (if (some #'status-p col) (incf faulty)
                  (setf (gethash col table) (min (gethash col table (1+ bound)) cost))))))))
    (labels ((challenge (col min)
               (let* ((task (read-task 0 types :int (mapcar #'list inputs col)))
                      (*search* (make-search-state)) (p (root-problem task (task-rows task)))
                      (res (forest-search p names (make-ledger) 10000000 :max-size bound :stream *stream-edges*))
                      (tm (witness-result-program res)))
                 (incf queries)
                 (if min
                     (progn (assert (and (eq :fit (witness-result-status res)) tm))
                            (assert (fits-rows-p tm task (task-rows task)))
                            (assert (= min (term-size tm))))
                     (assert (and (null tm) (eq :miss (witness-result-status res))))))))
      (maphash #'challenge table)
      (loop for i from -50 to 50 for col = (loop for (a b) in inputs collect (+ (* a i) b 1))
            do (challenge col (gethash col table))))
    (format t "~d trees, ~d faulty, ~d distinct defined, ~d queries, sizes and misses confirmed.~%"
            count faulty (hash-table-count table) queries)))

(define-function 'reverse-sign '(a) '(:int) '(- 0 a))
(define-function 'magnitude '(a) '(:int) '(if (< a 0) (- 0 a) a))
(dolist (*stream-edges* '(nil t))
  (format t "Checking graph, streaming ~s~%" *stream-edges*)
  (forest-correctness '((+ 2) (- 2) (* 2) (/ 2) (mod 2) (magnitude 1) (reverse-sign 1))
                    '((0 0) (0 1) (1 0) (1 1) (2 -1) (5 3) (-2 -3)) 5)
  (forest-correctness '((mod 2) (- 2) (reverse-sign 1))
                    '((2 2) (3 0) (-2 1) (3 -5) (-1 -4)) 7)
  (when (member "weighted" sb-ext:*posix-argv* :test #'string=)
    (dolist (*prices* '(((mod . 2) (- . 2)) ((mod . 2) (reverse-sign . 3))
                       ((mod . 3) (- . 1) (reverse-sign . 2)) ((- . 4) (mod . 3) (reverse-sign . 2))))
      (format t "Weighted ~s~%" *prices*)
      (forest-correctness '((mod 2) (- 2) (reverse-sign 1))
                         '((2 2) (3 0) (-2 1) (3 -5) (-1 -4)) 9))
    (dolist (*prices* '(((+ . 4) (/ . 2) (* . 3) (magnitude . 2))
                       ((/ . 3) (magnitude . 2) (reverse-sign . 3))))
      (format t "Weighted ~s~%" *prices*)
      (forest-correctness '((+ 2) (- 2) (* 2) (/ 2) (mod 2) (magnitude 1) (reverse-sign 1))
                         '((0 0) (0 1) (1 0) (1 1) (2 -1) (5 3) (-2 -3)) 6))))

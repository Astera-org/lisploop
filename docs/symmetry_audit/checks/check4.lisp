;;; Check of symmetry.md, Experiment 4b part F2: are the three extra sound tasks due to
;;; symmetry, or to having twelve rows in place of eight?
;;;
;;; The note adds four rows to each of 40 tasks: two inputs reversed and two negated, each
;;; answered by the task's true term. It compares that with the eight original rows and reports
;;; 16 sound against 13. The comparison that is missing is four extra rows of the ordinary kind.
;;; Two such arms are run here with the note's own solver and its filter off:
;;;   (a) four more inputs drawn at random, answered by the true term, as the note's rows are;
;;;   (b) four of the task's own held-out rows moved into the task, scored on the others.
(load "@S@/chk/defs4b.lisp")
(in-package #:lisploop2)

(let* ((entries (let ((*library* '())) (load-library (library-path))))
       (names (mapcar #'entry-name entries))
       (*library* (copy-list names))
       (held (remove-if-not #'btask-held (read-battery names))))
  (setf *solvers* (integer-solvers))
  (let* ((eq-tab (build-eq-table names))
         (state (sb-ext:seed-random-state 20261232))
         (px (loop repeat 20 for len = (+ 2 (random 5 state))
                   collect (coerce (loop repeat len collect (- (random 15 state) 7))
                                   'simple-vector)))
         (sym40 '()))
    ;; the note's own choice of 40 tasks, copied
    (dolist (b held)
      (when (and (< (length sym40) 40) (>= (btask-operators b) 3)
                 (= 1 (length (task-params (btask-task b)))))
        (let* ((task (btask-task b)) (p0 (term-head (first (task-params task))))
               (tt (parse-made-from (btask-made-from b) (list (cons p0 (seq-of :int)))))
               (rt (task-returns task))
               (has-sym
                 (some (lambda (sig)
                         (let ((bo (mapcar (lambda (x) (values (run-term tt (list (cons p0 x))))) px))
                               (so (mapcar (lambda (x)
                                             (values (run-term tt (list (cons p0 (apply-seq-action sig x))))))
                                           px)))
                           (some (lambda (c)
                                   (every (lambda (b1 s1)
                                            (let ((tb (apply-out-action c b1 rt)))
                                              (and (not (eq tb :inapplicable)) (cell= tb s1))))
                                          bo so))
                                 (action-outcomes-for rt))))
                       '(:reverse :neg :inc :shift1))))
          (when has-sym (push (list b tt) sym40)))))
    (setf sym40 (nreverse sym40))
    (let ((rstate (sb-ext:seed-random-state 20261240))
          (arms '("eight rows"
                  "eight rows + 4 reversed or negated (the note's)"
                  "eight rows + 4 drawn at random"
                  "eight rows + 4 of the held-out rows"))
          (sound (make-array 4 :initial-element 0))
          (imp (make-array 4 :initial-element 0))
          (cells (make-array 4 :initial-element 0)))
      (dolist (entry sym40)
        (destructuring-bind (b tt) entry
          (let* ((ot (btask-task b)) (ho (btask-held-out b))
                 (p0 (term-head (first (task-params ot))))
                 (answer (lambda (x) (cons (list x) (values (run-term tt (list (cons p0 x)))))))
                 (sym-rows (append
                            (loop for row in (subseq (task-rows ot) 0 2)
                                  collect (funcall answer (apply-seq-action :reverse (first (car row)))))
                            (loop for row in (subseq (task-rows ot) 2 4)
                                  collect (funcall answer (apply-seq-action :neg (first (car row)))))))
                 (random-rows (loop repeat 4
                                    for len = (+ 2 (random 5 rstate))
                                    collect (funcall answer
                                                     (coerce (loop repeat len
                                                                   collect (- (random 15 rstate) 7))
                                                             'simple-vector))))
                 (moved (subseq ho 0 4))
                 (rest-ho (subseq ho 4)))
            (flet ((with-rows (extra)
                     (make-task :name (task-name ot) :params (task-params ot)
                                :returns (task-returns ot) :rows (append (task-rows ot) extra)))
                   (run (k task rows)
                     (compact-terms)
                     (multiple-value-bind (p st c)
                         (solve-twopass-equiv task eq-tab :max-size 5 :use-filter nil)
                       (incf (aref cells k) c)
                       (when (eq st :solved)
                         (if (every (lambda (r) (cell= (cdr r) (program-value p task r))) rows)
                             (incf (aref sound k))
                             (incf (aref imp k)))))))
              (run 0 ot ho)
              (run 1 (with-rows sym-rows) ho)
              (run 2 (with-rows random-rows) ho)
              (run 3 (with-rows moved) rest-ho)))))
      (format t "~d tasks, the note's solver with its filter off:~%" (length sym40))
      (loop for label in arms for k from 0
            do (format t "  ~50a sound ~2d  impostor ~2d  ~:d cells~%" label
                       (aref sound k) (aref imp k) (aref cells k))))))
(finish-output)

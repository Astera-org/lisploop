;;; Check of symmetry.md, Experiment 1B: where do the four extra sound tasks come from?
;;;
;;; The note's bidirectional arm accepts the first hit and compares it only with the other hits
;;; of its own phase. The kernel's default search finishes the level after a fit and tries the
;;; rivals of the same size on made-up rows (README, decision 5). So three arms are run here on
;;; the 339 held-out tasks: the default search, the note's arm at depth 1, and the default search
;;; with *FINISH-THE-LEVEL* off, which is the kernel's own switch for the same omission.
(load "@S@/chk/defs1.lisp")
(in-package #:lisploop2)

(let* ((entries (let ((*library* '())) (load-library (library-path))))
       (names (mapcar #'entry-name entries))
       (budget 50000000))
  (setf *solvers* (integer-solvers))
  (let* ((inverses (discover-library-inverses names :max-size 4 :budget 15000000))
         (held (remove-if-not #'btask-held (read-battery names))))
    (labels ((eval-verdict (outcome b)
               (let* ((prog (outcome-program outcome))
                      (score (and prog (count-if (lambda (row)
                                                   (cell= (cdr row) (program-value prog (btask-task b) row)))
                                                 (btask-held-out b)))))
                 (verdict outcome score (length (btask-held-out b)))))
             (run-arm (label fn)
               (let ((table (make-hash-table :test 'eq)) (counts (make-hash-table)) (cells 0))
                 (dolist (b held)
                   (compact-terms)
                   (let* ((*library* (copy-list names))
                          (out (funcall fn b))
                          (v (eval-verdict out b)))
                     (setf (gethash (btask-name b) table) (list v out))
                     (incf (gethash (case v ((:underdetermined :underdetermined-with-a-fit) :undetermined)
                                          (t v))
                                    counts 0))
                     (incf cells (outcome-work out))))
                 (format t "~40a sound ~3d  impostor ~2d  not determined ~2d  unsolved ~2d  ~:d cells~%"
                         label (gethash :sound counts 0) (gethash :impostor counts 0)
                         (gethash :undetermined counts 0) (gethash :unsolved counts 0) cells)
                 table)))
      (let ((base (run-arm "default search"
                           (lambda (b) (solve-task (btask-task b) :budget budget))))
            (bidir (run-arm "the note's arm, depth 1"
                            (lambda (b) (solve-task-bidirectional (btask-task b) inverses :back-depth 1
                                                                  :budget budget :max-fwd-size 3))))
            (nofinish (run-arm "default, *finish-the-level* off"
                               (lambda (b) (let ((*finish-the-level* nil))
                                             (solve-task (btask-task b) :budget budget))))))
        (format t "~%Tasks whose verdict differs between the default search and the note's arm:~%")
        (dolist (b held)
          (destructuring-bind (vb ob) (gethash (btask-name b) base)
            (destructuring-bind (vn on) (gethash (btask-name b) bidir)
              (destructuring-bind (vf of) (gethash (btask-name b) nofinish)
                (declare (ignorable of))
                (unless (eq vb vn)
                  (format t "~%~a (~d functions), made from ~a~%" (btask-name b) (btask-operators b)
                          (btask-made-from b))
                  (format t "   default:     ~(~a~), ~:d cells, program ~a~%" vb (outcome-work ob)
                          (outcome-program ob))
                  (format t "                rival ~a~%" (outcome-rival ob))
                  (format t "   note's arm:  ~(~a~), ~:d cells, program ~a~%" vn (outcome-work on)
                          (outcome-program on))
                  (format t "   finish off:  ~(~a~)~%" vf))))))
        ;; is the rival that the default search reports a different function from the truth?
        (format t "~%For those tasks: does the default search's rival pass the held-out rows?~%")
        (dolist (b held)
          (destructuring-bind (vb ob) (gethash (btask-name b) base)
            (destructuring-bind (vn on) (gethash (btask-name b) bidir)
              (declare (ignorable on))
              (when (and (not (eq vb vn)) (outcome-rival ob))
                (let* ((rival (outcome-rival ob))
                       (score (count-if (lambda (row)
                                          (cell= (cdr row) (program-value rival (btask-task b) row)))
                                        (btask-held-out b))))
                  (format t "   ~a: the rival ~a is right on ~d of ~d held-out rows~%"
                          (btask-name b) rival score (length (btask-held-out b))))))))))))
(finish-output)

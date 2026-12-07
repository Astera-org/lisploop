;;; Experiment 1, second half: what the solved problems of the census share.
;;;   sbcl --script exp/tally.lisp CENSUS
;;; No search is run here. Three tables:
;;;   A. the kinds of problem in the record, how many were posed and solved, and their cells
;;;   B. for each kind, the readings that two or more tasks share
;;;   C. for each task, each solved problem's answer: its nodes as the kernel counts them, and
;;;      its nodes when the readings shared by at least two OTHER tasks count one node each
(load "@ROOT@/v2/gates/common.lisp")
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(load "@ROOT@/exp/tasks.lisp")
(load "@ROOT@/exp/learn.lisp")
(in-package #:lisploop2)

(let* ((census (read-census (second sb-ext:*posix-argv*)))
       (task-forms (read-forms (results-path "tasks/library-tasks.sexp")))
       (params-of (lambda (name)
                    (loop for (param type) in (getf (find name task-forms :key (lambda (f) (getf f :name))) :params)
                          collect (cons param type)))))
  ;; A
  (let ((kinds (make-hash-table :test 'equal)))
    (dolist (form census)
      (dolist (problem (getf form :problems))
        (let* ((kind (sexp-kind (getf problem :construct) (getf problem :requirement)))
               (entry (or (gethash kind kinds) (setf (gethash kind kinds) (list 0 0 0)))))
          (incf (first entry))
          (when (= 1 (getf problem :outcome)) (incf (second entry)))
          (incf (third entry) (getf problem :spent)))))
    (format t "A. The kinds of problem in the record of the 61 tasks: posed, solved, cells spent under them~%")
    (let ((lines (loop for kind being the hash-keys of kinds using (hash-value entry) collect (cons kind entry))))
      (dolist (line (sort lines #'> :key #'second))
        (format t "   ~50a ~5d ~5d ~14:d~%" (format nil "~(~{~a~^ ~}~)" (first line)) (second line) (third line) (fourth line)))))
  ;; B
  (let ((readings (learn-readings census params-of)))
    (format t "~%B. Readings that two or more tasks share, by kind of problem and hole (~d in all)~%" (length readings))
    (let ((kinds (remove-duplicates (mapcar #'reading-kind readings) :test #'equal)))
      (dolist (kind kinds)
        (format t "~%   ~(~{~a~^ ~}~), hole ~(~a~)~%" (first kind) (second kind))
        (dolist (r (readings-for readings (first kind) (second kind)))
          (format t "      ~2d tasks  ~2d nodes  ~(~s~)   ~(~{~a~^ ~}~)~%" (length (reading-tasks r)) (reading-size r)
                  (reading-sexp r) (reverse (reading-tasks r)))))))
  ;; C
  (format t "~%C. Each solved problem's answer: nodes, and nodes over the readings that two or more other tasks share~%")
  (let ((total 0) (total-over 0) (count 0) (whole 0))
    (dolist (form census)
      (let* ((name (getf form :name)) (params (funcall params-of name))
             (readings (learn-readings census params-of :leave-out name)))
        (loop for (kind hole filling) in (solved-problems form)
              do (let* ((leaves (loop for r in (readings-for readings kind hole) append (instances r params)))
                        (size (sexp-size filling)) (over (size-over filling leaves)))
                   (unless (equal kind '(root))
                     (incf count) (incf total size) (incf total-over over)
                     (when (and (= over 1) (> size 1)) (incf whole)))
                   (format t "   ~15a ~32a ~3d -> ~3d  ~(~s~)~%" (string-downcase name)
                           (format nil "~(~{~a~^ ~}~) ~(~a~)" kind hole) size over filling)))))
    (format t "~%   Over the ~d solved problems that a construct posed: ~d nodes as counted, ~d over the shared readings; ~d answers are a shared reading whole~%"
            count total total-over whole)))

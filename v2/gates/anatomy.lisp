;;; Not a gate: where a search of X4 spends its cells, task by task.
;;;
;;;   sbcl --dynamic-space-size 20000 --script gates/anatomy.lisp ARM [TASKS [MODE]]
;;;
;;; ARM is early, types or tentative, and TASKS the number of held-out tasks to run. Nothing in
;;; the kernel is changed. Four of its functions are wrapped, so that the cells of every
;;; candidate staged are counted by bank, level and pass, the cells of every step of the root
;;; problem by route, and a copy of the counts is kept each time a term comes to be held.
;;;
;;; For each task that is solved soundly, the cells spent up to the moment the answer was held
;;; are split into: the root bank's levels below the level below the answer, which any search
;;; that returns a smallest answer must enumerate; the passes of the level below the answer;
;;; the banks of the other routes; comparisons; and look-ups. That bounds what a finer order of
;;; work inside a level could save.
;;;
;;; MODE changes which routes the search has, or how it chooses among them:
;;;   all        the search as it is (the default)
;;;   leafonly   the root problem has its leaf route only: what a perfect choice of route would
;;;              cost on this battery, where every task is a composition of library functions
;;;   counts     each route's predicted cost is multiplied by a weight, the inverse of how often
;;;              that route gave the returned program on the 340 tasks kept for counts
;;;   N          the predicted cost of every route but the leaf route is multiplied by N
(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

(defun results-path (name)
  (merge-pathnames (concatenate 'string "results/" name) cl-user::*gates-directory*))

(defvar *by-bank* nil "bank -> alist of ((level . pass) . cells)")
(defvar *snapshots* nil "one for each term that came to be held, most recent first")
(defvar *root* nil)

(defun copy-counts ()
  (let ((out '()))
    (maphash (lambda (bank alist) (push (cons bank (copy-alist alist)) out)) *by-bank*)
    out))

(sb-int:encapsulate 'stage-candidate 'anatomy
  (lambda (f bank op args)
    (multiple-value-prog1 (funcall f bank op args)
      (when *by-bank*
        (let* ((cursor (bank-cursor bank))
               (key (cons (cursor-size cursor) (if (cursor-rank cursor) 2 1)))
               (alist (gethash bank *by-bank*))
               (entry (assoc key alist :test #'equal)))
          (if entry
              (incf (cdr entry) (bank-debt bank))
              (setf (gethash bank *by-bank*) (acons key (bank-debt bank) alist))))))))

(sb-int:encapsulate 'offer 'anatomy
  (lambda (f p term &rest keys)
    (let ((held (apply f p term keys)))
      (when (and held *by-bank*)
        (push (list :problem p :term term :strict (getf keys :strict)
                    :total (ledger-total (search-ledger *search*))
                    :kinds (copy-alist (ledger-counts (search-ledger *search*)))
                    :counts (copy-counts)
                    :defer (copy-list (kernel-defer-counts *kernel*)))
              *snapshots*))
      held)))

(sb-int:encapsulate 'solve-rows 'anatomy
  (lambda (f &rest args)
    (multiple-value-bind (program root) (apply f args)
      (setf *root* root)
      (values program root))))

(defvar *depth* 0)
(defvar *by-route* nil "route name -> (steps predicted spent), for the steps of the root problem")
(defvar *leaf-only* nil)

(sb-int:encapsulate 'step-problem 'anatomy
  (lambda (f p budget)
    (if (or (plusp *depth*) (null *by-route*))
        (funcall f p budget)
        (let ((*depth* 1) (before (ledger-total (search-ledger *search*))) (name :setup) (predicted 0))
          (when (problem-routes p)
            (settle p)
            (let ((live (live-routes p)))
              (when (and live (not (closed-p p)))
                (let ((route (first (sort (copy-list live) #'< :key (lambda (r) (funcall (route-cost r)))))))
                  (setf name (if (consp (route-name route)) (first (route-name route)) (route-name route))
                        predicted (funcall (route-cost route)))))))
          (multiple-value-prog1 (funcall f p budget)
            (let ((entry (or (gethash name *by-route*) (setf (gethash name *by-route*) (list 0 0 0)))))
              (incf (first entry))
              (incf (second entry) (min predicted 100000000))
              (incf (third entry) (- (ledger-total (search-ledger *search*)) before))))))))

(defvar *route-weights* nil
  "When set, an alist from a route's name to the factor by which its predicted cost is multiplied.")

(defun route-key (route) (if (consp (route-name route)) (first (route-name route)) (route-name route)))

(sb-int:encapsulate 'make-routes 'anatomy
  (lambda (f p)
    (let ((routes (funcall f p)))
      (when *route-weights*
        (dolist (r routes)
          (let ((weight (or (cdr (assoc (route-key r) *route-weights*)) 1)) (cost (route-cost r)))
            (unless (= weight 1)
              (setf (route-cost r)
                    (lambda () (min most-positive-fixnum (* weight (funcall cost)))))))))
      (if (eq *leaf-only* :leaf)
          (remove-if-not (lambda (r) (member (route-name r) '(:leaf :reorient))) routes)
          routes))))

(defun read-battery (names)
  (let ((k -1))
    (loop for form in (read-forms (results-path "tasks/battery.sexp"))
          when (every (lambda (name) (member name names)) (getf form :uses))
            collect (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns)
                                            (getf form :rows)))
                           (types (mapcar #'term-type (task-params task))))
                      (list :name (getf form :name) :task task :held (oddp (incf k))
                            :held-out (loop for (inputs output) in (getf form :held-out)
                                            collect (cons (mapcar #'read-value inputs types)
                                                          (read-value output (task-returns task)))))))))

(defun kind-of (alist kind) (or (cdr (assoc kind alist)) 0))

(let* ((arm (intern (string-upcase (second sb-ext:*posix-argv*)) :keyword))
       (limit (and (third sb-ext:*posix-argv*) (parse-integer (third sb-ext:*posix-argv*))))
       (routes (make-hash-table :test 'equal))
       (entries (let ((*library* '())) (load-library (results-path "library.sexp"))))
       (names (mapcar #'entry-name entries))
       (tasks (remove-if-not (lambda (b) (getf b :held)) (read-battery names)))
       (sums (make-hash-table :test 'equal)) (rows '()))
  (when limit (setf tasks (subseq tasks 0 (min limit (length tasks)))))
  (setf *solvers* (integer-solvers))
  (when (eq arm :tentative) (setf *vocabulary* (build-vocabulary names)))
  (let ((mode (fourth sb-ext:*posix-argv*)))
    (cond ((null mode))
          ((string= mode "all"))
          ((string= mode "leafonly")
           (setf *leaf-only* :leaf)
           (format t "The root problem has its leaf route only.~%"))
          ((string= mode "counts")
           ;; How often each route gave the program that the plain arm returned on the 340 tasks
           ;; kept for counts (routes-used.py on x4-plain.txt): leaf 273, tabulate 6, scan 2,
           ;; fold 1, where 1, the others 0. One is added to each, and a route's weight is the
           ;; leaf route's count over its own.
           (let ((counts '((:leaf . 274) (:tabulate . 7) (:scan . 3) (:fold . 2) (:where . 2)
                           (:aggregate . 1) (:aligned . 1) (:select . 1) (:index . 1) (:tuple . 1))))
             (setf *route-weights*
                   (loop for (name . count) in counts collect (cons name (round 274 count))))
             (format t "Each route's predicted cost is multiplied by a weight: ~{~(~a~)~^, ~}~%"
                     (loop for (name . weight) in *route-weights* collect (format nil "~a ~d" name weight)))))
          (t
           (let ((weight (parse-integer mode)))
             (setf *route-weights*
                   (loop for name in '(:tabulate :scan :fold :where :aggregate :aligned :select :index :tuple)
                         collect (cons name weight)))
             (format t "The predicted cost of every route but the leaf route is multiplied by ~d.~%" weight)))))
  (flet ((add (group key amount) (incf (gethash (cons group key) sums 0) amount)))
    (dolist (b tasks)
      (setf *by-bank* (make-hash-table :test 'eq) *snapshots* '() *root* nil
            *by-route* (make-hash-table :test 'eq)
            (kernel-defer-counts *kernel*) (list 0 0 0))
      (let* ((outcome (let ((*library* (copy-list names))
                            (*use-early-comparison* t)
                            (*defer-mode* (case arm (:types :types) (:tentative :labels))))
                        (compact-terms)
                        (solve-task (getf b :task) :budget 50000000)))
             (program (outcome-program outcome))
             (score (and program
                         (count-if (lambda (row) (cell= (cdr row) (program-value program (getf b :task) row)))
                                   (getf b :held-out))))
             (verdict (verdict outcome score (length (getf b :held-out))))
             (total (outcome-search-work outcome))
             (kinds (ledger-counts (kernel-last-ledger *kernel*)))
             (root-bank (and *root* (problem-bank *root*)))
             (final (copy-counts)))
        (maphash (lambda (name entry)
                   (let* ((key (cons (if (member verdict '(:sound)) "sound" (format nil "~(~a~)" verdict)) name))
                          (sum (or (gethash key routes) (setf (gethash key routes) (list 0 0 0)))))
                     (map-into sum #'+ sum entry)))
                 *by-route*)
        (flet ((bank-total (counts bank-test)
                 (loop for (bank . alist) in counts
                       when (funcall bank-test bank) sum (reduce #'+ alist :key #'cdr))))
          (cond
            ((and program (eq verdict :sound))
             (let* ((snapshot (find-if (lambda (s) (and (eq (getf s :problem) *root*) (eq (getf s :term) program)))
                                       *snapshots*))
                    (size (term-size program))
                    (below (and root-bank (level-before root-bank size)))
                    (group (cond ((null snapshot) "sound, no snapshot")
                                 ((getf snapshot :strict) "sound, found ahead of its size")
                                 (t "sound"))))
               (add group :tasks 1)
               (add group :total total)
               (when snapshot
                 (let* ((found (getf snapshot :total)) (counts (getf snapshot :counts))
                        (root-alist (cdr (assoc root-bank counts)))
                        (floor-cells (loop for ((level . pass) . cells) in root-alist
                                           when (< level below) sum cells))
                        (first-pass (loop for ((level . pass) . cells) in root-alist
                                          when (and (= level below) (= pass 1)) sum cells))
                        (second-pass (loop for ((level . pass) . cells) in root-alist
                                           when (and (= level below) (= pass 2)) sum cells))
                        (higher (loop for ((level . pass) . cells) in root-alist
                                      when (> level below) sum cells))
                        (others (bank-total counts (lambda (bank) (not (eq bank root-bank)))))
                        (k (getf snapshot :kinds)))
                   (add group :found found)
                   (add group :after (- total found))
                   (add group :root-below-that floor-cells)
                   (add group :level-below-first-pass first-pass)
                   (add group :level-below-second-pass second-pass)
                   (add group :root-at-or-above higher)
                   (add group :other-banks others)
                   (add group :compare (kind-of k :compare))
                   (add group :label (kind-of k :label))
                   (add group :rest-at-found (- found floor-cells first-pass second-pass higher others
                                                (kind-of k :compare) (kind-of k :label)))
                   (push (list (getf b :name) verdict total found floor-cells first-pass second-pass
                               others (kind-of k :compare) size)
                         rows)))))
            (t
             (let ((group (format nil "~(~a~)" verdict)))
               (add group :tasks 1)
               (add group :total total)
               (add group :root-bank (bank-total final (lambda (bank) (eq bank root-bank))))
               (add group :other-banks (bank-total final (lambda (bank) (not (eq bank root-bank)))))
               (add group :compare (kind-of kinds :compare))
               (add group :label (kind-of kinds :label))
               ;; the levels the root bank reached, and what each cost
               (when (string= group "unsolved")
                 (push (list (getf b :name) verdict total
                             (sort (copy-alist (cdr (assoc root-bank final))) #'<
                                   :key (lambda (e) (+ (* 10 (car (car e))) (cdr (car e))))))
                       rows)))))))))
  (format t "Arm ~(~a~): where the cells went, on ~d held-out tasks.~%" arm (length tasks))
  (let ((groups '()))
    (maphash (lambda (key value) (declare (ignore value)) (pushnew (car key) groups :test #'string=)) sums)
    (dolist (group (sort groups #'string<))
      (format t "~%~a~%" group)
      (dolist (key '(:tasks :total :found :after :root-below-that :level-below-first-pass
                     :level-below-second-pass :root-at-or-above :other-banks :root-bank :compare :label
                     :rest-at-found))
        (let ((value (gethash (cons group key) sums)))
          (when value (format t "   ~28a ~16:d~%" (string-downcase key) value))))))
  (format t "~%The steps of the root problem, by route: steps, cells predicted, cells spent~%")
  (let ((keys '()))
    (maphash (lambda (key value) (declare (ignore value)) (push key keys)) routes)
    (dolist (key (sort keys (lambda (a b) (or (string< (car a) (car b))
                                              (and (string= (car a) (car b))
                                                   (> (third (gethash a routes)) (third (gethash b routes))))))))
      (destructuring-bind (steps predicted spent) (gethash key routes)
        (format t "   ~28a ~12a ~10:d ~16:d ~16:d~%" (car key) (string-downcase (cdr key)) steps predicted spent))))
  (format t "~%Unsolved tasks: the root bank's cells by (level . pass)~%")
  (dolist (row (reverse rows))
    (when (eq (second row) :unsolved)
      (format t "   ~(~a~) ~:d: ~{~a~^ ~}~%" (first row) (third row)
              (loop for ((level . pass) . cells) in (fourth row)
                    collect (format nil "~d~:[~;b~]=~:d" (round level) (= pass 2) cells)))))
  (format t "~%Sound tasks with the most cells in the first pass of the level below the answer~%")
  (let ((sound (remove-if (lambda (row) (eq (second row) :unsolved)) rows)))
    (loop for row in (sort (copy-list sound) #'> :key #'sixth) repeat 15
          do (destructuring-bind (name verdict total found floor-cells first-pass second-pass others compare size) row
               (declare (ignore verdict))
               (format t "   ~(~a~) size ~d: total ~:d, found at ~:d; root below ~:d, first pass ~:d, second ~:d, other banks ~:d, compare ~:d~%"
                       name (round size) total found floor-cells first-pass second-pass others compare)))))

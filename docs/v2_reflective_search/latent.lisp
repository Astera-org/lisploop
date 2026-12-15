;;; Read-only client of the X6 acquisition experiment. No test row
;;; enters a synthesis process. See "Opening a learned equation on a
;;; ground task" in the reflective-search protocol.
(defvar cl-user::*x6-load-only* t)
(load "gates/x6.lisp")
(load "gates/x6-depth.lisp")
(in-package #:lisploop2)
(setf *read-eval* nil *print-pretty* nil *print-case* :downcase)

(defun trial-contexts (arm laws banks seed)
  (let* ((short (depth-terms laws 0))
         (use (case arm
                ((:sample :namesample) (depth-sample short banks seed t))
                (:uniform (depth-sample short banks seed nil))
                (:both (depth-terms laws))
                (:long (depth-terms laws 1))
                ((:short :name) short))))
    (when (member arm '(:name :namesample)) (depth-extend use short))
    (values (case arm
              ((:short :long :both) arm)
              ((:sample :uniform) use))
            use)))

(defun ground-attempt (task budget)
  (let* ((offers nil)
         (*observe-call-offer*
           (lambda (program p tm)
             (when (and tm (null (problem-parent p))) (push (cons program tm) offers))))
         (*callback-meter* (make-ledger)) (*step-meter* (make-ledger))
         (*record* (make-record)) (bill (make-ledger))
         (start (get-internal-run-time))
         (ans (solve-task task :budget budget :account bill))
         (elapsed (/ (- (get-internal-run-time) start) (float internal-time-units-per-second 1d0)))
         (tm (outcome-program ans)) (program (and tm (term->sexp tm)))
         (source (cdr (assoc tm offers))))
    (assert (and (<= (outcome-work ans) budget) (<= (outcome-work ans) (ledger-total bill))
                 (not (eq (outcome-status ans) :unverified))))
    (when (eq (outcome-status ans) :solved)
      (assert (and tm (eq tm (depth-parse program task)))))
    (list (outcome-status ans) (outcome-work ans) (ledger-total bill) elapsed
          (outcome-winner ans) program (and source (term->sexp source))
          (not (null (outcome-rival ans)))
          (loop for key in '(:plans :opened :sides :side-opened :tested :closed :paid :side-work
                             :held :side-held :cutoff :unsupported :interrupted)
                collect (ledger-count *callback-meter* key))
          (ledger-count *step-meter* :excluded))))

(defun ground-solve (arm data dest budget seed laws banks)
  (assert (member arm '(:cold :library :calls :passive :short :long :both
                        :sample :uniform :name :namesample)))
  (multiple-value-bind (*call-contexts* terms) (trial-contexts arm laws banks seed)
    (let* ((*function-laws* (unless (member arm '(:cold :library :calls)) laws))
           (*open-calls* (unless (member arm '(:cold :library)) :branch))
           (*refine-requirements* :select) (*use-packed-witnesses* t))
      (save-library (merge-pathnames "entries.sexp" dest) (mapcar #'archive-entry *library*))
      (with-open-file (out (merge-pathnames "contexts.sexp" dest) :direction :output)
        (dolist (tm terms) (format out "~s~%" (term->sexp tm))))
      (with-open-file (out (merge-pathnames "answers.sexp" dest) :direction :output)
        (loop for form in (read-forms data) for id from 0
              for task = (examples-from form) do
          (assert (= id (task-name task)))
          (setf (task-name task) 'anonymous)
          (format out "~s~%" (cons id (ground-attempt task budget)))
          (finish-output out))))))

(defun ground-judge (given dest judge)
  (let* ((*kernel* (fresh-kernel)) (*library* nil)
         (entries (load-library (merge-pathnames "entries.sexp" dest)))
         (names (loop for e in entries when (eq :experiment (entry-origin e)) collect (entry-name e)))
         (answers (read-forms (merge-pathnames "answers.sexp" dest)))
         (train (read-forms given)) (held (read-forms judge)))
    (assert (= (length answers) (length train) (length held)))
    (with-open-file (out (merge-pathnames "table.tsv" dest) :direction :output :if-exists :supersede)
      (apply #'x5-row out '(id status verdict search verify paid judge cpu winner program source rival
                            plans opened sides started tested closed callback context held offered
                            cutoff unsupported interrupted excluded names))
      (loop for answer in answers for form in train for check in held for k from 0 do
        (destructuring-bind (id status search total seconds winner program source rival counts excluded) answer
          (let* ((task (examples-from form)) (extra (examples-from check))
                 (bill (make-ledger)) (tm (when (eq status :solved) (depth-parse program task)))
                 (used (and tm (intersection names (term-operators tm))))
                 (verdict (cond ((null tm) :miss)
                                ((check-sample tm task (task-rows task) bill :judge)
                                 (error "Failed replay on ~s" id))
                                ((check-sample tm task (task-rows extra) bill :judge) :wrong)
                                (t :checked))))
            (assert (and (= k id (task-name task) (task-name extra))
                         (equal (getf form :params) (getf check :params))
                         (equal (getf form :returns) (getf check :returns))))
            (apply #'x5-row out id status verdict search (- total search) total (ledger-total bill)
                   seconds winner (prin1-to-string program) (prin1-to-string source) (x5-bool rival)
                   (append counts (list excluded (x5-names used))))))))))

(destructuring-bind (mode data dest option &optional budget seed) (rest sb-ext:*posix-argv*)
  (cond ((equal mode "judge") (ground-judge data dest option))
        ((equal mode "solve")
         (let ((arm (intern (string-upcase option) :keyword)))
           (flet ((start (laws banks)
                    (ground-solve arm data dest (parse-integer budget) (parse-integer seed) laws banks)))
             (if (eq arm :cold)
                 (let ((*kernel* (fresh-kernel)) (*library* nil)) (start nil nil))
                 (assert (x6-experiment #'start))))))
        (t (error "Invalid mode"))))

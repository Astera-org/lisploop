;;; Dynamic cross-check: load the kernel with a counter at the head of every DEFUN, run real
;;; tasks, and write which functions ran.
;;;   sbcl --noinform --dynamic-space-size 12000 --non-interactive --load dyn.lisp -- V2-DIR OUT.tsv default [EVERY-PUBLIC [EVERY-BATTERY [SETS [SECONDS]]]]
;;;     SETS is a comma-separated list of public sets, or - for none; EVERY-BATTERY 0 skips the
;;;     battery; no new task is started after SECONDS (default 480), and the counts are written.
;;;   sbcl --noinform --dynamic-space-size 12000 --non-interactive --load dyn.lisp -- V2-DIR OUT.tsv x5 RUN-DIR SECONDS [STEPS [X5-OPTION-INDEX=VALUE ...]]
;;; The kernel sees ordinary DEFUNs: each file is read form by form and each DEFUN form is given
;;; one extra first body form before it is evaluated. Nothing is encapsulated, so calls through
;;; stored function objects are counted too. Local functions and closures count with their DEFUN.
(setf *compile-verbose* nil *load-verbose* nil)
(require :sb-posix)
(defpackage #:dyn (:use #:cl))
(in-package #:dyn)

(defvar *argv* (rest (member "--" sb-ext:*posix-argv* :test #'string=)))
(defvar *v2* (pathname (first *argv*)))
(defvar *out* (second *argv*))
(defvar *mode* (third *argv*))

(sb-ext:defglobal **hits** (make-array 4000 :element-type 'fixnum :initial-element 0))
(declaim (type (simple-array fixnum (*)) **hits**))
(defvar *names* (make-array 4000 :initial-element nil))   ; index -> (name file line)
(defvar *next* 0)

(defun line-at (stream-text pos) (1+ (count #\Newline stream-text :end pos)))

(defun instrument (form file line)
  (if (and (consp form) (eq (car form) 'defun) (symbolp (second form)))
      (multiple-value-bind (forms decls doc) (sb-int:parse-body (cdddr form) t)
        (let ((n *next*))
          (incf *next*)
          (setf (aref *names* n) (list (second form) file line))
          `(defun ,(second form) ,(third form)
             ,@(when doc (list doc)) ,@decls
             (setf (aref **hits** ,n) (the fixnum (1+ (aref **hits** ,n))))
             ,@forms)))
      form))

(defun kernel-load-form-p (form)
  "True for a form that loads the kernel itself, which is already loaded here."
  (labels ((has (x) (cond ((stringp x) (search "load.lisp" x))
                          ((consp x) (or (has (car x)) (has (cdr x)))))))
    (has form)))

(defun iload (path &key instrument)
  "Evaluate the forms of PATH in order, as LOAD does. With INSTRUMENT, count calls of its DEFUNs.
A toplevel (load X) is followed by this loader; a form that loads the kernel is skipped."
  (let* ((path (truename path))
         (text (with-open-file (s path :external-format :utf-8)
                 (let* ((str (make-string (file-length s))) (n (read-sequence str s))) (subseq str 0 n))))
         (*package* (if instrument *package* (find-package '#:cl-user))) (*readtable* *readtable*)
         (*load-truename* path) (*load-pathname* path)
         (file (file-namestring path)))
    (with-input-from-string (s text)
      (loop
        (let* ((form (read s nil s)) (pos (file-position s)))
          (when (eq form s) (return))
          (cond ((and (consp form) (eq (car form) 'load) (not (kernel-load-form-p form)))
                 (iload (eval (second form))))
                ((kernel-load-form-p form) nil)
                ((and (consp form) (eq (car form) 'sb-ext:exit)) nil)
                (t (eval (if instrument
                             (instrument form file (line-at text (- pos 1)))
                             form)))))))))

(defun load-kernel ()
  (let* ((load-form (with-open-file (s (merge-pathnames "load.lisp" *v2*)) (read s)))
         (names (labels ((find-names (x)
                           (cond ((and (consp x) (eq (car x) 'quote) (consp (second x))
                                       (every #'stringp (second x)))
                                  (second x))
                                 ((consp x) (or (find-names (car x)) (find-names (cdr x)))))))
                  (find-names load-form))))
    (handler-bind ((warning #'muffle-warning))
      (with-compilation-unit (:override t)
        (dolist (name names)
          (iload (merge-pathnames (make-pathname :name name :type "lisp") *v2*) :instrument t))))))

(defvar *phases* '())   ; (name . copy of the counters at its end)
(defun mark-phase (name)
  (push (cons name (copy-seq **hits**)) *phases*)
  (format t "~&phase ~a done~%" name) (finish-output))

(defun write-hits ()
  (let ((phases (reverse *phases*)))
    (with-open-file (out *out* :direction :output :if-exists :supersede)
      (format out "name	file	line~{	~a~}~%" (mapcar #'car phases))
      (dotimes (i *next*)
        (destructuring-bind (name file line) (aref *names* i)
          (format out "~a	~a	~d" (let ((*package* (find-package '#:lisploop2)) (*print-case* :downcase))
                                         (prin1-to-string name))
                  file line)
          (let ((prev 0))
            (loop for (nil . counts) in phases
                  do (format out "	~d" (- (aref counts i) prev))
                     (setf prev (aref counts i))))
          (terpri out))))))

(load-kernel)
(format t "kernel loaded with ~d counted functions~%" *next*)
(mark-phase "load")

(defun gate-file (name) (merge-pathnames (format nil "gates/~a.lisp" name) *v2*))

(in-package #:lisploop2)

(defun dyn-read-forms (path)
  (with-open-file (s path)
    (let ((*package* (find-package '#:lisploop2)) (*read-eval* nil))
      (loop for form = (read s nil :eof) until (eq form :eof) collect form))))

(defun dyn-solve (form budget log &optional options)
  (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows)))
         (outcome (progn (compact-terms) (apply #'solve-task task :budget budget options))))
    (format log "~(~a~) ~(~a~) ~d ~,2f ~a~%" (getf form :name) (outcome-status outcome) (outcome-work outcome)
            (outcome-seconds outcome) (or (outcome-program outcome) ""))
    (finish-output log)
    outcome))

(defvar *dyn-deadline* nil)
(defun dyn-time-left-p ()
  (or (null *dyn-deadline*) (< (get-internal-real-time) *dyn-deadline*)))

(defun dyn-default (every-public every-battery sets log)
  ;; common.lisp gives INTEGER-SOLVERS and sets *STOP-ON-SEARCH-DEFECT*, as every gate has them
  (dyn::iload (dyn::gate-file "common"))
  (setf *print-pretty* nil *print-case* :downcase)
  (setf *solvers* (integer-solvers))
  (dyn::mark-phase "integer-solvers")
  ;; the public sets: no library, the default search (gates/public.lisp, RUN-SHARD and SOLVE-FORM)
  (dolist (set sets)
    (let ((*library* '())
          (budget (if (member set '("lf250" "eclist") :test #'string=) 50000000 20000000)))
      (loop for form in (dyn-read-forms (merge-pathnames (format nil "gates/results/tasks/public/~a.sexp" set) dyn::*v2*))
            for k from 0
            when (and (zerop (mod k every-public)) (dyn-time-left-p)) do (dyn-solve form budget log)))
    (dyn::mark-phase set))
  ;; the battery with the pinned library in scope (gates/x4.lisp), every switch at its default
  (when (plusp every-battery)
    (let* ((entries (let ((*library* '())) (load-library (library-path))))
           (names (mapcar #'entry-name entries)) (k -1))
      (dyn::mark-phase "load-library")
      (dolist (form (dyn-read-forms (merge-pathnames "gates/results/tasks/battery.sexp" dyn::*v2*)))
        (when (every (lambda (name) (member name names)) (getf form :uses))
          (when (and (zerop (mod (incf k) every-battery)) (dyn-time-left-p))
            ;; every fourth of these with a row held back in turn, every fourth with NOISY
            (let ((*library* (copy-list names)) (j (floor k every-battery)))
              (dyn-solve form 50000000 log
                         (case (mod j 4) (1 '(:hold-back t)) (3 '(:noisy t)) (t nil)))))))
      (dyn::mark-phase "battery"))))

(in-package #:dyn)

(defun number-arg (n default)
  (let ((a (nth n *argv*))) (if a (parse-integer a) default)))

(cond
  ((string= *mode* "default")
   (with-open-file (log (concatenate 'string *out* ".log") :direction :output :if-exists :supersede)
     (setf lisploop2::*dyn-deadline*
           (+ (get-internal-real-time) (* (number-arg 6 480) internal-time-units-per-second)))
     (lisploop2::dyn-default (number-arg 3 10) (number-arg 4 30)
                             (let ((a (nth 5 *argv*)))
                               (if (and a (string/= a "-"))
                                   (loop for start = 0 then (1+ comma)
                                         for comma = (position #\, a :start start)
                                         collect (subseq a start comma) while comma)
                                   (if a '() '("lf250" "eclist" "sygus" "1darc"))))
                             log)))
  ((string= *mode* "x5")
   ;; gates/x5.lisp reads its options from the command line: folder, identity, then 28 integers in
   ;; the order of SETTINGS in gates/x5.py followed by seconds steps interval resume cells.
   (let* ((folder (nth 3 *argv*)) (seconds (number-arg 4 90)) (steps (number-arg 5 0))
          ;; seed panel batch budget trial, then 18 flags at 0: the defaults of x5.py, with the
          ;; trial budget and panel of `make x5-quick`
          (settings (list 1901 6 24 5000000 150000 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0)))
     (loop for a in (nthcdr 6 *argv*)
           do (let ((eq (position #\= a)))
                (setf (nth (parse-integer a :end eq) settings) (parse-integer a :start (1+ eq)))))
     (ensure-directories-exist folder)
     (setf sb-ext:*posix-argv*
           (append (list "sbcl" folder "reach-dynamic")
                   (mapcar #'princ-to-string (append settings (list seconds steps 120 0 0)))))
     (format t "x5 arguments ~a~%" (rest sb-ext:*posix-argv*))
     (unwind-protect (iload (gate-file "x5"))
       (mark-phase "x5")))))
(write-hits)
(sb-ext:exit :code 0)

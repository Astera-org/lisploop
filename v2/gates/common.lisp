;;; Shared by the gate runners: load the kernel, and read the recorded baselines.
(setf *compile-verbose* nil *load-verbose* nil)
(require :sb-posix)
(defvar cl-user::*gates-directory* (make-pathname :name nil :type nil :defaults *load-truename*))
(handler-bind ((warning #'muffle-warning))
  (load (merge-pathnames "../load.lisp" cl-user::*gates-directory*))
  (cl-user::v2-load-gate-file cl-user::*gates-directory* "stage0-laws")
  (cl-user::v2-load-gate-file cl-user::*gates-directory* "prelude" '("stage0-laws")))
(in-package #:lisploop2)
(unless (or cl-user::*prelude-standalone-p* (kernel-prelude-hofs *kernel*))
  (bootstrap-stage0-prelude :quiet t :install t :only-installed t))
(setf *print-pretty* nil *print-case* :downcase)

(defun baseline-path (name)
  (merge-pathnames (concatenate 'string "../../baselines/" name) cl-user::*gates-directory*))

(defun library-path ()
  "The pinned library file tracked under gates/library.sexp."
  (merge-pathnames "library.sexp" cl-user::*gates-directory*))

(defun read-forms (path)
  "Every form of the file at PATH, read with this kernel's symbols."
  (with-open-file (s path)
    (let ((*package* (find-package '#:lisploop2)) (*read-eval* nil))
      (loop for form = (read s nil :eof) until (eq form :eof) collect form))))

(defun vocabulary-options ()
  "What the command line says of the integer words of the vocabulary, in an argument of the form
words=SCORE,LABELS,PARTS: SCORE is share or bits, LABELS the most labels an integer word may
have, and PARTS is 2 when two-part words are candidates as well. Returns the keyword arguments
for BUILD-VOCABULARY, and a name for these options that can be part of a file name. With no such
argument both are nil, and the vocabulary is built as the plan has it."
  (let ((argument (find-if (lambda (a) (and (> (length a) 6) (string= "words=" (subseq a 0 6))))
                           sb-ext:*posix-argv*)))
    (when argument
      (let* ((text (subseq argument 6))
             (parts (loop for start = 0 then (1+ comma)
                          for comma = (position #\, text :start start)
                          collect (subseq text start comma)
                          while comma)))
        (values (list :int-score (intern (string-upcase (first parts)) :keyword)
                      :int-labels (parse-integer (second parts))
                      :int-parts (parse-integer (third parts)))
                (substitute #\- #\, text))))))

(defun count-applications (sexp counts)
  "Add to COUNTS, a hash table from a name to a number, one for each application written in the
program SEXP: each list that starts with a name, but for a LAMBDA, of which only the body is
read. Returns COUNTS."
  (when (consp sexp)
    (if (eq (first sexp) 'lambda)
        (count-applications (third sexp) counts)
        (progn (when (symbolp (first sexp)) (incf (gethash (first sexp) counts 0)))
               (dolist (part (rest sexp)) (count-applications part counts)))))
  counts)

(defun counts-alist (counts)
  "The hash table COUNTS as the alist that *NAME-COUNTS* takes, most used first."
  (sort (loop for name being the hash-keys of counts using (hash-value n) collect (cons name n))
        #'> :key #'cdr))

(defun seconds-since (start)
  (/ (- (get-internal-real-time) start) (float internal-time-units-per-second)))

(defun reset-task-isolation (&optional base-motifs)
  "Compact the weak term table and reset per-task learned conflict motifs to BASE-MOTIFS so no
task in a multi-task worker shard leaks search state to later tasks."
  (setf (kernel-conflict-motifs *kernel*) (copy-list base-motifs))
  (compact-terms))

(defun integer-solvers (&key (reach 6) (pad 6))
  "The solvers of + - * / on the integers, found from each operator's own table (gate X2): the
unknown in -REACH..REACH, uniqueness judged on a range wider by PAD on each side."
  (let ((inner (loop for v from (- reach) to reach collect v))
        (wide (loop for v from (- (+ reach pad)) to (+ reach pad) collect v)))
    (loop for name in '(+ - * /)
          append (loop for position below 2
                       for solver = (reorient name '(:int :int) position
                                              :ranges (if (= position 0) (list wide inner) (list inner wide))
                                              :inner inner :op-names '(+ - * / mod < = if)
                                              :constants '((:int 0 1)) :max-size 7 :budget 20000000)
                       when (solver-answer solver) collect solver))))

(defun library-solvers (names &key (max-size 4) (budget 5000000) (seed 20261203) (reading-budget 0))
  "A solver for each argument of each function in NAMES that takes and gives integers or
sequences of integers, where REORIENT finds one from the function's own table. The table of a
function of one argument has 40 rows; that of a function of two has 12 values of each. Returns
the solvers and the work.

With a READING-BUDGET, a reading is looked for as well (reorient.lisp, step 6), and the sequences
of a table are every prefix of a few random ones, about as many values as before. Sequences drawn
apart share no prefix, so a function that truncates meets no two of them that it cannot tell
apart, and its unknown looks determined on rows where it is not: the false dependency of
reorient.lisp, which a range of integers avoids by being whole."
  (let* ((state (sb-ext:seed-random-state seed)) (ledger (make-ledger))
         (*library* (copy-list names)))
    (flet ((values-of (type count)
             (cond ((eq type :int)
                    (subseq '(0 1 -1 2 -2 3 -3 5 -5 7 -7 10 4 -4 6 -6 8 -8 9 -9 11 -11 12 -12 13 -13
                              14 -14 15 -15 16 -16 17 -17 18 -18 19 -19 20 -20)
                            0 count))
                   ((plusp reading-budget)
                    (remove-duplicates
                     (loop repeat (floor count 4)
                           append (let ((xs (coerce (loop repeat (+ 3 (random 2 state))
                                                          collect (- (random 15 state) 7))
                                                    'simple-vector)))
                                    (loop for n from 0 to (length xs) collect (subseq xs 0 n))))
                     :test #'equalp))
                   (t (append (subseq (list (vector) (vector 0) (vector 1) (vector -1) (vector 2 -2)) 0
                                      (min 5 (floor count 3)))
                              (loop repeat (- count (min 5 (floor count 3)))
                                    collect (coerce (loop repeat (1+ (random 6 state))
                                                          collect (- (random 15 state) 7))
                                                    'simple-vector)))))))
      (values
       (loop for name in names
             for def = (first (remove-if-not #'in-scope-p (gethash name (kernel-opdefs *kernel*))))
             for atypes = (and def (concrete-audit-arg-types name def '(:int (:seq :int))))
             when atypes
               append (loop for position below (length atypes)
                            for solver = (prog1
                                             (reorient name atypes position
                                                       :ranges (mapcar (lambda (type)
                                                                         (values-of type
                                                                                    (if (rest atypes) 12 40)))
                                                                       atypes)
                                                       :op-names (append '(+ - * / mod) names)
                                                       :constants '((:int 0 1)) :max-size max-size
                                                       :ledger ledger :budget budget
                                                       :reading-budget reading-budget)
                                           (compact-terms))
                            when (solver-answer solver) collect solver))
       (ledger-total ledger)))))

(defun law-solvers (names &optional (integer (integer-solvers)))
  "The solvers that a gate gives the law route (law.lisp): those of the integers, INTEGER; the
solver of (+ u u) = c, found from that term's table, which a law such as 2y + 1 = x needs; and a
solver for each argument of each function in NAMES that has one. Returns the solvers, and the
work of finding those of NAMES."
  (let* ((u (var 'u :int))
         (double (reorient-term (app '+ u u) u
                                :ranges (list (loop for v from -12 to 12 collect v))
                                :op-names '(+ - * / mod) :constants '((:int 0 1)) :max-size 7)))
    (multiple-value-bind (library work) (library-solvers names)
      (values (append integer (list double) library) work))))

(defun own-level-notes (outcome)
  "What the comparisons of a held term's own level came to in the search of OUTCOME
(*COMPARE-OWN-LEVEL*), as a list of four counts: the comparisons made, those that covered the
whole level, those that stopped when the work allowed ran out, and those that left the held term
with a rival on record."
  (let ((notes (remove-if-not (lambda (note) (search "the level of the held term's own size" note))
                              (outcome-notes outcome))))
    (list (length notes)
          (count-if (lambda (note) (search "was compared: " note)) notes)
          (count-if (lambda (note) (search "ran out" note)) notes)
          (count-if-not (lambda (note) (search "no rival is on record" note)) notes))))

(defun print-own-level-counts (counts tasks)
  "A line for the sums COUNTS of OWN-LEVEL-NOTES over an arm, made in TASKS of its tasks."
  (format t "a held term's own level was compared ~:d times, in ~:d tasks: ~:d times the whole level, ~:d times until the work allowed ran out, and ~:d times with a rival on record at the end~%"
          (first counts) tasks (second counts) (third counts) (fourth counts)))

;;; --- Shared parallel SBCL worker pool (GNU Make 4.4+ FIFO jobserver client) ---

(defun make-jobserver-fifo ()
  "Return the GNU Make 4.4+ FIFO jobserver path from MAKEFLAGS, or NIL when standalone."
  (let* ((mf (sb-ext:posix-getenv "MAKEFLAGS"))
         (key "--jobserver-auth=fifo:")
         (pos (and mf (search key mf))))
    (when pos
      (let* ((start (+ pos (length key)))
             (end (or (position #\Space mf :start start) (length mf)))
             (path (subseq mf start end)))
        (and (plusp (length path)) (probe-file path) path)))))

(defun run-worker-pool (script-path cmd-specs max-jobs &key (dynamic-space-size 6000) (tag "worker"))
  "Run CMD-SPECS = ((LABEL ARGS LOG-PATH) ...) by spawning SCRIPT-PATH with up to MAX-JOBS
concurrent SBCL workers. When invoked under `make -j` (`+` recipe, `--jobserver-auth=fifo:PATH`),
uses the recipe's 1 implicit Make slot plus non-blocking tokens acquired from Make's FIFO,
promoting a running token worker into the implicit slot as soon as the implicit slot frees so
sibling Make targets receive freed tokens immediately without cross-suite oversubscription."
  (when (null cmd-specs) (return-from run-worker-pool nil))
  (let* ((pending (copy-list cmd-specs))
         (running '())
         (implicit-busy nil)
         (fifo (and (> max-jobs 1) (make-jobserver-fifo)))
         (js-rfd (and fifo (ignore-errors (sb-posix:open fifo (logior sb-posix:o-rdonly sb-posix:o-nonblock)))))
         (js-wfd (and js-rfd (ignore-errors (sb-posix:open fifo sb-posix:o-wronly))))
         (held-tokens '())
         (heap-arg (princ-to-string dynamic-space-size))
         (script-str (sb-ext:native-namestring script-path)))
    (when (and js-rfd (not js-wfd))
      (ignore-errors (sb-posix:close js-rfd))
      (setf js-rfd nil))
    (labels ((acquire-slot-p ()
               (cond ((not implicit-busy)
                      (setf implicit-busy t)
                      :implicit)
                     ((not js-rfd) :standalone)
                     (t (let ((buf (make-array 1 :element-type '(unsigned-byte 8))))
                          (sb-sys:without-gcing
                            (when (eql 1 (sb-unix:unix-read js-rfd (sb-sys:vector-sap buf) 1))
                              (push (aref buf 0) held-tokens)
                              :token))))))
             (release-token ()
               (when (and js-wfd held-tokens)
                 (let ((buf (make-array 1 :element-type '(unsigned-byte 8))))
                   (setf (aref buf 0) (pop held-tokens))
                   (sb-sys:without-gcing
                     (loop until (eql 1 (sb-unix:unix-write js-wfd (sb-sys:vector-sap buf) 0 1)))))))
             (promote-token-to-implicit ()
               ;; If the implicit slot is free while a token worker is still running, move that
               ;; worker onto the implicit slot and return its FIFO token to Make immediately.
               (when (and (not implicit-busy) held-tokens)
                 (let ((tok-item (find :token running :key #'fourth)))
                   (when tok-item
                     (setf (fourth tok-item) :implicit
                           implicit-busy t)
                     (release-token)))))
             (launch-next (slot-kind)
               (destructuring-bind (label args log-path) (pop pending)
                 (ensure-directories-exist log-path)
                 (let ((proc (sb-ext:run-program
                              sb-ext:*runtime-pathname*
                              (append (list "--core" (sb-ext:native-namestring sb-ext:*core-pathname*)
                                            "--noinform" "--dynamic-space-size" heap-arg
                                            "--script" script-str)
                                      args)
                              :wait nil :error :output :if-output-exists :supersede
                              :output log-path)))
                   (push (list proc label log-path slot-kind) running))))
             (terminate-all ()
               (dolist (item running)
                 (let ((proc (first item)))
                   (when (sb-ext:process-alive-p proc)
                     (ignore-errors (sb-ext:process-kill proc sb-posix:sigterm)))))
               (dolist (item running)
                 (ignore-errors (sb-ext:process-wait (first item))))
               (setf running '() implicit-busy nil))
             (reap-finished ()
               (let ((still '()) (failed nil))
                 (dolist (item running)
                   (destructuring-bind (proc label log-path slot-kind) item
                     (if (sb-ext:process-alive-p proc)
                         (push item still)
                         (progn
                           (case slot-kind
                             (:implicit (setf implicit-busy nil))
                             (:token (release-token)))
                           (unless (eql 0 (sb-ext:process-exit-code proc))
                             (setf failed (list label (sb-ext:process-exit-code proc) log-path)))))))
                 (setf running still)
                 (when failed
                   (destructuring-bind (label code log-path) failed
                     (format t "~&~a worker ~a failed (exit ~a); log at ~a~%" tag label code log-path)
                     (when (probe-file log-path)
                       (with-open-file (in log-path)
                         (loop repeat 40 for line = (read-line in nil nil) while line
                               do (format t "  ~a~%" line))))
                     (finish-output)
                     (terminate-all)
                     (loop while held-tokens do (release-token))
                     (sb-ext:exit :code 2)))
                 (promote-token-to-implicit))))
      (unwind-protect
           (loop while (or pending running)
                 do (loop while (and pending (< (length running) max-jobs))
                          for slot = (acquire-slot-p)
                          while slot
                          do (launch-next slot))
                    (reap-finished)
                    (when running (sleep 0.03)))
        (terminate-all)
        (loop while held-tokens do (release-token))
        (when js-rfd (ignore-errors (sb-posix:close js-rfd)))
        (when js-wfd (ignore-errors (sb-posix:close js-wfd)))))))

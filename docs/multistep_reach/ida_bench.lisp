;;; A real test of multi-step label reach in the kernel's own enumerator, with no oracle.
;;;
;;; The search is the kernel's, with the leaf route alone (no other route, no inverse), so that a
;;; bank serves one problem with one wanted column. Two ways of running it are compared:
;;;
;;;   mode=leaf     the leaf route as it is.
;;;   mode=rounds   the same search made again and again with a bound R = 2, 3, ... on the size
;;;                 of the answer (*MAX-SIZE*). In the round R a class of size s that has just
;;;                 been stored is labelled, and when s + H > R it is put to sleep for that
;;;                 round: no candidate is built on it, and none that takes it is compared. H is
;;;                 the bound of reach.lisp, from the label graph of an abstraction. A candidate
;;;                 of the size R is not evaluated either: the comparison of that level has seen
;;;                 it. Nothing of a round is kept for the next, so the cells of every round count.
;;;
;;; The kernel's acceptance is as it is: what changes is which candidates exist. The label reads
;;; (one for each row, word and class stored) are counted beside the cells.
;;;
;;;   sbcl --noinform --dynamic-space-size 16000 --script ida_bench.lisp kernel=DIR tasks=FILE out=FILE
;;;        mode=leaf|rounds [absn=types|hand|handj|learned|learnedj|kernel6|words words=FILE] [arm=types|tentative]
;;;        [probe-cost=N] [scope=all|none] [filter=all|x4held|x4kept] [budget=N] [shard=I/N] [limit=N]
;;;        [domain=kernel|tasks] [horizon=N]
;;;
;;;   horizon=N   in mode=rounds: a class is judged only when it is within N nodes of the bound
;;;               (1: a restarted form of the one-step filter). Default: at any distance.

(defun cl-user::cmd-arg (key &optional default)
  (let* ((prefix (concatenate 'string key "="))
         (found (find-if (lambda (a) (and (> (length a) (length prefix))
                                          (string= prefix (subseq a 0 (length prefix)))))
                         sb-ext:*posix-argv*)))
    (if found (subseq found (length prefix)) default)))

(defparameter cl-user::*here* (make-pathname :name nil :type nil :defaults *load-truename*))
(load (merge-pathnames "gates/common.lisp" (pathname (cl-user::cmd-arg "kernel"))))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(load (merge-pathnames "reach.lisp" cl-user::*here*))
(load (merge-pathnames "pool.lisp" cl-user::*here*))
(load (merge-pathnames "words.lisp" cl-user::*here*))
;; an overlay must not take a name the kernel has: the kernel would go on with the overlay's function
(dolist (overlay '("wake.lisp" "wake_plus.lisp"))
  (with-open-file (in (merge-pathnames overlay cl-user::*here*))
    (let ((*package* (find-package '#:lisploop2)))
      (loop for form = (read in nil in) until (eq form in)
            do (when (consp form)
                 (let ((name (if (consp (second form)) (first (second form)) (second form))))
                   (when (or (and (member (car form) '(defun defmacro)) (fboundp name))
                             (and (eq (car form) 'defstruct) (find-class name nil)))
                     (error "~a defines ~a, which is defined already" overlay name)))))))
  (load (merge-pathnames overlay cl-user::*here*)))
(in-package #:lisploop2)

(defun arg (key &optional default) (cl-user::cmd-arg key default))
(defun int-arg (key default) (let ((a (arg key))) (if a (parse-integer a) default)))

(defvar *round* nil "The bound of the round in hand, or nil.")
(defvar *horizon* nil)
(defvar *filter-absn* nil)
(defvar *asleep* (make-hash-table :test 'eq) "The classes put to sleep in the round in hand.")
(defvar *reads* 0)
(defvar *judged* 0)
(defvar *slept* 0)

(defun asleep-p (class) (gethash class *asleep*))

(defun install-bank-filter (bank p)
  "Judge every class of BANK as it is stored, against the wanted column of P."
  (let* ((absn *filter-absn*) (n (space-n (bank-space bank))) (goal (problem-type p))
         (round *round*) (horizon *horizon*)
         (smallest (let ((sizes '()))
                     (loop for c across (bank-all bank)
                           do (let ((entry (assoc (cls-type c) sizes :test #'equal)) (size (round (cls-size c))))
                                (cond ((null entry) (push (cons (cls-type c) size) sizes))
                                      ((< size (cdr entry)) (setf (cdr entry) size)))))
                     ;; a type that has no class yet is counted at one node: no more than it will cost
                     (dolist (type (list (seq-of :int) :int :bool))
                       (unless (assoc type sizes :test #'equal) (push (cons type 1) sizes)))
                     (sort sizes #'string< :key (lambda (e) (format nil "~s" (car e))))))
         (graph (ops-graph absn (fix-operators bank) smallest goal t))
         (wanted (loop for f in (feats-of absn goal)
                       collect (cons f (funcall (feat-fn f) (problem-target p)))))
         (table (reach-table graph wanted n))
         (old (bank-on-new bank)))
    (flet ((judge (c)
             (when (or (null horizon) (<= (- round (cls-size c)) horizon))
               (let* ((type (cls-type c)) (h 0)
                      (labelled (loop for f in (feats-of absn type)
                                      collect (cons f (funcall (feat-fn f) (cls-col c))))))
                 (incf *judged*)
                 (incf *reads* (* n (reduce #'+ (feats-of absn type) :key #'feat-reads)))
                 (unless (and (equal type goal) (same-labels-p labelled wanted n))
                   (loop for (f . labels) in labelled
                         do (let ((from (offset graph type f)))
                              (when from
                                (dotimes (r n)
                                  (let ((label (aref labels r)))
                                    (when (< label (feat-size f))
                                      (let ((d (aref (the (simple-array (unsigned-byte 8) (*)) (svref table r))
                                                     (+ from label))))
                                        (when (> d h) (setf h d))))))))))
                 (when (> (+ (cls-size c) h) round)
                   (incf *slept*)
                   (setf (gethash c *asleep*) t))))))
      (loop for c across (bank-all bank) do (judge c))
      (setf (bank-on-new bank) (lambda (c) (judge c) (and old (funcall old c))))
      (setf (bank-skip-candidate bank)
            (lambda (op args)
              (or (some #'asleep-p args)
                  (>= (+ (price (op-name op)) (reduce #'+ args :key #'cls-size)) round)))))))

(defun install-leaf-only ()
  (let ((orig (fdefinition 'make-routes)))
    (setf (fdefinition 'make-routes) (lambda (p) (list (first (funcall orig p))))))
  (setf *use-inverses* nil))

(defun install-rounds ()
  (let ((orig (fdefinition 'candidate-matches-p)))
    (setf (fdefinition 'candidate-matches-p)
          (lambda (op args target n)
            (if (and *round* (some #'asleep-p args))
                (values nil 0 0)
                (funcall orig op args target n)))))
  (let ((orig (fdefinition 'new-shared-bank)))
    (setf (fdefinition 'new-shared-bank)
          (lambda (p terms)
            (let ((shared (funcall orig p terms)))
              (when (and *round* (problem-target p))
                (install-bank-filter (shared-bank shared) p))
              shared)))))

(defun solve-in-rounds (task budget)
  "The outcome of the last round, the cells of all rounds, their label reads, the rounds made, and
the cells and the label reads of the last round alone: what a store that kept its classes from
one round to the next would have spent at the least."
  (let ((total 0) (reads 0) (rounds 0) (last nil) (last-work 0) (last-reads 0))
    (loop for round from 2 to (round *max-size*)
          do (clrhash *asleep*)
             (setf *reads* 0)
             (compact-terms)
             (let* ((*round* round)
                    (outcome (let ((*max-size* round)) (solve-task task :budget (max 1 (- budget total))))))
               (incf total (outcome-work outcome))
               (incf reads *reads*)
               (setf last-work (outcome-work outcome) last-reads *reads*)
               (incf rounds)
               (setf last outcome)
               (when (or (outcome-program outcome) (>= total budget)) (return))))
    (values last total reads rounds last-work last-reads)))

(let* ((entries (let ((*library* '())) (load-library (library-path))))
       (names (mapcar #'entry-name entries))
       (scope (arg "scope" "all"))
       (budget (int-arg "budget" 50000000))
       (limit (int-arg "limit" nil))
       (mode (arg "mode" "leaf"))
       (shard (let ((s (arg "shard")))
                (and s (let ((slash (position #\/ s)))
                         (cons (parse-integer s :end slash) (parse-integer s :start (1+ slash)))))))
       (forms (read-forms (arg "tasks")))
       ;; x4held: the held-out half of the battery tasks that the library covers (the odd ones);
       ;; x4kept: the other half, kept for whatever an arm learns
       (forms (if (member (arg "filter" "all") '("x4held" "x4kept") :test #'string=)
                  (let ((k -1) (held (string= (arg "filter") "x4held")))
                    (loop for form in forms
                          when (every (lambda (name) (member name names)) (getf form :uses))
                            when (eq held (oddp (incf k))) collect form))
                  forms))
       (forms (if limit (subseq forms 0 (min limit (length forms))) forms))
       ;; only=NAME,NAME: those tasks alone
       (forms (if (arg "only")
                  (remove-if-not (lambda (form)
                                   (search (format nil ",~(~a~)," (getf form :name))
                                           (format nil ",~a," (arg "only"))))
                                 forms)
                  forms))
       (*library* (cond ((string= scope "all") (copy-list names))
                        ((string= scope "none") '())
                        (t (error "scope?"))))
       (index -1) (cells 0) (reads 0) (seconds 0) (rounds-made 0)
       (counts (list :sound 0 :impostor 0 :underdetermined 0 :unsolved 0 :other 0)))
  (setf *solvers* (integer-solvers))
  ;; size-order=0|1 sets *USE-SIZE-ORDER*; without it the kernel's own default stands.
  (when (arg "size-order") (setf *use-size-order* (string= (arg "size-order") "1")))
  ;; routes=leaf|all (default leaf) selects leaf-only vs full multi-route search.
  (unless (string= (arg "routes" "leaf") "all") (install-leaf-only))
  (when (arg "arm")
    (cond ((string= (arg "arm") "types") (setf *defer-mode* :types))
          ((string= (arg "arm") "tentative")
           (let ((orig (fdefinition 'observe-library))
                 (extra (and (arg "probe-cost") (list :max-cost (int-arg "probe-cost" 5)))))
             (setf (fdefinition 'observe-library)
                   (lambda (names &rest keys) (apply orig names (append extra keys)))))
           (setf *vocabulary* (build-vocabulary (copy-list *library*)) *defer-mode* :labels)
           (format t "the vocabulary: ~:d cells, ~,1f s~%" (vocabulary-cells *vocabulary*) (vocabulary-seconds *vocabulary*)))
          (t (error "arm?"))))
  (when (member mode '("wake" "wake-plus") :test #'string=)
    (install-wake)
    (setf *wake-audit* (string= (arg "audit" "0") "1")
          *wake-compare* (string= (arg "compare" "1") "1"))
    (when (string= (arg "strict-word" "0") "1")
      (setf *strict-word-cost* t
            (fdefinition 'word-value) #'metered-word-value)
      (when (string= mode "wake")
        (let ((orig-cr (fdefinition 'charge-reads)))
          (setf (fdefinition 'charge-reads)
                (lambda (wk type)
                  (if (plusp *word-vm-cells*)
                      (let ((r *word-vm-cells*))
                        (setf *word-vm-cells* 0)
                        (incf (wake-count :reads) r)
                        (charge (wake-ledger) :label r))
                      (funcall orig-cr wk type)))))))
    (when (string= mode "wake-plus")
      (install-wake-plus)
      (setf *wake-knuth* (string= (arg "knuth" "1") "1")
            *wake-preeval* (string= (arg "preeval" "1") "1")
            *wake-pre-compare* (and *wake-preeval* *wake-compare*
                                    (string= (arg "precompare" "1") "1"))
            *wake-charge-table-reads* (string= (arg "table-reads" "1") "1"))))
  (when (and (member mode '("rounds" "wake" "wake-plus") :test #'string=)
             (not (string= (arg "absn" "types") "none")))
    (when (string= mode "rounds") (install-rounds))
    (setf *horizon* (int-arg "horizon" nil))
    (let ((ops (op-instances (append *grammar* *library*) (list (seq-of :int) :int :bool)))
          (name (arg "absn" "types")))
      (when (string= (arg "domain" "kernel") "tasks") (setf *probe-pool* (task-pool forms)))
      (multiple-value-bind (observations probe-cells) (sample-probes ops :rows (int-arg "probe-rows" 300))
        (flet ((learned ()
                 (append (choose-features :seq (seq-of :int) observations)
                         (choose-features :int :int observations)))
               (merged (h)
                 (list (boolean-feature)
                       (joint-feature :seq (remove :seq h :key #'feat-kind :test-not #'eq))
                       (joint-feature :int (remove :int h :key #'feat-kind :test-not #'eq)))))
          (let ((learned-cache nil))
            (flet ((get-learned () (or learned-cache (setf learned-cache (learned)))))
              (setf *filter-absn*
                    (build-absn name
                                (cond ((string= name "types") '())
                                      ((string= name "hand") (cons (boolean-feature) (hand-features)))
                                      ((string= name "handj") (merged (hand-features)))
                                      ((string= name "learned") (cons (boolean-feature) (get-learned)))
                                      ((string= name "learnedj") (merged (get-learned)))
                                      ((string= name "words") (read-word-features (arg "words")))
                                      ((string= name "kernel6")
                                       (cons (boolean-feature) (vocabulary-features (build-vocabulary names))))
                                      (t (error "absn ~a?" name)))
                                observations))
              (when (member mode '("wake" "wake-plus") :test #'string=)
                (setf *wake-absn* *filter-absn*))
              (when (and (string= mode "wake-plus") *wake-knuth*)
                (setf *wake-kbundle*
                      (build-kbundle name
                                     (cond ((string= name "types") (list (boolean-feature)))
                                           ((member name '("hand" "handj") :test #'string=)
                                            (cons (boolean-feature) (hand-features)))
                                           ((member name '("learned" "learnedj") :test #'string=)
                                            (cons (boolean-feature) (get-learned)))
                                           ((string= name "words")
                                            (cons (boolean-feature) (read-atomic-word-features (arg "words"))))
                                           ((string= name "kernel6")
                                            (cons (boolean-feature) (vocabulary-features (build-vocabulary names))))
                                           (t (error "absn ~a?" name)))
                                     observations ops)))))
          (format t "~a: ~:d probe cells; ~{~a~^; ~}~%" name probe-cells
                  (loop for (kind . feats) in (absn-feats *filter-absn*)
                        collect (format nil "~(~a~) ~{~d~^+~}" kind (mapcar #'feat-size feats))))))))
  (with-open-file (out (arg "out") :direction :output :if-exists :supersede)
    (dolist (form forms)
      (incf index)
      (when (or (null shard) (= (car shard) (mod index (cdr shard))))
        (let* ((held-forms (getf form :held-out))
               (task (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows)))
               (types (mapcar #'term-type (task-params task)))
               (held (loop for (inputs output) in held-forms
                           collect (cons (mapcar #'read-value inputs types)
                                         (read-value output (task-returns task)))))
               (t0 (get-internal-real-time)))
          (multiple-value-bind (outcome work label-reads rounds last-work last-reads)
              (cond ((string= mode "rounds") (solve-in-rounds task budget))
                    ((member mode '("wake" "wake-plus") :test #'string=)
                     ;; one search; its label reads are in the ledger, and are taken out of the
                     ;; cells here so that a line reads as a line of the rounds does
                     (reset-wake-counts)
                     (reset-plus-counts)
                     (compact-terms)
                     (setf *word-vm-cells* 0)
                     (let* ((outcome (solve-task task :budget budget)) (reads (wake-count :reads)))
                       (values outcome (- (outcome-work outcome) reads) reads 1
                               (- (outcome-work outcome) reads) reads)))
                    (t (compact-terms)
                       (let ((outcome (solve-task task :budget budget)))
                         (values outcome (outcome-work outcome) 0 1 (outcome-work outcome) 0))))
            (let* ((program (outcome-program outcome))
                   (score (and program
                               (count-if (lambda (row) (cell= (cdr row) (program-value program task row)))
                                         held)))
                   (verdict (verdict outcome score (length held)))
                   (key (case verdict
                          ((:sound :impostor :unsolved) verdict)
                          ((:underdetermined :underdetermined-with-a-fit) :underdetermined)
                          (t :other))))
              (incf (getf counts key))
              (incf cells work) (incf reads label-reads) (incf rounds-made rounds)
              (incf seconds (seconds-since t0))
              (let ((*print-pretty* nil))
                (format out "~s~%"
                        (list :name (getf form :name) :verdict key :cells work :reads label-reads
                              :rounds rounds :last last-work :lastreads last-reads
                              :size (and program (round (term-size program)))
                              :program (and program (format nil "~a" program))
                              :wake (and (member mode '("wake" "wake-plus") :test #'string=)
                                         (coerce *wake-counts* 'list))
                              :plus (and (string= mode "wake-plus")
                                         (coerce *plus-counts* 'list)))))
              (finish-output out)))))))
  (format t "~a mode=~a~@[ absn=~a~]~@[ arm=~a~] scope=~a~@[ shard=~a~]: sound ~d, impostors ~d, not determined ~d, unsolved ~d, other ~d; cells ~:d; label reads ~:d; rounds ~d; ~,1f s~%"
          (file-namestring (arg "tasks")) mode (and (member mode '("rounds" "wake" "wake-plus") :test #'string=) (arg "absn" "types")) (arg "arm")
          scope (arg "shard")
          (getf counts :sound) (getf counts :impostor) (getf counts :underdetermined)
          (getf counts :unsolved) (getf counts :other) cells reads rounds-made seconds))

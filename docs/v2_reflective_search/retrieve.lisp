;;; Does the word space predict the support of a new derivation?
;;; The only training examples come from an existing solution archive.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-data.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)

(defvar *schedule* :restart)

(defstruct neighborhood grammar global slices n)
(defstruct region frequency records)
(defstruct exemplar calls histogram count)

(defun task-signature (tk)
  (cons (task-returns tk) (mapcar #'term-type (task-params tk))))

(defun observation (task mode ledger)
  ;; Row labels are local to the dictionary used to create the index.
  ;; A pair shares one word. No special feature for a particular operator.
  (when (member mode '(:pairs :outputs))
    (let ((bins (make-hash-table :test 'equal)) (types (task-signature task)))
      (flet ((tag (w cell type)
               (multiple-value-bind (i work) (value-label w cell type)
                 (charge ledger :label (1+ work))
                 i)))
        (loop for word in (vocabulary-words *vocabulary*) for i from 0 do
          (loop for (args . y) in (task-rows task) for out = (tag word y (car types)) do
            (if (eq mode :outputs)
                (progn (charge ledger :profile)
                       (incf (gethash (cons i out) bins 0)))
                (loop for v in args for tp in (cdr types) do
                  (charge ledger :profile)
                  (incf (gethash (list i out tp (tag word v tp)) bins 0)))))))
      bins)))

(defun add-calls (counts names ledger)
  (charge ledger :tally (length names))
  (dolist (nm names counts) (incf (gethash nm counts 0))))

(defun make-neighbors (a training names method ledger)
  (let* ((all (make-hash-table)) (buckets (make-hash-table :test 'equal)) (n 0)
         (per-signature (member method '(:types :pairs :outputs))))
    (when (or per-signature (eq method :calls))
      (loop for (id . nm) in (agenda-solutions a)
            for calls = (entry-deps (archive-entry nm))
            for active = (intersection calls names)
            do (charge ledger :dependency (1+ (length calls)))
            when active do
              (incf n)
              (add-calls all active ledger)
              (when per-signature
                (let* ((tk (learning-case-task (svref training id)))
                       (key (task-signature tk))
                       (slice (or (gethash key buckets)
                                  (setf (gethash key buckets) (make-region :frequency (make-hash-table)))))
                       (hist (observation tk method ledger)))
                  (add-calls (region-frequency slice) active ledger)
                  (push (make-exemplar :calls active :count (length (task-rows tk)) :histogram hist)
                        (region-records slice))))))
    (make-neighborhood :grammar names :global all :slices buckets :n n)))

(defun agreement (hist n item ledger)
  (let* ((old (exemplar-histogram item)) (m (exemplar-count item)))
    (charge ledger :match (hash-table-count hist))
    ;; Same signature fixes the number of coordinates. Sum the
    ;; histogram intersection per coordinate, normalized for row count.
    (/ (loop for k being the hash-keys in hist using (hash-value v)
             sum (min (* v m) (* n (gethash k old 0)))) (* m n))))

(defun pay-sort (ledger n)
  (charge ledger :order (* n (integer-length (max 0 (1- n))))))

(defun local-frequencies (slice task mode ledger)
  (cond ((null slice) nil)
        ((eq mode :types) (region-frequency slice))
        (t
         (let* ((profile (observation task mode ledger)) (n (length (task-rows task)))
                (scores (loop for it in (region-records slice)
                              collect (cons (agreement profile n it ledger) it)))
                (local (make-hash-table)))
           (pay-sort ledger (length scores))
           (loop for entry in (stable-sort scores #'> :key #'car) repeat (ceiling (sqrt (length scores))) do
             (add-calls local (exemplar-calls (cdr entry)) ledger))
           local))))

(defun nominate-grammar (model task method denominator ledger state)
  (let* ((names (neighborhood-grammar model)) (n (length names)) (k (ceiling n denominator))
         (global (neighborhood-global model)) (buckets (neighborhood-slices model)))
    (charge ledger :order n)
    (let ((order
            (case method
              (:first names)
              (:random (mapcar (lambda (i) (nth i names)) (agenda-permutation n state)))
              (otherwise
               (let ((local (local-frequencies (gethash (task-signature task) buckets) task method ledger)))
                 (pay-sort ledger n)
                 (stable-sort (copy-list names) #'>
                              :key (lambda (op)
                                     (+ (gethash op global 0)
                                        (if local (* (1+ (neighborhood-n model)) (gethash op local 0)) 0)))))))))
      (let ((included (subseq order 0 k)))
        (remove-if-not (lambda (name) (member name included)) names)))))

(defun proposals (model task method denominator cap state)
  (let* ((ledger (make-ledger)) (*search* (make-search-state :ledger ledger))
         (problem (root-problem task (task-rows task))) (status :absent)
         (selected nil) (first 0) (lookup 0) (second :absent)
         (tm (with-work-limit (ledger cap nil)
               (or (unless (eq method :base)
                     (setf selected (nominate-grammar model task method denominator ledger state)
                           lookup (ledger-total ledger))
                     (when (eq *schedule* :restart)
                       (let* ((budget (floor (remaining-work ledger cap) denominator))
                              (result (forest-search problem selected ledger budget)))
                         (setf status (witness-result-status result) first (ledger-total ledger))
                         (witness-result-program result))))
                   (let* ((names (neighborhood-grammar model))
                          (ordered (and selected (not (eq *schedule* :restart))))
                          (tail (when ordered
                                  (setf first lookup)
                                  (charge ledger :order (length names))
                                  (remove-if (lambda (nm) (member nm selected)) names)))
                          (*prices* (when (eq *schedule* :weighted)
                                      (loop for nm in tail collect (cons nm 2))))
                          (result (forest-search problem (if ordered (append selected tail) names)
                                                 ledger (remaining-work ledger cap)))
                          (program (witness-result-program result)))
                     (setf second (witness-result-status result))
                     (when program (assert (<= (term-size program) *max-size*)))
                     program)))))
    (assert (and (<= 0 lookup first (ledger-total ledger) cap)
                 (or (eq :fit status) (not (eq :absent second)))))
    (values tm status second selected lookup first (ledger-total ledger))))

(defun retrieval-cases (file)
  (if file
      (map 'vector (lambda (row) (make-validation :task (examples-from row)
                         :checks (task-rows (examples-from row :judging)))) (read-forms file))
      (x5-validation)))

(defun price-retrieval (a cases names method denominator cap training)
  (let* ((bill (make-ledger))
         (*vocabulary* (and (member method '(:outputs :pairs)) (build-vocabulary names)))
         (model (make-neighbors a training names method bill))
         (state (agenda-prng a 77303)))
    (x5-row t 'id 'mode 'share 'grammar 'items 'index 'words 'cap 'lookup 'prefix 'work 'cpu-us 'first
            'last 'checked 'judge 'selected 'used 'program)
    (loop for case across cases for id from 0 for tk = (validation-task case)
          for start = (get-internal-run-time) do
      (multiple-value-bind (tm initial final shortlist reading first cost)
          (proposals model tk method denominator cap state)
        (let* ((elapsed (round (* 1000000 (- (get-internal-run-time) start)) internal-time-units-per-second))
               (judge (make-ledger)) (ok (and tm (not (check-sample tm tk (validation-checks case) judge)))))
          (when tm (assert (fits-rows-p tm tk (task-rows tk))))
          (x5-row t id method denominator (length names) (neighborhood-n model) (ledger-total bill)
                  (if *vocabulary* (vocabulary-cells *vocabulary*) 0)
                  cap reading first cost elapsed initial final (if tm (if ok 1 -1) 0) (ledger-total judge)
                  (x5-names shortlist) (x5-names (and tm (term-operators tm))) (and tm (term->sexp tm)))))
      (when (zerop (mod id 16)) (compact-terms) (finish-output)))))

(destructuring-bind (state scope mode scale &optional corpus (schedule "restart")) (rest sb-ext:*posix-argv*)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*vocabulary* nil) (*record* nil)
         (a (first (read-forms state)))
         (catalog (x5-cases "x5/catalog.sexp" 0))
         (training (coerce (append catalog (x5-cases "x5/stream.sexp" (length catalog))) 'vector))
         (method (intern (string-upcase mode) :keyword))
         (*schedule* (intern (string-upcase schedule) :keyword)))
    (assert (member *schedule* '(:restart :order :weighted)))
    (assert (member method '(:base :first :random :calls :types :pairs :outputs)))
    (dolist (form (agenda-entries a)) (define-entry (form-entry form)))
    (setf *library* (ecase (intern (string-upcase scope) :keyword)
                      (:active (deployed-names a))
                      (:roots (remove-if (lambda (n) (entry-deps (archive-entry n))) (archive-names a)))))
    (let ((names (remove-if-not (lambda (n) (ground-entry-p (archive-entry n))) *library*)))
      (price-retrieval a (retrieval-cases (unless (equal corpus "-") corpus)) names method (parse-integer scale) 1250000 training))))

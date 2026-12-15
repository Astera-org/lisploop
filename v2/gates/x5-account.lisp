;;; Read-only reporting. Not loaded by the X5 runner. No task data are
;;; returned by the reports to a learning or model-selection process.
(in-package #:lisploop2)

(defun x5-row (out &rest values)
  (loop for (x . rest) on values do
    (princ x out)
    (when rest (write-char #\Tab out)))
  (terpri out))

(defun x5-bool (x) (if x 1 0))
(defun x5-names (names) (format nil "~{~a~^,~}" names))
;; A job straddling an hour is in the checkpoint for that hour.
(defun x5-event-hour (event) (1+ (floor (- (getf event :wall) (getf event :new-time)) 3600)))

(defun x5-observations (d key)
  (loop for q in (getf d :questions)
        sum (if (eq key :defined) (x5-bool (getf q key)) (length (getf q key)))))

(defun x5-paid (event key) (or (cdr (assoc key (getf event :counts))) 0))

(defparameter *x5-demand-fields*
  '(:opened :selected :paid :tested :hit :unverified :reviewed :rival-cost :retained :stopped))

(defparameter *x5-callback-fields*
  '(:plans :opened :paid :tested :observed :closed :held :cutoff :unverified :separate :extra :interrupted
    :retained :projection :disproved))

(defparameter *x5-proof-fields*
  '(:complete :conflict :limited :definition :depth :fault :fuel :scope :answers :entered :paid))

(defparameter *x5-production-fields*
  '(:shared :fit :miss :cutoff :memory :fuel :unverified :paid :offered))

(defun x5-meter-header ()
  (append (loop for key in *x5-demand-fields* collect (format nil "d-~(~a~)" key))
          (loop for key in *x5-callback-fields* collect (format nil "c-~(~a~)" key))
          (loop for key in *x5-proof-fields* collect (format nil "p-~(~a~)" key))
          (loop for key in *x5-production-fields* collect (format nil "g-~(~a~)" key))))

(defun x5-meter-values (requirements calls proofs syntax)
  (append (loop for key in *x5-demand-fields* collect (or (cdr (assoc key requirements)) 0))
          (loop for key in *x5-callback-fields* collect (or (cdr (assoc key calls)) 0))
          (loop for key in *x5-proof-fields* collect (or (cdr (assoc key proofs)) 0))
          (loop for key in *x5-production-fields* collect (or (cdr (assoc key syntax)) 0))))

(defun x5-event (out e)
  (let* ((d (getf e :details)) (payload (getf e :payload)) (kind (getf e :job))
         (comparisons '(:before :after :with :without))
         (context (and (eq kind :lift) (getf d :context)))
         (solve (eq kind :solve)))
    (apply #'x5-row out (getf e :step) (x5-event-hour e) (getf e :epoch) kind
            (getf e :new-time) (getf e :cpu) (getf e :wall) (getf e :work) (getf e :total)
            (getf e :allocated) (getf e :dynamic)
            (getf e :archive) (getf e :active) (getf e :solved)
            (getf d :status) (if solve (car payload) "-") (getf d :regime)
            (getf d :given 0) (getf d :rounds 0) (length (getf d :added)) (getf d :winner)
            (getf d :learned) (getf d :budget 0)
            (getf d :channel) (getf d :mode) (getf d :keep "-")
            (length (getf d :admitted)) (length (getf d :retired))
            (loop for k in comparisons sum (getf (getf d k) :skipped 0))
            (x5-observations d :defined) (x5-observations d :inverses) (x5-observations d :equations)
            (length (getf d :general)) (length (getf d :specialized))
            (length (getf d :tested)) (length (getf d :guards))
            (length (getf d :templates)) (getf d :size 0)
            (x5-paid e :solve) (x5-paid e :verify) (x5-paid e :validation) (x5-paid e :oracle)
            (x5-paid e :record) (x5-paid e :vocabulary)
            (getf d :conflicts 0) (length (getf d :witnesses))
            (loop for w in (getf d :witnesses) sum (max 0 (1- (length (getf w :rows)))))
            (loop for w in (getf d :witnesses) sum (getf w :cells))
            (loop for w in (getf d :witnesses) sum (getf (getf w :packing) :links 0))
            (loop for w in (getf d :witnesses) sum (getf (getf w :packing) :traversals 0))
            (loop for w in (getf d :witnesses) sum (getf (getf w :packing) :calls 0))
            (x5-paid e :nominate) (length (getf d :deferred))
            (x5-paid e :estimate) (x5-paid e :dependency) (x5-names (getf d :options))
            (x5-paid e :price-hit) (x5-paid e :price-miss) (x5-paid e :forecast)
            (getf (getf d :callbacks) :status) (getf (getf d :callbacks) :work 0)
            (getf (getf d :callbacks) :candidates 0) (getf (getf d :callbacks) :bits 0)
            (getf context :name) (x5-bool (getf context :new)) (getf context :index "-")
            (getf context :choices 0) (getf context :bits 0)
            (getf d :through 0) (getf d :generation 0)
            (x5-meter-values (getf e :requirements) (getf e :calls) (getf e :proofs) (getf e :productions)))))

(defun x5-journal (a journal dest)
  (let ((birth (make-array (length (agenda-entries a)))) (prev 0) (cells 0))
    (with-open-file (events journal)
      (with-open-file (out (merge-pathnames "jobs.tsv" dest) :direction :output :if-exists :supersede)
        (apply #'x5-row out
               (append '(step hour epoch kind seconds cpu wall cells total allocated dynamic definitions active solved
                 status id regime given rounds added winner learned budget channel mode keep admitted retired
                 skipped defined inverses equations general specialized orientations guards templates words
                 solve verify validation oracle record vocabulary conflicts witness splits witness-cells
                 links traversals calls nomination deferred estimate dependency options price-hit price-miss forecast
                 callback-status callback-work callback-candidates callback-bits
                 context-name context-new context-index context-choices context-bits through generation)
                       (x5-meter-header)))
        (loop for i from 1 to (agenda-steps a) for e = (read events)
              for current = (getf e :archive) do
                (assert (and (= i (getf e :step)) (<= prev current)
                             (= (getf e :work) (reduce #'+ (getf e :counts) :key #'cdr :initial-value 0))
                             (= (getf e :total) (incf cells (getf e :work)))))
                (loop for j from prev below current do (setf (svref birth j) (list i (x5-event-hour e))))
                (setf prev current)
                (x5-event out e))))
    (assert (and (= cells (ledger-total (agenda-ledger a))) (= prev (length birth))))
    birth))

(defun x5-dictionary (a birth dest)
  (with-open-file (s (merge-pathnames "entries.tsv" dest) :direction :output :if-exists :supersede)
    (x5-row s 'name 'step 'hour 'kind 'general 'witness 'active 'solutions 'deps 'guard 'probe 'program)
    (loop with active = (deployed-names a)
          for name in (archive-names a) for (step hour) across birth
          for entry = (archive-entry name) do
            (x5-row s name step hour (entry-origin entry)
                    (x5-bool (member name (agenda-active a))) (x5-bool (member name (agenda-composed a)))
                    (x5-bool (member name active))
                    (x5-names (loop for (id . nm) in (agenda-solutions a) when (eq name nm) collect id))
                    (x5-names (entry-deps entry)) (entry-guard entry) (entry-probe entry) (entry-program entry))))
  (with-open-file (s (merge-pathnames "model.sexp" dest) :direction :output :if-exists :supersede)
    (format s "~s~%" (list :seed (agenda-seed a) :steps (agenda-steps a) :wall (agenda-wall a)
                           :cpu (agenda-cpu a) :ledger (agenda-ledger a) :jobs (agenda-statistics a)
                           :active (deployed-names a) :general (agenda-active a) :witness (agenda-composed a)
                           :exposures (agenda-exposures a) :trials (agenda-trials a) :revision (agenda-revision a)
                           :grammar-through (agenda-grammar-through a)
                           :vocabulary (agenda-vocab a) :policy (agenda-policy a) :inverses (agenda-inverses a)
                           :equations (agenda-equations a) :orientations (agenda-orientations a)
                           :factors (mapcar #'car (agenda-factors a)) :specializations (length (agenda-lifted a))
                           :defined (agenda-domains a)))))

(defun x5-assess (tm task rows ledger)
  (cond ((not tm) :missing)
        ((check-sample tm task rows ledger :judge) :wrong)
        (t :checked)))

(defun x5-retention (a dest)
  ;; Score the original catalog sample and a new distribution separately.
  ;; Pinned answers are never installed. Only their names enter this tally.
  (let* ((pinned (mapcar (lambda (f) (getf f :name)) (read-forms (library-path))))
         (catalog (library-supply)) (n (length catalog))
         (tests (recovery-tests)) (account (make-ledger)))
    (assert (and (= n (agenda-catalog-size a)) (= 51 (length pinned))
                 (subsetp pinned (mapcar #'car tests))))
    (with-open-file (extra (supply-path "x5/retention.sexp"))
      (with-open-file (s (merge-pathnames "recovery.tsv" dest) :direction :output :if-exists :supersede)
        (x5-row s 'id 'task 'pinned 'entry 'general 'witness 'held 'wide 'judge)
        (loop with id = 0 for path in '("catalog" "stream") do
          (with-open-file (in (supply-path (format nil "x5/~a.sexp" path)))
            (loop for form = (read in nil nil) while form
                  for challenge = (read extra)
                  for entry = (cdr (assoc id (agenda-solutions a)))
                  for task = (examples-from form) for tm = (archive-program a id)
                  for test = (nth id tests) for name = (or (car test) (getf form :name))
                  for prev = (ledger-total account)
                  for rows = (task-rows (examples-from (append challenge form) :held-out)) do
                    (assert (and (eql (getf challenge :name) (getf form :name)) (= 200 (length rows))))
                    (when test
                      (assert (and (= id (getf form :name)) (= 200 (length (cdr test)))
                                   (equalp (getf form :rows) (getf (nth id catalog) :rows)))))
                    (let ((held (and test (x5-assess tm task (cdr test) account)))
                          (wide (x5-assess tm task rows account)))
                      (x5-row s id name (x5-bool (member name pinned)) entry
                              (x5-bool (member entry (agenda-active a)))
                              (x5-bool (member entry (agenda-composed a))) held wide
                              (- (ledger-total account) prev)))
                    (incf id)))
          finally (assert (and (= id (length (agenda-coverage a))) (null (read extra nil nil)))))))))

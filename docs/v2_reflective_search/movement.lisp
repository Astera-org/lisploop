(in-package #:lisploop2)

;;; Words in a dictionary of proved, uniform position maps. A prefix
;;; changes only the available positions. For each one the residual
;;; records the *final* slots it could fill on all rows of this length.
(defstruct motion source typed)
(defstruct (frame (:constructor action-frame (actions bill)))
  actions bill (actions-at (make-hash-table :test 'equal)))
(defstruct path-class state level best (ways 0) (incoming nil))
(defstruct routes status first first-work answers (edges 0) (states 0)
  (ties 0) (pruned 0) (unions 0) (transitions 0))

(defun action-at-size (frame action n)
  (let* ((store (frame-actions-at frame)) (bill (frame-bill frame))
         (key (cons action n)))
    (charge bill :lookup)
    (or (gethash key store)
        (progn
          (charge bill :identity n)
          (let* ((*spent* 0) (*fuel* *cell-fuel*)
                 (v (funcall (op-fn (motion-source action)) (iota-vector n))))
            (charge bill :evaluate (1+ *spent*))
            (cond ((fuel-out-p v) (throw 'movement-limit :fuel))
                  ((status-p v) nil)
                  (t (charge bill :insert) (setf (gethash key store) v))))))))

(defun full-column-step (frame action values direct)
  (let ((bill (frame-bill frame)))
    (loop for x in values
          for v = (if direct
                      (let* ((*spent* 0) (*fuel* *cell-fuel*)
                             (y (funcall (op-fn (motion-typed action)) x)))
                        (charge bill :evaluate (1+ *spent*))
                        (cond ((fuel-out-p y) (throw 'movement-limit :fuel))
                              ((status-p y) nil) (t y)))
                      (let ((ix (action-at-size frame action (length x))))
                        (when ix (charge bill :read (length ix)) (reindex ix x))))
          unless v return nil collect v)))

(defun mask-price (m)
  (max 1 (ceiling m 64)))

(defun initial-demand (xs ys bill)
  ;; A bit of MASK[j] survives iff the j-th input would supply that
  ;; target cell on *every* observation of the current length.
  (let ((result nil))
    (loop for x in xs for y in ys for n = (length x) for m = (length y)
          for unit = (mask-price m) do
      (charge bill :lookup (1+ (length result)))
      (let ((spec (find n result :key (lambda (r) (length (cdr r))))))
        (unless spec
          (charge bill :initial (* unit n))
          (setf spec (cons m (make-array n :initial-element (1- (ash 1 m)))))
          (push spec result))
        (unless (= m (car spec)) (return-from initial-demand nil))
        (dotimes (i n)
          (let ((mask (svref (cdr spec) i)))
            (charge bill :initial (* unit m))
            (dotimes (j m)
              (unless (cell= (svref x i) (svref y j))
                (setf mask (logandc2 mask (ash 1 j)))))
            (setf (svref (cdr spec) i) mask)))))
    (and (every (lambda (s) (covers-demand-p s bill)) result)
         (sort result #'< :key (lambda (s) (length (cdr s)))))))

(defun covers-demand-p (spec bill &optional via)
  (let ((bits 0) (m (car spec)) (masks (cdr spec)))
    (charge bill :cover (* (mask-price m) (1+ (length (or via masks)))))
    (if via
        (loop for j across via do (setf bits (logior bits (svref masks j))))
        (loop for mask across masks do (setf bits (logior bits mask))))
    (= m (logcount bits))))

(defun meet-demand (n m masks table bill stats)
  ;; Every continuation of this word acts identically on inputs of
  ;; length N. The earlier lengths need no longer be remembered.
  (charge bill :lookup (1+ (length table)))
  (let ((same (find n table :key (lambda (s) (length (cdr s))))))
    (cond ((not same)
           (and (covers-demand-p (cons m masks) bill) (cons (cons m masks) table)))
          ((= m (car same))
           (incf (routes-unions stats))
           (charge bill :meet (* n (mask-price m)))
           (map-into (cdr same) #'logand (cdr same) masks)
           (and (covers-demand-p same bill) table)))))

(defun push-demands (frame action state stats)
  (let ((table nil) (bill (frame-bill frame)))
    (loop for (m . masks) in state for n = (length masks)
          for ix = (action-at-size frame action n) do
      (unless ix (return-from push-demands nil))
      (charge bill :read (length ix))
      (setf table (meet-demand (length ix) m (reindex ix masks) table bill stats))
      (unless table (return-from push-demands nil)))
    (charge bill :order (* (length table) (integer-length (length table))))
    (sort table #'< :key (lambda (s) (length (cdr s))))))

(defun project-indices (frame action state specs prune)
  (let ((bill (frame-bill frame)))
    (loop for col in state for spec in specs
          for next = (action-at-size frame action (length col))
          for value = (when next (charge bill :read (length next)) (reindex next col))
          unless (and value (or (not prune) (covers-demand-p spec bill value))) return nil
          collect value)))

(defun identity-maps (specs bill)
  (loop for (nil . v) in specs do (charge bill :identity (length v)) collect (iota-vector (length v))))

(defun demand-solved-p (specs bill &optional maps)
  (loop for (m . masks) in specs for rest = maps then (cdr rest) for via = (car rest)
        always (and (= (length (or via masks)) m)
                    (loop for i below m do (charge bill :compare)
                          always (logbitp i (svref masks (if via (svref via i) i)))))))

(defun movement-key-price (state mode)
  (loop for col in state sum
    (if (eq mode :demand) (1+ (* (length (cdr col)) (mask-price (car col))))
        (1+ (length col)))))

(defun path-term (node variable)
  (let ((edge (path-class-best node)))
    (if edge (app-op (motion-typed (car edge)) (list (path-term (cdr edge) variable))) variable)))

(defun word-search (frame mode xs ys depth result)
  (let* ((values (member mode '(:explicit :direct :columns)))
         (bill (frame-bill frame)) (seen (make-hash-table :test 'equalp))
         (specs (unless values (initial-demand xs ys bill)))
         (pending nil))
    (labels ((next (state action)
               (case mode
                 ((:explicit :direct :columns) (full-column-step frame action state (not (eq mode :columns))))
                 (:demand (push-demands frame action state result))
                 ((:maps :prefix) (project-indices frame action state specs (eq mode :prefix)))))
             (accept (state)
               (case mode
                 ((:explicit :direct :columns)
                  (loop for x in state for y in ys
                        do (charge bill :compare (1+ (length x))) always (cell= x y)))
                 (:demand (demand-solved-p state bill))
                 ((:maps :prefix) (demand-solved-p specs bill state))))
             (link (state level &optional edge)
               (unless state (incf (routes-pruned result)) (return-from link))
               (charge bill :index (movement-key-price state mode))
               (let ((old (unless (eq mode :explicit) (gethash state seen))))
                 (unless (and old (< (path-class-level old) level))
                   (charge bill :edge)
                   (let* ((ways (if edge (path-class-ways (cdr edge)) 1))
                          (q (or old (make-path-class :state state :level level :best edge))))
                     (unless old
                       (incf (routes-states result))
                       (unless (eq mode :explicit) (setf (gethash state seen) q))
                       (push q pending)
                       (when (accept state)
                         (push q (routes-answers result))
                         (unless (routes-first result)
                           (setf (routes-first result) q (routes-first-work result) (ledger-total bill)))))
                     (when old (incf (routes-ties result)))
                     (incf (path-class-ways q) ways)
                     (when edge
                       (incf (routes-edges result))
                       (push edge (path-class-incoming q))))))))
      (when (or values specs)
        (link (cond (values xs) ((eq mode :demand) specs) (t (identity-maps specs bill))) 0))
      (loop for level from 1 to depth while (and pending (not (routes-first result))) do
        (let ((current (nreverse pending)))
          (setf pending nil)
          (dolist (q current)
            (dolist (action (frame-actions frame))
              (charge bill :transition)
              (incf (routes-transitions result))
              (link (next (path-class-state q) action) level (cons action q))))))
      (if (routes-first result) :complete :miss))))

(defun movement-search (actions mode task depth bill budget)
  (let ((graph (make-routes)) (frame (action-frame actions bill)))
    (setf (routes-status graph)
          (catch 'movement-limit
            (with-work-limit (bill budget :cutoff)
              (charge bill :prepare (length (task-rows task)))
              (word-search frame mode (mapcar #'caar (task-rows task))
                           (mapcar #'cdr (task-rows task)) depth graph))))
    graph))

(defun motion-dictionary (names element bill)
  (loop for n in names for i from 0 for e = (archive-entry n)
        for label = (intern (format nil "ACTION~d" i) '#:lisploop2)
        for source = (and (eq (position-result e bill) :move) (find-op n '((:seq :int))))
        for copy = (and source (specialize-element e element label bill))
        when copy collect (make-motion :source source
                                      :typed (find-op (define-entry copy) (list (seq-of element))))))

(defun as-word (q)
  (when (path-class-best q)
    (cons (car (path-class-best q)) (as-word (cdr (path-class-best q))))))

(defun word-term (word variable)
  (if word (app-op (motion-typed (car word)) (list (word-term (cdr word) variable))) variable))

(defun next-view (frame action col)
  (let ((indices (action-at-size frame action (length col))))
    (when indices
      (charge (frame-bill frame) :materialize (1+ (length indices)))
      (reindex indices col))))

(defun alternative-map (graph frame n)
  ;; Materialize distinct maps on this new length *only* on the packed
  ;; paths into accepting states. A collision after projection still
  ;; retains all its predecessors on the next length.
  (let ((by-node (make-hash-table :test 'eq)) (bill (frame-bill frame)))
    (charge bill :identity n)
    (let* ((input (iota-vector n))
           (baseline (reduce (lambda (col action)
                               (or (next-view frame action col) (return-from alternative-map nil)))
                             (reverse (as-word (routes-first graph))) :initial-value input)))
      (labels ((choices (q)
                 (charge bill :visit)
                 (or (gethash q by-node) (setf (gethash q by-node) (enumerate-maps q))))
               (enumerate-maps (q)
                 (unless (path-class-best q) (return-from enumerate-maps (list (list input))))
                 (let ((table (make-hash-table :test 'equalp)) (result nil))
                   (dolist (edge (reverse (path-class-incoming q)))
                     (dolist (pair (choices (cdr edge)))
                       (let ((next (next-view frame (car edge) (car pair))))
                         (when next
                           (charge bill :index (1+ (length next)))
                           (unless (gethash next table)
                             (setf (gethash next table) t)
                             (push (list* next (car edge) (cdr pair)) result))))))
                   (nreverse result))))
        (dolist (q (reverse (routes-answers graph)))
          (dolist (pair (choices q))
            (charge bill :compare (length baseline))
            (unless (cell= baseline (car pair))
              (return-from alternative-map (values (cdr pair) baseline (car pair))))))))))

(defun separate-maps (n element a b)
  (multiple-value-bind (first second)
      (ecase (type-kind element)
        (:int (values 0 1)) (:bool (values nil t))
        (:seq (values #() #(1))) (:tuple (values '(0 nil) '(1 t))))
    (let ((input (make-array n :initial-element first)))
      (when (= (length a) (length b))
        (let ((j (mismatch a b)))
          (assert j)
          (setf (svref input (svref b j)) second)))
      (assert (value-of-type-p input (seq-of element)))
      input)))

(defun verify-tie (task candidate rival n a b bill)
  (let* ((leaf (car (task-params task))) (input (separate-maps n (second (term-type leaf)) a b))
         (env (list (cons (term-head leaf) input))))
    (charge bill :witness n)
    (assert (not (check-sample rival task (task-rows task) bill :rival)))
    (let* ((*verification-ledger* bill)
           (left (run-term candidate env :fuel 200000)) (right (run-term rival env :fuel 200000)))
      (assert (and (not (status-p left)) (not (status-p right))
                   (cell= left (reindex a input)) (cell= right (reindex b input))
                   (not (cell= left right)))))))

(defun shortest-count (graph)
  (loop for q in (routes-answers graph) sum (path-class-ways q)))

(defun check-equal-words (task graph candidate bill limit)
  (cond ((not candidate) :none)
        ((not (eq (routes-status graph) :complete)) :incomplete)
        ((= (shortest-count graph) 1) :single)
        (t (catch 'movement-limit
             (with-work-limit (bill limit :cutoff)
               (let* ((frame (action-frame nil bill))
                      (largest (loop for row in (task-rows task) maximize (length (caar row)))))
                 (loop for n from 1 to (+ 3 (* 2 largest)) do
                   (multiple-value-bind (word a b) (alternative-map graph frame n)
                     (when word
                       (let ((rival (word-term word (car (task-params task)))))
                         (verify-tie task candidate rival n a b bill)
                         (return-from check-equal-words (values :rival n rival))))))
                 :same))))))


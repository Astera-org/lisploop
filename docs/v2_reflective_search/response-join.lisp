(in-package #:lisploop2)

;;; A fixed partition induces two linear images. Columns agreeing in
;;; either image are interchangeable only on that side, for this
;;; partition and this consumer. Query exact complements on the other
;;; side. Keep the ordinary bank unchanged.

(defun useful-guards (bank ledger)
  (loop for c across (bank-all bank) do (charge ledger :join)
        when (and (eq :bool (cls-type c))
                  (progn (charge ledger :join (* 2 (length (cls-col c))))
                         (values-only-p (cls-col c)))
                  (non-constant-col-p (cls-col c)))
          collect c))

(defun masked-value (sign guard x y)
  (if sign (+ x (* sign y)) (if guard x y)))

(defun fits-pair-p (left right sign guard equations ledger)
  (loop for (b . weights) in equations do (charge ledger :join)
        always (= b (loop for (i . w) in weights do (charge ledger :join)
                          sum (* w (masked-value sign (and guard (svref guard i))
                                             (svref left i) (svref right i)))))))

(defun branch-image (equations col guard side ledger)
  (map 'simple-vector
       (lambda (eqn)
         (charge ledger :join)
         (loop for (i . w) in (cdr eqn) do (charge ledger :join)
               when (or (null guard) (eq (svref guard i) side))
               sum (* w (svref col i))))
       equations))

(defun required-image (equations other sign ledger)
  (map 'simple-vector
       (lambda (eqn v) (charge ledger :join) (- (car eqn) (* (or sign 1) v)))
       equations other))

(defun joined-body (left right sign guard)
  (let ((x (cls-term left)) (y (cls-term right)))
    (cond (guard (app 'if (cls-term guard) x y))
          ((minusp sign) (app '- x y))
          (t (app '+ x y)))))

(defun join-key (table key ledger)
  (charge ledger :join (1+ (length key)))
  (gethash key table))

(defun pair-search (method classes equations sign guard ledger callback)
  (let ((mask (and guard (cls-col guard))))
    (if (eq method :pairs)
        (dolist (b classes)
          (dolist (a classes)
            (charge ledger :candidate)
            (when (and (fits-pair-p (cls-col a) (cls-col b) sign mask equations ledger)
                       (funcall callback a b))
              (return-from pair-search t))))
        (let ((table (make-hash-table :test 'equalp)))
          ;; Reverse first so that within an image the witnesses are
          ;; in the same order as the exhaustive control. Keep all
          ;; potential replays, including possible fuel differences.
          (dolist (a (reverse classes))
            (let ((key (branch-image equations (cls-col a) mask t ledger)))
              (charge ledger :join (1+ (length key)))
              (push a (gethash key table))))
          (dolist (b classes)
            (let* ((image (branch-image equations (cls-col b) mask nil ledger))
                   (need (required-image equations image sign ledger)))
              (charge ledger :candidate)
              (dolist (a (join-key table need ledger))
                (when (funcall callback a b) (return-from pair-search t)))))))))

(defun select-contribution (weights col guard side ledger)
  (loop for (i . w) in weights do (charge ledger :join)
        when (or (null guard) (eq (svref guard i) side)) sum (* w (svref col i))))

(defun pair-prefix (left right equations sign mask ledger callback)
  "One row is an index. An equal key is not a complete proof."
  (when (and left right)
    (let ((table (make-hash-table)) (weights (cdar equations)))
      (dolist (a (reverse left))
        (charge ledger :join)
        (push a (gethash (select-contribution weights (cls-col a) mask t ledger) table)))
      (dolist (b right)
        (let* ((v (select-contribution weights (cls-col b) mask nil ledger))
               (need (- (caar equations) (* (or sign 1) v))))
          (charge ledger :join)
          (dolist (a (gethash need table))
            (charge ledger :candidate)
            (when (and (fits-pair-p (cls-col a) (cls-col b) sign mask (cdr equations) ledger)
                       (funcall callback a b))
              (return-from pair-prefix t))))))))

(defun guard-subsystems (equations mask ledger)
  (let (a b coupled)
    (dolist (eqn equations)
      (let ((yes nil) (no nil))
        (loop for (i . w) in (cdr eqn) do
          (charge ledger :join)
          (if (svref mask i) (setf yes t) (setf no t))
          (when (and yes no) (return)))
        (cond ((and yes no) (push eqn coupled)) (yes (push eqn a)) (t (push eqn b)))))
    (values (nreverse a) (nreverse b) (nreverse coupled))))

(defun constrain-branch (classes eqns ledger)
  (if (not eqns) classes
      (loop for c in classes for column = (cls-col c)
            do (charge ledger :join)
            when (loop for (b . weights) in eqns always (= b (linear-projection weights column ledger)))
              collect c)))

(defun exact-branch (classes target mask side ledger)
  (loop for c in classes do (charge ledger :join)
        when (loop for x across (cls-col c) for y across target for b across mask
                   do (charge ledger :join)
                   always (or (not (eq b side)) (= x y)))
          collect c))

(defun independent-arms (left right ledger callback)
  (and left right
       (loop for b in right thereis
         (loop for a in left do (charge ledger :candidate) thereis (funcall callback a b)))))

(defun separated-pairs (classes equations exact guard ledger callback)
  (let ((mask (cls-col guard)))
    (if exact
        (let ((left (exact-branch classes exact mask t ledger)))
          (and left (independent-arms left (exact-branch classes exact mask nil ledger) ledger callback)))
        (multiple-value-bind (a b rest) (guard-subsystems equations mask ledger)
          (let* ((left (constrain-branch classes a ledger))
                 (right (and left (constrain-branch classes b ledger))))
            (if rest (pair-prefix left right rest nil mask ledger callback)
                (independent-arms left right ledger callback)))))))

(defun pair-plans (ctx job outer system exact guards alternatives)
  (let* ((ledger (affine-context-ledger ctx)) (method (affine-context-method ctx))
         (classes (inquiry-classes (affine-job-inquiry job))) (eqns (conditions-on-calls-equations system)))
    (flet ((try-pairs (sign guard)
             (flet ((accept (a b)
                      (try-affine-body ctx job outer (joined-body a b sign guard) alternatives)))
               (cond ((member method '(:join :pairs))
                      (pair-search method classes eqns sign guard ledger #'accept))
                     ((and guard (not (eq method :prefix)))
                      (separated-pairs classes eqns exact guard ledger #'accept))
                     (t (pair-prefix classes classes eqns sign (and guard (cls-col guard)) ledger #'accept))))))
      (or (try-pairs 1 nil) (try-pairs -1 nil)
          (some (lambda (g) (try-pairs nil g)) guards)))))

(defun response-refinement (ctx job outer system exact)
  (when (null (conditions-on-calls-equations system)) (return-from response-refinement nil))
  (let* ((ledger (affine-context-ledger ctx)) (method (affine-context-method ctx))
         (iq (or (affine-job-inquiry job) (setf (affine-job-inquiry job) (body-inquiry ctx job))))
         (n (length (inquiry-classes iq)))
         (guards (useful-guards (inquiry-terms iq) ledger))
         (alternatives (+ n (* (+ 2 (length guards)) n n))))
    (or (response-leaves ctx job outer system exact alternatives)
        (flet ((run () (pair-plans ctx job outer system exact guards alternatives)))
          (if (eq method :phased)
              (progn (charge ledger :pending)
                     (push #'run (affine-context-pending ctx)) nil)
              (run))))))

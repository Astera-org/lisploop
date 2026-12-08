;;; Variants of Experiment C2 of docs/topological_synthesis.md (section 4.3), to see what its
;;; figure rests on. The committed script is not changed: this file reads the kernel the same way
;;; and rebuilds the experiment with four things made into options.
;;;
;;;   sbcl --noinform --dynamic-space-size 6000 --script c2_variants.lisp KERNEL-DIR [TASKS]
;;;
;;; 1. JOINT or FACTORED. The committed script merges its four hand-written words into one state
;;;    (75 occupied states) and searches that graph. Section 6.2 proposes one graph for each word
;;;    and the largest of the distances. Both are run.
;;; 2. The answer's depth. The committed script hands the depth to every arm. Here the multi-step
;;;    arm is also run in ROUNDS: bound 2, 3, ... until the answer is found, every round counted.
;;; 3. The number of probes behind the tables, and so the answers lost before the fallback.
;;; 4. The fallback is charged to every arm that loses an answer (the committed script charges
;;;    it to the multi-step arm only).

(defparameter cl-user::*kernel-dir* (or (second sb-ext:*posix-argv*) (error "kernel dir?")))
(load (merge-pathnames "gates/common.lisp" (pathname cl-user::*kernel-dir*)))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

(defun word-labels (sv)
  "The four hand-written words of the committed script, apart: length capped at 4, parities
present, signs present, order. Nil for a value that is not a sequence."
  (and (simple-vector-p sv)
       (let ((n (length sv)))
         (if (zerop n)
             (list 0 0 0 0)
             (let ((has-ev nil) (has-od nil) (has-pos nil) (has-neg nil) (asc t) (desc t))
               (dotimes (i n)
                 (let ((x (svref sv i)))
                   (if (evenp x) (setf has-ev t) (setf has-od t))
                   (when (> x 0) (setf has-pos t))
                   (when (< x 0) (setf has-neg t))
                   (when (> i 0)
                     (let ((prev (svref sv (1- i))))
                       (when (< x prev) (setf asc nil))
                       (when (> x prev) (setf desc nil))))))
               (list (min n 4)
                     (cond ((and has-ev has-od) 3) (has-ev 1) (t 2))
                     (cond ((and has-pos has-neg) 3) (has-neg 2) (t 1))
                     (cond ((<= n 1) 0) ((and asc desc) 0) (asc 1) (desc 2) (t 3))))))))

(defun states-of (sv joint)
  "The states of SV: one number when JOINT, and otherwise one for each word. Nil for no sequence."
  (let ((labels (word-labels sv)))
    (and labels
         (if joint
             (list (destructuring-bind (l p s o) labels (+ (* l 64) (* p 16) (* s 4) o)))
             labels))))

(defstruct proxy joint parts inv seen cells)   ; INV, SEEN: one table for each part

(defun build-proxy (unary-ops joint probes seed)
  "The backward graph of each part, from PROBES random sequences and as many outputs of one
operator on one of them, as the committed script draws them (it uses 600 of each)."
  (let* ((rng (sb-ext:seed-random-state seed))
         (raw (append
               (list #() #(0) #(1) #(-1) #(2 4 6) #(-2 -4) #(1 3 5) #(5 3 1) #(0 0 0) #(-3 0 2 4))
               (loop repeat probes
                     collect (coerce (loop repeat (random 7 rng) collect (- (random 15 rng) 7))
                                     'simple-vector))))
         (made (loop repeat probes
                     for base = (nth (random (length raw) rng) raw)
                     for op = (nth (random (length unary-ops) rng) unary-ops)
                     for v = (let ((*spent* 0) (*fuel* 50000)) (funcall (op-fn op) base))
                     when (simple-vector-p v) collect v))
         (all (coerce (append raw made) 'simple-vector)) (np (length all))
         (parts (if joint 1 4))
         (inv (loop repeat parts collect (make-hash-table)))
         (seen (loop repeat parts collect (make-hash-table)))
         (in (map 'simple-vector (lambda (v) (states-of v joint)) all))
         (cells 0))
    (loop for s across in
          do (loop for a in s for table in seen do (setf (gethash a table) t)))
    (dolist (op unary-ops)
      (let ((buf (make-array np)))
        (multiple-value-bind (h any ex) (apply-op-column op (list all) buf np)
          (declare (ignore h any))
          (incf cells (+ np ex))
          (dotimes (r np)
            (let ((out (states-of (svref buf r) joint)))
              (when out
                (loop for a in (svref in r) for b in out for table in inv
                      do (pushnew a (gethash b table '())))))))))
    (make-proxy :joint joint :parts parts :inv inv :seen seen :cells cells)))

(defun distances (target inv limit)
  (let ((dist (make-hash-table)) (queue (list target)))
    (setf (gethash target dist) 0)
    (loop while queue
          do (let* ((cur (pop queue)) (d (gethash cur dist)))
               (when (< d limit)
                 (dolist (prev (gethash cur inv))
                   (unless (gethash prev dist)
                     (setf (gethash prev dist) (1+ d))
                     (setf queue (append queue (list prev))))))))
    dist))

(defun row-distances (proxy target limit)
  "For each row and each part, the table of distances to the state the target has there."
  (map 'simple-vector
       (lambda (tv) (loop for s in (states-of tv (proxy-joint proxy)) for inv in (proxy-inv proxy)
                          collect (distances s inv limit)))
       target))

(defun reach-p (proxy col dists rem)
  "False when on some row some part of the state cannot reach the target's within REM steps. A
state that the probes never showed can reach anything."
  (dotimes (r (length col) t)
    (let ((states (states-of (svref col r) (proxy-joint proxy))))
      (when states
        (loop for s in states for seen in (proxy-seen proxy) for dist in (svref dists r)
              do (when (gethash s seen)
                   (let ((d (gethash s dist)))
                     (when (or (null d) (> d rem)) (return-from reach-p nil)))))))))

(defvar *check-layers* nil
  "When true, a class below the given depth that is the target is the answer, as in the kernel.")

(defun run-arm (unary-ops xcol target depth mode proxy)
  "The committed script's enumeration of unary chains to DEPTH. MODE: :plain, :one-step (prune
only the layer below the last) or :multi-step (prune every layer). Returns found, cells, classes."
  (let* ((n (length target))
         (dists (and proxy (row-distances proxy target depth)))
         (seen (make-hash-table :test 'equalp)) (layers (make-array (1+ depth) :initial-element '()))
         (stored 1) (cells 0) (found nil))
    (setf (gethash xcol seen) t)
    (push xcol (svref layers 1))
    (loop for sz from 2 to depth until found
          do (let ((rem (- depth sz)) (next '()))
               (dolist (c (reverse (svref layers (1- sz))))
                 (when found (return))
                 (dolist (op unary-ops)
                   (when found (return))
                   (cond ((= sz depth)
                          (let ((fn (op-fn op)) (match t))
                            (dotimes (r n)
                              (let* ((*spent* 0) (*fuel* 50000) (v (funcall fn (svref c r))))
                                (incf cells (1+ *spent*))
                                (unless (cell= v (svref target r)) (setf match nil) (return))))
                            (when match (setf found t))))
                         (t (let ((buf (make-array n)))
                              (multiple-value-bind (h any ex) (apply-op-column op (list c) buf n)
                                (declare (ignore h))
                                (incf cells (+ n ex))
                                (when (and *check-layers* any (equalp buf target)) (setf found t))
                                (when (and any (every #'simple-vector-p buf)
                                           (ecase mode
                                             (:plain t)
                                             (:one-step (or (/= rem 1) (reach-p proxy buf dists 1)))
                                             (:multi-step (reach-p proxy buf dists rem)))
                                           (not (gethash buf seen)))
                                  (setf (gethash buf seen) t)
                                  (incf stored)
                                  (push buf next))))))))
               (setf (svref layers sz) next)))
    (values found cells stored)))

(defun make-tasks (unary-ops depth count rng)
  (let ((tasks '()) (tries 0))
    (loop while (and (< (length tasks) count) (< tries (* 40 count)))
          do (incf tries)
             (let* ((xcol (coerce (loop repeat 8
                                        collect (coerce (loop repeat (+ 3 (random 4 rng))
                                                              collect (- (random 13 rng) 6))
                                                        'simple-vector))
                                  'simple-vector))
                    (cur xcol) (ok t))
               (loop repeat (1- depth)
                     do (let ((b (make-array 8)))
                          (apply-op-column (nth (random (length unary-ops) rng) unary-ops) (list cur) b 8)
                          (if (and (every #'simple-vector-p b) (some (lambda (v) (plusp (length v))) b))
                              (setf cur b)
                              (progn (setf ok nil) (return)))))
               (when (and ok (not (equalp cur xcol))
                          (some (lambda (v) (not (equalp v (svref cur 0)))) cur))
                 (push (cons xcol cur) tasks))))
    (nreverse tasks)))

(defun graph-reach (proxy)
  "For each part: the states, and the share of ordered pairs of them at distance over 1, 2, 3."
  (loop for inv in (proxy-inv proxy) for seen in (proxy-seen proxy)
        collect (let ((states (loop for s being the hash-keys of seen collect s))
                      (over (list 0 0 0)) (pairs 0))
                  (dolist (target states)
                    (let ((dist (distances target inv 9)))
                      (dolist (s states)
                        (incf pairs)
                        (let ((d (gethash s dist)))
                          (loop for k from 1 to 3 for cell on over
                                do (when (or (null d) (> d k)) (incf (car cell))))))))
                  (cons (length states) (mapcar (lambda (c) (/ c (float pairs))) over)))))

(let* ((entries (let ((*library* '())) (load-library (library-path))))
       (names (mapcar #'entry-name entries))
       (*library* (copy-list names))
       (count (let ((a (third sb-ext:*posix-argv*))) (if a (parse-integer a) 100)))
       (tmp (make-bank (make-space 8) names :types '((:seq :int)))))
  (add-leaf tmp (var 'xs '(:seq :int)) (make-array 8 :initial-element #(1 2)))
  (let ((ops (remove-if-not (lambda (op) (and (= 1 (op-arity op)) (equal (op-res op) '(:seq :int))
                                              (equal (first (op-args op)) '(:seq :int))))
                            (fix-operators tmp))))
    (format t "~d unary operators from a sequence to a sequence; ~d tasks for each depth~%" (length ops) count)
    (dolist (probes '(600 2400))
      (dolist (joint '(t nil))
        (let ((proxy (build-proxy ops joint probes 20261207)))
          (format t "~%probes ~d of each kind, ~:[one graph for each word~;one merged graph~]: built in ~:d cells~%"
                  probes joint (proxy-cells proxy))
          (loop for (states . over) in (graph-reach proxy) for k from 0
                do (format t "   part ~d: ~d states; pairs of states further apart than 1, 2, 3 steps: ~{~,1f%~^ ~}~%"
                           k states (mapcar (lambda (x) (* 100 x)) over)))
          (dolist (depth '(4 5))
            (let ((tasks (make-tasks ops depth count (sb-ext:seed-random-state (+ 77 depth))))
                  (checked 0) (plain 0) (one 0) (one-lost 0) (multi 0) (multi-lost 0) (rounds 0)
                  (plain-classes 0) (multi-classes 0))
              (loop for (xcol . target) in tasks
                    do (multiple-value-bind (found cells stored) (run-arm ops xcol target depth :plain nil)
                         (declare (ignore found))
                         (incf plain cells) (incf plain-classes stored)
                         (incf checked (let ((*check-layers* t))
                                         (nth-value 1 (run-arm ops xcol target depth :plain nil))))
                         (multiple-value-bind (f c) (run-arm ops xcol target depth :one-step proxy)
                           (incf one c) (unless f (incf one-lost) (incf one cells)))
                         (multiple-value-bind (f c s) (run-arm ops xcol target depth :multi-step proxy)
                           (incf multi c) (incf multi-classes s)
                           (unless f (incf multi-lost) (incf multi cells)))
                         ;; the depth not given: bound 2, 3, ..., and the plain search if none finds it
                         (let ((hit nil))
                           (loop for bound from 2 to depth until hit
                                 do (multiple-value-bind (f c) (run-arm ops xcol target bound :multi-step proxy)
                                      (incf rounds c) (setf hit f)))
                           (unless hit (incf rounds cells)))))
              (format t "   depth ~d: plain with every layer compared ~:d cells, and against it the rounds give ~,2fx~%"
                      depth checked (/ checked (float rounds)))
              (format t "   depth ~d: plain ~:d cells; one step ~,2fx (~d lost); every layer, depth given ~,2fx (~d lost), classes ~,2fx; every layer, in rounds ~,2fx~%"
                      depth plain (/ plain (float one)) one-lost (/ plain (float multi)) multi-lost
                      (/ plain-classes (float multi-classes)) (/ plain (float rounds))))))))))

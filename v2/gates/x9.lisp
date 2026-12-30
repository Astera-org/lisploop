;;; Gate X9 (docs/plan_v2c.md section 11.1, line 1448; docs/research/cross-space.md §§M1-M3):
;;;
;;;   sbcl --noinform --dynamic-space-size 4000 --script gates/x9.lisp
;;;
;;; Gate X9 requires:
;;;   1. Selective specs solved without a hand-written aligner (ORDER-FIBER in synth.lisp);
;;;   2. An analogy (homomorphism) between two operator tables found as a VM term
;;;      (standalone DISCOVER-OPERATOR-ANALOGIES probe below, using REINDEX + 1-row early exit;
;;;       retired from runtime reorient.lisp — see v2/notes/retired-mechanisms.md);
;;;   3. Store-native 1-WL colour refinement + capped individualization/backtracking
;;;      (WL-REFINE and FIND-SPACE-MAP in store.lisp, honoring Risk 11's backtrack cap).

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(cl-user::v2-load-gate-file cl-user::*gates-directory* "ladder" '("stage0-laws" "prelude"))
(in-package #:lisploop2)

;;; --- Clause 1: Selective specs without a hand-written aligner ---

(defun make-selective-specs (seed)
  (let ((rs (sb-ext:seed-random-state seed)))
    (flet ((rand-seq (min-l max-l)
             (loop repeat (+ min-l (random (1+ (- max-l min-l)) rs))
                   collect (- (random 19 rs) 9))))
      (let ((train-in (append '(() (0) (3 -2 0 5 -1 4) (-4 -4 2 2 2 -1 7) (1 3 2 5 4 6))
                              (loop repeat 11 collect (rand-seq 2 8))))
            (held-in (loop repeat 200 collect (rand-seq 0 10))))
        (flet ((spec (name fn)
                 (list :name name
                       :train (loop for xs in train-in collect (list (list xs) (funcall fn xs)))
                       :held (loop for xs in held-in
                                   collect (cons (list (coerce xs 'simple-vector))
                                                 (coerce (funcall fn xs) 'simple-vector))))))
          (list
           (spec 'sel-positives (lambda (xs) (remove-if-not #'plusp xs)))
           (spec 'sel-negatives (lambda (xs) (remove-if-not #'minusp xs)))
           (spec 'sel-nonzero (lambda (xs) (remove 0 xs)))
           (spec 'sel-evens (lambda (xs) (remove-if-not #'evenp xs)))
           (spec 'sel-gt-first (lambda (xs) (if (null xs) '() (remove-if-not (lambda (v) (> v (first xs))) xs))))
           (spec 'sel-gt-len
                 (lambda (xs)
                   (let ((n (length xs)))
                     (remove-if-not (lambda (v) (> v n)) xs))))
           (spec 'sel-even-idx
                 (lambda (xs)
                   (loop for x in xs for i from 0 when (evenp i) collect x)))
           (spec 'sel-tail-ties
                 (lambda (xs) (if (null xs) '() (rest xs))))))))))

;;; --- Clause 2 standalone probe: Operator-table analogies as VM terms ---
;;; Moved here from v2/reorient.lisp (see v2/notes/retired-mechanisms.md): its live runtime
;;; consumer (clique-route homomorphism pre-filtering) was subsumed by observational bank
;;; equivalence, O(1) qsolver inversion, dual charts, X6 rewrite laws, and law projection watchers.

(defun analogy-probe-maps (op1-inst a-col b-col ledger)
  (let* ((raw-n (length a-col)) (sp (make-space raw-n :name :analogy-exp))
         (raw-c (run-experiment op1-inst sp (list (cons 'a a-col) (cons 'b b-col))
                                :ledger ledger :charge-tag :analogy))
         (keep (coerce (loop for i below raw-n
                             unless (some #'status-p (list (svref a-col i) (svref b-col i) (svref raw-c i)))
                               collect i)
                       'simple-vector))
         (n (length keep)))
    (unless (plusp n) (return-from analogy-probe-maps nil))
    (let ((all (concatenate 'simple-vector (reindex keep a-col) (reindex keep b-col) (reindex keep raw-c))))
      (charge ledger :analogy (* 3 n))
      (multiple-value-bind (groups nbase) (group-rows (list all) (* 3 n))
        (values (make-space nbase :name :analogy-base)
                (reindex (group-first-rows groups nbase) all)
                (subseq groups 0 n) (subseq groups n (* 2 n)) (subseq groups (* 2 n) (* 3 n)) n)))))

(defun verify-homomorphism-fresh-p (f-term op1-inst op2-inst fresh-a fresh-b ledger)
  (let* ((sp (make-space (length fresh-a) :name :analogy-fresh))
         (ab (run-experiment op1-inst sp (list (cons 'a fresh-a) (cons 'b fresh-b)) :ledger ledger :charge-tag :analogy))
         (fa (run-experiment f-term sp (list (cons 'x fresh-a)) :ledger ledger :charge-tag :analogy))
         (fb (run-experiment f-term sp (list (cons 'x fresh-b)) :ledger ledger :charge-tag :analogy))
         (fab (run-experiment f-term sp (list (cons 'x ab)) :ledger ledger :charge-tag :analogy))
         (rhs (run-experiment op2-inst sp (list (cons 'a fa) (cons 'b fb)) :ledger ledger :charge-tag :analogy)))
    (loop for z across ab for fz across fab for r across rhs
          always (or (status-p z) (and (not (status-p fz)) (not (status-p r)) (cell= fz r))))))

(defun check-analogy-pair (ftm xvar op1 op1-inst domain-type codomain-type pair fa fb fz fresh-cols ledger)
  (let ((o2 (car pair)) (o2-inst (cdr pair)) (n (length fa)))
    (when (and (eq ftm xvar) (equal domain-type codomain-type) (eq op1 o2))
      (return-from check-analogy-pair nil))
    (let ((rhs (run-experiment o2-inst (make-space n :name :analogy-chk)
                               (list (cons 'a fa) (cons 'b fb))
                               :ledger ledger :charge-tag :analogy :persist nil)))
      (when (and (values-only-p rhs) (col= fz rhs)
                 (or (null fresh-cols)
                     (verify-homomorphism-fresh-p ftm op1-inst o2-inst
                                                  (car fresh-cols) (cdr fresh-cols) ledger)))
        (list :term ftm :sexp (term->sexp ftm) :op1 op1 :op2 o2 :verified-p t :rows-checked n)))))

(defun discover-operator-analogies (op1 ops2 domain-type codomain-type pair-cols
                                    &key (grammar '(+ - * < = if length at fold tabulate))
                                      (constants '(0 1 2)) (max-size 4)
                                      fresh-cols (ledger (make-ledger)) (budget 500000))
  (let ((op1-inst (find-op op1 (list domain-type domain-type) nil)))
    (unless op1-inst (return-from discover-operator-analogies nil))
    (multiple-value-bind (base-space base-col map-a map-b map-c n)
        (analogy-probe-maps op1-inst (car pair-cols) (cdr pair-cols) ledger)
      (unless (and base-space (plusp n)) (return-from discover-operator-analogies nil))
      (let* ((xvar (var 'x domain-type))
             (fbank (make-bank base-space (append grammar *library*)
                               :types (remove-duplicates (list domain-type codomain-type :int :bool) :test #'equal)))
             (op2-insts (loop for o2 in ops2 for inst = (find-op o2 (list codomain-type codomain-type) nil)
                              when inst collect (cons o2 inst)))
             (found '()))
        (add-leaf fbank xvar base-col)
        (dolist (c constants) (add-constant fbank c :int))
        (enumerate fbank max-size ledger budget)
        (loop for fc across (bank-all fbank) for fcol = (cls-col fc) and ftm = (cls-term fc)
              when (equal (cls-type fc) codomain-type) when (notany #'status-p fcol)
              when (position (svref fcol 0) fcol :test-not #'cell=)
                do (let ((fa (reindex map-a fcol)) (fb (reindex map-b fcol)) (fz (reindex map-c fcol)))
                     (charge ledger :analogy (* 3 n))
                     (dolist (pair op2-insts)
                       (let ((hit (check-analogy-pair ftm xvar op1 op1-inst domain-type codomain-type
                                                      pair fa fb fz fresh-cols ledger)))
                         (if hit (push hit found))))))
        (nreverse found)))))

;;; --- Run Clauses 1, 2, and 3 ---

(let ((t-start (get-internal-real-time))
      (c1-sound 0) (c1-imp 0) (c1-cells 0)
      (c2-int-ok nil) (c2-seq-ok nil) (c2-false 0) (c2-cells 0)
      (c3-ok t) (c3-cells 0))

  (format t "=== Clause 1: Selective Specs Without a Hand-Written Aligner (8 specs, 200 held-out rows) ===~%")
  (let ((*library* '())
        (*solvers* (integer-solvers))
        (specs (make-selective-specs 20261210)))
    (clear-reflection)
    (dolist (sp specs)
      (let* ((task (read-task (getf sp :name) '((xs (:seq :int))) '(:seq :int) (getf sp :train)))
             (out (solve-task task :budget 10000000))
             (prog (outcome-program out))
             (held (getf sp :held))
             (score (and prog (count-if (lambda (r) (cell= (cdr r) (program-value prog task r))) held)))
             (v (verdict out score (length held))))
        (incf c1-cells (outcome-work out))
        (when (eq v :sound) (incf c1-sound))
        (when (eq v :impostor) (incf c1-imp))
        (format t "  ~18a ~10a ~10:d cells  ~@[~a~]~%"
                (string-downcase (symbol-name (getf sp :name)))
                (string-downcase (symbol-name v))
                (outcome-work out) prog))))

  (format t "~%=== Clause 2: Operator-Table Analogies as Synthesized VM Terms (1,000 fresh pairs) ===~%")
  (let ((*kernel* (fresh-kernel))
        (*library* '())
        (ledger (make-ledger)))
    (define-function 'imax '(a b) '(:int :int) '(if (< a b) b a))
    (define-function 'imin '(a b) '(:int :int) '(if (< a b) a b))
    (define-function 'cat '(a b) (list (seq-of :int) (seq-of :int))
      '(tabulate (+ (length a) (length b)) (lambda (i) (try (at a i) (at b (- i (length a)))))))
    (define-function 'ssum '(s) (list (seq-of :int)) '(fold 0 (lambda (a e) (+ a e)) s))
    (define-function 'smax '(s) (list (seq-of :int)) '(fold (at s 0) (lambda (a e) (if (< a e) e a)) s))
    (define-function 'smin '(s) (list (seq-of :int)) '(fold (at s 0) (lambda (a e) (if (< e a) e a)) s))
    (define-function 'sfirst '(s) (list (seq-of :int)) '(at s 0))
    (define-function 'slast '(s) (list (seq-of :int)) '(at s (- (length s) 1)))

    ;; 2a. Integer endomorphisms across (+ - * imax imin)
    (let* ((*library* '(imax imin))
           (grid (loop for a from -6 to 6 append (loop for b from -6 to 6 collect (cons a b))))
           (acol (map 'simple-vector #'car grid))
           (bcol (map 'simple-vector #'cdr grid))
           (rs (sb-ext:seed-random-state 4242))
           (fa (coerce (loop repeat 1000 collect (- (random 2001 rs) 1000)) 'simple-vector))
           (fb (coerce (loop repeat 1000 collect (- (random 2001 rs) 1000)) 'simple-vector))
           (all-int (loop for op1 in '(+ - * imax imin)
                          append (discover-operator-analogies
                                  op1 '(+ - * imax imin) :int :int (cons acol bcol)
                                  :grammar '(+ - *) :constants '(0 1) :max-size 4
                                  :fresh-cols nil :ledger ledger))))
      ;; Check every grid-discovered analogy on 1,000 fresh pairs in [-1000, 1000]^2
      (dolist (h all-int)
        (unless (verify-homomorphism-fresh-p (getf h :term)
                                             (find-op (getf h :op1) '(:int :int))
                                             (find-op (getf h :op2) '(:int :int))
                                             fa fb ledger)
          (incf c2-false)))
      (setf c2-int-ok
            (and (find-if (lambda (h) (and (eq 'imax (getf h :op1)) (eq 'imin (getf h :op2))
                                           (= -5 (values (run-term (getf h :term) '((x . 5)))))))
                          all-int)
                 (find-if (lambda (h) (and (eq '+ (getf h :op1)) (eq '+ (getf h :op2))
                                           (= 10 (values (run-term (getf h :term) '((x . 5)))))))
                          all-int)
                 (find-if (lambda (h) (and (eq '* (getf h :op1)) (eq '* (getf h :op2))
                                           (= 25 (values (run-term (getf h :term) '((x . 5)))))))
                          all-int)))
      (format t "  integer analogies found: ~d (~d false on 1,000 fresh rows in -1000..1000)~%"
              (length all-int) c2-false)
      (dolist (h (subseq all-int 0 (min 8 (length all-int))))
        (format t "    ~22s : ~a -> ~a~%" (getf h :sexp) (getf h :op1) (getf h :op2))))

    ;; 2b. Cross-type sequence -> integer homomorphisms from CAT to (+ imax imin)
    (let* ((*library* '(imax imin cat ssum smax smin sfirst slast))
           (rs (sb-ext:seed-random-state 11))
           (rseq (lambda (mx span)
                   (coerce (loop repeat (+ 1 (random mx rs)) collect (- (random (1+ (* 2 span)) rs) span))
                           'simple-vector)))
           (xs (coerce (loop repeat 64 collect (funcall rseq 6 9)) 'simple-vector))
           (ys (coerce (loop repeat 64 collect (funcall rseq 6 9)) 'simple-vector))
           (fxs (coerce (loop repeat 1000 collect (funcall rseq 12 1000)) 'simple-vector))
           (fys (coerce (loop repeat 1000 collect (funcall rseq 12 1000)) 'simple-vector))
           (seq-hits (discover-operator-analogies
                      'cat '(+ imax imin) (seq-of :int) :int (cons xs ys)
                      :grammar '(length) :constants '() :max-size 2
                      :fresh-cols (cons fxs fys) :ledger ledger)))
      (setf c2-seq-ok
            (and (= 4 (length seq-hits))
                 (find-if (lambda (h) (and (equal '(length x) (getf h :sexp)) (eq '+ (getf h :op2)))) seq-hits)
                 (find-if (lambda (h) (and (equal '(ssum x) (getf h :sexp)) (eq '+ (getf h :op2)))) seq-hits)
                 (find-if (lambda (h) (and (equal '(smax x) (getf h :sexp)) (eq 'imax (getf h :op2)))) seq-hits)
                 (find-if (lambda (h) (and (equal '(smin x) (getf h :sexp)) (eq 'imin (getf h :op2)))) seq-hits)))
      (format t "  sequence->int analogies found: ~d (~{~a~^, ~})~%"
              (length seq-hits)
              (mapcar (lambda (h) (format nil "~s: ~a->~a" (getf h :sexp) (getf h :op1) (getf h :op2)))
                      seq-hits)))
    (setf c2-cells (ledger-total ledger)))

  (format t "~%=== Clause 3: Store-Native 1-WL & Capped Orbit Backtracking (WL-REFINE / FIND-SPACE-MAP) ===~%")
  (let ((ledger (make-ledger))
        (rs (sb-ext:seed-random-state 20261214)))
    (flet ((cycle-space (lens)
             (let ((src '()) (dst '()) (base 0))
               (dolist (l lens)
                 (dotimes (i l)
                   (push (+ base i) src)
                   (push (+ base (mod (1+ i) l)) dst))
                 (incf base l))
               (values (make-space base :name :nodes)
                       (coerce (nreverse src) 'simple-vector)
                       (coerce (nreverse dst) 'simple-vector))))
           (perm-copy (n src dst)
             (let ((p (make-array n)) (ep (make-array (length src)))
                   (hs (make-array (length src))) (hd (make-array (length src))))
               (dotimes (i n) (setf (svref p i) i))
               (dotimes (e (length src)) (setf (svref ep e) e))
               (loop for i from (1- n) downto 1 do (rotatef (svref p i) (svref p (random (1+ i) rs))))
               (loop for i from (1- (length src)) downto 1 do (rotatef (svref ep i) (svref ep (random (1+ i) rs))))
               (dotimes (e (length src))
                 (setf (svref hs (svref ep e)) (svref p (svref src e))
                       (svref hd (svref ep e)) (svref p (svref dst e))))
               (values (make-space n :name :h-nodes)
                       (list (cons hs hd) (cons hd hs))))))
      (multiple-value-bind (g1 s1 d1) (cycle-space '(6 6 6 6))
        (multiple-value-bind (h1 h1-rels) (perm-copy 24 s1 d1)
          (let ((r1 (find-space-map g1 h1 '() '() (list (cons s1 d1) (cons d1 s1)) h1-rels :ledger ledger)))
            (format t "  isomorphic 4xC6 (n=24): status=~a indiv=~d backtracks=~d~%"
                    (getf r1 :status) (getf r1 :individualizations) (getf r1 :backtracks))
            (unless (eq :isomorphic (getf r1 :status)) (setf c3-ok nil)))))
      (multiple-value-bind (g1 s1 d1) (cycle-space '(6 6 6 6 6))
        (multiple-value-bind (g2 s2 d2) (cycle-space '(6 6 6 6 3 3))
          (declare (ignore g2))
          (multiple-value-bind (h2 h2-rels) (perm-copy 30 s2 d2)
            (let ((rp (find-space-map g1 h2 '() '() (list (cons s1 d1) (cons d1 s1)) h2-rels
                                      :max-backtracks 256 :ledger ledger))
                  (r2 (find-space-map g1 h2 '() '() (list (cons s1 d1) (cons d1 s1)) h2-rels
                                      :orbit-prune nil :max-backtracks 256 :ledger ledger)))
              (format t "  adversarial 5xC6 vs 4xC6+2xC3 (n=30): orbit-pruned=~a (~d backtracks), unpruned-cap=~a (~d backtracks)~%"
                      (getf rp :status) (getf rp :backtracks) (getf r2 :status) (getf r2 :backtracks))
              (unless (and (eq :not-isomorphic (getf rp :status))
                           (<= (getf rp :backtracks) 20)
                           (eq :cutoff (getf r2 :status)))
                (setf c3-ok nil))))))
      (setf c3-cells (ledger-total ledger))))

  (format t "~%GATE X9~%")
  (format t "  selective specs without hand-written aligner: ~d of 8 sound, ~d impostors (~:d cells)~%"
          c1-sound c1-imp c1-cells)
  (format t "  operator-table analogies as VM terms: int=~a, seq->int=~a, ~d false on fresh rows (~:d cells)~%"
          (if c2-int-ok "yes" "NO") (if c2-seq-ok "yes" "NO") c2-false c2-cells)
  (format t "  store 1-WL + capped orbit map search: ~a (~:d cells); elapsed ~,2f s~%"
          (if c3-ok "yes" "NO") c3-cells (seconds-since t-start))
  (let ((passed (and (= c1-sound 8) (zerop c1-imp) c2-int-ok c2-seq-ok (zerop c2-false) c3-ok
                     (zerop (kernel-offers-refused *kernel*)))))
    (format t "  ~:[FAILED~;passed~]~%" passed)
    (finish-output)
    (sb-ext:exit :code (if passed 0 1))))

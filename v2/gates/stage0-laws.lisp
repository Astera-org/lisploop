(in-package #:lisploop2)

;;; External Stage-0 collision law-book harness for Gate X1 and algebra unit tests (§6.1, §9 Stage 2).

(defstruct (law-book (:constructor %make-law-book))
  bank grade
  (laws (make-array 64 :adjustable t :fill-pointer 0))
  (rules '())
  (loose '())
  table
  (collisions 0) (instances 0))

(defun instance-of-law-p (law a b)
  (flet ((matches (x y)
           (let* ((b1 (match-pattern (law-lhs law) x nil))
                  (all (match-pattern (law-rhs law) y b1)))
             (and (not (eq all :fail)) (safe-law-instance-p law all)))))
    (or (matches a b) (matches b a))))

(defun follows-p (lhs rhs book)
  (let* ((rules (law-book-rules book))
         (a (normalize-by-rules lhs rules)) (b (normalize-by-rules rhs rules)))
    (values (or (eq a b)
                (and (some (lambda (law) (instance-of-law-p law a b)) (law-book-loose book)) t))
            a b)))

(defun keep-collision (book a b)
  (let ((law (if (term< a b) (make-law b a) (make-law a b))))
    (vector-push-extend law (law-book-laws book))
    (when (and (or (eq (law-book-grade book) :certified)
                   (eq (space-name (bank-space (law-book-bank book))) :exhaustive))
               (small-finite-equation-p a b)
               (eq :certified (certify-law law)))
      (let ((rules (law-rules law)))
        (if rules
            (setf (law-book-rules book) (append (law-book-rules book) rules))
            (push law (law-book-loose book)))))))

(defun collect-laws (bank &key (grade :observed) every)
  (let ((book (%make-law-book :bank bank :grade grade
                              :table (and every (make-hash-table :test 'eq)))))
    (setf (bank-on-collision bank)
          (lambda (class op args)
            (incf (law-book-collisions book))
            (let* ((new (app-op op (mapcar #'cls-term args)))
                   (rep (cls-term class))
                   (later (if (term< rep new) new rep))
                   (earlier (if (eq later new) rep new)))
              (when every (setf (gethash new (law-book-table book)) rep))
              (multiple-value-bind (follows a b) (follows-p later earlier book)
                (if follows
                    (incf (law-book-instances book))
                    (keep-collision book a b))))
            nil))
    book))

(defun normal-form (term table)
  (if (eq :app (term-kind term))
      (let ((rebuilt (app-op-retyped (term-head term)
                                     (mapcar (lambda (a) (normal-form a table)) (term-args term)))))
        (or (gethash rebuilt table) rebuilt))
      term))

(defun derivable-p (lhs rhs rules &key space leaves)
  "True when the kept laws rewrite LHS and RHS to one term."
  (eq (normalize-by-rules lhs rules :space space :leaves leaves)
      (normalize-by-rules rhs rules :space space :leaves leaves)))

;;; --- Stage-0 experiment-backed law & solver verification drivers (Gates X1/X2; §6.1, §9 Stage 2) ---

(defun fuzz-equal (a b &key (count 300) like (seed 20261126) (fuel 200000) ledger)
  "Compare A and B on an interventional experiment space of COUNT rows, logging trials to :TRIALS."
  (let ((variables (equation-variables a b)) (compared 0))
    (unless (equation-context-p a b variables) (return-from fuzz-equal :undecided))
    (multiple-value-bind (sp leaves rows)
        (design-experiment-space variables count :like like :seed seed)
      (let ((xa (run-experiment a sp leaves :fuel fuel :ledger ledger))
            (xb (run-experiment b sp leaves :fuel fuel :ledger ledger)))
        (loop for env in rows for u across xa for v across xb
              unless (or (fuel-out-p u) (fuel-out-p v)) do
                (incf compared)
                (unless (cell= u v) (return-from fuzz-equal (values :refuted env))))
        (if (plusp compared) :tested :undecided)))))

(defun test-law (law &key (count 1000) (seed 20261126) ledger)
  "Test LAW via interventional RUN-EXPERIMENT trials and attach a :TESTED certificate on survival."
  (multiple-value-bind (verdict env)
      (fuzz-equal (law-lhs law) (law-rhs law) :count count :seed seed :ledger ledger)
    (cond ((eq verdict :tested)
           (setf (law-grade law) :tested
                 (law-certificate law) (apply #'attest :tested :experiment (law-statement law))))
          ((eq verdict :undecided))
          (t (setf (law-grade law) :refuted (law-certificate law) nil)))
    (values verdict env)))

(defun verify-solver-trial-row (solver tm u r env c fuel)
  (when (fuel-out-p c) (return-from verify-solver-trial-row :cut))
  (when (status-p c) (return-from verify-solver-trial-row :skip))
  (let* ((kn (acons r c (remove u env :key #'car)))
         (gv (run-term (solver-guard solver) kn :fuel fuel)))
    (when (fuel-out-p gv) (return-from verify-solver-trial-row :cut))
    (unless (eq gv t) (return-from verify-solver-trial-row :skip))
    (let* ((ans (run-term (solver-answer solver) kn :fuel fuel))
           (rep (unless (fuel-out-p ans) (run-term tm (acons u ans kn) :fuel fuel)))
           (uv (and (solver-unique-guard solver) (run-term (solver-unique-guard solver) kn :fuel fuel))))
      (cond ((or (fuel-out-p ans) (fuel-out-p rep) (fuel-out-p uv)) :cut)
            ((or (status-p ans) (not (cell= c rep))) (cons :not-a-solution (eq uv t)))
            ((and (eq uv t) (not (cell= ans (cdr (assoc u env))))) (cons :not-unique t))
            (t (cons :ok (eq uv t)))))))

(defun finalize-tested-solver (solver gcnt cut cex)
  (cond (cex (setf (solver-grade solver) :refuted (solver-certificate solver) nil))
        ((current-solver-evidence-p solver))
        ((and (plusp gcnt) (zerop cut))
         (setf (solver-grade solver) :tested
               (solver-certificate solver) (apply #'attest :tested :experiment (solver-statement solver))))
        ((solver-certificate solver) (setf (solver-grade solver) nil (solver-certificate solver) nil))))

(defun test-solver (solver &key (count 2000) (seed 20261126) (fuel 1000000) ledger)
  "Test SOLVER via interventional RUN-EXPERIMENT trials on :TRIALS, grading :TESTED on survival."
  (unless (solver-context-p solver)
    (setf (solver-certificate solver) nil (solver-grade solver) nil)
    (return-from test-solver (list :undecided t :rows-guarded 0 :rows-unique 0)))
  (let* ((tm (solver-term solver)) (u (term-head (solver-unknown solver)))
         (r (term-head (solver-result solver)))
         (sol t) (uniq t) (gcnt 0) (ucnt 0) (cut 0) (cex nil))
    (multiple-value-bind (sp leaves rows) (design-experiment-space (term-variables tm) count :seed seed)
      (loop for env in rows for c across (run-experiment tm sp leaves :fuel fuel :ledger ledger)
            for res = (verify-solver-trial-row solver tm u r env c fuel) do
              (if (eq res :cut) (incf cut))
              (when (consp res)
                (incf gcnt) (if (cdr res) (incf ucnt))
                (if (eq (car res) :not-a-solution) (setf sol nil cex (or cex (list :not-a-solution env))))
                (if (eq (car res) :not-unique) (setf uniq nil cex (or cex (list :not-unique env)))))))
    (finalize-tested-solver solver gcnt cut cex)
    (list :solution sol :unique uniq :rows-guarded gcnt :rows-unique ucnt
          :undecided (plusp cut) :counterexample cex)))

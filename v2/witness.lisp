(in-package #:lisploop2)

;;; Counterexample-guided refinement of a quotient on the GIVEN rows.
;;; Two programs that agree on W but differ elsewhere can share a class
;;; until the missing row matters. The representative that matches the
;;; target on W must pass all rows. On a refutation, rebuild from the
;;; original grammar, so even discarded members of every class can return.
;;; No failure here licenses exclusion from the full search.

(defstruct witness-result
  program dense (rows nil) (starts 1) (candidates 0) (classes 0) (collisions 0) (status :cutoff) (work 0))

(defun witness-mismatch (program leaves target ledger)
  (dotimes (r (length target))
    (let ((env (loop for (v . col) in leaves collect (cons (term-head v) (svref col r)))))
      (multiple-value-bind (value work) (run-term program env)
        (charge ledger :verify (1+ work))
        (unless (cell= value (svref target r)) (return r))))))

(defun witness-levels (p names rows result ledger max-size)
  (let* ((leaves (problem-leaves p)) (type (problem-type p))
         (bank (make-bank (make-space (length rows) :name :witnesses) names :types (list type)))
         (target (reindex rows (problem-target p))))
    (charge ledger :witness (* (1+ (length leaves)) (length rows)))
    (dolist (leaf leaves)
      (add-leaf bank (car leaf) (reindex rows (cdr leaf))))
    (let ((hit (find-column bank target type max-size ledger (remaining-work ledger most-positive-fixnum))))
      (incf (witness-result-candidates result) (bank-candidates bank))
      (incf (witness-result-collisions result) (bank-collisions bank))
      (incf (witness-result-classes result) (bank-size bank))
      (values (and hit (cls-term hit)) (if (bank-cursor bank) :cutoff :miss)))))

(defun witness-search (p names ledger budget &key (max-size *max-size*) dense)
  "Search one grammar over a refining subset, or over all rows for the
paired DENSE control. Return a proposal and the exact sequence of splits."
  (let* ((n (problem-n p)) (target (problem-target p)) (start (ledger-total ledger))
         (result (make-witness-result :dense dense))
         (rows (if dense (iota-vector n) (vector 0))))
    (assert (and (plusp n) target (values-only-p target)
                 (every (lambda (lf) (eq :var (term-kind (car lf)))) (problem-leaves p))))
    (with-work-limit (ledger budget nil)
      (loop
        (setf (witness-result-rows result) (coerce rows 'list))
        (multiple-value-bind (term reason) (witness-levels p names rows result ledger max-size)
          (unless term (setf (witness-result-status result) reason) (return))
          (let ((fail (witness-mismatch term (problem-leaves p) target ledger)))
            (cond ((null fail)
                   (setf (witness-result-program result) term (witness-result-status result) :fit)
                   (return))
                  ;; A per-cell vs whole-term fuel difference can arise
                  ;; even on a row present in both interpretations.
                  ((find fail rows) (setf (witness-result-status result) :unverified) (return))
                  (t (setf rows (concatenate 'simple-vector rows (vector fail)))))))))
    (setf (witness-result-work result) (- (ledger-total ledger) start))
    result))

(defun witness-place (result n)
  ;; Count every possible choice for the first row when data-dependent.
  ;; Encode the order of each subsequent row,
  ;; including a stop bit, plus the candidate's enumeration index. A
  ;; small quotient by itself does not justify a low evidence threshold.
  (let ((splits (if (witness-result-dense result) 0 (1- (length (witness-result-rows result))))))
    (* 2 (witness-result-starts result) (expt (* 2 n) splits) (max 1 (witness-result-candidates result)))))

(defun witness-entry-p (e types)
  ;; Function arguments come from supplied leaves. No enumeration of
  ;; new lambdas and no extensional equation on a finite sample.
  (or (null e)
      (and (not (eq :replay (entry-origin e))) (not (fn-type-p (entry-returns e)))
           (loop for (nil type) in (entry-params e)
                 always (or (not (fn-type-p type)) (member type types :test #'equal))))))

(defun witness-operators (p)
  (let ((types (loop for (term . nil) in (problem-leaves p) collect (term-type term))))
    (append (loop for name in *library* for e = (gethash name (kernel-library-entries *kernel*))
                  when (and (witness-entry-p e types) (not (omit-from-bank-p p (problem-root p) name)))
                    collect name)
            (set-difference *witness-basis* *library*))))

(defun witness-start-cost (p)
  (* (problem-n p) (+ (length *witness-ops*) (length *witness-basis*))))

(defun witness-size-limit ()
  (min *max-size* (or *local-witness-size* *max-size*)))

(defun witness-limit (budget)
  "A standalone call has its own outer allowance including preparation.
In competition the witness route gets a quarter of the remaining work."
  (if (and *scope-policy* (scope-policy-witness-only *scope-policy*)) budget (floor budget 4)))

(defun report-witness (result ops forest &optional event)
  ;; Keep just one report per bank, including partial progress at a
  ;; scheduler boundary. No reference to the graph escapes this search.
  (let ((data (list :status (witness-result-status result) :rows (witness-result-rows result)
                    :operators (length ops) :cells (witness-result-work result)
                    :candidates (witness-result-candidates result) :classes (witness-result-classes result)
                    :collisions (witness-result-collisions result)
                    :packing (forest-summary forest))))
    (if event
        (progn (setf (cdr event) (cdr data)) event)
        (progn (push data *witness-events*) data))))

(defun offer-witness (p result)
  (let ((tm (witness-result-program result)))
    (when (and tm (eq :app (term-kind tm)))
      (offer p tm :alternatives (witness-place result (problem-n p))))))

(declaim (ftype function paced-witness-route continue-witness))

(defun witness-route (p)
  "A small bank in a learned subgrammar competes with ordinary search.
Its cap is a share of the remaining allowance. Only full-row fits can
be offered, and the root's usual evidence, rival and replay checks apply."
  (when (and *pace-witnesses* *use-packed-witnesses* *refine-witnesses*)
    (return-from witness-route (paced-witness-route p)))
  (make-route
   :name :witness :bound (constantly 2)
   :cost (lambda () (witness-start-cost p))
   :step
   (lambda (budget)
     (let* ((*library* *witness-ops*) (ops (witness-operators p)) (ledger (search-ledger *search*)))
       (multiple-value-bind (result forest)
           (if (and *use-packed-witnesses* *refine-witnesses*)
               (forest-search p ops ledger (witness-limit budget) :max-size (witness-size-limit))
               (witness-search p ops ledger (witness-limit budget) :max-size (witness-size-limit)
                               :dense (not *refine-witnesses*)))
         (incf (search-classes *search*) (witness-result-classes result))
         (report-witness result ops forest)
         (offer-witness p result)
         (continue-witness p ops ledger result (witness-limit budget)))
       :exhausted))))

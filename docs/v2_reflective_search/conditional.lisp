;;; One set of operations, potentially active on several signatures.
(defvar cl-user::*load-panel-only* t)
(load (merge-pathnames "panels.lisp" *load-truename*))
(in-package #:lisploop2)

(defstruct cell-price tag tasks (memory (make-campaign)) names trials)

(defun task-context (case)
  (let ((task (validation-task case)))
    (cons (task-returns task) (mapcar #'term-type (task-params task)))))

(defun context-keys (panel method a salt)
  (let ((keys (mapcar #'task-context panel)))
    (case method
      (:flat (make-list (length keys)))
      (:permute (let ((v (coerce keys 'simple-vector)))
                  (loop for i in (agenda-permutation (length keys) (agenda-prng a salt))
                        collect (svref v i))))
      (t keys))))

(defun observed-contexts (panel keys)
  (loop for tag in (remove-duplicates keys :test #'equal :from-end t)
        collect (make-cell-price :tag tag
                                 :tasks (loop for case in panel for key in keys
                                              when (equal tag key) collect case))))

(defun context-price (region names ledger &key fresh (cap 1000000) (fee (length (cell-price-tag region))))
  ;; A fixed charge across every alternative for this signature.
  ;; No prices shared between contexts, panel orderings or allowances.
  (let* ((panel (cell-price-tasks region)) (n (length panel))
         (cache (cell-price-memory region))
         (*scope-policy* (make-scope-policy :witnesses names))
         (*validation-prices* (unless fresh
                                (list (campaign-column cache :witness names n ledger)
                                      (campaign-column cache :general nil n ledger))))
         (out (passive-trials panel names (- cap fee) ledger)))
    (charge ledger :profile (* n fee))
    (loop for (status . price) in out collect (cons status (+ price fee)))))

(defun combine-cells (all)
  (loop for part in all append part))

(defun cell-names (a regions)
  (dictionary-scope a (combine-cells (mapcar #'cell-price-names regions))))

(defun adverse-cell (new old)
  (some (lambda (x y) (< (trial-rank x) (trial-rank y))) new old))

(defun price-edit (a regions edit add method ledger)
  (let ((judgments nil) (update nil) (old nil) (new nil) (local (eq method :local)))
    (dolist (area regions)
      (let* ((names (cell-price-names area)) (before (cell-price-trials area))
             (next (if add (dictionary-scope a (append names edit)) (dictionary-minus names edit)))
             (same (equal names next))
             (after (if same before (context-price area next ledger)))
             (with (if add after before)) (without (if add before after))
             ;; For the shared decision, first remove all adverse cells.
             ;; In inactive cells both alternatives are identical.
             (enable (and (not same) (if local (utility-improves-p with without)
                                         (not (adverse-cell with without))))))
        (charge ledger :compare (+ (length names) (length next) (length before)))
        (push (list :same same :enable enable :with with :without without) judgments)
        (push (list area next after enable same) update)
        (push without old)
        (push (if enable with without) new)))
    (let ((keep (utility-improves-p (combine-cells new) (combine-cells old))) (changed nil))
      (loop for (area next prices enable same) in update
            when (and (not same) (if add (and keep enable) (not (and keep enable)))) do
              (setf (cell-price-names area) next (cell-price-trials area) prices changed t))
      (format t "~s~%" (list :edit edit :add add :keep keep :groups (nreverse judgments) :changed changed))
      (when (> (hash-table-count (kernel-terms *kernel*)) 250000) (compact-terms))
      (finish-output)
      changed)))

(defun condition-scopes (a regions groups method ledger plain)
  (dolist (area regions)
    (setf (cell-price-trials area) (context-price area nil ledger)))
  (dolist (group groups) (price-edit a regions group t method ledger))
  (loop for turn from 1 for changed = nil do
    (dolist (name (reverse (cell-names a regions)))
      (when (price-edit a regions name nil method ledger) (setf changed t)))
    (unless changed
      (let ((dropped nil))
        (loop for cell in regions for reference in plain for i from 0
              when (and (cell-price-names cell) (adverse-cell (cell-price-trials cell) reference))
                do (push i dropped)
                   (setf (cell-price-names cell) nil (cell-price-trials cell) (context-price cell nil ledger)))
        (if dropped (format t "~s~%" (list :reset dropped))
            (return turn))))))

(defun fresh-contexts (regions ledger &optional omit)
  (loop for cell in regions for names = (cell-price-names cell)
        collect (context-price cell (if omit (dictionary-minus names omit) names) ledger :fresh t)))

(defun check-scopes (a regions plain)
  ;; Primitives do not pay a lookup when the whole deployment is empty.
  (let* ((ledger (make-ledger)) (active (cell-names a regions))
         (full (fresh-contexts regions ledger)) (combined (combine-cells full))
         (accept (and active (utility-improves-p combined (combine-cells plain)))))
    (assert (equal full (mapcar #'cell-price-trials regions)))
    (when accept
      (dolist (nm active)
        (let ((other (fresh-contexts regions ledger nm)))
          (assert (utility-improves-p combined (combine-cells other)))
          (format t "~s~%" (list :omit nm :without other))
          (compact-terms) (finish-output))))
    (format t "~s~%" (list :active (and accept active) :scopes (mapcar #'cell-price-names regions)
                           :checked full :recheck (ledger-total ledger)))
    accept))

(defun run-conditional (shop mode method)
  (assert (member method '(:flat :typed :local :permute)))
  (let* ((a (workshop-state shop)) (ledger (make-ledger)) (test (make-ledger))
         (panel (replace-panel shop (intern (string-upcase mode) :keyword)))
         (keys (context-keys panel method a 7817)) (regions (observed-contexts panel keys))
         (cases (nthcdr 192 (extra-panel shop 384))) (start (get-internal-run-time)))
    (with-workshop-model (shop)
      ;; Rank nominations using the identical unpartitioned probe.
      (let* ((bid (start-campaign shop ledger))
             (plain (loop for cell in regions collect (context-price cell nil ledger :fee 0)))
             (groups (getf bid :groups)))
        (format t "~s~%" (list :seed (agenda-seed a) :arm method :panel (length panel) :bid bid
                               :before (ledger-total (agenda-ledger a)) :keys keys :plain plain))
        (let ((turns (condition-scopes a regions groups method ledger plain)))
          (format t "~s~%" (list :sweeps turns :fees (ledger-total ledger) :meters (ledger-counts ledger)
                                 :cpu-us (round (* 1000000 (- (get-internal-run-time) start))
                                                internal-time-units-per-second))))
        (finish-output)
        (let* ((accepted (check-scopes a regions plain))
               (tags (context-keys cases method a 28009)))
          (loop for case in cases for tag in tags for i from 0
                for found = (find tag regions :key #'cell-price-tag :test #'equal)
                for names = (and accepted found (cell-price-names found))
                for cell = (make-cell-price :tag (when accepted tag) :tasks (list case))
                for out = (car (context-price cell names test :cap 5000000 :fresh t))
                do (format t "~s~%" (list :id i :key tag :size (length names) :score out))
                   (when (zerop (mod i 8)) (compact-terms)))
          (format t "~s~%" (list :paid (ledger-total test) :meters (ledger-counts test))))))))

(credit-main #'run-conditional)

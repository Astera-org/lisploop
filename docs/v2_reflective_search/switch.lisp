;;; A policy on an entire grammar. Ex ante panel and controls in protocol.md.
(load (merge-pathnames "switch-base.lisp" *load-truename*))
(in-package #:lisploop2)

(defun price-choices (cases book names cap ledger)
  ;; Only the two measured alternatives below depend on a signature.
  ;; The incumbent never has to pay for a proposal it did not accept.
  (loop for c in cases for i from 0 for start = (ledger-total ledger)
        for bits = (state-bits c book ledger) for fee = (- (ledger-total ledger) start)
        for cold = (price-scope c nil cap 0 ledger)
        for old = (price-scope c nil cap fee ledger)
        for bid = (price-scope c names cap fee ledger)
        for cell = (list :id i :bits bits :fee fee :cold cold :old old :bid bid
                         :paid (- (ledger-total ledger) start))
        do (format t "~s~%" cell)
           (when (zerop (mod i 8)) (compact-terms) (finish-output))
        collect cell))

(defun bits-arguments (bits)
  (loop for k below (length *guard-feature-names*) collect (logbitp k bits)))

(defun fit-one-switch (rows bits book bill)
  (let (pos neg)
    (loop for row in rows for b in bits
          for x = (trial-rank (getf row :bid)) for y = (trial-rank (getf row :cold))
          do (charge bill :comparison)
             (cond ((< x y) (pushnew b neg)) ((> x y) (pushnew b pos))))
    (setf pos (set-difference pos neg))
    (let ((rule (cond
                  ((null pos) :off)
                  ((null neg) :on)
                  (t
                   (let* ((*vocabulary* book) (stub (make-entry :name 'propose))
                          (samples (loop for k in (append neg pos)
                                         collect (cons (bits-arguments k) (if (member k neg) 0 1)))))
                     (or (synthesize-guard-for-entry stub samples 1000000 bill) :off))))))
      (values pos neg rule))))

(defun run-rule (rule)
  (case rule
    (:on (constantly t)) (:off (constantly nil))
    (t (let ((fn (compile-entry-guard-sexp rule)))
         (lambda (bits)
           (let ((*fuel* 16) (*spent* 0))
             (let ((value (apply fn (bits-arguments bits))))
               (assert (and (typep value 'boolean) (<= *spent* 16)))
               value)))))))

(defun switch-policy (method pos neg rule)
  (ecase method
    (:exclude (let ((bad (make-hash-table)))
                (dolist (b neg) (setf (gethash b bad) t))
                (lambda (b) (not (gethash b bad)))))
    (:include (let ((ok (make-hash-table)))
                (dolist (b pos) (setf (gethash b ok) t))
                (lambda (b) (gethash b ok))))
    (:solve (run-rule rule))))

(defun switch-choice (rows keys fn)
  (loop for x in rows for b in keys collect (getf x (if (funcall fn b) :bid :old))))

(defun fit-switches (a train book)
  (loop for size in '(64 256) for panel = (subseq train 0 size)
        for prior = (loop for row in panel collect (getf row :cold)) append
    (loop for kind in '(:types :words :shuffle)
          for keys = (alternative-keys kind a panel 35726) for bill = (make-ledger) append
      (multiple-value-bind (pos neg rule) (fit-one-switch panel keys book bill)
        (format t "~s~%" (list :size size :signature kind :keys keys :pos pos :neg neg
                               :rule rule :meta (ledger-total bill)))
        (loop for method in '(:exclude :include :solve)
              for fn = (switch-policy method pos neg rule)
              for trial = (switch-choice panel keys fn)
              for accept = (and (some fn keys) (utility-improves-p trial prior)) collect
                (list size kind method fn accept))))))

(defun test-switches (a policies rows)
  (loop for (size kind method fn accepted) in policies
        for bits = (alternative-keys kind a rows 48752)
        for decisions = (mapcar fn bits)
        do (format t "~s~%" (list :evaluation size :signature kind :method method :ok accepted
                                  :bits bits :flags decisions))))

(defun evaluate-bank-switch (shop ignore method)
  (declare (ignore ignore))
  (assert (eq method :wide))
  (let* ((a (workshop-state shop)) (panel (replace-panel shop :both))
         (cases (nthcdr 192 (extra-panel shop 384)))
         (names (dictionary-scope a (view-candidates :witness (reverse (agenda-pending a)))))
         (word-seed (random #x100000000 (agenda-prng a (+ 30000 (agenda-steps a)))))
         (book (build-vocabulary names :seed word-seed))
         (bill (make-ledger)) (test (make-ledger)))
    (format t "~s~%" (list :seed (agenda-seed a) :proposal names :word-seed word-seed
                           :start (ledger-total (agenda-ledger a)) :words (word-dictionary book)
                           :build (vocabulary-cells book)))
    (let* ((train (price-choices panel book names 1000000 bill))
           (judges (fit-switches a train book)))
      (format t "~s~%" (list :training (ledger-total bill) :meters (ledger-counts bill)))
      (finish-output)
      (test-switches a judges (price-choices cases book names 5000000 test))
      (format t "~s~%" (list :test (ledger-total test) :meters (ledger-counts test))))))

(credit-main #'evaluate-bank-switch)

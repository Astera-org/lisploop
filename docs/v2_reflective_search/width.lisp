;;; Interrogate the actual checkpoint, including costly failed proposals.
;;; Only X5 training cases enter this computation.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-data.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)


(defun survey (label kind instances ledger)
  (let* ((scope (scope-names)) (count (length scope))
         (before (corpus-bits instances scope))
         (tax (- (corpus-bits instances (cons (gensym) scope)) before))
         (offers (abstract-instances instances ledger))
         (best (first offers)))
    (x5-row t label kind (length instances) count (index-width count) before tax
            (length offers) (count-if #'plusp offers :key #'abstraction-gain)
            (abstraction-gain best) (+ tax (abstraction-gain best))
            (ledger-total ledger))))

(defun inspect-width (key file)
  (let* ((*kernel* (fresh-kernel)) (*library* nil)
         (a (first (read-forms file)))
         (catalog (x5-cases "x5/catalog.sexp" 0))
         (cases (append catalog (x5-cases "x5/stream.sexp" (length catalog))))
         (shop (make-workshop :state a :cases (coerce cases 'vector))))
    (dolist (form (agenda-entries a)) (define-entry (form-entry form)))
    (let* ((ids (sort (mapcar #'car (agenda-solutions a)) #'<)))
      (dolist (kind '(catalog prefix))
        (let* ((keys (if (eq kind 'catalog) (remove-if-not (lambda (i) (< i (length catalog))) ids)
                         (subseq ids 0 80)))
               (instances (archive-instances shop keys))
               (*library* (archive-scope a instances)))
          (survey key kind instances (make-ledger)))))))

(x5-row t 'key 'selection 'cases 'scope 'width 'original 'extra 'candidates 'positive 'best 'conditional 'cost)
(loop for (id file) on (rest sb-ext:*posix-argv*) by #'cddr do
  (inspect-width id file)
  (sb-ext:gc :full t))
(let* ((*kernel* (fresh-kernel)) (*library* nil) (*solvers* nil) (*record* nil) (ledger (make-ledger)))
  (survey "x6" 'initial (x6-instances ledger) ledger))

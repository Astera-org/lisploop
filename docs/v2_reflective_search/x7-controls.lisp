;;; Reopen one immutable X7 fold. Vary just the placement of the new ground definitions.
;;; Run with load-only suite=... fold=... folder=/.../x7-work-.../ mode=... out=...
(load "gates/x7.lisp")
(in-package #:lisploop2)

(defun placement-policy (mode entries)
  (let* ((new (mapcar #'entry-name (remove-if-not #'ground-entry-p entries)))
         (base (remove-if (lambda (name) (member name new)) *library*)))
    (ecase mode
      (:unrestricted nil)
      (:higher (make-scope-policy :general base))
      (:witnesses (make-scope-policy :general base :witnesses new))
      (:factored (make-scope-policy :general *library* :factored new))
      (:both (make-scope-policy :general *library* :factored new :witnesses new)))))

(defun placement-experiment ()
  (let* ((suite (x7-opt "suite")) (folder (x7-opt "folder"))
         (spec (x7-suite-spec suite nil 1)) (fold (x7-int-opt "fold" 0))
         (forms (getf spec :forms))
         (*library* (x7-load-library-names (getf spec :lib-mode)))
         (*solvers* (integer-solvers))
         (mode (intern (string-upcase (x7-opt "mode")) :keyword))
         (prefix (format nil "~a~a-" folder suite))
         (idxs (first (read-forms (format nil "~af~d-idxs.sexp" prefix fold)))))
    (multiple-value-bind (learn memo entries)
        (x7-load-snapshot (format nil "~afull-f~d.snap.sexp" prefix fold))
      (let ((*scope-policy* (placement-policy mode entries)) (*print-pretty* nil)
            (ledger (make-ledger)))
        (x7-call-with-arm
         :full
         (lambda ()
           (x7-seed-memo-from-train memo forms ledger)
           (with-open-file (out (x7-opt "out") :direction :output :if-exists :supersede)
             (format out "~s~%" (list :learn learn :memo (ledger-total ledger) :mode mode))
             (dolist (idx idxs)
               (compact-terms)
               (format out "~s~%" (x7-solve-one idx (nth idx forms) (getf spec :budget)))
               (finish-output out)))))))))

(placement-experiment)

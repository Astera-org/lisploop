;;; Diagnostic dictionaries for the two observed catalog regressions.
;;; Read already earned definitions. The only changes are membership
;;; and the route policy. No copying across different implementations.
(load "gates/common.lisp")
(in-package #:lisploop2)

(defun same-definitions (a b)
  (assert (= (length (agenda-entries a)) (length (agenda-entries b))))
  (loop for f in (agenda-entries a) for g in (agenda-entries b)
        do (dolist (k '(:name :params :returns :origin :guard :guard-words))
             (assert (equal (getf f k) (getf g k))))
           (assert (null (getf f :guard)))
        unless (equalp (getf f :program) (getf g :program))
          collect (getf f :name)))

(defun write-releases (a b src old-id new-id dir)
  (assert (and (equal old-id (agenda-identity a)) (equal new-id (agenda-identity b))
               (= (agenda-seed a) (agenda-seed b))))
  (dolist (x (list a b))
    (assert (not (or (agenda-vocab x) (agenda-inverses x) (agenda-equations x)))))
  (let* ((other (same-definitions a b))
         (ga (agenda-active a)) (gb (agenda-active b))
         (wa (agenda-composed a)) (wb (agenda-composed b))
         (*kernel* (fresh-kernel)) (*library* nil))
    (dolist (e (agenda-entries src)) (define-entry (form-entry e)))
    (labels ((save (label general witness policy)
               ;; Use a new, unmistakable identity, and deliberately no
               ;; journal footer. Only X5-SCORE reads this copy.
               (let ((copy (copy-agenda src)))
                 (setf (agenda-identity copy) "scoring-only"
                       (agenda-active copy) (dictionary-scope src general)
                       (agenda-composed copy) (dictionary-scope src witness)
                       (agenda-policy copy) policy)
                 (with-open-file (f (merge-pathnames (format nil "~a.sexp" label) dir)
                                    :direction :output :if-exists :error)
                   (write copy :stream f :readably t))
                 (format t "~a ~d ~d ~d~%" label (length (agenda-active copy))
                         (length (agenda-composed copy)) (length policy)))))
      (if (equal wa wb)
          (let ((lost (sort (set-difference ga gb) #'string<)))
            (assert (and (null other) (subsetp gb ga) (= 2 (length lost))
                         (null (agenda-policy a)) (agenda-policy b)))
            (loop for subset in (list nil (list (first lost)) (list (second lost)) lost)
                  for label in '("new" "first" "second" "old") do
                    (save (concatenate 'string label "-plain") (append gb subset) wa nil)
                    (save (concatenate 'string label "-prior") (append gb subset) wa (agenda-policy b))))
          (let* ((changed (car other))
                 (higher (loop for nm in wa
                               when (some (lambda (x) (fn-type-p (second x)))
                                          (entry-params (archive-entry nm))) collect nm)))
            (assert (and (= 1 (length other)) (member changed wa) (not (member changed wb))
                         (null ga) (null gb) (not (or (agenda-policy a) (agenda-policy b)))))
            (save "new" nil wb nil)
            (save "old" nil wa nil)
            (if (eq src b)
                (save "add-higher" nil (append wb higher) nil)
                (progn
                  (save "common" nil (intersection wa wb) nil)
                  (save "drop-caller" nil (dictionary-minus wa changed) nil)
                  (save "drop-higher" nil (reduce #'dictionary-minus higher :initial-value wa) nil)
                  ;; Recreate B's requirements on the changed entry,
                  ;; leaving the implementation and callees in A intact.
                  (let ((wider (let* ((*kernel* (fresh-kernel)) (*library* nil))
                                 (dolist (e (agenda-entries b)) (define-entry (form-entry e)))
                                 (dictionary-scope b wa))))
                    (assert (< (length wa) (length wider)))
                    (save "old-expanded" nil wider nil)))))))))

(destructuring-bind (left right old-id new-id source dest) (rest sb-ext:*posix-argv*)
  (let* ((*print-readably* t) (*print-pretty* nil) (*read-eval* nil)
         (a (first (read-forms left))) (b (first (read-forms right))))
    (write-releases a b (if (equal source "earlier") a b) old-id new-id (pathname dest))))

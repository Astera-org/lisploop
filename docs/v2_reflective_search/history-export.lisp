;;; Run in the ORIGINAL X5 process. Rebuild and verify its dictionary
;;; first. Export the missing type/definition information for a *scoring*
;;; copy only. Never resume training from a copy or relabel any guard.
(load "gates/common.lisp")
(in-package #:lisploop2)

(defun export-entries (word)
  (append (word-by-type word)
          (list (list* (seq-of :int) (word-seq-term word) (word-seq-cells word))
                (list* :int (word-int-term word) (word-int-cells word)))))

(defun export-dependencies (voc)
  (remove-duplicates
   (loop for w in (vocabulary-words voc) append
     (loop for (nil term) in (export-entries w) when term append
       (if (consp term) (loop for tm in term append (term-definitions tm)) (term-definitions term))))))

(defun export-labels (table)
  (when table
    (sort (loop for k being the hash-keys in table using (hash-value v)
                collect (list k (if (hash-table-p v) (export-labels v) v)))
          #'string< :key (lambda (p) (prin1-to-string (car p))))))

(defun export-features (voc)
  (list
   (loop for w in (vocabulary-words voc) repeat 6 collect
     (loop for (type tm . ht) in (remove-duplicates (export-entries w) :from-end t :key #'car :test #'equal)
           when tm collect (list type (if (consp tm) (mapcar #'term->sexp tm) (term->sexp tm))
                                 (export-labels ht))))
   (loop for def in (export-dependencies voc)
         for e = (gethash (opdef-name def) (kernel-library-entries *kernel*))
         when (and e (eq def (entry-definition e)))
           collect (list (entry-name e) (entry-params e) (entry-returns e) (entry-program e)))))

(defun export-case (key path target)
  (let* ((*kernel* (fresh-kernel)) (*read-eval* nil) (*library* nil)
         (*use-order-transport* (char-equal (char key 0) #\t))
         (*use-degree-transport* *use-order-transport*)
         (a (first (read-forms path))) (shop (make-workshop :state a))
         (v (agenda-vocab a)) (ledger (make-ledger)))
    (restore-workshop shop ledger)
    (let* ((voc (workshop-vocabulary shop))
           (guarded (count-if (lambda (form) (getf form :guard-words)) (agenda-entries a))))
      (assert (eq (not v) (not voc)))
      (when voc
        (assert (equalp (word-dictionary voc) (getf v :dictionary)))
        (setf (getf v :dictionary) (export-features voc)))
      (format t "~a~c~d~c~d~c~d~%" key #\Tab (length (first (getf v :dictionary))) #\Tab guarded #\Tab
              (ledger-total ledger))
      (with-open-file (out target :direction :output :if-exists :error)
        (write a :stream out :readably t)
        (terpri out)))))

(format t "snapshot~cwords~cguard-annotations~coriginal-restore~%" #\Tab #\Tab #\Tab)
(loop for (key file dest) on (rest sb-ext:*posix-argv*) by #'cdddr do (export-case key file dest))

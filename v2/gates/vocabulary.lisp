;;; Not a gate: the words the kernel chooses for the library it found, and their verb tables.
;;;
;;;   make library
;;;   sbcl --dynamic-space-size 8000 --script gates/vocabulary.lisp
;;;
;;; Nothing is listed by hand (plan section 6.5). The probe rows are what terms of up to two of
;;; the library's functions produce on made-up inputs. A candidate word is any small term that
;;; gives a value one of two to eight labels. A word is scored by how far the labels of an
;;; operator's arguments tell the label of its result, and the best are taken, passing over one
;;; that a word already taken nearly determines.

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(in-package #:lisploop2)

(defun results-path (name)
  (merge-pathnames (concatenate 'string "results/" name) cl-user::*gates-directory*))

(let* ((entries (let ((*library* '())) (load-library (results-path "library.sexp"))))
       (names (mapcar #'entry-name entries))
       (vocabulary (apply #'build-vocabulary names (vocabulary-options))))
  (format t "The vocabulary for the ~d functions the kernel found: ~,1f s, ~:d cells~%" (length names)
          (vocabulary-seconds vocabulary) (vocabulary-cells vocabulary))
  (format t "~{   ~a~%~}" (vocabulary-notes vocabulary))
  (format t "~%Tables: ~d (one for each operator and word). Entries, and how many allow one result label only:~%"
          (hash-table-count (vocabulary-tables vocabulary)))
  (let ((entries 0) (single 0))
    (maphash (lambda (key table) (declare (ignore key))
               (maphash (lambda (in mask) (declare (ignore in))
                          (incf entries)
                          (when (= 1 (logcount mask)) (incf single)))
                        table))
             (vocabulary-tables vocabulary))
    (format t "   ~:d entries, ~:d with one label (~,0f%)~%" entries single (* 100 (/ single (max 1 entries)))))
  ;; a few rows of two tables, written out
  (dolist (name '(sum reverse))
    (when (member name names)
      (let ((table (gethash (cons name 0) (vocabulary-tables vocabulary))))
        (format t "~%~(~a~), under the first word: argument label -> result labels seen~%" name)
        (when table
          (let ((rows '()))
            (maphash (lambda (in mask) (push (cons in mask) rows)) table)
            (loop for (in . mask) in (sort rows #'< :key #'car)
                  do (format t "   ~2d -> ~{~d~^ ~}~%" in (loop for b below 16 when (logbitp b mask) collect b)))))))))

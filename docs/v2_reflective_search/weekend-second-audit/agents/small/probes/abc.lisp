;;; Probes A and B of docs/v2_integration_audit/probes.lisp, plus extras. Tree given as argument.
(load (merge-pathnames "load.lisp" (second sb-ext:*posix-argv*)))
(in-package #:lisploop2)
(setf *print-pretty* nil)

(format t "~%MEMO-BOUND~%")
(let* ((*kernel* (fresh-kernel)) (*library* nil) (*grammar* '(+))
       (*constants* nil) (*use-evidence* nil) (*use-decode* nil)
       (*use-projection* nil) (*use-problem-memo* t)
       (tk (read-task 'audit-double '((x :int)) :int
                      '(((2) 4) ((3) 6) ((5) 10) ((7) 14) ((11) 22)))))
  (dolist (cap '(1 5))
    (let* ((*max-size* cap) (out (solve-task tk :budget 100000)))
      (format t "warm cap=~d status=~s program=~s cells=~d memo-buckets=~d~%"
              cap (outcome-status out) (and (outcome-program out) (term->sexp (outcome-program out)))
              (outcome-work out) (hash-table-count (kernel-problem-memo *kernel*)))))
  ;; a repeated unsolvable search at the same bound: does the memo save anything?
  (let* ((*max-size* 1))
    (dotimes (i 2)
      (let ((out (solve-task tk :budget 100000)))
        (format t "repeat cap=1 status=~s cells=~d memo-buckets=~d~%"
                (outcome-status out) (outcome-work out) (hash-table-count (kernel-problem-memo *kernel*))))))
  (clrhash (kernel-problem-memo *kernel*))
  (let* ((*max-size* 5) (out (solve-task tk :budget 100000)))
    (format t "cold cap=5 status=~s program=~s cells=~d~%"
            (outcome-status out) (and (outcome-program out) (term->sexp (outcome-program out)))
            (outcome-work out))))

(format t "~%KERNEL-ENTRY-ISOLATION~%")
(let* ((*kernel* (fresh-kernel)) (*library* nil)
       (entry (make-entry :name 'audit-inc :params '((x :int)) :returns :int
                          :program '(+ x 1) :guard 'true)))
  (define-entry entry)
  (let* ((parent *kernel*) (child (fresh-kernel))
         (ce (gethash 'audit-inc (kernel-library-entries child))))
    (format t "same-entry=~s~%" (eq ce (gethash 'audit-inc (kernel-library-entries parent))))
    (let ((*kernel* child))
      (setf (entry-guard ce) 'false
            (entry-guard-fn ce) (compile-entry-guard-sexp 'false)))
    (format t "parent-guard-after-child-edit=~s~%" (entry-guard entry))
    (format t "same-guard-fn=~s same-program-list=~s~%"
            (eq (entry-guard-fn ce) (entry-guard-fn entry)) (eq (entry-program ce) (entry-program entry)))
    ;; the operator tables: are the op definitions shared (immutable) between parent and child?
    (let ((pd (gethash 'audit-inc (kernel-opdefs parent))) (cd (gethash 'audit-inc (kernel-opdefs child))))
      (format t "opdef-list-eq=~s first-opdef-eq=~s~%" (eq pd cd) (eq (first pd) (first cd))))
    ;; a child redefinition must not reach the parent
    (let ((*kernel* child))
      (define-entry (make-entry :name 'audit-inc :params '((x :int)) :returns :int :program '(+ x 2))))
    (let ((*kernel* parent) (*library* '(audit-inc)))
      (format t "parent audit-inc(1) after child redefinition = ~s~%"
              (run-term (parse-term '(audit-inc x) '((x . :int))) '((x . 1)))))
    (let ((*kernel* child) (*library* '(audit-inc)))
      (format t "child  audit-inc(1) after child redefinition = ~s~%"
              (run-term (parse-term '(audit-inc x) '((x . :int))) '((x . 1)))))))

(format t "~%FRESH-KERNEL-COST~%")
(let* ((*kernel* (fresh-kernel)) (*library* nil))
  (dotimes (i 200)
    (define-entry (make-entry :name (intern (format nil "E~d" i) '#:lisploop2) :params '((x :int)) :returns :int
                              :program `(+ x ,i) :guard 'true)))
  (let ((t0 (get-internal-real-time)) (b0 (sb-ext:get-bytes-consed)))
    (dotimes (i 1000) (fresh-kernel))
    (format t "200 entries: fresh-kernel ~,1f microseconds, ~:d bytes each~%"
            (/ (* 1000000 (/ (- (get-internal-real-time) t0) internal-time-units-per-second)) 1000.0)
            (round (- (sb-ext:get-bytes-consed) b0) 1000))))

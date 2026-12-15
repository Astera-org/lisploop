;;; Hold the panel, predicates and two dictionaries fixed across the
;;; paid counterfactuals. Compare with and without scalar price sharing.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-data.lisp")
(in-package #:lisploop2)

(defun audit-guard-panel (src digest mode path)
  (let* ((origin *kernel*) (*kernel* (fresh-kernel origin)) (*library* nil)
         (*share-validation-prices* (not (equal mode "full")))
         (ledger (make-ledger)) (rows nil) (result nil)
         (start (get-internal-run-time))
         (a (first (read-forms src)))
         (shop (x5-workshop (agenda-seed a) digest 24 24 5000000 1000000 a))
         (names (deployed-names a)) (n (length names))
         (middle (ceiling (1+ n) 2)) (base nil) (extra nil) (reload 0) (paid 0))
    ;; The passive panel can already be cached on the source release.
    ;; Force a fresh measurement, also when changing solver settings.
    (setf (agenda-model-price a) nil (agenda-guard-trials a) nil (agenda-guard-prices a) nil)
    (loop for i from 0 to n for expected in (cons nil names)
          for details = (with-workshop-model (shop) (propose-guards shop ledger))
          do (assert (and (eq (getf details :omit) expected) (= 64 (length (getf details :observations)))))
             (push details rows)
             (when (= middle (1+ i))
               (let* ((copy (copy-agenda a)) (text (write-to-string a :readably t)))
                 ;; Measure the actual serialized increment in bytes
                 ;; on a state containing all the other paid trials.
                 (setf (agenda-guard-prices copy) nil)
                 (setf base (length (sb-ext:string-to-octets (write-to-string copy :readably t)))
                       extra (- (length (sb-ext:string-to-octets text)) base))
                 (when (equal mode "restart")
                   ;; Fresh-kernel clones its parent, including the
                   ;; parent's library. Reload from the primitive parent.
                   (setf *kernel* (fresh-kernel origin) a (read-from-string text))
                   (multiple-value-bind (restored bill)
                       (x5-workshop (agenda-seed a) digest 24 24 5000000 1000000 a)
                     (setf shop restored reload (ledger-total bill)))))))
    (setf paid (ledger-total ledger)
          result (with-workshop-model (shop) (propose-guards shop ledger)))
    (assert (and (getf result :trials-before) (not (agenda-guard-prices a))))
    (with-open-file (out path :direction :output :if-exists :error)
      (write (list (nreverse rows) result) :stream out :readably t))
    (format t "~a ~d ~d ~d ~d ~d ~d ~d ~d ~d ~d ~d ~d~%"
            mode (agenda-seed a) n paid (ledger-total ledger)
            (ledger-count ledger :price-hit) (ledger-count ledger :price-miss)
            base extra reload (length (getf result :guards)) (if (getf result :keep) 1 0)
            (round (* 1000000 (- (get-internal-run-time) start)) internal-time-units-per-second))))

(destructuring-bind (src digest enabled mode path) (rest sb-ext:*posix-argv*)
  (let ((*read-eval* nil) (*print-length* nil) (*print-level* nil) (*print-pretty* nil)
        (*vocabulary* nil) (*record* nil) (*use-packed-witnesses* t) (*stage-witnesses* t)
        (*use-linear-pullbacks* (equal enabled "rel"))
        (*placement-order* '(:witness :general)) (*acquisition-policy* :roots))
    (audit-guard-panel src digest mode path)))

(in-package #:lisploop2)

(defun joint-mode-p (mode)
  (member mode '(:joint :joint80 :broad :broad80)))

(defun history-options (mode a ledger)
  (let* ((catalog (and (or (member mode '(:catalog :prefix :thin)) (joint-mode-p mode))
                       (x5-cases "x5/catalog.sexp" 0)))
         (data (if (member mode '(:prefix :joint80 :broad80))
                   (append catalog (x5-cases "x5/stream.sexp" (length catalog))) catalog))
         (names (if (member mode '(:active :thin)) (deployed-names a) (archive-names a)))
         (closed (loop for name in names do (charge ledger :install)
                       unless (entry-deps (archive-entry name)) collect name))
         (higher
           (if data
               (let* ((shop (make-workshop :state a :cases (coerce data 'vector)))
                      (ids (loop for id below (length data) when (assoc id (agenda-solutions a)) collect id)))
                 (assert (= (length catalog) (agenda-catalog-size a)))
                 (let ((chosen (subseq ids 0 (min 80 (length ids)))))
                   (cond ((not (joint-mode-p mode)) (archive-options shop chosen ledger))
                         ((fboundp 'dictionary-proposals)
                          (archive-options shop chosen ledger
                                           :mode (if (member mode '(:broad :broad80)) :wider :selected)))
                         (t (joint-options shop chosen ledger (member mode '(:broad :broad80)))))))
               (unless (eq mode :bare) (installed-options closed ledger)))))
    (values higher (remove-if-not (lambda (name) (ground-entry-p (archive-entry name))) closed))))

(defun history-names ()
  (x5-names (loop for n in *library* for note = (entry-note (archive-entry n))
                  collect (if (and (consp note) (member (first note) '(:retyped :specialized)))
                              (format nil "~a=~a" n (second note)) n))))

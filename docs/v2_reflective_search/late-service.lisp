;;; Make a disposable, separately identified service model from one
;;; archived X5 release. See "Do the late offers transfer?". Never
;;; change the campaign, source state, or use evaluation rows here.
(load "gates/common.lisp")
(in-package #:lisploop2)
(destructuring-bind (src identity dest study &rest placements)
    (rest sb-ext:*posix-argv*)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*vocabulary* nil)
         (*record* nil) (*read-eval* nil) (*print-readably* t)
         (*print-length* nil) (*print-level* nil)
         (a (first (read-forms src))) (shop (make-workshop :state a))
         (base (list (agenda-active a) (agenda-composed a)))
         (current base))
    (assert (and (equal identity (agenda-identity a)) (null (agenda-campaign a))
                 (not (equal study identity)) (evenp (length placements))))
    (restore-workshop shop)
    (loop for (role name) on placements by #'cddr
          for view = (intern (string-upcase role) :keyword)
          for nm = (find-symbol (string-upcase name)) do
            (assert (and (member view '(:witness :general)) (member nm (archive-names a))
                         (not (member nm (deployed-names a)))
                         (view-candidates view (list nm))))
            (setf current (add-to-view a current view (list nm))))
    ;; The X5 :library service runs without guidance for both arms.
    ;; Also discard it on disk so stale policy cannot contaminate this
    ;; isolated experiment. These files are never used to train.
    (setf (agenda-active a) (first current)
          (agenda-composed a) (second current)
          (agenda-identity a) study)
    (reset-active-model shop)
    (with-open-file (s dest :direction :output :if-exists :error)
      (write a :stream s)
      (terpri s))))

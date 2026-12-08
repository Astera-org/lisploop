;;; Choose words for multi-step reach from the library alone, and write them down.
;;;
;;;   sbcl --noinform --dynamic-space-size 32000 --script words_bench.lisp kernel=DIR out=PREFIX
;;;        [pools=k,kl] [epsilons=0,0.01,0.02] [lib-cost=4] [sample=512] [tasks=20] [rows=8] [top=4]
;;;        [targets=10] [threads=24] [stage=count|refs|all] [play-seed=N] [max-states=700]
;;;        [shape=library|one]
;;;
;;; Writes PREFIX-POOL-eEPS.words for each pool and epsilon, and prints what each step chose.

(defun cl-user::cmd-arg (key &optional default)
  (let* ((prefix (concatenate 'string key "="))
         (found (find-if (lambda (a) (and (> (length a) (length prefix))
                                          (string= prefix (subseq a 0 (length prefix)))))
                         sb-ext:*posix-argv*)))
    (if found (subseq found (length prefix)) default)))

(defparameter cl-user::*here* (make-pathname :name nil :type nil :defaults *load-truename*))
(load (merge-pathnames "gates/common.lisp" (pathname (cl-user::cmd-arg "kernel"))))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(load (merge-pathnames "reach.lisp" cl-user::*here*))
(load (merge-pathnames "words.lisp" cl-user::*here*))
(in-package #:lisploop2)

(defun arg (key &optional default) (cl-user::cmd-arg key default))
(defun int-arg (key default) (let ((a (arg key))) (if a (parse-integer a) default)))
(defun list-arg (key default)
  (let ((text (arg key default)))
    (loop for start = 0 then (1+ comma)
          for comma = (position #\, text :start start)
          collect (subseq text start comma)
          while comma)))

(defun show (name score)
  (if score
      (format t "~22a cost ~,4f (kept ~,4f, reads ~,4f), loss ~,4f, labels ~a~%" name
              (score-cost score) (score-kept score) (score-reads score) (score-loss score) (score-states score))
      (format t "~22a too many labels~%" name))
  (finish-output))

(let* ((entries (let ((*library* '())) (load-library (library-path))))
       (names (mapcar #'entry-name entries))
       (*library* (copy-list names))
       (ops (op-instances (append *grammar* *library*) (list (seq-of :int) :int :bool)))
       (u (make-universe))
       (stage (arg "stage" "all"))
       (threads (int-arg "threads" 24))
       (t0 (get-internal-real-time)))
  (flet ((clock (what) (format t "[~,1f s] ~a~%" (seconds-since t0) what) (finish-output)))
    (install-recorder)
    (multiple-value-bind (observations probe-cells) (sample-probes ops :rows (int-arg "probe-rows" 300))
      (let* ((edges (compile-observations observations u))
             (ntrain (vector (universe-count u 0) (universe-count u 1) (universe-count u 2))))
        (clock (format nil "probes: ~:d observations, ~:d cells; values ~a; ~d operators, ~d slots"
                       (length observations) probe-cells ntrain (length ops) (length (edges-slot-cost edges))))
        (multiple-value-bind (plays play-cells)
            (make-play names u :tasks (int-arg "tasks" 20) :rows (int-arg "rows" 8) :top (int-arg "top" 4)
                               :targets (int-arg "targets" 10) :seed (int-arg "play-seed" 20261208)
                               :shape (if (string= (arg "shape" "library") "one") :one :library))
          (clock (format nil "play: ~d banks to size ~d, ~:d cells, ~:d classes, ~:d candidates, ~d wanted columns; values ~a"
                         (length plays) (int-arg "top" 4) play-cells
                         (reduce #'+ plays :key #'ptask-count)
                         (reduce #'+ plays :key (lambda (p) (length (ptask-lev p))))
                         (reduce #'+ plays :key (lambda (p) (length (ptask-targets p))))
                         (list (universe-count u 0) (universe-count u 1) (universe-count u 2))))
          (progn
            (let* ((setup (make-setup :u u :ntrain ntrain :edges edges :plays plays
                                      :max-states (int-arg "max-states" 700)))
                   (truth (feature-word (boolean-feature) u))
                   (seq-sample (sample-values u 0 (svref ntrain 0) (int-arg "sample" 512) 20261210))
                   (int-sample (sample-values u 1 (svref ntrain 1) (int-arg "sample" 512) 20261211))
                   (pools '()))
              (setf (setup-type-h setup) (type-bounds setup))
              (clock (format nil "bound by types: ~a" (setup-type-h setup)))
              ;; the candidates of each pool
              (dolist (pool (list-arg "pools" "k,kl"))
                (let ((words (list truth)) (cells 0) (labelled 0))
                  (loop for kind in '(:seq :int) for sample in (list seq-sample int-sample)
                        for type in (list (seq-of :int) :int)
                        do (multiple-value-bind (entries spent)
                               (if (string= pool "k")
                                   (candidate-words sample type)
                                   ;; the kernel's candidates, and those of the grammar with the library in it
                                   (multiple-value-bind (plain plain-cells) (candidate-words sample type)
                                     (multiple-value-bind (more more-cells)
                                         (library-words sample type names :max-cost (int-arg "lib-cost" 4))
                                       (values (remove-duplicates (append plain more) :key #'second :test #'equalp
                                                                                    :from-end t)
                                               (+ plain-cells more-cells)))))
                             (incf cells spent)
                             (clock (format nil "pool ~a, ~(~a~): ~d candidates, ~:d cells" pool kind (length entries) spent))
                             (unless (string= stage "count")
                               (dolist (entry entries)
                                 (let ((w (candidate-word kind entry u)))
                                   (incf labelled (* (wd-nodes w) (length (wd-labels w))))
                                   (push w words))))))
                  (clock (format nil "pool ~a: ~d words labelled, ~:d word nodes evaluated" pool (length words) labelled))
                  (let ((*constants* *word-constants*))
                    (setf words (stable-sort (reverse words) #'< :key (lambda (w) (if (wd-term w) (term-size (wd-term w)) 0)))))
                  (push (list pool words (+ cells labelled)) pools)))
              (setf pools (reverse pools))
              (unless (string= stage "count")
                ;; the sets already tried in the real test, for comparison
                (let* ((hand (mapcar (lambda (f) (feature-word f u)) (hand-features)))
                       (learned (mapcar (lambda (f) (feature-word f u))
                                        (append (choose-features :seq (seq-of :int) observations)
                                                (choose-features :int :int observations)))))
                  (show "types" (evaluate-words setup '()))
                  (show "truth" (evaluate-words setup (list truth)))
                  (show "handj" (evaluate-words setup (cons truth hand)))
                  (show "handj, sequences" (evaluate-words setup (cons truth (remove 0 hand :key #'wd-kind :test-not #'=))))
                  (dolist (w hand) (show (format nil "  ~a" (wd-name w)) (evaluate-words setup (list truth w))))
                  (let ((setup-wide (copy-setup setup)))
                    (setf (setup-max-states setup-wide) 4000)
                    (show "learnedj" (evaluate-words setup-wide (cons truth learned))))
                  (format t "learned words: ~{~a~^; ~}~%" (mapcar #'wd-name learned))
                  (clock "references")))
              (when (string= stage "all")
                (loop for (pool words cells) in pools
                      do (dolist (eps (list-arg "epsilons" "0,0.01,0.02"))
                           (let ((epsilon (float (read-from-string eps) 1d0)) (t1 (get-internal-real-time)))
                             (format t "~%pool ~a, ~d candidates (~:d cells to make and label them), loss within ~a:~%"
                                     pool (length words) cells eps)
                             (multiple-value-bind (chosen score) (choose-words setup words :epsilon epsilon :threads threads :show (int-arg "show" 0))
                               (show "chosen" score)
                               (format t "~d words in ~,1f s~%" (length chosen) (seconds-since t1))
                               (write-words (format nil "~a-~a-e~a.words" (arg "out") pool eps) chosen)))))))))))))

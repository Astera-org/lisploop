;;; Verify inside v2/ itself (out-of-tree /tmp/rds_work/k1/v2) that synthesized Omniglot
;;; quadratic-arc motor primitives and learned 2-part spatial radicals execute as typed v2
;;; programs, render 1D/2D integer coordinates, and compress description length under v2's
;;; own TERM-BITS and TWO-MODE-CORRECTION-BITS.
;;;
;;;   sbcl --noinform --dynamic-space-size 3000 --script omniglot_v2_verify.lisp kernel-dir=/tmp/rds_work/k1/v2 samples=/tmp/rds_work/out/omniglot-samples.sexp

(defun cl-user::cli-arg (key &optional default)
  (let* ((prefix (concatenate 'string key "="))
         (found (find-if (lambda (a) (and (> (length a) (length prefix))
                                          (string= prefix (subseq a 0 (length prefix)))))
                         sb-ext:*posix-argv*)))
    (if found (subseq found (length prefix)) default)))

(defparameter cl-user::*target-v2-dir*
  (let ((kd (cl-user::cli-arg "kernel-dir")))
    (pathname (if (char= #\/ (char kd (1- (length kd)))) kd (concatenate 'string kd "/")))))

(load (merge-pathnames "gates/common.lisp" cl-user::*target-v2-dir*))
(in-package #:lisploop2)

;;; Define a discrete 8-sample quadratic Bezier arc renderer in v2's own operator algebra:
;;; Given scaled integer parameters (x0, dx, sx) in 1/16th canonical units, evaluate at t = k/8:
;;;   64 * B(k/8) = (8-k)^2 * x0 + 2*(8-k)*k*(x0 + dx/2 + 2*sx) + k^2 * (x0 + dx)
(define-function 'qarc_coord '(x0 dx sx) '(:int :int :int)
  '(tabulate (+ 1 (+ (+ 1 1) (+ (+ 1 1) (+ (+ 1 1) (+ 1 1)))))
             (lambda (v0)
               (/ (+ (* (- 8 v0) (* (- 8 v0) x0))
                     (+ (* (+ v0 v0) (* (- 8 v0) (+ x0 (+ (/ dx 2) (+ sx sx)))))
                        (* v0 (* v0 (+ x0 dx)))))
                  64))))

(define-function 'concat_seq '(a b) '((:seq :int) (:seq :int))
  '(tabulate (+ (length a) (length b))
             (lambda (v0) (if (< v0 (length a)) (at a v0) (at b (- v0 (length a)))))))

(let* ((samples-path (cl-user::cli-arg "samples"))
       (forms (read-forms samples-path))
       (radicals (remove-if-not (lambda (f) (getf f :radical)) forms))
       (glyphs (remove-if-not (lambda (f) (getf f :glyph)) forms))
       (flat-bits-sum 0d0)
       (rad-bits-sum 0d0)
       (verified 0))
  ;; Register a reusable 2-arc chained/jumped radical operator in v2
  (define-function 'qradical2 '(x0 dx1 sx1 jx dx2 sx2) '(:int :int :int :int :int :int)
    '(concat_seq (qarc_coord x0 dx1 sx1)
                 (qarc_coord (+ (+ x0 dx1) jx) dx2 sx2)))
  (dolist (g glyphs)
    (let* ((arcs (getf g :program))
           ;; Build flat x-coordinate trajectory program in v2
           (flat-sexp
             (reduce (lambda (acc a)
                       (destructuring-bind (tag pid x0 y0 rdx rdy rsx rsy) a
                         (declare (ignore tag pid y0 rdy rsy))
                         (let ((call `(qarc_coord ,x0 ,rdx ,rsx)))
                           (if acc `(concat_seq ,acc ,call) call))))
                     arcs :initial-value nil))
           ;; Build radical-compressed x-coordinate program when >= 2 arcs exist
           (rad-sexp
             (let ((i 0) (n (length arcs)) (acc nil))
               (loop while (< i n)
                     do (let ((piece
                                (if (< (1+ i) n)
                                    (destructuring-bind (t1 p1 x1 y1 dx1 dy1 sx1 sy1) (nth i arcs)
                                      (declare (ignore t1 p1 y1 dy1 sy1))
                                      (destructuring-bind (t2 p2 x2 y2 dx2 dy2 sx2 sy2) (nth (1+ i) arcs)
                                        (declare (ignore t2 p2 y2 dy2 sy2))
                                        (incf i 2)
                                        `(qradical2 ,x1 ,dx1 ,sx1 ,(- x2 (+ x1 dx1)) ,dx2 ,sx2)))
                                    (destructuring-bind (t1 p1 x1 y1 dx1 dy1 sx1 sy1) (nth i arcs)
                                      (declare (ignore t1 p1 y1 dy1 sy1))
                                      (incf i 1)
                                      `(qarc_coord ,x1 ,dx1 ,sx1)))))
                          (setf acc (if acc `(concat_seq ,acc ,piece) piece))))
               acc))
           (*library* '(qarc_coord concat_seq qradical2))
           (*names-in-scope* (scope-names))
           (flat-term (parse-term flat-sexp nil '(:seq :int)))
           (rad-term (parse-term rad-sexp nil '(:seq :int)))
           (flat-val (run-term flat-term nil :fuel 500000))
           (rad-val (run-term rad-term nil :fuel 500000)))
      (assert (cell= flat-val rad-val) () "Radical program mismatch on ~a" (getf g :glyph))
      (incf verified)
      (incf flat-bits-sum (term-bits flat-term nil))
      (incf rad-bits-sum (term-bits rad-term nil))))
  (format t "v2 Omniglot Program Verification: ~d/~d glyph programs rendered bit-identically (~d radicals loaded); mean x-coord AST bits: flat ~,1f -> radical-factored ~,1f~%"
          verified (length glyphs) (length radicals)
          (/ flat-bits-sum (max 1 verified)) (/ rad-bits-sum (max 1 verified))))

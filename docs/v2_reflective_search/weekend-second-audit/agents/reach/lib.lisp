;;; Shared by the reach instrument: read every toplevel form of a file with its lines.
;;; Loaded after the kernel, so that the reader interns in LISPLOOP2 and sees its symbols.
(defpackage #:reach (:use #:cl))
(in-package #:reach)

(defvar *argv* (let ((tail (member "--" sb-ext:*posix-argv* :test #'string=)))
                 (rest tail)))

(defun file-text (path)
  (with-open-file (s path :external-format :utf-8)
    (let* ((text (make-string (file-length s))) (n (read-sequence text s)))
      (subseq text 0 n))))

(defun skip-blank (text pos)
  "The position of the next datum at or after POS: past whitespace, ; comments and #| |# blocks."
  (let ((n (length text)))
    (loop
      (cond ((>= pos n) (return n))
            ((member (char text pos) '(#\Space #\Tab #\Newline #\Return #\Page)) (incf pos))
            ((char= (char text pos) #\;)
             (setf pos (or (position #\Newline text :start pos) n)))
            ((and (char= (char text pos) #\#) (< (1+ pos) n) (char= (char text (1+ pos)) #\|))
             (let ((depth 1))
               (incf pos 2)
               (loop while (and (plusp depth) (< pos n))
                     do (cond ((and (char= (char text pos) #\|) (< (1+ pos) n) (char= (char text (1+ pos)) #\#))
                               (decf depth) (incf pos 2))
                              ((and (char= (char text pos) #\#) (< (1+ pos) n) (char= (char text (1+ pos)) #\|))
                               (incf depth) (incf pos 2))
                              (t (incf pos))))))
            (t (return pos))))))

(defun line-of (text pos)
  (1+ (count #\Newline text :end (min pos (length text)))))

(defstruct top file text start end line0 line1 form package)

(defun read-tops (path &optional (package (find-package '#:lisploop2)))
  "Every toplevel form of PATH as a TOP, read in PACKAGE and following IN-PACKAGE."
  (let* ((text (file-text path)) (pos 0) (tops '())
         (*package* package) (*read-eval* t)
         (file (file-namestring path)))
    (with-input-from-string (s text)
      (loop
        (setf pos (skip-blank text pos))
        (when (>= pos (length text)) (return))
        (file-position s pos)
        (let* ((pkg *package*)
               (form (read s))
               (end (file-position s)))
          (when (and (consp form) (eq (car form) 'in-package))
            (setf *package* (find-package (second form))))
          (push (make-top :file file :text text :start pos :end end
                          :line0 (line-of text pos)
                          ;; READ consumes one character of whitespace after a closing paren
                          :line1 (line-of text (1- (or (position-if-not
                                                        (lambda (c) (member c '(#\Space #\Tab #\Newline #\Return)))
                                                        text :end end :from-end t)
                                                       end)))
                          :form form :package pkg)
                tops)
          (setf pos end))))
    (nreverse tops)))

(defun kernel-files (dir)
  "The .lisp files of DIR in load order (from load.lisp), then any that load.lisp leaves out."
  (let* ((load-form (with-open-file (s (merge-pathnames "load.lisp" dir))
                      (let ((*package* (find-package '#:cl-user))) (read s))))
         (names (labels ((find-names (x)
                           (cond ((and (consp x) (eq (car x) 'quote) (consp (second x))
                                       (every #'stringp (second x)))
                                  (second x))
                                 ((consp x) (or (find-names (car x)) (find-names (cdr x)))))))
                  (find-names load-form)))
         (all (mapcar #'pathname-name (directory (merge-pathnames "*.lisp" dir))))
         (extra (sort (set-difference all names :test #'string=) #'string<)))
    (values (mapcar (lambda (n) (merge-pathnames (make-pathname :name n :type "lisp") dir))
                    (append names extra))
            extra)))

(defun one-line (x &optional (limit 200))
  "X printed on one line without tabs, cut at LIMIT characters."
  (let* ((*package* (find-package '#:lisploop2)) (*print-pretty* nil) (*print-case* :downcase)
         (*print-length* 40) (*print-level* 8)
         (s (substitute #\Space #\Tab (substitute #\Space #\Newline
                                                   (if (stringp x) x (prin1-to-string x))))))
    (if (> (length s) limit) (concatenate 'string (subseq s 0 limit) "...") s)))

(defun sym-name (x)
  (let ((*package* (find-package '#:lisploop2)) (*print-case* :downcase) (*print-pretty* nil))
    (prin1-to-string x)))

(defun tsv (stream &rest fields)
  (format stream "~{~a~^	~}~%" fields))

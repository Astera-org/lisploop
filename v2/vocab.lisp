(in-package #:lisploop2)

;;; Words and verb tables (plan sections 6.4 and 6.5).
;;;
;;; A word is a small term that gives a value one of a few labels: of a sequence, say, whether
;;; its first element is negative. A verb table, for one operator and one word, records which
;;; labels the operator's result was seen to have for each combination of the labels of its
;;; arguments. It is what the operator does to descriptions. With the tables, a candidate can be
;;; judged before it is evaluated: if on some row the target's label is not among those the table
;;; has seen follow the labels of the candidate's arguments, the candidate is passed over.
;;;
;;; Nothing here is listed by hand. The probe rows are what small programs over the library
;;; produce (section 7.5, rule 4). The words are chosen among all small terms by how well the
;;; label of an operator's result can be told from the labels of its arguments (section 6.5).
;;; A table is tested knowledge, of the grade TESTED and no more: it has held on the probe rows.
;;; So a search that skips a candidate on the word of a table must have a fallback that does not.

(defstruct word
  seq-term seq-cells      ; the term over W for a sequence, and its table from a value to a label
  int-term int-cells)     ; the same for an integer: the word matched to it (section 6.5, step 4).
                          ; A two-part word has a list of two terms here, and a table from the
                          ; value of the first to a table from the value of the second to a label

(defstruct vocabulary
  words                   ; a list of WORDs
  tables                  ; (operator name, index of a word) -> table from argument labels to a
                          ; bit mask of the result labels seen
  library                 ; the names the tables were built for
  (fast (make-hash-table :test 'eq))   ; operator name -> its tables in the form read by index
  vbundle                 ; multi-step Knuth hypergraph bundle over learned WORDs (wake.lisp)
  cells seconds           ; what building it cost
  notes)

(defconstant +other+ 15 "The label of a value that the probes never showed.")

;;; --- 1. probe rows, as small programs produce them ---

(defun probe-sequence (state)
  (coerce (loop repeat (random 8 state) collect (- (random 19 state) 9)) 'simple-vector))

(defun observe-library (names &key (rows 96) (max-cost 3) (per-operator 8) (seed 20261201))
  "Run the functions NAMES as small programs would run them. A bank is made on ROWS made-up rows
of two sequences and two integers and enumerated to MAX-COST over NAMES alone, so each candidate
it evaluates is one function applied to the results of smaller terms, all read on one row.
Returns a table from an operator to a sample of at most PER-OPERATOR of its candidates, each as
(argument columns . result column), and the cells spent. MAX-COST was 5 until 7 December 2026:
at 3 the bank costs a hundredth of the cells for the 51 functions of X4, and the tables that come
of it serve the search as well (docs/multistep_reach.md, section 5.1)."
  (let* ((state (sb-ext:seed-random-state seed))
         (space (make-space rows :name :probes))
         (bank (make-bank space names))
         (seen (make-hash-table :test 'eq)) (kept (make-hash-table :test 'eq))
         (ledger (make-ledger)))
    (flet ((column (make) (let ((v (make-array rows))) (dotimes (r rows v) (setf (svref v r) (funcall make))))))
      (add-leaf bank (var 'xs (seq-of :int)) (column (lambda () (probe-sequence state))))
      (add-leaf bank (var 'ys (seq-of :int)) (column (lambda () (probe-sequence state))))
      (add-leaf bank (var 'n :int) (column (lambda () (- (random 19 state) 9))))
      (add-leaf bank (var 'm :int) (column (lambda () (- (random 19 state) 9)))))
    ;; a uniform sample of each operator's candidates, kept as they go by
    (setf (bank-on-evaluate bank)
          (lambda (op args buffer)
            (let ((count (incf (gethash op seen 0))) (sample (gethash op kept)))
              (unless sample
                (setf sample (setf (gethash op kept) (make-array per-operator :fill-pointer 0))))
              (let ((entry (cons (mapcar #'cls-col args) nil)))
                (cond ((< (length sample) per-operator)
                       (setf (cdr entry) (copy-seq buffer))
                       (vector-push entry sample))
                      (t (let ((slot (random count state)))
                           (when (< slot per-operator)
                             (setf (cdr entry) (copy-seq buffer))
                             (setf (aref sample slot) entry)))))))))
    ;; the functions are in scope for this bank whatever the library in scope outside is
    (let ((*library* names))
      (enumerate bank max-cost ledger most-positive-fixnum))
    (values kept (ledger-total ledger))))

;;; --- 2. candidate words ---

(defun cell-label-key (cell)
  "The key under which CELL is grouped by a word: its value, or :NO-VALUE for a cell of any
status (a fault, out of fuel, pending, or the status NONE), so that every cell without a value
gets one label."
  (if (status-p cell) :no-value cell))

(defun grouping (column)
  "The grouping that the cells of COLUMN make of its rows: for each row the number of its group,
groups numbered as they first appear. Also the count of groups, and the table from cell to group."
  (let ((ids (make-hash-table)) (out (make-array (length column))))
    (dotimes (i (length column))
      (let ((key (cell-label-key (svref column i))))
        (setf (svref out i) (or (gethash key ids) (setf (gethash key ids) (hash-table-count ids))))))
    (values out (hash-table-count ids) ids)))

(defparameter *word-constants* '((:int 0 1 2))
  "The constants of the grammar of words, each counting one node. 2 is in the grammar of words,
though not of programs: a word is measured, not accepted. An integer that no list names counts by
the bits of its code (terms.lisp, CONSTANT-SIZE), so without this list the 2 would count a node
and a quarter. The size of a term is read under the constants in force, so this list is put in
force wherever a word is enumerated or measured.")

(defun candidate-words (values type &key (max-cost 5) (max-labels 8))
  "The small terms over the variable W, of TYPE, that give the VALUES between two and MAX-LABELS
labels. Two terms that group the values alike count as one, and the smaller is kept. Returns a
list of (term grouping cells), and the cells spent."
  (let* ((space (make-space (length values) :name :values))
         (bank (make-bank space (if (seq-type-p type)
                                    '(length at + - * / mod < = try)
                                    '(+ - * / mod < =))
                          :types (list :int :bool)))
         (ledger (make-ledger)) (seen (make-hash-table :test 'equalp)) (words '()))
    (add-leaf bank (var 'w type) values)
    (let ((*constants* *word-constants*))
      (dolist (c (cdr (assoc :int *word-constants*))) (add-constant bank c :int))
      (enumerate bank max-cost ledger most-positive-fixnum))
    (loop for c across (bank-all bank)
          do (when (and (member (cls-type c) '(:int :bool))
                        ;; the table from a word's value to its label is read with EQL
                        (every (lambda (cell) (or (status-p cell) (integerp cell) (symbolp cell))) (cls-col c)))
               (multiple-value-bind (groups count cells) (grouping (cls-col c))
                 (when (and (<= 2 count max-labels) (not (gethash groups seen)))
                   (setf (gethash groups seen) t)
                   (push (list (cls-term c) groups cells) words)))))
    (values (nreverse words) (ledger-total ledger))))

;;; --- 3. the score of a word: how far the labels of the arguments tell the label of the result ---

(defun entropy (counts)
  (let ((total (reduce #'+ counts)) (h 0d0))
    (when (plusp total)
      (loop for c across counts
            do (when (plusp c) (let ((p (/ c (float total 1d0)))) (decf h (* p (log p 2d0)))))))
    h))

(defun label-entropies (pairs)
  "PAIRS is a list of (key . label), each one observation. Returns H(label) and H(label | key), in bits."
  (let ((by-key (make-hash-table)) (all (make-array 16 :initial-element 0)) (n 0))
    (loop for (key . label) in pairs
          do (incf n)
             (incf (svref all label))
             (incf (svref (or (gethash key by-key)
                              (setf (gethash key by-key) (make-array 16 :initial-element 0)))
                          label)))
    (let ((conditional 0d0))
      (maphash (lambda (key counts) (declare (ignore key))
                 (incf conditional (* (/ (reduce #'+ counts) (float n 1d0)) (entropy counts))))
               by-key)
      (values (entropy all) conditional))))

(defun told-share (pairs)
  "The share of the uncertainty about the label that knowing the key removes:
1 - H(label | key) / H(label), and 0 when the label does not vary."
  (multiple-value-bind (h conditional) (label-entropies pairs)
    (if (< h 1d-9) 0d0 (- 1d0 (/ conditional h)))))

(defun told-bits (pairs)
  "The bits of the label that knowing the key tells: H(label) - H(label | key). A label that
hardly varies can have a large share of it told and still be told in very few bits."
  (multiple-value-bind (h conditional) (label-entropies pairs)
    (max 0d0 (- h conditional))))

(defun two-part-words (candidates max-labels)
  "The two-part words over CANDIDATES, each (term grouping cells) as CANDIDATE-WORDS gives them:
the values of two terms of at most four nodes each, taken together (plan section 6.5, step 1).
One is kept when it has between two and MAX-LABELS labels and groups the values as no candidate
before it does. Returns a list of ((term term) grouping cells), where CELLS is a table from the
value of the first term to a table from the value of the second to the label."
  (let ((small (let ((*constants* *word-constants*))
                 (remove-if (lambda (c) (> (term-size (first c)) 4)) candidates)))
        (seen (make-hash-table :test 'equalp)) (out '()))
    (dolist (c candidates) (setf (gethash (second c) seen) t))
    (loop for (a . rest) on small
          do (dolist (b rest)
               (let ((ids (make-hash-table)) (groups (make-array (length (second a)))))
                 (loop for ga across (second a) for gb across (second b) for i from 0
                       do (setf (svref groups i)
                                (or (gethash (+ (* 16 ga) gb) ids)
                                    (setf (gethash (+ (* 16 ga) gb) ids) (hash-table-count ids)))))
                 (when (and (<= 2 (hash-table-count ids) max-labels) (not (gethash groups seen)))
                   (setf (gethash groups seen) t)
                   (let ((cells (make-hash-table)))
                     (maphash (lambda (key-a ga)
                                (let ((inner (make-hash-table)))
                                  (maphash (lambda (key-b gb)
                                             (let ((label (gethash (+ (* 16 ga) gb) ids)))
                                               (when label (setf (gethash key-b inner) label))))
                                           (third b))
                                  (setf (gethash key-a cells) inner)))
                              (third a))
                     (push (list (list (first a) (first b)) groups cells) out))))))
    (nreverse out)))

(defun labels-key (labels) (let ((key 0)) (dolist (l labels key) (setf key (+ (* 16 key) l)))))

;;; --- 4. choosing the words, and building the tables ---

(defvar *grammar*)   ; the operators a search may use: given its value in synth.lisp
(defvar *vocabulary* nil "The vocabulary that a search may read, or nil.")
(defvar *label-mode* nil
  "How a search uses the vocabulary in its early comparison. :FILTER: a candidate that the verb
tables exclude is not compared; if the level then holds no answer it is enumerated in full,
which is the fallback. :ORDER: the candidates the tables admit are compared first and the others
after, so nothing is skipped. Nil: the vocabulary is not read.")

(defun build-vocabulary (names &key (words 6) (repeat 0.3d0) (rows 96) (seed 20261201)
                                    (int-score :bits) (int-labels 8) (int-parts 1))
  "Choose WORDS words for the library NAMES and build their verb tables. REPEAT is the threshold
of repetition: a word is passed over when a word already chosen removes all but that share of
the uncertainty about its label. Three options are for the integer word that each word is given.
INT-SCORE is how a candidate for it is scored: :BITS, by the bits of its label that the labels of
the arguments tell, or :SHARE, by the share of the uncertainty about its label that they remove.
The share is the plan's score (section 6.5, step 4). It chose words of two labels that hardly
vary, such as whether the value is zero, and the bits choose words of six. INT-LABELS is the
most labels the word may have, at most 15. INT-PARTS is 2 when two-part words are candidates as well."
  (let* ((t0 (get-internal-real-time)) (cells 0) (notes '()))
    (multiple-value-bind (samples spent) (observe-library names :rows rows :seed seed)
      (incf cells spent)
      ;; the values the probes show, of each type, and each observation as places in those pools
      (let ((pools (list (cons :seq (make-hash-table :test 'equalp)) (cons :int (make-hash-table :test 'equalp))))
            (observations '()) (own '()))
        (flet ((kind (type) (cond ((seq-type-p type) :seq) ((eq type :int) :int) (t nil)))
               (place (kind value)
                 (let ((pool (cdr (assoc kind pools))))
                   (or (gethash value pool) (setf (gethash value pool) (hash-table-count pool))))))
          (maphash
           (lambda (op sample)
             (let ((kinds (mapcar #'kind (op-args op))) (result (kind (op-res op))))
               (when (and result (notany #'null kinds))
                 (loop for (columns . out) across sample
                       do (dotimes (r rows)
                            (let ((value (svref out r)))
                              (unless (status-p value)
                                (push (list op kinds result
                                            (loop for column in columns for k in kinds
                                                  collect (place k (svref column r)))
                                            (place result value))
                                      observations))))))))
           samples)
          ;; The kernel's own operators of one argument (LENGTH) can also be the last step of a
          ;; program, so they need tables too. Each is run on every value the probes showed.
          ;; These observations make tables only: the words are scored on the library, as above.
          (dolist (op (op-instances *grammar* (list (seq-of :int) :int)))
            (let ((from (kind (first (op-args op)))) (to (kind (op-res op))))
              (when (and (= 1 (op-arity op)) from to (not (member (op-name op) names)))
                (let ((values '()))
                  (maphash (lambda (value index) (declare (ignore index)) (push value values))
                           (cdr (assoc from pools)))
                  (dolist (value values)
                    (let ((out (funcall (op-fn op) value)))
                      (unless (status-p out)
                        (push (list op (list from) to (list (place from value)) (place to out)) own))))))))
          (flet ((pool-values (kind)
                   (let* ((pool (cdr (assoc kind pools))) (v (make-array (hash-table-count pool))))
                     (maphash (lambda (value index) (setf (svref v index) value)) pool)
                     v))
                 (score (seq-groups int-groups filter &optional (measure #'told-share))
                   ;; the mean, over the operators that FILTER admits, of the share told
                   (let ((by-op (make-hash-table :test 'eq)))
                     (loop for (op kinds result places out) in observations
                           do (when (funcall filter kinds result)
                                (flet ((label (kind place)
                                         (svref (if (eq kind :seq) seq-groups int-groups) place)))
                                  (push (cons (labels-key (mapcar #'label kinds places)) (label result out))
                                        (gethash (op-name op) by-op)))))
                     (let ((shares '()))
                       (maphash (lambda (name pairs) (declare (ignore name)) (push (funcall measure pairs) shares)) by-op)
                       (if shares (/ (reduce #'+ shares) (length shares)) 0d0)))))
            (let* ((seq-values (pool-values :seq)) (int-values (pool-values :int)))
              (multiple-value-bind (seq-candidates spent) (candidate-words seq-values (seq-of :int))
                (incf cells spent)
                (multiple-value-bind (int-candidates spent)
                    (candidate-words int-values :int :max-labels (min int-labels 15))
                  (incf cells spent)
                  (when (= int-parts 2)
                    (setf int-candidates
                          (append int-candidates (two-part-words int-candidates (min int-labels 15)))))
                  (push (format nil "~:d probe observations; ~:d sequence values and ~:d integers; ~:d candidate words on sequences and ~:d on integers"
                                (length observations) (length seq-values) (length int-values)
                                (length seq-candidates) (length int-candidates))
                        notes)
                  (push (format nil "integer words: scored by ~(~a~), at most ~d labels, ~:[single terms~;single terms and two-part words~]"
                                int-score (min int-labels 15) (= int-parts 2))
                        notes)
                  ;; sequence words: scored on the operators that take sequences to a sequence
                  (let* ((scored (sort (loop for (term groups table) in seq-candidates
                                             collect (list (score groups nil
                                                                  (lambda (kinds result)
                                                                    (and (eq result :seq) (every (lambda (k) (eq k :seq)) kinds))))
                                                           term groups table))
                                       #'> :key #'first))
                         (chosen '()))
                    (dolist (candidate scored)
                      (when (>= (length chosen) words) (return))
                      (destructuring-bind (share term groups table) candidate
                        (declare (ignorable term table))
                        (unless (or (<= share 0d0)
                                    (some (lambda (taken)
                                            ;; knowing the taken word's label nearly fixes this one's
                                            (> (told-share (loop for a across (third taken) for b across groups
                                                                 collect (cons a b)))
                                               (- 1d0 repeat)))
                                          chosen))
                          (push candidate chosen))))
                    (setf chosen (nreverse chosen))
                    ;; each sequence word is given the integer word that it tells best, on the
                    ;; operators that take a sequence to an integer
                    (let ((made
                            (loop for (share term groups table) in chosen
                                  collect (let ((best nil) (best-share -1d0))
                                            (loop for (int-term int-groups int-table) in int-candidates
                                                  do (let ((s (score groups int-groups
                                                                     (lambda (kinds result)
                                                                       (and (eq result :int) (member :seq kinds)))
                                                                     (if (eq int-score :bits) #'told-bits #'told-share))))
                                                       (when (> s best-share)
                                                         (setf best-share s best (list int-term int-groups int-table)))))
                                            (push (format nil "word ~a, share told ~,2f; with it on integers ~:[~a~;~{~a~^ and ~}~], ~:[share~;bits~] told ~,2f, ~d labels"
                                                          term share (consp (first best)) (first best)
                                                          (eq int-score :bits) best-share
                                                          (if best (1+ (reduce #'max (second best))) 0))
                                                  notes)
                                            (list (make-word :seq-term term :seq-cells table
                                                             :int-term (first best) :int-cells (third best))
                                                  groups (second best))))))
                      ;; the tables: for each operator and word, the result labels seen for each
                      ;; combination of argument labels
                      (let ((tables (make-hash-table :test 'equal)))
                        (loop for (word seq-groups int-groups) in made for j from 0
                              do (loop for (op kinds result places out) in (append observations own)
                                       do (flet ((label (kind place)
                                                   (svref (if (eq kind :seq) seq-groups int-groups) place)))
                                            (let ((table (or (gethash (cons (op-name op) j) tables)
                                                             (setf (gethash (cons (op-name op) j) tables)
                                                                   (make-hash-table)))))
                                              (setf (gethash (labels-key (mapcar #'label kinds places)) table)
                                                    (logior (gethash (labels-key (mapcar #'label kinds places)) table 0)
                                                            (ash 1 (label result out))))))))
                        (let* ((wlist (mapcar #'first made))
                               (all-obs (append observations own))
                               (vb nil))
                          (when (fboundp 'build-vbundle)
                            (multiple-value-bind (bundle vb-spent)
                                (funcall 'build-vbundle wlist all-obs seq-values int-values names)
                              (setf vb bundle)
                              (incf cells vb-spent)))
                          (make-vocabulary :words wlist :tables tables :library names :vbundle vb
                                           :cells cells :seconds (/ (- (get-internal-real-time) t0)
                                                                    (float internal-time-units-per-second))
                                           :notes (nreverse notes)))))))))))))))

;;; --- 5. labels in a search ---

(defun value-label (word value)
  "The label that WORD gives VALUE, or +OTHER+ for a value whose label the probes never showed.
Returns also the VM cells spent evaluating WORD."
  (multiple-value-bind (term cells)
      (cond ((simple-vector-p value) (values (word-seq-term word) (word-seq-cells word)))
            ((integerp value) (values (word-int-term word) (word-int-cells word)))
            (t (values nil nil)))
    (let ((work 0) (env (list (cons 'w value))))
      (flet ((key (tm)
               (multiple-value-bind (v c) (run-term tm env :fuel 10000)
                 (incf work c)
                 (cell-label-key v))))
        (values (cond ((null term) +other+)
                      ;; a two-part word
                      ((consp term) (let ((inner (gethash (key (first term)) cells)))
                                      (or (and inner (gethash (key (second term)) inner)) +other+)))
                      (t (or (gethash (key term) cells) +other+)))
                work)))))

(defun column-labels (vocabulary column)
  "For each word of VOCABULARY, the labels of the cells of COLUMN: a list of vectors."
  (loop for word in (vocabulary-words vocabulary)
        collect (map 'simple-vector (lambda (cell) (if (status-p cell) +other+ (value-label word cell))) column)))

(defun labels-admit-p (vocabulary name argument-labels target-labels)
  "False when, for some word and some row, the table of the operator NAME has seen the labels of
the arguments and has never seen them give the label the target has there. ARGUMENT-LABELS is,
for each argument, what COLUMN-LABELS gives; TARGET-LABELS the same for the target."
  (loop for j from 0 below (length (vocabulary-words vocabulary))
        for wanted in target-labels
        always (let ((table (gethash (cons name j) (vocabulary-tables vocabulary))))
                 (or (null table)
                     (dotimes (r (length wanted) t)
                       (let ((want (svref wanted r)))
                         (unless (= want +other+)
                           (let ((seen (gethash (labels-key (loop for labels in argument-labels
                                                                  collect (svref (nth j labels) r)))
                                                table)))
                             (when (and seen (not (logbitp want seen)))
                               (return nil))))))))))

;;; --- 6. the test made before a candidate is evaluated (section 7.2, step 2) ---
;;;
;;; For a candidate one step below the target the question is whether one more operator can
;;; take its result to the target's labels. The candidate has not been evaluated, so all that is
;;; known of its result is what the tables say: for each word and row, the labels that its
;;; operator was seen to give for the labels of its arguments. The candidate fails when, for
;;; every operator that could come after it, there is a word and a row at which none of those
;;; labels was seen to give the label the target has there.
;;;
;;; The test is made for every candidate of a level, so the tables are first put in a form that
;;; is read by index and the answer is worked out with bit masks.

(defconstant +any-label+ #xFFFF "The mask of every label: what is known where nothing was seen.")

(defun fast-tables (vocabulary name arity)
  "The tables of the operator NAME in the form read by index: one vector for each word, indexed
by LABELS-KEY of the labels of the arguments, holding the mask of the result labels seen, and
every label where that combination was never seen. Nil when there is no table for NAME."
  (let ((cached (gethash name (vocabulary-fast vocabulary) :unset)))
    (if (not (eq cached :unset))
        cached
        (setf (gethash name (vocabulary-fast vocabulary))
              (and (<= 1 arity 3)
                   (gethash (cons name 0) (vocabulary-tables vocabulary))
                   (coerce (loop for j below (length (vocabulary-words vocabulary))
                                 collect (let ((out (make-array (expt 16 arity) :initial-element +any-label+))
                                               (table (gethash (cons name j) (vocabulary-tables vocabulary))))
                                           (when table
                                             (maphash (lambda (key mask) (setf (svref out key) mask)) table))
                                           out))
                           'simple-vector))))))

(defun column-signature (vocabulary column type)
  "The labels of the cells of COLUMN, of TYPE, under each word, as one vector: the label of row
r under word j is at j * n + r. The words are evaluated by column, so a part that two words
share is evaluated once. A cell with no value, a value whose label the probes never showed, and
a column of a type that the words are not for all read +OTHER+. Returns also the work spent."
  (let* ((n (length column)) (words (vocabulary-words vocabulary))
         (out (make-array (* n (length words)) :initial-element +other+))
         (kind (cond ((equal type (seq-of :int)) :seq) ((eq type :int) :int)))
         (work 0))
    (when kind
      (let ((space (make-space n)) (memo (make-hash-table :test 'eq)) (leaves (list (cons 'w column))))
        (loop for word in words for j from 0
              do (let ((term (if (eq kind :seq) (word-seq-term word) (word-int-term word)))
                       (cells (if (eq kind :seq) (word-seq-cells word) (word-int-cells word))))
                   (cond ((null term))
                         ;; a two-part word
                         ((consp term)
                          (multiple-value-bind (a spent-a) (term-column (first term) space leaves memo)
                            (multiple-value-bind (b spent-b) (term-column (second term) space leaves memo)
                              (incf work (+ spent-a spent-b n))
                              (dotimes (r n)
                                (unless (status-p (svref column r))
                                  (let ((inner (gethash (cell-label-key (svref a r)) cells)))
                                    (setf (svref out (+ (* j n) r))
                                          (if inner
                                              (gethash (cell-label-key (svref b r)) inner +other+)
                                              +other+))))))))
                         (t
                          (multiple-value-bind (values spent) (term-column term space leaves memo)
                            (incf work (+ spent n))
                            (dotimes (r n)
                              (unless (status-p (svref column r))
                                (setf (svref out (+ (* j n) r))
                                      (gethash (cell-label-key (svref values r)) cells +other+)))))))))))
    (values out work)))

(defstruct aim
  "What the target of a problem asks of a class one operator below it."
  types      ; the types such a class may have: those that some operator takes on to the target's
  free       ; those of them for which some such operator has no table, so that any labels pass
  masks)     ; type -> vector. At (j * n + r) * 16 + a: the operators, as bits, that were seen to
             ; take an argument with label a under word j to the label the target has on row r

(defun aim-at (consumers vocabulary target type)
  "The aim for a target column TARGET of TYPE. CONSUMERS is a list of (operator . position): each
operator that could take a class, as its argument at that position, to a term of TYPE in one
more step. With no VOCABULARY the aim knows the types only. Returns also the work spent."
  (let ((types '()) (free '()) (masks '()) (work 0))
    (loop for (op . k) in consumers
          do (let ((from (nth k (op-args op))))
               (pushnew from types :test #'equal)
               (unless (and vocabulary (= 1 (op-arity op)) (fast-tables vocabulary (op-name op) 1))
                 (pushnew from free :test #'equal))))
    (when vocabulary
      (multiple-value-bind (wanted spent) (column-signature vocabulary target type)
        (setf work spent)
        (let ((n (length target)) (places (length wanted)))
          (dolist (from types)
            (unless (member from free :test #'equal)
              (let ((reach (make-array (* places 16) :initial-element 0)) (bit 0))
                (loop for (op) in consumers
                      do (when (and (= 1 (op-arity op)) (equal from (first (op-args op))))
                           (let ((tables (fast-tables vocabulary (op-name op) 1)))
                             (dotimes (i places)
                               (let ((want (svref wanted i)) (table (svref tables (floor i n))))
                                 (dotimes (a 16)
                                   (when (or (= want +other+) (logbitp want (svref table a)))
                                     (setf (svref reach (+ (* i 16) a))
                                           (logior (svref reach (+ (* i 16) a)) (ash 1 bit))))))))
                           (incf bit)))
                (push (cons from reach) masks)))))))
    (values (make-aim :types types :free free :masks masks) work)))

(defun aim-view (aim vocabulary op)
  "How the candidates of the operator OP are judged against AIM. :PUT-OFF: no operator takes
their type on to the target's. :KEEP: the tables can say nothing of them. Otherwise a pair, the
tables of OP and the masks for its result type, for LABELS-REACH-P."
  (let ((type (op-res op)))
    (cond ((not (member type (aim-types aim) :test #'equal)) :put-off)
          ((or (null vocabulary) (member type (aim-free aim) :test #'equal)) :keep)
          (t (let ((tables (fast-tables vocabulary (op-name op) (op-arity op)))
                   (reach (cdr (assoc type (aim-masks aim) :test #'equal))))
               (if (and tables reach) (cons tables reach) :keep))))))

(defun labels-reach-p (view signatures n)
  "True unless the tables say that no operator could take the result of the candidate to the
target's labels. VIEW is what AIM-VIEW gave for the candidate's operator, SIGNATURES the
signature of each argument class, N the number of rows. Returns also the table reads made."
  (declare (type fixnum n) (optimize (speed 2)))
  (let ((tables (car view)) (reach (cdr view)) (live -1) (i 0))
    (declare (type simple-vector tables reach) (type fixnum i))
    (dotimes (j (length tables) (values t i))
      (let ((table (svref tables j)))
        (declare (type simple-vector table))
        (dotimes (r n)
          (let ((key 0))
            (declare (type fixnum key))
            (dolist (s signatures)
              (setf key (+ (* 16 key) (the fixnum (svref (the simple-vector s) i)))))
            (let ((seen (svref table key)))
              (declare (type fixnum seen))
              (unless (= seen +any-label+)
                (let ((some 0) (base (* i 16)))
                  (declare (type fixnum base))
                  (loop while (plusp seen)
                        do (setf some (logior some (svref reach (+ base (1- (integer-length (logand seen (- seen)))))))
                                 seen (logand seen (1- seen))))
                  (setf live (logand live some))
                  (when (eql live 0) (return-from labels-reach-p (values nil (1+ i))))))))
          (incf i))))))

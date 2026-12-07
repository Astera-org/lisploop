(:name task-0000 :status :solved :verdict :sound :work 1015012 :program (zip_sub (reverse xs) xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1015013 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (zip_sub (reverse xs) xs) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 8637 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 159 :context 3 :spent 289 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0002 :status :solved :verdict :sound :work 1153759 :program (dec_all (dbl_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1153760 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dec_all (dbl_all xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 7848 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 169 :context 3 :spent 287 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0006 :status :solved :verdict :sound :work 129283 :program (tail (take3 ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 129286 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tail (take3 ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 6477 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (inc 1) wanted))
  (:row 4 :parent 0 :rows 16 :context 2 :spent 32616 :outcome 1
   :construct (= (tabulate (inc 1) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at ys (inc v0)) wanted))
  (:row 5 :parent 4 :rows 16 :context 2 :spent 11502 :outcome 1
   :construct (= (at ys ?j) wanted)
   :requirement (= (at ys ?j) wanted)
   :answer (= (at ys (inc v0)) wanted))
 ))
(:name task-0010 :status :solved :verdict :sound :work 244994 :program (at (neg_all xs) 1)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 244994 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (at (neg_all xs) 1) wanted))
 ))
(:name task-0012 :status :solved :verdict :sound :work 223796 :program (min_el (running_sum ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 223796 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (min_el (running_sum ys)) wanted))
 ))
(:name task-0015 :status :solved :verdict :sound :work 878657 :program (sq_all (filter_neg xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 878657 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sq_all (filter_neg xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 234782 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (filter_neg xs)) wanted))
 ))
(:name task-0020 :status :solved :verdict :sound :work 7894127 :program (dbl_all (shift1 (map_adj_add (filter_neg ys))))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 7894134 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dbl_all (shift1 (map_adj_add (filter_neg ys)))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 217866 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add (filter_neg ys))) wanted))
 ))
(:name task-0026 :status :solved :verdict :sound :work 12022330 :program (add_k (head ys) (sq_all (running_min ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 12022338 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (add_k (head ys) (sq_all (running_min ys))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 7457 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length ys) wanted))
  (:row 2 :parent 1 :rows 183 :context 3 :spent 305 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) ys) wanted))
 ))
(:name task-0028 :status :solved :verdict :sound :work 314996 :program (sum (neg_all (odds_idx xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 314996 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sum (neg_all (odds_idx xs))) wanted))
 ))
(:name task-0033 :status :solved :verdict :sound :work 4013374 :program (add_k (last ys) xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 4013375 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (add_k (last ys) xs) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 15645 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 168 :context 4 :spent 300 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
  (:row 3 :parent 1 :rows 228 :context 4 :spent 402 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) ys) wanted))
 ))
(:name task-0036 :status :solved :verdict :sound :work 191677 :program (dbl (count_pos xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 191677 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dbl (count_pos xs)) wanted))
 ))
(:name task-0039 :status :solved :verdict :sound :work 475077 :program (reverse (evens_idx xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 475077 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (reverse (evens_idx xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 130408 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (evens_idx xs)) wanted))
  (:row 10 :parent 1 :rows 30 :context 2 :spent 0 :outcome 1
   :construct (= (count_even (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (count_even (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (count_even (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0044 :status :solved :verdict :sound :work 7156112 :program (+ (count_pos ys) (head (dbl_all xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 7156112 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (+ (count_pos ys) (head (dbl_all xs))) wanted))
 ))
(:name task-0046 :status :solved :verdict :sound :work 41210804 :program (mul_k (head (zip_sub xs ys)) xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 41210819 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (mul_k (head (zip_sub xs ys)) xs) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 15128 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 190 :context 4 :spent 322 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
  (:row 3 :parent 1 :rows 200 :context 4 :spent 360 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) ys) wanted))
 ))
(:name task-0049 :status :solved :verdict :sound :work 4304938 :program (count_pos (cons (max_el ys) ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 4304945 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (count_pos (cons (max_el ys) ys)) wanted))
 ))
(:name task-0051 :status :solved :verdict :sound :work 139502 :program (count_even (running_sum ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 139502 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (count_even (running_sum ys)) wanted))
 ))
(:name task-0054 :status :solved :verdict :sound :work 645913 :program (dbl_all (filter_pos xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 645913 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dbl_all (filter_pos xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 138533 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (count_pos xs) wanted))
  (:row 2 :parent 1 :rows 157 :context 3 :spent 124016 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (count_pos xs)) xs) wanted))
 ))
(:name task-0056 :status :solved :verdict :sound :work 6157167 :program (- (max_el (abs_all ys)) (count_pos xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 6157167 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (- (max_el (abs_all ys)) (count_pos xs)) wanted))
 ))
(:name task-0059 :status :solved :verdict :sound :work 7329204 :program (inc_all (map_adj_add (take3 (running_sum xs))))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 7329211 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (inc_all (map_adj_add (take3 (running_sum xs)))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 246431 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add (take3 xs))) wanted))
 ))
(:name task-0062 :status :solved :verdict :sound :work 6002321 :program (filter_odd (mul_k (head xs) xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 6002328 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (filter_odd (mul_k (head xs) xs)) wanted))
 ))
(:name task-0066 :status :solved :verdict :sound :work 217208 :program (dec (count_even xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 217208 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dec (count_even xs)) wanted))
 ))
(:name task-0069 :status :solved :verdict :sound :work 251247 :program (neg (count_even ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 251247 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (neg (count_even ys)) wanted))
 ))
(:name task-0075 :status :solved :verdict :sound :work 990231 :program (running_max (map_adj_sub xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 990231 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (running_max (map_adj_sub xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 167184 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add xs)) wanted))
  (:row 6 :parent 1 :rows 33 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0078 :status :solved :verdict :sound :work 258549 :program (sq (sum xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 258549 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sq (sum xs)) wanted))
 ))
(:name task-0080 :status :solved :verdict :sound :work 9452177 :program (* (max_el xs) (min_el (filter_pos ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 9452191 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (* (max_el xs) (min_el (filter_pos ys))) wanted))
 ))
(:name task-0084 :status :solved :verdict :sound :work 968131 :program (dbl_all (init xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 968131 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dbl_all (init xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 174677 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add xs)) wanted))
  (:row 6 :parent 1 :rows 34 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0088 :status :solved :verdict :sound :work 1651413 :program (init (running_sum (running_max xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1651413 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (init (running_sum (running_max xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 208002 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add xs)) wanted))
  (:row 6 :parent 1 :rows 38 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0090 :status :solved :verdict :sound :work 1282654 :program (neg_all (running_min ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1282655 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (neg_all (running_min ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 7331 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length ys) wanted))
  (:row 2 :parent 1 :rows 176 :context 3 :spent 304 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) ys) wanted))
 ))
(:name task-0093 :status :solved :verdict :sound :work 533653 :program (zip_sub (running_sum xs) xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 533654 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (zip_sub (running_sum xs) xs) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 6678 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 124 :context 3 :spent 224 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0096 :status :solved :verdict :sound :work 218428 :program (filter_neg (inc_all ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 218428 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (filter_neg (inc_all ys)) wanted))
 ))
(:name task-0100 :status :solved :verdict :sound :work 5397807 :program (add_k (count_even xs) (dbl_all ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 5397808 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (add_k (count_even xs) (dbl_all ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 15309 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length ys) wanted))
  (:row 2 :parent 1 :rows 189 :context 4 :spent 552 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) xs) wanted))
  (:row 3 :parent 1 :rows 183 :context 4 :spent 556 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) ys) wanted))
 ))
(:name task-0103 :status :solved :verdict :sound :work 22413969 :program (sq_all (add_k (count_even ys) xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 22413977 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sq_all (add_k (count_even ys) xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 13992 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 198 :context 4 :spent 366 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
  (:row 3 :parent 1 :rows 143 :context 4 :spent 277 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) ys) wanted))
 ))
(:name task-0106 :status :solved :verdict :sound :work 904323 :program (sq_all (sq_all (filter_odd xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 904323 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sq_all (sq_all (filter_odd xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 177138 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (filter_odd xs)) wanted))
 ))
(:name task-0109 :status :solved :verdict :sound :work 438675 :program (dbl (count_pos (filter_even xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 438675 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dbl (count_pos (filter_even xs))) wanted))
 ))
(:name task-0113 :status :solved :verdict :sound :work 196485 :program (head (sq_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 196485 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (head (sq_all xs)) wanted))
 ))
(:name task-0115 :status :solved :verdict :sound :work 1016328 :program (+ (min_el xs) (max_el ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 1016328 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (+ (min_el xs) (max_el ys)) wanted))
 ))
(:name task-0118 :status :solved :verdict :sound :work 9363278 :program (count_even (take_n (last xs) ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 9363292 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (count_even (take_n (last xs) ys)) wanted))
 ))
(:name task-0124 :status :solved :verdict :sound :work 842909 :program (evens_idx (reverse (tail xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 842909 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (evens_idx (reverse (tail xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 164598 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (odds_idx xs)) wanted))
  (:row 10 :parent 1 :rows 34 :context 2 :spent 0 :outcome 1
   :construct (= (count_even (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (count_even (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (count_even (tabulate (length xs) (lambda (v0) (inc v0)))) wanted))
 ))
(:name task-0131 :status :unsolved :verdict :unsolved :work 50000000 :program nil
 :problems (
 ))
(:name task-0133 :status :solved :verdict :sound :work 1311195 :program (inc_all (map_adj_mul (drop2 ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1311195 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (inc_all (map_adj_mul (drop2 ys))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 279699 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add (drop2 ys))) wanted))
 ))
(:name task-0136 :status :solved :verdict :sound :work 4373524 :program (mul_k (count_pos ys) (dbl_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 4373525 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (mul_k (count_pos ys) (dbl_all xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 13796 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 175 :context 4 :spent 317 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
  (:row 3 :parent 1 :rows 170 :context 4 :spent 286 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) ys) wanted))
 ))
(:name task-0142 :status :solved :verdict :sound :work 836522 :program (filter_neg (drop2 (running_min xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 836522 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (filter_neg (drop2 (running_min xs))) wanted))
 ))
(:name task-0145 :status :solved :verdict :sound :work 881937 :program (sq_all (map_adj_mul (filter_even xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 881937 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sq_all (map_adj_mul (filter_even xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 129548 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (dec (count_even xs)) wanted))
 ))
(:name task-0148 :status :solved :verdict :sound :work 8533725 :program (count_pos (zip_sub xs (running_min ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 8533739 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (count_pos (zip_sub xs (running_min ys))) wanted))
 ))
(:name task-0153 :status :solved :verdict :sound :work 209799 :program (count_pos (dec_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 209799 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (count_pos (dec_all xs)) wanted))
 ))
(:name task-0156 :status :solved :verdict :sound :work 260163 :program (dbl_all (take2 ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 260163 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dbl_all (take2 ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 5440 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (inc 1) wanted))
  (:row 2 :parent 0 :rows 16 :context 2 :spent 241513 :outcome 1
   :construct (= (tabulate (inc 1) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at (dbl_all ys) v0) wanted))
 ))
(:name task-0159 :status :solved :verdict :sound :work 1291441 :program (max_el (zip_sub ys xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 1291441 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (max_el (zip_sub ys xs)) wanted))
 ))
(:name task-0161 :status :solved :verdict :sound :work 312962 :program (* (min_el xs) -4)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 312962 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (* (min_el xs) -4) wanted))
 ))
(:name task-0163 :status :solved :verdict :sound :work 1716968 :program (init (init (running_max xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1716968 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (init (init (running_max xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 244930 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (drop2 xs)) wanted))
  (:row 6 :parent 1 :rows 42 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 8 :parent 1 :rows 42 :context 2 :spent 0 :outcome 1
   :construct (= (max_el (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (max_el (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (max_el (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 9 :parent 1 :rows 42 :context 2 :spent 0 :outcome 1
   :construct (= (count_pos (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (count_pos (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (count_pos (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 11 :parent 0 :rows 26 :context 2 :spent 1039229 :outcome 1
   :construct (= (tabulate (length (drop2 xs)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at (running_max xs) v0) wanted))
 ))
(:name task-0166 :status :solved :verdict :sound :work 1244547 :program (- (last ys) (head xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 1244547 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (- (last ys) (head xs)) wanted))
 ))
(:name task-0181 :status :solved :verdict :sound :work 188655 :program (filter_odd xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 188656 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (filter_odd xs) wanted))
 ))
(:name task-0184 :status :solved :verdict :sound :work 1601162 :program (neg_all (init (running_max xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1601162 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (neg_all (init (running_max xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 193839 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add xs)) wanted))
  (:row 6 :parent 1 :rows 36 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0188 :status :underdetermined :verdict :underdetermined :work 6525437 :program nil
 :problems (
 ))
(:name task-0190 :status :solved :verdict :sound :work 1299099 :program (add_k (max_el xs) xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1299100 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (add_k (max_el xs) xs) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 8054 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 198 :context 3 :spent 342 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0193 :status :solved :verdict :sound :work 268480 :program (dbl (count_pos ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 268480 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dbl (count_pos ys)) wanted))
 ))
(:name task-0196 :status :solved :verdict :sound :work 3871438 :program (mul_k (length ys) (odds_idx xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 3871438 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (mul_k (length ys) (odds_idx xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 708095 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (odds_idx xs)) wanted))
  (:row 18 :parent 1 :rows 46 :context 3 :spent 0 :outcome 1
   :construct (= (count_even (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (count_even (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (count_even (tabulate (length xs) (lambda (v0) (inc v0)))) wanted))
  (:row 20 :parent 1 :rows 3 :context 1 :spent 3359 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (/ (length xs) (inc 1)) wanted))
 ))
(:name task-0204 :status :solved :verdict :sound :work 909106 :program (reverse (running_sum ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 909107 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (reverse (running_sum ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 6939 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length ys) wanted))
  (:row 2 :parent 1 :rows 161 :context 3 :spent 291 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) ys) wanted))
 ))
(:name task-0208 :status :solved :verdict :sound :work 1495751 :program (cons (count_even ys) (odds_idx ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1495751 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (cons (count_even ys) (odds_idx ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 262180 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (inc (length (odds_idx ys))) wanted))
 ))
(:name task-0210 :status :solved :verdict :sound :work 652475 :program (dec_all (take3 xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 652475 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dec_all (take3 xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 167879 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (take3 xs)) wanted))
 ))
(:name task-0214 :status :solved :verdict :sound :work 1333119 :program (running_sum (map_adj_add (filter_even xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1333119 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (running_sum (map_adj_add (filter_even xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 227500 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add (filter_even xs))) wanted))
 ))
(:name task-0216 :status :solved :verdict :sound :work 119106 :program (count_even xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 119107 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (count_even xs) wanted))
  (:row 1 :parent 0 :rows 147 :context 3 :spent 117023 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (count_even xs)) xs) wanted))
 ))
(:name task-0218 :status :solved :verdict :sound :work 417532 :program (min (length xs) (sum xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 417532 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (min (length xs) (sum xs)) wanted))
 ))
(:name task-0222 :status :solved :verdict :sound :work 394261 :program (filter_even (take2 ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 394264 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (filter_even (take2 ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 150724 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (count_even (take2 ys)) wanted))
  (:row 13 :parent 0 :rows 6 :context 2 :spent 159590 :outcome 1
   :construct (= (tabulate (count_even (take2 ys)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at (filter_even ys) v0) wanted))
 ))
(:name task-0225 :status :solved :verdict :sound :work 219987 :program (abs (sum xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 219987 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (abs (sum xs)) wanted))
 ))
(:name task-0228 :status :solved :verdict :sound :work 261822 :program (init (drop2 xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 261825 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (init (drop2 xs)) wanted))
 ))
(:name task-0231 :status :solved :verdict :sound :work 236321 :program (sum (dbl_all ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 236321 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sum (dbl_all ys)) wanted))
 ))
(:name task-0238 :status :solved :verdict :sound :work 1516020 :program (zip_add xs (inc_all (filter_odd xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1516020 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (zip_add xs (inc_all (filter_odd xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 222911 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (filter_odd xs)) wanted))
 ))
(:name task-0243 :status :solved :verdict :sound :work 187685 :program (map_adj_mul (take2 xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 187685 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (map_adj_mul (take2 xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 0 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= 1 wanted))
  (:row 2 :parent 0 :rows 8 :context 2 :spent 165100 :outcome 1
   :construct (= (tabulate 1 (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (head (map_adj_mul xs)) wanted))
 ))
(:name task-0245 :status :unsolved :verdict :unsolved :work 50000000 :program nil
 :problems (
  (:row 1 :parent 0 :rows 8 :context 1 :spent 12701521 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (count_pos (running_sum (evens_idx (shift1 (reverse xs))))) wanted))
 ))
(:name task-0247 :status :solved :verdict :sound :work 1478319 :program (neg_all (filter_pos (drop2 xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1478319 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (neg_all (filter_pos (drop2 xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 221046 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (count_pos (drop2 xs)) wanted))
 ))
(:name task-0249 :status :solved :verdict :sound :work 189401 :program (dec (sum ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 189401 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dec (sum ys)) wanted))
 ))
(:name task-0255 :status :solved :verdict :sound :work 1340758 :program (dbl_all (dbl_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1340759 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dbl_all (dbl_all xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 9032 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 188 :context 3 :spent 344 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0257 :status :solved :verdict :sound :work 3598360 :program (min (sum xs) (last (inc_all xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 3598367 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (min (sum xs) (last (inc_all xs))) wanted))
 ))
(:name task-0262 :status :solved :verdict :sound :work 416687 :program (dbl (inc (count_even ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 416687 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dbl (inc (count_even ys))) wanted))
 ))
(:name task-0264 :status :solved :verdict :sound :work 405329 :program (reverse (take2 xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 405329 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (reverse (take2 xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 5493 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (inc 1) wanted))
 ))
(:name task-0267 :status :solved :verdict :sound :work 876453 :program (sq_all (filter_odd xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 876453 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sq_all (filter_odd xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 222128 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (filter_odd xs)) wanted))
 ))
(:name task-0270 :status :solved :verdict :sound :work 117308 :program (inc (count_pos ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 117308 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (inc (count_pos ys)) wanted))
 ))
(:name task-0273 :status :solved :verdict :sound :work 223371 :program (min_el (abs_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 223371 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (min_el (abs_all xs)) wanted))
 ))
(:name task-0276 :status :solved :verdict :sound :work 181023 :program (count_pos (filter_odd ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 181023 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (count_pos (filter_odd ys)) wanted))
 ))
(:name task-0279 :status :solved :verdict :sound :work 125785 :program (last (sq_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 125785 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (last (sq_all xs)) wanted))
  (:row 1 :parent 0 :rows 170 :context 3 :spent 110579 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (sq v1)) xs) wanted))
 ))
(:name task-0285 :status :solved :verdict :sound :work 187637 :program (dbl (count_even xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 187638 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dbl (count_even xs)) wanted))
  (:row 10 :parent 0 :rows 4 :context 1 :spent 838 :outcome 1
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer (= (dbl (count_even xs)) wanted))
 ))
(:name task-0289 :status :underdetermined :verdict :underdetermined-with-a-fit :work 538282 :program (tabulate (count_even (take2 xs)) (lambda (v0) (at xs v0)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 538285 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (count_even (take2 xs)) (lambda (v0) (at xs v0))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 154068 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (count_even (take2 xs)) wanted))
  (:row 13 :parent 0 :rows 5 :context 2 :spent 371 :outcome 1
   :construct (= (tabulate (count_even (take2 xs)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at xs v0) wanted))
  (:row 14 :parent 13 :rows 5 :context 2 :spent 0 :outcome 1
   :construct (= (at xs ?j) wanted)
   :requirement (= (at xs ?j) wanted)
   :answer (= (at xs v0) wanted))
 ))
(:name task-0291 :status :solved :verdict :sound :work 428 :program (head xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 429 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (head xs) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 0 :outcome 1
   :construct (= (at xs ?j) wanted)
   :requirement (= (at xs ?j) wanted)
   :answer (= (at xs 0) wanted))
 ))
(:name task-0294 :status :solved :verdict :sound :work 252763 :program (tail xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 252764 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tail xs) wanted))
  (:row 6 :parent 1 :rows 39 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0297 :status :solved :verdict :sound :work 167172 :program (sq (count_pos xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 167172 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sq (count_pos xs)) wanted))
 ))
(:name task-0303 :status :solved :verdict :sound :work 230503 :program (filter_neg (tail ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 230506 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (filter_neg (tail ys)) wanted))
 ))
(:name task-0305 :status :solved :verdict :sound :work 964350 :program (filter_pos (map_adj_sub (filter_pos xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 964350 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (filter_pos (map_adj_sub (filter_pos xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 253645 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (count_pos (map_adj_sub (filter_pos xs))) wanted))
 ))
(:name task-0307 :status :solved :verdict :sound :work 7800566 :program (cons (inc (min_el xs)) ys)
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 7800566 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (cons (inc (min_el xs)) ys) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 645568 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (inc (length ys)) wanted))
  (:row 3 :parent 1 :rows 200 :context 4 :spent 277761 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 1 (lambda (v0 v1) (inc v0)) ys) wanted))
 ))
(:name task-0309 :status :solved :verdict :sound :work 720509 :program (filter_even (odds_idx xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 720512 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (filter_even (odds_idx xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 233050 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (count_even (odds_idx xs)) wanted))
 ))
(:name task-0313 :status :solved :verdict :sound :work 3081189 :program (take_n (count_even ys) (abs_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 3081189 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (take_n (count_even ys) (abs_all xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 664745 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (min (length xs) (count_even ys)) wanted))
  (:row 20 :parent 0 :rows 14 :context 3 :spent 1026135 :outcome 1
   :construct (= (tabulate (min (length xs) (count_even ys)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at (abs_all xs) v0) wanted))
 ))
(:name task-0315 :status :solved :verdict :sound :work 79003 :program (min_el (map_adj_add ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 79003 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (min_el (map_adj_add ys)) wanted))
 ))
(:name task-0318 :status :solved :verdict :sound :work 674937 :program (zip_mul xs (filter_pos xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 674937 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (zip_mul xs (filter_pos xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 141202 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (count_pos xs) wanted))
  (:row 2 :parent 1 :rows 152 :context 3 :spent 127991 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (count_pos xs)) xs) wanted))
 ))
(:name task-0321 :status :solved :verdict :sound :work 1274698 :program (running_sum (map_adj_add ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1274698 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (running_sum (map_adj_add ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 206605 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add ys)) wanted))
  (:row 6 :parent 1 :rows 37 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length ys) (lambda (v0) v0))) wanted))
 ))
(:name task-0324 :status :solved :verdict :sound :work 265234 :program (evens_idx (filter_pos ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 265237 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (evens_idx (filter_pos ys)) wanted))
 ))
(:name task-0327 :status :solved :verdict :sound :work 272662 :program (head (map_adj_mul ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 272662 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (head (map_adj_mul ys)) wanted))
 ))
(:name task-0330 :status :solved :verdict :sound :work 1011940 :program (dbl_all (neg_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1011942 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dbl_all (neg_all xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 7979 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 161 :context 3 :spent 283 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0332 :status :solved :verdict :sound :work 8183730 :program (neg_all (inc_all (shift1 (running_max ys))))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 8183731 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (neg_all (inc_all (shift1 (running_max ys)))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 7746 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length ys) wanted))
  (:row 2 :parent 1 :rows 188 :context 3 :spent 358 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) ys) wanted))
 ))
(:name task-0336 :status :solved :verdict :sound :work 333615 :program (take2 (running_max ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 333615 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (take2 (running_max ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 4993 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (inc 1) wanted))
  (:row 2 :parent 0 :rows 16 :context 2 :spent 314650 :outcome 1
   :construct (= (tabulate (inc 1) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at (running_max ys) v0) wanted))
 ))
(:name task-0342 :status :solved :verdict :sound :work 1377044 :program (init (running_sum xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1377044 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (init (running_sum xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 224830 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add xs)) wanted))
  (:row 6 :parent 1 :rows 40 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0344 :status :solved :verdict :sound :work 3963905 :program (neg (abs (min_el (running_sum xs))))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 3963912 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (neg (abs (min_el (running_sum xs)))) wanted))
 ))
(:name task-0346 :status :solved :verdict :sound :work 169291 :program (at (neg_all ys) 1)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 169291 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (at (neg_all ys) 1) wanted))
 ))
(:name task-0348 :status :solved :verdict :sound :work 1801309 :program (abs_all (init xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1801309 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (abs_all (init xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 276532 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add xs)) wanted))
  (:row 6 :parent 1 :rows 45 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0351 :status :solved :verdict :sound :work 337252 :program (reverse (take2 ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 337252 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (reverse (take2 ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 5090 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (inc 1) wanted))
 ))
(:name task-0353 :status :underdetermined :verdict :underdetermined-with-a-fit :work 5197688 :program (filter_pos (init (running_min (sq_all xs))))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 5197688 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (filter_pos (init (running_min (sq_all xs)))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 211634 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (dec (count_pos (abs_all xs))) wanted))
  (:row 11 :parent 0 :rows 24 :context 2 :spent 1288669 :outcome 1
   :construct (= (tabulate (dec (count_pos (abs_all xs))) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at (running_min (sq_all xs)) v0) wanted))
 ))
(:name task-0356 :status :solved :verdict :sound :work 9555357 :program (cons (length xs) (reverse (evens_idx xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 9555364 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (cons (length xs) (reverse (evens_idx xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 184429 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (inc (length (evens_idx xs))) wanted))
 ))
(:name task-0358 :status :solved :verdict :sound :work 2069 :program (dbl_all xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 2071 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dbl_all xs) wanted))
  (:row 2 :parent 1 :rows 193 :context 3 :spent 359 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0360 :status :solved :verdict :sound :work 1240701 :program (dbl_all (neg_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1240703 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dbl_all (neg_all xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 8920 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 188 :context 3 :spent 336 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0362 :status :solved :verdict :sound :work 3427489 :program (+ (last xs) (sq (min_el xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 3427489 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (+ (last xs) (sq (min_el xs))) wanted))
 ))
(:name task-0365 :status :underdetermined :verdict :underdetermined :work 9468229 :program nil
 :problems (
 ))
(:name task-0367 :status :solved :verdict :sound :work 1519644 :program (neg_all (reverse (running_max xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1519645 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (neg_all (reverse (running_max xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 7129 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 164 :context 3 :spent 312 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0372 :status :solved :verdict :sound :work 1399665 :program (mul_k (min_el xs) xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1399666 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (mul_k (min_el xs) xs) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 8058 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 200 :context 3 :spent 360 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0377 :status :solved :verdict :sound :work 7236217 :program (- (head xs) (max_el (sq_all ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 7236217 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (- (head xs) (max_el (sq_all ys))) wanted))
 ))
(:name task-0379 :status :solved :verdict :sound :work 1171434 :program (map_adj_add (shift1 (odds_idx xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1171434 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (map_adj_add (shift1 (odds_idx xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 240741 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add (odds_idx xs))) wanted))
 ))
(:name task-0382 :status :solved :verdict :sound :work 5435259 :program (add_k (head xs) (reverse ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 5435260 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (add_k (head xs) (reverse ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 15307 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length ys) wanted))
  (:row 2 :parent 1 :rows 193 :context 4 :spent 548 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) xs) wanted))
  (:row 3 :parent 1 :rows 178 :context 4 :spent 536 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) ys) wanted))
 ))
(:name task-0387 :status :solved :verdict :sound :work 1199512 :program (running_min (sq_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1199513 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (running_min (sq_all xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 7312 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 171 :context 3 :spent 329 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0391 :status :solved :verdict :sound :work 989545 :program (map_adj_sub (filter_pos (filter_odd xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 989545 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (map_adj_sub (filter_pos (filter_odd xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 240152 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (count_pos (tail (filter_odd xs))) wanted))
 ))
(:name task-0399 :status :solved :verdict :sound :work 1253119 :program (running_sum (sq_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1253120 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (running_sum (sq_all xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 7965 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 200 :context 3 :spent 352 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0402 :status :solved :verdict :sound :work 234903 :program (min_el (init ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 234903 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (min_el (init ys)) wanted))
 ))
(:name task-0405 :status :solved :verdict :sound :work 715922 :program (map_adj_sub (reverse xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 715922 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (map_adj_sub (reverse xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 140211 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add xs)) wanted))
  (:row 6 :parent 1 :rows 30 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0407 :status :solved :verdict :sound :work 237952 :program (length (filter_neg ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 237952 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (length (filter_neg ys)) wanted))
 ))
(:name task-0409 :status :solved :verdict :sound :work 436450 :program (sum (evens_idx (reverse xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 436450 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sum (evens_idx (reverse xs))) wanted))
 ))
(:name task-0411 :status :solved :verdict :sound :work 247346 :program (dec (min_el ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 247346 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dec (min_el ys)) wanted))
 ))
(:name task-0414 :status :solved :verdict :sound :work 167141 :program (last (dec_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 167141 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (last (dec_all xs)) wanted))
  (:row 1 :parent 0 :rows 202 :context 3 :spent 150214 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (dec v1)) xs) wanted))
 ))
(:name task-0418 :status :solved :verdict :sound :work 7484387 :program (cons (head ys) (shift1 xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 7484387 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (cons (head ys) (shift1 xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 607911 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (fold 1 (lambda (v0 v1) (inc v0)) xs) wanted))
  (:row 2 :parent 1 :rows 195 :context 4 :spent 264029 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 1 (lambda (v0 v1) (inc v0)) xs) wanted))
 ))
(:name task-0420 :status :solved :verdict :sound :work 175761 :program (max_el (map_adj_sub ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 175761 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (max_el (map_adj_sub ys)) wanted))
 ))
(:name task-0426 :status :solved :verdict :sound :work 271030 :program (filter_odd (drop2 xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 271033 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (filter_odd (drop2 xs)) wanted))
 ))
(:name task-0428 :status :underdetermined :verdict :underdetermined-with-a-fit :work 8506168 :program (map_adj_sub (filter_pos (abs_all (shift1 ys))))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 8506168 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (map_adj_sub (filter_pos (abs_all (shift1 ys)))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 339614 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (dec (count_pos (abs_all ys))) wanted))
 ))
(:name task-0432 :status :solved :verdict :sound :work 1397808 :program (map_adj_add (running_sum xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1397808 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (map_adj_add (running_sum xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 217603 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add xs)) wanted))
  (:row 6 :parent 1 :rows 39 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0434 :status :solved :verdict :impostor :work 24622245 :program (running_min (zip_mul ys (filter_even xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 24622259 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (running_min (zip_mul ys (filter_even xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 502769 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (fold 0 (lambda (v0 v1) (count_even xs)) xs) wanted))
  (:row 2 :parent 1 :rows 126 :context 4 :spent 195321 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (count_even xs)) xs) wanted))
  (:row 3 :parent 1 :rows 197 :context 4 :spent 306299 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (count_even xs)) ys) wanted))
 ))
(:name task-0438 :status :solved :verdict :sound :work 252292 :program (take_n (count_pos xs) xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 252295 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (take_n (count_pos xs) xs) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 158659 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (count_pos xs) wanted))
  (:row 2 :parent 1 :rows 173 :context 3 :spent 145046 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (count_pos xs)) xs) wanted))
  (:row 3 :parent 0 :rows 38 :context 2 :spent 32873 :outcome 1
   :construct (= (gather xs (where (length xs) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< v0 (count_pos xs)) wanted))
  (:row 5 :parent 0 :rows 17 :context 2 :spent 5969 :outcome 1
   :construct (= (tabulate (count_pos xs) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at xs v0) wanted))
  (:row 6 :parent 5 :rows 17 :context 2 :spent 0 :outcome 1
   :construct (= (at xs ?j) wanted)
   :requirement (= (at xs ?j) wanted)
   :answer (= (at xs v0) wanted))
 ))
(:name task-0440 :status :solved :verdict :sound :work 3779373 :program (+ (min_el xs) (abs (sum xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 3779373 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (+ (min_el xs) (abs (sum xs))) wanted))
 ))
(:name task-0442 :status :solved :verdict :impostor :work 6593160 :program (tabulate (max 0 (last xs)) (lambda (v0) (at (zip_sub xs ys) v0)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 6593160 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (max 0 (last xs)) (lambda (v0) (at (zip_sub xs ys) v0))) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 623794 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (max 0 (last xs)) wanted))
  (:row 20 :parent 0 :rows 4 :context 3 :spent 848305 :outcome 1
   :construct (= (tabulate (max 0 (last xs)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at (zip_sub xs ys) v0) wanted))
 ))
(:name task-0448 :status :solved :verdict :sound :work 772387 :program (map_adj_add (map_adj_add (map_adj_sub ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 772387 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (map_adj_add (map_adj_add (map_adj_sub ys))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 156443 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add (drop2 ys))) wanted))
 ))
(:name task-0451 :status :solved :verdict :sound :work 372342 :program (init (init xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 372345 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (init (init xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 257282 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (drop2 xs)) wanted))
  (:row 6 :parent 1 :rows 43 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 8 :parent 1 :rows 43 :context 2 :spent 0 :outcome 1
   :construct (= (max_el (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (max_el (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (max_el (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 9 :parent 1 :rows 43 :context 2 :spent 0 :outcome 1
   :construct (= (count_pos (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (count_pos (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (count_pos (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 13 :parent 0 :rows 27 :context 2 :spent 10204 :outcome 1
   :construct (= (tabulate (length (drop2 xs)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at xs v0) wanted))
  (:row 14 :parent 13 :rows 27 :context 2 :spent 0 :outcome 1
   :construct (= (at xs ?j) wanted)
   :requirement (= (at xs ?j) wanted)
   :answer (= (at xs v0) wanted))
 ))
(:name task-0458 :status :unsolved :verdict :unsolved :work 50000000 :program nil
 :problems (
  (:row 1 :parent 0 :rows 8 :context 2 :spent 713233 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (take2 (odds_idx ys))) wanted))
 ))
(:name task-0462 :status :solved :verdict :sound :work 867706 :program (running_min (drop2 ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 867706 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (running_min (drop2 ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 189251 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (drop2 ys)) wanted))
  (:row 6 :parent 1 :rows 36 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length ys) (lambda (v0) (dec v0)))) wanted))
  (:row 8 :parent 1 :rows 36 :context 2 :spent 0 :outcome 1
   :construct (= (max_el (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :requirement (= (max_el (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :answer (= (max_el (tabulate (length ys) (lambda (v0) (dec v0)))) wanted))
  (:row 9 :parent 1 :rows 36 :context 2 :spent 0 :outcome 1
   :construct (= (count_pos (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :requirement (= (count_pos (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :answer (= (count_pos (tabulate (length ys) (lambda (v0) (dec v0)))) wanted))
 ))
(:name task-0466 :status :solved :verdict :sound :work 4483795 :program (mul_k (sum xs) (reverse ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 4483796 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (mul_k (sum xs) (reverse ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 14662 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length ys) wanted))
  (:row 2 :parent 1 :rows 195 :context 4 :spent 578 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) xs) wanted))
  (:row 3 :parent 1 :rows 158 :context 4 :spent 452 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) ys) wanted))
 ))
(:name task-0469 :status :solved :verdict :sound :work 1601246 :program (inc_all (shift1 (map_adj_mul xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1601246 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (inc_all (shift1 (map_adj_mul xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 218200 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add xs)) wanted))
  (:row 6 :parent 1 :rows 39 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0471 :status :solved :verdict :sound :work 2674354 :program (odds_idx (zip_sub ys xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 2674354 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (odds_idx (zip_sub ys xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 605503 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (take2 (odds_idx ys))) wanted))
 ))
(:name task-0473 :status :unsolved :verdict :unsolved :work 50000000 :program nil
 :problems (
  (:row 1 :parent 0 :rows 8 :context 2 :spent 931727 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (zip_sub xs ys)) wanted))
 ))
(:name task-0475 :status :solved :verdict :sound :work 908952 :program (* (last ys) (min_el xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 908952 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (* (last ys) (min_el xs)) wanted))
 ))
(:name task-0483 :status :solved :verdict :sound :work 195455 :program (length (map_adj_add ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 195455 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (length (map_adj_add ys)) wanted))
  (:row 5 :parent 0 :rows 36 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length ys) (lambda (v0) v0))) wanted))
 ))
(:name task-0485 :status :solved :verdict :sound :work 7634763 :program (dbl_all (filter_pos (running_sum (evens_idx xs))))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 7634770 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dbl_all (filter_pos (running_sum (evens_idx xs)))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 177817 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (count_pos (take3 (map_adj_add xs))) wanted))
 ))
(:name task-0487 :status :solved :verdict :sound :work 7279407 :program (inc (max_el (zip_add xs ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 7279421 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (inc (max_el (zip_add xs ys))) wanted))
 ))
(:name task-0489 :status :solved :verdict :sound :work 1119930 :program (neg_all (shift1 xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1119931 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (neg_all (shift1 xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 7172 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 171 :context 3 :spent 289 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0491 :status :solved :verdict :sound :work 9574360 :program (mul_k (sum xs) (odds_idx (running_min xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 9574367 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (mul_k (sum xs) (odds_idx (running_min xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 169576 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (odds_idx xs)) wanted))
  (:row 10 :parent 1 :rows 35 :context 2 :spent 0 :outcome 1
   :construct (= (count_even (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (count_even (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (count_even (tabulate (length xs) (lambda (v0) (inc v0)))) wanted))
 ))
(:name task-0499 :status :solved :verdict :sound :work 1059829 :program (inc_all (init (take3 xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1059829 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (inc_all (init (take3 xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 248144 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add (take3 xs))) wanted))
  (:row 11 :parent 0 :rows 15 :context 2 :spent 415511 :outcome 1
   :construct (= (tabulate (length (map_adj_add (take3 xs))) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at (inc_all xs) v0) wanted))
 ))
(:name task-0504 :status :solved :verdict :sound :work 877016 :program (zip_add ys (filter_even xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 877016 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (zip_add ys (filter_even xs)) wanted))
 ))
(:name task-0510 :status :solved :verdict :sound :work 537181 :program (add_k (length xs) xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 537182 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (add_k (length xs) xs) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 5969 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 117 :context 3 :spent 223 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0512 :status :solved :verdict :sound :work 3031939 :program (- (min_el xs) (head (dbl_all xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 3031939 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (- (min_el xs) (head (dbl_all xs))) wanted))
 ))
(:name task-0515 :status :unsolved :verdict :unsolved :work 50000000 :program nil
 :problems (
  (:row 1 :parent 0 :rows 8 :context 1 :spent 243008 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (drop2 (drop2 xs))) wanted))
 ))
(:name task-0517 :status :solved :verdict :sound :work 1352653 :program (sq_all (reverse (tail xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1352653 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sq_all (reverse (tail xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 173281 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add xs)) wanted))
  (:row 6 :parent 1 :rows 34 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0522 :status :solved :verdict :sound :work 796372 :program (zip_add xs (drop2 ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 796372 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (zip_add xs (drop2 ys)) wanted))
 ))
(:name task-0525 :status :solved :verdict :sound :work 563142 :program (take2 (running_max xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 563142 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (take2 (running_max xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 6528 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (inc 1) wanted))
  (:row 2 :parent 0 :rows 16 :context 2 :spent 533526 :outcome 1
   :construct (= (tabulate (inc 1) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at (running_max xs) v0) wanted))
 ))
(:name task-0529 :status :solved :verdict :sound :work 212445 :program (max_el (map_adj_sub ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 212445 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (max_el (map_adj_sub ys)) wanted))
 ))
(:name task-0532 :status :solved :verdict :sound :work 4144944 :program (min_el (take_n (sum xs) xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 4144951 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (min_el (take_n (sum xs) xs)) wanted))
 ))
(:name task-0538 :status :solved :verdict :sound :work 868330 :program (map_adj_add (filter_even (tail ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 868330 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (map_adj_add (filter_even (tail ys))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 211751 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (count_even (drop2 (drop2 ys))) wanted))
 ))
(:name task-0541 :status :solved :verdict :sound :work 1068242 :program (min (sum xs) (head ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 1068242 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (min (sum xs) (head ys)) wanted))
 ))
(:name task-0544 :status :solved :verdict :sound :work 1368508 :program (add_k (max_el (drop2 xs)) xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1368509 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (add_k (max_el (drop2 xs)) xs) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 6870 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 156 :context 3 :spent 268 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0550 :status :solved :verdict :sound :work 1999774 :program (inc_all (neg_all (running_max ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1999775 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (inc_all (neg_all (running_max ys))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 8095 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length ys) wanted))
  (:row 2 :parent 1 :rows 203 :context 3 :spent 349 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) ys) wanted))
 ))
(:name task-0555 :status :solved :verdict :sound :work 404009 :program (dec_all (take2 xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 404009 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dec_all (take2 xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 6140 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (inc 1) wanted))
  (:row 2 :parent 0 :rows 16 :context 2 :spent 379998 :outcome 1
   :construct (= (tabulate (inc 1) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at (dec_all xs) v0) wanted))
 ))
(:name task-0558 :status :solved :verdict :sound :work 173759 :program (head (neg_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 173759 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (head (neg_all xs)) wanted))
 ))
(:name task-0560 :status :solved :verdict :sound :work 50000000 :program (neg (max (sum xs) (count_pos xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 50000014 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (neg (max (sum xs) (count_pos xs))) wanted))
 ))
(:name task-0566 :status :unsolved :verdict :unsolved :work 50000000 :program nil
 :problems (
  (:row 1 :parent 0 :rows 8 :context 1 :spent 260061 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (evens_idx xs)) wanted))
  (:row 10 :parent 1 :rows 44 :context 2 :spent 0 :outcome 1
   :construct (= (count_even (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (count_even (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (count_even (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0569 :status :solved :verdict :sound :work 6039845 :program (- (min_el ys) (dec (sum xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 6039845 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (- (min_el ys) (dec (sum xs))) wanted))
 ))
(:name task-0576 :status :solved :verdict :sound :work 712 :program (length xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 713 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (length xs) wanted))
  (:row 1 :parent 0 :rows 151 :context 3 :spent 277 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0579 :status :solved :verdict :sound :work 1103772 :program (sq_all (map_adj_mul xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1103772 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sq_all (map_adj_mul xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 191134 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add xs)) wanted))
  (:row 6 :parent 1 :rows 36 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0583 :status :solved :verdict :sound :work 881562 :program (dec_all (reverse (init xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 881562 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dec_all (reverse (init xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 126768 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add xs)) wanted))
  (:row 6 :parent 1 :rows 28 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0588 :status :solved :verdict :sound :work 173674 :program (odds_idx xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 173675 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (odds_idx xs) wanted))
  (:row 10 :parent 1 :rows 30 :context 2 :spent 0 :outcome 1
   :construct (= (count_even (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (count_even (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (count_even (tabulate (length xs) (lambda (v0) (inc v0)))) wanted))
 ))
(:name task-0590 :status :solved :verdict :sound :work 12731496 :program (filter_pos (abs_all (dec_all (running_min ys))))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 12731510 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (filter_pos (abs_all (dec_all (running_min ys)))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 1887385 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (count_pos (abs_all (dec_all (running_min ys)))) wanted))
 ))
(:name task-0593 :status :solved :verdict :sound :work 446415 :program (inc (dbl (count_pos xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 446415 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (inc (dbl (count_pos xs))) wanted))
 ))
(:name task-0597 :status :solved :verdict :sound :work 229081 :program (evens_idx (init ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 229084 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (evens_idx (init ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 134842 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (odds_idx ys)) wanted))
  (:row 10 :parent 1 :rows 30 :context 2 :spent 0 :outcome 1
   :construct (= (count_even (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :requirement (= (count_even (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :answer (= (count_even (tabulate (length ys) (lambda (v0) (inc v0)))) wanted))
  (:row 13 :parent 0 :rows 13 :context 2 :spent 26129 :outcome 1
   :construct (= (tabulate (length (odds_idx ys)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at ys (dbl v0)) wanted))
  (:row 14 :parent 13 :rows 13 :context 2 :spent 8834 :outcome 1
   :construct (= (at ys ?j) wanted)
   :requirement (= (at ys ?j) wanted)
   :answer (= (at ys (dbl v0)) wanted))
 ))
(:name task-0599 :status :solved :verdict :sound :work 4037997 :program (sq (length (map_adj_add (odds_idx xs))))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 4038004 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sq (length (map_adj_add (odds_idx xs)))) wanted))
 ))
(:name task-0601 :status :underdetermined :verdict :underdetermined-with-a-fit :work 327487 :program (last (dec_all (init xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 327487 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (last (dec_all (init xs))) wanted))
 ))
(:name task-0603 :status :solved :verdict :sound :work 242378 :program (filter_odd (odds_idx ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 242381 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (filter_odd (odds_idx ys)) wanted))
 ))
(:name task-0608 :status :solved :verdict :sound :work 185891 :program (length (map_adj_add xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 185891 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (length (map_adj_add xs)) wanted))
  (:row 5 :parent 0 :rows 35 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0611 :status :solved :verdict :sound :work 6837320 :program (neg_all (running_max (map_adj_sub (evens_idx ys))))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 6837327 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (neg_all (running_max (map_adj_sub (evens_idx ys)))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 208993 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add (evens_idx ys))) wanted))
 ))
(:name task-0615 :status :solved :verdict :sound :work 134681 :program (count_even xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 134682 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (count_even xs) wanted))
  (:row 1 :parent 0 :rows 151 :context 3 :spent 132368 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (count_even xs)) xs) wanted))
 ))
(:name task-0620 :status :solved :verdict :sound :work 403203 :program (+ (sum xs) (count_even xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 403203 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (+ (sum xs) (count_even xs)) wanted))
 ))
(:name task-0622 :status :solved :verdict :sound :work 417084 :program (max (sum ys) (count_even ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 417084 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (max (sum ys) (count_even ys)) wanted))
 ))
(:name task-0627 :status :solved :verdict :sound :work 248826 :program (count_pos (abs_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 248826 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (count_pos (abs_all xs)) wanted))
 ))
(:name task-0630 :status :solved :verdict :sound :work 234264 :program (mul_k 0 (drop2 xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 234264 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (mul_k 0 (drop2 xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 196663 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (drop2 xs)) wanted))
  (:row 6 :parent 1 :rows 38 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 8 :parent 1 :rows 38 :context 2 :spent 0 :outcome 1
   :construct (= (max_el (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (max_el (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (max_el (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 9 :parent 1 :rows 38 :context 2 :spent 0 :outcome 1
   :construct (= (count_pos (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (count_pos (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (count_pos (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 11 :parent 0 :rows 22 :context 2 :spent 0 :outcome 1
   :construct (= (tabulate (length (drop2 xs)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= 0 wanted))
 ))
(:name task-0632 :status :solved :verdict :sound :work 1297616 :program (neg_all (tail (evens_idx xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1297616 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (neg_all (tail (evens_idx xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 243691 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add (evens_idx xs))) wanted))
 ))
(:name task-0636 :status :solved :verdict :sound :work 948289 :program (zip_add xs (dbl_all ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 948289 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (zip_add xs (dbl_all ys)) wanted))
 ))
(:name task-0640 :status :solved :verdict :sound :work 444317 :program (sum (abs_all (evens_idx ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 444317 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sum (abs_all (evens_idx ys))) wanted))
 ))
(:name task-0643 :status :solved :verdict :sound :work 348921 :program (max_el (dec_all (filter_even ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 348921 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (max_el (dec_all (filter_even ys))) wanted))
 ))
(:name task-0646 :status :solved :verdict :sound :work 1034157 :program (map_adj_mul (map_adj_add (reverse xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1034157 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (map_adj_mul (map_adj_add (reverse xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 146462 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (drop2 xs)) wanted))
  (:row 6 :parent 1 :rows 30 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 8 :parent 1 :rows 30 :context 2 :spent 0 :outcome 1
   :construct (= (max_el (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (max_el (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (max_el (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 9 :parent 1 :rows 30 :context 2 :spent 0 :outcome 1
   :construct (= (count_pos (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (count_pos (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (count_pos (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
 ))
(:name task-0649 :status :solved :verdict :sound :work 37038750 :program (sq_all (map_adj_sub (zip_add xs ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 37038778 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sq_all (map_adj_sub (zip_add xs ys))) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 6076575 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add (zip_sub xs ys))) wanted))
 ))
(:name task-0651 :status :solved :verdict :sound :work 950208 :program (zip_mul xs (inc_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 950209 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (zip_mul xs (inc_all xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 7932 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 171 :context 3 :spent 313 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0657 :status :solved :verdict :sound :work 998722 :program (map_adj_mul (running_max xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 998722 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (map_adj_mul (running_max xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 169096 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add xs)) wanted))
  (:row 6 :parent 1 :rows 33 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0663 :status :solved :verdict :sound :work 268281 :program (filter_neg (odds_idx xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 268284 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (filter_neg (odds_idx xs)) wanted))
 ))
(:name task-0666 :status :solved :verdict :sound :work 145449 :program (sq (min_el xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 145449 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sq (min_el xs)) wanted))
 ))
(:name task-0669 :status :solved :verdict :sound :work 638288 :program (running_sum (odds_idx xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 638288 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (running_sum (odds_idx xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 174879 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (odds_idx xs)) wanted))
  (:row 10 :parent 1 :rows 34 :context 2 :spent 0 :outcome 1
   :construct (= (count_even (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (count_even (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (count_even (tabulate (length xs) (lambda (v0) (inc v0)))) wanted))
 ))
(:name task-0677 :status :solved :verdict :impostor :work 3093366 :program (tabulate (mod 1 (count_pos xs)) (lambda (v0) (max_el (map_adj_sub (filter_pos xs)))))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 3093366 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (mod 1 (count_pos xs)) (lambda (v0) (max_el (map_adj_sub (filter_pos xs))))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 198439 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (mod 1 (count_pos xs)) wanted))
  (:row 11 :parent 0 :rows 6 :context 2 :spent 342371 :outcome 1
   :construct (= (tabulate (mod 1 (count_pos xs)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (max_el (map_adj_sub (filter_pos xs))) wanted))
 ))
(:name task-0686 :status :unsolved :verdict :unsolved :work 50000000 :program nil
 :problems (
  (:row 1 :parent 0 :rows 8 :context 2 :spent 5137307 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (drop2 (zip_sub xs ys))) wanted))
 ))
(:name task-0691 :status :solved :verdict :sound :work 1367104 :program (dec_all (dec_all (map_adj_mul xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1367104 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dec_all (dec_all (map_adj_mul xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 188499 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add xs)) wanted))
  (:row 6 :parent 1 :rows 37 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0695 :status :unsolved :verdict :unsolved :work 50000000 :program nil
 :problems (
 ))
(:name task-0703 :status :solved :verdict :sound :work 1176938 :program (shift1 (shift1 (evens_idx xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1176938 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (shift1 (shift1 (evens_idx xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 202202 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (evens_idx xs)) wanted))
  (:row 10 :parent 1 :rows 37 :context 2 :spent 0 :outcome 1
   :construct (= (count_even (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (count_even (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (count_even (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0705 :status :solved :verdict :sound :work 748652 :program (take_n (count_even ys) xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 748657 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (take_n (count_even ys) xs) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 504133 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (count_even ys) wanted))
  (:row 2 :parent 1 :rows 162 :context 4 :spent 254162 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (count_even ys)) xs) wanted))
  (:row 3 :parent 1 :rows 142 :context 4 :spent 216104 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (count_even ys)) ys) wanted))
  (:row 4 :parent 0 :rows 36 :context 3 :spent 102200 :outcome 1
   :construct (= (gather xs (where (length xs) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< v0 (count_even ys)) wanted))
  (:row 6 :parent 0 :rows 19 :context 3 :spent 10643 :outcome 1
   :construct (= (tabulate (count_even ys) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at xs v0) wanted))
  (:row 7 :parent 6 :rows 19 :context 3 :spent 0 :outcome 1
   :construct (= (at xs ?j) wanted)
   :requirement (= (at xs ?j) wanted)
   :answer (= (at xs v0) wanted))
 ))
(:name task-0709 :status :solved :verdict :sound :work 1280883 :program (* (last ys) (min_el xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 1280883 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (* (last ys) (min_el xs)) wanted))
 ))
(:name task-0713 :status :solved :verdict :impostor :work 10232758 :program (min (max_el xs) (abs (max_el ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 10232772 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (min (max_el xs) (abs (max_el ys))) wanted))
 ))
(:name task-0715 :status :solved :verdict :sound :work 970117 :program (max (last xs) (max_el ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 970117 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (max (last xs) (max_el ys)) wanted))
 ))
(:name task-0720 :status :solved :verdict :sound :work 107958 :program (last (abs_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 107958 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (last (abs_all xs)) wanted))
  (:row 1 :parent 0 :rows 140 :context 3 :spent 92833 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (abs v1)) xs) wanted))
 ))
(:name task-0724 :status :solved :verdict :sound :work 1131713 :program (odds_idx (shift1 (running_min xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1131713 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (odds_idx (shift1 (running_min xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 193771 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (odds_idx xs)) wanted))
  (:row 10 :parent 1 :rows 36 :context 2 :spent 0 :outcome 1
   :construct (= (count_even (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (count_even (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (count_even (tabulate (length xs) (lambda (v0) (inc v0)))) wanted))
 ))
(:name task-0727 :status :solved :verdict :sound :work 1086281 :program (abs_all (tail xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1086281 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (abs_all (tail xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 190240 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add xs)) wanted))
  (:row 6 :parent 1 :rows 36 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0730 :status :solved :verdict :sound :work 805908 :program (dbl_all (take2 (running_min xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 805908 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dbl_all (take2 (running_min xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 5544 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (inc 1) wanted))
 ))
(:name task-0733 :status :solved :verdict :impostor :work 232657 :program (length (filter_odd (running_sum xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 232657 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (length (filter_odd (running_sum xs))) wanted))
 ))
(:name task-0736 :status :solved :verdict :sound :work 327743 :program (length (map_adj_add (evens_idx xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 327743 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (length (map_adj_add (evens_idx xs))) wanted))
 ))
(:name task-0742 :status :solved :verdict :sound :work 11954 :program (last xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 11954 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (last xs) wanted))
 ))
(:name task-0747 :status :solved :verdict :sound :work 122744 :program (last (dec_all ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 122744 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (last (dec_all ys)) wanted))
  (:row 1 :parent 0 :rows 161 :context 3 :spent 108651 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (dec v1)) ys) wanted))
 ))
(:name task-0751 :status :solved :verdict :impostor :work 158302 :program (last (neg_all ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 158302 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (last (neg_all ys)) wanted))
  (:row 1 :parent 0 :rows 196 :context 3 :spent 141175 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (neg v1)) ys) wanted))
 ))
(:name task-0754 :status :solved :verdict :sound :work 1466792 :program (zip_mul ys (dbl_all (map_adj_sub ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1466792 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (zip_mul ys (dbl_all (map_adj_sub ys))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 178139 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add ys)) wanted))
  (:row 6 :parent 1 :rows 35 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length ys) (lambda (v0) v0))) wanted))
 ))
(:name task-0759 :status :solved :verdict :sound :work 196475 :program (map_adj_sub (filter_neg xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 196475 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (map_adj_sub (filter_neg xs)) wanted))
 ))
(:name task-0763 :status :solved :verdict :sound :work 1006311 :program (zip_mul xs (neg_all (filter_even xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1006312 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (zip_mul xs (neg_all (filter_even xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 143756 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (count_even xs) wanted))
  (:row 2 :parent 1 :rows 150 :context 3 :spent 129954 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (count_even xs)) xs) wanted))
 ))
(:name task-0765 :status :solved :verdict :sound :work 1422144 :program (mul_k (last xs) xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1422145 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (mul_k (last xs) xs) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 8054 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 205 :context 3 :spent 351 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0768 :status :solved :verdict :sound :work 1167410 :program (zip_mul ys (inc_all ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1167411 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (zip_mul ys (inc_all ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 8292 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length ys) wanted))
  (:row 2 :parent 1 :rows 183 :context 3 :spent 337 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) ys) wanted))
 ))
(:name task-0771 :status :solved :verdict :sound :work 1082983 :program (add_k (last xs) xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1082984 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (add_k (last xs) xs) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 7586 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 178 :context 3 :spent 338 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0777 :status :solved :verdict :sound :work 1534844 :program (sq_all (dec_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1534845 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sq_all (dec_all xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 8260 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 210 :context 3 :spent 366 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0782 :status :solved :verdict :sound :work 3696590 :program (dbl (dbl (max_el (odds_idx xs))))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 3696590 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dbl (dbl (max_el (odds_idx xs)))) wanted))
 ))
(:name task-0786 :status :solved :verdict :sound :work 7922 :program (scan 1 (lambda (v0 v1) v0) xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 7923 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan 1 (lambda (v0 v1) v0) xs) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 6339 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 215 :context 3 :spent 373 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
  (:row 3 :parent 0 :rows 35 :context 3 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= ?step wanted)
   :answer (= v0 wanted))
  (:row 4 :parent 0 :rows 8 :context 1 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) v0) xs) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) v0) xs) wanted)
   :answer (= (scan 1 (lambda (v0 v1) v0) xs) wanted))
 ))
(:name task-0788 :status :unsolved :verdict :unsolved :work 50000000 :program nil
 :problems (
 ))
(:name task-0790 :status :solved :verdict :sound :work 376039 :program (last (dbl_all (abs_all xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 376039 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (last (dbl_all (abs_all xs))) wanted))
 ))
(:name task-0793 :status :solved :verdict :sound :work 881770 :program (filter_pos (inc_all (map_adj_add xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 881770 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (filter_pos (inc_all (map_adj_add xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 182615 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (count_pos (inc_all (map_adj_add xs))) wanted))
 ))
(:name task-0797 :status :solved :verdict :sound :work 3355458 :program (* (head xs) (last (sq_all xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 3355465 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (* (head xs) (last (sq_all xs))) wanted))
 ))
(:name task-0799 :status :solved :verdict :sound :work 1699682 :program (map_adj_mul (map_adj_sub (reverse xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1699683 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (map_adj_mul (map_adj_sub (reverse xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 257533 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (drop2 xs)) wanted))
  (:row 6 :parent 1 :rows 44 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 8 :parent 1 :rows 44 :context 2 :spent 0 :outcome 1
   :construct (= (max_el (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (max_el (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (max_el (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 9 :parent 1 :rows 44 :context 2 :spent 0 :outcome 1
   :construct (= (count_pos (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (count_pos (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (count_pos (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 11 :parent 1 :rows 4 :context 1 :spent 3025 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (dec (dec (length xs))) wanted))
 ))
(:name task-0802 :status :solved :verdict :sound :work 21008999 :program (sq_all (mul_k (last xs) ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 21009014 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sq_all (mul_k (last xs) ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 13260 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length ys) wanted))
  (:row 2 :parent 1 :rows 154 :context 4 :spent 464 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) xs) wanted))
  (:row 3 :parent 1 :rows 151 :context 4 :spent 448 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) ys) wanted))
 ))
(:name task-0805 :status :solved :verdict :sound :work 366431 :program (last (sq_all (inc_all xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 366431 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (last (sq_all (inc_all xs))) wanted))
 ))
(:name task-0807 :status :solved :verdict :sound :work 1148792 :program (shift1 (filter_odd xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1148792 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (shift1 (filter_odd xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 261940 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (filter_odd xs)) wanted))
 ))
(:name task-0815 :status :solved :verdict :sound :work 3575854 :program (last (map_adj_mul (inc_all (evens_idx xs))))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 3575861 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (last (map_adj_mul (inc_all (evens_idx xs)))) wanted))
 ))
(:name task-0819 :status :solved :verdict :sound :work 601074 :program (tail (running_max xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 601074 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tail (running_max xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 122566 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add xs)) wanted))
  (:row 6 :parent 1 :rows 28 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0821 :status :solved :verdict :sound :work 50000003 :program (filter_neg (odds_idx (add_k (head xs) xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 50000017 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (filter_neg (odds_idx (add_k (head xs) xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 115313 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (count_even (filter_neg xs)) wanted))
 ))
(:name task-0827 :status :solved :verdict :sound :work 8066873 :program (dec_all (shift1 (running_min (drop2 xs))))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 8066880 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dec_all (shift1 (running_min (drop2 xs)))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 186452 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (drop2 xs)) wanted))
  (:row 6 :parent 1 :rows 36 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 8 :parent 1 :rows 36 :context 2 :spent 0 :outcome 1
   :construct (= (max_el (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (max_el (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (max_el (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 9 :parent 1 :rows 36 :context 2 :spent 0 :outcome 1
   :construct (= (count_pos (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (count_pos (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (count_pos (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
 ))
(:name task-0830 :status :underdetermined :verdict :underdetermined-with-a-fit :work 479284 :program (head (dec_all (filter_odd ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 479284 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (head (dec_all (filter_odd ys))) wanted))
 ))
(:name task-0832 :status :solved :verdict :sound :work 424338 :program (sum (filter_odd (take2 xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 424338 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sum (filter_odd (take2 xs))) wanted))
 ))
(:name task-0838 :status :solved :verdict :sound :work 430 :program (head xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 431 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (head xs) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 0 :outcome 1
   :construct (= (at xs ?j) wanted)
   :requirement (= (at xs ?j) wanted)
   :answer (= (at xs 0) wanted))
 ))
(:name task-0840 :status :solved :verdict :sound :work 234957 :program (inc (max_el xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 234957 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (inc (max_el xs)) wanted))
 ))
(:name task-0842 :status :unsolved :verdict :unsolved :work 50000056 :program nil
 :problems (
 ))
(:name task-0844 :status :solved :verdict :sound :work 23097784 :program (map_adj_sub (zip_mul xs (filter_pos ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 23097798 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (map_adj_sub (zip_mul xs (filter_pos ys))) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 824474 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add (filter_pos ys))) wanted))
 ))
(:name task-0847 :status :solved :verdict :sound :work 26958597 :program (filter_pos (mul_k (sum ys) xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 26958625 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (filter_pos (mul_k (sum ys) xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 5212635 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (count_pos (mul_k (sum ys) xs)) wanted))
 ))
(:name task-0849 :status :solved :verdict :sound :work 851547 :program (zip_add ys (reverse xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 851547 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (zip_add ys (reverse xs)) wanted))
 ))
(:name task-0855 :status :solved :verdict :sound :work 859857 :program (take_n (sum xs) ys)
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 859863 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (take_n (sum xs) ys) wanted))
  (:row 17 :parent 1 :rows 35 :context 3 :spent 0 :outcome 1
   :construct (= (count_pos (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :requirement (= (count_pos (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :answer (= (count_pos (tabulate (length ys) (lambda (v0) (sum xs)))) wanted))
  (:row 20 :parent 0 :rows 35 :context 3 :spent 97904 :outcome 1
   :construct (= (gather ys (where (length ys) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< 0 (sum xs)) wanted))
  (:row 22 :parent 20 :rows 6 :context 1 :spent 135 :outcome 1
   :construct (= ?keep wanted)
   :requirement (= ?keep wanted)
   :answer (= (< 0 (sum xs)) wanted))
 ))
(:name task-0859 :status :solved :verdict :sound :work 603165 :program (drop2 (filter_pos (dec_all ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 603165 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (drop2 (filter_pos (dec_all ys))) wanted))
 ))
(:name task-0863 :status :unsolved :verdict :unsolved :work 50000000 :program nil
 :problems (
  (:row 1 :parent 0 :rows 8 :context 2 :spent 865808 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (filter_neg (init xs))) wanted))
 ))
(:name task-0866 :status :solved :verdict :sound :work 10183410 :program (* (count_pos ys) (neg (count_even xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 10183424 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (* (count_pos ys) (neg (count_even xs))) wanted))
 ))
(:name task-0869 :status :solved :verdict :sound :work 11308730 :program (max (sum xs) (dbl (count_even ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 11308744 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (max (sum xs) (dbl (count_even ys))) wanted))
 ))
(:name task-0873 :status :solved :verdict :sound :work 196558 :program (head (sq_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 196558 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (head (sq_all xs)) wanted))
 ))
(:name task-0877 :status :solved :verdict :sound :work 2466191 :program (cons (sq (sum xs)) xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 2466191 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (cons (sq (sum xs)) xs) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 151303 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (inc (length xs)) wanted))
  (:row 2 :parent 1 :rows 195 :context 3 :spent 142168 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 1 (lambda (v0 v1) (inc v0)) xs) wanted))
 ))
(:name task-0884 :status :unsolved :verdict :unsolved :work 50000000 :program nil
 :problems (
 ))
(:name task-0887 :status :solved :verdict :sound :work 6350943 :program (neg_all (take3 (running_sum (running_max xs))))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 6350950 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (neg_all (take3 (running_sum (running_max xs)))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 146044 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (take3 xs)) wanted))
 ))
(:name task-0891 :status :solved :verdict :sound :work 729106 :program (dbl_all (filter_neg xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 729106 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dbl_all (filter_neg xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 163610 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (filter_neg xs)) wanted))
 ))
(:name task-0893 :status :underdetermined :verdict :underdetermined-with-a-fit :work 32319141 :program (take_n (last (map_adj_add xs)) (abs_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 32319155 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (take_n (last (map_adj_add xs)) (abs_all xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 5798188 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (min (length xs) (count_even (running_min ys))) wanted))
  (:row 20 :parent 0 :rows 20 :context 3 :spent 2310400 :outcome 1
   :construct (= (tabulate (min (length xs) (count_even (running_min ys))) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at (abs_all xs) v0) wanted))
 ))
(:name task-0896 :status :solved :verdict :sound :work 6437145 :program (+ (count_even xs) (last (sq_all ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 6437145 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (+ (count_even xs) (last (sq_all ys))) wanted))
 ))
(:name task-0898 :status :solved :verdict :sound :work 1141265 :program (max (min_el xs) (max_el ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 1141265 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (max (min_el xs) (max_el ys)) wanted))
 ))
(:name task-0903 :status :solved :verdict :sound :work 247728 :program (evens_idx (evens_idx xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 247731 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (evens_idx (evens_idx xs)) wanted))
 ))
(:name task-0908 :status :underdetermined :verdict :underdetermined-with-a-fit :work 4091011 :program (sum (init (running_max (filter_even ys))))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 4091018 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sum (init (running_max (filter_even ys)))) wanted))
 ))
(:name task-0910 :status :solved :verdict :sound :work 901 :program (length ys)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 902 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (length ys) wanted))
  (:row 1 :parent 0 :rows 205 :context 3 :spent 367 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) ys) wanted))
 ))
(:name task-0912 :status :solved :verdict :sound :work 1127528 :program (neg_all (init xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1127528 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (neg_all (init xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 188194 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add xs)) wanted))
  (:row 6 :parent 1 :rows 35 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-0918 :status :solved :verdict :sound :work 961889 :program (inc_all (dbl_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 961890 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (inc_all (dbl_all xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 7954 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 156 :context 3 :spent 276 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0923 :status :unsolved :verdict :unsolved :work 50000000 :program nil
 :problems (
  (:row 1 :parent 0 :rows 8 :context 1 :spent 258285 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add (evens_idx xs))) wanted))
 ))
(:name task-0927 :status :solved :verdict :sound :work 1122573 :program (running_max (reverse xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1122574 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (running_max (reverse xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 7263 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 173 :context 3 :spent 307 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-0929 :status :solved :verdict :sound :work 3128530 :program (dec (sq (sq (length xs))))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 3128537 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dec (sq (sq (length xs)))) wanted))
 ))
(:name task-0931 :status :solved :verdict :sound :work 381595 :program (dec (neg (max_el xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 381595 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dec (neg (max_el xs))) wanted))
 ))
(:name task-0937 :status :solved :verdict :sound :work 10512765 :program (count_pos (zip_sub (filter_even xs) ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 10512779 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (count_pos (zip_sub (filter_even xs) ys)) wanted))
 ))
(:name task-0939 :status :solved :verdict :sound :work 700034 :program (abs_all (filter_neg ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 700034 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (abs_all (filter_neg ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 172538 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (filter_neg ys)) wanted))
 ))
(:name task-0942 :status :solved :verdict :sound :work 202983 :program (count_even (tail ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 202983 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (count_even (tail ys)) wanted))
 ))
(:name task-0947 :status :solved :verdict :sound :work 9754306 :program (mul_k (count_even ys) (dbl_all (map_adj_add ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 9754313 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (mul_k (count_even ys) (dbl_all (map_adj_add ys))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 187405 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add ys)) wanted))
  (:row 6 :parent 1 :rows 36 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length ys) (lambda (v0) v0))) wanted))
 ))
(:name task-0949 :status :underdetermined :verdict :underdetermined-with-a-fit :work 325907 :program (count_pos (tail (take3 ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 325907 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (count_pos (tail (take3 ys))) wanted))
 ))
(:name task-0951 :status :solved :verdict :sound :work 1089981 :program (sq_all (running_min ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1089982 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sq_all (running_min ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 7313 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length ys) wanted))
  (:row 2 :parent 1 :rows 178 :context 3 :spent 298 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) ys) wanted))
 ))
(:name task-0953 :status :unsolved :verdict :unsolved :work 50000000 :program nil
 :problems (
 ))
(:name task-0956 :status :underdetermined :verdict :underdetermined-with-a-fit :work 7552659 :program (inc_all (filter_odd (reverse (running_sum xs))))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 7552666 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (inc_all (filter_odd (reverse (running_sum xs)))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 244297 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (filter_odd (running_sum xs))) wanted))
 ))
(:name task-0958 :status :underdetermined :verdict :underdetermined-with-a-fit :work 409604 :program (dec (neg (min_el xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 409604 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dec (neg (min_el xs))) wanted))
 ))
(:name task-0961 :status :solved :verdict :sound :work 1658534 :program (add_k (min_el xs) (drop2 xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1658534 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (add_k (min_el xs) (drop2 xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 246228 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (drop2 xs)) wanted))
  (:row 6 :parent 1 :rows 43 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 8 :parent 1 :rows 43 :context 2 :spent 0 :outcome 1
   :construct (= (max_el (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (max_el (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (max_el (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 9 :parent 1 :rows 43 :context 2 :spent 0 :outcome 1
   :construct (= (count_pos (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (count_pos (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (count_pos (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
 ))
(:name task-0964 :status :solved :verdict :sound :work 692091 :program (filter_even (running_max (running_min ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 692092 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (filter_even (running_max (running_min ys))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 254764 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (count_even (running_max (running_min ys))) wanted))
  (:row 10 :parent 1 :rows 35 :context 2 :spent 0 :outcome 1
   :construct (= (count_even (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :requirement (= (count_even (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :answer (= (count_even (tabulate (length ys) (lambda (v0) (head ys)))) wanted))
  (:row 11 :parent 0 :rows 17 :context 2 :spent 1027 :outcome 1
   :construct (= (tabulate (count_even (running_max (running_min ys))) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (head ys) wanted))
  (:row 12 :parent 11 :rows 17 :context 2 :spent 0 :outcome 1
   :construct (= (at ys ?j) wanted)
   :requirement (= (at ys ?j) wanted)
   :answer (= (at ys 0) wanted))
  (:row 14 :parent 13 :rows 4 :context 1 :spent 0 :outcome 1
   :construct (= (at ys ?j) wanted)
   :requirement (= (at ys ?j) wanted)
   :answer (= (at ys 0) wanted))
 ))
(:name task-0966 :status :solved :verdict :sound :work 268248 :program (drop2 (evens_idx ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 268251 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (drop2 (evens_idx ys)) wanted))
 ))
(:name task-0969 :status :solved :verdict :sound :work 1860135 :program (cons (head xs) xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1860135 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (cons (head xs) xs) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 145214 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (inc (length xs)) wanted))
  (:row 2 :parent 1 :rows 190 :context 3 :spent 137878 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 1 (lambda (v0 v1) (inc v0)) xs) wanted))
 ))
(:name task-0972 :status :solved :verdict :sound :work 310940 :program (filter_odd (tail xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 310943 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (filter_odd (tail xs)) wanted))
 ))
(:name task-0975 :status :solved :verdict :sound :work 789328 :program (abs_all (take3 xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 789328 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (abs_all (take3 xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 202786 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (take3 xs)) wanted))
 ))
(:name task-0977 :status :solved :verdict :sound :work 10096967 :program (map_adj_sub (abs_all (shift1 (map_adj_sub ys))))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 10096974 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (map_adj_sub (abs_all (shift1 (map_adj_sub ys)))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 226999 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (drop2 ys)) wanted))
  (:row 6 :parent 1 :rows 40 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length ys) (lambda (v0) (dec v0)))) wanted))
  (:row 8 :parent 1 :rows 40 :context 2 :spent 0 :outcome 1
   :construct (= (max_el (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :requirement (= (max_el (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :answer (= (max_el (tabulate (length ys) (lambda (v0) (dec v0)))) wanted))
  (:row 9 :parent 1 :rows 40 :context 2 :spent 0 :outcome 1
   :construct (= (count_pos (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :requirement (= (count_pos (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :answer (= (count_pos (tabulate (length ys) (lambda (v0) (dec v0)))) wanted))
 ))
(:name task-0980 :status :solved :verdict :sound :work 3659720 :program (* (count_even xs) (head (sq_all xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 3659727 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (* (count_even xs) (head (sq_all xs))) wanted))
 ))
(:name task-0984 :status :solved :verdict :sound :work 132848 :program (dbl (max_el xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 132848 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dbl (max_el xs)) wanted))
 ))
(:name task-0987 :status :solved :verdict :sound :work 527032 :program (take2 (running_max xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 527032 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (take2 (running_max xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 6356 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (inc 1) wanted))
  (:row 2 :parent 0 :rows 16 :context 2 :spent 495478 :outcome 1
   :construct (= (tabulate (inc 1) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at (running_max xs) v0) wanted))
 ))
(:name task-0989 :status :solved :verdict :sound :work 392061 :program (sq (inc (sum ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 392061 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sq (inc (sum ys))) wanted))
 ))
(:name task-0993 :status :solved :verdict :sound :work 196993 :program (last (map_adj_mul xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 196993 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (last (map_adj_mul xs)) wanted))
 ))
(:name task-0995 :status :solved :verdict :sound :work 1170839 :program (min (sum xs) (count_pos ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 1170839 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (min (sum xs) (count_pos ys)) wanted))
 ))
(:name task-0998 :status :solved :verdict :sound :work 205657 :program (length (drop2 xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 205657 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (length (drop2 xs)) wanted))
  (:row 5 :parent 0 :rows 36 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 7 :parent 0 :rows 36 :context 2 :spent 0 :outcome 1
   :construct (= (max_el (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (max_el (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (max_el (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 8 :parent 0 :rows 36 :context 2 :spent 0 :outcome 1
   :construct (= (count_pos (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (count_pos (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (count_pos (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
 ))
(:name task-1000 :status :solved :verdict :sound :work 3518717 :program (mul_k (max_el xs) ys)
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 3518718 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (mul_k (max_el xs) ys) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 14481 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length ys) wanted))
  (:row 2 :parent 1 :rows 165 :context 4 :spent 496 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) xs) wanted))
  (:row 3 :parent 1 :rows 171 :context 4 :spent 538 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) ys) wanted))
 ))
(:name task-1003 :status :solved :verdict :sound :work 1857210 :program (take_n (head ys) (inc_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 1857210 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (take_n (head ys) (inc_all xs)) wanted))
 ))
(:name task-1009 :status :solved :verdict :sound :work 358487 :program (max (sum xs) (count_even xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 358487 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (max (sum xs) (count_even xs)) wanted))
 ))
(:name task-1013 :status :solved :verdict :sound :work 50000004 :program (mul_k (count_pos xs) (running_min (reverse ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 50000019 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (mul_k (count_pos xs) (running_min (reverse ys))) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 17502 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length ys) wanted))
  (:row 2 :parent 1 :rows 245 :context 4 :spent 696 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) xs) wanted))
  (:row 3 :parent 1 :rows 210 :context 4 :spent 616 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) ys) wanted))
 ))
(:name task-1017 :status :solved :verdict :sound :work 137652 :program (count_pos (inc_all ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 137652 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (count_pos (inc_all ys)) wanted))
 ))
(:name task-1022 :status :unsolved :verdict :unsolved :work 50000000 :program nil
 :problems (
  (:row 1 :parent 0 :rows 8 :context 1 :spent 6693 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (inc 1) wanted))
 ))
(:name task-1024 :status :solved :verdict :sound :work 36196524 :program (filter_even (map_adj_sub (zip_sub ys xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 36196552 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (filter_even (map_adj_sub (zip_sub ys xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 7954831 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (count_even (map_adj_add (zip_sub xs ys))) wanted))
 ))
(:name task-1026 :status :solved :verdict :sound :work 4288243 :program (cons (last xs) ys)
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 4288243 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (cons (last xs) ys) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 465758 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (inc (length ys)) wanted))
  (:row 3 :parent 1 :rows 180 :context 4 :spent 212533 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 1 (lambda (v0 v1) (inc v0)) ys) wanted))
 ))
(:name task-1028 :status :solved :verdict :sound :work 6090646 :program (+ (min_el xs) (head (sq_all ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 6090646 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (+ (min_el xs) (head (sq_all ys))) wanted))
 ))
(:name task-1030 :status :solved :verdict :sound :work 4678204 :program (zip_sub (shift1 xs) (inc_all ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 4678204 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (zip_sub (shift1 xs) (inc_all ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 745868 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (zip_sub xs ys)) wanted))
 ))
(:name task-1033 :status :solved :verdict :sound :work 177686 :program (last (sq_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 177686 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (last (sq_all xs)) wanted))
  (:row 1 :parent 0 :rows 205 :context 3 :spent 160756 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (sq v1)) xs) wanted))
 ))
(:name task-1035 :status :solved :verdict :sound :work 206126 :program (head (filter_odd xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 206126 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (head (filter_odd xs)) wanted))
 ))
(:name task-1039 :status :solved :verdict :sound :work 860 :program (length xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 861 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (length xs) wanted))
  (:row 1 :parent 0 :rows 220 :context 3 :spent 380 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-1041 :status :solved :verdict :sound :work 170907 :program (map_adj_sub xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 170907 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (map_adj_sub xs) wanted))
  (:row 6 :parent 1 :rows 34 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-1047 :status :solved :verdict :sound :work 215981 :program (dbl (min_el ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 215981 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dbl (min_el ys)) wanted))
 ))
(:name task-1050 :status :solved :verdict :sound :work 938237 :program (running_min (filter_neg xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 938237 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (running_min (filter_neg xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 226420 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (filter_neg xs)) wanted))
 ))
(:name task-1053 :status :solved :verdict :sound :work 143306 :program (last (neg_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 143306 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (last (neg_all xs)) wanted))
  (:row 1 :parent 0 :rows 185 :context 3 :spent 126967 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (neg v1)) xs) wanted))
 ))
(:name task-1056 :status :solved :verdict :sound :work 686569 :program (zip_sub (abs_all ys) xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 686569 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (zip_sub (abs_all ys) xs) wanted))
 ))
(:name task-1060 :status :solved :verdict :sound :work 223174 :program (length (map_adj_add xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 223174 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (length (map_adj_add xs)) wanted))
  (:row 5 :parent 0 :rows 39 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-1065 :status :solved :verdict :sound :work 3430137 :program (zip_mul xs (take3 ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 3430137 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (zip_mul xs (take3 ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 894494 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (take3 xs)) wanted))
 ))
(:name task-1068 :status :solved :verdict :sound :work 210473 :program (dec (min_el ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 210473 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dec (min_el ys)) wanted))
 ))
(:name task-1070 :status :solved :verdict :sound :work 1848062 :program (sq_all (map_adj_add (init xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1848062 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sq_all (map_adj_add (init xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 277035 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (drop2 xs)) wanted))
  (:row 6 :parent 1 :rows 46 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 8 :parent 1 :rows 46 :context 2 :spent 0 :outcome 1
   :construct (= (max_el (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (max_el (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (max_el (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
  (:row 9 :parent 1 :rows 46 :context 2 :spent 0 :outcome 1
   :construct (= (count_pos (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (count_pos (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (count_pos (tabulate (length xs) (lambda (v0) (dec v0)))) wanted))
 ))
(:name task-1072 :status :solved :verdict :sound :work 1215806 :program (zip_sub (dbl_all xs) (shift1 xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1215807 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (zip_sub (dbl_all xs) (shift1 xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 6783 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 158 :context 3 :spent 278 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))
(:name task-1075 :status :solved :verdict :sound :work 421495 :program (last (dbl_all (abs_all xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 421495 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (last (dbl_all (abs_all xs))) wanted))
 ))
(:name task-1077 :status :solved :verdict :sound :work 1079136 :program (dec_all (odds_idx ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1079136 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dec_all (odds_idx ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 287398 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (odds_idx ys)) wanted))
  (:row 10 :parent 1 :rows 47 :context 2 :spent 0 :outcome 1
   :construct (= (count_even (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :requirement (= (count_even (tabulate (length ys) (lambda (v0) ?e))) wanted)
   :answer (= (count_even (tabulate (length ys) (lambda (v0) (inc v0)))) wanted))
 ))
(:name task-1081 :status :solved :verdict :sound :work 636281 :program (dbl_all (running_min (map_adj_sub xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 636281 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dbl_all (running_min (map_adj_sub xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 94855 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add xs)) wanted))
  (:row 6 :parent 1 :rows 24 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-1087 :status :solved :verdict :sound :work 9310435 :program (filter_even (zip_mul xs (shift1 xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 9310449 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (filter_even (zip_mul xs (shift1 xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 1537116 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (count_even (zip_mul xs (shift1 xs))) wanted))
 ))
(:name task-1089 :status :solved :verdict :sound :work 875382 :program (take_n (sum ys) xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 875386 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (take_n (sum ys) xs) wanted))
  (:row 20 :parent 0 :rows 33 :context 3 :spent 97530 :outcome 1
   :construct (= (gather xs (where (length xs) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< v0 (sum ys)) wanted))
 ))
(:name task-1091 :status :solved :verdict :sound :work 5668969 :program (* (sum ys) (at xs 1))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 5668969 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (* (sum ys) (at xs 1)) wanted))
 ))
(:name task-1095 :status :solved :verdict :sound :work 1336733 :program (running_sum (abs_all ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1336734 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (running_sum (abs_all ys)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 7528 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length ys) wanted))
  (:row 2 :parent 1 :rows 181 :context 3 :spent 319 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) ys) wanted))
 ))
(:name task-1099 :status :solved :verdict :sound :work 6602867 :program (reverse (zip_add ys (filter_odd ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 6602874 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (reverse (zip_add ys (filter_odd ys))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 137679 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (filter_odd ys)) wanted))
 ))
(:name task-1101 :status :solved :verdict :sound :work 235216 :program (head (abs_all xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 235216 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (head (abs_all xs)) wanted))
 ))
(:name task-1109 :status :solved :verdict :sound :work 9751715 :program (max (last xs) (sum (dbl_all ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 9751729 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (max (last xs) (sum (dbl_all ys))) wanted))
 ))
(:name task-1113 :status :solved :verdict :sound :work 93385 :program (inc (length xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 93385 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (inc (length xs)) wanted))
  (:row 1 :parent 0 :rows 145 :context 3 :spent 80016 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 1 (lambda (v0 v1) (inc v0)) xs) wanted))
 ))
(:name task-1116 :status :solved :verdict :sound :work 1250805 :program (sq_all (init xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1250805 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (sq_all (init xs)) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 212878 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add xs)) wanted))
  (:row 6 :parent 1 :rows 39 :context 2 :spent 0 :outcome 1
   :construct (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (last (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (last (tabulate (length xs) (lambda (v0) v0))) wanted))
 ))
(:name task-1118 :status :solved :verdict :sound :work 157298 :program (head (filter_pos xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 157298 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (head (filter_pos xs)) wanted))
 ))
(:name task-1120 :status :solved :verdict :sound :work 181509 :program (head (map_adj_mul ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 181509 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (head (map_adj_mul ys)) wanted))
 ))
(:name task-1127 :status :unsolved :verdict :unsolved :work 50000000 :program nil
 :problems (
  (:row 1 :parent 0 :rows 8 :context 2 :spent 3922011 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (zip_sub ys (map_adj_add xs))) wanted))
 ))
(:name task-1129 :status :solved :verdict :sound :work 775140 :program (take_n (head xs) (map_adj_add xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 775140 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (take_n (head xs) (map_adj_add xs)) wanted))
 ))
(:name task-1134 :status :solved :verdict :sound :work 196715 :program (inc (sum xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 196715 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (inc (sum xs)) wanted))
 ))
(:name task-1142 :status :solved :verdict :sound :work 7952542 :program (tabulate (length (take2 (filter_even xs))) (lambda (v0) (at (zip_sub xs ys) v0)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 7952542 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (length (take2 (filter_even xs))) (lambda (v0) (at (zip_sub xs ys) v0))) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 760542 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (take2 (filter_even xs))) wanted))
  (:row 20 :parent 0 :rows 14 :context 3 :spent 2038890 :outcome 1
   :construct (= (tabulate (length (take2 (filter_even xs))) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at (zip_sub xs ys) v0) wanted))
 ))
(:name task-1144 :status :solved :verdict :sound :work 2968171 :program (zip_mul xs (inc_all (take2 ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 2968171 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (zip_mul xs (inc_all (take2 ys))) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 10579 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (inc 1) wanted))
 ))
(:name task-1148 :status :solved :verdict :sound :work 5445661 :program (- (head (neg_all ys)) (min_el xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 5445661 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (- (head (neg_all ys)) (min_el xs)) wanted))
 ))
(:name task-1151 :status :underdetermined :verdict :underdetermined-with-a-fit :work 324671 :program (head (drop2 (filter_odd ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 324671 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (head (drop2 (filter_odd ys))) wanted))
 ))
(:name task-1154 :status :solved :verdict :sound :work 10443235 :program (inc_all (map_adj_sub (map_adj_sub (init ys))))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 10443242 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (inc_all (map_adj_sub (map_adj_sub (init ys)))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 346399 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (map_adj_add (drop2 ys))) wanted))
 ))
(:name task-1157 :status :solved :verdict :sound :work 5696727 :program (- (head xs) (sum (inc_all ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 5696727 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (- (head xs) (sum (inc_all ys))) wanted))
 ))
(:name task-1163 :status :solved :verdict :sound :work 3699496 :program (dbl (abs (sum (running_sum xs))))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 3699503 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (dbl (abs (sum (running_sum xs)))) wanted))
 ))
(:name task-1165 :status :solved :verdict :sound :work 411844 :program (* (max_el xs) (count_even xs))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 411844 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (* (max_el xs) (count_even xs)) wanted))
 ))
(:name task-1170 :status :solved :verdict :sound :work 223315 :program (count_even (map_adj_add ys))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 223315 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (count_even (map_adj_add ys)) wanted))
 ))
(:name task-1177 :status :solved :verdict :sound :work 3177330 :program (mul_k (length xs) ys)
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 3177331 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (mul_k (length xs) ys) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 13341 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length ys) wanted))
  (:row 2 :parent 1 :rows 139 :context 4 :spent 424 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) xs) wanted))
  (:row 3 :parent 1 :rows 157 :context 4 :spent 440 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) ys) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length ys)) ys) wanted))
 ))
(:name task-1180 :status :solved :verdict :sound :work 1160422 :program (abs_all (drop2 (filter_even ys)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1160422 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (abs_all (drop2 (filter_even ys))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 267597 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (drop2 (filter_even ys))) wanted))
 ))
(:name task-1184 :status :solved :verdict :sound :work 11136495 :program (mul_k (count_even xs) (neg_all (odds_idx xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 11136502 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (mul_k (count_even xs) (neg_all (odds_idx xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 153944 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (odds_idx xs)) wanted))
  (:row 10 :parent 1 :rows 33 :context 2 :spent 0 :outcome 1
   :construct (= (count_even (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :requirement (= (count_even (tabulate (length xs) (lambda (v0) ?e))) wanted)
   :answer (= (count_even (tabulate (length xs) (lambda (v0) (inc v0)))) wanted))
 ))
(:name task-1191 :status :solved :verdict :sound :work 163725 :program (count_pos xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 163726 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (count_pos xs) wanted))
  (:row 1 :parent 0 :rows 181 :context 3 :spent 161493 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (count_pos xs)) xs) wanted))
 ))
(:name task-1195 :status :solved :verdict :sound :work 29038854 :program (reverse (zip_mul ys (sq_all xs)))
 :problems (
  (:row 0 :parent nil :rows 8 :context 2 :spent 29038868 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (reverse (zip_mul ys (sq_all xs))) wanted))
  (:row 1 :parent 0 :rows 8 :context 2 :spent 975815 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length (zip_sub xs ys)) wanted))
 ))
(:name task-1197 :status :solved :verdict :sound :work 1473906 :program (add_k (count_even xs) xs)
 :problems (
  (:row 0 :parent nil :rows 8 :context 1 :spent 1473907 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (add_k (count_even xs) xs) wanted))
  (:row 1 :parent 0 :rows 8 :context 1 :spent 7988 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length xs) wanted))
  (:row 2 :parent 1 :rows 191 :context 3 :spent 341 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) xs) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (length xs)) xs) wanted))
 ))

(:name inc_all :status :solved :verdict :sound :work 3908 :program (scan 0 (lambda (v0 v1) (+ v1 1)) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 3915 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan 0 (lambda (v0 v1) (+ v1 1)) x0) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 220 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 29 :context 2 :spent 2263 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 20 :context 3 :spent 1001 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer (= (+ v1 1) wanted))
  (:row 4 :parent 2 :rows 544 :context 4 :spent 601 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 10 :context 1 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (+ v1 1)) x0) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (+ v1 1)) x0) wanted)
   :answer (= (scan 0 (lambda (v0 v1) (+ v1 1)) x0) wanted))
 ))
(:name dbl_all :status :solved :verdict :sound :work 3564 :program (scan 0 (lambda (v0 v1) (+ v1 v1)) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 3571 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan 0 (lambda (v0 v1) (+ v1 v1)) x0) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 220 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 27 :context 2 :spent 1916 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 18 :context 3 :spent 991 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer (= (+ v1 v1) wanted))
  (:row 4 :parent 2 :rows 467 :context 4 :spent 524 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 10 :context 1 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (+ v1 v1)) x0) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (+ v1 v1)) x0) wanted)
   :answer (= (scan 0 (lambda (v0 v1) (+ v1 v1)) x0) wanted))
 ))
(:name abs_all :status :solved :verdict :sound :work 581692 :program (scan 0 (lambda (v0 v1) (try (/ v1 (/ 1 v1)) v1)) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 581716 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan 0 (lambda (v0 v1) (try (/ v1 (/ 1 v1)) v1)) x0) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 220 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 32 :context 2 :spent 323578 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 23 :context 3 :spent 217093 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer (= (try (/ v1 (/ 1 v1)) v1) wanted))
  (:row 4 :parent 2 :rows 657 :context 4 :spent 137675 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 10 :context 1 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (try (/ v1 (/ 1 v1)) v1)) x0) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (try (/ v1 (/ 1 v1)) v1)) x0) wanted)
   :answer (= (scan 0 (lambda (v0 v1) (try (/ v1 (/ 1 v1)) v1)) x0) wanted))
 ))
(:name neg_all :status :solved :verdict :sound :work 3678 :program (scan 0 (lambda (v0 v1) (* v1 -1)) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 3685 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan 0 (lambda (v0 v1) (* v1 -1)) x0) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 220 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 28 :context 2 :spent 2166 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 19 :context 3 :spent 989 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer (= (* v1 -1) wanted))
  (:row 4 :parent 2 :rows 501 :context 4 :spent 558 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 10 :context 1 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (* v1 -1)) x0) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (* v1 -1)) x0) wanted)
   :answer (= (scan 0 (lambda (v0 v1) (* v1 -1)) x0) wanted))
 ))
(:name dec_all :status :solved :verdict :sound :work 3479 :program (scan 0 (lambda (v0 v1) (+ v1 -1)) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 3486 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan 0 (lambda (v0 v1) (+ v1 -1)) x0) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 220 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 26 :context 2 :spent 1920 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 17 :context 3 :spent 936 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer (= (+ v1 -1) wanted))
  (:row 4 :parent 2 :rows 463 :context 4 :spent 520 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 10 :context 1 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (+ v1 -1)) x0) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (+ v1 -1)) x0) wanted)
   :answer (= (scan 0 (lambda (v0 v1) (+ v1 -1)) x0) wanted))
 ))
(:name sq_all :status :solved :verdict :sound :work 4536 :program (scan 0 (lambda (v0 v1) (* v1 v1)) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 4543 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan 0 (lambda (v0 v1) (* v1 v1)) x0) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 220 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 33 :context 2 :spent 2624 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 24 :context 3 :spent 1369 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer (= (* v1 v1) wanted))
  (:row 4 :parent 2 :rows 689 :context 4 :spent 746 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 10 :context 1 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (* v1 v1)) x0) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (* v1 v1)) x0) wanted)
   :answer (= (scan 0 (lambda (v0 v1) (* v1 v1)) x0) wanted))
 ))
(:name half_all :status :solved :verdict :sound :work 39075 :program (scan 0 (lambda (v0 v1) (/ v1 (+ 1 1))) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 39091 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan 0 (lambda (v0 v1) (/ v1 (+ 1 1))) x0) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 220 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 32 :context 2 :spent 18996 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 23 :context 3 :spent 14387 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer (= (/ v1 (+ 1 1)) wanted))
  (:row 4 :parent 2 :rows 651 :context 4 :spent 708 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 10 :context 1 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (/ v1 (+ 1 1))) x0) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (/ v1 (+ 1 1))) x0) wanted)
   :answer (= (scan 0 (lambda (v0 v1) (/ v1 (+ 1 1))) x0) wanted))
 ))
(:name map_adj_add :status :solved :verdict :sound :work 1706253 :program (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) (+ (at x0 v0) (at x0 (+ v0 1)))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 1706280 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) (+ (at x0 v0) (at x0 (+ v0 1))))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 25727 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (try (mod (- 0 1) (length x0)) 0) wanted))
  (:row 2 :parent 1 :rows 138 :context 3 :spent 18994 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 20 :context 2 :spent 578096 :outcome 1
   :construct (= (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (+ (at x0 v0) (at x0 (+ v0 1))) wanted))
  (:row 4 :parent 3 :rows 415 :context 4 :spent 121745 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name map_adj_sub :status :solved :verdict :sound :work 5778970 :program (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) (- (at x0 (+ v0 1)) (at x0 v0))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 5779000 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) (- (at x0 (+ v0 1)) (at x0 v0)))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 25627 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (try (mod (- 0 1) (length x0)) 0) wanted))
  (:row 2 :parent 1 :rows 138 :context 3 :spent 18988 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 21 :context 2 :spent 2703697 :outcome 1
   :construct (= (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (- (at x0 (+ v0 1)) (at x0 v0)) wanted))
  (:row 4 :parent 3 :rows 411 :context 4 :spent 2121301 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name map_adj_mul :status :solved :verdict :sound :work 5877404 :program (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) (* (at x0 v0) (at x0 (+ v0 1)))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 5877434 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) (* (at x0 v0) (at x0 (+ v0 1))))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 24170 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (try (mod (- 0 1) (length x0)) 0) wanted))
  (:row 2 :parent 1 :rows 126 :context 3 :spent 17416 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 19 :context 2 :spent 2554628 :outcome 1
   :construct (= (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (* (at x0 v0) (at x0 (+ v0 1))) wanted))
  (:row 4 :parent 3 :rows 374 :context 4 :spent 2011169 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name map_adj_min :status :unsolved :verdict :unsolved :work 100000006 :program nil
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 100000048 :outcome 0
   :construct nil
   :requirement (= ?h wanted)
   :answer nil)
  (:row 1 :parent 0 :rows 10 :context 1 :spent 25520 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (try (mod (- 0 1) (length x0)) 0) wanted))
  (:row 2 :parent 1 :rows 136 :context 3 :spent 18766 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 20 :context 2 :spent 96773637 :outcome 0
   :construct (= (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 4 :parent 3 :rows 20 :context 2 :spent 201 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 5 :parent 3 :rows 450 :context 4 :spent 3848459 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name map_adj_max :status :unsolved :verdict :unsolved :work 100000000 :program nil
 :problems (
  (:row 0 :parent nil :rows 11 :context 1 :spent 100000042 :outcome 0
   :construct nil
   :requirement (= ?h wanted)
   :answer nil)
  (:row 1 :parent 0 :rows 11 :context 1 :spent 26677 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (try (mod (- 0 1) (length x0)) 0) wanted))
  (:row 2 :parent 1 :rows 143 :context 3 :spent 19715 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 21 :context 2 :spent 96493528 :outcome 0
   :construct (= (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 4 :parent 3 :rows 21 :context 2 :spent 210 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 5 :parent 3 :rows 419 :context 4 :spent 3586351 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name zip_add :status :underdetermined :verdict :underdetermined :work 15892912 :program nil
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 15892935 :outcome 2
   :construct nil
   :requirement (= ?h wanted)
   :answer nil)
  (:row 1 :parent 0 :rows 10 :context 2 :spent 5577 :outcome 3
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 1 :rows 131 :context 4 :spent 396 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 99 :context 4 :spent 310 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :answer nil)
 ))
(:name zip_sub :status :solved :verdict :sound :work 3745674 :program (tabulate (if (< (length x1) (length x0)) (length x1) (length x0)) (lambda (v0) (- (at x0 v0) (at x1 v0))))
 :problems (
  (:row 0 :parent nil :rows 17 :context 2 :spent 3745700 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (if (< (length x1) (length x0)) (length x1) (length x0)) (lambda (v0) (- (at x0 v0) (at x1 v0)))) wanted))
  (:row 1 :parent 0 :rows 17 :context 2 :spent 249785 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (if (< (length x1) (length x0)) (length x1) (length x0)) wanted))
  (:row 2 :parent 1 :rows 262 :context 4 :spent 73735 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 195 :context 4 :spent 55120 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :answer nil)
  (:row 4 :parent 0 :rows 33 :context 3 :spent 115654 :outcome 1
   :construct (= (tabulate (if (< (length x1) (length x0)) (length x1) (length x0)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (- (at x0 v0) (at x1 v0)) wanted))
  (:row 5 :parent 4 :rows 646 :context 5 :spent 1361 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 6 :parent 4 :rows 570 :context 5 :spent 1209 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :answer nil)
 ))
(:name zip_mul :status :solved :verdict :sound :work 2282058 :program (tabulate (if (< (length x1) (length x0)) (length x1) (length x0)) (lambda (v0) (* (at x0 v0) (at x1 v0))))
 :problems (
  (:row 0 :parent nil :rows 11 :context 2 :spent 2282084 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (if (< (length x1) (length x0)) (length x1) (length x0)) (lambda (v0) (* (at x0 v0) (at x1 v0)))) wanted))
  (:row 1 :parent 0 :rows 11 :context 2 :spent 172604 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (if (< (length x1) (length x0)) (length x1) (length x0)) wanted))
  (:row 2 :parent 1 :rows 166 :context 4 :spent 47074 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 153 :context 4 :spent 43473 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :answer nil)
  (:row 4 :parent 0 :rows 28 :context 3 :spent 232098 :outcome 1
   :construct (= (tabulate (if (< (length x1) (length x0)) (length x1) (length x0)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (* (at x0 v0) (at x1 v0)) wanted))
  (:row 5 :parent 4 :rows 603 :context 5 :spent 1275 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 6 :parent 4 :rows 546 :context 5 :spent 120981 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :answer nil)
 ))
(:name zip_min :status :unsolved :verdict :unsolved :work 100000075 :program nil
 :problems (
  (:row 0 :parent nil :rows 19 :context 2 :spent 100000109 :outcome 0
   :construct nil
   :requirement (= ?h wanted)
   :answer nil)
  (:row 1 :parent 0 :rows 19 :context 2 :spent 292838 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (if (< (length x1) (length x0)) (length x1) (length x0)) wanted))
  (:row 2 :parent 1 :rows 254 :context 4 :spent 71627 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 294 :context 4 :spent 82698 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :answer nil)
  (:row 4 :parent 0 :rows 37 :context 3 :spent 86677228 :outcome 0
   :construct (= (tabulate (if (< (length x1) (length x0)) (length x1) (length x0)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 5 :parent 4 :rows 696 :context 5 :spent 8907521 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 6 :parent 4 :rows 678 :context 5 :spent 8685244 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :answer nil)
 ))
(:name zip_max :status :unsolved :verdict :unsolved :work 100000000 :program nil
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 100000035 :outcome 0
   :construct nil
   :requirement (= ?h wanted)
   :answer nil)
  (:row 1 :parent 0 :rows 10 :context 2 :spent 152670 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (if (< (length x1) (length x0)) (length x1) (length x0)) wanted))
  (:row 2 :parent 1 :rows 121 :context 4 :spent 34580 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 139 :context 4 :spent 39543 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :answer nil)
  (:row 4 :parent 0 :rows 23 :context 3 :spent 81864161 :outcome 0
   :construct (= (tabulate (if (< (length x1) (length x0)) (length x1) (length x0)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 5 :parent 4 :rows 342 :context 5 :spent 4355557 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 6 :parent 4 :rows 396 :context 5 :spent 5038049 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :answer nil)
 ))
(:name filter_pos :status :solved :verdict :sound :work 28631 :program (gather x0 (where (length x0) (lambda (v0) (< 0 (at x0 v0)))))
 :problems (
  (:row 0 :parent nil :rows 11 :context 1 :spent 28650 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (gather x0 (where (length x0) (lambda (v0) (< 0 (at x0 v0))))) wanted))
  (:row 1 :parent 0 :rows 11 :context 1 :spent 7714 :outcome 0
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 1 :rows 143 :context 3 :spent 191 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 34 :context 2 :spent 4218 :outcome 1
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< 0 (at x0 v0)) wanted))
  (:row 4 :parent 0 :rows 34 :context 2 :spent 1752 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
 ))
(:name filter_neg :status :solved :verdict :sound :work 25709 :program (gather x0 (where (length x0) (lambda (v0) (< (at x0 v0) 0))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 25728 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (gather x0 (where (length x0) (lambda (v0) (< (at x0 v0) 0)))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 7582 :outcome 0
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 1 :rows 108 :context 3 :spent 156 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 26 :context 2 :spent 3211 :outcome 1
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< (at x0 v0) 0) wanted))
  (:row 4 :parent 0 :rows 26 :context 2 :spent 1352 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
 ))
(:name filter_even :status :solved :verdict :sound :work 2243414 :program (gather x0 (where (length x0) (lambda (v0) (< (mod (at x0 v0) (+ 1 1)) 1))))
 :problems (
  (:row 0 :parent nil :rows 12 :context 1 :spent 2243450 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (gather x0 (where (length x0) (lambda (v0) (< (mod (at x0 v0) (+ 1 1)) 1)))) wanted))
  (:row 1 :parent 0 :rows 12 :context 1 :spent 736528 :outcome 0
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 1 :rows 128 :context 3 :spent 580658 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 32 :context 2 :spent 426919 :outcome 1
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< (mod (at x0 v0) (+ 1 1)) 1) wanted))
  (:row 4 :parent 0 :rows 32 :context 2 :spent 37 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
 ))
(:name filter_odd :status :solved :verdict :sound :work 4038693 :program (gather x0 (where (length x0) (lambda (v0) (< 0 (mod (at x0 v0) (+ 1 1))))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 4038732 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (gather x0 (where (length x0) (lambda (v0) (< 0 (mod (at x0 v0) (+ 1 1)))))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 1006627 :outcome 0
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 1 :rows 146 :context 3 :spent 633946 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 33 :context 2 :spent 393390 :outcome 1
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< 0 (mod (at x0 v0) (+ 1 1))) wanted))
  (:row 4 :parent 0 :rows 33 :context 2 :spent 442427 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
 ))
(:name sort :status :unsolved :verdict :unsolved :work 100000107 :program nil
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 100000154 :outcome 0
   :construct nil
   :requirement (= ?h wanted)
   :answer nil)
  (:row 1 :parent 0 :rows 10 :context 1 :spent 220 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 28 :context 2 :spent 33384411 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 19 :context 3 :spent 63411977 :outcome 0
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer nil)
  (:row 4 :parent 3 :rows 19 :context 3 :spent 4505 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 5 :parent 2 :rows 28 :context 2 :spent 272 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 6 :parent 2 :rows 489 :context 4 :spent 4194676 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name sort_desc :status :unsolved :verdict :unsolved :work 100000000 :program nil
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 100000047 :outcome 0
   :construct nil
   :requirement (= ?h wanted)
   :answer nil)
  (:row 1 :parent 0 :rows 10 :context 1 :spent 220 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 31 :context 2 :spent 41680586 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 22 :context 3 :spent 55007776 :outcome 0
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer nil)
  (:row 4 :parent 3 :rows 22 :context 3 :spent 5205 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 5 :parent 2 :rows 31 :context 2 :spent 299 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 6 :parent 2 :rows 638 :context 4 :spent 5457767 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name reverse :status :solved :verdict :sound :work 853330 :program (tabulate (length x0) (lambda (v0) (at x0 (- (length x0) (+ v0 1)))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 853360 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (length x0) (lambda (v0) (at x0 (- (length x0) (+ v0 1))))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 220 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 28 :context 2 :spent 316269 :outcome 1
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at x0 (- (length x0) (+ v0 1))) wanted))
  (:row 3 :parent 0 :rows 19 :context 3 :spent 405685 :outcome 0
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer nil)
  (:row 4 :parent 3 :rows 19 :context 3 :spent 4507 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 5 :parent 2 :rows 28 :context 2 :spent 267 :outcome 1
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer (= (at x0 (- (length x0) (+ v0 1))) wanted))
  (:row 6 :parent 2 :rows 504 :context 4 :spent 147366 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name shift1 :status :solved :verdict :sound :work 713298 :program (tabulate (length x0) (lambda (v0) (at x0 (mod (+ v0 1) (length x0)))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 713330 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (length x0) (lambda (v0) (at x0 (mod (+ v0 1) (length x0))))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 220 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 34 :context 2 :spent 417040 :outcome 1
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at x0 (mod (+ v0 1) (length x0))) wanted))
  (:row 3 :parent 0 :rows 25 :context 3 :spent 165576 :outcome 0
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer nil)
  (:row 4 :parent 3 :rows 25 :context 3 :spent 237 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 5 :parent 2 :rows 34 :context 2 :spent 321 :outcome 1
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer (= (at x0 (mod (+ v0 1) (length x0))) wanted))
  (:row 6 :parent 2 :rows 732 :context 4 :spent 213104 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name tail :status :solved :verdict :sound :work 3361 :program (gather x0 (where (length x0) (lambda (v0) (< 0 v0))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 3368 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (gather x0 (where (length x0) (lambda (v0) (< 0 v0)))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 1006 :outcome 0
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 1 :rows 138 :context 3 :spent 184 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 30 :context 2 :spent 312 :outcome 1
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< 0 v0) wanted))
  (:row 4 :parent 0 :rows 30 :context 2 :spent 30 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
  (:row 5 :parent 3 :rows 5 :context 1 :spent 0 :outcome 0
   :construct (= ?keep wanted)
   :requirement (= ?keep wanted)
   :answer nil)
 ))
(:name init :status :solved :verdict :sound :work 64451 :program (gather x0 (where (length x0) (lambda (v0) (< v0 (- (length x0) 1)))))
 :problems (
  (:row 0 :parent nil :rows 12 :context 1 :spent 64472 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (gather x0 (where (length x0) (lambda (v0) (< v0 (- (length x0) 1))))) wanted))
  (:row 1 :parent 0 :rows 12 :context 1 :spent 7451 :outcome 0
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 1 :rows 183 :context 3 :spent 233 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 39 :context 2 :spent 7980 :outcome 1
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< v0 (- (length x0) 1)) wanted))
  (:row 4 :parent 0 :rows 39 :context 2 :spent 41 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
 ))
(:name take2 :status :solved :verdict :sound :work 24590 :program (gather x0 (where (length x0) (lambda (v0) (< v0 (+ 1 1)))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 24609 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (gather x0 (where (length x0) (lambda (v0) (< v0 (+ 1 1))))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 6465 :outcome 0
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 1 :rows 104 :context 3 :spent 156 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 26 :context 2 :spent 3091 :outcome 1
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< v0 (+ 1 1)) wanted))
  (:row 4 :parent 0 :rows 26 :context 2 :spent 1340 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
 ))
(:name take3 :status :solved :verdict :sound :work 430274 :program (gather x0 (where (length x0) (lambda (v0) (< v0 (+ 1 (+ 1 1))))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 430303 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (gather x0 (where (length x0) (lambda (v0) (< v0 (+ 1 (+ 1 1)))))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 78951 :outcome 0
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 1 :rows 159 :context 3 :spent 32514 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 32 :context 2 :spent 35752 :outcome 1
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< v0 (+ 1 (+ 1 1))) wanted))
  (:row 4 :parent 0 :rows 32 :context 2 :spent 26878 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
  (:row 5 :parent 3 :rows 5 :context 1 :spent 28 :outcome 3
   :construct (= ?keep wanted)
   :requirement (= ?keep wanted)
   :answer nil)
 ))
(:name drop2 :status :solved :verdict :sound :work 3283 :program (gather x0 (where (length x0) (lambda (v0) (< 1 v0))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 3290 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (gather x0 (where (length x0) (lambda (v0) (< 1 v0)))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 962 :outcome 0
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 1 :rows 131 :context 3 :spent 181 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 29 :context 2 :spent 308 :outcome 1
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< 1 v0) wanted))
  (:row 4 :parent 0 :rows 29 :context 2 :spent 29 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
  (:row 5 :parent 3 :rows 5 :context 1 :spent 0 :outcome 0
   :construct (= ?keep wanted)
   :requirement (= ?keep wanted)
   :answer nil)
 ))
(:name concat :status :solved :verdict :sound :work 36463969 :program (tabulate (+ (length x0) (length x1)) (lambda (v0) (try (at x0 v0) (at x1 (- v0 (length x0))))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 36463997 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (+ (length x0) (length x1)) (lambda (v0) (try (at x0 v0) (at x1 (- v0 (length x0)))))) wanted))
  (:row 1 :parent 0 :rows 10 :context 2 :spent 1239 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (+ (length x0) (length x1)) wanted))
  (:row 2 :parent 1 :rows 124 :context 4 :spent 292 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 134 :context 4 :spent 312 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :answer nil)
  (:row 4 :parent 0 :rows 52 :context 3 :spent 28619943 :outcome 1
   :construct (= (tabulate (+ (length x0) (length x1)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (try (at x0 v0) (at x1 (- v0 (length x0)))) wanted))
  (:row 5 :parent 4 :rows 842 :context 5 :spent 10902593 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 6 :parent 4 :rows 945 :context 5 :spent 5535441 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :answer nil)
 ))
(:name running_sum :status :solved :verdict :sound :work 4219 :program (scan 0 (lambda (v0 v1) (+ v1 v0)) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 4226 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan 0 (lambda (v0 v1) (+ v1 v0)) x0) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 220 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 32 :context 2 :spent 2528 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 23 :context 3 :spent 1151 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer (= (+ v1 v0) wanted))
  (:row 4 :parent 2 :rows 624 :context 4 :spent 696 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 10 :context 1 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (+ v1 v0)) x0) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (+ v1 v0)) x0) wanted)
   :answer (= (scan 0 (lambda (v0 v1) (+ v1 v0)) x0) wanted))
 ))
(:name running_max :status :solved :verdict :sound :work 120362 :program (scan (try (at x0 0) 0) (lambda (v0 v1) (if (< v0 v1) v1 v0)) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 120382 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan (try (at x0 0) 0) (lambda (v0 v1) (if (< v0 v1) v1 v0)) x0) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 220 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 31 :context 2 :spent 83078 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 22 :context 3 :spent 20771 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer (= (if (< v0 v1) v1 v0) wanted))
  (:row 4 :parent 3 :rows 22 :context 3 :spent 219 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 5 :parent 2 :rows 31 :context 2 :spent 309 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 6 :parent 2 :rows 578 :context 4 :spent 653 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 7 :parent 0 :rows 10 :context 1 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (if (< v0 v1) v1 v0)) x0) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (if (< v0 v1) v1 v0)) x0) wanted)
   :answer (= (scan (try (at x0 0) 0) (lambda (v0 v1) (if (< v0 v1) v1 v0)) x0) wanted))
 ))
(:name running_min :status :solved :verdict :sound :work 127815 :program (scan (try (at x0 0) 0) (lambda (v0 v1) (if (< v1 v0) v1 v0)) x0)
 :problems (
  (:row 0 :parent nil :rows 11 :context 1 :spent 127835 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan (try (at x0 0) 0) (lambda (v0 v1) (if (< v1 v0) v1 v0)) x0) wanted))
  (:row 1 :parent 0 :rows 11 :context 1 :spent 242 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 35 :context 2 :spent 88171 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 25 :context 3 :spent 21698 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer (= (if (< v1 v0) v1 v0) wanted))
  (:row 4 :parent 3 :rows 25 :context 3 :spent 242 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 5 :parent 2 :rows 35 :context 2 :spent 343 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 6 :parent 2 :rows 828 :context 4 :spent 942 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 7 :parent 0 :rows 11 :context 1 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (if (< v1 v0) v1 v0)) x0) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (if (< v1 v0) v1 v0)) x0) wanted)
   :answer (= (scan (try (at x0 0) 0) (lambda (v0 v1) (if (< v1 v0) v1 v0)) x0) wanted))
 ))
(:name dedup_adj :status :unsolved :verdict :unsolved :work 100000000 :program nil
 :problems (
  (:row 0 :parent nil :rows 19 :context 1 :spent 100000050 :outcome 0
   :construct nil
   :requirement (= ?h wanted)
   :answer nil)
  (:row 1 :parent 0 :rows 19 :context 1 :spent 36260819 :outcome 0
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 1 :rows 297 :context 3 :spent 33444507 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 61 :context 2 :spent 46126911 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer nil)
  (:row 4 :parent 0 :rows 61 :context 2 :spent 69 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
 ))
(:name evens_idx :status :solved :verdict :sound :work 136556 :program (gather x0 (where (length x0) (lambda (v0) (< (mod v0 (+ 1 1)) 1))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 136587 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (gather x0 (where (length x0) (lambda (v0) (< (mod v0 (+ 1 1)) 1)))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 25063 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (/ (+ 1 (length x0)) (+ 1 1)) wanted))
  (:row 2 :parent 1 :rows 134 :context 3 :spent 18443 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 31 :context 2 :spent 35025 :outcome 1
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< (mod v0 (+ 1 1)) 1) wanted))
  (:row 4 :parent 0 :rows 31 :context 2 :spent 26051 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
  (:row 5 :parent 3 :rows 5 :context 1 :spent 25 :outcome 3
   :construct (= ?keep wanted)
   :requirement (= ?keep wanted)
   :answer nil)
  (:row 6 :parent 0 :rows 18 :context 2 :spent 6229 :outcome 1
   :construct (= (tabulate (/ (+ 1 (length x0)) (+ 1 1)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at x0 (+ v0 v0)) wanted))
  (:row 7 :parent 6 :rows 18 :context 2 :spent 178 :outcome 1
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer (= (at x0 (+ v0 v0)) wanted))
  (:row 8 :parent 6 :rows 328 :context 4 :spent 400 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name odds_idx :status :solved :verdict :sound :work 402573 :program (tabulate (/ (length x0) (+ 1 1)) (lambda (v0) (at x0 (+ v0 (+ v0 1)))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 402607 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (/ (length x0) (+ 1 1)) (lambda (v0) (at x0 (+ v0 (+ v0 1))))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 1631 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (/ (length x0) (+ 1 1)) wanted))
  (:row 2 :parent 1 :rows 100 :context 3 :spent 150 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 25 :context 2 :spent 278786 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer nil)
  (:row 4 :parent 0 :rows 25 :context 2 :spent 29 :outcome 1
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer (= (gather x0 (where (length x0) (lambda (v0) (< 0 (mod v0 (+ 1 1)))))) wanted))
  (:row 5 :parent 0 :rows 11 :context 2 :spent 60793 :outcome 1
   :construct (= (tabulate (/ (length x0) (+ 1 1)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at x0 (+ v0 (+ v0 1))) wanted))
  (:row 6 :parent 5 :rows 11 :context 2 :spent 111 :outcome 1
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer (= (at x0 (+ v0 (+ v0 1))) wanted))
  (:row 7 :parent 5 :rows 177 :context 4 :spent 38651 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name sum :status :solved :verdict :sound :work 53950 :program (fold 0 (lambda (v0 v1) (+ v0 v1)) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 53956 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (fold 0 (lambda (v0 v1) (+ v0 v1)) x0) wanted))
  (:row 1 :parent 0 :rows 145 :context 3 :spent 565 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (+ v0 v1)) x0) wanted))
 ))
(:name len :status :solved :verdict :sound :work 230 :program (length x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 231 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (length x0) wanted))
 ))
(:name head :status :solved :verdict :sound :work 4104 :program (try (at x0 0) 0)
 :problems (
  (:row 0 :parent nil :rows 27 :context 1 :spent 4106 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (try (at x0 0) 0) wanted))
  (:row 1 :parent 0 :rows 481 :context 3 :spent 524 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
 ))
(:name last :status :solved :verdict :sound :work 508 :program (fold 0 (lambda (v0 v1) v1) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 509 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (fold 0 (lambda (v0 v1) v1) x0) wanted))
  (:row 1 :parent 0 :rows 155 :context 3 :spent 0 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer (= (fold 0 (lambda (v0 v1) v1) x0) wanted))
 ))
(:name min_el :status :unsolved :verdict :unsolved :work 23444017 :program nil
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 23444028 :outcome 2
   :construct nil
   :requirement (= ?h wanted)
   :answer nil)
  (:row 1 :parent 0 :rows 140 :context 3 :spent 16075606 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
 ))
(:name max_el :status :unsolved :verdict :unsolved :work 23665094 :program nil
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 23665105 :outcome 2
   :construct nil
   :requirement (= ?h wanted)
   :answer nil)
  (:row 1 :parent 0 :rows 134 :context 3 :spent 15246720 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
 ))
(:name count_pos :status :unsolved :verdict :unsolved :work 24553319 :program nil
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 24553330 :outcome 2
   :construct nil
   :requirement (= ?h wanted)
   :answer nil)
  (:row 1 :parent 0 :rows 137 :context 3 :spent 15644422 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
 ))
(:name count_even :status :unsolved :verdict :unsolved :work 23947305 :program nil
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 23947316 :outcome 2
   :construct nil
   :requirement (= ?h wanted)
   :answer nil)
  (:row 1 :parent 0 :rows 140 :context 3 :spent 15928952 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
 ))
(:name count_distinct :status :unsolved :verdict :unsolved :work 100000000 :program nil
 :problems (
  (:row 0 :parent nil :rows 33 :context 1 :spent 100000011 :outcome 0
   :construct nil
   :requirement (= ?h wanted)
   :answer nil)
  (:row 1 :parent 0 :rows 596 :context 3 :spent 63984647 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
 ))
(:name inc :status :solved :verdict :sound :work 310 :program (+ x0 1)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 310 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (+ x0 1) wanted))
 ))
(:name dec :status :solved :verdict :sound :work 340 :program (+ x0 -1)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 340 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (+ x0 -1) wanted))
 ))
(:name dbl :status :solved :verdict :sound :work 340 :program (+ x0 x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 340 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (+ x0 x0) wanted))
 ))
(:name neg :status :solved :verdict :sound :work 330 :program (* x0 -1)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 330 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (* x0 -1) wanted))
 ))
(:name abs :status :solved :verdict :sound :work 29291 :program (try (/ x0 (/ 1 x0)) x0)
 :problems (
  (:row 0 :parent nil :rows 16 :context 1 :spent 29292 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (try (/ x0 (/ 1 x0)) x0) wanted))
 ))
(:name sq :status :solved :verdict :sound :work 440 :program (* x0 x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 441 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (* x0 x0) wanted))
 ))
(:name add :status :solved :verdict :sound :work 460 :program (+ x1 x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 460 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (+ x1 x0) wanted))
 ))
(:name sub :status :solved :verdict :sound :work 470 :program (- x0 x1)
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 470 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (- x0 x1) wanted))
 ))
(:name mul :status :solved :verdict :sound :work 645 :program (* x0 x1)
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 646 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (* x0 x1) wanted))
 ))
(:name min :status :solved :verdict :sound :work 6692 :program (if (< x1 x0) x1 x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 6693 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (if (< x1 x0) x1 x0) wanted))
 ))
(:name max :status :solved :verdict :sound :work 6946 :program (if (< x0 x1) x1 x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 6947 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (if (< x0 x1) x1 x0) wanted))
 ))
(:name cons :status :solved :verdict :sound :work 935827 :program (tabulate (+ (length x1) 1) (lambda (v0) (try (at x1 (- v0 1)) x0)))
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 935848 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (+ (length x1) 1) (lambda (v0) (try (at x1 (- v0 1)) x0))) wanted))
  (:row 1 :parent 0 :rows 10 :context 2 :spent 509 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (+ (length x1) 1) wanted))
  (:row 2 :parent 0 :rows 41 :context 3 :spent 658517 :outcome 1
   :construct (= (tabulate (+ (length x1) 1) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (try (at x1 (- v0 1)) x0) wanted))
  (:row 3 :parent 2 :rows 903 :context 5 :spent 270329 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :answer nil)
 ))
(:name add_k :status :solved :verdict :sound :work 4868 :program (scan x0 (lambda (v0 v1) (+ x0 v1)) x1)
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 4875 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan x0 (lambda (v0 v1) (+ x0 v1)) x1) wanted))
  (:row 1 :parent 0 :rows 10 :context 2 :spent 330 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x1) wanted))
  (:row 2 :parent 0 :rows 29 :context 3 :spent 2812 :outcome 0
   :construct (= (tabulate (length x1) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 20 :context 4 :spent 1261 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x1) wanted)
   :requirement (= ?step wanted)
   :answer (= (+ x0 v1) wanted))
  (:row 4 :parent 2 :rows 603 :context 5 :spent 715 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 10 :context 2 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (+ x0 v1)) x1) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (+ x0 v1)) x1) wanted)
   :answer (= (scan x0 (lambda (v0 v1) (+ x0 v1)) x1) wanted))
 ))
(:name mul_k :status :solved :verdict :sound :work 4630 :program (scan x0 (lambda (v0 v1) (* v1 x0)) x1)
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 4637 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan x0 (lambda (v0 v1) (* v1 x0)) x1) wanted))
  (:row 1 :parent 0 :rows 10 :context 2 :spent 330 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x1) wanted))
  (:row 2 :parent 0 :rows 28 :context 3 :spent 2636 :outcome 0
   :construct (= (tabulate (length x1) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 19 :context 4 :spent 1331 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x1) wanted)
   :requirement (= ?step wanted)
   :answer (= (* v1 x0) wanted))
  (:row 4 :parent 2 :rows 577 :context 5 :spent 665 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 10 :context 2 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (* v1 x0)) x1) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (* v1 x0)) x1) wanted)
   :answer (= (scan x0 (lambda (v0 v1) (* v1 x0)) x1) wanted))
 ))
(:name take_n :status :solved :verdict :sound :work 4316 :program (gather x1 (where (length x1) (lambda (v0) (< v0 x0))))
 :problems (
  (:row 0 :parent nil :rows 11 :context 2 :spent 4320 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (gather x1 (where (length x1) (lambda (v0) (< v0 x0)))) wanted))
  (:row 1 :parent 0 :rows 11 :context 2 :spent 1074 :outcome 0
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 1 :rows 163 :context 4 :spent 288 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 35 :context 3 :spent 663 :outcome 1
   :construct (= (gather x1 (where (length x1) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< v0 x0) wanted))
  (:row 4 :parent 0 :rows 35 :context 3 :spent 35 :outcome 0
   :construct (= (gather x1 (where (length x1) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x1 (where (length x1) (lambda (v0) ?keep))) wanted)
   :answer nil)
 ))

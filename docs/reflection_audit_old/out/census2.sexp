(:name inc_all :status :solved :verdict :sound :work 5999 :program (scan 0 (lambda (v0 v1) (+ v1 1)) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 6007 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan 0 (lambda (v0 v1) (+ v1 1)) x0) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 730 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 10 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 4 :parent 0 :rows 29 :context 2 :spent 3684 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 20 :context 3 :spent 1021 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer (= (+ v1 1) wanted))
  (:row 6 :parent 4 :rows 29 :context 3 :spent 0 :outcome 1
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer (= (+ (at x0 v0) 1) wanted))
  (:row 7 :parent 4 :rows 544 :context 4 :spent 601 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 8 :parent 0 :rows 10 :context 1 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (+ v1 1)) x0) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (+ v1 1)) x0) wanted)
   :answer (= (scan 0 (lambda (v0 v1) (+ v1 1)) x0) wanted))
 ))
(:name dbl_all :status :solved :verdict :sound :work 5771 :program (scan 0 (lambda (v0 v1) (+ v1 v1)) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 5779 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan 0 (lambda (v0 v1) (+ v1 v1)) x0) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 730 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 10 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 4 :parent 0 :rows 27 :context 2 :spent 3455 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 18 :context 3 :spent 1009 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer (= (+ v1 v1) wanted))
  (:row 6 :parent 4 :rows 27 :context 3 :spent 0 :outcome 1
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer (= (+ (at x0 v0) (at x0 v0)) wanted))
  (:row 7 :parent 4 :rows 467 :context 4 :spent 524 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 8 :parent 0 :rows 10 :context 1 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (+ v1 v1)) x0) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (+ v1 v1)) x0) wanted)
   :answer (= (scan 0 (lambda (v0 v1) (+ v1 v1)) x0) wanted))
 ))
(:name abs_all :status :solved :verdict :sound :work 990737 :program (scan 0 (lambda (v0 v1) (try (/ v1 (/ 1 v1)) v1)) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 990763 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan 0 (lambda (v0 v1) (try (/ v1 (/ 1 v1)) v1)) x0) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 730 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 10 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 4 :parent 0 :rows 32 :context 2 :spent 731951 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 23 :context 3 :spent 217116 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer (= (try (/ v1 (/ 1 v1)) v1) wanted))
  (:row 6 :parent 4 :rows 32 :context 3 :spent 544909 :outcome 1
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer (= (try (/ (at x0 v0) (/ 1 (at x0 v0))) (at x0 v0)) wanted))
  (:row 7 :parent 4 :rows 657 :context 4 :spent 732 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 8 :parent 0 :rows 10 :context 1 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (try (/ v1 (/ 1 v1)) v1)) x0) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (try (/ v1 (/ 1 v1)) v1)) x0) wanted)
   :answer (= (scan 0 (lambda (v0 v1) (try (/ v1 (/ 1 v1)) v1)) x0) wanted))
 ))
(:name neg_all :status :solved :verdict :sound :work 5775 :program (scan 0 (lambda (v0 v1) (* v1 -1)) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 5782 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan 0 (lambda (v0 v1) (* v1 -1)) x0) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 730 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 1 :rows 10 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 3 :parent 0 :rows 28 :context 2 :spent 3594 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 4 :parent 0 :rows 19 :context 3 :spent 1008 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer (= (* v1 -1) wanted))
  (:row 5 :parent 3 :rows 28 :context 3 :spent 0 :outcome 1
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer (= (* (at x0 v0) -1) wanted))
  (:row 6 :parent 3 :rows 501 :context 4 :spent 558 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 7 :parent 0 :rows 10 :context 1 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (* v1 -1)) x0) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (* v1 -1)) x0) wanted)
   :answer (= (scan 0 (lambda (v0 v1) (* v1 -1)) x0) wanted))
 ))
(:name dec_all :status :solved :verdict :sound :work 5550 :program (scan 0 (lambda (v0 v1) (+ v1 -1)) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 5558 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan 0 (lambda (v0 v1) (+ v1 -1)) x0) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 730 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 10 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 4 :parent 0 :rows 26 :context 2 :spent 3324 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 17 :context 3 :spent 953 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer (= (+ v1 -1) wanted))
  (:row 6 :parent 4 :rows 26 :context 3 :spent 0 :outcome 1
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer (= (+ (at x0 v0) -1) wanted))
  (:row 7 :parent 4 :rows 463 :context 4 :spent 520 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 8 :parent 0 :rows 10 :context 1 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (+ v1 -1)) x0) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (+ v1 -1)) x0) wanted)
   :answer (= (scan 0 (lambda (v0 v1) (+ v1 -1)) x0) wanted))
 ))
(:name sq_all :status :solved :verdict :sound :work 7273 :program (scan 0 (lambda (v0 v1) (* v1 v1)) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 7280 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan 0 (lambda (v0 v1) (* v1 v1)) x0) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 730 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 1 :rows 10 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 3 :parent 0 :rows 33 :context 2 :spent 4687 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 4 :parent 0 :rows 24 :context 3 :spent 1393 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer (= (* v1 v1) wanted))
  (:row 5 :parent 3 :rows 33 :context 3 :spent 1733 :outcome 1
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer (= (* (at x0 v0) (at x0 v0)) wanted))
  (:row 6 :parent 3 :rows 689 :context 4 :spent 746 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 7 :parent 0 :rows 10 :context 1 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (* v1 v1)) x0) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (* v1 v1)) x0) wanted)
   :answer (= (scan 0 (lambda (v0 v1) (* v1 v1)) x0) wanted))
 ))
(:name half_all :status :solved :verdict :sound :work 41475 :program (scan 0 (lambda (v0 v1) (/ v1 (+ 1 1))) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 41493 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan 0 (lambda (v0 v1) (/ v1 (+ 1 1))) x0) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 730 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 10 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 4 :parent 0 :rows 32 :context 2 :spent 20724 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 23 :context 3 :spent 14410 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer (= (/ v1 (+ 1 1)) wanted))
  (:row 6 :parent 4 :rows 32 :context 3 :spent 1536 :outcome 0
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 7 :parent 4 :rows 651 :context 4 :spent 708 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 8 :parent 0 :rows 10 :context 1 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (/ v1 (+ 1 1))) x0) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (/ v1 (+ 1 1))) x0) wanted)
   :answer (= (scan 0 (lambda (v0 v1) (/ v1 (+ 1 1))) x0) wanted))
 ))
(:name map_adj_add :status :solved :verdict :sound :work 27560 :program (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) (+ (at x0 (+ v0 1)) (at x0 v0))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 27573 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) (+ (at x0 (+ v0 1)) (at x0 v0)))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 2166 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (try (mod (- 0 1) (length x0)) 0) wanted))
  (:row 2 :parent 1 :rows 10 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (try (mod (- 0 1) (length x0)) 0) wanted))
  (:row 3 :parent 1 :rows 138 :context 3 :spent 182 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 4 :parent 0 :rows 20 :context 2 :spent 7431 :outcome 1
   :construct (= (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (+ (at x0 (+ v0 1)) (at x0 v0)) wanted))
  (:row 5 :parent 4 :rows 20 :context 4 :spent 0 :outcome 1
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer (= (+ (at x0 (+ v0 1)) (at x0 v0)) wanted))
  (:row 6 :parent 4 :rows 415 :context 4 :spent 493 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name map_adj_sub :status :solved :verdict :sound :work 52459 :program (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) (- (at x0 (+ v0 1)) (at x0 v0))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 52474 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) (- (at x0 (+ v0 1)) (at x0 v0)))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 2207 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (try (mod (- 0 1) (length x0)) 0) wanted))
  (:row 2 :parent 1 :rows 10 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (try (mod (- 0 1) (length x0)) 0) wanted))
  (:row 3 :parent 1 :rows 138 :context 3 :spent 184 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 4 :parent 0 :rows 21 :context 2 :spent 8103 :outcome 1
   :construct (= (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (- (at x0 (+ v0 1)) (at x0 v0)) wanted))
  (:row 5 :parent 4 :rows 21 :context 4 :spent 0 :outcome 1
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer (= (- (at x0 (+ v0 1)) (at x0 v0)) wanted))
  (:row 6 :parent 4 :rows 411 :context 4 :spent 510 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name map_adj_mul :status :solved :verdict :sound :work 27282 :program (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) (* (at x0 v0) (at x0 (+ v0 1)))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 27296 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) (* (at x0 v0) (at x0 (+ v0 1))))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 2199 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (try (mod (- 0 1) (length x0)) 0) wanted))
  (:row 2 :parent 0 :rows 10 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (try (mod (- 0 1) (length x0)) 0) wanted))
  (:row 4 :parent 1 :rows 126 :context 3 :spent 176 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 19 :context 2 :spent 7455 :outcome 1
   :construct (= (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (* (at x0 v0) (at x0 (+ v0 1))) wanted))
  (:row 6 :parent 5 :rows 19 :context 4 :spent 1332 :outcome 1
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer (= (* (at x0 v0) (at x0 (+ v0 1))) wanted))
  (:row 7 :parent 5 :rows 374 :context 4 :spent 515 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name map_adj_min :status :solved :verdict :sound :work 218252 :program (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) (if (< (at x0 (+ v0 1)) (at x0 v0)) (at x0 (+ v0 1)) (at x0 v0))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 218276 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) (if (< (at x0 (+ v0 1)) (at x0 v0)) (at x0 (+ v0 1)) (at x0 v0)))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 2209 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (try (mod (- 0 1) (length x0)) 0) wanted))
  (:row 2 :parent 0 :rows 10 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (try (mod (- 0 1) (length x0)) 0) wanted))
  (:row 4 :parent 1 :rows 136 :context 3 :spent 186 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 20 :context 2 :spent 85243 :outcome 1
   :construct (= (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (if (< (at x0 (+ v0 1)) (at x0 v0)) (at x0 (+ v0 1)) (at x0 v0)) wanted))
  (:row 6 :parent 5 :rows 20 :context 4 :spent 29367 :outcome 1
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer (= (if (< (at x0 (+ v0 1)) (at x0 v0)) (at x0 (+ v0 1)) (at x0 v0)) wanted))
  (:row 7 :parent 5 :rows 20 :context 2 :spent 195 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 8 :parent 5 :rows 450 :context 4 :spent 633 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name map_adj_max :status :solved :verdict :sound :work 232061 :program (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) (if (< (at x0 v0) (at x0 (+ v0 1))) (at x0 (+ v0 1)) (at x0 v0))))
 :problems (
  (:row 0 :parent nil :rows 11 :context 1 :spent 232085 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) (if (< (at x0 v0) (at x0 (+ v0 1))) (at x0 (+ v0 1)) (at x0 v0)))) wanted))
  (:row 1 :parent 0 :rows 11 :context 1 :spent 2361 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (try (mod (- 0 1) (length x0)) 0) wanted))
  (:row 2 :parent 0 :rows 11 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 11 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (try (mod (- 0 1) (length x0)) 0) wanted))
  (:row 4 :parent 1 :rows 143 :context 3 :spent 193 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 21 :context 2 :spent 91240 :outcome 1
   :construct (= (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (if (< (at x0 v0) (at x0 (+ v0 1))) (at x0 (+ v0 1)) (at x0 v0)) wanted))
  (:row 6 :parent 5 :rows 21 :context 4 :spent 31449 :outcome 1
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer (= (if (< (at x0 v0) (at x0 (+ v0 1))) (at x0 (+ v0 1)) (at x0 v0)) wanted))
  (:row 7 :parent 5 :rows 21 :context 2 :spent 204 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 8 :parent 5 :rows 419 :context 4 :spent 560 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name zip_add :status :solved :verdict :sound :work 18312 :program (tabulate (if (< (length x0) (length x1)) (length x0) (length x1)) (lambda (v0) (+ (at x1 v0) (at x0 v0))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 18321 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (if (< (length x0) (length x1)) (length x0) (length x1)) (lambda (v0) (+ (at x1 v0) (at x0 v0)))) wanted))
  (:row 1 :parent 0 :rows 10 :context 2 :spent 2655 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (if (< (length x0) (length x1)) (length x0) (length x1)) wanted))
  (:row 2 :parent 0 :rows 10 :context 11 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 9 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (if (< (length x0) (length x1)) (length x0) (length x1)) wanted))
  (:row 4 :parent 1 :rows 131 :context 4 :spent 396 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 1 :rows 99 :context 4 :spent 310 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :answer nil)
  (:row 6 :parent 0 :rows 21 :context 3 :spent 4169 :outcome 1
   :construct (= (tabulate (if (< (length x0) (length x1)) (length x0) (length x1)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (+ (at x1 v0) (at x0 v0)) wanted))
  (:row 7 :parent 6 :rows 21 :context 5 :spent 0 :outcome 1
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer (= (+ (at x1 v0) (at x0 v0)) wanted))
  (:row 8 :parent 6 :rows 375 :context 5 :spent 819 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 9 :parent 6 :rows 290 :context 5 :spent 661 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :answer nil)
 ))
(:name zip_sub :status :solved :verdict :sound :work 32350 :program (tabulate (if (< (length x0) (length x1)) (length x0) (length x1)) (lambda (v0) (- (at x0 v0) (at x1 v0))))
 :problems (
  (:row 0 :parent nil :rows 17 :context 2 :spent 32361 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (if (< (length x0) (length x1)) (length x0) (length x1)) (lambda (v0) (- (at x0 v0) (at x1 v0)))) wanted))
  (:row 1 :parent 0 :rows 17 :context 2 :spent 4402 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (if (< (length x0) (length x1)) (length x0) (length x1)) wanted))
  (:row 2 :parent 0 :rows 17 :context 8 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 17 :context 9 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (if (< (length x0) (length x1)) (length x0) (length x1)) wanted))
  (:row 4 :parent 1 :rows 262 :context 4 :spent 596 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 1 :rows 195 :context 4 :spent 468 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :answer nil)
  (:row 6 :parent 0 :rows 33 :context 3 :spent 6988 :outcome 1
   :construct (= (tabulate (if (< (length x0) (length x1)) (length x0) (length x1)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (- (at x0 v0) (at x1 v0)) wanted))
  (:row 7 :parent 6 :rows 33 :context 5 :spent 0 :outcome 1
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer (= (- (at x0 v0) (at x1 v0)) wanted))
  (:row 8 :parent 6 :rows 646 :context 5 :spent 1361 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 9 :parent 6 :rows 570 :context 5 :spent 1209 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :answer nil)
 ))
(:name zip_mul :status :solved :verdict :sound :work 51084 :program (tabulate (if (< (length x0) (length x1)) (length x0) (length x1)) (lambda (v0) (* (at x1 v0) (at x0 v0))))
 :problems (
  (:row 0 :parent nil :rows 11 :context 2 :spent 51094 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (if (< (length x0) (length x1)) (length x0) (length x1)) (lambda (v0) (* (at x1 v0) (at x0 v0)))) wanted))
  (:row 1 :parent 0 :rows 11 :context 2 :spent 2855 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (if (< (length x0) (length x1)) (length x0) (length x1)) wanted))
  (:row 2 :parent 1 :rows 11 :context 9 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (if (< (length x0) (length x1)) (length x0) (length x1)) wanted))
  (:row 3 :parent 1 :rows 166 :context 4 :spent 424 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 4 :parent 1 :rows 153 :context 4 :spent 399 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 28 :context 3 :spent 6194 :outcome 1
   :construct (= (tabulate (if (< (length x0) (length x1)) (length x0) (length x1)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (* (at x1 v0) (at x0 v0)) wanted))
  (:row 6 :parent 5 :rows 28 :context 5 :spent 0 :outcome 1
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer (= (* (at x1 v0) (at x0 v0)) wanted))
  (:row 7 :parent 5 :rows 603 :context 5 :spent 1275 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 8 :parent 5 :rows 546 :context 5 :spent 1161 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :answer nil)
 ))
(:name zip_min :status :solved :verdict :sound :work 1181945 :program (tabulate (if (< (length x0) (length x1)) (length x0) (length x1)) (lambda (v0) (if (< (at x1 v0) (at x0 v0)) (at x1 v0) (at x0 v0))))
 :problems (
  (:row 0 :parent nil :rows 19 :context 2 :spent 1181967 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (if (< (length x0) (length x1)) (length x0) (length x1)) (lambda (v0) (if (< (at x1 v0) (at x0 v0)) (at x1 v0) (at x0 v0)))) wanted))
  (:row 1 :parent 0 :rows 19 :context 2 :spent 4996 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (if (< (length x0) (length x1)) (length x0) (length x1)) wanted))
  (:row 2 :parent 0 :rows 19 :context 11 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 19 :context 9 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (if (< (length x0) (length x1)) (length x0) (length x1)) wanted))
  (:row 4 :parent 1 :rows 254 :context 4 :spent 605 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 1 :rows 294 :context 4 :spent 683 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :answer nil)
  (:row 6 :parent 0 :rows 37 :context 3 :spent 234780 :outcome 1
   :construct (= (tabulate (if (< (length x0) (length x1)) (length x0) (length x1)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (if (< (at x1 v0) (at x0 v0)) (at x1 v0) (at x0 v0)) wanted))
  (:row 7 :parent 6 :rows 37 :context 5 :spent 77358 :outcome 1
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer (= (if (< (at x1 v0) (at x0 v0)) (at x1 v0) (at x0 v0)) wanted))
  (:row 8 :parent 6 :rows 696 :context 5 :spent 1461 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 9 :parent 6 :rows 678 :context 5 :spent 1440 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :answer nil)
 ))
(:name zip_max :status :solved :verdict :sound :work 580807 :program (tabulate (if (< (length x0) (length x1)) (length x0) (length x1)) (lambda (v0) (if (< (at x0 v0) (at x1 v0)) (at x1 v0) (at x0 v0))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 580828 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (if (< (length x0) (length x1)) (length x0) (length x1)) (lambda (v0) (if (< (at x0 v0) (at x1 v0)) (at x1 v0) (at x0 v0)))) wanted))
  (:row 1 :parent 0 :rows 10 :context 2 :spent 2795 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (if (< (length x0) (length x1)) (length x0) (length x1)) wanted))
  (:row 2 :parent 0 :rows 10 :context 11 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 9 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (if (< (length x0) (length x1)) (length x0) (length x1)) wanted))
  (:row 4 :parent 1 :rows 121 :context 4 :spent 318 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 1 :rows 139 :context 4 :spent 351 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :answer nil)
  (:row 6 :parent 0 :rows 23 :context 3 :spent 150798 :outcome 1
   :construct (= (tabulate (if (< (length x0) (length x1)) (length x0) (length x1)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (if (< (at x0 v0) (at x1 v0)) (at x1 v0) (at x0 v0)) wanted))
  (:row 7 :parent 6 :rows 23 :context 5 :spent 51552 :outcome 1
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer (= (if (< (at x0 v0) (at x1 v0)) (at x1 v0) (at x0 v0)) wanted))
  (:row 8 :parent 6 :rows 342 :context 5 :spent 753 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 9 :parent 6 :rows 396 :context 5 :spent 876 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :answer nil)
 ))
(:name filter_pos :status :solved :verdict :sound :work 59684 :program (gather x0 (where (length x0) (lambda (v0) (< 0 (at x0 v0)))))
 :problems (
  (:row 0 :parent nil :rows 11 :context 1 :spent 59703 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (gather x0 (where (length x0) (lambda (v0) (< 0 (at x0 v0))))) wanted))
  (:row 1 :parent 0 :rows 11 :context 1 :spent 7835 :outcome 0
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 0 :rows 11 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 143 :context 3 :spent 191 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 4 :parent 0 :rows 34 :context 2 :spent 4283 :outcome 1
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< 0 (at x0 v0)) wanted))
  (:row 5 :parent 0 :rows 34 :context 2 :spent 1752 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
  (:row 6 :parent 4 :rows 34 :context 3 :spent 314 :outcome 1
   :construct (= ?keep wanted)
   :requirement (= ?keep wanted)
   :answer (= (< 0 (at x0 v0)) wanted))
 ))
(:name filter_neg :status :solved :verdict :sound :work 26261 :program (gather x0 (where (length x0) (lambda (v0) (< (at x0 v0) (mod (at x0 v0) (+ 1 1))))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 26280 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (gather x0 (where (length x0) (lambda (v0) (< (at x0 v0) (mod (at x0 v0) (+ 1 1)))))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 7692 :outcome 0
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 0 :rows 10 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 108 :context 3 :spent 156 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 4 :parent 0 :rows 26 :context 2 :spent 3434 :outcome 1
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< (at x0 v0) (mod (at x0 v0) (+ 1 1))) wanted))
  (:row 5 :parent 0 :rows 26 :context 2 :spent 1352 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
  (:row 6 :parent 4 :rows 26 :context 3 :spent 298 :outcome 1
   :construct (= ?keep wanted)
   :requirement (= ?keep wanted)
   :answer (= (< (at x0 v0) (mod (at x0 v0) (+ 1 1))) wanted))
 ))
(:name filter_even :status :solved :verdict :sound :work 284564 :program (gather x0 (where (length x0) (lambda (v0) (< (mod (at x0 v0) (+ 1 1)) 1))))
 :problems (
  (:row 0 :parent nil :rows 12 :context 1 :spent 284593 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (gather x0 (where (length x0) (lambda (v0) (< (mod (at x0 v0) (+ 1 1)) 1)))) wanted))
  (:row 1 :parent 0 :rows 12 :context 1 :spent 83902 :outcome 0
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 1 :rows 128 :context 3 :spent 26392 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 32 :context 2 :spent 41741 :outcome 1
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< (mod (at x0 v0) (+ 1 1)) 1) wanted))
  (:row 4 :parent 0 :rows 32 :context 2 :spent 26940 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
  (:row 5 :parent 3 :rows 32 :context 2 :spent 7013 :outcome 1
   :construct (= ?keep wanted)
   :requirement (= ?keep wanted)
   :answer (= (< (mod (at x0 v0) (+ 1 1)) 1) wanted))
 ))
(:name filter_odd :status :solved :verdict :sound :work 418349 :program (gather x0 (where (length x0) (lambda (v0) (< 0 (mod (at x0 v0) (+ 1 1))))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 418379 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (gather x0 (where (length x0) (lambda (v0) (< 0 (mod (at x0 v0) (+ 1 1)))))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 78301 :outcome 0
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 0 :rows 10 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 146 :context 3 :spent 29926 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 4 :parent 0 :rows 33 :context 2 :spent 39877 :outcome 1
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< 0 (mod (at x0 v0) (+ 1 1))) wanted))
  (:row 5 :parent 0 :rows 33 :context 2 :spent 27728 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
  (:row 6 :parent 4 :rows 33 :context 2 :spent 5662 :outcome 1
   :construct (= ?keep wanted)
   :requirement (= ?keep wanted)
   :answer (= (< 0 (mod (at x0 v0) (+ 1 1))) wanted))
 ))
(:name sort :status :unsolved :verdict :unsolved :work 100000217 :program nil
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 100000264 :outcome 0
   :construct nil
   :requirement (= ?h wanted)
   :answer nil)
  (:row 1 :parent 0 :rows 10 :context 1 :spent 730 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 1 :rows 10 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 3 :parent 0 :rows 28 :context 2 :spent 33384579 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 4 :parent 0 :rows 19 :context 3 :spent 63411269 :outcome 0
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer nil)
  (:row 5 :parent 4 :rows 19 :context 3 :spent 4505 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 6 :parent 3 :rows 28 :context 2 :spent 272 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 7 :parent 3 :rows 489 :context 4 :spent 4194676 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name sort_desc :status :unsolved :verdict :unsolved :work 100000000 :program nil
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 100000049 :outcome 0
   :construct nil
   :requirement (= ?h wanted)
   :answer nil)
  (:row 1 :parent 0 :rows 10 :context 1 :spent 730 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 10 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 4 :parent 0 :rows 31 :context 2 :spent 76290006 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 22 :context 3 :spent 20397707 :outcome 0
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer nil)
  (:row 6 :parent 5 :rows 22 :context 3 :spent 5205 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 7 :parent 4 :rows 31 :context 3 :spent 34609234 :outcome 0
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 8 :parent 4 :rows 31 :context 2 :spent 299 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 9 :parent 4 :rows 638 :context 4 :spent 5457767 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name reverse :status :solved :verdict :sound :work 1271183 :program (tabulate (length x0) (lambda (v0) (at x0 (- (length x0) (+ v0 1)))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 1271215 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (length x0) (lambda (v0) (at x0 (- (length x0) (+ v0 1))))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 730 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 10 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 4 :parent 0 :rows 28 :context 2 :spent 733454 :outcome 1
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at x0 (- (length x0) (+ v0 1))) wanted))
  (:row 5 :parent 0 :rows 19 :context 3 :spent 405704 :outcome 0
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer nil)
  (:row 6 :parent 5 :rows 19 :context 3 :spent 4507 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 7 :parent 4 :rows 28 :context 3 :spent 417017 :outcome 0
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 8 :parent 4 :rows 28 :context 2 :spent 267 :outcome 1
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer (= (at x0 (- (length x0) (+ v0 1))) wanted))
  (:row 9 :parent 4 :rows 504 :context 4 :spent 147366 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name shift1 :status :solved :verdict :sound :work 714177 :program (tabulate (length x0) (lambda (v0) (at x0 (mod (+ v0 1) (length x0)))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 714209 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (length x0) (lambda (v0) (at x0 (mod (+ v0 1) (length x0))))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 730 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 1 :rows 10 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 3 :parent 0 :rows 34 :context 2 :spent 417244 :outcome 1
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at x0 (mod (+ v0 1) (length x0))) wanted))
  (:row 4 :parent 0 :rows 25 :context 3 :spent 165601 :outcome 0
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer nil)
  (:row 5 :parent 4 :rows 25 :context 3 :spent 237 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 6 :parent 3 :rows 34 :context 2 :spent 321 :outcome 1
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer (= (at x0 (mod (+ v0 1) (length x0))) wanted))
  (:row 7 :parent 3 :rows 732 :context 4 :spent 213104 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name tail :status :solved :verdict :sound :work 4091 :program (gather x0 (where (length x0) (lambda (v0) (< 0 v0))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 4099 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (gather x0 (where (length x0) (lambda (v0) (< 0 v0)))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 1596 :outcome 0
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 0 :rows 10 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (try (mod (- 0 1) (length x0)) 0) wanted))
  (:row 4 :parent 1 :rows 138 :context 3 :spent 184 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 30 :context 2 :spent 312 :outcome 1
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< 0 v0) wanted))
  (:row 6 :parent 0 :rows 30 :context 2 :spent 30 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
  (:row 7 :parent 5 :rows 5 :context 1 :spent 0 :outcome 0
   :construct (= ?keep wanted)
   :requirement (= ?keep wanted)
   :answer nil)
 ))
(:name init :status :solved :verdict :sound :work 16884 :program (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) (at x0 v0)))
 :problems (
  (:row 0 :parent nil :rows 12 :context 1 :spent 16900 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) (at x0 v0))) wanted))
  (:row 1 :parent 0 :rows 12 :context 1 :spent 2546 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (try (mod (- 0 1) (length x0)) 0) wanted))
  (:row 2 :parent 0 :rows 12 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 12 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (try (mod (- 0 1) (length x0)) 0) wanted))
  (:row 4 :parent 1 :rows 183 :context 3 :spent 233 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 39 :context 2 :spent 7572 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer nil)
  (:row 6 :parent 0 :rows 39 :context 2 :spent 40 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
  (:row 7 :parent 0 :rows 28 :context 2 :spent 2521 :outcome 1
   :construct (= (tabulate (try (mod (- 0 1) (length x0)) 0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at x0 v0) wanted))
  (:row 8 :parent 7 :rows 28 :context 4 :spent 0 :outcome 1
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer (= (at x0 v0) wanted))
 ))
(:name take2 :status :solved :verdict :sound :work 31084 :program (gather x0 (where (length x0) (lambda (v0) (< v0 (+ 1 1)))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 31102 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (gather x0 (where (length x0) (lambda (v0) (< v0 (+ 1 1))))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 12663 :outcome 0
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 0 :rows 10 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 4 :spent 9526 :outcome 0
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 4 :parent 1 :rows 104 :context 3 :spent 156 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 26 :context 2 :spent 3247 :outcome 1
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< v0 (+ 1 1)) wanted))
  (:row 6 :parent 0 :rows 26 :context 2 :spent 1340 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
 ))
(:name take3 :status :solved :verdict :sound :work 438950 :program (gather x0 (where (length x0) (lambda (v0) (< v0 (+ 1 (+ 1 1))))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 438981 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (gather x0 (where (length x0) (lambda (v0) (< v0 (+ 1 (+ 1 1)))))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 87296 :outcome 0
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 0 :rows 10 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 4 :spent 29598 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (mod (+ (+ 1 1) 1) (+ (length x0) 1)) wanted))
  (:row 4 :parent 1 :rows 159 :context 3 :spent 32514 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 32 :context 2 :spent 35944 :outcome 1
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< v0 (+ 1 (+ 1 1))) wanted))
  (:row 6 :parent 0 :rows 32 :context 2 :spent 26878 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
  (:row 7 :parent 5 :rows 5 :context 1 :spent 28 :outcome 3
   :construct (= ?keep wanted)
   :requirement (= ?keep wanted)
   :answer nil)
 ))
(:name drop2 :status :solved :verdict :sound :work 5046 :program (gather x0 (where (length x0) (lambda (v0) (< 1 v0))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 5058 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (gather x0 (where (length x0) (lambda (v0) (< 1 v0)))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 2587 :outcome 0
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 0 :rows 10 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 4 :spent 890 :outcome 0
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 4 :parent 1 :rows 131 :context 3 :spent 181 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 29 :context 2 :spent 308 :outcome 1
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< 1 v0) wanted))
  (:row 6 :parent 0 :rows 29 :context 2 :spent 29 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
  (:row 7 :parent 5 :rows 5 :context 1 :spent 0 :outcome 0
   :construct (= ?keep wanted)
   :requirement (= ?keep wanted)
   :answer nil)
 ))
(:name concat :status :solved :verdict :sound :work 36465979 :program (tabulate (+ (length x1) (length x0)) (lambda (v0) (try (at x0 v0) (at x1 (- v0 (length x0))))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 36466008 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (+ (length x1) (length x0)) (lambda (v0) (try (at x0 v0) (at x1 (- v0 (length x0)))))) wanted))
  (:row 1 :parent 0 :rows 10 :context 2 :spent 2359 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (+ (length x1) (length x0)) wanted))
  (:row 2 :parent 0 :rows 10 :context 11 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 9 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (+ (length x1) (length x0)) wanted))
  (:row 4 :parent 1 :rows 124 :context 4 :spent 292 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 1 :rows 134 :context 4 :spent 312 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :answer nil)
  (:row 6 :parent 0 :rows 52 :context 3 :spent 28620463 :outcome 1
   :construct (= (tabulate (+ (length x1) (length x0)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (try (at x0 v0) (at x1 (- v0 (length x0)))) wanted))
  (:row 7 :parent 6 :rows 842 :context 5 :spent 10902593 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 8 :parent 6 :rows 945 :context 5 :spent 5535441 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :answer nil)
 ))
(:name running_sum :status :solved :verdict :sound :work 5084 :program (scan 0 (lambda (v0 v1) (+ v1 v0)) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 5092 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan 0 (lambda (v0 v1) (+ v1 v0)) x0) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 730 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 10 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 4 :parent 0 :rows 32 :context 2 :spent 2720 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 23 :context 3 :spent 1174 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer (= (+ v1 v0) wanted))
  (:row 6 :parent 4 :rows 624 :context 4 :spent 696 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 7 :parent 0 :rows 10 :context 1 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (+ v1 v0)) x0) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (+ v1 v0)) x0) wanted)
   :answer (= (scan 0 (lambda (v0 v1) (+ v1 v0)) x0) wanted))
 ))
(:name running_max :status :solved :verdict :sound :work 121220 :program (scan (try (at x0 0) 0) (lambda (v0 v1) (if (< v0 v1) v1 v0)) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 121241 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan (try (at x0 0) 0) (lambda (v0 v1) (if (< v0 v1) v1 v0)) x0) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 730 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 0 :rows 10 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 4 :parent 0 :rows 31 :context 2 :spent 83264 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 22 :context 3 :spent 20793 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer (= (if (< v0 v1) v1 v0) wanted))
  (:row 6 :parent 5 :rows 22 :context 3 :spent 219 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 7 :parent 4 :rows 31 :context 2 :spent 309 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 8 :parent 4 :rows 578 :context 4 :spent 653 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 9 :parent 0 :rows 10 :context 1 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (if (< v0 v1) v1 v0)) x0) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (if (< v0 v1) v1 v0)) x0) wanted)
   :answer (= (scan (try (at x0 0) 0) (lambda (v0 v1) (if (< v0 v1) v1 v0)) x0) wanted))
 ))
(:name running_min :status :solved :verdict :sound :work 107796 :program (scan (try (at x0 0) 0) (lambda (v0 v1) (if (< v1 v0) v1 v0)) x0)
 :problems (
  (:row 0 :parent nil :rows 11 :context 1 :spent 107817 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan (try (at x0 0) 0) (lambda (v0 v1) (if (< v1 v0) v1 v0)) x0) wanted))
  (:row 1 :parent 0 :rows 11 :context 1 :spent 803 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 2 :parent 1 :rows 11 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (length x0) wanted))
  (:row 3 :parent 0 :rows 35 :context 2 :spent 67413 :outcome 0
   :construct (= (tabulate (length x0) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 4 :parent 0 :rows 25 :context 3 :spent 21723 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= ?step wanted)
   :answer (= (if (< v1 v0) v1 v0) wanted))
  (:row 5 :parent 4 :rows 25 :context 3 :spent 242 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 6 :parent 3 :rows 35 :context 3 :spent 47964 :outcome 0
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 7 :parent 3 :rows 35 :context 2 :spent 343 :outcome 0
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer nil)
  (:row 8 :parent 3 :rows 828 :context 4 :spent 942 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
  (:row 9 :parent 0 :rows 11 :context 1 :spent 0 :outcome 1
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
  (:row 1 :parent 0 :rows 19 :context 1 :spent 36261028 :outcome 0
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 1 :rows 297 :context 3 :spent 33444507 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 3 :parent 0 :rows 61 :context 2 :spent 46126436 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer nil)
  (:row 4 :parent 0 :rows 61 :context 2 :spent 69 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
 ))
(:name evens_idx :status :solved :verdict :sound :work 155248 :program (gather x0 (where (length x0) (lambda (v0) (< (mod v0 (+ 1 1)) 1))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 155282 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (gather x0 (where (length x0) (lambda (v0) (< (mod v0 (+ 1 1)) 1)))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 42367 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (/ (+ 1 (length x0)) (+ 1 1)) wanted))
  (:row 2 :parent 0 :rows 10 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 3 :spent 17204 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (/ (+ (length x0) 1) (+ 1 1)) wanted))
  (:row 4 :parent 1 :rows 134 :context 3 :spent 18443 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 31 :context 2 :spent 35211 :outcome 1
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< (mod v0 (+ 1 1)) 1) wanted))
  (:row 6 :parent 0 :rows 31 :context 2 :spent 26051 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer nil)
  (:row 7 :parent 5 :rows 5 :context 1 :spent 25 :outcome 3
   :construct (= ?keep wanted)
   :requirement (= ?keep wanted)
   :answer nil)
  (:row 8 :parent 0 :rows 18 :context 2 :spent 7293 :outcome 1
   :construct (= (tabulate (/ (+ 1 (length x0)) (+ 1 1)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at x0 (+ v0 v0)) wanted))
  (:row 9 :parent 8 :rows 18 :context 3 :spent 956 :outcome 0
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 10 :parent 8 :rows 18 :context 2 :spent 178 :outcome 1
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer (= (at x0 (+ v0 v0)) wanted))
  (:row 11 :parent 8 :rows 328 :context 4 :spent 400 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name odds_idx :status :solved :verdict :sound :work 429478 :program (tabulate (/ (length x0) (+ 1 1)) (lambda (v0) (at x0 (+ v0 (+ v0 1)))))
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 429515 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (/ (length x0) (+ 1 1)) (lambda (v0) (at x0 (+ v0 (+ v0 1))))) wanted))
  (:row 1 :parent 0 :rows 10 :context 1 :spent 8059 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (/ (length x0) (+ 1 1)) wanted))
  (:row 2 :parent 0 :rows 10 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 3 :spent 6328 :outcome 0
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 4 :parent 1 :rows 100 :context 3 :spent 150 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 25 :context 2 :spent 278936 :outcome 0
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer nil)
  (:row 6 :parent 0 :rows 25 :context 2 :spent 29 :outcome 1
   :construct (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)
   :answer (= (gather x0 (where (length x0) (lambda (v0) (< 0 (mod v0 (+ 1 1)))))) wanted))
  (:row 7 :parent 0 :rows 11 :context 2 :spent 78732 :outcome 1
   :construct (= (tabulate (/ (length x0) (+ 1 1)) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (at x0 (+ v0 (+ v0 1))) wanted))
  (:row 8 :parent 7 :rows 11 :context 4 :spent 17873 :outcome 0
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 9 :parent 7 :rows 11 :context 2 :spent 111 :outcome 1
   :construct (= (at x0 ?j) wanted)
   :requirement (= (at x0 ?j) wanted)
   :answer (= (at x0 (+ v0 (+ v0 1))) wanted))
  (:row 10 :parent 7 :rows 177 :context 4 :spent 38651 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x0) wanted)
   :answer nil)
 ))
(:name sum :status :solved :verdict :sound :work 76315 :program (fold 0 (lambda (v0 v1) (+ v0 v1)) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 76322 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (fold 0 (lambda (v0 v1) (+ v0 v1)) x0) wanted))
  (:row 1 :parent 0 :rows 10 :context 5 :spent 22226 :outcome 0
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 2 :parent 0 :rows 145 :context 3 :spent 565 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer (= (fold 0 (lambda (v0 v1) (+ v0 v1)) x0) wanted))
 ))
(:name len :status :solved :verdict :sound :work 840 :program (length x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 840 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (length x0) wanted))
  (:row 1 :parent 0 :rows 10 :context 5 :spent 0 :outcome 1
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer (= (length x0) wanted))
 ))
(:name head :status :solved :verdict :sound :work 5407 :program (try (at x0 0) 0)
 :problems (
  (:row 0 :parent nil :rows 27 :context 1 :spent 5409 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (try (at x0 0) 0) wanted))
  (:row 1 :parent 0 :rows 27 :context 5 :spent 0 :outcome 1
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer (= (try (at x0 0) 0) wanted))
  (:row 2 :parent 0 :rows 481 :context 3 :spent 524 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
 ))
(:name last :status :solved :verdict :sound :work 1687 :program (fold 0 (lambda (v0 v1) v1) x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 1689 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (fold 0 (lambda (v0 v1) v1) x0) wanted))
  (:row 1 :parent 0 :rows 10 :context 5 :spent 1040 :outcome 0
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 2 :parent 0 :rows 155 :context 3 :spent 0 :outcome 1
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer (= (fold 0 (lambda (v0 v1) v1) x0) wanted))
 ))
(:name min_el :status :unsolved :verdict :unsolved :work 26627378 :program nil
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 26627390 :outcome 2
   :construct nil
   :requirement (= ?h wanted)
   :answer nil)
  (:row 1 :parent 0 :rows 10 :context 5 :spent 11999155 :outcome 0
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 2 :parent 0 :rows 140 :context 3 :spent 7259673 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
 ))
(:name max_el :status :unsolved :verdict :unsolved :work 23665234 :program nil
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 23665245 :outcome 2
   :construct nil
   :requirement (= ?h wanted)
   :answer nil)
  (:row 1 :parent 0 :rows 134 :context 3 :spent 15246720 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
 ))
(:name count_pos :status :unsolved :verdict :unsolved :work 30872469 :program nil
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 30872481 :outcome 2
   :construct nil
   :requirement (= ?h wanted)
   :answer nil)
  (:row 1 :parent 0 :rows 10 :context 5 :spent 14919618 :outcome 0
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 2 :parent 0 :rows 137 :context 3 :spent 7043815 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
 ))
(:name count_even :status :unsolved :verdict :unsolved :work 22451502 :program nil
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 22451514 :outcome 2
   :construct nil
   :requirement (= ?h wanted)
   :answer nil)
  (:row 1 :parent 0 :rows 10 :context 5 :spent 13800387 :outcome 0
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 2 :parent 0 :rows 140 :context 3 :spent 632623 :outcome 0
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
  (:row 1 :parent 0 :rows 596 :context 3 :spent 63984185 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x0) wanted)
   :answer nil)
 ))
(:name inc :status :solved :verdict :sound :work 340 :program (+ x0 1)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 341 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (+ x0 1) wanted))
 ))
(:name dec :status :solved :verdict :sound :work 370 :program (+ x0 -1)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 371 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (+ x0 -1) wanted))
 ))
(:name dbl :status :solved :verdict :sound :work 370 :program (+ x0 x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 371 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (+ x0 x0) wanted))
 ))
(:name neg :status :solved :verdict :sound :work 360 :program (* x0 -1)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 361 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (* x0 -1) wanted))
 ))
(:name abs :status :solved :verdict :sound :work 29339 :program (try (/ x0 (/ 1 x0)) x0)
 :problems (
  (:row 0 :parent nil :rows 16 :context 1 :spent 29340 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (try (/ x0 (/ 1 x0)) x0) wanted))
 ))
(:name sq :status :solved :verdict :sound :work 470 :program (* x0 x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 1 :spent 471 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (* x0 x0) wanted))
 ))
(:name add :status :solved :verdict :sound :work 510 :program (+ x1 x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 511 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (+ x1 x0) wanted))
 ))
(:name sub :status :solved :verdict :sound :work 520 :program (- x0 x1)
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 521 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (- x0 x1) wanted))
 ))
(:name mul :status :solved :verdict :sound :work 695 :program (* x0 x1)
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 696 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (* x0 x1) wanted))
 ))
(:name min :status :solved :verdict :sound :work 6722 :program (if (< x1 x0) x1 x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 6723 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (if (< x1 x0) x1 x0) wanted))
 ))
(:name max :status :solved :verdict :sound :work 6976 :program (if (< x0 x1) x1 x0)
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 6977 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (if (< x0 x1) x1 x0) wanted))
 ))
(:name cons :status :solved :verdict :sound :work 936793 :program (tabulate (+ (length x1) 1) (lambda (v0) (try (at x1 (- v0 1)) x0)))
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 936814 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (tabulate (+ (length x1) 1) (lambda (v0) (try (at x1 (- v0 1)) x0))) wanted))
  (:row 1 :parent 0 :rows 10 :context 2 :spent 1089 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (+ (length x1) 1) wanted))
  (:row 2 :parent 1 :rows 10 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (+ (length x1) 1) wanted))
  (:row 3 :parent 0 :rows 41 :context 3 :spent 658763 :outcome 1
   :construct (= (tabulate (+ (length x1) 1) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer (= (try (at x1 (- v0 1)) x0) wanted))
  (:row 4 :parent 3 :rows 903 :context 5 :spent 270329 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :answer nil)
 ))
(:name add_k :status :solved :verdict :sound :work 7126 :program (scan x0 (lambda (v0 v1) (+ x0 v1)) x1)
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 7135 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan x0 (lambda (v0 v1) (+ x0 v1)) x1) wanted))
  (:row 1 :parent 0 :rows 10 :context 2 :spent 840 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x1) wanted))
  (:row 2 :parent 0 :rows 10 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (length x1) wanted))
  (:row 4 :parent 0 :rows 29 :context 3 :spent 4401 :outcome 0
   :construct (= (tabulate (length x1) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 20 :context 4 :spent 1281 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x1) wanted)
   :requirement (= ?step wanted)
   :answer (= (+ x0 v1) wanted))
  (:row 6 :parent 4 :rows 29 :context 3 :spent 1415 :outcome 0
   :construct (= ?e wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 7 :parent 4 :rows 603 :context 5 :spent 715 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :answer nil)
  (:row 8 :parent 0 :rows 10 :context 2 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (+ x0 v1)) x1) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (+ x0 v1)) x1) wanted)
   :answer (= (scan x0 (lambda (v0 v1) (+ x0 v1)) x1) wanted))
 ))
(:name mul_k :status :solved :verdict :sound :work 5467 :program (scan x0 (lambda (v0 v1) (* v1 x0)) x1)
 :problems (
  (:row 0 :parent nil :rows 10 :context 2 :spent 5475 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (scan x0 (lambda (v0 v1) (* v1 x0)) x1) wanted))
  (:row 1 :parent 0 :rows 10 :context 2 :spent 840 :outcome 1
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer (= (length x1) wanted))
  (:row 2 :parent 0 :rows 10 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 10 :context 4 :spent 0 :outcome 1
   :construct (= ?n wanted)
   :requirement (= ?n wanted)
   :answer (= (length x1) wanted))
  (:row 4 :parent 0 :rows 28 :context 3 :spent 2804 :outcome 0
   :construct (= (tabulate (length x1) (lambda (v0) ?e)) wanted)
   :requirement (= ?e wanted)
   :answer nil)
  (:row 5 :parent 0 :rows 19 :context 4 :spent 1350 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) ?step) x1) wanted)
   :requirement (= ?step wanted)
   :answer (= (* v1 x0) wanted))
  (:row 6 :parent 4 :rows 577 :context 5 :spent 665 :outcome 0
   :construct (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v1 v2) ?step) x1) wanted)
   :answer nil)
  (:row 7 :parent 0 :rows 10 :context 2 :spent 0 :outcome 1
   :construct (= (scan ?start (lambda (v0 v1) (* v1 x0)) x1) wanted)
   :requirement (= (scan ?start (lambda (v0 v1) (* v1 x0)) x1) wanted)
   :answer (= (scan x0 (lambda (v0 v1) (* v1 x0)) x1) wanted))
 ))
(:name take_n :status :solved :verdict :sound :work 4591 :program (gather x1 (where (length x1) (lambda (v0) (< v0 x0))))
 :problems (
  (:row 0 :parent nil :rows 11 :context 2 :spent 4596 :outcome 1
   :construct nil
   :requirement (= ?h wanted)
   :answer (= (gather x1 (where (length x1) (lambda (v0) (< v0 x0)))) wanted))
  (:row 1 :parent 0 :rows 11 :context 2 :spent 1195 :outcome 0
   :construct (= (tabulate ?n (lambda (v0) ?e)) wanted)
   :requirement (= ?n wanted)
   :answer nil)
  (:row 2 :parent 0 :rows 11 :context 5 :spent 1 :outcome 2
   :construct (= ?h wanted)
   :requirement (= ?h wanted)
   :answer nil)
  (:row 3 :parent 1 :rows 163 :context 4 :spent 288 :outcome 0
   :construct (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :requirement (= (fold ?init (lambda (v0 v1) ?step) x1) wanted)
   :answer nil)
  (:row 4 :parent 0 :rows 35 :context 3 :spent 663 :outcome 1
   :construct (= (gather x1 (where (length x1) (lambda (v0) ?keep))) wanted)
   :requirement (= ?keep wanted)
   :answer (= (< v0 x0) wanted))
  (:row 5 :parent 0 :rows 35 :context 3 :spent 35 :outcome 0
   :construct (= (gather x1 (where (length x1) (lambda (v0) ?keep))) wanted)
   :requirement (= (gather x1 (where (length x1) (lambda (v0) ?keep))) wanted)
   :answer nil)
 ))

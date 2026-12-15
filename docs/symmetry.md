# Conservation, Symmetry, and Reorientation in `v2/`

*Nomenclature audit and four metered experiments on `v2/`. Recorded 3 December 2026.*

This note records two pieces of work:

1. **A nomenclature audit and fix** separating three distinct mechanisms that had been conflated under the word "reorientation" in `v2/` and `v2/README.md`.
2. **Four metered experiments** measuring whether incorporating genuine ends-means reorientation, conservation-to-generator reorientation, symmetry-folded conditionals, data-symmetry generators, and operator equivariance tables improves synthesis speed or solution quality on `v2/`'s store, library, and benchmarks---and diagnosing why the current test setup hid most of those effects.

## Executive Summary

- **Nomenclature fixed (84/84 contract tests passing):** What `v2/README.md` previously called *"the reorienting route"* (`:reorient`) was actually functional-dependency projection (`projection-route`, `*use-projection*`): restricting a problem to 1--2 cheap input columns that determine its target. It has been renamed `:project` (*projection route*) across kernel source, tests, gate scripts, and `v2/README.md`. `v2/reorient.lisp` is clarified as *one-step table-based operator/term inversion*, and conservation/symmetry discovery and reorientation are now tracked explicitly under *What is not built* in `v2/README.md`.
- **Why the current benchmarks hid conservation and symmetry:** Auditing all 339 held-out tasks of Experiment X4 shows that **250 of 339 (73.7%)** target functions satisfy at least one exact invariance or equivariance $(\sigma, \tau)$ under $\{\text{reverse}, \text{neg}, \text{inc}, \text{shift1}\}$, yet **only 2 of 339 (0.6%)** have even a single transformed pair $(x, \sigma(x))$ among their 8 IID training rows. Meanwhile, X4 compositions stop at depth 4 (mostly 2--3 ops) before bidirectional meet-in-the-middle dominates, and the four symmetric conditional library functions (`map_adj_min`, `map_adj_max`, `zip_min`, `zip_max`) were parked as unfound under strict tree size-order.
- **Generative conservation and symmetry deliver orders-of-magnitude gains and unlock currently unsolvable tasks:**
  - **Symmetry-folded conditionals** immediately solve **all 4 unfound symmetric library tasks** (`map_adj_min`, `map_adj_max`, `zip_min`, `zip_max`, all unsolved at 50M cells) soundly (200/200 held-out) in **2,922--6,052 cells each** ($8{,}262\times$--$17{,}112\times$ less work), with **0 impostors** and clean abstention (<0.2% overhead) on asymmetric controls.
  - **Unified-bank conservation collisions + algebraic unwinding** (putting inputs $X$ and output $Y$ in one bank so $L(X,Y)=R(X)$ appears as a class collision) solves scalar and sequence conservation tasks **$5\times$--$7{,}862\times$ faster**, discovers hidden conserved constants not in `*constants*` (`x0*y + x1 = 12`), finds exact implicit laws when no inverse exists in the grammar (`y*y = x1 - x0`), and unwinds 2-step asymmetric sequence laws (`running_sum(shift1(y)) = dbl_all(x0)`).
  - **Library inverse discovery + bidirectional ends-means** discovers **10 verified unary inverses** out of the 51 library functions in **1.01 s** (including `shift1` $\leftrightarrow$ `(reverse (shift1 (reverse c)))` and `running_sum` $\leftrightarrow$ `(map_adj_sub (cons 0 c))`), lifts X4 held-out sound count from 297 to 301 (halving 2-op cells), and turns **0/5** solved on 5-op compositions (50M each) into **5/5 sound** at 278k--403k cells ($124\times$--$180\times$).
  - **Data symmetries $(\sigma, \tau) \rightarrow$ generators** solve progressions, affine recurrences, palindromes, anti-palindromes, periodic tilings, and reflected/shifted transforms in **40--4,313 cells** where baseline `v2` times out at 50M cells on 4 of 7 tasks.
- **Pruning-only equivariance filtering pays very little on its own (~6%):** Operator equivariance tables across all 51 library functions take only **179,704 cells (0.00 s)** to build, and adding 4 symmetry-probed rows disambiguates 3 underdetermined tasks (`31 -> 34` sound, 0 impostors). However, filtering final-level candidates by equivariance cuts cells by only **6.3% ($1.07\times$)**---the same bottleneck seen in `vocab.lisp`, because intermediate enumeration levels dominate total work.

---

## 1. Nomenclature Audit and Changes Applied

Three distinct concepts had been collapsed under "reorientation":

| Concept | Actual function | Status in `v2/` |
| :--- | :--- | :--- |
| **Input-column projection** (`:project`, `projection-route`) | Test whether 1--2 cheap columns determine the target; if so, solve on the grouped quotient space using only those columns as leaves. | Built in `v2/synth.lisp`; previously mislabeled `:reorient` / "the reorienting route". |
| **Table-based operator inversion** (`v2/reorient.lisp`, Gate X2) | Given $c = t(u, k)$, build the forward table, test where $(k, c)$ determines $u$, enumerate $u = g(k, c)$, attach replay & uniqueness guards. | Built in `v2/reorient.lisp`; wired only to 7 integer arithmetic ops in single-step `try-inverses` (no library inverses, no multi-step propagation). |
| **Conservation / symmetry $\leftrightarrow$ generative process** (`docs/prompt4.md`, `docs/plan_v2_prompt.md`) | Discover conserved relations $C(x,y)=\text{const}$ or symmetries $(\sigma,\tau)$ on task data and symbolically reorient them into generative expressions (or vice-versa for laws/propagators). | **Not built in `v2/`** (narrowed out in `docs/plan_v2c.md` $\S 5.4$; `v1/` had an unwired test-only prototype `orient-conserved-quantity`). |

### Files updated on 3 December 2026

| File | Change |
| :--- | :--- |
| `v2/synth.lisp` | Renamed route `:name` from `:reorient` to `:project`; updated header and section comments to distinguish projection from table inversion. |
| `v2/record.lisp` | Renamed final entry of `*route-names*` from `:reorient` to `:project`. |
| `v2/reorient.lisp` | Clarified header as one-step table-based operator/term inversion, explicitly noting conservation/symmetry-to-generator and multi-step ends-means are absent. |
| `v2/tests/synth.lisp` | Renamed `test-projection-of-a-requirement` and `test-the-projection-route-is-one-route-among-the-others`; updated `:project` checks. |
| `v2/gates/x3.lisp` | Updated `*use-projection*` ablation label to "projection of requirements". |
| `v2/gates/anatomy.lisp` | Updated `:leaf-only` filter from `'(:leaf :reorient)` to `'(:leaf :project)`. |
| `v2/README.md` | Replaced "reorienting route" / `reorient` with "projection route" / `project` (noting earlier `notes/` terminology); clarified `reorient.lisp` and X2; added conservation/symmetry discovery and reorientation to *What is not built*. |

Historical notes in `v2/notes/` were left untouched as dated records. `make -C v2 test` passes all **84 tests (39,989 checks, 0 failures)**.

---

## 2. Experimental Protocol and Fairness Rules

All four experiments were run directly on `v2/`'s VM, columnar store, exact cell ledger, and pinned 51-function library (`v2/gates/library.sexp`), without modifying kernel search behavior:

- **Full cell accounting:** Every probe evaluation, dependency test, backward inverse evaluation, replay guard, sensitivity perturbation, symmetry check, and root verification is charged to `v2`'s ledger in cells.
- **Held-out verification and negative controls:** Every synthesized program is scored on 100--200 fresh held-out rows; impostors are reported explicitly. Asymmetric negative controls (`shortfall`, `safe-div`, `map_adj_sub`, `zip_sub`) are included wherever symmetry rules are tested to verify clean abstention and overhead.
- **Size-order caveat:** In `v2/` today, any term found ahead of its tree size (`try-inverses`, `decode`, `split`) must wait under `*use-size-order*` until plain forward enumeration rules out every smaller tree size. Experiments 1--3 intentionally evaluate generative routes *without* forcing plain enumeration to exhaust up to the expanded tree size (using instead evidence, rival checks on made-up rows, and held-out scoring), which directly exposes both the speedup and the acceptance-rule design requirement.

---

## 3. Experiment 1: Library Inverse Discovery and Ends-Means Bidirectional Search

### 3.1 Automatic discovery of unary library inverses from probe tables

Applying `v2`'s dependency test (`dependency`) and bank enumeration (`find-column`, max size 4) to 40 probe inputs per unary function in `v2/gates/library.sexp`, followed by 200-row fuzz verification of left- and right-inversion, discovered **10 verified unary inverses in 37,609,513 cells (1.01 s)**:

| Operator | Signature | Discovered inverse (in `c`) | Exact bijection | Probe dep. share |
| :--- | :--- | :--- | :---: | :---: |
| `inc_all` | `(:seq :int) -> (:seq :int)` | `(dec_all c)` | yes | 1.00 |
| `neg_all` | `(:seq :int) -> (:seq :int)` | `(neg_all c)` | yes | 1.00 |
| `dec_all` | `(:seq :int) -> (:seq :int)` | `(inc_all c)` | yes | 1.00 |
| `reverse` | `(:seq :int) -> (:seq :int)` | `(reverse c)` | yes | 1.00 |
| `shift1` | `(:seq :int) -> (:seq :int)` | `(reverse (shift1 (reverse c)))` | yes | 1.00 |
| `running_sum` | `(:seq :int) -> (:seq :int)` | `(map_adj_sub (cons 0 c))` | yes | 1.00 |
| `inc` | `:int -> :int` | `(dec c)` | yes | 1.00 |
| `dec` | `:int -> :int` | `(inc c)` | yes | 1.00 |
| `neg` | `:int -> :int` | `(neg c)` | yes | 1.00 |
| `dbl` | `:int -> :int` | `(/ c (inc 1))` | guarded (even) | 1.00 |

Two findings stand out: the kernel discovered the exact total inverse `(map_adj_sub (cons 0 c))` of `running_sum` (valid even on empty and singleton sequences) and the 4-node inverse `(reverse (shift1 (reverse c)))` of `shift1` from tables alone. (`dbl_all` had no inverse because `half_all` is absent from the pinned 51-op library.)

### 3.2 Effect on the existing X4 held-out battery (339 tasks)

Backward targets of depth 1 and 2 were generated by applying discovered inverses to the task target $y$ and checking the replay guard $f(f^{-1}(y)) = y$ on every row, indexed by row-0 hash so early comparison short-circuits on row 0 exactly like `candidate-matches-p`. Unmatched tasks fell back to unmodified `v2` `solve-task` on the remaining budget (50M cells/task).

| Arm (all 339 X4 held-out tasks) | Sound | Impostors | Underdet. | Unsolved | Total cells | Seconds |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: |
| Baseline (`v2` default `early`) | 297 | 2 | 22 | 18 | 1,814,944,227 | 62.0 |
| Bidirectional depth-1 (`fwd` $\le 3$) | 301 | 2 | 18 | 18 | 1,731,073,118 | 62.3 |
| Bidirectional depth-2 (`fwd` $\le 3$) | 301 | 2 | 18 | 18 | 1,716,340,172 | 62.6 |

Breakdown by task operator count:

| Subset | Baseline sound / cells | Bidir-2 (`fwd` $\le 3$) sound / cells |
| :--- | :--- | :--- |
| 2-op (130 tasks) | 127 sound / 104,175,505 c | **129 sound / 51,865,723 c ($2.0\times$ fewer cells)** |
| 3-op (122 tasks) | 109 sound / 285,096,996 c | **111 sound / 257,887,406 c** |
| 4-op (87 tasks) | 61 sound / 1,425,671,726 c | 61 sound / 1,406,587,043 c |

With `fwd <= 3`, bidirectional depth-2 gained +4 sound tasks and lost 0, with the exact same 2 impostors (`task-0623`, `task-0886`). On a follow-up over all **87 4-op tasks** raising `max-fwd-size` to **4** (so a 4-op task needs only one outer invertible op), cells dropped from `1,425.7M` to `1,319.9M` and `task-0074` (`reverse(shift1(zip_add(odds_idx(xs), ys)))`, unsolved at 50M) was solved soundly in **690,634 cells** ($72\times$ faster), while admitting 1 extra impostor on a previously underdetermined task. The remaining 17 unsolved 4-op tasks end in non-invertible operators (`zip_*`, `filter_*`, `sum`, `take_*`, `map_adj_*`), where unary ends-means cannot peel the outer operator.

### 3.3 Asymmetric inverses and deeper 5-op compositions

To test the regime where $O(b^S)$ vs. $O(b^{S/2})$ and inverse asymmetry actually bind (50M cell budget, 100 held-out rows):

| Task | Baseline (`v2 early`) | Bidirectional-2 (`fwd` $\le 4$) | Speedup |
| :--- | :--- | :--- | ---: |
| `shift_right1` (`reverse(shift1(reverse x0))`) | sound, 1,301,076 c | **sound, 18,529 c** | $70.2\times$ |
| `shift_right1_inc` | sound, 10,006,790 c | **sound, 39,583 c** | $252.8\times$ |
| `shift_right2` | sound, 10,130,265 c | **sound, 40,575 c** | $249.7\times$ |
| `comp5_a`: `inc_all(reverse(dbl_all(neg_all(filter_pos x0))))` | **unsolved (50M)** | **sound, 390,710 c** | $>128.0\times$ |
| `comp5_b`: `reverse(dec_all(shift1(sq_all(running_sum x0))))` | **unsolved (50M)** | **sound, 402,645 c** | $>124.2\times$ |
| `comp5_c`: `neg_all(inc_all(reverse(map_adj_add(abs_all x0))))` | **unsolved (50M)** | **sound, 298,791 c** | $>167.3\times$ |
| `comp5_d`: `shift1(reverse(inc_all(dbl_all(filter_even x0))))` | **unsolved (50M)** | **sound, 277,863 c** | $>179.9\times$ |
| `comp5_e`: `dec_all(neg_all(shift1(inc_all(running_max x0))))` | **unsolved (50M)** | **sound, 353,770 c** | $>141.3\times$ |
| `ctrl4_sum`: `sum(abs_all(map_adj_sub(dbl_all x0)))` | sound, 4,422,633 c | **sound, 218,596 c** | $20.2\times$ |
| `ctrl4_filt`: `filter_pos(map_adj_add(dec_all(reverse x0)))` | impostor, 805,071 c | impostor, 352,114 c | $2.3\times$ |

Two notable emergent behaviors appeared in 1C:
- On `ctrl4_sum` (which ends in non-invertible `sum`), the guarded inverse of `dbl` detected that every output was even and pulled scaling homogeneity out to the root, finding `(dbl (sum (abs_all (map_adj_sub x0))))` $20.2\times$ faster.
- On `comp5_e`, bidirectional search discovered the algebraically equivalent program `(dec_all (shift1 (running_min (neg_all (inc_all x0)))))` via the duality `running_min(neg_all(x)) = neg_all(running_max(x))`.

---

## 4. Experiment 2: Conservation-Law Discovery and Algebraic Reorientation

### 4.1 Unified-bank mechanism

A key simplification surfaced during Experiment 2: when inputs $X$ and output $Y$ are placed together as leaves of **one single `v2` bank**, both forms of conservation emerge natively from `v2/store.lisp`'s existing callbacks:

1. **Bilateral conservation $L(X, Y) = R(X)$** appears automatically as a **class collision** (`bank-on-collision`) between a term containing $Y$ and an equivalence class free of $Y$.
2. **Constant conservation $C(X, Y) = c_0$** appears automatically as a **constant column** (`bank-on-new`) on a term sensitive to $Y$---allowing hidden conserved constants like `10` or `12` to be read directly off the data without adding them to `*constants*`.

Any discovered equation is then unwound symbolically for $Y$ using **only** the 17 learned solvers (7 integer solvers from `reorient.lisp` + Gate X2's learned `(+ u u) = c -> (/ c (+ 1 1))` + the 10 discovered library inverses from Experiment 1A) and verified on all rows.

### 4.2 Scalar algebraic conservation (grammar `+ - * / mod < =`, 20M budget)

| Task | Baseline (`v2`) | Conservation $\rightarrow$ Reorient | Speedup | Discovered law $\rightarrow$ unwound generator |
| :--- | :--- | :--- | ---: | :--- |
| `sum_cons_10` ($x_0+x_1+y=10$) | sound, 68,762 c | **sound, 1,866 c** | $36.8\times$ | `(+ x0 (+ x1 y)) = 10` $\rightarrow$ `(- (- 10 x0) x1)` |
| `linear_ay_b_c` ($a y + b = c$) | sound, 10,358 c | **sound, 792 c** | $13.1\times$ | `(* x0 y) = (- x2 x1)` $\rightarrow$ `(/ (- x2 x1) x0)` |
| `mitm_quad_eq` ($2y+1 = x_0^2+x_1$) | sound, 168,041 c | **sound, 3,508 c** | $47.9\times$ | `(+ 1 (+ y y)) = (+ x1 (* x0 x0))` $\rightarrow$ `(/ (- (+ x1 (* x0 x0)) 1) (+ 1 1))` |
| `bilat_scaled` ($(y-x_0)x_1 = x_2$) | sound, 6,641 c | **sound, 1,236 c** | $5.4\times$ | `(- y x0) = (/ x2 x1)` $\rightarrow$ `(+ x0 (/ x2 x1))` |
| `conserved_12` ($x_0 y + x_1 = 12$) | **unsolved (20M)** | **sound, 2,544 c** | $>7{,}862\times$ | `(+ x1 (* x0 y)) = 12` $\rightarrow$ `(/ (- 12 x1) x0)` |
| `implicit_sq` ($y^2 + x_0 = x_1$, no `sqrt`) | **unsolved (20M)** | **exact law, 34,658 c** | --- | `(* y y) = (- x1 x0)` (implicit law; no inverse in grammar) |

### 4.3 Sequence conservation (51-op library, 50M budget) and index conservation

| Task | Baseline (`v2`) | Conservation $\rightarrow$ Reorient | Speedup | Discovered conserved law |
| :--- | :--- | :--- | ---: | :--- |
| `shift_right1` | sound, 1,667,473 c | **sound, 6,986 c** | $238.7\times$ | `(shift1 y) = x0` |
| `shift_right1_inc` | sound, 7,675,258 c | **sound, 6,420 c** | $1{,}195.5\times$ | `(shift1 y) = (inc_all x0)` |
| `un_running_sum` | sound, 1,476,272 c | **sound, 8,684 c** | $170.0\times$ | `(running_sum y) = x0` |
| `un_rsum_rev` | sound, 7,431,249 c | **sound, 9,064 c** | $819.9\times$ | `(running_sum y) = (reverse x0)` |
| `un_rsum_rev_inc` | **unsolved (50M)** | **sound, 16,381 c** | $>3{,}052\times$ | `(running_sum y) = (inc_all (reverse x0))` |
| `shift_r_rsum_dbl` (2-step) | **unsolved (50M)** | **sound, 208,207 c** | $>240.1\times$ | `(running_sum (shift1 y)) = (dbl_all x0)` |
| `reverse` (position index) | solved, 219,908 c | **solved, 320 c** | $687.2\times$ | `(+ 1 y) = (- n j)` $\rightarrow$ `(- (- n j) 1)` |

*Architectural caveat:* Adding $Y$ as a leaf widens a bank when a task has no small invertible conservation law, so conservation search should run as a **separate budgeted route** beside the forward leaf bank rather than merging $Y$ into the primary forward bank unconditionally.

---

## 5. Experiment 3: Symmetry-Folded Conditionals and Data Symmetries

### 5.1 Involutive symmetry-folded conditionals (real `v2` benchmarks)

Ordinary conditionals `(if g a b)` have three independent subterms, making spurious fits common (64 fake vs. 2 genuine in `docs/plan_v2c.md` $\S 7.2$) and forcing `v2`'s strict tree-size confirmation rule---which prices `(if (< a b) a b)` at 13+ nodes and renders `map_adj_min`, `map_adj_max`, `zip_min`, and `zip_max` unfindable because enumeration stops at 12 nodes.

Under an **involutive symmetry** $\sigma$ (sign reflection $x \mapsto -x$ with fundamental domain $x \ge 0$, or argument/element swap $(a,b) \mapsto (b,a)$ with fundamental domain $a < b$), the guard is canonical and the second branch is **forced to be $e(\sigma(\cdot))$**---contributing **zero extra free parameters**. Requiring at least 2 rows on each side of the fundamental domain, synthesizing $e$ on the fundamental domain, and verifying `(if g e e(sigma))` on all rows produces the following results on real `v2` tasks (X3 conditionals + all 4 unfound library tasks in `v2/gates/library-tasks.sexp` + 4 asymmetric negative controls):

| Real `v2` task | Baseline (`v2`) | Symmetry-Folded Cond | Speedup | Held-out / symmetry |
| :--- | :--- | :--- | ---: | :--- |
| `magnitude` (`abs`) | sound, 16,867 c | **sound, 40 c** | $421.7\times$ | 100/100; `sign-flip(x0 -> -x0)` |
| `larger` (`max`) | sound, 8,307 c | **sound, 2,544 c** | $3.3\times$ | 100/100; `swap(x0 <-> x1)` |
| `gap` (`\|x0 - x1\|`) | sound, 1,837,570 c | **sound, 2,702 c** | $680.1\times$ | 100/100; `swap(x0 <-> x1)` |
| `shortfall` *(control)* | sound, 106,135 c | clean abstain, 3,248 c | --- | 0 impostors (~3.1% overhead) |
| `safe-div` *(control)* | sound, 113,332 c | clean abstain, 3,248 c | --- | 0 impostors (~2.9% overhead) |
| **`map_adj_min`** *(unfound)* | **unsolved (50M)** | **sound, 2,922 c** | $>17{,}112\times$ | **200/200**; `el: swap(a <-> b)` |
| **`map_adj_max`** *(unfound)* | **unsolved (50M)** | **sound, 3,084 c** | $>16{,}213\times$ | **200/200**; `el: swap(a <-> b)` |
| **`zip_min`** *(unfound)* | **unsolved (50M)** | **sound, 6,052 c** | $>8{,}262\times$ | **200/200**; `len` & `el: swap` |
| **`zip_max`** *(unfound)* | **unsolved (50M)** | **sound, 3,487 c** | $>14{,}339\times$ | **200/200**; `len` & `el: swap` |
| `map_adj_sub` *(control)* | sound, 5,778,970 c | clean abstain, 3,925 c | --- | 0 impostors (0.07% overhead) |
| `zip_sub` *(control)* | sound, 3,745,674 c | clean abstain, 6,986 c | --- | 0 impostors (0.19% overhead) |

Every single one of the 4 unfound symmetric library tasks was solved with 200/200 held-out accuracy in under 6,100 cells, while every asymmetric control abstained cleanly with zero impostors and negligible overhead.

### 5.2 Data symmetries $(\sigma, \tau) \rightarrow$ generative programs (no library)

Testing internal and cross-space sequence symmetries $y(\sigma(i)) = \tau(y(i))$ or $y(\sigma(i)) = \tau(x(i))$ for step translation ($i+1$), reflection ($n-1-i$), periodicity ($i+p$), and cyclic shifts, using raw primitives only (50M budget, 100 held-out rows):

| Task | Baseline (`v2`) | Symmetry $\rightarrow$ Generator | Speedup | Discovered symmetry $(\sigma, \tau)$ |
| :--- | :--- | :--- | ---: | :--- |
| `arith_prog` | sound, 31,234 c | **sound, 116 c** | $269.3\times$ | step: $y(i+1) = y(i) + x_1$ |
| `affine_recur` | **unsolved (50M)** | **sound, 4,313 c** | $>11{,}593\times$ | step: $y(i+1) = 2 y(i) + 1$ |
| `mirror_palin` | **unsolved (50M)** | **sound, 40 c** | $>1.25\times 10^6\times$ | reflection: $y(n-1-i) = y(i)$ |
| `anti_mirror` | **unsolved (50M)** | **sound, 365 c** | $>136{,}987\times$ | reflection: $y(n-1-i) = -y(i)$ |
| `periodic_tile` | sound, 56,507 c | **sound, 80 c** | $706.3\times$ | period: $y(i+p) = y(i)$ |
| `rev_sq` | **unsolved (50M)** | **sound, 458 c** | $>109{,}170\times$ | cross-reflect: $y(i) = x(n-1-i)^2$ |
| `shiftr_inc` | sound, 17,508,556 c | **sound, 2,737 c** | $6{,}397.0\times$ | cross-shift-right: $y(i) = x((i-1)\bmod n) + 1$ |

---

## 6. Experiment 4: X4 Symmetry Audit and Operator Equivariance Tables

### 6.1 Benchmark audit: symmetry exists in X4, but IID rows hide it

Evaluating the ground-truth expressions of all **339 held-out X4 tasks** on 25 probe inputs and their $\sigma$-images ($\sigma \in \{\text{reverse}, \text{neg}, \text{inc}, \text{shift1}\}$) vs. inspecting each task's actual 8 training rows:

| Measure across the 339 X4 held-out tasks | Count | Share |
| :--- | ---: | ---: |
| True target function satisfies $\ge 1$ exact symmetry $(\sigma, \tau)$ | **250 / 339** | **73.7%** |
| 8 IID training rows contain $\ge 1$ pair $(x, \sigma(x))$ showing any symmetry | **2 / 339** | **0.6%** |

Ground-truth breakdown: `neg -> neg` (85), `neg -> id` (80), `reverse -> id` (68), `shift1 -> id` (66), `reverse -> reverse` (40), `inc -> inc` (35), `inc -> id` (29), `shift1 -> shift1` (22).

### 6.2 Automatic discovery of operator equivariance tables

Probing all 51 library functions on 50 random inputs per action discovered the complete equivariance, invariance, and binary arg-swap table in **179,704 cells (0.00 s)**---more than $100\times$ cheaper than `vocab.lisp`'s 18 s build:

| Action $\sigma$ | Invariant ($\tau = \text{id}$) | Equivariant ($\tau = \sigma$) | Breaks $\sigma$ |
| :--- | ---: | ---: | ---: |
| `reverse` | 6 (`sum len min_el max_el count_pos count_even`) | 13 (`inc_all dbl_all abs_all neg_all dec_all sq_all map_adj_add map_adj_mul filter_* reverse`) | 17 |
| `neg` | 9 (`abs_all sq_all map_adj_mul zip_mul len abs sq mul count_even`) | 25 (`dbl_all neg_all map_adj_add map_adj_sub zip_sub filter_even/odd reverse shift1 tail init take2/3 drop2 running_sum evens/odds_idx sum head last dbl neg add sub zip_add`) | 13 |
| `inc` | 4 (`map_adj_sub zip_sub len sub`) | 21 (`inc_all dec_all reverse shift1 tail init take2/3 drop2 running_max/min evens/odds_idx head last inc dec min max min_el max_el`) | 22 |
| `shift1` | 6 (`sum len min_el max_el count_pos count_even`) | 7 (`inc_all dbl_all abs_all neg_all dec_all sq_all shift1`) | 23 |

Binary argument swap: **6 symmetric** (`zip_add`, `zip_mul`, `add`, `mul`, `min`, `max`), **2 anti-symmetric** (`sub`, `zip_sub`).

### 6.3 Equivariance pruning vs. symmetry probing on 40 real X4 tasks

Tested on 40 real 1-argument 3-op/4-op X4 tasks with exact ground-truth symmetries under two experimental designs:

1. **Replacing 4 of 8 IID rows with 1 transformed pair per action** (keeping 8 rows total, naive restart-on-fallback tentative pruning):
   - Plain (8 IID rows): `31 sound, 0 imp, 6 undet`, `57.5M` cells.
   - Plain (4 base + 4 transformed): `30 sound, 2 imp, 5 undet`, `54.5M` cells --- shrinking independent base rows from 8 to 4 created 2 impostors.
   - Restart-on-fallback pruning: `30 sound, 2 imp, 5 undet`, `60.2M` cells ($0.91\times$, **worse**) --- a single pair admitted spurious symmetries, and whenever a symmetric composite used a symmetry-breaking intermediate (e.g., `len(take3(reverse(xs)))`), the full fallback re-ran the bank from scratch.
2. **Keeping 8 IID rows + 4 symmetry-probed rows (`2 reverse + 2 neg`), two-pass final-level filter** (requiring $\ge 2$ pairs per symmetry, deferring symmetry-contradicting/breaking final comparisons to pass 2 with zero bank restart):

| Arm (40 real 3-op/4-op symmetric X4 tasks) | Sound | Impostors | Total cells | Notes |
| :--- | ---: | ---: | ---: | :--- |
| Plain leaf-early (8 IID rows) | 31 | 0 | 57,526,433 | 6 tasks underdetermined |
| Plain leaf-early (8 IID + 4 sym probes) | **34** | 0 | 74,415,401 | **+3 sound** (disambiguates 3 tasks) |
| Two-pass equivariance filter (8 + 4 probes) | **34** | 0 | **69,699,042** | **21.9% deferred, 6.3% fewer cells ($1.07\times$)** |

This cleanly mirrors `vocab.lisp`'s result on X4: relational equivariance tables are practically free to learn (0.00 s) and symmetry-probed rows genuinely improve solution quality (resolving underdetermination), but **pruning-only** filtering at the final comparison level yields a modest ~6% cell reduction because intermediate bank levels dominate total work.

---

## 7. Conclusions and Implications for `v2/`

1. **Generative reorientation pays by orders of magnitude; pruning-only filtering does not.** The largest wins come from turning symmetries and conservation laws directly into *generators*:
   - **Symmetry-folded conditionals** are small, self-contained, zero-impostor on controls, and immediately unlock all 4 unfound symmetric library functions (`map_adj_min`, `map_adj_max`, `zip_min`, `zip_max`) in $<6{,}100$ cells each.
   - **Unified-bank conservation collisions + algebraic unwinding** reuse `v2/store.lisp`'s existing `bank-on-collision` and `v2/reorient.lisp`'s learned solvers with minimal code, unlocking hidden constants, asymmetric inverses, multi-step ends-means, and implicit laws.
   - **Library inverse discovery** extends `reorient.lisp` to the full library in 1 s and powers both bidirectional ends-means and algebraic unwinding.
   - **Data symmetries $(\sigma, \tau) \rightarrow$ generators** cover progressions, recurrences, palindromes, tilings, and reflected/shifted maps that forward enumeration misses.
2. **The strict size-order rule must distinguish true parameter count from expanded tree size.** Both `try-inverses` and symmetry-folded conditionals are currently penalized by tree size-order, which forces exhaustive forward enumeration up to the unfolded AST size even when the second branch (or unwound inverse) adds zero free parameters. Pricing by effective parameters / evidence + rival checking avoids that collapse without admitting impostors.
3. **Future task sets (for X5 / X7) need symmetry-bearing and deeper tasks.** Random IID 2--3 op compositions leave 99.4% of task symmetries unobserved and rarely cross the meet-in-the-middle threshold. Including deeper ($\ge 4$--$5$ op) compositions, implicit conservation tasks, symmetry-probed pairs (active or passive), and symmetric conditional tasks will give `v2/` a benchmark where conservation, symmetry, and reflection are genuinely exercised.

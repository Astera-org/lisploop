---
header-includes:
  - \usepackage{amsmath}
  - \usepackage{amssymb}
  - \usepackage{tikz}
  - \usetikzlibrary{arrows.meta,positioning,fit,backgrounds,calc}
---

# Audit of Claim (c) Phase 3 & Early Phase 4 (`Full X9`) Ahead of `v2/` Reflection Completion

*10 December 2026. Audited at branch `hof` commit `6bf59ba` (`HEAD`, following `2b29631` Phase 2 and `b1c6a5c` Phase 3) plus the Phase 4A workspace (`docs/claim_c_phase4/`), cross-referenced against `docs/prompt4.md`, `docs/plan_v2c.md`, `docs/plan_v2c_audit.md`, `v2/notes/*.md`, `docs/claim_c_reflection_plan.md`, `docs/claim_c_audit.md`, and `docs/research/*.md`.*

---

## Executive Scorecard

| Audit Question | Verdict | Headline Finding |
| :--- | :--- | :--- |
| **1. Mathematical Soundness** | **Sound core; 5 concrete defects to fix before merge** | Kraft two-mode quasi-metric, store-native 1-WL stabilization, 32-row probe canonicalization, `order-fiber`, and `scan-route` `:later-positions` `dependency = 1` are mathematically sound. However, we reproduced **5 bugs**: (M1) a silent `1D-ARC` impostor gate regression at `6bf59ba` (`30 > 28` ceiling) from `:projected t` bypassing `*strict-conditionals-only*`; (M2) default `*residual-mdl* t` overwriting 0-error verified exact programs with non-fitting impostors (`200/200` $\to$ `145/200`); (M3) `dual-chart-route` `:size (as-cost 1)` short-circuiting smallest-first confirmation (`3`-node truth bypassed by `9`-node expansion); (M4) `verify-motif-instance-by-wl` matching an empty board due to missing closed-ALO degree tags; and (M5) `reflect-policy` squaring `spent` (`calib * yield-m`) and reading inclusive `spent` instead of step-exclusive `own`. |
| **2. Task-Knowledge Smuggling** | **Zero literal AST smuggling in `v2/`; 4 structural / harness leaks** | `v2/` discovers all readings, landmarks, skeletons, dual charts, and analogies in-process (`1d-move-2p-dp` `0/50` $\to$ `8/50` verified genuine via `allow-oob` ablation). However: (S1) `phase4_suite.lisp` classifies 1-WL motifs into hardcoded `:locked-candidates` / `:x-wing` Sudoku loops and drops `4/8` `:general` motifs; (S2) `where-index-route` hardcodes `make_charts.py`'s `(length xs)` / `-1` empty-match sentinels; (S3) `rel-sym-orbit` has `0` automorphism orbits across all `864` pairs and pre-aligns outside `solve-task`; and (S4) `allow-oob` is secretly gated on `:landmarks` non-emptiness while `make-padded-probe-seq` uses 1D-ARC-shaped zero-padded bars. |
| **3. Elegance & Streamlining (`cccc`)** | **`3,323` `cccc` (`+52.7%` vs `2,176`, >4.3$\times$ budget); `~220` `cccc` recoverable** | Per-function `max` improved (`74` $\to$ `55`), but whole-kernel `cccc` grew `+1,147` vs the planned `+230..+265`. Dead `sig` computation in `record.lisp`, dead `refute-problem-by-words`, orphaned ledger views (`step-ledger`, `route-calibration`, `names-used`, `construct-table`), two bespoke Lisp AST walkers in `reflect.lisp` (instead of a ~40-line `(:term T)` instance `Space`), and ~25 hardcoded magic cutoffs account for the bloat. |
| **4. Consistency with Planning Trail** | **Phases 1--3 aligned; `X9` ~65% complete; Audit Steps 2 & 4 skipped** | `v2/gates/x9.lisp` passes Clauses 1--3 as standalone calls, **but** `wl-refine`, `find-space-map`, and `discover-operator-analogies` have **zero callers inside `v2/`**, and `synth.lisp` still cannot pose or solve a `(:row S)` map-typed requirement hole (`plan_v2c.md` §5.9, §11.2 `X9`). High-leverage `claim_c_audit.md` §6 **Step 2** (two-stage operator scope narrowing, `105x` 51-op ceiling) and **Step 4** (prefix-row `fold` determinization, `85/215` DreamCoder tasks) remain unbuilt. |
| **5. Literature Insights** | **6 actionable omissions; 2 proven by prototype in this audit** | (L1) **Certified McKay target-automorphism orbital pruning** (`nauty`/`Traces`) collapses `5xC6` vs `4xC6+2xC3` from `257,214` backtracks (`:cutoff`) to **`13` backtracks (`20--28 ms`, exact `:not-isomorphic`)** on both disconnected and connected graphs; (L2) **Zero-Sudoku-rules closed-ALO subgraph matching** (Ullmann/VF2) beats the hardcoded loops (`13.18x` vs `12.07x` branch cut, `3.09x` net speedup); plus (L3) Minton utility eviction, (L4) Stitch non-overlapping corpus-MDL, (L5) `LoopInvGen`/`Probe` interleaved sub-grammars, and (L6) Hong & Aiken paramorphic prefix-row determinization. |
| **6. Phase 4 & Reflection Directives** | **7 concrete directives (`D1`--`D7`)** | Fix M1--M3 & S1--S4 first (`D1`--`D2`), streamline `v2/` back under `~3,100` `cccc` (`D3`), wire `(:row S)` holes + orbital pruning + pattern maps inside `v2/` for true `X9` (`D4`), land Audit Steps 2 & 4 (`D5`), and connect operator analogies + Minton utility eviction for `X5`/`X6` ahead of `X8` (`D6`--`D7`). |

\begin{center}
\resizebox{0.99\textwidth}{!}{%
\begin{tikzpicture}[
  >=Latex,
  box/.style={draw, rounded corners=2pt, fill=white, align=center, font=\footnotesize, inner sep=6pt, minimum height=2.45cm},
  warnbox/.style={draw, dashed, rounded corners=2pt, fill=gray!7, align=center, font=\footnotesize, inner sep=6pt, minimum height=2.45cm}
]
  % Row 1 (anchored off center column so all 3 columns share uniform row baselines & gaps)
  \node[box, text width=5.3cm] (ref) {\textbf{4. Unified Store Reflection (\texttt{D3}/\texttt{D6})}\\Replace AST walkers w/ \texttt{(:term T)} space\\+ Stitch MDL; fix \texttt{reflect-policy} \texttt{spent}$^2$\\via \texttt{step-ledger}; Minton utility eviction};
  \node[box, text width=5.15cm, left=0.80cm of ref] (rec) {\textbf{1. Search Record (\texttt{record.lisp})}\\\texttt{:problems} \& \texttt{:steps} spaces;\\drop dead \texttt{sig} column (\texttt{-28 cccc}, \texttt{D3})};
  \node[box, text width=5.2cm, right=0.85cm of ref] (cond) {\textbf{7. Soundness Fixes (\texttt{D1.1}--\texttt{D1.2})}\\Enforce \texttt{<16}-row conditional strictness on\\\texttt{:projected t} (\texttt{1darc} \texttt{30} $\to$ ${\le}\,$\texttt{28} imp);\\protect 0-error fits from \texttt{*residual-mdl*}};

  % Row 2
  \node[box, text width=5.3cm, below=0.60cm of ref] (x9h) {\textbf{5. In-Kernel \texttt{X9} \& Motifs (\texttt{D2}/\texttt{D4})}\\Pose \texttt{(:row S)} map holes inside \texttt{synth};\\domain-blind \texttt{closed-ALO} motif matcher\\(\texttt{3.09x} net, \texttt{13.18x} branches, 0 rules)};
  \node[warnbox, text width=5.15cm, left=0.80cm of x9h] (wl) {\textbf{2. Store 1-WL \& Maps (\texttt{store.lisp})}\\\texttt{wl-refine}, \texttt{find-space-map} (0 \texttt{v2/} callers);\\add McKay orbits \& \texttt{:pattern} maps (\texttt{D4})};
  \node[box, text width=5.2cm, right=0.85cm of x9h] (routes) {\textbf{8. Skipped Audit Levers (\texttt{D5})}\\Step 2: 2-stage \texttt{names-used} operator scope;\\Step 4: prefix/tail-row \texttt{fold} determinization\\(\texttt{85/215} DreamCoder, \texttt{16/250} LF250)};

  % Row 3
  \node[box, text width=5.3cm, below=0.60cm of x9h] (dual) {\textbf{6. Dual \& Analogy Transport (\texttt{D1.3}/\texttt{D6})}\\Restore honest \texttt{term-size} confirmation in\\\texttt{solve-dual-fiber}; transport analogies};
  \node[warnbox, text width=5.15cm, left=0.80cm of dual] (oa) {\textbf{3. Probe Analogies (\texttt{reorient.lisp})}\\\texttt{discover-operator-analogies}\\(0 \texttt{v2/} callers; wire via \texttt{D6})};
  \node[box, text width=5.2cm, right=0.85cm of dual] (gates) {\textbf{9. Stage C--D Completion (\texttt{D6}--\texttt{D7})}\\True in-kernel \texttt{X9} (\texttt{24/24}) $\to$\\\texttt{X5} (compounding) $\to$ \texttt{X6}/\texttt{X7} $\to$ \texttt{X8} last};

  % Edges
  \draw[->] (rec.east) -- (ref.west);
  \draw[->, dashed] (wl.east) -- (x9h.west);
  \draw[->, dashed] (oa.east) -- (dual.west);

  \draw[->] (ref.east) -- (cond.west);
  \draw[->] ([yshift=-0.45cm]ref.east) -- ([yshift=0.45cm]routes.west);
  \draw[->] ([yshift=-0.45cm]x9h.east) -- ([yshift=0.45cm]gates.west);
  \draw[->] (dual.east) -- (gates.west);

  \draw[->] (cond.south) -- (routes.north);
  \draw[->] (routes.south) -- (gates.north);
\end{tikzpicture}}%
\end{center}

---

## 1. Mathematical Soundness Audit

### 1.1 Sound Foundations Verified

1. **Prefix-Free Kraft Two-Mode Residual Quasi-Metric (`v2/synth.lisp:353-392`):**
   - Verified across `:int`, `:bool`, `(:seq T)`, and `(:tuple ...)` on value-only columns: flag `'0'` = `1` bit exact match; flag `'10'` = sparse residual $2 + L_{\delta}(k) + k(\lceil \log_2 n \rceil + \Delta)$; flag `'11'` = dense residual $2 + \sum_r \Delta_r$, with length mismatch charging $2 + L_{\delta}(\lvert\Delta \text{len}\rvert) + \text{overlap} + \text{tail}$. Because `'0'`, `'10'`, `'11'` form a complete prefix code and Elias-$\delta$ satisfies Kraft's inequality ($\sum_{k \ge 1} 2^{-L_\delta(k)} \le 1$), $\sum_y 2^{-d(x,y)} \le 1$ holds unconditionally, forming a valid asymmetric Lawvere quasi-metric (`docs/research/lit-geometry.md` §10.6; asymmetry is intentional because coding $y$ given $x$ is directional).
   - *Minor defensive note:* `value-delta-bits` (`v2/synth.lisp:353-368`) returns fallback `4` if `(status-p want)` is true (`got` status is already charged `+16` bits, and problem targets satisfy `values-only-p`, so this branch is currently unreachable, but guarding `(or (status-p got) (status-p want))` symmetrically makes the helper total on status columns).

2. **Store-Native 1-WL Refinement & Verified Backtracking (`v2/store.lisp:133-327`):**
   - `wl-refine` (`v2/store.lisp:221-246`) terminates when `(= next-k k)`. Because `wl-round` (`v2/store.lisp:196-219`) prepends the current canonical rank column `colors` (`0..k-1`) as element `0` of `(cons colors channels)` and `rank-canonical-groups` sorts groups lexicographically by their keys, `next-k = k` implies every previous color class remained unsplit *and* retained its exact canonical order (`next-colors = colors` pointwise). Thus `wl-refine` stops only at true partition *and* canonical-rank stabilization.
   - Every candidate bijection emitted by `find-space-map` (`v2/store.lisp:270-327`) passes `verify-space-map` (`v2/store.lisp:248-268`) across all `:row` and value columns, guaranteeing **zero false positives** even on Cai-Fürer-Immerman (CFI) counterexamples to $k$-WL.
   - *Minor total-order edge defect in `canonical-cell<` (`v2/store.lisp:133-155`):* `cell-kind-tag` assigns tag `3` to both `symbol` and `string`, and line 150 compares them via `(string< (string a) (string b))`. For a symbol `'|foo|` vs string `"foo"` (or `pkg1::x` vs `pkg2::x`), `canonical-cell<` returns `NIL` in both directions while `equal` is `NIL`, violating strict weak ordering if mixed symbol/string `init-cols` are passed. Separating `symbol` (comparing `package-name` then `symbol-name`) and `string` into distinct tags fixes this in 3 lines.

3. **Shared 32-Row Probe-Space Canonicalization vs.\ `laws.lisp` Self-Poisoning (`v2/reflect.lisp:299-410`):**
   - Directly honors `docs/claim_c_audit.md` §3.2's finding that `laws.lisp` cannot be wired into reflection because `(try x y) -> x` collapses total OOB fallbacks `(try (at xs (- i 1)) 0)` onto partial `(at xs (- i 1))` (where `:oom`/`:div0` crashes are skipped during law checking on `:int`). Evaluating normalized candidate readings on a shared 32-row probe space where `:oob` is an explicit status value keeps `(try (at x0 (- v0 1)) 0)` and `(at x0 (- v0 1))` in distinct equivalence classes while collapsing true algebraic duplicates via `group-rows`.

4. **Construct-Fiber & 1-D Order-Fiber Unification + `scan-route` `:later-positions` Empty-Fiber Cut (`v2/synth.lisp:1903-1960, 2230-2234`):**
   - Unifying `at` and `gather` under `construct-fiber` / `index-fiber`, unifying `cat`-prefix/suffix and monotone runs under 2-pass $O(n+m)$ `order-fiber`, and checking `(= (dependency ... :later-positions) 1)` before opening `scan-route`'s `?step` bank (`+15` public sound, `-12` impostors, `-619M` cells in Phase 3) are exact Necessary-Condition checks (`dependency < 1` on `(acc, elem) -> next_acc` proves **no** deterministic scan step of any size exists).

---

### 1.2 Five Concrete Mathematical & Soundness Defects Uncovered

> **Warning (Pre-Merge Soundness Blockers).** Defects M1, M2, and M3 affect live `v2/` synthesis soundness and optimality today. All three were reproduced in standalone SBCL scripts and have surgical 3--12 line fixes (Directive `D1`).

#### Defect M1 --- Silent `1D-ARC` Impostor Gate Regression at `HEAD` (`6bf59ba`) (`30 > 28` Ceiling)
- **Where:** `v2/synth.lisp:813-817` (`offer`) and `docs/claim_c_phase3/results/public-cv-cleaned.txt`.
- **Mechanism:** In Phase 3 commit `b1c6a5c`, `offer` enforced conditional strictness on small-group projected chart subproblems via `projected-strict-p`, holding `1darc-wf-p3` and `1darc-lfo-p3` at `28` impostors (`<= 28` committed record gate; `docs/claim_c_phase3/results/public-cv.txt:35-56`). Pre-Phase-4 cleanup commit `6bf59ba` deleted `projected-strict-p` while leaving `(not (problem-projected p))` in `offer`:
  ```lisp
  (when (and *strict-conditionals-only*
             (not (problem-projected p))
             (< (problem-n p) 16)
             (term-has-if-p term)
             (not (conditional-strictly-earns-p p term sz)))
    (return-from offer held))
  ```
  Commit `6bf59ba` re-verified `sygus`, `eclist`, and `lf250` in `public-cv-cleaned.txt`, **omitting `1darc`**.
- **Empirical Verification:** Running `1darc-wf-p3` at `HEAD` (`6bf59ba`) yields `141` sound (`4.06x` shared-sound speedup) **but `30` impostors (`> 28` gate ceiling, FAIL)**---specifically `+3` impostors in `1d-scale-dp` (`6` $\to$ `9`) and `+1` in `1d-move-2p-dp` (`0` $\to$ `1`), both of which solve 3-train-row tasks through `chart-route` (`:projected t`), where 3-group projected subproblems now accept unvalidated `if` splits.
- **Companion root-row leak:** On non-projected `tabulate` `?e` subproblems, `(problem-n p)` is the exploded `positions` count (`20..60` pixels even on a 3-row `1D-ARC` task), so `(< (problem-n p) 16)` is `NIL` while `(< (problem-root-n p) 16)` is `T` (only `> *max-size*` conditionals are checked via line 821, excusing `<= *max-size*` conditionals). Checking `(< (if (problem-projected p) (problem-n p) (problem-root-n p)) 16)` (without exempting `problem-projected`) closes both leaks uniformly.

#### Defect M2 --- Default `*residual-mdl* t` Overwrites Verified 0-Error Clean Programs with Non-Fitting Impostors
- **Where:** `v2/task.lisp:117-140, 170-186` and `v2/synth.lisp:146`.
- **Mechanism:** `*residual-mdl*` defaults to `t` globally. Whenever `n >= 16` (`>= *trust-rows*`), `solve-rows` runs exact synthesis (`program`), and **even when `program` fits 100% of training rows (`0` errors)**, line 179 unconditionally runs `(adopt-residual-fit task space fit-rows program notes)`. Worse:
  1. `adopt-residual-fit` compares two **incommensurable bit currencies**: `best-fit-bits` charges `name-bits` (compact offline prefix-codec bits, e.g.\ ~11 bits for `(+ a b)` + ~27 bits for 1 sparse residual = `38.0` bits), whereas `exact-bits` for a conditional found via `split-route` can exceed `120--236` bits, plus heuristic constants `+4d0`, `+3d0`, `+14d0`.
  2. Line 171 checks `(fits-rows-p candidate task fit-rows)` instead of `all-rows` (`(task-rows task)`), **silently excusing training-row failures** on a noiseless task.
- **Empirical Verification:** On a **100% noiseless** 32-row scalar task `f(a,b,c) = (if (= a b) (* c (* c c)) (+ a b))` where 1 of 32 training rows satisfies `a = b` and 40 of 200 held-out rows satisfy `a = b`:
  - `(*residual-mdl* nil)`: `status = solved`, `fits-all-train = T`, **`200 / 200` (`sound`)**, `prog = (if (= a b) (* c (* c c)) (+ a b))`.
  - `(*residual-mdl* t)` (**live `v2/` default**): `status = solved`, **`fits-all-train = NIL`**, **`145 / 200` (`impostor`)**, `prog = (+ a b)` (`bounded-residual MDL (+ a b) (1 row diff, 38.0 vs 236.0 bits)`).
  *(Note: `docs/claim_c_phase4/phase4_suite.lisp:205` had to manually bind `(*residual-mdl* nil)` around `solve-task` on 42-row `X9-PORTS` tasks to avoid this trap.)*

#### Defect M3 --- `dual-chart-route` `:size (as-cost 1)` Short-Circuits Smallest-First Confirmation
- **Where:** `v2/law.lisp:196-209` (`solve-dual-fiber`).
- **Mechanism:** `solve-dual-fiber` binds `(*confirm-ratio* 0)` and offers the reconstructed primal program with `:size (as-cost 1)`:
  ```lisp
  (offer p primal (max 1d0 (- (problem-baseline p) (rule-size sub-rule)))
         :size (as-cost 1))
  ```
  Because `(rule-size held)` is recorded as `1.0d0`---smaller than every competing route's `route-bound` (including `:leaf` at size 2 or 3)---`live-routes` (`v2/synth.lisp:3195`) immediately empties and `settle` terminates search **without ever checking size-2 or size-3 leaf programs**, violating `docs/plan_v2c.md` §7.2 (`Smallest First`). Furthermore, `:evidence` uses `(problem-baseline p)` while subtracting `(rule-size sub-rule)` instead of pricing `primal`, and `sub` runs against a dual-transformed baseline (`wht4` scales magnitudes $4\times$, inflating baseline bits by $+2n$ bits).
- **Empirical Verification:** When the true target is the **3-node** program `(csum (inc_all xs))` with `(csum cdiff inc_all shl1)` in `*library*`:
  - `(*use-dual-charts* nil)`: finds optimal **size `3.00`** `(csum (inc_all xs))`.
  - `(*use-dual-charts* t)` (**live `v2/` default**): `dual-chart-route` fires at cost `5` (before `:leaf` enumerates size 3), reconstructs the **9-node** `(csum (tabulate (length xs) (lambda (v0) (+ (at xs v0) 1))))`, stamps it `:size 1.00`, and halts immediately without ever testing `(csum (inc_all xs))`.

#### Defect M4 --- Unsound `verify-motif-instance-by-wl` Slice Representation in `X9-AMO`
- **Where:** `docs/claim_c_phase4/phase4_suite.lisp:319-338, 496-503`.
- **Mechanism:** Soundness of an X-Wing or Locked-Candidates elimination for digit $d$ depends on **At-Least-One (ALO) closure**: the defining base lines/boxes must have **no other active candidate cells for $d$ outside the motif slice** (`active_board_degree(u, d) == motif_slice_degree(u)`). However, `build-slice-store-graph` only encodes the induced subgraph among the selected motif cells (`#(1 5)` of cells) plus geometric tags `2 = :box`, `3 = :line`, omitting ALO closure.
- **Empirical Verification:** Calling `verify-motif-instance-by-wl` on a **completely empty board (`#x1FF` in all 81 cells)** for any $2 \times 2$ rectangle + target cell returns **`MATCHED` (`T`)**. In `phase4_suite.lisp`, unsound eliminations were avoided *only* because the imperative Lisp loop (`phase4_suite.lisp:533-558`) hand-checked `(= (length cells1) 2)` before calling `verify-motif-instance-by-wl`. Encoding `3 = closed-ALO-clause` (`active_degree == slice_degree`) vs `2 = open-AMO-clause` directly in the slice graph makes the 1-WL motif itself mathematically sound (see §2.2).

#### Defect M5 --- `reflect-policy` `spent^2` Dimensional Defect & `own` vs.\ `spent` Mismatch
- **Where:** `v2/reflect.lisp:253-255, 705-764`.
- **Mechanism:**
  1. The docstring claims `reflect-policy` uses *"Step-0 `own` step-exclusive cells"* (`docs/claim_c_audit.md` §3.4), yet line 732 reads `(sspent (column-of steps 'spent))`---inclusive cells across child subproblems---ignoring `(column-of steps 'own)`.
  2. Line 717 multiplies `(round (* calib yield-m))` where `calib = sp / pr` (`spent / predicted`) and `yield-m = cpw / best-cpw` (`(spent / wins) / best_cpw`), **squaring `spent` (`sp^2`)**. Worse, `pr` records `effective-route-cost` (`v2/synth.lisp:3050`), which *already* includes any multiplier from a previous reflection pass, creating feedback drift across multi-pass reflection (only clipped by hardcoded `cap-m = 6` or `24`).

---

## 2. Task-Knowledge Smuggling & Benchmark Honesty Audit

### 2.1 What Passed Cleanly (Including Our `1D-ARC` `allow-oob` Ablation)

- **Zero literal AST or domain-name smuggling in `v2/`:** Grep and manual line-by-line inspection across `v2/*.lisp` confirm zero hardcoded benchmark names, zero pre-seeded coordinate readings, zero pre-seeded HOF skeletons, and zero hardcoded dual transforms (`dual-chart-route` discovers involuntary/invertible transforms dynamically from `*library*` via `library-dual-charts` in `v2/law.lisp:76-157`).
- **Ablation of the `allow-oob` confound on `1D-ARC`:** Because `tabulate-route` (`v2/synth.lisp:1694`) flips `allow-oob` from `NIL` to `T` whenever `:landmarks` is non-empty, we tested whether `1d-move-2p-dp` (`0/50` cold $\to$ `8/50` wf, `6/50` lfo) was secretly unlocked just by turning on `allow-oob`. With a dummy non-empty `:landmarks` entry (`allow-oob = T`, zero real readings) and with readings reflected from 60 non-move tasks, `1d-move-2p-dp` scored **`0 / 50` sound** (`1,004,851,238` cells, identical to cold). The `+8` / `+6` solves genuinely come from reflected shift readings `((try (at $0 (- v0 1)) v0) (at $0 (- v0 1)))` transferred across movement families.

### 2.2 Four Structural / Harness Smuggling Leaks Found (and Verified Remedies)

#### Smuggling S1 --- Hardcoded Sudoku Propagators in `phase4_suite.lisp` + Sculpted Boards in `make_amo_puzzles.lisp`
- **Finding:** `docs/claim_c_phase4/make_amo_puzzles.lisp:179-220` (`sculpt-board-with-motifs`) explicitly plants `5` X-Wing rectangles and `2` Pointing/Claiming patterns into every generated board. Then, after `harvest-conflict-motifs` genuinely discovers `8` recurring 1-WL conflict-slice signatures on the 12 training boards, `docs/claim_c_phase4/phase4_suite.lisp:387-403` runs `classify-discovered-motif` to bucket them into hardcoded Sudoku names (`:locked-candidates`, `:x-wing`, `:swordfish`, `:general`), and `apply-learned-wl-motifs!` (`phase4_suite.lisp:505-562`) executes hand-written imperative Sudoku propagation loops **only** for `:locked-candidates` and `:x-wing`---**silently discarding `4` of the `8` discovered 1-WL motifs (`:general`, including the #2 most frequent motif with `11/12` board support)**.
- **Empirical Proof of a 100% Zero-Sudoku-Knowledge Remedy:** We stripped **all** Sudoku geometry (`:box`, `:line`, `:x-wing`, `:locked-candidates`) from the learner and solver, encoding only pure propositional `AMO+ALO` clause semantics (`0 = root literal`, `1 = active literal`, `2 = open AMO clause`, `3 = closed ALO clause` where `active_degree == slice_degree`), harvested **all `7` domain-blind 1-WL motifs**, and applied **all `7` motifs** via one generic ~50-line degree-filtered bipartite subgraph matcher:

| Arm on `100` Held-Out `AMO+ALO(9)` Boards | Sudoku Rules in Learner/Propagator | Motifs Applied | Sound | Search Branches | `Learn + Search` Cells | Net Speedup (`>= 3.0x` Gate) |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: |
| `amo-floor` (unit/hidden-single + MRV) | None | `0` | `100 / 100` | `20,850` | `0 + 15,103,805 = 15,103,805` | `1.00x` |
| Current `amo-x9-wl` (`phase4_suite.lisp`) | **Hardcoded `:x-wing` & `:locked-candidates` loops + `:box/:line` tags** | `4 / 8` (`4` `:general` dropped) | `100 / 100` | `1,728` (`12.07x`) | `270,845 + 2,326,902 = 2,597,747` | `5.81x` (smuggled fast-path) |
| **New Domain-Blind Closed-ALO Subgraph Matcher** | **Zero (`0` Sudoku concepts; pure `AMO`/`closed-ALO` incidence)** | **`7 / 7` (100%)** | **`100 / 100`** | **`1,582` (`13.18x`)** | **`258,755 + 4,621,937 = 4,880,692`** | **`3.09x` (PASSES `>= 3.00x`)** |

> **Tip (Zero-Smuggling Empirical Proof).** Applying **all 7** harvested motifs generically cuts search branches **more** than the hand-written X-Wing/Locked-Candidates loops (`1,582` vs `1,728` branches = **`13.18x`** reduction) while still clearing the `>= 3.00x` net cell gate (**`3.09x`**) with **zero** domain smuggling and **100% soundness** on empty boards.

#### Smuggling S2 --- Empty-Match Sentinel Coupling Between `where-index-route` and `make_charts.py`
- **Finding:** In `docs/claim_c_phase3/make_charts.py:25-26`, `first_nz` returns `len(xs)` when all pixels are `0`, and `last_nz` returns `-1` when all pixels are `0`. In `v2/synth.lisp:2102-2161`, `where-boundary-valid-p` and `where-index-term` hardcode those exact two conventions (`:first` requires empty-match rows to equal `len` and emits `(try (at w 0) (length xs))`; `:last` requires empty-match rows to equal `-1`). Any task that uses `-1` or `0` as the empty fallback for `:first` (standard `.indexOf` / `.find`) or `(length xs)` / `0` for `:last` is rejected.
- **Remedy:** Partition rows into non-empty vs empty match rows; synthesize or read the leaf/constant fallback expression `F` directly on the empty-match rows (`(try (at w 0) F)` / `(try (at w (- (length w) 1)) F)`), falling back to `(length xs)` / `-1` only when all training rows are non-empty.

#### Smuggling S3 --- Zero-Orbit `rel-sym-orbit` Graphs & External Pre-Alignment in `X9-M3B`
- **Finding:**
  1. In `docs/claim_c_phase4/make_relational_tasks.py:103-120`, family 4 is named `'rel-sym-orbit'` with the comment *"Symmetric orbit invariant: graph has non-trivial automorphism orbit (`find-space-map` individualizes)"*. Yet line 127 (`make_instance`) unconditionally calls `make_asymmetric_digraph_with_degree_ties` for **all** families. Our census across all `24 x 36 = 864` graph pairs in `relational-ports.sexp` measured **`0` individualizations and `0` backtracks on every single pair**---1-WL alone discretized 100% of `X9-M3B`.
  2. In `docs/claim_c_phase4/phase4_suite.lisp:183-196`, `align-instance-b` converts adjacency arrays to `Space`s, runs `find-space-map`, and permutes `b_` vectors *in the benchmark harness* before handing pre-aligned flat arrays to `solve-task`. That tests `find-space-map` as a utility, not in-kernel `X9` synthesis over two unaligned spaces.

#### Smuggling S4 --- Landmark-Gated `allow-oob` Side-Effect & 1D-ARC-Shaped Probe Bars
- **Finding:**
  1. In `v2/synth.lisp:1694`, `allow-oob` in `tabulate-route` is `(and (hash-table-p readings) (plusp (length (gethash :landmarks readings))))`: cold search is forbidden from pulling `(try (at xs c) 0)` out-of-bounds coordinates back, whereas any task suite with $\ge 1$ scalar landmark silently unlocks a new synthesis rule inside `tabulate-route`. Either OOB zero-fill pullback is a lawful general route option (gated by `dependency` / cost) or it is a reflected skeleton, not an undocumented side-effect of `:landmarks`.
  2. In `v2/reflect.lisp:291-297`, `make-padded-probe-seq` constructs synthetic zero-padded 1D-ARC-style bars (`0..pad..c1..c2..0`) for 32-row probe deduplication, rather than following `docs/plan_v2c.md` §7.5 Rule 4 (*"probe inputs come from small programs in the language (`tabulate` over arithmetic and conditionals), plus boundary cases... not hand-crafted distributions over specific task shapes"*).

---

## 3. Elegance, Streamlining & `cccc` Complexity Audit

### 3.1 `cccc` Trajectory Against Plan Budget

`docs/claim_c_reflection_plan.md` §5 budgeted **`+230..+265` `cccc` points** across Phases 1--4 (`2,176` $\to$ `~2,425`). Instead, `v2/` grew by **`+1,147` `cccc` points (`+52.7%`, >4.3$\times$ budget)**, though per-function `max` improved from `74` down to `55`:

| Milestone / File | `cccc` (`mean_sum`) | `max` fn `cccc` | Delta vs `6ba9d40` (`2,176`) | Notes |
| :--- | :---: | :---: | :---: | :--- |
| Pre-Claim-(c) baseline (`6ba9d40`) | `2,176` | `74` | `0` | Stage B complete (`X1`--`X4` + `public`) |
| End of Phase 3 (`6bf59ba` minus Phase 4A) | `3,180` | `55` | `+1,004` | `+620` in `synth.lisp`, `+242` in `reflect.lisp`, `+104` in `law.lisp` |
| **Current `HEAD` (`6bf59ba`, w/ Phase 4A)** | **`3,323`** | **`55`** | **`+1,147`** | **`+98` in `store.lisp` (`1-WL`/map), `+45` in `reorient.lisp` (analogies)** |
| --- `v2/synth.lisp` | `1,375` | `50` | ~41.4% of kernel | 10 routes + custom chart/landmark/skeleton plumbing + ~20 magic caps |
| --- `v2/store.lisp` | `351` | `55` | `+98` in Phase 4A | `wl-refine` + `find-space-map` (`0` callers inside `v2/` so far) |
| --- `v2/reflect.lisp` | `302` | `29` | `+242` in Phase 3 | Two bespoke Lisp AST walkers + duplicate ledger aggregation |
| --- `v2/vocab.lisp` | `212` | `30` | `0` | Unchanged (good discipline holding out multi-step DFA bloat) |
| --- `v2/reorient.lisp` | `181` | `25` | `+45` in Phase 4A | `discover-operator-analogies` (`0` callers inside `v2/` so far) |
| --- `v2/laws.lisp` | `108` | `22` | `0` | Still disconnected from `synth.lisp` and `reflect.lisp` (`claim_c_audit.md` §3.2) |
| --- `v2/law.lisp` | `104` | `22` | `+104` in Phase 2 | Dual-chart discovery + fiber solver |
| --- `v2/task.lisp` | `89` | `38` | `+34` | `adopt-residual-fit` (`*residual-mdl*`) |
| --- `v2/record.lisp` | `62` | `13` | `+32` | Computes dead `sig` column on every problem |

### 3.2 Concrete Dead Code, Duplication & Architectural Bloat (`~200--250` `cccc` Recoverable)

1. **Dead `sig` Column in `v2/record.lisp:100-150` (`~28` `cccc` + `~1M` wasted cells on `X4`):**
   Commit `6bf59ba` deleted `sig` FCA from `reflect-policy` after `docs/claim_c_audit.md` §5 proved global 1-step `sig` cannot distinguish failed routes inside a task. **Nothing in `v2/` reads the `sig` column anymore**, yet `record.lisp` still computes `vocab-signature-bits` on every recorded problem and charges the search ledger for it.
2. **Dead Functions & Struct Fields (`~30` `cccc`):**
   - `refute-problem-by-words` (`v2/synth.lisp:699-725`) --- zero callers anywhere in `v2/`, `gates/`, or `tests/`.
   - `:prior` computation in `reflect-readings` and `reflect-skeletons` (`v2/reflect.lisp:495-500, 683`) and legacy 4-tuple branch in `parse-reading-entry` (`v2/synth.lisp:2462-2470`) --- `synth.lisp` never reads `:prior`.
3. **Orphaned Store Views & Duplicate Hash-Table Loops (`~45` `cccc`):**
   `reflect.lisp` defines clean store-native views (`step-ledger`, `route-calibration`, `construct-table`, `names-used` at `v2/reflect.lisp:47-234`) built on `tally` and `reindex`---and then **`reflect-policy` (`v2/reflect.lisp:720-764`) ignores all of them** and manually loops over raw columns with four fresh hash tables (`pred-ht`, `spent-ht`, `wins-ht`, `tasks-ht`). As a result, `step-ledger`, `route-calibration`, `construct-table`, and `names-used` have **zero callers in `v2/`**.
4. **Two Bespoke Lisp AST Walkers Instead of One ~40-Line `(:term T)` Instance `Space` (`~110` `cccc`):**
   `docs/plan_v2c.md` §5.4 and `docs/claim_c_audit.md` §4 specified unnesting solved ASTs into one `(:term T)` `Space` (`head`, `type`, `parent :row`, `slot`, `depth`, `root`) so readings and skeletons fall out of `group-rows` + `subspace`. Instead, `v2/reflect.lisp:412-689` implements two ad-hoc Lisp tree walkers (`collect-reading-subterms`, `atomic-coord-access-p`, `parse-root-tabulate-skeleton`, `extract-tabulate-skeleton`, `instantiate-tabulate-skeleton`, `skeleton-body-novel-p`), plus `expanded-landmark-classes` (`v2/synth.lisp:2553-2612`), a miniature second synthesis bank inside `chart-route`.
5. **~25 New Hardcoded Magic Caps (`docs/research/search-engine.md` Class C Regression):**
   `docs/plan_v2c.md` §7.4 replaced `v1/`'s 158 magic thresholds with `predict` and evidence pricing. Phases 2--3 quietly reintroduced ~25 fixed numeric cutoffs across `synth.lisp` and `reflect.lisp` (`12000000` in `chart-route`, `6000000` in `skeleton-route`, `15000000` / `250000` / `80000` in `tabulate-route`, `400000` in `law.lisp`, `<= 3d0 sz 10d0`, `< tdepth 5`, top `12`, cap `6`/`24`, etc.). Every route sub-budget should be derived as a fraction of remaining `budget-left` / `effective-route-cost`, not fixed millions of cells that behave completely differently at a `5M` vs `50M` task budget.

---

## 4. Consistency with the Planning & Audit Trail

Cross-referencing `HEAD` against `docs/prompt4.md`, `docs/plan_v2c.md`, `docs/plan_v2c_audit.md`, all 14 rulings in `v2/notes/*.md`, `docs/claim_c_reflection_plan.md`, `docs/claim_c_audit.md`, and `docs/research/cross-space.md`:

| Trail Specification / Ruling | Current Status on `hof` (`6bf59ba`) | Gap / Action Needed |
| :--- | :--- | :--- |
| **`claim_c_audit.md` §6 Step 1 (`at`/`gather`/`cat` determinization + partial support)** | **Done & Exceeded** | `construct-fiber`, `order-fiber`, `supported-determined-problem`, and `scan-route` `:later-positions` `dependency = 1` all landed cleanly (`+15` public sound, `-12` imp). |
| **`claim_c_audit.md` §6 Step 2 (`names-used` $\to$ two-stage operator scope narrowing)** | **SKIPPED** | `names-used` exists in `v2/reflect.lisp:190` with **zero callers**. `docs/claim_c_audit.md` §10 measured a **`105x` Scope Oracle ceiling** when the 51-op library is loaded (vs `3.5x--9.7x` at `*library* = '()`). |
| **`claim_c_audit.md` §6 Step 3 (`(:term T)` space + probe equivalence $\to$ readings & skeletons)** | **Partially Done** | 32-row probe equivalence works and beats gates on `library-61` (`-28.4%` cells, `2.76x` shared-sound) and `C1`--`C3`; `(:term T)` store representation was bypassed in favor of Lisp AST walkers; `1darc` has `30 > 28` imp regression at `6bf59ba`. |
| **`claim_c_audit.md` §6 Step 4 (Prefix/tail-row `fold` determinization; `plan_v2c.md` §7.3 Case 4)** | **SKIPPED** | `docs/claim_c_audit/prefix_rows.py` found prefix/suffix rows in **`85 / 215` DreamCoder (`eclist`)** and **`16 / 250` LF250** tasks. Determinizing `fold`/`scan` across related input rows directly attacks the #1 remaining Amdahl sink (~30% of all public cells). |
| **`plan_v2c.md` §5.9 Consequence 1 & §11.2 `X9` (`(:row S)` map-typed holes in `synth.lisp`)** | **~65% Done (Library-only)** | `v2/gates/x9.lisp` passes Clauses 1--3 (`where`/`gather` selective specs, operator analogies, `wl-refine`/`find-space-map`). **Missing for true `X9`:** `(:row S)` as a synthesizable requirement type in `synth.lisp`, `:row` in `v2/codec.lisp:57-68` (`emit-type`/`read-type`), a map-following VM op/route (`reindex`), and non-bijective pattern/quotient maps. |
| **Owner Rulings: Pause `1D-ARC` RLE & `Omniglot`/`ARC-AGI-1`; Risk 8 (`X8` last)** | **Honored** | `vocab.lisp` remained untouched (`212` `cccc`); `ARC-AGI-1` / `Omniglot` untouched; `1D-ARC` object segmentation paused; `X8` rightly deferred past store reflection. |
| **Gates `X5` (compounding agenda), `X6` (depth-2 function laws), `X7` (replay/memo)** | **Not Yet Built** | Required after Phase 4A (`X9`) to complete `docs/plan_v2c.md` Stages C--D. |

---

## 5. Missing Insights from Cited & Related Literature

Revisiting `docs/research/{lit-discrete,lit-search,lit-geometry,lit-abstraction,cross-space}.md` alongside primary literature surfaced **six high-leverage techniques** missing from the current implementation---two of which we prototyped and verified directly on the Phase 4 benchmarks:

### 5.1 McKay & Piperno (`nauty` / `Traces`, 2014; `lit-discrete.md` §9.1, `cross-space.md` §M3) --- Certified Target-Automorphism Orbital Pruning
- **What was missed:** `find-space-map` (`v2/store.lisp:270-327`) branches over *all* $\lvert C\rvert$ vertices `jb` in the target color class `cb` (`0..|C|-1`) without quotienting `cb` by automorphisms of $B$. On `5xC6` vs `4xC6 + 2xC3` ($V = 30$), 1-WL gives a single color class of size 30; live `find-space-map` tries all $30 \times 24 \times 18 \times 12 = 155,520+$ symmetric rotations (`257,214` total uncapped backtracks), forcing `gates/x9.lisp` and `phase4_suite.lisp` to rely on `:max-backtracks` cutoffs (`:cutoff`) instead of proving `:not-isomorphic`.
- **Why CFI counterexamples do NOT block this:** `docs/research/cross-space.md` §M3 rightly warns against *unverified* 1-WL symmetry assumptions (which fail on CFI graphs). In `nauty`/`Traces`, candidate automorphisms $\pi \in \text{Aut}(B)$ are **explicitly verified** (`(verify-space-map b b pi)` in `store.lisp`), so pruning sibling targets $j' \in \text{Orb}_{\text{Aut}(B_{\text{fixed}})}(j)$ is **100% mathematically exact on all graphs, including CFI graphs**.
- **Prototype Verification:** Adding ~35 lines of certified target-orbit pruning (`target-orbit-reps`, checking self-maps of $B$ certified by `verify-space-map`) to `find-space-map` collapses **both** disconnected and **connected** (universal apex vertex joined to every cycle vertex, so connected-component decomposition cannot cheat) `5xC6` vs `4xC6 + 2xC3`:

| Adversarial Non-Isomorphic Pair (`1-WL` Indistinguishable) | Live `find-space-map` (`cap=2048`) | **With Certified McKay Target-Orbit Pruning (~35 LOC)** | Backtrack Reduction |
| :--- | :--- | :--- | :---: |
| Disconnected `5xC6` vs `4xC6 + 2xC3` ($V=30$) | `:cutoff` at `2,049` backtracks (`1,845,900` cells, `64 ms`; uncapped `257,214`) | **Exact `:not-isomorphic` in `13` backtracks** (`645,390` cells, `20.0 ms`) | **`19,785x`** (uncapped) |
| **Connected `Apex + 5xC6` vs `Apex + 4xC6 + 2xC3` ($V=31$)** | `:cutoff` at `2,049` backtracks (`2,927,736` cells, `84 ms`; uncapped `257,214`) | **Exact `:not-isomorphic` in `13` backtracks** (`1,026,357` cells, `28.0 ms`) | **`19,785x`** (uncapped) |

### 5.2 Minton (`PRODIGY`, 1988) & Tambe et al.\ (`Soar`, 1990) --- The Utility Problem & Online Eviction (`lit-search.md` §5.6, `plan_v2c.md` Risk 5)
- **What was missed:** Every installed reading, landmark, and skeleton imposes a per-problem probing/matching tax across *all* subsequent tasks (`lf250` lost `c243`, and `1darc-lfo` lost `1d-scale-dp-10` under budget displacement). `v2/` currently has **no utility ledger and no eviction**: top-12 readings and top-12 skeletons stay active even when their cumulative match cost exceeds their cumulative search savings. Tracking `Utility(r) = CellsSaved(r) - CellsSpent(r)` across tasks and deactivating entries with negative rolling utility directly addresses Minton's utility problem.

### 5.3 Bowers et al.\ (`Stitch`, POPL 2023; `lit-discrete.md` §6.5) --- Non-Overlapping Corpus-MDL Utility
- **What was missed:** `reflect-readings` (`v2/reflect.lisp:486-504`) ranks subterms by `support * (size - 1.5)` without masking covered AST nodes. Consequently, nested subterms of the same expression (e.g., `(- v0 1)`, `(at $0 (- v0 1))`, and `(try (at $0 (- v0 1)) 0)`) all compete for and consume the top-12 cap simultaneously. Greedy corpus-MDL selection (`DeltaBits = non_overlapping_sites * (body_bits - call_bits) - def_bits`, masking matched nodes after each pick) eliminates nested redundancy and replaces the magic `top-12` cutoff with a principled `DeltaBits > 0` stopping rule.

### 5.4 Padhi et al.\ (`LoopInvGen`, PLDI 2016) & Barke et al.\ (`Probe`, OOPSLA 2020; `lit-search.md` §§3.1, 5.2, 6.2) --- Staged Expressiveness & Partial-Fit Reweighting
- **What was missed:**
  1. `LoopInvGen` shows grammar restriction beats full-grammar search by orders of magnitude *provided* restricted stages interleave with full-grammar fallback (`docs/claim_c_audit.md` §6 Step 2: run bank pass 1 with the reflected top-$K$ operators from `names-used` up to a modest size/cell slice, then widen cleanly to the full operator scope).
  2. `Probe` reweights grammar productions *within* a single task using partial I/O row satisfaction. `synth.lisp` *already* computes per-row match bitmasks (`by-mask` in `find-split`, `v2/synth.lisp:1185-1205`). Boosting operators that appear in high-coverage partial-fit classes costs almost zero extra cells and helps even on cold (`pass-0`) tasks.

### 5.5 Hong & Aiken (PLDI 2024 Paramorphisms) & Alur et al.\ (`EUSolver`, TACAS 2017; `lit-search.md` §5.3)
- **Paramorphic Cross-Row `fold` Determinization:** When training rows contain both `xs` and `cons(h, xs)` (or `snoc(xs, last)`), the unknown accumulator state on the longer row is *observed* as the output of the shorter row (`docs/claim_c_audit.md` §6 Step 4; `85/215` DreamCoder tasks), turning blind `:target nil` `fold` enumeration into a direct value-targeted `?step` problem `(prev_out, new_elem) -> curr_out`.
- **Multi-Branch Decision-Tree Cover:** `find-split` (`v2/synth.lisp:1180-1247`) only checks single predicates `g` covering `want` and `~g` covering the complement (`2`-way split). Extending `find-split` to 3-way greedy cover (`if g1 b1 (if g2 b2 b3)`) unlocks 3-regime tasks (signum, clamp, border/interior/exterior) without exploding general conditional search.

### 5.6 Ullmann (1976) / Cordella (`VF2`, 2004) / McCreesh (`Glasgow`, 2020) --- Forward-Checking Subgraph Monomorphism in `store.lisp`
- Extending `find-space-map` with `:mode` (`:bijection` | `:pattern` | `:homomorphism`) using 1-WL color/degree-filtering (`deg_pattern(u) <= deg_host(v)`) unifies `X9` relational embedding and `X9-AMO` learned motif matching inside one ~60-line kernel routine in `v2/store.lisp`, eliminating bespoke matcher code in benchmark harnesses.

---

## 6. Revised Directives for Finishing Phase 4 & Kernel Reflection Integration

> **Important (Execution Sequence).** Execute **`D1`--`D3` before adding any new Phase 4B (`X8`) code**. Fixing the three soundness leaks and reclaiming ~220 `cccc` points gives `v2/` a streamlined foundation (`~3,100` `cccc`) on which true in-kernel `X9` (`D4`) and Audit Steps 2 & 4 (`D5`) can land cleanly.

### Directive D1 --- Fix Soundness Bugs M1--M3 & `canonical-cell<` Immediately (Pre-Merge Blocker)
1. **Restore small-row conditional strictness in `offer` (`v2/synth.lisp:813-817`):** Remove `(not (problem-projected p))` and check `(< (if (problem-projected p) (problem-n p) (problem-root-n p)) 16)` so 3-row projected chart subproblems and exploded `tabulate` `?e` subproblems cannot emit unvalidated conditionals. **Gate:** Re-run `1darc-wf-p3` and `1darc-lfo-p3` alongside `sygus`, `eclist`, `lf250` and verify `1darc` impostors return to **`<= 28`** (from `30`).
2. **Protect exact 0-error solutions from `*residual-mdl*` overwrite (`v2/task.lisp:170-186`):** Change `*residual-mdl*` default semantics so `adopt-residual-fit` **never overwrites a verified 0-error `program` that fits all training rows** unless noisy-channel mode (`:noisy t`) is explicitly requested by the caller; when `program` is `nil`, require any adopted residual fit to clearly mark `:status :partial-mdl` (or `:notes`) rather than masquerading as an exact noiseless fit.
3. **Restore Smallest-First confirmation in `solve-dual-fiber` (`v2/law.lisp:196-209`):** Remove `:size (as-cost 1)` and `(*confirm-ratio* 0)`; pass honest `(as-cost (term-size primal))` (or `component-fit-size`) and primal baseline evidence so a 9-node dual reconstruction cannot short-circuit confirmation of a 3-node `(csum (inc_all xs))` truth.
4. **Fix `canonical-cell<` strict weak ordering (`v2/store.lisp:133-155`):** Separate `symbol` and `string` tags and compare symbols by `(package-name, symbol-name)`.

### Directive D2 --- Purge Harness Smuggling & Benchmark Coupling (S1--S4)
1. **Make `X9-AMO` 100% domain-blind (`docs/claim_c_phase4/phase4_suite.lisp:319-562`):** Delete `classify-discovered-motif` (`:x-wing`, `:locked-candidates`, `:swordfish`) and the hand-written Sudoku loops; replace `:box/:line` role tags with `AMO-clause` (`2`) vs `closed-ALO-clause` (`3`, `active_degree == slice_degree`) and apply **all** discovered motifs through a single generic subgraph matcher (proven at `100/100` sound, `13.18x` branch cut, `3.09x >= 3.00x` net speedup). Also evaluate on unsculpted / random minimal `AMO+ALO(9)` boards alongside the sculpted set.
2. **Generalize `where-index-route` empty-match fallbacks (`v2/synth.lisp:2102-2161`):** Synthesize/read the empty-match fallback expression from the empty-`where` rows rather than hardcoding `(length xs)` / `-1`.
3. **Decouple `allow-oob` (`v2/synth.lisp:1694`) & program-generate probes (`v2/reflect.lisp:291-297`):** Replace `(plusp (length (gethash :landmarks readings)))` gating of `allow-oob` with an explicit costed route rule or reflected skeleton, and generate probe sequences from small language terms per `docs/plan_v2c.md` §7.5 Rule 4.
4. **Fix `rel-sym-orbit` in `docs/claim_c_phase4/make_relational_tasks.py:103-130`:** Generate graphs with genuine non-trivial automorphism orbits (`indiv >= 1` verified by test) so `X9-M3B` exercises orbit individualization.

### Directive D3 --- Streamline `v2/` Below `~3,100` `cccc` & Unify Around `(:term T)`
1. **Delete dead code (`~-60` `cccc`):** Remove unused `sig` / `vocab-signature-bits` from `v2/record.lisp:100-150` (saving `~1M` cells on `X4`), `refute-problem-by-words` from `v2/synth.lisp:699-725`, and unused `:prior` fields.
2. **Unify `reflect-policy` on `step-ledger` / `tally` (`~-40` `cccc`):** Delete the duplicate 4-hash-table loop in `v2/reflect.lisp:720-764`, read step-exclusive `own` from `step-ledger`, and fix `(* calib yield-m)` (`spent^2`) to a single smoothed `own / (wins + alpha)` ratio relative to base `route-cost` (preventing multi-pass `predicted` drift).
3. **Replace bespoke Lisp AST walkers with `(:term T)` + Stitch non-overlapping MDL (`~-100` `cccc`):** Implement the ~40-line `unnest-terms` `(:term T)` `Space` (`docs/plan_v2c.md` §5.4, `docs/claim_c_audit.md` §4) so both `reflect-readings` and `reflect-skeletons` become store queries ranked by non-overlapping corpus-MDL (`DeltaBits > 0`), and replace fixed cell caps (`12000000`, `6000000`, `15000000`) with budget-proportional shares.

### Directive D4 --- Complete True In-Kernel `X9` (Map-Typed Holes, McKay Orbits & Pattern Maps)
1. **Land certified McKay target-automorphism orbital pruning in `find-space-map` (`v2/store.lisp:270-327`):** Integrate the ~35-line `verify-space-map`-certified target-orbit pruner so `5xC6` vs `4xC6+2xC3` (both disconnected and connected) returns exact **`:not-isomorphic` in `13` backtracks (`< 30 ms`)** instead of hitting `:cutoff`.
2. **Extend `find-space-map` to rooted subgraph monomorphisms (`:mode :pattern`) in `v2/store.lisp`:** Unify bijective space alignment and learned motif matching in one store-native routine.
3. **Wire `(:row S)` map-typed requirements into `synth.lisp` & `codec.lisp` (`docs/plan_v2c.md` §5.9 Consequence 1 & §11.2 `X9`):** Add `:row` to `emit-type`/`read-type` (`v2/codec.lisp:57-68`), add a map-following read construct/route (`reindex` / `aligned-route` upgrade calling `find-space-map` when two spaces share signature structure), and require `X9-M3B` (`24/24` sound) and `v2/gates/x9.lisp` to solve multi-space tasks **inside `solve-task`** with zero external `align-instance-b` pre-alignment.

### Directive D5 --- Close the Two Skipped `claim_c_audit.md` §6 Levers (Steps 2 & 4)
1. **Step 2 --- Interleaved Two-Stage Operator Scope Narrowing:** Connect `names-used` (`v2/reflect.lisp:190-234`) to a `LoopInvGen`-style two-stage bank schedule (Stage 1: reflected top-$K$ operators for a small size/budget slice; Stage 2: 100% full-scope fallback so zero tasks can ever become unreachable), gated on `X4` and `Suite C1` (50-op library).
2. **Step 4 --- Prefix/Suffix-Row `fold` Determinization (`docs/plan_v2c.md` §7.3 Case 4):** Before falling into blind `:target nil` enumeration in `fold-route`, check for input-extension pairs `(xs, cons(h, xs))` / `(xs, snoc(xs, e))` across task rows (`85/215` DreamCoder, `16/250` LF250) and pose the value-targeted `?step` subproblem on determined transition pairs.

### Directive D6 --- Wire Operator Analogies & Minton Utility Accounting into `X5` / `X6`
1. **Connect `discover-operator-analogies` (`v2/reorient.lisp:498-553`) to synthesis:** Feed discovered homomorphisms $h(f(x,y)) = g(h(x), h(y))$ into `law.lisp` / `chart-route` as synthesized transport rules rather than leaving `discover-operator-analogies` as a test-only island.
2. **Add Minton `Savings - MatchCost` eviction:** Track cells spent vs cells saved per installed reading, landmark, and skeleton in `kernel-readings`, deactivating net-negative entries between passes to prevent utility-problem regressions as the library and reflection store compound (**Gate `X5`**) and as depth-2 function-space laws (`map` fusion, `:map` re-emergence: **Gate `X6`**) and cross-job problem memoization (**Gate `X7`**) come online.

### Directive D7 --- Hold `X8` (Exploratory Self-Description) & 1D-ARC Segmentation Behind `D1`--`D6`
- Keep `docs/plan_v2c.md` Risk 8 and the Dec 9 owner rulings strictly enforced: do **not** add `(:term T)` VM self-evaluation primitives (`X8`) or multi-step `vocab.lisp` DFAs, and keep `1D-ARC` object segmentation, `ARC-AGI-1`, and `Omniglot` paused/untouched until `D1`--`D5` pass all non-regression and K-fold public gates (`1darc <= 28` imp, `X4 <= -7%` cells, `X9` in-kernel `24/24`).

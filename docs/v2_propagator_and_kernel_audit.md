---
header-includes:
  - \usepackage{amsmath}
  - \usepackage{amssymb}
  - \usepackage{tikz}
  - \usetikzlibrary{arrows.meta,positioning,fit,backgrounds}
---

# Lisploop `v2` Kernel Audit: Propagator Wiring, Seams, and Errors of Generality

*27 December 2026. Audited and experimentally verified against commit `8157935` on branch `experiments` (`22` runtime `.lisp` files, `169` contract tests / `43,328` checks passing via `make -C v2 test`, `92,385` AST nodes and `eff_max = 2,907` via [`measure_complexity.lisp`](../measure_complexity.lisp)), accounting for the recent propagator/FP fixes (`ff9ae5e`) and the 3-tier `JIT-PID` + composable rank-$d$ lens refactor (`8157935`), and cross-referencing [`v2_kernel_assessment_and_experiments.md`](v2_kernel_assessment_and_experiments.md), [`arc_agi_2_deep_8pass_report.md`](arc_agi_2_deep_8pass_report.md), [`information_routing_and_experimentation.md`](information_routing_and_experimentation.md), and [`arc-agi-2-deep-propagator.txt`](../v2/gates/results/arc-agi-2-deep-propagator.txt).*

---

## 1. Executive Scorecard, Complexity Trajectory, and Recent Commit Delta (`ff9ae5e` + `8157935`)

All `v2` contract tests pass (`make -C v2 test`: **169 tests, 43,328 checks, 0 failures**), and the five-message ontology in [`propagator.lisp`](../v2/propagator.lisp) (`L14--23`: `:question`, `:noun`, `:observable`, `:frame`, `:conflict`) is conceptually clean. Moreover, commits `ff9ae5e` and `8157935` (`22` files, `+1,624 / -383` lines) resolved a substantial tier of VM speed, rank-$d$ lens composability, HM sort inference, and codec issues (cataloged in \S 1.1 below).

However, static auditing across all 22 kernel files paired with five live SBCL diagnostic harnesses (`E1`--`E4`, re-executed directly on `8157935`) and [`measure_complexity.lisp`](../measure_complexity.lisp) shows that **[`propagator.lisp`](../v2/propagator.lisp) and [`lenses.lisp`](../v2/lenses.lisp) remain bolted onto [`synth.lisp`](../v2/synth.lisp) as additive overlays rather than replacing bespoke search, residual, law, and reflection pathways**:

> **Important (Complexity Trajectory Since Dec 22 [`v2_kernel_assessment_and_experiments.md`](v2_kernel_assessment_and_experiments.md)).**
>
> - **Whole-kernel AST nodes:** `69,686` (Dec 22) $\to$ `88,347` (`ff9ae5e`) $\to$ **`92,385` (`8157935`, `+32.6%`)** across `22` files (`1,588` functions, `738` single-caller folded `[46.5%]`, `cyclomatic_sum = 9,815`, `decision_points = 8,227`, `mutations = 1,400`).
> - **Effective cognitive complexity sum:** `11,021` $\to$ `15,568` $\to$ **`16,084` (`+45.9%`)** (`eff_cog_p90 = 27`, `raw_cog_max = 118`).
> - **Single-function effective cognitive maximum (`eff_max`):** `1,280` $\to$ `2,872` $\to$ **`2,907` (`+127.1%`)** in `step-problem` ([`synth.lisp`](../v2/synth.lisp) `L6256`, `86` folded single-caller helpers, `8,626` AST nodes), followed by `reflect-record` ([`reflect.lisp`](../v2/reflect.lisp) `L1779`, `EffCog = 1,226`), `bb-ask-why-stalled!` ([`propagator.lisp`](../v2/propagator.lisp) `L888`, `560`), `pull-hof-node` ([`synth.lisp`](../v2/synth.lisp) `L5160`, `515`), `hof-library-route` ([`synth.lisp`](../v2/synth.lisp) `L5456`, `336`), `after-leaf-level` ([`synth.lisp`](../v2/synth.lisp) `L2530`, `334`), `scope-sym-catalog` ([`reorient.lisp`](../v2/reorient.lisp) `L983`, `291`), `solve-task` ([`task.lisp`](../v2/task.lisp) `L783`, `268`), `bb-publish-problem-scale-nouns!` ([`synth.lisp`](../v2/synth.lisp) `L1186`, `268`), and `make-lexical-fiber-subproblem` ([`lenses.lisp`](../v2/lenses.lisp) `L1261`, `231`; standalone `lenses.lisp` has `9,430` AST nodes and `eff_max = 930`).

### 1.1 Seams Resolved or Narrowed by Commits `ff9ae5e` and `8157935`

1. **Tier-0 / Tier-1 / Tier-2 Closed-Loop `JIT-PID`, Mid-Row Lambda OSR, and Cross-`fresh-kernel` Native Cache Sharing (Resolved --- [`eval.lisp`](../v2/eval.lisp) `L18--615`, [`kernel.lisp`](../v2/kernel.lisp) `L38--205`):**
   - `fresh-kernel` now copies alpha-canonical de-Bruijn (`:db` / `:lam-db`) compiled native closures into child kernels via `copy-shareable-compiled-terms`, eliminating redundant `compile` thrash across worker resets.
   - `ensure-adaptive-term-fn` lowers terms in microseconds to flat-vector de-Bruijn closures (`compile-fast-term-fn`), promotes hot inner lambdas mid-row (`make-osr-ev-fnval`, `build-fast-lam-node`), and regulates SBCL `compile` thresholds via `update-jit-pid!` with cell-exact metering parity.
2. **Rank-$d$ ($d \ge 1$) Container Generalization and Non-Root Composable Lenses (Resolved with minor residual caps --- [`lenses.lisp`](../v2/lenses.lisp) `L305--312`, `L529--567`, `L1798--1837`):**
   - `container-rank-and-elem` and `pure-indexed-points-expr` now support arbitrary rank $d \ge 1$ (e.g., 3D `(:seq (:seq (:seq :int)))` component lenses).
   - `object-space-eligible-p` removed the root-only `(null (problem-parent p))` gate and added `candidate-lens-leaves` to extract `(at outer idx)` projections under outer `tabulate` explosions (`E2d` on `8157935`: `Rank-3 root eligible = T`, `Exploded Rank-2 child eligible = T`). *Residual caps:* `(<= 2 (problem-n p) 16)` still blocks exploded Rank-2 children with $> 16$ total slices (`E2d`: `N = 20 -> NIL`), and exploded Rank-1 row lenses remain blocked (`(or (null (problem-parent p)) (null (problem-home p)) (>= rank 2))`).
3. **Pure-FP CBV-LET CSE Hoisting, Alpha-Weighted `term-dag-size`, and Overflow-Free Modal Vacuum (Resolved --- [`lenses.lisp`](../v2/lenses.lisp) `L159--301`, `L515--592`; [`terms.lisp`](../v2/terms.lisp) `L162--225`):**
   - `hoist-shared-fiber-subterms` and `beta-reduce-trivial-lets` hoist fault-free shared sub-DAGs (`E3a` DAG size dropped `92 -> 89` and `100 -> 93`), `term-dag-size` / `term-path-size` deduplicate alpha-equivalent lambdas weighted by `term-node-weight`, `pure-modal-bg-expr` replaced `-4096 * len + val` with an overflow-free 2-key lexicographic `fold`, and `pure-max-axis-len-tm` replaced `pure-grid-mean-width-tm`. (*Residual seam:* `base-term-size` in [`task.lisp`](../v2/task.lisp) `L485--498` still walks CBV-LETs as unmemoized trees: `177--188` vs.\ `89--93` DAG nodes.)
4. **First-Class Closure & `(:fiber / :row)` Codec, Callable `fnval` Store Serialization, `name-hash`, and 5-Sort HM Semilattice (Resolved --- [`codec.lisp`](../v2/codec.lisp) `L88--287`, [`library.lisp`](../v2/library.lisp) `L71--184`, `L288--313`, [`values.lisp`](../v2/values.lisp) `L40--98`):**
   - Lexical closures (`closure->closed-lam-term`), `(:fiber ?a)`, and `(:row S)` now encode/decode cleanly; `restore-named-fnval` restores callable `fnval`s across store serialization; `name-hash` hashes `term-id` instead of colliding in bucket `17`; and HM principal inference distinguishes `:any`, `:eq`, `:ord` (`?o`), `:ring` (`?n`), and `:field` (`?f`).
5. **Reentrant Special-Var Isolation, Cardinal Port Tagging, Widened Erlangen Inference, and `:L3` Fiber Consumer (Partially Addressed --- [`propagator.lisp`](../v2/propagator.lisp) `L74--92`, [`synth.lisp`](../v2/synth.lisp) `L875--915`, `L1215--1242`, [`laws.lisp`](../v2/laws.lisp) `L950--972`, [`lenses.lisp`](../v2/lenses.lisp) `L85`, `L1172--1181`, `L1299`):**
   - Forward `defvar` proclamations in `propagator.lisp` fixed compiled-FASL special bindings in `call-with-reentrant-frame`; `fresh-hora-zvar` eliminated `%ZH` collisions; `mark-problem-cardinal-hole` isolated `:shift` `?fib` and `scatter-idx` `?j` banks from `:cat` palette leakage; `infer-cold-task-erlangen-sort` widened to `<= 20` tokens and values `> 15`; and `candidate-fiber-feature-pool` now *consumes* in-scope `:L3` unary library operators over fibers. (*Remaining open halves:* `:paint` `wanted` seeds still bypass `:cat` [`E2c`], Pass-0 `< 3`-solved cohorts still shut off Erlangen sorts on Pass 1+ [`E4a`], and `reflect.lisp` still *produces* `0` fiber operators from solved lens tasks [`E3a`].)

### 1.2 Summary of Open Kernel Seams Verified on `8157935`

| Subsystem | Status on `8157935` | Headline Empirical Seam (`E1`--`E4` on `8157935`) |
| :--- | :---: | :--- |
| **Propagator Bus** ([`propagator.lisp`](../v2/propagator.lisp)) | **Pull-Once / Drops Live Nouns** | Mid-search `:NOUN`s with `bits <= bank-done` remain stranded in `bank-late-leaves` (`lookup = nil`, `E1b`); `:why-obs` fires in **0%** of production regimes and `bb-active-vbundle` returns `nil` even when forced (`E1d`); `solve-task` clobbers `bb-parent` to `nil` inside `:SELF` (`E1a`); `:MESSAGES` is write-only (`0` persisted to `RECORD`, `E1e`). |
| **Residual Stream** ([`synth.lisp`](../v2/synth.lisp), [`reflect.lisp`](../v2/reflect.lisp)) | **3 Split Engines** | `hora-liftable-problem-p` returns **`nil` on 100% of `lenses.lisp` fiber subproblems and `projected-problem` charts** (`E3b`); offline X5 Hora runs with `*blackboard* = nil` and `bb-ask-self` lacks `:use-object-spaces` (`0--1` upgrades across 1,000 ARC-AGI-2 tasks). |
| **1-WL / GI & AU** ([`store.lisp`](../v2/store.lisp), [`lenses.lisp`](../v2/lenses.lisp), [`reflect.lisp`](../v2/reflect.lisp)) | **Disconnected** | `:injective`/`:homomorphism` bypass `wl-refine` (`E4b`); `determinize-keep-lens` runs a tautological empty-relation subset check; stationary pixel gates reject translated objects that 1-WL `:include-pos nil` matches in 1 call (`E4b`); mid-search $K_3$ conflict triangles leave `closed-p = nil` (`E4b`); AU is tree-only syntactic Plotkin. |
| **Experimentation** ([`ops.lisp`](../v2/ops.lisp), [`store.lisp`](../v2/store.lisp), [`lenses.lisp`](../v2/lenses.lisp)) | **Half-Wired** | `(defop experiment ...)` has `0` synthesis callers; `eval-fiber-env-col` passes adaptive closures that erase `pmsg-term` to `nil` and log `:oracle` in `:TRIALS` (`E4d`); `:fold`/`:scan` uses static Cartesian guesses instead of interventional probing. |
| **Alignment & Symmetry-Law** ([`law.lisp`](../v2/law.lisp), [`laws.lisp`](../v2/laws.lisp), [`task.lisp`](../v2/task.lisp)) | **Bypassed** | `law-route` is `dead = t` before step 1 on all sequence/grid tasks and publishes **`0` `:NOUN`s / `0` `:OBSERVABLE`s** from `421` matched equations (`E4c`); Pass-0 consolidation on `< 3`-solved cohorts shuts off Erlangen sorts to `nil` on Pass 1+ (`E4a`). |
| **Multi-Level Cache & Closures** ([`reflect.lisp`](../v2/reflect.lisp), [`library.lisp`](../v2/library.lisp), [`task.lisp`](../v2/task.lisp)) | **Unratified Wakeup** | Pass-5 store has **`52.8%` `guard=false` `:L3` (`19/36`, `util=0`) + `42` unpruned `:L2` = `61` sleeping ops**; `LIB-PID` mass-wakeup blows up 2D pixel banks **`4.92x` in classes / `7.39x` in cells at size 4** (`E3d`) with **0 Minton debit**; `3/15` HOFs are exact eta-duplicates (`E3c`); **`0/4` solved `?fib` lens children reach `on-answer-path`** (`E3a`). |
| **Topology & Scatter-Gather** ([`lenses.lisp`](../v2/lenses.lisp), [`ops.lisp`](../v2/ops.lisp)) | **Area-Capped & Blind on `dep < 1`** | `144` / `256` cell cutoffs kill `13x13` cavity fills and `17x17` variable-bg crops (`E2a`), explaining `0/120` on `Eval-120` (median area `316`); `(quotient)` still bills $O(N^2)$ metered VM cells (`399k` at `400` pts, `E2d`); 2D shape collisions with `dependency = 0` burn **100% of budget (`1,067` classes)** (`E2b.2`); `:paint` seeds bypass `:cat` (`E2c`); `defop scatter` is 1D-only. |

\begin{figure}[ht]
\centering
\resizebox{\textwidth}{!}{%
\begin{tikzpicture}[
  >=Latex,
  box/.style={draw, rounded corners=2pt, fill=white, align=center, font=\footnotesize, inner sep=6pt, minimum height=1.15cm},
  lbl/.style={fill=white, inner sep=1.5pt, font=\scriptsize, align=center},
  seam/.style={->, thick, dashed, draw=red!70!black}
]
  \node[box, fill=gray!10, text width=5.2cm] (bb) {\textbf{Propagator Blackboard (\texttt{*blackboard*})}\\\texttt{:question :noun :observable :frame :conflict}};
  \node[box, text width=4.4cm, above left=2.0cm and 2.6cm of bb] (law) {\textbf{\texttt{law-route}} (\texttt{law.lisp:95,183})\\Conserved equations $w(Y)=f(X)$};
  \node[box, text width=4.4cm, above right=2.0cm and 2.6cm of bb] (self) {\textbf{Reentrant \texttt{:SELF}} (\texttt{task.lisp:785})\\\texttt{bb-ask-self} $\to$ \texttt{solve-task}};
  \node[box, text width=4.4cm, left=3.9cm of bb] (bank) {\textbf{Forward Shared Bank}\\\texttt{enter-late-leaves} (\texttt{store.lisp:603})};
  \node[box, text width=4.4cm, right=3.9cm of bb] (wake) {\textbf{Wake \texttt{vbundle}} (\texttt{wake.lisp:1372})\\\texttt{bb-active-vbundle}};
  \node[box, text width=4.5cm, below left=2.2cm and 2.5cm of bb] (lens) {\textbf{Topology / Lenses} (\texttt{lenses.lisp})\\Rank-$d$ \texttt{quotient} $\to$ \texttt{?fib} $\to$ \texttt{scatter}};
  \node[box, text width=4.5cm, below=2.2cm of bb] (hora) {\textbf{Hora Residual Stream}\\\texttt{hora-liftable-problem-p}};
  \node[box, text width=4.5cm, below right=2.2cm and 2.5cm of bb] (refl) {\textbf{Offline Reflection} (\texttt{reflect.lisp})\\\texttt{on-answer-path}, \texttt{L2/L3} Minton};

  \draw[seam] (law.south east) -- node[lbl, pos=0.5] {Seam A1: \texttt{dead=T} on \texttt{:seq};\\0 nouns/obs published} (bb.north west);
  \draw[seam] (bb.north east) -- node[lbl, pos=0.5] {Seam P3: overwrites\\\texttt{*blackboard*} (\texttt{:parent nil})} (self.south west);
  \draw[seam] (bb.west) -- node[lbl, above=2pt] {Seam P1: \texttt{bits <= done}\\stranded in \texttt{late-leaves}} (bank.east);
  \draw[seam] (bb.east) -- node[lbl, above=2pt] {Seam P2: \texttt{:why-obs} off;\\\texttt{:target} $\to$ \texttt{vbundle nil}} (wake.west);
  \draw[seam] (lens.north west) -- node[lbl, left=2pt] {Seam T2: poses\\\texttt{dep < 1} subs} (bank.south);
  \draw[seam] (lens.east) -- node[lbl, above=2pt] {Seam R1: \texttt{?fib != ?h}\\liftable = \texttt{NIL}} (hora.west);
  \draw[seam] (bb.south east) -- node[lbl, pos=0.5] {Seam P5: 0 \texttt{:MESSAGES}\\persisted to \texttt{RECORD}} (refl.north west);
  \draw[seam] (lens.south) to[out=-14,in=-166] node[lbl, below=3pt] {Seam C3: expanded macro AST $\to$ \texttt{0/4 ?fib} on \texttt{on-answer-path} (0 fiber ops mined)} (refl.south);
\end{tikzpicture}%
}
\caption{Live cross-subsystem seams verified on commit \texttt{8157935} across the propagator blackboard, forward banks, \texttt{law-route}, \texttt{wake}, \texttt{lenses.lisp}, Hora residuals, and \texttt{reflect.lisp}.}
\end{figure}

---

## 2. Propagator & Universal-Message System ([`propagator.lisp`](../v2/propagator.lisp))

### Seam P1 --- Pull-Once Initialization vs.\ Live Push, and Stranded `bank-late-leaves` (`E1b`)

- **Code Mechanism:** `bb-pull-nouns-into-bank` ([`propagator.lisp`](../v2/propagator.lisp) `L262--326`) runs once during `seed-shared-bank-leaves` ([`synth.lisp`](../v2/synth.lisp) `L1250--1270`). When a sibling subproblem later solves and calls `finalize` ([`synth.lisp`](../v2/synth.lisp) `L1813--1822`) $\to$ `bb-publish-solved-nouns!`, **already-created banks on `root` and open siblings are never notified**.
- Worse, when `bb-stage-live-observables-and-nouns!` ([`propagator.lisp`](../v2/propagator.lisp) `L871--886`) stages mid-search `:NOUN`s into live banks, `bb-pull-nouns-into-bank` and `bb-stage-const-noun` push `(list (pmsg-bits m) tm col ...)` onto `(bank-late-leaves bank)` or call `add-constant` ([`store.lisp`](../v2/store.lisp) `L593--601`):
  1. In [`store.lisp`](../v2/store.lisp) `L603--613`, `enter-late-leaves` only enters late leaves matching the **exact future `size`** returned by `least-cost-above` (`> cost (bank-done bank)`). Because stall diagnostics fire at `35%--50%` of budget when `bank-done` is already `4.0--8.0` while abduced predictors and constants have `bits = 2.0--3.0`, **`bits <= bank-done` is never visited again**. (Notably, commit `8157935` patched this *locally* inside `make-lexical-fiber-subproblem` at [`lenses.lisp`](../v2/lenses.lisp) `L1322` via `(max (+ (bank-done bank) 0.25d0) ...)`, confirming the exact failure mode, while leaving `propagator.lisp` unpatched.)
  2. Pulling a size-1 `:l1-const` into an already-enumerating bank calls `add-constant` $\to$ `add-leaf` ([`store.lisp`](../v2/store.lisp) `L583--591`), failing `(assert (eq :unset (bank-operators bank)))`.
- **Empirical Verification (`E1b` on `8157935`):** Enumerating a bank to `bank-done = 4.0d0`, staging `:l1-term (+ (length x0) 100)` (`bits = 3.0d0`) via `bb-stage-live-observables-and-nouns!`, and continuing enumeration to `bank-done = 6.0d0` left `in-late-leaves = T` and **`(lookup bank col :int) = NIL` permanently**. Likewise, staging `:l1-const 7` (`bits = 2.0d0`) at `bank-done = 3.0d0 -> 5.0d0` left `(lookup cbank #(7 7 7 7) :int) = NIL`, while `bb-bank-has-const-p` returned `T` (masking the stranded late-leaf).

### Seam P2 --- Dynamic `:OBSERVABLE` Stall Abduction Is Unreachable in 100% of Production Regimes (`E1d`)

- **Code Mechanism:**
  1. `*use-self-observables*` ([`propagator.lisp`](../v2/propagator.lisp) `L27--28`) defaults to `nil` and is never bound to `t` anywhere in `v2/`.
  2. `:why-obs` in `bb-ask-why-stalled!` ([`propagator.lisp`](../v2/propagator.lisp) `L902--917`) and `advance-anytime-pid` ([`task.lisp`](../v2/task.lisp) `L136`, `L213`) requires `(and *use-wake* (null *vocabulary*))`. In cold defaults and **all 8 passes (Pass 0--7) of [`arc-agi-2-deep.lisp`](../v2/gates/arc-agi-2-deep.lisp) (`L326`)**, `*use-wake*` is `nil`. In warm `x7`/`multipass`, `*use-wake*` is `t` only when `*vocabulary*` is non-`nil`.
  3. Even if `*use-wake* = t, *vocabulary* = nil, *library* = '()` is forced manually, `bb-abduce-target-observable!` ([`propagator.lisp`](../v2/propagator.lisp) `L677--678`) sets `:target obs-col` (non-`nil`), hitting `(when (and (null *library*) (not std-on) (problem-target p) (every #'pmsg-target obs-msgs)) (return-from bb-active-vbundle nil))` in `bb-active-vbundle` ([`wake.lisp`](../v2/wake.lisp) `L1372--1376`), **refusing to compile any wake `vbundle`** (whereas [`tests/propagator.lisp`](../v2/tests/propagator.lisp) `L86` only tested `:target nil` before `ensure-bank`).
- **Empirical Verification (`E1d` on `8157935`):**

| Regime | `bb-ask-why-stalled!` | `word-obs` Published | `kw-bank-state` Attached | `bb-active-vbundle` |
| :--- | :---: | :---: | :---: | :---: |
| `:default-cold` | `nil` | `0` | `nil` | `nil` |
| `:arc2-deep-warm` (Passes 1--7) | `nil` | `0` | `nil` | `nil` |
| `:multipass-x7-warm` | `nil` | `0` | `nil` | `nil` |
| `:manual-wake-cold` (`*use-wake* = t, *vocabulary* = nil`) | `:observable` | `1` | **`nil`** | **`nil`** |

### Seam P3 --- `solve-task` Clobbers `bb-parent` Inside Reentrant `:SELF` (`E1a`)

- **Code Mechanism:** `call-with-reentrant-frame` ([`propagator.lisp`](../v2/propagator.lisp) `L569`) binds `(*blackboard* (make-blackboard :parent outer-bb :depth depth))`, and `ff9ae5e` added `(defvar ...)` proclamations so compiled FASLs respect dynamic bindings. However, `bb-ask-self` immediately invokes `solve-task` ([`task.lisp`](../v2/task.lisp) `L783--790`), which unconditionally rebinds `(*blackboard* (make-blackboard :depth (if *blackboard* (bb-depth *blackboard*) 0)))` with **`:parent nil`**.
- **Empirical Verification (`E1a` on `8157935`):**
  - Pre-`solve-task` inside `call-with-reentrant-frame`: `(:has-parent t :parent-eq-outer t :depth 1 :has-esort nil :l1-nouns 0)`
  - Inside `solve-task` during `bb-ask-self`: **`(:bb-eq-outer nil :has-parent nil :depth 1 :has-esort nil :l1-nouns 0)`** --- severing parent linkage and discarding outer Erlangen sort discipline and `:l1-const` scale constants during near-chart quotient and Hora repairs.

### Seam P4 --- Geometry-Restricted `:NOUN` Pullback and Unranked FIFO-4 Caps (`E1c`)

- In `bb-pull-nouns-into-bank` ([`propagator.lisp`](../v2/propagator.lisp) `L262--326`):
  - `:l1-const` is gated on `(when (and exploded-p (not len-hole-p)))` (`L283`), withholding spatial/solved-child integer constants from unexploded root problems (`E1c`: `Root bank has :L1-CONST 13 = NIL`).
  - Cross-space `:l1-term` pullback relies on `rmap = (problem-root-map p)` (`L277`), which returns `nil` whenever `problem-projected` is `t` ([`synth.lisp`](../v2/synth.lisp) `L1110--1125`), blocking group-invariant root coordinates from `projected-problem` chart banks (`E1c`: `Projected chart bank has :L1-TERM = NIL`).
  - Unranked FIFO caps `(< c-cnt 4)` and `(< t-cnt 4)` drop high-evidence `:verified` / `:abduced-invariant` nouns once four early additive dimension diffs fill `bb-nouns`.

### Seam P5 --- Write-Only `:MESSAGES` Store Reification (`E1e`)

- `blackboard-space` ([`propagator.lisp`](../v2/propagator.lisp) `L151--186`) and `bb-synthesize-message-classifier` (`L684--704`) have **zero callers outside [`tests/propagator.lisp`](../v2/tests/propagator.lisp)**. `settle-record` ([`record.lisp`](../v2/record.lisp) `L273--285`) harvests `:hora` and `:coord` frames and drops `*blackboard*` (`E1e`: `0` messages persisted into `RECORD` / `DERIVATION`).

---

## 3. Residual Stream & Hora Repair ([`synth.lisp`](../v2/synth.lisp), [`reflect.lisp`](../v2/reflect.lisp))

### Seam R1 --- Three Split Residual Engines and `hora-liftable-problem-p = NIL` on All Quotient Spaces (`E3b`)

1. **Duplicate Residual Scanners:** `v2/` maintains three disconnected residual mechanisms: (i) `update-best-residual` (`problem-best-residual`, `N >= 16`, outside `*blackboard*`, [`synth.lisp`](../v2/synth.lisp) `L1570--1588`), (ii) `record-hora-candidate` + `bb-record-near-chart!` (`(:frame :hora)` on `*blackboard*`), and (iii) Stage-0 prelude `try_repair` / `if_patch` (`pull-hof-fault-repair` / `pull-hof-if`, [`synth.lisp`](../v2/synth.lisp) `L5035--5158`, rescanning `bank-all` directly without reading `:frame` or publishing witness `:conflict`s).
2. **Broken Liftability Gate on Fiber & Chart Subproblems:** `hora-liftable-problem-p` ([`synth.lisp`](../v2/synth.lisp) `L1654--1662`) checks `(and inner (= 1 (length holes)) (eq (first holes) (problem-hole cur)) (or (not (eq inner (problem-hole cur))) (eq (problem-space cur) (problem-space (problem-parent cur)))))`.
   - Every `lenses.lisp` fiber subproblem has `:hole ?fib` with `:construct (= ?h wanted)` (`?h != ?fib`, `fib-sp != root-sp`), and every `projected-problem` chart child has `proj-sp != parent-sp`.
- **Empirical Verification (`E3b` on `8157935`):** With runtime `*stepping* = root`, `(hora-liftable-problem-p root)` = `T`, **`(hora-liftable-problem-p fsub)` on `lens-paint-2r-m0` = `NIL`**, and **`(hora-liftable-problem-p proj-p)` = `NIL`**. An object rule that holds on 9 of 10 objects cannot record a Hora stone or near-chart on `fib-sp`, even though `reconstruct-lens-program` defines the exact lifting morphism back to `root`.

### Seam R2 --- Offline X5 Hora Isolation (`0--1` Upgrades Across 1,000 ARC-AGI-2 Tasks)

- In [`arc-agi-2-deep-propagator.log`](../v2/gates/results/arc-agi-2-deep-propagator.log), offline `solve-hora-residual-tasks` ([`reflect.lisp`](../v2/reflect.lisp) `L1766--1777`) yielded only `0--1` upgrades per pass across 1,000 tasks because it executes with `*blackboard* = nil` (`hora_patch` and `hora_guard` share no bank, `:l1-const` nouns, Erlangen sort, or `:dip-sep` separators), `try-hora-exploded-subspace` (`L1593--1619`) only explodes raw pixel indices `(v0, v1)`, and `bb-ask-self` ([`propagator.lisp`](../v2/propagator.lisp) `L599--626`) still does not accept or forward `:use-object-spaces` to `call-with-reentrant-frame`.

---

## 4. Graph Isomorphism, 1-WL, and Anti-Unification ([`store.lisp`](../v2/store.lisp), [`lenses.lisp`](../v2/lenses.lisp), [`reflect.lisp`](../v2/reflect.lisp))

1. **Seam W1 (`:injective` & `:homomorphism` Bypass 1-WL --- `E4b`):** `find-space-map` ([`store.lisp`](../v2/store.lisp) `L484--491`) exits before `wl-refine-pair` whenever `(not (eq mode :isomorphism))`, falling back to unary attribute matching + raw backtracking (`E4b`: `wl-rounds = NIL`).
2. **Seam W2 (Stationary-Only & Tautological 1-WL in `lenses.lisp` --- `E4b`):** `determinize-keep-lens` ([`lenses.lisp`](../v2/lenses.lisp) `L918--931`) filters `kvec` as an in-place subset of `fin` and then calls `(find-space-map sp-k sp-in i-k i-in '() '() :mode :injective)` with `:include-pos t` and **empty relations `'() '()`** (a mathematical tautology). `determinize-paint-lens` (`L888--898`) runs `:isomorphism` only after exact pixel stationarity is already verified, discarding 1-WL colors, orbits, and `:map`. In `E4b`, translating two 2D objects down by `+2` rows caused both `determinize-paint-lens` and `determinize-keep-lens` to return **`NIL`**, whereas `(find-space-map ... :mode :isomorphism)` on `(build-rank-fiber-space 2 ... :include-pos nil)` immediately returned **`:status :isomorphic, :map #(0 1)`**.
3. **Seam W3 (Dormant Mid-Search 1-WL Unsat Conflict Motifs --- `E4b`):** `fiber-refuted-by-conflict-motif-p` ([`store.lisp`](../v2/store.lisp) `L1781--1791`) runs only once inside `make-problem`, `bb-sync-problem-conflicts!` never re-runs motif refutation, and `row-finite-domain` rejects `:int`/`:seq`. In `E4b`, syncing a mid-search unsat $K_3$ `:all-equal` triangle onto a `:bool` problem left **`(closed-p p) = NIL`**, whereas `fiber-refuted-by-conflict-motif-p` immediately proved **`(T :motif-learned)`**.
4. **Seam W4 (Tree-Only Syntactic Plotkin AU):** `anti-unify-terms` ([`reflect.lisp`](../v2/reflect.lisp) `L478--526`) and `align-modulo-int-consts` (`L614--647`) perform ordered-tree syntactic matching without commutative alignment, CBV-LET DAG awareness, or fiber-body extraction from `lenses.lisp` wrappers.

---

## 5. Reentrant Search via Experimentation ([`ops.lisp`](../v2/ops.lisp), [`store.lisp`](../v2/store.lisp), [`synth.lisp`](../v2/synth.lisp), [`lenses.lisp`](../v2/lenses.lisp))

1. **Unused `defop experiment`:** [`ops.lisp`](../v2/ops.lisp) (`L435--480`) defines `(experiment fn inputs fuel)`, which has `0` synthesis callers across `v2/`.
2. **Adaptive-Closure Provenance Erasure (`E4d` on `8157935`):** `eval-fiber-env-col` ([`lenses.lisp`](../v2/lenses.lisp) `L1099--1109`) passes `(ensure-adaptive-term-fn tm params)` (a raw Lisp `function`, not `tm`) to `bb-ask-experiment`. In `E4d` on `8157935`, this logged **`pmsg-term = NIL`** on `(:question :experiment)` in `:MESSAGES` and recorded **`target = :oracle`** in `:TRIALS`.
3. **Bypassed Experimentation & Static Fold Probing:** `eval-pure-point-bases`, `eval-pure-quotient-rows`, `wake.lisp` verb probing, `reorient.lisp`, and `laws.lisp` bypass `bb-ask-experiment`, while `make-probe-grid-fold` ([`synth.lisp`](../v2/synth.lisp) `L3522`) uses static Cartesian accumulator guesses rather than interventional closure probing.

---

## 6. Chart Alignment & Symmetry-Law ([`law.lisp`](../v2/law.lisp), [`laws.lisp`](../v2/laws.lisp), [`reorient.lisp`](../v2/reorient.lisp), [`task.lisp`](../v2/task.lisp))

### Seam A1 --- `law-route` Is Disconnected from the Propagator Bus (`E4c`)

- In [`law.lisp`](../v2/law.lisp) (`L77--118`, `L178--215`), `collect-law-solvables` restricts `init-law-side-bank` strictly to operators with `>= 9/10`-invertible solvers matching `target-type`, making `law-route` **`dead = t` (`bound = most-positive-fixnum`) before step 1 on every sequence and 2D grid problem**. When `handle-new-law-class` matches a non-invertible conserved equation `w(wanted) = f(X)` (`solve-for -> nil`), it discards the match instead of publishing `f(X)` as `:NOUN` (`:l1-term`) and `(w, w(wanted))` as `:OBSERVABLE` (`:word`) in $O(1)$.
- **Empirical Verification (`E4c` on `8157935`):** On `(:seq :int)` with `(length y) = (+ (length x0) (length x1))`, `law-route` was `dead = T` (`bound = 4611686018427387903`). On `:int` with `y^2 = (x0 + x1)^2`, `law-route` matched **`421` equations (`182` partial inversions, `0` offers) and published `0` `:NOUN`s and `0` `:OBSERVABLE`s**.

### Seam A2 --- Erlangen Pass-0 `< 3` Solved Cohort Shutoff Bug (`E4a`)

- In `discover-type-categorical-sort` ([`laws.lisp`](../v2/laws.lisp) `L998--1015`), cohorts with `< 3` solved tasks on type `tp` (such as `ARC-AGI-2 Eval-Adapt` with `0/120` solved on Pass 0) return `cat-plist = nil`, yet `discover-dataset-input-laws` (`L1031--1037`) still writes a `:dataset-laws` row. On Pass 1+, `task-erlangen-const-binding` ([`task.lisp`](../v2/task.lisp) `L730--738`) sees `checked-p = t` and `attested = nil`, **disabling `infer-cold-task-erlangen-sort` on all warm passes**.
- **Empirical Verification (`E4a` on `8157935`):** Pass 0 cold returned `(#(0 2 3 5) 1.25d0 #(5 3))`; after Pass-0 `discover-dataset-input-laws` with `0/5` solved, Pass 1+ returned **`NIL`**.

### Seam A3 --- Near-Chart Root-Only Scan & 1D Symmetry Biases

- `bb-record-near-chart!` ([`propagator.lisp`](../v2/propagator.lisp) `L726`) requires `(>= (problem-n p) 6)` (skipping 3--5 example ARC roots), while `bb-scan-bank-near-charts!` (`L762--768`) **only scans `(problem-bank root)`** (never exploded 2D pixel banks where `N = 300..2,700 >= 6`). `build-one-dual-chart-picks` ([`synth.lisp`](../v2/synth.lisp) `L5388`), `non-local-bijection-p` ([`reorient.lisp`](../v2/reorient.lisp) `L698`), and `symmetry-pool-orbits` ([`store.lisp`](../v2/store.lisp) `L1429`, 1D `reverse` only) remain 1D-hardcoded.

---

## 7. Multi-Level Caching (`L1/L2/L3`), Scope Guards, and Lexical Closures ([`reflect.lisp`](../v2/reflect.lisp), [`library.lisp`](../v2/library.lisp), [`task.lisp`](../v2/task.lisp))

### Seam C1 --- `guard=false` `:L3` + Unpruned `:L2` Reserve Explosion and `LIB-PID` Mass-Wakeup (`E3c`, `E3d`)

- **Pass-5 Store Census (`E3c` on [`arc-agi-2-deep-propagator.txt`](../v2/gates/results/arc-agi-2-deep-propagator.txt) `L38--119`):**
  - `78` reflected entries (`36 :L3`, `42 :L2`, `15 HOFs`): **`19 / 36` (`52.8%`) of `:L3` have `guard=false`** (`16 / 19` arity-2; **`31 / 36` = `86.1%` have `util = 0`**), creating **`61` sleeping reserve ops vs.\ `17` active `:L3` ops**.
  - When `LIB-PID` fires at `25%--65%` of budget ([`task.lisp`](../v2/task.lisp) `L203--211`), it wakes **all 61 sleeping entries simultaneously**, while `ratify-entries-minton-on-record` ([`reflect.lisp`](../v2/reflect.lisp) `L1335`) only debits `(entry-admitted-on-root-p rp nm)` (static pre-wakeup guard), leaving `guard=false` `:L3` entries at `util = 0` forever and never evicting `:L2`.
- **Exploded 2D Pixel Bank `(x0, v0, v1)` Blowup (`E3d` on `8157935`):**

| Enumeration Size | Guarded `:L3` Only (`41` ops, `43` asleep) | After `LIB-PID` Mass Wakeup (`91` ops) | Class Multiplier | Metered Cell Multiplier |
| :---: | :---: | :---: | :---: | :---: |
| `size <= 2` | `8` classes / `527` cells | `26` classes / `1,666` cells | `3.25x` | `3.16x` |
| `size <= 3` | `80` classes / `6,767` cells | `141` classes / `17,794` cells | `1.76x` | `2.63x` |
| `size <= 4` | `114` classes / `13,479` cells | **`561` classes / `99,614` cells** | **`4.92x`** | **`7.39x`** |

### Seam C2 --- Eta-Redundant Higher-Order Function Duplicates (`E3c`)

- `simp-redundant-entry-p` ([`library.lisp`](../v2/library.lisp) `L198--208`) lacks eta-reduction `(lambda (u1 ... uk) (call f u1 ... uk)) -> f` and library unfolding, catching **`0 / 15`** Pass-5 HOF duplicates while **`3 / 15` (`20%`: `hof_11 == hof_0`, `hof_12 == hof_3`, `hof_14 == hof_4`)** are exact eta-wrappers.

### Seam C3 --- Zero `lenses.lisp` Fiber Producer Supply into `reflect.lisp` (`E3a` on `8157935`)

- Although commit `8157935` wired the *consumer* side in `candidate-fiber-feature-pool` ([`lenses.lisp`](../v2/lenses.lisp) `L1172--1181`) to admit learned `:L3` unary operators over fibers, **the *producer* side in `reflect.lisp` still extracts `0` fiber operators from solved lens tasks**: `sub`'s unexpanded answer over `%lf_k` is not a verbatim `eq` subterm of root's expanded `(fold ... (quotient ...))` AST, so `on-answer-path` ([`reflect.lisp`](../v2/reflect.lisp) `L49--66`) marks **0% of solved `?fib` children**.
- **Empirical Verification (`E3a` on `8157935`):** Across two solved 2D object-keep tasks (`keep mass > 1`, `keep mass > 2`), `rec` recorded `4` solved `?fib` children, **`0 / 4` had `on-answer-path = T`**, `base-term-size` reported `177.0` and `188.0` tree nodes vs.\ `89` and `93` weighted DAG nodes, and `reflect-library-entries` extracted **zero fiber/object operators** (mining only `lenses.lisp`'s own new `pure-max-axis-len-tm` boilerplate `(fold 0 (lambda (v0 v1) (if (< v0 (length v1)) (length v1) v0)) $0)`). Plus, `templatize-by-leaves` ([`synth.lisp`](../v2/synth.lisp) `L6010`) rejects subproblem solutions referencing `problem-bound` lexical variables.

---

## 8. Topology Project / Lift / Pullback & Scatter-Gather ([`lenses.lisp`](../v2/lenses.lisp), [`ops.lisp`](../v2/ops.lisp))

### Seam T1 --- Hardcoded `144` / `256` Area Cliffs and $O(N^2)$ Metered VM `quotient` (`E2a`, `E2d`)

- `eval-pure-point-bases` ([`lenses.lisp`](../v2/lenses.lisp) `L612--663`) aborts when `(and (not fixed-bg-p) (> (length pts) 256))` (`> 16x16`) or `(> (length fg) 256)`, and `eval-pure-quotient-rows` (`L675--682`) caps `include-bg = t` at `144` cells (`12x12`), blinding `lenses.lisp` on the majority of `ARC-AGI-2 Eval-120` (median area `316` cells; `0 / 120` solved). While `JIT-PID` in `8157935` accelerates wall-clock evaluation speed, `eval-quotient-op` ([`ops.lisp`](../v2/ops.lisp) `L370--401`) still executes an $O(N^2)$ all-pairs closure loop billing identical quadratic metered VM cells:
  - **Enclosed-cavity fill (`include-bg = T`, `E2a.1`):** `12x12` (`144` cells) $\to$ **`1` `:paint` pick**; `13x13` (`169` cells) $\to$ **`0` picks**.
  - **Variable-background crop (`fixed-bg-p = NIL`, `E2a.2`):** `16x16` (`256` cells) $\to$ **instant solve (`T`)**; `17x17` (`289` cells) $\to$ **`NIL`, `0` picks**.
  - **Metered VM `(quotient pts 4-conn)` (`E2d` on `8157935`):** `64` pts = `10,145` cells (`158.5`/pt) $\to$ `128` pts = `40,769` (`318.5`/pt) $\to$ `256` pts = `163,457` (`638.5`/pt) $\to$ `400` pts = **`399,401` cells (`998.5`/pt, $\approx 2.5 N^2$)**.

### Seam T2 --- Blind Enumeration on Information-Theoretically Unsolvable Fiber Subproblems (`E2b`)

- `make-lexical-fiber-subproblem` ([`lenses.lisp`](../v2/lenses.lisp) `L1261--1333`) poses `sub` over its fixed summary-scalar menu `%lf_0 .. %lf_k` without verifying `(= 1 (dependency wanted all-cols m))`.
- On **1D-ARC (`900` tasks, `E2b.1`)**, 1D intervals have no internal shape (`mass == span`), so `547 / 547` (`100%`) posed fiber subproblems have `dependency = 1`. On **2D grids (`E2b.2` on `8157935`)**, distinct shapes sharing `(val=2, mass=4, span=2x3)` (`L`-tetromino painted `5` vs.\ `T`-tetromino painted `8`) yield **`dependency(wanted | all %LF leaves) = 0`**, yet `sub` burned **`150,000 / 150,000` metered cells (`1,067` classes, `closed-p = NIL`)** with 0% chance of solving instead of pruning `:empty-fiber` or posing a `:SELF` shape-separator query over `%q_cur`.

### Seam T3 --- Erlangen Bypass on `:paint` Color Seeds & 1D-Only `defop scatter` (`E2c`)

- While `8157935` fixed `:shift` cardinal isolation, `:paint` `wanted` color seeds ([`lenses.lisp`](../v2/lenses.lisp) `L1316--1326`) are still inserted with `cat-p = nil` (`E2c` on `8157935`: `(-1 8 5 3)` un-tagged while `bb-esort = T`), and `defop scatter` ([`ops.lisp`](../v2/ops.lisp) `L404--433`) + `scatter-point-route` remain 1D-only.

---

## 9. Prioritized Architectural Unification Roadmap

1. **Event-Driven Live Propagator Bus & `:SELF` Inheritance (`propagator.lisp`, `store.lisp`, `task.lisp`):**
   - Preserve outer `*blackboard*` as `bb-parent` inside `solve-task` (`task.lisp:785`), inheriting read-only `bb-esort` and `:l1-const` nouns and forwarding `:use-object-spaces` through `bb-ask-self`.
   - When `bb-pull-nouns-into-bank` stages a noun with `bits <= (bank-done bank)` on a live bank, enter it immediately via `new-class` + `bank-on-new` instead of stranding it in `bank-late-leaves`; push `bb-publish-solved-nouns!` live into open sibling/ancestor banks; allow group-invariant `:l1-term` pullback onto `projected-problem`; decouple `:why-obs` from `(null *vocabulary*)`; and persist `blackboard-space` (`:MESSAGES`) into `RECORD`.
2. **Unify `law-route` with `:NOUN` / `:OBSERVABLE` Propagation & Fix Erlangen Pass-0 Shutoff (`law.lisp`, `laws.lisp`, `task.lisp`):**
   - Admit non-invertible homomorphisms (`length`, `mod`, `<`, `=`, library projections) into `law-route`'s side-bank; when `w(wanted) = f(X)` matches with `solve-for -> nil`, publish `f(X)` as `:NOUN` and `(w, w(wanted))` as `:OBSERVABLE` in $O(1)$.
   - In `task-erlangen-const-binding` (`task.lisp:733`), fall back to `infer-cold-task-erlangen-sort` whenever `:dataset-laws` had `< 3` solved witnesses.
3. **Close the `lenses.lisp` $\leftrightarrow$ Propagator / Hora / Reflect Loop (`lenses.lisp`, `ops.lisp`, `synth.lisp`, `reflect.lisp`):**
   - Accelerate `eval-quotient-op` (`ops.lisp:370`) via spatial/hash neighborhood indexing or union-find so the `144` / `256` cell cutoffs lift to `>= 1,024` (`32x32`), and generalize `defop scatter` to rank-$d$ coordinate tuples.
   - Gate `make-lexical-fiber-subproblem` on `(dependency wanted all-cols m)`: when `< 1`, publish colliding fiber pairs as `:CONFLICT`s and ask `:SELF` for a shape separator over `%q_cur` (otherwise pruning `:empty-fiber`), and tag `:paint` color seeds with `:cat`.
   - Generalize quotient lifting across `hora-liftable-problem-p`, `bb-record-near-chart!`, and `on-answer-path` so Hora repairs 1-outlier object scenes and `reflect-library-entries` mines reusable fiber operators (supplying `8157935`'s new `:L3` fiber consumer).
4. **Fix `L2/L3` Mass-Wakeup, Post-Wakeup Minton Debit, Eta-Dedup, and 1-WL Modes (`reflect.lisp`, `library.lisp`, `store.lisp`, `task.lisp`):**
   - Add eta-reduction + library unfolding to `entry-simp-key` and DAG memoization to `base-term-size`.
   - Wake top-$K$ utility/type-matched reserve entries incrementally in `LIB-PID`, debit post-wakeup drag in `ratify-entries-minton-on-record`, evict chronically negative `:L2` entries, run 1-WL domain filtering in `:injective`/`:homomorphism` `find-space-map`, re-check `fiber-refuted-by-conflict-motif-p` on mid-search conflicts, and add `:include-pos nil` 1-WL kinematic object matching.

---

## 10. Open Architectural Questions for Review

1. **Live Event-Driven Propagator vs.\ Pull-Once Initialization (`propagator.lisp`, `store.lisp`, `task.lisp`, `law.lisp`):**
   - Should `bb-publish-noun`, `bb-publish-observable`, and `bb-publish-conflict` push live into already-open banks (entering classes directly when `bits <= bank-done` and re-running 1-WL motif refutation on new conflicts), with `solve-task` inheriting a read-only `bb-parent` inside `:SELF`?
   - Should `law-route` subsume `:why-obs` reentrant search by broadcasting non-invertible conserved homomorphisms `w(Y) = f(X)` (`length`, `mod`, library projections) directly as `:NOUN` + `:OBSERVABLE` messages in $O(1)$?
2. **Topology Cutoffs, Rank-$d$ `scatter`, and Shape-Separator Queries (`lenses.lisp`, `ops.lisp`):**
   - To remove the `144` / `256` cell cutoffs blocking `ARC-AGI-2 Eval-120`, do you prefer accelerating `eval-quotient-op` via spatial/hash bucketing inside `quotient` (preserving the general `(quotient xs rel)` signature when `rel` is local) or adding a linear grid/graph neighbor quotient fast-path, alongside generalizing `defop scatter` to rank-$d$ coordinate tuples?
   - When a posed fiber subproblem has `(dependency wanted all-leaves m) < 1`, should `lenses.lisp` immediately invoke a bounded `:SELF` separator synthesis over `%q_cur` / `%q_tab` (and prune `:empty-fiber` if none is found)?
3. **First-Class Quotient Lifting Protocol Across Hora & Reflection (`synth.lisp`, `reflect.lisp`, `lenses.lisp`):**
   - Should we attach a uniform lifting morphism closure / construct specification on `problem` so `hora-liftable-problem-p`, `bb-record-near-chart!`, and `on-answer-path` work identically across `tabulate`, `projected-problem`, and `lenses.lisp` fiber subproblems (closing the producer loop into `8157935`'s new `:L3` unary fiber consumer)?
4. **`L2/L3` Reserve Wakeup, Post-Wakeup Minton Debit, and Eta Normalization (`reflect.lisp`, `task.lisp`, `library.lisp`):**
   - Should `LIB-PID` wake only top-$K$ utility/type-compatible reserve operators rather than all `61` sleeping `:L2` + `guard=false` `:L3` entries at once, with Minton debiting post-wakeup cell drag and evicting chronically negative `:L2` entries?

---

## 11. Tier I & Tier II Architectural Resolution and Post-Refactor Verification (28 Dec 2026)

Following architectural review, all identified seams were partitioned and implemented under Minton's `(saved - spent)` utility accounting principle (*zero forward-bank drag at $t = 0$; expansive diagnostics and reserve wakeups triggered strictly on search stall and governed by Minton utility*), while keeping Stage-0 `defop quotient` and `defop scatter` signatures and [`prelude.sexp`](../v2/prelude.sexp) digests unchanged:

### 11.1 Tier I --- Always-On Generalizations, Unified Quotient Lifting (#3), & Deductive Cuts

1. **$O(N)$ Spatial-Hash & Value-Bucket Fast-Path Inside `quotient` ([`ops.lisp`](../v2/ops.lisp) `L387--405`, [`eval.lisp`](../v2/eval.lisp) `L146`, `L342`, `L676--866`, [`lenses.lisp`](../v2/lenses.lisp) `L655--702`):**
   - Non-escaping Tier-1 and Tier-2 closures carry static `(cons :closure tm)` provenance (`0` per-call allocation), allowing `try-fast-indexed-quotient` (`*quotient-fast-fn*`) to accelerate `(= (right pa) (right pb))` via `cell-hash` buckets and rank-$d$ ($1 \le d \le 3$) unit axial/Moore predicates via coordinate hash probing while calling `apply-fn` in exact descending candidate order (`100%` Tier-0/1/2 cell-exact parity and fuel/OSR fidelity).
   - Lifted `eval-pure-point-bases` and `eval-pure-quotient-rows` point ceilings from `144` / `256` to **`1,024` (`32x32`)**, relaxed `object-space-eligible-p` from `N <= 16` to `N <= 32`, and removed the tautological empty-relation `find-space-map` call in `determinize-keep-lens`.
2. **Unified Quotient / Fiber Lifting Protocol (#3) & Quotient-Fiber Reflection ([`synth.lisp`](../v2/synth.lisp) `L300`, `L1607--1680`, `L4325`, `L6075`; [`lenses.lisp`](../v2/lenses.lisp) `L1662--1790`; [`reflect.lisp`](../v2/reflect.lisp) `L49--95`, `L165--215`, `L1455`):**
   - Added `problem-lifter` and `problem-proj-map` to `problem`, unifying `hora-liftable-problem-p`, `lift-approx-to-root`, near-chart abduction, and group-invariant `:l1-term` pullback across `tabulate`, `projected-problem`, and `lenses.lisp` fiber/chart subproblems; added all Stage-0 combinators (`scope-names`) to `instantiate-by-leaves`.
   - `on-answer-path` now credits solved `:OBJECT` (`?fib` / `?cpix`) subproblems, `unnest-quotient-fiber-bodies` extracts unfolded fiber subterms over `(:seq (:tuple (:seq :int) ?e))` binders from solved lens programs, and `collect-real-guard-obs` / `entry-quotient-fiber-param-p` avoid fabricating root-grid negative drag on HM-generalized fiber operators, closing the producer loop into `8157935`'s `:L3` unary fiber consumer.
3. **Live Propagator Entry, Reentrant `bb-parent` Inheritance, Deductive Cuts, & Hygiene ([`store.lisp`](../v2/store.lisp) `L428--484`, `L690--716`, `L1244`, `L1301`; [`propagator.lisp`](../v2/propagator.lisp) `L215--395`, `L495--570`; [`task.lisp`](../v2/task.lisp) `L476--498`, `L748`, `L812`; [`laws.lisp`](../v2/laws.lisp) `L1025`; [`library.lisp`](../v2/library.lisp) `L185--285`):**
   - `stage-or-enter-bank-leaf` enters mid-search `:NOUN`s immediately when `bits <= bank-done`; `solve-task` preserves incoming reentrant `*blackboard*` (`bb-parent`) and inherits universal `:l1-const`/`:cat` nouns; `bb-publish-conflict` / `bb-sync-problem-conflicts!` run 3-arg `propagate-fiber-conflicts` and live 1-WL motif refutation in-flight.
   - `make-lexical-fiber-subproblem` tags `:paint` palette seeds with `:cat` at Erlangen cost and immediately cuts `dep < 1` colliding fiber subproblems (`:empty-fiber`, `0` wasted enumeration cells), parking them for stall-triggered separator abduction.
   - Added 2-round 1-WL/AC-1 domain filtering for `:injective` / `:homomorphism` `find-directed-space-map`, `:cat-tested` preservation of Cold Pass-0 Erlangen sorts when `< 3` cohort tasks are solved, `:term` provenance on `bb-ask-experiment` / `run-experiment`, neutral single-arg CBV-LET `base-term-size` pricing, and eta + inline-reflected HOF deduplication in `simp-redundant-entry-p`.

### 11.2 Tier II --- Stall-Triggered & Minton-Accounted Expansions

1. **Incremental Top-$K$ (`:max-wake 6`) `LIB-PID` Wakeup, Post-Wakeup Minton Debit, & `:L2` Eviction ([`synth.lisp`](../v2/synth.lisp) `L956`, `L4038--4160`, [`task.lisp`](../v2/task.lisp) `L202`, [`record.lisp`](../v2/record.lisp) `L68`, `L275`, [`reflect.lisp`](../v2/reflect.lisp) `L1356--1421`):**
   - Mid-search `LIB-PID` now wakes only the top `6` sleeping reserve operators ranked by Minton utility (deferring the remaining tail to primary-search exhaustion), persists per-root `:MESSAGES` telemetry into `record-messages` during `settle-record`, debits post-wakeup cell drag `(- rspent wake-spent)` on woken non-winners, promotes redeemed `:L2 -> :L3` winners, and evicts chronically negative `:L2` entries (`< -2 * grace`).
2. **Stall-Triggered `WHY-PID` Diagnostics Governed by `kernel-why-utility` ([`kernel.lisp`](../v2/kernel.lisp) `L125`, [`propagator.lisp`](../v2/propagator.lisp) `L825--1075`, [`lenses.lisp`](../v2/lenses.lisp) `L1955--2025`, [`law.lisp`](../v2/law.lisp) `L89`, [`wake.lisp`](../v2/wake.lisp) `L1366--1378`, [`reflect.lisp`](../v2/reflect.lisp) `L1808`):**
   - `bb-scan-bank-near-charts!` scans liftable exploded/fiber child banks alongside `root`; `reopen-parked-fiber-subproblem!` poses a bounded `:SELF` shape-separator synthesis over `%q_cur` on stall to reopen `dep < 1` parked fibers; `law-route` parks non-invertible conserved equations at $t = 0$ (`0` drag) and promotes them to live `:NOUN` + `:OBSERVABLE` messages on stall across all regimes (compiling dynamic `vbundle`s when `*use-wake* = t`); offline X5 Hora binds a shared `*blackboard*` across `hora_patch` and `hora_guard`; and per-mechanism `(kernel-why-utility *kernel*)` throttles any `:why-*` stage whose cumulative utility drops below `-500k`.

### 11.3 Post-Refactor Empirical Verification Summary

- **Regression & Prelude Suites:** `make -C v2 test` passes **`170` tests, `43,382` checks, `0` failures** (including new end-to-end contract suite `test-tier1-generality-spatial-quotient-lifting-and-tier2-minton-stall`); `make -C v2 prelude` verifies **`23/23` Stage-0 combinators** (`functor laws = t`, `0.24 s`).
- **Code Complexity ([`measure_complexity.lisp`](../measure_complexity.lisp)):** `22` files, `1,624` functions (`755` single-caller folded `[46.5%]`), `ast_nodes = 95,807` (`+3.7%`), while **peak single-function effective cognitive complexity (`eff_max`) decreased slightly from `2,907` to `2,902`**.

| Diagnostic Benchmark | Pre-Refactor (`8157935`) | Post-Refactor Verified |
| :--- | :--- | :--- |
| **`E1a` / `E1b` / `E1e` Propagator & `:SELF`** | `bb-parent = nil`; mid-search `:NOUN` `lookup = nil`; `0` `:MESSAGES` in `RECORD` | `bb-parent = t` (inherits `:l1-const`/`:cat`); live `lookup = #<class>` (`in-bank = t`); `record-messages` persisted (`space-n = 3+`) |
| **`E1d` / `P3` Stall `:why-obs` & Parked Laws** | `nil` in all 4 regimes; `bb-active-vbundle = nil`; `0` law nouns | `:observable` in all 4 regimes; `kw-bank-state = t` & `vbundle = t` when `*use-wake* = t`; `6` `law-route` equations parked at $t=0 \to 4$ nouns + `7` obs on stall |
| **`E2a` / `P4` Spatial-Hash `quotient` & Cutoffs** | `13x13` cavity = `0` picks; `17x17` var-bg = `nil`; `400` pts = `399,401` cells (`998.5`/pt) | `13x13` cavity = `1` pick; `17x17` & `18x18` solved; `400` pts = **`9,578` cells (`23.9`/pt, `41.7x` faster)**; `900` pts (`30x30`) = **`21,578` cells (`24.0`/pt, $O(N)$)** |
| **`E2b.2` / `E2c` `dep = 0` Cut & `:paint` `:cat`** | `150,000 / 150,000` cells burned (`closed-p = nil`); `(-1 8 5 3)` un-tagged | **`0 / 150,000` cells burned** (`closed-p = t`, parked for stall `:SELF`); palette colors `8, 5` tagged `:cat = t` |
| **`E3a` / `E3b` Unified Lifting & Fiber Reflection** | `hora-liftable = nil` on lens & `projected-problem`; `0/4` `?fib` on `on-answer-path`; `0` fiber ops mined | `hora-liftable = t` on both; `3/4` winning `?fib` on `on-answer-path`; `:L3` unary fiber op mined & instantiable at `(:seq (:tuple (:seq :int) :int))`; `base-term-size` `177 -> 157` |
| **`E3c` / `P2` Eta-HOF Dedup & Top-6 `LIB-PID`** | `0/3` Pass-5 eta-HOFs caught; size-4 2D pixel blowup = `5.77x--7.39x` cells | **`3/3` (`hof_11, hof_12, hof_14`) caught**; incremental top-6 `LIB-PID` size-4 blowup = **`1.23x` cells (`127` vs.\ `561` classes)** + post-wakeup debit & `:L2` eviction |
| **`E4a` / `E4b` / `E4d` Erlangen, 1-WL, Provenance** | Pass 1+ Erlangen = `nil` (`< 3` solved); mid-search $K_3$ `closed-p = nil`; `pmsg-term = nil` | Pass 1+ Erlangen preserved; mid-search $K_3$ **`closed-p = t` (`:motif-hit`)** + 1-WL `:injective` filtering; `pmsg-term = (+ a b)` |

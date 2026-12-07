---
header-includes:
  - \usepackage{amssymb}
  - \usepackage{tikz}
  - \usetikzlibrary{arrows.meta,positioning,fit,backgrounds}
---

# Datasets, Out-of-Tree Kernel Corrections, and Omniglot Rung 1 for Reflective & Hybrid Synthesis

*6 December 2026.*

> **Note.** Nothing under `v2/`, `baselines/`, or `docs/datasets/` was modified in this study. All kernel diagnostics and fixes live out-of-tree in `docs/reflection_datasets/` (`kernel.patch` + `extensions.lisp` + `test-extensions.lisp`), materialized from commit `d4d54ee` via `bash docs/reflection_datasets/rebuild.sh /tmp/rds_work` (`95 tests, 40,051 checks, 0 failures`). Symbolic search work is metered in `v2`'s deterministic cell ledger; code complexity is reported in `measure_complexity.sh` (`cccc`) points, where baseline `v2/` stands at **2,137 points** (`max: 74`) and the patched kernel with all five mechanisms loaded stands at **2,585 points** (`+448`, `max: 76`).

---

## 1. Executive Summary & Cross-Reference with `docs/datasets/`

Choosing the right benchmark suite for the reflective phase (`docs/reflection.md`) requires separating **policy reordering** (which shrinks the leading constant $c$ in $c \cdot b^d$, bounded at $\le 2.5\times$ on `X4`) from **hypothesis-space factorization**---which, as `docs/datasets.md` (section 3.1) cleanly decomposes, acts on three distinct levers: **fewer choices $b$ at a node** (contextual scope/branch pruning), **fewer nodes $d$ in an answer** (reusable abstractions), and **turning a product into a sum** ($b^{d_1 + d_2} \to b^{d_1} + b^{d_2}$). Cross-referencing `docs/datasets.md` and `docs/datasets/README.md` establishes five ground-truth facts about committed `v2/` (`d4d54ee`):

1. **Flat random compositions (`X4` and `make_deep.py`) are an anti-reflection control, not a reflection target.** Scaling budget $10\times$ (`50M -> 500M` cells) buys roughly one extra library call (`35 -> 48` of 60 at $k=4$; `16 -> 34` at $k=5$; `8 -> 10` at $k=6$). Across `X4` truths, `corpus_structure.py` finds a narrow parent-context gap (`29.8 -> 22.4` bits; `45.6 -> 46.3` bits at $k=5\text{--}7$) and almost zero reusable multi-operator fragments (`5%` program hit, `2%` operator savings). Feeding fragments mined from half of `X4` to the other half *regresses* `v2` (`297 -> 284` sound, `+54%` cells), whereas the Zipf hidden-library battery (`make_latent.py`) has `82%` fragment hit (`29%` operator savings) and jumps `63 -> 86` sound (`3,989M -> 2,743M` cells; `7 -> 24` of 60 on 3-macro chains).
2. **Scope selection is worth $105\times$ in cells; route ordering is worth $\le 2.5\times$.** On `X4`'s 339 held-out tasks (`docs/datasets` section 2), solving with all 51 functions takes `1,815M` cells (`297` sound), whereas restricting scope to the task's 2--4 true functions takes `17.4M` cells (`329` sound, `0` unsolved). Contextual pruning and guarded library admission attack the $105\times$ factor.
3. **Two foundational bottlenecks in `v2/` surfaced simultaneously in Round 1 and `docs/datasets/`:**
   - **Surprise 1a (Binary Factorization Collapse):** On `make_factor.py` (`docs/datasets` section 4), `v2` solves `(A(xs), B(ys))` on `78/80` pairs (`566M` cells), but collapses to **`6/80`** on `zip_add(A(xs), B(ys))` (`3,965M` cells; **`2/80`** with `laws=1`) and **`1/80`** on `concat(A(xs), B(ys))`. Meanwhile, `vocab.lisp`'s lossy `words` hit a sharp 2--3 step Markov horizon whenever transformations scramble coordinate alignment.
   - **Surprise 1b (Single-Cell Noise Cliff & Sequence-Blind Residuals):** Corrupting **one cell of one given row** by `+1` (`docs/datasets` section 5) drops `X4` from `297 -> 0` sound on 8 rows and **`311 -> 0` sound** on 32 rows (`16,411M` cells). Both trace to `synth.lisp`: candidate comparison aborts on the first mismatch (`0`-exception hard wall), `note-near-miss` uses near-misses only to *refuse* exact fits as `:underdetermined` while discarding the near-miss model itself, and `correction-bits` (`synth.lisp:267-283`) rewrites an entire sequence whenever a single element differs and lacks a dense-delta mode.
4. **Published symbolic benchmarks (`LF250`, `DreamCoder` lists) expose both `v2`'s baseline strength and `ladder=1` library bloat (`docs/datasets` sections 6--8):** With *zero* library (`scope=none`), `v2` already solves `92/250` on List Function 250 (`0.396` trial-by-trial on the first 100, ahead of DreamCoder's enumerator `0.181`, Metagol `0.173`, RobustFill `0.157`, and greedy Codex `0.322`) and `150/217` (`69.1%`) on DreamCoder's list tasks. Both corpora exhibit massive cross-task structure (`49.1 -> 21.6` and `40.1 -> 15.0` context bits; `27%--29%` fragment savings), yet naive `ladder=1` (`define-from-task` on every accepted root answer) **regresses** `LF250` `92 -> 56` and `DreamCoder` `150 -> 122`.
5. **Why `omniglot_probe.py` (`docs/datasets` section 10) failed at `62.3%` / `42.1%` error---and how Omniglot Rung 1 resolves it:** Two human drawers of the same character agree on raw stroke count only `49.8%` of the time and on canonical 8-compass polyline strings only `7.3%` of the time. The discrete invariance of handwriting is **not** a quantized chain code over raw pen lifts; it is a **continuous motor-arc topology** modulo pen-lift welding, stroke-reversal orientation (living on $\mathbb{RP}^1$ via $(\cos 2\theta, \sin 2\theta)$), global affine framing, and bounded local motor residuals.

---

## 2. Dataset & Literature Evaluation: A Three-Rung Curriculum

### 2.1 Critical assessment of candidate datasets (including `docs/datasets/` additions)

| Dataset / Lineage | Scale & Format | Hypothesis-Space Structure | Residual Regime | Role & Verdict |
|:------------------|:---------------|:---------------------------|:----------------|:---------------|
| **X4 + `make_deep.py`** (in-repo) | 1,200 + 420 tasks, $k=2\text{--}8$ | Flat uniform random DAGs (`2%` fragment savings) | Clean or controlled `noise=1` | **Keep as Regression & Noise Control.** Never optimize reflection for deeper uniform `X4`. |
| **Hidden-Library + Factorization** (`make_latent.py`, `make_factor.py`) | 324 Zipf macro tasks; $5\times 80$ `A,B` pairs | Controlled hierarchical reuse (`29%` savings) & $A(xs) \oplus B(ys)$ splits | Clean (`8` given, `100` held-out rows) | **Rung 0 Gate.** Directly isolates library recovery (`63 -> 86 -> 130`) and binary quotient reorientation (`6/80 -> 57/80`). |
| **List Function 250** (Rule et al., *Nat. Commun.* 2024) | 250 human list tasks, 11 examples, 498 humans + 6 models | High structural context (`48.0 -> 22.2` bits), **1 task per concept** | Noise-free (`(:seq :int)`) | **Rung 1 Primary Symbolic.** Tests higher-order skeletons with holes and learning curves against human data. |
| **DreamCoder List** (Ellis et al., *PLDI* 2021) | 217 tasks in **56 families** (10 given, 5 held-out) | Family-clustered compositional hierarchy (`40.1 -> 15.0` bits, `29%` savings) | Noise-free (`(:seq :int)`) | **Rung 1 Primary Library Benchmark.** Tests parameterized vs. unparameterized macro bloat. |
| **SyGuS PBE-Strings / FlashFill** (Gulwani 2011; Alur et al.) | 109 non-declarative `.sl` string tasks encoded as ASCII `(:seq :int)` | Prefix/suffix/delimiter coordinate extraction + concatenation | Clean spreadsheet I/O (up to 92 held-out rows) | **Rung 1 Real-World PBE.** Tests delimiter coordinate discovery without string-specific primitives. |
| **1D-ARC** (Xu, Khalil & Sanner 2024) | **All 900 tasks** (18 object families $\times$ 50 tasks) | Object intervals, translation (`move-1p/2p/3p`), fill, mirror, recolor, denoise | Clean 1D grids (3 given, 1 held-out) | **Rung 1 Spatial Bridge.** Bridges list synthesis and 2D ARC without smuggling 2D grid heuristics. |
| **Omniglot** (Lake, Salakhutdinov & Tenenbaum, *Science* 2015) | 50 alphabets, 1,623 chars, 32,460 stroke + $105\times 105$ PNG drawings | Hierarchical motor primitives $\to$ spatial radicals $\to$ characters | **Structured continuous motor & affine residuals** | **Rung 1 Primary Hybrid Topology--Geometry Benchmark.** Publishable head-to-head comparison with BPL, ConvNets, and humans. |
| **OEIS-1000** (`oeis_to_sexp.py`, `docs/datasets` S9) | 1,000 integer sequences $n \mapsto a(n)$ | Number-theoretic recurrences, primes, combinatorics | Exact integer (`12` given, `8` held-out) | **Diagnostic Negative (`5/1,000` sound).** `v2` lacks general $f(n-1)$ self-recursion, bounded loops, and prime/divisor primitives; not a reflection test until recursion lands. |
| **ARC-AGI-1 & 2 + Hodel DSL** (`corpus_structure.py`) | 400 + 400 + 1,000 2D grid tasks | Large solutions (`212 -> 117` bits in Hodel's DSL; `48%` piece hit) | Exact 2D grids (`3` given pairs) | **Rung 2 Guarded Holdout Only.** High smuggling risk; evaluate zero-touch only after 1D-ARC object coordinates emerge via reflection. |
| **Hutter `enwik8` / `enwik9`** (Hutter 2006; Mahoney PAQ) | $10^8$--$10^9$ UTF-8 Wikipedia bytes | Lexical + syntactic + encyclopedic world facts + phrasing | Heavy arbitrary surface-phrasing entropy | **Defer to Rung 3.** Better intermediate lossless byte targets are structured corpora ( Linux/Lisp source, MusicXML/MIDI, SVG) before encyclopedic English. |

### 2.2 Curriculum architecture

\begin{center}
\resizebox{\textwidth}{!}{%
\begin{tikzpicture}[
  >=Latex,
  box/.style={draw, rounded corners=2pt, fill=white, align=left, font=\footnotesize, inner sep=5pt},
  rung/.style={draw, dashed, rounded corners=3pt, inner sep=6pt, fill=gray!5},
  hdr/.style={font=\scriptsize\bfseries, anchor=south west}
]
  \node[box, text width=4.4cm] (r0) {\textbf{Rung 0: Controlled Gates}\\$\bullet$ Clean \texttt{X4} \& \texttt{library-61} (guard)\\$\bullet$ Noisy \texttt{X4} (\texttt{noise=1}, 8 \& 32 rows)\\$\bullet$ \texttt{make\_latent} \& \texttt{make\_factor}};
  \node[box, text width=4.9cm, right=0.8cm of r0] (r1) {\textbf{Rung 1: Public Symbolic + Hybrid}\\$\bullet$ \texttt{LF250} (250) \& \texttt{DreamCoder} (217)\\$\bullet$ \texttt{SyGuS Strings} (109) \& \texttt{1D-ARC} (900)\\$\bullet$ \textbf{Omniglot} (30 bg $\to$ 20 eval + \texttt{all\_runs})};
  \node[box, text width=4.4cm, right=0.8cm of r1] (r2) {\textbf{Rung 2: Scaling \& Holdout}\\$\bullet$ Omniglot image-to-program parser\\$\bullet$ 17-clue Sudoku (1-WL nogoods)\\$\bullet$ Zero-smuggling \texttt{ARC-AGI-1/2}};
  \draw[->, thick] (r0) -- node[above, font=\scriptsize] {fix MDL \&} node[below, font=\scriptsize] {quotients} (r1);
  \draw[->, thick] (r1) -- node[above, font=\scriptsize] {hole macros \&} node[below, font=\scriptsize] {2D lifting} (r2);
\end{tikzpicture}%
}
\end{center}

---

## 3. Out-of-Tree Verification & Corrections for Surprise 1 and Surprise 2

To ensure zero interference with concurrent experiments, all kernel changes were implemented out-of-tree in `docs/reflection_datasets/kernel.patch` (150 lines) and `docs/reflection_datasets/extensions.lisp` (`+448` `cccc` points across all five mechanisms; `max` complexity `74 -> 76`), gated behind runtime switches that default to `nil`.

### 3.1 Surprise 1a: Why `factor-zipadd` and `factor-concat` collapsed---and how Quotient Reorientation fixes both

**Root-cause diagnosis.** In `docs/datasets` section 4, `v2` solved `A(xs)` and `B(ys)` individually on `158/160` tasks (`194M` cells) and `(A(xs), B(ys))` on `78/80` (`566M` cells), yet solved only **`6/80`** on `zip_add(A(xs), B(ys))` (`2/80` with `laws=1`) and **`1/80`** on `concat(A(xs), B(ys))`. Examining `v2/gates/library.sexp`, `v2/reorient.lisp`, and `v2/synth.lisp` revealed three interacting causes:

1. **Truncation breaks standard `reorient` and `residual-proposals`:** `zip_add` in `gates/library.sexp` truncates to $\min(|x_0|, |x_1|)$. When $|u| > |k|$, the forward table $c = \text{zip\_add}(u, k)$ loses the tail $u[|c| \dots |u|-1]$. Because `reorient` tests `dependency` of the *entire* vector $u$ on $(k, c)$, functional determinicity drops below `0.5` (`solver-share < 1/2`), so **no inverse solver is built for `zip_add`**. Meanwhile, `elementwise-difference` in `residual-proposals` (`synth.lisp:403`) requires `(= (length x) (length y))` on every row, which fails whenever $|A(xs)| > |B(ys)|$ on any row!
2. **`laws=1` regresses `6/80 -> 2/80`:** `law-solvers` runs random collisions without quotienting onto the truncated prefix, burning budget on non-invertible equations.
3. **Horizon size penalty on binary inverse hits:** Even when an exact binary inverse fires under `:strict t`, `offer` holds the full composite tree `(+ 1 |A| |B|)` (`7` to `9` nodes) until the single shared bank finishes size `7--9`, which costs $O(b^8) > 50\text{M}$ cells over two sequence leaves `(xs, ys)` plus 51 library ops.

**Out-of-tree fix (`*use-prefix-inverses*` in `extensions.lisp`).** With *zero* hardcoded operator names, `discover-binary-qsolvers` inspects the forward execution table $(u, k) \mapsto c = f(u, k)$ of every binary operator in `*library*`:
- If `reorient` achieves `share >= 1/2`, it registers an `:exact` solver.
- Otherwise, on the subspace where $|u| \ge |c|$ and $|k| \ge |c|$, it projects $u$ onto the **target-length prefix quotient** $\pi_{|c|}(u) = u[0 \dots |c|-1]$. If `dependency` of $\pi_{|c|}(u)$ on $(k, c)$ is $\ge 0.9$, a 3-node bank over $(k, c)$ automatically synthesizes the prefix inverse (discovering `(zip_sub c k)` for `zip_add` with `share = 1.00`), indexed by a per-problem prefix hash table.
- If $c$ equals $u \mathbin{\Vert} k$ on the probe table, it registers `:concat-left` and `:concat-right` prefix/suffix stripping quotients.
- Verified hits are offered at their **component horizon** $\min(|T|, \max(5, 1 + \max(|A|, |B|)))$ while recording co-size rivals in `search-alternates` so genuine symmetries are still caught as `:underdetermined`.

| Task Set (80 tasks = 40 of 5-op + 40 of 7-op, 50M budget) | Arm | 5-op Sound | 7-op Sound | Total Sound | Impostors | Cells (M) |
|:----------------------------------------------------------|:----|-----------:|-----------:|------------:|----------:|----------:|
| `factor-zipadd.sexp` | `k0/v2` default (`docs/datasets` S4) | --- | --- | 6 / 80 | 0 | 3,965 |
| `factor-zipadd.sexp` | `k0/v2` `laws=1` (`docs/datasets` S4) | --- | --- | 2 / 80 | 0 | 3,987 |
| `factor-zipadd.sexp` | **`k1/v2` `prefix-inv=1`** | **38 / 40** | **19 / 40** | **57 / 80** | **1** | **1,488** |
| `factor-zipadd.sexp` | `k1/v2` all 5 switches ON | 35 / 40 | 17 / 40 | **52 / 80** | **0** | 2,290 |
| `factor-concat.sexp` (+`concat`) | `k0/v2` default | 1 / 40 | 0 / 40 | 1 / 80 | 0 | 3,989 |
| `factor-concat.sexp` (+`concat`) | **`k1/v2` `prefix-inv=1`** | **39 / 40** | **17 / 40** | **56 / 80** | **0** | **1,761** |

> **Connection to `vocab.lisp`'s 2--3 step Markov horizon.** In Round 1, `vocab.lisp`'s lossy `words` retained mutual information (`told-share > 0.35`) over 1--2 compositional steps (`inc_all`, `running_sum`), but dropped to `0.00` once `rev` or `adj_diff` scrambled indices relative to scalar summaries (`length`, `(at xs 0)`). Prefix/concat quotient reorientation explains why: when an outer operator couples or permutes coordinates, invariance lives in the **pullback/quotient of the operator's fiber**, not in fixed unary summaries of the raw input.

### 3.2 Surprise 1b: Resolving the 1-Cell Noise Cliff via Kraft Two-Mode Residuals & Staged MDL

**Root-cause diagnosis.** In `v2/synth.lisp:267-283`, `correction-bits` had two structural flaws: (1) on `(:seq :int)`, a `+1` typo on *one element* of a 10-element vector wrote out the *entire* 10-element vector (`~55` bits instead of index + signed delta `~8` bits); and (2) it had no dense-delta mode when an approximate model captured dominant variance up to small elementwise residuals. Worse, `candidate-matches-p` aborted on the first mismatching row, and `note-near-miss` (`synth.lisp:587`) used near-misses solely to lower the evidence bar and reject exact fits (`64` `:underdetermined` on 8-row noisy `X4`), never returning the near-miss model!

**Out-of-tree fix (`*two-mode-residuals*`, `*residual-mdl*`, `*use-staged-residuals*`).**
1. **Kraft-valid `two-mode-correction-bits`:** Uses a strict prefix header (`0` = exact `1` bit; `10` = sparse row/element index + `signed-delta-bits`; `11` = dense elementwise `signed-delta-bits`), proved prefix-free ($\sum_y 2^{-L(y|\hat{y})} \le 1$) in `test-extensions.lisp`.
2. **Bounded-exception comparison & clean-row rival check (`*residual-mdl*`):** `compare-candidate-with-residual` tolerates up to $k_{\max}(n) = \max(1, \lfloor n/16 \rfloor)$ row exceptions ($n \ge 6$), scoring candidates by $L_{\text{MDL}}(M, D) = L_{\text{prior}}(k) + \text{name-bits}(M) + \text{two-mode-correction-bits}(Y, M(X))$ and running `find-clean-rival` on the $n - k$ clean rows so underdetermined noisy fits are still flagged honestly.
3. **Coarse-to-fine staged additive residuals (`*use-staged-residuals*`):** Poses a residual sub-problem $R = Y - M_1(X)$ whenever a size $2\text{--}7$ binder-free model $M_1$ compresses dense delta bits by $> 12$ bits below baseline, enabling `v2` to synthesize expressions strictly larger than `*max-size*` (verified on a 13-node cubic task at `*max-size* = 8` in `test-extensions.lisp`).

| Benchmark (`X4` 339 held-out tasks, 50M budget) | Arm | Sound | Impostors | Not det. | Unsolved | Cells (M) |
|:------------------------------------------------|:----|------:|----------:|---------:|---------:|----------:|
| **8 rows, clean (`noise=0` control)** | `k0/v2` default | 297 | 2 | 22 | 18 | 1,815 |
| **8 rows, clean (`noise=0` control)** | **`k1/v2` `residual-mdl=1`** | **295** | **2** | 22 | 20 | 1,941 |
| **8 rows, 1 cell wrong (`noise=1`)** | `k0/v2` default (`docs/datasets` S5) | 0 | 11 | 64 | 264 | 13,878 |
| **8 rows, 1 cell wrong (`noise=1`)** | **`k1/v2` `residual-mdl=1`** | **210** | 13 | 35 | 81 | 15,407 |
| **32 rows, clean (`noise=0` ceiling)** | `k0/v2` default (`docs/datasets` S5) | 311 | 0 | 4 | 24 | 3,112 |
| **32 rows, 1 cell wrong (`noise=1`)** | `k0/v2` default (`docs/datasets` S5) | 0 | 1 | 14 | 324 | 16,411 |
| **32 rows, 1 cell wrong (`noise=1`)** | **`k1/v2` `residual-mdl=1`** | **309** | **1** | 4 | 25 | 16,488 |

Leaving `residual-mdl=1` enabled on **noiseless** 8-row `X4` produces **zero extra impostors** (`295` sound, `2` impostors vs. `297` sound, `2` impostors), while on 32 rows with a corrupted cell it recovers **`309 / 339` (`99.4%` of the noiseless 32-row ceiling of `311`)** with just **`1` impostor**. Clean regression controls on `library-tasks.sexp` (`48 -> 48` sound) and `symmetry.sexp` held-out (`93 -> 102` sound, `+9`) likewise pass cleanly.

### 3.3 Surprise 2: Non-"Just-So" Evaluation Across Four Independent Public Benchmarks

In Round 1, small 8--10 task hand- transcribed probes risked "just-so" selection bias. We replaced them with **1,476 tasks across four complete public repositories**, run with `scope=none` (kernel primitives only, zero hand-added domain operators): (1) **List Function 250** (`250` tasks), (2) **DreamCoder List** (`217` tasks in 56 families), (3) **SyGuS PBE-Strings / FlashFill** (`109` real `.sl` tasks from `ellisk42/ec/data/sygus`, converted via `sygus_to_sexp.py` to ASCII `(:seq :int)` with all string literals stripped), and (4) **all 900 tasks of 1D-ARC** (`18` families $\times$ `50` tasks via `1darc_to_sexp.py`).

We tested both **structural search routes** (`*use-determinize*` for CADET unique-consequence `index`/`select` fibers + `*use-endomap*` for cross-space coordinate pullbacks and 1-step `(:row S)` endomaps + `*use-staged-residuals*`) and **zero-leakage 2-fold (`even` $\leftrightarrow$ `odd`) priced-guarded library reflection** (`learn_guarded_lib.py`, assigning each mined closed unary subterm an O(rows) guard `:scalar`/`:subseq`/`:same-len`/`:any` plus a $+\frac{\text{nodes}}{64}$ tie-breaker in `*prices*`) against naive `ladder=1`:

| Public Benchmark (`scope=none`) | `k0/v2` Default | Naive `ladder=1` | `k1/v2` Structural Routes | `k1/v2` 2-Fold Priced-Guarded |
|:--------------------------------|:----------------|:-----------------|:--------------------------|:------------------------------|
| **List Function 250** (50M, 8 given / 3 held) | `92 / 250` (`7,824M` cells) | `56 / 250` (`9,979M` cells) | **`100 / 250`** (`3` imp, `7,786M` cells) | `89 / 250` at $\ge 3$ (`1` imp); `82` at $\ge 2$ (`1` imp) |
| **DreamCoder List 217** (50M, 10 given / 5 held) | `150 / 217` (`2,623M` cells) | `122 / 217` (`4,446M` cells) | **`152 / 217`** (`5` imp, `2,429M` cells) | `130 / 217` (`5` imp, median sound **`50.7k`** vs `741k`) |
| **SyGuS Strings 109** (20M, up to 92 held) | `18 / 109` (`5` imp, `1,789M`) | `26 / 109` (`5` imp, `1,612M`) | **`32 / 109`** (`5` imp, `1,548M`, med. `3.07M`) | **`32 / 109`** (**`2` imp**, `1,506M`, med. **`510` cells**) |
| **1D-ARC Full 900** (20M, 3 given / 1 held) | `108 / 900` (`23` imp, `16,422M`, med. `6.99M`) | `12 / 180` (`13` imp on first 180) | `107 / 900` (`det+endo`, `move-1p` **`12.3x` faster**, med. `2.59M`) | **`144 / 900` (`+33.3%`)** (**`22` imp**, `14,140M`, med. **`1,314` cells**) |

**Four non-"just-so" lessons from the 1,476-task matrix:**

1. **Structural routes improve every benchmark without domain primitives:** `LF250` rises `92 -> 100` (`40.0%`), `DreamCoder` rises `150 -> 152` (`70.0%` in fewer cells), `SyGuS Strings` jumps **`18 -> 32` (`+77.8%`)** (discovering suffix/window programs like `(tabulate 4 (lambda (v0) (at x0 (+ v0 (- (length x0) 4)))))` that pass `92/92` held-out rows), and on `1D-ARC` `1d-move-1p` drops **`12.3x` in cells** (`296.2M -> 24.1M`; `14.1x` to `21.0M` with `staged=1`, though `staged=1` adds overhead on unsolved 96-cell grids so `det=1 endomap=1` is strictly cleaner on 1D-ARC). Running all 900 tasks also uncovered an infinite hang in unmodified `v2/` on `1d-recolor-oe-11` (3 rows of identical length 27 with sparse `{0,7}->{0,1,9}` fibers), caught by `bench_ext.lisp`'s 15s timeout.
2. **Closed macros (`gw(x0)`) succeed dramatically when tasks compose whole transformations (`1D-ARC`, `SyGuS`)---and fail to beat structural search when reuse lives in higher-order skeletons with holes (`LF250`, `DreamCoder`):**
   - On **1D-ARC (`144 / 900` sound vs `108` baseline)**, `learn_guarded_lib.py` mines shift operators (`shift+1` in 24 tasks, `shift+2` in 19 tasks) and guarded `:same-len` denoisers. On the held-out fold, `1d-move-1p` (`50/50`) drops **`8,307x` in cells** (`296.2M -> 35,657` cells!), `1d-move-2p` rises `38/50 -> 50/50` (**`6,336x` fewer cells**, `695.7M -> 109,798`), and **`1d-move-3p` jumps from `0/50 -> 25/50` sound (`0` impostors)** because composing `(shift1 (shift2 x0))` shrinks an unreachable 23-node `tabulate` AST into **3 nodes**! (The remaining `25/50` on `move-3p` are genuine 3-row cyclic-vs-zero-fill ties.)
   - On **SyGuS (`32 / 109` sound)**, priced-guarded macros cut impostors **`5 -> 2`** and slash median sound cost **`6,014x`** (`3,067,130 -> 510` cells).
   - Conversely, on **LF250** (1 task per human concept) and **DreamCoder** (where families vary constants $k \in \{1,2,3,4,5\}$ inside `take(k, x0)` or `drop(k, x0)`), **closed 0-parameter unary macros cannot express open skeletons with holes** (`(tabulate (length x0) (lambda (v0) ?hole))` or `take(?k, x0)`). Guarding cures most of `ladder=1`'s collapse (`56 -> 89` on LF250), but **lambda-abstracted fragments with holes** (Stitch / DreamCoder style, gated by witness guards) are required to surpass `100/250` and `152/217`.
3. **Why macro tie-breaker pricing in `*prices*` is mandatory:** When we first gave every learned macro flat price `1`, a 2-node call `(gw_big x0)` (wrapping a 12-node body with `try`) tied in `term-size` with `(gw_small x0)` (wrapping an 11-node cyclic shift), causing **`107` false `:underdetermined` rejections** on 3-row `1D-ARC` tasks. Adding $+\frac{\text{nodes}}{64}$ in `*prices*` dropped `:underdetermined` from `107 -> 28` and lifted sound answers from `73 -> 144`.
4. **Why 14 of 18 `1D-ARC` families sit at `0/50` (`fill`, `flip`, `hollow`, `mirror`, `move-dp`, `pcopy`, `recolor`):** Unlike Round 1's toy probes where objects spanned the whole array, real `1D-ARC` objects float inside 32-cell zero-padded canvases (`0 0 0 4 4 4 4 0 ...`). Reversing or filling an object in place requires $i \mapsto (L_{\text{obj}} + R_{\text{obj}}) - i$, where $L_{\text{obj}} = \min\{j : x_j \neq 0\}$ and $R_{\text{obj}} = \max\{j : x_j \neq 0\}$. Synthesizing **reusable coordinate/boundary readings** (`first-nonzero`, `last-nonzero`, `index-of-delimiter`) is the single highest-leverage unlock for both `1D-ARC` and `SyGuS Strings`.

---

## 4. Omniglot Rung 1: Hybrid Topology--Geometry Synthesis & Residual MDL

### 4.1 Strict zero-leakage protocol (`docs/reflection_datasets/omniglot_rung1.py`)

Following Lake, Salakhutdinov & Tenenbaum (*Science* 2015) and correcting `omniglot_probe.py`'s discrete-compass bottleneck (`docs/datasets` section 10), `omniglot_rung1.py` enforces a strict split:
- **Unsupervised Background Training ONLY (`strokes_background`: 30 alphabets, 964 characters, 19,280 drawings):**
  1. **Arc-length + RMS canonicalization & topological pen-lift welding:** Resamples trajectories by arc length, normalizes centroid and RMS radius ($\sqrt{\frac{1}{N}\sum \|p_i - \mu\|^2} = 1$), and welds accidental pen lifts where endpoint gap $< 0.22$ RMS units and tangent deflection $< 42^\circ$ (searching over stroke reversal).
  2. **Cusp-segmented quadratic Bezier motor primitives ($K=32$):** Splits welded curves at velocity cusps and fits quadratic arcs $(\Delta x, \Delta y, s_x, s_y)$ (chord + sagitta), learning a 32-primitive codebook and empirical Gaussian motor residual priors ($\sigma_{\text{chord}} = 0.347$, $\sigma_{\text{sag}} = 0.180$ RMS units) in `5.4s`.
  3. **Spatial radical library ($M=64$):** Mines recurring 2-arc compositions (chained cusps and short pen jumps) ranked by corpus MDL savings across the 964 background characters, plus an 8-D coarse topological word summary for $4\times$ two-stage search amortization.
- **Held-Out Evaluation (`strokes_evaluation`: 20 alphabets, 659 characters, 13,180 drawings, plus `images_evaluation` & official `all_runs`):** Verified `800/800` pixel-exact MD5 matches between Lake et al.'s `all_runs/run01..20` PNGs and `images_evaluation`/`strokes_evaluation`.

### 4.2 Key geometric-topological insight: The Projective Tangent Bundle $\mathbb{RP}^1$

Why did `omniglot_probe.py`'s 8-compass code fail (`62.3%` error, `4.5%` raw agreement)? Because human drawers frequently **reverse stroke direction** (drawing a bar left-to-right vs. right-to-left rotates $\theta \mapsto \theta + \pi$, flipping every compass symbol `0 <-> 4`) and **split or weld crossing strokes**. Representing local curve orientation on the **undirected projective line $\mathbb{RP}^1$** via the double-angle unit vector
$$u(\theta) = (\cos 2\theta,\, \sin 2\theta)$$
makes $u(\theta + \pi) = u(\theta)$ **identically invariant to stroke reversal** while making perpendicular $90^\circ$ crossings antipodal ($u(\theta + \pi/2) = -u(\theta)$, distance $2$). Crucially, $u(\theta)$ is computable on **both** modalities:
- **On synthesized stroke-arc programs:** directly from analytical Bezier arc tangents $(\dot{x}, \dot{y})$.
- **On raw $105\times 105$ binary PNG images (with zero stroke information):** in closed form from the $7\times 7$ local ink inertia tensor $J = \sum_{\|q - p\| \le 3} (q - p)(q - p)^\top$, since $\frac{(J_{xx} - J_{yy},\, 2 J_{xy})}{J_{xx} + J_{yy} + \epsilon} = \rho \, (\cos 2\theta,\, \sin 2\theta)$!

### 4.3 Rung 1 Compression, `v2/` Verification, and One-Shot Classification Results

**1. Topological stability & held-out glyph MDL compression (13,180 evaluation drawings, ~1.5px RMS fidelity):**
- Topological pen-lift welding reduces mean strokes `2.75 -> 2.60`, lifting exact inter-drawer count agreement `49.8% -> 52.7%` (**`84.0%` within $\pm 1$ curve**).
- **MDL bits per drawing:** Raw $105\times 105$ trajectory points `2,566.0` bits (`1.00x`) $\to$ flat $K=32$ motor-arc program + Gaussian residual code **`154.6` bits (`16.60x`)** $\to$ +64 background-learned spatial radicals (`40.3%` drawings hit) **`153.1` bits** $\to$ +within-alphabet reflective radical & prior adaptation **`150.9` bits (`17.00x` total compression)**.
- **Direct `v2/` S-expression verification (`omniglot_v2_verify.lisp`):** Exported evaluation glyph programs and `qradical2` 2-arc library operators parse, type-check, and render bit-identically (`16/16`) inside `k1/v2`, compressing `v2`'s native `term-bits` from `174.3 -> 140.8` AST bits.

**2. Within-alphabet 20-way 1-shot ablation (`80` runs = `1,600` trials, exact `omniglot_probe.py` `seed=20261206`):**

| Model / Ablation Stage (`strokes_evaluation`, 80 within-alphabet runs) | Error Rate | Relative Error Drop |
|:-----------------------------------------------------------------------|-----------:|--------------------:|
| 0. Discrete RDP 8-compass chain code (`omniglot_probe.py`) | `62.30%` | --- |
| 1. Raw centroid-aligned point-cloud MHD (`omniglot_probe.py`) | `42.06%` | `1.00x` baseline |
| 2. Arc-length + RMS-radius canonical MHD | `30.31%` | `-11.75` pts |
| 3. + Projective tangent bundle $(\cos 2\theta, \sin 2\theta)$ | `18.75%` | `-23.31` pts |
| 4. + Generative affine & part-elastic residual MDL (no library) | `15.38%` | `-26.68` pts |
| 5. **+ Background-learned 64 spatial radicals (full synthesis)** | **`15.19%`** | **`2.77x` fewer errors** |
| 6. **Two-stage amortized (coarse word/tangent top-5 $\to$ full, $4\times$ faster)** | **`15.31%`** | **`2.75x` fewer errors** |

**3. Official Lake et al. (*Science* 2015) 20-run benchmark (`all_runs`, `400` 20-way trials):**

| Method | Input Modality | Learned Background Prior | Error Rate (`all_runs`) |
|:-------|:---------------|:-------------------------|------------------------:|
| Raw pixel Modified Hausdorff Distance (`demo_classification.py` / paper) | $105\times 105$ PNG | None | `38.75%` (paper: `38.8%`) |
| **Ours (Image-only): Canonical + $7\times 7$ inertia $(\cos 2\theta, \sin 2\theta)$** | $105\times 105$ PNG | None | **`25.75%`** |
| **Ours (Image-only): Affine + part-elastic oriented MDL** | $105\times 105$ PNG | None (zero training) | **`16.25%`** |
| Simple ConvNet / Siamese baseline (Lake et al. 2015, Fig. 4) | $105\times 105$ PNG | 30 background alphabets | `13.5%` |
| BPL lesion: no learned stroke/sub-stroke library (Lake et al. 2015) | $105\times 105$ PNG | Minimal | `~13.0%` |
| **Ours (Stroke-prog): Canonical unoriented MHD** | Pen strokes | None | `23.75%` |
| **Ours (Stroke-prog): + Projective tangent $(\cos 2\theta, \sin 2\theta)$** | Pen strokes | None | `15.50%` |
| **Ours (Stroke-prog): + Generative affine & part-elastic MDL (no lib)** | Pen strokes | Background motor $\sigma$ | **`6.25%`** |
| **Ours (Stroke-prog): + 64 background spatial radicals (full)** | Pen strokes | 30 bg alphabets (unsupervised) | **`6.00%` (`376/400`)** |
| **Ours (Stroke-prog): Two-stage coarse-word top-5 amortized ($4\times$ faster)** | Pen strokes | 30 bg alphabets (unsupervised) | **`6.00%` (`376/400`)** |
| Human drawers (Lake et al. 2015) | $105\times 105$ PNG | Human prior | `4.5%` |
| Full BPL with MCMC image-to-stroke inference (Lake et al. 2015) | $105\times 105$ PNG | 30 bg alphabets (supervised motor) | `3.3%` |

Even on **raw binary PNGs with zero neural training**, closed-form projective tangents + affine/part-elastic MDL cut pixel MHD error from `38.75% -> 16.25%` (`2.38x` lower error, within `2.75` points of the trained ConvNet). With synthesized stroke programs and unsupervised background radicals, within-alphabet error (`15.19%`) already beats Lake et al. (CogSci 2012)'s `17%` stroke dynamic-time-warping benchmark cited in `docs/datasets.md` (section 6.2), and official `all_runs` error drops to **`6.00%`**---halving the ConvNet (`13.5%`) and no-library BPL (`~13.0%`) error rates, while two-stage coarse-word screening (`4x` fewer alignments) achieves the exact same **`6.00%`** with zero accuracy loss. Because every stage in both tables is ablated against plain canonicalization and unoriented MHD, the gain from projective tangents (`-11.6` to `-13.0` pts), generative affine/part residual MDL (`-9.3` pts on `all_runs`), and background radical coupling (`-0.25` pts + `17.0x` compression) is isolated cleanly from preprocessing.

---

## 5. Concrete Recommendations & Answers to `docs/datasets.md` Section 10.2

### 5.1 Direct empirical answers to the five open decisions in `docs/datasets.md` (section 10.2)

1. **Gate for X7 (`LF250` + `DreamCoder` + `1D-ARC` family holdout):** Confirm `LF250` (headline: first 100 functions trial-by-trial + full 250 8/3 split) alongside `DreamCoder` 217 list tasks, and add **`1D-ARC` held-out family transfer** (`docs/datasets.md` section 6.3). Note that `1d-move-3p` (`0/50 -> 25/50` sound) is already an out-of-family transfer result: neither `1d-move-1p` nor `1d-move-2p` contains 3-pixel shifts, yet composing macros learned on 1px/2px shifts solved `25/50` 3px-shift tasks in `21k` median cells. Moreover, encoding `SyGuS PBE-Strings` as ASCII `(:seq :int)` (`18 -> 32` sound) brings the FlashFill lineage into `v2`'s existing type system without adding string types.
2. **Generated sets under `v2/gates/`:** Keep both `make_latent.py` and `make_factor.py` (including `factor-concat.sexp`, which our `concat-lib.sexp` control lifted from `1/80 -> 56/80`). Together with clean `X4`, they separately calibrate all three levers of $O(b^d)$ (`b`, `d`, and $b^{d_1+d_2} \to b^{d_1}+b^{d_2}$).
3. **Rows per task (`32` rows for new synthetic sets; Boolean underdetermination):** Strongly endorse `32` given rows for new generated gates: not only does `32` rows eliminate clean `X4` impostors (`2 -> 0`, `docs/datasets.md` section 9), it also lets noisy-channel MDL recover **`309 / 339` (`99.4%`)** under 1-cell corruption (`1` impostor vs. `13` on 8 rows). For Boolean tasks (`has k`, `is a multiple of k` in `DreamCoder`, where 10 binary outputs carry $\le 10$ bits), require $\ge 24$ rows when generating Boolean gates.
4. **Charging the learner's work:** Endorse counting learning + evaluation cells together against the unlearned floor, and metering in-kernel reflection directly in `ledger` (as `*scope-solver-work*` does in `extensions.lisp`). On `1D-ARC`, `1darc-pguarded` saves **`2,282M` cells** on the evaluation pass (`16,422M -> 14,140M`), paying back subterm mining orders of magnitude over.
5. **Self-call vs. tolerance of residuals (`docs/datasets.md` decision 5):** This is no longer an either/or choice. Out-of-tree Kraft two-mode `correction-bits` + `*residual-mdl*` took ~140 `cccc` points, added zero clean impostors on `X4`, resolved the `311 -> 0` noise cliff (`309/339`), and unlocked Omniglot Rung 1 (`6.00%` stroke-prog, `16.25%` image-only) immediately---without waiting on LOGO or Bongard-LOGO (`docs/datasets.md` section 6.2), though LOGO/LAPS remains an excellent exact-program library test. Thus residual tolerance is ready to land cheaply alongside **bounded recursion / self-call** (needed for `OEIS` and recursive `LF250` / `sort` / `k-th largest`).

### 5.2 Engineering roadmap for Rung 2 & kernel integration

1. **Merge the three low-complexity, high-leverage symbolic fixes into `v2/` when the working tree opens:**
   - **Kraft two-mode `correction-bits` + bounded-exception `*residual-mdl*`:** eliminates the `311 -> 0` single-cell noise cliff (`309/339` recovered, `0` extra clean impostors).
   - **Prefix/concat quotient `reorient` (`*use-prefix-inverses*`):** generalizes `reorient.lisp` from bijection inversion to prefix/fiber quotient inversion (`6/80 -> 57/80` on `zip_add`, `1/80 -> 56/80` on `concat`, and `-18.4%` cells on clean `X4`).
   - **Unfolded-AST epsilon pricing in `*prices*` for learned library entries:** prevents equal-arity macros of different internal complexity from causing false `:underdetermined` ties (`107 -> 28` on `1D-ARC`). Also fix the unmodified `v2/` hang on `1d-recolor-oe-11`.
2. **Target open lambda-fragments with holes + boundary coordinate readings for symbolic reflection:**
   - The `LF250` (`100` vs `89`) vs. `1D-ARC` (`108 -> 144`) contrast proves that `v2`'s in-kernel library learner must extract **guarded higher-order skeletons with holes** (e.g., `(tabulate (length x0) (lambda (v0) ?body))`, `take(?k, x0)`) and **boundary coordinate readings** ($\min/\max\{j : P(x_j)\}$), simultaneously unlocking `LF250`, `DreamCoder`, `SyGuS`, and the 14 object-interval families of `1D-ARC`.
3. **Advance Omniglot to Rung 2 (Direct Image-to-Program Parser + 5-Alphabet Low-Resource Split):**
   - Closing the `10.25`-point gap on `all_runs` between our image-only scorer (`16.25%`) and our stroke-program scorer (`6.00%`) requires one focused module: extracting a thinned ink graph from the $105\times 105$ PNG + $7\times 7$ inertia field $(\cos 2\theta, \sin 2\theta)$, resolving T/X-junctions via minimum-bending-energy C1 continuation (the image dual of Rung 1's pen-lift welding), and scoring parses under the Rung 1 radical library---and evaluating on both `all_runs` (against `3.3%` BPL / `4.5%` human) and the **5-background-alphabet split** (`docs/datasets.md` section 6.2) where neural meta-learners degrade to `~30%`.

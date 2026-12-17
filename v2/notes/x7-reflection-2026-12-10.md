# Experiment and Gate X7: Reflection, Replay, the Problem Memo, and Minton Utility (10 December 2026)

This note records the design, rulings, implementation, and 12-arm orthogonal ablation measurements for Gate X7 (`../docs/plan_v2c.md` §7.2 step 1, §7.4, §10 Risk 5, §11.2 X7; `../docs/claim_c_phase3_4_second_audit.md` §§4.2–4.5, §8, §10 D5/D9).

## Rulings before building

Three questions were put before completing X7:

1. **Experimental subsystems already in `v2/`** (`wake.lisp` with `*use-wake*` off, X9's `wl-refine` / `find-space-map` / `discover-operator-analogies`, and the Phase 2 chart switches `*use-clique-cuts*` and `*use-dual-charts*`): *"Keep them in tree for now. We need to run ablations later."*
2. **The official task suite for `gates/x7.lisp`** — (a) whole-family-holdout public benchmarks, (b) a multi-route lifted library battery with the 51-function library in scope, or (c) both: *"c - both."*
3. **Replacing the `< (problem-root-n p) 8` row-count cutoff on macro-expanded quotient conditionals in `offer` (`synth.lisp`) with a principled Kraft evidence-margin guard**: *"Yes - test this."*

## What was built

### 1. Principled two-mode Kraft evidence guard on macro-expanded conditionals (`synth.lisp`)

In `offer`, a conditional `(if g a b)` synthesized on a quotient space whose leaves are composite projections (`(> (term-size (car lf)) 1)`) can macro-expand a multi-node reading into multiple branches without paying per-branch search-order enumeration cost. An earlier `< (problem-root-n p) 8` threshold had straddled 3-row `1D-ARC` and 8-row Stage-2 tasks by row count.

`macro-conditional-supported-p` replaces that row-count threshold with a 1-bit two-mode Kraft union bound requiring `*min-macro-conditional-evidence*` (`16` bits) of net compression over independent task examples under at least one of two prefix-free codes:

- **Mode 0 (search-order code):** `1` mode bit plus `1 + log2(alternatives)` bits locally when the problem is either a deduplicated projected quotient (`(problem-projected p)`) or not under an exploded position space (`(not (has-exploded-ancestor-p p))`), so uncollapsed repeated background cells on raw position spaces never inflate local evidence.
- **Mode 1 (expanded syntax code):** `1` mode bit plus full `codec.lisp` `name-bits` of the expanded term (plus enclosing construct spine nodes) at `(problem-root p)` against `(problem-baseline (problem-root p))`.

On 3-row `1d-move-2p-dp` tasks (`1D-ARC`), spurious 28–44-node double-expanded conditionals have `4.4–9.8` bits locally and `-150` to `-5` bits in full root `codec.lisp` syntax (`0/9` accepted). On 8-row Stage-2 interval fills, local search-order evidence is `40–49` bits; on 32-row `C2-HOLLOW` tasks whose quotient collapses to 3 groups (`1.2` bits locally), full root `codec.lisp` compression is `+445` to `+639` bits (`15/20` solved, recovering all 5 tasks that local quotient evidence alone had refused).

### 2. First-class Step-1 solution replay decoupled from chart transfer (`reflect.lisp`, `synth.lisp`)

Per `plan_v2c.md` §7.2 step 1 and second audit §4.3 / D5:

- `reflect-replay` (`reflect.lisp`) harvests parameter-anonymized root solutions from `:SUBTERMS` (`(:term T)` cells), canonicalizes them on deterministic probe inputs (`probe-canonicalize`), and installs them by return type in `(kernel-replay-programs *kernel*)`.
- `replay-route` (`:replay` in `*route-names*`, `synth.lisp`) runs at root problems when `*use-replay*` is `t`, injecting type-compatible root arguments via `injective-place-bindings`, metering row-0-first fast-fail evaluation to `:replay`, offering every active-scope fit through `offer` (preserving smallest-first ordering), and recording same-size rivals in `(search-alternates *search*)`.
- When `*use-replay*` is `nil` (`struct-noreplay` arm), `replay-route` is disabled **and** `determining-chart-level1`, `scalar-landmark-classes`, and `reflected-chart-classes` reject exact-target (`count = 1` or `col= target`) shortcuts so multi-column quotient/landmark chart transfer is measured strictly without replay leakage.

### 3. Canonical row-order-invariant Problem Memo (`synth.lisp`, `task.lisp`)

Per `plan_v2c.md` §7.4 #1:

- `canonical-problem-row-order` and `build-problem-memo-key` canonicalize target-bearing problems `(target, leaf-cols, leaf-specs, type, active-scope)` up to row permutation under `canonical-cell<`, charging exact `n * (1 + |leaves|)` cells to `:memo`.
- `templatize-by-leaves` and `instantiate-by-leaves` serialize solutions (including composite projected leaves and same-size rivals) via positional `%M0..%Mk` placeholders and re-verify every hit with `satisfies-p`.
- Controlled by `*use-problem-memo*`: `nil` (off in isolated single-task cold benchmarks), `:task` (shared across sibling routes and `hold-back` subspaces within one `solve-task`), or `t` (shared across jobs in `(kernel-problem-memo *kernel*)`, capped at `*max-problem-memo-entries* = 32,768`).

### 4. Orthogonal derivation-space count couplings (`reflect.lisp`, `synth.lisp`)

- `reflect-policy` (`reflect.lisp`) computes three count structures from the two-space derivation record (`:PROBLEMS` and `:STEPS`) and `:SUBTERMS`:
  1. Simon–Kadane route multipliers (`policy-route-multiplier`), applied strictly to target-less speculative routes (`:fold` without prefix endomaps, `:select`, and per-function `(:aggregate F)`), leaving target-determined and witness-gated routes (`:tabulate`, `:aligned`, `:where`, `:scan`, `:index`, `:pullback`, prefix `:fold`, `:project`) unpenalized (`1x`) so whole-family holdout never starves structural decompositions. While confirming an ahead-of-size fit larger than `*max-size*`, `effective-route-cost` compares smaller-bound rival routes at unpenalized raw cost (`1x`) so large decode/inverse fits cannot starve compact folds (`ec067`).
  2. Per-path operator scope vectors `(:ops . path)` and `:seen-scope`, coupled to `order-library-by-counts` in `new-shared-bank`, `order-ops-for-problem` in early comparison, and two-pass enumeration deferral (`scope-deferring-p`) when `*library*` is non-empty (`*use-scope-order*`).
  3. Operator application counts `:name-counts` via `names-used`, read automatically by `use-prices` under `*price-by-names* = :use`.

### 5. Minton per-item `(saved - spent)` utility accounting and eviction (`synth.lisp`, `task.lisp`)

Per `plan_v2c.md` §7.4 #3 and §10 Risk 5:

- Every reflected reading, landmark expansion (`eval-entry-classes`, `expanded-landmark-classes`, `scalar-landmark-classes`), chart reading hit, and `learned-skeleton-route` candidate meters its evaluation cells into `(search-item-spent *search*)` and tags produced terms in `(search-item-sources *search*)`.
- At the end of `solve-task`, `commit-minton-utility` updates `(kernel-item-utility *kernel*)` (`trials`, `wins`, `spent`, `saved`), crediting counterfactual search savings to items appearing along the accepted `:solved` AST and evicting any item whose cumulative net utility `saved - spent` falls below `-*minton-grace-cells*` (`-500,000` cells) after `*minton-min-trials*` (`32` task evaluations).

## Measured 12-arm orthogonal ablation (`make x7`, `gates/results/x7.txt`)

`gates/x7.lisp` evaluates 12 arms across 5 suites with unified **`Total Cells = Learn + Search`** (every reflection pass and cross-job memo canonicalization is metered and added to `learn cells`), strict whole-family holdout (leave-family-out, zero family overlap between train and test folds) on `lifted`, `eclist`, and `1darc-xfer`, 5-fold holdout on `lf250`, and zero domain ASTs in the harness (`gates/make-x7-tasks.py`).

### Suite 1: `replay` — Positive control (12 train $\to$ 12 fresh-draw/permuted test, 51 library ops, 10M budget)

| Arm | Sound | Imp | Undet | Unsolv | Search cells | Learn cells | Total cells | vs `cold-p4` | Mutual spd |
|:----|------:|----:|------:|-------:|-------------:|------------:|------------:|-------------:|-----------:|
| `cold-p1` | 10 | 0 | 0 | 2 | 30,513,232 | 0 | 30,513,232 | +1.6% | 0.95x |
| `cold-p4` | 10 | 0 | 0 | 2 | 30,020,650 | 0 | 30,020,650 | 0.0% | 1.00x |
| `memo` | 10 | 0 | 0 | 2 | 29,158,333 | 204 | 29,158,537 | -2.9% | 1.09x |
| `replay` | 10 | 0 | 0 | 2 | 23,975,495 | 5,180 | 23,980,675 | **-20.1%** | **2.52x** |
| `replay+memo` | 10 | 0 | 0 | 2 | 23,973,584 | 5,384 | 23,978,968 | **-20.1%** | **2.52x** |
| `counts-all` | 10 | 0 | 0 | 2 | 29,348,501 | 1,521 | 29,350,022 | -2.2% | 1.07x |
| `struct-noreplay` | 10 | 0 | 0 | 2 | 29,348,501 | 4,033 | 29,352,534 | -2.2% | 1.07x |
| `full` | 10 | 0 | 0 | 2 | 23,973,594 | 9,417 | 23,983,011 | **-20.1%** | **2.52x** |

### Suite 2: `lifted` — Multi-route 51-operator lifted battery (120 tasks, 12 families, 6-fold leave-family-out, 15M budget)

| Arm | Sound | Imp | Undet | Unsolv | Search cells | Learn cells | Total cells | vs `cold-p4` | Mutual spd |
|:----|------:|----:|------:|-------:|-------------:|------------:|------------:|-------------:|-----------:|
| `cold-p1` | 99 | 2 | 5 | 14 | 368,717,416 | 0 | 368,717,416 | +12.6% | 0.82x |
| `cold-p4` | 101 | 2 | 5 | 12 | 327,597,696 | 0 | 327,597,696 | 0.0% | 1.00x |
| `memo` | 101 | 2 | 5 | 12 | 327,629,072 | 11,400 | 327,640,472 | +0.0% | 1.00x |
| `replay` | 101 | 2 | 5 | 12 | 321,090,766 | 377,894 | 321,468,660 | -1.9% | 1.06x |
| `op-order` | 101 | 3 | 4 | 12 | 324,098,177 | 71,710 | 324,169,887 | -1.0% | 1.04x |
| `name-price` | 96 | 1 | 5 | 18 | 363,359,409 | 71,710 | 363,431,119 | +10.9% | 1.02x |
| `route-policy` | 101 | 2 | 5 | 12 | 319,689,485 | 71,710 | 319,761,195 | -2.4% | 1.08x |
| `counts-all` | 101 | 3 | 4 | 12 | 313,101,075 | 71,710 | 313,172,785 | **-4.4%** | **1.17x** |
| `struct-noreplay` | **103** | 3 | 3 | 11 | 275,697,445 | 461,122 | 276,158,567 | **-15.7%** | **1.38x** |
| `full-nominton` | **103** | 3 | 3 | 11 | 271,379,645 | 850,416 | 272,230,061 | **-16.9%** | **1.46x** |
| `full` | **103** | 3 | 3 | 11 | 271,379,645 | 850,416 | 272,230,061 | **-16.9%** | **1.46x** |

Every layer contributes additively under strict whole-family holdout: operator-scope ordering (`-1.0%`, `1.04x`), Simon–Kadane route policy (`-2.4%`, `1.08x`), combined counts (`-4.4%`, `1.17x`), cross-family chart/skeleton transfer with replay disabled (`struct-noreplay`: `+2` sound tasks, `-15.7%`, `1.38x`), and full reflection (`+2` sound tasks, `-16.9%` total cells after paying all `850,416` learning cells, `1.46x` mutual speedup).

### Suite 3: `eclist` — DreamCoder list tasks (217 tasks, 56 families, 6-fold leave-family-out, `*library* = '()`, 50M budget)

| Arm | Sound | Imp | Undet | Unsolv | Search cells | Learn cells | Total cells | vs `cold-p4` | Mutual spd |
|:----|------:|----:|------:|-------:|-------------:|------------:|------------:|-------------:|-----------:|
| `cold-p1` | 169 | 7 | 14 | 27 | 1,461,561,807 | 0 | 1,461,561,807 | +8.6% | 0.69x |
| `cold-p4` | 170 | 7 | 14 | 26 | 1,346,432,935 | 0 | 1,346,432,935 | 0.0% | 1.00x |
| `memo` | 170 | 7 | 14 | 26 | 1,345,620,795 | 17,700 | 1,345,638,495 | -0.1% | 1.00x |
| `route-policy` | 170 | 7 | 14 | 26 | 1,343,644,073 | 168,815 | 1,343,812,888 | -0.2% | 1.03x |
| `counts-all` | 170 | 7 | 14 | 26 | 1,343,644,076 | 168,815 | 1,343,812,891 | -0.2% | 1.03x |
| `full` | 170 | 7 | 14 | 26 | 1,353,727,355 | 528,207 | 1,354,255,562 | +0.6% | 0.99x |

With no library in scope and all 56 families held out one whole family at a time, `counts-all` and `full` preserve all `170` sound programs and `7` impostors with zero regressions and `< 0.6%` overhead across `1.35B` cells.

### Suite 4: `lf250` — List Function 250 (250 distinct functions, 5-fold holdout, `*library* = '()`, 50M budget)

| Arm | Sound | Imp | Undet | Unsolv | Search cells | Learn cells | Total cells | vs `cold-p4` | Mutual spd | Evicted |
|:----|------:|----:|------:|-------:|-------------:|------------:|------------:|-------------:|-----------:|--------:|
| `cold-p1` | 122 | 6 | 3 | 119 | 6,664,977,607 | 0 | 6,664,977,607 | +4.2% | 0.77x | — |
| `cold-p4` | 126 | 6 | 4 | 114 | 6,397,844,870 | 0 | 6,397,844,870 | 0.0% | 1.00x | — |
| `counts-all` | 127 | 7 | 4 | 112 | 6,419,769,760 | 295,672 | 6,420,065,432 | +0.3% | 1.01x | — |
| `struct-noreplay` | **127** | 7 | 4 | 112 | 6,346,578,677 | 474,785 | 6,347,053,462 | **-0.8%** | **1.09x** | 10 |
| `full-nominton` | **128** | 7 | 4 | 111 | 6,291,317,881 | 685,514 | 6,292,003,395 | **-1.7%** | **1.10x** | — |
| `full` | **127** | 7 | 4 | 112 | 6,335,116,827 | 685,514 | 6,335,802,341 | **-1.0%** | **1.10x** | 10 |

Where the second audit (§4.4) had noted a `+1.6%` unused-landmark tax on `LF250`, `full` now delivers **`-1.0%` fewer total cells (`-62.0M` cells saved, `1.10x` mutual speedup)** and **`+1` sound task (`126 -> 127`; `128` without Minton)** while evicting 10 negative-utility items across folds.

### Suite 5: `1darc-xfer` — Unseeded Stage-1 boundary synthesis $\to$ `1D-ARC` (900 tasks, 6-fold LFO, `*library* = '()`, 20M budget)

Stage-1 solves `37/40` unseeded pure-I/O boundary-index tasks (`19,738,930` search cells, zero domain ASTs), reflects landmarks and skeletons once (`9,270` reflection cells), and evaluates all 900 `1D-ARC` tasks including the sibling-family generality check (`fam>=90`: program fits all given and held-out rows of $\ge 90\%$ of the 50 tasks in its `1D-ARC` family):

| Arm | Sound | Imp | Undet | Unsolv | Search cells | Learn cells | Total cells | vs `cold-p4` | `fam>=90` | Evicted |
|:----|------:|----:|------:|-------:|-------------:|------------:|------------:|-------------:|----------:|--------:|
| `cold-p1` | 174 | 27 | 15 | 684 | 14,301,377,735 | 0 | 14,301,377,735 | +2.3% | 153 | — |
| `cold-p4` | 178 | 28 | 28 | 666 | 13,973,054,447 | 0 | 13,973,054,447 | 0.0% | 156 | — |
| `replay` | 178 | 28 | 28 | 666 | 13,973,054,447 | 1,939 | 13,973,056,386 | +0.0% | 156 | — |
| `counts-all` | 178 | 29 | 28 | 665 | 13,973,351,989 | 3,957 | 13,973,355,946 | +0.0% | 156 | — |
| `struct-noreplay` | **194** | **23** | 54 | 629 | 13,376,697,414 | 7,331 | 13,376,704,745 | **-4.3%** | **177** | 23 |
| `full-nominton` | **195** | **21** | 56 | 628 | 13,381,993,550 | 9,270 | 13,382,002,820 | **-4.2%** | **177** | — |
| `full` | **194** | **23** | 54 | 629 | 13,376,940,987 | 9,270 | 13,376,950,257 | **-4.3%** | **176** | 23 |

Decoupling `:replay` from `:chart` (`struct-noreplay`) confirms that the entire `1D-ARC` transfer gain comes from genuine cross-family landmark and skeleton structure rather than exact-target replay: `+16` sound tasks (`178 -> 194`), **`+20` to `+21` sibling-family-general programs (`156 -> 176/177`)**, `-5` fewer impostors (`28 -> 23`), and **`-596.1M` fewer total cells (`-4.3%`, beating `full-nominton` by `-5.1M` cells via `[ev:23]`; `-576.4M` net even after subtracting the full one-time `19.7M` Stage-1 synthesis cost)**, while Minton evicts 23 unused items across the 6 folds.

### Why `name-price` (`*price-by-names* = :use`) stays off by default

Pricing fits by reflected `:name-counts` (`name-price`) cuts impostors sharply across every suite (`7 -> 1` on `eclist`, `6 -> 0` on `lf250`, `28 -> 25` on `1darc-xfer`, `2 -> 1` on `lifted`), confirming `notes/naming.md` with derivation-space counts. On 3-to-10-row tasks it also refuses 2–14 sound programs whose syntax code exceeds the short output column baseline, so by the stop-rule `*price-by-names*` remains `nil` by default and available as a measurement switch.

## Complexity cost (`../measure_complexity.sh v2/`)

Across all 22 `.lisp` files in `v2/` (including `wake.lisp` at `511` points, kept in-tree per ruling 1), `../measure_complexity.sh v2/` reports **`mean_sum = 4,381` points** and **`max = 55`** (`3,870` points excluding `wake.lisp`): `synth.lisp` is `1,829` (max `50`), `store.lisp` `364` (max `55`), `reflect.lisp` `345` (max `20`), `vocab.lisp` `213` (max `42`), `reorient.lisp` `181` (max `25`), `terms.lisp` `146`, `task.lisp` `121`, `values.lisp` `112`, `law.lisp` `109`, `laws.lisp` `108`, `codec.lisp` `85`, `record.lisp` `62`, `probe.lisp` `54`, `eval.lisp` `53`, `ops.lisp` `53`, `ledger.lisp` `14`, `evidence.lisp` `12`, `kernel.lisp` `6`, `library.lisp` `6`.

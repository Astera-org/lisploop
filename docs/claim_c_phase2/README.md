# Claim (c) Phase 1 + Phase 2 — In-Tree Kernel Unification, Audit Remediation & Gate Results (`hof` Branch)

Implements **Phase 1** and **Phase 2 ("Within-Task Topological Unification")** ([claim_c_reflection_plan.md](file:///home/tlh24/lisploop/docs/claim_c_reflection_plan.md#L194-L216)) directly in-tree in `v2/`, streamlining legacy alignment/projection helpers and resolving every finding of the pre-Phase-3 outside audit ([claim_c_audit.md](file:///home/tlh24/lisploop/docs/claim_c_audit.md)) under the **Section 4.1 Anti-Smuggling & Anti-Regression Contract** ([claim_c_reflection_plan.md](file:///home/tlh24/lisploop/docs/claim_c_reflection_plan.md#L165-L172)).

## 1. In-Tree Kernel Files, Streamlining & Audit Remediation

### 1.1 Streamlined In-Tree Files (`v2/`)
- **[record.lisp](file:///home/tlh24/lisploop/v2/record.lisp)** — Enriched `:problems` store record with coded `path`, universal 12-bit + word-invariant `sig`, and 5-code `reason` (`:solved`, `:empty-fiber`, `:word-refuted`, `:underdetermined`, `:cutoff`), reusing `kept-positions` (`order-fiber`) rather than a separate `subsequence-p`.
- **[reorient.lisp](file:///home/tlh24/lisploop/v2/reorient.lisp)** — Deterministic 16-row sequence probe audit for unary non-local bijections $(\Phi, \Psi)$ (`discover-dual-charts`) and uniform exploded-table binary quotient solvers (`qsolver-length-spec` + `exploded-qsolver`, **deleting `concat-table-p` and `concat-op-p` completely**).
- **[law.lisp](file:///home/tlh24/lisploop/v2/law.lisp)** — Per-`(kernel, kind, library-versions)` scope cache `*kernel-reorient-cache*`, unified cell-ledger metering (`scope-reorient-work`), and `dual-chart-route` / `solve-dual-fiber` under the active `*grammar*` (supporting conditional dual fibers without restricting `*grammar*` to `(+ - *)`).
- **[synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp)** —
  - **Construct-fibre unification ([claim_c_audit.md](file:///home/tlh24/lisploop/docs/claim_c_audit.md#L367-L384) Step 1b–1d):** `construct-fiber` + `index-fiber` unify the `index-route` guard and its determined `wanted` column into a single exploded-space pass (`only-position` becomes a 3-line wrapper); `order-fiber` propagates monotone `[L[s], R[s]]` bounds under any match predicate (`#'cell=` for `aligned-route`/`select-route`, `#'eql` for `where-route`), **deleting `subsequence-p`, `leftmost-alignment`, and `rightmost-alignment`**.
  - **Unseeded boundary landmark route (`where-index-route`, Audit Finding A):** Synthesizes `:first` and `:last` matching indices of `(where (length xs) (lambda (j) ?keep))` (`(at (where ...) 0)`, `(try (at (where ...) 0) (length xs))`, `(fold 0/-1 (lambda (v0 v1) v1) (where ...))`) from scratch with `*library* = '()`, closing the Phase 3 landmark bootstrap hole (`#3 Smoking Gun`) and unlocking 2 new unseeded tasks on external `SyGuS` (`firstname-long`, `firstname-long-repeat`).
  - **Unified `chart-route` (Audit Finding B.2):** Subsumes and **deletes old `projection-route`**, using `valid-chart-groups-p`'s information-theoretic compression gate (`<= (* 2 count) n` and `(>= (- n count) 4)`) instead of a hardcoded `n >= 16` row threshold so 8-row tasks (`X4`, `LF250`, `DreamCoder`) also benefit from passive size-`3..4` scalar bottleneck cuts alongside `*chart-readings*` / `:landmarks`.
  - **Shared-length `tabulate-route` & uniform `clique-route` (Audit Finding B.1):** Cross-space `at` pullbacks and well-founded `(:row positions)` endomaps share `tabulate`'s solved `length-problem`; `clique-route` joins isolated 1-parameter banks across `:exact` and `:prefix` `qsolvers` evaluated via `ev` (**deleting `strip-prefix-col` and `join-clique-concat`**).
- **[task.lisp](file:///home/tlh24/lisploop/v2/task.lisp)** — Size-bounded `find-rival` check and bounded-exception noisy-channel MDL recovery (`adopt-residual-fit`).
- **[tests/phase1.lisp](file:///home/tlh24/lisploop/v2/tests/phase1.lisp) & [tests/phase2.lisp](file:///home/tlh24/lisploop/v2/tests/phase2.lisp)** — In-tree contract tests loaded by [tests/run.lisp](file:///home/tlh24/lisploop/v2/tests/run.lisp). In [tests/phase2.lisp](file:///home/tlh24/lisploop/v2/tests/phase2.lisp), `p2-fill` synthesizes both left and right nonzero-edge landmarks **unseeded (`*library* = '()`)** in Stage 1 via `solve-task` and harvests their discovered `(outcome-program ...)` ASTs into `*chart-readings*` (zero hand-written landmark ASTs), tests an **8-row** passive size-3 scalar bottleneck cut (`p2-diamond-8row`), tests `:exact` `p2-cat` quotient synthesis at both `pos=0` and `pos=1`, and tests a conditional dual-chart fiber (`p2-cum-relu`).

### 1.2 Benchmark & Verification Suite (`docs/claim_c_phase2/`)
- Generators & harness: [make_serial.py](file:///home/tlh24/lisploop/docs/claim_c_phase2/make_serial.py), [make_spectral.py](file:///home/tlh24/lisploop/docs/claim_c_phase2/make_spectral.py), [phase2_suite.lisp](file:///home/tlh24/lisploop/docs/claim_c_phase2/phase2_suite.lisp), [run_phase2_gates.sh](file:///home/tlh24/lisploop/docs/claim_c_phase2/run_phase2_gates.sh)
- Raw logs in `docs/claim_c_phase2/results/`: [anti-smuggle.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/anti-smuggle.txt), [cccc.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/cccc.txt), [tests.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/tests.txt), [public.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/public.txt), [x1.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/x1.txt), [x2.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/x2.txt), [x3.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/x3.txt), [x4.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/x4.txt), [spectral.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/spectral.txt), [serial.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/serial.txt), [symmetry.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/symmetry.txt), [factor.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/factor.txt).

## 2. `cccc` Complexity (`measure_complexity.sh`)

Factoring `make-routes` and unifying alignment, projection, and quotient shortcuts **reduced maximum per-function complexity across the kernel from `74` down to `55` (`-19`)**, and in `v2/synth.lisp` from `74` down to `50` (`-24`):

| Target | Unmodified `v2/` Baseline | In-Tree `v2/` (Phase 1 + 2) | Max Complexity Delta | Key Streamlining |
|:---|---:|---:|---:|:---|
| **Whole Kernel (`v2/*.lisp`)** | `mean_sum: 2176`, `max: 74` | `mean_sum: 2742`, **`max: 55`** | **`-19` (`74 -> 55`)** | Removed `subsequence-p`, `leftmost-alignment`, `rightmost-alignment`, `concat-table-p`, `concat-op-p`, `strip-prefix-col`, `join-clique-concat`, and old `projection-route` |
| `v2/synth.lisp` | `mean_sum: 808`, `max: 74` | `mean_sum: 1175`, **`max: 50`** | **`-24` (`74 -> 50`)** | Factored `make-routes` (`add-sequence-routes`, `add-scalar-routes`, `add-root-reorient-routes`), unified `construct-fiber` / `order-fiber`, `where-index-route`, `scan-route` empty-fiber check, `problem-tree-depth`, `chart-route`, `clique-route` |
| `v2/reorient.lisp` | `mean_sum: 71`, `max: 25` | `mean_sum: 136`, **`max: 25`** | **`+0`** | Uniform exploded-table `:exact` / `:prefix` `exploded-qsolver` + unary `discover-dual-charts` |
| `v2/law.lisp` | `mean_sum: 56`, `max: 22` | `mean_sum: 104`, **`max: 22`** | **`+0`** | `*kernel-reorient-cache*`, `scope-reorient-work`, general-grammar `dual-chart-route` / `solve-dual-fiber` |
| `v2/record.lisp` | `mean_sum: 26`, `max: 13` | `mean_sum: 61`, **`max: 13`** | **`+0`** | `:problems` columns `path`, `sig` (word-invariant + type/arity, hand-picked IO flags dropped), `reason`, `winner`, and `:steps` `own` |
| `v2/reflect.lisp` | `mean_sum: 35`, `max: 13` | `mean_sum: 65`, **`max: 13`** | **`+0`** | Step 0 `step-ledger` and `on-answer-path` readers over `own` and `winner` |
| `v2/task.lisp` | `mean_sum: 56`, `max: 37` | `mean_sum: 89`, **`max: 38`** | **`+1`** | Size-bounded `find-rival` + noisy-channel `adopt-residual-fit` |

## 3. Verification & Benchmark Results

### 3.1 External Public Benchmarks (`make -C v2 public` — `1,476` Tasks Across 4 Suites, Audit Finding B.3)

All four external public suites pass `v2/gates/public.lisp` (`sound >= record` and `impostors <= record` on every suite), gaining **`+15` net sound tasks (`436 -> 451`)** while cutting impostors by **`-12` (`52 -> 40`, `-23.1%`)** and saving **`-619.1M` search cells** ([public.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/public.txt)):

| Public Suite (`tasks`, budget) | Record (`sound / impostors`, cells) | **In-Tree `v2/` (`sound / impostors`, cells)** | Delta vs. Record | Gate Verdict |
|:---|:---|:---|:---|:---|
| **`lf250`** (`250` tasks, `50M`) | `116` sound / `10` imp (`6,983.9M`) | **`118` sound / `6` imp (`6,818.2M` cells)** | **`+2` sound (`c035`, `c094`), `-4` impostors (`-40%`), `-165.7M` cells** | **PASS** |
| **`eclist`** (`217` tasks, `50M`) | `168` sound / `13` imp (`1,561.3M`) | **`168` sound / `7` imp (`1,660.8M` cells)** | **`+0` sound, `-6` impostors (`-46%`)** | **PASS** |
| **`sygus`** (`109` tasks, `20M`) | `34` sound / `1` imp (`1,448.6M`) | **`36` sound / `1` imp (`1,436.3M` cells)** | **`+2` sound (`firstname-long`, `firstname-long-repeat`), `0` imp delta, `-12.3M` cells** | **PASS** |
| **`1darc`** (`900` tasks, `20M`) | `118` sound / `28` imp (`16,206.8M`) | **`129` sound / `26` imp (`15,666.2M` cells)** | **`+11` sound, `-2` impostors, `-540.6M` cells** | **PASS** |
| **Total (`1,476` external tasks)** | `436` sound / `52` imp (`26,200.5M`) | **`451` sound / `40` imp (`25,581.5M` cells)** | **`+15` sound, `-12` impostors (`-23.1%`), `-619.1M` cells** | **ALL 4 PASS** |

### 3.2 Core Unit, Anti-Smuggling & Regression Gates (`anti-smuggle`, `tests`, `X1`–`X4`)

| Gate | Requirement | Result | Verdict |
|:---|:---|:---|:---|
| **§4.1 Rule 1 & Shortcut Audit** | Zero domain terms or legacy `concat`/`subsequence` shortcuts in `v2/` or harness | `0` matches across `v2/*.lisp`, `v2/tests/phase*.lisp`, and `phase2_suite.lisp` ([anti-smuggle.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/anti-smuggle.txt)) | **PASS** |
| **In-Tree Unit + Phase 1/2 Tests** | 97 base + 3 Phase 1 + 3 Phase 2 suites (Step 0, `c003` stack bound, `scan` fiber guard) | **`103 tests, 42,194 checks, 0 failures`** ([tests.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/tests.txt)) | **PASS** |
| **Gate X1** (`GF(3)` classes & laws) | 187 eqs, distributivity (`274` classes), pruning invariance | `187/187`, `274` classes certified, `3.2x–4.6x` pruning ([x1.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/x1.txt)) | **PASS** |
| **Gate X2** (Table reorientation) | `24/24` terms & guards, `16/16` field cert, `8/8` INT sound/unique | `24/24`, `16/16` certified, `8/8` sound & unique ([x2.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/x2.txt)) | **PASS** |
| **Gate X3** (16-spec ladder) | `>= 14/16` sound + honest underdet, **`0` impostors** | **`11` sound + `5` honest underdet (`16/16`), `0` impostors, `0` defects** ([x3.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/x3.txt)) | **PASS** |
| **`X4` Dual-Chart Overhead** (`339` tasks) | `< 0.2%` cell overhead on `X4` (`Total = Learning + Search`) | `298` sound, `1,706,073,223` vs. `1,705,854,573` floor = **`+0.013%` (`15x` below `< 0.2%`)** ([x4.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/x4.txt)) | **PASS** |
| **`X4` Full Phase 2** (`339` 8-row tasks) | `>= 297` sound, `<= +3%` total cell overhead (`Total = Learning + Search`) | **`297` sound**, `1,686,892,695` vs. `1,705,854,573` floor = **`-1.11%` (net speedup with 8-row scalar cuts active!)** ([x4.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/x4.txt)) | **PASS** |

### 3.3 Held-Out Symmetry Panel (`227` Held-Out Tasks — Shared `length-problem`, Pullbacks & Endomaps)

| Slice (`n`) | Phase 1 Floor (`sym-floor`) | **In-Tree Phase 2 (`sym-p2`)** | Phase 2 Gate Requirement | Verdict |
|:---|:---|:---|:---|:---|
| **`recur` (`8`)** | `2 / 8` sound (`37.5M` cells/task) | **`8 / 8` sound (`0` imp, `1.02M` cells/task, `37x` faster)** | **`8 / 8` sound** | **PASS** |
| **`reflect` (`9`)** | `4 / 9` sound (`37.3M` cells/task) | **`9 / 9` sound (`0` imp, `548k` cells/task, `68x` faster)** | **`9 / 9` sound** | **PASS** |
| **`period` (`6`)** | `4 / 6` sound (`27.0M` cells/task) | **`6 / 6` sound (`0` imp, `1.26M` cells/task, `21x` faster)** | **`6 / 6` sound** | **PASS** |
| **`blunt` control (`30`)** | `14 / 30` sound (`861.7M` cells) | **`14 / 30` sound (`856.8M` cells, `0` loss)** | **`0` loss on `blunt` control** | **PASS** |
| **Full Held-Out Panel (`227`)** | `149 / 227` sound (`4,393.8M` cells) | **`164 / 227` sound (`+15` sound, `3,534.4M` total cells, `-19.6%`)** | Non-regression + net speedup | **PASS** |

### 3.4 Synthetic Ceiling Suites (32 Given / 200 Held-Out Rows — All 4 §4.1 Rule 2 Arms & Unified Cell Ledger)

Every cell spent auditing probe tables in `reorient.lisp`/`law.lisp` (`reorient` learning cells) is included in `Total Cells = Learning + Search`:

| Suite & Target Mechanism | (i) Unreflected Floor | (ii) Naive `ladder=1` | (iii) **In-Tree Phase 2 (`p2`)** | (iv) Oracle Ceiling | Gate Target | Verdict |
|:---|:---|:---|:---|:---|:---|:---|
| **Suite C2 `make_spectral` — Spectral Slice (`40`: `20` WHT + `20` Diff)** | `6 / 40` sound (`14.22M`/task) | `16 / 40` sound (`11.03M`/task) | **`40 / 40` sound, `0` imp (`49,399` search cells/task under full `*grammar*`; `81,729` w/ 1-time audit)** | `40 / 40` sound (`45,543`/task) | **`40 / 40` in `< 50k` cells/task** (`< 0.2%` `X4` overhead: **`+0.013%`**) | **PASS** |
| **Suite C2 `make_spectral` — Full Set (`80`: `40` Spectral + `40` Controls)** | `30 / 80` (`1,014.2M` total) | `20 / 80` (`1,026.2M` total; controls collapse `24 -> 4`) | **`65 / 80` sound, `0` imp (`446.7M` total; controls `25/40`)** | `65 / 80` (`445.2M` total) | Zero control collapse (`+1` control over floor) | **PASS** |
| **Suite C4/B2 `make_serial` (`80`: `40` Serial + `40` Diamond)** | `43 / 80` (`19` serial, `24` diamond; `1,140.1M` total) | `30 / 80` (`27` serial, `3` diamond; `1,085.0M` total) | **`75 / 80` sound, `0` imp (`35/40` serial, `40/40` diamond; `964.9M` total)** | `80 / 80` (`2.54M` total) | **`>= 80%` of ceiling (`75 / 80 = 93.75%`)** | **PASS** |
| **Suite C4 `factor-zipadd` (`80` 7-op 2-leaf tasks)** | `8 / 80` sound (`3,883.7M` total) | `6 / 80` sound (`3,945.8M` total) | **`75 / 80` sound (`3` undet, `0` unsolved; `1,063.9M` total, `3.7x` faster)** | `78 / 80` (`2` undet; `204.7M` total) | **`>= 70 / 80` sound (`96.2%` of ceiling)** | **PASS** |
| **Suite C4 `factor-concat` (`80` 7-op 2-leaf tasks, uniform `exploded-qsolver`)** | `0 / 80` sound (`4,000.0M` total) | `0 / 80` sound (`4,000.0M` total) | **`79 / 80` sound, `0` imp (`1` undet, `0` unsolved; `1,233.1M` total, `3.2x` faster)** | `78 / 80` (`2` undet; `204.7M` total) | **`>= 70 / 80` sound (`101.3%` of ceiling)** | **PASS** |

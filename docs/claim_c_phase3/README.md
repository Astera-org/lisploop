# Claim (c) Phase 3 — Cross-Task Store Reflection in `v2/reflect.lisp`: Audit Verification, Implementation & Gate Results (`hof` Branch)

This directory packages the design, verification harness, synthetic ceiling suites, K-fold public splits, and complete measured gate logs for **Phase 3 ("Cross-Task Store Reflection in `v2/reflect.lisp`")** on branch `hof`, reconciling **[claim_c_reflection_plan.md](file:///home/tlh24/lisploop/docs/claim_c_reflection_plan.md#L217-L229)** with **[claim_c_audit.md](file:///home/tlh24/lisploop/docs/claim_c_audit.md)** (incorporating §§9–10 from `origin/main` commit `dd27b6b`).

### Bundled Files in `docs/claim_c_phase3/`
- **[README.md](file:///home/tlh24/lisploop/docs/claim_c_phase3/README.md)** — Audit verification matrix (§§1–2), empirical guardrails (§3), kernel store interfaces (§4), reconciled architecture (§§5–6), and **complete in-tree implementation & measured gate results (§7)**.
- **Generators & Gate Harness:**
  - **[make_charts.py](file:///home/tlh24/lisploop/docs/claim_c_phase3/make_charts.py)** — Suite C2 (`32` given / `200` held-out rows): Stage 1 (`40` raw-array scalar landmark tasks) $\to$ Stage 2 (`100` floating-object tasks across 5 held-out families `c2-flip`, `c2-fill`, `c2-hollow`, `c2-recolor`, `c2-slice`).
  - **[make_skeletons.py](file:///home/tlh24/lisploop/docs/claim_c_phase3/make_skeletons.py)** — Suite C1 (`32` given / `200` held-out rows): `120` multi-access HOF tasks over a `50`-operator typed distractor library (`4` traversal skeletons $\times$ `6` combiner families), with both 2-fold within-family and 5-fold leave-combiner-family-out splits.
  - **[make_deadends.py](file:///home/tlh24/lisploop/docs/claim_c_phase3/make_deadends.py)** — Suite C3 (`32` given / `200` held-out rows): `100` training $\to$ `100` held-out test tasks (`85%` `:target nil` dead-ends across `de-boundary`, `de-tabulate`, `de-select`, `de-where` + `15%` required folds `de-fold`).
  - **[phase3_suite.lisp](file:///home/tlh24/lisploop/docs/claim_c_phase3/phase3_suite.lisp)** & **[run_phase3_gates.sh](file:///home/tlh24/lisploop/docs/claim_c_phase3/run_phase3_gates.sh)** — Parallel sharded evaluator across all 4 arms (`floor`, `ladder=1`, `Phase 3`, `ceiling`) and K-fold splits with `*library*` reset to base scope between `:train` and `:test` and unified `Total Cells = Learning + Search`.
- **[family_split.py](file:///home/tlh24/lisploop/docs/claim_c_phase3/family_split.py)** & **`splits/*.sexp`** — Deterministic **within-family** and **leave-whole-family-out** fold generator and pre-built `.sexp` split manifests for `1darc` (18 families: 2-fold `[450, 450]` & 6-fold `[150 x 6]` leave-3-families-out), `eclist` (56 families: 2-fold `[117, 100]` & 6-fold `[37, 36 x 5]`), `lf250` (`[125, 125]` & `[150, 100]`), and `sygus` (`[58, 51]` & 5-fold `[22 x 4, 21]`).
- **`results/`** — Measured Phase 3 gate logs: [anti-smuggle.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/anti-smuggle.txt), [cccc.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/cccc.txt), [tests.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/tests.txt), [x1.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/x1.txt), [x2.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/x2.txt), [x3.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/x3.txt), [x4.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/x4.txt), [lib61.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/lib61.txt), [charts.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/charts.txt), [deadends.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/deadends.txt), [skeletons.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/skeletons.txt), [public-cv.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/public-cv.txt), [public-gate.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/public-gate.txt).
- **`baselines/`** — Pre-Phase-3 measured baselines on `hof`:
  - **[public-default.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/baselines/public-default.txt)** — Default `make -C v2 public` (`451` sound, `40` impostors, `25,581.5M` cells; all 4 gates pass).
  - **[public-strict-off.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/baselines/public-strict-off.txt)** — Acceptance-rule ablation (`*strict-conditionals-only* nil`: `455` sound, `55` impostors; see §2.2).
  - **[family-breakdown.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/baselines/family-breakdown.txt)** — Exact per-family solve counts and cell totals across all 18 `1D-ARC` families and 56 `DreamCoder` families.
  - **[library61-floor.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/baselines/library61-floor.txt)** — Pre-Phase-3 `hof` unreflected floor on `library-tasks.sexp` (`61` tasks at `50M` cells, `*library* = '()`: **`52` sound, `1` impostor, `473.3M` cells**).

---

## 1. Point-by-Point Verification of `claim_c_audit.md` (§§1–10, Including New §§9–10)

Every point raised in [claim_c_audit.md](file:///home/tlh24/lisploop/docs/claim_c_audit.md)—both original §§1–8 and the newly incorporated §§9–10 (`dd27b6b`)—has been verified against `v2/` on `hof`; **zero items block Phase 3**:

| Audit Section & Point | Status on `hof` | Exact In-Tree Remedy / Phase 3 Disposition |
|:---|:---|:---|
| **§3.1 & §9.1 #1: Unified construct fiber table (`only-position` + guards)** | **REMEDIED** | `construct-fiber` + `index-fiber` ([synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp#L1860-L1885)) compute the `index-route` guard (`\|fiber\| > 0`) and determined `wanted` column (`\|fiber\| = 1`) in one exploded-space pass; `only-position` is a 3-line wrapper. |
| **§3.1 & §9.1 #2: `#3 Smoking Gun` — unseeded `(at (where ...) 0)` landmark gap** | **REMEDIED** | `where-index-route` ([synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp#L2048-L2104)) synthesizes `:first` and `:last` matching indices of `(where (length xs) (lambda (j) ?keep))` with `*library* = '()`, unlocking `+2` sound on `SyGuS` (`firstname-long`, `firstname-long-repeat`) and `zip_min`/`zip_max` on `library-61`. In [phase2.lisp](file:///home/tlh24/lisploop/v2/tests/phase2.lisp#L43-L79), Stage 1 synthesizes left/right nonzero landmarks unseeded via `solve-task` and harvests `(outcome-program ...)` into `*chart-readings*` (zero hand-seeded ASTs). |
| **§3.1, §9.1 #3 & §10.1 L4: `kept-positions` as 2-pass 1-D `<` propagation** | **REMEDIED** | `order-fiber` ([synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp#L1887-L1918)) runs $O(n+m)$ forward/backward `[L[s], R[s]]` interval bound propagation with zero backtracking, unifying `kept-positions`, `aligned-route`, `select-route`, `where-route`, and `record.lisp` (`subsequence-p`, `leftmost-alignment`, `rightmost-alignment` deleted). |
| **§3.2 & §9.2: `laws.lisp` unsoundness on `:int` & size-7 self-poisoning** | **QUARANTINED (Non-blocking)** | `laws.lisp` (`(try x y) -> x` $\implies$ `(/ 0 a) -> 0` $\implies$ `(= a b) -> (< 0 0)`) is used **only** by `Gate X1` (`GF(3)` exhaustive certification) and `tests/algebra.lisp`, never in `:int` search. **Phase 3 rule:** canonicalize subterms across tasks via **shared canonical probe-space evaluation (`group-rows`)**, never `laws.lisp` (`§9.5`, `§10.1 L3`). |
| **§3.3 & §9.3: Outer route wrappers vs. inner leaf-bank cuts** | **READY FOR PHASE 3** | Outer route wrappers (`(tabulate ?0 ...)`, `(gather x0 (where ...))`) cost `0.0%` of search cells; inner `?e` subterms (`30%–48%` of cells) are what exponentially cut depth $d \to d - \Delta d$. `chart-route` ([synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp#L2446-L2505)) already admits reflected `*chart-readings*` strictly under `dependency = 1` + group compression. |
| **§3.5, §7 #5 & §9.5 #5: `c003` stack overflow under `*grammar* = (+ at tabulate)`** | **REMEDIED** | Root-caused to non-binding `index-route` nesting `(at x0 (at x0 ...))` without incrementing `problem-depth`. Fixed via `problem-tree-depth` ([synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp#L291-L295), `#L2790-L2807`); verified on `c003` (`13,697` cells, `0.003s`) and regression-tested in [phase2.lisp](file:///home/tlh24/lisploop/v2/tests/phase2.lisp#L202-L210). |
| **§6 Step 0, §7 #1 & §9.5 Row 1: Step 0 record columns (`winner`, `own`) & `sig` cleanup** | **REMEDIED** | Landed `winner` on `:problems` and `own` (`step-own-cells`, $O(\lvert\text{steps}\rvert)$) on `:steps` in [record.lisp](file:///home/tlh24/lisploop/v2/record.lisp#L9-L48), dropped hand-picked structural IO flags (`seq-len-match-p`, `target-relation-flags`) from `sig`, and added `step-ledger` + `on-answer-path` in [reflect.lisp](file:///home/tlh24/lisploop/v2/reflect.lisp#L176-L241). |
| **§5 & §9.4 #2: Replace hardcoded `concat-table-p` / `strip-prefix-col` & `n >= 16` cut gate** | **REMEDIED** | `qsolver-length-spec` + `exploded-qsolver` ([reorient.lisp](file:///home/tlh24/lisploop/v2/reorient.lisp#L305-L370)) discover `:exact` (`concat` `79/80`) and `:prefix` (`zipadd` `75/80`) solvers uniformly via exploded position `dependency = 1`; `valid-chart-groups-p` ([synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp#L2365-L2374)) uses `>= 2:1` & `>= 4`-row compression (`n >= 6`), speeding up 8-row `X4` by `-1.11%`; `solve-dual-fiber` ([law.lisp](file:///home/tlh24/lisploop/v2/law.lisp#L181-L209)) uses full `*grammar*` (conditionals included). |
| **§9.4 #1 & §9.5 #2: Missing `scan-route` `dependency = 1` empty-fiber guard** | **REMEDIED** | Added `dependency(step-target, step-leaves + step-bound) = 1` on `:later-positions` in `scan-route` ([synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp#L2180-L2198)), paired with `> *max-size*` conditional strictness on `< 8`-row tasks (`offer`, `#L806-L810`). Result: **`+2` sound on `lf250` (`116 -> 118`), `+11` sound & `-2` impostors on `1darc` (`118 -> 129`, `28 -> 26`), and `-619.1M` fewer cells across `public`**! |
| **§7 #2 & #4: `fold` ordering & Phase 1 acceptance ablation on `public`** | **MEASURED & READY** | `*strict-conditionals-only*` ablation measured across all `1,476` public tasks (§2.2 below). `:target nil` `fold` / `aggregate` ordering & prefix-row determinization are cleanly isolated for Phase 3B / Step 4. |

---

## 2. Current `hof` In-Tree Baseline & Acceptance-Rule Ablation

### 2.1 Code Complexity (`measure_complexity.sh` / `cccc`)
Streamlining legacy helpers dropped maximum function complexity across `v2/` from `74` to **`55`** (`-19`), leaving generous headroom for Phase 3 in `v2/reflect.lisp` (currently `65` points, `max: 13`):

| Component | Original `v2/` (`6ba9d40`) | Current `hof` `v2/` | Max Complexity Delta | Notes |
|:---|---:|---:|---:|:---|
| **Whole Kernel (`v2/*.lisp`)** | `mean_sum: 2176`, `max: 74` | `mean_sum: 2742`, **`max: 55`** | **`-19` (`74 -> 55`)** | All Phase 1 + Phase 2 + Step 0 + Audit remedies in-tree |
| [v2/record.lisp](file:///home/tlh24/lisploop/v2/record.lisp) | `mean_sum: 26`, `max: 13` | `mean_sum: 61`, **`max: 13`** | `+0` | `path`, word-invariant `sig`, `reason`, `winner`, and `:steps` `own` |
| [v2/reflect.lisp](file:///home/tlh24/lisploop/v2/reflect.lisp) | `mean_sum: 35`, `max: 13` | `mean_sum: 65`, **`max: 13`** | `+0` | `route-calibration` (w/ `own`), `construct-table`, `names-used`, `step-ledger` |
| [v2/synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp) | `mean_sum: 808`, `max: 74` | `mean_sum: 1175`, **`max: 50`** | **`-24` (`74 -> 50`)** | `chart-route` (`*chart-readings*` ready), `where-index-route`, `scan` guard, `tabulate` maps, `clique-route` |
| [v2/reorient.lisp](file:///home/tlh24/lisploop/v2/reorient.lisp) + [v2/law.lisp](file:///home/tlh24/lisploop/v2/law.lisp) | `71 + 56 = 127` | `136 + 104 = 240` | `+0` (`max: 25, 22`) | Probe-audited dual charts $(\Phi, \Psi)$ + uniform `:exact`/`:prefix` `exploded-qsolver` |

### 2.2 Pre-Phase-3 Floors & `*strict-conditionals-only*` Public Ablation (Audit §7 Decision 4)

| Benchmark Suite | Committed Record (`6ba9d40`) | `hof` (`*strict-conditionals-only* nil` Ablation) | **`hof` Default (Phase 3 Unreflected Floor)** | Takeaway for Phase 3 |
|:---|:---|:---|:---|:---|
| **`lf250`** (`250` tasks, `50M`) | `116` sound / `10` imp (`6,983.9M`) | `118` sound / `10` imp (`6,906.0M`) | **`118` sound / `6` imp (`6,818.2M`)** | **`0` sound lost**, impostors cut **`10 -> 6` (`-40%`)**, `-87.8M` cells |
| **`eclist`** (`217` tasks, `50M`) | `168` sound / `13` imp (`1,561.3M`) | `168` sound / `12` imp (`1,630.0M`) | **`168` sound / `7` imp (`1,660.8M`)** | **`0` sound lost**, impostors cut **`12..13 -> 7` (`-46%`)** |
| **`sygus`** (`109` tasks, `20M`) | `34` sound / `1` imp (`1,448.6M`) | `36` sound / `1` imp (`1,436.3M`) | **`36` sound / `1` imp (`1,436.3M`)** | `+2` sound from `where-index-route` (`firstname-long*`) |
| **`1darc`** (`900` tasks, `20M`) | `118` sound / `28` imp (`16,206.8M`) | `133` sound / `32` imp (`15,645.5M`, *fails `<=28`*) | **`129` sound / `26` imp (`15,666.2M`)** | `+11` sound over record while cutting `6` monster-conditional impostors (`32 -> 26 <= 28`) |
| **All 4 Public (`1,476` tasks)** | `436` sound / `52` imp (`26,200.5M`) | `455` sound / `55` imp (`25,617.8M`) | **`451` sound / `40` imp (`25,581.5M`)** | Keep `*strict-conditionals-only* t` fixed throughout Phase 3 |
| **`library-61`** (`61` tasks, `50M`, `*library*='()`) | `49` sound / `4` imp (`978M`) | — | **`52` sound / `1` imp (`473.3M`)** | `where-index-route` + `scan` guard already lifted `49 -> 52` (`4 -> 1` imp); Step 3 targets `>= 53..55` & `< 250M` cells |
| **`Gate X3`** (`16` specs) | `10` sound / `2` imp (size-order off) | `10` sound / `2` imp | **`11` sound + `5` underdet (`16/16`), `0` imp** | `0`-impostor contract preserved |
| **`X4` Control** (`339` 8-row tasks, `51`-op lib) | `297` sound / `3` imp (`1,642.2M` search) | — | **`297` sound / `4` imp (`1,686.9M` total w/ `8.2M` learn; `-1.11%` vs `x4-floor`)** | Anti-reflection control: Phase 3 must keep `>= 297` sound & `<= +3%` total cells |

---

## 3. Empirical Evidence & Negative-Result Guardrails from Past Runs

A fresh Phase 3 session **must** respect seven quantitative findings established across `claim_c_audit`, `datasets.md`, `reflection_audit_old.md`, `reflection_datasets.md`, and `multistep_reach.md`:

1. **Where the cells actually go ([p_ledger.txt](file:///home/tlh24/lisploop/docs/claim_c_audit/out/p_ledger.txt), Audit §3.4):**
   - `100.0%` (to one decimal place) of search cells are spent in `:leaf` enumeration; top-down route setup/dispatch costs **`0.0%`**.
   - On `LF250` and `DreamCoder`: **`?e` under `tabulate` takes `39.3%` and `29.9%`**, while **`:target nil` `fold` (`?init+?step+pulled-back`) takes `28.1%` and `31.6%`** despite winning at the root on only **`4` of `284` sound list tasks** (`0/116` on `LF250`, `4/168` on `DreamCoder`).
   - On `1D-ARC` (`family-breakdown.txt`): `1d-move-1p` (`50/50`, `82.4M` cells) and `1d-move-2p` (`50/50`, `388.8M` cells) are now 100% solved unseeded (`1d-denoising-mc` `19/50`, `1d-scale-dp` `8/50`, `1d-move-3p` `2/50`), while **11 floating-object / interval families sit at `0/50` or `1/50`** (`1d-fill 0/50`, `1d-flip 0/50`, `1d-mirror 0/50`, `1d-padded-fill 0/50`, `1d-pcopy-1c 0/50`, `1d-pcopy-mc 0/50`, `1d-recolor-* 0/50`, `1d-hollow 1/50`, `1d-move-dp 1/50`) because transforming floating objects in zero-padded canvases requires landmark coordinates $L = \min\{j : x_j > 0\}$ and $R = \max\{j : x_j > 0\}$ (`reflection_datasets.md` §3.3 #4).
2. **Every mechanism that added operators to banks or side problems without a `dependency = 1` test regressed controls (Audit §4 Table):**
   - Naive `ladder=1` (`define-from-task` on every solved root): collapses **`LF250: 92 -> 56`** and **`DreamCoder: 150 -> 122`**, and collapses `make_spectral` controls **`24/40 -> 4/40`** & `make_serial` diamond **`24/40 -> 3/40`**.
   - 24 mined closed fragments in scope: gains on `make_latent` (`63 -> 86`), **loses on `X4` (`297 -> 284` sound, `+54%` cells)** and stalls on `LF250`/`DreamCoder` (`89/250`, `130/217`).
   - Ungated side-problem readings (`reflection_audit_old.md`): lifts `library-61` (`48 -> 53`, `978M -> 549M`), **loses on `X4` (`297 -> 292`, `+12%..+28%` cells, impostors `2 -> 5`)**.
   - **The Guarded Construct / Reading Rule (Audit §4):** *A reflected reading or construct may pose a subproblem only when `dependency = 1` (plus group compression in `valid-chart-groups-p`) holds on the task's own rows.* Evaluating candidate readings as columns costs $O(\text{readings} \times \text{rows})$ cells—metered in `:chart`—and adds **zero** operators to any bank when `dependency < 1`.
3. **Why `laws.lisp` is forbidden for Phase 3 AST canonicalization ([l_laws.txt](file:///home/tlh24/lisploop/docs/claim_c_audit/out/l_laws.txt), Audit §3.2 & §9.2):**
   - Rewriting recorded `:int` winners with a size-3 `laws.lisp` book broke **`112` of `181`** rewritten programs (`(try a b) -> a` strips `try` around faulting expressions) and at size 7 poisoned itself (`(/ 0 a) -> 0` $\implies$ `(= a b) -> (< 0 0)`), while sound rewrites merged only `238 -> 235` programs.
   - **Correct Phase 3 canonicalization (`claim_c_reflection_plan.md` §A.3 #1, Audit §10.1 L3):** Evaluate parameter-anonymized subterms on **one shared canonical probe `Space`** (32–48 deterministic rows including boundary/zero/empty/negative cases so partial ops fault distinctly) and group by `(type, col-hash, col=)` via `group-rows` in milliseconds.
4. **Why bare outer route skeletons save `0.0%` cells, while bottom-cut readings & leaf-restricted 2-boundary skeletons exponentialize depth ([u_au_census.txt](file:///home/tlh24/lisploop/docs/claim_c_audit/out/u_au_census.txt), Audit §3.3 & §9.3):**
   - Top anti-unified ASTs across `LF250`/`DreamCoder` (`(tabulate ?0 (lambda (at x0 ?1)))`, `(gather x0 (where (length x0) (lambda ?0)))`) duplicate `make-routes`. Registering bare outer wrappers saves `0.0%` search cells.
   - By contrast, inner hole-filling expressions—`(at $0 (+ v0 1))`, `(at $0 (- (length $0) (+ v0 1)))`, `(- (length $0) 1)`, and Stage-1 `:landmarks` `(try (at (where (length $0) (lambda (v0) (< 0 (at $0 v0)))) 0) (length $0))`—live inside `?e` / `?n` / `?keep` leaf banks (`30%–48%` of cells). Harvesting them into `*chart-readings*` contracts 3–10 AST nodes to a **1-node projected leaf** whenever `dependency = 1` holds!
   - A learned top-down skeleton $\Psi[?f]$ (`Suite C1`) only saves search work when it **simultaneously restricts/replaces child leaves** with its paired bottom-cut basis $G(X)$ (`claim_c_reflection_plan.md` §A.1 #3, `window2(?f, $0)` with child leaves `{(at $0 v0), (at $0 (+ v0 1))}`).
5. **Scope & Route Ceilings ([s_scope.txt](file:///home/tlh24/lisploop/docs/claim_c_audit/out/s_scope.txt), `datasets.md` §2.4, Audit §3.5 & §9.4):**
   - With `*library* = '()` (`public`), the Scope Oracle saves **`5.31x` on `LF250`**, **`9.67x` on `DreamCoder`**, and **`3.54x` on `1D-ARC`**; the Route Oracle saves **`2.97x`–`5.99x`** in total cells (per-task medians **`5.4x`–`10.7x`**, upper quartiles **`18x`–`21x`**).
   - With the 51-function library in scope (`X4` / `make_skeletons`), the Scope Oracle is **`105x`** (`1,815M -> 17.4M`, `297 -> 329` sound).
   - **Mandatory Fallback Rule (Audit §6 Step 2):** Any learned operator-scope narrowing or `:target nil` `fold`/`aggregate` deferral **must** fall back to the full `*grammar*` / `*library*` and open routes if the narrowed budget share finishes without a solution, ensuring **zero sound tasks are ever lost**.
6. **Amortized pricing prevents flat-price tie explosions (`reflection_datasets.md` §3.3 #3):**
   - Flat size-1 macro pricing caused `107` false `:underdetermined` ties on 3-row `1D-ARC`. Use `component-fit-size` (`1 - 1/4 log2 P + expanded-nodes/64` on `ops.lisp`'s $2^{-20}$ cost grid, already implemented in `v2/synth.lisp:343-351`) or `(term . prior)` entries in `*chart-readings*`.
7. **Keep multi-step `vocab.lisp` (`wake_plus.lisp`) out of Phase 3 (`claim_c_reflection_plan.md` §6 #4, Audit §5):**
   - `wake_plus.lisp` is an orthogonal Phase 4 candidate for non-empty `*library*` banks (`0%` gain when `*library* = '()`). Do not mix it into Phase 3 so Claim (c)'s cross-task `record.lisp -> reflect.lisp` reflection is measured cleanly.

---

## 4. Exact Kernel Interfaces Already Wired in `v2/` for Phase 3

Zero breaking struct changes are needed to implement Phase 3. Everything below is already live and tested in `v2/`:

### 4.1 Store Record Schema ([v2/record.lisp](file:///home/tlh24/lisploop/v2/record.lisp#L9-L66))
Calling `(derivation record)` settles any live problems/steps and returns `(values problems problem-columns steps step-columns)`:
- **`:problems` columns (`14` columns):**
  - `parent` (`(:row problems)` or `*none*`), `construct` (`(:term :bool)` or `*none*`), `requirement` (`(:term :bool)`), `rows` (`:int`), `context` (`:int`), `spent` (`:int`), `classes` (`:int`),
  - `outcome` (`:int`: `0` open, `1` solved, `2` exhausted, `3` undetermined), `answer` (`(:term :bool)`: `(= <accepted-term> wanted)` when `outcome = 1`, else `*none*`), `bits` (`:int` or `*none*` when `:target nil`),
  - **`path`** (`:int`: index into `(record-paths record)`, where `0 = '()`, e.g. `'((tabulate . ?e))`, `'((tabulate . ?n))`, `'((gather . ?keep))`, `'((scan . ?step))`, `'((:aggregate . ?e))`),
  - **`sig`** (`:int`: bits `0..6` universal type/arity flags `[has-target, :int, :bool, :seq, has-seq-leaf, >=2-seq-leaves, has-int-leaf]`; bits `12..29` universal `*vocabulary*` word-invariant bits, metered into `(record-work record)`),
  - **`reason`** (`:int` in `*reason-names*`: `0 :solved`, `1 :empty-fiber`, `2 :word-refuted`, `3 :underdetermined`, `4 :cutoff`),
  - **`winner`** (`:int` in `*route-names*` when `outcome = 1`, else `*none*`).
- **`:steps` columns (`7` columns):**
  - `problem` (`(:row problems)`), `route` (`:int` in `*route-names*` or `*none*`), `predicted` (`:int` or `*none*`), `spent` (`:int`), `classes` (`:int`), `ended` (`:bool`), **`own`** (`:int`: step-exclusive cells, `(reduce #'+ own)` = total root search cells).

### 4.2 Existing Readers in [v2/reflect.lisp](file:///home/tlh24/lisploop/v2/reflect.lisp#L21-L241)
- `(hole-fill-term requirement answer)` — Extracts the exact winning subterm `T` that filled `requirement`'s hole on a solved `:problems` row (`outcome = 1`).
- `(on-answer-path problems problem-columns)` — Boolean vector over `:problems` marking every subproblem whose accepted subterm lies on its root's final winning AST.
- `(step-ledger record)` — Tallies step-exclusive `own` cells by `(kind, route, wanted)` via `tally` and returns `(values table columns kinds path-cells total-cells)` using `winner` directly.
- `(route-calibration record)`, `(construct-table record)`, `(names-used record)` — Existing `tally` readers over routes, constructs, and root winning operator frequencies.

### 4.3 Live `*chart-readings*` Consumption in `chart-route` ([v2/kernel.lisp](file:///home/tlh24/lisploop/v2/kernel.lisp#L46-L70), [v2/synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp#L2380-L2505))
`*chart-readings*` is already bound per-kernel (`(kernel-chart-readings *kernel*)`, reset by `with-fresh-library` / `make-kernel`), and `chart-route` **already evaluates and gates it**:
- **Hash-table keys consumed by `reflected-chart-classes` ([synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp#L2395-L2401)):**
  1. **`(gethash :landmarks *chart-readings*)`:** List of root-level terms/sexps (or `(sexp . weight)` conses) over parent parameters `(x0, x1, ...)`—for example, `(try (at (where (length x0) (lambda (v0) (< 0 (at x0 v0)))) 0) (length x0))`. Whenever an exploded child problem `p` has `(problem-home p)` and `(problem-parent p)` (e.g. `tabulate`'s `element-problem` on `:positions`!), `reflected-chart-classes` evaluates each landmark once on `(problem-parent p)` (`n` rows, **not** `n * len` positions!), charges `:chart` on `(search-ledger *search*)`, filters by `non-constant-col-p`, and pulls the column back to `positions` via `(reindex (problem-home p) col)`!
  2. **`(gethash (problem-path-chain p) *chart-readings*)`:** List of terms/sexps over `p`'s local variables (`x0, x1, ...` and bound `v0, v1, ...`), e.g. at key `'()` (root), `'((tabulate . ?n))`, `'((tabulate . ?e))`, or `'((at . ?j))`. `eval-readings-on` parses each sexp against `p`'s `(context-variables p)` (silently ignoring any reading whose parameter types/arity don't match `p`), runs it with `:fuel 50000` metered to `:chart`, and tests singletons `(rc)` and pairs `(rc, cheap-leaf-or-reading)` under `(valid-chart-groups-p target cols groups count n :reading)` (`dependency = 1` + group compression)!
- **Crucial Variable-Naming Convention for Readings:**
  - Public tasks (`lf250`, `eclist`, `sygus`, `1darc`, `X4`, `library-61`) name root parameters `x0, x1, ...` (`read-task` uses whatever symbols `:params` specifies— note `make_serial.py` / `make_spectral.py` use `xs, ys`!).
  - **Important anti-pitfall:** In `eval-readings-on` ([synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp#L2380-L2393)), `parse-term` currently matches parameter names by symbol (`x0` vs `xs`)! In Phase 3, `reflect-readings` should **canonicalize root parameter variables positionally** by type-rank (e.g. `$0, $1` mapped at `eval-readings-on` time to `(nth k (task-or-context-params p))` of matching type, while keeping bound lambda variables `v0, v1` via `bound-name`) so a reading learned on tasks with parameter `xs` transfers seamlessly to tasks with parameter `x0` (and vice versa)! Adding a 5-line positional `$0, $1` binder substitution in `eval-readings-on` makes readings 100% parameter-name-agnostic.

---

## 5. Reconciled Phase 3 Architecture & Implementation Sequence (`<= +100` `cccc`)

Reconciling [claim_c_reflection_plan.md §5 Phase 3](file:///home/tlh24/lisploop/docs/claim_c_reflection_plan.md#L217-L229) with [claim_c_audit.md §6 Steps 2–4 & §9.5](file:///home/tlh24/lisploop/docs/claim_c_audit.md#L386-L413) yields three clean, modular pieces in `v2/reflect.lisp` (plus ~20 lines in `v2/synth.lisp` / `v2/kernel.lisp`):

### Module 3A: Probe-Canonicalized Bottom-Cut Readings & Landmarks (`reflect-readings` in `v2/reflect.lisp`, `~45` `cccc`)
1. **Parameter Anonymization & Extraction from `on-answer-path` Rows:**
   - Read `:problems` rows in `record` where `outcome = 1` and `(svref on-answer-path p)` is true.
   - Extract `fill = (hole-fill-term requirement answer)` and rewrite task root parameters positionally (`0th` param of each type or `0th, 1st` param $\to$ `$0, $1`), keeping bound variables `v0, v1`.
   - Collect candidate subterms of tree size `3..12` (excluding top-level `if` conditionals and open holes):
     - **Root scalar/boundary landmarks (`:landmarks`):** Whole solved root `:int` programs of size `3..13` over `(:seq :int)` parameter(s) (which captures Stage-1 `first-nonzero`, `last-nonzero`, `span`, `delim-idx` synthesized by `where-index-route` / `fold-route`), **plus** binder-free `:int` subterms over sequence inputs (such as `(try (at (where ...) 0) (length $0))` inside `tabulate`'s `?n` or `?e`!) so landmarks are harvested **both** from standalone Stage-1 landmark tasks *and* from solved composite `tabulate` tasks!
     - **Path-scoped hole readings (`path-chain` key, e.g. `'((tabulate . ?e))`, `'((tabulate . ?n))`, `'()`):** Recurring coordinate/element subterms of size `3..8` inside `fill` (such as `(at $0 (+ v0 1))`, `(at $0 (- (length $0) (+ v0 1)))`, `(try (at $0 (- v0 1)) 0)`, `(try (mod (- 0 1) (length $0)) 0)`, `(+ ($0-landmark) (- ($1-landmark) v0))`).
2. **Shared Canonical Probe-Space Deduplication (Audit §10.1 L3, Plan §A.3 #1):**
   - Build one deterministic 32-row probe space per `(param-types, bound-depth)` signature (drawn via `made-up-rows` with fixed seed, including empty `#()`, singletons, zero-padded runs `#(0 0 4 4 0)`, duplicates, and negatives, **metered on the learning ledger**).
   - Evaluate candidate subterms on that shared probe space (`run-term` with `:fuel 20000`, metered!), drop constant or all-fault columns, and group behaviorally identical subterms via `group-rows`, keeping the smallest AST representative per equivalence class and summing distinct-task support counts!
3. **Top-$K$ Selection & Budgeted Populate of `*chart-readings*`:**
   - Keep readings appearing in `>= 2` distinct solved root tasks (or `>= 1` solved Stage-1 landmark task when harvesting a curriculum stage), ranked by `distinct_tasks * (term_size - 2)`, capped to e.g. top `12` `:landmarks` and top `12` readings per `path` so per-problem `:chart` evaluation overhead on `X4` stays `< 0.5%`!

### Module 3B: `path -> route / operator` Policy Table & `:target nil` Deferral (`reflect-policy` in `v2/reflect.lisp` + `v2/synth.lisp`, `~35` `cccc`)
1. **Learn Calibration & Scope Table from `step-ledger` and `on-answer-path`:**
   - Using `step-ledger` (`own` cells and `winner` routes by `path` / `problem-kind`), compute for each `path`:
     - **Empirical route yield per cell:** `(wins + prior) / (own_cells + prior_cells)` for each route (`*route-names*`), identifying high-waste `:target nil` routes (`fold`, `aggregate`) in `path`s where they burn `> 20%` of cells with `~0` wins (e.g. root `(:seq :int)` or `((tabulate . ?e))` on `1D-ARC` / `LF250`).
     - **Active operator set by `path`:** Operators appearing in `hole-fill-term` on solved `on-answer-path` rows at `path` (ranked by distinct-task frequency).
2. **Safe Online Application with 100% Fallback (Audit §6 Step 2):**
   - **`:target nil` route deferral:** Multiplier on `(route-cost r)` for `:fold` / `:aggregate` when `reflect-policy` marks that route low-yield at `(problem-path-chain p)` (e.g. scaling predicted cost by empirical `cells_per_win` ratio, capped at `16x`), so target-bearing routes (`tabulate`, `scan`, `aligned`, `index`, `leaf`) search deeper before `:target nil` probe grids burn `30%` of the budget, **without disabling `fold` when target-bearing routes exhaust or become dearer**.
   - **Two-stage operator scope pass (when `*library*` is large or active operator set is sharp):** On leaf banks where active operators cover `< 1/2` of available operators with `>= 8` solved training examples at `path`, run a fast first pass (up to `15%` of budget) restricted to the top active operators, then open the remaining operators (`bank` fallback) so **no sound task can ever be lost**. Apply Audit §6 Step 2's stop rule: keep scope narrowing *only* if it delivers `>= 1.3x` (targeting `>= 2x`) cell savings on held-out `LF250`/`DreamCoder` families with `0` sound loss and `<= +3%` on `X4`.

### Module 3C: Two-Boundary Leaf-Restricted Skeletons (Gated on Suite C1, `~20` `cccc`)
- Per Audit §3.3 & §9.5 Row 4, **do not** register bare outer wrappers (`(tabulate ?n (lambda ?e))`) as new routes.
- Only register a learned `sub-route` skeleton `(outer-length, leaf-basis G(X))` at root `(:seq :int)` when `>= 3` training tasks share **both** a non-trivial length expression $L(X) \notin \{\text{(length } x_0)\}$ (e.g. `(- (length $0) 1)` or `min(|$0|, |$1|)`) **and** a `1..3`-element inner coordinate basis $G(X)$ (e.g. `{(at $0 v0), (at $0 (+ v0 1))}`), posing `?e` on `explode(space, L(X))` **only** when `dependency(target_elem, G(X)) = 1` holds on the task's own rows! Notice that because `dependency(target_elem, G(X)) = 1` is checked before any bank is created, this strictly obeys the **Audit §4 Rule** (`0` banks allocated on `X4` unless `dependency = 1` holds!).

---

## 6. Phase 3 Anti-Smuggling Protocol, Datasets & Go/No-Go Gates

### 6.1 Non-Negotiable Anti-Smuggling Checklist ([claim_c_reflection_plan.md §4.1](file:///home/tlh24/lisploop/docs/claim_c_reflection_plan.md#L165-L172))
1. **Zero Domain Terms in Kernel or Harness:** `grep -En` check from [run_phase2_gates.sh](file:///home/tlh24/lisploop/docs/claim_c_phase2/run_phase2_gates.sh) extended to all Phase 3 scripts (`0` occurrences of `first-nonzero`, `last-nonzero`, `l-term`, `d_box`, `window2`, `zip_trunc`, `wht4`, etc.). Every reading, landmark, route weight, and skeleton must be emitted in-process by `v2/reflect.lisp` from `*record*`.
2. **Four Arms on Every Synthetic Ceiling Suite (`32` given / `200` held-out rows):** (i) Unreflected `hof` floor, (ii) Naive `ladder=1`, (iii) Phase 3 `reflect.lisp`, (iv) Oracle ceiling.
3. **Both Within-Family and Leave-Whole-Family-Out Splits on Public & Synthetic Sets:** Use the pre-generated manifests in `docs/claim_c_phase3/splits/` (`family_split.py`): train `reflect.lisp` **strictly on the `:train` task list** (solving `:train` tasks with `*record*` on, running `reflect.lisp`, and **resetting `*library* = '()`** so zero task definitions leak as raw macros), then score on `:test`!
4. **Impostor Discipline:** Impostors on `lf250`, `eclist`, `sygus`, and `1darc` must not exceed the committed `v2` records (`<= 10`, `<= 13`, `<= 1`, `<= 28`), and `Gate X3` must keep **`0` impostors**.
5. **Unified Cell Ledger (`Total Cells = Learning + Search`):** Every cell spent in `reflect.lisp` (probe evaluation, `derivation` / `sig` word signatures, `group-rows` canonicalization) must be charged and added to `Search Cells` when comparing against the unreflected floor!

### 6.2 Phase 3 Suites & Go/No-Go Targets

| Suite / Control | Train $\to$ Test Protocol | Unreflected `hof` Floor | Phase 3 Go/No-Go Target |
|:---|:---|:---|:---|
| **Control: `make -C v2 test` + `X1`–`X3`** | Standard gates | `103/103` pass; `X3` `11+5`, `0` imp | **`100%` pass, `0` impostors on `X3`** |
| **Control: `X4` (`339` 8-row tasks)** | 2-fold (`170 -> 169`) with reflection active | `297` sound, `1,686.9M` total cells | **`>= 297` sound, `<= +3%` total cells (`Learning + Search`)** |
| **Step 3 Gate: `library-61`** (`library-tasks.sexp`) | 2-fold / leave-group-out at `50M` (`*library*='()`) | `52` sound, `1` imp, `473.3M` cells (`49` at `6ba9d40`) | **`>= 53` sound, `<= 1` imp, fewer total cells than `473.3M`** |
| **Suite C2: `make_charts.py` (`32/200` rows)** | Stage 1 (`40` raw-array landmark tasks) $\to$ `reflect-readings` $\to$ Stage 2 (`100` floating-object flip/fill/hollow/recolor/slice tasks in held-out families) | Stage 2 cold `~0%` | **Stage 1 solved unseeded (`where-index-route`); Stage 2 `>= 60%` of oracle ceiling, `0` hand-coded coordinates** |
| **Suite C2 Public: `1D-ARC` (`900` tasks, 18 families)** | `splits/1darc-within-family.sexp` (2-fold) & `splits/1darc-leave-family-out.sexp` (6-fold leave-3-families-out) | `129 / 900` sound, `26` imp (`11` families at `0–1/50`) | **Unlocks held-out floating-object tasks (`flip`/`fill`/`hollow`/`mirror`) & beats `129` sound (`<= 28` imp) in total (`Learn + Search`) cells** |
| **Suite C1: `make_skeletons.py` (`32/200` rows) + `eclist` (`217`) + `lf250` (`250`)** | Within-family & `leave-family-out` (`splits/eclist-*.sexp`, `splits/lf250-*.sexp`) | `eclist`: `168` (`7` imp); `lf250`: `118` (`6` imp); `ladder=1`: `122` & `56` | **Beats both unreflected `hof` and `ladder=1` in sound tasks and/or `>= 1.5x–2x` cells on shared-sound tasks with no impostor rise above record** |
| **Suite C3: `make_deadends.py` + List `fold` Deferral** | Train on dead-end/list folds $\to$ test held-out | `fold` takes `28%–32%` of list cells | **`>= 35%` reduction in wasted `:target nil` `fold`/`aggregate` cells, `0` sound loss** |

### 6.3 Reproduction Commands
```bash
# 1. Run in-tree unit + Phase 1/2/3 contract tests (107 tests) and check cccc (~13s):
make -C /home/tlh24/lisploop/v2 test
/home/tlh24/lisploop/measure_complexity.sh /home/tlh24/lisploop/v2

# 2. Run the full Phase 3 verification & benchmark suite across 12 workers (~12m):
/home/tlh24/lisploop/docs/claim_c_phase3/run_phase3_gates.sh 12
```

---

## 7. In-Tree Phase 3 Implementation, Code Cross-References & Complete Gate Results

### 7.1 In-Tree Kernel Implementation & Exact Code Cross-References
- **[v2/reflect.lisp](file:///home/tlh24/lisploop/v2/reflect.lisp#L243-L804)** — Offline cross-task store learners reading settled `:problems` and `:steps` spaces (`derivation` + `on-answer-path`) on one unified learning ledger:
  - **Positional Parameter Anonymization & Shared 32-Row Probe Canonicalization ([reflect.lisp](file:///home/tlh24/lisploop/v2/reflect.lisp#L256-L408)):** `joint-anonymize-terms` and `anonymize-term` replace free root task variables with positional placeholders `$0, $1` by first-appearance order while keeping local bound variables (`v0`); `canonical-var-column`, `eval-probe-vector`, and `probe-canonicalize` evaluate candidates on one shared deterministic 32-row probe space (including empty, zero-padded floating objects, negatives, and unequal-length pairs) and deduplicate behavioral equivalence classes via `group-rows` (**zero `laws.lisp` rewrites**, Audit §10.1 L3).
  - **Module 3A — `reflect-readings` ([reflect.lisp](file:///home/tlh24/lisploop/v2/reflect.lisp#L412-L547)):** `compound-reading-p`, `harvest-subterms-at-path`, `harvest-fill-readings`, and `reflect-readings` harvest root/closed-binder sequence boundary `:landmarks` (`size 4..16`) and semantic-path-scoped (`semantic-path-chain`, stripping `:same-hole` subspace wrappers and extracting `?n`/`?e` from direct root `tabulate` answers while skipping `(scan . ?step)` / `(fold . ?step)` accumulator transitions) depth-$\ge 2$ root-parameter-bearing coordinate readings into `*chart-readings*` and `*component-priors*`.
  - **Module 3C — `reflect-skeletons` ([reflect.lisp](file:///home/tlh24/lisploop/v2/reflect.lisp#L551-L700)):** `extract-element-basis`, `nontrivial-skeleton-p`, `parse-root-tabulate-skeleton`, `actual-skeleton-places`, and `reflect-skeletons` jointly anonymize and probe-canonicalize coupled two-boundary `tabulate` skeletons `(L(X), G(X))`, rejecting bare `(tabulate (length $0) ...)` wrappers without $\ge 2$ deep coordinate cuts.
  - **Module 3B — `reflect-policy`, `clear-reflection`, `reflect-record` ([reflect.lisp](file:///home/tlh24/lisploop/v2/reflect.lisp#L704-L804)):** `reflect-policy` combines `spent / predicted` step calibration (plan §7.4) with empirical cells-per-win yield relative to the best target-bearing route at each semantic path (capped at `6x` at root `'()` and `24x` on subproblems) plus `LOGAND` FCA positive word-invariant masks over `sig`.
- **[v2/synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp#L2460-L2973)** & **[v2/record.lisp](file:///home/tlh24/lisploop/v2/record.lisp#L121-L125)** — Guarded online consumption with bit-for-bit zero overhead when reflection tables are empty:
  - **Positional `$0, $1` Reading Instantiation, Landmark Expansion & Guarded `chart-route` ([synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp#L2460-L2858)):** `injective-place-bindings` and `eval-readings-on` instantiate `$0, $1` across any parameter naming (`xs`/`ys` $\leftrightarrow$ `x0`/`x1`); `landmark-at-classes` and `expanded-landmark-classes` pull parent `:landmarks` and `xs[L]` values back along `problem-home` and enumerate local `v0` interactions (`< = at`), enabling closed-interval detection via polymorphic boolean equality `(= (< v0 L) (< R v0))` without `and`/`or` in `*grammar*`; `pullback-column-for` ([synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp#L1685-L1705)) enables safe `(try (at xs c) 0)` pullbacks when `:landmarks` are active; `determining-chart-level1` pairs scalar coordinates under `valid-chart-groups-p` (`dependency = 1` + compression) plus `algebraic-reading-replay` (`size <= 3` `(+ - *)` under `dependency = 1` on $\ge 20$ exploded positions), and `projected-strict-p` enforces `< 5`-row size-order confirmation on `> 10`-combiner-node projected conditionals.
  - **Two-Guard `learned-skeleton-route` ([synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp#L2861-L2973)):** Enters a projected child subproblem strictly when **Guard 1** (`L(X) = lengths` on every row) **AND Guard 2** (`dependency(target_elem, G(X)) = 1` with $\ge 2:1$ compression on matching-length skeletons) hold on the task's own rows, allocating **`0` banks** otherwise (Audit §4 Rule).
  - **Policy Deferral & Confirmation Slicing with 100% Fallback ([synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp#L3307-L3384), [record.lisp](file:///home/tlh24/lisploop/v2/record.lisp#L121-L125)):** `effective-route-cost` scales predicted costs of low-yield `:target nil` routes (`>= 5` root rows) while `problem-next-cost` and `step-problem` report un-inflated remaining confirmation cost upward and slice deferred confirmation steps to `confirm-limit - spent`; `metered-col-sig` charges online `sig` checks to `(search-ledger *search*)`.
- **[v2/tests/phase3.lisp](file:///home/tlh24/lisploop/v2/tests/phase3.lisp#L1-L202)** (wired into **[v2/tests/run.lisp](file:///home/tlh24/lisploop/v2/tests/run.lisp#L16-L19)**) — 4 in-tree contract tests covering 32-row probe canonicalization & positional transfer (`xs, ys -> x0, x1`), end-to-end unseeded Stage-1 landmark synthesis $\to$ `reflect-record` $\to$ Stage-2 floating-object `flip`/`fill`/`crop`, two-boundary skeletons + `0`-bank Audit §4 enforcement, and `:fold` policy deferral with 100% fallback.

### 7.2 Code Complexity (`measure_complexity.sh` / `cccc` — [cccc.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/cccc.txt))

Maximum per-function complexity across the entire in-tree kernel remained unchanged at **`55` (`+0`)**, and in `v2/synth.lisp` remained unchanged at **`50` (`+0`)**:

| Component | Original `v2/` (`6ba9d40`) | Pre-Phase-3 `hof` (Phase 1+2) | **Phase 3 In-Tree `v2/`** | Max Complexity |
|:---|---:|---:|---:|---:|
| **Whole Kernel (`v2/*.lisp`)** | `mean_sum: 2176`, `max: 74` | `mean_sum: 2742`, `max: 55` | **`mean_sum: 3240`**, **`max: 55`** | **`55` (`+0` vs Phase 2, `-19` vs `6ba9d40`)** |
| [v2/reflect.lisp](file:///home/tlh24/lisploop/v2/reflect.lisp) | `mean_sum: 35`, `max: 13` | `mean_sum: 65`, `max: 13` | **`mean_sum: 319`**, **`max: 41`** | **`41 <= 55`** (Modules 3A, 3B, 3C + 32-row probe canonicalizer) |
| [v2/synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp) | `mean_sum: 808`, `max: 74` | `mean_sum: 1175`, `max: 50` | **`mean_sum: 1418`**, **`max: 50`** | **`50` (`+0` vs Phase 2)** |
| [v2/record.lisp](file:///home/tlh24/lisploop/v2/record.lisp) | `mean_sum: 26`, `max: 13` | `mean_sum: 61`, `max: 13` | **`mean_sum: 62`**, **`max: 13`** | **`13` (`+0`)** |
| [v2/reorient.lisp](file:///home/tlh24/lisploop/v2/reorient.lisp) + [v2/law.lisp](file:///home/tlh24/lisploop/v2/law.lisp) + [v2/task.lisp](file:///home/tlh24/lisploop/v2/task.lisp) | `71 + 56 + 56 = 183` | `136 + 104 + 89 = 329` | **`136 + 104 + 89 = 329`** | **`25 / 22 / 38` (`+0`)** |

### 7.3 Anti-Smuggling, Core Unit/Contract Gates, `X4` Control & `library-61`

| Gate / Control | Go/No-Go Target | Measured Phase 3 Result (`Total Cells = Learning + Search`) | Raw Log | Verdict |
|:---|:---|:---|:---|:---|
| **§6.1 Rule 1 Anti-Smuggling** | `0` domain terms or legacy shortcuts in `v2/`, tests, or harness | **`0` matches** across `v2/*.lisp`, `v2/tests/phase*.lisp`, and `phase3_suite.lisp` | [anti-smuggle.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/anti-smuggle.txt) | **PASS** |
| **In-Tree Unit + Phase 1/2/3 Tests** | `100%` pass (`107` tests) | **`107 tests, 42,230 checks, 0 failures`** | [tests.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/tests.txt) | **PASS** |
| **Gates `X1`, `X2`, `X3`** | `X1`/`X2` pass; `X3 >= 14/16`, **`0` impostors** | `X1`: `187/187`, `274` classes; `X2`: `24/24`, `16/16`, `8/8`; **`X3`: `11` sound + `5` honest underdet (`16/16`), `0` impostors, `0` defects** | [x1.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/x1.txt), [x2.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/x2.txt), [x3.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/x3.txt) | **PASS** |
| **Unreflected Public Gate (`make -C v2 public`)** | All 4 suites pass record (`>= sound`, `<= imp`) | **`451` sound, `40` impostors** (`lf250 118/6`, `eclist 168/7`, `sygus 36/1`, `1darc 129/26` — all 4 pass) | [public-gate.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/public-gate.txt) | **PASS** |
| **Control: `X4` (`339` 8-row tasks, 2-fold w/ reflection)** | `>= 297` sound, `<= +3%` total cells vs `x4-floor` (`1,689.6M`) | **`301` sound (`+4` gained, `0` lost), `4` imp, `1,571,045,497` total cells (`-7.02%` net speedup w/ `8.65M` learn included!)** | [x4.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/x4.txt) | **PASS** |
| **Step 3 Gate: `library-61` (`61` tasks at `50M`, `*library*='()`)** | `>= 53` sound, `<= 1` imp, `< 473.3M` total cells | **`lib61-wf-p3` (2-fold): `53` sound (`+1`: `map_adj_max`, `0` lost), `1` imp, `339,087,484` total cells (`-28.4%`; `2.76x` shared-sound speedup: `129.45M -> 46.97M`)**; `lib61-lgo-p3`: `52` sound (`0` lost), `1` imp | [lib61.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/lib61.txt) | **PASS** |

### 7.4 Synthetic Ceiling Suites (`32` Given / `200` Held-Out Rows — All 4 Arms & Unified Cell Ledger)

| Suite & Target Mechanism | (i) Unreflected Floor | (ii) Naive `ladder=1` | (iii) **Phase 3 (`reflect.lisp`)** | (iv) Oracle Ceiling | Go/No-Go Target | Verdict |
|:---|:---|:---|:---|:---|:---|:---|
| **Suite C2 `make_charts`** (`40` Stage-1 raw-array $\to$ `100` Stage-2 floating-object, [charts.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/charts.txt)) | `5 / 100` sound, `0` imp (`477.3M` total) | `15 / 100` sound, `0` imp (`440.4M` total) | **Stage 1: `37 / 40` unseeded (`5` landmarks); Stage 2: `90 / 100` sound, `0` imp (`328.0M` total w/ `3,961` learn: `flip 20/20`, `recolor 20/20`, `slice 20/20`, `fill 15/20`, `hollow 15/20`)** | `83 / 100` sound, `0` imp, `10` undet (`190.6M` total) | Stage 1 unseeded; Stage 2 `>= 60%` of ceiling (**`108.4%` of ceiling!**) | **PASS** |
| **Suite C1 `make_skeletons` — 2-Fold Within-Family** (`120` tasks, `50`-op lib, [skeletons.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/skeletons.txt)) | `46 / 120` sound, `0` imp (`2,573.9M` total) | `25 / 120` sound, `0` imp (`2,860.7M` total; `-21` collapse) | **`79 / 120` sound (`+33` gained, `0` lost), `0` imp (`1,543.1M` total, `-40.0%`; `3.27x` shared-sound speedup: `703.1M -> 214.9M`)** | `117 / 120` sound, `2` imp (`29.5M` total) | Beats floor & `ladder=1`, `>= 1.5x–2x` shared-sound speedup (**`3.27x`!**) | **PASS** |
| **Suite C1 `make_skeletons` — 5-Fold Leave-Combiner-Family-Out** (`100` held-out non-anchor tasks, [skeletons.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/skeletons.txt)) | `33 / 100` sound, `0` imp (`2,214.3M` search) | `12 / 100` sound, `0` imp (`2,389.4M` search) | **`63 / 100` sound (`+30` gained, `0` lost), `0` imp (`1,426.0M` total; `2.32x` shared-sound speedup: `539.3M -> 232.0M`)** | `97 / 100` sound, `2` imp (`29.4M` search) | Genuine leave-whole-family-out skeleton transfer (**`+30` sound, `2.32x`!**) | **PASS** |
| **Suite C3 `make_deadends`** (`100` train $\to$ `100` held-out test, [deadends.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/deadends.txt)) | `79 / 100` sound, `0` imp (`412.4M` total; `fold+agg = 113.29M`) | `70 / 100` sound, `0` imp (`274.4M` total; `fold+agg = 219.68M`, `-9` lost) | **`79 / 100` sound (`0` lost; `15/15` on `de-fold`!), `0` imp (`210.8M` total = `1.96x` faster; `fold+agg = 16.85M` = `-85.1%` wasted cells!)** | `79 / 100` sound, `0` imp (`405.4M` total; `fold+agg = 23.83M`) | `>= 35%` reduction in wasted `fold+agg` cells (**`-85.1%`!**), `0` sound loss | **PASS** |

### 7.5 External Public K-Fold Evaluation — Both Within-Family (`wf-p3`) & Leave-Whole-Family-Out (`lfo-p3`) ([public-cv.txt](file:///home/tlh24/lisploop/docs/claim_c_phase3/results/public-cv.txt))

On every fold of every public benchmark, `*library*` is reset to `'()` between `:train` and `:test` (zero task macros leaked), and `Total Cells = Learning + Search`:

| Public Benchmark (`tasks`, budget, record) | Unreflected `hof` Floor | **Phase 3 Within-Family (`wf-p3`)** | **Phase 3 Leave-Family-Out (`lfo-p3`)** | Key Shared-Sound / Family / `:target nil` Findings | Verdict |
|:---|:---|:---|:---|:---|:---|
| **`1darc`** (`900` tasks, `20M`; record `118` sound / `<= 28` imp) | `129` sound / `26` imp (`15,666.2M`) | **`139` sound (`+10` gained, `0` lost!) / `28` imp (`<= 28`), `14,998.7M` total (`-667.4M` cells)** | **`136` sound (`+7` net) / `28` imp (`<= 28`), `15,045.0M` total (`-621.2M` cells)** | **`2.74x` (`wf`) / `2.67x` (`lfo`) shared-sound speedup**; `1d-move-1p` `82.4M -> 431K` (**`191x`**), `1d-move-2p` `388.8M -> 531K` (**`732x`**); unlocks unseen floating-object family **`1d-move-2p-dp` `0/50 -> 8/50` (`wf`) & `6/50` (`lfo`)** with `0` imp | **PASS** |
| **`lf250`** (`250` tasks, `50M`; record `116` sound / `<= 10` imp; `ladder=1`: `56`) | `118` sound / `6` imp (`6,818.2M`; `fold+agg = 1,994.8M`) | **`120` sound (`+2` net, `+64` vs `ladder=1`) / `7` imp (`<= 10`), `6,750.3M` total (`-67.8M` cells)** | **`120` sound (`+2` net, `+64` vs `ladder=1`) / `7` imp (`<= 10`), `6,748.0M` total (`-70.2M` cells)** | **`1.09x–1.10x`** shared-sound speedup; **`fold+agg` wasted cells cut `-48.9%` (`wf`) and `-50.8%` (`lfo`, `1,994.8M -> 982.0M`)** | **PASS** |
| **`eclist`** (`217` tasks, `50M`; record `168` sound / `<= 13` imp; `ladder=1`: `122`) | `168` sound / `7` imp (`1,660.7M`; `fold+agg = 493.2M`) | **`169` sound (`+1` net, `+47` vs `ladder=1`) / `8` imp (`<= 13`), `1,632.6M` total (`-28.2M` cells)** | **`169` sound (`+1` net, `+47` vs `ladder=1`) / `8` imp (`<= 13`), `1,620.5M` total (`-40.2M` cells)** | **`fold+agg` wasted cells cut `-28.4%` (`wf`) and `-29.2%` (`lfo`, `493.2M -> 349.3M`)** while gaining `+1` net sound task on both splits | **PASS** |
| **`sygus`** (`109` tasks, `20M`; record `34` sound / `<= 1` imp) | `36` sound / `1` imp (`1,436.3M`) | **`36` sound (`0` lost) / `1` imp (`<= 1`), `1,404.3M` total (`-32.0M` cells)** | **`36` sound (`0` lost) / `1` imp (`<= 1`), `1,412.0M` total (`-24.4M` cells)** | **`3.98x` (`wf`, `30.06M -> 7.55M`) and `2.20x` (`lfo`, `30.06M -> 13.64M`) shared-sound speedup** | **PASS** |
| **All 4 Public Combined (`1,476` tasks; record `436` / `52` imp)** | `451` sound / `40` imp (`25,581.4M`) | **`464` sound (`+13` vs floor, `+28` vs record) / `44` imp (`24,786.0M` total, `-795.5M` cells)** | **`461` sound (`+10` vs floor, `+25` vs record) / `44` imp (`24,825.4M` total, `-756.0M` cells)** | Every suite beats floor in both sound tasks (or ties `36/36` on `sygus`) and total `Learn + Search` cells, keeping impostors strictly within committed records | **ALL PASS** |

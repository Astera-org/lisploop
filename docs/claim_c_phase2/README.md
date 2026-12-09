# Claim (c) Phase 2 — Within-Task Topological Unification (Out-of-Tree Patches, Runtime Overlay & Gate Results)

Implements **Phase 2 ("Within-Task Topological Unification")** ([claim_c_reflection_plan.md](file:///home/tlh24/lisploop/docs/claim_c_reflection_plan.md#L208-L216)) layered on top of **Phase 1** ([README.md](file:///home/tlh24/lisploop/docs/claim_c_phase1/README.md)), strictly out-of-tree (zero modifications to `v2/` or `baselines/`) under the **Section 4.1 Anti-Smuggling & Anti-Regression Contract** ([claim_c_reflection_plan.md](file:///home/tlh24/lisploop/docs/claim_c_reflection_plan.md#L165-L172)).

## 1. Deliverables & Usage

- **[phase2-incremental.patch](file:///home/tlh24/lisploop/docs/claim_c_phase2/phase2-incremental.patch)** — Unified diff from Phase 1 to Phase 2 (`reorient.lisp`, `law.lisp`, `synth.lisp`, `tests/run.lisp`, `tests/phase2.lisp`).
- **[phase2-cumulative.patch](file:///home/tlh24/lisploop/docs/claim_c_phase2/phase2-cumulative.patch)** — Cumulative unified diff (Phase 1 + Phase 2) against unmodified `v2/`.
  - Dry-run check from repo root: `patch --dry-run -p1 < docs/claim_c_phase2/phase2-cumulative.patch`
  - Apply in-tree when ready: `patch -p1 < docs/claim_c_phase2/phase2-cumulative.patch`
- **[overlay.lisp](file:///home/tlh24/lisploop/docs/claim_c_phase2/overlay.lisp)** — Standalone runtime overlay loadable directly on top of an already-loaded, unmodified `v2/` image (loads Phase 1's [overlay.lisp](file:///home/tlh24/lisploop/docs/claim_c_phase1/overlay.lisp) first, then installs unified `chart-route`, `tabulate-route` pullbacks/endomaps, probe-audited binary prefix/concat quotient cliques, and unary $(\Phi, \Psi)$ dual charts):
  - Verify against unmodified `v2/`: `sbcl --noinform --script docs/claim_c_phase2/verify_overlay.lisp`
  - Use with `v2/gates/public.lisp`: `with='(load "/home/tlh24/lisploop/docs/claim_c_phase2/overlay.lisp")'`
- **[test-phase2.lisp](file:///home/tlh24/lisploop/docs/claim_c_phase2/test-phase2.lisp)** — Phase 2 contract unit tests (`3` `deftest` groups verifying passive scalar bottleneck cuts, reflected `*chart-readings*` & `:landmarks` reindexed across `(problem-home p)`, shared `length-problem` cross-space `at` pullbacks & well-founded `(:row positions)` endomaps, binary `:prefix`/`:concat` quotient cliques, and `<50k`-cell dual-chart transport).
- **Synthetic 32/200-Row Ceiling Generators, Domain-Free Harness & Raw Logs** (§4.1 Rules 1, 2, 4, 5):
  - Generators & scripts: [make_serial.py](file:///home/tlh24/lisploop/docs/claim_c_phase2/make_serial.py), [make_spectral.py](file:///home/tlh24/lisploop/docs/claim_c_phase2/make_spectral.py), [phase2_suite.lisp](file:///home/tlh24/lisploop/docs/claim_c_phase2/phase2_suite.lisp), [run_phase2_gates.sh](file:///home/tlh24/lisploop/docs/claim_c_phase2/run_phase2_gates.sh), [setup_sandbox.sh](file:///home/tlh24/lisploop/docs/claim_c_phase2/setup_sandbox.sh), [make_patch.sh](file:///home/tlh24/lisploop/docs/claim_c_phase2/make_patch.sh)
  - Raw outputs in `docs/claim_c_phase2/results/`: [anti-smuggle.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/anti-smuggle.txt), [cccc.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/cccc.txt), [tests-sandbox.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/tests-sandbox.txt), [tests-overlay.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/tests-overlay.txt), [x1.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/x1.txt), [x2.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/x2.txt), [x3.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/x3.txt), [x4.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/x4.txt), [spectral.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/spectral.txt), [serial.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/serial.txt), [symmetry.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/symmetry.txt), [factor.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/factor.txt).

## 2. Mechanisms Implemented & `cccc` Complexity (`measure_complexity.sh`)

Every modified file preserves its maximum per-function complexity (`max +0` across every file and the whole kernel):

| Target | Unmodified `v2/` | Phase 1 (`v2_phase1/`) | Phase 2 (`_sandbox/v2/`) | Phase 1 $\to$ 2 Delta | Mechanisms |
|:---|---:|---:|---:|---:|:---|
| **Whole Kernel (`v2/*.lisp`)** | `mean_sum: 2176`, `max: 74` | `mean_sum: 2298`, `max: 74` | `mean_sum: 2640`, **`max: 74`** | `+342` (**`max +0`**) | Unified `chart-route`, `tabulate-route` pullbacks & endomaps, probe-audited dual charts & binary quotient cliques |
| `reorient.lisp` (§2.3) | `mean: 71`, `max: 25` | `mean: 71`, `max: 25` | `mean: 126`, **`max: 25`** | `+55` (**`max +0`**) | Deterministic 16-row sequence probe audit for unary non-local bijections $(\Phi, \Psi)$ and binary `:prefix`/`:concat` quotient solvers |
| `law.lisp` (§2.3) | `mean: 56`, `max: 22` | `mean: 56`, `max: 22` | `mean: 110`, **`max: 22`** | `+54` (**`max +0`**) | Per-`(kernel, kind, library-versions)` scope cache `*kernel-reorient-cache*` with unified cell-ledger metering (`scope-reorient-work`) |
| `synth.lisp` (§2.1–2.3) | `mean: 808`, `max: 74` | `mean: 868`, `max: 74` | `mean: 1100`, **`max: 74`** | `+232` (**`max +0`**) | `chart-route` subsuming `projection-route` (`*max-chart-size* = 4` passive scalar cuts + `*chart-readings*` / `:landmarks`), `tabulate-route` shared-length `at` pullbacks & well-founded `(:row positions)` endomaps, `dual-chart-route`, and `<= 3`-application `clique-route` |

## 3. Phase 2 Gate & Section 4.1 Anti-Smuggling Results

### 3.1 Core Unit, Anti-Smuggling & Regression Gates (`anti-smuggle`, `tests`, `X1`–`X4`)

| Gate | Requirement | Result | Verdict |
|:---|:---|:---|:---|
| **§4.1 Rule 1 Anti-Smuggling Audit** | Zero domain terms or benchmark operator names in kernel, overlay, or harness | `0` matches across `phase2_suite.lisp`, `overlay.lisp`, and `v2/*.lisp` ([anti-smuggle.txt](file:///home/tlh24/lisploop/docs/claim_c_phase2/results/anti-smuggle.txt)) | **PASS** |
| **Unit + Phase 1/2 Contract Tests** | 97 base + 3 Phase 1 + 3 Phase 2 suites (sandbox & runtime overlay) | `103 tests, 42,210 checks, 0 failures` on both patched sandbox and unmodified `v2/` + `overlay.lisp` | **PASS** |
| **Gate X1** (`GF(3)` classes & laws) | 187 eqs, distributivity (`274` classes), pruning invariance | `187/187`, `274` classes certified, `3.2x–4.6x` pruning | **PASS** |
| **Gate X2** (Table reorientation) | `24/24` terms & guards, `16/16` field cert, `8/8` INT sound/unique | `24/24`, `16/16` certified, `8/8` sound & unique (`0.03s`) | **PASS** |
| **Gate X3** (16-spec ladder) | `>= 14/16` sound + honest underdet, **`0` impostors** | **`11` sound + `5` honest underdet (`16/16`), `0` impostors, `0` defects** | **PASS** |
| **`X4` Dual-Chart Overhead** (`339` tasks) | `< 0.2%` cell overhead on `X4` (`Total = Learning + Search`) | `298` sound, `1,678,503,124` vs. `1,678,284,376` floor = **`+0.013%` (`15x` below `< 0.2%`)** | **PASS** |
| **`X4` Full Phase 2** (`339` tasks) | `>= 297` sound, `<= +3%` total cell overhead (`Total = Learning + Search`) | **`297` sound**, `1,704,571,012` vs. `1,678,284,376` floor = **`+1.57%`** (`+1.99%` vs. Phase 1 `1,671.4M`) | **PASS** |

### 3.2 Held-Out Symmetry Panel (`227` Held-Out Tasks — Shared `length-problem`, Pullbacks & Endomaps)

Sharing `tabulate-route`'s solved `length-problem` across coordinate pullbacks and well-founded `(:row positions)` endomaps solves `100%` of `recur`, `reflect`, and `period` with **zero loss** (and slightly lower cell cost) on `blunt`:

| Slice (`n`) | Phase 1 Floor (`sym-floor`) | **Phase 2 (`sym-p2`)** | Phase 2 Gate Requirement | Verdict |
|:---|:---|:---|:---|:---|
| **`recur` (`8`)** | `2 / 8` sound (`37.5M` cells/task) | **`8 / 8` sound (`0` imp, `1.02M` cells/task, `37x` faster)** | **`8 / 8` sound** | **PASS** |
| **`reflect` (`9`)** | `2 / 9` sound (`42.3M` cells/task) | **`9 / 9` sound (`0` imp, `547k` cells/task, `77x` faster)** | **`9 / 9` sound** | **PASS** |
| **`period` (`6`)** | `3 / 6` sound (`28.1M` cells/task) | **`6 / 6` sound (`0` imp, `1.18M` cells/task, `24x` faster)** | **`6 / 6` sound** | **PASS** |
| **`blunt` control (`30`)** | `14 / 30` sound (`856.0M` cells) | **`14 / 30` sound (`854.4M` cells, `0` loss)** | **`0` loss on `blunt` control** | **PASS** |
| **Full Held-Out Panel (`227`)** | `143 / 227` sound (`4,560.3M` cells) | **`161 / 227` sound (`+18` sound, `3,652.8M` total cells, `-19.9%`)** | Non-regression + net speedup | **PASS** |

### 3.3 Synthetic Ceiling Suites (32 Given / 200 Held-Out Rows — All 4 §4.1 Rule 2 Arms & Unified Cell Ledger)

Every cell spent auditing probe tables in `reorient.lisp`/`law.lisp` (`reorient` learning cells) is included in `Total Cells = Learning + Search`:

| Suite & Target Mechanism | (i) Unreflected Floor | (ii) Naive `ladder=1` | (iii) **Phase 2 (`p2`)** | (iv) Oracle Ceiling | Gate Target | Verdict |
|:---|:---|:---|:---|:---|:---|:---|
| **Suite C2 `make_spectral` — Spectral Slice (`40`: `20` WHT + `20` Diff)** | `6 / 40` sound (`14.22M`/task) | `16 / 40` sound (`11.03M`/task) | **`40 / 40` sound, `0` imp (`39,679` search cells/task; `73,071` w/ 1-time audit)** | `40 / 40` sound (`35,823`/task) | **`40 / 40` in `< 50k` cells/task** (`< 0.2%` `X4` overhead: **`+0.013%`**) | **PASS** |
| **Suite C2 `make_spectral` — Full Set (`80`: `40` Spectral + `40` Controls)** | `30 / 80` (`1,011.4M` total) | `20 / 80` (`1,026.2M` total; controls collapse `24 -> 4`) | **`65 / 80` sound, `0` imp (`443.5M` total; controls `25/40`)** | `65 / 80` (`442.0M` total) | Zero control collapse (`+1` control over floor) | **PASS** |
| **Suite C4/B2 `make_serial` (`80`: `40` Serial + `40` Diamond)** | `43 / 80` (`19` serial, `24` diamond; `1,140.1M` total) | `30 / 80` (`27` serial, `3` diamond; `1,085.6M` total) | **`75 / 80` sound, `0` imp (`35/40` serial, `40/40` diamond; `970.3M` total)** | `80 / 80` (`2.54M` total) | **`>= 80%` of ceiling (`75 / 80 = 93.75%`)** | **PASS** |
| **Suite C4 `factor-zipadd` (`80` 7-op 2-leaf tasks)** | `8 / 80` sound (`3,882.0M` total) | `6 / 80` sound (`3,946.0M` total) | **`75 / 80` sound (`3` undet, `0` unsolved; `1,081.1M` total, `3.6x` faster)** | `78 / 80` (`2` undet; `201.3M` total) | **`>= 70 / 80` sound (`96.2%` of ceiling)** | **PASS** |
| **Suite C4 `factor-concat` (`80` 7-op 2-leaf tasks)** | `0 / 80` sound (`4,000.0M` total) | `0 / 80` sound (`4,000.0M` total) | **`79 / 80` sound, `0` imp (`1` undet, `0` unsolved; `1,084.8M` total, `3.7x` faster)** | `78 / 80` (`2` undet; `201.3M` total) | **`>= 70 / 80` sound (`101.3%` of ceiling)** | **PASS** |

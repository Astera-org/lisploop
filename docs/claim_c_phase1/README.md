# Claim (c) Phase 1 — Out-of-Tree Patch, Runtime Overlay & Gate Results

Implements **Phase 1** ([claim_c_reflection_plan.md](file:///home/tlh24/lisploop/docs/claim_c_reflection_plan.md#L199-L207)) strictly out-of-tree (zero modifications to `v2/` or `baselines/`) under the **Section 4.1 Anti-Smuggling & Anti-Regression Contract** ([claim_c_reflection_plan.md](file:///home/tlh24/lisploop/docs/claim_c_reflection_plan.md#L165-L172)).

## 1. Deliverables & Usage

- **[phase1.patch](file:///home/tlh24/lisploop/docs/claim_c_phase1/phase1.patch)** — Unified diff against unmodified `v2/` (`record.lisp`, `synth.lisp`, `task.lisp`, `tests/run.lisp`, `tests/phase1.lisp`).
  - Dry-run check from repo root: `patch --dry-run -p1 < docs/claim_c_phase1/phase1.patch`
  - Apply in-tree when ready: `patch -p1 < docs/claim_c_phase1/phase1.patch`
- **[overlay.lisp](file:///home/tlh24/lisploop/docs/claim_c_phase1/overlay.lisp)** — Standalone runtime overlay loadable directly on top of an already-loaded, unmodified `v2/` image (uses weak `EQ` side-tables so existing `problem` and `record` struct layouts are not incompatibly redefined):
  - Verify against unmodified `v2/`: `sbcl --noinform --script docs/claim_c_phase1/verify_overlay.lisp`
  - Use with `v2/gates/public.lisp`: `with='(load "/home/tlh24/lisploop/docs/claim_c_phase1/overlay.lisp")'`
- **[test-phase1.lisp](file:///home/tlh24/lisploop/docs/claim_c_phase1/test-phase1.lisp)** — Contract & Kraft inequality unit test suite (`3` `deftest` groups adding exhaustively/densely checked Kraft bounds across `:int`, `:bool`, `(:seq :bool)`, `(:seq :int)`, `(:tuple :int :bool)`, store typing for `path`/`sig`/`reason`, amortized `component-fit-size`, `*strict-conditionals-only*`, `supported-determined-problem`, and 32-row 1-cell noisy recovery).
- **Harnesses & Logs** (zero task-shaped ASTs or domain terms in harness per §4.1 Rule 1):
  - [run_phase1_gates.sh](file:///home/tlh24/lisploop/docs/claim_c_phase1/run_phase1_gates.sh), [x4_suite.lisp](file:///home/tlh24/lisploop/docs/claim_c_phase1/x4_suite.lisp), [audit_1darc_det.lisp](file:///home/tlh24/lisploop/docs/claim_c_phase1/audit_1darc_det.lisp), [setup_sandbox.sh](file:///home/tlh24/lisploop/docs/claim_c_phase1/setup_sandbox.sh), [make_patch.sh](file:///home/tlh24/lisploop/docs/claim_c_phase1/make_patch.sh)
  - Raw outputs in `docs/claim_c_phase1/results/`: [tests.txt](file:///home/tlh24/lisploop/docs/claim_c_phase1/results/tests.txt), [x1.txt](file:///home/tlh24/lisploop/docs/claim_c_phase1/results/x1.txt), [x2.txt](file:///home/tlh24/lisploop/docs/claim_c_phase1/results/x2.txt), [x3.txt](file:///home/tlh24/lisploop/docs/claim_c_phase1/results/x3.txt), [public-phase1.txt](file:///home/tlh24/lisploop/docs/claim_c_phase1/results/public-phase1.txt), [public-strict-nodet.txt](file:///home/tlh24/lisploop/docs/claim_c_phase1/results/public-strict-nodet.txt), [x4-summary.txt](file:///home/tlh24/lisploop/docs/claim_c_phase1/results/x4-summary.txt), [det1d-audit.txt](file:///home/tlh24/lisploop/docs/claim_c_phase1/results/det1d-audit.txt).

## 2. Mechanisms Implemented & `cccc` Complexity (`measure_complexity.sh`)

| Target | Unmodified `v2/` | Phase 1 (`_sandbox/v2/`) | Delta | Notes |
|:---|---:|---:|---:|:---|
| **Whole Kernel (`v2/*.lisp`)** | `mean_sum: 2176`, `max: 74` | `mean_sum: 2298`, **`max: 74`** | **`+122`** (`max +0`) | `~+79` core Phase 1.1–1.3 + `~+43` bounded-exception noisy-channel MDL |
| `record.lisp` (§1.1) | `mean: 25`, `max: 12` | `mean: 68`, `max: 13` | `+43` | `:int` store columns `path` (`record-paths` table), `sig` (30-bit structural + `*vocabulary*` word-invariant mask, metered in `record-work`), `reason` (`0..4` in `*reason-names*`) |
| `synth.lisp` (§1.2–1.3) | `mean: 808`, `max: 74` | `mean: 865`, `max: 74` | `+57` | Kraft two-mode `correction-bits`, `component-fit-size` ($2^{-20}$ grid), `*strict-conditionals-only* t`, `supported-determined-problem` (`>= 3` rows & `>= 1/4` share in `index-route`), root `*residual-mdl*` (`*min-residual-rows* = 16`) |
| `task.lisp` (§1.2–1.3) | `mean: 70`, `max: 32` | `mean: 92`, `max: 31` | `+22` (`max -1`) | `find-rival` size guard (`<=`) + clean-row rival check & `adopt-residual-fit` |

## 3. Phase 1 Gate & Anti-Smuggling Results

### 3.1 Core Unit & Regression Gates (`tests`, `X1`, `X2`, `X3`)

| Gate | Requirement | Result | Verdict |
|:---|:---|:---|:---|
| Unit + Phase 1 Contract Tests | 97 base + 3 Phase 1/Kraft suites (`0` warnings) | `100 tests, 42,133 checks, 0 failures` (patched & overlay) | **PASS** |
| **Gate X1** (`GF(3)` classes & laws) | 187 eqs, distributivity (`274` classes), pruning invariance | `187/187`, `274` classes certified, `3.2x–4.6x` pruning | **PASS** |
| **Gate X2** (Table reorientation) | `24/24` terms & guards, `16/16` field cert, `8/8` INT sound/unique | `24/24`, `16/16` certified, `8/8` sound & unique (`0.03s`) | **PASS** |
| **Gate X3** (16-spec ladder) | `>= 14/16` sound+honest-underdet, **0 impostors restored** | **`11` sound + `5` honest underdet (`16/16`), `0` impostors, `0` defects** (`sum-all` conditional impostor held & replaced by sound `fold`; `seq-corr` conditional impostor eliminated) | **PASS** |

### 3.2 `X4` Held-Out Battery (339 Tasks) — Unified Cell Ledger & Noisy 32-Row Recovery

Every cell spent building `*vocabulary*` (`6,774,614` cells) and computing `*record*` `sig` word signatures (`~252k–1.03M` cells) is charged to `Total Cells = Learning + Search` (§4.1 Rule 5):

| Arm / Regime | Sound | Impostors | Underdet | Unsolved | Search Cells | Learning Cells (`vocab` + `rec`) | **Total Cells** | vs. Unmodified `v2` (`1,642.2M`) |
|:---|---:|---:|---:|---:|---:|---:|---:|---:|
| Unmodified `v2` (8-row `early`) | `297` | `3` | `25` | `14` | `1,642,218,005` | `0` | `1,642,218,005` | baseline |
| **Phase 1 `clean8-p1`** (8-row `early` + `*record*` + `*vocabulary*` `sig`) | **`298`** | `3` | `24` | `14` | `1,664,353,120` | `7,027,398` | **`1,671,380,518`** | **`+1.78%`** (`<= +3%`) |
| **Phase 1 `clean8-arm6`** (8-row `tentative` + `*record*` + `*vocabulary*`) | **`300`** | **`2`** | `24` | `13` | `1,558,512,429` | `7,026,654` | **`1,565,539,083`** | **`-4.67%`** (`<= +3%`, `<= 2` imp) |
| **Noisy 32-row Floor** (`noisy32-floor`, `noise=1`, `*residual-mdl* nil`) | `2` | `11` | `17` | `309` | `16,270,804,308` | `0` | `16,270,804,308` | floor (`0.6%` sound) |
| **Noisy 32-row Phase 1** (`noisy32-p1`, `noise=1`, default Phase 1) | **`308`** | **`2`** | `4` | `25` | `16,487,466,821` | `7,808,162` | **`16,495,274,983`** | **`308/339` (`>= 305` gate, `98.1%` of ceiling)** |
| **Clean 32-row Ceiling** (`clean32-p1`, `noise=0`, default Phase 1) | **`314`** | **`0`** | `4` | `21` | `3,217,399,316` | `7,768,564` | `3,225,167,880` | 32-row clean ceiling |

### 3.3 Public External Benchmarks (`1,476` Tasks) & `1D-ARC` Determined-Index Waste Audit

| Set (Tasks) | Strict No-Det Baseline (`*use-size-order* t`, `*use-determined* nil`) | Unmodified `v2` Record (`*use-size-order* nil`, `*use-determined* t`) | **Phase 1** (`*strict-conditionals-only* t`, `supported-determined-problem`) | Outcome |
|:---|:---|:---|:---|:---|
| **`lf250`** (250) | `92` sound, `1` imp (`7,859M`) | `116` sound, `10` imp (`6,984M`) | **`101` sound, `5` imp** (`7,389M`) | **Impostors cut `10 -> 5` (`-50%`)**, keeping `+9` sound over strict baseline |
| **`eclist`** / DreamCoder (217) | `150` sound, `5` imp (`2,657M`) | `168` sound, `13` imp (`1,561M`) | **`159` sound, `7` imp** (`2,119M`) | **Impostors cut `13 -> 7` (`-46%`)**, keeping `+9` sound over strict baseline |
| **`sygus`** (109) | `20` sound, `3` imp (off) | `34` sound, `1` imp (`1,449M`) | **`34` sound, `1` imp** (`1,449M`) | **100% of `determined-problem` gains retained (`public sygus: passed`)** |
| **`1darc`** (900) | — | `118` sound, `28` imp (`16,207M`) | **`109` sound, `23` imp** (`16,422M`) | **Impostors cut `28 -> 23`** (+ filters 1-held-out-row unconfirmed conditional coincidences); **determined-index wasted double-confirmations cut from `499 / 604` posed to `0 / 3` posed** |

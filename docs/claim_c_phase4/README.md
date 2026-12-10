# Claim (c) Phase 4A — Phase 3 Remediation & Full `X9` (Store-Native 1-WL, Capped Backtracking, Operator Analogies & Closed-Loop Relational Domains)

This directory packages the planning/code audit, Step 5 `1D-ARC` relational census, Phase 3 bugfix & complexity cleanup summary, **Part 4A (Full `X9`)** in-tree implementation, data-only relational & `AMO+ALO(9)` generators, and complete measured gate results on branch `hof`, reconciling:
- **[plan_v2c.md](file:///home/tlh24/lisploop/docs/plan_v2c.md#L599-L636)** (§5.9 Cross-Space Maps, §10 Risk 11, §11.1 Gate `X9` `L1448`),
- **[cross-space.md](file:///home/tlh24/lisploop/docs/research/cross-space.md)** (§M1 Selective Specs, §M2 Operator-Table Homomorphisms, §M3 1-WL + Individualization/Backtracking),
- **[claim_c_reflection_plan.md](file:///home/tlh24/lisploop/docs/claim_c_reflection_plan.md#L230-L236)** (§5 Phase 4.2 Closed-Loop 1-WL Conflict Motif Quotienting, $\ge 3\times$ net speedup gate), and
- **[claim_c_audit.md](file:///home/tlh24/lisploop/docs/claim_c_audit.md#L414-L420)** (§6 Step 5 Census, §10.1 Level 5, §10.3 Irreducible Primitives).

*(Note: Public `1D-ARC` sequence-to-run segmentation is paused per owner ruling pending interactive/CEGIS grounding; Part 4B Exploratory `X8` self-description follows Part 4A.)*

---

## 1. Bundled Files

- **In-Tree `v2/` Kernel & Official Gate `X9`:**
  - **[store.lisp](file:///home/tlh24/lisploop/v2/store.lisp#L118-L320)** — Store-native 1-WL colour refinement (`wl-refine`, `wl-round`, `rank-canonical-groups`, `wl-sexp`) and smallest-orbit individualization + capped backtracking (`find-space-map`, `wl-refine-pair`, `verify-space-map`), built directly on `reindex`, `collect`, and `group-rows` and metered under `:wl`.
  - **[reorient.lisp](file:///home/tlh24/lisploop/v2/reorient.lisp#L420-L545)** — Store-native operator-table analogy / homomorphism discovery (`discover-operator-analogies`, `analogy-probe-maps`, `homomorphism-holds-on-order-p`, `verify-homomorphism-fresh-p`), unifying within-type and cross-type homomorphisms $f(\mathrm{op}_1(a,b)) = \mathrm{op}_2(f(a), f(b))$ via `group-rows` base deduplication, three `(:row base)` `reindex` pullbacks, and 1-row early counterexample exit (no unsound flag pre-filter F1).
  - **[x9.lisp](file:///home/tlh24/lisploop/v2/gates/x9.lisp)** — Official `make -C v2 x9` gate testing Clause 1 (`8` selective specs without a hand-written aligner), Clause 2 (`:int -> :int` and `(:seq :int) -> :int` operator-table analogies as VM terms verified on `1,000` fresh out-of-range pairs), and Clause 3 (`wl-refine` / `find-space-map` + Risk-11 backtrack cap).
  - **[phase4.lisp](file:///home/tlh24/lisploop/v2/tests/phase4.lisp)** — In-tree unit & contract tests (`test-phase4-wl-refine-canonical-invariance`, `test-phase4-find-space-map-orbits-and-risk11-cap`, `test-phase4-operator-table-analogies`).
- **Phase 4A Out-of-Tree Relational Benchmarks & Verification Harness (`docs/claim_c_phase4/`):**
  - **[make_relational_tasks.py](file:///home/tlh24/lisploop/docs/claim_c_phase4/make_relational_tasks.py)** — Generates `24` keyless multi-space relational port-alignment synthesis tasks across `4` families (`6 × 7 = 42` training nodes, `30 × 8 = 240` held-out nodes/task) on degree-tied asymmetric digraphs where unary degree/value sorting cannot align node spaces.
  - **[make_amo_puzzles.lisp](file:///home/tlh24/lisploop/docs/claim_c_phase4/make_amo_puzzles.lisp)** & **[make_amo_puzzles.py](file:///home/tlh24/lisploop/docs/claim_c_phase4/make_amo_puzzles.py)** — Parallel compiled generator producing `100` training + `100` disjoint held-out `AMO+ALO(9)` constraint boards (`data/amo-train.sexp`, `data/amo-test.sexp`) with certified unique solutions and pure data-only 9-bit candidate masks.
  - **[phase4_suite.lisp](file:///home/tlh24/lisploop/docs/claim_c_phase4/phase4_suite.lisp)** & **[run_phase4_gates.sh](file:///home/tlh24/lisploop/docs/claim_c_phase4/run_phase4_gates.sh)** — End-to-end verification script writing reproducible logs to `results/`.

---

## 2. Phase 3 Cleanup & Bugfix Summary (Prerequisite 1.A)

Before landing Full `X9`, seven concrete defects and benchmark-shaped special cases identified in the Phase 3 audit were remediated across [kernel.lisp](file:///home/tlh24/lisploop/v2/kernel.lisp#L60-L67), [record.lisp](file:///home/tlh24/lisploop/v2/record.lisp#L49-L52), [reflect.lisp](file:///home/tlh24/lisploop/v2/reflect.lisp#L305-L795), and [synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp#L1690-L3275):

1. **Per-Kernel Isolation Restored ([kernel.lisp](file:///home/tlh24/lisploop/v2/kernel.lisp#L60-L67)):** Moved `chart-readings`, `route-policy`, and `learned-skeletons` from process-global `defvar`s into `defstruct kernel` so `fresh-kernel` and concurrent worker threads share zero mutable state (honoring the 2 Dec 2026 ruling).
2. **Dead Code Removed:** Deleted unused `*component-priors*`, `component-prior`, `priors-ht`, and `union-place-specs`.
3. **Confirmation-Phase Route Lockout Fixed ([synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp#L3220-L3265)):** Unified `effective-route-cost`, `problem-next-cost`, and `step-problem` via `confirming-under-policy-p`, relaxing route-policy multipliers to at most `2x` during non-strict confirmation so genuine `:fold` / `:select` tasks are no longer locked out behind large ahead-of-size fits.
4. **Direct `reflect-policy` Without `sig` Bitmask FCA ([reflect.lisp](file:///home/tlh24/lisploop/v2/reflect.lisp#L702-L770)):** Dropped the reintroduced `sig` `LOGAND` mask (and its `(1 . mask)` bug on `1x` winning routes), metered `reflect-policy` on the learning ledger, and cut `reflect.lisp`'s maximum function `cccc` from `41` to `29`.
5. **Distinct `:skeleton` Route Name & Honest Lower Bound ([record.lisp](file:///home/tlh24/lisploop/v2/record.lisp#L50), [synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp#L2846-L2863)):** Registered `:skeleton` in `*route-names*` (eliminating collision with built-in `:tabulate`) and included outer length `term-size` in `:bound`.
6. **Canonical Probe Index Coverage & Log Fix ([reflect.lisp](file:///home/tlh24/lisploop/v2/reflect.lisp#L308-L310), [phase3_suite.lisp](file:///home/tlh24/lisploop/docs/claim_c_phase3/phase3_suite.lisp#L452-L458)):** Extended `v0`/`v1` probe columns across `0..10` and fixed the destructive `nreverse` truncation in `+gained`/`-lost` reporting.
7. **Benchmark-Shaped `synth.lisp` Hooks Trimmed (`-60` `cccc`):** Removed `landmark-at-classes`, `algebraic-reading-replay`, `projected-strict-p`, `projected-combiner-size`, and `< 6`-row `:landmarks` special cases, lowering whole-kernel `cccc` from `3,240` to **`3,180`** while **improving** every held-out Phase 3 benchmark:
   - **`library-61`:** `lib61-wf-p3` shared-sound speedup improved **`2.76x -> 4.61x`** (`301.8M` total cells); 4-fold `lib61-lgo-p3` flipped from a `0.96x` regression (`+0` gained) to **`+1` sound (`map_adj_max`, `0` lost) and `1.50x` speedup (`404.5M` total cells)**.
   - **Public K-Fold CV:** `DreamCoder` (`eclist`) shared-sound speedup jumped **`1.00x/1.03x -> 1.58x/1.62x`** with **`0` lost tasks** (`ec067` recovered) and impostors reduced `8 -> 7` (`-236M` total cells); `LF250` rose from `120` to **`123` sound (`+6` gained, `-1` lost)** with **`1.28x/1.31x`** shared-sound speedup (`-246M` total cells); `SyGuS` improved to **`2.57x–3.98x`** (`36/36`, `0` lost).
   - **Synthetic Suites C1–C3:** `charts-p3` `85/100` sound (`109%` of `78/100` ceiling, `273.7M` cells, `0` imp); `dead-p3` `79/100` sound (`2.03x` speedup, `0` imp); `skel-wf-p3` `79/120` sound (`4.76x` shared-sound speedup) & `skel-lfo-p3` `65/100` sound (`4.75x`, `0` imp).

---

## 3. Step 5 `1D-ARC` Census Summary (`claim_c_audit.md` §6 Step 5)

Running the read-only Step 5 census across all `900` tasks (`18` families) of `1darc.sexp` established why blind pixel-level 1-WL + backtracking is the wrong abstraction for raw `1D-ARC` arrays:
- **`0 / 900` tasks have unique pixel colors**, and mean nonzero value-pullback fibers range from `2.0` (`1d-fill`) to `20.7` (`1d-denoising-mc`) identical pixels per row (`5^7..16^16` monochrome-bar symmetries).
- **`150 / 150` `1d-recolor-*` tasks (`cmp`, `cnt`, `oe`)** have **zero** input-to-output value pullback (`NewColor = 50/50`, requiring palette constants `2..9`) while being `100%` determined on a **contiguous-run relational graph** (`max_len`, `min_len`, `freq(len)`, `len % 2`).
- Per owner ruling, `1D-ARC` is paused alongside `Omniglot` for interactive/CEGIS grounding rather than hardcoding sequence-to-run segmentation into `v2/`.

---

## 4. Full `X9` Architecture & Measured Gate Results

### 4.1 Complexity (`cccc`) Report ([results/cccc.txt](file:///home/tlh24/lisploop/docs/claim_c_phase4/results/cccc.txt))

| File / Scope | Commit `b1c6a5c` (Raw Phase 3) | Cleaned Phase 3 (Step 1.A) | **Phase 4A (`Full X9`)** | Net Delta vs. Cleaned P3 (vs. `b1c6a5c`) | Max Function `cccc` |
|:---|---:|---:|---:|---:|---:|
| **[store.lisp](file:///home/tlh24/lisploop/v2/store.lisp)** | `253` | `253` | **`351`** | **`+98`** (`wl-refine` + `find-space-map`) | `55` (unchanged) |
| **[reorient.lisp](file:///home/tlh24/lisploop/v2/reorient.lisp)** | `136` | `136` | **`181`** | **`+45`** (`discover-operator-analogies`) | `25` (unchanged) |
| **[reflect.lisp](file:///home/tlh24/lisploop/v2/reflect.lisp)** | `319` (`max 41`) | `302` (`max 29`) | **`302`** | `0` (`-17` vs `b1c6a5c`) | **`29`** (`-12`) |
| **[synth.lisp](file:///home/tlh24/lisploop/v2/synth.lisp)** | `1,418` | `1,375` | **`1,375`** | `0` (`-43` vs `b1c6a5c`) | `50` |
| **Whole `v2/` Kernel** | **`3,240`** | **`3,180`** | **`3,323`** | **`+143`** (**`+83` net vs. `b1c6a5c`!**) | **`55` (`<= 55` gate)** |

### 4.2 Summary of All Phase 4A (`Full X9`) & Non-Regression Gates

| Gate / Benchmark | Requirement | Measured Result | Log File | Verdict |
|:---|:---|:---|:---|:---|
| **Anti-Smuggling Check** | `0` domain/puzzle terms or legacy shortcuts in `v2/` | **`0` matches** across `v2/*.lisp` and `v2/tests/phase*.lisp` | [anti-smuggle.txt](file:///home/tlh24/lisploop/docs/claim_c_phase4/results/anti-smuggle.txt) | **PASS** |
| **In-Tree Unit + Phase 1–4 Tests** | `110/110` pass, `0` warnings | **`110 tests, 42,270 checks, 0 failures`** | [tests.txt](file:///home/tlh24/lisploop/docs/claim_c_phase4/results/tests.txt) | **PASS** |
| **Official Gate `X9` (`make -C v2 x9`)** | Clause 1 selective (`8/8`, `0` imp); Clause 2 analogies (`0` false on `1,000` fresh rows); Clause 3 1-WL + Risk-11 cap | **Clause 1:** `8/8` sound, `0` imp (`12.75M` cells)<br>**Clause 2:** `23` int + `4` seq$\to$int VM terms (`length: cat->+`, `ssum: cat->+`, `smax: cat->imax`, `smin: cat->imin`), **`0` false on `1,000` fresh rows** (`802K` cells)<br>**Clause 3:** `4×C6` iso (`0` backtracks) & `5×C6` vs `4×C6+2×C3` Risk-11 cutoff verified (`0.41 s`) | [x9.txt](file:///home/tlh24/lisploop/docs/claim_c_phase4/results/x9.txt) | **PASS** |
| **Suite `X9-M3A`: Store 1-WL & Orbit Scaling** | Digraphs to $V=1,000, E=3,000$, trees, grids, `3`-regular orbits, non-iso & Risk-11 cap | **`12 / 12` cases exact** (`n=1,000` sparse in `5.8 ms`; `n=120` 3-regular orbits in `8.6 ms`; `5×C6` vs `4×C6+2×C3` capped at `513` backtracks in `18.3 ms`) | [phase4-suite.txt](file:///home/tlh24/lisploop/docs/claim_c_phase4/results/phase4-suite.txt) | **PASS** |
| **Suite `X9-M3B`: Keyless Relational Port-Alignment Synthesis** | `24` degree-tied relational tasks (`240` held-out rows/task), beats unaligned floor with `0` imp | **Floor (unaligned):** `0 / 24` sound (`96.00M` cells)<br>**`X9` (`find-space-map` + `reindex` + `solve-task`):** **`24 / 24` sound, `0` impostors, `2.98M` total cells (`32.27x` speedup, `136.7 ms`)** | [phase4-suite.txt](file:///home/tlh24/lisploop/docs/claim_c_phase4/results/phase4-suite.txt) | **PASS** |
| **Phase 4.2 Closed-Loop `AMO+ALO(9)` 1-WL Motif Quotienting** | `100` train $\to$ `100` disjoint held-out boards, `100/100` sound, **$\ge 3.0\times$ net `Total = Learn + Search` speedup** | Harvested `8` 1-WL motif classes (`x-wing` `V=9`, `locked-candidates` `V=5..6`) in `270,845` learn cells (`8.3 ms`):<br>**`amo-floor`:** `100/100` sound, `20,850` branches, `15,103,805` total cells<br>**`amo-x9-wl`:** **`100/100` sound, `1,728` branches (`12.07x`), `2,326,902` search + `270,845` learn = `2,597,747` total cells (`5.81x` NET speedup!)** | [phase4-suite.txt](file:///home/tlh24/lisploop/docs/claim_c_phase4/results/phase4-suite.txt) | **PASS (`5.81x >= 3.00x`)** |
| **Non-Regression Gates (`X1`, `X2`, `X3`, `make -C v2 public`)** | Zero regressions on all prior gates & 4 external public records | `X1`, `X2`, `X3` (`0` imp), and all 4 `public` suites (`lf250`, `eclist`, `sygus`, `1darc`: `451` sound, `40` imp) pass | [x1.txt](file:///home/tlh24/lisploop/docs/claim_c_phase4/results/x1.txt), [x2.txt](file:///home/tlh24/lisploop/docs/claim_c_phase4/results/x2.txt), [x3.txt](file:///home/tlh24/lisploop/docs/claim_c_phase4/results/x3.txt), [public-gate.txt](file:///home/tlh24/lisploop/docs/claim_c_phase4/results/public-gate.txt) | **ALL PASS** |

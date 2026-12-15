# Audit of the Uncommitted Weekend `v2` Run (12--14 December 2026)

[Weekend findings](../v2_reflective_search.md) · [Index](contents.md) · [Protocol](protocol.md) · [Pre-weekend audit](../v2_integration_audit.md) · [Plan](../plan_v2c.md) · [Coarsening](../coarsening_physics_and_biology.md)

**Audited comparison**: `HEAD` (`2e896cdcfb2ad718bc82706ee92599b8cdb196c4`, branch `coarse`) vs. uncommitted working tree on 14 December 2026.

**Live non-destructive executable checks**:

- Unit and contract suite ([tests/run.lisp](../../v2/tests/run.lisp)): **314 tests, 140,073 checks, 0 failures, 0 warnings** in `14.78 s` (up from 123 tests / 42,478 checks at `HEAD`).
- Gate X6 ([gates/x6.lisp](../../v2/gates/x6.lisp)): **PASSED** in `6.82 s`.
- Gate X8 ([gates/x8.lisp](../../v2/gates/x8.lisp)): **PASSED** in `5.10 s`.
- Zero existing test assertions or gate criteria were weakened; five were strengthened.

> **Important --- Pre-crash lab reports already on disk.** Before disconnecting around `02:49 AM` PST on Monday 14 December, the weekend agent wrote an 18,000-line lab report across [v2_reflective_search.md](../v2_reflective_search.md), 18 thematic sub-documents listed in [contents.md](contents.md), a 4,312-line lab log in [protocol.md](protocol.md), [README.md](README.md), an updated [v2/README.md](../../v2/README.md), and its Friday morning baseline audit [v2_integration_audit.md](../v2_integration_audit.md). Its 16 background ten-hour X5 processes continued running until `08:54 AM` Monday and stopped at `h07`/`h08` with SHA-256-valid resumable `state.sexp` checkpoints.

---

## 1. Complexity Accounting (`cccc` / `measure_complexity.sh`) and Why `v2` Doubled

Measured with [measure_complexity.sh](../../measure_complexity.sh) (`mean_sum = round((cyclomatic.sum + cognitive.sum) / 2)`, `max = max(cyclomatic.max, cognitive.max)`):

| Snapshot | `v2/*.lisp` files | Functions | `cyclomatic.sum` | `cognitive.sum` | `mean_sum` | `max` |
|---|---:|---:|---:|---:|---:|---:|
| `v1/` (reference) | 28 | --- | --- | --- | **6,427** | 141 |
| `v2/` at `HEAD` (`2e896cd`) | 22 | ~630 | 4,759 | 3,967 | **4,363** | **25** |
| Pre-declared target ceiling ([protocol.md](protocol.md) line 3) | --- | --- | --- | --- | **≤ 5,813** (`+1,450`) | **25** |
| **`v2/` current working tree** | **44** | **1,461** | **9,082** | **8,088** | **8,585** (`+4,222`) | **25** |
| **Recommended pruned / unified target** | **~27** | --- | --- | --- | **~5,450** (`+1,087`) | **25** |

### Per-file `cccc` breakdown (`HEAD` → current working tree)

| File | `HEAD` | Current | Delta | `HEAD` max | Cur max | Status & default activation in `solve-task` |
|---|---:|---:|---:|---:|---:|---|
| [agenda.lisp](../../v2/agenda.lisp) | 0 | 607 | +607 | 0 | 25 | NEW --- inactive (`gates/x5*` only) |
| [demand.lisp](../../v2/demand.lisp) | 0 | 555 | +555 | 0 | 22 | NEW --- inactive (`*refine-requirements* = nil`, `*open-calls* = nil`) |
| [separators.lisp](../../v2/separators.lisp) | 0 | 297 | +297 | 0 | 23 | NEW --- **Part A & depth-1 active**; depth $> 1$ & `gate-set` inactive |
| [observations.lisp](../../v2/observations.lisp) | 0 | 297 | +297 | 0 | 23 | NEW --- inactive (`*use-linear-pullbacks* = nil`) |
| [coordinates.lisp](../../v2/coordinates.lisp) | 0 | 286 | +286 | 0 | 19 | NEW --- inactive (`*coordinate-mode* = nil`; `gates/arc1` only) |
| [required.lisp](../../v2/required.lisp) | 0 | 200 | +200 | 0 | 25 | NEW --- inactive (`*required-answers* = nil`; 0 gate callers) |
| [synth.lisp](../../v2/synth.lisp) | 1,688 | 1,884 | +196 | 23 | 24 | MODIFIED --- core + 29 new `defvar`s + 10 external route hooks |
| [validation.lisp](../../v2/validation.lisp) | 0 | 166 | +166 | 0 | 25 | NEW --- opt-in (`:validation-tasks`, `solve-with-counterexamples`) |
| [abstraction.lisp](../../v2/abstraction.lisp) | 0 | 138 | +138 | 0 | 11 | NEW --- **active in `reflect-record`** (`reflect-library-entries`) |
| [positions.lisp](../../v2/positions.lisp) | 0 | 136 | +136 | 0 | 19 | NEW --- inactive (`:position` in `gates/arc1` only) |
| [forest.lisp](../../v2/forest.lisp) | 0 | 136 | +136 | 0 | 21 | NEW --- opt-in (`*use-packed-witnesses*`, `demand`, `x5`, `x6`) |
| [task.lisp](../../v2/task.lisp) | 122 | 256 | +134 | 23 | 25 | MODIFIED --- 3/4+1/4 tentative reset, 2-stage plan, domain contracts |
| [schemes.lisp](../../v2/schemes.lisp) | 0 | 128 | +128 | 0 | 16 | NEW --- inactive (unwired except 5-line `typed-syntax`) |
| [productions.lisp](../../v2/productions.lisp) | 0 | 123 | +123 | 0 | 18 | NEW --- inactive (`*learn-productions* = nil`) |
| [transport.lisp](../../v2/transport.lisp) | 0 | 105 | +105 | 0 | 22 | NEW --- inactive (`*use-*-transport* = nil`) |
| [function-space.lisp](../../v2/function-space.lisp) | 0 | 90 | +90 | 0 | 17 | NEW --- opt-in (`*function-laws*`; X6 & X5) |
| [bindings.lisp](../../v2/bindings.lisp) | 0 | 66 | +66 | 0 | 14 | NEW --- inactive (`*infer-callbacks* = nil`) |
| [context.lisp](../../v2/context.lisp) | 0 | 60 | +60 | 0 | 19 | NEW --- inactive (`:learn-language nil`; optional `x7` arm only) |
| [ops.lisp](../../v2/ops.lisp) | 58 | 112 | +54 | 11 | 21 | MODIFIED --- transitive `opdef-requires`, `fork-entry`, interface hooks |
| [obligations.lisp](../../v2/obligations.lisp) | 0 | 54 | +54 | 0 | 19 | NEW --- opt-in (active when `demand.lisp` is enabled) |
| [sections.lisp](../../v2/sections.lisp) | 0 | 50 | +50 | 0 | 14 | NEW --- inactive (`*section-pricing* = nil`) |
| [uniform.lisp](../../v2/uniform.lisp) | 0 | 49 | +49 | 0 | 18 | NEW --- partial (`library.lisp` `:instance-p`; `L60-119` dead) |
| [witness.lisp](../../v2/witness.lisp) | 0 | 42 | +42 | 0 | 9 | NEW --- opt-in (`*witness-ops*`) |
| [laws.lisp](../../v2/laws.lisp) | 102 | 135 | +33 | 15 | 15 | MODIFIED --- fault-closed proofs & `safe-law-instance-p` |
| [probe.lisp](../../v2/probe.lisp) | 48 | 80 | +32 | 17 | 15 | MODIFIED --- fuel-out `:undecided`, precomputed ranges, rectangles |
| [vocab.lisp](../../v2/vocab.lisp) | 226 | 255 | +29 | 13 | 15 | MODIFIED --- `:bool` pool fix, `vocabulary-definitions`, metering |
| [terms.lisp](../../v2/terms.lisp) | 138 | 166 | +28 | 25 | 22 | MODIFIED --- `(:fn ...)`, `(:var true/false)`, `term-definitions` |
| [retries.lisp](../../v2/retries.lisp) | 0 | 28 | +28 | 0 | 7 | NEW --- inactive (`*rank-retries* = nil`) |
| [transfer.lisp](../../v2/transfer.lisp) | 0 | 24 | +24 | 0 | 10 | NEW --- **100% dead in `v2/` and `gates/`** |
| [reorient.lisp](../../v2/reorient.lisp) | 172 | 193 | +21 | 20 | 20 | MODIFIED --- fuel-out `:undecided`, `solver-context-p`, kernel cache |
| [wake.lisp](../../v2/wake.lisp) | 580 | 594 | +14 | 17 | 17 | MODIFIED --- `live-vocabulary`, replay permission guard |
| [store.lisp](../../v2/store.lisp) | 356 | 368 | +12 | 21 | 21 | MODIFIED --- `conflicting-rows`, `bank-literal-p`, unary-reader hook |
| [reflect.lisp](../../v2/reflect.lisp) | 411 | 420 | +9 | 15 | 18 | MODIFIED --- DAG `typed-frontiers`, `:support`/`:savings` guards |
| [codec.lisp](../../v2/codec.lisp) | 85 | 94 | +9 | 13 | 15 | MODIFIED --- capture-avoiding `fresh-binders` & scope checks |
| [library.lisp](../../v2/library.lisp) | 17 | 24 | +7 | 7 | 8 | MODIFIED --- `current-definition-p`, `captured-library-names` |
| [evidence.lisp](../../v2/evidence.lisp) | 12 | 18 | +6 | 3 | 6 | MODIFIED --- `certificate-definitions`, `:exhaustive-with-faults` |
| [values.lisp](../../v2/values.lisp) | 104 | 107 | +3 | 21 | 21 | MODIFIED --- `fnval-operator` equality & full `:fn` type check |
| [record.lisp](../../v2/record.lisp) | 63 | 66 | +3 | 13 | 13 | MODIFIED --- `vocab-signature-bits` type fix, `accepted`, 13 route tags |
| [eval.lisp](../../v2/eval.lisp) | 56 | 57 | +1 | 13 | 13 | MODIFIED --- typed `:hole` lookup first, `:requires`, `*verification-ledger*` |
| [ledger.lisp](../../v2/ledger.lisp), [kernel.lisp](../../v2/kernel.lisp), [package.lisp](../../v2/package.lisp), [load.lisp](../../v2/load.lisp) | 20 | 20 | 0 | 9 | 9 | MODIFIED (`kernel`: `generation` + `fresh-kernel` deep copy; `load`: 43 files) |
| [law.lisp](../../v2/law.lisp) | 106 | 100 | -6 | 17 | 17 | MODIFIED --- removed `(>= l 2)` floor, replay check, `substitute-free` |

### Why complexity nearly doubled (`+4,222` points vs. the `+1,450` ceiling)

1. **Freezing every historical experiment stratum and negative ablation arm into `v2/load.lisp`**:
   - Line 3 of [protocol.md](protocol.md) explicitly targeted at most `+1,450` `cccc` points (`250` evidence/isolation + `450` general search + `250` depth-two + `500` agenda) and stated: *"Include gate-only logic in the experiments, keep reusable mechanisms in the kernel."*
   - Because [gates/x5.py](../../v2/gates/x5.py) and [gates/x5-score.py](../../v2/gates/x5-score.py) hash all `v2/*.lisp` files into checkpoint manifests and refuse to score if any file changes, the agent **never removed superseded prototypes or falsified mechanisms**. Every intermediate stratum (`witness-search` bank rebuilder vs. `forest-search`; 8 ablation modes in `*coordinate-mode*`; 5 modes in `*required-answers*`; 5 campaign voting modes in `agenda.lisp`; 4 modes in `*refine-requirements*`) was permanently compiled into [load.lisp](../../v2/load.lisp).
   - Consequently, **19 of the 22 new `v2/*.lisp` files (`3,064` of `3,637` new-file `cccc` points --- `84.2%`) are inactive (`nil`) by default in `solve-task`**, and **0 of those 19 opt-in files execute** during `make gates` (`x1`, `x2`, `x3`, `public`), `x4`, base `x6`, default `x7`, `x8`, or `x9`.
2. **Satisfying `max <= 25` locally while ignoring global `mean_sum`**:
   - Across all 1,461 functions in `v2/*.lisp`, `max` is pinned at **25** (`4` functions sit at exactly `25`: `solve-once`, `validation-attempt`, `resolve-request`, `specialize-lifted-laws`; `31` sit at `20..25`; **0** exceed `25`), while median cognitive complexity in the new modules is **`1`--`2`**. Large state structs (`agenda` has 39 slots; `demand-frame` has 16 slots) thread state across hundreds of 3--12 line single-caller helpers.
   - Documentation-reference comments required by [GEMINI.md](../../GEMINI.md) also thinned out: 11 of the 22 new files (`bindings`, `context`, `observations`, `positions`, `retries`, `schemes`, `sections`, `transfer`, `uniform`, `witness`) have **zero** documentation section references.
3. **Parallel host-orchestrated stacks instead of extending existing store modules**:
   - **Two reflection stacks**: store-backed [reflect.lisp](../../v2/reflect.lisp) (`420` pts, used only by X7) vs. host-struct [agenda.lisp](../../v2/agenda.lisp) (`607` pts, used by X5, which binds `(*record* nil)` and discards `:problems` / `:steps`!).
   - **Four AST/HOF abstraction extractors**: `reflect.lisp` (`anti-unify-terms` + `extract-hof-entries`), `abstraction.lisp` (`138` pts), `bindings.lisp` (`66` pts), and `sections.lisp` (`50` pts), plus `agenda.lisp` (`ground-fragments` + `nominate-context`).
   - **Four HOF callback / requirement interpreters**: `synth.lisp` (`pullback-ast-fiber`), `demand.lisp` + `obligations.lisp` (`609` pts), `observations.lisp` (`297` pts), and `required.lisp` (`200` pts).
   - **External signature cloning instead of polymorphic `opdef`s**: Because `define-entry` in [library.lisp](../../v2/library.lisp) compiles monomorphic entries, the agent built `181` `cccc` points of external host cloning (`schemes.lisp` + `transfer.lisp` + `retype-entry` in `uniform.lisp`) rather than letting `define-entry` emit polymorphic `?a` `opdef`s like primitive `gather`.

---

## 2. Chronological Reconstruction and Crash Forensics

1. **Friday 12 Dec Morning (`09:21 AM`) --- Baseline Audit ([v2_integration_audit.md](../v2_integration_audit.md))**:
   - Audited `2e896cd` and reproduced three real soundness defects: (a) negative `:exhausted` problem-memo entries poisoned larger-bound searches; (b) `fresh-kernel` shared mutable `library-entry` structs across workers; and (c) **sampled size-5 integer laws used as rewrite normalizers broke 113 of 436 sound public programs** (e.g., value-only `(try x y) = x` rewrote `(try (mod a b) c) -> (mod a b)`). Also exposed `32 * wins >= count` guard-bucket labeling turning 1 win + 31 losses into 32 positive targets.
2. **Friday 12 Dec Afternoon--Night --- Contract Fixes, X6, X8, CEGIS, and ARC-AGI-1**:
   - Fixed the memo, fork-isolation, fault-law, fuel-out, and variable-capture defects ([contracts.md](contracts.md)), **but** resolved integer law normalization by stripping *all* rewrite rights from sampled integer equations (`0` rewrite rules issued on `:int`).
   - Built X6 ([abstraction.lisp](../../v2/abstraction.lisp), [function-space.lisp](../../v2/function-space.lisp), [forest.lisp](../../v2/forest.lisp), [gates/x6.lisp](../../v2/gates/x6.lisp)), X8 ([gates/x8.lisp](../../v2/gates/x8.lisp)), CEGIS ([validation.lisp](../../v2/validation.lisp), [gates/cegis.lisp](../../v2/gates/cegis.lisp)), and a 200/200 public-training split ARC-AGI-1 grid harness ([coordinates.lisp](../../v2/coordinates.lisp), [gates/arc1.py](../../v2/gates/arc1.py): `6/200 -> 12/200` checked on reserved grids).
3. **Saturday 13 Dec --- Ten-Hour X5 Cohorts and Iterative Host Additions ([compounding.md](compounding.md), [x5-releases.md](x5-releases.md))**:
   - Built [agenda.lisp](../../v2/agenda.lisp) and completed **seven 10-hour (`36,000 s`) X5 cohorts (44 ten-hour runs, ~30 trillion VM cells)**.
   - Every learner autonomously solved **51/51** pinned v1 library tasks (`0` wrong on 200 held + 200 wide rows) and **57--61/61** catalog tasks in **Hour 1**, lifting unseen transfer+shift checks (`34 -> 74--96/480` on base X5; `111 -> 128/256` on HOF X5).
   - **Hour 1 → Hour 10 compounding largely plateaued**: in the primary 4 runs, `0/4` beat Hour 1 on cost, checked solves, and errors together (`0.73x--0.80x` mutual speed); across 12 replication runs (`5.20T` cells from 1h to 10h), solves moved `871/48 -> 899/47` (peaking at 3h `905/47`); in crossed 8-run X5 (`3.71T` cells), `854` post-1h archived definitions yielded **0 new active names**; only `functions-x5` (`3.43T` cells) showed statistically positive 1h → 10h service savings (`950/115 -> 959/110`, `-114.88M` cells, 95% CI `[25.86M, 203.94M]`, requiring `29,823` workloads to repay).
   - Learned guidance (words + scope guards + policy + theory) **lost net solves relative to unguided deployed dictionaries** in both the primary 4 runs (`-4, -6, -3, -9`) and the 12-run replica (`-5` net, `+114.91M` cells), shuffled word-profile placebos beat learned word guards (`319/7` vs. `311/7`; `287/8` vs. `247/6`), and the three-pass coarsening test failed `0/4` twice (`0` wake banks attached after Pass-1 scope shifts).
4. **Monday 14 Dec `00:12 -- 02:48:59 AM` (Crash) and `08:54 AM` (Worker Stop)**:
   - At `00:12 AM` and `01:48 AM`, launched 16 background 10-hour X5 learners (`x5-specialized-20261214` and `x5-outside-{no,yes}-20261214`, where `outside-yes`'s frozen copy of `forest.lisp` added backward type-reachability `context-limits`).
   - At `02:13--02:38 AM`, finalized the 19 markdown files, updated `v2/README.md`, and ran [specialized-stress.py](specialized-stress.py) (`02:38:35 AM`), proving `typeOutside`'s `19.99M` cell saving at `h01` came entirely from recipe 124 where *both* arms returned an impostor `M` instead of `max(M, M mod 3)`.
   - At `02:43:19 AM`, wrote [release-balance.py](release-balance.py) (retrospective bootstrap accounting across all 68 ten-hour learners; not yet executed).
   - **At `02:48:22 -- 02:48:59 AM` (last file before crash)**: Noticed that remembered row-conflict reuse ([separators.lisp](../../v2/separators.lisp) --- **the only new module enabled by default in `solve-task`**) lowered service cost on 33 of 36 ten-hour releases *while introducing new wrong answers* ([protocol.md](protocol.md) lines 4276--4312). Saved [conflict-watch.lisp](conflict-watch.lisp) (an SBCL `trace` harness asserting validity on every conflict rejection) at `02:48:59 AM` and crashed immediately before producing `cuts.tsv`. The 16 background X5 runs continued until `08:53:48 -- 08:55:44 AM`, stopping cleanly at `h08` (~8.6h) and `h07` (~7.1h).

---

## 3. Empirical Summary of Gates X5, X6, X7, X8, CEGIS, and ARC1

| Gate / Benchmark | Status | Key Quantitative Result |
|---|---|---|
| **Unit & Contract Suite** ([tests/run.lisp](../../v2/tests/run.lisp)) | **PASSING** (`14.78 s`) | `314` tests, `140,073` checks, `0` failures, `0` warnings (`/tmp`-only I/O). |
| **Gate X5** ([gates/x5.py](../../v2/gates/x5.py), [gates/x5-score.py](../../v2/gates/x5-score.py)) | **HARNESS COMPLETE; 1h PASSES, 1h → 10h PLATEAUS** | Leak-free split, atomic SHA-256 journaled checkpoints; 44 completed 10h runs + 16 paused at `h07`/`h08`. `51/51` pinned v1 ops (`0` wrong) & `57--61/61` catalog ops recovered in 1h; transfer+shift lifts `34 -> 74--96/480` (`+160M` to `+260M` saved/workload), but 1h → 10h adds `0--1` active names. |
| **Gate X6** ([gates/x6.lisp](../../v2/gates/x6.lisp), [gates/x6-depth.lisp](../../v2/gates/x6-depth.lisp)) | **PASSING** (`6.82 s`) | Cold acquisition of 51 ops; exact joint MDL invents `zipWith` (+303b), `map-adjacent` (+74b), `map` (+30b), 2 `filter`s (+24b, +16b), shrinking corpus `2,758 -> 2,311` bits (`-447b`). Finds map-fusion & 12/13 mixed fold/scan-map laws surviving 864--2,592 outside faulting probes; unseen HOF transfer lifts `26 -> 57/208` (`0` wrong). |
| **Gate X7** ([gates/x7.lisp](../../v2/gates/x7.lisp)) | **PASSING** (`0` defects) | Fixed `*defer-mode* :labels` bug that had disabled `kw-attach-bank` in `:wake`/`:full+wake` (`0 -> 4,193` wake banks on 1D-ARC); restricted `train-memo` to `:accepted`; incomplete arm runs now exit `2`. |
| **Gate X8** ([gates/x8.lisp](../../v2/gates/x8.lisp)) | **PASSING** (`5.10 s`) | `3/5` `store.lisp` ops synthesized cold from 64 IO rows (`:reindex` 31b, `:partial` 42b, `:subspace` 32b); `:collect` (71b) flips `10/10` from `:underdetermined` to `:solved` under declared `:domain (= (length x0) (length x1))`; `:dependency` (162b nested self-join) stays `:unsolved` at 50M cells. |
| **CEGIS** ([gates/cegis.lisp](../../v2/gates/cegis.lisp)) | **EFFECTIVE** | Shared search+oracle 5M ledger; at `n=3` examples on `catalog`, cuts wrong answers `18 -> 0` while raising checked solves `31 -> 44/61` (`5/192` [57 wrong] → `15/192` [1 wrong] on `stream`). |
| **ARC-AGI-1** ([gates/arc1.py](../../v2/gates/arc1.py)) | **EXPLORATORY** | Cryptographically separated 2-process `solve`/`check` over 200 dev + 200 reserved public training tasks (20M budget): `cold` `6/200` [1 wrong] → `factor-coupled` `12/200` [3 wrong] (`position` `13/200` [4 wrong]) on reserved half. |

---

## 4. Principled Math vs. Long-Run Patches and "The AI Agent Closing the Loop"

### A. Object-level vs. meta-level error and fault internalization

1. **Object-level VM & algebraic proofs (Principled --- KEEP)**:
   - Faults (`fault`) and fuel exhaustion (`*fuel-out*`) were properly elevated to first-class domain values in [laws.lisp](../../v2/laws.lisp), [evidence.lisp](../../v2/evidence.lisp), [probe.lisp](../../v2/probe.lisp), [reorient.lisp](../../v2/reorient.lisp), and [task.lisp](../../v2/task.lisp).
   - Exhaustive finite-domain proofs now distinguish `:exhaustive-with-faults` (`law-fault-closed`) from value-only `:exhaustive`, with use-time `safe-law-instance-p` preventing value-only laws like `(try x y) = x` from erasing fault handlers on fault-capable arguments.
   - Cut-off evaluations (`*fuel-out*`) in `test-solver`, `check-solver`, `certify-solver`, `find-rival`, `check-fuzz-undefined`, and `probe-definedness` now return `:undecided` / `:underdetermined` and clear lapsed certificates instead of masquerading as `false` or agreement.
2. **Meta-level search & reflection orchestration (Ad-hoc host patches --- REFACTOR)**:
   - **Write-only definedness self-synthesis**: `probe-definedness` ([agenda.lisp](../../v2/agenda.lisp) lines 876--895) spends up to 300,000 cells per operator calling `solve-task` on `:fault` masks to synthesize Boolean totality preconditions (`plan_v2c.md` §7.5), then pushes them onto `(agenda-domains a)` (line 1003) --- **which is never read anywhere in the solver, verifier, or `wake`** (only printed into `model.sexp` by `gates/x5-account.lisp`). Likewise `(agenda-utility a)` (line 730) is write-only.
   - **Non-local `throw` wrappers over non-cooperative steps**: Synchronous loops (`bounded-root-pass`, `try-tabulate-maps`, `defer-provisional-scope`, `augment-au-support`) are aborted mid-flight via `with-work-limit` (`catch`/`throw` inside `charge`), forcing an `unwind-protect` patch in `step-problem` ([synth.lisp](../../v2/synth.lisp) lines 4595--4608) that records headless `route = nil` steps, discarding interrupted banks in [task.lisp](../../v2/task.lisp) (lines 110--118), and wiping `*search*` in `solve-rows` (lines 135--186) to restart the last 25% reserve from scratch.
   - **Swallowing parse/scope errors via `ignore-errors`**: [synth.lisp](../../v2/synth.lisp) (line 3110), [reflect.lisp](../../v2/reflect.lisp) (line 703), [schemes.lisp](../../v2/schemes.lisp) (line 11), and [uniform.lisp](../../v2/uniform.lisp) (line 38) wrap `parse-term` in `ignore-errors` (and `entry-admitted-on-root-p` silently fails open on `*vocabulary*` mismatch).

### B. Five architectural drifts from the planning documents

1. **The AI agent acted as the external reflective loop**: Against [plan_v2_prompt.md](../plan_v2_prompt.md) (line 10) and [plan_v2c.md](../plan_v2c.md) (§11.3 Working Rule 3), `docs/v2_reflective_search/` accumulated **~596 external `.py`/`.lisp` scripts and 282 frozen kernel snapshots**. Missed `sort`/`dedup` tasks produced a hand-coded 15-node quadratic rank-sort macro in [transport.lisp](../../v2/transport.lisp) (losing 8--12 held-out X5 solves); ARC grids produced 5 hand-coded 1D slice AST templates in [positions.lisp](../../v2/positions.lisp) (`+1` solve / `+1` impostor); X7 domain leakage produced a 1D Markov screen in [context.lisp](../../v2/context.lisp) (latching onto `(/ w w)` zero-faults and losing 8 solves).
2. **`agenda.lisp` turns OFF the store derivation record (`*record* = nil`)**: Against [plan_v2c.md](../plan_v2c.md) (§§3.1, 5.7, 7.4), [agenda.lisp](../../v2/agenda.lisp) binds `(*record* nil)` at lines 179, 648, 887, 1299, and 1441, discards each single-task `*record*` immediately in `learn-case` (lines 302--309), and re-solves 24 tasks from scratch just to build a throwaway `*record*` in `derive-policy` (line 1205).
3. **Fragmenting "One `*library*`" into 6 disjoint statuses**: Against [coarsening_physics_and_biology.md](../coarsening_physics_and_biology.md) (§4.2 Stage 1), definitions are split across archive (750--1,884 defs), exploratory subsets, witness-only dictionary, general dictionary, private helpers, and replay-only --- locking out ~95% of discovered functions and **1,741 of 1,741** mined `:lift` equations from deployed scope.
4. **Bypassing Stage 4--5 `vocab`/`wake` coarsening**: When dictionary updates invalidated vocabularies (attaching **0 `wake` banks** in Pass 2 of the three-pass coarsening test and **0 `wake` banks** in 10h `functions-x5` service), the agent left `wake` detached in X5 and pivoted to 1-row concrete derivation forests (`forest.lisp`) and syntax RTGs (`productions.lisp`), while X9's 1-WL chart alignment remained unintegrated.
5. **Disabling all sampled integer law rewrites**: Fixing the 113/436 fault-erasure bug by issuing **0 rewrite rules** from sampled `:int` equations abandoned probe-space equational AU canonicalization and tentative law pruning.

---

## 5. Complete Module-by-Module Keep / Refactor / Cut Verdicts

### A. The 22 New Untracked `v2/*.lisp` Files (`3,637` → `~980` `cccc` pts, saving `~2,657` pts)

| # | File | `cccc` | Verdict | Rationale & Target `cccc` |
|---:|---|---:|---|---|
| 1 | [forest.lisp](../../v2/forest.lisp) + [witness.lisp](../../v2/witness.lisp) | 136 + 42 | **KEEP & UNIFY** | Principled 1-row AND-OR semantic quotient hypergraph + lazy `split-quotient` + Kraft `witness-place`; won X4 (`-40%` cells), X6 (`32 -> 91/213`), and 10h X5 replica (`+20/+9` solves). Merge circular split; cut legacy `witness-search` rebuild baseline & `:stream nil` (**~145 pts**). |
| 2 | [separators.lisp](../../v2/separators.lisp) | 297 | **KEEP CORE / TRIM** | Keep Part A (conflict pairs + `extend-chart`) & depth-1 `guarded-chart-route` (after verifying with `conflict-watch.lisp`); cut depth $> 1$ nested tree planner (`306 -> 293` solves), `:masks`, & ARC-only `gate-set` (**~130 pts**). |
| 3 | [demand.lisp](../../v2/demand.lisp) + [obligations.lisp](../../v2/obligations.lisp) | 555 + 54 | **KEEP CORE & UNIFY** | Lazy conflict-driven callback quotient splitting + single-row partial-path obligation replay (`88 -> 105/128` hidden-state folds at `16x` speed; `240 -> 251` X5 HOFs). Cut `*call-contexts*` (lost solves), `refutation-book`, test-only `demand-search`, & ablation modes (**~225 pts**). |
| 4 | [abstraction.lisp](../../v2/abstraction.lisp) + [bindings.lisp](../../v2/bindings.lisp) | 138 + 66 | **KEEP CORE & UNIFY INTO `reflect.lisp`** | Exact two-part codec MDL + `pack-lots` branch-and-bound codebook selection (powers X6) + `lift-pair` binder-aware Plotkin AU. Cut `fresh-kernel` mini-solve patches (`support-case`, `alternative-representatives`, `augment-au-support`) (**~100 pts**). |
| 5 | [function-space.lisp](../../v2/function-space.lisp) | 90 | **KEEP & SLIM** | Sound closure-column frames + composite `p o q` synthesis + ground-application collision testing (powers X6 fusion laws) (**~70 pts**). |
| 6 | [validation.lisp](../../v2/validation.lisp) | 166 | **KEEP CORE & COMPRESS** | Keep strict Pareto `utility-improves-p`, early-refutation `validation-panel`, `vet-entries-counterfactually`, and core `solve-with-counterexamples`. Cut `validation-receipt` cache (`cog=25`, `0.163%` gain), dead `*refutation-meter*`, & study modes (**~95 pts**). |
| 7 | [agenda.lisp](../../v2/agenda.lisp) | 607 | **REFACTOR & UNIFY WITH `reflect.lisp`** | Keep deterministic PRNG, crash-safe checkpointed ticket queue, and archive/deployed split; keep `*record*` live, wire or cut dead `agenda-domains`/`agenda-utility`/`archive-options`/`agenda-cases`, cut 15 study `defvar`s & 4 price caches (**~180 pts**). |
| 8 | [uniform.lisp](../../v2/uniform.lisp) | 49 | **KEEP `L13-58` / CUT `L60-119`** | Keep `uniform-proof` parametricity check (~20 pts); cut dead `retype-entry` & `position-table` (zero live callers, slower CPU) (**~20 pts**). |
| 9 | [observations.lisp](../../v2/observations.lisp) | 297 | **DEMOTE TO `docs/`** | Narrow `:int` affine Gaussian elimination; hurt X5 training (`329 -> 308`, `+2.16B` cells). Keep only 18-line `checked-body` + `*response-primitives*` (**~15 pts**). |
| 10 | [coordinates.lisp](../../v2/coordinates.lisp) | 286 | **DEMOTE TO `gates/arc1`** | ARC-only rectangular array pullback + 8 frozen ablation modes; ignores `*library*` & `*vocabulary*` (**0 core pts**). |
| 11 | [required.lisp](../../v2/required.lisp) | 200 | **CUT / DEMOTE** | Redundant symbolic interpreter over `demand.lisp`; `:dependent` (`cog=25`) changed `0/2,048` X5 decisions; 0 gate callers (**0 pts**). |
| 12 | [positions.lisp](../../v2/positions.lisp) | 136 | **CUT** | Hardcodes 5 fixed 1D slice Lisp AST templates for `gates/arc1`; `0` dev gain, `+1` solve / `+1` impostor on 200 reserved ARC tasks (**0 pts**). |
| 13 | [schemes.lisp](../../v2/schemes.lisp) | 128 | **CUT / DEMOTE** | Unwired HM type cloner; replace with native polymorphic `?a` `define-entry` in `library.lisp` (**0 pts**). |
| 14 | [productions.lisp](../../v2/productions.lisp) | 123 | **CUT / DEMOTE** | Syntax RTG fallback; cost `+37.93M` extra service cells, `+3--5` impostors, and failed its own panel gate (**0 pts**). |
| 15 | [transport.lisp](../../v2/transport.lisp) | 105 | **CUT / DEMOTE** | Hand-coded 15-node rank-sort & degree templates; lost 8 & 12 held-out X5 service solves (**0 pts**). |
| 16 | [context.lisp](../../v2/context.lisp) | 60 | **CUT / DEMOTE** | 1D Markov sequence screen for non-default `x7` `full+context` arm; lost 8 solves on 1D-ARC + DreamCoder (**0 pts**). |
| 17 | [sections.lisp](../../v2/sections.lisp) | 50 | **CUT** | 4th redundant AST extractor; `0/90` `:net` entries admitted, `:gross` added 3 wrong answers (**0 pts**). |
| 18 | [retries.lisp](../../v2/retries.lisp) | 28 | **CUT** | Bayesian retry sorter; worsened held-out X5 service at every checkpoint (`214 -> 207`) (**0 pts**). |
| 19 | [transfer.lisp](../../v2/transfer.lisp) | 24 | **CUT** | **100% dead** (zero callers anywhere in `v2/*.lisp` or `v2/gates/*`) (**0 pts**). |

### B. All 36 Modified Tracked Files

| File(s) | Verdict | Keep vs. Trim / Refactor Details |
|---|---|---|
| [kernel.lisp](../../v2/kernel.lisp), [values.lisp](../../v2/values.lisp), [terms.lisp](../../v2/terms.lisp), [eval.lisp](../../v2/eval.lisp), [codec.lisp](../../v2/codec.lisp), [evidence.lisp](../../v2/evidence.lisp), [laws.lisp](../../v2/laws.lisp), [law.lisp](../../v2/law.lisp), [reorient.lisp](../../v2/reorient.lisp), [vocab.lisp](../../v2/vocab.lisp), [wake.lisp](../../v2/wake.lisp) | **KEEP** | Deep `fork-entry` in `fresh-kernel` + per-kernel `reorient-cache`/`generation`; `fnval-operator` equality; `(:fn ...)` & `(:var true/false)` lossless serialization; capture-avoiding `fresh-binders`/`substitute-free`; fault-closed law proofs (`:exhaustive-with-faults`, `safe-law-instance-p`); fuel-out `:undecided` grades; `:bool` vocab pool fix & `live-vocabulary`. |
| [ops.lisp](../../v2/ops.lisp), [library.lisp](../../v2/library.lisp), [store.lisp](../../v2/store.lisp), [probe.lisp](../../v2/probe.lisp), [record.lisp](../../v2/record.lisp) | **KEEP CORE / TRIM HOOKS** | **Keep** transitive `opdef-requires`, `bounded-result-depth-p`, `current-definition-p`, `conflicting-rows`, `bank-literal-p`, `probe-generator`, fuel-out `test-solver`, `vocab-signature-bits` fix, `record-accepted`. **Trim** `bank-unary-reader` (if `observations` demoted), `call-with-private-definitions` (if unused), and dead route tags. |
| [synth.lisp](../../v2/synth.lisp) (`1,688 -> 1,884`) | **SPLIT & SLIM** | **Keep** `wanted`/`bound-var`/lexical `:depth` fixes, replay boundaries (`direct-replay-p`, `reusable-call-p`), `:fold`+`:prefix-fold`, `pull-hof-fold`/`choice`, `stride-realizes-map-p`, positive-only `:memo`. **Refactor** `with-work-limit`/`unwind-protect`/`ignore-errors` into cooperative cursors & AST scope checks. **Revert** ~20 study `defvar`s and hooks for cut routes (`transport`, `coordinates`, `observations`, `reconsider`). |
| [task.lisp](../../v2/task.lisp) (`122 -> 256`) | **SPLIT & SLIM** | **Keep** parametric `gather`, fuel-out `:underdetermined`, `program-contractions`, `settle-root`. **Refactor** bank-discarding `bounded-root-pass` / state-wiping `solve-rows`. **Trim** `*production-reserve*` and `defer-provisional-scope`. |
| [reflect.lisp](../../v2/reflect.lisp) (`411 -> 420`) | **KEEP & UNIFY** | **Keep** removal of `*guard-probe-specs*`, `record-accepted` filter, `typed-frontiers` DAG cuts, `:support`/`:savings` guards; merge core `abstraction.lisp` + `bindings.lisp`; drop `provisional-scope` (`context.lisp`). |
| [load.lisp](../../v2/load.lisp), [Makefile](../../Makefile), [v2/Makefile](../../v2/Makefile), [v2/README.md](../../v2/README.md) | **TRIM** | Reduce `load.lisp` from 43 files to ~26 retained files; keep `x5`, `x6`, `x8`, `cegis` targets in `v2/Makefile`; trim reverted study switches from `v2/README.md`. |
| [gates/common.lisp](../../v2/gates/common.lisp), [gates/make-tasks.py](../../v2/gates/make-tasks.py), [gates/x4.lisp](../../v2/gates/x4.lisp), [gates/x7.lisp](../../v2/gates/x7.lisp) | **KEEP** | `*stop-on-search-defect* = t` across all gates; `training_only` task generation; `*vocabulary*` isolation in `x4.lisp`; `*defer-mode*` wake fix & completeness exit code `2` in `x7.lisp`. |
| Modified [tests/*.lisp](../../v2/tests/run.lisp) (9 files) | **KEEP** (trim `run.lisp` list) | Keep all new soundness/isolation regression tests (`algebra`, `audit`, `codec`, `kernel`, `phase2`, `phase3`, `record`, `x7`); trim `run.lisp` test list only for removed study modules. |

---

## 6. Recommended Next Steps (Closing the True Reflective Loop)

1. **Archive or finish scoring the 16 paused Monday-AM X5 runs** (`x5-specialized-20261214` at `h08` and `x5-outside-{no,yes}-20261214` at `h07`) if needed before touching `v2/*.lisp`, since `x5-score.py` enforces exact source SHA-256 fingerprints.
2. **Run [conflict-watch.lisp](conflict-watch.lisp) before locking `separators.lisp` default-on**: Complete the check the agent wrote at `02:48:59 AM` (plus `make -C v2 public`) to confirm every `separators.lisp` rejection is valid and diagnose whether the wrong answers came from budget shifts or guarded-support masks.
3. **Execute the complexity contraction (`8,585` → `~5,450` `cccc` points)**: Cut/demote the 11 dead or falsified modules, unify `forest`+`witness`, `demand`+`obligations`, and `reflect`+`abstraction`+`bindings`, remove non-local `throw`/`ignore-errors` search patches, and add doc-section comments per [GEMINI.md](../../GEMINI.md).
4. **Close the five broken feedback loops for genuine 1h → 10h compounding**:
   - Keep `*record*` live across `agenda.lisp` so `:problems` and `:steps` accumulate in the store for policy, EBG, nogoods, and guard synthesis.
   - Connect `probe-definedness` (`agenda-domains`) to `(try ...)` wrapping, candidate culling, and `wake` transitions instead of leaving it write-only.
   - Compile polymorphic `?a` `opdef`s natively in `define-entry` ([library.lisp](../../v2/library.lisp)) and collapse the 6 dictionary silos back into one `*library*`.
   - Use fault-safe `:tested` integer equations (`safe-law-instance-p`) for probe-space AU canonicalization (X6 §5.3) and non-destructive tentative proposals.
   - Make `vocab`/`wake` update verb tables incrementally across library additions (so `wake` stays attached across passes), propagate set-valued `target-mask`s into `:target nil` subproblems, and integrate X9's 1-WL chart alignment into reflection.

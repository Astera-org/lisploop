---
title: "`v2` Kernel Assessment, Subsumption Audit, and Overlay Experiments"
date: "22 December 2026"
geometry: margin=0.5in
fontsize: 11pt
header-includes:
  - \usepackage{amsmath}
  - \usepackage{amssymb}
  - \usepackage{tikz}
  - \usetikzlibrary{arrows.meta,positioning,fit,backgrounds}
---

*Audited against `v2/` on branch `experiments` at commit `2a530d0` (`20` runtime `.lisp` files; `ast_nodes = 69,686`, `eff_cog_sum = 11,021`, `eff_max = 1,280` via [`measure_complexity.lisp`](../measure_complexity.lisp)), cross-referencing [`information_routing_and_experimentation.md`](information_routing_and_experimentation.md) (\S\S 12--14), [`multilevel_library_audit.md`](multilevel_library_audit.md) (\S\S 1--4), [`graph_isomorphism_20261211.md`](graph_isomorphism_20261211.md), [`topological_synthesis.md`](topological_synthesis.md), [`claim_c_phase3_4_second_audit.md`](claim_c_phase3_4_second_audit.md), [`pc4-arc2d.txt`](../v2/gates/results/pc4-arc2d.txt), and [`multipass.txt`](../v2/gates/results/multipass.txt).*

> **Important (Dataset Identity & Hygiene Verification).** Exhaustive inspection of `v2/*.lisp` and `v2/gates/*.lisp` confirms **zero `:held-out` test-pair reads** anywhere during search, Hora harvesting, X5 subspace repair, reflection, guard synthesis, or X6 law discovery. Also note that **zero ARC-AGI-2 JSONs exist on disk yet**: [`arc2d.sexp`](../v2/gates/results/tasks/public/arc2d.sexp) (`400` tasks: `262` `arc2d-same-dim` + `138` `arc2d-resize`) is Chollet's public **2D ARC-AGI-1** training corpus. All four SBCL overlay experiments (`OV1`--`OV4`, \S 6) ran non-invasively without modifying a single byte of `v2/`, validating leads on all 400 2D ARC-AGI-1 tasks and 6 companion corpora while directly targeting the deeper 50--300+ node compositional, multi-object, and stateful hurdles of **ARC-AGI-2**.

---

## 1. `v2` Kernel Complexity Baseline (`measure_complexity.lisp`)

Measured across all 20 runtime `.lisp` files in `v2/` using [`measure_complexity.lisp`](../measure_complexity.lisp) (`1,321` functions, `637` single-caller folded `[48.2%]`):

| Metric | Whole `v2/` | [`synth.lisp`](../v2/synth.lisp) | [`wake.lisp`](../v2/wake.lisp) | [`store.lisp`](../v2/store.lisp) | [`reflect.lisp`](../v2/reflect.lisp) | [`reorient.lisp`](../v2/reorient.lisp) | [`laws.lisp`](../v2/laws.lisp) |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **`ast_nodes`** | **69,686** | 24,019 (34.5%) | 8,769 (12.6%) | 7,472 (10.7%) | 6,810 (9.8%) | 5,096 (7.3%) | 4,413 (6.3%) |
| **`eff_cog_sum`** | **11,021** | 4,269 (38.7%) | 1,241 (11.3%) | 1,219 (11.1%) | 969 (8.8%) | 790 (7.2%) | 944 (8.6%) |
| **`cyclomatic_sum`** | **7,463** | 2,718 | 909 | 806 | 730 | 538 | 510 |
| **Hotspot (`eff_max`)** | **1,280** | `step-problem` (1,280) | `wake-step` (254) | `find-space-map` (184) | `reflect-record` (1,023) | `reorient` (212) | `discover-x6-laws` (175) |

The remaining 14 files ([`library.lisp`](../v2/library.lisp) `2,675`, [`task.lisp`](../v2/task.lisp) `2,313`, [`record.lisp`](../v2/record.lisp) `1,351`, [`ops.lisp`](../v2/ops.lisp) `1,277`, [`terms.lisp`](../v2/terms.lisp) `1,165`, [`codec.lisp`](../v2/codec.lisp) `930`, [`law.lisp`](../v2/law.lisp) `818`, [`values.lisp`](../v2/values.lisp) `814`, [`eval.lisp`](../v2/eval.lisp) `641`, [`evidence.lisp`](../v2/evidence.lisp) `505`, [`ledger.lisp`](../v2/ledger.lisp) `282`, [`kernel.lisp`](../v2/kernel.lisp) `161`, [`load.lisp`](../v2/load.lisp) `125`, [`package.lisp`](../v2/package.lisp) `0`) account for just **13,107 `ast_nodes`** (`18.8%` of `v2/`). Nearly `39%` of effective cognitive complexity is concentrated in [`synth.lisp`](../v2/synth.lisp), led by `step-problem` (`1,280`), `pull-hof-node` (`515`), `after-leaf-level` (`345`), and `hof-library-route` (`323`).

---

## 2. Assessment of Staged Additions: Erlangen Elastic Types & Multi-Level Caches

### 2.1 Klein's Erlangen System for Elastic Types --- **~60% Complete**

* **What is landed (`8a8dd04`, `2a530d0`; [`information_routing_and_experimentation.md`](information_routing_and_experimentation.md) \S 14.7 `L1562--1620`):**
  * Inter-pass sort discovery in `discover-type-categorical-sort` ([`laws.lisp`](../v2/laws.lisp) `L898--932`) tests solved morphisms under cyclic nonzero payload derangements $\pi \in S_{\Sigma\setminus\{0\}}$ via metered `run-experiment` ($\ge 3$ solved tasks, $\ge 75\%$ equivariance or invariance), certifying `:categorical t` on `arc2d` and `1darc` with `0` false positives on `physics`, `lf250`, `eclist`, `sygus`, and `symmetry`.
  * Propagates 1-bit `cls-cat` on `cls` ([`store.lisp`](../v2/store.lisp) `L514--520`, `L991--1001`), prices palette literals at $\max(1.25, (2 + \lceil\log_2|\Sigma|\rceil)/4)$ via `*categorical-const-cost*` ([`terms.lisp`](../v2/terms.lisp) `L53--86`), seeds up to 2 cross-row output-supported palette symbols into `bank-late-leaves` ([`task.lisp`](../v2/task.lisp) `L467--504`; [`synth.lisp`](../v2/synth.lisp) `L918--932`), and defers cross-sort ring/index candidates (`+ - * / mod < at tabulate where`) for the first `2/3` of budget before waking them in-place for the final `1/3` reserve ([`synth.lisp`](../v2/synth.lisp) `L748--765`; [`task.lisp`](../v2/task.lisp) `L104--113`).

* **Four Architectural Gaps Keeping It Half-Done:**
  1. **100% Blind in Cold Pass 0 & Dependent on Oracle `:dataset` Tags:** `discover-type-categorical-sort` requires $\ge 3$ already-solved tasks sharing a nominal `:dataset` symbol. On Cold Pass 0 or any untagged task (`:dataset nil`), Erlangen is completely inactive.
  2. **Hardcoded `0`-Vacuum & Palette Bounds:** [`laws.lisp`](../v2/laws.lisp) (`L902--908`) hardcodes `(remove 0 sigma)` ($S_{\Sigma\setminus\{0\}}$) and `3 <= |Sigma| <= 24`, `0 <= min <= max <= 31`. Across `arc2d.sexp`, **49 / 400 tasks (12.3%)** have a **non-zero modal background** (and **65 / 900** in `1darc.sexp`), repeating the background-`7` collapse documented in [`claim_c_phase3_4_second_audit.md`](claim_c_phase3_4_second_audit.md) (\S 4.4).
  3. **String-Matched Label Provenance:** `problem-leaf-erlangen-cat-p` ([`synth.lisp`](../v2/synth.lisp) `L943--958`) literally checks `(string= "step" lbl)` and `(string= "map-sub" lbl)` while `cardinal-hole-problem-p` (`L742--746`) checks `'(?n ?j)`, rather than carrying sort provenance on operator/construct ports.
  4. **1-Bit Scalar Sort vs.\ Full Erlangen Lattice:** Only separates `categorical` from `ring` on `:int`. It does not distinguish **row-index vs.\ column-index sorts** on non-square $H \times W$ grids ($D_2 \times D_2 \subsetneq D_4$), **ordinal rank sorts** $(\Sigma, <)$ (needed for size/height ranking), or **affine/dimensional sorts** in physical systems.

* **Prospects as a Layer:** **Very strong.** In **OV1** (\S 6.1), a clean tag-free Cold Erlangen layer inferring modal background $b_0$ ($S_{\Sigma\setminus\{b_0\}}$) strictly from a single task's `:rows` flagged `91.3%` of `arc2d` (`365/400`) and `95.3%` of `1darc` (`858/900`) **with `0 / 885` (`0.0%`) false positives** across all 5 non-categorical domains, **cutting Cold Pass-0 ARC-2D impostors in half (`6 -> 3`)** and solving 35.25-node `arc-a79310a0` cold.

### 2.2 Multi-Level Search Caches (`L1 / L2 / L3`) --- **~20% Complete**

Evaluated against [`multilevel_library_audit.md`](multilevel_library_audit.md) (\S\S 3.1--3.4):

* **`L1` (Intra-Task / Episode Close Cache) --- ~30% Landed:** Only `seed-l1-stride-constants` (`|L_in - L_out|` in [`synth.lisp`](../v2/synth.lisp) `L882--895`), `seed-l1-closed-root-terms` (`L906--916`), and `problem-base-fibration` (`L834--847`) are implemented. Sibling subproblems still share **zero** discovered constants or terms (`tabulate-route` solves `length-problem` before `element-problem` is built at [`synth.lisp`](../v2/synth.lisp) `L2818--2825`, yet passes nothing across); multiplicative scale ratios `L_out / L_in`, uniform divider indices, DIP chart separators, CEGAR counterexample nogoods, and `hold-back`/`:oracle` restart survival are not yet wired.
* **`L2` (Probationary Cohort Cache, $\Delta b_{\text{fwd}} = 0$) --- 0% Landed:** Every reflected entry jumps straight into `*library*` (`L3`). Magic-constant macros (`(- 5 v0)`, `(tabulate 4 ... (+ v0 5))`) and unguarded duplicates (`ref_0`: `(+ (length $0) (length $0))`, `guard = nil`) are never quarantined for cross-task anti-unification.
* **`L3` (Ratified Persistent Store with Demotion) --- ~10% Landed:** `simp-redundant-entry-p` and offline `learn-scope-guards` exist, but online Minton `(saved - spent)` metering, constant-hygiene gating, joint multi-task Kraft MDL ratification, and reversible `L3 -> L2` demotion are absent.

---

## 3. Forensic Audit: Cheating, Oracle Metadata Leakage & Shortcuts

> **Warning (Audit Summary).** Zero `:held-out` leakage exists anywhere in `v2/`. However, **five subtle oracle-metadata, curriculum, and bespoke-helper issues** materially affect current benchmark numbers and violate *"do not put anything into the kernel that can be learned."*

1. **Test-Time Oracle `:dataset` Tags in Multi-Domain Gates ([`multipass.lisp`](../v2/gates/multipass.lisp) `L355--421`, [`pc2-piecewise.lisp`](../v2/gates/pc2-piecewise.lisp) `L290` $\to$ [`task.lisp`](../v2/task.lisp) `L467--510`, [`law.lisp`](../v2/law.lisp) `L158--170`):**
   Unseen test tasks in `D_test` receive ground-truth `:dataset` symbols (`:1darc`, `:physics`, `:lf250`, etc.). `solve-task` keys Erlangen sorts, `try-dataset-io-laws`, `filter-probes-by-dataset-laws` (which generates rival-disambiguation probes by perturbing stored *training-set* input samples `dataset-input-samples` at [`synth.lisp`](../v2/synth.lisp) `L3511--3527`), and the Tier-3 `same_dataset` guard feature directly off this oracle tag---even though `problem-domain-laws-p` (`L3490--3509`) already tests domain laws purely on `root`'s own columns.
2. **Hand-Authored Training Curricula Carry 100% of `multipass` Gains ([`multipass.lisp`](../v2/gates/multipass.lisp) `L169--185`; [`multipass.txt`](../v2/gates/results/multipass.txt)):**
   `multipass` injects 40 human-authored `charts-stage1` boundary tasks (`:1darc`) and 11 `physics-stage0` tasks (`:physics`) into `D_train`. In [`multipass.txt`](../v2/gates/results/multipass.txt), those **2 curriculum-seeded domains gain `+27` solves** (`1darc` `31 -> 40`, `physics` `36 -> 54`), whereas the **4 un-curriculated domains lose `-7` net solves** (`lf250` `23 -> 19`, `symmetry` `53 -> 50`, `eclist` `49 -> 49`, `sygus` `6 -> 6`).
3. **Bespoke ARC Panel Helpers Inside `synth.lisp` (`8a8dd04` / `2a530d0`):**
   Our ablations in **OV1** and **OV4** prove that Cold Pass-0 `PC-4` rose from `14 -> 21` exclusively via two hand-coded deductive helpers in [`synth.lisp`](../v2/synth.lisp): `seed-l1-stride-constants` (`L882--895`, `+4` solves) and `find-lifted-seq-eq-mitm` (`L1831--1855`, `+3` solves). Both are syntactically domain-general, yet both encode panel-stride / 2-color panel-comparison patterns inside the kernel that belong in learned `L1`/`L3` layers---and both are **100% subsumed** in \S 6.
4. **`<= 4`-Row Cutoff Confirmation Relaxation ([`task.lisp`](../v2/task.lisp) `L55--64`, `L140--161`):**
   `confirmed-enough-at-cutoff-p` special-cases `(<= (problem-n root) 4)` (ARC's 3--4 row regime) to accept held conditional fits at budget exhaustion after just `1/5` (or `1/10` when `ev >= 6`) of normal rival confirmation, making cutoff acceptance sensitive to budget scaling.
5. **Minor Gate & `Makefile` Hazards ([`x7.lisp`](../v2/gates/x7.lisp) `L801`; [`v2/Makefile`](../v2/Makefile) `L408`):**
   `x7.lisp:801` admits `:underdetermined-with-a-fit` training fits into `train-memo` (fixed in `multipass.lisp:247`). Critically, `make -C v2 clean` executes `rm -rf gates/results`, which would permanently delete `gates/results/tasks/public/arc2d.sexp` (no raw ARC JSONs exist on disk to rebuild it).

---

## 4. What Can Be Retired or Subsumed (Kernel Contraction Roadmap)

`run-experiment` + Hora/residual geometry + multi-level caches can *learn* soft types, search strategies, and sequence combinators while shrinking core kernel complexity:

* **Learned Soft Types via Port Equivariance:** Rather than 1-bit `cls-cat` + string-matched `"step"`/`"map-sub"` checks, operator and construct ports can be partitioned empirically via `run-experiment` under three transformation groups: **(i)** payload derangements $\pi \in S_{\Sigma\setminus\{b_0\}}$ (categorical sort), **(ii)** monotone bijections $\phi \in \mathrm{Aut}(\Sigma, <)$ (ordinal rank sort: preserves `<` and `if`, defers `+ - * / mod`), and **(iii)** affine rescalings $x \mapsto \alpha x + \beta$ (physical dimensional sorts).
* **Intra-Episode Search Strategy (`cpolicy`) vs.\ Static Corpus `reflect-policy`:** [`claim_c_phase3_4_second_audit.md`](claim_c_phase3_4_second_audit.md) (\S 4.2) proved static `*targetless-route-prior* = 4` matches offline corpus `reflect-policy` ([`reflect.lisp`](../v2/reflect.lisp) `L815--884`) within `0.5%` of cells. Retiring global `reflect-policy` in favor of live intra-episode `L1` Hora/Probe `cpolicy` adapts route allocation to the task in hand.
* **Active Closure Probing (`do(?f = probe)`) vs.\ Dead `defop experiment`:** `(defop experiment ...)` ([`ops.lisp`](../v2/ops.lisp) `L403--440`) is outside `*grammar*` and the guard meta-grammar (`0` synthesized uses). Retire the unused DSL wrappers while wiring host `run-experiment` ([`store.lisp`](../v2/store.lisp) `L1197`) to inject basis probe closures `do(?f = probe)` into `:target nil` `fold`/`scan` trunks to emit real `struct fiber` constraints.

| Current Kernel Mechanism | Location (`ast_nodes`) | Action | Subsuming Layer / General Mechanism |
| :--- | :--- | :--- | :--- |
| `seed-l1-stride-constants` + helpers | [`synth.lisp`](../v2/synth.lisp) `L849--895` (`~260`) | **Retire** | **General L1 Episode Close Cache** (**OV1**: `21 -> 24` cold sound, `6 -> 5` impostors with `seed-l1-stride-constants` disabled). |
| `find-lifted-seq-eq-mitm` & `try-lifted-seq-inverse` | [`synth.lisp`](../v2/synth.lisp) `L1805--1855`, `L1954--1977` (`~480`) | **Retire** | **Prelude `zip_with`** ([`prelude.lisp`](../v2/gates/prelude.lisp) `L129--137`) + transitive `pull-hof-node` unfolding + **Cross-Table AU HOFs** (**OV4**: `7/7` sound in `248k` cells vs.\ `4/7` in `1.80M`). |
| String-matched Erlangen helpers | [`synth.lisp`](../v2/synth.lisp) `L742--765`, `L934--961` (`~310`) | **Layer** | **Tag-Free Erlangen Sort Layer** ($S_{\Sigma\setminus\{b_0\}}$ + port signatures; **OV1**: `0/885` non-ARC FPs, impostors `6 -> 3`). |
| Global `reflect-policy` table | [`reflect.lisp`](../v2/reflect.lisp) `L815--884` (`~900`) | **Retire** | Static `*targetless-route-prior* = 4` + live intra-episode `L1` Hora/Probe `cpolicy`. |
| Unused `defop experiment` wrappers | [`ops.lisp`](../v2/ops.lisp) `L403--440` (`~350`) | **Retire** | Host `run-experiment` + active `do(?f = probe)` fiber probing on `:target nil` `fold`/`scan`. |
| CSP `conflict-motif` 1-WL glue | [`store.lisp`](../v2/store.lisp) `L1695--1782` (`~520`) | **Layer** | Re-deploy `wl-refine` + `find-space-map` onto **2D Object Relational Spaces** (**OV3**: `+9` new ARC-2D solves in `0.64 s`). |
| `discover-operator-analogies` | [`reorient.lisp`](../v2/reorient.lisp) `L660--765` (`~580`) | **Layer** | Subsumed by Cross-Table Constant AU over homomorphic container invariants (**OV2**). |

---

## 5. Diagnosis: Why Multi-Pass Learning Plateaus (`29 -> 29` in `PC-4`, `215 -> 217` in `Multipass`)

Five concrete mechanisms in [`reflect.lisp`](../v2/reflect.lisp) and [`synth.lisp`](../v2/synth.lisp) cause multi-pass learning to stall after Pass 1:

1. **`extract-hof-entries` Hashes Exact S-Expressions (`0%` Anti-Unification Across HOFs):**
   In `register-hof-candidate` ([`reflect.lisp`](../v2/reflect.lisp) `L702--718`), HOF skeletons are bucketed by `(gethash sexp groups)` (`:test 'equal`). Consequently, `(tabulate 4 ... (+ v0 5))` (`arc-6430c8c4`, $9\times 4$), `(tabulate 5 ... (+ v0 6))` (`arc-e98196ab`, $11\times 11$), and `(tabulate 6 ... (+ v0 7))` (`arc-3428a4f5`, $13\times 5$) fall into **disjoint hash buckets**. Every distinct grid size has `support = 1 < min-tasks = 2` and is discarded, while two $9\times 4$ tasks collude to install `hof_0` with **hardcoded magic constants `4` and `5`**.
2. **Syntactic Plotkin `anti-unify-terms` Cannot Synthesize Cross-Table Scale Formulas:**
   On first-order ASTs (`ref_1`: `(- 5 v0)` on $3\times 3$ grids vs.\ `(- 3 v0)` on $2\times 2$ or `(- 7 v0)` on $4\times 4$), syntactic tree AU ([`reflect.lisp`](../v2/reflect.lisp) `L486--511`) abstracts `5` vs.\ `7` into an unbound caller argument `$1 :int` rather than relating the disagreement column `#(5 5 5 7 7 7)` across the two tasks' input tables to `(+ (length $0) (- (length $0) 1))`.
3. **Direct `L1 -> L3` Admission Without `L2` Probation or Minton Ratification:**
   Admitting unguarded `ref_0` (`(+ (length $0) (length $0))`, `guard = nil`) and magic-constant macros directly into `*library*` adds `+169.8M` search cells in `PC-4` Pass 1 and causes `+33 / -13` solve churn (`-7` net on un-curriculated domains) in `multipass`.
4. **Non-Unfolding `pull-hof-node` + Discarded Stage-0 Prelude HOFs (`zip_with`, `map`, `filter`):**
   [`prelude.lisp`](../v2/gates/prelude.lisp) (`L120--185`) **already cold-synthesizes** `map`, `zip_with`, `filter`, `tail`, `init`, and `iota`, then **discards them** (`:install-hof nil`)! Furthermore, `pull-hof-node` ([`synth.lisp`](../v2/synth.lisp) `L4220--4330`) only unfolds primitive `tabulate`/`where`/`gather`/`scan` nodes, so a Pass-2 HOF calling a Pass-1 HOF cannot pull its target fiber backward---freezing HOF composition at 1 pass. Meanwhile `split-hof-spine` (`L611`) bans `fold`, `if`, and `try` heads.
5. **Zero X5 Hora Upgrades Across All 8 Fold-Passes of `PC-4`:**
   In [`pc4-arc2d.txt`](../v2/gates/results/pc4-arc2d.txt) (`L6--21`), every fold in Pass 1 and Pass 2 recorded `0` X5 Hora upgrades because multi-object 2D residuals separate over **connected-component object attributes**, not raw arithmetic pixel indices `(r, c)`.

---

## 6. Empirical Validation via Non-Invasive SBCL Overlay Experiments (`OV1`--`OV4`)

All four overlay suites ran on 32 cores with precompiled `v2` FASLs (`6,207` total harness+overlay `ast_nodes` via `measure_complexity.lisp`), touching **zero `:held-out` pairs** during search or learning.

### 6.1 `OV1`: General L1 Episode Close Cache, Stride Subsumption & Tag-Free Cold Erlangen

First, we audited tag-free per-task Cold Erlangen discrete-alphabet inference (`infer-cold-task-erlangen-sort`: finite non-negative symbol set $3 \le |\Sigma| \le 14$, canvas support $\ge 24$ cells, inferred modal background $b_0$ covering $\ge 25\%$ of cells, and cross-row output symbol recurrence; `:dataset nil`, zero prior solved cohort) across **all 7 benchmark corpora on disk**:

| Corpus | Tasks Flagged Categorical ($S_{\Sigma\setminus\{b_0\}}$) | Share | Non-Zero Modal Background ($b_0 \neq 0$) |
| :--- | ---: | ---: | ---: |
| **`arc2d`** (2D ARC-AGI-1) | `365 / 400` | **91.3%** | **49 tasks** (missed by stock $S_{\Sigma\setminus\{0\}}$) |
| **`1darc`** (1D-ARC) | `858 / 900` | **95.3%** | **65 tasks** |
| **`lf250` / `eclist` / `sygus` / `symmetry` / `physics`** | **`0 / 885`** | **0.0% FP** | `0` (`0/250`, `0/217`, `0/109`, `0/234`, `0/75`) |

Second, we ran a 4-arm Cold Pass-0 ablation (`*library* = '()`, `:dataset nil`, `B = 15,000,000`, `jobs = 32`) across **all 400 public 2D ARC-AGI-1 tasks**:

| Cold Pass-0 Arm (400 Tasks, `:dataset nil`) | Sound | ExactGuess | Imp | Undet | Unsolv | R1 / R2 / R3 | Search Cells |
| :--- | ---: | ---: | ---: | ---: | ---: | :---: | ---: |
| `1. no-stride` (`seed-l1-stride-constants` OFF) | **17** | 27 | 6 | 17 | 360 | `3 / 6 / 8` | 5,489,676,748 |
| `2. stock` (unmodified `v2` Cold Pass-0) | **21** | 30 | 6 | 17 | 356 | `3 / 7 / 11` | 5,408,662,519 |
| `3. general-l1` (`no-stride` + General L1 Close Cache) | **24** | 30 | **5** | 16 | 355 | `3 / 7 / 14` | 5,427,271,269 |
| `4. l1-erlangen` (`general-l1` + Tag-Free Cold Erlangen) | **24** | 30 | **3** | **13** | 360 | `3 / 7 / 14` | 5,543,056,220 |

* **Key Findings:** Disabling `seed-l1-stride-constants` drops stock `v2` from `21 -> 17` sound (`-4`). Keeping `seed-l1-stride-constants` **disabled** and enabling the **General L1 Episode Close Cache** (homomorphic scale ratios `L_out/L_in`, conserved interior monochrome divider offsets `d, d+1`, additive strides, and solved sibling `length-problem` constants at honest Elias `constant-size`) **subsumes the stride helper and lifts Cold Pass 0 to `24` sound (`+7` over `no-stride`, `+3` over `stock`)**, unlocking Rung-3 (22.5--35.25 node) tasks `arc-6430c8c4` (`263k` cells), `arc-ce4f8723` (`253k` cells), and `arc-5582e5ca`. Adding **Tag-Free Cold Erlangen** (`arm 4`) **cuts cold impostors in half (`6 -> 3`)** (blocking ring-division color shortcuts) and unlocks 35.25-node `arc-a79310a0` cold in Pass 0.

---

### 6.2 `OV2` & `OV4`: L2 Quarantine, Cross-Table Constant Anti-Unification & MITM Subsumption

**Cross-Table Constant AU** pairs L2 magic-constant ASTs or HOF skeletons $(T_A, S_A)$ and $(T_B, S_B)$ *together with their stacked root input tables* $S_A \sqcup S_B$ (`n = n_A + n_B`), aligns ASTs modulo `:const :int` disagreements `(c_A . c_B) -> ?c_k`, and runs `make-bank` + `enumerate` over `(+ - * / mod length at)` on $S_A \sqcup S_B$ to synthesize each disagreement column `#(c_A ... c_A c_B ... c_B)` as a closed scale invariant $E_k(\$0)$:

* **Divider Split-Panel HOF (`arc-6430c8c4` $9\times 4$ `[consts 4, 5]` $\sqcup$ `arc-3428a4f5` $13\times 5$ `[consts 6, 7]`):**
  Autonomously synthesized `?c1 = (/ (length $0) (+ 1 1))` and `?c2 = (+ 1 (/ (length $0) (+ 1 1)))`, promoting:
  ```lisp
  (tabulate (/ (length $0) (+ 1 1))
    (lambda (v0)
      (tabulate (length (at $0 v0))
        (lambda (v1)
          (call f (at (at $0 v0) v1)
                  (at (at $0 (+ v0 (+ 1 (/ (length $0) (+ 1 1))))) v1))))))
  ```
* **Mirror-Unfold Macro (`PC-4` Fold-0 `ref_1` `(- 5 v0)` on $H=3$ $\sqcup$ `(- 7 v0)` on $H=4$):**
  Autonomously synthesized `?c1 = (+ (length $0) (- (length $0) 1))` ($2L - 1$), promoting `ref_mirror_2x` (`:guard 'len_grows`):
  ```lisp
  (tabulate (+ (length $0) (length $0))
    (lambda (v0)
      (try (at $0 v0) (at $0 (- (+ (length $0) (- (length $0) 1)) v0)))))
  ```

**Empirical Breakthroughs (`OV2` & `OV4`):**

1. **`164`-Base-Node 2D 4-Quadrant Dihedral Unfold Unlocked (`arc-3af2c5a8`):** In `PC-4`, `ref_1` (`(- 5 v0)`) could never solve `arc-3af2c5a8` ($3\times 4 \to 6\times 8$) across 3 passes because outer height $H=3$ needs `5` while inner width $W=4$ needs `7`. Once Cross-Table AU abstracted `5` into $2L - 1$, `v2` **self-composed `ref_mirror_2x` across both 2D axes**:
   ```lisp
   (tabulate 6 (lambda (v0) (ref_mirror_2x (at (ref_mirror_2x x0) v0))))
   ```
   solving this **164-base-node** program out-of-sample in just **`226,331` cells** (plus **71.25-base-node** `arc-88a62173` in `3.49M` cells), with **zero regressions** on border-of-budget same-dim tasks (`arc-22eb0ac0`, `arc-496994bd`) once `:guard 'len_grows` is attached.
2. **100% Subsumption of `find-lifted-seq-eq-mitm` (`OV4`):** Across the 7 split-panel benchmark tasks (`arc-fafffa47`, `arc-94f9d214`, `arc-6430c8c4`, `arc-ce4f8723`, `arc-3428a4f5`, `arc-e98196ab`, `arc-44f52bb0`), disabling `find-lifted-seq-eq-mitm` drops stock cold `v2` from `4/7` sound (`1,799,948` cells) to `3/7` sound (`78,828,885` cells). Keeping `find-lifted-seq-eq-mitm` **completely disabled** and supplying the two Cross-Table-AU scale-invariant panel HOFs + Erlangen achieves **`7 / 7` (`100%`) SOUND in `248,121` total cells (`7.3x` faster than stock MITM, `318x` faster than no-MITM)**---and replaces `arc-e98196ab`'s fragile ring-addition hack `(+ a b)` with the true categorical overlay `(if (= v1 0) v0 v1)`.

---

### 6.3 `OV3`: 2D Connected-Component Object `Space` + 1-WL Matching (`wl-refine` / `find-space-map`)

We lifted 2D grids (with inferred modal background $b_0$) into `store.lisp` relational `Space`s `S_obj` across three topological quotients---`4-connected`, `8-connected`, and `group-rows` `:color-quotient`---equipped with unary invariants (`color, mass, h, w, area, hollow, min_r, min_c, color_freq, shape_freq, mass_rank_asc, mass_rank_desc, h_rank_desc, w_rank_desc, touch_deg, ncolors`) and binary incidence relations (`same_row_band, same_col_band, touching_4, taller, more_massive, same_shape`), then invoked [`store.lisp`](../v2/store.lisp)'s dormant `wl-refine` (`L240--260`) and `find-space-map` (`L483--508`) across **all 400 public 2D ARC-AGI-1 tasks**:

* **400-Task 1-WL Object Census (`1,747` WL rounds, `1,677,976` `:wl` cells total across all 400 tasks):**
  `350 / 400` tasks segment into `1..36` bounded components/grid; `26` tasks admit exact `:injective` sub-object selection ($S_{\mathrm{out}} \hookrightarrow S_{\mathrm{in}}$) across 100% of training pairs; `19` tasks admit exact 1-WL shape+incidence `:isomorphism` (including multi-object recolorings); `15` determinize exact per-object target color columns (`|fiber| = 1`).
* **Out-of-Sample Synthesis over `S_obj` (`0.64 s` wall time, `3,359,003` total cells across all 400 tasks):**
  Synthesizing object selectors and recoloring morphisms directly in `v2`'s `make-bank` + `enumerate` on the stacked object space $\bigsqcup_r S_{\mathrm{in},r}$ unlocked **`9` BRAND-NEW out-of-sample SOUND 2D ARC-AGI-1 solves with `0` overlap against all 29 `PC-4` Pass-2 solves (`29 -> 38`, `+31.0%` in `0.64 s`)**:

| Newly Solved Task | Quotient & 1-WL Mode | Synthesized Object-Space Program | Obj Nodes | Est.\ Pixel Nodes | Cells Spent |
| :--- | :--- | :--- | ---: | ---: | ---: |
| **`arc-08ed6ac7`** | `4-conn` + 1-WL `:isomorphism` recolor | `mass_rank_desc` *(recolor 4 towers 1..4 by height/mass)* | **1** | `~150+` | 400,640 |
| **`arc-6e82a1ae`** | `4-conn` + 1-WL `:isomorphism` recolor | `(- color mass)` *(recolor grey shapes by `5 - mass`)* | **3** | `~90+` | 401,062 |
| **`arc-e8593010`** | `4-conn` + 1-WL `:isomorphism` recolor | `(- 4 mass)` *(recolor enclosed cavities by `4 - mass`)* | **4** | `~95+` | 406,736 |
| **`arc-1cf80156`** | `4-conn` `:injective` bbox crop | `(= 0 0)` *(crop unique foreground component)* | **3** | `~45+` | 1 |
| **`arc-23b5c85d`** | `4-conn` `:injective` bbox crop | `(= color_freq mass_rank_asc)` *(smallest-area rectangle)* | **3** | `~80+` | 250,000 |
| **`arc-48d8fb45`** | `8-conn` `:injective` bbox crop | `(= h_rank_desc touch_deg)` *(object touching marker)* | **3** | `~110+` | 250,000 |
| **`arc-88a62173`** | `8-conn` `:injective` bbox crop | `(< shape_freq mass)` *(unique-shape quadrant object)* | **3** | `~71` | 250,000 |
| **`arc-1f85a75f`** | `group-rows` `:color-quotient` crop | `(< color min_r)` *(extract shape from $30\times 30$ noise)* | **3** | `~180+` | 250,000 |
| **`arc-c909285e`** | `group-rows` `:color-quotient` crop | `(< color_freq min_r)` *(crop framed interior subgrid)* | **3** | `~85+` | 250,000 |

---

## 7. Recommended Layered Architecture for ARC-AGI-1 & ARC-AGI-2

> **Architectural Takeaway (Shrink `synth.lisp`, Grow Relational & Cache Layers).** Retiring bespoke 1D/2D shortcuts from `synth.lisp`/`reflect.lisp` (`-2,900+` `ast_nodes`) and staging four clean layers around `v2`'s columnar relational engine overcomes 50--300+ node pixel hurdles via **representation lifting + cross-table law synthesis** rather than deeper pixel enumeration.

\begin{center}
\resizebox{\textwidth}{!}{%
\begin{tikzpicture}[
  >=Latex,
  box/.style={draw, rounded corners=2pt, fill=white, align=center, font=\footnotesize, inner sep=5pt, minimum height=1.15cm}
]
  \node[box, text width=3.7cm, fill=gray!10] (task) {\textbf{Raw Task}\\(\texttt{:rows} only, \texttt{:dataset nil})};

  \node[box, text width=4.5cm, right=1.4cm of task, yshift=1.6cm] (erl) {\textbf{Layer 1: Cold Erlangen Sorts}\\$S_{\Sigma\setminus\{b_0\}}$ \& $\mathrm{Aut}(\Sigma,<)$ port equivariance};
  \node[box, text width=4.5cm, right=1.4cm of task, yshift=-1.6cm] (obj) {\textbf{Layer 3: 1-WL Object \texttt{Space}}\\\texttt{4/8-conn} \& \texttt{group-rows} + \texttt{find-space-map}};

  \node[box, text width=4.6cm, right=2.0cm of erl] (l1) {\textbf{Layer 2: L1 Close Cache (\texttt{*search*})}\\Scale ratios, dividers, sibling terms, live \texttt{cpolicy}};
  \node[box, text width=4.6cm, right=2.0cm of obj, fill=gray!6] (core) {\textbf{Lean \texttt{v2} Columnar Kernel}\\(\texttt{store} + \texttt{synth} + \texttt{reorient} + \texttt{do(?f=probe)})};

  \node[box, text width=4.6cm, right=2.6cm of l1] (l2) {\textbf{Layer 4a: L2 Probation (\texttt{:probation})}\\1-task \& magic-const ASTs/HOFs ($\Delta b_{\mathrm{fwd}}=0$)};
  \node[box, text width=4.6cm, right=2.6cm of core] (l3) {\textbf{Layer 4b: Ratified L3 Store}\\Cross-Table AU + Guard + Minton $>0$};

  \draw[->] (task.north east) -- (erl.west);
  \draw[->] (task.south east) -- (obj.west);
  \draw[->] (erl.east) -- (l1.west);
  \draw[->] (erl.south east) -- node[left=2pt, font=\scriptsize] {sort defer} (core.north west);
  \draw[->] (l1.south) -- node[right=2pt, font=\scriptsize] {\texttt{bank-late-leaves}} (core.north);
  \draw[->] (obj.east) -- node[above=2pt, font=\scriptsize] {$|F|=1$ targets} (core.west);
  \draw[->] (core.north east) -- node[sloped, above=1pt, font=\scriptsize] {harvest} (l2.south west);
  \draw[->] ([xshift=-0.22cm]l2.south) -- node[left=2pt, align=right, font=\scriptsize] {Cross-Table AU\\$(S_A \sqcup S_B)$} ([xshift=-0.22cm]l3.north);
  \draw[->, dashed] ([xshift=0.22cm]l3.north) -- node[right=2pt, align=left, font=\scriptsize] {demote if\\Minton $<0$} ([xshift=0.22cm]l2.south);
  \draw[->] (l3.west) -- node[below=2pt, align=center, font=\scriptsize] {transitive\\\texttt{pull-hof-node}} (core.east);
\end{tikzpicture}%
}
\end{center}

### Staged Implementation Sequence

1. **Contract Core `v2/` & Unblock Multi-Pass HOF Composition:**
   * Set `:install-hof t` on `map`, `zip_with`, and `filter` in [`prelude.lisp`](../v2/gates/prelude.lisp) (`L120--155`), and teach `pull-hof-node` ([`synth.lisp`](../v2/synth.lisp) `L4220`) to inline-expand nested `:hof` `entry-ast` bodies before pullback so Pass-2+ HOFs compose over Pass-1 HOFs.
   * Retire `seed-l1-stride-constants`, `find-lifted-seq-eq-mitm`, global `reflect-policy`, and dead `defop experiment` wrappers; protect `gates/results/tasks/` in [`v2/Makefile`](../v2/Makefile) (`L408`); withhold `:dataset` tags on `D_test` in [`multipass.lisp`](../v2/gates/multipass.lisp).
2. **Stage the `L1 -> L2 -> L3` Cache & Cross-Table Constant AU Layer:**
   * Land the **L1 Episode Close Cache** (scale ratios, separator offsets, additive differences, sibling `length-problem` constants/terms, and `hold-back`/`:oracle` cache survival).
   * Add `:probation` (`L2`, $\Delta b_{\text{fwd}} = 0$): quarantine magic-constant and unguarded high-branching entries in `L2`, replace exact-sexp HOF bucketing in `extract-hof-entries` with **Cross-Table Constant AU** over stacked root spaces $(S_A \sqcup S_B)$, and ratify `L2 -> L3` via scope guards + online Minton `(saved - spent)` net utility (with reversible `L3 -> L2` demotion).
3. **Stage the Tag-Free Erlangen Sort Layer:**
   * Infer modal background $b_0$ ($S_{\Sigma\setminus\{b_0\}}$) and ordinal vs.\ categorical port equivariance cold from `:rows` + `run-experiment`, replacing string-matched `"step"`/`"map-sub"` heuristics with operator-port sort signatures.
4. **Stage the 1-WL 2D Object Relational `Space` Layer (Key to ARC-AGI-2):**
   * Expose `4-conn`, `8-conn`, and `group-rows` `:color-quotient` component extraction + `wl-refine` / `find-space-map` (`:isomorphism`, `:injective`, `:homomorphism`) as a first-class relational `explode` functor (`grid -> S_obj` and `render(S_obj, bg) -> grid`), and run X5 Hora residual repair + active `do(?f = probe)` `fold`/`scan` probing on `S_obj`.

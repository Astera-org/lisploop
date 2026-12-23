---
title: "ARC-AGI-2 Eight-Pass Escalating-Depth Campaign Report"
date: "2026-12-22"
---

# ARC-AGI-2 Eight-Pass Escalating-Depth Campaign (`Passes 0..7`)

## 1. Experimental Protocol & Hygiene

- **Corpora (Zero Task-ID Overlap Verified):**
  - `D_train`: `1,000` official public ARC-AGI-2 training tasks (`v2/gates/results/tasks/public/arc-agi-2-train.sexp`).
  - `D_eval`: `120` official public ARC-AGI-2 evaluation tasks (`v2/gates/results/tasks/public/arc-agi-2-eval.sexp`).
- **Strict Non-Leakage & Unseeded Baseline:**
  - `*library* = '()` (`arc2d-lib.sexp` completely withheld; zero human-written 2D/D4 library operators).
  - `:held-out` test grids are **never** inspected during search, live or offline X5 Hora subspace repair, Cross-Table Constant AU, `L2/L3` Minton utility ratification, Stage-4 behavioral scope-guard synthesis, or X6 algebraic law discovery.
  - **`Train-2Fold-Xfer` (`1,000` tasks):** Maintains two completely independent 500-task trajectories $T_0$ (even indices) and $T_1$ (odd indices) with zero cross-fold coupling across all 8 passes; scores odd tasks under $S_0^{(p)}$ and even tasks under $S_1^{(p)}$ strictly out-of-task and out-of-sample.
  - **`Eval-Xfer` & `Eval-Adapt` (`120` official tasks):** Scores `D_eval` under $S_{\text{full}}^{(p)}$ (`1,000`-task `D_train` store) and under cohort-adapted $S_{\text{eval-adapt}}^{(p)}$ (`D_train` + `D_eval` visible demonstration `:rows` only, zero `:held-out` reads).
- **Compute Saturation:**
  - Executed **8 escalating passes (`Pass 0` $\to$ `Pass 7`)** across all **32 processors** (`14 GB` dynamic-space ceiling per worker, `*max-classes* = 5,000,000`, pre-aggregated `:steps` serialization), evaluating **`4,477,700,822,191` (`4.478 trillion`) metered search cells** plus **`1.337 billion` consolidation cells** in **`13,466.0 s` (`3.74 hours`)** at **`306M–388M` cells/second**.

---

## 2. Eight-Pass Scaling Trajectory (`20M` $\to$ `671M` Cells/Task)

| Pass | Budget / Task | `*max-size*` | `Train-2Fold` Sound (1-Pass) | New Unique Sound | Cumul. Unique Sound | Exact Guess (`:held-out`) | `:rows` Solved (`TrSlv`) | Rungs `R1/R2/R3/R4` | `Eval-120` Sound | Pass Search Cells (All Tracks) | Wall Time |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **P0** (Cold) | `20,000,000` | `13` | `56 / 1000` | `+56` | **`56`** (`5.60%`) | `63` | `81` | `14 / 10 / 23 /  9` | `0 / 120` | `20.77B` | `53.5s` |
| **P1** | `67,186,231` | `14` | `68 / 1000` | **`+14`** | **`70`** (`7.00%`) | `73` | `98` | `14 / 12 / 26 / 16` | `0 / 120` | `138.33B` | `370.0s` |
| **P2** | `109,177,625` | `14` | `72 / 1000` | **`+7`** | **`77`** (`7.70%`) | `75` | `103` | `14 / 12 / 30 / 16` | `0 / 120` | `224.83B` | `599.6s` |
| **P3** | `167,965,576` | `15` | `77 / 1000` | **`+4`** | **`81`** (`8.10%`) | `81` | `110` | `14 / 12 / 32 / 19` | `0 / 120` | `345.98B` | `967.5s` |
| **P4** | `251,948,365` | `15` | `76 / 1000` | **`+2`** | **`83`** (`8.30%`) | `81` | `114` | `14 / 12 / 29 / 21` | `0 / 120` | `515.42B` | `1460.5s` |
| **P5** | `377,999,988` | `16` | `76 / 1000` | `+0` | **`83`** (`8.30%`) | `82` | `116` | `14 / 12 / 29 / 21` | `0 / 120` | `773.13B` | `2232.0s` |
| **P6** | `545,999,983` | `16` | **`78 / 1000`** | **`+2`** | **`85`** (`8.50%`) | `83` | `117` | `14 / 12 / 30 / 22` | `0 / 120` | `1,107.61B` | `3188.3s` |
| **P7** | `670,880,294` | `16` | **`78 / 1000`** | **`+2`** | **`87`** (`8.70%`) | **`85`** | **`121`** | `13 / 13 / 33 / 19` | `0 / 120` | `1,351.65B` | `4418.1s` |

### Key Trajectory Highlights
1. **`+55.4%` Cumulative Out-of-Task Sound Gain Over Cold Pass 0 (`56` $\to$ `87 / 1,000`):**
   - Training `:rows` solves climbed monotonically on **every single pass**: `81` $\to$ `98` $\to$ `103` $\to$ `110` $\to$ `114` $\to$ `116` $\to$ `117` $\to$ **`121 / 1,000`** (`+49.4%`).
   - Exact test-grid predictions (`ExGues` on unseen `:held-out`) climbed monotonically: `63` $\to$ `73` $\to$ `75` $\to$ `81` $\to$ `81` $\to$ `82` $\to$ `83` $\to$ **`85 / 1,000`**.
   - Virtually all post-Pass-0 growth occurred in **Rung 3 (`18..29` base AST nodes: `23` $\to$ `38` unique)** and **Rung 4 (`30..95` base AST nodes: `9` $\to$ `23` unique — a `2.56x` expansion of deep programs)**.
2. **Self-Correcting Minton Utility (`L3` $\to$ `L2` Demotion) Unstuck Pass 4–5 Plateau:**
   - Between Pass 4 and Pass 5, single-pass `Sound` briefly plateaued at `76 / 1,000` because a newly admitted unguarded macro (`ref_43`, `guard=nil`) drained `2.56B` cells across non-matching tasks.
   - `Consolidation 5->6`'s Minton utility accounting (`saved - spent`) measured `ref_43` (`util = -2,563,389,162`), `ref_38` (`-629M`), and `ref_39` (`-810M`) and automatically quarantined them to `:L2` probation while retaining high-utility Cross-Table AU HOFs (`hof_0` `+60.75M`, `hof_1` `+49.05M`, `hof_5` `+27.60M`).
   - Note that the active `:L3` library stabilized at **33 operators** across Passes 4, 5, 6, and 7 even as total discovered entries grew to **63 (`15` HOFs)** — preventing Minton branching-factor collapse and immediately unlocking **`+4` additional brand-new deep sound solves in Passes 6 & 7** (`78 / 1,000` single-pass, `87 / 1,000` cumulative):
     - `arc-60c09cac` (Pass 6, `22` nodes at `381.2M` cells): 2×2 spatial upscaling `(tabulate (* 2 (length x0)) (lambda (v0) (tabulate (* (length x0) 2) (lambda (v1) (at (at x0 (/ v0 2)) (/ v1 2))))))`.
     - `arc-ad38a9d0` (Pass 6, Rung 4 `29.75` nodes at `546.0M` cells): multi-invariant 1-WL `obj_recolor` `(obj_recolor 0 (lambda (v0) (* (/ (+ (at v0 5) 5) (at v0 8)) (+ 1 (mod (mod (at v0 5) 3) (at v0 2))))) x0)`.
     - `arc-c59eb873` (Pass 7, `22` nodes at `547.4M` cells — `1.4M` cells past Pass 6's cutoff): 2×2 spatial upscaling.
     - `arc-5d2a5c43` (Pass 7, `28.25` nodes at `670.9M` cells): split-panel relational comparison `(tabulate (length x0) (lambda (v0) (tabulate 4 (lambda (v1) (if (= (- 0 (at (at x0 v0) v1)) (at (at x0 v0) (+ v1 5))) 0 8)))))`.

---

## 3. Mechanism Contribution Across the 87 Unique Sound Solves

| Mechanism | Solved Tasks (`N = 87`) | Representative Multi-Pass / Deep Examples |
| :--- | :---: | :--- |
| **2D Nested `tabulate` Coordinate Synthesis** | `49` (`56.3%`) | `arc-ce039d91` (`42` nodes), `arc-f25ffba3` (`38` nodes), `arc-2281f1f4` (`32.25` nodes @ `252M` cells), `arc-60c09cac` (`381M` cells) |
| **1-WL 2D Object-Space (`obj_select`/`recolor`/`keep`)** | `23` (`26.4%`) | `10 obj_select`, `11 obj_recolor` (`arc-1acc24af` `32` nodes, `arc-ad38a9d0` `29.75` nodes @ `546M` cells), `2 obj_keep` (`arc-d23f8c26`) |
| **Reflected Multi-Pass `*library*` & HOFs (`ref_*`/`hof_*`)** | `6` (`6.9%`) | `arc-67e8384a` (**`95` base nodes** compressed to `10` via rank-polymorphic `ref_4`), `arc-62c24649` (**`93` base nodes**), `arc-f76d97a5` (`37.5` nodes via `ref_7`), `arc-99b1bc43` (`31.25` nodes in `112k` cells via `hof_3`), `arc-a87f7484` (`obj_select` + `ref_15`) |
| **Live Intra-Task 2-Axis Hora SUBSPACE Repair** | `3` Rung-4 sound | `arc-22eb0ac0` (`37` nodes), `arc-32e9702f` (`35` nodes), `arc-a87f7484` (`35` nodes); plus offline X5 Hora upgrades in `Consolidation 5->6` |
| **Hierarchical Multi-Pass HOF Composition** | Mined at Pass 6 | `hof_14`: `(tabulate (+ (length $0) (length $0)) (lambda (v0) (tabulate (* 2 (length $0)) (lambda (v1) (call f (ref_7 $0) (at (at $0 v0) v1))))))` |

---

## 4. Why Official `ARC-AGI-2 Eval-120` Remained `0 / 120`: Quantitative Diagnosis

A post-campaign structural census comparing `D_train` (`1,000` tasks), the `87` solved tasks, and official `D_eval` (`120` tasks) pinpoints two sharp structural bottlenecks:

1. **10x Canvas-Area Dilution Under Cell-Metered Budgets (`rows * candidates`):**
   - **Solved `87` Subset:** Median input grid area = **`36.0` cells** (`71.3%` are `<= 10×10`; `95.4%` are `<= 15×15`; **`0.0%` are `>= 25×25`**).
   - **Full `D_train` (`1,000` tasks):** Median input grid area = `117.0` cells (`36.7%` are `<= 10×10`; `61.6%` are `<= 15×15`; `8.9%` are `>= 25×25`).
   - **Official `D_eval` (`120` tasks):** Median input grid area = **`316.3` cells** (mean `373.2`; only **`2.5%` (`3/120`)** are `<= 10×10`, while **`31.7%` (`38/120`)** are `25×25`–`30×30`).
   - Because `v2` charges `N_rows` cells per candidate on an exploded `H × W` 2D pixel space, `671M` cells on three `30 × 30` training grids (`2,700` pixel rows) evaluates only **`~248,000` candidate ASTs** — `25x` fewer ASTs than the same cell budget evaluates on three `6 × 6` grids (`108` pixel rows). Subsampling representative background/foreground pixel rows during early bank enumeration (verifying full-grid satisfaction only on candidate hits) would recover a **`10x–25x` effective AST depth multiplier** on `30 × 30` tasks at zero soundness loss.

2. **Absence of Single-Step Stationary Object Tasks in `Eval-120`:**
   - Across all `120` official `D_eval` tasks:
     - Pure unaltered component crop (`obj_select`): **`0 / 120`**.
     - Pure stationary uniform component recolor (`obj_recolor`): **`2 / 120`** (`7b0280bc`, `80a900e0`).
     - Pure stationary component filtering (`obj_keep`): **`2 / 120`** (`d35bdbdc`, `e3721c99`).
   - By contrast, **`10 / 120` tasks** (`0934a4d8`, `20a9e565`, `3a25b0d8`, `4c7dc4dd`, `58490d8a`, `5dbc8537`, `67e490f4`, `6ffbe589`, `8698868d`, `edb79dae`) output a subgrid whose dimensions `(H_out, W_out)` match a selected component's bounding box `(h, w)`, **but with its interior transformed or inpainted** (e.g. `0934a4d8` recovers an `8`-occluded patch via global D4 reflection). Generalizing `obj_select` into a coordinate pullback over `(r_0 + i, c_0 + j)` whenever `H_out = h(o), W_out = w(o)` would immediately expose those 10 tasks to 2D synthesis.
   - The remaining `same_dim` (`81 / 120`) tasks require **non-stationary 1-WL object kinematics** (translating/docking objects along matched anchor ports) or **bounded cellular fixed-point closure** (iterating a local step operator $F$ to fixed point $F^*(X)$ for ray-casting, gravity, and room flooding).

---

## 5. Durable Artifacts & Verification

- **Master 8-Pass Report & Solved Program Listing:** `v2/gates/results/arc-agi-2-deep.txt`
- **Per-Pass Checkpoints, Consolidated Stores (`pass-1..7-*.store.sexp`), & Task Row Summaries:** `v2/gates/results/arc-agi-2-campaign/`
- **Campaign Runner:** `v2/gates/arc-agi-2-deep.lisp` (`make -C v2 arc-agi-2-deep`)
- **Regression & Complexity Verification:**
  - `make -C v2 test -j32`: **`158 / 158` tests, `43,154` checks, `0` failures**.
  - `sbcl --script measure_complexity.lisp --detail v2`: `21` files, `1,377` functions (`48.4%` single-caller folded), `ast_nodes = 74,868`, `eff_cog_sum = 12,501`, `eff_cog_p90 = 27`, `raw_cog_max = 69`.

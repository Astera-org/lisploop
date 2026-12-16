# Out-of-Tree Verification, Kernel Corrections, and Omniglot Rung 1

*6 December 2026. Nothing under `v2/`, `baselines/`, or `docs/datasets/` is modified by these
scripts. Baseline (`k0/v2`) and patched (`k1/v2`) trees are materialized out-of-tree from commit
`d4d54ee` into a scratch directory (e.g., `/tmp/rds_work`). Symbolic work is measured in `v2`'s
deterministic cell ledger; code size is measured by `measure_complexity.sh` (`cccc`).*

This directory holds the reproducible out-of-tree patch, contract tests, dataset converters,
benchmark harness, and Omniglot Rung 1 synthesis pipeline behind `docs/reflection_datasets.md`
(compiled to `docs/reflection_datasets.pdf` via `make`).

## Files in this directory

| File | Purpose |
|:-----|:--------|
| `rebuild.sh` | Archives `v2/` (`d4d54ee`) into `WORK/k0/v2` and `WORK/k1/v2`, applies `kernel.patch` + `extensions.lisp` + `test-extensions.lisp`, runs all 95 contract tests, and prints `measure_complexity.sh` (`2,137 -> 2,585`, `max 74 -> 76`). |
| `kernel.patch` | Minimal 150-line hook patch on `load.lisp`, `synth.lisp`, `task.lisp`, and `tests/run.lisp` (all 6 switches default to `nil`, preserving unmodified `v2` behavior when off). |
| `extensions.lisp` | Five out-of-tree mechanisms: (1) Kraft-valid two-mode `correction-bits`, (2) bounded-exception noisy-channel MDL (`*residual-mdl*`), (3) staged additive residuals (`*use-staged-residuals*`), (4) table-discovered binary/prefix/concat quotient reorientation (`*use-prefix-inverses*`), and (5) CADET unique-consequence determinization + coordinate endomaps (`*use-determinize*`, `*use-endomap*`). |
| `test-extensions.lisp` | Four contract tests added to `v2`'s 91 tests (`95 tests, 40,051 checks, 0 failures`): Kraft inequality $\sum 2^{-L} \le 1$, 1-cell noise recovery, `zip_add` prefix-quotient reorientation, and staged synthesis past `*max-size*`. |
| `bench_ext.lisp` | Out-of-tree mirror of `docs/datasets/bench.lisp` adding CLI flags for the five switches, `guarded-lib=FILE` with unfolded-AST tie-breaker pricing in `*prices*`, `shard=i/n`, and a 15s per-task timeout guard. |
| `concat-lib.sexp` | Single-entry definition of `concat` in `v2`'s operator language for testing `factor-concat.sexp` from `docs/datasets/make_factor.py`. |
| `1darc_to_sexp.py` | Converts all 900 tasks (18 families $\times$ 50 tasks) of `khalil-research/1D-ARC` to `v2` task forms (`(:seq :int) -> (:seq :int)`). |
| `sygus_to_sexp.py` | Converts 109 real PBE-Strings / FlashFill `.sl` benchmarks from `ellisk42/ec/data/sygus` into ASCII `(:seq :int)` tasks with zero string primitives or constant hints. |
| `learn_guarded_lib.py` | Zero-leakage closed-subterm miner for 2-fold cross-validation (`even` $\leftrightarrow$ `odd`), inferring cheap base-value structural guards (`:scalar`, `:subseq`, `:same-len`, `:any`). |
| `omniglot_rung1.py` | Pure-stdlib Python Omniglot Rung 1 pipeline: trains $K=32$ motor-arc primitives, topological pen-lift welding, and $M=64$ 2-part spatial radicals strictly on `strokes_background` (19,280 drawings), then evaluates compression and 20-way 1-shot classification on `strokes_evaluation` (13,180 drawings) and Lake et al.'s official `all_runs` (both raw PNG images and strokes). Supports both standalone execution and `--stage` subcommands driven by `Makefile`. |
| `omniglot_v2_verify.lisp` | Loads exported Omniglot quadratic-arc and 2-part radical programs directly into `k1/v2`, verifying bit-identical rendering (`16/16`) and `term-bits` compression (`174.3 -> 140.8` bits). |
| `Makefile` | Out-of-tree parallel Make build (`-j $(nproc)`) for Omniglot Rung 1 & `v2/` verification, caching intermediate parsed strokes, learned background model, PNG hashes, and per-run results under `BUILD_DIR` (default `~/.cache/lisploop/omniglot`) for fast hot-starts. |
| `run.sh` | End-to-end driver reproducing Waves 1--3 (`symbolic`) and Omniglot Rung 1 (`omniglot`). |

## How to run

```bash
# 1. Build k0/v2 and k1/v2 out-of-tree, run 95 contract tests, and measure cccc complexity:
bash docs/reflection_datasets/rebuild.sh /tmp/rds_work

# 2. Run all symbolic waves and/or Omniglot Rung 1 against downloaded public datasets:
bash docs/reflection_datasets/run.sh /tmp/rds_work /path/to/extdata all
bash docs/reflection_datasets/run.sh /tmp/rds_work /path/to/extdata symbolic
bash docs/reflection_datasets/run.sh /tmp/rds_work /tmp/rds_work/data omniglot

# 3. Or run Omniglot directly via Make (parallel across nproc, intermediates cached out-of-tree):
make omniglot                 # full report + samples + v2 verification
make omniglot-verify          # fast path: model + samples + v2 verification only
make omniglot-clean           # remove out-of-tree BUILD_DIR (~/.cache/lisploop/omniglot)
```

## Summary of verified runs

### 1. Clean precision & regression controls (50M cells/task)

| Benchmark | Arm | Sound | Impostors | Not det. | Unsolved | Cells (M) |
|:----------|:----|------:|----------:|---------:|---------:|----------:|
| `library-tasks.sexp` (61, `scope=none`) | `k0/v2` default | 48 | 0 | 1 | 12 | 578 |
| `library-tasks.sexp` (61, `scope=none`) | `k1/v2` all 5 switches ON | 48 | 1 | 1 | 11 | 702 |
| `symmetry.sexp` held-out (227, `scope=none`) | `k0/v2` default | 93 | 2 | 4 | 128 | 5,767 |
| `symmetry.sexp` held-out (227, `scope=none`) | `k1/v2` all 5 switches ON | **102** | 9 | 7 | 109 | 5,881 |
| `X4` clean held-out (339, 8 rows, `noise=0`) | `k0/v2` default (`docs/datasets` S2) | 297 | 2 | 22 | 18 | 1,815 |
| `X4` clean held-out (339, 8 rows, `noise=0`) | `k1/v2` `residual-mdl=1` | 295 | **2** | 22 | 20 | 1,941 |
| `X4` clean held-out (339, 8 rows, `noise=0`) | `k1/v2` `prefix-inv=1` | **298** | 5 | 23 | 13 | **1,482** |
| `X4` clean held-out (339, 8 rows, `noise=0`) | `k1/v2` all 5 switches ON | 294 | 7 | 24 | 14 | 2,731 |

### 2. Surprise 1 corrections: 1-cell noise cliff & binary factorization (50M cells/task)

| Benchmark | Arm | Sound | Impostors | Not det. | Unsolved | Cells (M) |
|:----------|:----|------:|----------:|---------:|---------:|----------:|
| `X4` (339, 8 rows, `noise=1`) | `k0/v2` default (`docs/datasets` S5) | 0 | 11 | 64 | 264 | 13,878 |
| `X4` (339, 8 rows, `noise=1`) | `k1/v2` `residual-mdl=1` | **210** | 13 | 35 | 81 | 15,407 |
| `X4` (339, 8 rows, `noise=1`) | `k1/v2` all 5 switches ON | 196 | 29 | 49 | 65 | 14,263 |
| `X4` (339, 32 rows, `noise=1`) | `k0/v2` default (`docs/datasets` S5) | 0 | 1 | 14 | 324 | 16,411 |
| `X4` (339, 32 rows, `noise=1`) | `k1/v2` `residual-mdl=1` | **309** | **1** | 4 | 25 | 16,488 |
| `X4` (339, 32 rows, `noise=1`) | `k1/v2` all 5 switches ON | 284 | 2 | 4 | 49 | 16,757 |
| `factor-zipadd` (80 = 40 of 5-op + 40 of 7-op) | `k0/v2` default (`laws=1`: 2/80) | 6 | 0 | 0 | 74 | 3,965 |
| `factor-zipadd` (80 = 40 of 5-op + 40 of 7-op) | `k1/v2` `prefix-inv=1` (5-op: **38/40**) | **57** | 1 | 3 | 19 | **1,488** |
| `factor-zipadd` (80 = 40 of 5-op + 40 of 7-op) | `k1/v2` all 5 switches ON | 52 | **0** | 3 | 25 | 2,290 |
| `factor-concat` (80, `concat-lib.sexp` in scope) | `k0/v2` default | 1 | 0 | 0 | 79 | 3,989 |
| `factor-concat` (80, `concat-lib.sexp` in scope) | `k1/v2` `prefix-inv=1` (5-op: **39/40**) | **56** | **0** | 1 | 23 | **1,761** |

### 3. Surprise 2 broad public benchmarks (`scope=none`, zero domain primitives)

| Benchmark | `k0/v2` default | Naive `ladder=1` | `k1/v2` structural routes | `k1/v2` 2-fold priced-guarded |
|:----------|----------------:|-----------------:|--------------------------:|------------------------------:|
| **List Function 250** (50M) | 92 (7,824M) | 56 (9,979M) | **100** (3 imp, 7,786M) | 89 at $\ge 3$ / 82 at $\ge 2$ (1 imp) |
| **DreamCoder List 217** (50M) | 150 (2,623M) | 122 (4,446M) | **152** (5 imp, 2,429M) | 130 (5 imp, med. **50.7k** cells) |
| **SyGuS Strings 109** (20M) | 18 (5 imp, 1,789M) | 26 (5 imp, 1,612M) | **32** (5 imp, 1,548M) | **32** (**2 imp**, 1,506M, med. **510** cells) |
| **1D-ARC Full 900** (20M) | 108 (23 imp, 16,422M) | 12/180 (13 imp) | 107 (`det+endo`, `move-1p` **12.3x** faster) | **144** (**22 imp**, 14,140M, med. **1,314** cells) |

### 4. Omniglot Rung 1 (`strokes_background` $\to$ `strokes_evaluation` & `all_runs`)

- **MDL compression (13,180 held-out drawings, ~1.5px RMS):** `2,566.0` raw bits $\to$ `154.6` bits (flat $K=32$ motor arcs, `16.60x`) $\to$ `153.1` bits (+64 background spatial radicals) $\to$ **`150.9` bits (`17.00x`)** (+within-alphabet reflective adaptation).
- **80 within-alphabet 20-way 1-shot runs (`omniglot_probe.py`, `seed=20261206`):** compass code `62.3%` $\to$ raw MHD `42.06%` $\to$ canonical MHD `30.31%` $\to$ projective tangent $(\cos 2\theta, \sin 2\theta)$ `18.75%` $\to$ generative affine/part MDL `15.38%` $\to$ **+background radicals `15.19%`** (`15.31%` at $4\times$ coarse-word pruning).
- **Official Lake et al. (2015) *Science* 20-run `all_runs` (400 trials):**
  - **Raw $105\times 105$ PNG images (zero stroke info):** pixel MHD `38.75%` (paper: `38.8%`) $\to$ inertia-tensor $(\cos 2\theta, \sin 2\theta)$ `25.75%` $\to$ **oriented affine/part MDL `16.25%`**.
  - **Stroke-program synthesis:** canonical MHD `23.75%` $\to$ projective tangent `15.50%` $\to$ generative MDL (no lib) `6.25%` $\to$ **+background radical library `6.00%` (`376/400` correct)**, and **`6.00%`** with two-stage coarse-word top-5 amortization ($4\times$ fewer alignments, beating ConvNet `13.5%` and BPL-no-library `~13.0%`).

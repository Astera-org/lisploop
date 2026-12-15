## Reach audit: how much of the new kernel code anything reaches

**Bottom line.** Of the 11,435 lines added since HEAD, default `solve-task` can reach 20% (2,263), and functions holding 13% (1,527) ran in 1,612 default calls. 43% (4,900) needs a non-default switch, 29% (3,304) is reached only from the X5 agenda, 8% (889) only from gates or tests, and 9 lines are dead.

`report.md` was not written: the harness refuses report files from a sub-agent. Rerun steps are in the header of `run.sh`; method, judgment calls and errors are below.

### Files (all under `/tmp/claude-1000/s/059147338321/scratchpad/agents/reach/`)
- `run.sh`: `bash run.sh static|dynamic|all`. `static` (1 minute) was rerun end to end and reproduced every number. `dynamic` (9 minutes, 4 processes) was not run as a whole; its commands are the ones I ran by hand.
- `out/tables.md`: every table, including old files per file.
- `out/functions.tsv`: per form: file, line, lines, added lines, cccc, class, gating switch, status against HEAD, calls in each run.
- `out/switches.tsv`, `out/cut-table.tsv` (141 cuts), `out/structs.tsv`, `out/work-literals.tsv`.
- Scripts: `scan.lisp`, `graph.lisp`, `manual-cuts.lisp`, `dyn.lisp`, `check_dyn.py`, `chains.py`, `sizes.py`.

### Method
- **Static:** a symbol-level graph over toplevel forms. A reference counts only if the compiled function holds it. Tests on specials and structure slots are evaluated at load-time values, and dead arms give no edges. A special keeps its default only while no live code binds it.
- **Classes**, first match wins: R0 default `solve-task`; R1 same roots with a switch freed; R2a `gates/x5.lisp` at `x5.py` defaults; R2b needs an `x5.py` option; R3 gates or tests only; R4 no caller.
- **Dynamic:** a counter in every `defun`.
- **Sizes:** cccc per function summed to the file; totals match 4,363 and 8,585. Lines include the comments before a form.

Judgment calls:
- "Default" is the kernel as loaded, not the X4 plain arm's bindings.
- R0 roots are `solve-task`, what `gates/public.lisp` and the X4 plain arm call around it, and load-time forms.
- `*library*`, `*solvers*` and `*stop-on-search-defect*` are free in R0.
- Routes that need particular data stay R0.
- One cut is by hand: `initial-routes` to `demand-route`, which needs `*refine-requirements*`.
- Variable categories are assigned by hand.

### The 21 new files (lines / cccc)

| file | total | R0 ran | R0 not run or data | R1 | R2a | R2b | R3 |
|---|---:|---:|---:|---:|---:|---:|---:|
| abstraction | 411/138 | · | · | · | 158/50 | 193/67 | 58/22 |
| agenda | 1,663/607 | · | · | · | 1,514/562 | 127/41 | 11/3 |
| bindings | 206/66 | · | · | · | · | 205/66 | · |
| context | 131/60 | · | · | 45/19 | · | · | 85/40 |
| coordinates | 606/286 | · | 20/13 | 585/273 | · | · | · |
| demand | 1,210/555 | · | · | 1,164/548 | 10/5 | · | 28/2 |
| forest | 349/136 | · | 6/3 | 341/132 | · | · | · |
| function-space | 199/90 | · | · | 46/22 | 151/68 | · | · |
| obligations | 146/54 | · | · | 145/54 | · | · | · |
| observations | 677/297 | · | · | 671/296 | · | · | 3/0 |
| positions | 306/136 | · | · | 305/136 | · | · | · |
| productions | 359/123 | · | · | 267/103 | 90/20 | · | · |
| required | 398/200 | · | · | 393/200 | · | · | · |
| retries | 95/28 | · | · | · | 47/12 | 47/15 | · |
| schemes | 290/128 | · | · | 6/2 | · | · | 282/126 |
| sections | 139/50 | · | · | · | · | 138/50 | · |
| separators | 635/297 | 336/200 | 178/58 | 109/35 | · | · | 11/4 |
| transfer | 110/24 | · | · | · | · | · | 103/24 |
| transport | 248/105 | · | · | 247/105 | · | · | · |
| uniform | 119/49 | · | 33/11 | 58/29 | · | · | 27/9 |
| validation | 403/166 | · | · | 44/12 | 333/143 | · | 24/10 |
| witness | 131/42 | · | · | 128/42 | · | · | · |
| **all** | 8,831/3,635 | 336/200 | 237/85 | 4,554/2,010 | 2,303/859 | 710/238 | 632/241 |

R4 in new files: 9 lines (`agenda-cases`, `workshop-transfer`).

### Pre-existing files and totals (lines / cccc)

| group | total | R0 ran | R0 not run or data | R1 | R2a | R2b | R3 | R4 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| new forms | 1,531/652 | 644/334 | 474/148 | 160/48 | 155/73 | · | 98/49 | · |
| changed forms (whole form) | 4,501/1,725 | 2,217/991 | 677/170 | 641/216 | 507/174 | · | 459/174 | · |
| unchanged forms | 6,770/2,574 | 2,493/1,079 | 1,195/238 | 1,699/774 | 788/293 | · | 590/186 | 5/4 |
| **whole kernel** | 21,583/8,585 | 5,690/2,604 | 2,583/641 | 7,054/3,048 | 3,753/1,398 | 710/238 | 1,779/650 | 14/6 |
| **added since HEAD** | 11,365/4,337 | 1,527/573 | 736/245 | 4,900/2,024 | 2,594/943 | 710/238 | 889/312 | 9/2 |

- 140 lines sit outside any form, 70 of them added. R2c is empty.
- The live new code in old files is in `synth.lisp` (1,719 lines of new or changed forms in functions that ran) and `task.lisp` (436).
- R3: 532 lines are tests only, 1,229 gates and tests, 18 gates only.

### R1 by switch (lines unlocked when freed alone)
- `*open-calls*` 1,176 (demand, required, obligations)
- `*coordinate-mode*` 997 (coordinates, positions)
- `*refine-requirements*` 937
- `*use-linear-pullbacks*` 711 (observations)
- `*use-clique-cuts*` 315, `*use-dual-charts*` 265, `*use-problem-memo*` 262
- `*witness-ops*` / `*witness-basis*` 182
- `*use-degree-transport*` 149, `*use-order-transport*` 98
- Needed together with another: `*use-wake*` + `*vocabulary*` about 500, `*use-packed-witnesses*` 470, `*required-answers*` 304.

These sets overlap; do not add them.

R1 against the agenda, of 7,054 lines:
- 2,884 are in the static default-X5 reach, because the agenda binds the special itself.
- 5,810 are reachable with `x5.py` options free.
- 1,244 are reachable by no `x5.py` flag; 943 of those are `*coordinate-mode*`, which only `gates/arc1.lisp` and tests set.

R2b by option: `*infer-callbacks*` 398, `*section-pricing*` 138, `*rank-retries*` 62, `*placement-order*` 46, `*stage-witnesses*` 38, `*nominate-solutions*` 21, `*acquisition-policy*` 8.

### Switch census
72 new specials (90 to 160 distinct names; `*guard-probe-specs*` and `*kernel-reorient-cache*` removed).

| category | count |
|---|---:|
| feature switches | 34 |
| caps | 3 |
| enabling data | 4 |
| state and caches | 13 |
| meters and observers | 13 |
| tables | 4 |
| constant | 1 |

Per file: synth 29, agenda 15, validation 5, demand 4; ops, wake, task, forest, observations, obligations 2 each; seven files 1 each.

The only changed default is `*guard-feature-names*` (list extended). No old switch changed.

Feature switches by default:
- **On (`t`), 5:** `*use-conflict-cuts*`, `*guarded-projections*`, `*refine-witnesses*`, `*use-validation-witnesses*`, `*share-validation-prices*`.
- **Keyword, 3:** `*witness-sites*` `:root`, `*observe-steps*` `:predicate`, `*acquisition-policy*` `:standard`.
- **Off (`nil`), 26:** `*use-order-transport*`, `*use-degree-transport*`, `*coordinate-mode*`, `*use-linear-pullbacks*`, `*stage-witnesses*`, `*use-packed-witnesses*`, `*pace-witnesses*`, `*choose-witness-row*`, `*refine-requirements*`, `*open-calls*`, `*required-answers*`, `*call-contexts*`, `*stop-on-search-defect*`, `*rank-retries*`, `*learn-productions*`, `*use-nomination-support*`, `*joint-dictionary*`, `*nominate-solutions*`, `*composition-only*`, `*placement-order*`, `*fixed-module-panel*`, `*probe-unseen-placements*`, `*section-pricing*`, `*infer-callbacks*`, `*confirm-model*`, `*nominate-contexts*`.

Caps: `*separator-budget*` 64 (0 turns the route off), `*forest-limit*` 400000, `*local-witness-size*` nil, `+demand-fuel+` 100000.
Enabling data: `*scope-policy*`, `*function-laws*`, `*witness-basis*` nil; `*quotient-solvers*` `:auto`.

Eight switches or caps are set by no kernel file and no gate, only tests or `docs/` scripts: `*pace-witnesses*`, `*choose-witness-row*`, `*forest-limit*`, `*observe-steps*`, `*separator-budget*`, `*guarded-projections*`, `*use-validation-witnesses*`, `*share-validation-prices*`.

Numeric literals in new files: 29 numeric parameter defaults (budgets of 1e6, 5e6, 5e7, 1e8; rounds 8; cap 32; share 1/8) and 130 literals in comparisons or arithmetic, most in separators (39) and agenda (32). The list is not exhaustive.

### Dynamic cross-check

| run | functions ran | static reach | ran outside static |
|---|---:|---:|---:|
| default `solve-task`, 1,612 calls | 410 | 511 (R0) | 0 |
| X5 quick, flags at 0 (260 jobs) | 680 | 994 | 0 |
| X5 quick, 13 flags on | 895 | 1,236 | 0 |

- **Default calls:** all public tasks (lf250 250, eclist and sygus 326, 1D-ARC 900) and 136 battery tasks with the 61-function library, some with `:hold-back` or `:noisy`. A 171-call sample ran 407, so the set is near saturation.
- **New files under default:** only `separators.lisp` ran, 22 functions: `guarded-chart-route`, `conditional-chart`, `partition-plan`, `guard-bank`, `extend-chart`, `improve-chart` and 16 helpers.
- **New functions in old files that ran:** 49 (task 17, synth 14, ops 7, terms 3, others 8). Names are in `out/tables.md`.
- **Disagreements:** 101 static-R0 functions never ran, all data-dependent. The largest group is `hof-library-route` and its callees (34 functions, 470 lines), which needs a library entry with a higher-order specification. In new files it is 13 separators functions plus `rectangular-axes`, `forest-data-p`, `uniform-instance-p`.
- **X5 at defaults, new files:** 169 of 611 functions ran (agenda 91, separators 22, validation 17, abstraction 14, witness 12, function-space 11).
- **X5 with 13 flags, new files:** 376 ran (5,047 lines), adding demand 64, observations 48, transport 18, required 16, bindings 13.
- **Never ran in any run:** 233 new-file functions (3,254 lines), including all of coordinates, positions, context, transfer and retries, and 20 of 21 in schemes.

### Structures
- 40 `defstruct`s at HEAD, 100 now (60 new, none removed); slots 345 to 728.
- New per file: observations 7, demand 5, agenda 5, productions 4, validation 4; seven files 3 each; retries, schemes and synth 2 each; eight files 1 each.
- New by class: R0 4 (`scope-policy`, `guard-decision`, `conflict`, `support-index`), R1 34, R2a 13, R2b 3, R3 6.
- 13 old structures grew: `problem` 40 to 47, `outcome` 9 to 16, `entry` 12 to 16, `record` 8 to 12. The new `agenda` has 46 slots.

### Known errors
- **Function grain.** A switch-dead arm inside a live function still counts as R0, so "R0 ran" is lines of functions that ran, not lines that ran. An expression-coverage run (`sb-cover`) would tighten it.
- **Bounds.** Static R0 is an upper bound; the dynamic set is a lower bound.
- **Short X5 runs** (under a minute): late mechanisms did not start. `retries.lisp` did not run with its flag on, and one `productions.lisp` function ran.
- **`docs/` scripts are not roots.** 517 Lisp scripts there call the kernel: 67 of 120 R3 functions and 147 of 485 R1 functions are named in one, and `workshop-transfer` (R4) is called from `docs/v2_reflective_search/orders-live.lisp`.
- **Counters are on `defun` only.**
- I once ran `rm -rf` on a run folder name that did not exist; nothing was deleted.

### What matters most
1. **The new files are almost entirely off the default path.** Of 8,831 lines, default `solve-task` reaches 573, and only `separators.lisp` runs. The default behaviour changed through edits to `synth.lisp` and `task.lisp` and through the separator route, which is on by default (`*separator-budget*` 64, `*use-conflict-cuts*`, `*guarded-projections*`). Those and the other default-on switches are the ablation list.
2. **The growth is switched-off code, not dead code.** 4,900 added lines (2,024 cccc) sit behind switches that default to off, four of which unlock most of it; 9 lines are dead.
3. **Some of it nothing in the product path turns on.** `coordinates.lisp` and `positions.lisp` (about 890 lines, 409 cccc) are reachable only through `*coordinate-mode*`, which no agenda flag sets.
4. **The default agenda uses about a quarter of the added code** (2,594 lines); 710 more need a flag, and 3,254 new-file lines ran in none of my runs.

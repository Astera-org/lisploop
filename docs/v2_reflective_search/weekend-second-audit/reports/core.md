# Core search audit: `v2/synth.lisp` and `v2/task.lisp`

**Scope.** I read all 95 hunks of the `synth.lisp` diff (+1002/−431) and all 9 of `task.lisp` (+442/−135), and ran probes on both frozen copies. Labels are **measured**, **source**, **claimed**; line numbers are working-tree.

**The notes file `report.md` was not written.** The Write tool refuses report files from a sub-agent, and I did not route around it. The per-hunk classes and line counts are in `/tmp/claude-1000/s/059147338321/scratchpad/agents/core/classify.py`, which checks every hunk against the diff; a compact hunk map is at the end.

## Main finding

The default search changed, and its largest change has only a unit test behind it.

**Measured** on 73 public tasks at gate budgets (`out/public-head.txt`, `out/public-work.txt` in that directory):
- Verdicts are identical on all 73. Three programs differ (lf250 c042, c114, c162), all still sound.
- Cells differ on 36 of the 40 tasks that finish under the cap: 56.22M at HEAD, 52.20M now.
- Unsolved tasks that reach the cap now stop at exactly the budget. At HEAD 12 of 33 overran, by up to 367,123 cells.

Attribution, by two further runs of the working copy:
- **Confirmation clock.** With HEAD's clock overlaid (`overlay-confirm.lisp`), 20 of the 36 come back within 1% of HEAD's cells, against 8 without it, and c042 and c114 return to HEAD's programs.
- On c042 the working tree accepts `(if (< 0 v0) (+ 1 1) (+ v0 5))`, 10 nodes, where HEAD's longer window reached a 9-node arithmetic term.
- **Separators.** With the three separator switches off, 13 of 40 match HEAD's cells exactly instead of 4. No program moves.
- **Tabulate maps.** c162 stays changed under both: a `tabulate` at 439,095 cells replaces HEAD's `scan` at 2,488,387.

## (a) Classes

| Class | synth +/− | task +/− |
|---|---:|---:|
| 1. Audit defects A, B, C | 116 / 43 | 77 / 26 |
| 2. Other contract repairs | 181 / 78 | 19 / 11 |
| 3. Hooks for new modules | 241 / 26 | 185 / 2 |
| 4. Default search behaviour | 409 / 220 | 46 / 19 |
| 5. Refactor, rename, move | 55 / 44 | 115 / 64 |
| 6. Deletions | 0 / 20 | 0 / 13 |

The totals equal the diff; splits inside mixed hunks are my estimate. Class 4 in synth is tabulate maps 98/64, HOF pullback through `fold`/`if`/`try` 93/16, fold split 71/64, place accounting 60/12, scheduler 28/18, guard features 26/9, confirmation 17/11, provenance removals 16/26. In task it is rival review.

## Repairs

**A, memo scope** (synth.lisp:4344–4539). Real and fixed. **Measured**: HEAD stays unsolved at size 5 after failing at size 1 in the same kernel; the working tree solves `(+ x x)` warm and cold. The sufficient part is small: only replayable solutions are stored, and a hit is re-verified (4513, 4524–4539). The rest is the key, which grew from 8 special variables to 72, listed by hand (4448–4488).

**B, kernel isolation.** Nothing in these files except the kernel generation in the memo key (4466).

**C, evidence boundary** (task.lisp:87–186). A pass that uses tested or learned filters gets at most 3/4 of the budget (148); on a miss, a fresh search with them off gets the rest. The audit asked for this. It also means a guided search that needs more than 3/4 now loses. The public gate does not take this path (**measured**: its seven solvers are `:observed`).

| Other repair | Where | Verdict | Found by |
|---|---|---|---|
| Binders capture inputs named `v0`, `v1` | synth.lisp:1962–1992 | Real. **Measured**: HEAD raises a Lisp error; now solved | constructed stress test (claimed) |
| Input named `wanted` | synth.lisp:548–564, 794 | Real. **Measured**: HEAD unsolved with 24 refused offers; now 65 cells | same |
| Replay answers a root, is never a production | synth.lisp:685–705, 1145, 1580 | Real by test (tests/kernel.lisp:27, 44) | constructed probe |
| Stride must fix a recurrence's roots | synth.lisp:2098–2112 | Real (tests/phase2.lisp:103) | long run: `transfer-00129` stopped a gate |
| Typed padding | synth.lisp:2005–2018, 3214 | Real by source | exposed by the positions module |
| Parametric `gather` | task.lisp:24 | Real (claimed crash) | long run: ARC smoke run, task 22 |
| A cut step is still accounted | synth.lisp:4595–4608 | Needed only because hard limits were added (task.lisp:113, synth.lisp:2188) | interrupted runs |
| `*stop-on-search-defect*` | synth.lisp:1124–1135 | Diagnostic; `gates/common.lisp:10` sets it for every gate | long runs |
| Clique route owns its bank | synth.lisp:3881–3975 | Not verified; off by default | unknown |

## Hooks (class 3)

On by default: `*use-conflict-cuts*` t, `*separator-budget*` 64, `*guarded-projections*` t (synth.lisp:273–281, 3273–3279, 4189–4196). They serve separators.lisp and the `:partition` route.

Off by default:
- `*scope-policy*` (109) and eleven witness variables (112–128; nil except `*witness-sites*` :root, `*forest-limit*` 400000, `*refine-witnesses*` t), with staging in task.lisp:448–458, 551–592: witness.lisp, forest.lisp, productions.lisp, context.lisp, agenda.lisp.
- `*refine-requirements*`, `*open-calls*`, `*required-answers*`, `*call-contexts*`, `*observe-steps*` (:predicate): demand.lisp, required.lisp, bindings.lisp.
- `*use-linear-pullbacks*`: observations.lisp. `*function-laws*`: function-space.lisp.
- `*coordinate-mode*`: coordinates.lisp, positions.lisp, sections.lisp.
- `*use-order-transport*`, `*use-degree-transport*`: transport.lisp.
- `*refinement-fits*`, `*observe-variants*`, task `domain` and `rectangles`: validation.lisp. `*production-reserve*`: productions.lisp.

Dispatch is in `add-root-routes` (synth.lisp:4170). The X5 gate sets these from 27 positional numbers (gates/x5.lisp:117–140).

## (d) Why the default path differs (source)

1. The root pass runs under a hard work limit (task.lisp:113).
2. The confirmation clock starts at the offer and is not restarted at step exit (synth.lisp:1068–1080, 4565). `*use-size-order*` is nil, so this window is the only guard on a conditional.
3. `place` includes a held fit's alternatives (947–958), and 14 offer sites pass the count on. A failing offer with alternatives above 1 no longer closes the problem (1161).
4. Fold is two competing routes (2849–2910).
5. Tabulate maps take size-1 coordinates, interleave enumeration with use, share pad jobs, and have a hard cap (2020–2209).
6. Charts remember refuting row pairs and charge for them; `extend-chart` and `:partition` are new.
7. `defer-behind-leaf-cost` no longer waits on a leaf that is not live (3317).
8. Rival review adds contractions (task.lisp:244, 297).

## (b), (c)

- There are 29 new `defvar`s in synth.lisp and 2 in task.lisp. Besides the hooks above: `*step-start*` 0 (341) and `*reserved-inputs*` nil (1962), both internal state, and `*stop-on-search-defect*` nil (1126). Only the three separator switches act by default. No existing default changed (**measured**).
- Literals removed: 12,000,000 cells in `maps-ready-p`; three clique thresholds; the two-data-parameter cap on HOF entries; the bare-map test; the 20% zero density in a guard feature, now "any zero" (3147).
- `*route-names*` has 30 names against 17 at HEAD (record.lisp:49). `:join`, `:dual` and `:prefix-fold` rename or split HEAD routes. `:partition` is new and on. Nine are off: `:equation`, `:order`, `:degree`, `:witness`, `:coordinate`, `:reconsider`, `:observation`, `:demand`, `:callback`.

## (e)

- `solve-with-counterexamples` is validation.lisp:352–403, on about 155 lines of support. Its plain form is on the X5 path (agenda.lisp:297) and the X6 path (gates/discovery.lisp:34).
- `:reuse` is used by the cegis gate. `:retain` and `:membership` are used only by tests and by scripts under `docs/`.
- `solve-task :account` has five kernel callers and the agenda needs it. `:require-defined` has no kernel or gate caller.

## (f)

- Removed here: `:found` (621), every `:reflected` rule (nine sites at HEAD), the `:hof` probe branch.
- Multiplied: `:replay`, from 5 sites to 12.
- **Claimed** (protocol.md:29): removing the origin checks dropped LF250 "full" to 105 sound against 126 cold. `scope-policy` is the replacement: name lists per role, built by the agenda.
- Three hand-kept lists must name every new mechanism: `tentative-search-p` (task.lisp:87), the reserve rebindings (163–180), the memo key.
- New fractions: primary pass 3/4 (task.lisp:148, from HEAD's quarter reserve); route policy off in the last quarter (synth.lisp:4622; claimed origin X5 job 139); input screen and witness stage a quarter each (task.lisp:453, 578; no derivation found); separator budget 64, chosen on the agent's own tables.

## (g)

- **Measured**: synth 1,688.5 → 1,884 points; task 122.5 → 255.5. That is 328.5 of the kernel's +4,222. The agent's own budget was +1,450 (protocol.md:3).
- Grew most: `solve-rows` +18, `leaf-route` +11, `injective-place-bindings` +8, `find-rival` +7.5.
- Split to the cap: `solve-task` became `solve-once`, at exactly 25, plus several helpers. `make-routes` stays at 22 by peeling off `add-root-routes`, itself 22. `fold-route` and `step-problem` were split for behaviour.
- Kernel-wide, functions at 22–25 went from 4 to 20, and four now sit at exactly 25.

## (h) Judgment

- **Keep**: the memo's positive-only rule; the binder, `wanted`, stride, padding and `gather` repairs; replay as a role, but read in one place; the threshold and provenance removals, subject to the library-bearing gate arms.
- **Price of the modules**: the off-by-default hooks (+384 lines), 64 memo-key variables, `scope-policy` and staging in task.lisp, the outcome slots.
- **Default changes without a gate measurement**: the confirmation clock (unit test only, tests/discovery.lisp:214); place accounting (one constructed fixture); tabulate maps (chosen on ten hand-made computations, learning-arguments.md:230); the fold split; contractions; the hard cap.
- Separators are the one default with a gate measurement. **Claimed** (results/collateral/costs.tsv): the single cut, which is the default, gained 0 and lost 0 on all four public sets, for about +0.01% cells.

The repairs are real. The method fits the suspicion: each leak found by a probe or a long run was closed by hand at its site, and three lists now have to be kept in step with every switch.

## Not verified

- Full public, X4 and X7 gates. The sample cannot bound sound or impostor counts.
- The cell differences that remain after the two overlays were not attributed one by one.
- The agent's reproducers were not rerun. Library-bearing paths were read, not run.
- I found no public-gate rerun of the final tree in its three main documents. A mid-run snapshot (claimed, same file) reads LF250 126, eclist 169, SyGuS 38, 1D-ARC 176 sound, against 125, 170, 36, 178 in the audit of HEAD (docs/v2_integration_audit.md:35–38).

## Hunk map (diff order)

synth.lisp:
- 1A: 88–92.
- 2: 10, 11, 16–18, 24, 28, 30–32, 36, 62, 66, 70, 77–79.
- 3 off: 1, 2, 4, 7, 19, 26, 27, 50, 81, 85. 3 on: 5, 12, 56, 57, 63.
- 4: confirmation 6, 22, 86, 93; place 9, 20, 25, 43–46, 74, 80; provenance 13, 21, 23, 29, 52, 68, 69, 72, 83; maps 40–42; fold 49, 82; HOF 67, 71; scheduler 64, 75, 87, 95; guards 59.
- 5: 33, 34, 47, 48, 53, 61. 6: 76.
- Mixed: 3, 8, 14, 15, 35, 37–39, 51, 54, 55, 58, 60, 65, 73, 84, 94.

task.lisp: 1 (rivals, `gather`, hooks); 2 (hooks, refactor); 3 (C, hooks); 4 (deletion, rivals, refactor); 5 (refactor); 6 (repair); 7 (repair, C, hooks, refactor); 8 (hooks); 9 (repair).

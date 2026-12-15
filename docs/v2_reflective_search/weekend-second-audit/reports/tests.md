# Tests audit

Full inventory, one row per new test (191 rows, with class, defect, dependencies, switches, checks, seconds, result on HEAD's kernel, date added):
/tmp/claude-1000/s/059147338321/scratchpad/agents/tests/report.md

Test files cited below as `name.lisp:line` are in /tmp/claude-1000/s/059147338321/scratchpad/work/v2/tests/ (the frozen copy of the working tree).

**Headline.** The new tests are mostly not a tail of fixes. 140 of 191 exist to pin a new mechanism on an example written for it; 56 carry a regression. About a fifth (38) touch none of the 21 new modules. The regression list supports the owner's hypothesis in one specific form: the commonest defect is "cached answer differs from recomputed answer", closed by hand one key at a time, with no general check added.

## Scope
- **measured** Frozen working copy: 314 tests, 140,073 checks, 0 failures (three runs). HEAD: 123 tests. 191 new: 166 in seven new files, 25 added to old files. No HEAD test removed.
- **source** All 191 bodies read: 130 in depth, 61 once (mostly agenda and campaign pricing tests in discovery, and the later parts of demand, required, bindings). None classified from its name.
- Classes and the K/E column are my judgment. Origins of regressions come from the agent's narrative (**claimed**).

## (a) Counts
A test can carry several letters.

| file | new | C | R | M | N | primary C / R / M |
|---|---|---|---|---|---|---|
| codec | 2 | 2 | 2 | 0 | 0 | 0 / 2 / 0 |
| algebra | 3 | 3 | 3 | 0 | 0 | 0 / 3 / 0 |
| kernel | 10 | 8 | 9 | 1 | 1 | 1 / 9 / 0 |
| phase2 | 9 | 4 | 3 | 9 | 2 | 0 / 1 / 8 |
| x7 | 1 | 0 | 1 | 1 | 0 | 0 / 1 / 0 |
| discovery | 85 | 28 | 25 | 71 | 22 | 2 / 17 / 66 |
| observations | 22 | 8 | 5 | 19 | 6 | 1 / 5 / 16 |
| demand | 22 | 8 | 2 | 21 | 9 | 1 / 2 / 19 |
| bindings | 14 | 5 | 2 | 14 | 1 | 0 / 2 / 12 |
| required | 14 | 6 | 1 | 14 | 3 | 2 / 0 / 12 |
| productions | 4 | 1 | 1 | 4 | 3 | 0 / 1 / 3 |
| interface | 5 | 3 | 2 | 4 | 0 | 0 / 1 / 4 |
| **all** | 191 | 76 | 56 | 158 | 47 | 7 / 44 / 140 |

- 85 tests (44%) carry only M or M+N.
- **measured** 97,594 new checks, 88% of them in two loop-generated tests; the median new test has 12.
- **measured** On HEAD's kernel: 1 new test passes, 2 time out, 18 fail on values with every function present, 170 need functions absent at HEAD.

## (b) What goes with what (measured)
"Named" = the test or its helpers name a symbol of the module, so it must go or be rewritten if the module is parked. "Run" = it executes a function of the module.

| module | named | run | module | named | run |
|---|---|---|---|---|---|
| agenda | 41 | 43 | productions | 5 | 25 |
| validation | 39 | 49 | schemes | 4 | 21 |
| demand | 36 | 48 | transfer | 3 | 3 |
| forest | 25 | 77 | uniform | 3 | 21 |
| required | 11 | 11 | bindings | 2 | 3 |
| abstraction | 10 | 11 | context | 2 | 2 |
| function-space | 8 | 8 | retries | 2 | 2 |
| observations | 8 | 20 | positions | 1 | 1 |
| separators | 8 | 46 | sections | 1 | 1 |
| witness | 8 | 27 | transport | 1 | 2 |
| coordinates | 6 | 10 | obligations | 5 | 37 |

- By group (named): outer loop (agenda, validation, retries, transfer, context, sections, abstraction) 76; demand and witness search 52; routes and charts 24; typing and laws 15.
- Only separators, abstraction and validation are on the default path: 54, 10 and 7 of the 123 pre-existing tests execute them. No pre-existing test executes any of the other 19.
- **Independent of all new modules: 38 new tests.** 28 guard repairs to code that existed at HEAD (kernel 10, discovery 11, codec 2, observations 2, algebra 1, demand 1, interface 1). The other 10 pin new functions added inside old files (reflect, task, synth, ops).
- 53 new tests turn on at least one new default-off switch.

## (c) Accommodating tests
- **Fixtures that are the mechanism's own template (source).** `bindings.lisp:49-62`: ten tasks from one template, nine solved, callback learnt, tenth cheaper. `demand.lisp:70-78`: 16 inputs "derived by docs/v2_reflective_search/demand-gap.lisp", mined so the old probe misses. `discovery.lisp:2433-2434`: `(check-equal 12 a)`, `(check-equal 9 b)`. The observation-route fixture in `observations.lisp` installs exactly the two operations the route needs. About 10 tests of this kind.
- **Weak assertions (source).** `discovery.lisp:757` passes when nothing is found; `observations.lisp:121` and `:156` accept either of two statuses; 45 checks that some ledger count is positive; 12 bare existence checks. Nearly always beside a real equality. Tests that cannot fail: 4 or 5.
- **Numbers copied from output (source).** 51 checks of a literal against a meter count; cache hit and miss counts at `discovery.lisp:1526-1563`; pinned vectors at `discovery.lisp:1066` and `:1236`. 47 tests (25%) pin such a number.
- **Route-winner assertions (source).** 26 checks require the new route to be the winner, so a correct answer by another route fails.
- **Seeds (measured).** 13 seeded fixtures re-run under other seeds: 11 pass under all of them, so they are not tuned to the seed. `test-callback-atomicity-and-refinement` passes under 2 of 12 for a benign, unwritten reason (it needs a sample without the input 1). `test-mixed-function-columns` passes under 8 of 12.
- The dominant form is none of these: the example was written after the mechanism, so the test shows existence, not generality. Against that, 11 tests check a pruning or caching rule against an independent reference over a whole small space.

## (d) Changes to pre-existing tests (measured)
Three lines changed. Nothing deleted, nothing weakened, one expectation changed. HEAD's 123 tests on the working kernel: 122 pass.
- `record.lisp:314` `test-the-readers-of-the-record`: **changed expectation.** Before, operator uses were counted over every outcome with a program; after, only over `:solved` outcomes, plus one new check. HEAD's version fails on the working kernel (expected 10 names, got 7). The kernel changed and the test followed; the change is defensible.
- `phase3.lisp:287`: a check for "some entry has two parameters" replaced by a stronger one (types and behaviour for k = 0..4).
- `audit.lisp:275`: a fresh kernel is now bound; expectation unchanged.
- Unchanged text over changed behaviour: the x7 three-pass curriculum test takes 13.0 s on HEAD's kernel and 2.4 s now, with the same 41 checks. Old tests assert outcomes, not work.

## (e) Regressions
56 tests. 28 are for code that existed at HEAD; 28 concern new code.

| origin (claimed) | K: the kernel's record could expose it | E: plain engineering |
|---|---|---|
| long run, pilot or run trace | 11 | 11 |
| small probe or reasoning | 19 | 10 |
| initial audit's probes | 2 | 1 |
| caught by the suite | 1 | 1 |

By kind: stale memo, cache, certificate or vocabulary 15; accounting 6; a cut read as a verdict 5; name capture 4; scope leak 4; soundness 4; other 18. 23 belong to the family named in the brief (stale cache, changed definition, cutoff, interruption, restart); 8 of those were found in a long run.

The 15 most telling:
1. `test-memo-across-search-bounds`: an "exhausted" memo entry survived a larger bound. Audit probe. K.
2. `test-effective-prices-in-memo`, `test-memo-leaf-codes`, `test-memo-conditional-support`, `test-permissions-on-warm-memo`: four more omissions from the same memo key, each found by a new probe. K.
3. `test-memo-evidence-allowance`, `test-joint-policy-and-memo`, `test-memo-keeps-count-without-rebilling`: the same again in other keys. K.
4. `test-projected-price-columns`: a cache returned a 555,655-cell answer for what is a 3M-cell miss. Long run. E (outer-loop cache).
5. `test-confirmation-starts-at-offer`: an answer found at 35.6M cells was credited at 50M. Trace. K.
6. `test-wait-for-a-runnable-leaf-only`: 500,000 empty confirmation steps. Trace. K.
7. `test-tentative-reserve-and-work-accounting`: 834,144 cells against a budget of 800,000. Trace. E.
8. `test-priority-without-advice`: an unconsulted policy entry dropped a route prior; 937,308 of 937,772 "saved" cells were that artefact. Long run. K.
9. `test-phase2-endomap-roots`: an invalid fold was offered and the verifier refused it. Long run. K.
10. `test-signed-utility-and-guard-scope`: guards learnt from one use stayed active everywhere. K.
11. `test-price-ties-and-real-probes`, `test-supplied-arguments`: a ranking change raised X4 impostors from 2 to 12; a suppression lost 12 checked answers. K.
12. `test-quotient-is-the-call-interface`: a fit on chart representatives failed on other rows. K.
13. `test-cutoff-cannot-supply-a-counterexample`, `test-inverse-evidence-and-interruption`: out of fuel read as disagreement, or as soundness. Probe. K.
14. `test-pullback-keeps-the-source-element-type`, `test-parametric-selection`, `test-typed-wake-replay`: type crashes in a long run, the first ARC-AGI-1 pilot, a DreamCoder fold. E.
15. `test-reuse-after-voting-on-a-different-half`, `test-independent-price-columns`, `test-replay-of-an-empty-call-set`, `test-proposal-in-inherited-store`: cache identity and a name collision across restarts of the outer loop. E.

What this says. 33 of 56 are discrepancies the kernel could observe itself: two paths to one question disagree, an offer is refused, a guard is refuted, a cost is anomalous. Each was closed with a narrower key or a lapse condition and one example. No test exercises a general check of cached against recomputed verdicts, and no kernel switch of that kind exists (**source**, grep of switch names). The one self-check that existed at HEAD, the refused-offer counter, is still read only by tests; the addition, `*stop-on-search-defect*` (`work/v2/synth.lisp:1126`), raises an error for the operator. The kernel detects; the operator learns.
Against the hypothesis as the whole story: regressions are 56 of 191, half are for old code, and tests arrived at a steady five an hour over 41 hours alongside new mechanisms.

## (f) Timing (measured, median of three runs)
Wall 15 to 18 s; test bodies 11.0 s, of which new tests 4.4 s. HEAD's bodies took 17.5 s. Per file: observations 3.50, x7 2.65, phase4 1.08, phase3 0.71, synth 0.58, discovery 0.52, kernel 0.51, phase2 0.36, algebra 0.28, phase1 0.23, bindings 0.20, audit 0.17, record 0.10, the rest under 0.1.
Ten slowest: x7 three-pass curriculum 2.35 (old); `test-projected-price-columns` 1.71 (new); `test-staged-indirect-consumers` 1.49 (new); phase4 multistep wake store 0.54; kernel threads 0.48; phase4 stage4bc 0.28; phase3 two-boundary 0.24; phase3 stage2 0.21; phase1 record path 0.18; audit decode row 0.17. 168 new tests take 0.01 s or less. Cost is no reason to cut anything.

## (g) Judgment
- **Essential: about a fifth.** The 28 independent repair tests, plus about 10 that state a budget or verifier contract through new code (a cut is not a proof; no free rejection; exact accounting). The other four fifths pin new machinery and would leave with it; 85 of them carry nothing but M or M+N.
- **Real specifications among the machinery tests: 11.** Pruned = unpruned, cached = direct, every cap below the price gives a cut with an exact ledger. They cover separators (3), coordinates (2), the position table (2), abstraction (2), forest and witness (2). The other new modules, agenda and validation and demand included, have no test against an independent reference.
- **First to remove** if tests are not to induce incidental requirements: the 47 with N (above all the cache hit/miss counts in the agenda pricing tests), the 26 route-winner assertions, and two trivial pins (`test-rank-all-eligible-proposals`, `test-step-choice`).
- **Keep whatever else happens:** `test-independent-library-state`; `test-memo-across-search-bounds`; the warm-equals-cold group (`test-effective-prices-in-memo`, `test-memo-leaf-codes`, `test-permissions-on-warm-memo`, `test-memo-evidence-allowance`); `test-tentative-reserve-and-work-accounting`; `test-transitive-library-scope` and `test-named-function-scope`; `test-rewrite-scope-and-definedness` and `test-inverse-evidence-and-interruption`; the two codec tests; `test-search-contract-boundaries`; `test-hygienic-abstraction` and `test-private-requirement-bindings`; `test-cutoff-cannot-supply-a-counterexample` and `test-contraction-review-interruption`; `test-actual-enumeration-limits`; `test-pullback-keeps-the-source-element-type` and `test-parametric-selection`; `test-priority-without-advice`; `test-generator-reuse-preserves-draws`; and the changed expectation in `test-the-readers-of-the-record`.

Not checked by me: the kernel code itself beyond what the tests call, and the truth of the agent's narrative about where each defect was found.

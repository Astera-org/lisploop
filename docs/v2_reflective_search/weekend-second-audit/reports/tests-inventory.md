# Audit of the tests added between 12 and 14 December (uncommitted, on top of 2e896cd)

Auditor: tests. Written 14 December 2026. Everything here was produced from the frozen copies `/tmp/claude-1000/s/059147338321/scratchpad/work/v2` (working tree) and `/tmp/claude-1000/s/059147338321/scratchpad/head/v2` (HEAD). Nothing in the repository was changed.

Labels: **measured** = I ran it; **source** = read in the test or kernel text; **claimed** = taken from the agent's own narrative (the tool-call log extracted by the forensics auditor) and not checked by me.

## 1. Scope and method

- **measured** The suite on the frozen working copy: `314 tests, 140073 checks, 0 failures`, three runs. HEAD: 123 tests, 42,478 checks. No HEAD test is missing. 191 tests are new: 166 in seven new files, 25 added to five old files.
- **source** All 191 new test bodies were read. 130 were read in depth (fixture, every assertion, and the kernel functions they call); 61 were read once and classified from that reading (column `read` = S). The S group is mostly the agenda and campaign pricing tests in `discovery.lisp` and the later parts of `demand.lisp`, `required.lisp` and `bindings.lisp`. None was classified from its name alone.
- **measured** Instruments, all in this directory: per-test check counts and seconds on both kernels (`percheck_work.tsv`, `percheck_head.tsv`); HEAD's tests on the working kernel (`headtests_on_work.out`); the working tests on HEAD's kernel (`worktests_on_head.tsv`, `new_on_head.txt`); for each test the kernel files whose functions it names (`deps_static.tsv`, through `sb-introspect`) and whose functions it executes (`deps_dynamic.tsv`, by wrapping every kernel function); the new default-off switches each test binds (`flags_table.tsv`); the first time each test name appears in the agent's log (`test_dates.tsv`); a re-run of 13 seeded tests under other seeds (`seeds.out`, `seeds2.out`).
- Classes: **C** general contract; **R** regression for one defect; **M** pins one new mechanism on an example built for it; **N** pins a number that would move with any change to the search. A test can carry several letters; the first is the primary one. The classification, the invariant, and the K/E column are my judgment. The origin of a regression is my attribution from the agent's narrative (**claimed**).

## 2. (a) Counts

| file | new tests | carry C | carry R | carry M | carry N | primary C | primary R | primary M | read in depth | checks | seconds |
|---|---|---|---|---|---|---|---|---|---|---|---|
| codec | 2 | 2 | 2 | 0 | 0 | 0 | 2 | 0 | 2 | 13 | 0.00 |
| algebra | 3 | 3 | 3 | 0 | 0 | 0 | 3 | 0 | 3 | 57 | 0.00 |
| kernel | 10 | 8 | 9 | 1 | 1 | 1 | 9 | 0 | 10 | 1,672 | 0.03 |
| phase2 | 9 | 4 | 3 | 9 | 2 | 0 | 1 | 8 | 9 | 85,669 | 0.12 |
| x7 | 1 | 0 | 1 | 1 | 0 | 0 | 1 | 0 | 1 | 9 | 0.00 |
| discovery | 85 | 28 | 25 | 71 | 22 | 2 | 17 | 66 | 58 | 8,914 | 0.52 |
| observations | 22 | 8 | 5 | 19 | 6 | 1 | 5 | 16 | 14 | 396 | 3.50 |
| demand | 22 | 8 | 2 | 21 | 9 | 1 | 2 | 19 | 14 | 275 | 0.06 |
| bindings | 14 | 5 | 2 | 14 | 1 | 0 | 2 | 12 | 8 | 228 | 0.20 |
| required | 14 | 6 | 1 | 14 | 3 | 2 | 0 | 12 | 5 | 222 | 0.00 |
| productions | 4 | 1 | 1 | 4 | 3 | 0 | 1 | 3 | 3 | 54 | 0.00 |
| interface | 5 | 3 | 2 | 4 | 0 | 0 | 1 | 4 | 3 | 85 | 0.00 |
| **all** | 191 | 76 | 56 | 158 | 47 | 7 | 44 | 140 | 130 | 97,594 | 4.43 |

Letter combinations (order ignored): M 55, CM 41, MN 30, CR 24, RM 18, CMN 8, RMN 5, R 4, RN 3, CRN 1, C 1, CRM 1.

- 85 of 191 tests (44%) carry only M or M+N: they show that a new mechanism does what it was built to do on its own example, and nothing else.
- 106 carry C or R; of these 50 state the contract for a new mechanism (so they go if the mechanism goes).
- **measured** Checks are concentrated: 97,594 new checks, of which 85,605 (88%) are in two loop-generated tests (`test-exhaustive-support-pruning` 80,095; `test-persistent-conflict-cuts` 5,510). The median new test has 12 checks; 82 have ten or fewer.
- **measured** On HEAD's kernel, of the 191 new tests: 1 passes (`test-generator-reuse-preserves-draws`), 2 time out (`test-actual-enumeration-limits`, `test-bounded-type-construction`: the defects are real), 18 fail on values with every function present (true regressions of code that existed), 170 fail at least partly because a function or keyword does not exist at HEAD.

By invariant (all classes):

| invariant | tests | of which carry R |
|---|---|---|
| cache = cold | 30 | 15 |
| accounting | 26 | 6 |
| soundness / = reference | 20 | 4 |
| cut is no verdict | 12 | 5 |
| isolation | 7 | 1 |
| hygiene | 6 | 4 |
| scope | 6 | 4 |
| determinism | 4 | 1 |
| none (behaviour of one mechanism) | 80 | 16 |

## 3. One row per new test

Columns: class (first letter primary); read D = in depth, S = once; invariant; for R: origin and K/E (K = the failure is a discrepancy the kernel's own record could expose: two paths to one question disagree, an offer is refused, a guard is refuted, a cost is anomalous; E = plain engineering); new modules named by the test (static); new modules executed; new default-off switches bound; checks; seconds (median of 3); result on HEAD's kernel (pass, value = fails on values, undef = needs functions absent at HEAD, timeout); first seen in the agent's log (day hour, PST).

| # | where | test | class | read | what it pins, or the defect | invariant | origin | K/E | static | executed | switches | checks | s | HEAD | first seen |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | codec.lisp:62 | variable-and-literal-round-trip | RC | D | an input named TRUE or FALSE was parsed as the literal | hygiene | probe or reasoning | E | - | - | - | 10 | 0.00 | value | 12 13:49 |
| 2 | codec.lisp:74 | code-length-needs-available-name | RC | D | TERM-BITS priced an operator outside *names-in-scope*; price must equal encoded length | accounting | probe or reasoning | E | - | - | - | 3 | 0.00 | value | 13 00:31 |
| 3 | algebra.lisp:86 | rewrite-scope-and-definedness | RC | D | law proved on values rewrote a faulting argument (TRY recovery lost); sampled variables certified by requested grade; lapsed rule kept in a book | soundness / = reference | audit probe | K | - | - | - | 10 | 0.00 | undef | 12 10:06 |
| 4 | algebra.lisp:113 | equation-context-and-recertification | RC | D | equation certified across GF(3)/int; one name at two types; an old rewrite borrowed a new proof | soundness / = reference | probe or reasoning | K | function-space | function-space | - | 24 | 0.00 | undef | 13 07:22 |
| 5 | algebra.lisp:148 | inverse-evidence-and-interruption | RC | D | solver kept its certificate after its answer changed; a fuel-out guard counted as sound | cut is no verdict | probe or reasoning | K | agenda | agenda | - | 23 | 0.00 | undef | 13 07:28 |
| 6 | kernel.lisp:3 | transitive-library-scope | RC | D | redefined or replay-only helper still reachable through a compiled caller; proof did not lapse | scope | probe or reasoning | K | - | - | - | 9 | 0.00 | undef | 12 10:14 |
| 7 | kernel.lisp:27 | replay-is-a-complete-answer | R | D | replay-only operation reused as an argument when early comparison is off | scope | probe or reasoning | K | - | - | - | 6 | 0.00 | value | 13 06:58 |
| 8 | kernel.lisp:44 | permissions-on-warm-memo | RC | D | warm memo kept a permission after role or guard changed | cache = cold | probe or reasoning | K | - | - | - | 7 | 0.00 | undef | 13 06:58 |
| 9 | kernel.lisp:67 | tentative-reserve-and-work-accounting | RCN | D | 834,144 cells used against an 800,000 budget: interrupted confirmation step escaped the limit | accounting | long run / pilot / trace | E | - | - | - | 5 | 0.00 | undef | 12 10:14 |
| 10 | kernel.lisp:83 | independent-library-state | RC | D | FRESH-KERNEL shared mutable library entries with its parent | isolation | audit probe | E | - | - | - | 5 | 0.00 | value | 12 10:03 |
| 11 | kernel.lisp:132 | effective-prices-in-memo | RC | D | memo reused across pricing contexts (name counts, policy, flat or usage prices) | cache = cold | probe or reasoning | K | - | - | - | 16 | 0.03 | undef | 13 05:14 |
| 12 | kernel.lisp:157 | memo-leaf-codes | RC | D | memo conflated a variable and a literal of equal size and column | cache = cold | probe or reasoning | K | - | - | - | 4 | 0.00 | value | 13 08:27 |
| 13 | kernel.lisp:164 | memo-conditional-support | RM | D | memo conflated projected and ordinary confirmation rules | cache = cold | probe or reasoning | K | - | - | - | 10 | 0.00 | value | 13 08:28 |
| 14 | kernel.lisp:188 | memo-across-search-bounds | RC | D | an 'exhausted' memo entry survived a larger size limit or other prices | cache = cold | audit probe | K | - | - | - | 6 | 0.00 | value | 12 10:03 |
| 15 | kernel.lisp:276 | generator-reuse-preserves-draws | C | D | determinism pin for a refactor of MADE-UP-ROWS (passes on the HEAD kernel) | determinism |  |  | - | - | - | 1604 | 0.00 | pass | 12 20:53 |
| 16 | phase2.lisp:100 | phase2-endomap-roots | RM | D | recurrence rule missed chain starts; invalid fold was offered and refused by the verifier |  | long run / pilot / trace | K | - | separators | - | 7 | 0.03 | undef | 13 07:41 |
| 17 | phase2.lisp:233 | persistent-conflict-cuts | MC | D | conflict cuts against DEPENDENCY for all 256 targets x 8 key subsets | soundness / = reference |  |  | separators | separators | - | 5510 | 0.00 | undef | 12 10:19 |
| 18 | phase2.lisp:255 | guarded-projection | M | D | partition route wins on a built switch task |  |  |  | - | separators | - | 5 | 0.02 | value | 12 10:19 |
| 19 | phase2.lisp:280 | exhaustive-support-pruning | MC | D | support pruning against a pairwise specification for all Boolean functions on 3 bits | soundness / = reference |  |  | separators | separators | - | 80095 | 0.05 | undef | 12 18:54 |
| 20 | phase2.lisp:315 | support-domain | MR | D | candidate filter dropped partially defined columns before the branch checks |  | probe or reasoning | E | separators | separators | - | 8 | 0.00 | undef | 12 18:54 |
| 21 | phase2.lisp:332 | nested-chart-route | MC | D | two-level guarded projection on a built 4-way task; memo key carries the switches; budget | accounting |  |  | - | separators | - | 12 | 0.00 | undef | 12 18:54 |
| 22 | phase2.lisp:363 | chart-extension | MN | D | guarded-chart-route in isolation; CHART-DEPTH = 29 |  |  |  | separators | separators | - | 11 | 0.00 | undef | 12 19:17 |
| 23 | phase2.lisp:392 | position-map-domain | MR | D | a pad search that missed under a zero cap must not block a later one ('mirror case') | cut is no verdict | long run / pilot / trace | K | separators | separators | - | 13 | 0.00 | undef | 13 15:52 |
| 24 | phase2.lisp:425 | position-map-allowance | MCN | D | TRY-TABULATE-MAPS spends at most a third of its cap | accounting |  |  | - | separators | - | 8 | 0.02 | undef | 13 15:52 |
| 25 | x7.lisp:437 | signed-utility-and-guard-scope | RM | D | guards learnt from one observed use stayed active everywhere (curriculum fell from 6 to 2); utility must not trade one solved task for another |  | long run / pilot / trace | K | validation | validation | - | 9 | 0.00 | undef | 12 10:25 |
| 26 | discovery.lisp:3 | search-contract-boundaries | CR | D | an invalid intermediate offer was not surfaced outside the X5 scorer; a wrong answer is :unverified | soundness / = reference | long run / pilot / trace | K | - | - | *stop-on-search-defect* | 7 | 0.00 | value | 13 08:14 |
| 27 | discovery.lisp:19 | bounded-counterexamples | MC | D | CEGIS loop (SOLVE-WITH-COUNTEREXAMPLES): statuses, ledger = work, never :consistent when cut | accounting |  |  | validation | validation | - | 28 | 0.00 | undef | 12 10:48 |
| 28 | discovery.lisp:44 | refinement-cannot-except-a-counterexample | RM | D | with a size limit the CEGIS loop reported 'inconsistent data' (noisy fit excepted the counterexample) |  | long run / pilot / trace | E | validation | validation | - | 20 | 0.00 | undef | 13 13:46 |
| 29 | discovery.lisp:67 | hygienic-abstraction | RC | D | generated lambda parameter V0 captured an input named V0 | hygiene | probe or reasoning | E | - | - | - | 5 | 0.00 | undef | 12 10:48 |
| 30 | discovery.lisp:80 | measured-fold-and-choice-fibers | MR | D | fold fibre vetoed or invented accumulators for rows without an observed predecessor |  | probe or reasoning | E | - | - | - | 12 | 0.00 | undef | 12 10:48 |
| 31 | discovery.lisp:115 | equation-placement-permissions | RM | D | a tested equation reintroduced a replay-only or guarded call | scope | probe or reasoning | K | function-space | function-space | - | 14 | 0.00 | undef | 13 20:12 |
| 32 | discovery.lisp:154 | tested-function-scope | MC | D | function equations tested on closures; evidence lapses when operator or grammar changes; a stale law costs nothing | cache = cold |  |  | function-space | function-space separators | - | 10 | 0.00 | undef | 12 10:48 |
| 33 | discovery.lisp:178 | price-ties-and-real-probes | RM | D | ranking rivals by expanded code raised X4 wake impostors from 2 to 12; a probe that faults |  | long run / pilot / trace | K | - | - | - | 4 | 0.00 | undef | 12 10:53 |
| 34 | discovery.lisp:197 | wait-for-a-runnable-leaf-only | RN | D | scheduler waited behind an empty higher-order route (500,000 empty steps) | accounting | long run / pilot / trace | K | - | - | - | 4 | 0.00 | value | 12 11:18 |
| 35 | discovery.lisp:214 | confirmation-starts-at-offer | RN | D | a long enumeration step reset the confirmation clock (answer at 35.6M treated as found at 50M) | accounting | long run / pilot / trace | K | - | - | - | 2 | 0.00 | value | 12 11:18 |
| 36 | discovery.lisp:226 | independent-support-and-contractions | M | D | INDEPENDENT-SUPPORT-P; contraction rivals |  |  |  | separators | separators | - | 5 | 0.00 | undef | 12 11:18 |
| 37 | discovery.lisp:238 | discovery-agenda | M | S | agenda/workshop step, archive, guards, readable checkpoint round trip |  |  |  | agenda validation | abstraction agenda schemes validation | - | 29 | 0.00 | undef | 12 11:18 |
| 38 | discovery.lisp:305 | rank-all-eligible-proposals | M | D | RANKED-PROPOSALS sorts and truncates |  |  |  | - | - | - | 3 | 0.00 | undef | 12 11:28 |
| 39 | discovery.lisp:310 | cuts-across-multiple-binders | M | D | ABSTRACT-LAMBDA-SITES on one built term |  |  |  | - | - | - | 9 | 0.00 | undef | 12 11:28 |
| 40 | discovery.lisp:324 | order-conservation | MN | D | occurrence/order tables; order-transport route on a built keyed task; route number in record column 12 |  |  |  | transport validation | separators transport validation | *use-order-transport* | 14 | 0.02 | undef | 12 11:28 |
| 41 | discovery.lisp:357 | pullback-keeps-the-source-element-type | RC | D | NIL padding for an integer lookup reached < and crashed a long run; constants must be typed |  | long run / pilot / trace | E | - | - | - | 8 | 0.00 | undef | 12 11:44 |
| 42 | discovery.lisp:369 | example-refinement-reopens-collisions | MC | D | witness search: a subterm equal to an input on row 0 is recovered; cutoff exact; ablation of each name | accounting |  |  | agenda witness | agenda forest productions witness | - | 22 | 0.00 | undef | 12 11:59 |
| 43 | discovery.lisp:415 | independent-panel-roles-and-coverage | M | S | agenda panels (fit/model/guards/deployment) disjoint; retirement and retry bookkeeping |  |  |  | agenda | agenda validation | - | 93 | 0.00 | undef | 12 11:59 |
| 44 | discovery.lisp:450 | validate-orientations | M | D | orientation forms validate; scope of dual charts; reorient cache per kernel | isolation |  |  | agenda | agenda | - | 14 | 0.00 | undef | 12 11:59 |
| 45 | discovery.lisp:483 | persistent-counterexamples | M | S | agenda remembers counterexamples per task |  |  |  | agenda | agenda | - | 8 | 0.00 | undef | 12 12:16 |
| 46 | discovery.lisp:501 | transport-through-degrees | MC | D | degree-transport route on generated 'record low' task; 26 held-out rows; budget | accounting |  |  | - | separators transport | *use-degree-transport* | 7 | 0.06 | undef | 12 12:16 |
| 47 | discovery.lisp:528 | model-confirmation | MN | S | agenda model confirmation (strict Pareto adoption rule); trial counts |  |  |  | agenda validation | agenda validation | *confirm-model* | 16 | 0.00 | undef | 12 19:49 |
| 48 | discovery.lisp:564 | counterexample-to-dominance | M | S | validation panel stops early on one observed loss |  |  |  | agenda validation | agenda validation | - | 9 | 0.00 | undef | 12 12:21 |
| 49 | discovery.lisp:585 | provisional-scope-accounts-for-interrupted-search | MC | D | provisional scope share counts failed work; a zero share reproduces the baseline cost exactly | accounting |  |  | - | - | - | 8 | 0.00 | undef | 12 12:44 |
| 50 | discovery.lisp:611 | typed-wake-replay | RC | D | wake crashed on a DreamCoder fold (untyped pools); stale vocabulary after a definition changes | cache = cold | long run / pilot / trace | E | - | - | - | 21 | 0.06 | undef | 12 12:44 |
| 51 | discovery.lisp:655 | parametric-selection | RC | D | GATHER existed only at SEQ(INT); first ARC-AGI-1 pilot crashed |  | long run / pilot / trace | E | - | separators | - | 23 | 0.00 | value | 12 12:58 |
| 52 | discovery.lisp:683 | all-two-axis-boolean-fibres | MC | D | PULLBACK-JOIN against naive enumeration for all 256 pairs of 2x2 arrays | soundness / = reference |  |  | coordinates | coordinates | - | 515 | 0.00 | undef | 12 13:04 |
| 53 | discovery.lisp:708 | coordinate-search | MC | D | coordinate route (:product/:pullback) on a built transpose task; budget | accounting |  |  | coordinates | coordinates separators | *coordinate-mode* | 24 | 0.03 | undef | 12 13:04 |
| 54 | discovery.lisp:729 | private-requirement-bindings | RC | D | an input named WANTED overwrote the requirement's right-hand side and a wrong rule was accepted | hygiene | long run / pilot / trace | E | - | - | - | 16 | 0.00 | value | 12 13:15 |
| 55 | discovery.lisp:745 | map-inside-a-recurrence | R | D | nested map reused one variable name for a sequence and an integer accumulator | hygiene | long run / pilot / trace | E | - | separators | - | 5 | 0.11 | undef | 12 13:15 |
| 56 | discovery.lisp:771 | projected-axis-constraints | MC | D | product, prefix and source-wise support give one first tuple on all 256 relations; bitsets beyond 64 bits | soundness / = reference |  |  | coordinates | coordinates | - | 4132 | 0.10 | undef | 12 13:42 |
| 57 | discovery.lisp:823 | actual-enumeration-limits | RC | D | 18! permutations built before keeping four; inner cap reported as completion | cut is no verdict | probe or reasoning | E | function-space | function-space | - | 17 | 0.00 | timeout | 12 13:46 |
| 58 | discovery.lisp:849 | checked-call-nominations | M | S | agenda nominates only definitions seen in checked answers |  |  |  | agenda validation | agenda validation | *use-nomination-support* | 14 | 0.00 | undef | 12 14:01 |
| 59 | discovery.lisp:888 | packed-refinement | MC | D | packed witness forest; every budget below the price gives :cutoff with exact ledger and no program | cut is no verdict |  |  | forest witness | forest productions witness | *use-packed-witnesses* | 507 | 0.00 | undef | 12 14:14 |
| 60 | discovery.lisp:946 | splitting-aliased-leaves | M | D | forest splits leaves aliased on row 0 |  |  |  | forest witness | forest witness | - | 3 | 0.00 | undef | 12 14:14 |
| 61 | discovery.lisp:958 | select-witness-row | MN | D | *choose-witness-row*; counts of starts and choices |  |  |  | forest witness | forest witness | *choose-witness-row* | 11 | 0.00 | undef | 12 14:25 |
| 62 | discovery.lisp:976 | paused-refinement | MC | D | paused packing gives the control's program, classes and work at every cap | determinism |  |  | forest witness | forest productions separators witness | *pace-witnesses*,*use-packed-witnesses* | 131 | 0.00 | undef | 12 14:32 |
| 63 | discovery.lisp:1023 | staged-discovery | M | S | agenda curriculum stages |  |  |  | agenda | agenda | - | 13 | 0.00 | undef | 12 14:59 |
| 64 | discovery.lisp:1058 | contrastive-word-counts | MN | D | SYMBOL-STATISTICS vector pinned; analytic null = mean over permutations |  |  |  | context | context | - | 5 | 0.00 | undef | 12 15:11 |
| 65 | discovery.lisp:1076 | contextual-scope | MC | D | input-language model; deferral; screened work = screen + ordinary | accounting |  |  | context | context | - | 30 | 0.00 | undef | 12 15:11 |
| 66 | discovery.lisp:1119 | retained-campaign-prices | MN | S | campaign price cache; trial counts |  |  |  | agenda validation | agenda validation | - | 6 | 0.00 | undef | 12 15:49 |
| 67 | discovery.lisp:1136 | reuse-after-voting-on-a-different-half | MRN | S | module price receipt reused across panels and restart; counts 4, 36, 12 | cache = cold | long run / pilot / trace | E | agenda validation | agenda validation | *fixed-module-panel* | 17 | 0.00 | undef | 13 06:22 |
| 68 | discovery.lisp:1176 | acquisition-grammar | M | S | agenda acquisition policies; readable state round trip |  |  |  | agenda | agenda | - | 14 | 0.00 | undef | 12 15:53 |
| 69 | discovery.lisp:1209 | billed-acquisition | M | S | failed checks earn no credit; ledger = exposure row | accounting |  |  | agenda | agenda validation | - | 12 | 0.00 | undef | 12 15:53 |
| 70 | discovery.lisp:1228 | retry-evidence | MN | S | retry features vector and scores pinned |  |  |  | retries | retries | - | 33 | 0.00 | undef | 13 07:58 |
| 71 | discovery.lisp:1257 | retry-meter | M | S | ranking retries changes no result; forecast billed separately | accounting |  |  | agenda retries | agenda retries validation | *rank-retries* | 11 | 0.00 | undef | 13 07:58 |
| 72 | discovery.lisp:1276 | validation-call-groups | M | S | campaign groups from validation calls |  |  |  | agenda validation | agenda forest productions separators validation witness | *composition-only*,*nominate-solutions*,*use-packed-witnesses* | 11 | 0.04 | undef | 12 16:09 |
| 73 | discovery.lisp:1315 | placement-closure-and-repricing | MN | S | campaign views close over dependencies; trial count |  |  |  | agenda validation | agenda validation witness | - | 12 | 0.00 | undef | 12 16:18 |
| 74 | discovery.lisp:1355 | functional-input-witnesses | MR | D | packed search rejected function-valued inputs |  | probe or reasoning | E | forest validation witness | forest productions separators validation witness | *choose-witness-row*,*use-packed-witnesses* | 11 | 0.00 | undef | 12 16:33 |
| 75 | discovery.lisp:1385 | independent-witness-allowance | MCN | D | witness-only scope cannot fall through; quarter allowance; every cap respected | accounting |  |  | validation witness | forest productions validation witness | *use-packed-witnesses* | 142 | 0.00 | undef | 12 17:02 |
| 76 | discovery.lisp:1409 | priority-without-advice | RC | D | an unrelated policy entry dropped a route prior and cut a one-shot bank by a quarter (937,308 of 937,772 'saved' cells) | determinism | long run / pilot / trace | K | - | forest productions witness | *pace-witnesses*,*use-packed-witnesses* | 13 | 0.00 | undef | 13 05:46 |
| 77 | discovery.lisp:1443 | plain-tail-switches-between-steps | MN | D | BOUNDED-ROOT-PASS switches to plain order between steps; call sequence pinned |  | long run / pilot / trace | K | - | - | - | 3 | 0.00 | undef | 13 05:46 |
| 78 | discovery.lisp:1462 | split-root-accounting | CM | D | staged witnesses: outcome work = ledger = record root work = validation charge; caps | accounting |  |  | validation | forest productions validation witness | *stage-witnesses*,*use-packed-witnesses* | 88 | 0.00 | undef | 12 17:11 |
| 79 | discovery.lisp:1505 | independent-price-columns | MRN | S | validation price cache confused panel identity after restart; hit/miss counts pinned | cache = cold | long run / pilot / trace | E | agenda validation | agenda forest productions validation witness | *stage-witnesses*,*use-packed-witnesses* | 23 | 0.00 | undef | 12 17:11 |
| 80 | discovery.lisp:1565 | replay-of-an-empty-call-set | MRN | D | stored verdict with no calls inherited by a shorter allowance | cache = cold | long run / pilot / trace | E | validation | validation | - | 7 | 0.00 | undef | 13 16:20 |
| 81 | discovery.lisp:1584 | rotated-view-columns | M | S | campaign columns per view order; no aliasing after restore |  |  |  | agenda | agenda | - | 5 | 0.00 | undef | 13 06:29 |
| 82 | discovery.lisp:1607 | independent-guard-price-columns | MN | S | guard price columns through the checkpoint form; cached = uncached | cache = cold |  |  | agenda validation | agenda forest observations productions validation witness | *stage-witnesses*,*use-linear-pullbacks*,*use-packed-witnesses* | 22 | 0.00 | undef | 13 06:02 |
| 83 | discovery.lisp:1649 | price-of-unchanged-model-prefix | MN | S | model-prefix price cache; hit/miss counts pinned | cache = cold |  |  | agenda validation | agenda forest productions validation witness | *confirm-model*,*fixed-module-panel*,*stage-witnesses*,*use-linear-pullbacks*,*use-packed-witnesses* | 17 | 0.00 | undef | 13 07:18 |
| 84 | discovery.lisp:1694 | typed-reflection-features | RMN | D | word evaluator outside int/seq-int; guard features stale across a consolidation; bits 13 and 14 | cache = cold | probe or reasoning | K | - | - | - | 19 | 0.00 | undef | 12 17:51 |
| 85 | discovery.lisp:1754 | batched-rival-refutations | MC | D | CEGIS batch mode: fewer rounds; never :consistent when cut | cut is no verdict |  |  | validation | separators validation | - | 26 | 0.00 | undef | 12 21:04 |
| 86 | discovery.lisp:1787 | explicit-domain-during-review | M | D | task :domain restricts review probes; errors on invalid domain |  |  |  | validation | separators validation | - | 27 | 0.00 | undef | 12 21:34 |
| 87 | discovery.lisp:1833 | input-contract-in-abstraction | MR | D | stored instance lost its domain and rectangles before pricing |  | probe or reasoning | E | abstraction validation | abstraction coordinates separators validation | - | 24 | 0.00 | undef | 13 05:40 |
| 88 | discovery.lisp:1871 | invalid-domain-in-validation | M | D | rows outside the declared precondition are rejected everywhere |  |  |  | validation | validation | - | 5 | 0.00 | undef | 13 05:40 |
| 89 | discovery.lisp:1890 | review-reuses-only-one-candidates-values | MN | D | review reader cache; exact verify charges |  |  |  | - | - | - | 18 | 0.00 | undef | 12 21:54 |
| 90 | discovery.lisp:1915 | uniform-library-types | M | S | uniform proofs (:move/:fixed/:read); retyping; proof lapses on redefinition | cache = cold |  |  | agenda uniform | agenda forest uniform | - | 22 | 0.01 | undef | 12 22:42 |
| 91 | discovery.lisp:1950 | position-table | MC | D | cached position action = direct evaluation over types, lengths, fuel caps and faults | soundness / = reference |  |  | uniform | forest uniform | - | 1340 | 0.01 | undef | 12 22:42 |
| 92 | discovery.lisp:1994 | position-table-in-forest | MC | D | forest with a position table = control; warm table cannot change a price | cache = cold |  |  | agenda forest uniform validation witness | agenda forest productions uniform validation witness | *stage-witnesses*,*use-packed-witnesses* | 15 | 0.00 | undef | 12 22:42 |
| 93 | discovery.lisp:2029 | evidence-crosses-a-function-boundary | RN | D | higher-order evidence ignored the number of input assignments; child candidate count lost | accounting | probe or reasoning | K | - | - | - | 10 | 0.00 | undef | 12 23:22 |
| 94 | discovery.lisp:2061 | abstraction-type-options | M | S | scheme options, grounding, specialization; interrupted install leaves the library empty | isolation |  |  | abstraction schemes | abstraction forest schemes | - | 23 | 0.00 | undef | 12 23:31 |
| 95 | discovery.lisp:2116 | scheme-constraints | M | S | INFER-SCHEME; scheme lapses when a dependency is redefined | cache = cold |  |  | schemes | forest schemes | - | 14 | 0.00 | undef | 12 23:31 |
| 96 | discovery.lisp:2155 | memo-keeps-count-without-rebilling | RC | D | memo replay dropped the candidate count | cache = cold | probe or reasoning | K | - | - | - | 7 | 0.00 | value | 12 23:35 |
| 97 | discovery.lisp:2174 | witness-at-the-quotient | M | D | witness route on projected problems; memo key carries the switches |  |  |  | agenda | agenda forest productions separators witness | *local-witness-size*,*pace-witnesses*,*stage-witnesses*,*use-packed-witnesses* | 17 | 0.00 | undef | 12 23:37 |
| 98 | discovery.lisp:2217 | supplied-arguments | MR | D | suppressing alternatives lost 12 checked answers; composed inputs for higher-order entries |  | long run / pilot / trace | K | agenda | agenda forest productions separators witness | *local-witness-size*,*stage-witnesses*,*use-packed-witnesses* | 24 | 0.00 | undef | 12 23:55 |
| 99 | discovery.lisp:2275 | install-transfer-scope | M | S | transfer scope built in a child kernel; interrupted install changes nothing | isolation |  |  | agenda schemes | agenda forest schemes uniform | - | 16 | 0.00 | undef | 13 00:03 |
| 100 | discovery.lisp:2328 | joint-definition-cost | MCN | D | dictionary pricing: five pinned cases, then claimed saving = encoded bits before - after | soundness / = reference |  |  | abstraction | abstraction validation | - | 186 | 0.00 | undef | 13 00:31 |
| 101 | discovery.lisp:2367 | transport-retains-the-direct-scope | M | S | retyped transfer keeps ground operations |  |  |  | agenda schemes | agenda forest schemes uniform | - | 8 | 0.00 | undef | 13 00:59 |
| 102 | discovery.lisp:2393 | transfer-views | M | S | transfer snapshot isolated from later redefinition in the parent | isolation |  |  | agenda transfer | agenda forest productions schemes separators transfer uniform witness | - | 13 | 0.00 | undef | 13 01:09 |
| 103 | discovery.lisp:2425 | policy-on-classes | MN | D | SCOPE-KEY = 12 and 9; rule learnt from six hand-written gains |  |  |  | transfer | transfer | - | 9 | 0.00 | undef | 13 01:09 |
| 104 | discovery.lisp:2444 | step-choice | M | D | CHEAPEST-STEP evaluation order |  |  |  | - | - | - | 7 | 0.00 | undef | 13 01:20 |
| 105 | discovery.lisp:2459 | intersecting-conflicts | MC | D | conflict cuts over 131 classes; every pair accounted for | soundness / = reference |  |  | separators | separators | - | 16 | 0.00 | undef | 13 01:35 |
| 106 | discovery.lisp:2487 | mask-and-conditional-readings | MN | D | four factor modes solve 'abs'; shape count 13 | accounting |  |  | coordinates | coordinates separators | *coordinate-mode* | 20 | 0.06 | undef | 13 01:35 |
| 107 | discovery.lisp:2506 | positive-product-domain | M | S | :rectangles contract on probe rows |  |  |  | validation | coordinates validation | - | 10 | 0.00 | undef | 13 01:35 |
| 108 | discovery.lisp:2525 | repeated-sections | M | S | repeated sections proposal; failed check vetoes |  |  |  | abstraction agenda sections | abstraction agenda sections validation | - | 15 | 0.01 | undef | 13 01:54 |
| 109 | discovery.lisp:2563 | proposal-in-inherited-store | R | D | new agenda reused a name already taken in an inherited kernel |  | suite | E | agenda | agenda | - | 5 | 0.00 | undef | 13 04:14 |
| 110 | discovery.lisp:2594 | conflict-packing | MC | D | PACK-LOTS against subset enumeration on 200 random instances | soundness / = reference |  |  | abstraction | abstraction | - | 753 | 0.01 | undef | 13 13:09 |
| 111 | observations.lisp:3 | cutoff-cannot-supply-a-counterexample | RC | D | a program out of fuel looked like a disagreement with a rival or the teacher | cut is no verdict | probe or reasoning | K | validation | validation | - | 9 | 0.14 | undef | 13 18:28 |
| 112 | observations.lisp:25 | replay-after-rival | MC | D | CEGIS :reuse reconsiders retained fits; caps | accounting |  |  | validation | separators validation | - | 28 | 0.00 | undef | 13 02:51 |
| 113 | observations.lisp:65 | reconsider-respects-definition-and-root | MC | D | a retained hypothesis is dropped when its definition changes | cache = cold |  |  | validation | validation | - | 8 | 0.00 | undef | 13 02:51 |
| 114 | observations.lisp:87 | coupled-coordinates | M | D | coupled coordinate mode on generated grids; status may be :solved or :underdetermined | accounting |  |  | coordinates | coordinates separators | *coordinate-mode* | 19 | 0.09 | undef | 13 02:56 |
| 115 | observations.lisp:130 | hidden-output-extents | M | D | rectangular axes with empty rows; coupled coordinates on subsampling |  |  |  | coordinates | coordinates separators | *coordinate-mode* | 12 | 0.01 | undef | 13 03:00 |
| 116 | observations.lisp:162 | domain-spend-precedes-search | CMN | D | domain check (160 cells) is charged before search inside one cap | accounting |  |  | - | coordinates separators | - | 19 | 0.00 | undef | 13 03:03 |
| 117 | observations.lisp:179 | integer-observations | M | S | integer linear conditions on calls |  |  |  | observations | observations | - | 14 | 0.00 | undef | 13 03:15 |
| 118 | observations.lisp:207 | affine-joins | MN | S | SEPARATED-PAIRS and PAIR-PREFIX outputs pinned |  |  |  | observations | observations | - | 3 | 0.00 | undef | 13 03:15 |
| 119 | observations.lisp:244 | learned-observation-route | MN | D | linear-pullback route on the built sum((b-a)*a) fixture; meter <= 750,000 | accounting |  |  | observations transfer | agenda forest observations productions schemes separators transfer uniform witness | *use-linear-pullbacks* | 24 | 0.03 | undef | 13 03:15 |
| 120 | observations.lisp:277 | restricted-observation-semantics | M | S | affine sites refuse 8 body shapes; checked body lapses on redefinition | cache = cold |  |  | agenda observations | agenda forest observations schemes uniform | - | 21 | 0.01 | undef | 13 03:15 |
| 121 | observations.lisp:315 | shared-call-coordinates | MN | S | inquiries shared between jobs; allowance 50 |  |  |  | observations | forest observations | - | 18 | 0.00 | undef | 13 04:07 |
| 122 | observations.lisp:353 | ordinary-call-pricing | M | S | call subproblem finds IF and FOLD bodies |  |  |  | observations | forest observations | *use-linear-pullbacks* | 65 | 0.00 | undef | 13 04:07 |
| 123 | observations.lisp:406 | projected-price-columns | RMC | D | admission cache returned a 555,655-cell answer for what is a 3M miss after one operation was swapped | cache = cold | long run / pilot / trace | E | agenda validation | agenda forest observations productions schemes separators uniform validation witness | *stage-witnesses*,*use-linear-pullbacks*,*use-packed-witnesses* | 16 | 1.71 | undef | 13 04:13 |
| 124 | observations.lisp:434 | staged-indirect-consumers | M | D | observation route with either scope; removing either operation gives :unsolved |  |  |  | observations | forest observations productions schemes separators uniform witness | *stage-witnesses*,*use-linear-pullbacks*,*use-packed-witnesses* | 20 | 1.49 | undef | 13 05:04 |
| 125 | observations.lisp:446 | memo-evidence-allowance | RC | D | memo lent a 12-bit baseline to a two-row problem | cache = cold | probe or reasoning | K | - | - | - | 11 | 0.00 | value | 13 12:29 |
| 126 | observations.lisp:480 | fold-prefix-scope | RM | D | record gave two fold searches one label, so route policy could credit the wrong one |  | probe or reasoning | K | - | demand forest obligations | *refine-requirements* | 9 | 0.01 | undef | 13 12:38 |
| 127 | observations.lisp:520 | probe-as-a-question | MC | D | CEGIS membership questions; ledger = work; task rows untouched | accounting |  |  | validation | demand separators validation | - | 44 | 0.00 | undef | 13 18:56 |
| 128 | observations.lisp:555 | checked-question | M | S | membership question validated against domain and room |  |  |  | validation | coordinates validation | - | 10 | 0.00 | undef | 13 18:56 |
| 129 | observations.lisp:582 | contraction-review-interruption | RC | D | review missed a timeout: an input that runs out of fuel is inconclusive | cut is no verdict | probe or reasoning | K | - | - | - | 4 | 0.01 | value | 13 19:32 |
| 130 | observations.lisp:596 | gate-covers | MN | S | gate covers on four hand-built guards |  |  |  | separators | separators | - | 16 | 0.00 | undef | 13 19:44 |
| 131 | observations.lisp:619 | section-decisions | MN | S | section decisions; bit vectors pinned |  |  |  | positions | positions separators | - | 13 | 0.00 | undef | 13 19:44 |
| 132 | observations.lisp:649 | defined-rival-review | M | D | *require-defined* modes with rectangles |  |  |  | - | - | - | 13 | 0.00 | undef | 13 19:44 |
| 133 | demand.lisp:6 | closed-without-a-read | MC | D | a requirement that never reads the hole is closed by one test (1 vs 6) | soundness / = reference |  |  | demand | demand forest obligations | - | 5 | 0.00 | undef | 13 09:26 |
| 134 | demand.lisp:20 | failure-as-an-observation | MN | D | demand search with a caught fault; grammar count 74 = 2 + 8 + 64 |  |  |  | demand forest | demand forest obligations | - | 12 | 0.00 | undef | 13 09:26 |
| 135 | demand.lisp:44 | interrupted-demand-is-not-a-proof | CM | D | cutoff, memory, unsupported and fuel are distinct from :miss; no program unless :fit | cut is no verdict |  |  | demand | demand forest obligations | - | 15 | 0.00 | undef | 13 09:27 |
| 136 | demand.lisp:80 | fold-beyond-probe-grid | MN | D | fold step found on 16 inputs mined by a script to defeat the old probe grid |  |  |  | demand | demand forest obligations separators | *refine-requirements*,*stop-on-search-defect* | 10 | 0.03 | undef | 13 09:27 |
| 137 | demand.lisp:97 | interrupted-demand-keeps-the-bank | MCN | D | interrupted demand route leaves the leaf route open; place = 2*2*20 | cut is no verdict |  |  | demand | demand forest obligations | *refine-requirements* | 18 | 0.00 | value | 13 09:28 |
| 138 | demand.lisp:125 | branches-in-a-requirement | M | D | demand through IF and TRY |  |  |  | demand | demand forest obligations | - | 16 | 0.00 | undef | 13 10:11 |
| 139 | demand.lisp:143 | skipping-does-not-erase-a-branch | MN | D | SPLIT-QUOTIENT keeps a skipped branch |  |  |  | demand forest | demand forest | - | 4 | 0.00 | undef | 13 10:11 |
| 140 | demand.lisp:159 | guarded-requirement-price | MN | D | guarded mode place = 2*2*(4+16*4*4) |  |  |  | - | demand forest obligations | *refine-requirements* | 3 | 0.00 | undef | 13 10:11 |
| 141 | demand.lisp:175 | bounded-type-construction | RM | D | OP-INSTANCES diverged on TUPLE (times out on the HEAD kernel) |  | probe or reasoning | E | demand | demand forest obligations | - | 9 | 0.00 | timeout | 13 10:47 |
| 142 | demand.lisp:196 | new-cheaper-type-derivation | R | D | type expansion did not restart for a cheaper derivation |  | probe or reasoning | E | - | - | - | 1 | 0.00 | undef | 13 10:47 |
| 143 | demand.lisp:212 | joint-demand-minimum-and-slot-identity | M | S | companion slots |  |  |  | demand | demand forest obligations | - | 8 | 0.00 | undef | 13 11:11 |
| 144 | demand.lisp:235 | input-origin-is-a-grammar | M | S | :select sources |  |  |  | demand | demand forest obligations | - | 5 | 0.00 | undef | 13 11:11 |
| 145 | demand.lisp:254 | successful-trace-retains-rivals | MN | S | rivals retained from a successful trace; meter counts |  |  |  | demand forest | demand forest obligations | - | 12 | 0.00 | undef | 13 11:11 |
| 146 | demand.lisp:285 | answers-rejected-only-at-the-root | MCN | S | an answer pruned at the root stays usable below it; counts pinned | soundness / = reference |  |  | demand forest | demand forest | - | 13 | 0.00 | undef | 13 18:22 |
| 147 | demand.lisp:313 | replay-at-a-changed-reply | MC | D | a failed row refutes only paths with the same replies; fuel and TRY leave it open | soundness / = reference |  |  | obligations | obligations | - | 10 | 0.00 | undef | 13 18:22 |
| 148 | demand.lisp:334 | alternatives-on-other-traces | M | S | alternates kept, single and paired slots |  |  |  | demand forest | demand forest obligations | - | 21 | 0.00 | undef | 13 18:22 |
| 149 | demand.lisp:366 | joint-start-with-no-unit-alternative | M | S | three requirement modes on a fold with no integer seed |  |  |  | - | demand forest obligations | *refine-requirements* | 13 | 0.00 | undef | 13 11:12 |
| 150 | demand.lisp:396 | origin-through-a-fold | MN | S | :select mode on running maximum; meter counts |  |  |  | demand | demand forest obligations | *refine-requirements* | 7 | 0.00 | undef | 13 11:12 |
| 151 | demand.lisp:417 | memo-distinguishes-input-from-position | M | S | memo key roles | cache = cold |  |  | - | - | *refine-requirements* | 3 | 0.00 | undef | 13 11:12 |
| 152 | demand.lisp:428 | counterexample-reopens-prior-failures | MC | D | refutation retention modes agree; caps | accounting |  |  | validation | demand forest obligations separators validation | *refine-requirements* | 69 | 0.03 | undef | 13 15:02 |
| 153 | demand.lisp:468 | reopen-only-the-matching-language | MCN | D | failures carried to a larger grammar leave the new fit alive | soundness / = reference |  |  | demand forest validation | demand forest obligations validation | - | 16 | 0.00 | undef | 13 15:02 |
| 154 | demand.lisp:499 | refutation-needs-the-whole-grammar | MC | D | SAME-PRODUCTIONS-P on cyclic grammars | soundness / = reference |  |  | demand forest | demand forest | - | 5 | 0.00 | undef | 14 00:30 |
| 155 | bindings.lisp:3 | quotient-is-the-call-interface | RM | D | higher-order route used a raw input after a chart grouped rows; fit on representatives failed elsewhere | soundness / = reference | long run / pilot / trace | K | agenda | agenda | - | 11 | 0.00 | undef | 13 14:11 |
| 156 | bindings.lisp:64 | learning-and-calling-an-open-operation | M | D | nine solves from one template, callback learnt from the record, tenth task cheaper | isolation |  |  | abstraction bindings demand | abstraction agenda bindings demand forest obligations observations schemes separators uniform validation | *open-calls*,*refine-requirements* | 34 | 0.06 | undef | 13 13:58 |
| 157 | bindings.lisp:99 | open-operation-support | M | S | LEARN-CALLBACKS rejects duplicates and failed checks |  |  |  | abstraction bindings | abstraction bindings forest validation | - | 4 | 0.00 | undef | 13 13:58 |
| 158 | bindings.lisp:109 | new-callback-is-a-proposal | M | S | lifted callback enters the agenda as a proposal |  |  |  | abstraction agenda | abstraction agenda bindings demand forest observations schemes separators uniform validation | *infer-callbacks* | 6 | 0.09 | undef | 13 13:58 |
| 159 | bindings.lisp:160 | callback-atomicity-and-refinement | MC | D | callback route pays exactly its cap and finds nothing below its price | accounting |  |  | demand validation | demand forest obligations observations schemes separators uniform validation | *open-calls*,*refine-requirements* | 48 | 0.01 | undef | 13 13:59 |
| 160 | bindings.lisp:188 | joint-policy-and-memo | RM | D | memo reused across step-observation policies | cache = cold | probe or reasoning | K | - | demand forest obligations observations schemes separators uniform validation | *open-calls*,*refine-requirements* | 21 | 0.01 | undef | 13 17:19 |
| 161 | bindings.lisp:206 | callback-dependency-closure | MC | D | callback proof lapses with any dependency | cache = cold |  |  | agenda demand observations | agenda demand forest observations schemes uniform | - | 7 | 0.00 | undef | 13 13:59 |
| 162 | bindings.lisp:229 | mixed-function-columns | MN | S | closure panels; counts pinned |  |  |  | agenda function-space | agenda function-space | - | 7 | 0.00 | undef | 13 13:59 |
| 163 | bindings.lisp:252 | disagreement-hidden-by-a-call | M | D | two equal-size callbacks that differ off the rows give :underdetermined |  |  |  | demand | demand forest obligations observations schemes separators uniform validation | *open-calls* | 4 | 0.00 | undef | 13 13:59 |
| 164 | bindings.lisp:271 | placeability-precedes-higher-order-search | M | S | call placements need distinct inputs |  |  |  | demand | demand obligations | *open-calls* | 9 | 0.00 | undef | 13 15:32 |
| 165 | bindings.lisp:316 | invariants-of-a-missing-function | MC | D | placement refuted from invariants of an unknown function; lapses if the body changes | soundness / = reference |  |  | demand obligations | demand obligations observations schemes uniform | - | 40 | 0.01 | undef | 13 15:32 |
| 166 | bindings.lisp:350 | replies-on-a-changed-branch | MC | D | obligation refuted only on unchanged replies | soundness / = reference |  |  | demand obligations | demand forest obligations observations schemes uniform | - | 11 | 0.00 | undef | 13 16:58 |
| 167 | bindings.lisp:374 | required-output-with-recovery | M | S | step tests under TRY |  |  |  | abstraction demand obligations | demand forest obligations observations schemes uniform | - | 13 | 0.00 | undef | 13 16:58 |
| 168 | bindings.lisp:417 | unseen-placements-need-real-uses | MC | S | agenda probes; snapshot restart reproduces votes | determinism |  |  | abstraction agenda validation | abstraction agenda demand forest obligations observations productions schemes separators uniform validation witness | *open-calls*,*placement-order*,*probe-unseen-placements*,*refine-requirements* | 13 | 0.02 | undef | 13 15:50 |
| 169 | required.lisp:14 | required-call-values | MC | D | necessary answers from SCAN; FOLD and TRY reveal nothing | soundness / = reference |  |  | demand forest required | demand forest obligations required | - | 6 | 0.00 | undef | 13 21:08 |
| 170 | required.lisp:35 | required-membership | M | S | necessary answers from WHERE and GATHER |  |  |  | demand forest required | demand forest obligations required | - | 6 | 0.00 | undef | 13 21:08 |
| 171 | required.lisp:55 | no-free-rejection-on-an-impossible-subsequence | CM | D | a cut one cell before the conflict has no logical consequence | cut is no verdict |  |  | required | required | - | 4 | 0.00 | undef | 13 21:38 |
| 172 | required.lisp:70 | required-observations-include-captures | M | S | captured variables in necessary answers |  |  |  | demand forest required | demand forest obligations required | - | 5 | 0.00 | undef | 13 21:08 |
| 173 | required.lisp:94 | interrupting-required-answers | MCN | S | limits on required answers; one eighth of the allowance | cut is no verdict |  |  | demand forest required | demand forest obligations required | *required-answers* | 32 | 0.00 | undef | 13 21:09 |
| 174 | required.lisp:123 | required-answer-prefix-and-reopened-grammar | MR | S | a rejection by inferred answers was forgotten on the next round |  | suite | K | demand forest required validation | demand forest obligations required validation | *required-answers* | 84 | 0.00 | undef | 13 21:09 |
| 175 | required.lisp:155 | calling-a-repeated-free-function | MC | D | canonical binder must not capture the task parameter | hygiene |  |  | demand obligations | demand forest obligations | *open-calls* | 7 | 0.00 | undef | 13 21:09 |
| 176 | required.lisp:182 | preparing-an-open-equation | MN | S | call contexts from tested equations; work = old + 1 | cache = cold |  |  | demand function-space | demand forest function-space | *open-calls* | 13 | 0.00 | undef | 13 21:13 |
| 177 | required.lisp:215 | necessary-answer-needs-the-actual-implementation | MC | D | inferred answers refused when the entry changed | cache = cold |  |  | demand forest required | demand forest obligations observations required schemes uniform | - | 5 | 0.00 | undef | 13 21:13 |
| 178 | required.lisp:234 | nominating-a-learned-call-context | M | S | agenda nominates an equation side; interrupted nomination leaves nothing | isolation |  |  | agenda function-space | abstraction agenda forest function-space | - | 17 | 0.00 | undef | 13 21:19 |
| 179 | required.lisp:272 | fuel-reports-no-necessary-observation | CM | D | lack of fuel and an impossible value are distinct | cut is no verdict |  |  | required | required | - | 4 | 0.00 | undef | 13 21:29 |
| 180 | required.lisp:285 | following-a-required-answer | MN | S | dependent answers; meter counts |  |  |  | demand forest required | demand forest obligations required | *required-answers* | 17 | 0.00 | undef | 13 22:01 |
| 181 | required.lisp:318 | a-conditional-question-may-repeat | M | S | conditional requests |  |  |  | demand forest required | demand forest obligations required | - | 7 | 0.00 | undef | 13 22:01 |
| 182 | required.lisp:339 | conditional-answers-across-a-new-row | M | S | F(F(x)) = x+2 across refutation modes |  |  |  | demand forest required validation | demand forest obligations required validation | *required-answers* | 15 | 0.00 | undef | 13 22:01 |
| 183 | productions.lisp:7 | production-choices-respect-lexical-binding | MN | D | learned grammar count 12; variables stay in the interface | hygiene |  |  | demand forest productions | demand forest productions | - | 8 | 0.00 | undef | 13 23:54 |
| 184 | productions.lisp:26 | production-permission-inside-lambda | MC | D | a learned grammar cannot authorize a removed or redefined name | scope |  |  | forest productions | demand forest productions witness | - | 9 | 0.00 | undef | 13 23:54 |
| 185 | productions.lisp:58 | production-guard-reserve | RMN | D | guarded attempt and retry split of the allowance; limit/32 | accounting | long run / pilot / trace | K | agenda productions | agenda demand forest productions separators witness | *pace-witnesses*,*stage-witnesses*,*use-packed-witnesses* | 17 | 0.00 | undef | 13 23:54 |
| 186 | productions.lisp:102 | pricing-and-restoring-a-grammar | MN | S | agenda prices a grammar; restart needs a new paid comparison | cache = cold |  |  | agenda productions validation | agenda demand forest productions validation witness | *confirm-model*,*fixed-module-panel*,*learn-productions*,*stage-witnesses*,*use-packed-witnesses* | 20 | 0.00 | undef | 14 00:10 |
| 187 | interface.lisp:6 | private-implementation | MC | D | private definitions hidden from scope, grammar, vocabulary | scope |  |  | agenda | agenda | - | 29 | 0.00 | undef | 14 01:00 |
| 188 | interface.lisp:64 | synthesis-with-private-definitions | MC | D | memo cannot return a program whose helper became private | cache = cold |  |  | - | - | - | 9 | 0.00 | undef | 14 01:00 |
| 189 | interface.lisp:91 | private-cached-productions | M | S | cached grammar and tested templates follow the interface | cache = cold |  |  | forest function-space productions | demand forest function-space productions witness | - | 8 | 0.00 | undef | 14 01:13 |
| 190 | interface.lisp:124 | private-pricing-and-banks | MR | S | price receipt reused across an interface change | cache = cold | probe or reasoning | K | validation | forest productions validation witness | *stage-witnesses* | 7 | 0.00 | undef | 14 01:20 |
| 191 | interface.lisp:155 | named-function-scope | RC | D | function constant usable after removal; program and its encoding disagreed after redefinition | scope | probe or reasoning | K | - | - | - | 32 | 0.00 | value | 14 01:22 |

## 4. (b) What goes with what

**measured** `static` = the test body or its helper functions name a symbol defined in the module, so the test must be removed or rewritten if the module leaves the kernel. `executed` = the test runs at least one function of the module (a broader set: the test might still pass with the module's switch off, or might not). Counts are of new tests; the last column counts pre-existing tests.

| module | static | static, and no other new module named | executed | pre-existing tests that execute it | primary class of the static set |
|---|---|---|---|---|---|
| abstraction | 10 | 2 | 11 | 10 | M 10 |
| agenda | 41 | 13 | 43 | 0 | M 36 R 5 |
| bindings | 2 | 0 | 3 | 0 | M 2 |
| context | 2 | 2 | 2 | 0 | M 2 |
| coordinates | 6 | 6 | 10 | 0 | M 6 |
| demand | 36 | 11 | 48 | 0 | M 34 C 1 R 1 |
| forest | 25 | 0 | 77 | 0 | M 25 |
| function-space | 8 | 4 | 8 | 0 | M 5 R 3 |
| obligations | 5 | 1 | 37 | 0 | M 5 |
| observations | 8 | 5 | 20 | 0 | M 8 |
| positions | 1 | 1 | 1 | 0 | M 1 |
| productions | 5 | 0 | 25 | 0 | M 4 R 1 |
| required | 11 | 2 | 11 | 0 | M 9 C 2 |
| retries | 2 | 1 | 2 | 0 | M 2 |
| schemes | 4 | 1 | 21 | 0 | M 4 |
| sections | 1 | 0 | 1 | 0 | M 1 |
| separators | 8 | 8 | 46 | 54 | M 8 |
| transfer | 3 | 1 | 3 | 0 | M 3 |
| transport | 1 | 0 | 2 | 0 | M 1 |
| uniform | 3 | 1 | 21 | 0 | M 3 |
| validation | 39 | 16 | 49 | 7 | M 34 R 4 C 1 |
| witness | 8 | 0 | 27 | 0 | M 8 |

- Only `separators`, `abstraction` and `validation` are on the default path: 54 of the 123 pre-existing tests execute `separators`, 10 `abstraction`, 7 `validation`. The other 19 modules are executed by no pre-existing test.
- 113 new tests name one of the 19 opt-in modules; 127 execute one.
- 38 new tests execute no function of any new module and stay whatever is parked. 28 of them guard repairs to code that existed at HEAD (primary R or C); the other 10 pin new functions that were added inside pre-existing files (`reflect`, `task`, `synth`, `ops`). The list: variable-and-literal-round-trip (codec, RC), code-length-needs-available-name (codec, RC), rewrite-scope-and-definedness (algebra, RC), transitive-library-scope (kernel, RC), replay-is-a-complete-answer (kernel, R), permissions-on-warm-memo (kernel, RC), tentative-reserve-and-work-accounting (kernel, RCN), independent-library-state (kernel, RC), effective-prices-in-memo (kernel, RC), memo-leaf-codes (kernel, RC), memo-conditional-support (kernel, RM), memo-across-search-bounds (kernel, RC), generator-reuse-preserves-draws (kernel, C), search-contract-boundaries (discovery, CR), hygienic-abstraction (discovery, RC), measured-fold-and-choice-fibers (discovery, MR), price-ties-and-real-probes (discovery, RM), wait-for-a-runnable-leaf-only (discovery, RN), confirmation-starts-at-offer (discovery, RN), rank-all-eligible-proposals (discovery, M), cuts-across-multiple-binders (discovery, M), pullback-keeps-the-source-element-type (discovery, RC), provisional-scope-accounts-for-interrupted-search (discovery, MC), typed-wake-replay (discovery, RC), private-requirement-bindings (discovery, RC), plain-tail-switches-between-steps (discovery, MN), typed-reflection-features (discovery, RMN), review-reuses-only-one-candidates-values (discovery, MN), evidence-crosses-a-function-boundary (discovery, RN), memo-keeps-count-without-rebilling (discovery, RC), step-choice (discovery, M), memo-evidence-allowance (observations, RC), contraction-review-interruption (observations, RC), defined-rival-review (observations, M), new-cheaper-type-derivation (demand, R), memo-distinguishes-input-from-position (demand, M), synthesis-with-private-definitions (interface, MC), named-function-scope (interface, RC).
- 13 more name no new module but execute one (they call `solve-task` and the default path or a switch takes them there): phase2-endomap-roots [separators], guarded-projection [separators], nested-chart-route [separators], position-map-allowance [separators], transport-through-degrees [separators transport], parametric-selection [separators], map-inside-a-recurrence [separators], priority-without-advice [forest productions witness], domain-spend-precedes-search [coordinates separators], fold-prefix-scope [demand forest obligations], guarded-requirement-price [demand forest obligations], joint-start-with-no-unit-alternative [demand forest obligations], joint-policy-and-memo [demand forest obligations observations schemes separators uniform validation].

Tests to remove with each module (static set):

- **abstraction** (10): input-contract-in-abstraction*, abstraction-type-options*, joint-definition-cost, repeated-sections*, conflict-packing, learning-and-calling-an-open-operation*, open-operation-support*, new-callback-is-a-proposal*, required-output-with-recovery*, unseen-placements-need-real-uses*
- **agenda** (41): inverse-evidence-and-interruption, discovery-agenda*, example-refinement-reopens-collisions*, independent-panel-roles-and-coverage, validate-orientations, persistent-counterexamples, model-confirmation*, counterexample-to-dominance*, checked-call-nominations*, staged-discovery, retained-campaign-prices*, reuse-after-voting-on-a-different-half*, acquisition-grammar, billed-acquisition, retry-meter*, validation-call-groups*, placement-closure-and-repricing*, independent-price-columns*, rotated-view-columns, independent-guard-price-columns*, price-of-unchanged-model-prefix*, uniform-library-types*, position-table-in-forest*, witness-at-the-quotient, supplied-arguments, install-transfer-scope*, transport-retains-the-direct-scope*, transfer-views*, repeated-sections*, proposal-in-inherited-store, restricted-observation-semantics*, projected-price-columns*, quotient-is-the-call-interface, new-callback-is-a-proposal*, callback-dependency-closure*, mixed-function-columns*, unseen-placements-need-real-uses*, nominating-a-learned-call-context*, production-guard-reserve*, pricing-and-restoring-a-grammar*, private-implementation
- **bindings** (2): learning-and-calling-an-open-operation*, open-operation-support*
- **context** (2): contrastive-word-counts, contextual-scope
- **coordinates** (6): all-two-axis-boolean-fibres, coordinate-search, projected-axis-constraints, mask-and-conditional-readings, coupled-coordinates, hidden-output-extents
- **demand** (36): closed-without-a-read, failure-as-an-observation*, interrupted-demand-is-not-a-proof, fold-beyond-probe-grid, interrupted-demand-keeps-the-bank, branches-in-a-requirement, skipping-does-not-erase-a-branch*, bounded-type-construction, joint-demand-minimum-and-slot-identity, input-origin-is-a-grammar, successful-trace-retains-rivals*, answers-rejected-only-at-the-root*, alternatives-on-other-traces*, origin-through-a-fold, reopen-only-the-matching-language*, refutation-needs-the-whole-grammar*, learning-and-calling-an-open-operation*, callback-atomicity-and-refinement*, callback-dependency-closure*, disagreement-hidden-by-a-call, placeability-precedes-higher-order-search, invariants-of-a-missing-function*, replies-on-a-changed-branch*, required-output-with-recovery*, required-call-values*, required-membership*, required-observations-include-captures*, interrupting-required-answers*, required-answer-prefix-and-reopened-grammar*, calling-a-repeated-free-function*, preparing-an-open-equation*, necessary-answer-needs-the-actual-implementation*, following-a-required-answer*, a-conditional-question-may-repeat*, conditional-answers-across-a-new-row*, production-choices-respect-lexical-binding*
- **forest** (25): packed-refinement*, splitting-aliased-leaves*, select-witness-row*, paused-refinement*, functional-input-witnesses*, position-table-in-forest*, failure-as-an-observation*, skipping-does-not-erase-a-branch*, successful-trace-retains-rivals*, answers-rejected-only-at-the-root*, alternatives-on-other-traces*, reopen-only-the-matching-language*, refutation-needs-the-whole-grammar*, required-call-values*, required-membership*, required-observations-include-captures*, interrupting-required-answers*, required-answer-prefix-and-reopened-grammar*, necessary-answer-needs-the-actual-implementation*, following-a-required-answer*, a-conditional-question-may-repeat*, conditional-answers-across-a-new-row*, production-choices-respect-lexical-binding*, production-permission-inside-lambda*, private-cached-productions*
- **function-space** (8): equation-context-and-recertification, equation-placement-permissions, tested-function-scope, actual-enumeration-limits, mixed-function-columns*, preparing-an-open-equation*, nominating-a-learned-call-context*, private-cached-productions*
- **obligations** (5): replay-at-a-changed-reply, invariants-of-a-missing-function*, replies-on-a-changed-branch*, required-output-with-recovery*, calling-a-repeated-free-function*
- **observations** (8): integer-observations, affine-joins, learned-observation-route*, restricted-observation-semantics*, shared-call-coordinates, ordinary-call-pricing, staged-indirect-consumers, callback-dependency-closure*
- **positions** (1): section-decisions
- **productions** (5): production-choices-respect-lexical-binding*, production-permission-inside-lambda*, production-guard-reserve*, pricing-and-restoring-a-grammar*, private-cached-productions*
- **required** (11): required-call-values*, required-membership*, no-free-rejection-on-an-impossible-subsequence, required-observations-include-captures*, interrupting-required-answers*, required-answer-prefix-and-reopened-grammar*, necessary-answer-needs-the-actual-implementation*, fuel-reports-no-necessary-observation, following-a-required-answer*, a-conditional-question-may-repeat*, conditional-answers-across-a-new-row*
- **retries** (2): retry-evidence, retry-meter*
- **schemes** (4): abstraction-type-options*, scheme-constraints, install-transfer-scope*, transport-retains-the-direct-scope*
- **sections** (1): repeated-sections*
- **separators** (8): persistent-conflict-cuts, exhaustive-support-pruning, support-domain, chart-extension, position-map-domain, independent-support-and-contractions, intersecting-conflicts, gate-covers
- **transfer** (3): transfer-views*, policy-on-classes, learned-observation-route*
- **transport** (1): order-conservation*
- **uniform** (3): uniform-library-types*, position-table, position-table-in-forest*
- **validation** (39): signed-utility-and-guard-scope, bounded-counterexamples, refinement-cannot-except-a-counterexample, discovery-agenda*, order-conservation*, model-confirmation*, counterexample-to-dominance*, checked-call-nominations*, retained-campaign-prices*, reuse-after-voting-on-a-different-half*, validation-call-groups*, placement-closure-and-repricing*, functional-input-witnesses*, independent-witness-allowance*, split-root-accounting, independent-price-columns*, replay-of-an-empty-call-set, independent-guard-price-columns*, price-of-unchanged-model-prefix*, batched-rival-refutations, explicit-domain-during-review, input-contract-in-abstraction*, invalid-domain-in-validation, position-table-in-forest*, positive-product-domain, cutoff-cannot-supply-a-counterexample, replay-after-rival, reconsider-respects-definition-and-root, projected-price-columns*, probe-as-a-question, checked-question, counterexample-reopens-prior-failures, reopen-only-the-matching-language*, callback-atomicity-and-refinement*, unseen-placements-need-real-uses*, required-answer-prefix-and-reopened-grammar*, conditional-answers-across-a-new-row*, pricing-and-restoring-a-grammar*, private-pricing-and-banks
- **witness** (8): example-refinement-reopens-collisions*, packed-refinement*, splitting-aliased-leaves*, select-witness-row*, paused-refinement*, functional-input-witnesses*, independent-witness-allowance*, position-table-in-forest*

(* = the test names other new modules as well.)

Grouped:

| group | modules | static | static within the group only | executed | carry C |
|---|---|---|---|---|---|
| outer loop | agenda validation retries transfer context sections abstraction | 76 | 53 | 77 | 21 |
| demand and witness search | forest witness demand obligations required bindings productions | 52 | 36 | 84 | 23 |
| routes and charts | separators coordinates positions transport observations | 24 | 20 | 61 | 7 |
| typing and laws | schemes uniform function-space | 15 | 6 | 32 | 5 |

## 5. (c) Accommodating tests

What I looked for: fixtures that encode the answer, assertions that cannot fail, expected values copied from output.

**Fixtures built from the mechanism's own template (source).**
- `bindings.lisp:49-62` `callback-lessons`: ten tasks generated from one template, `scan 0 (lambda (s x) (if (< x 0) BODY s))`. `test-learning-and-calling-an-open-operation` solves nine, learns the callback from the record, and shows the tenth is cheaper. The curriculum is the answer. (claimed in the narrative: "Search fell from 247,923 to 7,390 cells in that constructed case".)
- `demand.lisp:70-78` `fold-gap-task`: 16 inputs "derived by docs/v2_reflective_search/demand-gap.lisp", mined so that the previous probe grid misses and the demand route hits (`test-fold-beyond-probe-grid`).
- `discovery.lisp:2433-2434` `test-policy-on-classes`: `(check-equal 12 a)`, `(check-equal 9 b)` for two scope keys, then a rule learnt from six hand-written gains.
- `observations.lisp` `install-observation-fixture` (used by `test-learned-observation-route`, `test-projected-price-columns`, `test-staged-indirect-consumers`): one target, sum((b-a)*a), with exactly the two operations the linear-pullback route needs installed beforehand.
- The four coordinate and transport route tests (`test-coordinate-search`, `test-coupled-coordinates`, `test-transport-through-degrees`, `test-order-conservation`) each build the one task shape their route decomposes and assert that this route wins.

**Assertions that are weak (source).**
- `discovery.lisp:757` `(check (or (null answer) (fits-rows-p answer tk (task-rows tk))))`: passes when nothing is found.
- `observations.lisp:121` and `:156` `(check (member (outcome-status run) '(:solved :underdetermined)))`.
- `(check (plusp (ledger-...)))`, "some work was done": 45 occurrences in the new files (33 in `discovery.lisp`). Almost always a secondary check beside a real equality.
- Bare `(check variable)`, "something came back": 12 occurrences.
- Tests whose whole content is trivial: `test-rank-all-eligible-proposals` (a sort and a truncation), `test-step-choice` (evaluation order of `cheapest-step`).

**Numbers copied from output (source).**
- 51 checks of the form `(check-equal <literal> (ledger-count ...))` in the new files (discovery 25, productions 9, demand 8, required 4, observations 3, bindings 2).
- `discovery.lisp:1526-1563` cache hit and miss counts 4, 2, 6, 5, 7, 0, 9, 1, 13, 11 in `test-independent-price-columns`; `discovery.lisp:1066` vector `(1 2 1 2 1 3 3 7 3 4)`; `discovery.lisp:1236` feature vector `#(:constant :cutoff :plain 4 0 0 0 10 7 0 0 0 0 0 0)`; `discovery.lisp:1252` a pinned order of five pairs; `discovery.lisp:2502` `13` shape cells; `phase2.lisp:389` `(check-equal 29 (chart-depth p))`.
- A few literals are derived in a comment and are not copies: 74 = 2 + 8 + 64 (`test-failure-as-an-observation`), 2*2*20 and 2*2*(4+16*4*4) in `demand.lisp`, and the table at `discovery.lisp:2332` is re-verified against actual encoded bits at `:2351-2365`.

**Assertions that the new route wins (source).** 26 checks compare `outcome-winner` with a route keyword (`:witness` 7, `:memo` 6, `:callback` 4, `:coordinate` 3, and one each for `:degree`, `:fold`, `:observation`, `:partition`, `:reconsider`). A correct answer found by another route would fail them.

**Seed sensitivity (measured, `seeds.out`, `seeds2.out`).** 13 tests with a seeded fixture were re-run under other seeds.
- 11 pass under every alternative seed tried (12 seeds each; 6 and 4 for the two slow ones): transport-through-degrees, coupled-coordinates, nested-chart-route, learned-observation-route, staged-indirect-consumers, projected-price-columns, joint-policy-and-memo, learning-and-calling-an-open-operation, disagreement-hidden-by-a-call, conflict-packing, generator-reuse-preserves-draws. These fixtures are not tuned to their seed.
- `test-callback-atomicity-and-refinement` passes under 2 of 12. The cause is benign: the test needs a sample without the input value 1, so that the first answer is underdetermined and the counterexample loop has work (checked: the passing seeds are exactly those whose sample has no 1; the callback route itself found a fit on 24 of 24 other samples). The condition is not written in the test.
- `test-mixed-function-columns` passes under 8 of 12; with the others `closure-panels` returns fewer than 8 and the test errors.

**How common.** 47 of 191 tests (25%) pin at least one number taken from output. About 10 tests have a fixture that is the mechanism's own template or was mined for it. Tests that cannot fail at all are rare (4 or 5). The dominant form of accommodation is different: 140 of 191 tests have M as the primary class, so the example was written after the mechanism and for it; such a test shows the mechanism exists, not that it generalizes. Against that, 50 tests carry M and C together, and 11 of those check the mechanism against an independent reference over a whole small space (section 9).

## 6. (d) Changes to pre-existing tests

**measured** `git diff HEAD --numstat -- v2/tests/`: three lines removed in pre-existing tests, none deleted outright. No test was removed. HEAD's 123 tests run on the working kernel: 122 pass, 1 fails.

| file | before | after | verdict |
|---|---|---|---|
| `record.lisp:314` `test-the-readers-of-the-record` | operator uses counted over every outcome that has a program | counted only over outcomes with status `:solved`; one check added that the number of `:solved` outcomes equals `(length (accepted-instances record))` | **changed expectation**. The HEAD version fails on the working kernel: `(length used)` expected 10, got 7. The kernel changed (an underdetermined fit no longer feeds learned prices) and the test followed. claimed, 12 Dec 10:48: "A record-reader test exposed a mismatch. It counted every fitting program as a success, including answers the kernel later marked underdetermined." |
| `phase3.lisp:287` | `(check (some (lambda (e) (= 2 (length (entry-params e)))) entries))` | some entry has parameter types `((:seq :int) :int)`, returns `(:seq :int)`, and computes filter-greater-than-k on all sequences for k = 0..4 | strengthened |
| `audit.lisp:275` `test-a-library-file-is-data-and-reads-back` | ran in the ambient kernel | binds `(*kernel* (fresh-kernel))` | isolation added; expectation unchanged |
| `run.lisp:9` | 14 files | 21 files | load list |

Unchanged test text over changed behaviour (measured): `test-stage5-closed-loop-three-pass-curriculum` (x7) has the same text and the same 41 checks and takes 13.0 s on HEAD's kernel, 2.4 s on the working kernel. The pre-existing tests assert outcomes, not work, so a change of that size passes silently.

## 7. (e) The regression list in full

56 tests carry R (44 as the primary class). Origin (claimed, my attribution): probe or reasoning 29, long run / benchmark pilot / run trace 22, the initial audit's probes 3, caught by the suite 2. Kind (my judgment): K 33, E 23. 28 of the 56 execute no new module (the defect was in code that existed at HEAD); 28 concern or pass through new code.

| origin | K | E |
|---|---|---|
| long run / pilot / trace | 11 | 11 |
| probe or reasoning | 19 | 10 |
| audit probe | 2 | 1 |
| suite | 1 | 1 |

| # | test | file | defect | where (kernel files named; new modules) | origin | first seen | K/E | invariant |
|---|---|---|---|---|---|---|---|---|
| 1 | variable-and-literal-round-trip | codec | an input named TRUE or FALSE was parsed as the literal | - | probe or reasoning | 12 13:49 | E | hygiene |
| 2 | code-length-needs-available-name | codec | TERM-BITS priced an operator outside *names-in-scope*; price must equal encoded length | codec | probe or reasoning | 13 00:31 | E | accounting |
| 3 | rewrite-scope-and-definedness | algebra | law proved on values rewrote a faulting argument (TRY recovery lost); sampled variables certified by requested grade; lapsed rule kept in a book | laws store evidence | audit probe | 12 10:06 | K | soundness / = reference |
| 4 | equation-context-and-recertification | algebra | equation certified across GF(3)/int; one name at two types; an old rewrite borrowed a new proof | laws evidence probe; new: function-space | probe or reasoning | 13 07:22 | K | soundness / = reference |
| 5 | inverse-evidence-and-interruption | algebra | solver kept its certificate after its answer changed; a fuel-out guard counted as sound | reorient evidence probe; new: agenda | probe or reasoning | 13 07:28 | K | cut is no verdict |
| 6 | transitive-library-scope | kernel | redefined or replay-only helper still reachable through a compiled caller; proof did not lapse | evidence library synth | probe or reasoning | 12 10:14 | K | scope |
| 7 | replay-is-a-complete-answer | kernel | replay-only operation reused as an argument when early comparison is off | synth task library | probe or reasoning | 13 06:58 | K | scope |
| 8 | permissions-on-warm-memo | kernel | warm memo kept a permission after role or guard changed | task synth library | probe or reasoning | 13 06:58 | K | cache = cold |
| 9 | tentative-reserve-and-work-accounting | kernel | 834,144 cells used against an 800,000 budget: interrupted confirmation step escaped the limit | task record synth | long run / pilot / trace | 12 10:14 | E | accounting |
| 10 | independent-library-state | kernel | FRESH-KERNEL shared mutable library entries with its parent | library | audit probe | 12 10:03 | E | isolation |
| 11 | effective-prices-in-memo | kernel | memo reused across pricing contexts (name counts, policy, flat or usage prices) | synth task library | probe or reasoning | 13 05:14 | K | cache = cold |
| 12 | memo-leaf-codes | kernel | memo conflated a variable and a literal of equal size and column | synth store | probe or reasoning | 13 08:27 | K | cache = cold |
| 13 | memo-conditional-support | kernel | memo conflated projected and ordinary confirmation rules | synth store | probe or reasoning | 13 08:28 | K | cache = cold |
| 14 | memo-across-search-bounds | kernel | an 'exhausted' memo entry survived a larger size limit or other prices | synth task | audit probe | 12 10:03 | K | cache = cold |
| 16 | phase2-endomap-roots | phase2 | recurrence rule missed chain starts; invalid fold was offered and refused by the verifier | synth task store; new: separators | long run / pilot / trace | 13 07:41 | K |  |
| 20 | support-domain | phase2 | candidate filter dropped partially defined columns before the branch checks | store synth; new: separators | probe or reasoning | 12 18:54 | E |  |
| 23 | position-map-domain | phase2 | a pad search that missed under a zero cap must not block a later one ('mirror case') | synth store; new: separators | long run / pilot / trace | 13 15:52 | K | cut is no verdict |
| 25 | signed-utility-and-guard-scope | x7 | guards learnt from one observed use stayed active everywhere (curriculum fell from 6 to 2); utility must not trade one solved task for another | synth task vocab; new: validation | long run / pilot / trace | 12 10:25 | K |  |
| 26 | search-contract-boundaries | discovery | an invalid intermediate offer was not surfaced outside the X5 scorer; a wrong answer is :unverified | task synth | long run / pilot / trace | 13 08:14 | K | soundness / = reference |
| 28 | refinement-cannot-except-a-counterexample | discovery | with a size limit the CEGIS loop reported 'inconsistent data' (noisy fit excepted the counterexample) | task synth store; new: validation | long run / pilot / trace | 13 13:46 | E |  |
| 29 | hygienic-abstraction | discovery | generated lambda parameter V0 captured an input named V0 | codec synth | probe or reasoning | 12 10:48 | E | hygiene |
| 30 | measured-fold-and-choice-fibers | discovery | fold fibre vetoed or invented accumulators for rows without an observed predecessor | synth task library | probe or reasoning | 12 10:48 | E |  |
| 31 | equation-placement-permissions | discovery | a tested equation reintroduced a replay-only or guarded call | synth task laws; new: function-space | probe or reasoning | 13 20:12 | K | scope |
| 33 | price-ties-and-real-probes | discovery | ranking rivals by expanded code raised X4 wake impostors from 2 to 12; a probe that faults | task synth library | long run / pilot / trace | 12 10:53 | K |  |
| 34 | wait-for-a-runnable-leaf-only | discovery | scheduler waited behind an empty higher-order route (500,000 empty steps) | synth task | long run / pilot / trace | 12 11:18 | K | accounting |
| 35 | confirmation-starts-at-offer | discovery | a long enumeration step reset the confirmation clock (answer at 35.6M treated as found at 50M) | synth task | long run / pilot / trace | 12 11:18 | K | accounting |
| 41 | pullback-keeps-the-source-element-type | discovery | NIL padding for an integer lookup reached < and crashed a long run; constants must be typed | synth | long run / pilot / trace | 12 11:44 | E |  |
| 50 | typed-wake-replay | discovery | wake crashed on a DreamCoder fold (untyped pools); stale vocabulary after a definition changes | task wake vocab | long run / pilot / trace | 12 12:44 | E | cache = cold |
| 51 | parametric-selection | discovery | GATHER existed only at SEQ(INT); first ARC-AGI-1 pilot crashed | task synth store; new: separators | long run / pilot / trace | 12 12:58 | E |  |
| 54 | private-requirement-bindings | discovery | an input named WANTED overwrote the requirement's right-hand side and a wrong rule was accepted | task synth store | long run / pilot / trace | 12 13:15 | E | hygiene |
| 55 | map-inside-a-recurrence | discovery | nested map reused one variable name for a sequence and an integer accumulator | synth task store; new: separators | long run / pilot / trace | 12 13:15 | E | hygiene |
| 57 | actual-enumeration-limits | discovery | 18! permutations built before keeping four; inner cap reported as completion | synth store; new: function-space | probe or reasoning | 12 13:46 | E | cut is no verdict |
| 67 | reuse-after-voting-on-a-different-half | discovery | module price receipt reused across panels and restart; counts 4, 36, 12 | task; new: agenda validation | long run / pilot / trace | 13 06:22 | E | cache = cold |
| 74 | functional-input-witnesses | discovery | packed search rejected function-valued inputs | synth task library; new: forest validation witness | probe or reasoning | 12 16:33 | E |  |
| 76 | priority-without-advice | discovery | an unrelated policy entry dropped a route prior and cut a one-shot bank by a quarter (937,308 of 937,772 'saved' cells) | synth task library; new: forest productions witness | long run / pilot / trace | 13 05:46 | K | determinism |
| 79 | independent-price-columns | discovery | validation price cache confused panel identity after restart; hit/miss counts pinned | synth store task; new: agenda validation | long run / pilot / trace | 12 17:11 | E | cache = cold |
| 80 | replay-of-an-empty-call-set | discovery | stored verdict with no calls inherited by a shorter allowance | store task; new: validation | long run / pilot / trace | 13 16:20 | E | cache = cold |
| 84 | typed-reflection-features | discovery | word evaluator outside int/seq-int; guard features stale across a consolidation; bits 13 and 14 | synth vocab record | probe or reasoning | 12 17:51 | K | cache = cold |
| 87 | input-contract-in-abstraction | discovery | stored instance lost its domain and rectangles before pricing | task record store; new: abstraction validation | probe or reasoning | 13 05:40 | E |  |
| 93 | evidence-crosses-a-function-boundary | discovery | higher-order evidence ignored the number of input assignments; child candidate count lost | synth task library | probe or reasoning | 12 23:22 | K | accounting |
| 96 | memo-keeps-count-without-rebilling | discovery | memo replay dropped the candidate count | synth task | probe or reasoning | 12 23:35 | K | cache = cold |
| 98 | supplied-arguments | discovery | suppressing alternatives lost 12 checked answers; composed inputs for higher-order entries | synth task evidence; new: agenda | long run / pilot / trace | 12 23:55 | K |  |
| 109 | proposal-in-inherited-store | discovery | new agenda reused a name already taken in an inherited kernel | library; new: agenda | suite | 13 04:14 | E |  |
| 111 | cutoff-cannot-supply-a-counterexample | observations | a program out of fuel looked like a disagreement with a rival or the teacher | task synth; new: validation | probe or reasoning | 13 18:28 | K | cut is no verdict |
| 123 | projected-price-columns | observations | admission cache returned a 555,655-cell answer for what is a 3M miss after one operation was swapped | synth store task; new: agenda validation | long run / pilot / trace | 13 04:13 | E | cache = cold |
| 125 | memo-evidence-allowance | observations | memo lent a 12-bit baseline to a two-row problem | synth task codec | probe or reasoning | 13 12:29 | K | cache = cold |
| 126 | fold-prefix-scope | observations | record gave two fold searches one label, so route policy could credit the wrong one | synth task record; new: demand forest obligations | probe or reasoning | 13 12:38 | K |  |
| 129 | contraction-review-interruption | observations | review missed a timeout: an input that runs out of fuel is inconclusive | task synth | probe or reasoning | 13 19:32 | K | cut is no verdict |
| 141 | bounded-type-construction | demand | OP-INSTANCES diverged on TUPLE (times out on the HEAD kernel) | synth; new: demand | probe or reasoning | 13 10:47 | E |  |
| 142 | new-cheaper-type-derivation | demand | type expansion did not restart for a cheaper derivation | - | probe or reasoning | 13 10:47 | E |  |
| 155 | quotient-is-the-call-interface | bindings | higher-order route used a raw input after a chart grouped rows; fit on representatives failed elsewhere | synth task store; new: agenda | long run / pilot / trace | 13 14:11 | K | soundness / = reference |
| 160 | joint-policy-and-memo | bindings | memo reused across step-observation policies | task synth library; new: demand forest obligations observations schemes separators uniform validation | probe or reasoning | 13 17:19 | K | cache = cold |
| 174 | required-answer-prefix-and-reopened-grammar | required | a rejection by inferred answers was forgotten on the next round | synth store; new: demand forest required validation | suite | 13 21:09 | K |  |
| 185 | production-guard-reserve | productions | guarded attempt and retry split of the allowance; limit/32 | synth task library; new: agenda productions | long run / pilot / trace | 13 23:54 | K | accounting |
| 190 | private-pricing-and-banks | interface | price receipt reused across an interface change | synth task library; new: validation | probe or reasoning | 14 01:20 | K | cache = cold |
| 191 | named-function-scope | interface | function constant usable after removal; program and its encoding disagreed after redefinition | synth store task | probe or reasoning | 14 01:22 | K | scope |

Reading of the list:

- The largest single family is **one question answered through two paths that disagree**: a warm memo, price cache, certificate or vocabulary against a cold computation (15 R tests under "cache = cold", and 30 tests in all assert some form of it). Each was repaired by adding a field to a key or a lapse condition, and each repair left one test with one example. No test exercises a general facility that compares a cached verdict with a recomputed one and records the difference, and the kernel has no switch with a name of that kind (source: `defvar` names in `work/v2/*.lisp` matched against audit, recheck, verify, cross-check, shadow, self-check, consistent: none).
- **A cut treated as a verdict** (5 R tests, 12 tests in all): fuel-out as disagreement, an inner cap as completion, "exhausted" under a smaller bound.
- **Cost anomalies** read from traces by the agent: 500,000 empty confirmation steps; an answer found at 35.6M cells and credited at 50M; 834,144 cells used against 800,000; 937,308 of 937,772 "saved" cells due to an unrelated policy entry. These are figures the ledger and the record already contain.
- **Refused offers**: `kernel-offers-refused` existed at HEAD (`head/v2/kernel.lisp:50`). In the working kernel it is still written only by `offer` (`work/v2/synth.lisp:1149`) and read only by tests; the addition is `*stop-on-search-defect*` (`work/v2/synth.lisp:1126`), which turns a refusal into a Lisp error for whoever is driving the run. The kernel detects; the operator learns.
- **Plain engineering** (23): crashes on untyped constants or a monomorphic `gather` in benchmark pilots, name capture (an input called `true`, `V0`, `WANTED`), 18! permutations, a shared mutable library, name collision and cache identity in the outer loop's checkpoints.
- 23 of the 56 are of the family named in the brief (stale cache, changed definition, cutoff, interrupted search, restart). By the narrative 8 of the 23 were found in a long run or its trace; the others were found by small probes, most of them after the first of the family had been seen.
- Against the hypothesis as a full account: 28 of 56 regressions are for code that existed at HEAD (several from the audit's own probes before any long run), and the regression tests are a minority, 56 of 191. The growth in tests is mostly M (158 carry it), written with new mechanisms at a steady rate of about five tests an hour over 41 hours, not a tail of fixes.

## 8. (f) Timing

**measured** Three runs of `tests/run.lisp` on the frozen working copy: wall 15.1, 17.3, 18.2 s; test bodies 9.8, 11.0, 11.7 s (the rest is loading and compiling). HEAD: test bodies 17.5 s, of which 13.0 s is one test. Median of three runs per file:

| file | tests | seconds | of which new tests |
|---|---|---|---|
| core | 16 | 0.01 | 0.00 |
| codec | 4 | 0.00 | 0.00 |
| algebra | 15 | 0.28 | 0.00 |
| synth | 25 | 0.58 | 0.00 |
| law | 5 | 0.04 | 0.00 |
| audit | 25 | 0.17 | 0.00 |
| record | 9 | 0.10 | 0.00 |
| kernel | 13 | 0.51 | 0.03 |
| phase1 | 3 | 0.23 | 0.00 |
| phase2 | 12 | 0.36 | 0.12 |
| phase3 | 6 | 0.71 | 0.00 |
| phase4 | 8 | 1.08 | 0.00 |
| x7 | 7 | 2.65 | 0.00 |
| discovery | 85 | 0.52 | 0.52 |
| observations | 22 | 3.50 | 3.50 |
| demand | 22 | 0.06 | 0.06 |
| bindings | 14 | 0.20 | 0.20 |
| required | 14 | 0.00 | 0.00 |
| productions | 4 | 0.00 | 0.00 |
| interface | 5 | 0.00 | 0.00 |
| **all** | 314 | 11.00 | 4.43 |

Ten slowest (median of three):

| seconds | file | test | new? |
|---|---|---|---|
| 2.35 | x7 | stage5-closed-loop-three-pass-curriculum | pre-existing |
| 1.71 | observations | projected-price-columns | new |
| 1.49 | observations | staged-indirect-consumers | new |
| 0.54 | phase4 | phase4-multistep-wake-store | pre-existing |
| 0.48 | kernel | searches-in-threads-with-a-kernel-each | pre-existing |
| 0.28 | phase4 | stage4bc-target-mask-pullback-and-replay-words | pre-existing |
| 0.24 | phase3 | phase3-two-boundary-skeleton-and-audit-guard | pre-existing |
| 0.21 | phase3 | stage2-au-and-compositional-hof-pullbacks | pre-existing |
| 0.18 | phase1 | phase1-record-path-sig-and-reason | pre-existing |
| 0.17 | audit | the-decode-row-writes-with-the-operators-of-the-search | pre-existing |

168 of the 191 new tests take 0.01 s or less; two take more than 0.2 s (both in `observations.lisp`, 3.2 s together). The suite is cheap; cost is no reason to cut any of it.

## 9. (g) Judgment

**Share that protects something essential.** By my classification about a fifth, and a quarter with the reference-checked tests below.
- 38 tests (20%) execute no new module. 28 of them guard repairs to code that existed at HEAD (26 with R as primary class, 2 with C); 22 of the 38 state a general contract. The other 10 pin new functions added inside old files.
- About 10 more state a contract that any kernel with a budget and a verifier must meet, though they reach it through new code: `test-cutoff-cannot-supply-a-counterexample`, `test-interrupted-demand-is-not-a-proof`, `test-no-free-rejection-on-an-impossible-subsequence`, `test-fuel-reports-no-necessary-observation`, `test-split-root-accounting`, `test-actual-enumeration-limits`, `test-priority-without-advice`, `test-equation-context-and-recertification`, `test-inverse-evidence-and-interruption`, `test-bounded-type-construction`.
- The remaining 153 minus those 10 pin the behaviour of new machinery and leave with it: 76 name the outer-loop modules (41 `agenda`, 39 `validation`), 52 the demand and witness search, 24 the routes and charts, 15 typing and laws (a test can name several). 78 of the 153 carry nothing but M or M+N.

**Within the machinery tests, the ones that are real specifications.** They compare a pruning or caching rule with an independent reference over a whole small space, so they would catch a wrong rule, and the property they state (pruned search = unpruned search; cached = direct; every cap below the price gives a cut with an exact ledger) is the principled one: `test-exhaustive-support-pruning`, `test-persistent-conflict-cuts` (phase2) and `test-intersecting-conflicts` for `separators`; `test-all-two-axis-boolean-fibres` and `test-projected-axis-constraints` for `coordinates`; `test-position-table` and `test-position-table-in-forest` for the position table in `uniform`; `test-conflict-packing` and `test-joint-definition-cost` for `abstraction`; `test-packed-refinement` and `test-paused-refinement` for `forest` and `witness`. If one of these modules stays, these are the tests that justify it. The other new modules (agenda, validation, demand, obligations, required, bindings, productions, observations, schemes, function-space, transfer, transport, retries, context, sections, positions) have no test against an independent reference: they are covered by contracts on budgets and cuts at best, and otherwise by examples written for them.

**Candidates for removal if the suite is to stop inducing incidental requirements.** The 47 tests that carry N, first of all the cache hit/miss and meter counts in the agenda pricing tests (`test-independent-price-columns`, `test-independent-guard-price-columns`, `test-price-of-unchanged-model-prefix`, `test-retained-campaign-prices`, `test-reuse-after-voting-on-a-different-half`, `test-retry-evidence`), the 26 route-winner assertions, and the trivial pins (`test-rank-all-eligible-proposals`, `test-step-choice`). They fix the order and the bookkeeping of the present search, and any change to the search will have to edit them.

**Keep whatever else happens** (all pass now; all but the last three fail on HEAD's kernel for a reason that is a real defect):
1. `test-independent-library-state` (kernel): kernels are isolated.
2. `test-memo-across-search-bounds` (kernel): a miss under one bound is not a miss under a larger one.
3. `test-effective-prices-in-memo`, `test-memo-leaf-codes`, `test-permissions-on-warm-memo` (kernel) and `test-memo-evidence-allowance` (observations): a warm memo answers as a cold search does.
4. `test-tentative-reserve-and-work-accounting` (kernel): no step escapes the budget.
5. `test-transitive-library-scope` (kernel) and `test-named-function-scope` (interface): a removed or redefined definition is unreachable, and proofs lapse.
6. `test-rewrite-scope-and-definedness` and `test-inverse-evidence-and-interruption` (algebra): a rewrite is sound on faulting arguments; a guard that ran out of fuel proves nothing.
7. `test-variable-and-literal-round-trip`, `test-code-length-needs-available-name` (codec): the code is a code.
8. `test-search-contract-boundaries` (discovery): an invalid offer is visible; a wrong answer is `:unverified`.
9. `test-hygienic-abstraction`, `test-private-requirement-bindings` (discovery): no capture of names.
10. `test-cutoff-cannot-supply-a-counterexample`, `test-contraction-review-interruption` (observations): running out of fuel is not evidence.
11. `test-actual-enumeration-limits` (discovery): a cap is not completion.
12. `test-pullback-keeps-the-source-element-type`, `test-parametric-selection` (discovery): constants are typed; selection is polymorphic.
13. `test-priority-without-advice` (discovery): an entry of a policy that is never consulted changes nothing (the ablation identity behind every claimed saving).
14. `test-generator-reuse-preserves-draws` (kernel): determinism of generated rows.
15. The changed expectation in `test-the-readers-of-the-record`: only finally accepted programs feed learned prices.

**On the question asked.** The tests do show the pattern the owner suspects, in a specific form. 33 of the 56 regressions are for failures that present as a discrepancy the kernel could itself observe, and the commonest by far is "cached answer differs from recomputed answer". Every one was closed by the agent with a narrower key or a lapse condition and a single example; the suite contains no test of a kernel facility that finds such discrepancies, because none was added. The one self-check the kernel already had (refused offers) was made louder for the operator, not connected to the record. But this is a quarter of the new tests. The bulk of the growth is a different thing: one example-test, or a few, for each of about twenty new mechanisms, written at a steady rate, three quarters of them default-off, with expectations taken from what the mechanism did.

## 10. Files in this directory

`run1.out`, `run2.out`, `run3.out` suite output; `percheck.lisp`, `percheck_work.tsv`, `percheck_head.tsv`; `showfail.lisp`, `headtests_on_work.out`; `cross.lisp`, `worktests_on_head.tsv`, `new_on_head.txt`; `deps.lisp`, `deps_fn.lisp`, `deps_static.tsv`, `deps_dynamic.tsv`, `deps_dynfn.tsv`, `mods.py`, `deps_table.tsv`; `flags.py`, `flags_table.tsv`, `specials_bound.txt`; `dating.py`, `test_dates.tsv`; `seeds.lisp`, `seeds.out`, `seeds2.lisp`, `seeds2.out`, `seeds3.lisp`; `classes.txt` (the hand classification, one line per test); `build.py`, `merged.json`, `median_secs.json`, `gen_report.py` (this report is generated from them).

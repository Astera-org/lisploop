# Audit: changes to the pre-existing files (all but `synth.lisp`, `task.lisp`)

**Scope.** `git diff HEAD` for the 23 assigned files: 161 hunks, +1,317/−661 = 1,978 changed lines, every hunk read. I ran X1, X2, X9 on both frozen copies, six probes of my own, and X7 (replay, lifted, eclist, lf250) on copies of both trees. Labels: **M** measured, **S** source, **C** claimed. Line numbers are working-tree. Everything I made is in `/tmp/claude-1000/s/059147338321/scratchpad/agents/small/` (`diffs/`, `hunks.txt`, `gates/`, `probes/`, `x7/`, `cccc-*.tsv`).

**`report.md` was not written**: the Write tool refuses report files from sub-agents and I did not work around it. The hunk notes are the appendix below.

**Size (M, cccc).** These 17 kernel files went 2,543 → 2,799 points (+256); `synth`+`task` 1,811 → 2,140 (+329). So about 3,640 of the 4,222 added points are the 21 new files. Largest here: ops +55, laws +33, probe +32, terms +29, vocab +28, reorient +21, reflect +9.

## (a) Classes

Changed lines; splits inside mixed hunks are my estimate. Classes: 1 = A/B/C, 2 = other repairs, 3 = new-module support, 4 = default behaviour, 5 = refactor, 6 = deletion.

| file | lines | 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|---|---|
| ops | 195 | 18 | 53 | 89 | 10 | 25 | |
| terms | 89 | | 85 | 4 | | | |
| eval | 14 | | 6 | 8 | | | |
| values | 22 | | 22 | | | | |
| codec | 75 | | 75 | | | | |
| store | 35 | | 15 | 20 | | | |
| kernel | 9 | 8 | | | | 1 | |
| library | 65 | | 31 | 4 | | 30 | |
| laws | 104 | 104 | | | | | |
| evidence | 44 | 21 | 23 | | | | |
| law | 33 | | 2 | | 31 | | |
| probe | 162 | | 59 | 39 | | 64 | |
| reorient | 164 | | 152 | 11 | | 1 | |
| record | 51 | | 30 | 16 | | 5 | |
| vocab | 90 | | 81 | | | 9 | |
| wake | 107 | | 105 | 2 | | | |
| reflect | 493 | | 44 | 81 | 231 | 24 | 113 |
| gates/common | 3 | | | | 3 | | |
| gates/x4 | 3 | | 3 | | | | |
| gates/x7 | 138 | | 2 | 51 | 46 | 39 | |
| make-tasks.py | 10 | | | 10 | | | |
| v2/Makefile | 70 | | | 58 | | 12 | |
| Makefile | 2 | | | 2 | | | |
| **total** | **1,978** | **151** | **788** | **395** | **321** | **210** | **113** |

## (b) Defects A, B, C

**A: fixed by abolishing negative entries (M).**
- Probe: in HEAD a size-1 failure makes the size-5 search return unsolved from the memo at 10 cells. The working tree stores nothing and solves `(+ x x)` in 25 cells, the same as cold.
- Nothing scopes a negative entry, because none exist: `store-problem-memo` stores only solutions (`synth.lisp:4524-4530`).
- Positive entries are keyed by a signature grown from 11 fields to about 75 hand-listed globals (`synth.lisp:4448-4490`), plus `kernel-generation` and a memo wipe on every `define-op` (`ops.lisp:182-183`).
- Verdict: correct; keep. This is not the audit's "record proven coverage" option; the saving from negative entries is given up unmeasured. The hand-kept key is fragile: each later memo "contract repair" was one more field.
- The X7 memo control still reduces work (M: −0.9% vs HEAD's −0.8%).

**B: fixed by copying (M).**
- `fork-entry` (`ops.lisp:87-101`) is applied by `fresh-kernel` (`kernel.lisp:82-99`). Opdefs and compiled closures stay shared.
- Parent and child entries are now distinct, and a child guard edit no longer reaches the parent.
- Cost at 200 entries: 8 → 16 µs and 18 → 67 KB per fork.
- Verdict: keep; 20 lines.

**C: closed by withholding, not by a better treatment (M).** Banks to size 5:

| bank | HEAD laws / rules | working tree laws / rules |
|---|---|---|
| integers, 48 rows, `+ - * try /` | 101 / 170 (one is `(try a a) -> a`) | 798 / 0 (73 closed-term rules if `:certified` is asked) |
| integers, `+ *` | 24 / 42 | 139 / 19 closed-term only |
| GF(3) exhaustive | 24 / 41 | 24 / 41 |

- **What was lost:** on any non-finite domain no law with a variable becomes a rule, true ones (commutativity) included, and the book keeps every collision.
- The only proof remains exhaustion, capped at a hand-set 65,536 assignments (`laws.lisp:217-223`). There is no "tested law proposes, exact check disposes" tier, which the audit asked for.
- **Law pruning was never on by default (S).** No kernel file calls `collect-laws` or `law-book-rules`; the callers are `gates/x1.lisp`, tests and docs. Default synthesis is untouched; the hazard is closed for a future consumer.
- **X1:** same verdict, slightly weaker pruning (table below). The whole difference is the fault-closure condition in `safe-law-instance-p` (`laws.lisp:162-167`); an overlay removing it reproduces HEAD exactly (M). In X1's `+`/`*` grammar nothing can fault, so the caution buys nothing there.
- **X2:** same verdict.
- In favour: HEAD's `:certified` grade was a stamp with no proof (M: 185 laws, no certificate); the working tree runs `certify-law`.

## (c) DSL and VM

No operator or primitive was added or changed (S: no `defop` line in the diff). The changes are:

- **Written forms:** `(:fn name type)` and `(:var true|false)` (`terms.lisp:242-270, 318-330`).
- **Function cells:** `fnval` carries its operator, and `value=` needs `eq` operators (`values.lisp:39, 75-76`).
- **`const`** type-checks literals (`terms.lisp:83-89`).
- **`ev`** binds a hole by its term (`eval.lisp:98`).
- **`run-term`** charges an optional `*verification-ledger*` (`eval.lisp:103-110`).
- **`apply-op-column`** takes an optional unary `reader` (`store.lisp:496-517`).
- **Scope** is decided by overload identity and dependency closure (`ops.lisp:133-150`).

Are they necessary?

- **Scope by identity: a real defect (M).** In HEAD, after `g1` is redefined, `f1` (compiled over the old `g1`) stays in scope and is offered to banks. Keep.
- **Function literals: a real hole on an unexercised path (M, C).** In HEAD a function constant cannot be read back, and one whose function left scope still gets a 21-bit code and enters a bank. But contracts.md:51 says such constants "were absent from the X5 populations". It costs about 150 lines across five core files and was found by a constructed reproducer. Keep only if function constants are wanted.
- **Private definitions** (`call-with-private-definitions`, `library-interface`; `ops.lisp:113-177`): hide names from search while compiled callers still reach them. It was prompted by one X5 observation (protocol.md:4006-4027). Only tests and one docs script call it, yet it is woven into `in-scope-p`. Price of an experiment.
- **Hole binding, verification ledger, unary reader:** hooks for `required`/`demand`, `abstraction`/`agenda`, and `forest`/`positions`. They go if those modules go.

## (d) `reflect.lisp`

- **Kept:** the first-order readers, now reading `record-accepted`, ranking lexicographically instead of by `1000·sup+100−size`, with AU support topped up by probing.
- **Deleted (113 lines):** the hand-coded HOF spine (`hof-coord-access-p` and three others, with named operators and tag special cases), ten hand-written guard probe tasks, and position-indexed feature checks. These deletions match Tim's preferences.
- **Replaced by:**
  - `typed-frontiers` / `abstract-lambda-sites` (`:648-695`; limits 24 and 3);
  - `record-abstractions` in `abstraction.lisp`, called at `:814`;
  - a new guard learner (`supported-input-guard` over a hand-picked 7-feature list at `:992`, and paired validation trials);
  - `provisional-scope` (`:1059-1080`).
- **`consolidate-curriculum-pass`** (`:1144`) keeps its signature but is not intact: guards are learned later, and solved entries are now vetted. Only `tests/x7.lisp:317,355` call it. X5 runs from `agenda.lisp` and never calls `reflect-record`.

X7's readers do behave differently (M, three workers):

| suite | HEAD cold-p4 / full sound | working tree cold-p4 / full / unrestricted sound | learn cells HEAD → working |
|---|---|---|---|
| lifted | 102 / 103 | 106 / 106 / 107 | 1.0M → 22.1M |
| eclist | 170 / 174 | 170 / 179 / 174 | 0.97M → 11.3M |
| lf250 | 125 / 126 | 126 / 127 / **105** | 0.84M → 2.7M |

- HEAD reproduces its recorded `x7.txt` on these suites.
- `unrestricted` is the generalized readers alone; `full` adds the provisional-scope budget share. The generalization alone loses 21 LF250 tasks against cold (search cells 6.34B → 7.14B); the scope policy contains it.
- The agent's log says the same (protocol.md:27-29).
- On 1D-ARC transfer, X7's headline, the agent's own rerun has `full` at 282 sound against HEAD's 327, and `unrestricted` at 325 (C; not rerun by me).
- This is Tim's suspected pattern in one file: a principled generalization, a measured regression, then hand-added control layers (scope share, equality-density screen, `learn-language`).

## (e) Other files

- **`reorient`, `probe`, `evidence`: solver evidence.** Fuel-limited checks; an interrupted run cannot raise a grade; a certificate needs a guarded row and a finite domain; refutation removes the proof. Found by reasoning; tests in `tests/algebra.lisp:86-148`. X2 is unchanged except that `term-table` now charges its work (`reorient.lisp:53-63`).
- **`probe-generator`: a pure refactor (M).** Draws are byte-identical over six types and three seeds.
- **`wake`, `vocab`:** a per-task extension cache replacing warm state that leaked across tasks; a type-keyed atom cache; Boolean codes (`vocab.lisp:382`); type-slot order; uncharged label work now charged. These are plausible real bugs, but I ran nothing with a vocabulary.
- **`record`:** 13 new route names (17 → 30, `:49`), four slots, and signature bits by the learned dictionary's types.
- **`store`:** function constants are scope-checked; the reader hook is as above.
- **`law`:** dual-chart route only (off by default): renamed `:dual`, a length threshold removed, `:hof` entries admitted.

## (f) Gate scripts

- **X7 criteria:** the four are unchanged. The verdict now counts only `:full`, requires the controls and every selected held-out suite, and exits 2 as "incomplete" otherwise (`gates/x7.lisp:926-969`). This is a real repair: HEAD printed "positive control reduction: yes" and "passed" with the replay suite not run (M).
- **X7 wake arms:** they now bind `*defer-mode*` nil (`:493-496`). HEAD bound `:labels`, under which `kw-attach-bank` returns at once, so HEAD's wake arms never ran the wake store (S).
- **X7 `:full` arm:** now runs under `*scope-policy*` (`:549`), so the arm's meaning changed.
- **X4:** no criterion changed (`*vocabulary*` is nil in arms that do not use it).
- **`*stop-on-search-defect*`** (`gates/common.lisp:10`; `synth.lisp:1124-1135`): the first refused offer or rejected answer signals an error that no gate handles, so the process dies (in X7, the worker and then the run). HEAD counted defects and went on. It is stricter for gates. It is also the mechanism of the hand-closed loop: a run halts, the agent inspects the task, repairs a route and restarts all learners (protocol.md:1159-1163, 1898-1910).
- **`make-tasks.py`:** an optional `training_only` for the X5 catalog; default output unchanged.

## (g) Gates on both copies (M)

| gate | HEAD | working tree | recorded file |
|---|---|---|---|
| X1 | passed; 6 leaves: 7,030 evaluated / 25,172 skipped / 1,038 laws | passed; 7,073 / 25,129 / 1,081 (5 leaves: 1,466 → 1,476 evaluated) | matches working tree (re-recorded 12 Dec 10:06) |
| X2 | passed, 24/24, 2,588,336 cells | passed, 24/24, 2,590,152 (+1 per table row) | matches HEAD; stale |
| X9 | passed, 8/8; clause 1 at 9,883,106 cells | passed, 8/8; 2,857,143 cells, one different program (`sel-nonzero`) | matches HEAD; stale |
| X7 replay | cold 23.37M; memo −0.8%, replay −8.0%, full −7.9% | cold 22.08M; −0.9%, −7.6%, −7.8% | n/a |

X9 clause 1 and the cold-p4 rows above show the default search itself changed; that is in `synth`/`task`, outside my files.

## (h) Judgment

**Keep (real repairs, about 940 lines):**
- A, B and the C gating;
- capture-avoiding `canonical-term` (M: HEAD turns `(lambda (i) (+ (at xs i) v0))` into `(lambda (v0) …)`, changing the value from `#(11 12 13)` to `#(1 3 5)`);
- scope by overload identity, solver evidence, the ledger charges, the wake/vocab bug fixes;
- accepted roots, the X7 verdict and wake-arm fixes, and the reflect deletions.

Nearly all were found by reasoning and constructed reproducers, not from long runs; that part of the work is principled.

**Price of new modules (about 395 lines):** private definitions, `instance-p`, the reader hook, hole binding, the verification ledger, `op-instances :bound`, `conflicting-rows`, `product-generator`, the record slots and routes, `augment-au-support`, `provisional-scope`, and the Makefile targets.

**Behaviour changed without a recorded measurement on the final tree (about 320 lines):**
- HOF extraction through `record-abstractions`;
- the guard learner and the 12 → 30 feature schema (`ops.lisp:435-443`);
- `consolidate-curriculum-pass`;
- the `:full` arm's meaning;
- `*stop-on-search-defect*`;
- the dual route.

**New hand-set numbers:** 65,536; 64× rejection draws (`probe.lisp:93`); 24 and 3; 100,000 (`reflect.lisp:641`); fuel 10,000 (`vocab.lisp:399`); six words; the majority rule (`reflect.lisp:962`); the 7-feature list.

## Not verified

- 1D-ARC transfer, X4, the public gate and any vocabulary or wake arm on the final tree.
- The agent's figures for C (199 laws / 311 rules → 2,832 / 0; 0 of 436 public programs changed).
- Per-function cccc.

Side note: `v2/gates/results/` now holds about 16 snapshot copies of the `v2` source (`x5-*/v2/`), which multiply grep hits.

---

## Appendix: hunk notes (in place of `report.md`)

**ops (4 hunks)**
- h1: opdef `requires` [2], `instance-p` [3, uniform].
- h2: entry slots `definition` [2], `probe` / `guard-source` / `guard-words` [3]; `fork-entry` [1B]; `ground-entry-p` :103 [2, replaces `(member origin '(:replay :hof))`]; `library-interface` … `call-with-private-definitions` [3]; `definition-enabled-p` / `in-scope-p` / `active-library` [2]; `define-op` generation and `clrhash` [1A].
- h3: `map-op-inputs`, `op-instances :bound :ledger` [3 for demand.lisp:172, else 5; new error "Supply a node bound"].
- h4: `*guard-word-names*` [4].

**terms (7)**
- `const` checks [2]; `tree-size-of-code` [3]; `literal-operator`, `term-definitions`, `term-in-scope-p` :129-157 [2]; `(:fn …)` / `(:var …)` write and read [2]; `parse-identifier` [5].

**eval (3)**
- Hole lookup [3]; `*verification-ledger*` [3]; `:requires` in `define-function` and operator in `primitive-fnval` [2].

**values (4)**
- All [2]: operator slot, `value=`, `value-of-type-p` for named functions.

**codec (5)**
- All [2]: scope and identity on function constants (:83-89); an error for a name outside the dictionary; `fresh-binders`, `rename-variables`, `substitute-free` (:149-184); a "Shadowed overload" assert in the decoder.

**store (6)**
- `conflicting-rows` :100 [3: separators, transport, x6]; `unary-reader` :364, :496-517, :826, :832 [3: forest.lisp:75, only when `*position-table*` is bound]; `bank-literal-p` :448-465 [2].

**kernel (4)**
- `generation` [1A]; `reorient-cache` slot replacing a global weak table [5]; `copy-table` / `fresh-kernel` [1B].

**library (4)**
- Stale-definition check in `entry-ast-term` [2]; `captured-library-names` and deps from closed-over definitions, replacing the hand list `'(if gather tuple left right call both either not_b)` [2]; `:instance-p` [3]; `entry-form` / `form-entry` [5, plus three saved fields].

**laws (6), all [1C]**
- `exhaustive-space :faults`; `finite-domain-size`; `equation-context-p`; `certify-equation` returning `:undecided`; the `rewrite-rule` struct; `law-rules` only for current certificates; `safe-law-instance-p`; `rewrite-at-root`; `small-finite-equation-p`; `keep-collision` :225-237; `instance-of-law-p`.

**evidence (2)**
- `certificate-definitions`, `certificate-current-p`, `current-solver-evidence-p` [2]; `current-law-p`, `law-fault-closed`, `certify-law` with faults [1C].

**law (4)**
- `(>= l 2)` removed and a zero-position guard added [4, opt-in]; replay-only library filter [4]; `substitute-free` [2]; route renamed `:dual`, no size-3 wait [4].

**probe (6)**
- `probe-generator` [5, draws identical]; `product-generator`, `:accept`, `:rectangles` [3]; `fuzz-equal` context check [2]; `test-solver` with fuel / `:undecided` / `:refuted` :134-181 [2].

**reorient (11)**
- `term-table` charges [2, moves numbers]; `solver-statement` … `certify-solver` :195-279 [2]; `*quotient-solvers*` [3]; `substitute-free`, `ground-entry-p`, `unary-seq-ops` scope [2]; `ensure-scope-kind` keyed by `(kind generation library *cell-fuel*)` [2]; scope filters :436-452 [2 and 3].

**record (5)**
- Route names [3]; slots `conflicts` / `contracts` / `root-work` [3], `accepted` [2]; `primary-vocab-leaf` exact type and `vocab-signature-bits` by dictionary types :129-153 [2, changes bits under a vocabulary]; `type-profile` [5].

**vocab (9)**
- `word-entries` [5]; `vocabulary-definitions`, `word-dictionary` :31-63 [2]; ledger charges and in-scope checks :146-176 [2]; Boolean codes :382 [2]; fuel :399 [2]; `ground-entry-p` :426 [2]; typed pools [2].

**wake (17)**
- `*wake-banks*` [3]; `*wake-extensions*` and `kw-vbundle-for-bank` :484-511 [2, changes wake cells]; `live-vocabulary` :95 [2]; `kw-atom-eval` type key :115 [2]; charges :144-162 [2]; `:from-end t` :399 [2]; typed pools :699-760 [2]; `comparison-permitted-p` :1279 [2].

**reflect (18)**
- h1-5, h12: accepted roots [2]. h4: `substitute-free` [2].
- h7: `ranked-proposals`, `preferable-score-p` :504-524 [5, differs only at ties].
- h8-9a: `extract-au-items` with `augment-au-support` [3].
- h9b: HOF spine deleted (58 lines) [6]; `typed-frontiers`, `abstract-lambda-sites`, `register-hof-candidate`, `extract-hof-entries` rewritten [4].
- h11: `record-abstractions` call [4].
- h13: `*guard-probe-specs*`, `make-synthetic-guard-roots` deleted (26) [6]; `quotient-guard-observations` drops `n<8` and the 1-in-32 rule [2, audit probe 3]; `install-guard` [3].
- h15: `guard-probe-valid-p`, `real-guard-targets`, `collect-entry-guard-obs` deleted (29) [6]; `vet-entries-counterfactually` moved to validation.lisp:164; `supported-input-guard`, `use-observations`, `passive-trials`, `marginal-utilities`, `learn-scope-guards` :1023 [4]; `provisional-scope` [3].
- h16: `reflect-record` returns the scope as a fifth value [3]. h17: `ground-entry-p` [2]. h18: `consolidate-curriculum-pass` [4].

**gates/x7 (20)**
- [5]: `root-problem`, `entry-form` / `form-entry`, folded `x7-reflect-for-arm`.
- [3]: accepted and root-work in summaries; scope in snapshots; `:unrestricted` and `:full+context` arms; per-task fields; `keep` / `load-only`; workdir name.
- [2]: memo seeded from accepted answers (:793).
- [4]: `*defer-mode*` nil; `*scope-policy*` for `:full`; verdict logic.

**gates/common** [4]. **gates/x4** [2]. **make-tasks.py** [3].

**v2/Makefile**
- [3]: targets x5, x5-quick, x5-tasks, x5-score, x5-report, x6, x6-transfer, x8, cegis.
- [5]: grouped task-file rules. "Under a second" was removed from the `test` comment.

**Makefile** [3: one more PDF].

**Tests that demonstrate repairs (S)**
- `tests/kernel.lisp`: :3 transitive scope, :83 B, :188 A.
- `tests/algebra.lisp`: :86, :113 C; :148 solver evidence.
- `tests/codec.lisp`: :62.
- `tests/interface.lisp`: private definitions.
- `tests/x7.lisp`: :437 signed guards.

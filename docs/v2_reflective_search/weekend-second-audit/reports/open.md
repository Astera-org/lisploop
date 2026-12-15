**Bottom line.** This cluster holds two sound, general ideas, each implemented several times, plus ladders of switch values that were each added after a run. Nothing in it runs in a default `solve-task`, and almost nothing it learns outlives one task.

`report.md` was not written: the harness refused the file ("subagents should return findings as text"), so this message is the whole record. The four probes are on disk in `/tmp/claude-1000/s/059147338321/scratchpad/agents/open/` (`probe1.lisp` to `probe4.lisp`).

Labels: **measured** = I ran it; **source** = I read it; **claimed** = a report says so. Files are under `/home/tlh24/lisploop/v2/`. Result pairs are checked/wrong.

## 1. Scope

- **Read in full:** the seven cluster files, `tests/demand.lisp`, `partial-search.md`, `requirements.md`, `open-contexts.md`, `learned-grammars.md`.
- **Read in part:** `synth.lisp` (switches, routes, HOF pullback), `task.lisp`, `validation.lisp`, `tests/required.lisp`, `open-programs.md`, `joint-learning.md`, `protocol.md` (headings and two sections), plan §5 and §7.2-7.5, the README, `gates/x5*.lisp`.
- **Not read:** `tests/observations.lisp`, `tests/productions.lisp`, `docs/topological_synthesis.md`, the archives.
- **Ran:** four SBCL probes on the frozen copy (each under 20 s) and cccc. I did not rerun the test suite or any gate.

## 2. Mechanisms

| # | Mechanism, where, how reached | Principle; soundness; constants | Data or host code | Origin and evidence | Verdict |
|---|---|---|---|---|---|
| 1 | **Trace refutation**, `demand.lisp:196-564`. Runs the requirement with the hole as a reader, files the failing run's (arguments, value) path in a tree, closes its end, refines classes one query at a time. Only under `*refine-requirements*` (`synth.lisp:4202-4207`). | Counterexample-guided search on a space of calls. **Measured** sound and minimal: 1,054 of 1,054 against brute force. `(floor budget 4)` (678); fuel 100,000 (`obligations.lisp:3`); ways ×2 or ×3 (658). | General machinery | protocol.md:1188, after hidden-state folds failed. Claimed public 828/32 to 843/34; 8 of 23 gains came from a returned subanswer. | Keep, simplify |
| 2 | **Packed graph**, `forest.lisp`. Classes keep every derivation; a new row splits a class. Used by 1 and 13, and as the witness route under `*use-packed-witnesses*`. | Version space. Exercised by probe 1. `*forest-limit*` 400,000; `unneeded-child-p` (111-121) restates `if`/`try` laziness. | General | protocol.md:87; patched after losing 23 of 26 fits, then after 101M wasted cells. | Keep as an option of the store's bank |
| 3 | **Row-subset search**, `witness.lisp`. Plain bank on chosen rows. | Trivially sound. `(floor budget 4)` (86-89). | General | Predecessor of 2. | Merge into 2 |
| 4 | **`:guarded`, `:joint`, `:select`**, `demand.lisp:115-166, 602-658`. Add `if`/`try`; search a fold's start with its step; restrict the answer's origin when every target is one of the inputs. | Fits are verified. `select-from-p` (623-633) is a host-coded detector. | Host-coded inference | protocol.md:1258, 1279, 1300, each after the previous one failed "the maximum challenge". **Measured:** maximum of a list is solved only by `:select` (393,850 cells; the other four modes fail at 20M). Claimed public 976/37 to 999/39. | Park `:select`; cut `:joint` |
| 5 | **Rival review**, `demand.lisp:691-808, 1060-1123`. | `*alternates-kept*` 2, `*confirm-ratio*` 1. | General | Claimed `:branch` 743/139 to 739/128. | Keep one copy, with 2 |
| 6 | **Refutation book**, `validation.lisp:195, 379-400`, `demand.lisp:355-499`. Three modes. | Needs the same grammar, prices and fuel (395-409). | — | Claimed 19.0M (reset) to 17.2M (retained) on 640 generated tasks. No gate passes `:retain` (`gates/cegis.lisp:25`). | Park |
| 7 | **Open-call route**, `demand.lisp:845-950, 1033-1210`. Opens every function argument of a library entry. `*open-calls*` (`synth.lisp:4174-4179`). | As 1. | Reads library entries | Claimed on real X5 dictionaries 411/25 to 414/25 (one problem) for 526M cells. | Park until it replaces `hof-library-route` |
| 8 | **Shape conflicts**, `demand.lisp:956-1029`. | `case` on eight operator names (987-1003). | Host-coded | — | Cut; 9 subsumes it |
| 9 | **Required answers**, `required.lisp`. Runs the context with opaque tokens for unknown replies. `*required-answers*`. | Parametricity of ten named operators (82-103). **Measured:** 1,050 trials, 0 false conflicts, 3,436 answers, 0 wrong; 220 conflicts on perturbed targets, 0 unsound. Depth 128 (122); work share (376). | Host-coded operator table | Claimed 973/124 to 993/124 (`:first`), work down 1.7%; `:dependent` changed nothing. | Keep `:reject` and `:first` as the one pullback; cut `:all`, `:dependent` |
| 10 | **Step tests**, `obligations.lisp`. | Only `(tabulate where scan)` (line 37). Four `*observe-steps*` variants. | Host-coded | Claimed 489/51 to 564/50 from the early stop alone, 568/50 with predicates. | Keep the early stop as a consequence of 9 |
| 11 | **Equation sides as contexts**, `demand.lisp:869-918`. | — | Learned equations | Claimed 1,002 placements, 49.4M cells, no answer held. | Park |
| 12 | **Linear pullback**, `observations.lisp`. Replies as affine forms. | Necessary condition only. Body size ≤ 5 (357); `pair-plans` names `+`, `-`, `if` (545-556); `call-subproblem` rebinds about twenty switches (582-611). | Host-coded | Claimed 471/34 to 920/37 on generated running totals, differences and sums; X5 316/15 to 322/16. | Park; cut the two special cases |
| 13 | **Learned grammar**, `productions.lisp`. Tree grammar from solutions, tried after a completed packed miss. | Proposal only. Share 1/8. | Learned, persisted | Claimed 976/116 to 985/119, five more wrong, service cost up; pilot gain "explained by permission". | Park |

## 3. Findings

1. **Nothing here is on by default.** Every switch defaults to nil except `*observe-steps*` (`synth.lisp:247`), which is inert without `*open-calls*`. Measured: zero calls into 18 entry points across four default solves.
2. **The same operator knowledge is tabled six times.** How information moves through `tabulate`, `where`, `scan`, `fold`, `if`, `try`, `at`, `gather` is dispatched by name in:
   - HEAD's `pull-hof-node` (`synth.lisp:3667-3686`)
   - `required.lisp:82-103`
   - `observations.lisp:79-95`
   - `obligations.lisp:37`
   - `demand.lisp:987-1003`
   - `forest.lisp:111-121`

   Plan §7.2 asks for one table of laws "in the store's own sense".
3. **Seven new conflict stores, none in the store.** They are the closed tree marks, the refutation book, exhausted levels, `inquiry-empty`, `inquiry-attempts` (`observations.lisp:228-234`), obligations (`obligations.lisp:59`) and `conditions-on-calls`. Plan §7.4 wants one table.
4. **Struct and complexity growth.** The cluster adds 27 defstructs against 40 in all of HEAD. It carries 1,392 cccc cognitive points of the 4,125 I measure as added (3,994 at HEAD, 8,119 now, by my invocation).
5. **The end-to-end regression is fitted to a four-operator grammar** (`tests/demand.lisp`, `fold-gap-task`). Measured:
   - With that grammar it solves in 261,765 cells.
   - With the default grammar it is unsolved at 5M in every mode and solves at 36.8M.
   - To its credit, the unrefined default search answers at 43.0M with an overfitted conditional, where refinement returns the true fold.
6. **The `*refine-requirements*` ladder follows one challenge task.** Measured: only its last rung solves maximum-of-a-list. On two other folds of mine (count of positives, alternating sum) no mode helped, and the demand route spent 0.5M to 2.8M of 20M.
7. **Some switches are set by no gate or kernel caller.** These are `*observe-steps*`, `*pace-witnesses*`, `*choose-witness-row*`, `*call-contexts*`, the values `t` and `:joint`, and the refutation book. `:guarded` appears only as a scoring arm (`gates/x5-score.lisp:69-73`).
8. **The record gained route names and no content** (`record.lisp:50`). Nothing a search refutes is written where a later task or reflection can read it.
9. **I could not break soundness** in the demand search or the token interpreter.

## 4. Answers

**(a) Claims and soundness.**
- Demand: a failed trace is a nogood on the hole's values. This needs a pure context, faults kept distinct from values, and fuel-out treated as no proof (`demand.lisp:222-223`). All three are enforced, and every fit is rerun (327-336).
- Required answers: sound by parametricity and silent under `try` or an `if` on an unknown.
- Obligations: sound for three constructors.
- Observations: an integer linear necessary condition.
- Forest, witness, productions: every proposal is checked, so they cannot be unsound, only costly.

**(b) One idea or several.** Two ideas.
- *A bank on a space of calls that grows by counterexample and keeps rivals.* Mechanisms 1, 2, 3, 5, 6 and HEAD's probe grid (`synth.lisp:2799-2843`) are all this.
- *Pulling a requirement back through a known body.* Mechanisms 8, 9, 10, 12 and HEAD's `pull-hof-node` are all this.
- Beside the bank and `ev` there are now five enumerators, six partial evaluators, three purity walkers and two decision trees.
- The keepers map onto the plan's nouns: queries are rows of a space, a required answer is a partly known target column, and a closed leaf is a refuted class.

**(c) Switches.** Accretion. `*refine-requirements*` and `*required-answers*` are ladders, and `*observe-steps*` is four variants of one cut. The protocol's order (lines 87, 94, 112, 126, 1188, 1258, 1279, 1300, 1783, 1947, 2366, 2564, 3095, 3271, 3389) is one of fixes after runs. The memo key grew to carry them (`synth.lisp:4470-4483`).

**(d) Evidence.**
- The large figures are on panels written for each mechanism.
- On public sets the effects are a few tens of decisions in about 2,700, partly from scheduling rather than returned answers.
- On real X5 dictionaries they are near zero or negative for the cost.
- I found no X4 figure for any mechanism here.
- The reports are candid and end by leaving each mechanism off.

**(e) Learned structure.** Only three things are data read by general machinery: the production grammar (`productions.lisp:333-358`), equation sides as contexts, and library entries as places to open. The first cost more than it saved and the second held no answer. Everything else is rebuilt per task. Three facts a learned law could supply are recomputed by host code each time:
- "every target is an input" (`demand.lisp:623-633`)
- "output length equals driver length" (963-971)
- "element k is reply k" (`obligations.lisp:37`)

**(f) Keep, park, cut.**
- **Keep two things.** First, the growing call-space bank with rivals: about 500 of the 1,690 lines in `demand.lisp`, `forest.lisp` and `witness.lisp`, made an option of the store's bank and replacing the sampled probe grid. Second, one token pullback replacing `pull-hof-node`.
- **Park:** 4 (`:select`), 7, 11, 12, 13.
- **Cut:** 8, `:dependent`, `:all`, `:slice`, `:predicate`, the failed-row obligation, the book's three modes, `pair-plans`, `call-subproblem`, `*pace-witnesses*`, `*choose-witness-row*`, `:joint`.

## 5. What remains and what I could not verify

- **Report figures:** all are claimed; I reran no panel, public replay or X5 scoring.
- **Not probed:** `obligations.lisp`, `observations.lisp`, `productions.lisp`, the two-hole companion path, and the refutation book across rounds.
- **Unknown:** whether `tests/observations.lisp` and `tests/productions.lisp` accommodate the code.
- **To do:** measure the two keepers alone on the public gates and X4 with the four control columns, and decide whether the consolidation into the store's bank is done before or after that measurement.

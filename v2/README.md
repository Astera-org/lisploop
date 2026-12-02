# The topology-geometry kernel: Stages A and B of `plan_v2c.md`

This directory holds a new kernel, written from the plan. It replaces the copy of the original kernel that used to be here; that copy, with the Stage 0 and Stage 1 changes of the earlier v2 plans, is in git history (`git show a4e19fa:v2/...`). The original kernel itself is in `../v1/`.

Nothing here loads code from `v1/`. What was carried over is named in the file that carries it.

## How to run it

```
make test         # the contracts: 62 tests, a few seconds
make baselines    # regenerate and verify the v1/Stage-0 baseline data in ../baselines/
make x1           # gate X1: classes and laws, against the recorded baseline; about a minute and a half
make x2           # gate X2: solvers and guards from operator tables
make x3           # gate X3: the 16-spec ladder; about four minutes
make gates        # all three gates; each exits with a code other than 0 when it does not pass
make rows         # not a gate: what the decode, index and scan rows buy, on small tasks made for them
make distractors  # not a gate: the ladder again with 20 and with 40 distractor functions in scope
make library      # not a gate: the 61 operators of the Python library posed as tasks, and saved
make naming       # not a gate: a fit measured by its place in the search, or by the price of its names
make unfound      # not a gate: why ten operators of the Python library are not found
make sizes        # not a gate: the size-order rule with a conditional sized three ways
make alignment    # not a gate: the selection row with the output aligned to the input
make sufficiency  # the rows of each library task, set by a rule; writes the task file (also run by make tasks)
make constants    # not a gate: what a constant should count for
make energy       # not a gate: wrong programs beside the truth, by nodes, graph size, bits and energy
make x4           # experiment X4: the plain, early and tentative arms on the battery, each in a process of its own; about six minutes
make x4-all       # all ten arms of X4, each in a process of its own; about seventeen minutes
make ceiling      # not a gate: what putting off the level below an answer could save
make anatomy      # not a gate: where arm 6 of X4 spends its cells, and what a choice among routes would save; about ten minutes
make vocabulary   # not a gate: the words the kernel chooses for its library, and their verb tables
make clean        # remove gates/results/ and generated baseline files/logs in ../baselines/
```

Each gate builds its baseline data automatically if absent, prints what it measured, and writes the same text to `gates/results/` (gitignored). SBCL is the only dependency. Run one of these at a time: `x3` and `distractors` each ask for a heap of up to 20 GB, and two of them together were once killed for memory.

## What is here

The whole structure is the four nouns of the plan's §5.2: a **space** is a finite set of rows, a **column** has one cell for each row, a **term** is an operator applied to terms and is stored once, and a **class** is all the terms that denote one column on a space.

| File | Lines | What it holds | Plan |
|:--|--:|:--|:--|
| `ledger.lisp` | 61 | Exact accounting of work, carried over from `v1/vm.lisp:10-54`. The unit is one cell: one operator applied on one row. | §9 |
| `values.lisp` | 176 | Cells and types. A cell is a value or a status: a fault that records which operator failed on which arguments, out of fuel, or pending. Two faults are equal as cells, because no program can tell them apart. | §5.2, §7.1 |
| `ops.lisp` | 274 | The operators: `+ - * / mod < =`, the two that are not strict (`if`, `try`), the six that build sequences and take them apart (`length at tabulate fold scan where`), pairs, `call`, and `decode`, which corrects a value by a residual. Arithmetic works on the integers and on prime fields. Also which library definitions are in scope. | §7.1 |
| `terms.lisp` | 309 | Hash-consed terms, with variables, constants, applications, lambdas and holes; reading and printing them. The table that stores each term once holds its terms weakly, so a long process does not keep every term it ever built, and has a hash function of its own. | §5.2 |
| `eval.lisp` | 132 | The evaluator: one term in one environment, metered, with a fuel limit. It is the reference semantics: every requirement is checked with it, and every finished program is verified with it. | §7.1 |
| `store.lisp` | 658 | Spaces and the maps between them (unnest, sub-space, re-index, collect), the group-by and the dependency test, banks of classes, evaluation by column with a fuel limit for each cell, and enumeration in order of cost that can be stopped and resumed with the same result however its budget is cut. A level can be enumerated in several passes, in the order of a rank given to each of its candidates before it is evaluated. | §5, §7.1, §7.2 |
| `codec.lisp` | 215 | A prefix code for terms, directed by types, with a decoder that rejects any code but the canonical one. The design is v1's; the prices are not. | §9 |
| `laws.lisp` | 226 | Laws from collisions, exhaustive certification on finite domains with counterexamples, and rewriting by kept laws. | §5.3, §8.3 |
| `reorient.lisp` | 226 | Inverses and their guards from a table: the dependency test, a search for the answer, the replay guard, and the uniqueness guard. It works on any term with one unknown, of which a single operator is the simplest case. | §5.3, §7.2 |
| `evidence.lisp` | 63 | The three grades, and certificates that lapse by themselves when a definition they depend on changes. The rule is v1's. | §5.5 |
| `vocab.lisp` | 509 | Words and verb tables: probe rows as small programs produce them, candidate words, their score, the choice of words, the tables, the labels a search reads, and the test of a candidate that is made on labels before the candidate is evaluated. | §6.4, §6.5, §7.2 |
| `probe.lisp` | 143 | Fuzzing. Rows that the kernel makes up, from the domain that the given rows show together with boundary values, and the checks that use them: of an equality claimed from collisions, of a solver, and of a program against its rivals. | §5.5, §7.5 |
| `synth.lisp` | 1,778 | The synthesizer: problems and their requirements, which are terms with holes; the routes of the refinement table; the scheduler; and the rules of acceptance. | §5.6, §7.2 |
| `task.lisp` | 249 | Tasks from rows, verification at the root, and the checks made with fuzzed rows. | §5.5, §7.2 |
| `library.lisp` | 61 | The library as a record that outlives a process: entries with the term that defines them and where they came from, written to a file and read back. | §7.5 |

That is about 5,100 lines. The present kernel is 17,647.

In `gates/`, `ladder.lisp` reads the 16 specs, runs them in order and scores them on held-out rows. Gate X3 and the measurements below share it. `make-tasks.py` writes the task files that `library.lisp` and `battery.lisp` run.

## The three gates

The baselines were recorded from `v1/` and from the old `v2/` before any of this was written, as the plan's working rule asks. Their reports, checksums, and regeneration scripts live in `../baselines/` (built on demand via `make baselines`).

**X1, classes: passed.** All 187 baseline equations have both sides in one class of the store, and all 187 follow from the store's own collision equations. Distributivity is found, stated as a collision, and certified. The store keeps 274 classes where the present kernel keeps 3,477 trees. The gate's "10 times less work" depends on the unit of work. In the present kernel's ledger units the store does 247 times less at the bound where distributivity appears, and that is the change of unit, not classes. Counted like for like, operator applications on rows, it does 9.9 times less at that bound (four leaves) and 38.9 times less one size up. You ruled that this accounting is tangential and not to be made more exact, so it is reported and not pursued. Pruning by laws already found, which the plan asked to have measured, finds the same classes with 3.2 to 4.7 times fewer cells, and takes far longer than classes alone: 0.38 s against 0.016 s at six leaves, because on 27 rows collecting the laws and matching a candidate against them costs more than evaluating it. (Until the audit this file gave 0.24 s against 0.16 s. That set pruning beside a run that collected the laws too and made no use of them. Collecting laws also costs more than it did, since a collision is now checked by rewriting both of its sides with the laws kept: 6.2 s at six leaves without pruning. Nothing but this gate collects laws.)

**X2, reorientation: passed.** All 24 baseline solvers (`+ - * /` in each argument, on GF(5), GF(7) and the integers) come out with the same answer term, text for text, and a guard with the same truth table. That includes the unknown divisor and the integer divisibility guard, which the prototype did not produce. Nothing is supplied beyond the operator's table and the operators in scope: no rows off the table, no language of answers. All sixteen field solvers are certified sound, and exact once the uniqueness guard is added. On the integers nothing can be exhausted, so the eight integer solvers are fuzzed on 2,000 made-up rows each, which include boundary values. Wherever a guard held the answer was a solution, and wherever a uniqueness guard held the answer was the value started from, so these solvers carry the grade *tested*. The first of those two findings is true by the way the guard is built, and every made-up row has a solution, so since the audit the gate also checks each integer solver against a search for every solution, over known values and results that need have no solution: all eight are sound and unique there (see the audit section below). Both composite cases of risk 2, `a*x + b = c` and `x + x = c`, are solved from their own tables.

**X3, the ladder: passed, on the reading you chose.** 12 of 16 programs are sound on all 201 held-out rows, and no program is returned that fits its rows and fails held-out. The other four are reported as not determined by their rows, each for a stated reason: `foldl` because its function argument has one value in every row; `seq-corr` because two programs of the same size fit and differ on made-up rows; `best-shift` and `argmax-corr` because so many candidates had been compared that a fit would be expected by chance. Today's kernel is sound on 7 to 10. The gate's text counts a spec that is correctly reported as underdetermined as sound, and you ruled to leave that permissive reading in place for now, and to revisit it if it proves a problem. On that reading the count is 16 of 16, against the 14 asked for.

The whole ladder takes 9 seconds and 181 million cells, at a budget of 400 million cells for each spec. It took 140 million before the audit, when a held term could be accepted with little or no confirmation; it is now confirmed for as long as it took to find (see the audit section below). Nearly all of the difference is `seq-corr`, which takes 157 million cells where it took 115. `shift-seq` takes less, 2.0 million where it took 2.8, and its program is smaller: the length is now `(length x0)`, where the earlier search had accepted `(fold 0 (lambda (v0 v1) (length x0)) x0)` for it before the leaf route had got past terms of one node. The verdicts are the same sixteen. The early comparison of experiment X4 is part of the search, at your ruling (decision 10 below). Without it the ladder takes 237 million cells and gives the same sixteen verdicts. (Figures for the ladder in the sections that follow, where they are not marked otherwise, were measured before the early comparison, the shared bank of the aggregate routes and the audit fixes, and were not run again; the present ones are in `gates/results/x3.txt`.) Ten of the twelve are found within a million cells each, in a fifth of a second for all sixteen, and the other two, `map-adjacent` and `shift-seq`, at a budget of ten million. No budget from a million to a billion cells returned an impostor.

The size-order rule was not exercised by the ladder, because no spec needs a conditional once `try` is in the grammar. Measured apart, on five small tasks whose answer is a conditional, ruling out every smaller term costs 1.4 to 240 times the work of finding the conditional, and the look-ahead in its types-only form cuts that by 1.00 to 1.15 times. (Before the early comparison it was 11 to 2,465 times, and 1.22 to 1.28. Until the audit two of the five tasks were one task; the five are now different.)

## The decode, scan and index rows

These three rows of the refinement table (§7.2) were built after the gates, because the sixteen specs can be solved without them. On the ladder none of them changes a verdict: without the decode row the ladder takes 3% more work, without the scan row 6% more, and without the index row exactly the same. `make rows` measures each on small tasks made for it, with the row and without it, and scores each program on 200 held-out inputs.

| Task | Row | With the row | Without it |
|:--|:--|:--|:--|
| add 7 to every element | decode | `(decode x0 7)`, 50 cells | unsolved at 238 million cells |
| multiply by 5 | decode | `(* x0 5)`, 190 cells | 62,195 cells: `x0` added five times |
| add two sequences element by element | decode | `(decode x0 x1)`, 80 cells | 248,072 cells: the tabulate, reported as underdetermined |
| running sum | scan | `(scan 0 (lambda (v0 v1) (+ v1 v0)) x0)`, 1,920 cells | unsolved at 130 million cells |
| running maximum | scan | `(scan (try (at x0 0) 0) (lambda (v0 v1) (if (< v1 v0) v0 v1)) x0)`, 716,387 cells | unsolved at 288 million cells |
| differences of neighbours (a control: the answer is a tabulate) | scan | 37.3 million cells | 10.1 million cells |
| element at an index; reverse; rotate | index | the same program | the same program, with under 1% fewer cells |

- **The decode row** takes a class that is near the target and reads the correction off the two columns: a constant offset, a constant scale, or a residual that is itself the column of a small class. It is what the plan's step 3 of §7.2 calls a constant offset or scale, with a first form of the general residual.
- **The scan row** observes the accumulator as the previous output, so the step has an exact target on the positions after the first, and the start is whatever makes the first output right. Where the answer is not a scan, as in the control, the row costs its own search beside the others: 3.7 times the cells.
- **The index row** is the plan's `gather` row: `(at xs ?j)`, with the index sought among the classes already enumerated. As built it buys nothing. A term found this way is found ahead of its size, so it is held under the size-order rule until every smaller term is ruled out, and by then the plain search has reached it too. This is the same result as for the inverse row below.

Every program in the table is sound on all 200 held-out inputs. Without the decode row, adding 7 has an answer that the search finds and may not accept: a tabulate of 15 nodes that builds 7 out of ones, found through an inverse and so held under the size-order rule, which the enumeration cannot confirm past 12 nodes.

## Fuzzing

`probe.lisp` is the general validator. It makes up rows from the domain that the given rows show (the range of the integers, the lengths of the sequences) and adds boundary values. It is rules 1 and 2 of the plan's §7.5: refute before promoting, and split ambiguities.

- A law found as a collision is evaluated on fresh rows. If both sides agree on all of them its grade rises from *observed* to *tested*; one disagreement refutes it and is kept as the counterexample.
- A solver found by reorientation is run on values wider than its table (gate X2).
- A program that a task returns is compared, on made-up rows, with each program of the same size that fits the same rows. If two differ, the task is reported as not determined by its rows.

Fuzzing cannot say that a program is right, since the kernel has no other source for the answer. It can only say that the rows do not decide between two programs, or that a claimed equality is false.

One limit was measured. The rows are made up one parameter at a time, so they break relations between parameters that every given row keeps, such as two sequences having one length, or an index lying inside its sequence. A program that has no value on such a row has not failed. That finding is therefore reported in a note and does not reject the program, unless `*require-defined*` is set. The plan's rule 4 of §7.5, which draws every argument from the outputs of small programs on one underlying row, is the remedy, and belongs to Stage C.

## Requirements are terms

Every problem has a requirement, which is a Boolean term with a hole (§5.6). It must come out true on every row once the hole is filled. There are two forms.

- **The solved form** is `(= ?h wanted)`: the hole is to equal a known column, which the term calls `wanted`. A problem of this form is checked by comparing columns.
- **Any other requirement is its parent's requirement with a construct put in the hole.** That is the pullback of §5.6, and it is one substitution. For the index row it reads `(= (at x0 ?j) wanted)`. For selection it reads `(= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)`. For a fold it has two holes, `(= (fold ?init (lambda (v0 v1) ?step) x0) wanted)`: the start and the step are coupled, which is the constraint that a frame could not hold.

One function, `meets-requirement-p`, checks every requirement of the second form, by running the evaluator with a candidate in the hole. A hole under a binder is read at the value that the bound variable has there. The five host functions that used to stand for requirements are gone.

Every term that a route offers is also checked against the requirement it was offered for, by the same evaluator, before it can be held. Gate X3 prints how many offers were refused that way, and the count is zero.

What is still written by hand is the splitting. Where a construct splits a requirement into parts of the solved form (a tabulate into a length and an element, a tuple into its slots, a scan into its step), the route computes the wanted columns of the parts in host code. The plan allows that ("seeded by hand", §7.2), and each use is now checked, because the term put together from the parts is evaluated against the requirement that was split. Stating those laws as equalities of terms, so that the store could check them or find them, is not built.

The change cost little: the ladder takes 358 million cells where it took 361 million, with the same verdicts. Selection is checked through the evaluator now, so `filter` takes 242,211 cells where it took 63,625.

## What is not built

- **The splitting laws as terms.** Requirements are terms (see above), and the laws by which a construct splits one are still host code.
- **The self-call row** of the refinement table. The coarse row that needs verb tables belongs to Stage C.
- **The general residual of the decode row.** A residual is recognised when it is constant, or is the column of a class of up to three nodes.
- **Nested conditionals**, and conditionals inside a requirement that has no exact target.
- **Selection over all alignments.** The aligned route takes the leftmost one only.
- **Carried-over pieces that nothing here needs yet**: anti-unification and abstraction. They belong with the library, in Stages C and D. Persistence is built in its smallest form: a library file that is written and read back.
- **The contract on requirement simplification** has nothing to test, since there is no simplifier.

## Decisions that the plan did not make

Each of these came from a result, and each has a switch and a measurement in `gates/results/x3.txt`. You have approved the first three.

1. **`try` is in the grammar.** With it, `shift-seq` is `(try (at x0 (+ i k)) 0)` and no spec of the ladder needs a conditional. Without it the right conditional is found at 4.3 million cells, and at a billion cells it is still held under the size-order rule: terms without a conditional had been ruled out up to 11 of the 12 nodes required with the look-ahead, and 10 without.
2. **The evidence rule.** A fit is accepted only if naming it, by its place in the order of search, is a shorter description of the target than the best description without it: the outputs written out, or a small class with its corrections. This is §6.3's rule 4 used as the test of acceptance. It is what stops the search on `argmax-corr`, whose three outputs carry ten bits. Without it `argmax-corr` returns an impostor that is right on 30 of 201 held-out rows, `best-shift` returns one that is right on 55, and the ladder takes 3.2 times the work. `make naming` measures a second way to price a fit; see below.
3. **A requirement is reoriented when the rows support it.** If a few cheap columns determine the target and every group of rows that agree on them has at least two rows, the problem is solved on those columns alone. This is §5.4's reorientation applied to a requirement. Without it the search on `map-adjacent` ends with a program that is right on 76 of 201 held-out rows. The rival check then reports the spec as not determined, so 11 specs are sound in place of 12.
4. **Smallest first, across routes.** The first fit is held while routes that could still find a smaller term go on, until none is left or confirming has cost as much as finding. The rule is strict, with no cap, for any term that is found ahead of its size: a conditional, and a term found through an inverse, through `decode`, or through the index row. A strict term is accepted only when the plain enumeration has in fact covered every smaller size. Confirming costs 2.6 times the work of accepting the first fit (181 million cells against 70 million), and on this ladder accepting the first fit changes no verdict. Before the audit the figure was 2.0 times, because the limit on confirming was set a step too early and many held terms were accepted with little confirmation or none. The strict form is what stops `map-adjacent` from returning a term found through an inverse that is right for `+` and `-` and wrong for `*`.
5. **Rivals of the same size.** After a program is accepted, each sub-term is replaced in turn by another term of the same size that had the same column, and the two programs are compared on fuzzed rows. If they differ, the task is reported as not determined. This is the check of §5.5.
6. **The scheduler** gives the next step to whichever route predicts the cheapest one. There are no shares set by hand.
7. **A bound on stored classes for each task**, because the first run at a billion cells exhausted a 20 GB heap.
8. **A fuel limit for each cell** when a bank evaluates by column, of 100,000 units. The plan's VM has one (§7.1); the bank did not, and nothing in the sixteen specs needed it. With library functions in scope that take a length, a candidate asked for a sequence of 77 billion elements.
9. **The library in scope.** A function entered from a solved task is an operator of a search only while the library names it. The spec `scan` of the ladder has the name of the primitive `scan`, and its solution used to stay visible to every later search in the same process.
10. **The early comparison is part of the search.** A candidate of the wanted type is compared with the target before its level is stored, and as soon as its arguments exist. It is described under experiment X4, where it is arm 2. You ruled on 2026-12-01 that it is kept, so `*use-early-comparison*` is now `t` by default. On the ladder it changes no verdict and takes the work from 237 to 181 million cells (211 to 140 before the audit fixes); on the battery of X4 it takes the work from 4,017 to 1,920 million and solves 299 tasks where the search without it solves 276. The measurements in the sections between this one and experiment X4 were made before the change and were not run again. The library file that X4 reads was made before it too.
11. **An integer word is scored by the bits it tells, where the plan scores it by a share** (§6.5, step 4). The plan's score chose words of two labels that say almost nothing about a target. The reason and the measurement are under experiment X4. The plan's rule is still there as `:int-score :share`. This one awaits your ruling.

Two rows of the table did not pay. The inverse row, fed by the solvers of gate X2, changes no verdict on the ladder. Under the first scheduler it added 10% to the ladder's work. Before the audit the ladder took 13% less work with it than without (140 million cells against 161 million). With confirmation as it now is, the ladder takes 19% more work with it than without (181 million against 152 million). Of that difference, 28 million cells are on `seq-corr`. On `map-adjacent` the row gives a smaller term for the length, of 9 nodes, where the search without it settles on a conditional of 10. The index row changed nothing on the ladder, to the cell, and nothing on the three tasks made for it beyond 1% more work. Both find a term ahead of its size, and both are held under the size-order rule. In the prototype the inverse row made two searches 60 to 150 times cheaper, but there a term found through an inverse was accepted at first fit.

## What the measurements showed

- The size-order rule is dear. On five small conditional tasks it cost 11 to 2,465 times the work of finding the conditional, and the types-only look-ahead cut that by only about 1.25 times.
    - Because `(if g a b)` is assembled from three classes already in the bank as soon as enumeration reaches `max(|g|, |a|, |b|)`, it is found well ahead of its combined size (`1 + |g| + |a| + |b|`), but cannot be proven smallest or accepted until bottom-up non-`if` enumeration finishes every smaller size and finds nothing simpler.
- A row that finds a term ahead of its size does not pay while that term must wait for every smaller one to be ruled out. This holds for the inverse row and for the index row.
- The decode and scan rows pay where a task needs them, by four to six orders of magnitude on the smallest cases, and the scan row costs 3.7 times the cells on a task that looks like a scan and is not one.
- Memory was the wall, and is less so now. The first run at a billion cells exhausted a 20 GB heap, so each task has a bound on stored classes. The larger leak was the table that stores each term once, which kept every term of every bank ever made. It holds its terms weakly now, and the whole of `make x3` stays under 6 GB.
- Pruning by laws on top of classes saves 3 to 5 times in evaluations and takes many times as long as classes alone on 27 rows (0.38 s against 0.016 s at six leaves).
- The slowest spec was slow because of a hash function, not because of any row of the table. `map-adjacent` ran at 7 million cells a second where other specs ran at 20 to 40, and a profile put 57% of its time in comparing keys of the table that stores each term once. The key of an application is a list of numbers, and the hash that comes with the table's test reads only the first four elements of a list. Every application of a three-argument operator that differed only in its last argument fell into one chain, and `map-adjacent` calls a two-argument function. With a hash that reads the whole key the spec takes 5.4 seconds where it took 13.6, for the same cells, and the ladder takes 17 seconds where it took 26. The inverse row, which an earlier version of this file blamed, costs about 8% in time on that spec.
- Time is harder to measure than cells. Two effects of what ran earlier in the same process were found. A search that follows a large one paid for the capacity of the term table that the large one left: the same ladder took 26 seconds as the first run of a process and 31 as a later one. And the first search of a process to reach a given size ran two to three times slower than the same search repeated at once; the likely cause is the growth of the heap, which was not isolated. The gate runners now collect garbage and rebuild the term table before each search, and three identical runs of the ladder in one process take 25.8, 26.4 and 26.2 seconds. `make rows` runs each search twice and reports the faster time. The whole of `make x3` went from 492 seconds to 357 with these, and to 247 with the hash above.
- One statement in the plan does not reproduce. Risk 2 says the present kernel cannot solve a*x + b = c; a function that only its tests call does solve it.

## A first look at the setting of X4: distractors in scope

Experiment X4 asks for the tasks of X3 "with 30 or more distractor library entries in scope". `make distractors` runs the ladder three times at the gate's budget: with no distractors, with 20, and with 40. The 40 functions were written by hand for this measurement, in the kernel's own term language: reverse, tail, running maximum, the product of two sequences element by element, and so on. They are in `gates/distractors.lisp`, and nothing in the kernel loads them. This is plain search only, which is arm 1 of X4. No vocabulary is involved.

| | No distractors | 20 in scope | 40 in scope |
|:--|--:|--:|--:|
| Programs sound on all 201 held-out rows | 12 | 10 | 9 |
| Reported as not determined | 4 | 3 | 3 |
| Unsolved at 400 million cells | 0 | 3 | 3 |
| Impostors returned | 0 | 0 | 1 |
| Cells, all sixteen specs | 358 million | 1,222 million | 1,243 million |
| Seconds | 17 | 41 | 35 |

- **The small specs cost 12 to 170 times more cells with 40 in scope, and are still solved.** `filter` goes from 242,211 cells to 38 million, which is 1.4 seconds.
- **The three large specs are lost.** `map-adjacent`, `shift-seq` and `seq-corr` needed 12 to 254 million cells with no distractors. With 20 or 40 in scope the budget ends first: the enumeration reaches terms of 6 nodes, where it reached 9 to 11.
- **No sound program calls a distractor.** They only widen the search, which is what the word means, but X4 also wants tasks that need entries of the library, and these sixteen do not.
- **One impostor is returned.** `argmax-corr` has three rows. With 40 in scope the search returns `(count-pos (tail x1))`, which is right on 26 of 201 held-out rows. The evidence rule passed it with a margin of 2.8 bits; the sound programs of the same run have margins of 9.8 to 77 bits. With no distractors the rule closes this spec as not determined after 512 candidates. A larger library puts short programs early in the order of search, where a fit to three outputs still counts as evidence.
- **One sound answer is lost to the same rule.** `sum-all` is closed as not determined after 368 candidates with 40 in scope, before the fold is reached. With 20 in scope it is solved.

So the measure of a fit by its place in the order of search, which is decision 2 above, depends on the size of the library in both directions.

## The effect of naming

`make naming` runs the same three ladders with the fit measured the other way: by the code of its term (`codec.lisp`), in which each operator costs the bits to name one of the operators in scope. Nothing else differs. The switch is `*price-by-names*`, and it is off by default.

| Distractors | Measure of a fit | Sound | Not determined | Unsolved | Impostors |
|--:|:--|--:|--:|--:|--:|
| 0 | its place in the search | 12 | 4 | 0 | 0 |
| 0 | the price of its names | 8 | 8 | 0 | 0 |
| 20 | its place in the search | 10 | 3 | 3 | 0 |
| 20 | the price of its names | 7 | 6 | 3 | 0 |
| 40 | its place in the search | 9 | 3 | 3 | 1 |
| 40 | the price of its names | 7 | 6 | 3 | 0 |

- **Pricing by names removes the impostor.** `(count-pos (tail x1))` costs more bits than the three outputs it explains, whatever its place in the search.
- **It is steady as the library grows.** A name costs one more bit each time the names in scope double. The margin of `positions` goes from 36 bits to 30 between no distractors and 40, and that of `len-all` from 3 to 2. By place, the margin of `filter` falls from 43 bits to 10, and that of `sum-all` from 18 to 0.3, after which the spec is closed before its fold is reached.
- **It refuses four sound programs.** With no distractors `sum-all`, `prd-all`, `filter` and `map-adjacent` are reported as not determined, because each of their terms costs more bits than writing its few outputs out. `sum-all` has four rows: its fold costs 30 bits to write, and its four outputs cost 23. For `prd-all` it is 33 bits against 27, for `filter` 54 against 50, and for `map-adjacent` 117 against 62.

So neither measure is right as it stands. Place is lenient on a spec with few rows and unsteady as the library grows. The names, at a flat price, are steady and too dear for a short spec. The plan's price of a name (§6.4) is a code built from counts of use, in which a common name is cheap; that was not measured here, since nothing yet counts use.

## The Python library, posed as tasks

`make library` takes the 61 operators of `plan_v2c_audit/verify-quotients/seqlib.py`, on which the experiments on words and verb tables ran (§8.7), and poses each to the kernel as a task: rows of inputs and output, 100 million cells, and 200 held-out rows to score the program. The kernel is not shown the Python definitions. A task has ten rows, or more where ten do not determine it: the number is set by the rule described under "Whether a task's rows suffice" below, at a margin of 12 bits, and 7 of the 61 tasks are given more than ten.

| Schedule | Answered | Sound on every held-out row | Impostors | Seconds |
|:--|--:|--:|--:|--:|
| Each task alone, from the primitives | 46 | 46 | 0 | 29 |
| A ladder, in the library's order | 40 | 40 | 0 | 70 |
| In passes | 51 | 51 | 0 | 81 |

- **Alone, the kernel finds 46 of the 61.**
- **As a ladder it does worse**: 40. Every function it solves widens the search of the tasks after it, which is the effect of distractors again. When every task had ten rows the ladder also returned one impostor, for `take3`; with the rows set by the rule it returns none.
- **In passes it finds 51, all sound.** The first pass is each task alone. Each later pass takes the tasks still without an answer, with everything found so far in scope, and the schedule stops when a pass finds nothing. The second pass finds five functions as compositions of others, among them `(last (running_max x0))` for the largest element and `(zip_sub x0 (neg_all x1))` for the sum of two sequences. The third finds none.
- **Ten are not found**: `half_all`, `map_adj_min`, `map_adj_max`, `zip_min`, `zip_max`, `sort`, `sort_desc`, `concat`, `dedup_adj` and `count_distinct`. Sorting needs the self-call row, and a minimum of neighbours needs a conditional under a tabulate; both are in the list of what is not built. The others were not examined.

The 51 are written to `gates/results/library.sexp` with the origin `:found`, and reading the file back defines the same functions. None is written by hand.

## Why ten operators are not found

`make unfound` takes the ten in turn. For each it checks a reference program written in the kernel's own language (by hand, for this diagnosis only), reads what the search held, and changes one thing at a time. Every reference fits its rows and all 200 held-out rows, so the language can say all ten.

| Operator | What blocks it | What was measured |
|:--|:--|:--|
| `half_all` | The constant 2 is not in scope. Only 0 and 1 are, so halving with rounding down is a step of 11 nodes. | With 2 in scope it is found at 17 million cells, sound, as `(scan 0 (lambda (v0 v1) (/ (- v1 (mod v1 2)) 2)) x0)`. |
| `map_adj_min`, `map_adj_max`, `zip_min`, `zip_max` | The size-order rule. The right conditional is found at 2 to 9 million cells and held. It has 14 to 18 nodes, and the enumeration that must rule out every smaller term reaches 9 to 11. | With `min` or `max` as the only library function in scope, all four are found in under half a second, sound, with no conditional. With all 51 found functions in scope `map_adj_min` is unsolved at 400 million cells. |
| `concat` | The size-order rule again. The conditional on the position is found at 2.5 million cells and held. | At a billion cells it is solved, sound, at 541 million, once the enumeration reaches a smaller term with `try` in place of the conditional. |
| `sort`, `sort_desc` | Out of reach. Without recursion the smallest program found by hand has 41 nodes. | No change helped. Of the ten rows of `sort`, one has its tail among the other rows, so a self-call would have a known value on one row in ten. |
| `dedup_adj` | Two things. Its rows hardly show it: nine of the ten come out unchanged, and the kernel reports it as not determined, correctly. And on rows with duplicates the predicate that says which positions survive has no wanted column, because the output is not aligned to the input. | On rows with the values 0, 1 and 2 it is unsolved. Given the surviving positions as the output, the predicate is found at 84 million cells, sound on 200 of 200, and then held under the size-order rule. |
| `count_distinct` | Its rows mostly equal the length. The answer is a count of first occurrences, one `where` inside another, and no row of the table builds that. | On rows with duplicates it is unsolved. |

Three things follow.

- **Six of the ten are blocked by two rules of this kernel, not by the lack of guidance.** One is the choice of constants. The other is the size-order rule, which cannot confirm a conditional of more than 13 nodes however much evidence there is for it, since the enumeration stops at 12.
- **Switching the size-order rule off is not the remedy.** With it off (`*use-size-order*`), the five conditionals above are returned and four are sound, and `half_all`, `zip_min`, `dedup_adj` and `count_distinct` return programs that fail held-out. The margin of evidence does not tell the two kinds apart: a wrong `half_all` has 126 bits and the right predicate for `dedup_adj` has 4.
- **The inverse row plays no part.** With it on or off the same 46 of the 61 are found alone; it adds 3% to the work. What does the work of an inverse is the splitting: a tabulate into a length and an element, a scan into its step. Where a construct has no such split, as selection has none without the alignment, the problem below it has no wanted column, and nothing that reads a wanted column (near misses, conditionals, the dependency test) can act.

## Enumeration by cost

The size of a term is a cost: the sum of the prices of its nodes, held as a double-float. Every node costs one unless a price says otherwise. An operator has a price by its name in `*prices*`, and a constant in `*constants*`. A bank enumerates level by level in order of cost. A level is a cost that some term can have: the price of an operator and the costs of its arguments, which lie at lower levels and are complete. With every price one the levels are the sizes 1, 2, 3 and so on, and the enumeration is the one there was before: the ladder gives the same verdicts, and the same work to within 2,115 cells in 357 million.

- **Sums are exact.** A price is snapped to a grid of 2^-20 of a node when it is given (`as-cost`). Every cost is then a binary fraction, and sums and differences of such numbers are exact in floating point. Two ways of reaching one cost reach the same number, so a level does not split by rounding, and the size-order rule stays exact under any prices: the enumeration that rules terms out goes in the same order as the sizes the rule compares.
- **The graph size is still not exact.** The graph size of a term is not a sum over its parts, because two arguments that share a sub-term cost less together than apart. Enumeration by a cost that adds up cannot follow it. A repeated part gets a price that adds up only when it has a name.
- **The scheduler goes by cost too.** A route is given the next step when it predicts the cheapest one. For the enumeration of a bank the prediction used to be drawn from the cost of its last two levels. It is now exact: the candidates of the next level are counted from the classes already in the bank, and each costs one cell for each row. On the ladder this changed no verdict and took a third off the work, 238 million cells where there were 358 million. It also reaches both `map-adjacent` and `seq-corr` within 100 million cells for each spec, which the earlier scheduler did not.
- **Route bounds use the prices.** Where a route bounds what it may still find, it adds the prices of the nodes of its construct, so an operator may have a price other than one. No search has been run with one yet.
- **Still by level.** The search for a conditional runs after every level. With a fractional price there are more levels, and it runs more often. Its share of the time was 1% in the one profile taken, so it was left.
- **Time.** The change to enumeration by cost could not be timed well, because the machine was in use. Back to back, one enumeration-heavy task took 2.8 to 3.2 seconds before and 2.9 to 3.4 after.

The figures in the sections below on distractors, naming, the size of a conditional, alignment, energy and the ten unfound operators were measured before the scheduler changed. Their counts of cells would differ now; they were not run again.

## Four follow-ups on the ten

**What a constant counts for** (`make constants`). With 2 in scope beside 0 and 1, each one node, `half_all` is found, and a special case on the number 2 becomes smaller than the right program. So a constant can now count for more than one node (`*constants*`, an entry `(value . size)`). It enters a search when the enumeration reaches its size, after everything smaller, in the order of the zigzag code of the integers. Because the price is added in like any node, the size-order rule stays exact under it. The figures are on the task file as the row rule below now makes it.

| Constants in scope | Ladder: sound | Ladder: cells | Library alone: sound | Library alone: impostors | `half_all` |
|:--|--:|--:|--:|--:|:--|
| 0 and 1, one node each (the default) | 12 | 238 million | 46 | 0 | unsolved |
| 0, 1 and 2, one node each | 12 | 422 million | 46 | 2 | found |
| 0, 1 at one node; -1, 2 at one and a half | 12 | 370 million | 45 | 2 | found |
| 0, 1 at one node; -1, 2 at two | 11 | 278 million | 45 | 1 | unsolved |
| the same, and -2, 3 at three | 11 | 285 million | 45 | 1 | unsolved |

The dearer the constant, the less it costs the ladder (77% more work at one node, 55% at one and a half, 17% at two) and the fewer impostors it brings; and at two nodes `half_all` is no longer reached within its 100 million cells. One impostor stays at every price: `running_min` starts its scan from `(+ 2 (length x0))`, which is at least the first element in every row it is shown. At two nodes `map-adjacent` on the ladder goes from sound to reported as not determined, because a rival of the same size then exists for its length. The default is unchanged.

A price of one and a half first made the search much worse than either whole-number price (38 library tasks sound against 46). The cause was in the scheduler, which predicted the cost of the next level from the last two and assumed steady growth; a thin level between two full ones threw it. It now counts the candidates of the next level exactly (see "Enumeration by cost"), and the half-node price falls between its neighbours, as the table shows.

**The size of a conditional** (`make sizes`). The size-order rule has counted a conditional's nodes as a tree. But a term is stored once, so `(if (< a b) a b)` is four nodes beyond `a` and `b` as a tree and two as a graph, since `a` and `b` each occur twice. And one evaluation of a conditional runs one branch. `*size-measure*` chooses how a held conditional is sized: `:tree`, `:dag` (distinct sub-terms), or `:path` (the distinct sub-terms one evaluation computes).

| | `:tree` | `:dag` | `:path` |
|:--|--:|--:|--:|
| Cells to accept `(if (< x0 0) (- 0 x0) x0)` | 49,281 | 1,359 | 1,359 |
| Cells to accept `(if (< x0 x1) (- x1 x0) (- x0 x1))` | 9,893,801 | 46,318 | 5,290 |
| Ladder of X3: sound, impostors | 12, 0 | 12, 0 | 12, 0 |
| Library, each alone: sound | 46 | 48 | 48 |
| Library, each alone: impostors | 0 | 1 | 3 |

Sized as a graph, the five operators that the rule withheld are all found and sound: `map_adj_min`, `map_adj_max`, `zip_min`, `zip_max` and `concat`. Three are lost. `take3` returns a length that is wrong for an input of two elements, and none of its ten rows has two elements. `running_max` and `running_min` become unsolved, because their step is accepted sooner and the search then finds no start for it. Sized by the path, two more impostors appear. The enumeration that rules terms out still goes by tree size, so with either new size the rule is a judgement and no longer exact: a term with much sharing can be smaller than the held one by the new size and larger as a tree than anything enumerated. The default is `:tree`.

**Selection with the output aligned to the input** (`make alignment`, on by default, `*use-alignment*`). Selection has no inverse that is a function: where a value repeats, several sets of positions give the same output. The selection row had avoided the question by checking each candidate predicate forward, which left the predicate without a wanted column. The new route takes the leftmost alignment, which is a rule about the container, and so gives the predicate a wanted column. It is about forty lines and uses nothing of `reorient.lisp`. On the ladder and the library no verdict changes; `filter` takes 61,872 cells where it took 242,211, and `filter_pos` 86,206 where it took 1,157,011. On `dedup_adj` posed with equal neighbours, the right predicate is now found, at 85 million cells, and is then held: it is a conditional of 22 nodes as a tree and 13 as a graph, and the enumeration reached 11. A search over all the alignments, for a function whose short description is not the leftmost one, is the search for a map between position spaces of §5.9 and experiment X9, and is not built.

**Whether a task's rows suffice** (`make sufficiency`, which `make tasks` runs). A benchmark task has a known truth, so the question can be put before any search: is the truth a shorter description of the outputs than the best description without it, and by how many bits? The truth is a program in the kernel's language (`gates/references.sexp`: the kernel's own program for the 51 it finds, and one written by hand for the other ten). The best description without it is the outputs written out, or a term of up to three nodes with its corrections. A margin of 12 bits is one false positive in about four thousand.

The task file is now made by this rule. Each task keeps its first ten rows, and is given further rows, drawn as the held-out rows are, until the margin is reached. 54 of the 61 keep ten rows. Seven are given more: `dedup_adj` 19, `head` 27, `count_distinct` 33, `abs` 16, `filter_even` 12, `map_adj_max` 11 and `take_n` 11. With them `dedup_adj` and `count_distinct` are no longer reported as not determined: they are unsolved, which is the accurate verdict. The first version of the rule drew the further rows as the given rows were drawn, with two to five elements, and `head` never reached the margin: only an empty sequence tells it from `(at x0 0)`, and no further row was empty. So the further rows are drawn from the whole distribution.

That rule does not see a wrong program that is as short as the truth and that the rows happen not to exclude. So the generator has a second clause. A variant of the truth is the truth with one occurrence of one sub-term replaced by a parameter of the task or by a small constant. Every variant that is a different function, as far as all the rows drawn can show, must be contradicted by some given row. With both clauses 13 of the 61 tasks are given more than ten rows, 690 rows in all where there were 610. On that file the library gives the same counts as before: 46 alone, 40 as a ladder, 51 in passes, with no impostor in any of the three. The clause closes the cases it describes and no others. The length of `take3` under the graph size is a different program from the truth and not a variant of it, and it is still returned; and with 2 in scope `running_min` now starts from `(+ 2 (length x0))`, which is not a constant. The general form of the clause is to test the rows against the programs that searches return, and that makes the benchmark depend on the kernel that is being measured.

**Energy as a price** (`make energy`). On hardware an operation costs by the length of its operands, so a large constant costs more than a small one, a multiplication more than an addition, and an access by the bits of its address. The evaluator has a meter for that (`eval.lisp`, the bit-cost model). The test is direct: each wrong program that a search of this kernel returned or held, beside the truth of its task, both fitting every given row, under four measures. A measure prefers the truth when it gives the truth the smaller number.

| Measure | Prefers the truth, of 10 pairs (ten rows each) | Of the 6 pairs that still fit under the row rule |
|:--|--:|--:|
| nodes, as a tree | 6 | 6 |
| distinct sub-terms (graph) | 9 | 6 |
| bits of the term's code, constants by zigzag length | 6 | 6 |
| energy, summed over the given rows | 3 | 1 |

Energy prefers the wrong program in most pairs, because a program that fits by a special case does less work than the truth: the largest element is a scan in the truth and two accesses in the wrong program (584 against 445). For the constants in question the difference is within 4% either way, since 2 and 4 are two or three bits. So energy is ruled out as the order in which a fit is accepted, on these pairs. It was not tried as the order of search, or as a tie-break between programs of one description length. The graph size does best of the four here, as a way to choose between two fits; that is a different use from the size-order rule above, where it broke exactness.

A search of the literature (done by a delegated agent; its unverified items are left out) found the pieces and not the combination. The bit-length cost of an operation is the logarithmic cost criterion of the random-access machine (Cook and Reckhow, 1973), which is a model for analysing algorithms. Constants are priced by magnitude, as description length, in symbolic regression (AI Feynman 2.0, Udrescu et al., 2020; Exhaustive Symbolic Regression, Bartlett et al., 2024). Evaluation cost selects among programs that fit in Metaopt (Cropper and Muggleton, 2019), which counts resolution steps and is not value-aware. Cost that depends on bit width, with a shared sub-expression paid for once, is used to choose among equivalent circuits (ROVER, Coward et al., 2024), and superoptimizers price by latency, bytes or measured energy (STOKE, 2013; GOA, 2014; GASOL, 2022); there the programs are equivalent, so overfitting does not arise. Time enters a prior in Levin search and the Speed Prior (Schmidhuber, 2002). Not found: an inductive program search that uses the bit-length cost of evaluation as its prior or objective, or an experiment that compares an energy or runtime prior with description length on generalization.

## The composition battery

`gates/make-tasks.py` also writes 1,200 composition tasks to `gates/results/tasks/battery.sexp`: 400 each made from 2, 3 and 4 operators of the Python library over the inputs `xs` and `ys`, drawn as the Python experiments drew theirs, with 8 rows and 100 held-out rows each. Of the 1,200, 679 were made only with operators that the kernel found.

`gates/battery.lisp` runs plain search on the first tasks of the file, with the 51 found functions in scope. This is arm 1 of experiment X4. On the first 60, at 50 million cells each:

| Tasks | Count | Sound | Impostors | Unsolved | Seconds |
|:--|--:|--:|--:|--:|--:|
| All | 60 | 31 | 3 | 26 | 37 |
| Every operator the task was made with was found | 37 | 28 | 0 | 9 | 16 |
| Some operator was not found | 23 | 3 | 3 | 17 | 21 |

All three impostors are on tasks made with an operator that is not in scope, where no right answer of that shape exists and a long search finds something else that fits eight rows. Tasks made with 2 operators are mostly solved (15 of 20); with 3 and 4 operators, 16 of 40.

## Defects that the later measurements found

Each of these was in the kernel when the three gates first passed, and none changed a gate's verdict. Each has a test now.

- **The scan row accepted a start that has no value on the empty row.** `scan` is strict in its start, so the program had no value there either. The check at the root caught it and reported the task as unverified. Found by the running-maximum task of `make rows`.
- **A conditional larger than the search can confirm was accepted.** The plain enumeration stops at twelve nodes. A conditional of 22 nodes that fitted every row was accepted when the enumeration reached that limit, though terms of 13 to 21 nodes had not been ruled out, and it was right on 108 of 200 held-out inputs. Such a term now stays held and the task ends unsolved. Found by the same task with the scan row switched off. No gate run had accepted a conditional.
- **A search saw what an earlier search in the same process had defined** (decision 9). It made the work of `map-adjacent` 3% larger in every run of the ladder after the first, so the ablation figures of the earlier `x3.txt` were each too high by under 1%.
- **Evaluation by column had no fuel limit** (decision 8). Found by the first run with distractors in scope, which exhausted the heap.
- **Every aggregate route enumerated its own copy of the same bank.** For a task that wants an integer there is one aggregate route for each library function that takes a sequence to an integer and each sequence in scope: sixteen of them with the 51 found functions in scope. They differ only in that function. Each made its own space of positions, so each had its own bank, and the same element terms were enumerated sixteen times over. The plan's rule is one bank for each space and set of leaves (§7.2). The routes of one sequence now share one space. Found by tracing a task of experiment X4, where these routes were taking three quarters of the cells. On the ladder it changed no verdict and took the work from 238 to 211 million cells. On the held-out tasks of X4 the plain arm went from 260 sound and 4,726 million cells to 276 sound and 4,017 million.
- **The rival check tried a program with a variable that was not bound.** An alternate of a term is recorded in the bank where it was seen, and a term is one object in every bank, so a bound variable could be given another problem's bound variable as its alternate. Found by the task `shift1` of the library, which stopped the run with an error.

## The outside audit of 2 December 2026

You had the kernel audited from outside, as it stood when X4 was measured (`../plan_v2c_x4_audit.md`). This section records what was done with the audit's list of defects. Each claim was run or read before it was acted on. The plain errors are mended, each with a test. The claims that need a decision are listed for you and nothing was done about them. What the audit says about scope, the benchmark and the architecture (its sections 1, 3, 4.3, 5 and 6) is not answered here: it belongs with the four decisions on X4 that are still open.

The tests are in `tests/audit.lisp`. Of its 21 tests, 19 fail on the kernel as it stood at the audit (`git show acdef21:v2`). The other two cover defects that the section above lists as mended earlier, under the words "each has a test now": two of the six had none.

**Mended: what a search returns.**

- *A held term could be accepted with no confirmation at all.* The first fit is held while routes that could still find a smaller term go on, until confirming has cost as much as finding (decision 4). The limit was worked out when the term was offered, from the work spent before the step that found it, and the cost of that step was added afterwards. The limit was therefore often passed within the same step. On the first 160 tasks of the battery, the limit had already been passed at the end of the step that found the term for 26 of the 149 accepted programs. The limit is now set after the step that finds the term, and the work of setting up the routes counts as part of finding. On the ladder this is what takes `seq-corr` from 115 to 157 million cells and gives `shift-seq` a smaller program (gate X3, above). On the battery it changes no verdict and under 1% of the cells of any arm. The likely reason, which I did not isolate, is that nearly every answer there comes from the leaf route in order of size, so it is accepted because no route could still find a smaller term and not because the limit ran out.
- *Rows held back did not change the verdict.* With `hold-back`, the search is repeated with each row left out, and a program that does not predict the row it was not shown means that the rows do not determine the answer. The status was worked out before those searches were made, so such a task was still returned as solved. Each of those searches also added to the counters of the search before it.
- *The look-ahead from a held conditional miscounted.* It asks what is the least cost at which a term of the wanted type could still appear. It counted every operator as costing 1 whatever its price, left out a type that some operator gives and no class of the bank has yet, and was worked out once and not again as levels were added.
- *A conditional was passed over on a fixed guess at its size.* The split that builds `(if g a b)` assumed that everything but one branch costs at least 5. It is now the price of `if` and the smallest guard and branch that the bank holds.
- *A constant factor was proposed when `*` was not among the operators of the search.* The decode row could return `(* m c)` under a grammar without `*`.
- *The reads of verb tables were charged after the step that made them,* so a task could run past its budget: up to 54.4 million cells on a budget of 50 million in arm 6. They are charged as they are made, and enumeration stops at its budget whatever else charges the ledger while it runs. A step can still end a little past the budget, by the size of the smallest piece of work that cannot be divided.

**Mended: the store, the values and the evaluator.**

- *A class was looked up by its column alone.* Two terms of different types whose columns hold the same cells fell into one class: two empty sequences of different element types, or an integer and a field element. A class is now found by its type and its column.
- *A sub-space took a row whose guard had no value.* The rows where a guard is true were taken to be the rows where its cell is anything but false, and a fault is neither. `if` already treated a fault as no value; the two now agree.
- *Two function values that hold equal sequences were not equal as cells,* and did not hash alike, because the host compares sequences by identity. The same held for a pending call.
- *An operator of no arguments, or of four or more, stopped evaluation by column with an error.*
- *An element taken at an index that is itself a fault stopped with an error.* The element is now that fault.
- *`if` and `try` lost their laziness when passed as function values:* every argument was evaluated first, so a fault in the branch not taken became the result.
- *A constant sequence of Booleans, or of sequences, did not read back as it was written.*
- *Defining a function again under one signature dropped every definition of that name,* so a term built on another signature of the name was no longer the same object as its twin built afterwards.

**Mended: laws, solvers, certificates and the code.**

- *Laws that follow from nothing kept were dropped.* A collision was counted as an instance of a known law whenever some kept law rewrote its later side, which is not enough. On GF(3), `x1 + x1 + x1 = x0 + x0 + x0` has a later side that associativity rewrites, and it follows from no law about one variable. At four leaves, 14 of the 708 collisions that were dropped did not follow from the laws kept. A collision is now dropped only when the kept laws take its two sides to one term, each law is kept between the normal forms of its sides, and a law that gives no rewrite rule, because neither side has every variable of the other, is matched directly. On the five banks of gate X1 every collision now follows from the laws kept: at four leaves, 47 laws for 755 collisions. The audit gives another mechanism for this defect, which does not occur; see below.
- *A computation that ran out of fuel was taken as a result.* Certification of an equation counted two sides that were both cut off as equal, and one side cut off beside one that was not as a refutation. So did the fuzzing of a law. Such a row now decides nothing, and an equation with such rows and no refutation is *undecided*: it keeps the grade it had.
- *The integers modulo a number that is not prime were accepted as a field.* Division there is wrong, since not every element has an inverse. `(gf 4)` is now an error.
- *A solver was certified without its claim of uniqueness.* A solver with a uniqueness guard claims that, where the guard holds, the answer is the only one. The certificate was given when the answer was a solution, whether or not it was the only one.
- *A solver was graded as tested when its guard had held on no made-up row.* The fuzzing of a solver also cannot show that the answer is a solution where the guard holds, because the guard is built as that very check; its docstring now says so, and gate X2 has a check that does not share this (see below).
- *The code of a term counted definitions that were not in scope,* so a name cost one bit more for ever after any task had defined a function of that name. And a function constant was decoded without a check that its result has the type the code asks for.
- *Staged work could be charged twice under a work limit.* `pay-debt` charged what the limit allowed, was then cut off, and left the whole debt owing. Nothing in the kernel runs under a work limit today, so no measurement was affected.
- *A library file was read with the reader free to evaluate forms in it.* It is read as data now, and so are the baseline and task files.

**Mended: the gate scripts.**

- *No gate reported failure to its caller.* Each of `x1.lisp`, `x2.lisp` and `x3.lisp` now exits with a code other than 0 when its gate does not pass, so `make gates` stops at the first that fails. X4 has no verdict in its script: its gate compares runs made in separate processes.
- *X2's verdict looked only at the answer terms and guards.* It now also requires that all sixteen field solvers are certified with their uniqueness claim and that the eight integer solvers pass their fuzzing with the guard holding on some row. A third check is new. The fuzzing makes each result from a value of the unknown, so every row it tries has a solution. The new check takes every known value from -6 to 6 and every result from -12 to 12, whether or not any value of the unknown gives that result, searches the unknown from -80 to 80 for every solution, and compares. All eight solvers are sound and unique there.
- *Two of the five conditional tasks of X3's part 4 were one task.* `larger` and `clamp-low` were the same function on the same rows. `clamp-low` is replaced by `shortfall`, `(if (< x0 x1) (- x1 x0) 0)`. X3's summary now prints the count of sound programs alone beside the count on your reading.
- *X1's summary gave the cells that pruning saves and not the time it costs,* and the time in its body was compared with an arm that collected laws too. Both times are now given, against classes alone. Its reading of the memory kept came out negative at four leaves, because the table of terms still held room from the sections before. Before each reading the table is now rebuilt and the garbage is collected, and a third bound is measured: a class takes 796, 618 and 593 bytes at four, five and six leaves.
- *`make x4-all`* runs all ten arms of X4, so that the table below can be made again from one command.
- *The filtering arm's count of answers that the tables excluded ran high once confirmation was mended.* The arm counts an answer that the enumeration of a level finds after that level was compared ahead, on the reasoning that the tables must have excluded it from the comparison. With a held term now really confirmed, the same count also took in an answer that the comparison had found, that the problem was holding, and that the enumeration then met again. The arm printed 10 where it had printed 7. Read task by task, the three new ones were all of that kind, and the seven others are the same seven tasks as before the audit. The count now passes over a term that the problem already holds, and the arm prints 7 again. No search changes with this. It has no test of its own: it was checked by running the arm. `gates/results/x4-all.txt` was written before it and still shows 10.

**What the fixes changed in the measurements.**

| Measurement | Before the audit | After the fixes |
|:--|:--|:--|
| Tests | 41 | 62 |
| X1, X2, X3 | pass | pass, and each now says so in its exit code |
| X3, the ladder | 12 sound, 4 underdetermined, 140 million cells | the same sixteen verdicts, 181 million cells |
| X4, arm 1 (plain) | 276 sound, 5 impostors, 4,017 million cells | the same, to the task |
| X4, arm 2 (early comparison) | 299 sound, 6 impostors, 1,921 million | 299, 6, 1,920 million |
| X4, arm 6 (passes by type and tables) | 304 sound, 6 impostors, 1,697 million | 304, 6, 1,687 million |
| X4, the most a task ran past its budget of 50 million | 4.4 million cells | 0.5 million |
| The 61 library tasks | 51 found, all sound | 52 found, all sound |

The last row is a check and not a change to X4. `make library` was run again with the kernel as mended. It finds the 51 functions it found before and `concat` as well, and all 52 are sound on every held-out row. Five functions come out as another program. In four of them, `init` and the three `map_adj` functions, the earlier program took its length from `(fold 0 (lambda (v0 v1) (- (length x0) 1)) x0)`, a term that was accepted before the leaf route had been allowed to look for a smaller one. Which fix lets `concat` be found was not isolated, and the earlier file was made before the early comparison too, so not all of the difference is the audit's. X4, `make ceiling` and `make anatomy` were all run with the earlier file of 51, which is still `gates/results/library.sexp`; the new one is beside it as `library-after-audit.sexp`. Whether X4 should move to the new file is yours to say: it would add the battery tasks made with `concat` to the 679 that are scored.

**Confirmed, and left for your decision.** Each of these is real, and each needs a choice that is yours, so nothing was changed.

1. *A rival of the answer's own size can be missed, and the early comparison misses more of them.* On `task-0091` of the battery the search without the early comparison reports that the rows do not decide between `(odds_idx (filter_odd (shift1 xs)))` and `(odds_idx (filter_odd (tail xs)))`. With the early comparison it returns the first, which is right on 67 of 100 held-out rows, and names no rival. The arms with the early comparison have six impostors where the plain arm has five. They solve one of the plain arm's five (`task-0484`), and they have two that it does not: this one, and `task-0076`, which the plain arm leaves unsolved at its full budget. The cause is older than the early comparison. A rival is recorded only when a term of a class's own size falls into that class while its level is being stored (decision 5), and only the first two such terms are kept for a class. The search stops at the first fit, so the rest of the answer's level is stored only if something else goes on enumerating the same bank. On this task something did: the `tabulate` route's problem for the length shares the root's bank. With the early comparison the answer is found before its level is stored, and nothing stores it. Three courses are open. Leave it. Or, after a fit, go on comparing the candidates of that level that can be compared without storing anything new, and keep any further fits as rivals; that costs at most the rest of one comparison pass, and it does not reach the candidates whose arguments are not yet stored. Or store the whole level of every answer, which gives back most of what the early comparison saves. I would take the second, and have not measured it.
2. *The count for X3.* The script counts every report of underdetermination as correct, which is your reading. On the audit's strict reading only `foldl` is underdetermined in fact, which makes 13 of 16, or 14 if `argmax-corr` with its three rows is granted. `seq-corr` is the clear case. The audit reports that v1 and the prototype solve it from the same rows, and that the kernel misses it because the aggregate route reads only `(length xs)` for the length, where this spec needs the smaller of two lengths. I read the route's code as the audit does, and did not run v1 or the prototype on the spec.
3. *Routes narrower than the plan's table.* The aggregate route as just said. The inverse row takes solvers of two-argument operators only, and only from classes of the target's type. The `where` route takes `(length xs)` for its count and never an integer parameter. The fold route tries starts of one node only, and tells step functions apart on at most eight values of the accumulator. `gather`, and so selection, is over sequences of integers only. The tuple route makes pairs only. The split for a conditional finds a guard only when some class has exactly the needed mask.
4. *Three places where one route decides for the others.* The route that reorients a requirement onto the columns that determine it (decision 3) is taken alone when the rows support it, and its first enumeration is outside the budget. The tuple route marks its whole problem as undetermined when one slot is. And an aggregate route's candidates count toward the tries of the problem that owns it, so with many library functions in scope the evidence rule can stop a problem sooner (decision 2 as built; the audit counts it a defect).
5. *The index route keeps the look-ahead off* for its problem's bank, because its check has no target column. That costs work and no answer.
6. *The order on terms rests on the order in which terms were made.* Where two terms of one size differ in a variable, a constant or an operator, `term<` compares their serial numbers. Which side of a law is the later one can therefore depend on what the process did before. This was measured: one bank (x0 and x1 over GF(3), `+` and `*`, to five nodes) keeps 9 laws when x0 is made before x1, and 7 when x1 is made first. Within a gate the variables are always made in the same order, so the gates' counts repeat from run to run. An order by name would be stable, and may move some of X1's counts of laws.
7. *A certificate on a library function does not lapse when a function it calls is defined again.* As built this is not false: a function keeps the definitions it was built on, so it still computes what was certified. But its printed program then names a function that no longer means what it meant there. Either the function should be bound again to the new definition, and its certificates lapse, or the old binding should be visible.
8. *`/` truncates and `mod` floors,* as in v1, so `a = b * (a / b) + (a mod b)` fails for a negative `a`. Python's division floors. Whether `half_all` of the Python library is unfound for this reason was not checked.
9. *The benchmark.* `gates/sufficiency.lisp` decides how many rows a library task gets by looking for rivals of the truth among variants of the kernel's own reference programs, and uses the held-out rows to judge whether a rival differs from the truth. X4 is run on the composition battery and not on X3's tasks with distractors, has no task that needs a function never used before, and its arm 4 counts the functions of programs that were wrong or not accepted. These were known choices; the audit asks for them to be revisited.
10. *The larger matters:* `decode` as a primitive that adds sequences in one node, prices as part of a term's identity, the process-wide tables that make the kernel not re-entrant, the size of `synth.lisp`, and the audit's new section 6 on reflection. They are the audit's own four decisions.

**Not as the audit states it.**

- *The law defect has another cause than the one given.* The audit says that laws are lost whenever the order puts a new term before its class's term. That was measured: on the five banks of X1 it does not happen once. The laws were lost for the reason given under "mended" above.
- *The early comparison does not blind the rival check.* The rival check never did look through the answer's level; see the first item above.
- *`sufficiency.lisp` does not put held-out rows into the rows a task is given.* It uses them to judge rivals, as said above. The number of rows a task gets does depend on them.
- *`substitute-term` cannot capture a variable at any place it is called from,* because bound variables are named by their depth.
- *Two problems that share a bank do not corrupt each other's passes* as far as I can reason it through: I found no case in which a class is lost or an answer changes. Whether the sharing wastes work was not measured.
- *The stale result files were not checked in.* `gates/results/` is not under git. The audit is right that four files there were older than this file's table and disagreed with it. Those four, and the other X4 files of earlier rounds, are now in `gates/results/earlier/`. They were moved and not deleted. Every X4 file that is left beside them is from the runs of 2 December.

## Experiment X4, as far as it is built

X4 asks whether a vocabulary pays inside the kernel (plan §11.2). The tasks are the composition battery, and in scope are the 51 functions the kernel found for itself: a task uses two to four of them and the rest are distractors. Only the 679 tasks made with operators the kernel found are scored, so that every task has an answer in scope. They are split in two by their place in the file: 340 for whatever an arm learns from solved tasks, and 339 held out, on which the arms are compared. The budget is 50 million cells for each task. `gates/x4.lisp` runs the arms and writes one line for each task to `gates/results/x4-ARM.txt`.

Ten arms are built. `sbcl --script gates/x4.lisp ARM ...` runs any of them, and `make x4` runs the three that the gate compares: plain, early and tentative, each in an SBCL process of its own.

| Arm, on the 339 held-out tasks | Sound | Impostors | Unsolved | Cells | Seconds |
|:--|--:|--:|--:|--:|--:|
| Plain: no guidance (arm 1) | 276 | 5 | 50 | 4,017 million | 120 |
| The library in a random order (two orders) | 275, 274 | 5, 10 | 52, 49 | 3,985, 3,952 million | 117, 116 |
| The library ordered by counts of past use (arm 4) | 272 | 10 | 50 | 4,010 million | 118 |
| Early comparison, a level at a time | 292 | 9 | 29 | 2,439 million | 70 |
| Early comparison, as early as it can be made (arm 2) | 299 | 6 | 24 | 1,920 million | 55 |
| A level at a time, candidates the verb tables admit compared first (arm 5) | 294 | 8 | 29 | 2,433 million | 81 |
| A level at a time, candidates the verb tables exclude not compared (arm 6, first form) | 292 | 8 | 31 | 2,746 million | 91 |
| Arm 2 with each level in passes, ranked by type (arm 3) | 301 | 6 | 22 | 1,701 million | 50 |
| Arm 2 with each level in passes, ranked by type and verb tables (arm 6, second form) | 304 | 6 | 20 | 1,687 million | 47 |
| Arm 6, second form, with the integer words that the plan's score chooses | 304 | 6 | 20 | 1,700 million | 47 |

The tasks not counted in a row were reported as not determined by their rows.

**The table is from the kernel as mended after the audit, and the audit fixes changed no verdict on this battery.** Every arm has the same counts of sound programs, impostors and unsolved tasks as last round, task for task, and its cells are within 1% of last round's. One to three tasks in an arm return another program of the same verdict. What did change is the budget: last round 21 to 52 tasks in an arm ended past their 50 million cells, by up to 4.4 million in arm 6; now at most five do, by at most 0.5 million.

**How the seconds were measured.** The seconds are those spent on the held-out tasks. The first nine rows are from one block of 25 minutes on 2 December: every arm once, each in an SBCL process of its own, one after another (`make x4-all`). Arm 2 and arm 6 were then run a second time and took 54.8 and 47.3 seconds, where they had taken 54.7 and 47.3, so the machine kept one pace through the block. Last round arms 2, 3 and 6 were each run four or five times, taking turns, and the runs of an arm agreed to within half a second; the medians were 53.8, 49.2 and 46.7 seconds, and the plain arm took 117.0. This round's seconds are 0.6 to 2.3% above last round's in every arm. That may be the day, or the fixes (a class is now looked up by its type as well as its column); I did not separate the two.

Two things were learned about the clock on 1 December, and both still hold.

- *The place of an arm within a process changes its seconds.* Arm 3 took 57.6 seconds as the first arm of a process and 51.2 as the third, with every cell the same.
- *The same run can take different times at different hours.* In runs made a quarter of an hour before the first block, each also in a process of its own, the plain arm took 135.8 seconds and arm 2 took 62.5, where in the first block they took 117.0 and 53.8, with every cell the same. I did not find the cause. Something else running on the machine at the time would explain it, and I did not check for that. Within the two blocks of that day, the runs of an arm agree to within half a second.

So two arms are compared by the clock only when their runs were made in one block, or in two blocks that an arm run in both shows to be alike.

On the 275 tasks that plain and arms 2, 3 and 6 all solve soundly, the cells as multiples of plain's are 0.250 for arm 2, 0.210 for arm 3 and 0.211 for arm 6.

**What each arm is.**

- *Plain.* The search without the early comparison (`*use-early-comparison*` set to `nil`). Until 1 December that was the search as it stood. The early comparison is on by default, at your ruling.
- *Order of the library.* A bank tries its operators in the order of the names it is given, so the order is a parameter. Counts are of how often each function is called in the programs returned on the 340 tasks kept for that.
- *Early comparison, a level at a time* (`*use-early-comparison*` set to `:level`). Before a level of a bank is enumerated and stored, each of its candidates of the wanted type is compared with the target one row at a time, stopping at the first row that differs. A candidate that matches every row is the answer. If none does, the level is then enumerated as usual. A level that has been compared in full and holds no answer is *cleared*: nothing of that cost can be the answer, so a larger term that is being held can be accepted, and the route can stop, without that level being enumerated.
- *Early comparison, as early as it can be made* (`*use-early-comparison*` set to `t`, the default). A candidate can be compared as soon as its arguments exist. A term of two parts, such as `(min (last xs) (head ys))`, takes its arguments from levels well below its own. So once a level has been cleared, the candidates of the level after it that take no argument from it are compared before it is enumerated. An answer found that way is still a smallest one, because every smaller term has been compared by then.
- *Passes, ranked by type* (`*defer-mode*` set to `:types`). This is what the plan's Python runs call "types only". A class of the level below the answer is of use to the answer only if one more operator can take it to the target, and for most such classes the type alone says that none can: when a sequence is wanted, no operator of one argument takes an integer to a sequence. So every candidate of a level is given a rank before it is evaluated: 0 when some operator takes its type on to the target's type in one step, and 1 otherwise. The first pass evaluates and stores the candidates of rank 0. The level above is then compared on the classes that are there. Only if that finds no answer does the next pass evaluate the candidates of rank 1, and the rest of the level above is compared after it.
- *The vocabulary* (`vocab.lisp`, `make vocabulary`). Nothing is listed by hand. The probe rows are what terms of up to two of the library's functions produce on made-up inputs: a bank over the library alone is enumerated on 96 made-up rows, and every candidate it evaluates is one function applied to the results of smaller terms, all read on one row. A candidate word is any term of up to five nodes over one value that gives the probe values two to eight labels. A word on sequences is scored by how far the labels of an operator's arguments tell the label of its result, averaged over the operators; the best six are taken, passing over a word that one already taken nearly determines. The six chosen here are `(/ 2 (length w))` (is the length 0, 1, 2 or more), `(/ (length w) 2)` (half the length), `(mod (at w 0) 2)` (the parity of the first element), `(= 1 (at w 1))`, `(mod (at w 1) 2)` and `(= 0 (at w 1))`. Each is then given an integer word, and how that word is chosen changed this round; see the experiment on integer words below. A verb table records, for one operator and one word, which labels of the result were seen for each combination of labels of the arguments. `length` is the kernel's own operator and can be the last step of a program, so it has tables too, made by running it on every value the probes showed. Building all of it takes 16 seconds and 581 million cells, once.
- *Passes, ranked by type and verb tables* (`*defer-mode*` set to `:labels`). This is the tentative pass of the plan (§7.2, step 2), acting on the level below the last. A candidate of a library function is judged before it is evaluated. Its own result is not known yet, but its operator's tables say which labels the result can have, given the labels of its arguments. The tables rule the candidate out when, for every operator that could come after it, there is a word and a row at which none of those labels was seen to give the label the target has there. There are three ranks: 0 for a candidate that the tables and the types allow, 1 for one that the types allow and the tables rule out, and 2 for one whose type no operator takes to the target's. Rank 1 comes before rank 2 because the tables can be wrong and the types cannot: if the answer needs a class that the tables ruled out, it is found after the second pass, with the third never made.
- *The label arms of the first form* (`*label-mode*`). They act on the last step only, inside the comparison made a level at a time. The filtering arm does not compare a candidate that the tables exclude, and a level that then shows no answer is enumerated in full, which is its fallback. The ordering arm compares the admitted candidates first and the excluded after.

**How the tentative pass differs from the plan's wording.** The plan describes rounds, each of which starts again from the leaves with a larger bound, in a working copy of the bank, under a reserve that keeps a quarter of the budget for a plain search in case the tables were wrong. The Python runs behind that wording kept no bank from one round to the next. The kernel keeps its bank, so the same idea takes a simpler form here. A candidate that the tables rule out is not dropped. Its rank is recorded, in one byte for each candidate of the level, and it is evaluated in a later pass of its level if the answer has not been found by then. Three things follow.

- *Nothing is evaluated twice.* The classes of the passes that are over stay in the bank, and each later pass adds to them. The level, while it is incomplete, is the working copy.
- *No answer can be lost to a wrong table entry*, so there is no reserve. A wrong entry costs time and nothing else: the answer is found after a later pass and not after the first.
- *The answer is still a smallest one.* A level is compared in full before the next is begun, so when an answer is found between two passes of the level below it, every smaller term has been compared and has failed.

Every candidate that is evaluated, in any pass, is checked as a near miss, as before. A candidate that is put off is checked when its pass evaluates it.

**Any number of passes, and why they stay inside a level.** Last round a level had two passes. You asked why not a full enumeration in order of priority, with no bound on the passes. Inside a level that is now what the store does. A bank's `defer` function gives each candidate a rank, and the level is gone through once for each rank that was given, in ascending order (`store.lisp`, `enumerate`). Two passes are the case of a function that answers 0 or 1. After each pass the level above is compared on the classes that the pass added and on nothing else: the comparison reads a window of class ids, so its cost goes with what the pass added and not with the number of passes (`window-blocks`). A rank is kept in one byte, so there can be up to 256.

Three kinds of work could be put in an order of priority, and they are not alike.

1. *The candidates of one level.* They all have the same cost, so any order gives the same classes with the same smallest terms. This is free, and it is what the ranks do.
2. *The comparisons with the target.* A candidate can be compared wherever its arguments are stored, whatever level it is on, because a comparison stores nothing. This is also free, and the early comparison already takes it as far as it goes: a level is compared before it is stored, and the part of the next level that needs nothing from it is compared before it is begun.
3. *What is stored, across levels.* This is not free, because two guarantees rest on storing in order of cost. The first is that a class's term is its smallest. If a candidate could wait past its own level, a larger term with the same column could be stored first; when the smaller one arrived, the class would have to be moved down to its true cost, and every candidate that had been counted with the larger cost would have to be found again at the smaller. The second is that an answer is a smallest one. That takes every cheaper candidate compared, and those comparisons need every class up to two levels below the answer stored, in whatever order. So a priority across levels could find an answer sooner, but could not accept it sooner, unless the rule of acceptance were loosened to trust the tables.

What limits the passes today is the judgement, not the mechanism. The tables answer one question about a candidate, whether one more operator can take it to the target, and the answer is yes or no. More ranks need a judgement with more grades. Two are at hand and neither is built: the counts that a verb table could keep beside each entry, which would grade a yes by how often it was seen, and a look two operators ahead, which the plan's Python runs found to rule out nothing (§7.2, step 2).

How much a finer order inside a level could save was measured, and it is little. `make anatomy` counts the cells of arm 6 by bank, level and pass. Of its 1,687 million cells on the held-out tasks, 44 million are spent in the first pass of the level below an answer, in the bank of the root problem. That is all that a perfect ranking, costing nothing, could take away: 2.6%.

**Where the cells go.** The same measurement shows what does cost. A problem is worked on by several *routes* at once (§7.2): the leaf route, which enumerates terms, and one route for each construct that applies, such as `tabulate`, `fold` or an aggregate. Each of those has sub-problems with banks of their own. The scheduler steps whichever route's next step is predicted to be cheapest. Every task of this battery is a composition of library functions, which the leaf route finds. This is where arm 6 spends its cells, by the route of the root problem:

| Route of the root problem | As it is | Leaf route only | Routes weighted by counts |
|:--|--:|--:|--:|
| Leaf | 540 million | 996 million | 985 million |
| `tabulate` | 881 million | | 56 million |
| Aggregates | 172 million | | 3 million |
| `fold` | 71 million | | 23 million |
| `scan`, selection and the rest | 23 million | | 8 million |
| All | 1,687 million | 996 million | 1,075 million |
| Tasks solved soundly | 304 | 316 | 316 |
| Tasks unsolved | 20 | 8 | 8 |

So two thirds of the cells go to routes that give the answer to almost none of these tasks, and half to `tabulate` alone. On the 20 tasks that stay unsolved, the leaf route gets 250 of 1,000 million cells; the rest goes to the other routes, and the leaf route never reaches the level where the answer is.

The second column is the same search with the root problem given its leaf route only. It is what a perfect choice of route would cost on this battery, and it is not a search one could run in general. The third column is a choice that could be run. On the 340 tasks kept for counts, the plain arm's programs came from the leaf route 273 times, from `tabulate` 6 times, from `scan` twice, from `fold` and `where` once each, and never from the others. Add one to each count, and multiply each route's predicted cost by the leaf route's count over its own: 39 for `tabulate`, 91 for `scan`, 137 for `fold` and `where`, 274 for the rest. A route that seldom gave an answer is then stepped only when its next step is that many times cheaper than the leaf route's. No route is shut out. With those weights arm 6 solves 316 tasks and takes 1,075 million cells, where it solved 304 and took 1,687 million.

This is counts of past use again (arm 4), applied to the choice of route and not to the order of the library, and it is here that such counts pay. It is measured and not built: the weights are in `gates/anatomy.lisp`, which wraps the routes' cost functions, and the kernel's scheduler is unchanged. Two cautions. The weights fit this battery, where the answer is a composition by construction; on the ladder of X3, where most answers need `tabulate`, `fold` or a selection, the same weights would hold the right route back. And the plan's own proposal is finer than a count: a table for each construct, read on the labels of the problem, as a verb table is read for an operator (§7.2, control). That would say which route suits this task, where a count says only which route suits most tasks.

**The scheduler's predictions are uneven.** One more thing shows in the measurement, and it does not depend on this battery. The scheduler's prediction of what a step will cost is low on every route, because it counts one cell for each row of each candidate, and a library function spends more than that inside. But it is not evenly low. The leaf route spends 3.8 times what was predicted for its steps, `tabulate` 9.4 times, the aggregates 10.8 times and `fold` 21.5 times. The scheduler steps the route whose predicted step is cheapest, so another route can be stepped when its true cost is two to five times the leaf route's. I have not found why the error is larger on those routes.

To see how much of the saving above would come from correcting that alone, the predicted cost of every route but the leaf route was multiplied by one flat weight:

| Weight on every route but the leaf route | Sound | Unsolved | Cells |
|:--|--:|--:|--:|
| 1, the search as it is | 304 | 20 | 1,687 million |
| 2 | 310 | 15 | 1,469 million |
| 4 | 314 | 11 | 1,242 million |
| 8 | 315 | 9 | 1,179 million |
| 16 | 316 | 8 | 1,129 million |
| The weights from counts | 316 | 8 | 1,075 million |
| The leaf route only | 316 | 8 | 996 million |

Every row has six impostors. The uneven error comes to a weight between 2 and 4. So predictions that were low by the same factor on every route would be expected to recover 6 to 10 of the 12 tasks, and a third to three quarters of the cells, that the counts recover, with no knowledge of the battery. That is an estimate from flat weights. The predictions themselves were not corrected, and a flat weight is a coarse stand-in for that, since the error differs from route to route.

**Integer words: a bounded experiment.** Each word on sequences is given an integer word, for the operators that take a sequence to an integer (§6.5, step 4). The plan scores a candidate for it by the *share* of the uncertainty about its label that the labels of the arguments remove. That score chose `(/ w w)` twice and `(< w (* w w))` four times: is the value zero, and is it 0 or 1. A word of two labels that hardly varies can have most of its small uncertainty removed and still say almost nothing about a target. The experiment scored the candidates instead by the *bits* of the label that the arguments tell, which is the uncertainty removed and not its share, and tried two enlargements of the candidates: up to 15 labels in place of 8, and two-part words, which are the values of two terms of up to four nodes taken together.

| Integer words | The words chosen | Put off, where an integer is wanted | A needed class put off |
|:--|:--|--:|--:|
| By share, single terms (the plan's rule) | `(/ w w)`, `(< w (* w w))`: 2 labels | 33% | none |
| By bits, single terms (the default now) | `(/ (+ w 2) w)` four times, `(/ 2 (- w 2))`, `(mod (mod 1 w) 2)`: 6, 6 and 3 labels | 49% | none |
| By bits, with two-part words | `(/ 2 w)` with `(< w 0)`, `(/ 2 w)` with `(mod w 2)`: 7 labels; `(/ 2 (- w 2))` | 51% | on 1 task of 272 |

The third column is from `make ceiling`: the share of the cells of the level below an answer that the first pass would put off, on the 111 measured tasks where an integer is wanted. Where a sequence is wanted it stays at 85%. `(/ (+ w 2) w)` names the small values one by one and the rest by sign: it has one label each for 0, 1, 2 and -1, one for 3 and above, and one for -2 and below. Allowing 15 labels changed nothing, because no term of five nodes gives more than 8 on these values. By share, the two-part words were never chosen.

In the search, the larger words leave arm 6 with the same 304 tasks and the same programs but for two tasks, where a different term of the same size is returned. They take 0.8% off its cells (1,700 to 1,687 million), and 2.1% on the tasks it solves. Table reads fall from 136 to 107 million, because a test on a word with more labels fails sooner. With two-part words the cells are 1,685 million. The one class that the two-part tables wrongly rule out costs no answer: its task, `task-0117`, is solved as before, with the same program for the same work. The clock does not tell the three choices apart: 47.3, 47.6 and 47.2 seconds, in runs that took turns.

The saving is small for the reason the anatomy gives: the level below the answer in the root bank is 2.6% of the cells, so no vocabulary can save more than that there. The bits score is now the default (`build-vocabulary`, `:int-score`), since it loses nothing and the words it picks say more; the plan's score is `:int-score :share`. `gates/x4.lisp` and `gates/ceiling.lisp` take an argument such as `words=share,8,1` or `words=bits,8,2` to run with another choice.

**The gate.** The plan's gate for X4 has four clauses.

- *Arm 6 takes at least three times less total wall time than arm 1 on the held-out tasks: not met.* It takes 2.5 times less (47.3 seconds against 119.7), and 2.4 times fewer cells. The total is held up by the tasks that no arm solves, each of which costs its whole budget in every arm: the 20 unsolved tasks are 59% of arm 6's cells.
- *No answer lost after the fallback: met.* Every task that arm 2 or arm 3 solves soundly, arm 6 solves too.
- *A one-off cost that is repaid within the task set: not met.* The vocabulary takes 16 seconds to build. Over the 339 tasks arm 6 saves 7 seconds against arm 2, and 2.3 seconds against arm 3, which needs no vocabulary.
- *Arm 6 takes less total time than arm 2: met*, by 14%, and it solves five more tasks. It also takes 5% less than arm 3 and solves three more.

The tasks that need a library function never used in a solved task were not scored apart.

With routes weighted by counts, as measured above, arm 6 takes 3.7 times fewer cells than arm 1 and solves 316 tasks to its 276. That would meet the first clause, in cells at least. It is not arm 6 as the plan defines it, and the saving comes from counts and not from the vocabulary, so it is reported here and not claimed for the gate.

**What was found.**

- **The tables do what was asked of them, and there is little left for them to do in this search.** Arm 3, which reads types only, solves 301 tasks. The tables add three tasks, and take 118 million cells off the enumeration at a cost of 107 million table reads, where one read is counted as one cell. The totals of cells are therefore nearly the same, 1,701 and 1,687 million. The clock shows more: arm 6 takes 47.3 seconds where arm 3 takes 49.6, and last round, when each was run four times, no run of the one was as slow as any run of the other. The likely reason is that a table read takes less time than a cell of enumeration, so that the cells understate what the tables save; I did not time the two apart. The saving is 2.3 seconds on 339 tasks, for a vocabulary that takes 16 seconds to build.
- **The early comparison improved twice last round, with no vocabulary, and is now the default.** Clearing a level by comparison, and comparing ahead, took it to 299 tasks. Of the answers of arm 2, 59 were found before the level below them was enumerated at all. This is the plain control that the plan asked for, made as strong as it can be made, and it is what the tables are measured against.
- **The tables are right.** `make ceiling` builds, for each of 272 solved tasks, the bank that the search builds, enumerates it to the level below the answer, and judges every candidate of that level as the first pass would. With the words now chosen, the candidates that would be put off hold 62% of that level's cells: 8% by type and 54% by the tables. Where a sequence is wanted it is 85%, and where an integer is wanted 49%. On none of the 272 tasks do the tables put off a class that the answer needs. But 74 of the 272 answers take no argument from the level below them, and those are the tasks with the largest levels: comparing ahead finds them with that level never enumerated, tables or no tables.
- **The cost is in the choice of route, not in the order of candidates.** Two thirds of arm 6's cells go to routes other than the leaf route, which finds nearly every answer of this battery. Part of that is an error in the scheduler's predictions that has nothing to do with the battery. See "Where the cells go" above.
- **The order of the library hardly matters, and counts of past use buy nothing there.** The two random orders take 0.93 and 0.96 times the cells of plain on the tasks they all solve, and the order by counts 1.02 times. A bank finishes every candidate of a level before it starts the next, so the order can only decide how soon within the last level the answer is met.
- **At the last step the tables are not needed** (arms 5 and 6 in the first form). With the integer words now chosen they exclude 91% of the candidates of the last step, and the answer was among the excluded on 7 tasks, where the fallback found it. (With last round's integer words it was 84% and 5 tasks.) On two more tasks the filtering arm runs out of budget, where the ordering arm solves them. So the tables are wrong about the last step now and then, where `make ceiling` finds them never wrong about the level below it. Ordering by them takes 0.99 times the cells of the comparison made a level at a time, and 1.2 times the seconds. Filtering by them takes 1.30 times the cells: a level in which candidates were skipped is not cleared, so it has to be enumerated.
- **A conditional is still found, and still accepted only in size order.** The ladder of X3 gives the same sixteen verdicts with the early comparison as without it, at 181 million cells against 237 million. With each level in passes ranked by type it gives them again, at 181 million. `gates/results/x3.txt` has both, among its ablations.

**Not built.**

- *Predictions of a step's cost that are even across routes*, and *a priority among routes*. Both are measured above and neither is in the kernel. The plan's form of the second is a table for each construct.
- *A judgement with more than two grades*, which is what more passes would need.
- *Probes spread evenly over the pairs of labels that occur.* The vocabulary's grammar is also thin (43 candidate words on sequences, 79 on integers), because it has only the constants 0, 1 and 2 and five nodes to work with.
- *A look-ahead on labels from a held answer* (§7.2, step 4). The look-ahead from a held answer reads types only.
- *Tables for the kernel's own operators of two arguments.* A candidate of `+` or `at` is never judged. Such candidates are under 1% of the cells of the level below an answer.
- *Arm 1 averaged over more than two orders*, and the tasks that need a never-used function scored apart.

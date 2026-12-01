# The topology-geometry kernel: Stages A and B of `plan_v2c.md`

This directory holds a new kernel, written from the plan. It replaces the copy of the original kernel that used to be here; that copy, with the Stage 0 and Stage 1 changes of the earlier v2 plans, is in git history (`git show a4e19fa:v2/...`). The original kernel itself is in `../v1/`.

Nothing here loads code from `v1/`. What was carried over is named in the file that carries it.

## How to run it

```
make test         # the contracts: 35 tests, about a second
make baselines    # regenerate and verify the v1/Stage-0 baseline data in ../baselines/
make x1           # gate X1: classes and laws, against the recorded baseline
make x2           # gate X2: solvers and guards from operator tables
make x3           # gate X3: the 16-spec ladder; about four minutes
make gates        # all three gates
make rows         # not a gate: what the decode, index and scan rows buy, on small tasks made for them
make distractors  # not a gate: the ladder again with 20 and with 40 distractor functions in scope
make library      # not a gate: the 61 operators of the Python library posed as tasks, and saved
make naming       # not a gate: a fit measured by its place in the search, or by the price of its names
make clean        # remove gates/results/ and generated baseline files/logs in ../baselines/
```

Each gate builds its baseline data automatically if absent, prints what it measured, and writes the same text to `gates/results/` (gitignored). SBCL is the only dependency. Run one of these at a time: `x3` and `distractors` each ask for a heap of up to 20 GB, and two of them together were once killed for memory.

## What is here

The whole structure is the four nouns of the plan's §5.2: a **space** is a finite set of rows, a **column** has one cell for each row, a **term** is an operator applied to terms and is stored once, and a **class** is all the terms that denote one column on a space.

| File | Lines | What it holds | Plan |
|:--|--:|:--|:--|
| `ledger.lisp` | 56 | Exact accounting of work, carried over from `v1/vm.lisp:10-54`. The unit is one cell: one operator applied on one row. | §9 |
| `values.lisp` | 150 | Cells and types. A cell is a value or a status: a fault that records which operator failed on which arguments, out of fuel, or pending. Two faults are equal as cells, because no program can tell them apart. | §5.2, §7.1 |
| `ops.lisp` | 242 | The operators: `+ - * / mod < =`, the two that are not strict (`if`, `try`), the six that build sequences and take them apart (`length at tabulate fold scan where`), pairs, `call`, and `decode`, which corrects a value by a residual. Arithmetic works on the integers and on prime fields. Also which library definitions are in scope. | §7.1 |
| `terms.lisp` | 229 | Hash-consed terms, with variables, constants, applications, lambdas and holes; reading and printing them. The table that stores each term once holds its terms weakly, so a long process does not keep every term it ever built, and has a hash function of its own. | §5.2 |
| `eval.lisp` | 80 | The evaluator: one term in one environment, metered, with a fuel limit. It is the reference semantics: every requirement is checked with it, and every finished program is verified with it. | §7.1 |
| `store.lisp` | 359 | Spaces and the maps between them (unnest, sub-space, re-index, collect), the group-by and the dependency test, banks of classes, evaluation by column with a fuel limit for each cell, and enumeration by size that can be stopped and resumed with the same result however its budget is cut. | §5, §7.1 |
| `codec.lisp` | 204 | A prefix code for terms, directed by types, with a decoder that rejects any code but the canonical one. The design is v1's; the prices are not. | §9 |
| `laws.lisp` | 190 | Laws from collisions, exhaustive certification on finite domains with counterexamples, and rewriting by kept laws. | §5.3, §8.3 |
| `reorient.lisp` | 224 | Inverses and their guards from a table: the dependency test, a search for the answer, the replay guard, and the uniqueness guard. It works on any term with one unknown, of which a single operator is the simplest case. | §5.3, §7.2 |
| `evidence.lisp` | 61 | The three grades, and certificates that lapse by themselves when a definition they depend on changes. The rule is v1's. | §5.5 |
| `probe.lisp` | 128 | Fuzzing. Rows that the kernel makes up, from the domain that the given rows show together with boundary values, and the checks that use them: of an equality claimed from collisions, of a solver, and of a program against its rivals. | §5.5, §7.5 |
| `synth.lisp` | 1,374 | The synthesizer: problems and their requirements, which are terms with holes; the routes of the refinement table; the scheduler; and the rules of acceptance. | §5.6, §7.2 |
| `task.lisp` | 240 | Tasks from rows, verification at the root, and the checks made with fuzzed rows. | §5.5, §7.2 |
| `library.lisp` | 60 | The library as a record that outlives a process: entries with the term that defines them and where they came from, written to a file and read back. | §7.5 |

That is about 3,600 lines. The present kernel is 17,647.

In `gates/`, `ladder.lisp` reads the 16 specs, runs them in order and scores them on held-out rows. Gate X3 and the measurements below share it. `make-tasks.py` writes the task files that `library.lisp` and `battery.lisp` run.

## The three gates

The baselines were recorded from `v1/` and from the old `v2/` before any of this was written, as the plan's working rule asks. Their reports, checksums, and regeneration scripts live in `../baselines/` (built on demand via `make baselines`).

**X1, classes: passed.** All 187 baseline equations have both sides in one class of the store, and all 187 follow from the store's own collision equations. Distributivity is found, stated as a collision, and certified. The store keeps 274 classes where the present kernel keeps 3,477 trees. The gate's "10 times less work" depends on the unit of work. In the present kernel's ledger units the store does 247 times less at the bound where distributivity appears, and that is the change of unit, not classes. Counted like for like, operator applications on rows, it does 9.9 times less at that bound (four leaves) and 38.9 times less one size up. You ruled that this accounting is tangential and not to be made more exact, so it is reported and not pursued. Pruning by laws already found, which the plan asked to have measured, finds the same classes with 3.2 to 4.7 times fewer cells, and takes longer: 0.24 s against 0.16 s at six leaves, because on 27 rows matching a candidate against the kept laws costs more than evaluating it.

**X2, reorientation: passed.** All 24 baseline solvers (`+ - * /` in each argument, on GF(5), GF(7) and the integers) come out with the same answer term, text for text, and a guard with the same truth table. That includes the unknown divisor and the integer divisibility guard, which the prototype did not produce. Nothing is supplied beyond the operator's table and the operators in scope: no rows off the table, no language of answers. All sixteen field solvers are certified sound, and exact once the uniqueness guard is added. On the integers nothing can be exhausted, so the eight integer solvers are fuzzed on 2,000 made-up rows each, which include boundary values. Wherever a guard held the answer was a solution, and wherever a uniqueness guard held the answer was the value started from, so these solvers carry the grade *tested*. Both composite cases of risk 2, `a*x + b = c` and `x + x = c`, are solved from their own tables.

**X3, the ladder: passed, on the reading you chose.** 12 of 16 programs are sound on all 201 held-out rows, and no program is returned that fits its rows and fails held-out. The other four are reported as not determined by their rows, each for a stated reason: `foldl` because its function argument has one value in every row; `seq-corr` because two programs of the same size fit and differ on made-up rows; `best-shift` and `argmax-corr` because so many candidates had been compared that a fit would be expected by chance. Today's kernel is sound on 7 to 10. The gate's text counts a spec that is correctly reported as underdetermined as sound, and you ruled to leave that permissive reading in place for now, and to revisit it if it proves a problem. On that reading the count is 16 of 16, against the 14 asked for.

The whole ladder takes 17 seconds and 358 million cells, at a budget of 400 million cells for each spec. Ten of the twelve are found within a million cells each, in a fifth of a second for all sixteen; `map-adjacent` and `shift-seq` need between ten and a hundred million. No budget from a million to a billion cells returned an impostor.

The size-order rule was not exercised by the ladder, because no spec needs a conditional once `try` is in the grammar. Measured apart, on five small tasks whose answer is a conditional, ruling out every smaller term cost 11 to 2,495 times the work of finding the conditional, and the look-ahead in its types-only form cut that by 1.22 to 1.28 times.

## The decode, scan and index rows

These three rows of the refinement table (§7.2) were built after the gates, because the sixteen specs can be solved without them. On the ladder none of them changes a verdict: without the decode row the ladder takes 3% more work, without the scan row 0.4% less, and without the index row exactly the same. `make rows` measures each on small tasks made for it, with the row and without it, and scores each program on 200 held-out inputs.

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
- **Carried-over pieces that nothing here needs yet**: anti-unification and abstraction. They belong with the library, in Stages C and D. Persistence is built in its smallest form: a library file that is written and read back.
- **The contract on requirement simplification** has nothing to test, since there is no simplifier.

## Decisions that the plan did not make

Each of these came from a result, and each has a switch and a measurement in `gates/results/x3.txt`. You have approved the first three.

1. **`try` is in the grammar.** With it, `shift-seq` is `(try (at x0 (+ i k)) 0)` and no spec of the ladder needs a conditional. Without it the right conditional is found at 4.3 million cells, and at a billion cells it is still held under the size-order rule: terms without a conditional had been ruled out up to 11 of the 12 nodes required with the look-ahead, and 10 without.
2. **The evidence rule.** A fit is accepted only if naming it, by its place in the order of search, is a shorter description of the target than the best description without it: the outputs written out, or a small class with its corrections. This is §6.3's rule 4 used as the test of acceptance. It is what stops the search on `argmax-corr`, whose three outputs carry ten bits. Without it `argmax-corr` returns an impostor that is right on 30 of 201 held-out rows, `best-shift` is unsolved, and the ladder takes 2.1 times the work. `make naming` measures a second way to price a fit; see below.
3. **A requirement is reoriented when the rows support it.** If a few cheap columns determine the target and every group of rows that agree on them has at least two rows, the problem is solved on those columns alone. This is §5.4's reorientation applied to a requirement. Without it the search on `map-adjacent` ends with a program that is right on 76 of 201 held-out rows. The rival check then reports the spec as not determined, so 11 specs are sound in place of 12.
4. **Smallest first, across routes.** The first fit is held while routes that could still find a smaller term go on, until none is left or confirming has cost as much as finding. The rule is strict, with no cap, for any term that is found ahead of its size: a conditional, and a term found through an inverse, through `decode`, or through the index row. A strict term is accepted only when the plain enumeration has in fact covered every smaller size. Confirming costs 1.7 times the work of accepting the first fit (358 million cells against 210 million), and on this ladder accepting the first fit changed no verdict. The strict form is what stops `map-adjacent` from returning a term found through an inverse that is right for `+` and `-` and wrong for `*`.
5. **Rivals of the same size.** After a program is accepted, each sub-term is replaced in turn by another term of the same size that had the same column, and the two programs are compared on fuzzed rows. If they differ, the task is reported as not determined. This is the check of §5.5.
6. **The scheduler** gives the next step to whichever route predicts the cheapest one. There are no shares set by hand.
7. **A bound on stored classes for each task**, because the first run at a billion cells exhausted a 20 GB heap.
8. **A fuel limit for each cell** when a bank evaluates by column, of 100,000 units. The plan's VM has one (§7.1); the bank did not, and nothing in the sixteen specs needed it. With library functions in scope that take a length, a candidate asked for a sequence of 77 billion elements.
9. **The library in scope.** A function entered from a solved task is an operator of a search only while the library names it. The spec `scan` of the ladder has the name of the primitive `scan`, and its solution used to stay visible to every later search in the same process.

Two rows of the table did not pay. The inverse row, fed by the solvers of gate X2, changed no verdict on the ladder and added 10% to its work (358 million cells against 326 million without it). The index row changed nothing on the ladder, to the cell, and nothing on the three tasks made for it beyond 1% more work. Both find a term ahead of its size, and both are held under the size-order rule. In the prototype the inverse row made two searches 60 to 150 times cheaper, but there a term found through an inverse was accepted at first fit.

## What the measurements showed

- The size-order rule is dear. On five small conditional tasks it cost 11 to 2,495 times the work of finding the conditional, and the types-only look-ahead cut that by only about 1.25 times.
    - Because `(if g a b)` is assembled from three classes already in the bank as soon as enumeration reaches `max(|g|, |a|, |b|)`, it is found well ahead of its combined size (`1 + |g| + |a| + |b|`), but cannot be proven smallest or accepted until bottom-up non-`if` enumeration finishes every smaller size and finds nothing simpler.
- A row that finds a term ahead of its size does not pay while that term must wait for every smaller one to be ruled out. This holds for the inverse row and for the index row.
- The decode and scan rows pay where a task needs them, by four to six orders of magnitude on the smallest cases, and the scan row costs 3.7 times the cells on a task that looks like a scan and is not one.
- Memory was the wall, and is less so now. The first run at a billion cells exhausted a 20 GB heap, so each task has a bound on stored classes. The larger leak was the table that stores each term once, which kept every term of every bank ever made. It holds its terms weakly now, and the whole of `make x3` stays under 6 GB.
- Pruning by laws on top of classes saves 3 to 5 times in evaluations and is slower in time on 27 rows.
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

`make library` takes the 61 operators of `plan_v2c_audit/verify-quotients/seqlib.py`, on which the experiments on words and verb tables ran (§8.7), and poses each to the kernel as a task: 10 rows of inputs and output, 100 million cells, and 200 held-out rows to score the program. The kernel is not shown the Python definitions.

| Schedule | Answered | Sound on every held-out row | Impostors | Seconds |
|:--|--:|--:|--:|--:|
| Each task alone, from the primitives | 46 | 46 | 0 | 30 |
| A ladder, in the library's order | 38 | 37 | 1 | 76 |
| In passes | 51 | 51 | 0 | 78 |

- **Alone, the kernel finds 46 of the 61**, and reports three more as not determined by their rows.
- **As a ladder it does worse.** Every function it solves widens the search of the tasks after it, which is the effect of distractors again. Twelve tasks that are solved alone are not solved in the ladder, and one of them, `take3`, comes back wrong. Three are solved only in the ladder.
- **In passes it finds 51, all sound.** The first pass is each task alone. Each later pass takes the tasks still without an answer, with everything found so far in scope, and the schedule stops when a pass finds nothing. The second pass finds five functions as compositions of others, among them `(last (running_max x0))` for the largest element and `(zip_sub x0 (neg_all x1))` for the sum of two sequences. The third finds none.
- **Ten are not found**: `half_all`, `map_adj_min`, `map_adj_max`, `zip_min`, `zip_max`, `sort`, `sort_desc`, `concat`, `dedup_adj` and `count_distinct`. Sorting needs the self-call row, and a minimum of neighbours needs a conditional under a tabulate; both are in the list of what is not built. The others were not examined.

The 51 are written to `gates/results/library.sexp` with the origin `:found`, and reading the file back defines the same functions. None is written by hand.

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
- **The rival check tried a program with a variable that was not bound.** An alternate of a term is recorded in the bank where it was seen, and a term is one object in every bank, so a bound variable could be given another problem's bound variable as its alternate. Found by the task `shift1` of the library, which stopped the run with an error.

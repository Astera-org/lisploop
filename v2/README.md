# The topology-geometry kernel: Stages A and B of `plan_v2c.md`

This directory holds a new kernel, written from the plan. It replaces the copy of the original kernel that used to be here; that copy, with the Stage 0 and Stage 1 changes of the earlier v2 plans, is in git history (`git show a4e19fa:v2/...`). The original kernel itself is in `../v1/`.

Nothing here loads code from `v1/`. What was carried over is named in the file that carries it.

## How to run it

```
make test         # the contracts: 84 tests, a few seconds
make baselines    # regenerate and verify the v1/Stage-0 baseline data in ../baselines/
make x1           # gate X1: classes and laws, against the recorded baseline; about a minute and a half
make x2           # gate X2: solvers and guards from operator tables
make x3           # gate X3: the 16-spec ladder; about four minutes
make gates        # all three gates; each exits with a code other than 0 when it does not pass
make rows         # not a gate: what the decode, index and scan rows buy, on small tasks made for them
make distractors  # not a gate: the ladder again with 20 and with 40 distractor functions in scope
make library      # not a gate: the 61 operators of the Python library posed as tasks, and saved
make naming       # not a gate: a fit measured by its place in the search, by the flat price of its names, or by names priced by use
make unfound      # not a gate: why ten operators of the Python library are not found
make sizes        # not a gate: the size-order rule with a conditional sized three ways
make alignment    # not a gate: the selection row with the output aligned to the input
make sufficiency  # the rows of each library task, set by a rule; writes the task file (also run by make tasks)
make constants    # not a gate: what a constant should count for
make energy       # not a gate: wrong programs beside the truth, by nodes, graph size, bits and energy
make x4           # experiment X4: the plain, early and tentative arms on the battery, each in a process of its own; about six minutes
make x4-all       # all ten arms of X4, each in a process of its own; about seventeen minutes
make x4-measures  # not a gate: arm 2 of X4 under the two other measures of a fit; about two minutes
make ceiling      # not a gate: what putting off the level below an answer could save
make anatomy      # not a gate: where arm 6 of X4 spends its cells, and what a choice among routes would save; about ten minutes
make record       # not a gate: the record of a search as two spaces, and what the kernel's readers of it give; about a minute
make vocabulary   # not a gate: the words the kernel chooses for its library, and their verb tables
make clean        # remove gates/results/ and generated baseline files/logs in ../baselines/
```

Each gate builds its baseline data automatically if absent, prints what it measured, and writes the same text to `gates/results/` (gitignored). SBCL is the only dependency. Run one of these at a time: `x3` and `distractors` each ask for a heap of up to 20 GB, and two of them together were once killed for memory.

## What is here

The whole structure is the four nouns of the plan's §5.2: a **space** is a finite set of rows, a **column** has one cell for each row, a **term** is an operator applied to terms and is stored once, and a **class** is all the terms that denote one column on a space.

| File | Lines | What it holds | Plan |
|:--|--:|:--|:--|
| `ledger.lisp` | 61 | Exact accounting of work, carried over from `v1/vm.lisp:10-54`. The unit is one cell: one operator applied on one row. | §9 |
| `values.lisp` | 201 | Cells and types. A cell is a value, which may be a term; a reference to a row of a space; or a status. The statuses are `none`, for a cell that has nothing to hold; a fault, which records which operator failed on which arguments; out of fuel; and pending. Two faults are equal as cells, because no program can tell them apart. `none` is equal only to `none`. | §5.2, §7.1 |
| `kernel.lisp` | 84 | The tables that outlive a search, as one struct: the definitions of the operators, the table that stores each term once, the numbering of spaces, and the tallies that the gates read. `*kernel*` is the kernel in force, and `fresh-kernel` gives one that starts with the operators of another and no terms. The table of terms holds its terms weakly, so a long process does not keep every term it ever built, and has a hash function of its own. | §5.2 |
| `ops.lisp` | 270 | The operators: `+ - * / mod < =`, the two that are not strict (`if`, `try`), the six that build sequences and take them apart (`length at tabulate fold scan where`), pairs and `call`. Arithmetic works on the integers and on prime fields. Also which library definitions are in scope. There was an operator `decode`, which added a residual to an integer or to every element of a sequence in one node. It was removed on 2 December 2026, at your ruling, so a library file that was written with it can no longer be read (see the audit section). | §7.1 |
| `terms.lisp` | 315 | Hash-consed terms, with variables, constants, applications, lambdas and holes; reading and printing them. A term has no cost of its own: `term-size` reads its size off it under the prices in force. Also what a constant counts for in that size: what `*constants*` lists for it, and for an integer that is not listed, its bits (decision 18). | §5.2 |
| `eval.lisp` | 132 | The evaluator: one term in one environment, metered, with a fuel limit. It is the reference semantics: every requirement is checked with it, and every finished program is verified with it. | §7.1 |
| `store.lisp` | 667 | Spaces and the maps between them. A map is a column of row references, and a space keeps none itself: unnesting and taking a sub-space return the map back beside the new space, and re-index and collect move a column along any map. Also the group-by and the dependency test, banks of classes, evaluation by column with a fuel limit for each cell, and enumeration in order of cost that can be stopped and resumed with the same result however its budget is cut. A level can be enumerated in several passes, in the order of a rank given to each of its candidates before it is evaluated. | §5, §7.1, §7.2 |
| `codec.lisp` | 230 | A prefix code for terms, directed by types, with a decoder that rejects any code but the canonical one. A hole is written as a leaf of the scope, and a term that is a constant as a term. The design is v1's; the prices are not. | §9 |
| `laws.lisp` | 252 | Laws from collisions, exhaustive certification on finite domains with counterexamples, and rewriting by kept laws. | §5.3, §8.3 |
| `reorient.lisp` | 227 | Inverses and their guards from a table: the dependency test, a search for the answer, the replay guard, and the uniqueness guard. It works on any term with one unknown, of which a single operator is the simplest case. | §5.3, §7.2 |
| `evidence.lisp` | 63 | The three grades, and certificates that lapse by themselves when a definition they depend on changes. The rule is v1's. | §5.5 |
| `vocab.lisp` | 518 | Words and verb tables: probe rows as small programs produce them, candidate words, their score, the choice of words, the tables, the labels a search reads, and the test of a candidate that is made on labels before the candidate is evaluated. | §6.4, §6.5, §7.2 |
| `probe.lisp` | 143 | Fuzzing. Rows that the kernel makes up, from the domain that the given rows show together with boundary values, and the checks that use them: of an equality claimed from collisions, of a solver, and of a program against its rivals. | §5.5, §7.5 |
| `synth.lisp` | 2,021 | The synthesizer: problems and their requirements, which are terms with holes; the routes of the refinement table; the scheduler; and the rules of acceptance. The state of one search is one struct, `search-state`, and `*search*` is the search in hand. | §5.6, §7.2 |
| `record.lisp` | 124 | The record of a search as two spaces of the store: the problems posed and the steps taken, joined by maps. | §7.4 |
| `reflect.lisp` | 171 | Readers of the record. `tally` groups the rows of a space and adds up columns within a group, and gives the table as a space with columns. On it: what the steps of each route cost beside what the route predicted, which constructs pose problems that get solved, and how often each operator is used in accepted answers. No search reads them yet. | §7.4 |
| `task.lisp` | 244 | Tasks from rows, verification at the root, and the checks made with fuzzed rows. | §5.5, §7.2 |
| `library.lisp` | 61 | The library as a record that outlives a process: entries with the term that defines them and where they came from, written to a file and read back. | §7.5 |

That is about 5,800 lines. The present kernel is 17,647.

In `gates/`, `ladder.lisp` reads the 16 specs, runs them in order and scores them on held-out rows. Gate X3 and the measurements below share it. `make-tasks.py` writes the task files that `library.lisp` and `battery.lisp` run.

## The three gates

The baselines were recorded from `v1/` and from the old `v2/` before any of this was written, as the plan's working rule asks. Their reports, checksums, and regeneration scripts live in `../baselines/` (built on demand via `make baselines`).

**X1, classes: passed.** All 187 baseline equations have both sides in one class of the store, and all 187 follow from the store's own collision equations. Distributivity is found, stated as a collision, and certified. The store keeps 274 classes where the present kernel keeps 3,477 trees. The gate's "10 times less work" depends on the unit of work. In the present kernel's ledger units the store does 247 times less at the bound where distributivity appears, and that is the change of unit, not classes. Counted like for like, operator applications on rows, it does 9.9 times less at that bound (four leaves) and 38.9 times less one size up. You ruled that this accounting is tangential and not to be made more exact, so it is reported and not pursued. Pruning by laws already found, which the plan asked to have measured, finds the same classes with 3.2 to 4.6 times fewer cells, and takes far longer than classes alone: 0.47 s against 0.016 s at six leaves, because on 27 rows collecting the laws and matching a candidate against them costs more than evaluating it. (Until the audit this file gave 0.24 s against 0.16 s. That set pruning beside a run that collected the laws too and made no use of them. Collecting laws also costs more than it did, since a collision is now checked by rewriting both of its sides with the laws kept: 6.5 s at six leaves without pruning. Nothing but this gate collects laws. Since 2 December the order on terms no longer depends on which term was made first, at your ruling; that moved the count of laws kept at six leaves from 1,014 to 1,038 and the figure above from 4.7 to 4.6. See "Your rulings of 2 December on the list above" in the audit section.)

**X2, reorientation: passed.** All 24 baseline solvers (`+ - * /` in each argument, on GF(5), GF(7) and the integers) come out with the same answer term, text for text, and a guard with the same truth table. That includes the unknown divisor and the integer divisibility guard, which the prototype did not produce. Nothing is supplied beyond the operator's table and the operators in scope: no rows off the table, no language of answers. All sixteen field solvers are certified sound, and exact once the uniqueness guard is added. On the integers nothing can be exhausted, so the eight integer solvers are fuzzed on 2,000 made-up rows each, which include boundary values. Wherever a guard held the answer was a solution, and wherever a uniqueness guard held the answer was the value started from, so these solvers carry the grade *tested*. The first of those two findings is true by the way the guard is built, and every made-up row has a solution, so since the audit the gate also checks each integer solver against a search for every solution, over known values and results that need have no solution: all eight are sound and unique there (see the audit section below). Both composite cases of risk 2, `a*x + b = c` and `x + x = c`, are solved from their own tables. Since 2 December the kernel's `/` rounds down, as Python's does, at your ruling. The baseline's solvers are for a division that truncates, so the gate script defines that division for itself, as `quot`, and the two baseline rows for integer division are compared on it. The kernel's own `/` is reported beside them and not gated: the solver for the dividend is the same, and no solver is found for the divisor.

**X3, the ladder: passed, on the reading you chose.** 11 of 16 programs are sound on all 201 held-out rows, and no program is returned as the answer that fits its rows and fails held-out. The other five are reported as not determined by their rows, each for a stated reason: `foldl` because its function argument has one value in every row; `seq-corr` and `map-adjacent` because two programs of the same size fit and differ on made-up rows; `best-shift` and `argmax-corr` because so many candidates had been compared that a fit would be expected by chance. Until 2 December `map-adjacent` was the twelfth sound program. It is not determined since the route that reorients a requirement became one route among the others, at your ruling; the audit section has the measurement, and the alternative that keeps it. Today's kernel is sound on 7 to 10. The gate's text counts a spec that is correctly reported as underdetermined as sound, and you ruled to leave that permissive reading in place for now, and to revisit it if it proves a problem. On that reading the count is 16 of 16, against the 14 asked for.

The whole ladder takes 10 seconds and 182 million cells, at a budget of 400 million cells for each spec. (The history in the rest of this paragraph ends at 186 million. The rulings of 2 December on the audit's list took it from there to 182 million; the steps are in the audit section.) It took 140 million before the audit, when a held term could be accepted with little or no confirmation. A held term is now confirmed for as long as it took to find, and that took the ladder to 181 million; nearly all of that difference is `seq-corr`, which went from 115 to 157 million cells. The other 5 million cells came when the decode row was changed to write its correction at its true size: `seq-corr` now takes 162 million. Both changes are in the audit section below. `shift-seq` takes less than before the audit, 2.1 million where it took 2.8, and its program is smaller: the length is now `(length x0)`, where the earlier search had accepted `(fold 0 (lambda (v0 v1) (length x0)) x0)` for it before the leaf route had got past terms of one node. The verdicts are the same sixteen. The early comparison of experiment X4 is part of the search, at your ruling (decision 10 below). Without it the ladder takes 243 million cells and gives the same sixteen verdicts. (Figures for the ladder in the sections that follow, where they are not marked otherwise, were measured before the early comparison, the shared bank of the aggregate routes and the audit fixes, and were not run again; the present ones are in `gates/results/x3.txt`.) Ten of the twelve that were sound then were found within a million cells each, in a fifth of a second for all sixteen, and the other two, `map-adjacent` and `shift-seq`, at a budget of ten million. No budget from a million to a billion cells returned an impostor.

The size-order rule was not exercised by the ladder, because no spec needs a conditional once `try` is in the grammar. Measured apart, on five small tasks whose answer is a conditional, ruling out every smaller term costs 1.4 to 240 times the work of finding the conditional, and the look-ahead in its types-only form cuts that by 1.00 to 1.15 times. (Before the early comparison it was 11 to 2,465 times, and 1.22 to 1.28. Until the audit two of the five tasks were one task; the five are now different.)

## The decode, scan and index rows

These three rows of the refinement table (§7.2) were built after the gates, because the sixteen specs can be solved without them. On the ladder none of them changes a verdict: without the decode row the ladder takes 1.3% less work, without the scan row 1.9% more, and without the index row exactly the same. `make rows` measures each on small tasks made for it, with the row and without it, and scores each program on 200 held-out inputs. The table was measured again on 2 December, after the decode row was changed, the operator `decode` removed and a constant that the row writes priced by its bits (see the audit section).

| Task | Row | With the row | Without it |
|:--|:--|:--|:--|
| add 7 to every element | decode | `(scan 0 (lambda (v0 v1) (+ v1 7)) x0)`, 1,907 cells | unsolved at 162 million cells |
| multiply by 5 | decode | `(* x0 5)`, 244 cells | 12,386 cells: `x0` added five times |
| add two sequences element by element | decode | the tabulate, 93,864 cells, reported as underdetermined | the same program and the same report, 90,692 cells |
| running sum | scan | `(scan 0 (lambda (v0 v1) (+ v1 v0)) x0)`, 1,479 cells | unsolved at 156 million cells |
| running maximum | scan | `(scan (try (at x0 0) 0) (lambda (v0 v1) (if (< v1 v0) v0 v1)) x0)`, 79,274 cells | unsolved at 326 million cells |
| differences of neighbours (a control: the answer is a tabulate) | scan | 17.5 million cells | 5.8 million cells |
| element at an index; reverse; rotate | index | the same program | the same program, with 53%, 9% and 3% more cells |

- **The decode row** takes a class that is near the target and reads the correction off the two columns: a constant offset, a constant scale, or a residual that is itself the column of a small class. It is what the plan's step 3 of §7.2 calls a constant offset or scale, with a first form of the general residual. Since 2 December it writes the corrected term with the operators of the search, at the size they have: `(+ m c)` for an integer, and `(tabulate (length m) (lambda (v0) (+ (at m v0) c)))` for a sequence, which is 7 nodes and the size of `c`, where there were 3. Until then it returned `(decode m c)`, in which one node added a constant, or a whole sequence, to every element. The audit counted that a shortcut and you agreed, and the operator itself was removed at your second ruling of that day. A constant that the row writes is priced by its bits (decision 18), so the 7 of this task counts 2 nodes. A term that the row proposes is held under the size-order rule, as before. On adding 7 the row proposes the tabulate of 9 nodes at 70 cells. The scan route then asks for a step, the row gives it `(+ v1 7)`, that step is accepted at 1,817 cells when every smaller one has been ruled out, and the scan of 7 nodes is the answer. What the row supplies there is the constant 7, which is not in scope.
- **The scan row** observes the accumulator as the previous output, so the step has an exact target on the positions after the first, and the start is whatever makes the first output right. Where the answer is not a scan, as in the control, the row costs its own search beside the others: 3.0 times the cells.
- **The index row** is the plan's `gather` row: `(at xs ?j)`, with the index sought among the classes already enumerated. As built it buys little: nothing on the ladder, to the cell, and on the three tasks made for it 3% and 9% of the cells on two, and 208 cells of 598 on the smallest. (The earlier table showed under 1% the other way. It was older than the early comparison and the audit fixes, and which of them changed this was not isolated.) A term found this way is found ahead of its size, so it is held under the size-order rule until every smaller term is ruled out, and by then the plain search has reached it too. This is the same result as for the inverse row below.

Every program in the table is right on all 200 held-out inputs. Adding two sequences is reported as not determined, with the row and without it, and that is the accurate report: in every given row the two sequences have one length, so the rows do not decide whether the answer takes its length from `x0` or from `x1`. When the row returned `(decode x0 x1)`, the task was reported as solved. Without the decode row, adding 7 has an answer that the search finds and may not accept: an element of 15 nodes that builds 7 out of ones, `(+ (+ 1 (at x0 v0)) (* (+ 1 1) (+ 1 (+ 1 1))))`, found through an inverse and so held under the size-order rule. When the enumeration ended, smaller terms had been ruled out up to 12 nodes of the 14 required.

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

## The record of a search, and the two kinds of cell it needs

This was built on 2 December 2026, after the outside audit pointed out that this kernel had no cell that holds code and no map except the one a space keeps (its section 4.3 A). The plan's §5.2 lists three kinds of cell: a value, a status, and a reference to a row of another space. Among the values it lists quoted code. This kernel had left out quoted code and the row reference, because nothing through X4 needed them. Both are built now, and the record of a search of §7.4 is built on them.

With no record kept, a search does the same work as before. Gates X1 and X2 and the gate's own run of X3 print the same counts with and without the change, and so does `gates/anatomy.lisp` on the 339 held-out tasks of X4, to the cell. The only figures that differ are the three of X1 that are read off the heap's usage, by a third of a percent at most.

Those comparisons were made on the kernel as it stood when this was built. Later the same day the operator `decode` was removed and an unlisted integer constant was given a price, which changes what a search does. The figures of the record further down are from `make record` on the kernel after those changes (`gates/results/record.txt`).

**A cell may hold a term.** The type is `(:term T)`, for a term of type T, and the term may have holes. A term is stored once, so two such cells are equal exactly when they hold the same term, and the hash of the cell is the term's number. Nothing more was needed for the store to read a column of terms: the group-by, the dependency test and the class table of a bank work on it as on any column. A term used as a constant is quoted code. It is written `(quote (+ x y))`, its value is the term, and it counts for one node. The codec now writes a hole as a leaf of the scope, as it writes a variable, so a term with holes has a description length wherever its holes are in scope.

The type is named `:term` and not `:code` because the task files use `:code` for a function type, in v1's notation.

v1's own treatment of code was not carried over: its ten operators on code (`code-eval`, `code-subst` and the others), a scope kept in the type, and substitution in place of closures. By the measure of `../measure_complexity.sh` the forms of v1 that are named for code score 433, which is 23% of this whole kernel. There is no operator here that reads a term inside a program. Until an experiment needs one, a term in a cell is read by the store and by host code.

**A cell may refer to a row of a space, so a column may be a map.** The type is `(:row S)` and the cell is the number of a row of S. `reindex` moves a column along a map, and `collect` moves one back. Every map is an ordinary column, and a space keeps none of its own. `explode` and `subspace` return the new space together with its map back, and the route that asked for the space holds the map. As first built, a space kept its first map in a slot of its own and only the other maps were columns. You ruled on 2 December that all of them should be columns (item 16 below). A space may have any number of maps, to other spaces and to itself. Reindexing one map along another composes them. A map need not be total: a row without an image holds `none`. As a description, a map costs the bits to name a row of the space it leads to, for each of its rows.

**A cell that has nothing to hold is `none`, and `none` is not a fault.** The plan's cell has three statuses (§5.2): a fault, out of fuel, and pending. `none` is a fourth. It says that there is nothing in the cell and that nothing went wrong: the row has no image in a map, a root problem has no parent, an unsolved problem has no answer. As first built these cells held a fault, and you ruled on 2 December that the two must be distinct (item 14 below). `none` is equal to `none` and to no other cell, so the group-by and the classes of a bank keep a missing cell apart from a failed one. A strict operator passes `none` on, as it passes any status. `try` replaces a fault and leaves `none` as it is, because nothing failed. The store's one older case stays a fault: the element before the first element of a sequence is a read that fails, as `at` does out of range.

**The record.** While `*record*` holds a record, each problem is written as it is posed and each step of the scheduler as it ends. `(derivation record)` gives what was written as two spaces. The problems are the derivation space of §7.4, with one row for each problem posed:

| Column | Type | What it holds |
|:--|:--|:--|
| `parent` | row of the problems | The problem in whose step this one was posed. A root has none. |
| `construct` | term | How it was posed: the parent's requirement with the construct chosen there in its hole. A root has none. |
| `requirement` | term | What it must make true. |
| `rows`, `context` | integer | The rows of its space, and the number of its leaves. |
| `spent`, `classes` | integer | The work spent under it, and the classes stored during its steps. |
| `outcome` | integer | 0 for still open when the search ended, 1 for solved, 2 for every route at an end, 3 for closed as not determined by its rows. |
| `answer` | term | The requirement with the accepted term in its hole. An unsolved problem has none. |
| `bits` | integer | The bits of the best description of its wanted column: the best one found without an answer, less the evidence of the answer once there is one. |

The steps have one row for each step:

| Column | Type | What it holds |
|:--|:--|:--|
| `problem` | row of the problems | The problem it was a step of. |
| `route` | integer | The route that was stepped, as its number in `*route-names*`. |
| `predicted`, `spent` | integer | What the route said the step would cost, and what it cost. |
| `classes` | integer | The classes stored during it. |
| `ended` | Boolean | True when the route had nothing left to try after it. |

A step of a problem contains the steps of the sub-problem that its route advanced. So the work of a search is the sum of `spent` over the steps of its root problem.

For the task that asks for the sum and the product of two integers as a tuple, the problems are these three rows:

| Row | `parent` | `construct` | `requirement` | `outcome` | `answer` |
|--:|:--|:--|:--|:--|:--|
| 0 | none | none | `(= ?h wanted)` | 1 | `(= (tuple (+ x0 x1) (* x0 x1)) wanted)` |
| 1 | 0 | `(= (tuple ?s0 ?s1) wanted)` | `(= ?s0 wanted)` | 1 | `(= (+ x0 x1) wanted)` |
| 2 | 0 | `(= (tuple ?s0 ?s1) wanted)` | `(= ?s1 wanted)` | 1 | `(= (* x0 x1) wanted)` |

A record holds cells only. When a task ends, the problems of its search are turned into rows and let go, so one record can be kept through a run of many tasks. The columns come as a list of variables with their columns, which is the form of a problem's leaves: a bank or a problem can be given them. One test poses a problem on the steps of four small searches and the search returns `(< predicted spent)`.

**What it was checked against.** `make record` runs the 339 held-out tasks of X4 in the default search (arm 2) with one record, which comes to 4,940 problems and 21,512 steps on the kernel as it is since your rulings of 2 December on the audit's list (4,138 and 16,352 before them). Two checks were made on it.

- The cells in the steps of the root problems add up to 2,198,900,431, which is the total of the ledgers.
- The table of steps of the root problem by verdict and route is the one that `gates/anatomy.lisp` prints, on all 33 of its lines. This comparison was made twice: before `decode` was removed, when the record had 4,102 problems, 16,243 steps and 2,079,708,451 cells, and again on the kernel after it. That script gets it by wrapping four functions of the kernel. Here it is one sub-space, two columns moved along maps, and one group-by. Since the rulings the group-by is the kernel's `tally` (`reflect.lisp`), and the script only prints.

**What the record shows that the anatomy script could not.** The anatomy script sees the steps of the root problem only. The record has every step, so the cost a route predicted can be set beside the cost it had, for each kind of problem:

| The problem's hole | Route | Steps | Cells spent, for each cell predicted |
|:--|:--|--:|--:|
| root | leaf | 2,155 | 4.5 |
| root | tabulate | 5,362 | 9.8 |
| root | aggregate | 1,483 | 11.2 |
| root | scan | 343 | 8.1 |
| root | reorient | 362 | 428 |
| length of a tabulate | leaf | 800 | 1.2 |
| element of a tabulate | leaf | 744 | 6.2 |
| element under an aggregate | leaf | 4,602 | 12.6 |
| start and step of a fold | leaf | 626 | 12.5 |

The table is the reader `route-calibration` on the kernel as it is since the rulings of 2 December. Before them the eight rows that were there read 4.1, 10.1, 11.0, 8.3, 0.9, 6.4, 12.6 and 13.3, on 207 to 4,248 steps. The reorienting route is new as a route. Its prediction for the step that makes its test is the number of rows of its problem, which is far too low; at the root it spends 2.5 million cells in all, 0.1% of the run.

The leaf route's prediction is about right for a length, low by 4 times at the root, and low by 13 times where the requirement was pulled back through an aggregate or a fold. A correction by route alone would therefore be wrong: the same route is out by different factors on different kinds of problem. This bears on the choice of route, which is one of the two places where the gate of X4 is lost (see experiment X4).

The problems themselves can be counted by how they were posed. This is the reader `construct-table`. On these tasks a fold posed 549 problems and 83 were solved, with 656 million cells spent under them. An aggregate posed 3,596 and 76 were solved, with 532 million cells. The element of a tabulate was posed 124 times and solved 10 times, with 995 million cells. The work under a problem includes the work under its sub-problems, so these figures overlap and do not add up to the total of 2,199 million. (Before the rulings a fold posed 417 and one was solved, and an aggregate posed 2,936 and 10 were solved. A sub-problem now counts its own candidates, so the evidence rule no longer closes it on the count of the problem it serves.)

**What it cost.** These figures are of this change alone, against the kernel as it stood just before it. The kernel grew by 222 lines, from 5,124 to 5,346, of which `record.lisp` is 127. Its score on `../measure_complexity.sh` went from 1,893 to 1,943, which is 2.6%: 25 for `record.lisp`, 10 in `synth.lisp`, 6 in `values.lisp`, 4 each in `codec.lisp` and `store.lisp`, and 1 in `task.lisp`.

**The two rulings that changed the kernel.** After your rulings of 2 December on items 14 and 16, `none` was added and the slot in which a space kept a map was removed. Neither changes what a search does. Gates X1 and X2 and the gate's own run of X3 print the same counts before and after. So do `gates/record.lisp` and `gates/anatomy.lisp` on the 339 held-out tasks of X4, to the cell: 2,127,870,520 cells, 4,138 problems and 16,352 steps. The only figures that differ are those of seconds, and the three of X1 that are read off the heap's usage, which also differ between two runs of one copy. The kernel went from 5,402 lines to 5,401. Its score on `../measure_complexity.sh` went from 1,956 to 1,957, with 2 more in `values.lisp` and 2 fewer in `store.lisp`. There are 72 tests, one more than before.

Several choices were made here that the plan does not make. They are items 12 to 17 of the list of decisions below, and you ruled on all six on 2 December.

## What is not built

- **The splitting laws as terms.** Requirements are terms (see above), and the laws by which a construct splits one are still host code.
- **The self-call row** of the refinement table. The coarse row that needs verb tables belongs to Stage C.
- **The general residual of the decode row.** A residual is recognised when it is constant, or is the column of a class of up to three nodes. And for a sequence, neither the near miss nor the residual may itself bind a variable, as a `tabulate` or a `scan` does. The corrected term puts both under a new binder, bound variables are named by their depth, and the renaming that would allow it is not built.
- **Nested conditionals**, and conditionals inside a requirement that has no exact target.
- **Selection over all alignments.** The aligned route takes the leftmost one only.
- **Carried-over pieces that nothing here needs yet**: anti-unification and abstraction. They belong with the library, in Stages C and D. Persistence is built in its smallest form: a library file that is written and read back.
- **The contract on requirement simplification** has nothing to test, since there is no simplifier.
- **Operators on terms and on maps.** A cell can hold a term or a row, and nothing in the grammar reads one: no operator takes a term apart, runs it, or follows a map, and none asks whether a cell is `none`. So a requirement whose hole has the type of a map or of code (§5.9) can be stated, and a search for it would find only a leaf.
- **A search that reads the record.** The record is written, and three readers of it are kernel functions (`reflect.lisp`): counts of moves by route, a table of constructs, and counts of use. Nothing in a search reads them yet: the scheduler's predictions are not corrected from the first, the routes are not ordered from the second, and names are not priced from the third unless a caller sets `*name-counts*`. The memo of §7.4 is not built. Replay reads the library of solutions and not the record, and belongs to Stage C.
- **Labels in the record.** The plan's derivation space has the labels of a problem's inputs and target among its columns. They are not written. Labels exist only while a vocabulary is in scope, and how the labels of a whole column become one cell is not settled.
- **Unnesting a column of terms into an instance space**, which anti-unification needs (§5.4). It was measured in a scratch copy at about 40 lines and is not in the kernel.
- **Two written forms.** The type of a row has no code, since a code does not name a space. A quoted term is printed as `(quote ...)` and is not read back by `parse-term`.

## Decisions that the plan did not make

Each of these came from a result, and each has a switch and a measurement in `gates/results/x3.txt`. You have approved the first three.

1. **`try` is in the grammar.** With it, `shift-seq` is `(try (at x0 (+ i k)) 0)` and no spec of the ladder needs a conditional. Without it the right conditional is found at 4.3 million cells, and at a billion cells it is still held under the size-order rule: terms without a conditional had been ruled out up to 11 of the 12 nodes required with the look-ahead, and 10 without.
2. **The evidence rule.** A fit is accepted only if naming it, by its place in the order of search, is a shorter description of the target than the best description without it: the outputs written out, or a small class with its corrections. This is §6.3's rule 4 used as the test of acceptance. It is what stops the search on `argmax-corr`, whose three outputs carry ten bits. Without it `argmax-corr` returns an impostor that is right on 30 of 201 held-out rows, `best-shift` returns one that is right on 55, and the ladder takes 3.1 times the work. `make naming` measures two other ways to price a fit; see below. Since 2 December a fit that an aggregate, fold, selection or index route puts together is measured by its place among the candidates of the problem that found its last part, and those candidates no longer count toward the problem that the route serves (the audit's item 4, at your ruling).
3. **A requirement is reoriented when the rows support it.** If a few cheap columns determine the target and every group of rows that agree on them has at least two rows, the problem can be solved on those columns alone. This is §5.4's reorientation applied to a requirement. As first built the problem was then solved on those columns and nowhere else. Since your ruling of 2 December on the audit's item 4 it is one route among the others (`*use-projection*` is `t`), and a smaller term that another route finds is the one held. On `map-adjacent` that is what happens: the search ends with a program that is right on 76 of 201 held-out rows, the rival check reports the spec as not determined, and 11 specs are sound in place of 12. With the route taken alone (`:alone`) the spec is sound. Both were measured, and the audit section has the table.
4. **Smallest first, across routes.** The first fit is held while routes that could still find a smaller term go on, until none is left or confirming has cost as much as finding. The rule is strict, with no cap, for any term that is found ahead of its size: a conditional, and a term found through an inverse, through the decode row, or through the index row. A strict term is accepted only when the plain enumeration has in fact covered every smaller size. Confirming costs 2.6 times the work of accepting the first fit (186 million cells against 72 million), and on this ladder accepting the first fit changes no verdict. Before the audit the figure was 2.0 times, because the limit on confirming was set a step too early and many held terms were accepted with little confirmation or none. The strict form is what stops `map-adjacent` from returning a term found through an inverse that is right for `+` and `-` and wrong for `*`.
5. **Rivals of the same size.** After a program is accepted, each sub-term is replaced in turn by another term of the same size that had the same column, and the two programs are compared on fuzzed rows. If they differ, the task is reported as not determined. This is the check of §5.5. The other terms come from the level of the bank as it was stored. Since 2 December they also come from the early comparison, which after its first fit compares the rest of the level and keeps every further fit (the audit's item 1, at your ruling).
6. **The scheduler** gives the next step to whichever route predicts the cheapest one. There are no shares set by hand.
7. **A bound on stored classes for each task**, because the first run at a billion cells exhausted a 20 GB heap.
8. **A fuel limit for each cell** when a bank evaluates by column, of 100,000 units. The plan's VM has one (§7.1); the bank did not, and nothing in the sixteen specs needed it. With library functions in scope that take a length, a candidate asked for a sequence of 77 billion elements.
9. **The library in scope.** A function entered from a solved task is an operator of a search only while the library names it. The spec `scan` of the ladder has the name of the primitive `scan`, and its solution used to stay visible to every later search in the same process.
10. **The early comparison is part of the search.** A candidate of the wanted type is compared with the target before its level is stored, and as soon as its arguments exist. It is described under experiment X4, where it is arm 2. You ruled on 2026-12-01 that it is kept, so `*use-early-comparison*` is now `t` by default. On the ladder it changes no verdict and takes the work from 243 to 186 million cells (211 to 140 before the audit fixes); on the battery of X4 it takes the work from 4,473 to 2,128 million and solves 298 tasks where the search without it solves 269 (4,017 to 1,920 million, and 299 against 276, while `decode` was an operator). The measurements in the sections between this one and experiment X4 were made before the change and were not run again. The library file that X4 reads was made before it too, but for the six entries that were replaced on 2 December.
11. **An integer word is scored by the bits it tells, where the plan scores it by a share** (§6.5, step 4). The plan's score chose words of two labels that say almost nothing about a target. The reason and the measurement are under experiment X4. The plan's rule is still there as `:int-score :share`. You ruled on 2 December to keep the score in bits.

12. **A term in a cell is equal by its spelling.** Two cells are equal when they hold the same term, and not when two terms denote the same column. A quoted term is written by the codec in the scope where it stands; v1 kept a scope in the type. You ruled on 2 December to leave this as it is, and asked whether the rewrites by laws could make the spelling canonical. They could, and nothing does so yet. `laws.lisp` rewrites a term to a normal form in two ways: by the laws kept (`normalize-by-rules`), and by the table of every collision of one bank (`normal-form`). Both need a law book, and only gate X1 and the tests collect one. A search collects none, and inside one bank it needs none: every term it builds is made from the one term that each class keeps, so of two spellings of one column only the first is built upon. The terms of a record are put together across banks and by the routes, so two spellings of one function can both be written there. Three things stand between the rewrites and the record. A collision in the bank of a task says that two terms agree on that task's rows, which is not a law; the collisions of X1 are laws because its banks hold every row of a small field. A search would have to be given a book of such laws for its own operators. And the order that says which side of a law is the normal one rests on the order in which terms were made, so one term can have two normal forms in two processes; that is item 6 of the list "Confirmed, and left for your decision" in the section on the audit. How many cells of a record would become equal under the rewrites was not measured.
13. **How a problem was posed is recorded as a requirement.** The construct chosen has the type of the hole it fills, so the constructs of problems of different types would not make one typed column. What is recorded is the parent's requirement with the construct in its hole, such as `(= (tabulate ?n (lambda (v0) ?e)) wanted)`, which is always a Boolean term. So that the link can be read, the hole of a sub-problem is now the hole that the construct left open: the requirement of a length reads `(= ?n wanted)` where it read `(= ?h wanted)`. You ruled on 2 December to keep this: what is stored is the parent's requirement, pulled back.
14. **A cell that has nothing to hold is `none`, which is a status of its own.** A map need not be total, and a row without an image holds `none`. So does any cell of the record that has nothing to hold. As first built these cells held a fault. You ruled on 2 December that `none` and a fault must be distinct types, and noted that the same problem had occurred in v1. It is built, and described under "The record of a search" above. One choice in it is mine: `try` does not replace `none`. `try` is how a program observes a failure, and if it replaced `none` as well, a program could not tell a missing cell from a failed one.
15. **A route and an outcome are written as numbers,** because a cell cannot hold a name. `*route-names*` lists the routes in the order of their numbers. You ruled on 2 December that integers are fine for now.
16. **Every map is an ordinary column.** As first built, a space kept its first map in a slot of its own, and every other map was a plain column. You asked on 2 December why not all of them. The only reason had been the size of the change, since every route of the synthesizer that unnests read the map out of the space. It is now built: a space is its number of rows, a name and its own number, `explode` and `subspace` return the map beside the new space, and `reindex` and `collect` take a map. The audit had found that a space with one built-in parent allows only a tree of spaces, and that a map could not be partial (its section 4.3 A, point 2). This item and item 14 answer those two points.
17. **The steps are a second space.** The plan's derivation space has one row for each problem. The audit asked for the predicted and the actual cost of each step (its §6.1), and those are rows of a second space, joined to the first by a map. Also, "the bits of the best answer" is taken to be the best description found without an answer, less the evidence of the accepted term, rounded up to a whole number. You ruled on 2 December that two spaces are fine.

18. **An integer constant that is not listed counts by its bits.** You ruled on 2 December that a constant which a search writes for itself is priced in bits until evidence shows otherwise. The enumeration is given its constants in `*constants*`, each with a size, and by default those are 0 and 1 at one node each. The decode row can write another, such as the 7 of "add 7 to every element", which it reads off the rows. Until this ruling such a constant counted one node whatever its value. It now counts the bits of its code divided by the bits of the constant 1, and never less than one node. The code is the one that `codec.lisp` writes for an integer inside a term, in which 1 takes 4 bits. The table and what the rule changed are under "Four follow-ups on the ten". The rate is 4 bits to a node, so that the rule agrees with the listed constants at 1. With it 2 counts a node and a quarter. You were asked about the rule twice on 2 December. In the other session you answered, in your words: "OK to use the zigzag bit length, normalized 1 is one node." That can be read as the rule as built, or as the plain bit length of the integer's place in that order, divided by the 2 bits of the constant 1, which gives 2 a node and a half. Asked which was meant, you confirmed the rule as built.

You have ruled on all eighteen. The list headed "Confirmed, and left for your decision" in the section on the audit has your rulings of 2 December after it.

Two rows of the table did not pay. The inverse row, fed by the solvers of gate X2, changes no verdict on the ladder. Under the first scheduler it added 10% to the ladder's work. Before the audit the ladder took 13% less work with it than without (140 million cells against 161 million). With confirmation as it now is, the ladder takes 19% more work with it than without (186 million against 157 million). Before the decode row changed, 28 of the 29 million cells of that difference were on `seq-corr`; it was not taken apart again. On `map-adjacent` the row gives a smaller term for the length, of 9 nodes, where the search without it settles on a conditional of 10. The index row changes nothing on the ladder, to the cell, and on the three tasks made for it saves 3% and 9% of the cells on two and a third on the smallest. Both find a term ahead of its size, and both are held under the size-order rule. In the prototype the inverse row made two searches 60 to 150 times cheaper, but there a term found through an inverse was accepted at first fit.

## What the measurements showed

- The size-order rule is dear. On five small conditional tasks it cost 11 to 2,465 times the work of finding the conditional, and the types-only look-ahead cut that by only about 1.25 times.
    - Because `(if g a b)` is assembled from three classes already in the bank as soon as enumeration reaches `max(|g|, |a|, |b|)`, it is found well ahead of its combined size (`1 + |g| + |a| + |b|`), but cannot be proven smallest or accepted until bottom-up non-`if` enumeration finishes every smaller size and finds nothing simpler.
- A row that finds a term ahead of its size does not pay while that term must wait for every smaller one to be ruled out. This holds for the inverse row and for the index row.
- The scan row pays where a task needs it, by three to five orders of magnitude on the smallest cases, and costs 3.0 times the cells on a task that looks like a scan and is not one. The decode row pays where a task needs a constant that is not in scope: adding 7 takes 1,907 cells with it and is unsolved at 162 million without. On the ladder and on the battery of X4 it changes no verdict and about 1% of the cells, now that it writes its correction at its true size.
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

`make naming` runs the same three ladders under three measures of a fit. Nothing else differs between the runs of one count of distractors. The switch is `*price-by-names*`, and it is `nil` by default.

- *By its place in the search* (`nil`, the default): one bit and the logarithm of the count of candidates that were compared before the fit. This is decision 2.
- *By the flat price of its names* (`t`): the code of its term (`codec.lisp`), in which each operator costs the bits to pick one of the names in scope.
- *By names priced by use* (`:use`): the same code, with each name priced by minus the logarithm of its share of the uses in accepted programs. This is the plan's price of a name (§7.1, change 5). It was built on 2 December, at your ruling, as a measurement. Every name in scope starts with one use, so a name that no program has used still has a price, and the prices are the lengths of a complete prefix code.

**The counts of use enter nothing but the bits of a fit.** They are read once, when a task starts (`*name-counts*`). No size of a term, no level of a bank, no order of enumeration and no prediction of the scheduler reads them, so a search under any of the three measures enumerates the same candidates in the same order until a fit is judged. A test checks that sizes do not depend on the counts, and that a small task returns the same program under all three measures. With the switch at its default, none of the code that prices names runs.

For the ladder, the accepted programs are the definitions of the 51 functions in `gates/results/library.sexp`: 188 applications of 22 names. `length` is applied 31 times, `+` 25, `at` 22, `<` 18, `scan` and `-` 11 each, `tabulate`, `gather` and `where` 10 each, `*` 9, `if` 8 and `fold` 6. With no distractor in scope a name costs 5 bits at the flat price. By use `length` costs 2.6 bits, `+` 2.9, `at` 3.1, `scan` 4.1, `tabulate` 4.2, `*` 4.3, `if` 4.5 and `fold` 4.8, and a name that was never used costs 7.6.

| Distractors | Measure of a fit | Sound | Not determined | Unsolved | Impostors | Cells |
|--:|:--|--:|--:|--:|--:|--:|
| 0 | its place in the search | 12 | 4 | 0 | 0 | 186 million |
| 0 | the flat price of its names | 8 | 8 | 0 | 0 | 33 million |
| 0 | names priced by use | 8 | 7 | 1 | 0 | 419 million |
| 20 | its place in the search | 10 | 3 | 2 | 1 | 926 million |
| 20 | the flat price of its names | 8 | 6 | 2 | 0 | 1,054 million |
| 20 | names priced by use | 8 | 4 | 4 | 0 | 1,747 million |
| 40 | its place in the search | 11 | 2 | 1 | 2 | 824 million |
| 40 | the flat price of its names | 8 | 5 | 3 | 0 | 1,672 million |
| 40 | names priced by use | 8 | 4 | 4 | 0 | 2,071 million |

All nine rows were measured on 2 December with the kernel as it now is. The rows by place therefore differ from the table of the section before this one, which is older than the exact scheduler, the early comparison and the audit fixes; which of those moved a count was not isolated.

- **Neither price of names returns an impostor on the ladder.** By place there is one with 20 distractors in scope and two with 40. With 20, `sum-all` returns `(try (max-all (prefix-sums x0)) 0)`, which is right on 114 of 201 held-out rows, on a margin of 1.2 bits. With 40, `seq-corr` returns `(try (sum-all (zip-mul x1 x0)) 0)`, which is right on 123, on a margin of 22.7 bits, and `argmax-corr` returns a program that is right on 50, on a margin of 1.7 bits.
- **By use, the same eight programs are accepted as at the flat price, on larger margins.** With no distractors the margins are 0 to 6.6 bits larger: `inc-all` 26.0 bits against 23.0, `len-all` 5.3 against 3.0, `positions` 41.1 against 36.0, `shift-seq` 69.6 against 63.0, and `copy` 43.0 under both. The price by use is also the steadier of the two as the library grows, because a distractor that no program has used takes little of the code. Between no distractors and 40, the margin of `shift-seq` falls from 63 bits to 53 at the flat price, and from 69.6 to 68.3 by use. One margin is smaller by use. With 40 in scope `dbl-all` is solved as `(zip-sub x0 (neg-all x0))`, which calls two distractors. A name never used costs 7.9 bits there by use and 6 at the flat price, so the margin is 33.2 bits against 37.0.
- **The four sound programs that the flat price refuses are refused by use as well, and the names are a small part of the reason.** Each was traced (`gates/results/audit-3.3/removal2/diag12.out`).
    - `sum-all` has four rows. Its fold costs 30.0 bits at the flat price and 27.8 by use, and writing the four outputs out costs 23.0.
    - `prd-all` has four rows. Its fold costs 33.0 bits at the flat price and 32.2 by use, against 27.0.
    - `filter` has seven rows. Its program costs 54.0 bits at the flat price and 50.9 by use, against 50.0, so by use it is 0.9 bits short. The program applies `call`, which no definition of the library applies, so `call` costs 7.6 bits by use where it costs 5 at the flat price.
    - `map-adjacent` is refused on a part of it. The problem for its length has few distinct outputs, and it is closed as not determined: any term of 5 nodes costs at least 20 bits at the flat price, or 15.3 by use, and writing those lengths out costs 11.0.

    A fold of six nodes has two names, which are 10 of its 30 bits at the flat price. Pricing them by use gives back 2.2 bits for `sum-all` and 0.8 for `prd-all`, where 7 and 6 are wanting. So what refuses a spec of four rows is the whole code of the term set against a few outputs, and not the price of its names.
- **By use the search goes on longer before it gives a spec up.** Under either price of names a problem is closed as not determined when even the cheapest term of the next size would cost more bits than the best description without it. By use the cheapest name costs 2.6 bits and not 5, so that point comes later: for `sum-all` at 8 nodes where it came at 7, and for `prd-all` at 10 where it came at 8. `sum-all` takes 33,404 cells where it took 13,454, and `prd-all` 267,856 where it took 49,406. With no distractors, nearly all of the difference in the table is one spec: `seq-corr` runs to its whole budget of 400 million cells by use and ends unsolved, where the flat price closes it as not determined at 14.7 million. The other fifteen specs take 18.6 million cells by use and 18.2 million at the flat price.

**On the battery of X4** (`make x4-measures`: arm 2 on the 339 held-out tasks, under each measure). The counts there are of the programs that the plain arm returned on the 340 tasks kept for counts: 701 applications of 57 names. With the 51 library functions in scope a name costs 7 bits at the flat price. By use the library functions that were used most cost 4.9 to 5.1 bits, and a name that was never used costs 9.6.

| Measure of a fit | Sound | Impostors | Not determined | Unsolved | Cells |
|:--|--:|--:|--:|--:|--:|
| its place in the search (arm 2 as it is) | 298 | 6 | 10 | 25 | 2,128 million |
| the flat price of its names | 291 | 6 | 13 | 29 | 2,348 million |
| names priced by use | 295 | 6 | 9 | 29 | 2,262 million |

The flat price loses nine of the tasks that place solves soundly and gains two. The price by use loses three (`task-0213`, `task-0628`, `task-0946`) and gains none. The six impostors are the same six tasks under all three measures, so no price of names removes an impostor of the battery.

So the price by use is the better of the two prices of names, and on what was measured it does not do better than the measure by place. Against the flat price it gives larger margins, is steadier as the library grows, and loses three tasks of the battery where the flat price loses nine. Against place it returns no impostor on the ladder, where place returns up to two, and it removes none of the six on the battery. It refuses four sound programs of the ladder that place accepts, and three of the battery. What no price of names mends is the short spec: with four rows, a fold costs more bits than its outputs whatever its two names cost. The default is unchanged, and a fit is measured by its place.

Two limits of this measurement. The counts are small, and they come from other tasks: the ladder is priced by the 188 applications in the library's definitions, and the battery by the 701 applications in the plain arm's programs on the half kept for counts. And a count was taken once for each measurement, where the plan's price would follow the library as it grows.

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

**A constant that a search writes for itself** (decision 18). The table above is about constants that the enumeration is given. A search can also write a constant it was not given: the decode row reads an offset or a scale off the rows. Until 2 December such a constant counted one node whatever its value, so `(+ x0 100)` was as small as `(+ x0 1)`. At your ruling an integer constant that `*constants*` does not list is now priced by its bits. Its size is the bits of its code divided by the bits of the constant 1, and never less than one node. The code is the one that `codec.lisp` writes for an integer inside a term. The integers are put in the order 0, -1, 1, -2, 2 and so on, and the place of an integer in that order is written in the Elias-delta code: 1 bit for the first place, 4 bits for the next two, 5 for the next four, 8 for the next eight, and so on as the table shows.

| Constant | Bits of its code | Nodes |
|:--|--:|--:|
| 0 and 1, which are listed | 1 and 4 | 1 |
| -1 | 4 | 1 |
| 2, 3, -2, -3 | 5 | 1.25 |
| 4 to 7, -4 to -7 | 8 | 2 |
| 8 to 15, -8 to -15 | 9 | 2.25 |
| 16 to 31, -16 to -31 | 10 | 2.5 |
| 32 to 63, -32 to -63 | 11 | 2.75 |
| 64 to 127, -64 to -127 | 14 | 3.5 |

A constant that is listed keeps the size its entry gives, and a constant of any other type counts one node. The enumeration is not touched by the rule: it is given listed constants only, so its levels are what they were. What changes is the size of a term that the decode row proposes. With that size change what the size-order rule must rule out before the term is accepted, and which of two terms that fit is the smaller. These effects were measured.

- *The doubling functions are found without the constant.* `(* x0 2)` is now 3.25 nodes and `(+ x0 x0)` is 3. So the library's `dbl` is found as `(+ x0 x0)`, and the step of `dbl_all`, and of `dbl-all` on the ladder, as `(+ v1 v1)`. Each is right on every held-out row. `gates/references.sexp` has the two new programs, and the row rule gives every library task the same rows with them.
- *On the tasks of `make rows`* adding 7 takes 1,907 cells where it took 1,316, and multiplying by 5 takes 244 where it took 190. The term with the constant is larger, so more is ruled out before it is accepted.
- *On the ladder* no verdict changes, and the work changes by 6 cells in 186 million, all on `dbl-all`.
- *On arm 2 of X4* every one of the 339 held-out tasks has the same verdict and the same program, and the work is 1.0% more: 2,128 million cells against 2,106 million, with the library and the operators otherwise the same. I did not trace where the 22 million cells go.

The rate of 4 bits to a node is taken so that the rule gives one node at the constant 1, where the list does. You confirmed the rule as built on 2 December. The alternative that was put to you, the plain bit length of the integer's place divided by 2, gives 2 a node and a half, 8 to 15 two and a half, and 100 four. One thing about the rule is not settled by a measurement: the rule and the table at the head of this part answer different questions. That table put 2 into the enumeration, where a node and a half did better than one node or two. The rule prices a constant that a route writes, and gives 2 a node and a quarter. To enumerate 2 at the rule's price it would be listed in `*constants*` at 1.25; that was not run.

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

**Whether a task's rows suffice** (`make sufficiency`, which `make tasks` runs). A benchmark task has a known truth, so the question can be put before any search: is the truth a shorter description of the outputs than the best description without it, and by how many bits? The truth is a program in the kernel's language (`gates/references.sexp`: the kernel's own program for the 51 it finds, and one written by hand for the other ten; the six that were written with `decode` were replaced on 2 December by the programs the kernel now finds for those operators, and the two doubling programs once more that day, when a constant came to be priced by its bits). The best description without it is the outputs written out, or a term of up to three nodes with its corrections. A margin of 12 bits is one false positive in about four thousand.

The task file is now made by this rule. Each task keeps its first ten rows, and is given further rows, drawn as the held-out rows are, until the margin is reached. 54 of the 61 keep ten rows. Seven are given more: `dedup_adj` 19, `head` 27, `count_distinct` 33, `abs` 16, `filter_even` 12, `map_adj_max` 11 and `take_n` 11. With them `dedup_adj` and `count_distinct` are no longer reported as not determined: they are unsolved, which is the accurate verdict. The first version of the rule drew the further rows as the given rows were drawn, with two to five elements, and `head` never reached the margin: only an empty sequence tells it from `(at x0 0)`, and no further row was empty. So the further rows are drawn from the whole distribution.

That rule does not see a wrong program that is as short as the truth and that the rows happen not to exclude. So the generator has a second clause. A variant of the truth is the truth with one occurrence of one sub-term replaced by a parameter of the task or by a small constant. Every variant that is a different function, as far as the rows it is judged on can show, must be contradicted by some given row. A variant is judged on the rows that the task could be given and on 200 judging rows, which are drawn for that purpose and used for nothing else. Until 2 December it was judged on the held-out rows, so the rows that score a program had a part in choosing the rows it is found from. The audit objected to that, and it is repaired. No task's rows changed with the repair. With both clauses 13 of the 61 tasks are given more than ten rows, 690 rows in all where there were 610. On that file the library gives the same counts as before: 46 alone, 40 as a ladder, 51 in passes, with no impostor in any of the three. The clause closes the cases it describes and no others. The length of `take3` under the graph size is a different program from the truth and not a variant of it, and it is still returned; and with 2 in scope `running_min` now starts from `(+ 2 (length x0))`, which is not a constant. The general form of the clause is to test the rows against the programs that searches return, and that makes the benchmark depend on the kernel that is being measured.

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

The tests are in `tests/audit.lisp`. Of the 21 tests written in the first round, 19 fail on the kernel as it stood at the audit (`git show acdef21:v2`). The other two cover defects that the section above lists as mended earlier, under the words "each has a test now": two of the six had none. A 22nd test was added with the change to the decode row, which is described below. Three more came with your answers of the same day, for a constant priced by its bits, for names priced by use and for the constants of the word grammar, so the file has 25.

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

The last row is a check and not a change to X4. `make library` was run again with the kernel as mended. It finds the 51 functions it found before and `concat` as well, and all 52 are sound on every held-out row. Five functions come out as another program. In four of them, `init` and the three `map_adj` functions, the earlier program took its length from `(fold 0 (lambda (v0 v1) (- (length x0) 1)) x0)`, a term that was accepted before the leaf route had been allowed to look for a smaller one. Which fix lets `concat` be found was not isolated, and the earlier file was made before the early comparison too, so not all of the difference is the audit's. X4, `make ceiling` and `make anatomy` were all run with the earlier file of 51, which is still `gates/results/library.sexp`; the new one is beside it as `library-after-audit.sexp`. Whether X4 should move to the new file is yours to say: it would add the battery tasks made with `concat` to the 679 that are scored. (Since your answers of 2 December, six entries of `gates/results/library.sexp` are replaced, and `library-after-audit.sexp` can no longer be read, because it is written with `decode`. `library-after-removal.sexp` holds the same 52 functions without it.)

**A correction to the paragraph above.** It reports the schedule in passes, which is the one that writes the library file. The same run also poses the 61 tasks as a ladder, and there the kernel as mended does worse than before the audit: 38 sound programs where there were 40, and one impostor where there was none. The impostor is for `take3`: `(tabulate (+ (length (take2 x0)) (length (map_adj_add (take2 x0)))) (lambda (v0) (at x0 v0)))`, returned at the task's whole budget of 100 million cells. A term that is still held when the budget ends is returned as the answer unless it is a conditional or was found ahead of its size, and the work fits that; I did not trace it further. This was so after the first round of fixes, and this file did not say it. The change to the decode row did not alter it (`gates/results/library-after-audit.txt` and `library-after-decode.txt` both show it).

**Section 3.3 of the audit: your rulings of 2 December, and what was done.** That section lists four things as smuggling or leaks. The table above is the first round's; where this part gives a newer figure, this part is the present one. The scripts and outputs behind this part are in `gates/results/audit-3.3/`.

1. *The operator `decode`: changed, as you agreed.* The decode row reads a correction off a near miss and its target. It used to return `(decode m r)`, and `decode` added an integer to every element of a sequence, or one sequence to another, in one node. The audit's objection is that a map over a sequence then costs one node, where every other route pays for a `tabulate`. The row now writes the corrected term with the operators of the search, at the size they have: `(+ m r)` for an integer, and `(tabulate (length m) (lambda (v0) (+ (at m v0) r)))` for a sequence, with `(at r v0)` in place of `r` where the residual is itself a sequence. It proposes nothing that the operators in the grammar cannot write. What the row still supplies is a constant that is not in scope, read off the rows. `test-decode-row` in `tests/synth.lisp` is rewritten for this, and `tests/audit.lisp` has one more test, so there are 63.

    | Measurement | `decode` in one node | The row as it now is | No decode row |
    |:--|--:|--:|--:|
    | The ladder of X3: verdicts | 12 sound, 4 underdetermined | the same sixteen | the same sixteen |
    | The ladder: cells | 181.2 million | 186.1 million | 183.6 million |
    | The 61 library tasks, in passes | 52 found, all sound | the same 52, all sound | not run |
    | The 61 library tasks, each alone: cells | 1,049.10 million | 1,049.12 million | not run |
    | X4, arm 2, the 339 held-out tasks: sound | 299 | 298 | 298 |
    | X4, arm 2: impostors | 6 | the same 6 | the same 6 |
    | X4, arm 2: unsolved | 24 | 25 | 25 |
    | X4, arm 2: cells | 1,920 million | 2,080 million | 2,097 million |

    - *On the ladder* `inc-all` is now `(scan 0 (lambda (v0 v1) (+ v1 1)) x0)` at 782 cells, where it was `(decode x0 1)` at 44, and `dbl-all` is `(scan 0 (lambda (v0 v1) (* v1 2)) x0)` at 1,095 cells, where it was `(decode x0 x0)` at 72. Of the 4.9 million cells that the ladder takes more, 4.2 million are on `seq-corr` and 0.5 million on `map-adjacent`. I did not trace what the row does on those two.
    - *On the library* the same 52 functions are found, and none is written with `decode`. Six come out as another program: `inc_all`, `dbl_all` and `dec_all` as scans, `inc` and `dec` as `(+ x0 1)` and `(+ x0 -1)`, and `add_k` as `(scan x0 (lambda (v0 v1) (+ x0 v1)) x1)`. All are right on every held-out row. The file is `gates/results/library-after-decode.sexp`.
    - *On the battery* the row as it now is gives the same verdict and the same program as no decode row at all, on every one of the 339 tasks, with 0.8% fewer cells. So what the row bought there before, one task and 8% of the cells, came from the one-node price and not from reading the correction. Twelve programs of the earlier run were written with `decode`, all sound. Eleven of those tasks are solved now by another sound program, most of them through the library's own `add_k`, `inc_all` or `zip_add`, at 5 to 58 times the cells: `(add_k (min_el xs) xs)` where there was `(decode xs (min_el xs))`. The twelve tasks take 165 million cells where they took 35 million, and the other 327 tasks take 1.6% more. The twelfth, `task-0971`, is lost. Its answer adds `(last xs)` to every element of `(reverse (running_min ys))`, which was 6 nodes with `decode` and is 13 nodes as a tabulate. The row proposes that tabulate at 4.5 million cells, it fits, and it is held under the size-order rule; when the budget of 50 million cells ended, smaller terms had been ruled out up to 4 nodes of the 12 required.
    - *A term of the row's can now be accepted while a smaller one exists that another route would find.* The size-order rule waits for the plain enumeration to rule out every smaller term. A smaller term that needs a binder comes from another route, and those are cut off by the limit on confirming (decision 4). On a task that adds a parameter to every element (five rows, no solvers; `scripts/diag10.lisp`), the tabulate of 8 nodes was accepted when the scan route had reached 5 nodes, and a scan of 6 nodes fits. With `decode` at 3 nodes there was almost nothing smaller to miss. In the library run the scan is the one found.

    Three things were left as they were at that point, for you to decide. You ruled on the first two the same day, and the part after this one says what was done.

    - *The operator was still defined.* The library file that X4 reads, `gates/results/library.sexp`, was made before the change, and six of its 51 functions were defined with `decode`. The battery calls them by name. So to remove the operator, X4 had to be given a library without it. That was measured on a copy of X4's file with the six programs replaced, so that the same 679 tasks are scored: arm 2 gives the same verdict on every task and takes 1.3% more cells (2,106 million against 2,080 million).
    - *A constant that the row writes counted one node.* The row can write a constant such as 7 that is not among the constants in scope. The evidence rule prices it by the bits of its code. In the size of the term it counted one node, as any constant did that `*constants*` does not list.
    - *A sequence that binds a variable is passed over* (see "What is not built"). The one-node `decode` had no such limit. How often it matters was not measured. This one stands.

    At that point X4 had been run again in arm 2 only, as in the table here. It has since been run in all ten arms without the operator; the table under experiment X4 is from those runs.

2. *Operators and types written into routes: left as they are, at your ruling.* These are item 3 of the list below.

3. *The route that reorients a requirement is taken alone, after an enumeration outside the budget: measured, and nothing changed.* On arm 2 of X4, before the decode row changed:

    | Arm 2, the 339 held-out tasks | Sound | Unsolved | Reported as not determined, with no program | Cells |
    |:--|--:|--:|--:|--:|
    | As it is | 299 | 24 | 3 | 1,920 million |
    | With the route switched off (`*use-projection*`) | 303 | 23 | 0 | 1,926 million |

    The route is taken on some problem of 13 tasks, and at the root on one of them. All 13 are sound. The four tasks that change with the switch (`task-0029`, `task-0928`, `task-1069`, `task-1114`) change although the route is never taken on them. On three of them the cause is the enumeration that the route's test makes first: it stores the first two levels of the bank before any route runs. A near miss is then noted at candidate 5 to 10, where without that enumeration it is noted at candidate 265 to 632. The evidence rule's best description without a fit is the place of the near miss plus the bits of its corrections, so it comes out 5 to 7 bits shorter (on `task-1069`, 12.3 bits where it was 17.0), and the root is closed as not determined before the true program is reached. The fourth, `task-0029`, takes another path through the scheduler and was not traced. So what shows here is a defect of the evidence rule's measure and not of the route: the place of a candidate in the order of search depends on which route happened to enumerate first. That adds to what "The effect of naming" found, that the same measure depends on the size of the library.

    The other measure of that section, the flat price of names (`*price-by-names*`), was then run on the same tasks, with the decode row as it now is. It solves 291 tasks soundly where the default solves 298. It has the same six impostors, 29 unsolved tasks against 25, 7 reports of not determined with no program against 3, and takes 2,297 million cells against 2,080 million. It loses nine sound tasks and gains two. So on the battery, as on the ladder, flat names are not the remedy. The plan's price, built from counts of use, was then built as a measurement, at your ruling. On the same tasks it solves 295 soundly where the default solves 298, with the same six impostors; see "The effect of naming".

4. *The row rule judged variants on the held-out rows: repaired.* `gates/make-tasks.py` now draws 200 judging rows for each library task, from a random stream of their own, and `gates/sufficiency.lisp` judges whether a variant differs from the truth on those and on the rows the task could be given. It no longer reads the held-out rows, which are only copied into the task file. Nothing that is measured changed. The same 13 tasks are given the same 690 rows, the task file `library-tasks.sexp` is the same byte for byte, and so is the battery's. The supply file is the earlier one with the judging rows added. The other half of the audit's point stands: the variants are variants of the kernel's own reference programs. Six of those references were `decode` terms and are now the programs of item 1.

**Your three answers of 2 December, and what was done.** The part above left three questions with you. You answered: remove the operator; price a constant in bits until evidence shows otherwise; and measure the price of a name by use, with care not to break the enumeration. The scripts and outputs behind this part are in `gates/results/audit-3.3/removal/` and `gates/results/audit-3.3/removal2/`.

1. *The operator `decode` is removed.* It is gone from `ops.lisp` and from the evaluator's meter, and its name is no longer counted among the names in scope. The decode row stays, and writes with `+`, `*`, `tabulate`, `at` and `length`. The library file that X4 reads had six of its 51 functions defined with the operator. In `gates/results/library.sexp` those six now have the programs that the kernel finds for the same tasks today, and the other 45 entries are as they were, so the same 679 tasks of the battery are scored. A library file that was written with the operator can no longer be read. The morning's file is kept as `gates/results/earlier/library-with-decode.sexp`, and the morning's X4 files are in `gates/results/earlier/x4-with-decode/`.
2. *An integer constant that is not listed is priced by its bits.* This is decision 18. The table of sizes and the measured effects are under "Four follow-ups on the ten".
3. *The price of a name by use is measured,* as a third value of the switch `*price-by-names*`. It enters the bits of a fit and nothing else. The results are under "The effect of naming". It is the better of the two prices of names, and it does not take the place of the measure by place.

| Measurement | With `decode`, on the morning of 2 December | Without it, and with a constant priced by its bits |
|:--|:--|:--|
| Tests | 63 | 71 (five of the eight new ones belong to the record of a search) |
| X1, X2, X3 | pass | pass |
| X3, the ladder | 12 sound, 4 underdetermined, 186,128,449 cells | the same sixteen verdicts, 186,128,455 cells |
| `make rows`: adding 7, and multiplying by 5 | 1,316 cells, and 190 | 1,907 cells, and 244 |
| The row rule for the library tasks | 13 tasks given more than ten rows, 690 rows in all | the same task files, byte for byte |
| The 61 library tasks, in passes | 52 found, all sound | the same 52, all sound; `dbl` and `dbl_all` are found without the constant 2 |
| The 61 library tasks, each alone | 47 sound, 1,049,117,943 cells | 47 sound, 1,049,117,999 cells |
| The 61 library tasks, as a ladder | 38 sound, 1 impostor | 38 sound, the same impostor |
| X4, arm 1 (plain) | 276 sound, 5 impostors, 4,017 million cells | 269, 5, 4,473 million |
| X4, arm 2 (early comparison) | 299 sound, 6 impostors, 1,920 million | 298, 6, 2,128 million |
| X4, arm 3 (passes by type) | 301 sound, 6 impostors, 1,701 million | 300, 6, 1,883 million |
| X4, arm 6 (passes by type and tables) | 304 sound, 6 impostors, 1,687 million | 302, 6, 1,875 million |

The left column is from the kernel in which the operator was still defined and the decode row already wrote its correction at its true size. Its four X4 rows are older by one step: they are from the kernel in which the row still returned a `decode` term. For arm 2 each step between the two columns was measured, and the task that is lost and most of the cells came with the first step.

| Arm 2 of X4, the 339 held-out tasks | Sound | Cells |
|:--|--:|--:|
| The decode row returns `(decode m r)`, in one node | 299 | 1,920 million |
| The row writes its correction at its true size | 298 | 2,080 million |
| And the six library functions are defined without `decode` | 298 | 2,106 million |
| And a constant that is not listed is priced by its bits (the kernel as it is) | 298 | 2,128 million |

The last two steps change no verdict and no program on any of the 339 tasks.

*A side effect of the constant rule, which I caused and mended.* The grammar of words has the constants 0, 1 and 2, and it adds the 2 by hand, because 2 is not among the constants of programs. Under the new rule that 2 counted a node and a quarter. A candidate word may have five nodes at most, so the words with a 2 and four other nodes were no longer candidates: there were 24 candidate words on sequences where there had been 43, and 30 on integers where there had been 79, and the vocabulary chose other words. The arms of X4 that read the vocabulary, the anatomy and the ceiling had been run with that vocabulary before I saw it in the output of `make ceiling`. `vocab.lisp` now lists the three constants of its grammar for its own bank, so each counts one node there, and a test holds it. Those arms and measurements were run again, and the vocabulary is again the one of the morning, word for word. Every figure in this file is from the second runs. The first are kept in `gates/results/audit-3.3/removal2/invalid/`.

**Confirmed, and left for your decision.** Each of these is real, and each needs a choice that is yours, so nothing was changed. (You ruled on every item on 2 December. The list is kept as it was put to you. Your rulings and what was done are after it, under "Your rulings of 2 December on the list above".)

1. *A rival of the answer's own size can be missed, and the early comparison misses more of them.* On `task-0091` of the battery the search without the early comparison reports that the rows do not decide between `(odds_idx (filter_odd (shift1 xs)))` and `(odds_idx (filter_odd (tail xs)))`. With the early comparison it returns the first, which is right on 67 of 100 held-out rows, and names no rival. The arms with the early comparison have six impostors where the plain arm has five. They solve one of the plain arm's five (`task-0484`), and they have two that it does not: this one, and `task-0076`, which the plain arm leaves unsolved at its full budget. The cause is older than the early comparison. A rival is recorded only when a term of a class's own size falls into that class while its level is being stored (decision 5), and only the first two such terms are kept for a class. The search stops at the first fit, so the rest of the answer's level is stored only if something else goes on enumerating the same bank. On this task something did: the `tabulate` route's problem for the length shares the root's bank. With the early comparison the answer is found before its level is stored, and nothing stores it. Three courses are open. Leave it. Or, after a fit, go on comparing the candidates of that level that can be compared without storing anything new, and keep any further fits as rivals; that costs at most the rest of one comparison pass, and it does not reach the candidates whose arguments are not yet stored. Or store the whole level of every answer, which gives back most of what the early comparison saves. I would take the second, and have not measured it.
2. *The count for X3.* The script counts every report of underdetermination as correct, which is your reading. On the audit's strict reading only `foldl` is underdetermined in fact, which makes 13 of 16, or 14 if `argmax-corr` with its three rows is granted. `seq-corr` is the clear case. The audit reports that v1 and the prototype solve it from the same rows, and that the kernel misses it because the aggregate route reads only `(length xs)` for the length, where this spec needs the smaller of two lengths. I read the route's code as the audit does, and did not run v1 or the prototype on the spec.
3. *Routes narrower than the plan's table.* The aggregate route as just said. The inverse row takes solvers of two-argument operators only, and only from classes of the target's type. The `where` route takes `(length xs)` for its count and never an integer parameter. The fold route tries starts of one node only, and tells step functions apart on at most eight values of the accumulator. `gather`, and so selection, is over sequences of integers only. The tuple route makes pairs only. The split for a conditional finds a guard only when some class has exactly the needed mask. You ruled on 2 December to leave these as they are for now.
4. *Three places where one route decides for the others.* The route that reorients a requirement onto the columns that determine it (decision 3) is taken alone when the rows support it, and its first enumeration is outside the budget; this one was measured on 2 December, and the measurement is above. The tuple route marks its whole problem as undetermined when one slot is. And an aggregate route's candidates count toward the tries of the problem that owns it, so with many library functions in scope the evidence rule can stop a problem sooner (decision 2 as built; the audit counts it a defect).
5. *The index route keeps the look-ahead off* for its problem's bank, because its check has no target column. That costs work and no answer.
6. *The order on terms rests on the order in which terms were made.* Where two terms of one size differ in a variable, a constant or an operator, `term<` compares their serial numbers. Which side of a law is the later one can therefore depend on what the process did before. This was measured: one bank (x0 and x1 over GF(3), `+` and `*`, to five nodes) keeps 9 laws when x0 is made before x1, and 7 when x1 is made first. Within a gate the variables are always made in the same order, so the gates' counts repeat from run to run. An order by name would be stable, and may move some of X1's counts of laws.
7. *A certificate on a library function does not lapse when a function it calls is defined again.* As built this is not false: a function keeps the definitions it was built on, so it still computes what was certified. But its printed program then names a function that no longer means what it meant there. Either the function should be bound again to the new definition, and its certificates lapse, or the old binding should be visible.
8. *`/` truncates and `mod` floors,* as in v1, so `a = b * (a / b) + (a mod b)` fails for a negative `a`. Python's division floors. Whether `half_all` of the Python library is unfound for this reason was not checked.
9. *The benchmark.* `gates/sufficiency.lisp` decides how many rows a library task gets by looking for rivals of the truth among variants of the kernel's own reference programs, and used the held-out rows to judge whether a rival differs from the truth; that part is repaired, as said above. X4 is run on the composition battery and not on X3's tasks with distractors, has no task that needs a function never used before, and its arm 4 counts the functions of programs that were wrong or not accepted. These were known choices; the audit asks for them to be revisited.
10. *The larger matters:* `decode` as a primitive that adds sequences in one node (removed on 2 December, above), prices as part of a term's identity, the process-wide tables that make the kernel not re-entrant, the size of `synth.lisp`, and the audit's new section 6 on reflection. They are the audit's own four decisions.

**Not as the audit states it.**

- *The law defect has another cause than the one given.* The audit says that laws are lost whenever the order puts a new term before its class's term. That was measured: on the five banks of X1 it does not happen once. The laws were lost for the reason given under "mended" above.
- *The early comparison does not blind the rival check.* The rival check never did look through the answer's level; see the first item above.
- *`sufficiency.lisp` did not put held-out rows into the rows a task is given.* It used them to judge rivals, so the number of rows a task got did depend on them. It now judges on rows drawn for that purpose, as said above.
- *`substitute-term` cannot capture a variable at any place it is called from,* because bound variables are named by their depth.
- *Two problems that share a bank do not corrupt each other's passes* as far as I can reason it through: I found no case in which a class is lost or an answer changes. Whether the sharing wastes work was not measured.
- *The stale result files were not checked in.* `gates/results/` is not under git. The audit is right that four files there were older than this file's table and disagreed with it. Those four, and the other X4 files of earlier rounds, are now in `gates/results/earlier/`. They were moved and not deleted. Every X4 file that is left beside them is from the runs of 2 December.

**Your rulings of 2 December on the list above, and what was done.** Five things were built, each with a test. Each was measured on the tests, the three gates, and arms 2 and 6 of X4, one change at a time. The outputs are in `gates/results/rulings/`.

| Item | Your ruling | What was done |
|:--|:--|:--|
| Decision 11, the score of an integer word | keep it in bits | nothing to change |
| 1. Rivals of the answer's own size | finish the comparison of the level | built |
| 2. The count for X3 | the permissive count, for this gate | nothing to change |
| 3. Routes narrower than the plan's table | leave | nothing |
| 4. One route deciding for the others | mend all three, and keep the measure by place | built; the first of the three costs the ladder one sound spec |
| 5. The index route and the look-ahead | low priority | nothing |
| 6. The order on terms | make it deterministic | built |
| 7. A certificate on a function whose callee is defined again | a problem, deferred | nothing |
| 8. `/` and `mod` | match Python | built |
| 9. The benchmark | two questions, one part deferred, and arm 4 to report what it counts | arm 4 reports it; the two questions are answered below |
| 10. The larger matters | cost apart from identity; a struct for the tables; a question on `synth.lisp`; prepare for reflection | three built, one answered: see "The larger matters" below |

*Item 6: the order on terms reads what a term is.* Where two terms of one size differ, `term<` now compares their kinds, then the names of their heads, then their types, then their arguments in order. A variable is ordered by its name, a constant by its value and an operator by its name. The serial number is the last resort, and is reached only by two constants that cannot be compared, such as two function values. The bank of the audit's example keeps the same laws whichever variable is made first (`test-the-laws-kept-do-not-depend-on-which-term-was-made-first`). Gate X1 passes. Its counts of classes are the same. Its counts of laws moved a little: with pruning, 46, 185 and 1,038 laws are kept at four, five and six leaves, where there were 46, 187 and 1,014.

*Item 8: `/` rounds down.* `a = b * (a / b) + (a mod b)` now holds for every `a` and every `b` but 0, as in Python. Three things follow.

- `half_all` of the Python library is found: `(scan 0 (lambda (v0 v1) (/ v1 (+ 1 1))) x0)`, sound, at 38,211 cells. With the division that truncates it was unsolved at 100 million cells. So the answer to the question that item 8 left open is yes. The other nine functions of "Why ten operators are not found" were not run again, and the library file that X4 reads is unchanged.
- Gate X2 compares solvers with a baseline that was recorded for the division that truncates. The gate script now defines that division, as `quot`, and its two baseline rows for integer division are solved on `quot`, with the same answer terms and guards as before. This is my choice and not part of your ruling: the other course is to record a new baseline. For the kernel's own `/` the script reports, without gating, that the dividend has the same solver, `(* k c)`, and that no solver is found for the divisor. The inverse row is therefore given seven integer solvers where it was given eight.
- Items 6 and 8 together took the ladder from 186.1 to 180.0 million cells with the same sixteen verdicts, and arm 2 of X4 from 2,128 to 2,125 million cells with the same verdict on every task. I did not separate the two on the ladder.

*Item 1: after a fit, the early comparison finishes its level.* When the early comparison finds a candidate that fits, it now compares the rest of that pass as well, and keeps every further candidate that fits as an alternate of the first. The rival check then tries each of them on the made-up rows. The switch is `*finish-the-level*`. The first form of this missed most rivals, for a reason worth recording: once a term is held, the look-ahead skips every operator that cannot lead to a smaller answer, and that is every operator of the held term's own level. The pass that looks for rivals is now exempt from the look-ahead.

| Arm 2, the 339 held-out tasks | Sound | Impostors | Not determined, with a program | Not determined, without one | Unsolved | Cells |
|:--|--:|--:|--:|--:|--:|--:|
| Before (with items 6 and 8) | 298 | 6 | 7 | 3 | 25 | 2,125 million |
| With item 1 | 290 | 2 | 19 | 3 | 25 | 2,181 million |
| With item 4 as well (the kernel as it is) | 292 | 2 | 20 | 0 | 25 | 2,199 million |

Twelve tasks change with item 1, and all twelve go to "not determined, with a program".

- Four were impostors. On `task-0076`, `task-0091` and `task-0406` the rival that the kernel now names is the true program, right on all 100 held-out rows. On `task-0295` the answer is right on 95 rows and the rival on 94.
- Eight were sound, and their programs are the same as before. On seven of them the rival named is wrong on held-out rows (right on 48 to 96 of 100), and the task's own rows do not tell the two apart, so the report is accurate and the answer happens to be the right one. On the eighth, `task-0598`, the answer and the rival are both right on all 100 rows and differ only on a longer made-up input.

So the count of sound programs falls by eight, and none of the eight is a wrong report. The gate of X4 counts sound programs only, as X3's strict count does. Arm 6 moves the same way: 302 sound and 6 impostors before, 294 and 3 now. Its third impostor is `task-0076`, where the fit is found between two passes, before the classes that its rival needs are stored. The other two impostors, `task-0623` and `task-0886`, are in both arms.

Two limits stand, and I did not build past them. A term that was found ahead of its size (through the decode row, an inverse, the index row or a split) is accepted when every smaller size has been ruled out, and its own level is never compared, so a rival of its size is still missed. And a fit found before the level below it was complete has rivals whose arguments are not stored yet.

*Item 4, second and third places: a part that has no answer ends its route only, and a route's candidates are its own.*

- *The tuple route.* When one slot of a tuple is closed as not determined, the route ends, and the problem stays open for its other routes. The report at the root is the same as before when nothing else answers. One guard had to be added. The leaf route of a problem whose type no operator of the bank can produce used to stay open with nothing to try, and on `best-shift` it ran to the full 400 million cells where the spec had been reported as not determined at 31 thousand. The leaf route now ends at once when the bank has no way to make a term of the wanted type (`producible-p`), and `best-shift` is reported as before, at 61 thousand cells.
- *An aggregate route's candidates.* The candidates that a sub-problem compares now count toward that sub-problem, and not toward the problem that its route serves. The evidence rule still closes the serving problem when the sub-problem has compared so many candidates that a fit would not be evidence, and it says so in the same words. A fit that such a route puts together is priced by its place among the sub-problem's candidates. For an aggregate route that place is multiplied by the number of aggregate routes of the problem, since the search chose among that many; this factor is my choice, and without it the evidence of an aggregate fit would not depend on how many library functions were tried. The measure itself is still the place in the order of search, as you ruled.

  These two changed no verdict and no program on any task of arms 2 and 6, and added 0.0007% to the cells. On the ladder the sixteen verdicts are the same and the evidence of five specs rose by 0.1 to 6.9 bits (`sum-all` from 11.4 to 18.3).

*Item 4, first place: the route that reorients a requirement.* It is now an ordinary route, made with the others and chosen by the scheduler by its cost. Its test reads the classes of up to two nodes, which the leaf route stores within its own budget; the route waits for that, and nothing is enumerated outside the budget any more. Your ruling also has it stand beside the other routes and not in their place, and that half has a cost, so both halves were measured. `*use-projection*` takes three values: `t` is your ruling and the default, `:alone` takes the route alone once its test succeeds, and `nil` removes it.

| | The ladder: sound | `map-adjacent` | Arm 2: sound | Arm 2: impostors | Arm 2: cells |
|:--|--:|:--|--:|--:|--:|
| Before: alone, with an enumeration outside the budget | 12 | sound | 290 | 2 | 2,181 million |
| Alone, within the budget (`:alone`) | 12 | sound | 292 | 2 | 2,199 million |
| One route among the others (`t`, as ruled and as built) | 11 | not determined, right on 76 of 201 | 292 | 2 | 2,199 million |

The two tasks that arm 2 gains (`task-1069` and `task-1114`) come from putting the enumeration inside the budget: they are gained either way, and so is the program of `task-0928`. In arm 2 the two settings give the same verdict on every one of the 339 tasks. They differ on the ladder alone. On `map-adjacent` the length of the answer depends only on `(length x0)`. As one route among the others, the leaf route finds `(- (length x0) (mod 1 (prd-all x0)))` for it, which is 7 nodes, fits the rows and reads the elements through a distractor; the term on the length alone is a conditional of 10 nodes, so the smaller one is held, the rival check finds that the rows do not decide, and the spec is reported as not determined. This is the result that decision 3 was first made to avoid. Gate X3 still passes on the count you chose, with 11 sound programs in place of 12. The default is your ruling. If you would rather keep the twelfth spec, the change is one word.

*Item 9, fourth part: arm 4 says what it counts.* The arm orders the library by how often each function is used in the programs returned on the 340 tasks kept for that. It now prints what those programs were: 278 programs, of which 267 were solved, 6 were impostors and 5 were not accepted because the rows did not decide. Its counts are unchanged, so it still counts all 278.

*Item 9, first part: can the circularity be removed? Yes, and it is not built.* The row rule looks for rivals of the truth among variants of the kernel's own reference programs, so the benchmark's rows depend on what the kernel found. The rule can be moved to the Python side, where the tasks are made: take as rivals the other functions of the Python library and their compositions of two, judge each on the judging rows that `make-tasks.py` already draws, and add rows until none that differs from the truth still fits. No program of the kernel's is then read. One clause needs a decision: the rule also asks for a margin in bits, and a length in bits that is not the kernel's would have to be chosen for it, or a fixed number of rows above the last rival. It would change the rows of up to 13 of the 61 library tasks, so the library run and every figure of X4 would have to be made again. I did not start on it for that reason.

*Item 9, second part: should X4 run on X3's output? The plan says so, and the two measure different things.* The plan's X4 is "X3's tasks with 30 or more distractor library entries in scope". `make distractors` already runs the ladder with 20 and with 40 distractors, in the default search and not arm by arm. Running every arm there is a small change to that script. What it cannot do is resolve the differences that X4 is about: the arms that the gate compares differ by a few sound tasks in 339 and by about 13% in cells, and the ladder has 16 specs. So I would run both: the ladder with distractors for what the plan's gate asks, and the battery for the size of the effect. Not built; say if you want it.

**The larger matters (item 10): your rulings of 2 December, and what was done.** Three were built and one is answered. None of the three changes what a search does. Gates X1, X2 and X3, the record, the anatomy, and arms 2 and 6 of X4 print the same counts before and after, to the cell, and the same program on every task. The outputs are in `gates/results/rulings/larger/`. There are 84 tests.

1. *The cost of a term is no part of what the term is: built.* A term is its kind, its head, its arguments and its type. `term-size` reads the cost off it under the prices of operators and of constants that are in force (`*prices*`, `*constants*`), each time it is asked. Before, the size was kept in the term, the price of an operator was part of the key of an application, and the size of a constant was part of its key, so one written term was two terms under two sets of prices. Two things follow.

    - *A size must be asked for under the prices it is meant for.* The grammar of words has its own list of constants, in which 2 counts one node. That list is now in force wherever a word is measured, and not only where the bank of words is enumerated (`*word-constants*`). Without this the vocabulary would have chosen other words, as it did once before (see "A side effect of the constant rule" above). With it the vocabulary is the same, word for word, and arm 6 gives the same program on every task.
    - *Nothing is kept, so asking costs a walk over the term.* I timed gate X1 and arm 2 of X4 before and after, three times each, in turns, each run in a process of its own (`gates/results/rulings/larger/turns-summary.txt`). Collecting the laws at six leaves took 6.49, 6.50 and 6.49 seconds before, and 6.98, 6.96 and 6.90 after, which is 7% more. The enumeration with pruning at six leaves took 0.47 seconds before and 0.52 after, which is 11% more. Arm 2 of X4 took 60.0 seconds each time before, and 60.1, 59.9 and 59.8 after, so a search of the battery shows no difference. I did not profile where X1's 7% goes. The likely place is the order on terms, which X1 uses to orient its laws and which asks for two sizes at each comparison. A term takes less room: in X1's count a class takes 557 bytes at six leaves where it took 592.

2. *The tables of the process are two structs: built.* Seventeen variables of the process are now the slots of two structs.

    - `kernel` (`kernel.lisp`) holds what outlives a search: the definitions of the operators and the operators made from them, how many times each name has been defined, the table of terms, the numbering of spaces, and the tallies that the gates read. `*kernel*` is the kernel in force. `(fresh-kernel)` gives a kernel that starts with every operator of the one in force and with no terms.
    - `search-state` (`synth.lisp`) holds the state of one search: its ledger, its banks, its problems, its notes, its count of classes stored, and the alternates that the rival check reads. `*search*` is the search in hand. `solve-task` makes one for its task, and one for each search that it repeats with a row held back. `advance` and `solve-rows` no longer take a ledger: they use the one of the search in hand.

    Three tests state what this gives. A piece of code can bind a kernel of its own, define a function and build terms there, and leave the kernel it came from as it was. A search made while another is in hand leaves the outer one's ledger, banks, problems and notes untouched. And four searches run at once in four threads, each with a kernel of its own, give the programs, the counts of cells and the notes that they give one after another.

    That last was also measured on 80 held-out tasks of the battery, in the default search (`gates/results/rulings/larger/threads.lisp`):

    | 80 tasks, 670 million cells | Seconds | Against one thread |
    |:--|--:|--:|
    | One after another, in one thread | 18.0 | |
    | 2 worker threads, a kernel each | 11.5 | 1.56 times as fast |
    | 4 worker threads | 8.8 | 2.05 times |
    | 8 worker threads | 7.4 | 2.43 times |

    Every task has the same status, the same program and the same count of cells in all four runs. Eight threads on sixteen cores give two and a half times, not eight. I did not measure why. The likely cause is the collector, which stops every thread while it runs, with a search that allocates a great deal; that is a guess. No gate script uses threads yet.

    What still stands between this and a kernel that threads can share:

    - *Two threads cannot share one kernel.* Its tables have no lock. Each thread binds a kernel of its own, so a term, a task or a solver made in one thread cannot be handed to another: each worker reads its tasks and makes its solvers itself, and what it returns must be written out, as a program is by `term->sexp`. Sharing one table of terms would need a lock on every term that is built. That was not built, and what it costs the enumeration was not measured.
    - *The settings are still variables:* the grammar, the library in scope, the prices, the constants, the solvers, the vocabulary, the record, and the switches. A thread sees their global values and none of the bindings of the thread that started it, so a worker binds what it needs. `define-function` and `load-library` still add to `*library*` by assignment.
    - *Three kinds of variable are left as they are,* because each is bound for the extent of what it describes, which is what a variable of that kind is for: the problem whose step is in progress, the fuel of one evaluation, and the work limit.

    Three choices in this are mine. The tallies that gates read across many searches (offers refused, and the two counts of the early comparison and of the labels) are kept in the kernel and not in the search. A kernel keeps the ledger of the last search and not its whole state, since the state would keep that search's banks alive until the next one began. And the names: `kernel`, `search-state`, `fresh-kernel`, `reset-tallies`.

3. *Does `synth.lisp` need a refactor, now that there is a record? For reflection, no.* You asked which course is the cleanest, by complexity. The audit's proposal is to turn the routes from closures into structs, so that the state of a search can be read. What reflection reads is the record: every problem and every step, with what was predicted and what was spent. The record is written by the scheduler and by `make-problem`, from outside the routes, and the three readers below needed nothing from inside one. So the record already gives what the refactor was to give, at 25 points of `../measure_complexity.sh` for `record.lisp` and 35 for `reflect.lisp`. The refactor would not lower that measure. The measure counts branches, a route as a struct has the branches it has as a closure, and the tool already scores the local functions of a route one by one: the largest single function in the file is `make-routes`, which only lists the routes, and the largest local function of the leaf route, `compare-level`, is third. It would add lines. What would lower the score of `synth.lisp` is fewer special cases inside the routes, and that is a change of design, to be argued case by case. Your rulings of this day went the other way: items 1 and 4 took `synth.lisp` from 717 points to 761. The two structs took 4 off, so it stands at 757 of the kernel's 2,055. The kernel scored 1,957 before the rulings and 2,019 after the first five; `kernel.lisp` is 6 of the rest. Two things the record still lacks may matter to reflection: the labels of a problem (see "What is not built") and the seconds of a step.

4. *The next step, preparing for reflection: the readers of the record are kernel functions: built.* You wrote "If this means grouping readers of record, then do that." That phrase is not in the record of my session. I took it to mean the audit's "offline group-by readers" of its section 6.3, step 2: route cost calibration, construct tables and counts of use. If you meant something else, this is the place to say so. They are in `reflect.lisp`:

    - `tally` groups the rows of a space by some columns and adds up others within a group. What it returns is a space with columns, one row for each group, and the map from the rows to the groups. So a table can be tallied again, enumerated in a bank, or given to a problem as its leaves.
    - `route-calibration` gives, for each kind of problem and each route, the steps, the cells predicted and the cells spent. It is the table under "What the record shows that the anatomy script could not".
    - `construct-table` gives, for each way a problem was posed and each kind of problem, how many were posed, how many were solved, and the cells spent under them.
    - `names-used` gives how often each operator is used in the answers of the solved root problems, in the form of `*name-counts*`, from which a name is priced by its use.

    A cell cannot hold a name (decision 15), so a key such as a kind of problem is a number, and the reader returns the list of the kinds beside the table (`coded`). `gates/record.lisp` held these group-bys as code of its own; it now prints what the readers return, and its four tables are the same as before on every line. Nothing in a search reads a reader yet. The first use would be to correct the scheduler's predictions from `route-calibration`, and whether to do that is one of the four decisions on X4 that you hold in the other session, so I did not wire it in.

    One side effect. `gates/ceiling.lisp` had a helper function of its own named `tally`, which would have replaced the kernel's reader in that script's process. It is renamed there (`add-cells`), and the script prints the same counts before and after. To look for others of this kind I compiled every gate script against the new kernel without running it: none refers to a variable or function that is gone, and none calls a kernel function with the wrong number of arguments. The scripts under `gates/results/audit-3.3/scripts/` are not part of the kernel and were not changed: two of their lines name variables that are now slots (`diag9.lisp` line 51 and `diag13.lisp` line 20).

## Experiment X4, as far as it is built

X4 asks whether a vocabulary pays inside the kernel (plan §11.2). The tasks are the composition battery, and in scope are the 51 functions the kernel found for itself: a task uses two to four of them and the rest are distractors. Only the 679 tasks made with operators the kernel found are scored, so that every task has an answer in scope. They are split in two by their place in the file: 340 for whatever an arm learns from solved tasks, and 339 held out, on which the arms are compared. The budget is 50 million cells for each task. `gates/x4.lisp` runs the arms and writes one line for each task to `gates/results/x4-ARM.txt`.

Ten arms are built. `sbcl --script gates/x4.lisp ARM ...` runs any of them, and `make x4` runs the three that the gate compares: plain, early and tentative, each in an SBCL process of its own.

| Arm, on the 339 held-out tasks | Sound | Impostors | Unsolved | Cells | Seconds |
|:--|--:|--:|--:|--:|--:|
| Plain: no guidance (arm 1) | 269 | 5 | 57 | 4,473 million | 124 |
| The library in a random order (two orders) | 269, 268 | 5, 10 | 58, 55 | 4,435, 4,416 million | 122, 122 |
| The library ordered by counts of past use (arm 4) | 265 | 10 | 58 | 4,444 million | 122 |
| Early comparison, a level at a time | 289 | 9 | 32 | 2,796 million | 77 |
| Early comparison, as early as it can be made (arm 2) | 298 | 6 | 25 | 2,128 million | 58 |
| A level at a time, candidates the verb tables admit compared first (arm 5) | 290 | 8 | 33 | 2,784 million | 89 |
| A level at a time, candidates the verb tables exclude not compared (arm 6, first form) | 288 | 8 | 35 | 3,012 million | 95 |
| Arm 2 with each level in passes, ranked by type (arm 3) | 300 | 6 | 23 | 1,883 million | 53 |
| Arm 2 with each level in passes, ranked by type and verb tables (arm 6, second form) | 302 | 6 | 22 | 1,875 million | 51 |
| Arm 6, second form, with the integer words that the plan's score chooses | 302 | 6 | 22 | 1,892 million | 51 |

The tasks not counted in a row were reported as not determined by their rows.

**The table is older than your rulings of 2 December on the audit's list.** Arms 2 and 6 have been run since: arm 2 gives 292 sound programs, 2 impostors and 25 unsolved in 2,199 million cells, and arm 6 gives 294, 3 and 22 in 1,940 million. The other eight arms were not run again, so the rows of the table can be compared with each other and not with these two. The audit section says what moved, under "Your rulings of 2 December on the list above".

**The table is from the kernel without the operator `decode`,** with a constant that a route writes priced by its bits (`make x4-all`, on the afternoon of 2 December). The table it replaces was made that morning, when the decode row still returned a `decode` term in one node and six of the 51 library functions were defined with one. Its per-task files are in `gates/results/earlier/x4-with-decode/`.

| Arm | Sound then, and now | Cells then, and now | Sound tasks lost | Of those, written with `decode` then |
|:--|--:|--:|--:|--:|
| Plain (arm 1) | 276, 269 | 4,017, 4,473 million | 7 | 4 |
| Early comparison (arm 2) | 299, 298 | 1,920, 2,128 million | 1 | 1 |
| Passes by type (arm 3) | 301, 300 | 1,701, 1,883 million | 1 | 1 |
| Passes by type and tables (arm 6) | 304, 302 | 1,687, 1,875 million | 2 | 2 |

Every arm takes 10 to 15% more cells and solves 1 to 8 fewer tasks soundly. No arm gains a task but the one ordered by counts, which gains one. The impostors of every arm are the same tasks as in the morning. In the morning 11 or 12 programs of each arm were written with `decode`; none is now. For arm 2 the change was measured a step at a time, and the audit section has the table: the lost task and three quarters of the added cells came when the decode row was made to write its correction at its true size, and removing the operator from the library and pricing a constant by its bits each added about 1% of cells and changed no verdict. Three of the seven tasks that the plain arm lost had no `decode` in their program. They had taken 37 to 48 of their 50 million cells in the morning, and the arm takes 11% more cells now; I did not trace them one by one. The budget is kept: at most four tasks of an arm end past their 50 million cells, by at most 0.2 million.

**How the seconds were measured.** The seconds are those spent on the held-out tasks. The first nine rows are from one block on the afternoon of 2 December: every arm once, each in an SBCL process of its own, one after another (`make x4-all`). Arms 2, 3 and 6 were then run twice more, taking turns. Arm 2 took 58.1, 58.5 and 58.1 seconds, arm 3 took 53.5, 53.0 and 53.3, and arm 6 took 50.6, 51.0 and 50.6. So the machine kept one pace, and no run of one of these arms was as slow as any run of the arm before it. The last row is from a run made between the block and the turns. In the morning's table, which this one replaces, every arm took 3 to 9% fewer seconds, with 10 to 15% fewer cells.

Two things were learned about the clock on 1 December, and both still hold.

- *The place of an arm within a process changes its seconds.* Arm 3 took 57.6 seconds as the first arm of a process and 51.2 as the third, with every cell the same.
- *The same run can take different times at different hours.* In runs made a quarter of an hour before the first block, each also in a process of its own, the plain arm took 135.8 seconds and arm 2 took 62.5, where in the first block they took 117.0 and 53.8, with every cell the same. I did not find the cause. Something else running on the machine at the time would explain it, and I did not check for that. Within the two blocks of that day, the runs of an arm agree to within half a second.

So two arms are compared by the clock only when their runs were made in one block, or in two blocks that an arm run in both shows to be alike.

On the 268 tasks that plain and arms 2, 3 and 6 all solve soundly, the cells as multiples of plain's are 0.252 for arm 2, 0.201 for arm 3 and 0.198 for arm 6.

**What each arm is.**

- *Plain.* The search without the early comparison (`*use-early-comparison*` set to `nil`). Until 1 December that was the search as it stood. The early comparison is on by default, at your ruling.
- *Order of the library.* A bank tries its operators in the order of the names it is given, so the order is a parameter. Counts are of how often each function is called in the programs returned on the 340 tasks kept for that.
- *Early comparison, a level at a time* (`*use-early-comparison*` set to `:level`). Before a level of a bank is enumerated and stored, each of its candidates of the wanted type is compared with the target one row at a time, stopping at the first row that differs. A candidate that matches every row is the answer. If none does, the level is then enumerated as usual. A level that has been compared in full and holds no answer is *cleared*: nothing of that cost can be the answer, so a larger term that is being held can be accepted, and the route can stop, without that level being enumerated.
- *Early comparison, as early as it can be made* (`*use-early-comparison*` set to `t`, the default). A candidate can be compared as soon as its arguments exist. A term of two parts, such as `(min (last xs) (head ys))`, takes its arguments from levels well below its own. So once a level has been cleared, the candidates of the level after it that take no argument from it are compared before it is enumerated. An answer found that way is still a smallest one, because every smaller term has been compared by then.
- *Passes, ranked by type* (`*defer-mode*` set to `:types`). This is what the plan's Python runs call "types only". A class of the level below the answer is of use to the answer only if one more operator can take it to the target, and for most such classes the type alone says that none can: when a sequence is wanted, no operator of one argument takes an integer to a sequence. So every candidate of a level is given a rank before it is evaluated: 0 when some operator takes its type on to the target's type in one step, and 1 otherwise. The first pass evaluates and stores the candidates of rank 0. The level above is then compared on the classes that are there. Only if that finds no answer does the next pass evaluate the candidates of rank 1, and the rest of the level above is compared after it.
- *The vocabulary* (`vocab.lisp`, `make vocabulary`). Nothing is listed by hand. The probe rows are what terms of up to two of the library's functions produce on made-up inputs: a bank over the library alone is enumerated on 96 made-up rows, and every candidate it evaluates is one function applied to the results of smaller terms, all read on one row. A candidate word is any term of up to five nodes over one value that gives the probe values two to eight labels. A word on sequences is scored by how far the labels of an operator's arguments tell the label of its result, averaged over the operators; the best six are taken, passing over a word that one already taken nearly determines. The six chosen here are `(/ 2 (length w))` (is the length 0, 1, 2 or more), `(/ (length w) 2)` (half the length), `(mod (at w 0) 2)` (the parity of the first element), `(= 1 (at w 1))`, `(mod (at w 1) 2)` and `(= 0 (at w 1))`. Each is then given an integer word, and how that word is chosen changed this round; see the experiment on integer words below. A verb table records, for one operator and one word, which labels of the result were seen for each combination of labels of the arguments. `length` is the kernel's own operator and can be the last step of a program, so it has tables too, made by running it on every value the probes showed. Building all of it takes 16 seconds and 599 million cells, once. (It took 581 million while six library functions were defined with `decode`; the words chosen are the same.)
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

How much a finer order inside a level could save was measured, and it is little. `make anatomy` counts the cells of arm 6 by bank, level and pass. Of its 1,875 million cells on the held-out tasks, 47 million are spent in the first pass of the level below an answer, in the bank of the root problem. That is all that a perfect ranking, costing nothing, could take away: 2.5%.

**Where the cells go.** The same measurement shows what does cost. A problem is worked on by several *routes* at once (§7.2): the leaf route, which enumerates terms, and one route for each construct that applies, such as `tabulate`, `fold` or an aggregate. Each of those has sub-problems with banks of their own. The scheduler steps whichever route's next step is predicted to be cheapest. Every task of this battery is a composition of library functions, which the leaf route finds. This is where arm 6 spends its cells, by the route of the root problem:

| Route of the root problem | As it is | Leaf route only | Routes weighted by counts |
|:--|--:|--:|--:|
| Leaf | 522 million | 1,032 million | 1,021 million |
| `tabulate` | 1,027 million | | 75 million |
| Aggregates | 173 million | | 3 million |
| `fold` | 75 million | | 25 million |
| `scan`, selection and the rest | 79 million | 5 million | 8 million |
| All | 1,875 million | 1,038 million | 1,133 million |
| Tasks solved soundly | 302 | 316 | 316 |
| Tasks unsolved | 22 | 8 | 8 |

So nearly three quarters of the cells go to routes that give the answer to almost none of these tasks, and more than half to `tabulate` alone. On the 22 tasks that stay unsolved, the leaf route gets 238 of 1,100 million cells; the rest goes to the other routes, and the leaf route never reaches the level where the answer is.

The second column is the same search with the root problem given its leaf route only. It is what a perfect choice of route would cost on this battery, and it is not a search one could run in general. The third column is a choice that could be run. On the 340 tasks kept for counts, the plain arm's programs came from the leaf route 273 times, from `tabulate` 6 times, from `scan` twice, from `fold` and `where` once each, and never from the others. Add one to each count, and multiply each route's predicted cost by the leaf route's count over its own: 39 for `tabulate`, 91 for `scan`, 137 for `fold` and `where`, 274 for the rest. A route that seldom gave an answer is then stepped only when its next step is that many times cheaper than the leaf route's. No route is shut out. With those weights arm 6 solves 316 tasks and takes 1,133 million cells, where it solved 302 and took 1,875 million. (The counts are written into `gates/anatomy.lisp` as they were taken on 1 December. They were not taken again after `decode` was removed.)

This is counts of past use again (arm 4), applied to the choice of route and not to the order of the library, and it is here that such counts pay. It is measured and not built: the weights are in `gates/anatomy.lisp`, which wraps the routes' cost functions, and the kernel's scheduler is unchanged. Two cautions. The weights fit this battery, where the answer is a composition by construction; on the ladder of X3, where most answers need `tabulate`, `fold` or a selection, the same weights would hold the right route back. And the plan's own proposal is finer than a count: a table for each construct, read on the labels of the problem, as a verb table is read for an operator (§7.2, control). That would say which route suits this task, where a count says only which route suits most tasks.

**The scheduler's predictions are uneven.** One more thing shows in the measurement, and it does not depend on this battery. The scheduler's prediction of what a step will cost is low on every route, because it counts one cell for each row of each candidate, and a library function spends more than that inside. But it is not evenly low. The leaf route spends 4.0 times what was predicted for its steps, `tabulate` 9.6 times, the aggregates 10.8 times and `fold` 22.7 times. The scheduler steps the route whose predicted step is cheapest, so another route can be stepped when its true cost is two to five times the leaf route's. I have not found why the error is larger on those routes.

To see how much of the saving above would come from correcting that alone, the predicted cost of every route but the leaf route was multiplied by one flat weight:

| Weight on every route but the leaf route | Sound | Unsolved | Cells |
|:--|--:|--:|--:|
| 1, the search as it is | 302 | 22 | 1,875 million |
| 2 | 308 | 17 | 1,614 million |
| 4 | 314 | 11 | 1,320 million |
| 8 | 315 | 9 | 1,246 million |
| 16 | 316 | 8 | 1,193 million |
| The weights from counts | 316 | 8 | 1,133 million |
| The leaf route only | 316 | 8 | 1,038 million |

Every row has six impostors. The uneven error comes to a weight between 2 and 4. So predictions that were low by the same factor on every route would be expected to recover 6 to 12 of the 14 tasks, and a third to three quarters of the cells, that the counts recover, with no knowledge of the battery. That is an estimate from flat weights. The predictions themselves were not corrected, and a flat weight is a coarse stand-in for that, since the error differs from route to route.

**Integer words: a bounded experiment.** Each word on sequences is given an integer word, for the operators that take a sequence to an integer (§6.5, step 4). The plan scores a candidate for it by the *share* of the uncertainty about its label that the labels of the arguments remove. That score chose `(/ w w)` twice and `(< w (* w w))` four times: is the value zero, and is it 0 or 1. A word of two labels that hardly varies can have most of its small uncertainty removed and still say almost nothing about a target. The experiment scored the candidates instead by the *bits* of the label that the arguments tell, which is the uncertainty removed and not its share, and tried two enlargements of the candidates: up to 15 labels in place of 8, and two-part words, which are the values of two terms of up to four nodes taken together.

| Integer words | The words chosen | Put off, where an integer is wanted | A needed class put off |
|:--|:--|--:|--:|
| By share, single terms (the plan's rule) | `(/ w w)`, `(< w (* w w))`: 2 labels | 32.9% | none |
| By bits, single terms (the default now) | `(/ (+ w 2) w)` four times, `(/ 2 (- w 2))`, `(mod (mod 1 w) 2)`: 6, 6 and 3 labels | 48.5% | none |
| By bits, with two-part words | `(/ 2 w)` with `(< w 0)`, `(/ 2 w)` with `(mod w 2)`: 7 labels; `(/ 2 (- w 2))` | 50.4% | on 1 task of 266 |

The third column is from `make ceiling`: the share of the cells of the level below an answer that the first pass would put off, on the 111 measured tasks where an integer is wanted. Where a sequence is wanted it stays at 77%. `(/ (+ w 2) w)` names the small values one by one and the rest by sign: it has one label each for 0, 1, 2 and -1, one for 3 and above, and one for -2 and below. Allowing 15 labels changed nothing, because no term of five nodes gives more than 8 on these values. By share, the two-part words were never chosen.

In the search, the larger words leave arm 6 with the same 302 tasks and the same programs but for two tasks, where a different term of the same size is returned. They take 0.9% off its cells (1,892 to 1,875 million), and 2.4% on the tasks it solves. Table reads fall from 163 to 125 million, because a test on a word with more labels fails sooner. With two-part words the cells are 1,873 million. The one class that the two-part tables wrongly rule out costs no answer: its task, `task-0117`, is solved as before, with the same program for the same work. The clock does not tell the three choices apart: 50.5 seconds by share, 50.6 by bits and 50.4 with two-part words.

The saving is small for the reason the anatomy gives: the level below the answer in the root bank is 2.5% of the cells, so no vocabulary can save more than that there. The bits score is now the default (`build-vocabulary`, `:int-score`), since it loses nothing and the words it picks say more; the plan's score is `:int-score :share`. `gates/x4.lisp` and `gates/ceiling.lisp` take an argument such as `words=share,8,1` or `words=bits,8,2` to run with another choice.

**The gate.** The plan's gate for X4 has four clauses.

- *Arm 6 takes at least three times less total wall time than arm 1 on the held-out tasks: not met.* It takes 2.4 times less (50.6 seconds against 123.9), and 2.4 times fewer cells. The total is held up by the tasks that no arm solves, each of which costs its whole budget in every arm: the 22 unsolved tasks are 59% of arm 6's cells.
- *No answer lost after the fallback: not met to the letter, for one task, and the tables are not the cause.* Arms 2 and 3 return a sound program for `task-0806`, and arm 6 returns none. What arms 2 and 3 return is a scan, `(scan 0 (lambda (v0 v1) (+ (length ys) (sq (dbl v1)))) xs)`. It came to be held at 49.6 million cells of their 50 million, and was returned when the budget ended, before the search had reached the smaller program that the task was made from. Arm 6 reaches the same scan at 57.0 million cells. With a budget of 200 million cells all three arms return `(add_k (length ys) (sq_all (dbl_all xs)))`, at 54.7, 54.7 and 62.1 million cells (`gates/results/audit-3.3/removal2/diag13.out`). So no table ruled the answer out: arm 6 was about 14% behind on this task, and the budget fell between the arms. While `decode` was an operator, all three arms solved the task within 10 million cells, and the clause was met.
- *A one-off cost that is repaid within the task set: not met.* The vocabulary takes 16 seconds to build. Over the 339 tasks arm 6 saves 7.5 seconds against arm 2, and 2.7 seconds against arm 3, which needs no vocabulary.
- *Arm 6 takes less total time than arm 2: met*, by 13%, and it solves four more tasks: it gains five and loses `task-0806`. It also takes 5% less than arm 3 and solves two more: it gains three and loses the same one.

The tasks that need a library function never used in a solved task were not scored apart.

With routes weighted by counts, as measured above, arm 6 takes 3.9 times fewer cells than arm 1 and solves 316 tasks to its 269. That would meet the first clause, in cells at least. It is not arm 6 as the plan defines it, and the saving comes from counts and not from the vocabulary, so it is reported here and not claimed for the gate.

**What was found.**

- **The tables do what was asked of them, and there is little left for them to do in this search.** Arm 3, which reads types only, solves 300 tasks. The tables add three tasks and lose one at the edge of the budget (see the gate), and take 115 million cells off the enumeration at a cost of 125 million table reads, where one read is counted as one cell. The totals of cells are therefore nearly the same, 1,883 and 1,875 million. The clock shows more: arm 6 takes 50.6 seconds where arm 3 takes 53.3, as the medians of three runs each, and no run of the one was as slow as any run of the other. The likely reason is that a table read takes less time than a cell of enumeration, so that the cells understate what the tables save; I did not time the two apart. The saving is 2.7 seconds on 339 tasks, for a vocabulary that takes 16 seconds to build.
- **The early comparison improved twice last round, with no vocabulary, and is now the default.** Clearing a level by comparison, and comparing ahead, took it to 299 tasks, which are 298 now that `decode` is gone. Of the answers of arm 2, 67 were found before the level below them was enumerated at all. This is the plain control that the plan asked for, made as strong as it can be made, and it is what the tables are measured against.
- **The tables are right.** `make ceiling` builds, for each of 266 solved tasks, the bank that the search builds, enumerates it to the level below the answer, and judges every candidate of that level as the first pass would. With the words now chosen, the candidates that would be put off hold 53% of that level's cells: 4% by type and 50% by the tables. Where a sequence is wanted it is 77%, and where an integer is wanted 48.5%. On none of the 266 tasks do the tables put off a class that the answer needs. (While `decode` was an operator, 272 tasks were measured and the shares were 62%, 85% and 49%. Six tasks where a sequence is wanted are no longer measured, and the cells of that kind fell from 245 to 89 million with them; I did not list the six.) But 68 of the 266 answers take no argument from the level below them, and those are the tasks with the largest levels: comparing ahead finds them with that level never enumerated, tables or no tables.
- **The cost is in the choice of route, not in the order of candidates.** Nearly three quarters of arm 6's cells go to routes other than the leaf route, which finds nearly every answer of this battery. Part of that is an error in the scheduler's predictions that has nothing to do with the battery. See "Where the cells go" above.
- **The order of the library hardly matters, and counts of past use buy nothing there.** The two random orders take 0.93 and 0.97 times the cells of plain on the tasks they all solve, and the order by counts 0.99 times. A bank finishes every candidate of a level before it starts the next, so the order can only decide how soon within the last level the answer is met.
- **At the last step the tables are not needed** (arms 5 and 6 in the first form). With the integer words now chosen they exclude 90% of the candidates of the last step, and the answer was among the excluded on 7 tasks, where the fallback found it. On two more tasks the filtering arm runs out of budget, where the ordering arm solves them. So the tables are wrong about the last step now and then, where `make ceiling` finds them never wrong about the level below it. Ordering by them takes 0.99 times the cells of the comparison made a level at a time, and 1.15 times the seconds. Filtering by them takes 1.20 times the cells: a level in which candidates were skipped is not cleared, so it has to be enumerated.
- **A conditional is still found, and still accepted only in size order.** The ladder of X3 gives the same sixteen verdicts with the early comparison as without it, at 186 million cells against 243 million. With each level in passes ranked by type it gives them again, at 186 million. `gates/results/x3.txt` has both, among its ablations.

**Not built.**

- *Predictions of a step's cost that are even across routes*, and *a priority among routes*. Both are measured above and neither is in the kernel. The plan's form of the second is a table for each construct.
- *A judgement with more than two grades*, which is what more passes would need.
- *Probes spread evenly over the pairs of labels that occur.* The vocabulary's grammar is also thin (43 candidate words on sequences, 79 on integers), because it has only the constants 0, 1 and 2 and five nodes to work with.
- *A look-ahead on labels from a held answer* (§7.2, step 4). The look-ahead from a held answer reads types only.
- *Tables for the kernel's own operators of two arguments.* A candidate of `+` or `at` is never judged. Such candidates are under 1% of the cells of the level below an answer.
- *Arm 1 averaged over more than two orders*, and the tasks that need a never-used function scored apart.

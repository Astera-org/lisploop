# The record of a search: how it was built and checked

*Implementation notes. This text was moved out of `v2/README.md` on 3 December 2026 and is
as it stood at commit `01e2eb3`. It is a record: its figures are of the dates it gives, and later
changes are not carried into it. The current state is in `../README.md`. Where this text says
"above" or "below", or names a section, it means the README of that commit; the list of notes
at the end of `../README.md` says which note each section went to.*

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

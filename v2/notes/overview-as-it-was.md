# The head of the README as it was: how to run it, the files, and what was not built

*Implementation notes. This text was moved out of `v2/README.md` on 3 December 2026 and is
as it stood at commit `01e2eb3`. It is a record: its figures are of the dates it gives, and later
changes are not carried into it. The current state is in `../README.md`. Where this text says
"above" or "below", or names a section, it means the README of that commit; the list of notes
at the end of `../README.md` says which note each section went to.*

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

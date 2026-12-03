# Constants, the size of a conditional, alignment, the row rule, and energy

*Implementation notes. This text was moved out of `v2/README.md` on 3 December 2026 and is
as it stood at commit `01e2eb3`. It is a record: its figures are of the dates it gives, and later
changes are not carried into it. The current state is in `../README.md`. Where this text says
"above" or "below", or names a section, it means the README of that commit; the list of notes
at the end of `../README.md` says which note each section went to.*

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

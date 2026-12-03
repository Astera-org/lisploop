# Measurements between the gates and X4

*Implementation notes. This text was moved out of `v2/README.md` on 3 December 2026 and is
as it stood at commit `01e2eb3`. It is a record: its figures are of the dates it gives, and later
changes are not carried into it. The current state is in `../README.md`. Where this text says
"above" or "below", or names a section, it means the README of that commit; the list of notes
at the end of `../README.md` says which note each section went to.*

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

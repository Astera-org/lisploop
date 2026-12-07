# The gate of X4, relaxed: how it stands, and what to examine again on harder tasks

*Implementation notes of 3 December 2026. This is a record: its figures were measured on that
day, on the kernel with the scheduler's predictions corrected (see
`scheduler-predictions-2026-12-03.md`). Later changes are not carried into it. The current
state is in `../README.md`, and the experiment as it was measured up to 2 December is in
`x4.md`.*

## Your ruling

I put the gate of X4 to you as a decision, because the plan's gate is not met as written and the plan says what follows from that. Your answer, on 3 December 2026:

> "Relax the gate, but make careful note for re-examination in light of harder tasks."

This is that note. On the score of integer words, which I put to you with it, you said: "Bits are fine." So decision 11 stands: an integer word is scored by the bits it tells.

**What the plan says** (§11.2, X4): "*Gate:* arm 6 takes at least 3× less total search wall time than arm 1 on held-out tasks, including those that need a never-used entry, with no answer lost after the fallback, and a one-off cost that is repaid within the task set; or §6.4 and §6.5 are not built further. Arm 6 must also take less total time than arm 2. If it does not, the plain comparison is doing the work and the tables are not needed for it."

**What relaxing it changes.** §6.4 and §6.5 are the words and the verb tables. Under the plan's wording they would not be built further. I read your ruling as this: they stay in the kernel and may be built further, and the question that the gate asks stays open until it is asked again on harder tasks. That reading is mine, so correct it if you meant less. Nothing in the code changed for this ruling.

## The arms, for reference

- *Arm 1, plain:* the search with no early comparison and no vocabulary.
- *Arm 2, early comparison:* the default search. Before a level is stored, its candidates of the wanted type are compared with the wanted column.
- *Arm 3, passes by type:* arm 2, with each level gone through in two passes. The first pass holds the candidates whose type some operator can take to the wanted type in one step.
- *Arm 6, passes by type and verb tables:* arm 3 with a third rank. A candidate that the types allow is put off when the verb tables say that no operator can take its labels to the labels of the wanted column.

Arm 3 needs no vocabulary. So arm 3 is the control for what the vocabulary adds, and arm 2 is the control for what the passes add.

## How the four clauses stand

The seconds are those spent on the 339 held-out tasks. Each run had an SBCL process of its own, and the runs of the two kernels took turns in one block. Arms 2, 3 and 6 were run three, two and two times on each kernel and the table gives the median or the mean of two; the plain arm was run once on each. The cells of an arm are the same in every run.

| Arm, corrected kernel | Sound | Impostors | Not determined | Unsolved | Cells, in millions | Seconds |
|:------------------------------|------:|------:|------:|------:|------:|------:|
| 1, plain | 269 | 5 | 7 | 58 | 4,531 | 133.5 |
| 2, early comparison | 297 | 2 | 22 | 18 | 1,815 | 55.6 |
| 3, passes by type | 297 | 2 | 22 | 18 | 1,803 | 54.4 |
| 6, passes by type and verb tables | 298 | 2 | 22 | 17 | 1,771 | 50.4 |

| Clause of the gate | Asked | The kernel as it was | The corrected kernel | Met |
|:------------------------------|:----------|:----------------|:----------------|:------|
| Arm 6 against arm 1, in seconds | 3 times less | 2.4 times less (2.3 in cells) | 2.65 times less (2.6 in cells) | no |
| No answer lost after the fallback | none | one: `task-0806` | none | yes, now |
| The vocabulary's one-off cost repaid within the task set | repaid | 18 seconds to build; 9.5 seconds saved against arm 2, 4 against arm 3 | 18 seconds to build; 5 seconds saved against arm 2, 4 against arm 3 | no |
| Arm 6 takes less time than arm 2 | less | 15% less | 9% less | yes |

What stands behind each line:

1. *Three times less than plain: not met.* Arm 6 takes 50.4 seconds where plain takes 133.5. Against plain search with the library in a random order, which the plan asks for and which took 123.4 seconds in a later block, it is 2.45 times less. Nearly all of the gain is the early comparison, which is not vocabulary: arm 2 alone takes 2.4 times less than plain. The total is also held up by the tasks that no arm solves, since each costs its whole budget in every arm: the 17 tasks that arm 6 leaves unsolved are 850 of its 1,771 million cells, which is 48%.
2. *No answer lost: met on the corrected kernel.* Every task that arm 2 or arm 3 solves soundly, arm 6 solves soundly too, and it solves one more (`task-0122`, at the edge of its budget). On the kernel as it was, `task-0806` was lost at the edge of the budget; the corrected kernel solves it in all three arms, in arm 6 at 30 of its 50 million cells. The tables were not the cause then (`x4.md` has the trace), and no table entry was changed.
3. *Repaid within the task set: not met.* The vocabulary takes 17.5 to 18 seconds and 599 million cells to build, once. Over the 339 tasks arm 6 saves 5 seconds against arm 2 and 4 against arm 3. At 4 seconds for 339 tasks it would be repaid after about 1,500 tasks of this kind.
4. *Less than arm 2: met,* by 9% in seconds and by 2.4% in cells. The seconds fall further than the cells. My explanation, from 2 December, is that a look-up in a verb table is counted as one cell and takes less time than a cell of enumeration; I did not time the two apart.

Two things in the plan's wording were not done, and they should be done when the gate is asked again. The tasks that need a library function never used in a solved task were not scored apart. And the plan asks for X4 on the tasks of X3 with distractors in scope; it was run on a battery made for it, of compositions of two to four library functions.

## Why the vocabulary has little to do on this battery

These are the measured reasons. Each is a figure to take again on a harder set, because each is a property of the tasks and not of the tables.

**The level below the answer is a small part of the work.** The tables act in one place: when the level below the answer is enumerated, they put off the candidates that cannot lead to the wanted column. In arm 2, which puts nothing off, that level in the bank of the root problem is 96 of 1,815 million cells, on the tasks solved soundly: 5.3%. That is all there is to save in that place. In arm 6, what is still evaluated of it in the first pass is 41 of 1,771 million cells, 2.3%, and a judgement that cost nothing and was never wrong could save no more than that. (`make anatomy`.)

**Most of the work is in other routes.** Of arm 6's cells, 39% are spent by the leaf route of the root problem, which gives nearly every answer of this battery, and 61% by the other routes: `tabulate` 47%, the aggregates 8%, `fold` 3%. The tables do not judge which route to step. With the root problem given its leaf route alone, which is what a perfect choice of route would do on this battery, the first pass of the level below the answer is 110 of 1,189 million cells, 9.3%. So where the choice of route is right, the part of the work that the tables can reach is four times as large a share.

**The early comparison finds many answers before that level exists.** `make ceiling` rebuilds, for each of 259 tasks solved soundly, the bank up to the level below the answer. On 68 of the 259 the answer takes no argument from that level, so comparing ahead finds it with the level never enumerated. Those 68 are the tasks with the largest levels: the level they skip is two thirds of all the cells measured.

**The tables are right, and the types do little.** On the same 259 tasks, the candidates that would be put off hold 53% of the level below the answer: 3% by type alone and 50% by the tables. Where a sequence is wanted it is 73%, and where an integer is wanted 50%. On none of the 259 do the tables put off a class that the answer needs. On the 191 tasks where the level cannot be skipped, what is put off, with the answer still found, is 31 million cells, 4% of the cells measured.

## What to examine again on harder tasks

Each item names the measurement, the command, and today's figure to set the new one beside.

1. **The share of the work that the tables can reach.** `make anatomy` gives the cells of the first pass of the level below an answer, in the root's bank, as a share of all cells. Today it is 2.3% in the search as it is, and 9.3% with the leaf route alone. If it is a few percent on the harder set too, no vocabulary of this kind can pay there, whatever the tables hold.
2. **Whether the tables are still right.** `make ceiling` judges every candidate of the level below each answer, and reports the share put off and whether a class that the answer needs was put off. Today: 53% put off, and a needed class on none of 259 tasks. The tables are made from probes, which are terms of up to two library functions on made-up inputs. Answers of five or more functions have arguments that are themselves three or four functions deep, and I have not measured whether probes of two functions show the labels that such arguments have. A wrong entry costs time and no answer, since a candidate put off is still evaluated in a later pass.
3. **Arm 6 against arm 3, not only against arm 2.** Arm 3 has the passes and no vocabulary, so the difference between the two is what the vocabulary buys. Today arm 6 takes 1.8% fewer cells and 4 fewer seconds than arm 3, and solves one more task. Arm 3 in turn takes 0.7% fewer cells and 1 second less than arm 2.
4. **The cost of building the vocabulary as the library grows.** Today: 17.5 to 18 seconds and 599 million cells for a library of 51 functions, against 50 seconds for the whole battery. The probe rows are the results of terms of up to two library functions, so their number grows about as the square of the library. In X5 the library grows while the kernel runs, and nothing is built to add a function to the tables without building them again.
5. **The totals, and the tasks solved by every arm.** Unsolved tasks cost the whole budget in every arm, so on a set where more is unsolved every ratio between arms moves toward 1. Report both. Today, on the 297 tasks that arms 2 and 6 both solve soundly, arm 6 takes 0.95 times the cells of arm 2.
6. **The parts of the plan's gate that were not measured:** tasks that need a never-used function, scored apart; arm 1 averaged over more than two random orders of the library; and the tasks of X3 with distractors.
7. **Integer words.** You confirmed the score by bits. With two-part words, measured on 2 December, the tables put off a class that an answer needed on 1 task of 266, so that enlargement stays off. Take `make ceiling` again before turning it on.
8. **What the vocabulary costs to keep.** `vocab.lisp` is 518 lines and 212 of the kernel's 2,065 points of complexity. The passes that it acts through are about 100 points more in `store.lisp` and `synth.lisp` (my estimate; the other note says how it was made). Together that is about 15% of the kernel, kept for a saving of 2.4% of the cells and 9% of the seconds of the default search today. By your rule for decisions, a thing that costs complexity needs evidence, and this is the figure the evidence has to beat.

**What "harder" has to mean for this question.** This is my reading of the figures above, not a measurement. The tables can pay only where the level below the answer is a large part of the work and cannot be skipped. That points to answers of five or more functions, to a larger library in scope, and to answers whose last step takes an argument from the level below it, so that comparing ahead does not find them. It also points to fixing the choice of route first: on this battery the share rose from 2.3% to 9.3% when the other routes were taken away.

**Where the vocabulary was not tested at all.** X4 tests the tables in one place, the judgement of a candidate one step below the answer (and, in the first forms of the label arms, at the last step). The plan gives the vocabulary other uses, and you asked on 26 November that four of them not be lost. None is built and none is measured in the kernel, so the gate of X4 says nothing about them:

- a requirement passed back through any operator by its table, as a coarse requirement on the argument (§6.4, purpose 2);
- words as ready-made guards for a conditional (§6.4, purpose 1);
- the look-ahead on labels from a held answer (§7.2, step 4), which is built for types only;
- a table for each construct, read on the labels of a problem, to choose among routes (§7.2, control; §7.4). Of the four this is the one that today's figures point to, since the choice of route is where the cells go. It needs the labels of a problem written into the record, which is not built.

## How to run it again

```
make x4          # plain, early and tentative; six minutes
make x4-all      # all ten arms; seventeen minutes
make anatomy     # where arm 6 spends its cells; ten minutes
make ceiling     # what the tables put off, and whether rightly
make predictions # what a step costs beside its prediction
```

Compare seconds only between runs that each had a process of their own and took turns in one block. Arm 6 takes 2.0 GB of memory at its peak, nearly all of it the vocabulary, and the other arms under 0.8 GB. The outputs behind this note are in `gates/results/predictions/`.

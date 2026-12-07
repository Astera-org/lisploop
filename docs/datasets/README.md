# Measurements for choosing a test set for reflection

*6 December 2026. Nothing under `v2/` is changed or written by these scripts. The kernel is the
committed one (`d4d54ee`), loaded read-only, in its default search unless an arm says otherwise.
Work is in cells and is deterministic.*

This directory holds the scripts and the outputs behind the comparison of candidate task sets.
It is a record of what was measured, not a plan. `out/` holds one line for each task of each run.
The note that reads these results, with the survey of the literature and what is asked of you,
is `docs/datasets.md`.

## How to run

    bash fetch.sh        # public data, about 210 MB, into data/ (not under git)
    bash rebuild.sh      # everything, about 30 minutes on 32 cores
    bash rebuild.sh x4|depth|latent|factor|lists|oeis|omniglot|structure

`bench.lisp` is the one harness: it runs the search on a task file under a chosen scope of the
library. Its head lists the options. Run with `tasks=v2/gates/results/tasks/battery.sexp
filter=x4held scope=all` it gives the figures of experiment X4 exactly: 297 sound, 2 impostors,
22 not determined, 18 unsolved, 1,814,944,227 cells. `python3 summ.py out/NAME.txt` prints the
counts of any run.

The budget is 50 million cells for each task except where stated. *Sound* is right on every
held-out row.

## 1. The battery of X4, made deeper (`make_deep.py`)

Random typed compositions of exactly k of the 51 library functions, 60 tasks for each k, made
as the battery is made, with the 51 in scope.

| Functions in a task | Sound at 50 million | Sound at 500 million | Impostors at 50 million |
|--------------------:|--------------------:|---------------------:|------------------------:|
| 2 | 59 | | 0 |
| 3 | 52 | | 3 |
| 4 | 35 | 48 | 5 |
| 5 | 16 | 34 | 2 |
| 6 | 8 | 10 | 8 |
| 7 | 4 | | 6 |
| 8 | 3 | | 3 |

Ten times the budget buys about one more function.

## 2. The battery of X4 under four scopes

The 339 held-out tasks of X4. Only the functions in scope change.

| In scope | Sound | Impostors | Not determined | Unsolved | Cells, millions |
|:---------|------:|----------:|---------------:|---------:|----------------:|
| No library function | 77 | 14 | 7 | 241 | 9,558 |
| The 51, less the 2 to 4 the task was made from | 142 | 18 | 16 | 163 | 10,310 |
| The 51 (experiment X4) | 297 | 2 | 22 | 18 | 1,815 |
| Only the 2 to 4 the task was made from | 329 | 2 | 8 | 0 | 17.4 |

Knowing which functions a task needs is worth 105 times in cells on this battery. The ceiling of
a choice among routes is 2.5 times (README of `v2/`).

## 3. A battery with a hidden library (`make_latent.py`, `learn_fragments.py`)

24 macros are drawn once, each a random composition of 2 of the 51 functions. A task is a chain
of 1 to 4 macros, drawn with Zipf weights, written out as 2 to 8 library functions. The solver is
shown rows only. 162 tasks to learn from and 162 held out. The learner is a script of fixed code
outside the kernel: it takes every connected piece of 2 or 3 library calls from the programs the
kernel accepted on the learning half, and keeps the 24 pieces that occur most (in 2 tasks or
more). Nothing in it was tuned, and its own work is not counted in cells.

Sound programs on the held-out half, by the number of macros in a task:

| In scope beside the 51 | 1 (12 tasks) | 2 (60) | 3 (60) | 4 (30) | All 162 | Cells, millions |
|:-----------------------|----:|----:|----:|----:|----:|------:|
| Nothing | 12 | 42 | 7 | 2 | 63 | 3,989 |
| 24 pieces learned from 74 accepted programs | 12 | 48 | 24 | 2 | 86 | 2,743 |
| The same, learned a second time from the first round's answers | 12 | 44 | 26 | 2 | 84 | 2,844 |
| The 24 true macros | 12 | 52 | 34 | 2 | 100 | 2,278 |
| The 24 true macros, and the 51 out of scope | 12 | 55 | 52 | 11 | 130 | 1,018 |

Twelve of the 24 kept pieces are true macros, or equal one on its domain. The control: the same
learner on the battery of X4, learning from its other half, gives 284 sound where the default
search gives 297, with 54% more cells (2,787 million).

A second draw of the macros and the tasks (`make_latent.py DIR second`, the same sizes; the
learner kept 24 pieces from 59 accepted programs):

| In scope beside the 51 | 1 (12 tasks) | 2 (60) | 3 (60) | 4 (30) | All 162 | Cells, millions |
|:-----------------------|----:|----:|----:|----:|----:|------:|
| Nothing | 12 | 43 | 5 | 1 | 61 | 5,286 |
| 24 pieces learned | 12 | 41 | 21 | 5 | 79 | 4,226 |
| The 24 true macros | 12 | 60 | 42 | 3 | 117 | 2,864 |
| The 24 true macros, and the 51 out of scope | 12 | 60 | 56 | 10 | 138 | 1,468 |

Two seeds, and 8 rows a task: 6 to 32 tasks of each arm are reported as not determined.

## 4. A ladder of factorization (`make_factor.py`)

Two parts, A over `xs` and B over `ys`, each a random composition of 2 or of 3 library functions
that returns a sequence. 40 pairs of each size, the same rows in every form.

| Form of the task | Sound | Cells, millions |
|:-----------------|------:|----------------:|
| A alone, and B alone | 158 of 160 | 194 for both |
| The pair `(A(xs), B(ys))` | 78 of 80 | 566 |
| The pair, with the law route on | 78 of 80 | 610 |
| `zip_add(A(xs), B(ys))` | 6 of 80 | 3,965 |
| The same with the law route on | 2 of 80 | 3,987 |

## 5. More rows, and one wrong cell

The 339 held-out tasks of X4, with rows moved from the held-out rows into the given ones, and
with 1 added to one cell of one given output.

| Rows given | Sound | Impostors | Not determined | Unsolved | Cells, millions |
|:-----------|------:|----------:|---------------:|---------:|----------------:|
| 8 (experiment X4) | 297 | 2 | 22 | 18 | 1,815 |
| 32 | 311 | 0 | 4 | 24 | 3,112 |
| 72 | 305 | 0 | 1 | 33 | 4,952 |
| 8, one cell wrong | 0 | 11 | 64 | 264 | 13,878 |
| 32, one cell wrong | 0 | 1 | 14 | 324 | 16,411 |

## 6. Two published list benchmarks, as they are

No scaffolding: the kernel's operators only, each task alone.

**The List Function 250** (Rule et al., Nature Communications 2024; 250 functions from a list of
naturals to a list, 11 examples each; the paper's data files hold the answers of 498 people and
of six models).
`lf250_to_sexp.py`, `lf250_trials.py`, `lf250_score.py`.

With 8 examples given and 3 held out (ordering 1):

| In scope | Sound, of 250 | Cells, millions |
|:---------|--------------:|----------------:|
| No library function | 92 | 7,824 |
| The 51 of `gates/library.sexp` | 84 | 8,563 |
| Each function the search accepts, for the tasks after it | 56 | 9,979 |

In the paper's own form: on trial t the learner has seen t - 1 examples and must give the output
of the next input exactly. Accuracy is the mean over a function's 11 trials and then over
functions. The kernel is counted wrong on trial 1, and its answer is its best guess (the program
returned, or the term still held at the budget). The human and model figures are computed here
from the paper's data files with that estimator. A survey of the paper gave 0.52 for people; I
did not find the estimator that gives it.

| Learner | First 100 functions | All 250 | Never right, of the first 100 |
|:--------|--------------------:|--------:|------------------------------:|
| People | 0.445 | 0.387 | |
| MPL, 500,000 steps (the paper's model) | 0.514 | | 9 |
| Fleet, 500,000 steps | 0.485 | | 14 |
| Codex, best of 50 | 0.449 | | 8 |
| MPL, 5,000 steps | 0.431 | | 12 |
| **`v2`, default search, 50 million cells a trial** | **0.396** | **0.319** | **41** |
| Codex, greedy | 0.322 | | 36 |
| Fleet, 5,000 steps | 0.246 | | 46 |
| Enumeration (DreamCoder's enumerator, 10 minutes a trial) | 0.181 | | 69 |
| Metagol | 0.173 | | 64 |
| RobustFill | 0.157 | | 72 |

The kernel is level from trial 4 on (0.37 to 0.38); people rise to 0.50 by trial 9. Per-function
accuracy of the kernel against people: r = 0.28. The kernel was run on one ordering of the five,
and the models on all five.

**DreamCoder's list tasks** (217 tasks in 56 families; `eclist_to_sexp.py`), 10 examples given
and 5 held out:

| In scope | Sound, of 217 | Cells, millions |
|:---------|--------------:|----------------:|
| No library function | 150 | 2,623 |
| The 51 of `gates/library.sexp` | 154 | 3,142 |
| Each function the search accepts, for the tasks after it | 122 | 4,446 |

For scale only, since the protocol differs: EC2 reports 37% for enumeration, 62% with a learned
grammar, 79% with a learned library and no neural network, and 94% in full, on a held-out half.

## 7. What there is to learn across the tasks of a set (`corpus_structure.py`)

Each set's programs are split in two halves, and each half is scored by counts taken on the
other. *Blind* is the bits of a program when every token is as likely as any other. *Context*
is the bits when a token is predicted from its parent and its place. *Pieces* is the 24 commonest
pieces of 2 or 3 operators of one half, matched on the other.

| Programs | Number | Median bits, blind | Median bits, context | Programs a piece occurs in | Operators the pieces save |
|:---------|-------:|-------------------:|---------------------:|-------:|-------:|
| Battery of X4, truths | 1,200 | 29.8 | 22.4 | 5% | 2% |
| Random, 5 to 7 functions, truths | 180 | 45.6 | 46.3 | 15% | 3% |
| Hidden-library battery, truths | 324 | 34.7 | 15.9 | 82% | 29% |
| List Function 250, truths in the paper's DSL | 250 | 48.0 | 22.2 | 55% | 19% |
| ARC, Hodel's hand-written solvers | 400 | 212 | 117 | 48% | 6% |
| The kernel's answers on X4 | 299 | 23.6 | 17.5 | 6% | 2% |
| The kernel's answers on the hidden-library battery | 146 | 27.8 | 16.4 | 41% | 15% |
| The kernel's answers on the List Function 250 | 93 | 49.1 | 21.6 | 91% | 27% |
| The kernel's answers on DreamCoder's list tasks | 155 | 40.1 | 15.0 | 75% | 29% |

Blind takes no account of types, so it overstates what a typed enumeration pays. The halves are
taken in the order of the file: another order of the same 299 answers on X4 gave 17.0 bits, 7%
and 3%.

## 8. Which route gives the answers (`route_heads.py`)

The outermost operator of each sound answer, as a share of the set's sound answers.

| Set | Sound | A library function | `tabulate` | `scan` | `gather` | A leaf | Other |
|:----|------:|----:|----:|----:|----:|----:|----:|
| X4, the 51 in scope | 297 | 86% | 1% | 0% | 0% | 0% | 13% |
| Hidden-library battery, nothing beside the 51 | 63 | 86% | 2% | 0% | 0% | 0% | 13% |
| List Function 250, no library | 92 | 0% | 72% | 9% | 16% | 2% | 1% |
| DreamCoder's list tasks, no library | 150 | 0% | 41% | 24% | 11% | 14% | 9% |

## 9. OEIS, as it is (`oeis_to_sexp.py`)

1,000 sequences drawn at random from the 207,490 that have 20 terms below a million and at
least 4 distinct values among the first 12. The input
is n and the output a(n); 12 terms given, 8 held out, 20 million cells, no library.

5 sound, 11 impostors, 2 not determined, 982 unsolved. A search ends at about 4.4 million cells,
when the terms of 12 nodes over one integer are exhausted. The kernel has no self-call and no
loop.

## 10. Omniglot: how much of a drawing is a discrete code (`omniglot_probe.py`)

The 13,180 drawings of the 20 evaluation alphabets, from the pen strokes. A stroke is simplified
to a polyline (tolerance 6, on a glyph about 105 across) and each segment becomes one of 8
directions. The code is fixed, not learned.

- A drawing is 183 points, 2.75 strokes and 7.3 segments on average: 2,566 bits as points, 89
  bits as directions and lengths.
- Two drawers of one character agree on the number of strokes 49.8% of the time, on the code as
  drawn 4.5%, and on the code with order and direction forgotten 7.3% (3% to 8% over tolerances
  3 to 10).
- Classifying one drawer's 20 characters from another's, within an alphabet, with the pen strokes
  given: the code alone is wrong 59% to 69% of the time, a geometric distance on the points alone
  42%, and the two combined 43% to 55%, so no better than the geometry. The published figures, from images, are 3.3% for
  Bayesian Program Learning, 4.5% for people and 38.8% for the same geometric distance.

## What these runs do not show

- Each generated set is one seed, except the hidden-library battery, which has two. The counts
  are of single tasks (60 to 340).
- The learner of section 3 is a script outside the kernel. Its result says the set responds to a
  learner; it is not a mechanism for the kernel.
- The published benchmarks were run on one ordering and scored on few held-out rows (3 and 5),
  so an impostor can pass as sound there.
- Seconds were not compared. Every figure is in cells.

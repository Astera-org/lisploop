# A task set for reflection: what structure it needs, and what the candidates measure

*6 December 2026. Nothing under `v2/` is changed by this work. The kernel is the committed one
(`d4d54ee`), loaded read-only by a bench script, in its default search unless an arm says
otherwise. The scripts and every output are in `docs/datasets/`.*

You asked for four things: help with what "structured" should mean for a benchmark, since a
deeper battery is only a larger unbiased search; an assessment of the Hutter prize, Omniglot and
ARC-AGI-1 and 2 as test sets; a survey of other sets, the FlashFill lineage among them; and
experiments, so that the choice rests on data. This note gives a summary, then the case against
depth, then what structure can mean, then the runs on generated and on published sets, then the
three sets you named and the rest of the literature, and last what is yours to decide. The README
of `v2/` asks the same question as item 1 of "To decide before reflection is built further";
section 10 answers it.

Each claim is marked with where it comes from:

- **[measured]** I ran it today. The name after it is the output file in `docs/datasets/out/`.
- **[code]** I read it in the source.
- **[document]** A plan, a prompt or a note of this repository says it, and I did not check it
  again.
- **[survey]** A paper, a repository or a results page says it. It was read today, by me or by
  one of three survey agents, and the figure was not checked against a second source. Results
  dated in the second half of 2026 rest on that reading alone.
- **[proposal]** It is my suggestion. It is not built.

A *cell* is the kernel's unit of work, as in the README. Cells are deterministic, so every count
below can be reproduced exactly with `docs/datasets/rebuild.sh`. The budget is 50 million cells a
task except where stated.

Five words are used in a fixed sense throughout.

- A returned program is **sound** when it is right on every held-out row and an **impostor**
  when it is wrong on one. A task is **not determined** when the kernel reports that the rows do
  not decide between two programs, and **unsolved** when the budget ends. These are the verdicts
  of experiment X4.
- The **scope** of a search is the set of library functions it may call. *The 51* are the
  functions of `v2/gates/library.sexp`.
- A **piece** is a connected part of an accepted program, of 2 or 3 library calls, with numbered
  places where its arguments were.
- The **floor** of a set is what the kernel does on it as it is. The **ceiling** is what it does
  when it is handed what a perfect learner would have learned.
- **Accumulation** is the kernel's own ladder: each function a search accepts is defined, and is
  in scope for every task after it.

## 1. Summary

**A deeper battery measures the wall and nothing else.** With the 51 in scope, the kernel finds
59 of 60 random compositions of 2 functions, 35 of 4, 8 of 6 and 3 of 8. Ten times the budget
buys about one more function [measured]. Nothing is shared between such tasks: a learner that
keeps the commonest pieces of accepted programs takes X4 from 297 sound tasks to 284 and costs
54% more cells [measured]. This agrees with the audit of 3 December, where readings lost five
tasks on X4 [document].

**What X4 can measure is relevance, and the headroom there is large.** With only the 2 to 4
functions a task was made from in scope, the kernel finds 329 of the 339 held-out tasks in 17.4
million cells. With all 51 it finds 297 in 1,815 million. That is 105 times, where the ceiling of
a choice among routes is 2.5 times [measured; the 2.5 is from `docs/reflection.md`]. Your remark
there, that a policy which rules out branches by context changes the base of the exponent, is
this number.

**"Structured" should mean three separate things**, because reflection could buy three separate
things: fewer choices at a node, fewer nodes in an answer, and a sum where there was a product.
Each needs its own kind of structure in the tasks, and each can be given a ceiling (section 3).

**Two generated sets respond to a learner, and have ceilings.** In the first, tasks are chains
of macros from a hidden library of 24. Sound, of 162 held-out tasks, on two draws [measured]:

| In scope beside the 51 | First draw | Second draw |
|:-----------------------------------------------------------|----:|----:|
| Nothing (the floor) | 63 | 61 |
| 24 pieces learned from the kernel's answers on the other half | 86 | 79 |
| The 24 true macros (the ceiling) | 100 | 117 |
| The 24 true macros, and the 51 out of scope | 130 | 138 |

In the second, a task has two parts over two inputs. The kernel finds 158 of 160 parts alone and
78 of 80 pairs, and 6 of 80 when the two parts are added element by element [measured].

**Of the published sets, the List Function 250 fits best, and the kernel as it is sits between
the paper's baselines and people.** It is 250 functions from a list of naturals to a list, with
the answers of 498 people and six models in public files (Rule et al., Nature Communications
2024). In the paper's own protocol, on its first 100 functions [measured from the paper's data
files, and from `lf250-trials`]:

| Learner | Accuracy | Functions never right, of 100 |
|:----------------------------------------------|------:|----:|
| MPL, the paper's model, 500,000 steps | 0.514 | 9 |
| Codex, best of 50 samples | 0.449 | 8 |
| People | 0.445 | |
| `v2`, default search, no library | 0.396 | 41 |
| DreamCoder's enumerator, 10 minutes a trial | 0.181 | 69 |
| RobustFill | 0.157 | 72 |

**Accumulation loses on both published list sets, and that is the thing a reflective mechanism
has to beat.** On the List Function 250 the kernel finds 92 of 250 with each task alone and 56
with accumulation. On DreamCoder's 217 list tasks it finds 150 alone and 122 with accumulation
[measured]. Yet the answers on both sets share a great deal: pieces taken from half of the
kernel's answers on the List Function 250 occur in 91% of the other half's (section 2.2).

**Of the three sets you named, none is the first to use** (section 6). The Hutter prize is won
by mixing thousands of context predictors, and the kernel fits exactly or not at all: one wrong
output cell takes X4 from 297 sound tasks to none [measured]. Omniglot is two steps away: a
fixed discrete code of the pen strokes is shared by two drawers of one character 4.5% of the
time, so the identity of a character is in its geometry and a model of the residual, which the
kernel lacks [measured]. On ARC your worry is borne out by a number: the hand-written solvers of
the 400 training tasks have a median of 117 bits each *after* a model of context is learned from
the other half, so progress there comes from adding primitives [measured].

**What is asked of you** is in section 10: which set is the gate of X7, whether the generated
sets go under `v2/gates/`, how many rows a task of a new set has, what a learner is charged, and
which of two gaps in the kernel is opened first.

## 2. Why a deeper battery does not test reflection

### 2.1 Depth

Random typed compositions of exactly k of the 51, made as the battery of X4 is made, 60 tasks
for each k, the 51 in scope [measured: `deep-2` to `deep-8`, `deep-4-500M` to `deep-6-500M`].

| Functions in a task | Sound | Impostors | Not determined | Unsolved | Sound at 500 million |
|--------------------:|------:|----------:|---------------:|---------:|---------------------:|
| 2 | 59 | 0 | 1 | 0 | |
| 3 | 52 | 3 | 5 | 0 | |
| 4 | 35 | 5 | 6 | 14 | 48 |
| 5 | 16 | 2 | 3 | 39 | 34 |
| 6 | 8 | 8 | 3 | 41 | 10 |
| 7 | 4 | 6 | 7 | 43 | |
| 8 | 3 | 3 | 5 | 49 | |

Tasks of 5 functions at 500 million cells do as tasks of 4 do at 50 million. Beyond 5 the tenfold
budget buys less than one function. From 6 functions on, as many wrong programs are returned as
right ones. This is the second candidate of the README's item 1, and it does what the README
says of it: it tests depth.

### 2.2 What the tasks of a set share

To ask what a learner could carry from one task of a set to another, I split a set's programs in
two halves and scored each half by counts taken on the other [measured: `corpus-structure`,
`corpus-structure-kernel`]. *Blind* is the bits of a program when every token is as likely as
any other. *Context* is the bits when a token is predicted from its parent and its place under
the parent. *Pieces* are the 24 commonest pieces of one half, matched on the other.

| Programs | Number | Median bits, blind | Median bits, context | Programs a piece occurs in | Operators the pieces save |
|:---------|-------:|-------------------:|---------------------:|-------:|-------:|
| Battery of X4, truths | 1,200 | 29.8 | 22.4 | 5% | 2% |
| Random, 5 to 7 functions, truths | 180 | 45.6 | 46.3 | 15% | 3% |
| Hidden-library battery, truths | 324 | 34.7 | 15.9 | 82% | 29% |
| List Function 250, truths in the paper's language | 250 | 48.0 | 22.2 | 55% | 19% |
| ARC, Hodel's hand-written solvers | 400 | 212 | 117 | 48% | 6% |
| The kernel's answers on X4 | 299 | 23.6 | 17.5 | 6% | 2% |
| The kernel's answers on the hidden-library battery | 146 | 27.8 | 16.4 | 41% | 15% |
| The kernel's answers on the List Function 250 | 93 | 49.1 | 21.6 | 91% | 27% |
| The kernel's answers on DreamCoder's list tasks | 155 | 40.1 | 15.0 | 75% | 29% |

On random compositions the pieces save 2% to 3% of the operators, and on the list sets and the
hidden-library battery 15% to 29%. A model of context about halves the bits of a program on
every set but the random ones. ARC's solvers are a case of their own (section 6.3). On X4 it saves 7
bits of 30; I read those as the types, which forbid some successions, and did not measure that.
On 180 random programs it saves nothing, though 180 programs are few to count 51 functions on.

Three cautions. Blind takes no account of types, so it overstates what a typed enumeration pays.
The halves are taken in the order of the file: another order of the same 299 answers on X4 gave
17.0 bits, 7% and 3%. And the measure says what is there to be learned, not that a search can
use it: section 5 shows a set where it is there and accumulation loses.

### 2.3 A learner on X4

The learner is `learn_fragments.py`, a script of fixed code outside the kernel. It takes every
piece from the programs the kernel accepted on one half of a set. Among the pieces that occur in
2 tasks or more, it keeps the 24 with the largest product of the tasks they occur in and the
calls they save. Their definitions are put in scope beside the 51 for the
other half. Nothing in it was tuned.

| X4, 339 held-out tasks | Sound | Impostors | Not determined | Unsolved | Cells, millions |
|:-----------------------|------:|----------:|---------------:|---------:|----------------:|
| The default search | 297 | 2 | 22 | 18 | 1,815 |
| With 24 pieces learned on the other half | 284 | 3 | 25 | 27 | 2,787 |

[measured: `x4-all`, `x4-held-learned`]. The same learner gains 23 and 18 tasks on the two
draws of the hidden-library battery (section 4.1). So X4 is the control on which a mechanism
that carries terms must not lose, and it cannot be the set on which such a mechanism is shown
to win.

### 2.4 Where X4 does have headroom

The 339 held-out tasks, with only the scope changed [measured: `x4-none`, `x4-minus-used`,
`x4-all`, `x4-only-used`].

| In scope | Sound | Impostors | Not determined | Unsolved | Cells, millions |
|:---------|------:|----------:|---------------:|---------:|----------------:|
| No library function | 77 | 14 | 7 | 241 | 9,558 |
| The 51, less the 2 to 4 the task was made from | 142 | 18 | 16 | 163 | 10,310 |
| The 51 (experiment X4) | 297 | 2 | 22 | 18 | 1,815 |
| Only the 2 to 4 the task was made from | 329 | 2 | 8 | 0 | 17.4 |

The last row is an oracle: it knows which functions the answer uses. A predictor of relevance
would get some part of the 105 times, and how much can be told from the rows of a random task is
not known. But the arm costs nothing to run, it needs no new tasks, and it gives a ceiling to
anything that proposes to narrow the scope by context: words, labels of a problem, or a table
from past tasks.

## 3. What "structured" can mean

### 3.1 Three things reflection could buy

The cost of an enumeration is about $b^d$: $b$ choices at a node, $d$ nodes in the answer.
`docs/reflection.md` already says that a weight on routes changes neither, since it reorders the
same nodes. There are three things that do change the cost, and they are different.

| What is reduced | In $b$ and $d$ | What the tasks must have for it to be learnable | Ceiling measured here |
|:----------------|:-----------|:-----------------------------------------------|:----------------------|
| The choices at a node | $b$ | Which functions or operators matter can be told from the task, or from the term so far | 105 times in cells on X4, with only the task's functions in scope |
| The nodes of an answer | $d$ | Answers share parts larger than one function | 63 to 100 sound, and 61 to 117, with the true macros in scope |
| The product itself | $b^{d_1+d_2}$ becomes $b^{d_1} + b^{d_2}$ | A task splits into parts that can be checked apart | 158 of 160 parts alone, against 6 of 80 sums of two parts |

A battery of random compositions has none of the three by construction. Its functions are drawn
independently, so past tasks say nothing about which are relevant. Its answers share nothing
above a function (section 2.2). And `f(g(x))` does not split.

The three are easily confused in one result. On the hidden-library battery the true macros give
100 sound tasks with the 51 in scope and 130 without them: the first figure is the second row of
the table, and the difference between the two is the first row.

### 3.2 Ways to make such tasks

All [proposal] except the two marked as built.

| Family | What its tasks have | Row of 3.1 | How its ceiling is known | State |
|:-------|:--------------------|:-----------|:-------------------------|:------|
| A hidden library | Chains of macros drawn from a small hidden set, some far commoner than others | Nodes | Put the true macros in scope | Built, section 4.1 |
| A ladder of factorization | Two parts over two inputs, posed alone, as a pair, and combined by one function | Product | Pose the parts alone | Built, section 4.2 |
| A hidden topic | Each task draws one of a few topics, and a topic makes 6 to 8 of the 51 likely | Choices | The scope arm of section 2.4 | Not built |
| Parametric families | One skeleton with a constant that varies: add k, the k-th largest | Nodes, with a hole | Put the skeleton in scope | DreamCoder's list tasks are this, section 5.2 |
| Hand-built families | Functions written by people around a few concepts: index, slice, filter, count, fold | Nodes and choices | The truth programs, in the authors' language | The List Function 250 is this, section 5.1 |
| Repetition inside one task | An output that recurs, reflects or repeats along its positions | Product | The route written for it | Exists: the panel for symmetry [document] |
| Refutations that repeat | The same reason closes many problems: Sudoku graded by technique | Choices | A solver with the technique | Not built; needs the record to keep why a problem closed [document: `docs/reflection_audit_old.md`, section 7] |
| Lifted tasks over the library | A function applied to every element, a selection, a fold with a function as its step | Choice of route | None | The README's first candidate; not built |

### 3.3 What a set needs beside structure

[proposal] Whatever its structure, I would ask five things of a set before a result on it is
believed. Twice this month a mechanism that did well on tasks of the kind it was written for
did not hold on X4 [document: `docs/symmetry_audit.md`, `docs/reflection_audit_old.md`], and
these are what would catch that early.

1. A floor and a ceiling, so that a gain is a share of something.
2. A control with the same functions and no structure. X4 is that control.
3. Whole families held out, since carrying within a family and across families are different
   results [document: `docs/reflection_audit_old.md`, section 7.2].
4. Enough rows that "sound" means sound (section 9).
5. The learner's own work counted, in cells, beside what it saves.

## 4. Two generated sets with ceilings

### 4.1 A hidden library

`make_latent.py` draws 24 macros once, each a random composition of 2 of the 51. A task is a
chain of 1 to 4 macros, drawn with Zipf weights, and is written out as 2 to 8 library functions.
The solver is shown rows only. There are 162 tasks to learn from and 162 held out. The learner
is the script of section 2.3, run on the kernel's own answers to the learning half.

Sound programs on the held-out half, by the number of macros in a task [measured:
`lat-held-floor`, `lat-held-learned1`, `lat-held-learned2`, `lat-held-oracle`,
`lat-held-macros-only`]:

| In scope beside the 51 | 1 (12 tasks) | 2 (60) | 3 (60) | 4 (30) | All 162 | Cells, millions |
|:-----------------------|----:|----:|----:|----:|----:|------:|
| Nothing | 12 | 42 | 7 | 2 | 63 | 3,989 |
| 24 pieces learned from 74 accepted programs | 12 | 48 | 24 | 2 | 86 | 2,743 |
| The same, learned again from the first round's answers | 12 | 44 | 26 | 2 | 84 | 2,844 |
| The 24 true macros | 12 | 52 | 34 | 2 | 100 | 2,278 |
| The 24 true macros, and the 51 out of scope | 12 | 55 | 52 | 11 | 130 | 1,018 |

A second draw of the macros and the tasks, with the same sizes [measured: `lat2-*`]:

| In scope beside the 51 | 1 (12 tasks) | 2 (60) | 3 (60) | 4 (30) | All 162 | Cells, millions |
|:-----------------------|----:|----:|----:|----:|----:|------:|
| Nothing | 12 | 43 | 5 | 1 | 61 | 5,286 |
| 24 pieces learned from 59 accepted programs | 12 | 41 | 21 | 5 | 79 | 4,226 |
| The 24 true macros | 12 | 60 | 42 | 3 | 117 | 2,864 |
| The 24 true macros, and the 51 out of scope | 12 | 60 | 56 | 10 | 138 | 1,468 |

What the tables say:

- *The set responds.* A plain learner gains 23 tasks on one draw and 18 on the other, nearly all
  of them tasks of 3 macros, and saves a fifth to a third of the cells.
- *There is room above it.* The true macros give 14 and 38 tasks more than the learned pieces.
  On the first draw, 12 of the 24 kept pieces are true macros or equal one on its domain.
- *A second round does not help* (84 against 86). The learner is too plain to gain from its own
  answers.
- *Tasks of 4 macros stay out of reach* while the 51 are in scope: 2 or 3 of 30 with the true
  macros, and 10 or 11 with the 51 removed. That is relevance, not the library.

With 8 rows a task, 6 to 32 tasks of each arm are reported as not determined.

### 4.2 A ladder of factorization

`make_factor.py` makes two parts, A over `xs` and B over `ys`, each a random composition of 2 or
of 3 library functions that returns a sequence. There are 40 pairs of each size. Every form of a
pair has the same rows [measured: `factor-a`, `factor-b`, `factor-tuple`, `factor-zipadd`,
`factor-tuple-laws`, `factor-zipadd-laws`].

| Form of the task | Sound | Cells, millions |
|:-----------------|------:|----------------:|
| A alone, and B alone | 158 of 160 | 194 for both |
| The pair `(A(xs), B(ys))` | 78 of 80 | 566 |
| The pair, with the law route on | 78 of 80 | 610 |
| `zip_add(A(xs), B(ys))` | 6 of 80 | 3,965 |
| The same, with the law route on | 2 of 80 | 3,987 |

The kernel splits a pair, at three times the cells of the parts. It does not split a sum of two
unknown parts, and the law route does not change that: with it four fewer are found. The
ladder is short because `concat` is not among the 51 [code: `gates/library.sexp`], so the rung
between the pair and the sum is missing. `zip_add` is the hard end: each output element mixes
both parts. A mechanism that proposes "the output is some function of a part over `xs` and a
part over `ys`" has 72 tasks to gain here and a known ceiling.

## 5. Published sets, run as they are

No scaffolding in any of these: the kernel's operators only, and the paper's rows.

### 5.1 The List Function 250

Rule et al., Nature Communications 2024. 250 functions
from a list of naturals to a list, 11 examples each in five orderings, in hand-built families
(index, slice, filter, count, fold, unfold) [survey]. The repository holds a truth program for
each in the paper's own language, and the OSF project `gq2hj` holds the answers of 498 people
and of six models, trial by trial. The models were run on the first 100 functions [survey].

With 8 examples given and 3 held out, ordering 1 [measured: `lf250-none`, `lf250-all`,
`lf250-ladder`]:

| In scope | Sound, of 250 | c001 to c080 | c081 to c100 | c101 to c250 | Cells, millions |
|:---------|--------------:|----:|----:|----:|----------------:|
| No library function | 92 | 38 | 8 | 46 | 7,824 |
| The 51 | 84 | | | | 8,563 |
| Accumulation, in the paper's order | 56 | 30 | 7 | 19 | 9,979 |

In the paper's own form, on trial t the learner has seen t - 1 examples and must give the output
of the next input exactly. Accuracy is the mean over a function's 11 trials and then over
functions. The kernel is counted wrong on trial 1, and its answer on a later trial is its best
guess: the program returned, or the term still held when the budget ends. It was given 50
million cells a trial, which comes to 269 million cells a function for its 10 searches. The
figures for people and for the models are computed here from the paper's files with the same
estimator [measured: `lf250-trials`, `lf250-given01` to `lf250-given10`].

| Learner | First 100 functions | All 250 | Never right, of the first 100 |
|:--------|--------------------:|--------:|------------------------------:|
| MPL, 500,000 steps (the paper's model) | 0.514 | | 9 |
| Fleet, 500,000 steps | 0.485 | | 14 |
| Codex, best of 50 | 0.449 | | 8 |
| People | 0.445 | 0.387 | |
| MPL, 5,000 steps | 0.431 | | 12 |
| **`v2`, default search, 50 million cells a trial** | **0.396** | **0.319** | **41** |
| Codex, greedy | 0.322 | | 36 |
| Fleet, 5,000 steps | 0.246 | | 46 |
| Enumeration (DreamCoder's enumerator, 10 minutes a trial) | 0.181 | | 69 |
| Metagol | 0.173 | | 64 |
| RobustFill | 0.157 | | 72 |

By the number of examples seen, over all 250:

| Examples seen | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
|:--------------|----:|----:|----:|----:|----:|----:|----:|----:|----:|----:|
| People | 0.19 | 0.32 | 0.39 | 0.42 | 0.46 | 0.47 | 0.47 | 0.50 | 0.50 | 0.50 |
| `v2` | 0.18 | 0.34 | 0.37 | 0.38 | 0.38 | 0.38 | 0.37 | 0.37 | 0.37 | 0.36 |

At one and two examples the kernel and people are level. What the kernel can find it finds from
two or three examples. After that people go on improving and the kernel does not: it is never
right on 41 of the first 100 functions and 132 of the 250. Function by function, the kernel's
accuracy and people's correlate at r = 0.28, so the two find different functions hard.

Three cautions on the comparison. The kernel was run on one ordering of the five and the models
on all five. The budgets are not comparable: steps of a sampler, minutes, and cells. And a
survey of the paper gave 0.52 for people where the data files give 0.445 by my estimator; I did
not find the estimator that gives 0.52.

### 5.2 DreamCoder's list tasks

217 tasks in 56 families, 27 of them with a parameter (add k, slice k to n) [survey]. 15 rows a
task: 10 given and 5 held out [measured: `eclist-none`, `eclist-all`, `eclist-ladder`].

| In scope | Sound, of 217 | Impostors | Not determined | Unsolved | Cells, millions |
|:---------|--------------:|----:|----:|----:|----------------:|
| No library function | 150 | 5 | 15 | 47 | 2,623 |
| The 51 | 154 | 1 | 14 | 48 | 3,142 |
| Accumulation, in the file's order | 122 | 3 | 17 | 75 | 4,446 |

The families the kernel fails are few and clear: the k-th largest (0 of 5), the k-th smallest (0
of 5), has k (0 of 6, all not determined), count k (1 of 6), is a multiple of k (1 of 5), rotate
by k (1 of 5), and the single tasks sort, fibonacci, max and min.

For scale only, since the protocol differs: EC2 reports 37% for enumeration, 62% with a learned
grammar, 79% with a learned library and no neural network, and 94% in full, on a held-out half
[survey]. The kernel's 150 of 217 is 69%, with each task alone and nothing learned.

### 5.3 OEIS

Gauthier and Urban (AAAI 2023) are the closest published case of a search made cheaper by its
own past results: 993 sequences solved unguided, 27,987 after 25 rounds of learning from their
own solutions, in under 100 CPU-days, and more than 78,000 since. Their language has 13
operators, with loops among them. 5,844 of the 27,987 solutions are within 12 operators, and 3,541
use no loop [survey].

I drew 1,000 sequences at random from the 207,490 that have 20 terms below a million and at
least 4 distinct values among the first 12. The input is n and the output a(n), 12 terms given
and 8 held out, 20 million cells, no library [measured: `oeis-none`].

5 sound, 11 impostors, 2 not determined, 982 unsolved. A search ends at about 4.4 million cells,
when the terms of 12 nodes over one integer are exhausted. The kernel has no self-call and no
loop [document: README, "What is not built"], and without one this set says nothing about
reflection.

### 5.4 Which route gives the answers

The README asks for "a set in which the right route differs from task to task". The outermost
operator of each sound answer is a fair proxy for the route that gave it [measured:
`route-heads`].

| Set | Sound | A library function | `tabulate` | `scan` | `gather` | A leaf | Other |
|:----|------:|----:|----:|----:|----:|----:|----:|
| X4, the 51 in scope | 297 | 86% | 1% | 0% | 0% | 0% | 13% |
| Hidden-library battery, floor | 63 | 86% | 2% | 0% | 0% | 0% | 13% |
| List Function 250, no library | 92 | 0% | 72% | 9% | 16% | 2% | 1% |
| DreamCoder's list tasks, no library | 150 | 0% | 41% | 24% | 11% | 14% | 9% |

So the two published sets have the character the README wanted from lifted tasks, DreamCoder's
more than Rule's, and the two generated sets do not: they test the carrying of terms and the
splitting of a task, with the leaf route giving nearly every answer.

## 6. The three sets you named

### 6.1 The Hutter prize

*Where it stands* [survey]. The record is 100,424,672 bytes for the first $10^9$ bytes of
Wikipedia (`fx2-cmix-T`, July 2026). It fell 7.5% in one step, through a small transformer
trained beforehand on the same text. The line it belongs to, PAQ and cmix, runs about 2,000 bit
predictors, each keyed by a hand-chosen context, beside an LSTM, and mixes them with a gated
network trained as it goes. On the first $10^8$ bytes cmix gives 14.6 million bytes, `xz` 24.7 and
`gzip` 36.4. I found no result from grammar induction or program synthesis that is near PAQ.

*Why not now.* Three reasons, the first measured.

1. The kernel fits exactly or not at all. With 1 added to one cell of one given output, X4 goes
   from 297 sound tasks to none, and costs 13,878 million cells where it cost 1,815 [measured:
   `x4-noise1`]. Text needs a probability for every symbol, and so a residual everywhere.
2. What wins there is the mixing of many weak predictors with weights fitted online. The
   kernel's strength is exact structure, which has little purchase on prose.
3. The scale is $10^9$ symbols, where a task here is 8 rows.

*What is worth taking from it* [proposal]. Its accounting: the score is the length of the
program plus the length of what the program leaves unexplained, in bits. That is the measure a
tolerance of residuals would need, and it would put Omniglot and the list sets on one scale. A
small form of the same idea exists: the KoLMogorov Test (ICLR 2025) asks for the shortest
program that prints a given sequence and scores it against `gzip`, and reports no enumerative
baseline [survey].

### 6.2 Omniglot

*What was done before* [survey]. Bayesian Program Learning is wrong on 3.3% of the 400 one-shot
trials, people on 4.5%. It remains the best program-based result: GNS is at 5.7%, RCN at 7.3%, a
prototypical network at 13.7%, and deep matchers at 0% to 2.5%. On the split with five training
alphabets BPL holds at about 4% and the meta-learners fall to about 30%. Two details matter for
your plan. BPL's library is not composed sub-programs: it is 1,250 clusters of sub-strokes with
a table of which follows which. And its parser works on the image, by thinning it to a
skeleton, proposing parses by random walks, and refining them by MCMC; no figure for its compute
is published. I found no work from 2023 to 2026 that learns a library, or uses a language model
to induce programs, on Omniglot's strokes. So the field is open, and a result would be new.

*A probe of how much of a drawing is a discrete code* [measured: `omniglot-eval-3`,
`omniglot-eval-6`, `omniglot-eval-10`]. I took the 13,180 drawings of the 20 evaluation
alphabets from the pen strokes. Each stroke is simplified to a polyline (tolerance 6, on a glyph
about 105 across) and each segment becomes one of 8 directions. The code is fixed, not learned.

- A drawing is 183 points, 2.75 strokes and 7.3 segments on average: 2,566 bits as points and 89
  bits as directions and lengths. So a drawing does compress to something the size of a small
  program.
- Two drawers of one character agree on the number of strokes 49.8% of the time, on the code as
  drawn 4.5%, and on the code with order and direction forgotten 7.3% (3% to 8% over tolerances
  3 to 10).
- Classifying one drawer's 20 characters from another's, within an alphabet, with the strokes
  given: the code alone is wrong 59% to 69% of the time, a geometric distance on the points 42%,
  and the two combined 43% to 55%, which is no better than the geometry.

For comparison, with the pen strokes given a time-warping match is wrong 17% of the time (Lake
et al., CogSci 2012) [survey]. So a fixed discrete code is far worse than a plain geometric
match. What two drawers of a character share is not a sequence of symbols. It is a shape, drawn
in an order and a direction that vary, and a program for it must come with a model of what it
leaves over.

*What this means for the plan* [proposal]. The idea is sound and it is two steps away. The
kernel would need a tolerance of residuals, which it does not have (section 6.1), and
real-valued parameters. A result is reportable when it is from images, against 3.3%, or else on
the five-alphabet split, where program-based methods hold and neural ones do not. A result with
the strokes given at test is an easier task and compares only with the 17%. The survey's
warning is that the preprocessing can do all the work, so the synthesiser would have to be
ablated against plain segmentation and clustering.

There is a cleaner path to the same place, and each step adds one thing:

1. *LOGO drawings.* DreamCoder's 160 tasks are exact and free of noise. On the harder set of
   LAPS (200 to learn from, 111 held out), enumeration over the base language solves 0.00%,
   with DreamCoder's learned library 41.4%, and with LAPS's library 62.2%, all without a neural
   network at test [survey]. That is a published floor and two published library results for an
   enumerative solver.
2. *Bongard-LOGO.* 12,000 problems, and every image comes with the action program that drew it
   [survey]. Jitter can be added at a known rate, so the recovery of a known program can be
   scored as the noise rises. This is where a residual model would be built.
3. *Omniglot,* as the test with real drawers.

This path is the crossover with deep learning that you ask for, and I would start it only after
the gate of X7 is passed on lists.

### 6.3 ARC-AGI-1 and 2

*Where it stands* [survey]. ARC-AGI-2 was saturated this year by language-model agents that
write and test code: the winner announced on 4 December scored 91.25% on the private set, where
the best score of 2025 was 24%. ARC-AGI-3 is interactive, has 25 public environments, and its
grand prize is unclaimed. The symbolic results on ARC-AGI-1 are: icecuber's 20.6% with 142
hand-written grid functions; DreamCoder's 70 of 400 training tasks and 18 of 400 evaluation
tasks with 77 primitives; and a pure-symbolic entry of this year at 17.6%, whose own ablation
keeps half the score with the search removed and concludes that "the power is in the starter
pack".

*Your worry, measured* [measured: `corpus-structure`]. Hodel wrote solvers by hand for all 400
training tasks, over 160 primitives. I parsed them as trees: a median of 13 operator nodes, 212
bits blind, and 117 bits when each token is predicted from its context by a model learned on the
other half. Pieces from one half occur in 48% of the other half's solvers and save 6% of their
operators. So even a learner that had seen 200 solved tasks would face answers of about $2^{117}$,
which no search reaches. Progress on these tasks comes from adding primitives that make the
answers short, and that is the smuggling you describe. Hodel says as much of his own language:
one could shorten any solver by adding a primitive for its task [survey].

*What could be used* [proposal]. Two derivatives fit, as tests of transfer across held-out
families and not as leaderboards. 1D-ARC has 18 kinds of task with about 50 tasks each on
single-row grids, which are integer sequences and need no scaffolding. ConceptARC has 16
concepts with 10 tasks each. The survey found that nobody runs held-out concept families as a
standard control, so doing it would itself be a contribution. I would not run the leaderboards.

## 7. Other sets in the literature

All [survey].

| Set | Size and types | What tasks share | Evidence that learning across tasks pays | Fit |
|:----|:---------------|:-----------------|:----------------------------------------|:----|
| LambdaBeam's 100 handwritten tasks, and AbstractBeam | Integers and integer lists with lambdas; 3 to 5 rows | Hand-written, so common idioms | Library learning in the loop: 50.2% to 53.6% on the handwritten tasks, and no gain on 100 random synthetic ones | Good, small, few rows |
| SyGuS, the bit-vector tasks by example, and Euphony | 750 tasks over 64-bit vectors | One grammar | A model of the grammar trained on 762 easy solutions solves 236 of 405 hard tasks, where the solver without it solves 87 | Fair |
| DeepCoder, PCCoder, ExeDec | Generated; integers and lists; 34 functions | Nothing: random compositions | ExeDec's five splits by composition are the only structure | Types fit, structure does not |
| Neo | 100 list tasks of 5 or more components | Nothing across tasks | Lemmas from conflicts inside one task: timeouts 44% without, 29% with | Fair |
| FlashFill, PROSE, FlashFill++ | 886 tasks in the FlashFill++ comparison (Duet 205, Playgol 327, PROSE 354); strings and dates | Topics | FlashFill++ 819 of 886, FlashFill 575 | Poor: strings |
| Myth and its successors; λ² | 43 to 45 tasks with recursion | Nothing | None: each task alone | Fair, tiny |
| LAPS and LILO | Strings, scenes and LOGO; 100 to 500 tasks each | Libraries with names | See section 6.2 | LOGO only |
| LODA | 156,241 programs for OEIS sequences | | None reported | An oracle of what is solvable |
| Sudoku, the files of `tdoku` | 49,158 puzzles of 17 clues; over 2 million rated hardest | Techniques, on a rated scale (X-wing 3.2, swordfish 3.8, chains from 6.5) | None: no work found that induces techniques from traces | For refutations, later |

Three things in this table bear on your questions.

*The FlashFill lineage.* Its benchmarks are strings, each task is solved alone, and the language
and its ranking are designed by hand. What that line learned across tasks is a ranking: a
probabilistic model of the grammar (Euphony) or a neural guide (DeepCoder, RobustFill). That is
the first row of section 3.1. The second row, a library, comes from the DreamCoder line. No
benchmark of the FlashFill line has the kernel's types.

*An independent check of the premise.* AbstractBeam found that learning a library helped on
hand-written tasks and not on random synthetic ones. That is section 2 of this note, found by
others on another language.

*The refutation half.* For lifting a conflict into a rule that is reused on later instances, the
nearest published work is Taupe, Weinzierl and Friedrich (2020), in answer-set programming. The
survey found nothing that induces the human techniques of Sudoku from traces of propagation, so
Experiment 3B of `docs/reflection.md` has no published rival.

## 8. What these runs do not settle

- *Size.* Each generated set is one draw, except the hidden-library battery, which has two. The
  counts are of single tasks, 60 to 340 to a set.
- *The learner is not a mechanism.* The script of section 2.3 is fixed code outside the kernel,
  and its work is not counted in cells. Its result says that a set responds to a learner. It
  does not say how the kernel should learn.
- *Few held-out rows on the published sets:* 3 and 5. An impostor can pass as sound there.
- *One ordering.* The List Function 250 was run on ordering 1 of 5, and accumulation in the
  order of the file only. Another order of the tasks may lose less.
- *The scope arm is an oracle.* It bounds what a predictor of relevance could gain and does not
  show that one exists.
- *The Omniglot probe is a fixed code,* with the strokes given. A learned code would do better;
  by how much was not tried.
- *The literature was read once.* The figures marked [survey] were not checked against a second
  source.
- *Seconds were not compared.* Every figure is in cells.

## 9. Found on the way

**More rows remove the impostors of X4, for 1.7 times the cells** [measured: `x4-rows32`,
`x4-rows72`, `x4-noise1`, `x4-rows32-noise1`]. Rows were moved from the held-out rows into the
given ones.

| Rows given | Sound | Impostors | Not determined | Unsolved | Cells, millions |
|:-----------|------:|----------:|---------------:|---------:|----------------:|
| 8 (experiment X4) | 297 | 2 | 22 | 18 | 1,815 |
| 32 | 311 | 0 | 4 | 24 | 3,112 |
| 72 | 305 | 0 | 1 | 33 | 4,952 |
| 8, one cell wrong | 0 | 11 | 64 | 264 | 13,878 |
| 32, one cell wrong | 0 | 1 | 14 | 324 | 16,411 |

With 32 rows the tasks not determined fall from 22 to 4 and both impostors go, while 6 more
tasks run out of budget. This bears on the README's parked item "The benchmark",
whose first point is the rule that sets a task's rows.

**A wider scope costs even when it holds the answer's parts.** The 51 in scope lose 8 tasks on
the List Function 250 (92 to 84) and gain 4 on DreamCoder's list tasks for 20% more cells.
Accumulation loses 36 and 28. On the hidden-library battery the 51 cost 30 and 21 tasks once the
true macros are known. Whatever is carried from past tasks has to be carried with a reason to
try it, and that is the first row of section 3.1 again.

**Tasks with a Boolean output are mostly not determined.** All 6 tasks of "has k" and 4 of the 5
of "is a multiple of k" end that way with 10 rows [measured: `eclist-none`]. Ten values of true
and false decide little.

**The law route does not help with a sum of two unknown parts:** 2 of 80 with it and 6 without
(section 4.2).

**A search over one integer is exhausted at 4.4 million cells** (section 5.3). On such tasks the
budget is not the limit; the language is.

## 10. What I would do, and what is yours to decide

### 10.1 The sets, in the order I would use them [proposal]

1. *The control: X4, as it is, with its scope arms.* A mechanism that carries terms must not
   lose here (297 sound, 1,815 million cells). A mechanism that narrows the scope has a ceiling
   here (329 sound, 17.4 million). No new tasks are needed.
2. *For development: the hidden-library battery and the ladder of factorization,* beside the
   panel for symmetry that exists. Each tests one row of section 3.1 and has a floor and a
   ceiling: 63 and 100 (61 and 117), and 6 and 78 of 80.
3. *The gate: the List Function 250 in the paper's form, with DreamCoder's list tasks beside
   it.* The claim to make would have three arms on the same tasks: each task alone (0.396 on the
   first 100; 92 of 250; 150 of 217), accumulation (56; 122), and the mechanism. It passes when
   it beats both, in sound tasks or in cells, and loses nothing on the control. The paper's
   table then says where the result stands against people and six models.
4. *Later, each behind one gap in the kernel.* OEIS, after a self-call or a loop. LOGO, then
   Bongard-LOGO with jitter, then Omniglot, after a tolerance of residuals. 1D-ARC and
   ConceptARC as tests of transfer to held-out families. Sudoku graded by technique, when the
   record keeps why a problem closed.

Not at all, for now: the Hutter prize at its own scale, and the leaderboards of ARC-AGI-1 and 2.

### 10.2 Decisions

These cost complexity or time, so by your rule each comes with its evidence.

1. **Is the List Function 250 the gate of X7?** For: it has the kernel's types and needs no
   scaffolding; pieces save 27% of the operators of its answers; its answers come by three
   routes; the kernel stands at 0.396 where people stand at 0.445 and the paper's model at
   0.514, so a gain would be read against published figures; and accumulation loses 36 tasks on
   it, so it tells a mechanism from a pile. Against: it is third-party data that asks not to be
   republished, so a gate would fetch it (`fetch.sh`, with sums in `data.sha256`); 180 of its
   250 functions are flagged recursive in the paper's files [survey] and the kernel has no
   self-call, so part of it is out of reach whatever reflection does; and its form with 8
   examples leaves 3 rows to score on. I recommend it, with the first 100 functions in the
   paper's protocol as the headline figure, since those are what the models were run on, and
   DreamCoder's list tasks as the second set.

2. **Do the two generated sets go under `v2/gates/`, and is the README's lifted set still to be
   built?** The generators are about 270 lines of Python, would sit beside `make-tasks.py`, and
   need no kernel code. I would move them when the first reflective arm is ready to be measured,
   and not before. I would not build the lifted set first: section 5.4 shows that the published sets
   already spread their answers over the routes. It would still be worth building if you want a
   set for the choice of route with truths in the kernel's own library and whole families held
   out.

3. **How many rows does a task of a new set have?** With 32 rows X4 has no impostors and 4 tasks
   not determined, for 1.7 times the cells; with 8 it has 2 and 22 (section 9). I would give new
   generated sets 32 rows. The published sets have 11 and 15 and cannot be changed.

4. **What is a learner charged?** The gate of X7 is "a measured reduction in work on problems
   not used to collect the counts" [document: README]. Today's learner was charged nothing. I
   would report the cells of the learning pass beside the cells it saves, and count a mechanism
   as passing only if the sum over the learning half and the held-out half is below the floor
   of both. I did not measure what that does to today's figures.

5. **Which gap is opened first: a self-call, or a tolerance of residuals?** Neither is
   reflection, and each gates a set of section 10.1. A self-call gates OEIS, the recursive part
   of the List Function 250, and the families that DreamCoder's set shows failing (the k-th
   largest, sort). A tolerance of residuals gates the path to Omniglot and any score in bits. I
   would take the self-call first, since it bears on the gate itself. I have no measurement of
   how many of the 132 functions never found would be found with it.

## 11. Files

Everything is under `docs/datasets/`. Its `README.md` is the bare record of the tables.

| File | What it is |
|:----------------------|:--------------------------------------------------------|
| `bench.lisp` | The one harness. It loads `v2/gates/common.lisp` and `ladder.lisp`, and runs the search on a task file under a chosen scope. Its head lists the options: scope, a second library file, rows moved from held-out to given, a wrong cell, the law route, accumulation, shards. |
| `run.sh` | Runs `bench.lisp` in shards and merges them. |
| `rebuild.sh` | Rebuilds every run of this note, about 30 minutes on 32 cores. `bash rebuild.sh x4`, `depth`, `latent`, `factor`, `lists`, `oeis`, `omniglot` or `structure` rebuilds one part. |
| `fetch.sh`, `data.sha256` | Download the public data, about 210 MB, into `data/`, and check it against the sums of the files measured. `data/` is not under git: the List Function 250 carries a canary string and asks not to be republished. The OEIS file is remade daily, so its sum will come to differ. |
| `make_deep.py`, `make_latent.py`, `make_factor.py`, `gen_common.py` | The generators of sections 2.1, 4.1 and 4.2. They read `v2/gates/seqlib.py`. |
| `learn_fragments.py` | The learner of section 2.3. |
| `lf250_to_sexp.py`, `lf250_trials.py`, `lf250_score.py`, `eclist_to_sexp.py`, `oeis_to_sexp.py` | Conversions of the published sets to task files, and the scoring of section 5.1. |
| `corpus_structure.py`, `route_heads.py`, `omniglot_probe.py`, `summ.py` | Sections 2.2, 5.4 and 6.2, and the counts of any run. |
| `out/` | One line for each task of each run: verdict, cells, the held-out score, and the program. |

[measured] The bench reproduces experiment X4 exactly: 297 sound, 2 impostors, 22 not
determined, 18 unsolved, 1,814,944,227 cells. After the runs were made I ran `rebuild.sh` from
the start in a fresh directory. All 55 search runs gave the same verdict and the same cells for
every task as the runs this note was written from, and `out/` holds the rebuilt files. The
Omniglot outputs and the table of truths of section 2.2 came out byte for byte; one line of the
table of the kernel's answers moved with the order of a file, as that section says.
`fetch.sh` was run into an empty directory and gave the files that were measured.

What was not done: nothing was run with seconds compared; the README of `v2/` is untouched; and
none of the sets is wired into `v2/gates/` or the Makefile.

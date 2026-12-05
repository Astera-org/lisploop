# Reflection in `v2/`: what is built, what was meant, and what a record can give back

*3 December 2026. Nothing under `v2/` is changed by this work. The experiments ran on a copy of
the kernel at commit `c506ad5`, with a patch that is kept in `docs/reflection_audit/`. Another
session was building a law route in `v2/` at the same time. I did not touch its changes. On
4 December I read its uncommitted `synth.lisp` for the two points of section 6 that it bears
on.*

You asked for a thorough reading of `v2/`, an account of how what is built can be reconciled
with what you meant by "reflective", a change of perspective where one helps, and experiments.
This note gives a summary, then the reading, then the perspective, then the experiments, and
last the decisions that are yours.

Each claim is marked with where it comes from:

- **[measured]** I ran it today. The script and its output are in `docs/reflection_audit/`.
- **[code]** I read it in the source.
- **[document]** A plan, a prompt or a note says it, and I did not check it again.
- **[proposal]** It is my suggestion. It is not built, or it is built only in the scratch copy.

A *cell* is the kernel's unit of work, as in the README. Cells are deterministic, so every count
below can be reproduced exactly with `docs/reflection_audit/rebuild.sh`.

Three words are used in a fixed sense throughout.

- A **kind** of problem is how the problem was posed: the operator of the construct that posed
  it, and the hole it fills. "The element of a `tabulate`" is a kind, and so is "the root".
  It is one step of a path in the search graph.
- A **reading** is a sub-term of an accepted answer, with the task's own parameters replaced by
  numbered places. `(at x0 v0)` in one task and `(at x1 v0)` in another are one reading,
  `(at $0 v0)`: "the element of a sequence at the position in hand".
- A **side problem** is a second copy of a problem that has other leaves. The projection route
  of the kernel already poses one.

## 1. Summary

**Your reading of what is built is correct.** The record of a search exists and is sound, three
readers turn it into tables of counts, and no search reads any of them [code]. What was measured
from such counts is one number for each route. That is a map from a path to a scalar, as you
say. The plan itself has the wider form, as two of its four uses of the record: replay, and
generalising from what a winning derivation read. Neither was built (section 2.2).

**The wider form is close to what is built, and one piece of it now has a measurement.** The
record already holds three columns of terms: how each problem was posed, what it had to make
true, and what answered it. The readers group these and keep only how many fell in each group.
If the terms themselves are kept, the same grouping gives the sub-terms that the answers of one
kind of problem share. I gave those back to new searches as leaves of a side problem. On the 61
library tasks, each solved alone from the primitives, with everything learned from the *other*
tasks only [measured]:

| What a search is given from the other tasks | Sound, of 61 | Wrong | Cells, all 61 tasks |
|:--------------------------------------------|-------------:|------:|--------------------:|
| Nothing (the kernel as it is)                | 48 | 0 | 978 million |
| A number for each route                      | 48 | 0 | 992 million |
| Readings, by kind of problem                 | 53 | 0 | 549 million |

The five tasks gained are `map_adj_min`, `map_adj_max`, `zip_min`, `zip_max` and `zip_add`. The
first four are the functions that the size-order rule has kept from being found. They are found
here with that rule still in force. On the tasks that both arms solve, the family tasks take 45
to 215 times fewer cells. The small tasks take 1.5 to 3.7 times as many cells. That is at
most 31,000 cells more for any one of them, except `abs_all`, which takes 409,000 more.

**A number and a term do different jobs, and X4 can only see the first.** On the X4 battery the
same readings cost 12% more cells, lose five sound answers and add three wrong ones. A number
for each route gains five sound answers there and saves 17% of the cells. With both together
the readings change no verdict and cost 6%. So the number says *when* a route is worth a step,
and the reading changes *what the route sees* when it takes one. Readings learned from the
battery's own other half do no better: the same number of sound answers, 28% more cells
[measured]. That is what one would expect of a battery built from random compositions of whole
functions, whose answers share nothing below the level of a function.

**The change of perspective I would offer** is that reflection is not a module of readers. It is
the store's own group-by, pointed at the columns of terms in the record, with its results
entered as terms in tables the search already reads: leaves, routes, the library. A weight is
what remains of this when only the size of each group is kept. Section 3 sets this out, with
graph isomorphism and your Sudoku and SAT examples in the same terms.

**Graph isomorphism was not contradicted by an experiment.** On terms that are stored once, two
sub-terms that are spelled alike are one object, so finding what two answers share needs no
search. What plain anti-unification misses is the half of the shared structure that lies at
the bottom of two terms and not at the top, and that half is what the readings are (section
3.2). Section 3.5 says where a real search over correspondences would be needed.

**Four things were found on the way** (section 6): a defect in the kernel as committed, which
stops a search with a Lisp error, and which the other session found independently and has
mended in the working tree; two rules that count size in a way that a learned leaf breaks; and
the two ways in which a reading let a wrong answer through on X4.

**What is asked of you** is in section 7: whether a term may be carried from past tasks, on
which tasks reflection is to be judged, what a learned leaf should cost, and what the record
should hold next.

## 2. What is built, and where it was narrowed

### 2.1 What is there

- `record.lisp` writes each problem as it is posed and each step as it ends, and gives them
  back as two spaces of the store. A problem's row holds its parent, the construct that posed
  it, its requirement, its answer, and counts of rows, cells and classes. A step's row holds
  its problem, its route, and the cells predicted and spent [code].
- `reflect.lisp` has three readers. `route-calibration` and `construct-table` are group-bys
  that return tables of counts and sums. `names-used` counts operators in the root answers.
  The file says of itself: "No search reads any of them yet" [code].
- The scheduler corrects its own predictions inside one search. Nothing is carried to the next
  task [code].
- A weight for each route, taken from counts, was measured in a gate script and is not in the
  kernel [document: `v2/notes/scheduler-predictions-2026-12-03.md`].

### 2.2 Where the narrowing happened

The plan's section 7.4 gives four uses of the record, "in decreasing order of the evidence for
each", and a fifth form after them [document]:

1. the memo and replay: "before any search, run every stored solution of the right type";
2. counts of use, of operators and of moves;
3. attribution by ablation;
4. generalisation from an explanation: "what did the winning derivation actually read" is a
   walk over a shared term graph, and "whatever it did not read can be made a variable". The
   plan adds that plans 1 to 3 specified this and never built it;
5. and a table from a problem's labels to the move that succeeded, "a verb table for moves".

Uses 1 and 4 give back terms. Uses 2 and 5 give back numbers and tables of them. What was
built is the record and use 2. The audit of X4 then defined reflection as tables made between
tasks and read during a task, with calibration and policy tables as its examples [document:
`docs/plan_v2c_x4_audit.md`, section 6]. The README took that form: the three arms it proposes
under "What a search may read from past tasks" are nothing carried, a priority among routes by
the kind of problem, and the same by the labels of the problem. All three are numbers.

So the narrowing was not an error of the code, and the wider form is not outside the plan. The
plan has it as uses 1 and 4, and the work since has followed uses 2 and 5. The readings of
this note are a first and plain form of use 4, and replay comes out of them as a special case.

### 2.3 What the kernel already has that returns more than a number

Five mechanisms take something found and give it back as a term that later searches use
[code]:

| Mechanism | What is given back | Fed by the record? |
|:----------|:-------------------|:-------------------|
| The library (`define-from-task`) | a whole answer, as a function with a name | no: by the task loop |
| Solvers (`reorient.lisp`) | the inverse of an operator, with a guard | no: from each operator's own table |
| Words and verb tables (`vocab.lisp`) | a column that sorts values, and what each operator does to it | no: built from the library |
| Laws (`laws.lisp`) | two terms that denote one column | no: read only by gate X1 |
| The projection route | a problem restricted to the columns that determine its target | no: from the bank of the same task |

Each was built for a gate of its own. None is filled from the record, and the record is the
only place where what happened in a search is kept. That is the gap in one sentence: the
kernel has the places where a term can be entered, and it has the terms, and nothing connects
them.

### 2.4 What is missing for the wider form

1. *Nothing is written back.* No table made from a record is read by a search [code].
2. *The record keeps only what was accepted.* Candidates, near misses, collisions and the
   reason a problem was closed are dropped when the task ends. A problem that failed has an
   outcome number and no account of why [code].
3. *No operator of the grammar reads a term or follows a map,* so the kernel's own search
   cannot be pointed at the record. The README parks this until an experiment needs it [code].
4. *Anti-unification and abstraction are not in `v2/`,* nor is the unnesting of a column of
   terms that they need [document: README, "What is not built"].
5. *The record has no labels and no task data,* so two problems can be compared by how they
   were posed and not by what their rows look like [code].

The experiments below needed a first form of items 1 and 4, and nothing of the other three.

## 3. A change of perspective

### 3.1 The edges of the search graph carry terms

A search is a graph of problems. Along each edge downward goes a construct, which is a term
with a hole. Along each edge upward comes an answer, which is a term. You wrote that "mixing
between levels (looking inside the values communicated along a graph) is instrumental". In
`v2/` this has an exact meaning: the values communicated along the search graph are pieces of
execution graphs. A reader that counts edges stays at the level of the search graph. A reader
that looks inside what an edge carried is working on both levels at once.

The record already stores those terms, in the columns `construct`, `requirement` and `answer`.
`construct-table` groups the problems by the first of them and then throws the terms away,
keeping the number posed and the number solved. Everything in this note comes from not
throwing them away.

### 3.2 Two terms share structure at the top and at the bottom

Take the element problems of `zip_sub` and `zip_min`. Their answers are

    (- (at x0 v0) (at x1 v0))
    (if (< (at x1 v0) (at x0 v0)) (at x1 v0) (at x0 v0))

Anti-unification keeps what two terms share from the top down and puts a hole where they
differ. These two differ at the top, so it returns a bare hole and reports that they share
nothing. (v1's `anti-unify` can make an operator itself a hole when two operators have one
type, which would cover `-` against `*` [document: plan section 5.4]. It does not cover a
subtraction against a conditional.) What they share is at the bottom: both read the two
sequences at the position in hand, and nothing else. The difference is in the middle.

So the shared structure of two terms has two parts. The top part is a *construct*: a term with
holes below it, which is what anti-unification finds, and what every route of the kernel is.
The bottom part is a set of *readings*: the sub-terms through which the differing middle
reaches the inputs. A hole that has readings below it is a function of them. In the kernel's
terms that is a problem whose leaves are the readings, which is exactly what the projection
route poses for the columns that determine a target [code: `projected-problem`].

This is why the general form does not need new machinery in the search. A pattern taken from
the record is a construct and some readings. The kernel has a form for each: a route, and the
leaves of a side problem.

### 3.3 Where each thing that can be given back would enter

| What is taken from the record | Where it enters | Status |
|:------------------------------|:----------------|:-------|
| A count for each route | the scheduler's choice among routes | measured on X4 before today, and again here |
| A reading, for a kind of problem | a leaf of a side problem of that kind | **measured here** (section 4.2) |
| A whole sub-answer | the same: a leaf that equals the target solves the problem at once. This is replay | falls out of the above: 25 of 84 sub-answers |
| A whole root answer | the same at the root. This is what the library does with a name | falls out when one task's evidence is enough: four tasks gained and one lost, at a cost |
| A construct with holes | a route | seen as patterns only (section 4.4); the hand-written routes come out again |
| A reason for a failure | a guard that closes a problem before work is spent | not measured: the record does not hold reasons |

The first row is the level you called a map from a path to a scalar. Each row below it is a map
from a path to a term.

### 3.4 Why a term can change the exponent and a number cannot

This is a mechanism, and both halves of it are measured.

The cost of enumeration grows by a roughly constant factor for each node of the answer. A
weight on a route reorders steps that would be taken anyway. The most it can save is the share
of the cells that go to routes other than the one that answers. On X4 that share is three
fifths [document: README], so no choice among routes can gain more than 2.5 times there, and
the counts gained 1.2 times here and 1.3 times in the earlier measurement.

A reading shortens the answer. The element of `zip_min` is 14 nodes over `x0`, `x1` and `v0`,
and 6 nodes over the two readings `(at x0 v0)` and `(at x1 v0)`. Without the readings the task
is not solved in 100 million cells. With them it is solved in 1.2 million. This is the same
lever as a library function, applied inside a problem and chosen by the kind of problem.

In the terms of a SAT solver: a weight on routes is the branching heuristic, which decides the
order in which the space is visited. A reading is nearer to a definition added to the formula,
as in extended resolution: it makes a short derivation exist where there was only a long one.
The learned clause proper corresponds to the last row of the table above, the guard learned
from a failure, and that row is not built. A learned clause removes part of the space, and
nothing measured today does that.

### 3.5 Graph isomorphism

I looked for the experiment that contradicted it and did not find one. What the documents
record is this [document: `docs/plan_v2c.md`, sections 5.9 and 8.6]: colour refinement was
measured on synthetic graphs; comparing whole problems by the properties they share found
problems of the same form at three times chance and did not find the operators a problem
needs; and graph machinery was declined several times for the sake of a small kernel, not on a
measurement. That is "not yet needed", which is a different result from "does not work".

In today's experiment it was not needed either, for two reasons that are worth stating because
they say when it will be [measured, by what the scripts had to do]:

- *Terms are stored once.* Whether two sub-terms are the same graph is a comparison of two
  pointers. Sharing between answers is found by a group-by on sub-terms, with no search.
- *The only correspondence to be found was between parameters.* A task has one or two, so the
  two placements are simply both tried.

A search over correspondences becomes necessary when either reason fails. I can name three such
places. The first is spelling: `(if (< a b) a b)` and `(if (< b a) b a)` are one function, and
the pattern tables of section 4.4 split them. The kernel's laws would make one spelling of the
two, which is the cheap remedy, and the README already holds this as an open question. The
second is a task with many parts that play like roles, where trying every placement is no
longer cheap. The third is a problem with a large symmetry group of its own, which is your
Sudoku example.

### 3.6 Sudoku and clause learning, in the same terms

Your two examples have three levels between them, and you named what is conserved at two: a
learned clause holds for one problem statement, and the procedure that produces clauses holds
across nearly all problems. The Sudoku techniques sit between: an X-wing holds across puzzles.
Here is how I would line the three up with `v2/` [proposal throughout].

| In a solver | In `v2/` | Present? |
|:------------|:---------|:---------|
| Unit propagation | the cheap forced consequences: the evaluator, the dependency test, the look-ahead on types | yes |
| A decision, and backing out of it | a step of a route, and a route coming to its end | yes |
| A conflict, with the chain of implications that led to it | a problem that was closed, with what closed it | **no**: the record has an outcome number only |
| The cut of that chain at a unique implication point | a reading: the few sub-terms through which an answer reaches its inputs | for answers, in the scratch copy; for failures, no |
| A learned clause | a fact kept for the rest of the task. A class in a bank is one, for the claim "this column is already kept". A guard learned from a closed problem would be another | the first yes, the second no |
| A technique: X-wing, swordfish | a reading with places for the task's own names, kept by kind of problem and used on other tasks | **measured today, for answers** |
| The procedure: CDCL | "unnest the terms, replace names by places, group, give back the groups that recur" | today a script of mine, of 86 complexity points |

Two things follow.

First, a reading and a unique implication point are the same operation on two different
graphs. Each takes the graph of a derivation and finds a small cut through which everything
flows. Today's experiment does it for derivations that succeeded. Your example needs it for
derivations that failed, and for that the record must keep why a problem was closed. That is
the most important thing the record lacks for your end goal.

Second, what Sudoku needs and the library tasks did not is the correspondence. An X-wing found
in rows 2 and 5 for the digit 7 has to be recognised in columns 1 and 8 for the digit 3. That
is anti-unification up to the symmetries of the puzzle, and it is where graph isomorphism, or
a canonical form under a known group, does real work. So the work on symmetry that is being put
back into the kernel is a precondition of this and not a rival to it.

I did not run a Sudoku experiment. Encoding the puzzle by hand would have put the answer into
the encoding, and it would have tested a solver of mine and not the kernel's own search.

## 4. The experiments

### 4.0 Setup

The kernel is the committed one (`c506ad5`), copied to a scratch directory. With everything
switched off, the patched copy does what the unpatched one does [measured]: on the 61 library
tasks it spends 978,272,351 cells, the same as the copy before any patch, and on X4 it gives
297 sound answers in 1,814,944,227 cells, which the README gives as 297 and 1,815 million.

What was added, in complexity points as `measure_complexity.sh` counts them:

- *In the scratch kernel, 40 points* (2,065 to 2,105): one more route, called the context
  route here, modelled on the projection route; a slot that says a side problem has the leaf
  route only; and two changes to how size is counted, which section 6 explains.
- *Outside the kernel, 86 points:* a script that reads a record and returns the readings.

For comparison, `vocab.lisp` is 212 points and `laws.lisp` is 108.

The tasks are the 61 of `gates/results/tasks/library-tasks.sexp`, each solved alone from the
primitives with 100 million cells, and scored on its 200 held-out rows. I chose them because
the README's first open decision asks for a set "in which the right route differs from task to
task", and this one exists already. Judged by the outermost operator of each of its 48
programs, 13 come from the leaf route, 12 from a scan, 11 from a selection, 10 from `tabulate`
and 2 from a fold [measured]. Its tasks also come in families, which a set of random
compositions does not have.

### 4.1 Experiment 1: what the record of 61 searches repeats

*Question.* Is there anything in the record beyond counts that recurs from task to task?

*Method.* One record for each task. For each solved problem, every sub-term of its answer that
stands on its own in the problem's context is taken, the task's parameters are replaced by
places, and the results are grouped by the kind of problem. No search is run for the grouping.

*Result* [measured: `out/census.out`, `out/tally.out`]. The plain search solves 48 of the 61
soundly, with 978,272,351 cells. The record has 277 problems. Where the cells go, by kind:

| Kind of problem | Posed | Solved | Cells spent under them |
|:----------------|------:|-------:|-----------------------:|
| root | 61 | 48 | 978 million |
| element of a `tabulate` | 29 | 11 | 474 million |
| start and step of a fold | 72 | 2 | 228 million |
| step of a scan | 16 | 12 | 119 million |
| predicate of a selection | 13 | 11 | 47 million |
| length of a `tabulate` | 41 | 29 | 39 million |

(The cells under a problem include those under its sub-problems, so the lines overlap.)

There are 28 readings that two or more tasks share. The ones that matter most:

| Kind of problem | Reading | Tasks that share it |
|:----------------|:--------|--------------------:|
| length of a `tabulate` | `(length $0)` | 29 |
| | `(try (mod (- 0 1) (length $0)) 0)`, one less than the length and never below 0 | 5 |
| | `(if (< (length $0) (length $1)) (length $0) (length $1))`, the smaller length | 4 |
| element of a `tabulate` | `(at $0 v0)` | 6 |
| | `(+ v0 1)` | 6 |
| | `(at $0 (+ v0 1))` | 3 |
| predicate of a selection | `(at $0 v0)` | 4 |
| | `(+ 1 1)`, the number 2 | 5 |
| start of a scan | `(try (at $0 0) 0)` | 2 |

Then the count that predicts whether giving these back can help. Take each of the 84 holes
that a solved problem below the root filled, and count the nodes of what filled it twice: as
the kernel counts them, and with each reading shared by two or more *other* tasks counted as
one node. The total falls from 384 nodes to 231. For 25 of the 84 the whole answer is a
reading that other tasks share, so the problem is answered by looking it up.

*What it shows.* The record repeats itself in a form that is not a number, and the repeats are
few and sharp. The length of every `map_adj` task is one term of 8 nodes that the kernel
searches for again each time. The same holds for the smaller of two lengths in every `zip`
task, at 10 nodes and about 250,000 cells a time.

*What it does not show.* That giving the readings back helps a search. That is experiment 2.

### 4.2 Experiment 2: giving the readings back

*Question.* Does a search gain more from terms carried from other tasks than from a number
carried from other tasks?

*Method.* For each task, the readings are learned from the records of the other 60 only. When
a problem's routes are made and readings exist for its kind, one more route is added. Its
first step fills the places of each reading with the task's parameters in every way the types
allow, evaluates each on the problem's rows, drops any that has no value on some row or
repeats another's column, and asks the store's dependency test whether these columns together
determine the target. If they do not, the route ends, at the cost of one pass over the rows.
If they do, it poses a side problem on the same rows whose only leaves are the readings, each
counting one node, with the leaf route alone. An answer found there is offered to the problem
it serves, as the projection route's is. The scheduler chooses among all routes by predicted
cost, as before.

The arm with numbers is the one measured before on X4: each route's predicted cost is
multiplied by the leaf route's count over that route's own count, with the counts taken from
the answers of the other 60 tasks.

*Result* [measured: `out/wb-*.out`; compared by `scripts/compare.py`].

| Arm | Sound | Wrong | Cells, all 61 | Cells on the 48 tasks that the plain arm solves |
|:----|------:|------:|--------------:|------------------------------------------------:|
| Plain | 48 | 0 | 978,272,351 | 66,769,516 |
| A number for each route | 48 | 0 | 992,001,629 | 80,498,623 |
| Readings, by kind | 53 | 0 | 548,741,468 | 42,893,291 |

The tasks that change by more than half, in the readings arm:

| Task | Plain | Readings | Factor |
|:-----|------:|---------:|-------:|
| `map_adj_min` | unsolved at 100 million | 218,252 | at least 458 |
| `map_adj_max` | unsolved at 100 million | 232,061 | at least 431 |
| `zip_min` | unsolved at 100 million | 1,181,945 | at least 85 |
| `zip_max` | unsolved at 100 million | 580,807 | at least 172 |
| `zip_add` | not determined, 15,892,912 | sound, 18,312 | 868 |
| `map_adj_mul` | 5,877,404 | 27,282 | 215 |
| `zip_sub` | 3,745,674 | 32,350 | 116 |
| `map_adj_sub` | 5,778,970 | 52,459 | 110 |
| `map_adj_add` | 1,706,253 | 27,560 | 62 |
| `zip_mul` | 2,282,058 | 51,084 | 45 |
| `filter_odd` | 4,038,693 | 418,349 | 9.7 |
| `filter_even` | 2,243,414 | 284,564 | 7.9 |
| `init` | 64,451 | 16,884 | 3.8 |
| `abs_all` | 581,692 | 990,737 | 0.59 |
| `filter_pos` | 28,631 | 59,684 | 0.48 |
| five of the `_all` tasks, and `drop2` | 3,300 to 4,500 each | 5,000 to 7,300 each | about 0.63 |
| `len`, `last` | 230 and 508 | 840 and 1,687 | about 0.3 |

Over the 48 tasks that both arms solve, the readings arm takes 1.56 times fewer cells in total.
The geometric mean of the factor over those tasks is 1.48.

*Why the four conditionals are found.* The size-order rule accepts a conditional found ahead
of its size only once every smaller term has been ruled out. The element of `zip_min` is 14
nodes, and ruling out 13 does not finish. Over the two readings it is `(if (< a b) a b)`, which
is 6 nodes, and ruling out 5 nodes over two leaves is quick. So the rule is kept and is cheap
to satisfy. This bears on the parked question about that rule: it may be less a question of
the rule than of the units in which size is counted. Counting this way has a cost, which
showed once on X4 and is given in section 6.

*Why the numbers do nothing here.* The four routes that give most of the answers have nearly
equal counts, so their weights are all 1. The weights that differ from 1 fall on routes that
answer rarely, and holding those back saves little and delays `sum`, `shift1` and `cons`,
which need them.

*Controls* [measured: `out/wb-readings-*.out`, `out/wb-round2.out`].

| Arm | Sound | Wrong | Cells, all 61 | What it tests |
|:----|------:|------:|--------------:|:--------------|
| Readings, by kind | 53 | 0 | 548,741,468 | the arm above |
| The kind ignored: every reading offered to every problem | 53 | 0 | 579,031,271 | whether the path matters |
| The side problem also keeps the problem's own leaves | 52 | 0 | 618,462,645 | whether restricting the leaves matters |
| A reading needs only one other task | 56 | 0 | 651,438,687 | how much evidence a reading needs |
| A reading needs three other tasks | 53 | 0 | 561,780,189 | the same |
| A second round, learned from the first round's record | 53 | 0 | 548,153,336 | whether it compounds |
| The whole family left out, with the kernel's rule for rivals | 46 | 0 | 793,850,795 | whether it carries across families |
| The whole family left out, a rival being no larger than the program | 50 | 0 | 793,850,795 | the same, with the rule of section 6 |

What each control says:

- *The path matters for cost, not for reach.* With the kind ignored the same 53 tasks are
  solved. On those 53 the cells rise from 45 to 75 million, and on the hard tasks by 8 to 13
  times (`zip_min` from 1.2 to 15.6 million). So "which readings for which kind of problem" is
  worth a factor of ten where it matters.
- *Restriction matters.* Keeping the problem's own leaves beside the readings loses `zip_mul`
  and makes `cons`, `evens_idx` and `concat` 3 to 21 times dearer. A reading helps as a
  replacement for the raw inputs, not as an addition to them.
- *One task's evidence is the library.* When a single other task is enough, whole programs of
  other tasks become leaves at the root. Four more tasks are then found, all sound.
  `count_pos` and `count_even` take 15,000 cells each, as the length of another task's filter.
  `min_el` and `max_el` take 1.4 and 1.6 million, as the last element of another task's running
  minimum or maximum. That is the library's mechanism, arrived at as a special case. It also
  makes the tasks that both arms solve 3.3 times dearer and loses `zip_max`. So how much
  evidence a reading needs, and what it then costs, is a real decision (section 7).
- *A second round adds little here:* `filter_even` and `filter_odd` gain a further 4.6 and 8.3
  times, and nothing new is solved. The eight tasks still unsolved need other things: sorting
  needs a self-call, and `min_el`, `max_el` and two counts need a library function in scope.
- *Across families it carries in part.* With every `zip` task left out, `zip_min` and
  `zip_max` are still found, at 4.5 and 2.0 million cells, because `(at $0 v0)` is also learned
  from the `map_adj` tasks and from `concat`. With every `map_adj` task left out,
  `map_adj_min` and `map_adj_max` are not found: `(at $0 (+ v0 1))` occurs in no other family.
  A reading carries exactly as far as the tasks that share it. With the kernel's own rule for
  rivals this arm loses two tasks that the plain arm solves, for the reason given in section 6.

*What it does not show.* The set is 61 tasks and the families have three to six members, so
these are counts of single tasks and not rates. The readings come from the kernel's own
answers only. The kind is one step of the path. Nothing here was tuned, and nothing was varied
beyond the controls above.

### 4.3 Experiment 3: the same on the X4 battery

*Question.* What does this cost where there is nothing to learn?

*Method.* The 339 held-out tasks, in the default search (arm 2), with the 51 library functions
in scope and 50 million cells for each task. Readings are learned either from the record of
the 61 library tasks (28 readings) or from a record of the 340 tasks of the battery's other
half (137 readings). The arm with numbers takes its counts from that other half.

*Result* [measured: `out/x4-*.out`].

| Arm | Sound | Wrong | Unsolved | Cells |
|:----|------:|------:|---------:|------:|
| Plain | 297 | 2 | 18 | 1,814,944,227 |
| Readings from the library tasks | 292 | 5 | 20 | 2,030,330,847 |
| Readings from the battery's other half | 297 | 5 | 15 | 2,319,635,696 |
| A number for each route | 302 | 2 | 15 | 1,497,985,459 |
| A number for each route, and readings from the library tasks | 302 | 2 | 15 | 1,584,974,230 |

*What it shows.*

1. *On X4 the readings cost and do not pay.* 12% to 28% more cells, and three more wrong
   answers.
2. *The wrong answers have two causes.* I read the three that the library's readings add.
   Two are a race. Task 286 is `(take_n (count_pos ys) (neg_all xs))`. With readings the
   search returns `(tabulate (count_pos ys) (lambda (v0) (neg (at xs v0))))`, which agrees on
   every given row and differs when the count exceeds the length. The right program is
   smaller. It lost because the other was found first, and a term that is held is accepted
   once the search has spent as much again as it took to find. Task 1066 is the same. The
   third, task 50, is a conditional over three readings at the root. It is 6 nodes in the
   units of its side problem and 24 nodes written out. I take it that the size-order rule,
   counting in those units, let it through; I read the program and did not trace the run. The
   plain search leaves that task unsolved. Section 6 returns to both.
3. *The number and the term are complementary.* With the weights on, the readings change no
   verdict, and their cost falls to 6%. The weights hold the `tabulate` route back until the
   leaf route has had its turn, which is right on a set where the leaf route gives 317 of 322
   answers.
4. *X4 cannot reward a term carried from past tasks,* because its tasks are random
   compositions of whole functions. The README says of the counts that what was learned there
   is "nearly always the leaf route". The same holds one level up: what can be learned there
   is a number.

### 4.4 Experiment 4: anti-unification over the answers

*Question.* If the accepted programs are stacked as an instance space and anti-unified, do
constructs come out, and what do their holes read?

*Method.* Every pair of the 48 programs is anti-unified. Each pattern is matched against all
48 and scored by how many nodes the corpus would shrink by if the pattern were defined once.
For each hole, the sub-terms that all its fillings contain are listed. No search is run.

*Result* [measured: `out/patterns.out`, and `out/patterns2.out` for the 53 programs of the
second round].

| Pattern | Uses | What every filling of the hole reads |
|:--------|-----:|:-------------------------------------|
| `(gather $0 (where (length $0) (lambda (v0) (< ?0 ?1))))` | 11 | nothing shared |
| `(scan ?0 (lambda (v0 v1) ?1) $0)` | 10 | nothing shared |
| `(scan 0 (lambda (v0 v1) ?0) $0)` | 8 | nothing shared |
| `(tabulate (try (mod (- 0 1) (length $0)) 0) (lambda (v0) ?0))` | 3, and 6 in the second round | `(at $0 v0)`, `(at $0 (+ v0 1))` |
| `(tabulate (if (< (length $0) (length $1)) (length $0) (length $1)) (lambda (v0) ?0))` | 2, and 5 in the second round | `(at $0 v0)`, `(at $1 v0)` |
| `(tabulate (length $0) (lambda (v0) (at $0 ?0)))` | 2 | `(length $0)`, `(+ v0 1)` |

*What it shows.*

1. *The hand-written routes come out again.* The second line is the scan route's construct and
   the first is the selection route's, narrowed to a comparison. `make-routes` is described in
   the code as "a short fixed list keyed on the type of the hole". On this evidence that list
   could be a table made from answers.
2. *Three constructs come out that the kernel has no route for,* each with a hole that is a
   function of readings: a function applied to neighbours (line 4), two sequences combined
   element by element (line 5), and a sequence read through computed positions (line 6). These
   are the higher-order functions of the plan's experiment X6, found as patterns of the
   kernel's own answers.
3. *On this set a construct adds nothing that readings by kind do not already give.* Every
   pattern's top is a construct that some existing route already poses, and the readings below
   it were given back in experiment 2. A learned construct would start to matter where no
   route supplies the top. I did not build that.
4. *Spelling splits patterns.* In the second round "the smaller of two" appears as
   `(if (< ?0 ?1) ?0 ?1)` in six tasks, and the two `zip` conditionals are anti-unified into a
   pattern with the two sequences swapped inside the comparison. A single spelling, made by
   the laws, would join them.

## 5. What these experiments do not settle

- *Size.* 61 tasks, and five tasks gained. The direction is clear and the rate is not known.
- *The kind is one step.* A longer path as the key would tell the element of a `zip` from the
  element of a `map_adj`, and the control on ignoring the kind suggests that this is worth
  having. It was not tried.
- *Only successes are read.* Half of your end goal, the learned refutation, cannot be tried
  until the record keeps why a problem closed.
- *The procedure is mine.* The script that makes readings is fixed code. Whether the kernel
  could find such a procedure by its own search was not tried, and needs operators that read
  terms.
- *Seconds were not compared.* Every figure is in cells.

## 6. Found on the way

**A defect in the kernel as committed** [measured: `scripts/projected-seq.lisp`, on
`c506ad5`]. A task whose output is a sequence that one cheap column determines stops with the
Lisp error "Unbound variable x0". The example is the task "the positions of the input", whose
output is determined by `(length x0)`. The projection route poses a problem whose leaves are
terms and passes the values of the variables beside it. The `tabulate` route, working under
that problem, poses a length problem and hands on the leaves without those values, so the
check of an offered term has no `x0` [code: `tabulate-route` and `row-environments` in
`synth.lisp`]. None of the 61 library tasks or the 339 battery tasks reaches this path, which
is why no gate has seen it.

The other session's panel found the same defect independently, and its working tree mends it:
the variables in scope that are not leaves now travel with every problem posed under a
projection, in a slot named `bound` [code: the uncommitted `v2/synth.lisp`, read on
4 December]. On that tree the same task is solved in 311 cells, as
`(tabulate (length x0) (lambda (v0) v0))` [measured]. So nothing is asked of you here, beyond
knowing that the committed kernel has it.

**Two rules count size in a way that a leaf of more than one node breaks** [measured].

- *The size-order rule.* A leaf of a side problem enters the bank at one node, and a term held
  there is then measured at its full size. With the projection route the difference is one
  node and has not shown. With readings it is what first kept the four conditionals held: the
  side problem found each early, the two `map_adj` ones about 110,000 cells into the search,
  and then could not rule out "every smaller term" up to 13 or 17 nodes. In the scratch copy a
  held term is measured in the units of the problem that holds it. The other session met the
  same need from another side: in its working tree a held term may carry a size of its own for
  this rule, which the law route sets [code: `fit-size` in the uncommitted `v2/synth.lisp`].
  The context route would use that slot and need no change of its own to the rule.
- *The rival check.* `find-rival` is documented as finding "a program of the program's size".
  Two terms of one size in a side problem can be of very different size once written out. With
  the `zip` family left out, the check named
  `(< (length x1) (try (mod (- 0 1) (length x0)) 0))` as a rival of `(< (length x1) (length
  x0))`, and two correct programs were returned as not determined. In the scratch copy a
  variant larger than the program is not its rival.

With both changes and no readings, the 61 library tasks give the same verdicts and the same
cells as before. On the battery the first change alone was run without readings, and it too
changes nothing; the battery runs kept the kernel's own rule for rivals.

The first change has a cost, and it showed once. Counting a reading as one node is what lets
the four conditionals through, and it is also what let the wrong conditional of task 50
through on X4 (section 4.3). The size-order rule protects against a conditional that fits by
special cases, and a conditional over large readings is such a thing wearing a small size. On
the library tasks no wrong answer came of it, with two tasks' evidence or with one.

**A quicker route shortens the confirmation of a larger term** [measured on X4]. Two of the
three extra wrong answers of experiment 3 are larger programs that a quicker route found
before the leaf route reached the right one. The README's parked item "Two limits of the rival
check" is close to this. Whether weights do the same is not shown by today's runs: the weights
here left the wrong answers at two. The earlier note records three in every row that has a
weight [document: `v2/notes/scheduler-predictions-2026-12-03.md`], and I did not look at which
tasks those were.

## 7. Reconciling the two, and what is yours to decide

### 7.1 How I would reconcile them [proposal]

What is built is the first row of the table in section 3.3, and it is needed: experiment 3
shows that without it the rows below it cost. What you meant is the rest of the table. The two
are one mechanism at different settings. The store groups rows of the record by a key. Keep
the size of each group and you have a weight. Keep what the rows of a group share and you have
a reading or a construct.

In the order I would take them:

1. *The defect of section 6 needs nothing more:* the working tree mends it.
2. *Make the projection route and the context route one route.* Both pose a side problem over
   columns that determine the target. One takes its proposals from the same task's bank, on
   the evidence that every group of rows has two members. The other takes them from the
   record, on the evidence that two tasks share them. One route with two sources of proposals
   is smaller than two routes, and it gives the readings a place in the kernel without a new
   kind of thing. This is the 40 points of the patch, and the 86 points of the script would
   become a fourth reader in `reflect.lisp`.
3. *Put the weight by kind of problem beside it,* which the README already proposes as its
   second arm. Experiment 3 says the two belong together.
4. *Write the reason a problem closed into the record.* This opens the half of your goal that
   is about refutations, and it is the first thing a Sudoku experiment would need.
5. *Then the operators that read a term,* so that the kernel's own search can be pointed at
   the record. Today's script names the three that would be wanted first: take the sub-terms
   of a term cell, replace a name by a place, and evaluate a term cell on a space. The
   requirement that such a search would be given can be written as a Boolean term over the
   rows of the record: "the answer of each solved problem has at most k nodes over what is
   proposed for its kind". The last table of experiment 1 is that requirement, evaluated.

Steps 2 and 3 need no new idea. Step 4 needs a decision about what a reason is. Step 5 is
research.

Step 2 would be written against the working tree and not against the patch. The patch is on
the committed kernel, and the working tree has since changed the two things the context route
leans on: a problem under a projection now carries its variables in the slot `bound`, and a
held term can carry its own size. Both make the route smaller than it is in the patch.

### 7.2 Decisions

These cost complexity or time, so by your rule each comes with its evidence.

1. **May a search read terms from past tasks, and not only numbers?** The README's three arms
   are all numbers. On the library tasks a term gained five tasks and 44% of the cells, and a
   number gained nothing; on X4 the reverse [measured]. I would add the term as a fourth arm
   and build steps 2 and 3 together.

2. **On which tasks is reflection to be judged?** X4 cannot show the term level at all
   [measured]. The 61 library tasks, each alone, show it and exist today, but they are few.
   The README's first candidate, lifted tasks over the library, would give a larger set of the
   same character, and I would build it with one change: generate it in families, with whole
   families held out, since experiment 2 shows that carrying within a family and carrying
   across families are different results.

3. **What does a learned leaf cost, and how much evidence does it need?** At one node and two
   tasks' evidence there were no wrong answers on the library tasks, and one on X4. At one
   task's evidence four more tasks were found, one was lost, and the rest cost three times as
   much. A price by use, which the kernel has as a switch, is the natural middle: a reading
   shared by 29 tasks would cost less than one shared by 2, and a conditional over rare
   readings would no longer look small. I did not measure it.

4. **Are the two size rules of section 6 to be adopted?** Without readings they change
   nothing on the tasks I ran. The projection route has the same flaw at a size where it has
   not shown. The first rule is tied to decision 3, since it is the price of a leaf that
   decides what "smaller" means in a side problem.

5. **What is done about a larger term winning the race?** This is near your parked question
   on the rival check, with new evidence: two wrong answers on X4 came of it. I have no
   measured remedy. The one I would try first is to confirm a term found by a sub-route
   against the leaf route's progress in nodes, as the size-order rule does, and not against
   cells spent.

6. **What does the record keep next?** For refutations: why a problem was closed. For the
   wider key of section 5: the kinds along the path, not only the last. Each is a column.

## 8. Files

- `docs/reflection_audit/rebuild.sh` rebuilds every experiment in a scratch directory from the
  committed kernel, and runs them. It takes about fifteen minutes and one SBCL process at a time.
- `docs/reflection_audit/verify.sh` compares what was rebuilt with the saved outputs, line by
  line, with the seconds removed. [measured] I ran both on 4 December, after the note was
  written. All 25 runs ended without an error, and every saved file matched its rebuilt file in
  every task's verdict, cells and program. Nine saved files lacked one heading line that
  `writeback.lisp` now prints; I replaced those nine with their rebuilt files, so the 28 files
  in `out/` are now the same as a rebuild, line for line. The last step of the rebuild prints
  "Unbound variable x0"; that is the defect of section 6, shown on the committed kernel.
- `docs/reflection_audit/kernel.patch` is the change to the scratch kernel: the context route,
  the slot for a side problem with the leaf route only, and the two size rules. It applies to
  commit `c506ad5` and not to the working tree.
- `docs/reflection_audit/tasks.sha256` holds the sums of the two task files the experiments
  read. Those files are made by `make tasks` and are not tracked, so `rebuild.sh` copies them
  from the working tree and warns if they have changed.
- `docs/reflection_audit/scripts/` holds the scripts. `learn.lisp` makes the readings.
  `census.lisp` and `tally.lisp` are experiment 1, `writeback.lisp` experiment 2, `x4.lisp`
  and `x4w.lisp` experiment 3, `patterns.lisp` experiment 4.
- `docs/reflection_audit/out/` holds what each printed, and the three records
  (`census.sexp`, `census2.sexp`, `x4-census.sexp`).

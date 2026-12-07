# Audit of `symmetry.md`, and a draft of the law route

*3 December 2026. Nothing under `v2/` is changed by this work. The draft is one new file and
four small edits, kept as a patch in `docs/symmetry_audit/`.*

*Later the same day: you ruled on section 8, and the law route is now in `v2/` behind a
switch that is off by default. This note is left as it was written, so "the kernel" below
means commit `c506ad5`, and `rebuild.sh` builds its scratch kernels from that commit. What
was built, and the panel of tasks made to test it, are in
`v2/notes/laws-and-symmetry-2026-12-03.md`.*

*4 December: two things were added beside this note's files and are described in that note,
not here. `docs/symmetry_audit/panel/` holds the scripts that measured the panel.
`docs/symmetry_audit/own-level.patch` is the "exact answer" to question 2 of section 8,
built in a scratch copy and measured; it is not in the kernel.*

*Later on 4 December: you asked for the "middle answer" of that question, which is to compare
the term's own level for as long again as the term took to find. It is in `v2/synth.lisp`
under the setting `*compare-own-level*`, and is described in the same note under "The bounded
comparison of a term's own level". You then ruled that it is made whenever the law route is
on, which is the setting's default. The patch of the exact answer no longer applies.*

You asked for three things: a check of the results in `symmetry.md`, a trial of its suggested
changes on the kernel, and a draft of how the ideas could enter the kernel cleanly. This note
gives them in that order, after a short summary.

Each claim below is marked with where it comes from:

- **[measured]** I ran it today. The script and its output are in `docs/symmetry_audit/`.
- **[code]** I read it in the source.
- **[document]** A plan, a prompt or a note says it, and I did not check it again.
- **[proposal]** It is my suggestion. It is not built, or it is built and not measured.

A *cell* is the kernel's unit of work, as in the README. Cells are deterministic, so every
count below can be reproduced exactly.

## 1. Summary

**The slip is real.** The prompts ask for conserved quantities to be found by treating the
output as one more input, and to be turned into generators by exchanging inputs and outputs.
`plan_v2c.md` kept the two words and narrowed both: "conservation" became laws between
operators (gate X1) and "reorientation" became the inverse of one operator read off its table
(gate X2). Nothing in `v2/` looks for a relation that holds on a *task's* rows with the output
in it. Section 2 gives the passages.

**The note's figures reproduce exactly, and several of its conclusions do not follow from
them.** All five of its scripts give the same cell counts when run again [measured]. The
checks in section 3 show where the figures come from:

- The four extra sound tasks on X4 (297 to 301) are tasks on which the kernel had found a
  program and also a rival of the same size. The note's search does not look for the rival.
- The conservation solver has no acceptance rule. Run on the 339 held-out tasks of X4, it
  returns 16 wrong programs where the kernel returns 2.
- The four withheld library functions are not evidence for a symmetry mechanism. The kernel
  already finds all four conditionals, and withholds them under the size-order rule, which is
  a decision you have parked.
- The rows "probed by symmetry" help no more than four ordinary extra rows do.

**One idea in the note is new to `v2/`, general, and sound once it is put under the kernel's
rules: let the wanted value be a leaf.** I built it as one route, the *law route*, and
measured it. It is about 100 lines of code beside comments and docstrings, and it reuses
the store, the solvers of `reorient.lisp` and `OFFER` as they are.

**On the battery of X4 the law route does not pay.** It solves one task more, loses two to
the budget, and costs 13% more cells. The route takes the right sides of its laws from the
kernel's own bank. On the unsolved tasks that bank gets through terms of 4 nodes in the
budget, and the laws that would solve them have right sides of 5 (section 6.4). The route
also moves four tasks out of "not determined", three to sound and one to impostor, through a
gap in acceptance that section 6.3 describes.
**On tasks of the kind it is for, it does pay**: of twelve sequence tasks taken from the
note, the kernel solves 5 without it and 12 with it, and it finds a conserved constant that
the kernel cannot find at all.

**I ask for three rulings**, in section 8. The first is whether the route goes in. The second
is an acceptance question that the route makes visible and that already applies to
conditionals, the decode row and the inverse row.

## 2. What slipped between v1 and v2

| Source | What it says | Where it went in `v2/` |
|:-------------------|:----------------------------------|:---------------------------------|
| `prompt4.md`, lines 135 to 145 | "Equivalence under an action are symmetries." Algebras enable "exact conversion from inferred conserved quantities to generative expressions, via the exchange of input and outputs." Solve rules "propagate information from output to input." | No experiment. |
| `plan_v2_prompt.md`, first paragraph | The representation must support "reorientation (conservation and symmetries to generative expressions, or vice-versa when learning laws and propagators)". | Appendix A of the plan has no row that answers it. |
| `v1/laws.lisp` | `orient-conserved-quantity` and `solve-equality-symbolically` turn a conserved expression into a model of the target. In v1 only tests call them. | Listed in plan section 2.2 as v1's reorientation. Not carried over. |
| `plan_v2c.md` section 5.4 | Conservation is "two terms in one class". Reorientation is "test whether one column is a function of some others; if so, search for a term". | Built for operators only: `laws.lisp`, `reorient.lisp`. |
| `plan_v2c.md` section 7.2 | The row `(f k ?z)`, "where `f` is a library function with a known inverse". | Built as `TRY-INVERSES`: seven integer solvers, one step. No library function has a solver. |
| `plan_v2c.md` section 10, risk 2 | "Compose known inverses through a term." | Not built. Gate X2 solves `a*x + b = c` from one table of the whole term, which is a different thing. |

All rows are [document] and [code]. The plan did not drop the ideas by argument. Its
experiments X1 and X2 tested the two mechanisms on operators, both passed, and no later
experiment asked for them on a task's data. The README's list of what is not built names
this gap since the note was written.

## 3. The note's results, checked

### 3.1 Experiment 1: inverses of library functions, and search from both ends

*What it claims.* Ten library functions have inverses that can be found from their tables.
Searching backward from the output through those inverses raises X4 from 297 to 301 sound
tasks, halves the cells on tasks of two functions, and solves five tasks of five functions
that the kernel does not.

*What the checks found* [measured: `check1`].

| Arm, 339 held-out tasks | Sound | Impostor | Not determined | Unsolved | Cells |
|:---------------------------------|----:|----:|----:|----:|--------------:|
| The kernel's default search | 297 | 2 | 22 | 18 | 1,814,944,227 |
| The note's search, one step back | 301 | 2 | 18 | 18 | 1,731,073,118 |
| The default with `*finish-the-level*` off | 307 | 7 | 7 | 18 | 1,714,091,665 |

The note's own output says that it solves no task that the default leaves unsolved. Its four
extra sound tasks all come out of "not determined". On two of them the default search had
found the very same program, and on a third an equivalent one. On all four it had found a
second program of the same size that fits the rows and is wrong on 4 to 13 of 100 held-out
rows. For example, on `task-0798`
both searches return `(neg (min_el xs))`. The default also finds `(abs (min_el xs))`, sees
that the two differ on rows it makes up, and reports the task as not determined. The note's
search compares a hit only with the other hits of its own backward step, so it never sees the
second program. The third row of the table is the kernel's own switch for the same omission:
it gains ten sound tasks and five impostors. So the figure 301 measures a weaker rule for
rivals, and the saving in cells comes from the same place.

Seven of the ten inverses are single functions that are already in the library (`inc_all`
and `dec_all`, `reverse`, `neg`). Three are new terms: for `shift1`, `running_sum` and `dbl`.

The five tasks of five functions were written with invertible functions on the outside.
They are a fair demonstration, and the law route of section 5 solves all five under the
kernel's rules. They are not a sample of anything.

### 3.2 Experiment 2: conservation laws turned into generators

*What it claims.* Put the output `y` in one bank with the inputs. A collision between a term
that reads `y` and one that does not is a law of the task. Unwinding it gives a program 5 to
7,862 times faster than the kernel.

*What the checks found.* The mechanism is right, and it is the part of the note worth
keeping. Three things about the measurement are wrong.

First, the solver returns the first unwound term that fits the rows. It applies no evidence
rule, no size-order rule and no comparison of rivals. On tasks that were not written for it
[measured: `check2`]:

| Conservation solver, 339 held-out tasks | Sound | Impostor | Nothing | Cells |
|:--------------------------------------|----:|----:|----:|------------:|
| Both sides up to 3 nodes | 69 | 3 | 267 | 58,771,689 |
| Both sides up to 4 nodes | 195 | 16 | 128 | 595,849,214 |
| The kernel, for comparison | 297 | 2 | 40 | 1,814,944,227 |

The kernel's 40 are 22 tasks that it reports as not determined and 18 unsolved.

Second, the unwinding has the case `(+ u u)` written into it by hand, with a comment that
says gate X2 learned it [code]. It also requires the unknown to occur once.

Third, its comparison for `reverse` sets the kernel's whole search (219,908 cells) against
the solving of an index problem that the script poses by hand (320 cells). The kernel's index
route poses that same problem for itself.

One measurement speaks for the idea [measured: `check5`]. The kernel leaves 18 held-out tasks
unsolved at 50 million cells. Given the same 50 million, the note's solver with sides up to 5
nodes returns a sound program for 6 of them and a wrong one for 1. So laws do reach programs
that the forward search does not. Whether they still do so inside the kernel, under its
rules and sharing its budget, is what section 6 measures.

### 3.3 Experiment 3A: conditionals folded by a symmetry

*What it claims.* The four library functions that the kernel does not find (`map_adj_min`,
`map_adj_max`, `zip_min`, `zip_max`) are found in 3,000 to 6,000 cells, 8,000 to 17,000
times less work, by building the second branch of a conditional from the first under a swap.

*What the checks found* [measured: `check3`].

| The kernel on the four, 50M cells each | Result | Cells |
|:------------------------------------------|:------------|:------------------------|
| Default, no library in scope | unsolved | 50M each |
| Size-order rule off | 4 sound | 9.3M to 25.3M |
| Sizes count shared parts once (`:dag`) | 4 sound | 6.0M to 10.3M |
| `min` and `max` in scope | 4 sound | 0.6M to 9.7M |
| All 51 found functions in scope | unsolved | 50M each |

The kernel finds the right conditional for all four. It withholds them because a conditional
found ahead of its size must wait until every smaller term is ruled out, and that is your
parked decision, not a missing mechanism. The note's solver is fast for four reasons, none of
which is symmetry [code]: it is given two leaves made by hand, `(at x0 i)` and `(at x1 i)` or
`(at x0 (+ i 1))`; it is given a grammar of seven operators; the length of `map_adj` is a
term written into the script; and it applies no size-order rule.

Two of the four are not symmetric at all in the note's sense. `map_adj_min` compares an
element with its neighbour, and no swap of inputs carries one to the other. What the four
have in common is plainer: each is `(if (< a b) a b)` for two small terms `a` and `b`, which
is `min`. With `min` and `max` in scope the kernel solves them without a conditional. With
all 51 functions in scope it does not, which is the cost of a wide library and has nothing to
do with symmetry.

Run on all 61 library tasks, the note's solver returns 9 sound programs and no impostor.
Four of the nine are functions that need no conditional, such as
`(if (< a b) (+ a b) (+ b a))` for `map_adj_add`.

### 3.4 Experiment 3B: symmetries of the data

The seven tasks (progression, recurrence, palindrome, tiling and so on) are each solved by a
template written for it: a step, a reflection, a period, a shift [code]. No template is
found by the script. The step template is what the kernel's scan route already is. I did not
measure further here, because there is nothing general to measure.

### 3.5 Experiment 4: tables of how operators commute with actions

*What it claims.* Filtering candidates by such tables saves 6.3% of cells, and four rows
"probed by symmetry" settle three tasks that eight rows leave open (31 to 34 sound of 40).

*What the checks found* [measured: `check4`]. The 6.3% stands. The four extra rows are
answered by the task's true program, which the script reads from the task file, and the
comparison that would show symmetry at work is missing.

| Rows given, 40 tasks | Sound | Cells |
|:-------------------------------------------|----:|------------:|
| Eight | 31 | 57,526,433 |
| Eight, and four reversed or negated (the note's) | 34 | 74,415,401 |
| Eight, and four drawn at random | 35 | 72,995,225 |
| Eight, and four of the held-out rows | 36 | 74,804,650 |

Four ordinary rows do as well or better. The gain is from having twelve rows.

## 4. Omissions of generality

These are places where the note's methods are narrower than they look.

1. **Inverses are found for functions of one argument only.** The kernel's `REORIENT` takes
   any argument of any operator, and the same call finds solvers for `add`, `sub`, `mul` and
   `cons` [measured].
2. **The unwinding is a second solver table.** It converts the kernel's solvers to a format
   of its own and adds a case by hand. A solver's term can be used as a pattern directly
   (section 5.3), and then a solver for `(+ u u)` needs no special case.
3. **The backward search goes through inverses only, and the conservation solver through
   every operator.** They are one search with two different restrictions. The useful
   restriction lies between them: every operator that has a solver.
4. **Both run at the root of a task only, outside the scheduler.** A route of the kernel
   applies to every problem that has a wanted column, so also to the element under a
   `tabulate` or the step under a `scan`.
5. **The two symmetries of experiment 3A are written in**, as are the actions of experiment
   4 (`reverse`, negation, increment, `shift1`). Nothing finds an action.
6. **The symmetric tasks were chosen by reading the true program.** A kernel that is shown
   rows cannot make that choice.

## 5. The law route

### 5.1 The idea

A *law* of a problem is an equation `L = R` that holds on every row, where `L` reads the
wanted value and `R` does not. Every route of the kernel today looks for the law whose left
side is the wanted value alone, `wanted = T`. The law route looks for the others.

This is the prompt's sentence made literal. The output is treated as one more input, a
conserved relation is observed, and the relation is turned into a generator by solving it for
the output.

### 5.2 A worked example

The task has two integer inputs and the rows satisfy `x0 * y + x1 = 12`:

| `x0` | `x1` | `y` |
|-----:|-----:|----:|
| 2 | 4 | 4 |
| 3 | 15 | -1 |
| -1 | 9 | -3 |

The kernel cannot solve it [measured: unsolved at 20 million cells]. The answer is
`(/ (- 12 x1) x0)`, and 12 is neither a leaf nor something the decode row can supply, since
that row only adds a constant to a class or multiplies a class by one.

The law route builds terms around the wanted value from the operators it can undo. At three
nodes it has `(* x0 wanted)`, with the column 8, -3, 3. At five nodes it has
`(+ x1 (* x0 wanted))`, with the column 12, 12, 12. A column that is the same on every row
is a law with a constant on its right:

    (+ x1 (* x0 wanted)) = 12

It is then solved from the outside inward. The solver for `(+ k u) = c` says `u = (- c k)`,
so `(* x0 wanted) = (- 12 x1)`. The solver for `(* k u) = c` says `u = (/ c k)`, so
`wanted = (/ (- 12 x1) x0)`. That term is offered to the problem, checked on every row, and
accepted under the usual rules: sound, at 12,172 cells [measured].

### 5.3 How it is built

The right sides of laws exist already: they are the classes of the problem's own bank. So the
route keeps one more bank, on the same space, for the left sides [code: `law.lisp`].

- **Its leaves** are the problem's leaves and the wanted column. The wanted column gets the
  name that requirements already use, `wanted`.
- **Its operators** are those for which `*law-solvers*` holds a solver, and it evaluates only
  candidates that read the wanted value through an argument that a solver can undo. So every
  term in it is the wanted value with operators around it that can each be undone, such as
  `(dec wanted)`, `(reverse (dec_all wanted))` or `(+ x1 (* x0 wanted))`. A left side that
  no solver could undo would give a law and no program, so it is not built.
- **A law is two classes with one column, one in each bank.** Nothing is compared to find
  it. Each new class of either bank is looked up in the table of the other, which is one
  probe. The probe is charged one cell.
- **`SOLVE-FOR`** turns a law into a term, in 20 lines. Each solver is used as a pattern:
  its term is matched against the left side with `MATCH-PATTERN` from `laws.lisp`, its
  unknown stands for the part that reads the wanted value, and its answer says what that
  part must equal. This is the plan's "compose known inverses through a term".
- **The term is offered through `OFFER`.** It is checked against the requirement on every
  row. No solver's guard is evaluated, because that check is the guard. It is held under the
  size-order rule like a conditional, and it is described by the places of its two classes
  for the evidence rule.

The solvers of library functions come from `REORIENT` as it stands, called on each argument
of each function with a table of sample values [measured: 24 solvers for the 51 functions,
163 million cells, once]. The route uses a solver only if its table determined the unknown on
nine rows in ten, which leaves 18 of the 24 and 6 of the 7 integer ones. Some examples:

    (shift1 u) = c        gives  u = (reverse (shift1 (reverse c)))
    (running_sum u) = c   gives  u = (map_adj_sub (cons 0 c))
    (cons k u) = c        gives  u = (tail c)
    (sub k u) = c         gives  u = (- k c)

The inverse row, `TRY-INVERSES`, is the same idea one step deep: a left side `(f wanted k)`
with `k` a class of the bank. With the law route on and the inverse row off, X4 gives the
same verdicts [measured]. I have not measured that on X3, so I do not propose removing it yet.

### 5.4 What it costs in code

| | Before | After |
|:------------------------------------------|-------:|-------:|
| `measure_complexity.sh`, mean sum | 2065 | 2138 |
| `measure_complexity.sh`, max | 72 | 74 |
| Contract tests passing | 84 | 84 |

[measured] `law.lisp` is 203 lines: about 100 of code for the route and `SOLVE-FOR`, 35 for
the function that finds library solvers, and the rest comments and docstrings. The patch to
`synth.lisp` adds a switch `*use-laws*`, which is off by default, one slot to the `fit`
structure, one keyword to `OFFER`, and two lines to `MAKE-ROUTES`. With the switch off the
kernel does exactly the cells it did before [measured: 1,814,944,227 on X4 either way].

### 5.5 The first form, and why it was restricted

I first built the note's design as it stands: one bank over the leaves and the wanted column,
with every operator. Under the kernel's rules it solved the same tasks, and on X4 it cost 38%
more cells (2,499 million against 1,815 million) [measured: `out/plain/`]. That bank
evaluates again every term of the problem's own bank, and it builds left sides that no
solver can undo [code]. The form described above does neither, and costs 13%. The code of
the first form is not kept; its outputs are.

## 6. Measurements of the law route

A term that the route finds is found ahead of its size, so the size-order rule holds it
until every smaller term is ruled out. There are three ways to size it, and each is an arm:

- **By term**: by its own nodes, as the inverse row's terms are sized today.
- **By law**: by the nodes of the law, less one for the wanted value, so that the law
  `wanted = T` has the size of `T`. The law `(running_sum (shift1 wanted)) = (dbl_all x0)`
  has 4 nodes on this scale, and the term it gives has 8.
- **Not strict**: not held under the size-order rule.

### 6.1 The note's own tasks [measured: `try1`]

These are the six scalar tasks of the note's experiment 2A, and twelve sequence tasks from
its experiments 1C and 2B: five of its "asymmetric inverse" tasks, its five tasks of five
functions, and its two controls.

| | Route off | By term | By law | Not strict |
|:-----------------------------------------|------:|------:|------:|------:|
| Six scalar tasks, sound | 4 | 5 | 5 | 5 |
| Twelve sequence tasks, sound | 5 | 11 | 12 | 12 |
| Impostors | 0 | 0 | 0 | 0 |

The sixth scalar task, `y*y + x0 = x1`, has no answer in its grammar, and every arm leaves it
unsolved. The five tasks of five functions are unsolved at 50 million cells without the
route. With it, sized by term, they are sound at 4.9, 5.7, 6.2, 11.5 and 29.8 million. The
note reports 0.3 to 0.4 million for the same tasks, which is the cost of finding a term and
returning it at once.

The one task that only the last two arms solve is
`(reverse (shift1 (reverse (map_adj_sub (cons 0 (dbl_all x0))))))`, a term of 8 nodes whose
law has 4. Sized by law it is sound at 0.95 million cells. Sized by term it is found and
never accepted, because terms of up to 7 nodes cannot be ruled out in the budget.

On the nine tasks that the kernel solves anyway, the route changes the cells by between
-80% and +65%.

### 6.2 The 339 held-out tasks of X4 [measured: `x4-*`]

All 51 found functions are in scope, at 50 million cells a task, as in the README.

| Arm | Sound | Impostor | Not determined | Unsolved | Cells |
|:----------------------------------|----:|----:|----:|----:|--------------:|
| Route off | 297 | 2 | 22 | 18 | 1,814,944,227 |
| On, sized by term | 298 | 3 | 18 | 20 | 2,073,333,352 |
| On, sized by law | 299 | 3 | 18 | 19 | 2,045,054,110 |
| On, not strict | 299 | 3 | 18 | 19 | 2,056,912,369 |
| On, by law, inverse row off | 299 | 3 | 18 | 19 | 2,104,620,630 |

Seven tasks change between the first row and the third:

- **One is solved that was not**: `task-0074`, at 22 million cells.
- **Two are lost to the budget.** The default search found them at 48 and 50 million cells,
  and the route's share of the work pushed them past the limit.
- **Four leave "not determined"**: three become sound and one becomes an impostor. This is
  the matter of section 6.3.

On the 295 tasks that are sound in both arms the route costs 30% more cells: 2% fewer on
tasks of two functions, 31% more on three, 39% more on four. A law gave a term that met the
rows on 112 of the 339 tasks. On 107 of those the verdict is the one the kernel reaches
without the route, and on 92 the program is the same as well.

### 6.3 What the four tasks show about acceptance

Take `task-0798` again. The law `(neg wanted) = (min_el xs)` gives `(neg (min_el xs))` as
soon as the kernel's bank holds `(min_el xs)`. The term has 3 nodes. Every term of 1 and 2
nodes is soon ruled out, and it is accepted. The default search finds the same term by
comparing the candidates of 3 nodes, goes on through the rest of that level as you ruled on
2 December, and meets `(abs (min_el xs))`. The law route's term is accepted before the level
of 3 nodes is ever compared, so the rival is never met.

This is not special to laws [code: `LIVE-ROUTES`, `SETTLE`]. A term found ahead of its size
is accepted once every *smaller* term is ruled out. Its rivals of its *own* size are looked
for only when the early comparison is what found it. That holds today for conditionals, for
the decode row and for the inverse row, and the README says as much of the early comparison.
The law route finds such terms on many more tasks, so it shows the gap: of the four tasks,
the rule let through three right answers and one wrong one.

The gap cannot be closed for nothing. Comparing a term's own level means storing the level
below it, and that is exactly the work that the forward search needs to find the term
itself. If own-size rivals must always be compared, the law route can still find a term
early, and it can never accept one earlier than the forward search would. Its gain on the
tasks of five functions would then be gone.

### 6.4 What the numbers say

The route is sound in the sense that matters here: with it the kernel's rules are the only
judge, and the count of impostors moves by one in 339 through a gap that was there before.

It does not pay on X4, and the reason is measured [`check5`, `depth`]. The note's solver
reached six of the kernel's 18 unsolved tasks. On five of them the law it used has a right
side of 5 nodes, and on the sixth, `task-0074`, a right side of 4. Two of the six, with
`wanted` written for the note's `y`:

| Task | The law | Right side |
|:------------|:-----------------------------------------------------|--------:|
| `task-0122` | `(neg_all wanted) = (filter_even (mul_k (min_el xs) xs))` | 5 nodes |
| `task-0074` | `(reverse (shift1 wanted)) = (zip_add ys (odds_idx xs))` | 4 nodes |

The law route reads its right sides from the bank at the root of the task. At 50 million
cells that bank is complete through 4 nodes and not through 5 on all six tasks, whether the
route is on or off. So the route solves `task-0074` and none of the other five. The note's
solver got to 5 nodes because it spent the whole budget on one bank. In the kernel the
root's bank is a small part of the search. On the four tasks of two inputs it evaluated
about 37,000 candidates, which is 0.3 million cells, and the same number with the route on
and off. Enumeration in all the banks of a search took between 29 and 47 million of the 50
million, so nearly all of it went to the banks of the other routes. So the limit on X4 is
not in the law route. It is the cost you already have open under the choice of route and
the scheduler's predictions.

The route does take work from that bank on the two tasks of one input. With the route off
the bank is partway into its terms of 5 nodes when the budget ends (48,000 and 63,000 of
them stored), and with the route on it has not begun them.

It pays where the answer has several undoable functions on the outside, or a constant that
is conserved. X4 has few such tasks by construction: its tasks are random compositions of 2
to 4 functions.

## 7. Symmetry: where each idea sits

**A step along the output is the scan route.** `SCAN-ROUTE` gives the step problem two
leaves, the element of the input and "the output one position back" [code]. That is the
wanted value as a leaf again, read at another position, and the law is a recurrence. Turning
it into a generator needs an order in which each position reads only earlier ones, which is
the causal half of your phrase. The kernel has this for a shift by one over an input of the
same length. A reflection (`y[n-1-i] = y[i]`), a period, or a recurrence over a count with
no input sequence would be the same route with another map of positions [proposal]. The
note's recurrence task `y[i+1] = 2*y[i] + 1` is unsolved by the kernel [measured, in the
note's rerun]. Its inputs are two integers, and the scan route needs an input sequence as
long as the output [code]. I have not built any of these: the only evidence is tasks written
for a template.

**A symmetry between rows cannot be seen in rows that are given.** The note counts that 250
of the 339 tasks commute with some action and that 2 have even one pair of rows related by
it [document]. An action on inputs can be used only where the kernel chooses the inputs,
which it does for operators and library functions. There it is a law of the X1 kind, such as
`(sum (reverse xs)) = (sum xs)`. For a task, it needs rows that the kernel asked for, and
`check4` shows such rows are worth no more than any others unless a route uses the pairing.

**A conditional folded by a swap is an acceptance question.** Section 3.3: the kernel finds
these terms, and the open matter is the size-order rule. There is a general form of the
note's method [proposal]: for a swap `s` of two leaves of one type, and a class `a`, propose
`(if (< a (s a)) a (s a))`, which is the smaller of a term and its image. It would be about
25 lines in `FIND-SPLIT`. The evidence for it is one task, `gap`, which the kernel solves
at 1.8 million cells and the note's method at 2,702. By your triage rule that is not enough,
and I have left it out.

**Filtering by commutation tables is not worth building.** It saves 6% [measured].

## 8. What I ask you to rule on

**1. Does the law route go in?** For: it is the prompt's conservation, it is small, it is off
by default and then costs nothing, and it solves 12 of 12 where the kernel solves 5. Against:
on X4 it gains nothing and costs 13% when on, and the kernel has no battery yet on which it
would be exercised. I recommend applying the patch with the switch off, and deciding the
default when X5 or X7 have tasks with a conserved constant or with undoable functions on the
outside.

**2. Must a term found ahead of its size have its own level compared for rivals?** This
applies to conditionals, the decode row and the inverse row as much as to laws. As the code
stands the answer is no. I measured that answer only: 3 right and 1 wrong on X4. The exact
answer, yes, removes the route's gain on deep tasks (section 6.3). A middle answer is to
compare the term's own level for as long again as the term took to find, which is the rule
the kernel already uses to confirm a held term. I have not built or measured it, and I would
do that next if you want the question settled by numbers.

**3. Is a term from a law sized by the law?** For: it is the description length of what was
found, it costs four lines, and it is the difference between 11 and 12 on the note's tasks.
On X4 it changes one task, for the better. Against: under it a term of 8 nodes can be
accepted when only terms of up to 3 nodes are ruled out, and I have no task on which that
goes wrong, which is not the same as knowing it does not. I recommend sizing by law, and I
would want it tried on any new battery before it is the default.

One smaller matter needs no ruling now. The solvers of library functions cost 163 million
cells to find, once. They belong with the library entry, found when a function is defined,
as the plan says ("library functions get theirs by reorientation"). The draft finds them at
the start of a run instead.

## 9. Files

Everything is under `docs/symmetry_audit/`.

| File | What it is |
|:----------------------|:--------------------------------------------------------|
| `law.lisp` | The law route, `SOLVE-FOR`, and the finder of library solvers. |
| `kernel.patch` | The edits to `v2/synth.lisp` and `v2/load.lisp`. Apply from the repository root with `git apply`, then copy `law.lisp` into `v2/`. |
| `rebuild.sh` | Rebuilds both scratch kernels and every script in a directory you name. Read its first lines for the commands. |
| `checks/` | `check1` to `check5`, and the definitions cut from the note's own scripts. |
| `trials/` | `try1` (the note's tasks), `x4body` (the X4 arms), `depth` (how deep the root's bank gets on six tasks), `compare.py`. |
| `out/` | The output of every run cited above. `out/note/` holds the reruns of the note's five scripts, and `out/plain/` the first form of the route. |

What was not done: the route was not run on the X3 ladder or the library ladder; seconds
were not compared in turns, so only cells are quoted; and the README is untouched.

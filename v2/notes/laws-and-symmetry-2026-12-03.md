# The law route, and a panel for symmetry and reorientation

*Implementation notes of 3 and 4 December 2026. This is a record: you ruled on 3 December,
the route and the panel were built that day, and the figures were measured on 4 December.
Later changes are not carried into it. The current state is in `../README.md`. The audit that
led to this work, with the passages of the prompts and the checks of `symmetry.md`, is
`../../docs/symmetry_audit.md`.*

Each claim is marked with where it comes from: **[measured]** I ran it on 4 December, and the
script is named; **[code]** I read it in the source; **[reading]** it is my reading of your
words, and you have not confirmed it.

A *cell* is the kernel's unit of work: one operator applied on one row. Cells are the same on
every run. A program is *sound* when it is right on all 100 held-out rows of its task, and an
*impostor* is a program returned as the answer that fits the rows it was given and fails a
held-out row. A task is *not determined* when the kernel reports that its rows do not decide
the answer, and *unsolved* when the budget ends with nothing to return.

The scripts that made the figures are in `../../docs/symmetry_audit/panel/`, and what they
printed is in `../gates/results/laws/`. Both are listed in the last section.

## Your rulings

The audit ended with three questions (its section 8). Your answers, on 3 December 2026:

> "1. Yes, apply the law route, behind a flag.  Let's also make a more complete test panel
> for testing symmetry and reorientation, ala the python benchmarking.
> 2. Probably better to keep the current behavior; compare for rivals.
> 3. Yes, size it by itself."

**The first** is built as you said it: the route is in the kernel, the switch `*use-laws*` is
off by default, and the panel is described below.

**The second** I read in the way that changes nothing [reading]. The question was whether a
term found ahead of its size must have its own level compared for rivals. As the code stands
it need not, and I took "keep the current behavior" to mean that. No code changed for this
ruling. Your words could also mean the opposite: that comparing for rivals is the kernel's
behaviour, and a term found ahead of its size should keep to it. So that you can choose with
the figures in hand, I built that comparison in a scratch copy and measured it on the panel
and on X4. It is kept as a patch and is not in the kernel. The figures are in the section
"What the panel says about rivals".

**The third** I read as a yes to the question as it was put [reading]. The question was "Is a
term from a law sized by the law?", so the default is that it is: `*law-size*` is `:law`.
"Size it by itself" could also mean by its own nodes. That is the other value of the same
setting, `:term`, and the panel measures both, so the choice is one word either way.

## What was built

A *law* of a problem is an equation `L = R` that holds on every row, where `L` reads the
wanted value and `R` does not. Every other route looks for the law whose left side is the
wanted value alone, `wanted = T`. The law route looks for the others.

A worked example. The rows of a task satisfy `x0 * y + x1 = 12`, and the answer is
`(/ (- 12 x1) x0)`. The route builds terms around the wanted value from operators that it can
undo. At five nodes it has `(+ x1 (* x0 wanted))`, whose column is 12 on every row. A column
with one value is a law with a constant on its right. The law is solved from the outside
inward. The solver for `(+ k u) = c` gives `u = (- c k)`, so `(* x0 wanted) = (- 12 x1)`. The
solver for `(* k u) = c` gives `u = (/ c k)`, so `wanted = (/ (- 12 x1) x0)`.

In the kernel [code]:

- `law.lisp` is new, 162 lines. It holds `law-route`, `solve-for`, and the two settings
  `*law-solvers*` and `*law-size*`.
- `synth.lisp` has the switch `*use-laws*`, two lines in `make-routes` that add the route to
  a problem with a wanted column, one slot more in a fit (`size`), and one keyword more in
  `offer`. Through these a term from a law is held under the size-order rule at the size of
  its law.
- `kernel.lisp` counts, among its tallies, the laws that the route saw, the laws it could
  solve for the wanted value, and the terms so found that met their rows.
- `gates/common.lisp` has `library-solvers` and `law-solvers`, which find the solvers that
  the route is given: the seven of the integer operators that gate X2 finds, one for
  `(+ u u)`, and 24 for the library's 51 functions. The kernel file does not find solvers. A
  gate script finds them once, before its tasks, and their cost is printed and counted in no
  task. The route uses a solver only when its table determined the unknown on nine rows in
  ten.
- `gates/x4.lisp` has one more arm, `laws`: the default search with the route on.
- `tests/law.lisp` holds four contracts: a law is solved from the outside inward; a conserved
  constant becomes a program, and with the switch off the same search does not find it and
  charges nothing to the route; a law is solved through a library function; and a term from a
  law is sized by the law.

The draft in the audit differed in two small ways. It counted laws through a hook on the
bank's evaluation, which is gone: the counts are in the kernel's tallies. And it had a third
way of sizing, in which a term from a law was not held under the size-order rule at all. The
audit measured that arm at the same verdicts as sizing by the law, on its own tasks and on
X4, with 0.6% more cells on X4. So it gave no reason to set the size-order rule aside, and it
is not in the kernel.

## The panel

`gates/make-symmetry-tasks.py` writes it, in the manner of `gates/make-tasks.py`. Python
computes every output, so the kernel is shown rows and nothing else. A task has 8 rows, and
a program is scored on 100 held-out rows. A task of the two families of conditionals may
have one or two rows more, for the reason given in the section "The rows of the two
conditional families". Each family is drawn from a fixed seed of its own,
so the file is the same on every run, and a family added later changes no other. A family
that is small enough is not sampled: every law or expression of its shape is in it.

There are 450 tasks in sixteen families. Three of the families are *controls*: each is drawn
like the family before it and lacks the property under test, so that a gain on a family can
be told from a gain on anything of that size. Tasks made from library functions are solved
with the 51 functions of `gates/library.sexp` in scope. The others are solved with no library
at all, so that nothing but the kernel's own operators can answer them.

| Family | Tasks | Scope | What a task is | Example |
|:-------------|----:|:-------|:--------------------------------|:------------------------|
| `peel` | 60 | library | One to three functions that can be undone, around a core of two or three functions. | `reverse(tail(inc_all(xs)))` |
| `blunt` | 60 | library | Control: the same, with outer functions that cannot be undone. | `map_adj_sub(inc_all(zip_add(xs, ys)))` |
| `implicit` | 48 | library | The output is under one or two functions that can be undone, and at least one of them has no inverse among the library's functions. | `running_sum(y) = filter_neg(ys)` |
| `conserved-sum` | 11 | none | A sum of two or three terms equals a constant that no row shows. The variable asked for stands alone in its term. | `a - b*c = 15`, for `a` |
| `conserved-factor` | 22 | none | The same laws, asked for a variable inside a product, so that a division is needed. | `a - b*c = 15`, for `b` |
| `balance-sum` | 37 | none | A sum equals a term, with no constant. | `a - b = c*d`, for `a` |
| `balance-factor` | 38 | none | The same laws, asked for a variable inside a product. | `a - b = c*d`, for `c` |
| `fold` | 22 | none | An expression of the smaller and the larger of two inputs, or of the absolute value of one. | `lo * lo`, where `lo` is the smaller of `x0` and `x1` |
| `branch` | 22 | none | Control: a conditional of two unrelated expressions of that size. | `x0 - x1` if `x0 < x1`, else `x1 * x1` |
| `fold-seq` | 16 | none | The same expressions element by element, over two sequences or over neighbours in one. | `y[i]` is the smaller of `xs[i]` and `xs[i+1]` |
| `step` | 20 | none | Each element from the one before it and the input. | `y[i] = e - (p + p)`, with `p = y[i-1]` and `e = xs[i]` |
| `recur` | 16 | none | The same with no input sequence: a start, a count, and a step. | `y[0] = s`, `y[i] = p + (p - 1)` |
| `reflect` | 18 | none | The input followed by its reverse under a map, and two like forms. | `xs`, then the negated reverse of `xs` |
| `period` | 12 | none | The input, then the input under a map; in some tasks a third copy follows, under the map applied twice. | `xs`, then each element of `xs` less one |
| `paired` | 24 | library | A function that commutes with reversing or negating its input: four rows, and the same four with the input reversed or negated. | `count_pos(abs_all(map_adj_add(xs)))` |
| `unpaired` | 24 | library | Control: the same function and first four rows, with four more rows drawn like them. | the same |

Three more things about how it is made [code: the head of the generator says the same]:

- **Whether a function can be undone is tested, not listed.** A function of the Python
  library counts as one that can be undone when it takes 3,000 random sequences to 3,000
  different sequences. Seven do: `inc_all`, `dec_all`, `dbl_all`, `neg_all`, `reverse`,
  `shift1` and `running_sum`. Three of those have no inverse among the library's functions
  (`dbl_all`, `shift1`, `running_sum`), and an `implicit` task has at least one of the three.
- **Every variable of a law is asked for in turn, on the same rows.** For the law
  `a - b*c = 15` the panel has three tasks: `a` from `b` and `c`, `b` from `a` and `c`, and
  `c` from `a` and `b`. This is the prompt's exchange of inputs and outputs. The 8 laws with
  a constant and the 16 without are every law of their shape, with three to five variables.
- **The tasks have groups, and the groups alternate between two halves.** The tasks of one
  law share a group, and so do a `paired` task and its control. One half, 227 tasks, is held
  out and is what every figure below is of. The other, 223 tasks, is kept for whatever a
  later arm learns from. No arm reads it yet.

What the panel leaves out: a law that needs a constant other than 0 or 1 on its left side,
and a law that holds between the elements of sequences and not between whole values.

The last nine families are of another kind than the first seven. The first seven have a law
with the output inside it, which is what the law route looks for. The last nine have a
*symmetry*: a function unchanged when two inputs are exchanged, an output that repeats along
its positions, rows that come in pairs. Nothing in the kernel looks for a symmetry. So on
those nine the panel measures where the kernel stands today, and the arms are not expected to
differ on them.

## The arms

`gates/symmetry.lisp ARM` runs the held-out half in one arm, at 50 million cells a task, as
X4 does. `make symmetry` runs the three arms, each in a process of its own and in turn.

- `off`: the default search.
- `law`: the default search with the law route, a term from a law sized by the law. This is
  the route as the kernel has it when `*use-laws*` is set.
- `term`: the same with `*law-size*` set to `:term`, so that such a term is sized by its own
  nodes.

## What each arm gives

All figures are of the 227 held-out tasks, at 50 million cells a task [measured:
`panel/run.sh symmetry`, which runs `make symmetry`; the tables are made by
`panel/compare.py off law term`]. The three arms had a process each and took turns in one
block.

| Arm | Sound | Impostors | Not determined | Unsolved | Cells, in millions | Seconds |
|:-----------------------------|------:|------:|------:|------:|------:|------:|
| `off`, the default search | 135 | 1 | 4 | 87 | 4,751 | 188 |
| `law`, sized by the law | 153 | 3 | 2 | 69 | 3,924 | 154 |
| `term`, sized by its own nodes | 149 | 3 | 2 | 73 | 4,209 | 164 |

The solvers that the route is given cost 163,307,999 cells to find, once, before the tasks.
That is not in the table.

The next table gives the sound programs of each family. Its last column counts the tasks on
which, in the arm `law`, a law gave a term that met the rows.

| Family | Tasks | `off` | `law` | `term` | A law fitted |
|:-------------------|------:|------:|------:|------:|------:|
| `peel` | 30 | 18 | 19 | 19 | 19 |
| `blunt` (control) | 30 | 12 | 12 | 12 | 8 |
| `implicit` | 24 | 6 | 19 | 15 | 20 |
| `conserved-sum` | 5 | 4 | 4 | 4 | 0 |
| `conserved-factor` | 12 | 0 | 4 | 4 | 4 |
| `balance-sum` | 17 | 17 | 17 | 17 | 2 |
| `balance-factor` | 22 | 22 | 22 | 22 | 22 |
| `fold` | 11 | 11 | 11 | 11 | 2 |
| `branch` (control) | 11 | 11 | 11 | 11 | 0 |
| `fold-seq` | 8 | 0 | 0 | 0 | 0 |
| `step` | 10 | 10 | 10 | 10 | 10 |
| `recur` | 8 | 2 | 2 | 2 | 0 |
| `reflect` | 9 | 2 | 2 | 2 | 2 |
| `period` | 6 | 0 | 0 | 0 | 0 |
| `paired` | 12 | 10 | 10 | 10 | 8 |
| `unpaired` (control) | 12 | 10 | 10 | 10 | 6 |
| In all | 227 | 135 | 153 | 149 | 103 |

**The route gains where the output is inside a law, and nowhere else.** Eighteen more tasks
are sound with it, and they are in three families.

- `implicit`: 19 of 24, where the default search has 6. An example is the task
  `shift1(y) = running_min(running_sum(xs))`. Without the route it is unsolved at 50 million
  cells. With the route the answer is
  `(reverse (shift1 (reverse (running_min (running_sum xs)))))`, accepted at 1.3 million
  cells. The search does not have to find that term of 6 nodes among all the terms of 6
  nodes. It finds the two short sides of the law, `(shift1 wanted)` and
  `(running_min (running_sum xs))`, and the solver for `shift1` writes the rest.
- `conserved-factor`: 4 of 12, where the default search has none. From the rows of
  `a - b*c = 15` the default search finds `a` as `(+ (* x0 x1) 15)`, because the decode row
  can add a constant to a class. It does not find `b` or `c`, which need the constant inside
  a division. The route gives `(/ (- x0 15) x1)` at 8,813 cells.
- `peel`: 19 of 30, where the default search has 18. Two tasks are gained and one is lost
  to the budget: the default search found that one at 50,000,003 cells, and with the route's
  work added the budget ended first.

The control `blunt` does not move: 12 sound in every arm. So the gain on `peel` and
`implicit` comes from the functions that can be undone, and not from the size of the tasks.

**It saves work where the default search already finds the answer by a longer way.** On
`balance-factor` every arm is sound on all 22 tasks, and the route takes 0.5 million cells
where the default search takes 8.7 million. On the six `implicit` tasks that both arms solve
it takes 4.2 million against 39.3 million. Over all 134 tasks that are sound in both arms
the cells are the same within 2% (330 million against 334 million): the route costs a
little on the families it cannot help, and repays it on these two. In all, the arm `law`
does 17% fewer cells than the default search, because it ends 18 searches early that would
have run to the budget.

**What it does not reach.**

- *A conserved constant among five variables.* The two laws of five variables are
  `a + b*c + d*e = -20` and `a - b*c - d*e = 19`. Of their ten tasks nine are unsolved in
  every arm. The tenth asks for `a` of the second law, and the default search solves it
  without the route, as `(+ (+ (* x0 x1) (* x2 x3)) 19)`. For a variable inside a product the
  route must build the whole left side around the wanted value, such as
  `(- (- x0 (* wanted x1)) (* x2 x3))`, and see that its column is constant. That term has 9
  nodes over four inputs and the wanted value [code]. The laws of four variables need 7
  nodes, and the route finds those at about 260,000 cells. I did not measure how far the
  route's bank got on the laws of five.
- *A law with a long right side.* The five `implicit` tasks that stay unsolved are exactly
  the five whose right side needs 5 nodes, such as `evens_idx(mul_k(sum(xs), xs))`. On four
  of them no term from a law met the rows within the budget. The route takes its right
  sides from the problem's own bank [code], so it can see such a law only after the default
  search has stored that right side. I did not measure how far that bank got on these five
  tasks. On X4 the audit did measure it (its section 6.4): at 50 million cells the bank was
  complete through 4 nodes and not through 5.
- *A term that cannot be confirmed.* On 7 tasks a law gave a term that met the rows, and the
  task ended unsolved all the same, because the terms smaller than it were not all ruled out
  within the budget (3 of `peel`, 3 of `blunt`, 1 of `implicit`). I did not score those
  terms on the held-out rows, so I cannot say how many of the 7 were right.

**The families with a symmetry do not differ between the arms,** as expected. They say
where the kernel stands today:

- It finds a symmetric conditional of this size as well as an unrelated one: `fold` and
  `branch` are both 11 of 11. Nothing is gained from the symmetry, and at this size nothing
  needs to be.
- It does not find one inside a sequence: `fold-seq` is 0 of 8. This is the known limit on
  conditionals under a `tabulate`, which also keeps `zip_min` and its three fellows out of
  the library.
- `step` is 10 of 10, by the scan route. `recur`, which has the same step and no input
  sequence to scan, is 2 of 8.
- `reflect` is 2 of 9 and `period` is 0 of 6. Their answers are a conditional on the index
  under a `tabulate`.
- `paired` and its control are both 10 of 12. Rows that come in pairs under a symmetry help
  no more than four ordinary rows, as the audit found on other tasks.

## Sizing by the law, or by the term's own nodes

The arms `law` and `term` differ on four tasks, all of `implicit`, and on nothing else: 19
sound against 15, with 7% fewer cells in all for sizing by the law. They return the same
three impostors.

An example of the four. The law `running_sum(reverse(y)) = zip_sub(xs, shift1(xs))` has 6
nodes on the scale of ordinary terms: 3 on its left, 4 on its right, less the one for the
wanted value. The term it gives, `(reverse (map_adj_sub (cons 0 (zip_sub xs (shift1 xs)))))`,
has 8. Sized by the law, the term is accepted when every term of up to 5 nodes is ruled out,
at 12.4 million cells. Sized by its own nodes it must wait for every term of up to 7 nodes,
and the budget ends first.

Three of the four are of that kind, accepted at 12 to 17 million cells. The fourth is a task
that the arm `law` solves at the last cell of its budget with a term that is not from a law,
so it says nothing about sizing.

On this panel, then, sizing by the law is the better arm, and no task shows the risk that
the audit named for it (a long term accepted when only short terms are ruled out, and
wrong). The default is `:law`, which is how I read your third ruling.

## What the panel says about rivals

A term found ahead of its size is accepted once every *smaller* term is ruled out. The terms
of its *own* size are not compared, so a rival among them is not met. This holds for every
such term: a conditional, a term from the decode row, the inverse row or the index row, and
a term from a law [code: `live-routes`, `settle`]. It is the first of the "two limits of the
rival check" in the README's parked list.

**As the kernel stands** [measured], the law route returns two impostors on the panel that
the default search does not. They are one function, in a `paired` task and in its control:
`filter_even(odds_idx(reverse(xs)))`. The default search finds exactly that program, finds a
second program of the same 4 nodes that fits the rows, and reports the task as not
determined. The law route finds `(reverse (evens_idx (filter_even xs)))` from a law, rules
out every term of up to 3 nodes, and accepts it at 0.9 million cells without meeting either
of the others. It is wrong on held-out rows. On X4 the same gap let through three right
answers and one wrong one (the audit's section 6.3). Over both sets, then, it let through
three right answers and three wrong ones, two of the wrong ones being one function.

**With the term's own level compared** [measured in a scratch copy: `panel/rivals.sh` and
`panel/final.sh`]. I built the comparison outside the kernel, as a patch to `synth.lisp` of
38 lines added and 11 removed (`docs/symmetry_audit/own-level.patch`; 10 points on
`measure_complexity.sh`). Under it the leaf route goes on through the level of a strict
term's own size, and every term of that size that fits is kept as a rival of it, to be tried
against it on made-up rows as rivals are today. It applies to every term found ahead of its
size, and not to laws alone. On the task above it turns the impostor into "not determined",
at 2.4 million cells, with the note "the rows do not decide between the program and
`(filter_even (odds_idx (reverse xs)))`: both fit every row".

| | Sound | Impostors | Not determined | Unsolved | Cells, in millions |
|:-----------------------------------|------:|------:|------:|------:|------:|
| *The panel, 227 tasks* | | | | | |
| Default search | 135 | 1 | 4 | 87 | 4,751 |
| Law route, as built | 153 | 3 | 2 | 69 | 3,924 |
| Law route, own level compared | 147 | 0 | 4 | 76 | 4,653 |
| The same, sized by the term's nodes | 139 | 0 | 4 | 84 | 5,188 |
| *X4, 339 tasks* | | | | | |
| Default search | 297 | 2 | 22 | 18 | 1,815 |
| Law route, as built | 299 | 3 | 18 | 19 | 2,045 |
| Law route, own level compared | 283 | 2 | 22 | 32 | 2,789 |

On the panel the comparison removes every impostor, the default search's own included, and
keeps 12 of the route's 18 gained tasks. On X4 it costs 16 sound tasks and 36% more cells
than the route as built, and it ends 14 tasks below the default search with no route at all.

**Why it costs so much** [code, and one task measured]. To compare all of a level, the
level below it must be stored in full. The default search does not do that for an ordinary
answer. It compares the candidates of a level as soon as their arguments are stored, finds
the answer part of the way through, and compares for rivals only what is left of that pass
(the second of the two limits in the README). So the patch asks more of a term found ahead
of its size than the kernel asks of an ordinary one.

A task of `peel` shows it: `reverse(inc_all(mul_k(sum(xs), xs)))`. The law route finds
exactly that program, of 6 nodes, at 9.4 million cells. As built it is accepted at 11.4
million, when every term of up to 5 nodes is ruled out. With the comparison it must also
wait for the level of 6 nodes to be compared, with 51 functions in scope, and the remaining
40 million cells are not enough: the task ends unsolved with the right program held. On X4
the tasks made with four functions go the same way: 60 of 87 are sound with the route as
built, and 47 with the comparison.

Two things I did not do. I did not measure the comparison without the law route, so I cannot
say how much of the cost on X4 comes from the terms of the inverse and decode rows, which the
patch also holds longer. And I did not build the bounded form that the audit named: compare
the term's own level for as long again as the term took to find, which is the rule the
kernel already uses to confirm a held term.

**Where that leaves your second ruling.** The kernel is as you may have meant by "keep the
current behavior": no code changed. If you meant that rivals are to be compared, the patch
does it, and these are its figures. My own view, for what the figures support, has three
parts. The patch as it stands should not go in, because of X4. The gap is real: three wrong
answers in 566 tasks with the route on. And the bounded form is the next thing to measure if
you want the gap closed. While the route is off by default, the gap is the one the kernel
already had.

## What the fold is worth: as leaves, and as names of the library

Nothing in the kernel finds a symmetry, so no arm of the panel can say what one is worth.
This section measures two other things on the held-out tasks of `fold` and `fold-seq`
[measured on 4 December: `panel/fold.sh`, which runs `panel/quotient.py`,
`panel/quotient.lisp` and `panel/scope.lisp`]. In every setting the rows are the same rows,
and the search is the default search at the same budget.

**A ceiling.** Each task is posed again with its symmetry already used: the smaller and the
larger of the two inputs, `lo` and `hi`, are given as inputs. In one form they replace `x0`
and `x1`. In the other they are given beside them, which is what a mechanism in the kernel
could do: it could offer two more leaves, and could not take the inputs away. For `fold-seq`,
`lo` and `hi` are sequences.

**The library's names.** The panel poses these two families with no library in scope. But
the library that the kernel found for itself holds `min`, `max` and `abs`, so the fold
already has a name there. The tasks are run with those three in scope, and with all 51
functions in scope. Then the four *sequence folds* are added: `zip_min`, `zip_max`,
`map_adj_min` and `map_adj_max`. These are the four functions of the Python library that the
kernel does not find when they are posed with no library. The script first poses those four,
from the library's own task file, with only `min` and `max` in scope, and defines each one
from the program that the search returns. Nothing is written by hand, and the library file
is not changed.

| Setting | `fold`: sound of 11 | Cells | `fold-seq`: sound of 8 | Cells |
|:--------------------------------------------|------:|------------:|------:|------------:|
| As the panel poses them, no library | 11 | 31,830,912 | 0 | 400,000,190 |
| `min`, `max` and `abs` in scope | 11 | 314,593 | 1 | 286,493,764 |
| All 51 functions in scope | 11 | 224,278 | 4 | 233,951,305 |
| `min`, `max`, `abs` and the four sequence folds | 11 | 314,593 | 5 | 137,894,758 |
| All 51 functions and the four sequence folds | 11 | 224,278 | 8 | 20,625,915 |
| Ceiling: `lo` and `hi` beside the inputs | 11 | 7,165 | 6 | 1,987,349 |
| Ceiling: `lo` and `hi` in place of the inputs | 11 | 4,864 | 6 | 1,095,750 |

The cells are of all the tasks of the family together. A task of `fold-seq` that is not
sound is unsolved, or is reported as not determined with the right program found: two tasks
in the second row, one in the fourth, and two in each row of the ceiling.

The four sequence folds are all found, and sound on their held-out rows, when `min` and
`max` are in scope and nothing else: `zip_max` at 631,622 cells, `zip_min` at 935,171,
`map_adj_max` at 9,671,276 and `map_adj_min` at 9,748,838. That is 21.0 million cells in
all, once. The program for `zip_max` is
`(tabulate (min (length x0) (length x1)) (lambda (v0) (max (at x0 v0) (at x1 v0))))`.

**What the table says.**

- *On integers the name is most of the gain, and the kernel has the name already.* With the
  library in scope `fold` takes 100 to 140 times fewer cells, with no new mechanism. Take
  the task `lo + x2`, where `lo` is the smaller of `x0` and `x1`. As posed it is solved by
  `(if (< x1 x0) (+ x1 x2) (+ x0 x2))`, a conditional of 10 nodes, at 5.4 million cells.
  With the library in scope it is `(+ x2 (min x0 x1))`, 5 nodes, at 11,225 cells with three
  functions in scope and 28,747 with 51. With `lo` as a leaf it is `(+ lo x2)`, 3 nodes, at
  711 cells. So above the library's names the ceiling leaves a factor of about 30.
- *Inside a sequence the names on integers are not enough.* `fold-seq` is 1 of 8 with
  `min`, `max` and `abs`, and 4 of 8 with all 51 functions, where the four are solved by
  another way round, such as `(abs_all (zip_sub xs ys))` for `hi - lo`.
- *With the sequence folds as names too, all 8 are sound,* at 20.6 million cells where 400
  million did not solve one. Take `y[i] = hi * hi`, where `hi` is the larger of `xs[i]` and
  `ys[i]`. It is unsolved in each of the first four rows of the table. In the fifth it is
  `(sq_all (zip_max xs ys))`, at 3.4 million cells.
- *The names build on one another.* `max` is found first, then `zip_max` with `max` in
  scope, then `(sq_all (zip_max xs ys))` with `zip_max` in scope. Each step is an ordinary
  search that the name before it made short.
- *The catch is the scope.* The four sequence folds are found with `min` and `max` in scope
  and nothing else. With all 51 functions in scope, the two tasks of `fold-seq` that are
  `map_adj_min` and `zip_max` themselves are unsolved at 50 million cells (the third row),
  and the audit found the same for all four on the library's own tasks (its section 3.3). So
  the library gets these names only if they are posed while the scope is narrow, or with a
  larger budget.

For `reflect` and `period` I measured only what is left when the reflection or the period
is known, which is the map on the elements. Posed alone, "`m` of `xs`" takes 3,430 to 4,186
cells for each of the three maps. As the panel poses them, 13 of the 15 tasks of the two
families are unsolved at 50 million cells.

**What the ceiling is, and what it is not.**

- It is a ceiling for two reasons. The work of finding the symmetry is not counted. And `lo`
  counts as one node, where `(if (< x0 x1) x0 x1)` written out has 6. So the gain is that of
  having the fold as a *name*. A fold that the kernel wrote out at its full size would save
  little, because the term would still be about as large as the conditional and would wait
  as long under the size-order rule.
- The gain is in the length of the answer. The search grows by a large factor with each
  node, and a term found ahead of its size waits for every smaller term. A conditional of
  10 nodes becomes a term of 3. I did not measure how much of the 31.8 million cells goes to
  finding the conditional and how much to ruling out the smaller terms.
- Only the right pair of inputs was folded. A mechanism would have to offer every pair of
  inputs of one type, which is three pairs for three integers.
- The control `branch` has no symmetry to divide out, and it costs the kernel about the same
  as `fold` does today: 26.6 million cells for 11 tasks against 31.8 million.
- A symmetry under a swap of two inputs cannot be seen in the rows of these tasks, because
  no two rows are swaps of one another. A search can only try the folded form and let the
  size order prefer it for being short, which is what a name in scope already does.

**What follows for the mechanism that the audit left out.** The audit proposed, and did not
build for want of evidence (its section 7), that the split offer the smaller of a term and
its image under a swap of two leaves. These measurements do not make the case for it. On
these two families the gain comes from the fold having a name, and the library supplies the
name with no new code in the kernel, provided that the four sequence folds are posed while
the scope is narrow. What a mechanism could still add is the distance from the fifth row of
the table to the sixth: a factor of about 30 on `fold` and of about 10 on `fold-seq`, as a
ceiling. What the measurements do bring out is a question about the growth of the library,
which is X5's: in what scope a function is posed. The four were out of the library because
they were posed with no library or with all of it, and not because the kernel cannot find
them.

## The rows of the two conditional families

The first draft of the panel gave every task 8 rows. On `fold` and `branch` that was too few
to decide the tasks, and the count of sound programs turned on the draw [measured on
4 December: six draws of the rows of these two families, default search, 11 held-out tasks
each; the scripts were in a scratch directory and are not kept]:

| | Sound of 11, in each of six draws |
|:--------------------------------------------|:------------------------|
| `fold`, 8 rows, one of them with `x0 = x1` | 6, 9, 7, 10, 9, 7 |
| `branch`, the same | 11, 9, 10, 6, 9, 10 |
| `fold`, with the rule below | 11, 11, 10, 11, 11, 11 |
| `branch`, with the rule below | 11, 11, 10, 11, 10, 10 |

The kernel found a conditional on every one of these tasks. When it was wrong, it had a
test such as `(< 0 x0)` that happened to fit the 8 rows, or the right test with the two
branches exchanged where `x0 = x1`, which no row showed. Before any row had `x0 = x1`, the
panel's draw gave `branch` 3 sound, 3 impostors and 5 not determined.

The rule, which is in the generator now [code], has two parts. First, a task whose test
compares `x0` with `x1` has one row with `x0 = x1` among its 8. That is every task of
`branch` and the 19 tasks of `fold` on the smaller and the larger of two inputs. The 3 tasks
of `fold` on the absolute value of one input have rows on both sides of 0 instead, as they
had before. Second, a task of either family is given further rows until no conditional of
the family's own shape fits its rows and differs from it. The shape is a test of one input
against another or against 0 or 1, and two branches of at most one operator. To find the
rows, 3,000 settings of the inputs are drawn, and each one on which a conditional that still
fits differs from the task is kept as a row. That adds one row to a `fold` task of the
held-out half on average, and a fifth of a row to a `branch` task; no task has more than 10
rows [measured: `panel/rows.py`]. Only the 44 tasks of these two families changed, and the names,
groups and halves of all 450 are as they were.

This is a check of the generator's own kind, as the rule that sets the rows of the library
tasks is of the kernel's. It rules out the conditionals it can name and nothing else. One
impostor that the earlier draws showed is outside it: `(* x0 (/ 1 (mod 1 x0)))`, which is
the absolute value of `x0` everywhere but at -1, 0 and 1. On the draw that the panel keeps,
no such term is returned. The other fourteen families have 8 rows as before, and I did not
test them over several draws.

**The halves of `fold-seq`.** The two halves of the panel alternate by position within a
family. `fold-seq` was written with its two shapes in one order for every expression, so its
held-out half had the neighbour shape only (`xs[i]` and `xs[i+1]`), and its kept half had
the shape of two sequences only (`xs[i]` and `ys[i]`). I found this on 4 December while
making the measurements of the section above. The generator now alternates the order, so
that each half has four tasks of each shape and every expression once. 14 of the family's 16
tasks changed and no other task did [measured: `panel/changed.py`]. The three arms and the
two arms of the scratch copy were then run again in one block on the corrected file
[`panel/final.sh`]. No verdict changed, and no family's cells changed in the millions:
`fold-seq` is 0 of 8 in every arm, as it was. The seconds in this note are of that block.

## A defect that the panel found, and its mend

The first run of the panel at the full budget stopped with a Lisp error, "Unbound variable
xs", in the default search. The law route had no part in it. The defect was in the kernel at
commit `c506ad5`, and neither the ladder nor the battery reaches it.

**The mechanism** [code, and measured: the test named below fails on the old code with an
error of the same kind, "Unbound variable X0"]. The projection route poses a problem on a
few cheap columns that determine the target. On a `paired` task the rows come in twos that
agree on `(abs_all xs)`, so the route poses "the root, as a function of `(abs_all xs)`". The
only leaf of that problem is the *term* `(abs_all xs)`. The input `xs` is not a leaf there,
and that is the point of the route: the problem may not search over `xs`. But a term over
the leaf, such as `(sq_all (abs_all xs))`, still mentions `xs`, and the evaluator needs a
value for it. The projected problem therefore kept a list of environments, one for each of
its rows, with `xs` bound. A sub-problem on the projected problem's own space was handed
that list. A sub-problem on a space of positions, such as the element of a `tabulate`, was
not, and its rows bound the index and nothing else. The first term over `(abs_all xs)` that
the evaluator checked there raised the error.

**The mend** [code: `synth.lisp`]. A problem no longer keeps a list of environments. It keeps
the variables that are in scope without being leaves as columns, in a slot `bound`, in the
form in which it keeps its leaves. A sub-problem with a wanted column of its own is given
them along the same map as its leaves, by the function that moves the leaves
(`pulled-leaves`). `row-environments` binds the variable leaves and the bound variables
together. This is the store's own way of carrying a value to another space, and it is one
line at each of the four places where such a sub-problem is made: the element of a
`tabulate`, the two selections with a wanted column, and the step of a `scan`.

**What it costs and what it moves** [measured: `panel/run.sh tests x4-early x3-quick`,
`panel/complexity.sh synth`]. `synth.lisp` went from 764 points to 763 on
`measure_complexity.sh`, and grew by 12 lines. One contract was added,
`test-a-problem-under-a-projection-binds-the-inputs`. It poses a countdown from the length
of a sequence, forces the projection, and checks on every problem of the search that each
variable its terms mention has a value on its rows. X4's default search does the same
1,814,944,227 cells and gives the same verdicts as before the mend, and each of the 16 specs
of the quick ladder does the same cells as at commit `c506ad5`.

**What is left** [code]. A problem whose requirement is checked forward has no wanted column
(the `keep` of a selection, the step of a `fold`, the element under an aggregate). It takes
its rows from its parent, which are right when the parent's are, and it poses no
sub-problems. If such a problem is ever given routes of its own, its sub-problems will need
the same line.

A cleaner form exists and is not built: give the leaves of a projected problem fresh
variable names, and put the terms back when its answer is offered to its parent. Every leaf
of every problem would then be a variable, and the slot `bound` could go. I did not build it
because it changes the sizes of terms inside a projected problem, and so may move the cells
of X3 and X4. By your rule that needs a measurement first.

## X4, the ladder and the tests

[measured: `panel/run.sh tests x4-early x4-laws x3-quick`; the two arms of X4 took turns in
one block]

- **With the switch off, nothing moves.** X4's default search gives 297 sound, 2 impostors,
  22 not determined and 18 unsolved at 1,814,944,227 cells, which is the count it had before
  this work. The quick ladder gives the verdict and the cells of commit `c506ad5` on each of
  its 16 specs.
- **With the route on, X4 gains little and costs more.** The arm `laws` gives 299 sound, 3
  impostors, 18 not determined and 19 unsolved at 2,045,054,110 cells, in 66.0 seconds
  against 55.0. These are the figures of the audit's draft (its section 6.2), so moving the
  route into the kernel changed nothing on X4. X4's tasks are random compositions of two to
  four functions, and few of them have the output inside a short law.
- **The tests** are 89, with 40,018 checks and no failure. Five are new: the four contracts
  of the law route and the one for the mend.

I did not run the ladder with the route on.

## What it costs in code

[measured: `panel/complexity.sh synth law`, and `wc -l`]

| | Points on `measure_complexity.sh` | Lines |
|:-------------------------------|------:|------:|
| The kernel at commit `c506ad5` | 2,065 | 5,846 |
| The kernel now | 2,125 | 6,033 |
| `law.lisp`, new | 56 | 162 |
| `synth.lisp`, before and now | 759 and 763 | 2,037 and 2,058 |
| `kernel.lisp`, before and now | no change | 84 and 88 |

So the route is 56 points in a file of its own and 5 points in `synth.lisp`, and the mend
took one point back. Outside the kernel's files: `tests/law.lisp` (97 lines),
`gates/symmetry.lisp` (124 lines), `gates/make-symmetry-tasks.py` (749 lines), 48 lines in
`gates/common.lisp` for the solvers of library functions, and one arm in `gates/x4.lisp`.

## What is open

Three things are yours to rule on. None of them blocks anything, because the route is off by
default.

1. **Your second ruling.** Is a term found ahead of its size to have its own level compared
   for rivals? As built it is not. The exact comparison is measured above and costs X4 14
   sound tasks against the default search. If you want the gap closed, I would build the
   bounded form next and measure it in the same arms.
2. **Your third ruling.** The default sizes a term from a law by the law. If you meant by
   its own nodes, the change is one word, and it costs 4 tasks of `implicit` on this panel.
3. **The cleaner form of the projection**, in which every leaf is a variable and the slot
   `bound` goes. It needs a measurement on X3 and X4 before it can replace the mend.

What the panel shows and nobody has asked for yet:

- Nothing in the kernel looks for a symmetry. The panel now has a figure for each family
  that has one: `fold-seq` 0 of 8, `period` 0 of 6, `reflect` 2 of 9, `recur` 2 of 8. The
  audit's section 7 says where each idea of `symmetry.md` would sit in the kernel.
- The fold needs no new mechanism on these tasks. It needs its names in scope. With the
  library's 51 functions and the four sequence folds in scope, `fold` takes 140 times fewer
  cells and `fold-seq` goes from 0 to 8 of 8. The four sequence folds are found only while
  the scope is narrow, so the open matter is the scope in which the library's tasks are
  posed (the section "What the fold is worth").
- The solvers of library functions are found by a gate script at the start of a run. By the
  plan they belong with the library entry, found when a function is defined.
- The half of the panel that is kept, 223 tasks, is read by no arm.
- The panel has no pass mark. It is a measure, as X4 is.

## Files

In the kernel's tree, all listed in the README:

| File | What it is |
|:--------------------------------|:------------------------------------------------|
| `law.lisp` | The law route. |
| `tests/law.lisp` | Its four contracts. |
| `gates/make-symmetry-tasks.py` | The generator of the panel. `make symmetry-tasks` runs it. |
| `gates/symmetry.lisp` | Runs one arm on the held-out half. `make symmetry` runs the three. |
| `gates/results/tasks/symmetry.sexp` | The panel. It is a result, so git does not keep it; the generator makes the same file on every run. |

Under `docs/symmetry_audit/`:

| File | What it is |
|:--------------------------|:------------------------------------------------------|
| `panel/run.sh` | Runs the steps `tests`, `symmetry`, `x4-early`, `x4-laws` and `x3-quick`, each in a process of its own. |
| `panel/compare.py` | Compares arms of the panel task by task, and makes the tables above. |
| `panel/rows.py` | Counts the rows of the tasks of each family. |
| `panel/changed.py` | Says which tasks differ between two copies of the task file. |
| `panel/complexity.sh` | Measures the kernel and named files of it. |
| `panel/fold.sh` | Runs every setting of the section "What the fold is worth", each in a process of its own. |
| `panel/quotient.py`, `panel/quotient.lisp` | Write the tasks with `lo` and `hi` given, run the default search on them, and compare any setting with the tasks as posed. |
| `panel/scope.lisp` | Runs the `fold` and `fold-seq` tasks with library functions in scope. For two of its scopes it first has the kernel find the four sequence folds. |
| `own-level.patch` | The comparison of a strict term's own level. It applies to the working tree of 4 December. |
| `panel/rivals.sh`, `panel/final.sh` | Run the panel and X4 in a scratch copy with that patch. The head of `rivals.sh` says how to make the copy. |

What the runs printed is under `gates/results/laws/`, which git does not keep: `tests.txt`,
`symmetry.txt`, `x4-early.txt`, `x4-laws.txt`, `x3-quick.txt` and `x3-quick-c506ad5.txt`,
`compare.txt` and `compare-rivals.txt`, `quotient-compare.txt` and
`quotient-added-compare.txt`, a `scope-SCOPE-compare.txt` for each of the four scopes, and
under `rivals/` the outputs of the scratch copy.
The line of each task in each arm is in `gates/results/symmetry-ARM.txt`.

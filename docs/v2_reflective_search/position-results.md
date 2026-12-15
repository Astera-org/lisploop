# Which rows must a decision separate?

[Main report](../v2_reflective_search.md) · [Protocol](protocol.md#compiling-a-request-for-a-conditional) · [Checks](README.md#decisions-on-the-forced-rows)

## A small counterexample that survives a change of test

Suppose two possible answers are `x` and 7. On any row with
`x = 7`, a correct output of 7 tells us nothing about which
to select. If the target differs from both on even one row, this
pair cannot work. Elsewhere the value forces the choice. This
distinction is already present in `find-overlap-guard` in
[the ordinary solver](../../v2/synth.lisp). It is particularly
useful when there is a second test to choose.

Let $P$ be the rows forcing the left answer and $N$ those forcing
the right. In a conjunction each test, possibly negated, must be
true on all of $P$. For a surviving test $g$, the outstanding
obligation is the subset

$$R(g)=\{i\in N:g(i)\}.$$

If this set is empty the first test is sufficient. Otherwise
$g\land h$ works exactly when $R(g)\cap R(h)$ is empty.
Hence tests with equal remainders have **the same possible
partners**. Cache the indices of all suitable partners on first
use. A later equivalent test takes the suffix after its own
index. The first use occurred earlier, so the cache contains
every such partner. Both orientations of every test and both
orders of the leaves are available. Swapping the leaves also
gives disjunction. The reduction applies to total Boolean tests
on the finite frame. A fault is not a Boolean value.

This is a local form of equivalence modulo conflict. Previously
distinct truth vectors become indistinguishable **for the
remaining decision**. They can still differ in price, syntax
and behavior elsewhere. The procedure keeps the witnesses
separate, including ties. The table expires when the obligations,
candidate order or row space changes. It cannot eliminate any
other route. No logarithmic bound follows. In particular every
candidate can have a different remainder.

## When does indexing pay?

[The exhaustive checks](results/guard-covers/checks.txt) compare
both implementations with [a direct row loop](gate-checks.lisp)
on 910 cases, with single tests and pairs, reversal of the rows,
partial predicates, empty supports, and widths and lengths on
both sides of machine word boundaries. They agree on the full
ordered lists, not just their sizes. The test also executes a
sample of the emitted conditionals.

[The scale experiment](gate-scale.lisp) plants one valid pair.
An independent pool has little else that passes the positive
test. A supported pool contains many possible tests whose errors
vary independently on the negatives. The last pool reuses
eight restrictions on negative rows. Predicates still differ
on the free rows. The trial includes setup and enumeration of
**all** candidate singles and pairs. Below are cells for 768
unsigned predicates on 3,072 observations.

| Observations | Direct for table | Transposed table | Direct for grouping | Group by remaining negatives |
|---|---:|---:|---:|---:|
| Independent | 4,870,946 | 7,263,229 | 4,867,876 | 4,867,876 |
| Supported | 33,513,601 | 28,213,563 | 33,511,297 | 33,585,696 |
| Repeated restrictions | 33,522,816 | 7,603,160 | 33,529,727 | 5,635,747 |

The [first design](results/guard-covers/table.tsv) builds the
transpose even if only two tests survive. The
[second](results/guard-covers/group.tsv) uses direct comparison
when a single pair remains and shares lists otherwise. At this
size the last row gives a 5.95× ratio. The middle row incurs
a 0.22% charge with no benefit from reuse. Short CPU samples
are noisy. For example the middle row of the first experiment
spends fewer cells but takes more CPU time. The two direct
controls include slightly different costs for constructing
the output lists. Each is matched to the procedure beside it.

## Which observations could help on a grid?

[The first diagnostic](results/position-sets/support.tsv) looks
only at demonstrations in the 200 ARC development tasks. No
candidate was selected by test input or answer.

* In 64 tasks a shape changes. Eleven contain identical input
  sizes with different requested output sizes. No function of
  just those sizes can account for those examples. Among 45
  tasks that shrink or preserve both extents, projecting a
  symbol predicate onto the axes or taking its interval closure
  matches all sizes in ten. It reproduces **zero** complete
  transformations. Matching extents can leave the whole value
  computation unsolved.
* Of 136 same-shape tasks, the value at a position determines
  the output in three. In 106 cases even the entire radius-one
  neighborhood with a distinct boundary marker is insufficient.
  A single nearby reading suffices on five, two on four more,
  three on seven more and the full neighborhood on another 14.
* On the 133 tasks with a collision at the central symbol, adding
  the multiplicity of that symbol along each axis and in the
  whole input [eliminates all collisions](results/position-sets/statistics.tsv)
  in ten. Adding counts of shared literal values raises this to 19.
  With minima, maxima and distinct counts as well it reaches 24.
  Yet only four of the 24 admit one comparison followed by
  selection of a reading or literal in this diagnostic.

A second [test of expressibility](axis-guards.py) uses only the
original symbol or literals as possible answers. It allows comparisons
between the value, coordinates, lengths, observed integers, 0, 1
and different kinds of observations of a section. Thirty-eight
tasks admit such a pair of answers before asking how to select
them. With counts and position information,
[one test](results/position-sets/guards.tsv) works on two tasks and
[a conjunction](results/position-sets/pairs.tsv) of up to two
signed tests works on six. Combining counts, endpoints and the
numbers of positions before and after gives eight. These are
finite demonstrations in a diagnostic language. The actual
solver also has work limits, prices, independent support and
rival review.

## From an array to an ordinary program

Hold all but one coordinate fixed. The set of positions whose
values equal a given label is an inverse image. Use either a
literal observed in every input, or the value at the current
point. The latter is unchanged as a relation under a bijective
recoding of the labels. The complement is also available.
Consider its size, first and last position and numbers of
members strictly before and after the current point. For the
empty set the first position is represented by the length, the
last by −1. There is no privileged symbol. The procedure applies
to positive rectangular inputs with integer elements and
matching output extents in any rank.

The [implementation](../../v2/positions.lisp) uses the axis
stride, section start and query value to share a bit set within
one fixed frame. It returns ordinary terms built with `where`,
`at`, `length`, `fold`, `try`, `if` and `tabulate`. Here the
number of members before `i` selects between the current value
and 7.

```lisp
(tabulate (length xs)
  (lambda (i)
    (if (= 0 (length (where i (lambda (j) (= (at xs j) (at xs i))))))
        (at xs i)
        7)))
```

The host can reuse a bit set even when executing this expression
in the VM repeats work. The [independent check](section-checks.lisp)
serializes and reparses every measurement, then executes it at
the original addresses. [125,164 predicted values](results/position-pilot/section-checks.txt)
agree for ranks one to four, including singleton axes, absent
labels, negative integers, an input named `v0` and lengths up
to 129. This checks the observation computation, without asserting
that any proposed rule will work on new rows.

A comparison is needed only when the proposed branches cover
all observations. If the second arm is a constant, the first
row missed by the first arm determines that constant. For two
constants try the first target on one side. Require each side
to be forced on at least two input examples. The support rule
is a heuristic for this competitor. Some real transformations
will lack that support. Every other route remains eligible.

The first build, `fibreMap`, pays for every Boolean column before
examining the obligations. In `earlySites`, look first for a
single comparison, in order of lower bounds on expanded size.
For each pair of readings record which of $<$, $=$, $>$ holds
on forced rows. A relation seen on both sides rules out every
comparison of these readings. If the two nonempty sets are
disjoint, at least one side has a single relation. Try each
such side with its available primitive.

When this search fails, try a conjunction. In this second level
each comparison must have at least one basic operand, a position,
input value, extent or literal. It must be constant on the forced
positive side. Test that condition before reducing that whole
side to one bit. An atom constant on the other side as well
either solves the request alone, which the first pass would
have found, or contributes nothing to a minimum conjunction.
Group the remaining atoms by the outstanding obligation above.
Within a level, keep minimum expanded sizes and ties. The first
level takes priority. There is no claim of a global optimum.
The [second exhaustive check](compare-decisions.lisp)
matches [all tied minima](results/position-pilot/compare-decisions.txt)
in 780 cases. There are 416 single, 157 double and 207 infeasible
requests. Tied terms go back into the usual review. Repricing
the expanded program, executing it, and checking its rivals
are all necessary.

## Where did the budget go on the pilot?

The [generator](make-positions.py) samples 96 problems, eight
families at three ranks with four settings. Each has five
demonstrations and 12 ordinary and 12 larger checks. Larger
inputs also admit new labels. Cases are retained even if the
demonstrations are ambiguous or constant. Three families test
reversal, neighbor substitution and variable-length selection,
which this additional competitor does not directly target.
All calls still have the ordinary routes and the earlier coupled
coordinate procedure. The extra procedure can spend up to half
the remaining allowance inside the coordinate route, which in
turn gets at most a quarter of the search. Here the search cap
is 5M. Costs below include the solver's checks, excluding the
final independent judge.

| Ordinary review | Checked | Wrong | Withheld | Withheld passing both samples | Paid cells |
|---|---:|---:|---:|---:|---:|
| Earlier coordinates | 8 | 10 | 9 | 8 | 373,616,233 |
| All columns first, single | 15 | 10 | 9 | 8 | 344,759,756 |
| All columns first, shared pairs | 13 | 10 | 9 | 8 | 352,302,965 |
| Forced comparisons first, single | 15 | 10 | 27 | 24 | 264,650,186 |
| Forced comparisons first, direct pairs | 17 | 10 | 29 | 26 | 247,644,915 |
| Forced comparisons first, shared pairs | 17 | 10 | 30 | 27 | 243,664,114 |

[All costs and counts](results/position-pilot/tables/totals.tsv)
include failed searches. Initially 69 questions reached the
feature calculation and 13 got as far as comparing guards. In
the second build 52 reached the comparison. The new ordering
also changes the two-test language. The direct versus shared
contrast **within** this build keeps the language fixed.
It saves 3.98M overall, with one additional withheld fit.
Against earlier coordinates the shared method saves 129.95M.
On the eight [common checked answers](results/position-pilot/tables/paired.tsv)
both methods spend exactly 6,985,630 cells. Faster termination
elsewhere and acceleration on common successes are different
questions.

## What information did the reviewer have?

All targets here have an answer on **every** positive rectangular
array of the appropriate type. The caller may declare this extra
information. A frequent alternative reads the length of the
second row. On rectangular inputs where that row exists it has
the same length as the first. On a singleton that alternative
has no value. A fault is a real behavioral difference in the
ordinary protocol. It supplies no alternative target value under
a totality contract.

The [three controls](input-contracts.lisp) keep the singleton
probes. Mode `nil` checks ordinary behavior, `t` additionally
requires a defined candidate, and `:total` also requires a rival to
show a different **defined** prediction. If there is such a
prediction, the review still withholds, even when a different row
makes that rival fail. A fault of the candidate can never pass
either stricter review. A timeout supplies no distinguishing
value. These are tests on samples, without any proof of totality.

| Shared pairs on the pilot | Checked | Wrong | Withheld | Partial | Cells paid |
|---|---:|---:|---:|---:|---:|
| Ordinary | 17 | 10 | 30 | 0 | 243,664,114 |
| Require defined candidate | 17 | 5 | 30 | 5 | 243,664,114 |
| Explicit totality | 43 | 7 | 2 | 5 | 280,083,033 |

The [comparison script](position-report.py) requires identical
pre-review terms, sizes, winners and search charges across the
three interventions. Extra review work costs 36.42M. Under
the same totality declaration, the earlier coordinate method
gives 15 checked and five wrong. Single tests give 38 and seven,
direct pairs 42 and seven. The two additional errors of shared
pairs are on intersections. A test of a single section fits the
demonstrations. On cases 17 and 57 that rule fails respectively
14 and 12 of the 24 independent checks. Requiring definedness
cannot detect an omitted condition.

## What survived two further draws?

The [specified comparison](protocol.md#frozen-second-draws-and-arc-revisit)
kept all 192 problems, including 72 controls. Every arm saw only
five demonstrations. All [accepted programs](results/position-repeat/raw)
were judged on both ordinary and enlarged shapes. The extra
information in the last column concerns the domain of the
function. It supplies no answers.

| Method | Ordinary checked / wrong | Defined candidate | Total target | Paid under ordinary review | Paid under totality |
|---|---:|---:|---:|---:|---:|
| Earlier coordinates | 20 / 18 | 20 / 16 | 32 / 16 | 733,146,940 | 735,481,396 |
| Single test first, no pairs | 32 / 19 | 32 / 17 | 76 / 20 | 523,407,856 | 588,722,942 |
| Direct pairs after singles | 36 / 19 | 36 / 17 | 89 / 20 | 467,178,887 | 543,842,592 |
| Shared pairs after singles | 36 / 19 | 36 / 17 | 90 / 20 | 462,672,103 | 539,784,133 |

[The paired counts](results/position-repeat/tables/paired.tsv)
show 16 additional checked answers under ordinary review,
eight per draw. None of the previous successes was displaced.
Of 59 withheld fits in this arm, 54 pass both judges. Requiring a
defined result from the candidate eliminates two wrong answers
in every arm. Declaring a total target changes which rivals have
a case. It recovers the 54 successes, at the price of three
additional errors relative to the defined-candidate arm.

Under totality the earlier and shared searches agree on the
first 32 successes and spend exactly 18,069,935 cells there.
For ordinary review the corresponding figure is 9,353,446 on
20 successes. The new language, including its failures, earns
the bulk of the aggregate savings. For the narrower question
of sharing work **within that language**, the direct and shared
solvers return the same program or both return none on 191
of 192 problems. They differ on case 43 of 20271211, a rank-two
interval. The direct search runs out. With the index there is a
fit, withheld under ordinary review and checked under totality.
On the 89 common successes under totality sharing saves 829,185
out of 132,038,078 cells. Overall it saves 4,058,459.

The [breakdown by family and rank](results/position-repeat/tables/totals.tsv)
matters. With totality, the 58 gains over earlier coordinates
come from earliest occurrence (24), multiplicity (20), intervals
(11) and intersections (3). Of those gains, 26 are rank two and
16 are rank three. No control gained or lost a checked answer.
The four [additional errors](results/position-repeat/tables/changes.tsv)
come from two edge cases, one multiplicity problem and one
intersection. Even with the extra information there are only
five correct intersections and no checked edge rules on 24
problems of each kind. The proposal language is narrow.
These results support offering it as an option on a suitable
problem distribution. They provide no warrant for assuming a
total target on an arbitrary input domain.


## Did positions help on real training tasks?

The [original split](grids.md#rectangular-inputs-positions-and-values)
is by file hash. Use all 400 ARC-AGI-1 **training** problems,
empty library, declared positive rectangles, ordinary review,
20M search cells and no teacher. We have already seen aggregate
results on the second half. This is a revisit. The [independent
checker](arc-position.py) verifies 15 runs of 200 problems each
including the development iterations. No ARC evaluation files
were used.

Requiring independent support for both arms might exclude
useful cases. On the development half, with no threshold or
with one or two supporting examples per arm, the
[unbudgeted analysis](axis-guards.py) found exactly the same
counts, 38 two-arm covers, eight feasible with signed pairs in
the joint language. This checks feasibility on the demonstrations
in this particular collection. It neither measures the cost of
the filter nor rules out other useful expressions elsewhere.

| At 20M | Development checked / wrong | Revisited checked / wrong | Withheld fits passing on revisit | Paid on revisit |
|---|---:|---:|---:|---:|
| Earlier coordinates | 18 / 5 | 12 / 3 | 3 | 3,528,671,575 |
| Single tests | 18 / 5 | 12 / 4 | 5 | 3,476,305,798 |
| Direct pairs | 18 / 5 | 12 / 4 | 5 | 3,476,305,798 |
| Shared pairs | 18 / 5 | 13 / 4 | 5 | 3,462,115,464 |

In the [development runs](results/position-arc/tables/totals.tsv)
all the new variants add a withheld fit on 104. With early
termination and two tests there are two more on 9 and 173.
All three pass the available tests. On the second half, there
are [four changes](results/position-arc/tables/changes.tsv).
19 and 155 are also withheld but would pass. The [other two](results/position-arc/interpretation.tsv)
are instructive.

* On 37 the returned rule writes 3 if exactly one value below
  differs from the current cell, otherwise 0. It fits all 425
  demonstrated cells. It gets two cells wrong on one test
  and 19 on the other. This error already occurs with a single
  comparison. No caching decision was involved.
* On 108 the solver replaces a cell by 3 if exactly two cells
  in either its row or its column differ from it. That rule
  fits all three examples and the single 14 by 14 test.
  [Replaying the search](results/position-arc/residuals.tsv)
  shows **one** cover emitted in each of the pair searches.
  Even after an emission the search must finish comparing the
  candidates and collect ties. Direct enumeration pays 1,967,586
  cells in mask operations and starts 464 partner lists. It
  reaches the local cutoff. Sharing starts 329 lists at a mask
  cost of 903,322. Both pay 399,418 for comparing values. The
  shared method finishes and can submit an answer. This is a
  case where preserving the equivalence makes a difference
  under a fixed deadline.

The [paired accounts](results/position-arc/tables/paired.tsv)
also put the savings in perspective. Across both halves the
shared variant saves 121,456,654 cells over earlier coordinates,
but spends 56,931,877 **more** in coordinate search. On the
30 common checked successes together it costs 378 more cells.
The additional solve comes with an additional mistake and very
little independent evidence per problem. These runs establish a
concrete extension of what the kernel can search for. They do
not establish robust performance on ARC.

# Learning a grammar from checked solutions

A program can tell a later search which *pieces go together*, even
when the program never earns a place in the library. For example,
two solutions use a scan. One provides the initial state. Another
provides the function applied to each element. A third may contain
a useful expression producing the input sequence. Can the solver
reuse this evidence while respecting the roles it assigned to
library names?

This [experiment](protocol.md#can-the-transitions-in-a-solved-program-serve-as-a-grammar)
separates four decisions.

1. Which previously solved programs can be read?
2. Which operations in their syntax are legal to call here?
3. Which places in that syntax may share alternatives?
4. When should the solver spend time trying the combinations?

## From syntax to a proposal

The root is distinct. For every other occurrence of an expression
in an accepted solution, record an edge from a state to a terminal
or an operator with ordered successor states. A terminal may be
an input, a constant or a whole lambda. The last case keeps the
binding structure and specializes the captures. Every choice of
same-typed free inputs is possible, including aliases. The operation
`(scan 0 f xs)` contributes an edge with three slots. The following
partitions retain different relations among such slots.

* **Exact.** Keep each instantiated child expression distinct.
  There is no new composition.
* **Slot.** Share occurrences of the same argument position of the
  same typed operation. All first operands of that scan can be
  tried in the same place.
* **Type.** Share by type even when the operation and argument
  index differ. An integer produced elsewhere can now be an initial
  state. The resulting graph can contain cycles. Each traversal
  of a cycle reduces the remaining syntax allowance.

This is a learned *proposal* grammar. Choosing children independently
can break correlations among several uses of a variable. Coarsening
the states creates more candidate programs. Separately, the packed
solver groups their possible outputs on a given row. A refutation
on another input refines the class relevant to that target. Only
a program that executes successfully on all given rows can become
a fit. These two forms of sharing play different roles. An edge
in the first graph cannot justify a rewrite or rejection. The
second graph can support rejection within the chosen language and
observations.

## What the unrestricted diagnostic measures

The [pilot](production-pilot.lisp) reads the original X5 function
release `n31981` at hour eight and the crossed release `p14503`
at hour ten. The two populations differ. On each, reserve 1.25M
cells per attempt, cap the grammar cost at nine, build once per
input and result interface within a release, and measure fits on
192 validation tasks. No test labels enter the search. A pilot
fit bypasses the downstream comparison with other answers in the
full solver. The table therefore reports *checked fits of each
individual bank*. Costs include construction and search. Final
judging is separate.

| [Bank](results/productions/tables/results.tsv) | Functions, checked / wrong | M cells | Crossed, checked / wrong | M cells |
|---|---:|---:|---:|---:|
| Ordinary composition, original names | 6 / 2 | 10.04 | 32 / 0 | 199.16 |
| Ordinary composition, union of deployed names | 6 / 2 | 10.08 | 41 / 0 | 190.96 |
| Same union in a flat typed grammar | 6 / 2 | 12.96 | 41 / 0 | 192.42 |
| Learned transitions, named ground calls only | 0 / 0 | 0.20 | 41 / 0 | 192.34 |
| Exact | 0 / 2 | 17.44 | 0 / 0 | 11.45 |
| Slot | 12 / 1 | 46.51 | 22 / 0 | 200.86 |
| Type | 20 / 1 | 172.53 | 41 / 0 | 193.95 |

**On the crossed population the improvement over the original
bank is explained by permission.** Giving the union of the two
deployed dictionaries to ordinary composition yields exactly
the same 41 checked tasks as the type grammar. Eight programs
differ. The [paired comparison](results/productions/tables/pairs.tsv)
also shows that ordinary composition with the union gains ten
and loses one relative to its original dictionary. A claim that
the topology of the archive recovered nine answers here would
be misleading.

**On the function population the type grammar gains 16 and loses
two against ordinary composition with the union.** Its 20
[checked outputs](results/productions/raw/n31981-all.tsv)
all contain a lambda. Fourteen call an installed name. None is
an exact instance of a previously solved root. A closure costs
one terminal in this language. Ordinary expanded sizes range
from 7 to 23 and average 13.2. Fourteen exceed nine. This
advantage reflects a change of representation and price. There
are also 119 truncated searches and ten fuel interruptions.
No conclusion about all programs follows from an interruption.

With executable names held fixed, using all eight hours of
solutions in place of the first hour gains six checks and loses
two, removes one wrong fit and costs another 15.08M cells.
The crossed release gains one from the same intervention. These
comparisons hold the meaning of each operation fixed. They do
not count adding a new operation as learning a new transition.

### Which results survive the original permissions?

The first [diagnostic](productions.lisp) treated embedded calls
conservatively. Checking the transitive call proof increases type
fits on functions from 13 to 20, and decreases wrong fits from
two to one. That comparison uses the union. With the call proof
and only witness names the result is 15 checked and two wrong.
Of the 20 fits from the union, only three add a checked answer
to the published full solver. Validation 24 folds addition over
an initial state of twice the length. Validation 61 and 164 call
`disc00122`, which that solver reserves for general use. The
narrower bank recovers 24 and 164, expressing the head operation
in 164 as `(at xs 0)`.

## Paying for proposals inside a real search

The [continuation](protocol.md#a-grammar-after-a-failed-composition-search)
runs only after **completed failure** of the staged packed
composition search. An interruption, a previous fit or an
unavailable composition view cannot initiate it. The new bank
has to fit into the unused portion of that same allowance. It
cannot restart the ordinary search budget. It specializes from
scratch and pays for that work on every task. It uses enabled
primitives and the original set of unblocked witness names. It
checks embedded and transitive dependencies including calls in
closures. Reading a historical body confers no permission to call
its name.

For an evidence charge, choose among all outgoing edges at each
state and then specify the children in order. The product of
the choice counts gives the denominator of the resulting
description probability. A closure choice identifies the whole
body. Adaptive row selection and the choice of this extra bank
are charged too. A successful program still faces the ordinary
verification and evidence checks.

### Development under a fixed solver

The control here uses [answerTail](versions/answerTail/SHA256SUMS).
It agrees with the disabled extension on all 192 programs,
verdicts and deterministic bills. The original release was scored
under a different solver. Its 102 checked and two wrong become
102 and three under this control. An argument for or against
the extension must compare it to the latter.

| Bank and cap | Checked / wrong | Gains / losses | Total M cells | Extra bank M cells |
|---|---:|---:|---:|---:|
| Disabled | 102 / 3 | — | 542.98 | 0 |
| Slots, one eighth | 102 / 3 | 0 / 0 | 552.55 | 21.08 |
| Slots, remaining allowance | 102 / 3 | 0 / 0 | 555.01 | 26.68 |
| Types, one eighth | 105 / 3 | 3 / 0 | 539.89 | 26.61 |
| Types, remaining allowance | 102 / 3 | 3 / 3 | 606.99 | 157.65 |

The smaller type bank offers ten answers, changes eight programs
and gains tasks 24, 60 and 164. Task 60 uses addition starting at
`(at xs 0) + (1 − disc00132(xs))`. The unlimited row in the table
still respects the one-quarter allocation for witnesses. It
loses tasks 10, 129 and 136. A larger allowance for the first
stage leaves less for the search that follows. Installing the
grammar from these 1,376 solutions costs another 14,535 cells
once. Net development saving for the smaller type bank is
3,071,008 cells.

## An independent finite check

[Manual grammars](production-minima.lisp) specify every production
for six cases with both partitions. Direct syntax enumeration and
the ordinary interpreter supply the reference. The tests include
cycles, a changed operator cost, recoverable faults, conditional
execution, aliasing, clashing names and captured inputs. Of
1,964 programs, 566 fail on at least one row. Across languages
there are 214 distinct reachable output columns. The check asks
for each one and twelve impossible targets. It checks minimum
grammar cost, the description denominator, membership of the
chosen syntax and its evaluation. Each of the 226 queries is
repeated with one cell less and must yield a cutoff with no
answer.

This exposed a problem in [grammarDev](versions/grammarDev/SHA256SUMS).
Substitution avoided capture, but the bound names in a closed
lambda could depend on the renaming of an unrelated input. The
same closure occupied two terminals. One description had 32
alternatives under the accounting rule when it should have had
24. [grammarAlpha](versions/grammarAlpha/SHA256SUMS) renames
free variables and binders in one traversal while reserving the
whole new input interface. All finite tests then pass.


### A cutoff is shared across attempts

The first deployment check caught a second bug. On `o36913`,
a guard could hide one of the names in the composition dictionary.
The plain reserve legitimately allowed a retry with that name.
The two attempts each received a new syntax allowance. The outer
quarter still held, but the extra bank exceeded its claimed 156,250
cells on 114 of 256 tasks with each prefix. The maxima were 258,705
and 258,716. I kept the failing [comparison](results/grammar-service/fees/impact.tsv).
With the same code except for sharing the cap, one program changed,
no verdict changed, and the two panels got 6.39M and 6.45M cells
cheaper.

[The corrected bank](versions/boundedGrammar/SHA256SUMS) pays
for both guard attempts from one allowance. For precompilation,
[the next revision](versions/preparedGraph/SHA256SUMS) saves
only the syntax graph and its permissions by ordered input types
and result type. It checks operator identity, permission, price,
size and the link limit again, including occurrences that were
**unavailable** when the graph was built. A newly available operation
invalidates a cached exclusion. A mismatch triggers specialization
under the actual permissions. Inputs are rebound by position and
the program is renamed and replayed before any offer. A cache
entry contains no target, values or decisions about which rows
to split.

Two more [finite tests](results/grammar-service/finite/prepared.tsv)
exercise the different parameter names explicitly. Across both
partitions the prepared variant checks 1,968 programs with 218
reachable images and fourteen impossible targets. All 232 one-cell
short attempts cut off. On the eight releases, fixing the binder
names alone changed no aggregate checks, errors or work. The finite
case is needed to see the defect.

## What happens on new tasks?

Restore hour eight of **each** learner from the first function
trial. Keep its actual dictionary, guards and other policies.
Each model faces 128 new expressions and the same 128 on longer
inputs. This gives 2,048 attempts but only 128 different recipes.
An earlier prefix uses the answers through hour one of the same
run. Operations and permissions still come from hour eight in both
conditions. No new archive name is installed.

| History and preparation | Checked / wrong | Gains / losses | Extra wrong / fixed | Service M | Setup M | Saved on common successes, M |
|---|---:|---:|---:|---:|---:|---:|
| No added grammar | 976 / 116 | — | — | 5,707.39 | 0 | — |
| One hour, per task | 986 / 118 | 12 / 2 | 4 / 2 | 5,753.85 | 0.046 | −82.79 |
| One hour, prepared | 986 / 118 | 12 / 2 | 4 / 2 | 5,753.21 | 0.454 | −82.29 |
| Eight hours, per task | 985 / 119 | 11 / 2 | 5 / 2 | 5,747.00 | 0.114 | −78.24 |
| Eight hours, prepared | 985 / 119 | 11 / 2 | 5 / 2 | 5,743.99 | 1.333 | −75.49 |

[Uncompiled results](results/grammar-service/correct/tables/overall.tsv) ·
[Preparation comparisons](results/grammar-service/prepared/tables/overall.tsv) ·
[All models](results/grammar-service/prepared/tables/pairs.tsv) ·
[Changed programs](results/grammar-service/prepared/tables/changes.tsv)

Service includes search and verification. Setup is the sum of
eight separate installations. Reading the old dictionaries and
training them are common costs. Preparing the full grammar saves
3.01M cells in service and 1.80M after its additional setup
charge. It changes two programs, on ordinary 6 and shifted 34 in
`l31981`, and neither verdict. With 1,538 successful uses of
precompiled syntax and 1,666 cutoffs in the added bank, avoiding
a repeated build by itself rarely settles an additional task.

**Enabling this policy everywhere loses work, even though some
important operations transfer.** Relative to the ordinary
solver, the prepared eight-hour models use 37.93M extra cells
after installation. Service costs are unchanged on `n36913` and `l36913`. Each still has
setup costs. The largest service loss is 13.46M on `l31981`.
Relative to preparing the first hour alone, using the longer
history saves 8.34M net but gains four, loses five and adds an
error. One cannot infer compounding from the number of productions.

### Which programs were actually new?

[Trace every selected answer](production-origin.lisp) to the
earlier checked solutions. For each transition in its syntax
ask which solutions support it. Compute a minimum set of sources
covering the tree. Allow the whole deployed composition dictionary
even if a task-specific guard might have restricted it. A minimum
greater than one therefore proves that a single solution could
not have supplied this syntax under the measured grammar. A
minimum of one alone does not imply replay. The program must
also be among that source's complete specializations.

| Prepared eight-hour winner | Accepted | Checked | Still correct under stronger test | Gains over control |
|---|---:|---:|---:|---:|
| Whole earlier specialization | 30 | 1 | 0 | 0 |
| Recombination within one source | 12 | 12 | 12 | 0 |
| At least two different sources | 92 | 90 | 89 | 11 |

[Source covers](results/grammar-service/origins/origins.tsv) ·
[All four banks](results/grammar-service/origins/counts.tsv) ·
[Stronger checks](results/grammar-service/prepared/stress/overall.tsv)

All eleven gained checks need multiple sources. The minimum is
two for seven and three for four. **Five of these gains
need transitions first available after hour one** even holding
permissions fixed. But the eleven are just four recipes, numbered
68, 72, 76 and 124. All five new errors repeat earlier whole
programs, four on recipe 113 and one on 91. This benchmark
specifically excludes many repeated behaviors. It would be a
mistake to hard-code rejection of whole solutions on this evidence.

For example, on `o36913`, `disc00050` computes a sum with a zero
initial state. `disc01299` is a conditional expression with a
multiplication and length readings inside it. Neither name is
active at hour eight. Together the two bodies cover the transitions
for the answer to ordinary 124.

```lisp
(fold (* (length xs) (length xs)) (lambda (v0 v1) (+ v0 v1)) xs)
```

No call to either definition occurs in this program. It first
became expressible by the 1,030th checked solution with the final
permissions. The ordinary solver missed. Using the grammar saved
4,961,451 cells and passed the independent checks. This is a case
where **the learned representation of earlier work matters even
when the library does not deploy those definitions**.

The stronger test uses the paired question's other input
distribution and [790 further inputs](results/grammar-service/prepared/stress/inputs.tsv)
per expression. All 101,120 further teacher labels could be
generated. Across all returned answers, the original solver now
scores 963 / 129 and the prepared full grammar 970 / 134. All
eleven gains survive but four checked answers are lost instead
of two. Only accepted programs are eligible. The 62 underdetermined
and 44 residual fits with the prepared grammar remain misses.

## Would the ordinary policy test choose well?

I priced both prepared histories on the original
[guidance panels](results/grammar-service/trials/panels.tsv)
before enabling learning in the agenda. Each model has its own
24-task screen at one million and 64-task deployment comparison
at five million. The screen tasks are part of the larger block.
Here both are evaluated to completion, even after a rejection.
Apply the original dominance rule separately at each budget.
Use the disabled solver on releases that reject the change.

| Admission of eight-hour history | Models taking it | Checked / wrong | Gains / losses | Service saving after setup, M |
|---|---:|---:|---:|---:|
| Screen only | 3 | 979 / 117 | 5 / 2 | −22.68 |
| Screen and confirmation | 2 | 976 / 118 | 2 / 2 | −20.81 |
| Deployment only | 3 | 979 / 118 | 5 / 2 | −22.80 |

[Decisions and charges](results/grammar-service/trials/choices.tsv)

Confirmation accepts `o31981` and `l31981`. Each gains one check,
loses one and makes an extra error. It rejects `n31981` at the
screen even though the deployment comparison succeeds. Evaluating
both full panels of both policies for all eight models costs a
further 3.67B cells. The agenda may short-circuit provably losing
comparisons. This bill is for the diagnostic. The measured
validation policy did not reliably select the useful transfers.


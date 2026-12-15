# X5 from an empty library

[Findings](../v2_reflective_search.md) · [Index](contents.md) · [Protocol](protocol.md) · [Reproduction](README.md)

- [X5 recovers the reference set in the first hour](#x5-recovers-the-reference-set-in-the-first-hour)
- [Which changes survive an independent ten-hour run?](#which-changes-survive-an-independent-ten-hour-run)
- [Can a failure predict which problem to revisit?](#can-a-failure-predict-which-problem-to-revisit)
- [When is a repeated computation worth saving?](#when-is-a-repeated-computation-worth-saving)
- [What has to happen before a new definition can earn a return?](#what-has-to-happen-before-a-new-definition-can-earn-a-return)
- [Does an operation survive a change of context?](#does-an-operation-survive-a-change-of-context)
- [The three-pass coarsening test fails](#the-three-pass-coarsening-test-fails)

## X5 recovers the reference set in the first hour

The [plan's test](../plan_v2c.md#112-next-in-order) asks two different questions. Can the kernel recover the library starting with primitives and task data? Does further learning reduce work? I ran four ten-hour agendas on one collection, then a separate comparison on new compositions. The first collection is the primary experiment. The second tests changes developed during the first. Each learner receives 61 anonymous single-operation problems up front and 2,000 compositions. The 51 operations in `gates/library.sexp` form a recovery checklist. No implementation or name on that list initializes the learner. This tests recovery from a curriculum with direct examples of the desired functions. Discovery of that curriculum from downstream uses would be a stronger result.

Each subsequent search faces a six-way distinction. A program can be remembered as an answer, credited to its definition, considered during learning, deployed for composition only, admitted into general search, or made more or less likely by guidance. The first of these has the weakest requirements. For example, at hour ten the two position runs both have solutions for all 61 single-operation tasks. They expose only 23 and 25 of those root definitions, respectively, in either deployed grammar.

### Primary runs

`b` uses the ordinary kernel of the [X5 freeze](versions/x5). `t` also proposes relations between positions by order and degree. These proposals were developed after inspecting earlier failures. The same two orders are used in each condition. Each row compares a **fixed** workload of 480 tasks, including misses, at a 5M search budget per task. The two samples per expression have different length and value distributions. Each sample gives 32 demonstrations and has 200 further rows for judgment. No questions enter this score. “Library” includes both views without guidance. “Full” restores the entire model. Figures are checked / wrong. The last column is the change in full search plus verification **from hour one to hour ten**, in millions of cells. Positive means more expensive.

| Run | Recovered of 61 at 1h → 10h | Archived → active at 10h | Cold | Library 1h → 10h | Full 1h → 10h | Change M |
|---|---:|---:|---:|---:|---:|---:|
| [b1901](results/x5/b1901/trajectory.tsv) | 57 → 57 | 777 → 34 | 52 / 6 | 92 / 3 → 90 / 3 | 90 / 3 → 86 / 4 | +6.17 |
| [b2919](results/x5/b2919/trajectory.tsv) | 57 → 58 | 742 → 35 | 52 / 6 | 80 / 1 → 78 / 1 | 76 / 0 → 72 / 0 | +27.53 |
| [t1901](results/x5/t1901/trajectory.tsv) | 61 → 61 | 733 → 27 | 53 / 6 | 65 / 6 → 77 / 7 | 59 / 6 → 74 / 8 | −31.70 |
| [t2919](results/x5/t2919/trajectory.tsv) | 61 → 61 | 795 → 34 | 53 / 6 | 91 / 6 → 84 / 2 | 91 / 6 → 75 / 2 | +49.70 |

All four recovered the reference 51 in the first hour on both ordinary and wide checks. Both ordinary orders initially lacked ascending sort, descending sort, adjacent deduplication and distinct count. The second order later recovered adjacent deduplication. The extra proposals also operate at test time, which is why the cold rows differ. The archive counts include derived definitions, while the number of problems with remembered solutions after ten hours is 683, 633, 631 and 668 respectively.

**Further training failed the compounding test on this collection.** The one reduction in total work came with two additional wrong answers. Even on the common checked successes the hour-one to hour-ten search ratios were 0.80, 0.73, 0.75 and 0.80. All four full models solve more than cold at hour ten. The common-success ratios against cold are only 0.88, 0.24, 0.50 and 0.48. The gain comes from replacing a number of expensive failures. Measuring the success rate alone would have hidden this.

### How much overlap was there?

The original generator separated the written order of inputs. It missed equivalent tasks obtainable by exchanging the two input names. I detected this after the first-hour results. On the fixed fingerprint sample, 13 of 240 expressions match training after renaming and three more match validation. Those 16 contribute two tasks each. I retained the original results above and rescored the [first hour](results/x5/overlap-h1.txt) and [tenth hour](results/x5/overlap-h10.txt) after excluding them. A second cut also excludes matches with the earlier X4 battery.

| Run | Full 1h → 10h on 448 | Saved M vs cold at 10h | Full 1h → 10h on 424 | Saved M vs cold at 10h |
|---|---:|---:|---:|---:|
| b1901 | 61 / 3 → 59 / 4 | 49.78 | 53 / 3 → 51 / 4 | 36.84 |
| b2919 | 57 / 0 → 53 / 0 | 27.67 | 50 / 0 → 46 / 0 | 18.41 |
| t1901 | 42 / 5 → 52 / 7 | 11.67 | 36 / 5 → 47 / 7 | 14.58 |
| t2919 | 66 / 6 → 55 / 2 | 30.92 | 57 / 6 → 46 / 2 | 21.91 |

Cold checks 37 / 6 or 38 / 6 on the first cut and 33 / 6 or 34 / 6 on the second. For b1901 at ten hours, removing 32 cases reduces the net coverage advantage from 34 to 22. Gains survive, though their apparent size was inflated. The independent comparison screens both input orders during generation. Agreement on this finite frame is only a test for possible aliases.

### How many bits came from generic search?

**Starting from no written functions is different from
dispensing with a supplied search strategy.** The [standing
measure](../plan_v2c.md#11-experiments-and-a-staged-path)
asks about the latter. I checked the [first 36 ten-hour
learners](results/origins/first/studies.tsv)
at both endpoints. In the four primary runs the label `found`
covers 8,575 of 8,904 deployed bits at the end. Of those,
**307 were created in an abstraction job**. A further 117
were created in solve jobs that use a derived definition.
Moreover, several routes supply the outer structure of a
solution. Crediting all 8,575 to generic search would be wrong.

Here is a way to read the measurement without assuming how
every node arose. Count each deployed function once in the
union of the two views. Pay for the signature, the extension
bit and its body using only previously defined names. The
percentages below apply to that code at ten hours. The
columns give progressively broader credit.

| Study | Deployments | Bits | Plain leaf | Leaf or witness ancestry | Solve ancestry | Solve job |
|---|---:|---:|---:|---:|---:|---:|
| Primary | 130 | 8,904 | 4.7% | 10.9% | 91.5% | 92.9% |
| Replication | 382 | 28,913 | 5.9% | 9.2% | 89.8% | 92.6% |
| Crossed | 246 | 18,080 | 4.0% | 10.4% | 99.2% | 99.2% |
| Input selection | 87 | 7,092 | 6.2% | 12.3% | 93.9% | 95.9% |
| Function arguments | 115 | 8,012 | 5.0% | 10.9% | 51.6% | 64.8% |

* *Plain leaf* uses a plain solve with no learned dependency,
  no binder and a leaf-search winner. Allowing witness search
  to compose only such definitions adds zero deployed bits
  here, though it adds some in the archive.
* *Leaf or witness ancestry* allows both winners in any
  regime. Every dependency, recursively, must pass that test.
* *Solve ancestry* allows any route, including the solvers for
  folds, scans and tabulations, provided every ancestor also
  comes from a solve. The final column ignores ancestry.

The first definition excludes even generic lifting. The second
can include supplied structure within a winning route. The
[per-route data](results/origins/first/routes.tsv)
give root provenance. We cannot infer the exact share of bits
from unrestricted search at inner steps from these journals.
The old 2.5% included other kinds of operational entries
such as solvers and laws under a different code. A claim of
improvement by dividing one of these percentages by 2.5
would mix different denominators.

The distinction between retaining and deploying matters too.
For the function-argument learners the restrictive leaf share
of the archive is just 3,925 of 1,374,989 bits at hour ten.
The corresponding deployed numerator shrinks from 466 bits
to 398 as the total grows from 6,148 to 8,012. A drop in
this share need not indicate a weaker search. A successful
higher-order abstraction can cause exactly that change.

### Interruptions and cost

The [recovery records](protocol.md#resumption-during-the-primary-x5-runs) cover two interruptions. After a service restart, all four resumed from their own checksummed states. Two ordinary runs had a further interruption while I ran many version checks concurrently. I reduced concurrency and checked the committed prefixes before resuming. The clock is cumulative agenda work through the first complete job crossing each hour. Exact elapsed process time and peak memory over the interrupted portions are unavailable.

The four ten-hour ledgers charge 786.01B, 706.37B, 649.13B and 711.36B cells on the committed trajectories. One journal also preserved [142 discarded jobs](results/x5/b1901-repeat.txt) costing another 3.647B cells. Each replay produced the same decisions. Include that amount and the measured reloads in a lower bound on acquisition cost. The discarded final partial job and any unflushed work remain unknown. Savings on one 480-case service batch are orders of magnitude smaller.

### First attempts, repetition and compounding

Counting successes on the stream without distinguishing visits confounds learning how to solve a new problem with working longer on an old one. The [cohorts](results/x5/returns/cohorts.tsv) separate them. Every first attempt has 5M cells. Each claimed program is checked later on the wider distribution. The order within a stream is a seeded permutation. The batches have different problems, so use the fixed 480-case comparison above to test for a change of ability.

| Run | First-attempt successes by consecutive 500 | First checked / wrong | After revisits, checked / wrong | First visits / revisits, B cells |
|---|---|---:|---:|---:|
| b1901 | 87, 88, 91, 75 | 341 / 0 | 625 / 1 | 8.70 / 491.50 |
| b2919 | 76, 73, 66, 64 | 279 / 1 | 574 / 1 | 8.89 / 473.35 |
| t1901 | 59, 62, 62, 54 | 237 / 2 | 566 / 4 | 9.07 / 432.92 |
| t2919 | 79, 68, 66, 74 | 287 / 0 | 607 / 0 | 8.95 / 431.56 |

The last 500 cost more than the first 500 in each run. The additional solves are real but the price includes 4,354–4,559 extra attempts. [Exposure by depth](results/x5/returns/exposures.tsv) retains the mix within each batch. Other jobs including admission, guard fitting and abstraction are additional costs.

### What survived the omission tests?

For each active name I withdrew it and its transitive callers. No surviving result could call anything in that set. Count a strict improvement if the full model never worsens a case (checked above miss above wrong) and either improves a verdict or saves both total search and search on shared successes. Also require savings on the batch after verification. This diagnostic uses test outcomes only after learning. It did not select any of the names.

| Run | Name used in a checked answer, 1h → 10h | Strict and cheaper, 1h → 10h | At 10h with some gain / with some loss or new error | Entered since hour one / newly defined after hour one |
|---|---:|---:|---:|---:|
| b1901 | 27 → 29 | 6 → 4 | 30 / 29 | 4 / 3 |
| b2919 | 28 → 28 | 6 → 2 | 34 / 33 | 1 / 1 |
| t1901 | 19 → 20 | 2 → 10 | 14 / 9 | 2 / 0 |
| t2919 | 25 → 28 | 7 → 3 | 24 / 31 | 5 / 1 |

Five of 130 active name occurrences at ten hours were first defined after the first hour. **None of those five** met the strict test. Each made the batch costlier after verification. Most late entries were already in the archive. Most of the improvement in t1901 belongs to the changed use of earlier names. These comparisons include interactions with policy and competing searches. Marginal savings do not add. Consult [every withdrawal](results/x5/returns/margins.tsv) and the [counts](results/x5/returns/names.tsv).

Here the full and reduced models are already available at service time. Preparing a new vocabulary just for an omission has its own cost. Including that charge on the reduced side changes the number of positive cost comparisons at ten hours from 13 to 29 in t2919. It stays at six in b2919. That distinction matters when evaluating whether it is worth changing a live model.

### Which guidance paid?

At ten hours, applying all guidance to the admitted library reduced checked coverage in all four runs. Relative to keeping the library with both grammar views, the extra components lost 4, 6, 3 and 9 net checked answers and saved −21.14M, −20.02M, +15.82M and −22.94M cells after verification. The table gives individual removals from that full model. A positive saving means the component helped. These values are conditional on the others.

| Run | Vocabulary, Δ checked / saved M | Scope guards | Learned ordering | Inverses, equations and orientations |
|---|---:|---:|---:|---:|
| [b1901](results/x5/b1901-guidance/guidance.tsv) | 0 / 0 | 0 / −23.33 | 0 / +1.86 | −2 / −4.51 |
| [b2919](results/x5/b2919-guidance/guidance.tsv) | −3 / −27.38 | +1 / −22.36 | 0 / +1.86 | 0 / 0 |
| [t1901](results/x5/t1901-guidance/guidance.tsv) | 0 / 0 | +1 / −6.28 | 0 / +0.77 | +3 / +5.73 |
| [t2919](results/x5/t2919-guidance/guidance.tsv) | −8 / −26.46 | −1 / −3.33 | +1 / +1.50 | 0 / 0 |

The two deployed vocabularies at this point are on order 2919. For b2919 the vocabulary also prevented one error. For t2919 it prevented none. Small net changes can hide a substantial change in which cases get solved. For instance in t1901 the guards gained seven checked results and lost six. Comparing the position arm against ordinary learning at ten hours, the full model costs an extra 79.07M and 4.55M for the two seeds. It loses twelve net checked solves in one order and gains three in the other. Recovering sort did not guarantee that routines for ordering would be useful throughout a new curriculum.

### Would the full investment pay back?

The [paired account](results/x5/returns/returns.tsv) includes known discarded jobs, reloads and one restoration for service. At ten hours the estimated savings per 480-case batch over cold are 100.87M, 42.49M, 22.79M and 38.93M. Approximate 95% intervals from 10,000 paired resamples of the **240 expressions**, keeping both observations together, are [27.18, 178.03], [−40.79, 127.06], [−31.07, 77.73] and [−51.42, 130.35] million. They measure sensitivity to this mix of expressions. They cannot establish stability across training seeds.

Even treating each point estimate as stable would require **7,829, 16,626, 28,480 and 18,275 batches** respectively. Only b1901 has both a positive lower endpoint and no net increase in mistakes or decrease in coverage relative to cold. Its first-hour model would require 1,464 batches by the same rule. These are arithmetic projections under a stationary distribution of new requests, with no additional learning, exact-answer cache or service overhead. The experiments do not demonstrate such a return. In particular the time series does not justify running indefinitely just because individual discoveries recur.

## Which changes survive an independent ten-hour run?

**The combined change holds up better than simply running longer.** In the [comparison chosen in advance](protocol.md#independent-ten-hour-architecture-comparison-frozen-on-13-december), p versus b, the p learner correctly answered 20 more service questions on order 4057 and nine more on 5581 at ten hours. Search plus verification **fell by 114.20M and 110.43M cells**. On questions both methods got right the ratios of original work to new work are 1.86 and 2.36. The baseline also spent 126.67B and 247.36B more training cells respectively. All arms had the same time target and per-question cap. A cell is a proxy and the learners differ substantially in cells per hour.

[This split](protocol.md#independent-expression-split) has fresh compositions and checks, screened in both input orders, and two new training orders. There are still direct example problems for the catalog operations. Each learner starts empty. The primary comparison changes packing, scope, admission, and the definitions used to acquire new solutions together. The other contrasts remove or change parts of that combination. Here, **roots** means definitions without library dependencies. The [six policies](replica.py) use different rules for deciding which names enter general enumeration or a separate search composing existing definitions.

| Model | Learning and deployment |
|---|---|
| b | Ordinary acquisition and admission by a sweep |
| c | Packed search with a separate composition allowance, roots during acquisition, admission to composition only |
| s | Packed search, composition first at admission with general use also available, ordinary acquisition |
| p | As s with roots during acquisition |
| t | As p plus both position proposals |
| q | As t with a final price check at the service allowance |

### What was available by hour ten?

All twelve [endpoints](results/replica/overview/endpoints.tsv) recovered **51 of 51** pinned operations on the wider check already at hour one. The same answers cover 57 of the expanded set of 61 for b, c, s and p. Both t and q covered all 61. This recovery measures the solution archive. The table distinguishes it from the much smaller set of deployed definitions, including those acquired from tasks beyond the catalog. The checked / wrong columns are the complete 480-case batch, including both samples of every expression. Cold service gives 34 / 3, or 35 / 3 with position proposals. Positive savings in the last column mean cheaper service at hour ten **relative to hour one**, excluding learning.

| Run | Training B | Archive / deployed | Deployed from stream | Library 1h → 10h | Full 1h → 10h | Saved M |
|---|---:|---:|---:|---:|---:|---:|
| [b4057](results/replica/b4057/trajectory.tsv) | 601.50 | 673 / 23 | 6 | 37 / 3 → 50 / 2 | 37 / 3 → 49 / 2 | 20.76 |
| [b5581](results/replica/b5581/trajectory.tsv) | 578.08 | 666 / 36 | 4 | 78 / 3 → 85 / 5 | 76 / 3 → 84 / 3 | −25.87 |
| [c4057](results/replica/c4057/trajectory.tsv) | 538.02 | 840 / 24 | 3 | 62 / 5 → 66 / 5 | 62 / 5 → 66 / 5 | 18.94 |
| [c5581](results/replica/c5581/trajectory.tsv) | 548.49 | 879 / 35 | 4 | 88 / 3 → 87 / 3 | 88 / 3 → 87 / 3 | −2.22 |
| [s4057](results/replica/s4057/trajectory.tsv) | 473.96 | 754 / 34 | 6 | 67 / 4 → 66 / 4 | 65 / 3 → 67 / 4 | 1.38 |
| [s5581](results/replica/s5581/trajectory.tsv) | 509.44 | 757 / 44 | 10 | 101 / 7 → 101 / 7 | 96 / 5 → 96 / 5 | 0.00 |
| [p4057](results/replica/p4057/trajectory.tsv) | 474.83 | 849 / 34 | 7 | 68 / 4 → 68 / 4 | 69 / 2 → 69 / 2 | 0.00 |
| [p5581](results/replica/p5581/trajectory.tsv) | 330.72 | 906 / 37 | 3 | 87 / 3 → 91 / 4 | 87 / 3 → 93 / 1 | 31.20 |
| [t4057](results/replica/t4057/trajectory.tsv) | 355.95 | 935 / 24 | 1 | 62 / 6 → 62 / 6 | 64 / 6 → 61 / 6 | 22.76 |
| [t5581](results/replica/t5581/trajectory.tsv) | 642.67 | 954 / 33 | 2 | 83 / 5 → 83 / 5 | 81 / 4 → 81 / 4 | 0.49 |
| [q4057](results/replica/q4057/trajectory.tsv) | 453.78 | 937 / 25 | 2 | 62 / 6 → 62 / 7 | 63 / 6 → 63 / 7 | 0.60 |
| [q5581](results/replica/q5581/trajectory.tsv) | 685.17 | 956 / 33 | 2 | 83 / 5 → 83 / 5 | 83 / 5 → 83 / 5 | 0.00 |

The [paired returns](results/replica/returns/returns.tsv) include 10,000 bootstrap resamples of expressions with their two samples kept together. The 95% intervals for service savings of p over b are **[42.97M, 188.82M]** and **[30.08M, 190.99M]**. There were 33 gains for 13 losses and 30 for 21, respectively. The corresponding net solve intervals are [3, 37] and [−9, 27]. These intervals describe uncertainty over service questions conditional on these learners. The two orders alone do not settle variation across curricula. Against cold service, p4057 saves 134.40M per batch, yet **shared successes cost more** with a ratio of 0.45. For p5581 these figures are 259.15M and 1.21. For either learner, even if its advantage persisted, recovering the known investment would take roughly 3,533 and 1,277 batches respectively.

The smaller contrasts give little reason to attribute all this to roots, or to more permissive admission. Replacing c by p changed savings by −3.70M and +7.64M, replacing s by p by −4.76M and −29.44M. The position proposals recovered the last four functions but t lost eight and twelve service successes relative to p. Extra confirmation in q regained two on each order. These are joint effects of training and use. The cost intervals include zero for all eight of these secondary contrasts.

### Which names earned their place?

[Each active definition was removed](results/replica/returns/margins.tsv) at hour one and at hour ten, along with callers depending on it. Each omission re-runs the solver. A change can be caused by a new price, a different search order or a rebuilt vocabulary. The tests concern service, so the list of ablations includes the deployed support of the two grammars. The much larger inactive archive stays available for other purposes in the learner. There is no claim here about retraining without each archived discovery.

Of [382 deployments across runs](results/replica/overview/names.tsv) at hour ten, 323 occurred in a checked service program. Keeping 145 of the 382 improved at least one verdict without worsening any, or left all verdicts unchanged and saved search on both common successes and the complete batch. Only 129 additionally saved search plus verification and were used directly. For 206 there was at least one loss of a solve or a newly wrong answer. Just 29 deployments were absent at hour one and ten were actually **born after hour one**. Among those ten, six were used directly, three saved cells overall and one met all three conditions above. [Its omission](results/replica/b4057/h10/ablations.tsv), `disc00417` in b4057, cost two solves and 12.85M cells. Summing omission effects would count overlapping changes more than once.

Guidance changed the balance in both directions. Across all twelve final models, adding it to the same deployed support gained 24 solves, lost 29 and cost an extra 114.91M. At [p4057](results/replica/p4057-guidance/guidance.tsv) the scope guards contribute five net solves conditional on the other components, for an extra 12.53M. At [p5581](results/replica/p5581-guidance/guidance.tsv) restoring the vocabulary costs three net solves and 9.17M but removes two wrong answers. The equation, inversion and orientation component contributes four net solves there while saving 15.63M. One component's margin depends on what else is enabled. This matters if a new policy is proposed as a replacement for a general search strategy.

### How much did the next nine hours buy?

The [hourly totals](results/replica/overview/hours.tsv) count twelve model decisions on each question. These are descriptive sums over a repeated workload. At hours one, two, three and ten the checked / wrong totals are 871 / 48, 902 / 50, 905 / 47 and 899 / 47. The learners spent another 5.20T cells between the first and last observations. The saving on one service batch per learner was 68.04M. Only t5581 cleared both the positive lower endpoint on cost and the point checks on coverage and errors for this change. It saved 492,430 cells without changing any verdict. At that rate the additional learning would take over **one million batches** to recover. In p4057 all ten hourly service charges were identical. In p5581 the improvement was already present at hour two.

Where did that time go? Count each [attempt on a stream problem](results/replica/overview/visits.tsv) in order, crediting the first creation of a name with its eventual presence in either service grammar. A checked result here passes the extra wide training check. The learner has a finite counterexample supplier, unlike the service evaluation.

| Visit | Jobs | Cells B | Checked | Wrong | New deployments by original visit |
|---|---:|---:|---:|---:|---:|
| First | 24,000 | 97.16 | 5,059 | 42 | 41 |
| Second | 18,899 | 338.37 | 2,328 | 13 | 5 |
| Third | 16,558 | 1,282.83 | 663 | 17 | 2 |
| Fourth | 13,001 | 3,154.98 | 358 | 7 | 2 |
| Fifth | 2,251 | 557.39 | 5 | 0 | 0 |

Harder cases survive longer, so the table describes the schedule. Estimating a causal effect of extra work would require a separate intervention. There were 6,105 encounters with the same mode and rows as before. None also had the same cap. In particular the last two visits cost 3.71T cells for 363 more checked answers and two deployed definitions. A retry policy has to improve both the chance of finishing a problem and the value of the resulting definition.

### What happened between 87 and 93?

At p5581 the composition grammar lost `disc00029`, the solution of the absolute value task. General enumeration gained `disc00044`, the solution for the last element. The latter definition was already available for composition. Could the changes be reproduced holding the stored functions fixed?

I [crossed](roles.py) the two access changes on each archive, preserving original definition order and dependency closure. When a vocabulary is present, I rebuild it with the original seed for the resulting names. The [receipts](results/replica/roles/comparison.tsv) also include ablations of all guidance and of vocabulary alone. The four comparisons without guidance replay identically between the two archives on all 480 service and 192 validation cases. This includes every program and deterministic charge. The original endpoint controls also match the earlier run.

| General use of `last` | Compose with `abs` | Unguided checked / wrong | Later guidance without words | Later full | Paid M, full | Rebuild M | Validation, full |
|---|---|---:|---:|---:|---:|---:|---:|
| No | Yes | 87 / 3 | 88 / 2 | 86 / 1 | 2,006.48 | 8.21 | 56 / 3 |
| No | No | 86 / 3 | 87 / 2 | 85 / 0 | 2,017.16 | 7.52 | 54 / 3 |
| Yes | Yes | 92 / 4 | 97 / 3 | 94 / 1 | 1,982.07 | 8.21 | 61 / 3 |
| Yes | No | 91 / 4 | 96 / 3 | 93 / 1 | 1,984.82 | 7.52 | 61 / 3 |

Within the last two rows the validation **counts** tie. Removing `abs` loses one service success. Holding that removal fixed, opening general search to `last` gains eight service successes, loses none, adds one error and saves 32.34M. All eight gained programs [actually use the name](results/replica/roles/transfer-h10-h10-h10-full.tsv). For example, `transfer-00152` uses an element reader together with subtraction and a second learned call. An unchanged archive already contained the means. The new placement supplied the combination. This is a retrospective explanation of this model's behavior. It cannot license picking the best cell of this table on a fresh order.

### A failure during collection

In `t4057` the learner exhausted its 12,000 MiB dynamic space during collection after job 6,761. The [last good checkpoint](results/replica/t4057-recovery.tar.xz) had charged 289,480,382,220 cells over 25,027.55 seconds. The first process occupied 25,201.72 seconds and reached 12,481,488 KiB resident. I continued under the **same training identity** with 36,000 MiB. Reload cost 14,779,985 cells and 3.128 seconds. [Recovery](recovery.py) verified the exact journal prefix. No completed job had to be repeated. The uncommitted work within the failed job is unknown and excluded from the quoted ledger.

[The replays](results/replica/pressure/pressure.tsv) distinguish this failure from a job that always needs a larger heap. In a fresh process, job 6,762 finished at both limits. I replayed the entire interval from hour six through that job on the small heap. All 107 jobs agreed on every deterministic event field in the ordinary runner and both versions of [a paired driver](pressure-replay.lisp).

| Replay | CPU s | Peak resident KiB | Largest dynamic usage after a job, bytes |
|---|---:|---:|---:|
| One job, 12,000 MiB | 85.32 | 9,600,236 | 6,701,103,072 |
| One job, 36,000 MiB | 81.02 | 9,078,924 | 967,565,328 |
| Ordinary continuation from hour six | 3,550.37 | 8,806,692 | 6,473,270,224 |
| Paired control | 3,532.72 | 8,810,344 | 6,472,577,088 |
| Additional collection above 20% of dynamic space | 3,516.55 | 9,563,036 | 2,455,660,544 |

The added rule fired twice and spent 2.15 CPU seconds on collection. It left less memory occupied between jobs while raising peak resident size by 8.5%. Neither short continuation reproduced the original failure. I retained the ordinary collector and the explicit heap option for restart. A fixed amount of memory per search remains unproved.

## Can a failure predict which problem to revisit?

Each unsuccessful visit to an open problem leaves measurements. How often did the search encounter a conflict? How many rows did it need to separate alternatives? How many links were built and how often were they traversed? The [protocol](protocol.md#choosing-which-failed-problem-to-revisit) asks whether a coarse description of those observations predicts the return on the next attempt. This is a use for a failed derivation even where **no** negative answer can safely be reused.

### Ordering the work already observed

For each independent learner and visit number I took consecutive groups of 128 actual retries, including the last partial group. To rank a group, the [forecaster](forecast.py) sees only the earlier groups' admission results and each current problem's previous attempt. The first group is always in the original order. It uses no problem identity as a predictive feature. The check on the wider input sample plays no role until scoring.

The comparison includes a common rate, a mixture using only status, search regime, row counts and three charges, and the full mixture which adds conflict and composition traces. All use the same Beta(½,½) update in each class. Measured quantities are grouped by bit length. Every partition's weight changes by the probability it assigned to each actual result before updating its counts. A common rate starts with half the mass. The tie order is the original one.

Each [row below](results/replica/returns/forecast/totals.tsv) sums across six independent learners on the same task order. Stop each group's replay at the last whole job that fits in the indicated fraction of that group's **actual** work. Finish is the mean fraction of group work elapsed at a checked completion, so lower is better. Bits is mean log loss on the learner's admission outcomes. The total available at the end is identical across rankings.

| Order | Ranking | First quarter, checked / wrong | First half, checked / wrong | Finish | Bits |
|---|---|---:|---:|---:|---:|
| 4057 | Original | 403 / 4 | 799 / 6 | 51.4% | 0.39857 |
| 4057 | Basic | 415 / 3 | 805 / 6 | 50.8% | 0.39889 |
| 4057 | With search traces | 503 / 4 | 983 / 5 | 44.5% | 0.39864 |
| 5581 | Original | 436 / 3 | 862 / 12 | 49.5% | 0.39901 |
| 5581 | Basic | 454 / 3 | 873 / 12 | 48.7% | 0.39883 |
| 5581 | With search traces | 539 / 2 | 1,002 / 7 | 44.6% | 0.39905 |

A uniform random permutation puts the average completion at 50.1% in both orders. The full trace [ranked more checked completions](results/replica/returns/forecast/blocks.tsv) within half the work in all twelve learners. After the initial groups, the counts of blocks gaining, losing and tying at half work were 92, 29 and 61 on 4057, then 97, 41 and 53 on 5581. Most of the difference came on second attempts. The admission probabilities themselves showed no improvement in log loss. Very small shifts can order competing tasks despite poor absolute predictions.

These 50,709 attempts actually cost 5.33 trillion cells. Reordering those receipts does not save any of them. It also keeps the old dictionaries and prices, ignores the work of forecasting and acts as if future problems from the group were already available. That is enough reason to try a live learner and insufficient reason to deploy the change.

### Changing the queue during learning

The [online learner](../../v2/retries.lisp) sees only the available failures. There is one predictor per visit number. It scores an open problem by the preceding unsuccessful search and updates only after seeing the next result. A separate ledger charges for features, fitting, ranking and sorting, then joins the ordinary job bill. This preserves the cost attributed to each search method. The queue still gives priority to fewer attempts, preserves catalog slots and breaks remaining ties with the original shuffle. No prediction suppresses an attempt, authorizes a candidate or grants extra cells.

[Independent reconstruction](retry-order.py) checks each cohort against the journals. The [continuation test](rank-resume.py) starts a fresh process after job 370 with a fitted predictor. It reproduces every deterministic event through job 490 and the final state. For the actual test I used a [new stream](results/forecast/frames.txt) and new orders, with and without the optional pair of transport and relational search. Each of the eight learners begins with an empty library.


### Is an early admission a useful admission?

I crossed the mixed order with ranking and two choices of solver. In both cases the acquisition policy tries dependency-free definitions first. The second solver also uses the two kinds of position search. The [live receipts](results/forecast/live/choices.tsv) rule out a weak intervention. In 586 ranked groups, 7,407 of 8,039 selected slots went to problems outside the corresponding unranked prefix of the current open population. This comparison uses each ranked learner's own history. A separate unranked learner will encounter a different population later.

An early check of the replay script failed at position 17 of cohort 129 on ranked order 20477. Problems 485 and 1370 had the same printed probability. The script and the solver used different floating point summation and initial log weight offsets. Matching the sequential unnormalized sums and the original log weights in the **checker** reproduced the recorded order. No tie or prediction in the learner was changed. Replay now checks all 1,171 ranked and unranked queues exactly.

The table pairs the first completed jobs reaching each cost boundary. Entries sum over four runs per ordering. The first two training columns count correct [stream solutions](results/forecast/live/training.tsv) acquired on a first try or on a retry. The third gives training errors across both. Each service comparison applies both resulting models to **the same** 480 tasks, with guidance. The last column is positive for cheaper service with ranking.

| Cells per run | First try, plain → ranked | Retry, plain → ranked | Wrong, plain → ranked | Service checked / wrong, plain → ranked | Service gains / losses | Saved M |
|---|---:|---:|---:|---:|---:|---:|
| 15B | 733 → 775 | 119 → 133 | 2 → 1 | 206 / 32 → 206 / 32 | 0 / 0 | −0.04 |
| 30B | 1,487 → 1,529 | 297 → 363 | 6 → 5 | 216 / 34 → 203 / 31 | 1 / 14 | −75.45 |
| 60B | 1,725 → 1,719 | 849 → 868 | 9 → 9 | 211 / 33 → 209 / 33 | 9 / 11 | −3.96 |
| 90B | 1,725 → 1,719 | 920 → 963 | 10 → 9 | 214 / 33 → 207 / 33 | 8 / 15 | −34.75 |

Ordering retries changed how many [other problems were seen](results/forecast/live/population.tsv) by the boundary. At 15B there were 3,185 versus 3,432 distinct first visits. By 60B both sides had seen all 8,000. At 90B the differences in checked stream solutions by pair were −24, +23, +13 and +25. These totals hide 147 gains and 110 losses. The corresponding counts of deployed stream definitions were 4 → 3, 1 → 2, 0 → 0, 1 → 0. The [full service changes](results/forecast/live/paired.tsv) were +1, −7, −1 and zero. On the ordinary sample, coverage went from 110 / 20 to 108 / 21. On the shifted sample it went from 104 / 13 to 99 / 12. [Excluding both presentations of a possible earlier match](results/forecast/live/by-group.tsv) gives 210 / 29 to 204 / 29 overall.

Ranking charged 121.37M cells inside 360.116B against 360.180B without ranking. The extra serialized state was 82,828 to 85,305 bytes per model. [CPU time](results/forecast/live/process.tsv) across the four training processes was about 13,782 seconds with ranking versus 14,071 without, with peaks up to 3,030,520 versus 2,459,940 KiB resident. The small timing difference on a shared machine is descriptive. The reason to keep `--rank-retries` off by default is the poor transfer of the extra training answers even when forecasting itself is cheap. A better ranking target would have to predict the **later use** of an answer.

## When is a repeated computation worth saving?

Many library bodies call another learned function. Two different proposed
programs can make the same internal call even if their outer calls and
results differ. [One experiment](results/sharing/totals.tsv)
asked whether keeping just such answers would pay. It uses the 192
validation questions available to the learner at 90 billion cells in
`plain-20477`. These are familiar questions. Each gets an independent
packed search with 1.25 million cells. These counts describe proposed
programs that pass or fail the validation checks, before admission by
the ordinary solver.

| Ground names in scope | Checked / wrong without sharing | Repeated calls / lookups, millions | Work avoided inside other entries, M | Work avoided overall, M | Table charge, M |
|---|---:|---:|---:|---:|---:|
| Active 28 | 29 / 3 | 1.59 / 10.58 | 6.80 | 25.64 | 76.29 |
| Dependency-free 60 | 51 / 4 | 1.39 / 10.45 | 0 | 17.46 | 68.71 |
| Archive 737 | 7 / 0 | 5.67 / 18.34 | 48.54 | 53.66 | 107.10 |

The table uses a simulation that charges the original executions and
keeps a separate account for the savings. A hit skips all descendant
calls. A program gets no credit twice for the same work. There is one
key space per compiled closure and search. The key includes the ground
arguments. Only a successful, pure computation can populate the table.
An actual hit still consumes the original execution fuel. An entry that
might multiply large integers must also have enough fuel for its original
invocation. Merely covering the operator count could bypass the product
guard. [Direct checks](sharing-fuel.lisp) include a
caller with less fuel, a nested product, faults and energy tracing.

**No paid variant gained a single checked answer in any of the three
scopes.** Some gave up one. The cheaper key uses identity for vectors.
One variant of that key, `110`, also uses the work count as a fuel bound
where the transitive call graph permits it. On the whole archive the
estimated saving after charges was 34.20 million cells. The cap turned
nearly all of that into more search. Candidate count grew from 5.81 to
6.38 million and actual work fell by just 20,324 cells out of 233,225,109.
Recorded CPU time went from 12.0 to 116.8 seconds. These are descriptive
timings on a shared machine. Even the smaller change of using the work
bound and only storing nested calls with structural keys (`011`) took
15.4 seconds and saved 206,452 cells. The kernel retains the existing
bank and problem memo. The internal table stays in the experiment.

## What has to happen before a new definition can earn a return?

[Eight further ten-hour runs](x5-releases.md) cross transport with solving for missing calls on a new set of compositions. Every early model saved work and solved more than cold. Between hours one and ten the learners spent a further 3.71 trillion cells to gain one net check, with 18 wrong at either release and 29.73M **higher** service cost across all eight. Only two of 854 newly archived definitions appeared in a vote to place them. Neither won. Most votes concerned giving existing names a second role. No active name or role changed. All eight unguided models returned the same programs at the same price.

That is a reason to study how a definition reaches a vote, and also to test service and training separately. Turning on the relation solver on two releases trained with it and transport gained ten and three net checks and saved work. Using it in training as well as service against otherwise matched learners lost two and gained eleven checks and introduced errors in both orders. A solver can make good use of what the learner found while making it harder to train a reliable model.

[Four more ten-hour runs](x5-releases.md#when-a-local-change-alters-the-learned-dictionary) follow a change to local input selection from the first training example to service. On the same deployed models the entire trace route added at most one check at ten hours. Changing training as well lost 24 net checks in one order and gained eleven in the other. One recurring gain and one recurring error account for the isolated effect of choosing inputs across all 48 comparisons. Two of 304 later definitions won places. Neither was called by a checked answer.

### Learning new arguments and opening old calls

[Eight learners on a harder function sample](x5-releases.md#when-can-an-old-operation-take-a-new-function-as-an-argument) recover 51/51 reference operations and 61/61 catalog functions in the first hour. Later service on the same tasks is cheaper in aggregate. Checked / wrong goes from 950 / 115 to 959 / 110. Across 128 recipes paired over both input laws, both orders and all learners, **114.88M cells saved** includes 99.00M saved on shared successes. The 95% resampling interval for savings is positive, but the interval for additional checks spans zero. At matched 30B and 240B work the saving is less certain and there are two extra errors. The incremental 3.43T cells for training need 29,823 repetitions of the pooled workload to recover at the observed rate.

This is evidence for a limited form of the time trend in X5. The best coverage at ten hours is from opening calls without inferring new parameters. Only one inferred operator ever gets an active place on an hourly release. The [first omission](results/functions-x5/first-use/tables/first.tsv) recovers all six of its checked answers by other means. The final full services have no wake banks. The gain cannot be credited to all components of the proposed loop.

### When the archived code can be useful without a name

[A learned grammar](learned-grammars.md) reuses parts of solved programs under the permissions of the current library. A local search can then combine them in ways absent from any individual answer. Independent enumeration caught a defect in the renaming of closures. Measuring retries caught a hidden second allowance. Both are fixed. On eight releases of the first function study, the prepared grammar from eight hours changes 976 checked and 116 wrong into **985 checked and 119 wrong**, at an additional 37.93M cells including installation. All eleven gains need parts of more than one earlier solution. Five require material from after hour one. The eleven concern four recipes. All five added errors replay a complete earlier program.

The usual two validation stages together would have taken two of the eight installations, breaking even on checks, adding two errors and spending 20.81M extra after installation on transfer. Charging for the selection makes the comparison worse. Learning such a grammar is now an explicit experiment in the agenda. It can withdraw one, and reconstruct it from its exact prefix after restart.

### The value of a definition inside another program

[Making a helper private](x5-releases.md#is-a-good-dependency-a-good-search-choice)
lets us reinstate its callers after an omission while keeping
the helper out of direct search. This recovers 45 checked
answers and loses 32 across 50 placements. Thirty-nine of
the gains use a restored caller. Applying privacy to every
dependency in the full dictionaries loses 69 net answers,
adds nine errors and spends 253.96M more. The kernel can
perform this intervention. It has no blanket hiding rule.

## Does an operation survive a change of context?

A hard test of compounding is to supply something worth reusing. In this [matched experiment](recurrence.py) the counts of each individual operation are identical across two curricula. **Which operations occur together** is different. World A and world B each have twelve characteristic pairs, placed in otherwise matched expressions. The initial catalog, 192 validation questions and 240 transfer questions with two distributions are common. A direct curriculum includes each bare pair once among its eight appearances. An indirect curriculum always embeds it in a larger problem. The training algorithm sees examples. The recipe and family labels are for evaluation only.

On each transfer problem compare the learner exposed to its family with the learner exposed to the other one. Each aggregate uses two learners and exactly one prediction per question. This arrangement diagnoses transfer conditional on exposure. It would require knowing the family to deploy the matched learner in advance. [Exposure totals](results/recurrence/cycle/exposure.tsv) include costs and both input samples. The table uses full guidance, checked / wrong on 480 questions.

| Exposure | Order | Common first pass | Second, other family | Second, own family | Own gains / losses vs other | Saved vs other |
|---|---:|---:|---:|---:|---:|---:|
| Direct | 2633 | 14 / 7 | 59 / 5 | 71 / 5 | 35 / 23 | 58.88M |
| Direct | 4567 | 91 / 8 | 89 / 6 | 99 / 5 | 16 / 6 | 24.05M |
| Indirect | 2633 | 14 / 7 | 63 / 11 | 61 / 8 | 31 / 33 | 3.48M |
| Indirect | 4567 | 91 / 8 | 88 / 6 | 90 / 7 | 3 / 1 | −0.92M |

The [second pass](results/recurrence/cycle/training.tsv) cost between 3.91B and 8.44B per learner. All four learners in order 2633 improved substantially beyond the first pass. **Every deployed definition in those four was already archived after pass one.** The later opportunities to nominate and price older definitions are a competing explanation. The common first-pass score itself changes by 77 checked answers between orders.

An [offline test](bare-pairs.lisp) checks the 24 pairs independently on ordinary and shifted data, 200 rows each. It can recognize a complete entry, a part, or a computation on a shared input subexpression. These finite tests are distinct from the training acceptance criteria. No such behavior appeared on pass one. Within the exposed family, [44 of 48](results/recurrence/cycle/pairs.tsv) direct opportunities produced a matching named function. Only four were deployed, all in A in order 4567. Each figured in a checked answer which failed after its removal. In the indirect case 40 of 48 were represented somewhere in a program. **None became a matching name.** The structure that might be reused is often there, yet the recognition, nomination and activation decisions lose it.

### The counterfactual for four apparently useful definitions

The direct A learner in order 4567 had deployed the four paired functions and one other answer from the second pass. I tested all four combinations of retaining these groups on its final dictionary. This holds fixed the later decisions on the older definitions. The [group removal](results/recurrence/restrict/summary.tsv) closes over callers and uses the original scorer. The individual case agrees with the recorded omission, including programs and charges. This is a follow-up to an observed pattern.

| New definitions retained | Checked / wrong | Checked on A's 240 | Changes vs neither | Paid with review |
|---|---:|---:|---:|---:|
| Neither group | 103 / 5 | 54 | — | 1,966.09M |
| Other answer only | 96 / 5 | 48 | +1 / −8 | 1,970.67M |
| Four pairs only | 99 / 5 | 55 | +4 / −8 | 1,945.40M |
| Both | 99 / 5 | 55 | +4 / −8 | 1,947.91M |

The [interaction](results/recurrence/interaction.tsv) matters. Adding the four pairs when the fifth name was already available gained nine and lost six. All nine gains used a pair. Adding those four to the older names alone gained four and lost eight. The fifth name has zero effect on coverage in the final dictionary, although adding it alone cost seven net solves. Individual removals in the final dictionary are poor predictors of a cohort's utility. The paired calls bought real savings and sometimes solved the right problem. Their introduction also changed the competition for other problems.

### Can the kernel name a recurring computation it was never asked for?

The [matched curricula](recurrence.py) distinguish learning a pair as the answer to a whole problem from recognizing it inside other answers. On the indirect curricula, 40 of 48 own-family pairs had some evidence in an archived program or context. None had a name the solver could call. Requiring a two-operation section with one argument to recover seven nodes in unit prices takes **eight** tasks at one node saved per use. The code of the call and the code of the definition give a different price.

I compared the original condition, up to eight additional proposals showing net savings in the encoded corpus, and up to eight with call-site savings even before they can pay for the definition. All proposals still pass through the existing approval experiments. One checked use can be replaced by a different program after removing its definition. In the table, **needed** means the original solve was lost in a full rerun without that name. The counts cover the 48 possible own pairs per condition, not all deployed names. Necessity is conditional on the search policy and budget.

| Exposure | Proposals | Named | In use | Needed names | Uses lost on removal | Own vs other, order 2633 | Own vs other, order 4567 |
|---|---|---:|---:|---:|---:|---:|---:|
| Direct | [Original](results/recurrence/cycle/pairs.tsv) | 44 | 4 | 4 | 10 | 71/5 vs 59/5 | 99/5 vs 89/6 |
| Direct | [Positive net](results/recurrence/bitcut/pairs.tsv) | 44 | 4 | 4 | 10 | 71/5 vs 59/5 | 99/5 vs 89/6 |
| Direct | [Positive site](results/recurrence/sitecut/pairs.tsv) | 44 | 2 | 2 | 9 | 70/5 vs 52/5 | 99/5 vs 90/6 |
| Indirect | Original | 0 | 0 | 0 | 0 | 61/8 vs 63/11 | 90/7 vs 88/6 |
| Indirect | Positive net | 17 | 2 | 0 | 0 | 65/8 vs 62/9 | 92/5 vs 88/6 |
| Indirect | Positive site | 39 | 4 | 3 | 7 | 67/6 vs 53/4 | 104/5 vs 93/6 |

All seven losses from the four indirect names occurred on new uses of the same pair. The two accessed under the net criterion had eight calls, all recoverable. With site pricing the [indirect own treatment](results/recurrence/sitecut/exposure.tsv) gained 42 and lost 28 relative to the opposite family in order 2633, with two more wrong. In order 4567 it gained 17 and lost six, with one fewer wrong. The indirect second passes together cost 18.44B in the original, 16.81B under net pricing and 18.91B under site pricing. Different downstream decisions make the overall cost variable. In the direct condition site proposals displaced some of the useful names. The seven losses establish a specific use of an internally identified computation. They do not account for the overall difference between curricula.

These are exploratory results from the frozen [net](versions/cycle-indirectA-bitcut) and [site](versions/cycle-indirectA-sitecut) versions. They reconstruct the expanded syntax exactly and price a call. The [integrated extractor](../../v2/sections.lisp) goes further. It traverses only strict callers above a cut, takes a path to one occurrence, compiles a fresh definition in an isolated kernel and executes the **whole program containing the new call**. A site has to save bits at the new width and pass the archived training observations. At most one site per solved task counts towards support. Positive net further charges the typed definition and the width change on the entire corpus. Prices for different overlapping proposals are separate counterfactuals. They cannot be added.

### Do the recurring computations matter on another curriculum?

I tried the integrated extractor on four fresh curricula, excluding the earlier families on both input orders, with two other seeds. The [24 checkpoints and comparisons](results/recurrence/confirm) keep the same 480 scored tasks. Each task belongs to one of the two families. “Own” selects that family's trained model and “other” selects the opposite one. Each column below covers 48 eligible pairs across orders and families. “Lost” counts checked answers that disappear on omitting the named pair. The last two columns give checked / wrong, first own then other.

| Training | Pricing | Named | Active | Calls | Lost | Of those on that pair | 10193 | 12409 |
|---|---|---:|---:|---:|---:|---:|---|---|
| Direct | [Off](results/recurrence/same2/pairs.tsv) | 32 | 3 | 14 | 5 | 5 | 69/5 vs 72/8 | 16/3 vs 15/4 |
| Direct | [Net](results/recurrence/price2/pairs.tsv) | 32 | 3 | 14 | 5 | 5 | 69/5 vs 72/8 | 16/3 vs 15/4 |
| Direct | [Site](results/recurrence/local2/pairs.tsv) | 32 | 4 | 19 | 6 | 5 | 72/6 vs 72/7 | 16/3 vs 15/4 |
| Indirect | Off | 0 | 0 | 0 | 0 | 0 | 54/5 vs 63/6 | 15/4 vs 11/3 |
| Indirect | Net | 6 | 0 | 0 | 0 | 0 | 54/5 vs 63/6 | 11/3 vs 11/3 |
| Indirect | Site | 24 | 2 | 12 | 1 | 0 | 65/7 vs 66/6 | 11/3 vs 11/3 |

The **seven losses on the same pair did not replicate**. On the new indirect tasks 27 pairs left evidence in a program. The extractor can name most of them. Two enter use under site pricing, both in the same order, and the one omission loss concerns another use. In [matched interventions](results/recurrence/confirm/intervention.tsv), site against off on indirect training gains 16, loses five and adds three new errors in one order. It loses four and corrects one error in the other. These are changes to the whole downstream trajectory.

Looking at [all proposals](results/recurrence/confirm/prices.tsv), the net rule chooses six of 90 proposals and none enters the final active set. The site rule chooses 54 of 55 and three enter. Each active example saves 27 bits at sites and costs 13 bits after overhead. There are 17 checked uses, two sensitive to omission, and three wrong uses across the eight [final deployments](results/recurrence/confirm/sections.tsv). Opportunity counts themselves change when an earlier entry is admitted. Total training for the eight runs in each arm was 43.37B, 42.19B and 42.39B cells, respectively. No wake bank attached on the own comparisons. Keep site and net extraction available for experiments. These data do not justify enabling either as a general utility rule.

The [restart comparison](results/recurrence/restart-sections.txt) interrupted a learner with site pricing at job 337. Both executions agreed through job 625, including the journal and state. Restoring the 24 archives, repeating the probes and reconstructing the interventions is independent of this check.

## The three-pass coarsening test fails

[Section 4.6](../coarsening_physics_and_biology.md#46-stage-5-closing-the-active--passive-renormalization-loop-across-x5-passes) specifies a stronger joint test. The full learner must get at least 20% more checked successes, spend at most two thirds as much search on the common successes and have no more impostors, against **each** control. I tested [a separate curriculum](curriculum.py) with the same reference functions and new compositions. All third-pass recipes have depth five or six. Both input orders are excluded on the earlier fingerprint frame. Each has the ordinary and the wider sample, giving 480 scored tasks. Cold gives 6 / 5.

Start with the anonymous catalog in pass one. The passive control takes its admitted dictionary and builds a fresh vocabulary for wake. Pass two supplies all 384 shallow compositions of depth two or three. The active control removes all learned guidance from that second dictionary. Both controls use the same earlier acquisition decisions as the full learner at their respective checkpoints. Each stage drains its pending work. The final solve uses 5M cells and no oracle. The two `b` runs price the two library placements separately and rebuild the search. The two `j` runs use joint admission and the packed graph. The last column charges both stages of training.

| Order | Passive | Active | Full | Common search ratio vs passive / active | Full use, B | Training, B |
|---|---:|---:|---:|---:|---:|---:|
| [b1877](results/graded/b1877/comparisons.tsv) | 5 / 5 | 7 / 7 | 6 / 4 | 0.02 / 1.09 | 2.368 | 51.48 |
| [b6217](results/graded/b6217/comparisons.tsv) | 7 / 4 | 10 / 6 | 10 / 6 | 0.94 / 1.00 | 2.349 | 51.98 |
| [j1877](results/graded/j1877/comparisons.tsv) | 7 / 7 | 7 / 7 | 11 / 7 | 0.94 / 1.22 | 2.350 | 34.03 |
| [j6217](results/graded/j6217/comparisons.tsv) | 6 / 5 | 6 / 5 | 7 / 5 | 4.35 / 1.30 | 2.349 | 20.42 |

Full use includes verification. Adding verification to the ratio gives respectively 0.05 / 1.09, 0.94 / 1.00, 0.94 / 1.22 and 4.21 / 1.29. The smallest ratio is based on only two common successes. Against the passive control the full learners gained and lost 4 and 3, 3 and 0, 5 and 1, and 1 and 0. After the additional acquisition costs all four lose between 8.19B and 35.24B on one use against that control.

The [best coverage](results/graded/j1877/arms.tsv) gains four over the active control. All four disappear when removing the theory, and the cost then matches the active control. None disappears on removing guards, policy or vocabulary. The other joint run deploys just one name. Its improvement over six solves falls one short of the required eight. In all four runs the passive vocabulary did work, attaching to between 2,084 and 2,857 banks. **No second-pass full model attached wake to a bank** on these tasks. Counting proposed vocabularies as deployed coarsening would have hidden the central failure. A vocabulary accepted earlier may be invalidated as the scope changes.

The [acquisition comparison](results/acquisition/summary.tsv) above increases the number of shallow compositions learned. The third-pass scores here belong to the original policies. No shallow training success can be added to this table.

### Repeating the curriculum with the integrated kernel

I repeated the same exercise on [the frozen integrated implementation](versions/integratedSchool/SHA256SUMS).
The first setting (`n`) uses staged packed search, general placements
first, transport, acquisition from roots and selective observation.
The other (`f`) also learns missing arguments and searches for
several at once when calling a library operation. This is a repeated
development suite. Each learner sees the 61 catalog tasks, then
384 shallow compositions. The third pass scores 240 deeper expressions
and their shifted counterparts without updating the model. Cold service
alone checks 9 with 4 mistakes. All four first-pass wake controls
actually used their newly built vocabulary.

| Run | First wake | Second library | Second full | Shared search ratio vs wake | vs library | Training cells |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [n1877](results/three-pass/n1877/comparisons.tsv) | 17 / 4 | 23 / 5 | 19 / 6 | 1.076 | 1.107 | 7.90B |
| [n6217](results/three-pass/n6217/comparisons.tsv) | 24 / 5 | 24 / 6 | 24 / 5 | 1.013 | 0.739 | 4.89B |
| [f1877](results/three-pass/f1877/comparisons.tsv) | 25 / 6 | 32 / 8 | 29 / 7 | 1.351 | 1.105 | 8.54B |
| [f6217](results/three-pass/f6217/comparisons.tsv) | 23 / 4 | 28 / 7 | 25 / 6 | 0.995 | 0.727 | 9.07B |

**No run passed either joint comparison.** The target remains 20%
more checked answers, a control-to-full search work ratio of at least
1.5 on common checked tasks, and no
more wrong answers. Compare the strongest result, `f1877`, against
the first wake control. It gained seven checks and lost three.
Including verification lowers the speed ratio to 1.288. Against
the second library it gained two and lost five. Across all four
runs, serving the full model once on 480 tasks cost between 2.24M
and 19.00M extra cells over the second library. The additional
training and service investment relative to first wake was between
2.79B and 6.02B.

The controls isolate different failures.

- [n1877](results/three-pass/n1877/arms.tsv)
  used no wake banks on full service. Dropping scope guards brought
  back the second library's 23 / 5 and its price. Dropping route
  advice changed neither price nor verdict totals.
- [n6217](results/three-pass/n6217/arms.tsv)
  used 3,074 wake banks. Without the words the result returned to
  24 / 6. This is one fewer error with the words, with the same
  checked coverage and an extra 9.15M cells.
- [f1877](results/three-pass/f1877/arms.tsv)
  also used no wake banks. Removing guards or route advice separately
  gave 30 / 7. Removing just the ability to open calls at service
  kept 29 / 7. The larger difference from `n1877` includes the
  effect on learning.
- [f6217](results/three-pass/f6217/arms.tsv)
  gave 27 / 6 without guards and 28 / 7 without the words. Disabling
  requirement refinement lowered the full result to 23 / 7.

The learned library keeps value even when its policy makes it harder
to use. Making an operation available, choosing whether to try it
and charging for all alternatives on a new input remain separate
claims.

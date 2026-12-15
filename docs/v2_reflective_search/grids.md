# Positions, values and ARC-AGI-1

[Findings](../v2_reflective_search.md) · [Index](contents.md) · [Protocol](protocol.md) · [Reproduction](README.md)

- [Rectangular inputs, positions and values](#rectangular-inputs-positions-and-values)
- [When can a larger address search pay for itself?](#when-can-a-larger-address-search-pay-for-itself)
- [ARC-AGI-1 on the reserved half](#arc-agi-1-on-the-reserved-half)

## Rectangular inputs, positions and values

ARC-AGI-1 is a test of how far the same mechanisms can get on a different source of problems. The [split](protocol.md#arc-agi-1-transfer-experiment) is entirely within the public **training** set. I used the first 200 in order of the hash of the filename for development. A problem arrives as the given pairs with a single input and an output, each of type `(:seq (:seq :int))`. A fresh kernel sees no task identifier, test input, target label, oracle or learned grid dictionary. It has 20M search cells. Review has a separate account. A second process parses the printed program, tests it again on the demonstrations and checks *all* the test pairs. It gets one answer. The [runner](../../v2/gates/arc1.py) records both the data and code digests. The counts below give each task one vote.

### What can positions alone explain?

In a rectangular sequence the child position has projections onto each of its axes and back to the original example. Output extents can often be written as short expressions on input extents. Given those extents, suppose each input index can be written using one output index and lengths. Multiple source axes can read the same output axis. This is a restricted representation, implemented by a [competitor in search](../../v2/coordinates.lisp). It builds ordinary `tabulate`, `length`, `at` and integer expressions. The competitor does not generalize a failure to this task's other routes.

A naïve implementation takes one representative of every observed index column, then tries their product. It has already gained all the ordinary observational equivalences on the individual columns. Two more reductions are possible.

1. Once an index prefix enters a slice that lacks the desired value, *every continuation* fails. The failed destination also excludes all sibling prefixes entering that slice at that destination. No assumption about how the remaining expressions choose an element is required.
2. Pull every output value back to the set of **all** its source positions. If an index can read only a particular coordinate and lengths, it must return the same number everywhere those quantities agree. Intersect the possible indices of every member of that class. An empty intersection refutes the whole choice of inputs to the index. Nonempty intersections do not settle the joint choice. Search joins the domains and checks the complete result.

The cost of describing a successful address includes the original choices. A smaller set left after reading the answer does not entitle the program to a lower price. The masks, conflicts and equivalences are local to this problem and observation set.

| [Development](results/axes/develop.txt) | Checked / wrong | Complete index tuples visited | Work in the new route | Total search |
|---|---:|---:|---:|---:|
| Original routes | 9 / 3 | — | — | 3,614.9M |
| Product | 14 / 5 | 473,011 | 31.82M | 3,474.6M |
| Prefix refutations | 14 / 5 | 451 | 23.58M | 3,474.5M |
| Also pull back values | 14 / 5 | 188 | 4.71M | 3,473.9M |

All three produced the same programs and verdicts here. The projection saves 85% of this route's work relative to the product. It saves only 0.023% of **total** search on the same comparison. Introducing the representation accounts for most of the end-to-end difference. It gained five checked answers, kept all nine and added two errors. A low count of complete tuples by itself would have greatly overstated the improvement.

### Can this work away from grids?

The [position generator](coordinate-transfer.lisp) uses sequences of ranks one through three. It varies the axis order and, independently, identity, reversal, cycling, repetition, stretching and selection of even positions. For each rule the values are either injective within an input or repeated from a small alphabet. The six given examples use lengths 2–6. The checks use lengths 7–11 and an affine change of alphabet. In the separate oracle experiment three more examples use ordinary lengths, then one per axis takes that extent to one. This is a stress test for short axes. Both the oracle and the final checks are generated outside the kernel.

| 228 tasks, checked / wrong | Original | Product | Prefix | Pullback |
|---|---:|---:|---:|---:|
| [No oracle](results/axes/none.txt) | 43 / 0 | 27 / 0 | 27 / 0 | 17 / 0 |
| [Check once](results/axes/single.txt) | 43 / 0 | 24 / 0 | 24 / 0 | 17 / 0 |
| [Append in order](results/axes/sequential.txt) | 45 / 0 | 57 / 0 | 57 / 0 | 146 / 0 |
| [Ask for a counterexample](results/axes/counterexample.txt) | 51 / 4 | 105 / 0 | 105 / 0 | 187 / 0 |

The top row has a 2M search cap plus review. The last three share *one* 2M allowance for all rounds, review and oracle use. No program withheld for ambiguity counts as a solve. Without a teacher the new route **lost 26** of the original solves. It left 188 undecided. Compare the last row, where the pullback kept all 51 checked successes, gained 136, removed the four errors and used 171.31M against 387.52M over the whole workload. The oracle provided 227 added observations in 455 rounds. On the 51 common successes costs were 14.75M and 36.29M. The representation, how much of it can be searched, and the availability of labels to settle a rival all matter.

With [batched counterexamples](results/value/batch.tsv) a later revision got 198 / 0 on this same panel in 416 rounds for 153.71M, adding 237 observations. The matched single-counterexample control got 187 / 0 for 171.31M. Batch spent more on oracle queries, 1.46M against 1.15M. All eleven new answers came without losses. The same change left the cold control at 51 / 4. The labels in these experiments are unavailable in the ARC setting.


### When a position supplies an argument

A further coarsening is possible. Read a value at each candidate address and identify addresses with the same observed value column. Try one or two of those readings as inputs to an integer program. Group positions by the tuple read there. Two members of a group with different required outputs rule out *every* pointwise program on that tuple. The same pair can also refute other choices of arguments which identify those two positions. The [separator code](../../v2/separators.lisp) serves this purpose on ordinary task rows and again here on positions. For a surviving tuple, search for arithmetic and a guarded expression on representatives. Expand the address and function before charging for the proposed term and testing it on the original rows.

The [feasibility check](results/value/summary.tsv) on the 200 development tasks makes a useful distinction. Over the tested index grammar, 25 failed the shape step and only five had a dependency in which **every** observed argument tuple appeared in more than one demonstration. With the same answers, retaining 1,234 conflicts bypassed 445,569 of 452,518 dependency tests. The cost fell from 96.83M to 18.02M. Those five relations are on a finite sample and need not have short implementations. In the [first program experiment](results/value/arc.tsv), allowing pairs gained one checked answer over single readings, 15 / 5 versus 14 / 5. Turning off the cuts still got 15 / 5, with 89.01M against 18.72M in the route.

I used [216 new problems](value-transfer.lisp) to separate limited expressiveness from expensive ordering. Each chooses an axis of a sequence of rank one to three. Apply a function elementwise, zip two halves, or take the Cartesian square on that axis. There are four one-argument functions and seven two-argument functions including noncommutative and conditional ones. The twelve training examples use a signed alphabet of three or five integers. Eight independent checks change the sizes and alphabet. The oracle gets a separate sample including boundary sizes, with a different alphabet from the final checks.

| [Development stages](results/value/transfer.tsv) | No teacher, checked / wrong | Append in order | Counterexample | Counterexample cost |
|---|---:|---:|---:|---:|
| Pullback only | 7 / 1 | 8 / 0 | 8 / 0 | 409.33M |
| Require every observed tuple to recur | 26 / 3 | 27 / 0 | 27 / 0 | 351.46M |
| Require two distinct tuples to recur across examples | 33 / 3 | 66 / 0 | 92 / 0 | 264.03M |
| First try identity on axes with equal observed lengths | 33 / 3 | 89 / 0 | 118 / 0 | 195.07M |
| Also defer constructing domains until requested | 33 / 3 | 105 / 0 | 118 / 0 | 176.25M |

The all-tuples support rule could discard a promising explanation as soon as a counterexample introduced a new tuple. The weaker support rule controls proposals only. It still requires the output to agree on **every** member of **every** class. Fixing an index on the first try is also a scheduling choice. The second try relaxes it. Reuse between these tries is possible because their positions and observations have stayed the same.

With batched questions the last row reached 134 / 0 for 162.98M at the 2M allowance. Increasing the allowance to 8M gave 161 / 0 with individual questions and 162 / 0 with batches. A scheduling experiment then tried the small value search *before* full reindexing. At 2M it raised the value count from 134 to 154, yet reduced the position count from 198 to 181. A row with distinct input values or conservation of normalized value frequencies across all the demonstrations now gives reindexing priority in [one variant](results/value/schedules.tsv). This recovered 15 of the 17 lost position tasks, keeping the 154 on values. A histogram can suggest a permutation, never prove one. At 8M this schedule reached 174 / 0 on values. These are development comparisons on the same tasks.


### Ambiguity depends on the input space

A common rival reads the width of row 1 instead of row 0. On a ragged sequence of sequences they can give different numbers. On a nonempty rectangular input with two rows they are equal. With a single row only one of those readings is defined. Three distinct things can therefore change a verdict, even when the search returns the **identical program**.

* Declaring an input shape changes which comparisons are meaningful.
* Beginning the sampler at the smallest length seen in the examples can miss a legal singleton.
* Requiring the selected program to be total has a different effect from ignoring a rival's fault where the selected program is defined.

I compared those interventions on [identical search terms](results/value/schedules.tsv). A positive rectangle here means one positive length per axis shared by all siblings. The reviewer checks the declaration on given and oracle rows. It knows no distinguished axis, output shape or input-output relation. Synthetic zipped tasks only use even lengths on their joined axis. The positive rectangle sampler also generates odd lengths. Its totality assumption there is deliberately stronger than the generator warrants.

| No oracle | Position checked / wrong | Value checked / wrong |
|---|---:|---:|
| Ordinary independent lengths | 17 / 0 | 33 / 3 |
| Rectangular, lower limit from examples | 203 / 0 | 198 / 18 |
| Rectangular, lower limit one | 17 / 0 | 46 / 4 |
| Also require the candidate defined on every probe | 17 / 0 | 46 / 4 |
| Also discount fault-only objections to a defined value | 203 / 0 | 198 / 18 |

The last intervention still withholds for **any** two different defined answers, even if the rival faults elsewhere. It gives no credit for a fuel cutoff. It exposes the risk of failing to *generate* a rival. With values in {−1,0,1}, absolute value and squaring agree. So do `x > 0` and `x = 1`. All 18 errors arose on the smaller alphabet. Treating the domain as known did nothing to settle those questions. On ARC development changing the lower limit from one to the observed minimum moved 16 / 5 to 17 / 7 under ordinary rival semantics. There is no general basis for discarding fault-only disagreements in the default task contract.

### How often should the kernel run its own candidate?

When several alternative expressions fit, the reviewer was interpreting the chosen program repeatedly on the same environment. The revised [review](../../v2/task.lisp) shares its predictions for one review only. A false value or a fault is a valid memoized result. The first request pays for evaluation and the write, later requests pay for retrieval. A separate early filter discards variants which already exceed the candidate's price before checking their fit. Search and its ledger are unchanged.

For each of the 444 tasks I compared ordinary probes and rectangles with the observed lower limit, without an oracle. Across these **888 comparisons**, the printed programs, statuses, rivals and notes including first distinguishing probes were identical byte for byte after removing timing and billing. The [review table](results/value/review.tsv) records the digests. Ordinary probes were already cheap. Search plus review fell from 163.71M to 162.99M combined. With rectangular probes the corresponding totals were 1,442.13M and 894.98M. Some tasks cost more, particularly when the reviewer makes only one pass. The price filter by itself made no difference on the rectangular sample.

When review *shares* a finite budget with synthesis, saved work can buy answers. With the observed lower limit the batched intervention improved from 165 to 172 position tasks and 124 to 162 value tasks. With the positive lower limit it improved from 174 to 178 and 160 to 172 respectively. None of these batches accepted a wrong answer. These gains require an external source of extra labels.


A stronger review condition illustrates the cost of imposing a universal input domain. On the [first 200 ARC training problems](results/value/shape-arc.tsv), requiring a defined result on every sampled positive rectangle changed 16 / 5 to [2 / 0](results/value/rect7-factor-rect-develop/summary.json), with 19 classified partial. Discounting fault-only objections from rivals as well gave [3 / 0](results/value/rect8-factor-rect-develop/summary.json), with 21 partial. The same 3,414,342,863 search cells went into all three. Individual tasks can impose conditions such as square inputs or specific size relations. A correct program on that domain can fail on a legal rectangle outside it. Neither the unrestricted domain nor a blanket totality rule is a satisfactory solution.

## When can a larger address search pay for itself?

An [address diagnostic](results/wide/index-width.tsv) on the same 200 development grids shows the size of the problem. Growing each address from three to five nodes increases the number of columns from 7,541 to 316,290. Five problems become twelve with a determining tuple meeting the recurrence condition. The work rises from 15.71M to 797.72M and seven searches run out of their 20M allowance. A determining tuple is a possible set of arguments. It still owes a program over those arguments.

The [first full search](results/wide/development.tsv) kept the original small stages and tried the wider products after a miss. With the rectangular contract the solver gained three checked answers, lost one, and kept the five errors. Its address route went from 20.74M to 455.23M cells. The overall workload actually dropped by 69M because the other routes had less to do. Each wider arm in the [old synthetic panel](results/wide/arrays.tsv) reproduced every outcome and cost of its small counterpart at the smaller budget.

All three grid wins involved an axis with unchanged extent. Holding every such axis fixed and widening only the others when some lengths changed and some stayed fixed got **19 right and 5 wrong**, up from 16 and 5, for just 21.15M on the route. It avoided the loss. On `496994bd`, for instance, the unrestricted search found an additive operation on two reflected rows. It fits the given rows, yet the review found ambiguity. The simpler control still returned the former checked tabulation. The number of correct answers concealed a change in the confidence of the outputs. See the [comparison of ten policies](results/larger/development.tsv).

### Sharing a rule across spaces

Try two different constraints on a proposal. First, vary the index on a single axis while taking the original position on the others wherever legal. Second, form a disjoint union of coordinate spaces. Each point supplies its position, source extent and destination extent. Fit one index expression in that space and substitute its variables back on *every* matched axis. Both leave the existing solver available. Both permit repeated symbols in the input. Neither form of sharing says the same expression must work on unseen shapes.

To stress this distinction, I [composed](moving-transfer.lisp) a reversal, periodic predecessor or odd-index extraction with a value transformation. The 192 tasks include one-axis and simultaneous movement, unary and binary point operations, two alphabets and ranks one through three. The code that chooses a program gets the examples alone. The batch referee can add counterexamples, including unit extents. The final check uses eight other arrays per task with larger extents and a different alphabet.

| Policy | Blind at 2M, right / wrong | Batch at 2M | Batch cells | Batch at 20M | Batch cells |
|---|---:|---:|---:|---:|---:|
| Original small product | 10 / 3 | 12 | 368.11M | 19 | 3,537.92M |
| Late full widening | 16 / 3 | 26 | 331.79M | 74 | 2,508.33M |
| Late widening with fixed axes | 9 / 3 | 18 | 350.34M | 25 | 3,266.87M |
| Late widening of one axis | 16 / 3 | 49 | 305.75M | 105 | 2,175.39M |
| Late single, fixed and full | 16 / 3 | 49 | 305.75M | 120 | 1,976.61M |
| Shared rule early | 17 / 3 | 51 | 286.03M | 56 | 2,500.21M |
| Single axis early | 16 / 3 | 105 | 190.85M | 115 | 1,148.98M |
| Shared rule then single axis | 16 / 3 | 128 | 179.26M | 146 | 313.44M |
| Single axis then shared rule | 16 / 3 | 127 | 152.95M | 146 | 278.29M |

[Paired results by rank, support, motion and alphabet](results/coupled/breakdown.tsv). Every batch condition here had zero wrong answers. The first five schedules missed all 96 rank-three cases at 2M. The small product had used the available share before the larger grammar could matter. The early stages go between the initial fixed-axis and direct attempts and the general small product. Starting with the shared rule solved 54 of those 96 at 2M and 72 at 20M. The single-axis-first schedule at 20M gained 129 checked answers and lost two overall. On the 17 successes in common it cut the bill from 73.31M to 3.96M. Of the 192 cases, 40 were still ambiguous. A counterexample can resolve some ambiguities. The blind column shows how little of the gain is available without it.

The price on unrelated work is visible. On the [previous 216 value tasks](results/coupledBase/arrays.tsv), single-axis-first still got 154 right and zero wrong with counterexamples, spending 129.14M instead of 120.39M. All the programs stayed the same. The [development grids](results/coupled/development.tsv) gave 18 / 5 for single-axis-first and 17 / 5 for shared-first with the rectangular contract. The additional flexibility had no consistent advantage over holding some axes fixed.

### Which axes correspond?

A third possibility follows directly from the synthesis of extents. Walk the learned expression for each destination extent. If each depends on exactly one source extent and those dependencies are a bijection, pair the spaces that way before looking for the operations above. For example, a length computed from the width points back to the width coordinate even when it is the first output axis. Use the old order if the dependencies are insufficient. This signal comes from the kernel's own proposed expressions. An accidental coincidence can still give the wrong pairing.

The [fresh panel](shifted-transfer.lisp) changes the data, ranks, moves, point operations and support patterns. It includes cyclic permutations of the axes, independent motions and motion on a proper pair out of three. This is a related synthetic distribution. The solver never reads which recipe generated a task. Each cell in the following table counts checked answers out of 288. No accepted answer failed a final check.

| Prior | Blind | Blind rectangular | Batch | Batch rectangular | Batch at 20M |
|---|---:|---:|---:|---:|---:|
| Original small product | 4 | 20 | 20 | 52 | 24 |
| Late widening with fixed axes | 0 | 16 | 32 | 64 | 58 |
| Shared first | 0 | 27 | 89 | 123 | 136 |
| Single first | 0 | 23 | 109 | 138 | 136 |
| Single first using extent dependencies | 0 | 23 | 129 | 154 | 168 |

The first four columns use 2M per task. The last uses the ordinary contract. On that contract [pairing by dependency](results/shifted/axes.tsv) gains 20 checked answers with the small batch budget and 32 with the larger one over single-first, all from the 48 permutation tasks, without losing any. With 20M the total falls from the original 4,562.48M to 1,477.55M. The 24 common successes cost 46.07M and 8.88M respectively. At 2M with the rectangular contract there are 103 gains and one loss relative to the small product. The common bill **increases** from 32.41M to 34.78M. Review and referee calls count toward the batch cap. [The full table](results/shifted/breakdown.tsv) separates those costs and the independent judge.

There are two sharp limits. Blind, the ordinary contract with inferred pairing withholds 179 ambiguous answers and misses the other 109. This loses four previously checked answers. Even with examples from the referee and 20M cells, this prior still misses **all 48 mixed motions**. The axis correspondence and the operation performed on those axes are separate questions.


### Does a balanced action help?

On each matched axis, group the distinct **position, source length, destination length** triples by the two lengths. A balanced address expression must use each source position between `floor(m/n)` and `ceiling(m/n)` times if it writes `m` positions from `n` sources. Include zero counts. At equal sizes this tests for a permutation. With different sizes it also allows thinning and replication. Counting on the quotient matters. Repeating one row of an image ten times is no reason to prefer the motion on that row.

After the extent-based single and shared proposals I let each matched axis have its own expression of local size through five. All the columns go through the same tests for conflicts and point functions. This only prioritizes a subfamily. Wider expressions outside the balanced family may never be tried. The smaller general product remains scheduled and the whole coordinate route gets at most a quarter of the then available work per attempt. A new prior can spend a route's allowance before its last stage runs.

| Additional product | [Blind 2M ambiguous](results/balance/arrays.tsv) | Batch 2M checked | [Batch 20M checked](results/balance20/arrays.tsv) | Batch 20M cells |
|---|---:|---:|---:|---:|
| None | 179 | 129 | 168 | 1,477.55M |
| Independent | 179 | 129 | 184 | 1,215.98M |
| Independent and balanced | 193 | 129 | 200 | 797.30M |
| Balanced in increasing total local size | 200 | 129 | 200 | 782.19M |

All arms use the same 288 tasks and ordinary review. They accept zero wrong answers and have no blind solves. With the higher allowance the last arm gains 32 and loses none. It reaches 24 of the 48 mixed motions. The simpler balance intervention accounts for the entire increase over unrestricted independent rules. Size order accounts for only a small part of the savings. The smaller budget hides a difference. With size order, 21 more blind programs reach review, and batch training actually buys 28 more examples than with the prior schedule. Still the final checked count is unchanged.

### Reusing a surviving hypothesis

An oracle can agree with a candidate on **every** available input while refuting a rival. The next root contains more examples. Which work should survive? The old candidate can compete there once. It has to fit the enlarged sample, have its own description paid, still have all its definitions in scope, and pass the normal confirmation and rival checks. It brings along the earlier fitting alternatives for review. [The route](../../v2/validation.lisp) transfers no acceptance, evidence, or negative memo entry. A counterexample to the selected program gives it no such privilege.

The following [pairs](results/carry/pairs.tsv) use the size-ordered proposal. All counts refer to ordinary review plus batch feedback. The aggregate cap includes the finite oracle. Final scoring is separate.

| Distribution | Cap | Checked fresh → reuse | Work fresh → reuse | Work on common successes |
|---|---:|---:|---:|---:|
| Shifted, 288 | 2M | 129 → 161 | 346.47M → 285.60M | 86.80M → 57.43M |
| Value, 216 | 2M | 154 → 173 | 129.17M → 96.67M | 72.44M → 56.19M |
| Moving, 192 | 2M | 127 → 137 | 152.97M → 119.46M | 62.72M → 41.84M |
| Shifted, 288 | 20M | 200 → 208 | 782.19M → 497.71M | 330.29M → 236.47M |

No checked answer was lost and no wrong answer was accepted. Each comparison had the same number of rounds and additional rows **per task**. The array logs keep counts, so they cannot establish identity of every additional row. One moving miss now runs out of budget. At 2M, retaining the prior extent-only schedule and adding reuse solves 140 shifted tasks. Thus the 21 extra blind candidates can pay when re-induction costs less. The two mechanisms interact. The [integrated schedule](../../v2/coordinates.lisp), `:factor-coupled`, reproduced all deterministic fields of the size-ordered experiment across 1,968 records before the separate empty-output change below.

The [non-grid control](carry.py) gives a sharp limit. With 3, 5 and 10 initial observations, with either one question at a time or batch questions, the 61 catalog tasks yield 44, 48 and 50 checked answers and zero wrong either way. Reuse wins only two, one and one final searches, respectively. It saves at most 0.53% of work. On the 192 stream tasks the corresponding counts are 15, 14 and 16 with **one wrong** at each setting. Reuse changes no program, verdict, query index or work total there. In these runs the retained program never wins on the stream. This experiment uses a finite oracle for synthesis. ARC provides no such oracle.

### What if one length is zero?

Among 288 shifted tasks at 20M with reuse, 74 still have rivals. Fifty received no new example, 24 received one. Every final pair fits both the enlarged observations and the finite oracle. The [disagreement log](results/coupled1-20-batch/ambiguity.tsv) shows that on 200 unrestricted probes per task all 74 had differences in definedness. In 38, two defined values could also disagree. Rechecking the **same terms** on 200 positive rectangular probes per task found zero disagreements. For example, a width taken from the second row and one taken from the first agree when two rows exist. When only one row exists and the outer result has half as many rows rounded down, the result is empty and neither width is needed. This test gives a reason to ask about the domain. It proves no general identity.

A separate error in coverage affected the second search. If a newly added example has no output positions on one axis, the observed length on that axis is **zero**. Lengths deeper in that example are **unobserved**. The earlier route rejected the entire task. The coupled mode now represents the two cases separately, fits extents on visible lengths and uses only real positions for index and value search. It still requires a positive rectangular input, at least one output point somewhere, and replay of the whole proposed term. It never treats a ragged output as rectangular.

Changing that representation [alone](results/coupled2-20-batch/arrays.tsv) brings fresh search to 208 at 635.47M cells. Reuse reaches 208 at 497.71M. Thus all eight additional solves at the high budget could also be recovered by correcting the representation. The computational saving survives the correction. The 74 withheld answers remain withheld.


With an explicit rectangular domain the [end-to-end test](results/coupled3-20-batch/arrays.tsv) gives 281 checked answers at 1,084.69M cells in fresh search and 282 at 914.88M with reuse. Six misses remain, and one fresh search runs out of work during review or refinement. Relative to ordinary review with reuse, the new review gains 74, loses none and changes no returned expression in the records. The oracle and validation costs change. One cannot attribute the whole increase to the availability of a better address search.

### When the first observation can be empty

On [192 new problems](vanishing-transfer.lisp) the 12 original examples include singleton axes. All eight checks have larger positive lengths than every induction or referee row. Half-length output axes read even positions, odd positions or just repeat the first two positions. The last rule can be very far from balanced. Each row below has 64 problems and the cap is 2M per problem. Counts are checked / wrong.

| Address rule | Earlier blind | [New blind](results/vanishing2-2-blind/arrays.tsv) | New blind rectangular |
|---|---:|---:|---:|
| Even | 11 / 0 | 46 / 0 | 57 / 0 |
| Odd | 9 / 0 | 29 / 0 | 36 / 0 |
| Repeat | 8 / 3 | 26 / 0 | 32 / 0 |

Under ordinary review the earlier blind run gets 28 / 3 and the new one 101 / 0. There are **75 gains and two losses**. Both losses become ambiguous and both disappear under rectangular review. One earlier expression got its width from the actual row being copied. The new one takes it from row zero. Across all tasks the work including review falls from 342.02M to 181.12M and across the 26 common successes from 15.95M to 8.49M. The balanced restriction applies to only one part of the search. The single-axis, shared and fallback routes can still use unbalanced actions. With [batch questions](results/vanishing3-2-batch/arrays.tsv) the 101 / 0 and 125 / 0 totals persist, with zero new examples. The earlier batch method got 26 / 0. Here the difference is already present at induction.

This trial exposed an accounting defect. After charging for input preconditions, a search with an external work limit could still consume its original allowance on its own ledger. The caller would then cut off the bill. The [small reproducer](precheck.lisp) shows 160 [unbilled cells](results/contracts/precheck-before.txt) even at zero remaining allowance. [The repair](results/contracts/precheck-after.txt) limits the first search to the remaining external budget. On the last two rectangular batch arms it changes 66 budget interruptions per arm into paid misses with no answer or score changes. The earlier tables are left at their recorded versions. Ordinary blind runs have a search limit and a separate verification account.

On [ARC development](results/axes2/development.tsv) the integrated coordinate proposal before the empty-output change gets 16 / 5 against 15 / 5 for the original small product and 18 / 5 against 16 / 5 with the rectangular contract. Against the original unrestricted small product, ordinary review gains two and loses one. The search cost of the coordinate route increases from 20.74M to 91.72M, the whole search drops from 3,414M to 3,351M, and work on the common successes increases. That is a reason to keep it opt-in.

## ARC-AGI-1 on the reserved half

The [frozen choice](protocol.md#closing-the-arc-agi-1-development-split) searches jointly for index expressions and a value computation, with nonempty rectangular inputs. It solved **12 of 200** previously reserved public training tasks and accepted three wrong answers. The ordinary search given the same input contract solved six and accepted one wrong answer. Five successes overlap. Charging search and review on all tasks, the new solver spent 221M fewer cells. On the five common successes it spent 1.88M against 2.69M. Most of the total saving comes from leaving fewer tasks at the 20M search ceiling.

Each run used demonstrations only, committed to at most one answer, then checked every test pair in a separate process. There were no counterexample requests. The [development](results/arc-confirm/development.tsv) and [reserved](results/arc-confirm/confirmation.tsv) rows use exactly the same frozen code. Each entry below gives checked / wrong on 200 tasks. Costs include review on the reserve and exclude the separate judge.

| Search | Input contract | Development | Reserve | Withheld fits on reserve | Charged, M |
|---|---|---:|---:|---:|---:|
| Ordinary | Nested sequences | 9 / 3 | 5 / 1 | 1 | 3,749.49 |
| Ordinary | Rectangular | 9 / 3 | 6 / 1 | 0 | 3,749.59 |
| Read a position | Nested sequences | 14 / 5 | 6 / 2 | 2 | 3,688.72 |
| Read a position | Rectangular | 14 / 5 | 7 / 2 | 1 | 3,688.97 |
| Learn a value computation | Nested sequences | 15 / 5 | 8 / 2 | 4 | 3,609.31 |
| Learn a value computation | Rectangular | 16 / 5 | 10 / 2 | 2 | 3,609.64 |
| Also share coordinate proposals | Nested sequences | 16 / 5 | 8 / 3 | 7 | 3,528.17 |
| Also share coordinate proposals | Rectangular | 18 / 5 | 12 / 3 | 3 | 3,528.67 |

[Paired changes](results/arc-confirm/comparisons.tsv) explain why both the search and the contract matter. Relative to the preceding rectangular value solver, sharing coordinate proposals gained three, lost one and added one error. With ordinary nested inputs the last two methods both solve eight. At the final method the input declaration alone resolves four withheld fits while leaving search cost exactly unchanged. All three remaining withheld answers pass the reserve checks. I counted none of them as solved.

[Breaking down the 220.92M saved](results/arc-confirm/cost.tsv), seven new successes account for 138.71M. Two new wrong answers save 38.47M, two newly withheld answers save 39.90M, and withholding a previously solved task saves a further 3.10M. The five common successes save only 0.81M. The number of searches reaching the full allowance falls from 187 to 176.

On [the returned programs](results/arc-confirm/arcHoldout-factor-coupled-rect-reserve/tasks.tsv), `6430c8c4` reads corresponding cells in two separated blocks, tests equality and outputs either 3 or 0. On `dae9d2b5` the reads are horizontal and one branch copies a value. These are useful examples of sharing the structure of an address across different computations. The limitation is visible on `b8825c91`. Reflecting the input horizontally just at cells of color 4 fits the demonstrations and fails the test. On `f25ffba3` the faster fit adds a row to its vertical reflection. It passes the test but has a live rival. The ordinary solver had accepted a different correct answer.

### What survives a change of representation?

I changed every color by `(7c + 3) mod 10`, including zero, or transposed both inputs and outputs. [The driver](arc-variants.py) transforms the task before search. The original program need not be symmetric. Solvability under an invertible recoding and finding a solution within the same allowance are different claims.

| Rectangular search | Original | Recolored | Transposed | Checked in all three | Checked in any | Wrong in any |
|---|---:|---:|---:|---:|---:|---:|
| Ordinary | 6 / 1 | 6 / 1 | 5 / 1 | 2 | 9 | 3 |
| Read a position | 7 / 2 | 7 / 2 | 6 / 2 | 4 | 9 | 4 |
| Shared coordinates and values | 12 / 3 | 12 / 3 | 12 / 3 | 9 | 15 | 5 |

The aggregate 12 / 3 hides [turnover](results/arc-confirm/stability.tsv). Recoloring exchanges one success, transposition exchanges two, and each replaces an error with another. These are paired interventions on the original 200. Only the original, frozen arm is the confirmation. There is no score here for the ARC evaluation split. Of 200 reserved tasks, 182 yielded no fit in the chosen arm. The result supports modest transfer of this form of factorization. It leaves most of ARC unsolved.

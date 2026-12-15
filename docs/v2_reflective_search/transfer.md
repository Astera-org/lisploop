# Bringing a definition to a new type or input distribution

[Findings](../v2_reflective_search.md) · [Index](contents.md) · [Protocol](protocol.md) · [Reproduction](README.md)

- [What can persist across changes of value?](#what-can-persist-across-changes-of-value)
- [Which implementation will still fit a new task?](#which-implementation-will-still-fit-a-new-task)
- [Does the checkpoint itself contain what is needed?](#does-the-checkpoint-itself-contain-what-is-needed)
- [How much of a learned operation should transfer?](#how-much-of-a-learned-operation-should-transfer)

## What can persist across changes of value?

An expression, a column and a learned function all carry different reusable information. So does a **transition**. If an operator has already seen one value, its result is independent of the other rows and of the larger program under construction. The [first trial](transition.lisp) remembered concrete unary transitions across unrelated programs. It required the actual typed operator, equal argument and same VM fuel. It stored only successes. In a separate observer every hit was evaluated again, with the indexing costs billed outside the search. That intervention reproduced the original search.

The trial used the unassisted one-hour archives from orders 1901 and 2919, each with two scopes. One scope took deployed names and their implementation dependencies. The other took all definitions which had no library dependency, including ones never admitted for transfer. The proposer could use ground data and strict operators in the packed grammar. It had up to 1.25M cells on each problem. Each run started on 192 validation tasks and then processed the same 384 separate tasks. These are **1,536 proposal trials on 384 tasks**, before root acceptance. The same task can be solved in several scopes.

| What is retained on the 384 | Checked / wrong across scopes | Total M cells | M cells on the 482 original checked proposals, where all retained |
|---|---:|---:|---:|
| Nothing | 482 / 11 | 1,412.51 | 109.78 |
| Concrete transitions within one problem | 460 / 10 | 1,441.88 | 22 lost |
| Concrete transitions, continuing after the 192 | 461 / 10 | 1,439.01 | 21 lost |
| Actions on positions within one problem | 488 / 12 | 1,396.49 | 94.94 |
| Same, starting empty on the 384 | 488 / 12 | 1,395.58 | 94.07 |
| Same, frozen after the 192 | 488 / 12 | 1,395.56 | 94.06 |
| Same, continuing after the 192 | 488 / 12 | 1,395.57 | 94.06 |

The [full comparison](results/transitions/summary.tsv) includes every scope, initial work, controls and costs. The continuing concrete table hit 9.86M times. Of those hits only 36,295 came from the 192. Hashing and comparing sequences was too expensive. The continuing position tables used 19,527 setup cells, then cost 684.93M on the 192 against 691.02M without them. On the 384 they answered 23,939,448 calls, 23,939,079 from the earlier problems. A fresh table filled almost immediately, making **the extra benefit of a historical table tiny**. The reduction comes primarily from representing the operation differently. Summed CPU time on the 384 was 104.34 s without reuse and 103.56 s with the continuing position table. The smaller cell count alone gives weak evidence of a wall-time gain here.

### What licenses sharing an action?

Consider an actual [entry](results/transitions/sh1-b1901-active-observe.log.xz), `(gather x0 (where (length x0) (lambda (v0) (< 0 v0))))`. Change the type of `x0` from a sequence of integers to a sequence of elements of an unknown type A. All uses of integers still type check. In contrast, comparing two input elements requires knowing something about them. Even polymorphic equality can reveal a change under a many-to-one relabelling. The checker excludes it on A, on containers carrying A, and on functions whose captured environments may contain A.

For the trusted primitives the same control flow, status and fuel consumption follow by induction on the typing derivation. Indexing transports an element, and the argument of a tabulation is an integer independent of A. A fold carries the relation through each step. A defined result of type A must come from the input. A result of type [A] is a selection, possibly repeating positions. A result containing only ordinary data independent of A is fixed at this length. Hence applying the function to `#(0 1 … n−1)` yields an index, an index vector or a fixed answer. Indexing the real argument at those positions gives the result on **every** relabelling of those n inputs. A function can satisfy this law while behaving differently at every other length.

The [kernel checker](../../v2/uniform.lisp) verifies the actual overloaded definitions and a substitution back to the compiled body. It rejects an unknown definition even if its spelling and type match a primitive. A child kernel can edit the data describing an entry without changing the inherited closure. The original body still has to verify. A successful action can be reused in [both stages of refinement](../../v2/forest.lisp). The slot checks length and remaining fuel and belongs to one typed operator. Failed calls are run on the actual argument, retaining fault details. The table is explicit, bounded and priced. It supplies no entries to the verifier.

The [earlier proof test](natural-check.lisp) made [13,728 checks](results/transitions/natural.tsv), including relabellings, empty sequences and fuel limits. The integrated implementation also has [kernel tests](../../v2/tests/discovery.lisp) for redefinition, forked entries, slot collisions, partial payments and use in search. These tests check the implementation. The restriction to the trusted operators and well-typed data matters to the argument.


### What survives the full solver?

One apparent change turned out to be a scope error in my first replay driver. The module `disc00096` in order 1901 takes ordinary data and uses a higher-order definition internally. Giving the implementation exactly the external ground grammar also removed that dependency. I retained this restricted run and [replayed with the closure in scope](uniform-replay.lisp). With identical scopes, for **each** dictionary and 576 cases, both the unmodified and accelerated proposers reproduce the prototype's programs, statuses, candidate counts, row splits, classes, search and judgment charges. Different setup charges reflect the new implementation of the proof.

For [normal solving](uniform-trial.lisp) I used the restricted ground dictionaries as declared, available only to the proposal route. This is a separate experiment. The approval rules, the 2M allowance and competition with ordinary synthesis are back in effect. Each position table starts empty. These runs include reviewing the returned candidate.

| Order and scope | Ordinary checked / wrong on 384 | Indexed checked / wrong | Saved M cells on all, before setup | Saved M on common successes |
|---|---:|---:|---:|---:|
| 1901 deployed | 90 / 4 | 92 / 4 | 3.51 | 0.46 |
| 1901 independent definitions | 144 / 2 | 151 / 2 | 16.08 | 5.51 |
| 2919 deployed | 99 / 1 | 101 / 1 | 3.46 | 0.48 |
| 2919 independent definitions | 138 / 3 | 143 / 3 | 10.47 | 2.81 |

There were 16 gains on 15 distinct problems, zero losses and no new wrong answers. Across all four scopes the table cost 16,329 cells to prepare. Solving cost 2,232.05M against 2,265.58M. CPU totals were 153.96 s and 151.80 s respectively. The [comparison](results/uniform/summary.tsv) supports a modest gain in work and coverage on this particular grammar. It does not establish a speed improvement on the machine.

### Using the same proof to transfer a function

The [next experiment](carriers.py) puts the same operation on new types. `retype-entry` produces a proposed library entry, dropping the source's empirical evidence and guard. For example, the tail of a sequence of integers becomes the tail of a sequence of rows. This transfer requires deriving the new typing with the original overloads intact. There is no permission to copy an answer about the contents.

The [180 tasks](carrier-data.py) have Boolean, pair or variable-length sequence elements. There are 48 compositions of positions and 12 tasks sensitive to values, repeated across the three types. Each has 18 demonstrations and two sets of 48 further checks. The first changes values and the second also moves from lengths 1–9 to lengths 10–22. There is no question oracle. The ordinary solver alone gave **63 checked and 14 wrong** at a total cost of 254.90M.

| Dictionary available for proposals | 1901 checked / wrong | 2919 checked / wrong | M cells with review, 1901 / 2919 |
|---|---:|---:|---:|
| Original deployed | 63 / 14 | 59 / 14 | 254.90 / 252.06 |
| Original independent definitions | 63 / 14 | 59 / 14 | 254.90 / 252.06 |
| Retyped deployed, five per type | 69 / 19 | 63 / 15 | 223.35 / 250.54 |
| Retyped independent, 18 or 24 per type | 76 / 23 | 76 / 24 | 205.59 / 210.39 |

The [detailed results](results/carriers/summary.tsv) include eight size and return-type controls for each deployed dictionary. Checked counts ranged from 63 to 70 and from 62 to 68. Both actual choices fall in those ranges. Retyping the larger dictionaries gained 13 checked solves apiece without dropping an existing one. It also introduced 9 and 10 new errors. In both cases 19 errors passed the ordinary block and failed the wider one. The 36 value-sensitive tasks consumed 72M in each of these runs, returning no accepted answers. Knowing where to get an element says little about a partition that depends on what the element is.


With the kernel version [pinned as uniform1](versions/uniform1), retyping without table reuse reproduced the same programs, verdicts and solving charges as the preliminary experiment. Adding position tables to all four retyped runs changed three programs and no verdicts. It saved 21.14M solving cells out of 889.86M. Retyping and preparing all twelve tables cost 53,991 cells. Summed CPU time increased from 60.59 to 64.20 s. I have left the optimization optional.

### Equivalence of unfinished programs

The same proof suggests a stronger use of topology. Restrict attention to compositions of learned operations which return a sequence of the same opaque elements. Every possible continuation acts on positions. If some currently available elements can never contribute to the answer, their identities may be immaterial. Two partial programs can then have different outputs, yet admit exactly the same completions. This is a special case in which the information required to settle future conflicts can be written down exactly.

For each current length n the [experimental search](movement.lisp) stores the required length m and a relation R between the n available positions and the m required positions.

1. Give an available position i the bit j when input i equals required output j in **every** example of this length. Inconsistent required lengths are impossible.
2. A learned operation with index vector J gives each new position k the bits of J[k]. If two lengths now coincide, intersect the resulting relations. Every later operation must make identical choices on these two sets of examples.
3. If one required position has no supplier, discard the prefix and its entire continuation space. Repeated use of a supplier is legal. If n equals m and every diagonal bit is present, the identity continuation meets the requirement.

An operation undefined on a needed length gives no successor in this strict grammar. A fuel cutoff interrupts the search. For a defined step, substitution of J in the relation gives exactly the test for the next suffix. Induction gives identical acceptance of every allowed continuation for equal relations, with the same remaining depth. The algorithm keeps the shallowest occurrence and **all equally short incoming edges**. The first program can be returned before a level is complete, but uniqueness can only be tested after it closes. This argument does not apply to a suffix that examines elements or inserts new values.

The [small check](movement-check.lisp) independently ran every word through depth four on small inputs. It compared the **sets** of shortest words, including multiplicities of alternative spellings, to each search. All [2,994 comparisons on 499 goals](results/movement/movement-check.txt) agreed. Cases include repeated symbols, empty inputs, incompatible lengths, a mask wider than a machine word, distinct lengths which become equal, and a budget one cell short of the first fit.

On the same 180 development problems I allowed 500k cells per proposal and at most eleven operations plus the input. This table uses the larger dictionaries. Each has ten eligible operations per type. A miss below means exhaustion inside this sublanguage and bound. All other unsolved cases ran out of budget.

| Representation | First fit checked / wrong, 1901 | 2919 | Exhausted misses, 1901 / 2919 | M proposal cells, 1901 / 2919 |
|---|---:|---:|---:|---:|
| Actual columns, direct execution | 36 / 8 | 36 / 6 | 0 / 0 | 73.71 / 74.66 |
| Actual columns, cached maps | 38 / 9 | 39 / 8 | 0 / 0 | 69.67 / 71.20 |
| Composed maps by input length | 38 / 12 | 39 / 8 | 31 / 31 | 52.71 / 53.48 |
| Same maps, cut missing suppliers | 41 / 20 | 42 / 16 | 116 / 107 | 9.04 / 13.76 |
| Remaining relation only | 41 / 20 | 42 / 20 | 118 / 117 | 7.87 / 7.83 |

[Per-mode results](results/movement/summary.tsv) separate preparation, proposal, confirmation, review and judgment. Cutting before extension did most of the work. The relation itself reduced distinct states from 29,671 to 15,493 and 41,286 to 14,921 after those cuts. On the 36 common checked answers per order it actually cost **more** to reach the first answer than keeping the pruned maps. It spent 166k versus 147k and 175k versus 160k. The extra saving comes from the more difficult cases, including proving misses. On the smaller deployed dictionaries the relation cost 503k and 475k **across all 180** and returned the same 27 / 7 and 9 / 4 as direct execution. No conclusion about logarithmic search in general follows.

For review I applied the shortest derivations to index vectors on lengths 1–21. When two defined selections differed, the checker constructed an actual distinguishing input and ran both programs on it. No answer label entered this test. In the larger dictionaries there were 23 and 24 ties among 61 and 62 completed fits. Disagreement exposed 10 and 7 wrong fits, and would also have withheld zero and one checked answer. **Five errors per order had a unique shortest word.** On these distributions many meanings agree on every given length. Better bookkeeping can disclose some of that uncertainty. Settling the rest requires other information or a different hypothesis class. This study uses a restricted language and first-fit scoring. I have kept it outside the ordinary acceptance path.

## Which implementation will still fit a new task?

X6 discovered at least two ways to apply a function along a sequence. The cheaper one uses a scan seeded by the integer zero. Its step ignores the accumulator. Still, the seed and each result must have the same type. That choice becomes expensive when the next task asks for a sequence of pairs or rows.

[Type inference](../../v2/schemes.lisp) gives a fresh variable to each parameter and to each polymorphic position of each operator occurrence. It unifies applications, checks for recursive types and retains concrete literal and numeric overloads. The constructor re-reads any proposed ground instance and checks all variable names, lambda bindings, literals and operator definitions against the original. A guard, an empirical equation and a use count do not cross this boundary. In particular, this is a way to **offer** a new implementation. Replacing an old implementation under a proof of equivalence would require more.

The [discovery replay](results/schemes/inference.txt) checked 79 applications across 21 proposals. Five nonoverlapping choices independently cost 544 definition bits. The scan (`hof_19`) saves 30 on seven uses. A 79-bit alternative (`hof_16`) would save 18 on precisely the same uses. Its signature allows `(A → B) × Seq A → Seq B` where the scan requires `B = Int`. Choosing the former again for an already covered occurrence would double count the saving.

Keep a single credit per source program. Within a group with identical support, also keep a positive-saving proposal when its type genuinely extends the winner's and no earlier retained option already covers it. At a new signature, instantiate only the first compatible option in the group. This costs 623 independent definition bits, including 79 for an option that does **nothing** for the original coding score. The expansion control takes all 16 positive-saving proposals at 2,168 bits. These are standalone definition prices. The measured X6 dictionary cost above also depends on how many names must be addressed. The transfer trials use a frozen dictionary per signature, with no update from any transfer answer.

### What did the extra definition buy?

The [137 tasks](scheme-data.py) include changing the value type, filtering, adjacent and aligned operations, composition and tasks requiring other context. The given examples, optional questions and two tests are disjoint within a task. Each checked answer passes 48 new short and 48 longer rows. Costs below include specialization once per distinct signature. The ground libraries come independently from the first hour of X5. Here all eligible retyped unary roots enter the general grammar.

| Higher-order options | Alone, checked / wrong | M cells | With ground 1901 | M cells | With ground 2919 | M cells |
|---|---:|---:|---:|---:|---:|---:|
| None | 54 / 1 | 196.67 | 48 / 0 | 220.63 | 41 / 0 | 225.15 |
| Five by training saving | 68 / 1 | 153.44 | 66 / 1 | 192.90 | 56 / 1 | 200.22 |
| Keep broader types | 78 / 1 | 134.10 | 73 / 1 | 187.14 | 62 / 1 | 192.39 |
| All positive | 79 / 1 | 136.03 | 68 / 1 | 193.26 | 57 / 1 | 196.69 |

On the [paired cases](results/schemes-live/paired.tsv), the broader dictionary alone gained 24 and lost zero checked answers against cold search. The two errors are different. The old answer failed on a running Boolean operation, the new one on interval membership with paired inputs. The 54 common solves went from 31.19M to 9.56M search cells. All **ten** additional solves over the five-definition dictionary were pointwise tasks and called the additional implementation. They include reversing each row of a ragged matrix. Allowing all positive proposals added one more solve, at a cost of 1.93M cells overall.

The wider dictionary took 85,787,237 cells to acquire plus 2,476 to select and infer. At the measured mix its solving advantage of 62,565,223 cells per 137 cases repays this in about 188 tasks. That estimate assumes fresh problems of a similar mix, identical costs and no further learning. The first 137 did **not** repay it. Compiling and keeping the definitions has host costs. In particular a ground library bought in an hour of X5 costs far more than this figure. I treat that library as already acquired in marginal comparisons.

Asking questions changes both the acceptance rule and what counts against the 2M limit. On the [four finite samples](results/schemes-live/summary.tsv) the single-attempt control validated 49, 65 and 77 answers for cold, five and wider respectively, all correct on both checks. Sequential, one-counterexample and batch refinement each obtained 49, 66 and 78. One extra training row per panel explained all of the change. In this setting an oracle mostly catches a bad guess. It does little to reach a new program.

[Correcting multiplicities](results/schemes-priced/change.txt) for the chain through an abstract call increased total search by 18,987 cells over the 3,288 runs. Every verdict and program survived. The [kernel implementation](results/schemes-live/change.txt) then reproduced all 984 ordered signature scopes and all programs by discovered source and occurrence within that signature. It charged 4,810 extra preparation cells across those runs. The final implementation only infers the chosen option set. The first prototype calculated all three at once.


### Where can a ground operation do useful work?

Moving the X5 names out of the main grammar restored the 78 / 1 baseline. At the root, a separate small grammar containing just those names gained no further answers. At the quotient by the arguments of a function, it gained one. Task 130 asks to drop the first row and drop the first item from every remaining row. A discovered operator on adjacent pairs (`hof_2`) applies a supplied function to the next row and the current row. Its projected problem now has the very rows for which a stored operation can drop the first item. Both independently learned libraries led to the same construction.

[All 18 placements](results/sites2/summary.tsv) vary site and size cap. With two nodes at both sites, six checked results call both kinds of module. The 78 shared successes cost 12.33M search cells for the first library, down from 17.98M with only higher-order entries. The whole workload cost 126.64M and 126.73M respectively. A larger separate bank costs more and in one case loses a solve. These small banks are configurable via `*witness-sites*` and `*local-witness-size*`. In staged search a first attempt now leaves its own report and preserves the second attempt's witness records as well. The two independent attempts share a budget.

### What can the kernel pass to a learned function?

The learner had ways to change the order of inputs and ways to transform each value. It could still solve **zero of 30** compositions of those operations. In the higher-order path each data argument had to be an original variable. A function body over one element generally cannot select a different element in a different position.

The [first trial](results/supplies1/summary.tsv) lets one slot of a type-compatible assignment use an in-scope learned unary operation on its original variable. It must return the same type. The other slots remain unchanged. The input is an actual expression in the candidate. Count all assignments before consulting the targets, then reject impossible lengths and incompatible demands for the same function arguments. A local cache can evaluate the input once per root and round and present that column as an extra variable **only during inversion**. The final expression is checked through the ordinary evaluator.

| Inputs | Checked / wrong on 137 | M cells, 1901 / 2919 | Search on 79 common successes, M cells, 1901 |
|---|---:|---:|---:|
| Variables | 79 / 1 | 126.64 / 126.73 | 12.38 |
| Include expressions | 102 / 1 | 90.78 / 90.98 | 18.31 |
| Share their columns | 102 / 1 | 87.17 / 87.39 | 15.32 |
| Suppress when direct survives | 102 / 1 | 84.47 / 84.59 | 12.99 |
| Restore those suppressed after exhaustion | 102 / 1 | 85.21 / 85.36 | 13.65 |
| Try all direct assignments first | 102 / 1 | 84.64 / 84.77 | 13.11 |

Every new answer calls the [same learned operation in its library](results/credit137/ground.tsv), reversal. The cache in the third row reduced 5,616 input requests to 1,633 column evaluations for seed 1901. The gains from introducing those arguments all came from replacing expensive failures. Even with the [second-round policies](results/supplies2/paired.tsv), already successful tasks cost more on average. Suppressing alternatives when the direct assignment has no immediate conflict can lose solutions. A consistent function goal can still fail in search.


### Does it compose in a different order?

I fixed the input proposal, the budget, the two libraries and the data generating procedure before scoring the [next panel](composition-data.py). The 332 new tasks include mixtures of nested sequences and pairs, 12 operations on sequence order, and binary calls with one transformed input. The development distribution had pointed straight at reversal. Here most of the improvement requires other transformations.

| Policy | Checked / wrong | Total M cells, 1901 / 2919 | Search on common successes with the small banks, M cells, 1901 |
|---|---:|---:|---:|
| Primitives | 92 / 15 | 518.54 / same | 49.80 (76 common) |
| Higher-order only | 87 / 12 | 504.33 / same | 38.83 (87 common) |
| Higher-order and two small banks | 92 / 12 | 490.48 / 490.54 | 34.88 |
| Also pass expressions | 195 / 2 | 306.66 / 307.22 | 19.93 |
| Share columns | **195 / 2** | **296.06 / 296.43** | **16.67** |
| Suppress if a direct goal survives | 183 / 2 | 317.50 / 317.81 | 15.93 |
| Restore after exhaustion | 183 / 2 | 318.82 / 319.13 | 17.25 |
| All direct first | 179 / 2 | 324.24 / 324.52 | 16.75 |

All [103 gains over the small banks](results/credit332/side.tsv) contain an actual input expression. Sixty were unary, 23 transformed the first of two inputs, 20 the second. They divide among [seven learned operations](results/credit332/ground.tsv) in each archive. Reversal accounts for 21. Others include a left shift with wraparound, dropping the first or last item, every second position, and truncation. Ten wrong acceptances disappeared. The two remaining errors were on paired calls truncated to two positions. One took a predicate on the first input that could ignore the second on the given rows. On 32 [other controls](results/credit332/group.tsv) the mechanism added no solves. It still failed on every mirrored append and nearly all duplications and right rotations.

The [comparison with cold search](results/composed1/paired.tsv) is less uniform. It gained 113 checked answers and **lost ten**. On 82 common successes the 1901 cost fell from 52.89M to 11.40M. One extra successful outcome has value even if it takes longer. Here there are benefits both in accuracy and on common successes. They depend strongly on which combinations recur. The right comparison with independently learned definitions would also pay for both acquisitions. A saving of 222.47M on this batch could pay for the X6 acquisition alone, but only a small fraction of the approximately 157 billion cells in the first hour of B1901.

Delaying the other inputs until direct assignments fail looked attractive on the first distribution. The [extra trials](results/composed2/paired.tsv) show why that is dangerous. Even **reopening** the queue after all direct goals fail missed twelve answers here. They were binary calls through reversal or rotation. Direct assignments can separate the examples well enough to pose consistent function goals which consume the remaining budget. In the unrestricted schedule the new inputs get to compete with them. The 1901 run used 4,756 evaluations and 15,498 reuses of the same column.

The [integrated solver](../../v2/synth.lisp) therefore offers shared columns under `:compose-inputs t` on a scope policy. Other grammars retain their former behavior. The kernel replay matched the prototype on all [274 earlier](results/supplies3/change.txt) and [664 new](results/composed3/change.txt) runs, including programs and charges. This gives an example of which conflicts to remember. Inconsistent demands for equal argument tuples rule out **every** deterministic function on those arguments. Consistency alone gives no license to discard another assignment.

## Does the checkpoint itself contain what is needed?

The previous comparison imported the result of a second learner trained for X6. Here I took each X5 workshop [exactly as stored](history.lisp), including proposals that never reached the deployed library. The input to a specialization is a function type built from **the task's interface**, available before the first example. No program from the X6 discovery run was supplied. The two judges and the 2M search limit on each of the same 332 problems stayed fixed. This is a development measurement. The learner did not choose these interventions.

The first attempt to reproduce the native policy exposed a version issue. Three checkpoints had an old vocabulary identity. I restored them under their original code, required the old comparison to succeed, [exported the complete identity](results/checkpoint/export.tsv) into temporary copies and required a second normal restore. Guard annotations retained their old identities. A stale annotation cannot veto a call. All original decisions were scored separately under the original kernel. The totals agree with the new restore except at B2919 hour ten, where 47 checked and six wrong became 45 and five. Other kernel changes also occurred between builds. The two runs do not isolate the effect of a single annotation.

The cells give **checked / wrong** from the [56 runs](results/checkpoint/summary.tsv). Native uses the deployed model in its usual roles. The next two columns apply the same type inference, two-node grammar of auxiliary functions and argument composition to closed definitions either deployed or present anywhere in the archive. The last three recover function abstractions again from accepted solutions, without searching for alternative solutions. Thin uses the catalog and deployed ground names. Catalog adds the other archived ground names. Prefix also moves extraction to the first 80 available solutions by case index. All three recheck the source programs on the learner's own examples and checks. Cold scored 92 / 15.

| State and hour | Native | Deployed, retyped | Archive, retyped | Thin | Catalog | Prefix |
|---|---:|---:|---:|---:|---:|---:|
| B1901, 1 | 70 / 9 | 95 / 10 | 204 / 1 | 146 / 10 | 195 / 2 | 195 / 2 |
| B1901, 10 | 71 / 6 | 95 / 10 | 204 / 1 | 146 / 10 | 195 / 2 | 195 / 2 |
| B2919, 1 | 63 / 6 | 109 / 11 | 205 / 1 | 92 / 15 | 92 / 15 | 195 / 2 |
| B2919, 10 | 45 / 5 | 109 / 11 | 207 / 1 | 139 / 4 | 195 / 2 | 195 / 2 |
| T1901, 1 | 57 / 4 | 92 / 15 | 205 / 1 | 139 / 9 | 195 / 2 | 195 / 2 |
| T1901, 10 | 85 / 11 | 92 / 15 | 205 / 1 | 139 / 9 | 195 / 2 | 195 / 2 |
| T2919, 1 | 68 / 8 | 92 / 15 | 205 / 1 | 116 / 4 | 195 / 2 | 195 / 2 |
| T2919, 10 | 57 / 6 | 92 / 15 | 205 / 1 | 139 / 4 | 195 / 2 | 195 / 2 |

**A rejection for one workload should not erase the program.** Using the entire eligible archive with the same policy as the second column gained at least 96 answers over using just the deployed definitions. It gained 120 to 162 over the native policy and [lost one in one run](results/checkpoint/paired.tsv). At B1901 hour one, work on the 70 successes shared with native fell from 39.43M to 17.02M. Work on the 81 shared with cold fell from 50.88M to 22.21M. There were 11 losses against cold. At that checkpoint, the catalog alone with the same ground library got 193 of the same successes for 29.87M versus 65.34M. It lost eleven and gained two against the archive. These are real tradeoffs for deciding what to retrieve.

Archive activation, specialization and search together cost 315.6–323.8M on the panel, excluding prior X5 learning, judge work and unmetered process, parsing and restoration overhead. The prefix policy cost 298.0–305.0M. Nine additional hours of training left the archive's checked set unchanged in three runs. In B2919 they added three and lost one. Shared-task costs never improved. Thus there is considerable recoverable structure already in the first checkpoint. The deployed policy misses most of it here. The extra training did little for this particular transfer distribution.


### When a new name changes every old price

The apparent collapse of catalog transfer at B2919 hour one was a [property of the code](results/checkpoint/width.tsv). There were 32 operator names. Adding one meant a sixth bit at every operator reference. That cost 241 bits on the original programs. The strongest individual abstraction saved 232 after paying for its declaration and before charging that change. Its net score was therefore −9. All 21 proposals failed the individual test.

For a set of independent definitions that can only call the old library, one can compute the cost of the whole set. Fix the final width. Reprice all old programs, then give each declaration credit for the positive replacements among its checked calls at this width. Reserve its entire group of originally checked recipients, so no two selected groups overlap. A declaration itself uses the *preceding* dictionary. Two declarations can trade places without changing any use. Putting the declaration with more references to earlier names first can only help. Count those references by asking the codec for the difference in length at adjacent widths. Now search the disjoint subsets in that order, paying the common price change once. A bound that ignores overlap and future price increases is optimistic and therefore safe for pruning.

The [implementation](../../v2/abstraction.lisp) tries each possible width. The empty set is legal. This is exact for a restricted problem. It cannot split an offered group, choose a different application for the same recipient or invent a definition using another new definition. The search can be exponential. On hitting its own work limit it returns no dictionary. The [reference](joint-reference.lisp) tried [3,856,101 ordered subsets](results/checkpoint/reference.txt) of 10,000 small random catalogs. The optimum agreed in every case. A different [check](joint-check.lisp) encoded and decoded the concrete programs and declarations and reran the programs for all 17 workloads.

| First-hour catalog | Starting names | Before, bits | Encode previous choices together | Joint choices | After, bits | Optional proposals, bits |
|---|---:|---:|---:|---:|---:|---:|
| B1901 | 31 | 2,751 | 2,577 | 1 | 2,553 | 0 |
| B2919 | 32 | 2,745 | 2,745 | 5 | 2,580 | 79 |
| T1901 | 28 | 3,595 | 3,375 | 4 | 3,205 | 79 |
| T2919 | 29 | 3,542 | 3,322 | 3 | 3,182 | 0 |
| X6, independent acquisition | 20 | 2,612 | 2,270 | 5 | 2,270 | 79 |

At 31 names it pays to stop after one. At 32, five together save 165 bits. At X6, the [updated gate](results/checkpoint/x6.log) confirms a saving of 342 bits for 23 uses. Leaving out the recovered map costs 30 bits. I also made the cost estimator reject a name absent from its codebook. The defect was most visible when only one operator was available and its field occupied zero bits.

### Paying for the option to generalize

For a transfer proposal the kernel can keep a different declaration if it covers the same applications, permits a strictly broader type, and substituting it in that slot still pays. It receives no extra compression credit. The last column above is the extra cost to encode those candidates separately against the initial names, before any indexing overhead. See the [full price comparison](results/checkpoint/live.tsv) for the later dictionaries.

On B2919 hour one the five choices alone got 157 / 3. Paying for an extra spelling yielded **195 / 2**, gaining 38 without losing any. The other direction matters as well. B1901 gave 135 / 10 and T2919 gave 145 / 3. Neither shorter description admitted any broader variant by this test. Both had previously reached 195 / 2 under the less accurate individual prices. Using the 80-solution prefix, the [strict minimum codes](results/priced/summary.tsv) got 112–159 checked answers. With the extra variants all eight got 195 / 2. For example, B1901 hour one bought three more proposals for 412 bits. A measurement of the compressed library alone misses the cost of retaining and trying them.


I repeated all four choices at eight checkpoints through the [integrated kernel](results/priced-live/summary.tsv). Of [10,624 decisions](results/checkpoint/change.txt), all agreed on solver status, route, charged solving work and verdict. For 338 returned programs the temporary name was different. Resolving those names through the recorded signature scopes gave the same source definitions and program text throughout. Combined extraction and setup changed by 6,693 cells. This comparison checks the integration itself. All 32 conditions reuse the same 332 tasks.

## How much of a learned operation should transfer?

I put the same four first-hour snapshots back on the old workload using the solver that can instantiate new types. The [paired trials](results/back) also cover the 137 typed development tasks and 332 composition tasks. A program has 5M search cells on X5 and 2M on the typed problems. It has to pass 200 further rows on X5, or both sets of 48 on the compositions. The comparison keeps each fitted program fixed between fitting and judging. There are 23,961 independent calls to the solver, including calibration and a single cold run on each task.

The first table adds **four applications** of each method, including counting the same cold result four times. Each cell gives checked / wrong. These are related runs on the same tasks. Every number of solves is conditional on the sample used to check them.

| Scope | X5, 4 × 480 | Compositions, 4 × 332 | Search + verification, B cells | Setup, M cells | Solve CPU, s |
|---|---:|---:|---:|---:|---:|
| Primitives | 208 / 24 | 368 / 60 | 10.683 | 0 | 818 |
| Deployed model | 316 / 15 | 258 / 27 | 10.601 | 10.36 | 623 |
| Retype all eligible closed proposals | 263 / 22 | 819 / 4 | 9.730 | 1.64 | 878 |
| Re-extract from 80 solutions | 252 / 24 | 780 / 8 | 9.568 | 27.06 | 728 |
| Original ground witnesses alone | 210 / 24 | 370 / 58 | 10.673 | 0.004 | 621 |
| Original witnesses + retyped higher-order functions | 365 / 23 | 483 / 24 | 10.271 | 0.42 | 1,582 |
| Both sets of witnesses + those functions | **365 / 23** | **820 / 5** | 9.753 | 1.29 | 1,514 |

The [setup ledger](results/back/setup.tsv) charges X5 and the typed source separately and includes preparing all their signatures, including calibration. It measures work like rebuilding a vocabulary or specializing a program. Reading a file, compiling its original definitions and copying the kernel are outside this count. The setup does not include acquiring the X5 state again. The CPU column sums separate timings around `solve-task` only. Machine load and the order of calls varied. One cost model can give the opposite ranking from another.

An operator that fails the uniformity test can still be used at its **declared type**. [Specialization with retention](../../v2/schemes.lisp) keeps such operators, skips cloning an already available unary definition at its original type, and adds valid instances at other types. Existing proof obligations for transfer stay in force. On the original X5 tasks, all 365 successes had the same programs with and without those additional instances. The effect of the original witnesses is conditional on letting the learned functions ask them questions. With both available, **267** of the X5 successes spell out both calls. Two-node ground enumeration alone gained two answers in total over the primitive control.

Changing scope also displaces answers. Against the deployed model, the joined scope gained 152 X5 answers, lost **103**, introduced 19 wrong answers and removed 11. It saved just 12.57M cells in total on X5. The same comparison on the 332 compositions gained 562, lost none and removed 22 wrong answers on balance. Against retyping alone on those compositions the extra ground definitions gave one more checked answer, one more wrong and a **139.29M** surcharge. On the mixed workload, searching only the retyped proposals took 374M cells on their common successes with the union. The union took 644M.

### How much comes from earlier recipes?

The [joined comparison](results/joined/summary.tsv) repeats the exchange sensitivity analysis. Exclude the 16 recipes overlapping X5 training, calibration or a single operation under a possible exchange of the inputs. Both sets of rows for each excluded recipe go. The last column also excludes earlier X4 matches.

| Checkpoint | Cold, 448 | Deployed | Retyped | Joined | Joined, 424 |
|---|---:|---:|---:|---:|---:|
| B1901 | 37 / 6 | 61 / 3 | 50 / 6 | 64 / 6 | 56 / 6 |
| B2919 | 37 / 6 | 57 / 0 | 50 / 5 | 62 / 6 | 54 / 6 |
| T1901 | 37 / 6 | 42 / 5 | 52 / 5 | 81 / 3 | 69 / 3 |
| T2919 | 37 / 6 | 66 / 6 | 48 / 6 | 79 / 4 | 67 / 4 |

On the stricter set the cold comparison is 33 / 6 in each run. Matching on the fixed probe frame detects some aliases. Nonmatching recipes need not denote different functions. This is also a **post hoc** application of a newer solver to old checkpoints. It does not change what was accomplished by the X5 agenda within its time limit.


### Can the kernel learn the choice?

The [choice experiment](results/choose) charges for running both models on 4, 12, 32 and 96 calibration tasks from **each** source and again on the whole pool. Use 192 X5 validation problems and 137 earlier typed problems as the pool. Only the 32 question rows supply feedback on the typed side. The learner gets a signed improvement in checked utility, normalized by each problem's allowance. Group by a Boolean profile, sum gains and losses, and ask the ordinary program synthesizer for a guard predicting the sign. A held-out problem supplies only a profile. Its answer is always found and checked in the selected scope.

For 24 paired examples across the two sources, here is the result over four checkpoints and 812 later tasks per checkpoint. The first two measures are checked / wrong. Savings in M cells use the static retyped archive as the reference. They include applying the selector. The last column also charges the two validation runs per example, feedback, feature reading, induction and setup, deducting the reference's setup once. Positive numbers are savings.

| Observation | Table | Synthesized | Synthesized, per pass | After acquisition |
|---|---:|---:|---:|---:|
| Six type and arity flags | 1,125 / 31 | 1,137 / 28 | +178.27 | −346.24 |
| Also type applicability | 986 / 22 | 1,000 / 24 | −148.96 | −673.48 |
| Also try pulling back an operation | 1,102 / 21 | 1,000 / 24 | −248.53 | −775.22 |
| Flags and vocabulary alone | 1,103 / 29 | 1,102 / 26 | +76.29 | −477.79 |
| All | 1,103 / 29 | 1,000 / 24 | −249.77 | −805.26 |

Global choice gives 1,082 / 26 here and exact signature lookup gives 1,006 / 22. The pullback probe by itself costs about 100M cells on subsequent use. The inferences diversify the state observed by the learner and make its evidence sparser. More evidence did not produce a monotone gain either. Using only the six flags the induced guards gave 829, 1,137, 1,077, 1,132 and 1,073 checked answers across the five sample sizes. A [second comparison](results/choose-bank/summary.tsv) started with original witnesses plus retyped functions instead of the deployed scope. At 64 examples even lookup with the pullback features found 1,192 / 27. It saved 62M cells on subsequent use but fell 1.18B cells short including acquisition. These are comparisons among many choices on familiar data.

In the first pair, **all four** 24-example choices returned `ret_seq`. Each synthesis took 499 cells after assembling the training data. The resulting guard says to try the retyped definitions for a sequence output. Against the deployed model the gain after all costs was 533M cells. Against the static retyped model the estimated break-even point was about three applications to an equally favorable mix. Against retaining both dictionaries the guard saved search at the cost of 48 checked answers. Every composition problem in this experiment has a sequence result. A one-symbol program can learn that accident.

### A distribution that removes that cue

I froze the 24-example rule before [generating](orders-data.py) a new mix. Each half has exactly 48 scalar and 144 sequence targets. Integer recipes of depths two through four exclude all the earlier X4, X5, independent and graded fingerprints with inputs exchanged. The other half asks for one of eight element projections under six ways of taking positions, followed by returning the results, summing them, accumulating them, or differencing neighbors. All cases get 16 examples, the same 3M cells and two independent checks of 48 rows each. Each of the four first-hour states faces the same 384 cases.

The [live policy](../../v2/transfer.lisp) takes a private snapshot, compiles type instances once per signature and lets a signed guard choose between two searches. It has an explicit fallback when induction fails. It keeps task terms, returned programs and checking in the same kernel. A separate [direct-placement heuristic](orders-live.lisp) includes originals only if some closed ground operation in the archive can use a subset of these inputs directly at this output type. This is a scheduling heuristic. An operator can also be useful inside a function, or on an argument built by another operator.

| Policy | Integer checked / wrong | Projection checked / wrong | Total | Use, B | With feedback and setup, B |
|---|---:|---:|---:|---:|---:|
| Cold | 72 / 28 | 116 / 4 | 188 / 32 | 4.121 | 4.121 |
| Deployed | 105 / 27 | 103 / 1 | 208 / 28 | 4.117 | 4.122 |
| Retyped | 106 / 40 | 311 / 0 | 417 / 40 | 3.485 | 3.485 |
| Include originals | 160 / 34 | 311 / 0 | 471 / 34 | 3.421 | 3.421 |
| Induced guard | 114 / 32 | 307 / 0 | 421 / 32 | 3.492 | 4.024 |
| Direct placement | 160 / 34 | 311 / 0 | 471 / 34 | 3.402 | 3.403 |

The [replay check](results/orders/replay.tsv) matched all 3,248 earlier held choices and all 3,072 new selections with independently run fixed trials. It compared the chosen view, program, winner, verdict, search, verification and independent checking. The second cost column pays for preparing the new views as well as the original calibration. As throughout this application test, both columns exclude prior X5 training.

On this mix the simple placement test lines up exactly with which generator produced a problem. It gained 311 and lost 28 against cold. It introduced 12 wrong fits and removed ten. It saved 40.64M search cells on the 160 joint successes and saved 718.29M cells overall including setup. The learned choice now **loses** 7.38M cells per application against the unconditionally retyped archive, even before calibration. A larger future volume of the same work cannot repay that comparison. Its advantage in wrong answers remains. Treat each as a useful alternative, with the decision still open on other workloads.

The [task breakdown](results/orders/summary.tsv) gives a more specific limitation. The joined policy found 188 of 192 projected sequences, 60 of 192 neighbor differences and 54 running totals, but only nine scalar sums. A forward sequence transform exposes a separate observation of the unknown function at each position. A scalar reduction hides almost all those observations. Recovering a law about functions does not in itself recover the missing observations.

### Can the known grammar rule out a placement?

A separate [bounded grammar experiment](results/bounded) computes a minimum cost to produce each type from the actual leaves. Starting at the goal with the size bound, subtract the price of a possible parent and the minimum costs of all other arguments to get the remaining allowance for a child. Propagate until both tables stop changing. This works with the packed bank's positive integer prices. Each genuine tree has at least the computed minimum at each node and fits in the propagated allowance by induction from the root. The converse can fail because exact sizes or values can be missing. The tables never prove anything outside that bank.

An [independent exact-size enumeration](bounded-reference.lisp) checked 48,664 reachable operator and size combinations across 1,000 generated grammars, including nonuniform prices. None were lost. In 9,216 validation trials all paired completed searches returned identical answers and program text. At two nodes only a unary operation on a supplied leaf can contribute beyond the leaf itself. The existing last-level check already rejects other result types, and the new accounting bought no reduction in candidates. At five nodes a shared computation reduced cost from 307.54M to 302.36M on deployed ground operators, keeping 166 checked answers and two wrong. In the full archive the cost went from 589.57M to 589.83M and there was one extra success at a cutoff. These figures are for the bank in isolation. I kept this filter in the [experimental freeze](versions/bounds1).


### Scheduler cost in a larger library

The scheduler often needs only the next route. Sorting the whole set asked for the same recursively computed price several times. [The change](../../v2/synth.lisp) takes the first minimum, using each estimate at most once for that choice. After a step any price may have changed. No estimate survives across steps. The same applies to tuple components and open holes of higher-order applications. In the [validation windows](results/profiling/profile.tsv), SBCL attributed 27.9% and 21.6% of inclusive samples to stable list sort for the two large combined scopes. After the change it was 1.0% and 0.8%. These percentages include callees and can't be added to other entries in the same row.

The 192 profiled decisions, then [11,312 complete trials](results/orders-steps1/decisions.tsv.xz) including the 6,320 live policy decisions, agree on the recorded results, charges and programs across versions. In one [timing pair](results/profiling/timing.tsv), total solver CPU over the latter trials went from 3,426.14 to 2,442.60 seconds, with the combined scope down from 829.57 to 446.31. The cold control rose from 79.83 to 83.87. Machine load, data layout and sampling vary. This removes a real cost of the larger scopes without establishing any additional benefit from learning.

# Which results can the kernel trust?

[Findings](../v2_reflective_search.md) · [Index](contents.md) · [Protocol](protocol.md) · [Reproduction](README.md)

## Contract repairs

The original audit's first three [small probes](probes.lisp) now give the following [results](results/contracts/probes.txt).

| Boundary | Observation after the repair |
|---|---|
| Memo reuse across bounds | Size 1 fails with zero memo buckets. At size 5 both warm and cold search return `(+ x x)` in 25 cells. |
| Kernel isolation | Parent and child hold different entry objects. Changing the child's guard leaves the parent guard true. |
| One win in a bucket of 32 identical guard observations | Zero positive targets. The signed variant uses total measured utility, including losses. |

[Memoization](../../v2/synth.lisp) retains replayable terms and rival templates. The key includes the typed inputs, reindexed values, generation, scope, prices and search settings. Hash equality alone is insufficient. Instantiation must satisfy the new problem. Exhaustion, a cutoff and insufficient evidence never become reusable negative answers. [Forking](../../v2/kernel.lisp) copies mutable entry state and keeps the identity of immutable operator definitions. A [compiled entry](../../v2/library.lisp) records its exact overloads and their dependencies. Deleting a name removes callers that would otherwise keep using it. Invalidated solvers, word tables and guards cannot quietly restore those calls.

### When can a stored call be reused?

[One small test](replay-permissions.lisp) distinguishes the permission to repeat an answer from the permission to call it inside a new program. Let the only learned operation be successor. Discovering `succ(succ(x))` takes 225 cells and using the cached answer takes 119. Change the role of the definition to whole-answer replay. [Before the change](results/contracts/permissions-before.txt) the memo returned the nested call in 119 cells while fresh search failed in 55. A change of guard likewise let a warm call skip the unfiltered reserve. The program still agreed with the examples in both cases. That check cannot enforce a grammar.

There was a second path to the same mistake. Add primitive addition and turn off early comparison. A stored replay column became available as a summand, so the kernel solved `2x + 1` and `2(x + 1)` using the very composition that the control excluded.

[Now](results/contracts/permissions-after.txt) a memo, rival or retained hypothesis must respect the current permissions after substitution. Late comparison uses a cursor over terminal calls without storing their outputs as building blocks. A replay can answer a root from variables or literals. Look-ahead and wake catch-up check the arguments as well. Both warm and cold runs fail in 55 cells after the role change and succeed in 260 with the guard and its fallback. Both comparison settings still replay a direct answer for 85 cells and neither solves the two composed tasks.

The earlier X5 controls used separate processes, early comparison and a check of the final replay program. Their scores could not have exposed a live change of permissions. The crossed study includes this repair.

### When a policy has nothing to say

A policy can have a real effect and appear to pay for the wrong reason. In [the small reproduction](advice.lisp), the only useful operation is successor. Computing `x + 6` takes 1,504 cells. [Before the repair](results/contracts/advice-before.txt), adding a table entry with an unreachable key shortened the search bank's allowance to 1,128. At that limit the bank discarded its graph. The solver failed with 342 cells unspent. Separately, an unrelated entry changed the estimated price of a fold from 28 to 7 when holding a fit above the enumeration bound.

The route prior changes which cursor runs next. [The scheduler](../../v2/synth.lisp) now gives every step the remaining allowance, restoring ordinary priority at the first step boundary in the last quarter. A synchronous step can consume the remaining budget. The [hard reserve](../../v2/task.lisp) for tentative filtering still uses two separate searches. Above the size bound the ordinary route prior still applies. The current fit determines whether a confirmation window is open. [All three versions of the table](results/contracts/advice-after.txt) now produce the same solution at 1,504 and charge the same 28 for the fold estimate.

This distinction affects the interpretation of the frozen X5 and reflection experiments. When they compare guidance with an empty policy they can also be comparing unequal allowances for a one-shot bank. The report preserves those historical results. The [admission replay](joint-learning.md#what-did-the-route-policy-actually-buy) measures this effect directly.

### Does a price belong to the model or to a running process?

[Sequence-position specialization](../../v2/uniform.lisp) can store a permutation or selection once per length across requests. In [a two-call example](warm-trials.lisp) the operation drops the first element of a list. The solver needs to drop two. [Before isolation](results/contracts/positions-before.txt) a cold price of 2,625 cells remained in the saved panel when redoing the work on the same solver took 2,503. Without the optional table the comparison cost 2,578. This state is missing from checkpoints and can favor whichever arm runs second.

[Validation panels](../../v2/validation.lisp) and the [workshop](../../v2/agenda.lisp) now exclude the service table. The [reproduction](results/contracts/positions-after.txt) gives 2,578 in all five conditions, while successive ordinary solves with the table still cost 2,601 and 2,479. The X5 driver does not enable the table. The issue affects callers that explicitly opt in.

### A problem keeps its admissible inputs

In the [replay test](review-contract.lisp) every row has `x = y` and the requested projection returns `x`. On that declared domain `y` is equally good. [Before the repair](results/contracts/domain-before.txt) the task solved, the reconstructed copy became underdetermined, and the support comparison counted a miss. A second reconstruction dropped the rectangular-input declaration. In two other cases validation labeled the answer checked despite an input of zero under `x < 0`. This happened both when the bad input was in the given rows and when it was in the independent checks.

The [record](../../v2/record.lisp) now retains both declarations on accepted roots. [Abstraction](../../v2/abstraction.lisp) restores the predicate over the fresh parameters, charges for drawing admissible probes and declines incomplete evidence. [Validation](../../v2/validation.lisp) checks the supplied inputs before solving. Only **after** a solution can it test the judging inputs and compare their outputs. The finite oracle driver checks its input pool once and reuses subsets. None of these paths discards a troublesome row.

[After the repair](results/contracts/domain-after.txt) the projection solves both ways and passes all 16 support checks. Generation and checking now cost 8,652 verification cells, up from 452. Both invalid cases identify row 13. Rectangular input survives the round trip. These support checks use the accepted program to label inputs for an estimated cost. They supply no external evidence of its correctness.

### When a constant can call code

The kernel accepts functions both as inputs and as constants. A caller adds a function `f(x) = x + 1` to the library and supplies it as a constant for use under `call`. [Before](results/contracts/named-before.txt), removing `f` still allowed `(call f x)`. Redefining `f` to subtract one allowed an even more misleading answer. The stored function returned 8 at 7. The bits the kernel wrote for it decoded to a function returning 6. The [reproducer](named-function.lisp) uses an explicit function literal. These constants were absent from the X5 populations.

[Function cells](../../v2/values.lisp) now preserve the concrete operator. The [syntax](../../v2/terms.lisp) for a named value includes its type, distinct from a variable of the same name. An application and a function literal now contribute the same dependency, including inside tuples and sequences. A changed definition invalidates certificates, encodings and eligibility for the [bank](../../v2/store.lisp). A replay entry cannot serve as a function leaf. The [check](results/contracts/named-after.txt) now misses in both invalid cases. The old closure still computes 8. Binary codes remain relative to the dictionary that wrote them. Reusing old bits with a replacement dictionary can still give 6, so the checkpoint identity matters.

### Which calls may remain inside a definition?

[The interface](../../v2/ops.lisp) can keep a helper in compiled bodies while withholding it as a search choice. Select a smaller public interface only after revocations. The kernel validates the captured implementations and records their scope in memo keys. It restricts direct calls even in nested syntax, prepared grammars, the unassisted retry and staged search. It withholds prices and vocabulary evidence that could depend on the missing choice. This control is opt-in. The [tests](../../v2/tests/interface.lisp) exercise both a failed lookup and a successful call through a public definition.

[Six small functions](interface-lattice.lisp) give 729 assignments of public, private and absent roles. The independent parent lists [agree with the kernel](results/contracts/interfaces.txt) on all 360 legal assignments, 369 invalid requests for private access, 2,160 comparisons of direct calls with literals and 2,160 individual revocations. A name with missing prerequisites may be listed, but is unavailable. Trying to preserve that name as an internal implementation fails.

### A name can change price without changing the bank

The [second memo probe](name-prices.lisp) holds the enumerated grammar and rows fixed. Doubling 1 and 2 is cheap to describe if `+` is frequent. Move 128 recorded uses from `+` to `-` and fresh search reports insufficient evidence. [Before the repair](results/contracts/prices-before.txt) the warm answer was still solved. Only the explicit counts were in the key. The reflected counts used as their default were missing. Also, 128 other names outside this local grammar can raise the cost of encoding a program under either flat or usage prices. The cache missed both changes.

[Now](results/contracts/prices-after.txt) the key snapshots the full operator alphabet and actual prices including the unused and minimum prices. It charges one cell per name. Unchanged prices still give a memo hit. In all four changed conditions, warm and fresh runs now agree on status, winner and work. X7's individual name-pricing arm does not enable the memo, and the X5 comparisons use place. Passing those experiments could not detect the interaction.

### Two leaves can have the same column and a different price

A projection can introduce a whole expression as a leaf. Consider one group with value 1. A variable naming that group costs two bits. The literal 1 costs six. Writing the answer directly costs four. Both leaves have size one. The [old key](results/contracts/leaf-before.txt) allowed the literal to inherit the two-bit advantage of the variable. Replaying the answer against the column could never catch this.

[Now](results/contracts/leaf-after.txt) renaming distinct parameters still hits. A projection carrying a literal, a computed name or an alias needs those same terms in order to reuse the evidence. Fresh and warm search both decline the literal. This conservatively forgoes some reuse across equivalent expressions. Conditional fits also carry the context used for confirmation, including projection, ancestry, enclosing depth and the enclosing task's description cost. [The tests](../../v2/tests/kernel.lisp) exercise reuse within each context and refusal across them. The [reproducer](leaf-price.lisp) uses name pricing on a constructed projection. The long X5 studies ran earlier and use search order. They do use the memo within a task, so their exact figures describe the archived implementations.

### Two identical columns can carry different evidence

A [two-row example](prefix-credit.lisp) came out
of the prefix study. Twelve Boolean answers cost 12 bits to transmit.
For two of them a predecessor row suggests an accumulator value. The
prefix search allows a candidate step to use the whole parent
allowance. The current element, `v1`, names a three-bit answer on
those two rows, leaving nine bits of credit.

A separate problem on the very same columns has a two-bit allowance.
It rejects that answer directly. [Before](results/contracts/prefix-before.txt),
a positive memo hit returned `v1` anyway. Checking that it still fits
cannot catch an accounting error. [After](results/contracts/prefix-after.txt),
the solver snapshots the initial allowance and the number of ways the
caller could have posed this problem. It also separates proposal and
comparison settings, including whether prefix inference is enabled.
The [test](../../v2/tests/observations.lisp) requires a positive hit under
the original conditions and a miss under the smaller allowance.

This probe was added after freezing the long runs. Their source
archives retain the earlier behavior. Reproduction of the issue on a
constructed problem gives no incidence estimate for those runs.

### What if the learned law still holds but its terms are out of scope?

Consider `increment(increment(x))`. Learn a tested equation
that covers it. Then move `increment` to replay only. Both sides
retain their previous behavior. The earlier solver applied
generation permissions to the ordinary grammar, but could still
offer the right side of the equation as a complete program. A
rejecting scope guard could be bypassed in just the same way.

| Permission | Earlier result | After checking nested calls |
|---|---|---|
| Ordinary | leaf, 383 cells | leaf, 383 |
| Replay only, no replay evidence | equation, 455 | unsolved, 1,565 |
| Reject in the guided pass | equation, 403 | leaf in plain reserve, 668 |
| Restore ordinary permission | leaf, 383 | leaf, 383 |

The solver now checks permission on a concrete substitution and
at the point where a candidate enters the competition, including
under a binder. The plain reserve deliberately sets aside a
learned scope prediction. It still respects the library role.
[The small program](law-permissions.lisp)
exercises a route that ordinary score comparisons missed.
On the eight second-hour function releases, **all 2,048** task
records agreed across the change, excluding machine timing and
allocation. The [paired data](results/role-review/role-test.tsv)
bound the effect on that measurement. They cannot establish
that each policy was being enforced.

### A changed call policy can change the ambiguity decision

The new [necessary step test](open-programs.md#which-part-of-a-failed-call-must-persist)
changed which programs the solver could review in the time available.
On question 123, setting joint search to ordinary execution gave one
accepted answer. The predicate found a competing pair and abstained.
[Before the fix](results/step-key/before.tsv)
the second search inherited the first decision in 13,446 cells.
Reversing the policies reversed which decision survived. Rechecking
the accepted answer on the examples cannot detect a missing rival.

[After the fix](results/step-key/after.tsv)
switching in either direction produces the same program, rival,
decision and charge as an empty cache under the new policy.
Repeating a policy still costs 13,446. The [key](../../v2/synth.lisp)
now carries the step test when joint search is enabled. The
[regression](../../v2/tests/bindings.lisp) exercises all four modes on
a separate operation. This defect affected callers switching modes
with a persistent memo. The original policy comparisons already
used a fresh task memo for each decision.

### What a word means on a stored problem

One word can partition several types. In [the earlier signature](results/contracts/signatures-before.txt) a length word on Boolean sequences disappeared on the way to the guard learner, even though enumeration knew how to apply it. With a distinct billing account, the same operation on integer sequences charged the surrounding search. The training loop already bound both to the same account. [After the repair](results/contracts/signatures-after.txt) each comparison costs eight cells on the requested ledger. The two label maps are distinct. Conservation now compares columns in a common typed partition. An equal integer identifier in two unrelated partitions is insufficient.

[Recorded signatures](../../v2/record.lisp) and [guard evaluation](../../v2/synth.lisp) use the typed evaluators, with the concrete type, code, label table and any learned definitions in the [dictionary identity](../../v2/vocab.lisp). Changing a dictionary makes a previous word-dependent guard inapplicable. Changing the implementation of a learned summary invalidates the old vocabulary, even if the summary has no verb table. A cached guard decision needs both the predicate that ran and the name it excluded. The latter identifies which search to reopen in the reserve.

### Equations and evidence

[Collision collection](../../v2/laws.lisp) still supplies proposals. A rewrite needs a current [certificate](../../v2/evidence.lisp) for its particular statement and definitions. Exhaustion of finite value domains and closure under faulting substitutions are separate tests. For example, `(try x y) = x` is true on defined arguments. Substituting a division by zero for `x` makes the recovery branch observable. A mere request for a certified book cannot turn an integer sample into an exhaustive domain.

The original [size-five instrument](results/contracts/laws-size5.txt) retained all 2,832 observed laws and issued zero rewrite rules. All 436 public programs were unchanged. This closes the reproduced unsound reduction by losing those reductions entirely. The positive controls matter here. In a small sampled bank only closed terms obtained rules. In the exhaustive three-element field bank 38 of 41 rules had variables. [Regression tests](../../v2/tests/algebra.lisp) check application to instances, fault recovery and lapse after a redefinition.

### When is the same value the same statement?

Two further [examples](law-types.lisp) exposed loopholes in the first repair. The evaluator represents both zero in the field of order three and the integer zero by `0`. Certifying their equality allowed simplification of `x − x` to change its type. Two free variables with the same name and different types could also read the same column. Finally, an old rule retained a pointer to its law. Replacing the statement `try(x, y) = x` with `x + 0 = x` and proving the latter licensed substitution of a fault in the **former**. [The old rule](results/contracts/typing-before.txt) turned a result of 1 into a fault.

[These checks now decline both mismatches and preserve 1](results/contracts/typing-after.txt). Value domains, typed variables and result types are checked before exhaustion. A free variable in a function-space test needs a column at its own type. A missing input, an uninformative all-fault sample or an interrupted agreement supplies no equation. The certificate records the scope of the fault check. A retained rule has to name the very terms of the current statement in one of the two orientations.

A [finite inverse](solver-proof.lisp) exposed an independent route to stale evidence. Replace the inverse of addition by constant zero. [The checker](results/contracts/solver-before.txt) reported an unsound answer and left the successful proof attached. Give the wrong inverse a guard whose computation runs out of fuel and it declared the answer sound again. A timeout had the same effect as a false guard. [After repair](results/contracts/solver-after.txt) editing the answer disables its use, the counterexample revokes the proof and an interrupted guard leaves an undecided case. An exhaustive proof requires a nonempty set of applications, a well-typed statement and completion of the guard, uniqueness, forward and answer checks. The heuristic reading of an inverse still only suggests a program.

These are API and evidence tests. I found them after freezing the crossed experiment. Its learner uses typed terms constructed by the kernel and restores tested inverse proposals. It does not edit a certified law or inverse in place.

### Search and acceptance

[Task solving](../../v2/task.lisp) distinguishes an offer, a winner, an independently verified answer and a row in the derivation record which is eligible for learning. The readers consume accepted roots. Rechecking a term includes the typed inputs, ordinary rival checks and contractions that delete an operation. Two different defined outputs on a generated input can expose ambiguity. A held answer at cutoff can still be accepted under the confirmation policy. There is no general minimum-size guarantee.

Empirical filters are tentative. On a miss the fresh plain pass gets at least one quarter of the search allowance. A provisional cohort can get less, according to the fraction of training work with structural support. A soft route ordering instead yields at a step boundary and reuses paid work. A tentative fit can still win and turn out wrong. This is a fallback budget, with no promise to recover every old answer.

The typed stress test used 1,400 tasks in each of two conditions. It exercises shadowing, sequence nesting and unusual leaf names, with independent replay of emitted solutions. [The totals](results/typed/summary.txt) were 981 and 978 solved. This checks implementation consistency, without an inference about hidden task semantics.

### Evidence crossing an abstraction boundary

The [path count test](path-count.lisp) found two omissions while I was testing the transfer of X6 definitions. A projected problem can receive an offer from an independently counted search. The caller looked only at the child's ordinary comparison count. A fit charged as one of 128 alternatives [appeared to be first](results/schemes/before.txt). A higher-order operator can also have several placements of the data arguments. A single name was counted once even if the solver tried several such placements.

The [corrected accounting](results/schemes/after.txt) takes the larger of the explicit multiplicity and the ordinary comparison count, which may overlap. It counts type-compatible placements before consulting the targets and includes the reserve. In the second fixture only one of three placements permits a fit. The root charge for the same program changes from 2.585 to 4.170 bits. This correction addresses these two specific omissions in the search-order estimate. It does not prove the entire adaptive search has a prefix code.

### Which positions can start a recurrence?

A fresh X5 control exposed a bad inference in [position search](../../v2/synth.lisp). A proposed map links position `i` to an earlier position `c` or marks `i` as a root. For a fold of stride `s`, every edge must have distance `s`, **and** the roots must be exactly the positions `i < s`. The original test checked only the edges. For example, copy the input prefix and then append one fewer zero than its length. On the padded suffix the step “return zero” works with unit stride. Starting that fold at index zero also overwrites the copied prefix.

[Six synthetic rows](stride.lisp) suffice. The [old solver](results/contracts/stride-before.txt) offered the wrong fold, caught the error, then solved the task another way. The [repair](results/contracts/stride-after.txt) verifies the complete root set before using the factorization. It eliminates the bad offer on all eight sample sizes. The independent acceptance check and the zero-refusals gate both remain in force.

The original failure was on `transfer-00129` in the new work-matched comparison. I inspected that case. I stopped all eight [pilot learners](results/contracts/pilot.tsv) and restarted from primitives, keeping training and scoring on the same version. Their last committed states account for 35,619 jobs, 431,415,002,999 cells and 17,618 CPU seconds outside the reported comparison. Those are lower bounds on pilot expense. They exclude unfinished work and scoring.

### Repeated review of the same input domain

For a rank-three input, drawing one synthetic cell used to copy and scan the flattened example pool again. The [probe generator](../../v2/probe.lisp) now computes the ranges once at each position in the input type. It still draws a fresh value at every position. The [stream comparison](probe-stream.lisp) produced 2,096,477 identical bytes from 32 seeds, interleaving standalone and grouped draws, including empty containers, tuples and opaque function identities. No test was removed.

In four timings of 2,400 probe inputs of rank three, the [old generator](results/value/old-probes.txt) took 4.73 to 9.40 CPU seconds and allocated 1.86 GB each time. The [new one](results/value/new-probes.txt) took 9.65 to 10.29 milliseconds and allocated 6.12 MB. This is an isolated benchmark. Across an entire run of 216 sequence problems with counterexamples, CPU time fell from 55.37 to 11.71 seconds at the same 195,069,446 cells. On the first 200 ARC training grids the CPU times were much closer at 188 and 187 seconds. [The archived runs](results/value/arc.tsv) agree on every program and every charge. The kernel's cell measure omits the host cost of generating these inputs. This change by itself gives no evidence for learned search.

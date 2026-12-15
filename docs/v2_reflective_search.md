# Reflective search in the v2 kernel

[Protocol and changes of plan](v2_reflective_search/protocol.md) · [Reproduction guide](v2_reflective_search/README.md) · [Original audit](v2_integration_audit.md) · [Plan](plan_v2c.md#112-next-in-order)

## What changed

**The kernel now reuses work in several independently testable ways. General compounding remains unproved.** The strongest example within a problem is a small certificate that many completions must fail. Across problems the strongest evidence is for retaining an operation and finding a new way to call it. A model trained to decide when to call it can still undo the benefit. In the original four X5 runs, every learner recovered the reference set in an hour. None beat its one-hour release at ten hours on cost, checked solves and errors together.

| Question | What a caller can rely on | Where to see the limit |
|---|---|---|
| Can a previous answer or equation be reused? | [Memo and law checks](v2_reflective_search/contracts.md#contract-repairs) reject stale prices, scope and definitions. A sampled equation can propose an answer that must still be tested. | A finite sample cannot establish unrestricted substitution. The sounder integer treatment loses the old pruning. |
| What persists during a search? | [Separating rows and support](v2_reflective_search/partial-search.md#local-search-and-persistent-structure), [equivalent partial programs](v2_reflective_search/transfer.md#equivalence-of-unfinished-programs) and [constraints on a missing function](v2_reflective_search/joint-learning.md#what-can-an-answer-tell-us-about-a-missing-function) allow families of alternatives to be tested together. | The rejection depends on the allowed completions, rows and requirement. [Learning a partition](v2_reflective_search/partial-search.md#transfer-of-conditional-factorizations) can cost more than it saves. No general logarithmic bound follows. |
| Does reflection change the library? | The [agenda](v2_reflective_search/library-policy.md#learning-from-the-call-graph) records attempts, asks for examples, proposes definitions and prices groups, omissions and guidance. The [one-hour and ten-hour comparison](v2_reflective_search/compounding.md#x5-recovers-the-reference-set-in-the-first-hour) starts with no library. | [Giving it recurring structure](v2_reflective_search/compounding.md#does-an-operation-survive-a-change-of-context) and [changing the curriculum](v2_reflective_search/compounding.md#the-three-pass-coarsening-test-fails) expose losses concealed by catalog recovery. |
| Can the kernel guide itself? | The kernel calls its own synthesis machinery to propose Boolean policies. Measured [vocabulary](v2_reflective_search/library-policy.md#x4-and-the-reach-of-a-vocabulary), [route and replay](v2_reflective_search/library-policy.md#x7-and-the-cost-of-a-wider-grammar) and [scope](v2_reflective_search/library-policy.md#can-the-kernel-recognize-where-a-library-belongs) interventions separate these effects. | Tentative guidance has a reserve on failure. A convincing wrong fit can still preempt the reserve. Results depend on the task distribution and the available budget. |
| Do higher-order operations help? | [X6 passes](v2_reflective_search/depth-and-store.md#x6-passes-the-stated-depth-two-test) on its stated criteria. [Inside X5](v2_reflective_search/joint-learning.md#how-much-relation-search-reaches-an-x5-task) the same learned operations become more useful when a later consumer can constrain the missing argument. | Several methods that help on exact law sides fail on new contexts. Discovery, admission, and use are distinct decisions. |
| How far does self-reference go? | [X8](v2_reflective_search/depth-and-store.md#x8-can-describe-several-operations-of-its-own-store) found three programs implementing operations on store data. | The programs run on explicit encodings. The kernel still uses host implementations for its store. |
| Can the solver request counterexamples? | [Finite oracle trials](v2_reflective_search/counterexamples.md#two-uses-of-counterexamples) charge for every question, recheck answers, and keep the final judge separate. | This requires an actual oracle. [Grid search](v2_reflective_search/grids.md#rectangular-inputs-positions-and-values) gets only the demonstrations and declared domain. |

Read the evidence by question. The rest of this report also preserves unsuccessful designs, alternative accounting conventions and frozen implementations. The [current interface](../v2/README.md) lists the options that survived. For the distinction between experiment code and the running kernel, see [the source manifests](v2_reflective_search/versions).

## Where reuse actually pays

On six [problems with four relevant coordinates](v2_reflective_search/partial-search.md#a-refutation-before-enumeration),
ordinary search spent 7.73M cells. Remembering which two rows a
candidate failed to distinguish brought that to 7.72M. Using the
same evidence to **choose the next coordinate** brought it to
4.48M. All three got all six right. A second test needed different
inputs on different sides of a guard. One conditional split
solved twelve tasks on which all four unsplit controls timed out.
These are small, constructed examples. They illustrate a general
design decision. Give a learned fact a specific consumer that
can change the next search.

For example, in `g(f(x)) = y` an observation can demand
`g(v) = y` under the condition `f(x) = v`. Every candidate
pair that preserves a contradictory observation can be rejected
together. Change the earlier answer and the solver has to
reconsider the consequence. The implementation can keep a
[small record of the relevant calls](v2_reflective_search/open-programs.md#which-part-of-a-failed-call-must-persist)
or [re-evaluate one row](v2_reflective_search/open-programs.md#reusing-one-row-when-an-answer-changes).
The same subprogram may remain useful as a child of another
expression. This is the useful generality of equivalence modulo
conflict here. It requires no distinguished graph pattern.

### A library has several consumers

The [first function study](v2_reflective_search/x5-releases.md#when-can-an-old-operation-take-a-new-function-as-an-argument)
is a good example of both the benefit and the limit. Eight
ten-hour learners reached 959 checked and 110 wrong across
2,048 decisions, up from 950 checked and 115 wrong at one hour.
The later releases saved 114.88M service cells on those same
tasks, including 99.00M on common successes. The orders and
learners share 128 recipes. The 95% interval from resampling
whole recipes together was 25.86M to 203.94M saved. Learning
between the two releases cost another **3.43 trillion cells**.
The test shows a cheaper later service on that distribution.
It also shows how far the learner is from recovering its cost.

Using the later dictionaries without guidance gave 966
checked and 111 wrong. Restoring guidance saved work while
losing seven net checks. No final search used a wake bank for
the vocabulary in this study. The [separate X4 tests](v2_reflective_search/library-policy.md#x4-and-the-reach-of-a-vocabulary)
find settings where a vocabulary helps. Giving it credit for
these X5 savings would be a mistake.

One effect of [separating the archive from the active library](v2_reflective_search/compounding.md#x5-recovers-the-reference-set-in-the-first-hour)
is that recovery can look complete while deployment is sparse.
The 51 recovered operations had their own demonstration tasks.
The kernel never saw their names or implementations as seeds.
Its synthesis routes still encode substantial prior knowledge.
See [the accounting by creation and dependency](v2_reflective_search/compounding.md#how-many-bits-came-from-generic-search)
and [what a caller contributes independently of a helper](v2_reflective_search/x5-releases.md#is-a-good-dependency-a-good-search-choice).

### Which parts of the plan survive harder checks?

* **X5 has a working agenda and a mixed result.** The original
  four learners recovered the reference set. The hour-ten
  comparison, [independent replication](v2_reflective_search/compounding.md#which-changes-survive-an-independent-ten-hour-run)
  and harder studies report the losses as well as the gains.
  Repeating a search for longer can increase the number of
  remembered answers without improving the next new task.
* **X6 meets the stated gate.** A learned scan that ignores
  its accumulator implements map. It saves 30 bits in the
  [joint description](v2_reflective_search/depth-and-store.md#x6-passes-the-stated-depth-two-test).
  Map fusion survives fresh functions and inputs. Transfer to
  tasks with several missing arguments depends strongly on
  which parts of a learned equation can be reused.
* **X8 remains exploratory.** [Three of five operations](v2_reflective_search/depth-and-store.md#x8-can-describe-several-operations-of-its-own-store)
  were synthesized on explicit store data. Host code still
  runs the store.
* **Counterexamples can help when an oracle exists.** With
  three initial examples per composition, a [finite oracle](v2_reflective_search/counterexamples.md#an-external-finite-oracle)
  reduced 57 wrong answers to one by checking the first fit.
  Asking for separating examples and trying again increased
  checked answers from five to fifteen, still with one error.
  The solver never used test rows for those questions.
* **ARC-AGI-1 remains difficult.** On the [reserved half of
  the public training set](v2_reflective_search/grids.md#arc-agi-1-on-the-reserved-half),
  ordinary search with a rectangular input contract gave six
  checked and one wrong. Joint address and value search with
  that contract gave **12 checked and three wrong in 200
  tasks**. These runs used demonstrations only and made one
  prediction at most per task. This is separate from the
  official evaluation split.

### What I repaired before trusting these measurements

[The contract tests](v2_reflective_search/contracts.md)
cover interrupted searches, memo scope, isolated forks, guards,
bound variables, rival checks, changed operator definitions,
function literals and the distinction between a private and a
revoked dependency. In the [earlier law audit](v2_integration_audit.md)
113 of 436 programs stopped fitting after normalization.
[Repeating the instrument](v2_reflective_search/contracts.md#equations-and-evidence)
preserved every program. This conservative result came from
withholding all rewrite rights on those sampled equations.
A positive finite-field test still produced 38 rules containing
variables. A finite sample can suggest a program for checking.
It cannot decide all future substitutions.

## What counts as a result

The baseline is `2e896cdcfb2ad718bc82706ee92599b8cdb196c4`. The code, experiment drivers and dated checkpoints in this report follow the [integration audit](v2_integration_audit.md). The audit describes the earlier revision. Several experiments ran from frozen versions while later experiments were being designed. The [manifests](v2_reflective_search/versions) identify exactly which source and generated inputs to restore. The [protocol](v2_reflective_search/protocol.md) distinguishes measurements planned before looking at results from follow-ups suggested by those results.

A **fit** agrees with the given observations. A **checked solve** also passes the named independent checks. An **impostor** is an accepted program that fails a check. Different experiments have different checks. For example, when reporting recovery under both ordinary and wider inputs I count a failure on either sample as wrong. A counterexample refutes a hypothesis. Failure to find one on a sample gives no general proof.

The primary cost is cells. In a VM computation this means operator applications on rows. The ledger also assigns weights to indexing, sampling and other host operations. These are cost estimates. They miss effects such as locality, hash collisions, garbage collection and compilation. I report training, subsequent solving, verification and scoring costs separately wherever the instrumentation permits it. A ratio above one on **common successes** means the new method spent fewer cells in total on tasks both methods got right. It says nothing about tasks lost, new wrong answers, or what it cost to learn. Total workload includes misses.

## Where to find the evidence

[Full index](v2_reflective_search/contents.md)

* [Which results can the kernel trust?](v2_reflective_search/contracts.md)
* [Local search and the consequences of a failure](v2_reflective_search/partial-search.md)
* [The call graph, the vocabulary and the cost of guidance](v2_reflective_search/library-policy.md)
* [X5 from an empty library](v2_reflective_search/compounding.md)
* [Abstraction over functions and programs about the store](v2_reflective_search/depth-and-store.md)
* [Bringing a definition to a new type or input distribution](v2_reflective_search/transfer.md)
* [Using a requirement to divide a search](v2_reflective_search/requirements.md)
* [Solving for missing function arguments](v2_reflective_search/open-programs.md)
* [Finding where a function argument belongs](v2_reflective_search/learning-arguments.md)
* [What a library and a solver can learn together](v2_reflective_search/joint-learning.md)
* [Learning from counterexamples and asking for more information](v2_reflective_search/counterexamples.md)
* [Positions, values and ARC-AGI-1](v2_reflective_search/grids.md)
* [Comparing the deployed X5 releases](v2_reflective_search/x5-releases.md)
* [Which equations can be opened?](v2_reflective_search/open-contexts.md)
* [Learning a grammar from solved problems](v2_reflective_search/learned-grammars.md)
* [Sharing searches for sets of positions](v2_reflective_search/position-results.md)

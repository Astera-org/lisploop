# Abstraction over functions and programs about the store

[Findings](../v2_reflective_search.md) · [Index](contents.md) · [Protocol](protocol.md) · [Reproduction](README.md)

- [X6 passes the stated depth-two test](#x6-passes-the-stated-depth-two-test)
- [X8 can describe several operations of its own store](#x8-can-describe-several-operations-of-its-own-store)

## X6 passes the stated depth-two test

The [gate log](results/depth/principal.log) gives the programs, bit counts and checks. Start with the primitives and the 61 catalog specifications. The learner gets anonymized tasks and separate finite oracle and admission samples. It obtained 50 accepted instances in the initial search. No map implementation, pre-built library or target equation was supplied. The scorer recognizes the map behavior after discovery.

[Anti-unification](../../v2/abstraction.lisp) proposes a definition and function arguments. For a candidate with a different body but the same signature, also try the function arguments exposed by other groups. Substitute each, run it against the corresponding instance and count only one use per program. For the definition below the original syntactic group by itself **cost** 36 extra bits. Joining across representations found seven profitable uses. They save **30 bits net**, including the 67-bit definition.

```lisp
(scan 0 (lambda (v0 v1) (call f v1)) $0)
```

The accumulator is ignored. The result applies the supplied function independently to each element. The learner named it `hof_19`. Across five nonoverlapping groups the total fell from 2,612 to **2,270 bits**. This comparison encodes each definition in order, recomputes name widths for the final dictionary, and round-trips each chosen instance through the codec. Removing each definition costs 198, 74, 30, 24 and 16 bits respectively. These are description lengths for this corpus. They exclude the learner, its search history, tests and machine code. The general instance machinery can also try new representatives by changing prices. This result used the argument join, without a search for alternative programs at every site.

[Function-space search](../../v2/function-space.lisp) enumerates terms over columns of closures. A new term colliding with an earlier one on the observed grid proposes an equation. The grammar contains in-scope operations accepting a function, and the two sides must use every supplied input. For the unary pair the learner saw two collisions, one distinct tested equation after deduplication, and 127 classes. In mathematical notation the equation says `map(p ∘ q, xs) = map(p, map(q, xs))`. The two sides use the learned operation once and twice respectively. In another evaluator on 864 additional rows including piecewise functions, 707 defined outputs and 157 faults agreed. Varying either function independently can change a defined result.

A second search paired a binary function with a unary one. Its closure-body grammar was expressly restricted to calls and variables. Of 17 observed collisions, 13 distinct proposals passed fresh tests, including pushing a map into a fold or scan. All 13 still agreed on 2,592 additional rows apiece. Only 12 passed the stronger independent sensitivity check. Projection identities occur too. The original tested set supplies proposals, with both sides checked again wherever they are used. None has rewriting authority. In particular, agreement of statuses on a finite grid cannot prove a rule about the order of failures.

Acquiring the instances and abstractions took 86,530,351 cells. Checking the compiled calls and generating probes took 212,276. The unary and mixed algebra searches took 633,052 and 2,798,453. These charges omit some host work such as compilation. The two exact downstream compositions fell from 70,449 and 70,259 search cells with primitives to 12,644 and 12,388 with the dictionary and to 5,261 and 6,423 with the equation route. That route added 294 cells on the parallel-sum control. An equation that exactly reproduces a requested answer is a weak transfer test.

### Beyond the exact examples

The [independent generator](../../v2/gates/make-x6-transfer.py) gives the solver 24 rows and a 1M-cell search allowance per case, no oracle. Search sees function **values**, including code it can execute. Templates, recipes, labels and 200 additional grading rows remain outside search. All arms submit before a separate VM grades the answers. I also compiled the reference expressions separately to ordinary VM primitives and reproduced [all 46,592 two-function rows](results/depth/reference.txt) and [all 47,712 three-function rows](results/triple/reference.txt), including those of unsolved problems.

Eight of the 208 two-function tasks agree across all 224 rows with a complete law side after type-correct binding. The other 200 include new contexts. They share a language with the discovery experiment. Its typed biases matter. A test on unrelated higher-order programs remains open.

| Scope on the other 200 | Checked | Wrong | Changes vs five functions | Work with verification |
|---|---:|---:|---:|---:|
| Primitives | 21 | 0 | +0 / −24 | 183.51M |
| Five discovered functions | 45 | 0 | — | 168.66M |
| Also offer equations at the root | 45 | 0 | +0 / −0 | 168.67M |
| Add short sides as ordinary names | 49 | 0 | +10 / −6 | 164.00M |
| Add the other sides | 49 | 0 | +10 / −6 | 165.57M |
| Five and short sides in packed search, five in general | 66 | 0 | +21 / −0 | 143.60M |

The [first comparison](results/depth/summary.tsv) shows a clear limit. The root equation route helped on the eight matches, solving all eight against seven and cutting their cost from 1,829,701 to 201,877. On the remaining problems it only added overhead. Short sides introduced eleven unique definitions costing 941 bits. Taking the other side gave fourteen costing 1,437 bits. Either extension appeared inside 20 successful programs below the root. All six lost cases ended unsolved at the 1M cap. Merely having an alternative program available can consume enough search to displace a late answer.

For a control I drew eleven names from the observed function classes, matching the slots' types and argument order. Across 32 draws the [random sets](results/depth/draws.tsv) averaged 40.38 checked answers on these 200. Matching every size exactly raised that to 42.56, best 48. The size-matched draws already included an average 4.91 of the classes occurring on a law side. This makes repeated structure useful for nominating calls within this experiment. It gives no general rule for which side to name.

In the [placement comparison](results/functional/summary.tsv), the six losses disappear when the new names enter a second search space. The [packed graph](../../v2/forest.lisp) can now consume supplied functions. It compares closure programs and environments by identity of the term and equality of captured data. Two different inputs taking the same closure on the first row can split on a later one. Only ground results enter the graph. The new `basis` field of `scope-policy` restricts primitive choices to a subset of the current grammar. In this experiment it includes every in-scope primitive consuming a function. No test for a particular task or operator name is involved. On all 208 problems this yielded 93 checked with just the five discovered operations, and 105 with short names available in the packed view. The ordinary grammar kept the original five. No answer was lost relative to the five alone.

### Transfer to three functions

After the first 208 tasks became development data, I fixed the ordinary dictionary and let the existing [admission code](../../v2/validation.lisp) select among the eleven new names for the packed bank. It removed each name in turn and repeated the process until every survivor earned its place. The whole dictionary still had to improve the starting scope. Five survived. Selection cost **2,019,515,513 cells** including the work spent testing rejected names. It kept fold and scan compositions and dropped the whole unary fusion name.

The [new test](results/triple/summary.tsv) required all three supplied functions to matter on a disposable frame and excluded duplicates under permutation of like-typed inputs. Each expression contains three to five operations. The new hidden rows use piecewise functions. No complete law side matched. As before, the larger allowance for an unconstrained ordinary grammar is shared with any packed search, never supplemented. A dense bank uses all 24 rows, rebuilding uses a growing set of counterexamples, and packing reuses the alternatives in the graph as that set grows.

| Method | Checked / 213 | Wrong | Search | With verification |
|---|---:|---:|---:|---:|
| Primitives | 8 | 0 | 206.96M | 207.02M |
| Five higher-order functions | 22 | 0 | 198.69M | 199.45M |
| Also offer root equations | 22 | 0 | 198.71M | 199.46M |
| Short names in general search | 42 | 0 | 187.82M | 189.92M |
| Other sides in general search | 42 | 0 | 188.68M | 191.76M |
| Packed primitive function consumers, no library | 16 | 1 | 196.26M | 196.39M |
| Packed primitive consumers and five learned functions | 67 | 3 | 147.08M | 149.39M |
| Also eleven names, dense | 32 | 0 | 189.59M | 190.93M |
| Also eleven names, rebuild | 66 | 2 | 153.81M | 156.47M |
| Also eleven names, packed | **91** | 3 | 131.11M | 134.60M |
| Also five selected names, packed | 89 | 3 | 129.18M | **132.22M** |

The [paired results](results/depth/pairs.tsv) separate two effects. Compared with the same packed search without the eleven names, introducing them gained 25 checked answers and lost one. All 25 gains called an extra name and 20 called one below the root. On the 66 common successes cost **rose** from 6.63M to 9.96M. The overall saving came from replacing expensive misses with solves. The [size-matched draws](results/depth/draws.tsv) averaged 72.63 successes and peaked at 81, with no size discrepancy. Uniform draws averaged 61. The class discovered through a recurring execution pattern can supply a good building block even when both sides of the equation are far from the final answer.

The shorter vetted list saved another 2.37M over using all eleven. It gained three and lost five. At this rate it would take **852 more workloads** of 213 such tasks just to pay for selection against using all eleven, ignoring differences in the value of the answers. The comparison against using none of the eleven gives 118 workloads plus discovery. The gate's compression and two-function requirements are met. General payback and reliable selection are still open. The result also shows a depth limit. With all eleven, just 16 of the 96 five-operation problems passed. The [runner](../../v2/gates/x6-depth.lisp) keeps these dictionaries experimental. It does not insert them in a fresh kernel or give them to X5.

### A different consumer of the same equivalence classes

The three wrong answers in the packed variants arose from shared algebraic structure in the supplied functions. On task 85 both binary functions commuted. On 98 both allowed interchange of the last two inputs to a nested call. On 155 the coefficient of the first argument happened to equal the square of the second coefficient modulo each function's modulus. Each identity hid a difference in the expressions. Recombining those same functions could never break that identity.

The [diagnostic](ambiguity.lisp) completes the derivation graph up to the proposed program's size. On a fresh input **without its label**, partition the target class by its possible outputs. For a different defined output, check a representative against the actual given examples. On the first failed row split only the remaining alternatives in that class, then try again. A disagreement needs two programs that fit all given rows and give distinct defined results on the probe. The [independent replay](check-ambiguity.lisp) reconstructs both programs and checks that input. An interruption or absence of a witness conveys no guarantee.

The [observed outcomes](results/ambiguity/summary.tsv) motivated a controlled experiment. With 16 probes, resampling functions from the examples flagged none of the three errors. Generating new functions with the typed enumerator found all three on both dictionaries, but also found one rival on a good answer in the two-function battery. Among 1,536 ordinary stream trials, abstaining on every disagreement would lose two good answers and prevent one error. The check hit its work ceiling in 327 of those stream trials. The affected expressions supplied the rationale for the next experiment. They are development evidence.

### Is a question worth buying?

I froze the five selected names and generated 16 new sets of examples per expression. The familiar block uses the previous 213 recipes. The new block contains 160 more recipes outside the earlier fingerprints under argument exchange. The four-operation unary stratum had no new cases. Each task could make **one** membership query after ordinary acceptance. The oracle in a separate process saw only the requested input and a reference program. On a defined contradiction the learner had to solve again with the new row, using what remained of 1M cells across search, selection, prediction and querying. The questioner never sees test labels. The 200 scoring rows were generated after submission. The [results](results/questions/summary.tsv) are repeated trials of the same recipe sets.

| Recipes | Decision | Checked | Wrong | Questions | Contradictions | Repairs | Total with verification |
|---|---|---:|---:|---:|---:|---:|---:|
| Familiar | Submit | 1,505 | 19 | 0 | 0 | 0 | 2.097B |
| Familiar | Abstain on a split | 1,502 | 10 | 0 | 0 | 0 | 2.242B |
| Familiar | Ask first fresh input | 1,514 | 1 | 1,524 | 18 | 9 | 2.121B |
| Familiar | Ask on a split | 1,513 | 10 | 12 | 9 | 8 | 2.245B |
| New | Submit | 977 | 8 | 0 | 0 | 0 | 1.721B |
| New | Abstain on a split | 973 | 3 | 0 | 0 | 0 | 1.826B |
| New | Ask first fresh input | 980 | 2 | 984 | 6 | 3 | 1.744B |
| New | Ask on a split | 980 | 3 | 9 | 5 | 3 | 1.828B |

The closure pool added 86,468 cells per repetition to methods using it, equally for both question policies. Counting the measured reference evaluation, the cheap unconditional question won on total work and errors. Selective questioning saved 975 queries on new expressions. It would break even in work if a query had an **additional** fixed cost of about 87,010 cells, before assigning any cost to the extra wrong answer. This is a reason to keep separate decisions about finding an ambiguity, requesting a label and rejecting an answer. The experiment needs a real membership oracle and gives no permission to read an ARC test output.

### Can the solver discover both missing arguments of a learned equation?

[Hide the functions from the solver](open-contexts.md) and give it eight ordinary examples per task. Retain the shorter side of each tested X6 equation as a possible context. One learned expression places a call after a fold. It supplied four additional checked programs on the second of two 96-task draws. The first draw lost one answer against ordinary joint search. Against using only the library, the same intervention gained four, lost four, retained eleven wrong answers and cost another 7.83M cells. Naming the expressions in the library gained one net success at an extra 20.76M. None of the gains from the inline expressions was on a three-operation task. Finding a useful expression and recognizing when to spend work on it are separate problems.

The comparison also caught [a defect in fallback](open-contexts.md#a-change-in-the-reserve-can-look-like-a-change-in-knowledge). A set of equations with no possible type assignment could still take time from the primary search. The corrected screen runs before the budget decision. It cannot guarantee that a possible assignment deserves the work.

### What must a missing function return?

[Interpret the call on unknown replies](open-contexts.md#what-must-an-unknown-body-return).
For example, two equal list elements may require equal decisions
from a filter. Giving its predicate an index changes that conclusion.
The solver can reject an entire assignment of arguments, or ask
the grammar an already settled question before looking for a body.

In an initial test on eight frozen X5 models, one such question
per new search tree gained 20 checked answers, lost none and saved
1.7% including misses and verification. All 20 gains survived
additional inputs that overturned 16 other accepted answers. These
are 12 distinct recipes. Asking all the questions lost five answers.
On two hidden-function panels, adding one question to the shorter
equation sides cost more with no gain. This is a local,
problem-dependent saving. It does not establish compounding.

### Can a call answer a question that depends on another call?

The [conditional search](open-contexts.md#when-a-reply-determines-the-next-question)
keeps a shared prefix of an unfinished evaluation. For example,
once every candidate in a branch agrees that `f(x) = v`, the
branch may require `g(v) = y`. On two additional draws of
hidden-function problems the short side of learned equations
improves from 107 to 114 checked solves in 192 tasks, with
7.33% less total work. Wrong fits rise from six to seven.
All seven gains survive stronger checking. On the eight frozen X5
models no program changes and savings fall below 0.001%.
`--required-answers dependent` is available as an experiment.

## X8 can describe several operations of its own store

The [self-description experiment](../../v2/gates/x8.lisp) exposes integer columns, index maps, masks and sizes as ordinary VM values. For each operation the host implementation produces 64 examples. A fresh kernel has 50M cells, no installed entries and no operation label on the task. Only **after all five searches** does the [checker](../../v2/gates/x8-check.lisp) load the hand-written VM definitions. It also reads back the discovered programs through their typed bit codes. Interpreted and compiled evaluation must agree on both the returned value and the work count. There are separate low-fuel and invalid-address checks.

| Store operation | Outcome | Acquisition incl. review | Small checks | Wide checks | Written VM bits | Found bits |
|---|---|---:|---:|---:|---:|---:|
| Reindex a column | Accepted scan | 17,258 | 389 | 512 | 44 | 31 |
| Partial reindex with a default | Accepted scan | 280,156 | 1,748 | 512 | 55 | 42 |
| Collect into fibers | Withheld | 1,219,508 | 944 | 512 | 71 | — |
| Return a subspace's map to its parent | Accepted selection | 14,101 | 15 | 512 | 32 | 32 |
| Dependency mask on one key | Unsolved | 50,000,000 | 85 | 512 | 162 | — |

[All five written implementations, the three accepted answers and both collection candidates](results/x8.txt) pass the small and wider tests. The wide inputs have at least one vector longer than any training vector. Collection is instructive. One candidate uses the length of the column, the other the length of its outgoing map. On the host domain those are equal. The rival check is free to vary them independently. Given one value and two indices, the two candidates disagree. One faults. This is a reason to express the contract on valid inputs explicitly. Crediting either withheld proposal as a checked solve would hide the limitation.

A hand-written quadratic dependency test spent 1,330,812 cells on the wider examples. Its compiled version took about 14.3 μs per input on this run against about 1.0 μs for the host. The host's visit estimate omits hashing and allocations. The code is evidence of expressibility and limited self-description. The search engine continues to use host store operations. The experiment gives its programs data derived from a store, with no access to live search state or authority to edit their own evaluator.


### Is there a legal input that distinguishes the rivals?

[The second experiment](results/x8-review.tsv) varies only the information given to review. The host requires the outgoing map and source column to have the same number of entries, including for dependency. Tell the reviewer that fact with a VM predicate on the inputs. Search never receives it as a candidate, hint or source of labels. The predicate has to be defined and true on every observation, including any supplied counterexample rows. On unlabelled draws it may reject inputs. A fault or fewer than the requested 200 admissible probes in 12,800 draws leaves a fit underdetermined.

Across ten seeds, collection went from **ten withheld to ten accepted**, all correct on 944 small and 512 wider cases per seed. Search spent exactly 9,548,454 cells in each condition. Total charges increased from 9,827,432 to 10,556,283. Dependency still failed ten times in each condition at 50M. See the [control](results/x8-control.txt) and [restricted review](results/x8-aligned.txt). The new information was a **declared** domain. The kernel did not infer it from coincident lengths.

[One regression](../../v2/tests/discovery.lisp) gives the same rows with `x = y` to three reviewers. Without a condition they cannot distinguish which input to copy. With equality declared, either input works. With only `x² = y²` declared, the reviewer finds `(7, −7)` and still withholds the answer. A domain can be supplied as `:domain` to [read-task](../../v2/task.lisp). The default remains unrestricted. Supply a ledger to include predicate and review costs. Code that uses a program learned on a restricted task outside its domain must justify that use separately.

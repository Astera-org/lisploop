# Experiments following the v2 integration audit

Baseline is `2e896cdcfb2ad718bc82706ee92599b8cdb196c4`. The [audit](../v2_integration_audit.md) and its logs freeze the starting observations. The working tree is the experimental overlay. Before architectural work, the local `cccc 1.9.2` tool reports 4,363 points, maximum 25. Aim for a net increase of at most 250 for evidence and isolation, 450 for general search mechanisms, 250 for depth two and 500 for the agenda and its persistence. Measure and report excesses. Include gate-only logic in the experiments, keep reusable mechanisms in the kernel.

## Decisions before measuring

- Re-run the two state failures, sampled-law instrument, regressions and public floors. Finite proofs must still enable rewriting. Include faulty substitutions, stale evidence and unseen rows. A returned program must pass the independent evaluator.
- Test persistent structure at three scales. Compare work on repeated contexts within one problem, on fresh inputs to a learned abstraction and across whole held-out task families. Choose semantic witnesses that can be independently rechecked. Comparing only identical failed programs would miss the point.
- Use the audit's four X7 arms on the same folds, plus independent controls where the gate's four-column mode omits them. Include full workload, sound, impostor and mutual-solve measures. Compare paired X4 results and account for vocabulary construction. Preserve regressions, keep gates and pinned answers fixed, and distinguish held-out function correctness from fit.
- For X6 require positive net description savings on accepted solutions, accounting for the definition, and a two-function law surviving new inputs and new functions. Supply a typed grammar and data. Neither the map body nor a law template may be given to the learner. A finite test licenses proposals only.
- For X5 start with primitives and ordinary task data. Use the checked-in library's names as a recovery checklist for scoring only, report all 61 external tasks too, and distinguish this target from the historical v1 library. Exclude reference-dependent row selection. Separate task acquisition, validation, final scoring and transfer. Count failed attempts, meta-search and checks. Report one- and ten-hour checkpoints separately from short smoke tests. Ablate each admitted entry, including dependency closure. Charge the agenda for learning even when it fails to pay back.
- Use a harder compositional split and consider a separate two-dimensional ARC-AGI-1 transfer experiment with nested sequences. Never expose hidden test rows to training, guard fitting, or counterexample generation. CEGIS may use a bounded independent oracle where it actually exists. Compare at equal budgets and report counterexample cost and untouched test rows separately.

The existing gates, [plan §11.2](../plan_v2c.md) and [coarsening §4](../coarsening_physics_and_biology.md) remain the reference points. Passing an integration test does not certify a stronger experiment.

## X5 freeze decisions

After the development runs on training and validation, use two new search orders, 1901 and 2919, with identical generated data. Pair the default kernel and the opt-in position-pair experiment on each order. The latter allows both order and degree proposals. Its relational decomposition was developed after observing catalog failures. Also run the two switches separately on the acquisition sample. Score the original 51 names and all 61 against their independent 200 rows. Report learned definitions separately from their use in the active dictionary.

Run to 36,000 seconds of cumulative agenda work. Snapshot each completed hour at the first job boundary. Retain the actual times and charges, process overhead and memory. Every case starts with 5,000,000 cells, including oracle queries. Reopens can reach 250,000,000. The 192 validation tasks have permanently disjoint roles assigned by seed. Use all 64 for admission, all 64 for marginal labels and a rotating window of 24 of the last 64 for model selection. Use 1,000,000 search cells per validation trial. A refuting row can stop a strictly dominated change early. Report such trials explicitly. Every adopted change requires the complete trial vector.

For each one-hour and ten-hour checkpoint use the same 240 unseen expressions and their 240 longer, wider-valued replications. Use 32 examples and 5,000,000 search cells per task. All 200 additional rows are for scoring only. No oracle is provided. Keep the program, checked result, raw search and additional checking costs per task. Compare frozen cold, root replay, route policy alone, general names, both library views without guidance, complete deployment and controls that remove one guidance mechanism at a time. Remove each deployed name with all callers in both views and reconstruct any learned vocabulary at the reduced scope. The archived agenda and its prices stay frozen in all scoring arms. Model restore, arm-specific preparation and scoring-only evaluation belong in separate columns.

Report paired transitions as well as totals including misses. On common checked successes also give the sum-of-costs ratio. Keep first-hour and tenth-hour differences separate from either comparison against cold. For uncertainty on total savings resample whole expressions, keeping their two distributions paired. Use 10,000 deterministic bootstrap draws. No claim of overall acceleration if solves fall or false acceptances rise. For full payback charge discovery once, including rejected work, and compare to the repeated workload savings. Show the implied break-even workload under constant future savings where the denominator is positive. Seek evidence across both search orders. Do not average away a failing order.


## X7 follow-up after the unrestricted development run

Removing the old origin checks let every new proposal widen the grammar. On LF250 full dropped to 105 sound versus 126 cold. In separate diagnostic runs on the same snapshots, moving new ground definitions out of the bottom-up enumeration recovered part of that loss. Higher-order proposals still interfered with search. X7 has no independent utility panel. We will let unvalidated proposals try a bounded share of each problem, then restore the original dictionary. Set the share from the fraction of training search work spent on distinct roots supporting at least one new structural definition. Cap it at the existing three quarters. This is an estimate of exposure to potentially reusable work, not measured marginal utility. Use all failures in the denominator, never the test tasks or their results. Retain an unrestricted control and report any losses. The same rule must apply across suites, including the transfer from the separate 40-task curriculum. Evaluate wake through actual bank attachments. Older X7 wake arms used one-step label deferral instead.

## ARC-AGI-1 transfer experiment

Use only the 400 public training tasks available locally. Split them 200/200 in ascending order of SHA-256 of the UTF-8 file name (including .json). Develop on the first half. Freeze the candidate mechanisms before opening results on the second half. This split is a development control within training. No evaluation or private set is used. Supply the kernel one parameter of type `(:seq (:seq :int))` and exactly the demonstration pairs. No grid DSL, expert solvers, task IDs, test inputs, oracle or test outputs enter search. The checker is a second process which re-parses the printed program, verifies the full demonstrations, then scores every test pair. No second guess. Report underdetermination separately. Record the raw data hashes and per-task programs and time.

Compare cold with any new proposal mechanism at 20,000,000 search cells per task, with the existing acceptance, evidence and probe checks. Use smaller development pilots to contain crashes. For grid-specific claims also run a non-grid transfer control that alters the values, axis lengths and coordinates. Keep a failure on the original kernel visible. The experiment is an assessment of readiness. It is independent of X5, X6 and the public floors.

### Choice of coordinate experiment after the cold development run

The first 48-task smoke run aborted in the selection route on task 22 because GATHER expected integer elements. Re-run all arms with the same parametric repair. The 200-task development run at 20M solved 9 and accepted 3 wrong answers. Compare a single generic transformation with and without cuts. A program chooses output extents from input extents, then reads via one index expression per source axis. All choices must be ordinary typed expressions. Each observed output value has a possibly large inverse image. The pullback may discard an entire prefix when its remaining fibre is empty. The product control must enumerate the same complete tuples in the same order, at the same cap. It need only be exact for this representation. Measure work inside this route as well as in the whole task. Any experiment extending the representation will be labelled separately.

### Scope of a new cohort before independent utility estimates

The ordinary one-class input guards on the 40-task curriculum admitted almost all other integer list tasks. A second experiment tests the density of the equality relation across independent rows. This statistic estimates how often a repeated observation could be used again, is insensitive to the names of the values and requires no exemplars from another suite.

For each sequence input count equal pairs of elements from different examples, divided by the number of such pairs. A problem takes the maximum over its comparable inputs. For the cohort of unvalidated structural proposals take the minimum among distinct supporting tasks. Missing informative pairs on a supporting task disable the screen. If the new task is below the learned minimum, try only the original kernel. This estimate never applies to previously admitted functions. Fit on training inputs only. Never select a threshold using the results on other suites. Compare against the current screen, no new definitions and an input-blind permutation of the same decisions. Charge the new decisions. Give the actual number of admitted tasks and sound losses, including off-domain search. Keep the existing §4.4 gate fixed. This is a hypothesis for sharing provisional definitions, separate from calling solve-task on measured marginal utility.

For paired interventions use the new screen to choose whether to load the whole Stage 1 snapshot, retaining the original within-library guards. Compare the cost-matched always, never, learned and shuffled switches. Measure both potential outcomes on every task with the same remaining budget and fresh kernel, after paying for the screen in both arms. Isolate task memo. Simulate 10,000 independent-per-suite permutations of the switch over these outcomes. Include the unscreened X7 cold comparator to show the marginal cost of screening. Count any support test with no comparable sequence as a miss when the threshold is positive.

### Transfer off grids

The initial index-bank control kept any first observed representative, counting a whole extent as one leaf. A signed rectangular example whose axes always summed to five exposed a failure under a new sum. At the same local enumeration level choose the cheapest expanded AST. Keep the old results as development. Use both versions' original caps. Independently generate rank one, two and three nested sequences. Vary the permutation of the axes and use each of identity, reverse, cyclic successor, repeat the whole axis, repeat each element and even sampling. Score both distinct and repeated source symbols with a fresh signed alphabet and new lengths. Include all three arms, including cold, capped at 2M and six examples per task. Keep the formulas exclusively in the generator.

### Calibrating the library decision on diverse tasks

The single equality-density estimate was a poor switch on the matching suite. In a **separate** experiment, learn a switch for the provisional library using measured utility on examples from all three corpora. This additional supervision precludes claiming the original unseeded X7 result for the new switch. Keep the existing X7 family folds. Use each suite's fold number as the outer test fold. Reserve the next number modulo six across suites for selecting between models. The other folds alone train the meta-program. LF250 has no fold five. Never send a final test pair, a name, a suite ID or a fold number to the learner.

For each eligible training task use only the given rows. Reserve the final ceiling of a quarter of those rows for checking. Require at least two fitting examples and one check. Use equal caps of 5M for the ordinary solver and the same provisional library from the 40 Stage 1 tasks. Count all paired search, verification, probes and held-back checks. Use the difference in checked utility at the trial cap as the signed label. No credit for making a miss cheaper. Treat equal effects as uninformative for fitting. The original potential outcomes on the full tasks are for reporting only.

Try Boolean programs on one or two input summaries obtained by evaluating VM words on the demonstration inputs and reducing by equality or quantification. No predefined answer rule or feature tied to a dataset. Use the kernel on grouped observations. Require the proposed switch to dominate ordinary search on the inner selection fold before authorizing deployment. Report the proposal before this last check too. Compare against never and always enabling the same provisional scope, plus blind shuffles on the same decisions, accounting separately for amortization of training and the per-task cost of the decision.

### Revisions from the non-grid development run

With the original all-extent expression banks the pullback visited 275 complete tuples versus 318,314 under the product control, yet lost five solves relative to cold at 2M. Most of the time went to forming the banks. The next experiment factors each expression by a single pair of axes. Before growing an index bank, project all inverse images onto that source axis. Intersect allowed indices over positions sharing the expression's inputs. A single empty intersection rules out every term over that support. The product control keeps the same grammar, program price and order. Retain the prefix-only control. Extent formulas may use the length of one axis through seven nodes or all lengths through five. Do not change the ambiguity test. Separately, allow a fixed finite oracle of smaller shapes for the synthetic generator only. Reopen only from observations in this pool. Neither the ARC-AGI-1 data nor the synthetic test rows can supply the oracle.

### Predictive transfer of an input alphabet

A single collision rate lost many of the gains on the matching corpus. The signed Boolean learner with extra calibration data validated on only one fold. Test a separate one-class description-length criterion on the original 40 training tasks. Do their **input values** carry transferable information under a generic exchangeable model? Ignore task identifiers, lengths as standalone features, order and outputs. Pool scalar observations of the same type from inputs that supported at least one structural definition. Use a categorical predictor with an escape of mass one using the kernel's ordinary typed code. On each new problem compare two adaptive codes. Start one from this prior alone and give the other one average supporting task worth of extra pseudocounts from training. Pay for reading the sample and computing both probabilities. Select the provisional library iff the trained code is shorter. Report a more weakly informative variant with a single extra observation of prior mass as a sensitivity check, keeping the first as primary. Score the existing 90/90 gate, held-out gains, losses, costs and placebo as before. Report family-level coverage, including families with at least 90% coverage. Do not use either code as a certificate of inapplicability.


### Reporting the acquisition trajectory

In addition to the endpoint interventions, score the unchanged full model at each intermediate hour on the same workload for a descriptive trajectory. No choice of endpoint or stopping time follows from that curve. Report kernel-produced library bits under the X6 typed prefix code on the contents of the archive, the deployed union, and each searchable view separately. Count a definition once per dictionary, in birth order, with its type and extension flag and only earlier names available to its body. Decode and check each body. Exclude auxiliary metadata such as the agenda and probe evidence from the **function dictionary** denominator. Distinguish direct solution searches from derived entries by job even when the latter have a found tag. Break out root winners, reliance on derived definitions, and a restrictive plain, binder-free, leaf-only subtotal. The latter excludes even generic lifting. Neither number has the historical v1 denominator. Include the complete checkpoints to enable exact costs at the same job boundary as well as an independent wall-clock rerun.


### Checking depth-two equations beyond the initial X6 gate

After the first X6 result, remove even the catalog labels from training. Perform a second, post-discovery check of every reported equation with the interpreter, including faults and fresh piecewise or partial functions outside the enumerated probe family. Also require that varying each function while fixing the others changes a defined value for the two-function result. Run the cost comparison on compositions in both orders and an unmatched parallel combination. Charge downstream held-out checks separately. Do not promote any equation to a general normalization on this evidence.


### Cost of vetting new definitions

At X5 hour one the removal trials alone took 73–80% of training cells. Replaying the paid passive comparisons found only 1.5–4.3% repeated search under an identical two-view scope and task. Test a separate nomination rule on the first training cohort. Price the full set once in each view. Only nominate new definitions actually called in a checked answer on that panel, including their dependencies. Keep the existing dictionary. If changed, reprice that reduced set and apply the ordinary repeated individual ablations and whole-set test. A non-nomination defers a name in this view. It remains in the archive and may return as a dependency, through exploratory search or in the other view. This is a heuristic. It can miss interaction benefits or proposals that simply ran out of time.

Use seeds 4195, 6329, 7816 and no pairwise transport. Compare both views after the first campaign. Use the normal 64-row problem panel and 1M per trial. Stop and compare on 192 subsequent training-stream tasks at 5M with no oracle, before the agenda sees those problems. Count wrong answers, regressions and savings. Keep this on development data. Recheck the previous acceptance criterion on the selected scopes. Do not score new proposals on X5 transfer or shift.


### Refining a graph of expressions

Rebuilding a bank after a counterexample discards useful information. Test keeping every derivation into a one-row observational class, including all the collisions. A derivation is a typed operator together with child classes. On an additional row, split only the classes on a path to the required result. Preserve correlations by composing actual child values. The remaining size allowance decreases even along a cycle in this graph. Check the whole program on the given rows, then on disjoint rows. Use only strict ground applications with unit node prices and variable leaves in this experiment. A cutoff or an unsupported grammar makes no claim of infeasibility. Compare against a direct enumeration on small domains, including duplicate leaves and faults.

Use the first-hour base snapshots on 1901 and 2919. Compare the witnessed rebuild, dense and graph versions on all 192 validation tasks. Give each 1M cells, sizes through five. Compare the currently deployed witness bank, both deployed views together, the catalog recovered by the kernel, and the entire archive as separate interventions. Treat this as development on already used validation data. Force the same initial row. Count storage and traversal of alternative edges as well as operator evaluation, fresh witness rows and checking. Measure CPU separately. Keep the complete and partial failures in all totals. A fit is a search proposal only. The experiment can progress to an integrated competitor if it buys checked successes or a meaningful measured saving under at least one natural scope, across both orders. It cannot justify changing the frozen X5 controls.


The first implementation waits for the entire price level after the first candidate is refuted. On the archive this lost 23 and 26 validation fits, often by reaching the cap before it could inspect another candidate with the same first-row value. Try a streaming version. At the start of each level reconsider all the existing root edges under the larger allowance. Then split each new edge to the target immediately. Share the split of a child class only within one price level, on the same additional row, with the identical incoming class and remaining budget. New edges at that level cost too much to serve as children of that level's root. Skip unrelated result types at the last level. Recheck exhaustively and rerun on the same validation tasks before proceeding.


### Composing calls in the regular solver

The streaming variant improved the active-dictionary proposals on both orders. It also fitted two additional wrong answers per order on the diagnostic catalog. Compare inside the ordinary solver. Keep the search allowance at 5M, the witness share of the awarded step at one quarter, the ambiguity, evidence and evaluator checks unchanged, and charge all checks. Use the same two snapshots and validation tasks. Include cold search, a passive dictionary with the deployed views, an intervention making all deployed functions available to the witness view, that view alone, and the external catalog and archive interventions with a fixed deployed general view. The catalog is privileged diagnostic information. Neither search nor controller may look up that list on the main runs.


### One dictionary under two searches

The support shortlist halved training work but shifted stream successes by −6, +6 and +3 on the three initial orders. With the deployed union available to both searches, streaming refinement over rebuilding added four successes on one order and two on the other without new errors on validation. Compare two independently admitted views against one dictionary with joint admission and joint removal across the general and ground searches. Names in either remain subject to the actual type and arity constraints of the operator language. Keep the shortlist switch as a crossed control. Keep individual and cohort dominance tests intact, including independent replay of all admissions. Use the first-cohort protocol above, all four conditions with streaming refinement. Keep these on development samples, independently of formal transfer. Do not make shortcuts the default based on these orders.


### Scheduling by measured work

When expanding a dictionary slows tasks the primitive solver once handled cheaply, can the learner infer how much work to spend on that narrower grammar before widening it? Estimate a stopping time directly from paid trial vectors for each order. As a feasibility check, use the 5M validation trials already collected by the integrated composition experiment. Predict that the primitive solver finishes at its measured work, with unobserved tails censored. For a proposed cutoff, subtract its actual use from the total allowance. Give no credit for making a miss cheaper. Require no predicted loss on any training case. Rank surviving proposals by aggregate trial gain on checked successes, valuing a rank gain above the full panel of costs. Break ties toward the smaller cutoff. Repeat with the approaches switched and inspect the entire 192-case validation panel. This is an optimistic descriptive bound for those runs. A cutoff can change the search itself. If promising, actually resynthesize and price the policy in a separate experiment.


### Picking the initial example

The timing estimates offered no consistent stopping time on validation. Instead test the effect of drawing the first graph over a cheap or discriminating example. Compare file order, a blind cyclic shift by task ordinal plus one, the shortest input under the kernel's ordinary value codec, a row that first separates every same-typed leaf from the wanted output and then minimizes input bits, and a choice informed by the learned word tables. In the last arm minimize input bits times one plus the number of surviving explanations by single leaves and single library applications to leaves (all typed ground bindings). A missing empirical cell is uninformative. Word tables only choose an example. They cannot remove any program. Keep other examples in their original order.

Use the two base orders, the deployed union and recovered catalog on the same 192 validation tasks. Price setup, label applications, table accesses and selection. Compare at a total 1M cells for this proposal alone, size five, streaming graph. Start each condition in a fresh worker. A useful rule should improve the cost or coverage on both orders in the unprivileged scope. Charge the initial row choice to the proposal's evidence when using it in the full solver.


### Cross-family controls after the row-order test

In the unprivileged union the simplest separating row saved 21% and 26% over the streaming graph at one million cells but lost two fits in one order. Test that rule inside ordinary acceptance with an additional factor of the number of examples in the evidence price. Preserve verification in file order, reading the initial cell directly from the original columns. Compare with streaming from row zero and rebuilding.

Cross the four witness modes off, rebuild, packed and separating with early comparison and with multi-step wake. Use the existing held halves of X4 at 50M and all X7 lifted tasks at 15M, ordinary pinned 51-operator library as in X4. Keep the grammar, rows, seed, deferral and fallbacks fixed. Measure all costs and total outcomes, including wrong answers. These are previously seen benchmark families, separate from unseeded recovery. For these cross-family controls the same library occupies both roles. A new competitor can enter general use only if its costs and regressions justify that decision. Do not change the existing gates.


### Giving the scheduler a choice at each size

The one-shot graph found 70 checked programs on the lifted tasks. On the 46 cases where its proposal did not win it still cost 101 million cells. Several lost answers were available to ordinary WHERE or selection. Use the existing step scheduler to choose between advancing by one node in the maximum expression size and doing other work. Retain all graph state and counterexamples within one root. The cumulative graph allowance starts at a quarter of the remaining budget at the first step. It cannot be renewed. Estimate each next level by its typed product count, learned operator costs on the first row and edge storage. At most the observed one-row cost of each call plus one for storage enters this estimate. Fully charge actual splitting, proposals and checking. Keep the same evidence and tie rules. Test with and without the separating-row choice, with the same cross-family comparisons and both integrated first-hour validation runs. A result stopped by a different winner is censored. Never call it an exhaustion proof.


### X8 exploratory self-description

Use immutable encodings of five store operations or projections. Test total integer reindexing, partial reindexing with a caller-chosen fill value, ordered collection including empty fibres, the inclusion map of a Boolean subspace, and the per-row dependency mask for a single integer key. In the partial map −1 represents NONE. The original map lets the caller distinguish NONE from a valid cell equal to the fill value. Collection skips such indices. The remaining arguments are ordinary finite signed integer or Boolean vectors, plus a natural number of destination rows for collection. This excludes arbitrary store handles, type mutation and arbitrary fault payloads.

Before loading any reference terms, give solve-task 64 generated input-output rows per operation, anonymous task names, default primitives and no solved library, policy, oracle or trained state. Allow 50M search cells per operation. For each operation also write a VM implementation. Compare with the real host operations, preserve the cost of generation separately, check exhaustive small structures of lengths through three and 512 fresh, wider structures per operation, including repeated indices and empty domains. For each retained term, check codec, printing, interpreter and compilation, including a fuel interruption and out-of-contract fault probes. Compare end-to-end charged VM work on the same examples against one call plus one unit per host row visit in the main passes. Also measure CPU (including boundary conversions for the host). This is an explicit model of the host loops, not instruction counting. Refrain from putting reflective code in the critical path on the strength of synthesis or semantic agreement alone. X8 has no pass threshold.


The base X8 run returned two rival collection programs, one using the map length and one the data length. These can differ on independently generated probes that violate the operation's contract. Also test each withheld proposal and rival under the original contract. Treat these as diagnostics, without changing what the solver accepted. Include a typed out-of-contract example to check whether the distinction is real.


### Repeated calls during ablation

Rebuilding the search is required when changing the grammar. The value, definedness and cell cost of a pure ground call may be identical, even when the two searches build different terms. Test a bounded direct-mapped table in ordinary enumeration, early comparison and the packed graph. Every hit requires the same concrete operation, same remaining fuel and equal arguments. No cross-checkpoint cache. Keep the ordinary search ledger **unchanged**, including full charges on hits, for fair and deterministic trial prices. Measure the repeated body work that can be avoided separately. A lookup and full key comparison still take real time. Do not discount these cells from logical costs.

Use each first-hour base snapshot. In the original 64-problem admission panel compare the deployment with each of its first 12 active names removed in turn. Include a run with the whole deployed dictionary. Use one million cells and the original search settings. At a different scope price the deployed union with packed refinement, also including the whole dictionary. Compare a table discarded between tasks to a table shared across all 13 trials. Run a fresh replay with no table. Check the entire vector of trial outcomes and costs and every returned program. Measure CPU, elapsed wall, memory and collisions. Check a second set of timings in reverse condition order on one core per process. Keep an implementation only if the observations justify it.


The 2^19 table saves body work and allocation and slows every CPU timing. Compare 2^9, 2^12 and 2^15 slots with identical conditions. These test a smaller working set and the cost of continually replacing older calls. Do not choose a size on transfer outcomes.

### Independent expression split

An integrity check after seeing the primary first-hour outcomes found 16 of 240 nominally distinct transfer expressions with at least one matching fingerprint under renaming in training or validation. Report the original result and a sensitivity check excluding those expressions in both distributions. Exclude also matches to the X4 battery in a second sensitivity check. Matching uses the original disposable 64-row frame, without reading a held-out result. These partitions cannot rule out every overlap in semantics.

Generate a replica from seed 20261213 using the same task counts, depths, shapes and oracle sizes. Keep the catalog unchanged for acquisition. Generate new extra-wide checks and all new expressions, samples and final tests. Require **both** orderings of inputs to produce fingerprints outside the existing X4 and X5 expressions, single-step solutions including repeated leaves, and all earlier expressions of this replica. Check all 2,432 new recipes together. Keep this data separate from the original running jobs. No result-dependent task or seed selection. Use two new orders 4057 and 5581 for confirmation. Keep the target workload sealed until the architecture comparison is frozen.


Smaller tables approach break-even CPU but still have to hash and look up each individual cell. Test saving whole columns for multi-row ground calls in enumeration. Reuse the hashes the store already computed when it constructed each argument class. Always compare the actual columns on a putative hit. Strict ground operations, ordinary full billing, bounded retention and fresh installs as above. Do not cache across different evaluation fuels or variable base maps. Use 2^12 and 2^16 slots. As a separate scheduling check move the loop over the 13 dictionaries **inside** the loop over tasks. This cannot change trial results. It measures how much the order of exercising the same shared structure matters.


### Resumption during the primary X5 runs

On 12 December the four processes stopped between hours one and two during a service restart. The last saved states were at job 12,017 for b1901, 12,157 for b2919, 11,163 for t1901 and 11,812 for t2919. All had finished first-hour evaluation. Verified the original code, inputs, settings, hour one and journal digests, copied the logs before recovery, then used the ordinary `--resume` command with the original cumulative 36,000-second limit. The worker's wall clock counts agenda work in the committed trajectory. Process startup, discarded work, write time and downtime are separate. The first process in each run was interrupted before it could save CPU and peak RSS in `process.jsonl`. Do not add a spurious zero or treat the surviving process record as covering ten hours.

The accompanying `recovery.py` checks the interrupted state against the published journal prefix and compares all complete discarded events against their subsequent replays, omitting only timings and allocation. b1901 repeated 142 observable jobs exactly, costing another 3,646,938,017 cells. Its discarded journal ended in a partial line. The other three journals were buffered at the checkpoint. There is no exact measure of the unflushed or incomplete work. Reload added 6,885,849 and 9,377,382 cells on t1901 and t2919 respectively. Include at least these amounts when interpreting payback. Also discard the partial trials for the transposed 65,536-slot cache experiment and repeat them from the beginning.

On 13 December at about 01:53 UTC two more processes stopped while I ran 46 version checks concurrently. The two worker locks had been released. The last state writes were at 01:51:47.78 for b1901 (job 15,217) and 01:51:52.38 for b2919 (job 14,340). I copied the evidence, restarted both at 01:53:55 with the same cumulative limit and reduced version verification to batches of six. The two `-recovery2.tar.xz` records pass the same digest and startup checks. Both journals ended exactly at their checkpoint offsets. The missing portion is less than 130 wall seconds per run. There are no counters for it. Reload cost zero cells on b1901, 8,077,920 on b2919. No other training state was substituted.


### Three-pass curriculum from §4.6

Build a separate curriculum with seed 20261214. Apply the exchange and fingerprint exclusions used for the replica, this time excluding the replica too. Supply only the 61 single operations in the first pass (including the agenda's initial second attempt on unresolved tasks), 384 new depth-two and depth-three problems in the second, and reserve all depth-five and depth-six problems for scoring. All 192 validation cases have depth two or three. No names, recipes or reference-dependent extra rows enter the learner. Keep the original 5M acquisition caps, 1M validation cap, sets of 64 and last-window width of 24. No rolling retries here. Drain all outstanding questions, including validation of the last partial cohort, before releasing the next pass. Keep both checkpoints.

Use orders 1877 and 6217. Compare the original separate admission and rebuilding search with the joint admission and streaming derivation graph. Both start with primitives. Leave experimental position-pair proposals off. Each comparison has the same 240 unseen expressions under the original and the longer/wider input distributions (32 given, 200 held back), 5M cells, no oracle. Freeze these choices and use no third-pass outcomes to revise them. Give results separately by order, including training costs and paired regressions.

Compare the deployed learner after pass two to both of the following. Passive-only means its entire first-pass admitted dictionary, plus a freshly built vocabulary and wake, with no further training or learned guidance. Active-only means its entire second-pass admitted dictionary with policy, words, guards and learned equations/inverses disabled. As in the earlier six-example integration test these are interventions on the two checkpoints. The second comparison holds acquisitions fixed and measures deployment, so it cannot assign gains to each component of acquisition. Also measure cold, the first-pass dictionary on its own, full after pass one, the second-pass dictionary with just wake, and ablations of each learned guidance in the final model. A failed vocabulary adoption remains a failed adoption. Report actual wake attachments. Keep the threshold at 20% more checked successes **and** at least 1.5× on the summed search cells of common successes over each control, with no increase in wrong acceptances. Also report the ratios with checking costs and the entire workload. Empty common sets cannot meet the threshold.


### Transferring a predicate across ordered samples

The alphabet codes either admitted almost every outside task or rejected many members of the training domain. A different hypothesis is that a predicate over the **elements** of an input sequence is informative about the distribution on which a learned module was useful. Discover a binary word with the existing VM vocabulary enumerator. For each observed partition use the side containing the first symbol of the sorted training alphabet, including a possible definedness partition. No name, target, length threshold or fixed preferred value enters the switch.

In the same 40-problem fit, pool the integer sequence inputs of distinct supporting roots. Measure first-label and adjacent-label counts. Learn a two-state chain and compare it with the chain obtained in expectation by **uniformly permuting the training alphabet**, preserving every relation of equality on and between rows. Smooth each conditional count with a half observation per outcome. Select the partition with the largest total log advantage when leaving one training task out at a time for the counts. Hold the vocabulary fixed during that selection. Test the whole provisional dictionary iff the resulting model codes the new given inputs in fewer bits than its permuted control. Compare an order-free version fitted on all single symbols by the same method. Charge both tests on both potential outcomes, as with the other distributional controls. Evaluate 90/90, overhead, losses and a blind shuffle over the measured outcomes. These benchmarks have already informed development. This is an experiment with provisional scope, without a proof about module applicability.


The ordered word separated the training domain well, but on 1D-ARC it missed three more correct solutions than leaving the trial on throughout. Include both the original shuffle within suite (which grants the placebo knowledge of the domain), and a post hoc shuffle over the whole pooled workload with the same total number of admissions. The latter measures the value of recognizing the distribution. Also test integrating the learned input model in the ordinary X7 worker under an additional arm, `full+context`. Fit only on roots contributing to the unvalidated proposals of that same fold. Use the primary ordered word. This costs one model evaluation instead of the two readings in the paired diagnostic. A missing model leaves the ordinary provisional trial on. No user code, external label or membership test enters synthesis. Keep the existing X7 decision on the original arms.


### Repairing a failed dictionary with a validation counterexample

In the first joint campaign on curriculum order 6217, after the final individual removal sweep the candidate solved 19 validation tasks with no errors. The incumbent solved five. At least one old success was lost, so the code went back to the incumbent and added names singly. It retained only one. Do not relax the veto or let that cohort pass. Test whether the **particular problems** on which the candidate regressed can guide a search for a different group.

At an unsuccessful joint fixed point, remember which admission tasks have a lower verdict than with the incumbent. Start at the incumbent. Propose adding all surviving new definitions, including dependencies. Price only the remembered problems. Split a failing block of proposals in halves, trying each in turn against what has been retained so far, left to right in original order. The proposals need not behave monotonically. Keep the effort within one panel's worth of single-task comparisons for this campaign, counting reuses. A proposed scope is subject to the original full-panel test, all individual and transitive removal tests and a final sweep. If the proposal fails, retain the existing fallback. Only committed models see later tasks. Report both the probes and the full vetting cost.

As a development diagnostic run orders 1877 and 6217 on the curriculum training inputs and orders 4195, 6329, 7816, 4099, 7117 and 8461 on the original X5 training inputs. Compare joint packed admission with and without repair after the first campaign, without shortlisting, using a separate fresh process for each run. Price the next 192 stream cases at 5M, without oracle, using the same standalone rechecks as in the earlier nomination experiment. The first pair is post hoc and the other cases also come from development distributions. Do not revisit the scored third-pass or X5 transfer tasks.


### Predicting the last application from its image

A provisional experiment with a second consumer of the VM word language. Fit on the library itself. Sample forward applications with `observe-library` on 96 generated input rows. For each result type enumerate small words over the distinct outputs. Among these partitions select one for each operation by leave-one-observation-out log advantage against the pooled distribution. Use a half-count per label. The generated columns are correlated. This is a feature score, without independent reliability guarantees.

Read the selected words on a new target. Rank same-result-type operations by their total log advantage on the column. Use the first-hour b1901 and b2919 dictionaries in the validation-only forest experiment. Include each deployment, its whole archive and the privileged catalog as a diagnostic. First measure prediction of the outermost call of an independently checked program retrieved by the original online schedule. Ties count halfway. Measure the mean fraction of other operators ahead, before and after reordering. Then compare early proposals at size ≤5, 1M including the reading. Include a reverse order control, and check all proposals and errors independently. Retain all productions and levels. An order learned from the target may change the search position of a candidate, so the ordinary evidence code cannot be used without paying for that decision. Start outside deployment.


### Conditioning admission on a root type

A trial with any new operation can spoil a late incumbent success. On curriculum order 6217, a task costing 928,986 cells with the incumbent ran out of its 1M allowance in every attempted repair. Test whether a very simple applicability guard can localize such losses. Use the ordered types of the arguments and the result, available before seeing any examples. Partition only the 64 original module-validation problems by this signature. Run the unchanged joint admission procedure in each block with all candidates, including definitions with other signatures. Keep the resulting name sets over one immutable archive. A root of a new signature gets the incumbent. Charge each lookup. No per-block choice of settings or test budget.

Compare to ordinary joint admission and to the same number and sizes of blocks with assignment independently permuted in the validation and stream panels. This last condition is a placebo, with the same multiset of dictionary assignments and no target information. Use all eight orders from the first-campaign repair experiment, with the repair and nomination heuristics disabled. Verify every admission separately and recheck every response on the next 192 training tasks. Report wrong answers and the settings on which the procedure regresses. This is a development comparison. The full X5 transfer and staged third pass remain separate.


### Finite counterexamples on sequences

Extend the catalog diagnostic to the first 192 X5 training expressions, without any learned library. Give 3, 5 or 10 initial examples. Count one common budget of 5M cells for all rounds including verification, probes, checking rivals and oracle use. Compare a direct attempt with no oracle, a single checked attempt with abstention, sequential revelation after refutation, and adding the actual separating row. At most eight attempts, no reopening a task without a candidate. For underdetermination an observed separation of a rival or of a constant input can trigger another round. A finite oracle can refute, and agreement only certifies the checked rows. Do not replace the direct baseline with the abstaining single attempt. After all attempts score the emitted programs on 200 independent rows per task and on another 200 longer and wider-valued rows. Bind cold primitives throughout. These are development problems already used for other diagnostics. The additional wider samples are the same checks used to evaluate retention in X5.


### Which operations survived in the dependency graph?

In two hour-one archives only 55 of 433 and 75 of 474 names occurred as dependencies of any independently accepted solution. Of these, 44 and 47 were first found on single-operation tasks. This is a possible source of information about a compositional basis available without reading the curriculum labels. Compare the following interventions in the validation-only packed-grammar diagnostic. Keep the ordinary general grammar fixed. Change the packed bank to use the union of deployed definitions, all archived names, the independent definitions with no library dependencies, all transitive dependencies of checked solutions, and the subset used by at least two distinct tasks. Add a random size-matched and an earliest-first control, restoring dependency closure afterwards. A dependency of a solution means a different named operation called by its definition, directly or transitively. Do not count the occurrence of a root as its own support.

Use the b1901 and b2919 hour-one snapshots, 192 validation problems, five million cells per problem. These inputs contributed to model selection by the agenda. Hold off on a deployment decision. This comparison includes archived definitions which have **not** earned admission. If support is useful, test it separately for training-time exploration, where the agenda already allows the whole archive and checks every new solution.


### Training-time reuse on unresolved problems

Freeze all four first-hour agendas. Take 96 unsolved training tasks per snapshot from the seeded order of the stress test, including any unresolved single-operation tasks first. Unlike the original stress test, do not feed any discoveries forward. All tasks read the same fixed state, with the examples elicited before that checkpoint. Set the total trial cap to 20M per problem, including oracle use and verification. Compare the ordinary active deployment, exploration over the entire archive, and exploration where the packed subgrammar consists of names in other solutions' dependency lists, or only names with no library dependencies. Keep the general grammar of exploration unchanged. Also try the original rebuilding exploration. Check provisional answers on all 200 ordinary admission cases and recheck their printed programs on the corresponding 200 wider cases after all hypotheses are fixed. The score is checked recovery per budget. Show the wrong, missing and failed-admission counts separately. No version of these answers enters a running X5 checkpoint.


### Comparing exploration grammars at first encounter

Read all four frozen hour-one models from the primary experiment. Give each the 384 training problems of the later shallow curriculum as fresh problems, with every prior task's counterexamples cleared. These expressions were excluded under exchange against both X5 corpora. No problem from the third pass enters the comparison. Use a fresh VM per condition. Freeze the entire model for all 384 attempts. This provides paired potential outcomes on problems where the ordinary deployments have not had a previous attempt. In addition to the 20M frontier comparison, use a 5M cap including verification and oracle use here. Compare primitives, active deployment with and without packing, and the three packed exploration grammars (all archived, dependency-free definitions, operations called by checked solutions). As with the frozen frontier, count reward for policy learning only after the 200-row admission check. The 200 wider rows are for final scoring only.

Use these potential outcomes for a diagnostic of online acquisition policies. Give an agent just one outcome per task, with no access to the other arms. Compare uniform random scheduling, one global rate per action and rates conditional on the signature of the root. Try probability matching with independent Gamma densities proportional to \(r^h \exp[-r(1+c)]\), where \(h\) counts recovered tasks and \(c\) is work spent in units of the cap. Equivalently, sample one sum of \(h+1\) independent unit exponentials divided by \(1+c\). This is an exploration heuristic. Use no unknown oracle scores for selection and record all decisions or deterministic seeds. Report opportunity cost relative to the best fixed choice after seeing results. A simulated agent cannot reproduce how its choices will affect later models. For a positive result test in the actual agenda.


After the frozen comparison, use the two structural subgrammars for acquisition only. The no-dependency grammar was best on unresolved tasks. Online rate learning beat random assignment in every frozen comparison and lost to the best fixed choice in every comparison. Pool across signatures. For a live comparison use the same blind catalog, same training data, same packed graph, same joint admission and same account. Use three policies. The standard policy starts with the deployment and retains its existing retry schedule. The roots policy starts with the dependency-free search. The adaptive policy draws rates for active, whole archive, previously used names, dependency-free names and primitives. Draw just before each new attempt from rates learned on the preceding attempts at the same cap. For repeat attempts, give the two new policies the same set of eligible searches, including both extra subgrammars. For the fixed policy take them in rotation with priority to previously untried modes. Keep the original catalog retries. A failed attempt is still charged. Both structural choices change only the proposal bank in exploration. **Nothing** in the graph grants permission to use a new name on deployment.

The first live comparison is on the 384 training exposures of the staged curriculum, orders 1877 and 6217. This comparison is about the price of learning and growth of the archive. Retain the earlier third-pass scores without rerunning them for this change. Use the same disjoint validation roles and budgets. Keep the earlier successful joint runs as controls and verify parity for the standard switch. No selection on the independent X5 replica.


### Reading the trajectory after hour three

Three of the four primary deployments made fewer checked solves at hour three than at hour one. The fourth made more and accepted more errors. For diagnosis only, decompose the trajectory after seeing these outcomes. Hold the search workload fixed. At hours 2–9 price the dictionary alone and leave out each of policy, guards, vocabulary and proposed theory in turn. Write these arms separately from the original full-only measurement. At the endpoints use the already scheduled controls. Check that work, rows and code refer to exactly the same checkpoint and that no learner sees any of the results. The comparison measures the change in deployment at fixed snapshots. Even exact equality of verdicts cannot identify the effect on prior acquisition.

### Preserving an ordinary search while proposing compositions

A joint admission can fail because widening every subproblem displaced a late answer. A separate admission can fail because widening general search came first. Before choosing a new agenda, measure the first **whole** cohort of definitions that would enter the packed bank, with no prior enlargement of the general grammar. Repeat on the original six diagnostic orders and both curriculum orders. Use their ordinary module panels of 64 validation problems each. Compare the empty baseline, the joint trial, then the packed grammar on its own at the existing one-quarter share. For a fourth condition, let the baseline's last successful search determine the remaining allowance as a fraction of the cap. Use at most one quarter and multiply the resulting fraction by the available budget at entry to the packed search. This is an empirical scheduling decision. It does not certify a previous success would be preserved. Use both the original 1M evaluation and the 5M production cap to quantify whether a low validation budget is changing the comparison. All outcomes still use the original solver, exact checks and componentwise verdict veto. Measure how often a cohort has no such veto, and which verdict changes are responsible in other cases. Any decision to test an actual learned dictionary has to include an ablation of each proposed entry in its final context.

### Nominating the operations used by a derivation

One wrong acceptance explains four of the five packed-grammar vetoes at 1M. Four different validation orders exposed the same expression. Its program used two learned operations together. The other wrong answer used only one. Both targets included a third or second operation which had no visible effect on the given rows. Widening the clock is an incomplete answer, and old gains often require two operations to be available at once.

Instead start from the previous paid dictionary. During one trial with all candidates, record which **sets** of new operations appear together in independently checked programs. In panel order, offer each set as a single addition including dependencies. Price it against the current scope with early refutation as usual. Finish with the same repeated individual removal sweeps and the same comparison against the original baseline. No checks are relaxed. Permit use in both views together or in just the packed bank. The packed-only variant tests whether the general grammar continually needs to grow.

Use the same eight development orders. Compare the actual sets, each call separately in discovery order and a random permutation of the collected names across the same set sizes. The last preserves multiplicity before closing over callees. Use only the 64 module cases for the decision. Independently re-price all final removals for each run. Score the first 192 stream cases at 5M with no oracle. Compare to the earlier joint sweep, the union shortlist where available and the two controls. This is development evidence. Neither the replica nor the harder third pass enters this choice.

### Assigning calls to different search spaces

Initial results for orders 1877 and 6217 favor group proposals confined to witness search. A permanent restriction to that bank would exclude higher-order search and the ordinary word-guided leaf bank. Compare the following allocation on the same eight development orders. Keep one context consisting of two ordered, transitively closed sets. Measure a wide proposal in each view holding the other fixed. Use calls in checked programs to propose additions for the view that produced them. Try all groups for one view, then the other. Compare both possible orders with packed-only and joint nominations. Reprice each proposed change in its actual two-view context. A final sweep measures removal of each operation and its callers from **both** views together. Require no new regressions and retain the original final and per-entry tests. A successful comparison for a module across both uses cannot attribute its value to each use individually. Measure allocation, cost and actual transfer among the 192 held-aside stream attempts. Do not re-score the third pass.

### Can rival programs identify the apparently missing operation?

The two wrong validation programs in the 1M first-cohort comparison fit 32 given examples. The missing transformation changed no relevant observation there. Look for **generic** rivals using only already discovered operations. Hold each returned program fixed. Compare changing one call to an equally typed call at no extra syntax cost, precomposing an input with one type-preserving operation and postcomposing the answer with one such operation. The latter two have one more application. A rival has to fit every given row and disagree on two defined results in a 200-input probe frame inferred from the given data. It can only prompt a question or abstention. It cannot replace an answer.

Use the same first pre-admission archive in a packed-only trial, and a second one with position-pair proposals enabled for acquisition of the archive only. This changes the set of available type-preserving transformations. Use the original order 4195 and curriculum order 1877. Check all 192 validation problems and the first 384 stream problems in file order, no oracle, 5M solve allowance. The three diagnostics each have **additional** caps of 1.25M. Report interrupted attempts as such. Score on the 200 admission cases only after all decisions. This experiment is exploratory because it comes from those two errors. No labels or tests of a particular transformation may occur in the rival generation.

### Depth-two transfer beyond the X6 witnesses

The X6 demonstration of transfer gives the solver two tasks with exactly the signature and shape of map fusion and one negative control. It does not measure use in new contexts. Generate a separate fixed benchmark in Python. Give the Lisp solver closures as inputs with 24 observations per problem. No names, recipes or reference expressions. Score on 200 more rows from disjoint, independently generated modular functions and inputs. Change orders, lengths, function bodies and coefficients. Both function arguments must be capable of changing the output on a disposable frame. Deduplicate by the result column on that frame alone. Sample uniformly without replacement within each stratum, at most 32 per stratum. Publish the recipes and assertions. Use no oracle.

Use two families. In one, both functions are unary. Sequences may be transformed pointwise by either input function or combined elementwise using addition, subtraction or multiplication. In the other, one function is binary. Allow elementwise application, scans with either argument order, folds and scalar function calls. Include expressions with two, three or four operations, counting each whole-sequence node as one. This grammar deliberately tests higher-order reasoning. Its data should include cases that are expensive even with a library.

Use a shared one-million-cell search cap per case. Compare primitives alone, the X6 positive-savings dictionary, its tested-equation route, then an experimental dictionary additionally containing ordinary functions over the free variables of each tested equation. Use the shorter representative in one run and the other in another. Deduplicate identical bodies. No substitution of one side for the other in a running search. Measure full cost and transitions. Score formula classes separately when they coincide with entire law sides under input binding, so that a stored answer cannot stand in for use inside some other program. Charge the discovery and naming cost separately. Keep the experimental definitions out of normal deployment unless independently admitted.

### Is an equation a good reason to introduce a name?

The short representative and the longer side produced the same checked solve count, and the same number of wins and losses against the five learned functions on the first 208 problems. Six losses make automatic vocabulary expansion unattractive. As a diagnostic on these same tasks compare the short representative with other terms on the **same** bank of enumerated functions. Keep the signature of every added name, including argument order, the order of introduction, and number of names fixed. Draw a different finite equivalence class without replacement in each slot. Use only terms containing every free variable, with at least one defined observation and no timeouts. Allow the class of a discovered law in the draw. If alternatives are scarce, report how often the chosen classes coincide with a law. Use 32 deterministic seeds 3001–3032, with both uniform draws and uniform draws among nearest remaining node counts. Score whole-equation tasks separately as before. Include the preparation and name cost for comparison. A win over these controls tests the selection of a set of classes in this grammar. It cannot explain away the match between the downstream task grammar and the upstream discovery experiment.

Test also a different placement. A functional input is a fixed input column, like other free variables. Keep equality of closures intensional. Allow the packed search to use library operations consuming these inputs, and in a second condition also allow primitives accepting function arguments from the task. Result types must be data, with no function-valued results. No choice of operations by name. Try these alternatives with no new names or with all short representatives in that view alone. Use the same budget and compare to all five preceding conditions. Classify direct and nested uses separately. Inspect the cases lost and retain only independently supported changes.

### Generalization to three supplied functions

On the 208 tasks the packed search, using all in-scope primitives taking a function argument plus the five discovered operations and eleven short representatives, solved 105. Holding out the eleven names gave 93, with no losses adding them. The larger improvement was from adding the packed subgrammar itself. All 208 cases now belong to development. Allow the kernel to use them for one supervised counterfactual selection of equation-derived names, using the existing `vet-entries-counterfactually` with the five earlier operations held fixed. Reprice the full set on every removal and repeat to a stable sweep. Compare the result to the five alone. Freeze that selection before the next test. Name costs and this training bill are separate from the earlier law search. The smaller and longer sides are both proposals. Neither direction is a rewrite.

Generate an independent challenge with seed 2026121363. Every task needs **three** supplied functions to vary the target on the disposable frame. Use all unary arguments or one binary with two unary. Retain the same operation families as the first run. Three to five operations, up to 32 tasks per (result family, size) pair in a fixed shuffled order. Reject duplicates under all type-respecting permutations of functions on that frame. One input sequence and an initial scalar as required by the expression. Use the same 24 given and 200 hidden row counts as before. Give the functions piecewise bodies on the hidden sample. Vary their scalar parameters, arrays and lengths independently. No oracle. Keep the original cap of 1M. Separate the counts by depth and signature. No law side should implement an entire answer under direct binding. Report any such accidental coincidences.

Compare primitives alone, the five acquired higher-order functions, the tested-equation proposals and both ordinary named extensions. Test a packed bank over primitive function consumers alone, then with the five acquired operators and without or with new names. Compare all short names with their independently vetted subset. Compare packing with both rebuilding the same witness grammar after refutations and searching it over all rows. Use the same two sets of 32 random dictionaries in the packed placement. Pair results with the same scope without the extra names. Keep counts of gains, losses, errors and full work. Separate a better choice among classes from an improvement over using no extra names at all.

### Ambiguous interpretations of a packed answer

The three failures shared by the three packed variants on the three-function test fit all supplied rows. The two input operations occupying the binary slot obey the same nontrivial interchange law in each case, different laws in different tasks. Conventional probing resamples a closure from the given rows. In the presence of such an accidental shared law, that is a weak probe. These errors are now development examples.

Test a more general mechanism. For a settled answer enumerate the packed derivations at most its own size on the first row, completing the final level. Intersect the target class with all the remaining constraints by splitting on any row that refutes its cheapest representative. Split also on an **unlabelled** input, and ask if any other defined outcome still has a representative passing all given rows. Keep the alternative and separating input for independent replay. Only a fully replayed pair warrants abstention. Do not regard a timeout or failure to find an alternative as proof. Give this search at most the unused part of the existing cap and at most another quarter of the initial cap for any one answer. Bill the original checks and the additional work.

Use 16 adapted probes per task. First resample supplied function arguments and then in a separate run use fresh typed closures enumerated by the kernel. Keep input shapes and integer draws the same. Price the once-per-type closure bank separately. Test the 208- and 213-task batteries with the full packed basis and short names, also the latter's independently selected subset. Compare on ground calls on the original 192 validation and 384 stream samples used in the earlier rival experiment. Only the given rows and grammar are available before deciding. Count lost good answers against errors prevented. Keep this as a diagnostic pending evidence on fresh tasks.

### Buying one answer

Having found three useful disagreements on three-function tasks and one unhelpful one on two-function tasks, test a membership oracle where one actually exists. This is an experiment on the generated functional language. No extra labels are available at deployment on ARC. Use the five names already selected by the two-function experiment. Keep the learner blind to the recipe.

Sample 16 new sets of given and test rows per expression, with identical scheme and sizes to the three-function challenge. Keep the 213 known recipes as one block. In a second block generate up to 32 further tasks of each result family at four and five operations. Use an independent disposable frame to exclude equivalence under any type-respecting input permutation with a previous recipe and require sensitivity to all three functions. Seed the recipe draw at 2026121371 and the row generators at 7001 through 7016. Report the blocks separately, including any empty strata, and avoid treating repeated measurements of one recipe as independent expressions.

Run regular synthesis once. On accepted answers only compare four choices. Keep the answer. Abstain if a packed split exhibits a disagreement. Ask about the first fresh-function input unconditionally. Ask only when a split supplies a disagreement, using the separating input. The last two consult a separate process evaluating the reference program on that **one** input. On a defined contradiction, discard the old solution and rerun ordinary synthesis with the answer appended to the given rows. No automatic acceptance of the rival. If no defined response can be obtained, retain the original choice and record the interruption. Use the original 1M search allowance across both attempts, the decision procedure, asking and checking the response. As in X6 report verification work separately. Include the setup cost of generating the fresh closure pool separately. Evaluate only committed decisions in a separate invocation with the 200 withheld rows. Measure good answers lost as well as wrong ones identified or repaired. A question is valuable only when its benefit justifies its cost.

### Factoring the cost of validation

The first 384 shallow tasks exposed a large price for discovering more operations. Many counterfactual trials differ only in which calls a private witness bank can make. In a joint search even a failed attempt there affects the steps an ordinary solver can afford. A cached ordinary verdict for one allowance cannot simply be reused for another.

Try a separate search contract on the eight first-campaign dictionaries already chosen by co-occurring calls for the packed bank. An isolated packed attempt gets the usual quarter. A verified answer takes precedence. The evaluator has no access to a judging row when deciding whether to continue. If it did not solve, run ordinary search from scratch. Compare the exact remaining allowance, reserving the next power of two above the packed cost (capped at one quarter), and reserving the whole quarter. Assign the full ordinary budget to a task with no witness dictionary. Keep reserved capacity separate from actual work and report both. When comparing proposals, price the full reservation on fallback. Cheap misses alone get no credit. This scheduling choice is experimental.

Measure the actual validation panel, the full dictionary and every leave-one-out closure. Keep all work of the second search with the same problem, grammar, settings and **exact** allowance in a single scalar price table within that panel. Show that repeated probes of the same conditions reproduce the same vector with caching disabled. Compare the number of admitted names that would fail their final removal test under this change. On the following 192 stream problems compare all three reservations to the existing regular schedule. No release claim from reusing these development problems. A change of schedule could require a fresh admission run.

### Changing the schedule during learning

The fixed dictionaries passed all 201 removals at the exact remainder. Rounding bought at most eight more reusable prices over 10,166 probes. Use the exact remainder. Make this a single optional contract for actual solving, learning, and validation. The first search has its own root and ledger. It gets a quarter of the allowance including setup. An accepted first result terminates the search even if independent scoring later refutes it. After a miss, give a fresh ordinary root the rest of the search allowance subject to any outer limit, which can include verification. Price the common program on all given rows in either case.

Compare the packed-only placement and the witness-first two-view placement on the same eight development orders. Start afresh including the catalog so the schedule can change acquisition. For each one, compare keeping reusable scalar prices with paying for every search stage again. Allow full-vector reuse on exactly repeated proposals in both, as before. Require the same admission path, including trial prices and judgments, and the same final stream decisions. Verify the accepted set and every individual removal from scratch under a fresh VM. No trial can reuse a price from a different panel, role, ordered grammar, panel position or exact stage allowance. No cross-proposal price is consulted for collecting a trace. The comparison to earlier admissions measures the effect of scheduling across learning and use together. Record all changes in archive, accepted scope, judging failures and paid work. Continue to keep independent X5 test outcomes out of these decisions.


### Vocabulary at the composition bank

In several development orders almost every usable operation went to the packed search. The existing multi-step word distances only guide ordinary leaf search. Test what happens if the packed search, too, can consult these tables. Use the same two frozen first-hour archives as the earlier last-application diagnostic. Compare the deployed names and the dependency-free subgrammar. Use the 192 validation tasks with the same 32 given examples and independent 200 checks. At size 5 allow 1M work as in the original forest experiment. At size 12 allow 1.25M, the actual maximum packed allowance under split deployment. This is an isolated search for proposals. No change to evidence, acceptance or deployment follows from the number of fits.

At each level first try operations returning the target type. Compare this to the original enumeration order. Also rank the individual edges on the first support row before evaluating them, using the learned output mask given the argument classes. Try those that can produce the target label first. Compare one further tie-break by the minimum remaining cost of a path in the learned word graph. Use the same forward and backward tables as in ordinary wake. Missing information fails open. Another control reverses the order among same-output candidates. No alternatives can disappear when all levels complete. A difference in the order of complete answers of equal size is possible. A final speculative arm may skip an edge when the minimum learned remaining cost exceeds the allowance to the final size. Measure the lost answers, and repeat every such failed attempt from scratch with the unassisted search under the remaining cap. Charge label reads and all preparation. A label derived from the target can rank candidates here. It cannot lower the price used for evidence at deployment without accounting for that choice.


### Can a problem retrieve the calls of an earlier derivation?

Ranking single edges improved 142 to 146 correct proposals on the wider grammars at size 12, with a 39M setup cost for about 5.7M in workload savings. Try retrieving whole grammars instead. Take the same two hour-one checkpoints, same two banks per checkpoint. A training item consists of a checked solution's input and output type signature, its original given rows and the set of library calls in its transitive dependencies intersected with the bank. Do not count the root itself. Drop empty training items. No task name, hidden row or recipe enters the index.

Compare six ways of choosing a smaller initial grammar. Use the first definitions, a uniform sample, the most frequently called definitions, the most frequent within the same type signature, those used in nearby output distributions, and those used in nearby distributions of input/output pairs. For the last two, make one histogram per learned vocabulary word. Pool input labels of the same type and use the paired word on the result type. Among examples with the same signature take the square root of the training count in this bucket, rounded up, nearest by histogram intersection. Count calls once per example. Back off to global popularity to break ties, then to the original registration order. Keep the original relative order of the selected productions. Try widths one quarter and one half, rounded up, of the bank. Give the first bank that fraction of the 1.25M cap after lookup and pay for a fresh complete bank on any miss with all remaining work. Neither acceptance nor hidden rows enter this decision. Any retrieved fit must agree on all given rows.

Compare to the complete bank without retrieval. Report gains, losses, errors, cost of lookup, cost of training the index and cost on common correct proposals. Use two sets, the previously used 192 validation jobs and the 384 shallow stream jobs in the separate curriculum. None of the latter expressions was admitted to the primary archive. The same problems recur across checkpoints. Treat this as a proposal and acquisition study. Keep final acceptance by the usual solver and the third pass separate.


### Keeping the work of the predicted subgrammar

On the separate shallow stream a quarter-width proposal using pairs gave 148 checked early fits across the two large dictionaries, against 109 for popularity and 35 for random choice. The full baseline gave 324 checked by itself, and retrieval followed by fallback ended at 322. A restart pays twice for many of the same candidates.

Use one graph. Run the same retrieval methods and widths, preserving relative order inside each group. First try placing the retrieved productions before the others at each size. Then keep that placement and give a cost of one to a predicted production and two to every other production. Variables still cost one. This changes the shape of the search region. Every program up to total cost 12 is in the finite problem, which can exclude some programs with at most 12 nodes. Work is a separate limit of 1.25M, including lookup and ranking, with no extra allowance. The two prices are the simplest positive integer distinction. Include all the previous controls. Keep ranking and code length separate. Use independent explicit tree enumeration with weighted costs for the graph check.

These are the same development data as the previous comparison. Verify the selected names, index costs and work relative to the previous run. Report checked and failed proposals, paired wins and losses and common work. A learned order that reads the target needs an evidence correction for full deployment. Also test the fixed type and call orders, which need no access to the target beyond its type.


### What can be retained after a refutation?

The single graph helped different dictionaries in opposite directions when using learned prices. Return to unit prices and keep the enumeration order intact. Measure three changes alone and together.

1. Discard the other colors of the current root when splitting it on a required row. This is legal only on the path to a concrete target. Keep every alternative when dividing a child. A diagnostic enumerating possible counterexamples still needs all the colors.
2. Preserve memoized partitions at the next cost level. A memoized child has strictly less allowance than the current root, so all of its potentially useful incoming edges are already complete. Keep exact old color, row and remaining allowance as key. Never reuse a root partition while extending its incoming edges.
3. Reuse pure operator applications on equal concrete values inside a graph, even when the preceding colors differ. Keep a small direct-mapped table (4,096 slots) local to the graph. Check the exact typed operator and values. Charge for allocation and every lookup. Never cache fuel exhaustion.

Run on 192 validation and 384 shallow problems with the same two checkpoints and two banks. Compare against the previous unit-price baseline at size 12 and 1.25M cells. Re-run exhaustive weighted and unit checks for every change. Compare checked proposals and total search and CPU, including memory failures. Any change to the first program within the completed part of the old computation needs investigation. Use the fixed seed for indexing and report workloads with different effects separately.

### Pricing the whole deployment at its real allowance

A raw proposal may still fail the evidence and rival tests. The experiments with continuation order used 1.25M in a single bank. The original four agendas select policies and modules using 1M on a complete solve and then serve at 5M. The full deployments often fall behind the same passive operations. Diagnose the effect of the cap and routing under a common recent kernel. Never update a primary checkpoint.

Replay each first-hour deployment on the 192 validation cases at 1M and 5M. Keep track of the rotating 24-case model panel and its 40 neighboring cases. Repeat at 5M on the other 384 shallow curriculum cases with no oracle. Compare the original complete model, the original passive dictionary, both with the latest packed search, and placing all current operations in both search roles. Also try replacing the proposal bank with all definitions with no library dependencies, keeping just the existing general operators and no policies. Compare to only that proposal bank, and repeat with definitions used by checked programs. Finally price first trying such a proposal bank followed by the original general operators with the exact remainder. These extra controls are hypotheses for admission, not authorized deployment. Test the sensitivity of the smaller selection panel and of its strict veto rule. No final test examples enter this experiment.

### Should admission use the serving allowance?

At 1M the passive library solved 100 of 256 on the four module panels, against 80 for replacing its proposal bank with the dependency-free archive. On the rest of validation the same comparison was 79 to 137. At 5M the figures for the module panels were 101 to 105. Fixed membership favors operations already selected for that panel at that particular allowance.

Compare live split campaigns in all eight previous development orders, both packed only and packed then general placements. Start from primitives in each condition. Use 1M versus 5M for every trial, preserving the 5M solve allowance, voted groups, the strict no-loss rule, and the same 64 tasks per module panel. Run both arms in the same revision, including persistent child partitions. Stop after the first cohort. Check every surviving omission in fresh processes or VMs without early veto, then all 192 stream tasks per order without an oracle at 5M. Report the extra cost to learn, the wrong answers and the paid downstream work. This tests moving the price independently of lengthening the subsequent search.

In a live protocol, more ablations also let older tickets win the agenda's priority comparison before the end of the first cohort. The first completed pair exposed this difference. In addition to checking the exact same proposed names and solve and abstraction work, record these interleaved inspection, lifting and policy costs separately. The final dictionaries are independently rechecked without policies.

### Can an earlier solution supply a counterfactual for its own calls?

On validation the dependency-free archive as a whole is much better than most deployed subsets. Retaining every single member on that evidence would bypass the individual admission requirement. Try a sparse measurement on the stream instead. Retain the same initial catalog archive in each arm. Select the first two original development orders (4195, 6329) and both curriculum orders (1877, 6217). Seal the archive before observing any stream jobs. For each run take the first 192 stream problems as probes, then the next 192 for evaluation. Use the native 5M limit, no query oracle, a split packed bank of all dependency-free definitions and primitive fallback. A terminal program goes to the independent judging rows. Omitted definitions never change the values in a retained program.

Record the calls of each returned program, even a wrong one. Re-execute the whole solve with each call individually removed, preserving the same work limit and verification. Independently choose one uniformly random omission on every problem, including misses. Charge the actual lookup, solve and checks. This measures direct credit on observed derivations. It can miss indirect losses on other tasks. Inspect the random omissions for that bias. Compare retaining checked calls, calls with measured positive savings, those with a net positive outcome or savings, an equal-width random sample, the earlier strict admission campaigns, and the whole bank. Report the number of observations contributing to each decision and recheck outcomes on tasks excluded from selection. This is an experiment on sparse utility measurements. No changes to membership in any live X5 archive or gate.

### Rechecking an individual use after changing its neighbors

The sparse study found that calling an operation predicted value on the next 192 stream problems. Deletion at every observed use added little predictive value. Test if keeping just the first *demonstrated* benefit per name reduces the cost of acquiring this evidence. Continue on the two development orders with a long stream, 4195 and 6329. Use the same initial catalog and the 5M split packed solver. Each first encounter gets one attempt with the complete dependency-free proposal bank and ordinary primitives. On a checked program, for each called operation with no evidence yet, run the omission. Save the first task number on which including that name strictly improves utility. A faster checked solution counts. Keep the raw trace including negative results. No other task can supply a missing witness at review.

At 192, 384, 768 and 1,536 exposures take the names with a witness. Recheck those exact pairs in the proposed dictionary, requiring both that the full answer still calls the name and that inclusion still strictly improves utility. Remove failures in one batch and repeat until stable. This is a local explanation of one use. It does not clear the gate requiring individual ablations over the entire validation panel.

On the last 464 stream items measure the four rechecked dictionaries, all checked calls by the end of exposure, all eligible names, an equal-width random subset and a first-in-order subset matched to the final rechecked dictionary, primitives and both prior strict first-cohort decisions. Score the same proposals against the 64 module cases at 1M and 5M against the primitive baseline. Keep scores separate by order. All of these are development data. No score on the last 464 is available to the learner. File and process boundaries enforce the order. Changes in the number of calls and of rechecked names and the price of the extra tests matter as much as the final score. No use of the other generated splits or transfer answers.

### Extra validation problems under the strict rule

One order loses an answer to a wrong composition if we offer all the operations with a useful call. The matched budget experiment also suggests overfitting to panel membership. How much would *more tasks*, at 1M each, buy without any relaxation? Reuse the same first catalog and four orders as in the sparse credit experiment. Reconstruct the original 64-case panel. Replace it with the first 64 stream cases, replace it with the first 192, or append the first 192 to the original 64. Do this as an isolated campaign before any other agenda jobs. Use the same calls nominated in groups by a full run on each panel, the complete decision procedure with exact split price reuse, a repeated no-loss sweep and a final Pareto comparison. Recheck every individual and whole-dictionary price in a new kernel without reuse. Compare the resulting scopes at 5M on the next 192 problems. Require the original-panel arm to reproduce the original admissions and the earlier 192 scores. Compare equally wide panels before attributing changes to the extra validation cases. This is still development, using no final transfers.

After the 464-case comparison the checked call set and last reviewed set were identical. As a scoring-only follow-up, parse each submitted program back into the original catalog, recheck the given rows and original verdict, and report extrapolation to the existing 200 longer, wider inputs per task. Break the new comparison down by generation depth. The candidate dictionaries have already been fixed and scored. Neither the catalog nor any candidate can learn from that scorer.

### Reusing conflicts within a decision tree

The original support experiment had either a global separator or two contexts selected by one guard. Can we discover several successive cuts without one fixed coordinate on an entire side? In a fresh diagnostic, generate tables over one to three Boolean decisions, each choosing one of two continuations. Each final region has its own key. Make the key and guard order uninformative by randomizing coordinates, using independent scalar distractors, and checking on fresh inputs and a wider key alphabet. Also test replacing Boolean inputs by comparisons on two numerical columns. Vary the number and coding of decisions without giving the resulting tree or width to search.

Keep the prior single split and the unguarded solver as controls. Search for a sufficient coordinate on the actual support of each prospective leaf. Count a conflict only if both its endpoint rows remain. Do not infer a value of a conditional when the selected guard faults. Every input value in a proposed quotient must have two independent examples and all occurrences on that support must agree on the target. Keep the ordinary routes in competition, count all choices and bill all stages including failed factorizations. Use a common 5M cap. Report found and checked solutions, wrong answers, costs and measured conditional depth separately. Test cross-order reuse of a support inside the search. A logarithmic number of conditional tests at execution would not imply a logarithmic search.

The first depth-first tree search spent its 256 splits under early guards. It lost eleven of the sixteen single-guard successes from the shallow arm. Try iterative deepening through three decisions. Give each depth the same 256-cut limit and always use the same 5M overall cap. Compare bank order, balance and separation of target classes. For the latter measure the improvement in predicting the target by the empirical frequency in each child, using leave-one-out collision frequencies. A constant or near-empty support is uninformative. Cache only completed support questions. Deeper search and these priorities are optional. A balanced generator can favor balance even without observing any outputs. If the mechanism is promising, test unbalanced and irregular trees on new seeds.

Iterative deepening recovered all sixteen single-switch problems. Balance recovered every depth-three case with supplied flags. The purity score recovered all depth-two comparison cases. Neither got any depth-three comparison. In two cases the general expression bank consumed the whole 5M before considering a single dependency. Isolate a Boolean continuation after cost two, drawing from exactly the existing classes, prices and permitted operators. Charge its preparation, all predicate evaluation and all split scoring. Never insert results into the ongoing ordinary bank. Cross both priorities with the original and restricted schedule. For sensitivity to rote balance include a hybrid ranking using balance to break ties in the purity score.

The level-two intervention was inert. On scalar-only banks the next occupied cost after one can be three. The scheduler never offered the intervention a chance to run. Restart from the initial bank of input and literal columns. Restrict only costs over two to Boolean results. Record the preparation and ranking costs. Compare to the same searches with the original scheduling at three.

### What should a guard conserve?

The restricted schedule made the first two depths cheaper but still solved none at depth three with comparison guards. Compare candidate guard rankings in isolation, before changing the solver again. The [column generator](tree-cuts.lisp) emits exactly the guards and single keys in the separate Boolean continuation on the earlier development tasks. For scoring only it also exports the true decision columns. Compare independence of target labels, agreement inside key fibers, and preservation of key values across a split. A coordinate consulted after the split may be much more predictive of the target on one side while retaining much the same range of inputs. Report ranks, including ties in the original order, for the first original test or complement. Measure both the root and supports reached after a known test. A good offline rank must be checked inside actual bounded synthesis.

On every comparison task and every two-level child support from those depth-three tasks, the best coordinate's leave-one-out prediction score ranked a correct test first. This rank uses the supplied labels. A separate stability weighting did not improve those results. Try that score directly in the 5M solver. For each side and key count the ordered pairs agreeing on both key and target, dividing each key value's count by the number of other occurrences of the value. Give singletons no credit. Use the best total for each side, adding the two. The key need never be offered as the final answer. This is ordering only. Charge the group-by, the passes over the input, the counts, sorting and support checks. The scorer is forbidden to communicate any selected guard to search.

The full key score used about 3M before the first choice on deep cases. Keep every guard eligible. Reorder only the first ceiling of the square root of the count by each of two cheap scores (balance, target purity), applying the expensive key score to their union. Compare the same controls with and without an independent necessary-condition index. A leaf for one coordinate requires a second original input agreeing on that key and the target. If a row lacks such a partner even on the parent problem, that row can never belong to a sufficient leaf using that key. Index these rows once. Keep the full per-leaf check on all survivors.

At depth three the two-stage ranking solved eight of eight Boolean-input problems and three of eight comparisons. Without either the supporting-row table or memoization it solved none of the comparisons. Distinguish the value of the original 256-cut reservation from the global 5M limit using a fourfold increase of each, first on the identical implementation. Then compare compiling the guard columns once into two bit sets, one for true and one for false. A live fault remains outside both and refutes the split. Count reading each column, each word operation on masks and all rejections. Compare a further intervention that counts only final splits with a possible key on each side against the cut quota. Never discount this work from the cell cap.

Compiling masks and doubling twice the count of allowed splits got seven of eight comparison trees. Expending the quota only after the candidate could pass the necessary single-key check did worse and required more lookups. Transpose the masks instead. For each row store all orientations of guards selecting it. For each key, a row lacking any partner and two rows sharing the key while disagreeing on the target are reusable reasons to rule out a whole set of orientations at the last decision. Intersect these requirements by word operations. An unrejected branch still has to pass every ordinary test, including the complete independence and target-dependency checks. Compare with and without this precheck at identical cut and cell budgets.

### A lower bound on decision depth

The transposed check accelerates some split trials, with four of eight hard comparison solves at 256 and at 64 cuts, but zero at 1,024. Test a complementary necessary condition before looking at any guard. A leaf using a key can carry at most one target for each key value and must carry at least two supporting rows per value. For any positive integer row weights take the largest mass of an eligible target for each key value and sum. Maximize over keys to get a single-leaf upper bound C. A d-deep tree cannot cover mass greater than 2^d C. This bound concerns the restricted language of supported leaves, never arbitrary solutions. Do not remove a key merely for high cardinality or a fault outside the putative leaf.

On the development tables the unit-weight bound excludes one split for all deeper cases. In exploratory calculations, downweighting common targets was weak. Instead choose a key maximizing the bound and decrease the weight of its best-supported rows. Multipliers one half, three quarters and seven eighths were tried. Three quarters gave useful certificates in the fewest iterations overall. Use integer weights and at most 24 downweightings. Stop once the minimum feasible depth reaches the configured maximum or after the initial weighting if one split remains possible. Compare with a single unit-weight pass and disabling the bound. Cross with mask transposition on the same limited ranking. Count all bound computations in the 5M cap. Any assessment on fresh encodings must wait until after these experiments.

### Transfer of nested cuts

Freeze the solver in tree9. On all 48 development trials the 24-update bound with up to 1,024 cuts per depth passed all 257 new inputs. This is a chosen setting. Run it on 12 new seeds (31 through 42), both Boolean and comparison encodings, depths two and three. Change the key alphabets and final expressions, and draw different support sizes for each leaf. Compare shared controls at each level, a chain with one new leaf per decision, and independent controls at each internal node. Randomize inactive controls and input order. Use 257 fresh rows for judging. Give the same grammar and 5M cap to every condition. No arm gets the relevant depth, leaf expressions, tests or tree. Include the flat solver, a single partition, the same wider search without the mass bound and with only one unit-weight bound. Give each of these the same limit of 1,024. Test the optional transposition separately. This transfer is scored before changing the algorithm again.

After scoring the transfer, add controls on those same 144 tasks with no changes to tree9. Cross the unit bound with transposition, measure transposition alone, remove the leaf memo or the support index from the unbounded-depth-estimate arm, and try the early Boolean classes in bank order. Treat these as follow-up analyses. All use the same 1,024 split quota. Compare task by task.

### Nested cuts in the kernel

The extra 24 weight updates bought one net check on transfer when combined with transposition (two gains, one loss) for 9.54M extra search cells. Keep unit mass only. Give nested cuts up to three quarters of the remaining search budget for planning and preserve ordinary acceptance, default single-cut behavior and a switch to disable the route. Charge all precomputation and prediction. Check that the necessary conditions preserve every feasible last decision on small instances, including duplicate inputs and off-support faults. Test the retained policy and the existing defaults on heterogeneous workloads. Keep the original transfer results distinct from any further development on these examples.

The most difficult cases have several hundred guards. Comparing a guard with every original row for every low-arity key alone exhausts much of the 5M budget. Try summarizing where each key helps. Mark a row when using that key to predict the output on it improves on leave-one-out prediction with no key. Score each guard by how differently it splits the marks from splitting the support, using counts on bit sets. This approximates a conserved dependence without fitting a function to predict the guard. It can be wrong and may only affect ordering. Compare with the expensive ranking and the simple bank order on the 144 development cases, then choose a policy before scoring new cases.

The marked-row rank recovered five of twelve deep local comparisons, all depth-two cases and eleven of twelve shared comparisons. Seven of twelve deep chain cases with Boolean controls still fail. Compare cut budgets of 64, 256, 1,024 and 4,096 for the same cell budget, as well as caching exhausted subproblems by exact support and remaining depth. A cutoff does not establish such an exhaustion. Test a further ordering that prioritizes splits with one child that can already use an independently supported coordinate. Also allow the same key on different branches. A choice of one function on each side need not collapse to the same function.

At 256 cuts, reusing completed subtrees saved 0.70M cells with the same 125 solved. Preferring any guard with one side surviving the partial conflict check cut that to 85, despite improving both kinds of chain. Test whether confirming that side exactly before promoting the guard solves the interference. Give the same opportunities to every ranked guard. Compare against unmodified correlation ranking with a tighter limit on the amount of a support any single leaf can absorb, at all internal nodes.

### Measuring collateral cost for nested charts

Freeze the simplified solver in tree13. It uses the binary prediction marks, exact per-support answers including completed failures, transposed conflicts at the final split and a unit-mass upper bound throughout the tree. At each depth attempt no more than the declared cut quota. Planning spends at most three quarters of the remaining allowance. Recheck on development before any transfer claim. On the four external public sets and the original X4 held-out tasks in early and wake modes compare five settings. Disable the guarded route, keep one split, allow depth three, then increase the separator quota from 64 to 256 for each of the last two. Use the actual gate drivers at their full original budgets, with separate copies of the same kernel, task files and unchanged public references. Measure lost cases and wrong answers. A gain on a custom table alone does not establish a good default.

### New conditional transfer after the ranking changes

Seal tree13 for a final transfer. Compare no chart partition, the single guard and depth three at equal quotas of 256 for each depth and 5M cells total. Also report depth three at the default quota of 64. Use seeds 601 through 616, anonymous inputs, Boolean and comparison tests, depth two or three with three or five leaves. Each node has its own switch. Mix shorter and longer paths, inactive switches, new formulas and an unequal number of examples under each leaf. Use different keys for each leaf, the same key for all leaves, or a scalar derived from a list at each leaf. Include nuisance columns in all three. Score the programs over 257 fresh examples drawn over a wider range. Keep the same acceptance criteria even for a harder family. Report any solved tasks from other routes too. No exposure of the expressions, key choices, order or test cases to the solver.

### Scheduling the cost of a split

LF250 changed in three places at 64 cuts. The largest regression was c224. Two speculative plans in one position subproblem cost 58,974 and 54,256 cells together out of 150,000. Their estimates were 145 and 157. The normal route had finished the same intermediate problem for 98,406 cells. X4 also produced two changes in outcome with no partition ever winning a child. A change in scheduling alone can change which answer is confirmed. Retain the changed cases as diagnostic examples without using their identifiers in the kernel.

Estimate the price of the optional nested plan from the cheap prefix, new candidates returning Boolean results, and one round of index construction. Use the existing typed count of candidate applications and average observed cell costs. Compare each component with the original price of one sweep of the support. A further necessary condition is independent recurrence of each target value even before inspecting a single key, since every admissible leaf requires this property. Evaluate on the same development cases and external suites before making a choice about defaults.

On the earlier 144 tasks, index-only, prefix-only and combined estimates moved the same 123 checks to 122. The recurrence test did not change this result. Use the combined estimate with recurrence in the next trial. It restored LF250 c224 in a diagnostic run. DreamCoder ec044 exposed an ambiguity. The solver combined two leaves with a guard when one of them already covered all rows. Try extending each solved leaf to the parent requirement before retaining the decision. Pay for each of these trials. Multiply the alternatives by one plus the number of leaves and keep all verification, ambiguity and evidence checks. Compare the full public and X4 results. In the newly supported topologies, a previously measured result may remain useful even when a fresh search would stop earlier in this version.

### Should nested charts be the default?

Rerun the eight development orders from the serving-cost study under tree15, for proposal-only and proposal-then-general placements, at 1M admission and 5M serving. Hold the split schedule fixed. Vary just one vs three decisions per path with 64 allowed trials per depth. Compare catalog acquisition, rechecked admission and the next 192 problems per order. These are existing development streams. The replica stays closed. Also run the full unit suite, X3 quick, X6 and X9 at depth three. Numerical gates remain as before.

### Conflicts in a grammar change

The enlarged admission panels preserved very little of the catalog. First determine how many vetoes involved a known bad program, how many merely ran out of work, and how many appeared during the mandatory backward sweep. Keep the orders, original and augmented panels, 1M split and scoring tasks from the earlier study. Use the original 64 and their union with the 192 extra cases. Compare the complete proposal bank with and without dependencies against the primitive incumbent. Record the applications in the two terminal programs, even wrong answers. A bad program supplies a subset of the operations involved. It does not prove any superset of that subset loses. Use conflicts only to suggest a different dictionary. No positive admission may use a partial panel or omit an individual check.

### Holding the resulting dictionary fixed

The depth-three setting increased the archive by one name in every order, and hurt later stream outcomes in both placements. Keep the default single decision. Rerun both initial campaigns and all the independent checks. With no change to the model after review, switch to the other depth for the following stream. This crossing is a diagnostic. The switched scheduler has not been vetted on the admission panel.

The [wide comparison](results/conflicts/summary.tsv) on the 256-case panels gained 44, 44, 88 and 78 outcomes over the incumbent. It lost two, three, one and two. Six losses came from bad terminal compositions. The two misses concern the same task, where both primitive runs held an accepted answer at their exact cap. In contrast, the incremental procedure suffered 248 group vetoes from a checked answer becoming a miss, across all four panels. These are not 248 distinct tasks.

Try a single additional nomination before the ordinary call groups. In one condition, use all the operations called by a checked answer in the trial of the wide grammar. In the other, also replay those of its wrong answers which worsened a verdict. In panel order try to disable each such derivation by dropping one name with the fewest checked groups lost, counting reverse dependencies. Break ties by archive order. A new group can be repriced as usual on the unchanged panel. Both controls still see every original call group, all removal sweeps and a final independent check on every name. Try the 64 and 256 panels, fixed costs, no use of an oracle during the subsequent 192 problems.

### Time as a source of conflicts

On the opening bids the same late primitive task refuted both kinds of group in 4195 and 6329. The other two large panels had counterexamples involving wrong programs. One such program persisted even after disabling the original derivation. Inspect the primitive and wide schedules at prefix fractions 1/4, 1/16, 1/64 and 1/256. Each schedule uses one fraction on every problem and preserves the 1M total. Compare complete price vectors. Repeat the ordinary 1/4 condition as a check. This is a diagnostic of scheduling on the same 256 cases.

### Conditional placement after an adverse observation

The [uniform deadline sweep](results/quantum/summary.tsv) preserved the exact late task only at 1/256 and sacrificed almost every gain. In the 1877 backward sweep after the repaired opening, the first removal exposed two cheaper programs that became reachable slightly below 250k. A benefit on other problems could not veto that removal. The next experiment asks if the **same name can remain in contexts where it has caused no harm**, including contexts where its contribution is still neutral.

Use one immutable proposal dictionary with a conditional scope for each ordered type signature, and one ordinary grammar. The first campaign starts from primitives. A checked call group can join the proposal scope of every context in which it has no adverse outcome. Test the whole change against the previous vector. On removal of an operation and all callers, if the smaller grammar gives a better outcome anywhere, try removing it just on the affected contexts. Require every survivor to pass the original full marginal test, including dependencies, in the final model. After any changed sweep, repeat. Compare the whole result against the primitive incumbent. If a complete context has become harmful after the removal sweep, try dropping that context and rechecking all removals to stability before the final comparison.

Use the same four development orders and 64 or 256 modules. Keep 1M and 5M search allowances, charge a lookup at one unit per input and output type, and use an exact independent pricing pass. Reproduce the original unconditional schedule as a control. Compare conditional placement with requiring a demonstrated gain in each individual context. Also permute the assignment of tasks to type groups separately at training and at use. Unseen contexts receive primitives. This choice concerns a fixed family of admission scopes, not the guard-label or model-selection sets. The next 192 tasks are the untouched-within-run comparison. No assertion that each use of one context has positive value follows from a win on the panel.

### Opening bids on the other orders

An opening bid improved small-panel transfer in aggregate on the four orders, with a particularly large gain in order 6217 and almost no added benefit from the specific conflict heuristic. On the enlarged panel only order 1877 gained. Extend just the 64-case comparison to the four remaining development orders, 7816, 4099, 7117 and 8461. Use the same split, same follow-up stream positions 192 through 383 and fresh checks. Give the original procedure, the union and the conflict-directed union the same opportunity. These orders share the 2,000-case stream. No replica scores are involved.

### Verifying changes to guidance at the serving price

The first-hour controls include a model where guidance helped on the 24-case selection slice and harmed later outcomes, and others whose current selection slice no longer supports a previous change. Epochs rotate this slice, even if the dictionary stays fixed. Any two policies can also trade places when given a larger allowance.

Try a second admission step for learned guidance only. Keep the same rotating 24-case screen with a 1M cap. A proposal must first pass that screen. Then require the same strict comparison at the initial search allowance of 5M on the entire, fixed set of 64 model-selection cases. This block includes the screen cases. No module-admission, guard-fitting, later stream problems or external test cases are added. Reuse a paid price only for an unchanged model. Charge every attempted proposal and independent comparison. Include this setting in the run identity and verify reloading. The reference stays unchanged. First compare from the catalog with both learning protocols at fixed exposure and evaluate on training stream problems. This is a test of how to change guidance over a fixed library, separate from which names deserve admission.

Use orders 4195 and 6329 on the main catalog and 1877 and 6217 on the school data. Drain the initial stage. Compare the existing and confirmed decisions under the original schedule and a packed, split, proposal-first schedule for both placements. Keep the rest identical. Reconstruct the resulting state in another kernel and reproduce the entire cached price vector. Compare both sets of guidance to the passive grammar on the 64 model-selection problems, then on the first 192 stream problems. For these fixed exposures there is no adaptation during scoring.

### A guard for the whole proposal bank

A new grammar can change the search even on a problem whose answer never mentions any of its operations. Test one shared Boolean decision about where to propose compositions. Keep the two solvers fixed at primitives and the whole catalog proposal bank of the conflicts experiment. This is an isolation study before removal testing. It gives no permission to deploy these names.

Use the same four orders, both cumulative panels of 64 and 256, and the same 192 subsequent problems. Train all decisions only on the panel. Measure every choice at the actual remaining allowance, including startup. Use `problem-signature` from the reflective record, which already includes types and three invariants for each of six learned vocabulary words. Fit three policies on training outcomes.

1. Fall back wherever this signature has ever made the outcome worse.
2. Also require a rank gain somewhere with the same signature.
3. Ask the ordinary guard learner for a Boolean separator of the distinct gain and loss signatures. A loss takes precedence at a collision. Ignore uninformative signatures when fitting. A failed fit licenses no change.

Include the type flags alone, flags and words jointly, and a uniform permutation of the latter among problems, independent between fit and transfer. Charge the same signature reading and a fixed decision allowance for all alternatives so each choice can use a single measured pair. Compare the resulting vector with the original, fee-free incumbent using the existing admission rule. A veto restores that incumbent. Retain unconditional controls. Compare both fits and transfer on actual paired outcomes, without making a validation claim about a fee-free or full-budget version of the same choice.

### Removal after fitting one guard

The first switch test gave two warnings. Shuffling word signatures often helped more than reading them. Some learned words called the very operations a removal test should disable. Apparent approvals of an always-off rule on the larger panel (including variants of the same case) would also have been spurious. The overhead alone changed a cutoff. Require a positive switch on at least one training problem. Repeated that comparison and its strict controls using the same version.

Try the following initial campaign from scratch on the same four original 64-case panels. Build words by measuring the proposal bank but only allow the words themselves to call primitive operations. Check the complete transitive dependency set at construction. Every point pays for its own true signature under all choices. Use the type-only, true and shuffled profiles. Compute a veto set for the proposed dictionary, using deterioration relative to primitives, including the price of the decision. Fall back to the ordinary solver on those signatures. Use the policy on unseen profiles as in the exclusion experiment.

Review each name and its dependents in reverse order. If the current vector does not strictly improve on that removal under the same guard, drop the name and recompute the veto set. Repeat until a sweep drops nothing. Recheck the final vector and all the single omissions without using any cached prices. The campaign also has to win against the uncharged primitive solver. Count discovery and rechecks separately. Never read the subsequent 192 examples before these decisions. Compare to the ordinary first campaign and to permuted features. This remains a development test. If gains survive, evaluate on the other four development orders before considering the live agenda.

### Panel size and the price of a guard

Early 64-case removal results lost much of the apparent gain. For instance the words treatment on 1877 retained 26 of 65 names and fell from the earlier unrestricted 112 checks to 56. The new words themselves also differ. Test the same removal procedure and controls on the full 256-case panel, which exposes more witnessed uses as well as more conflicts. Use the same 192 subsequent problems, now compared with the larger-panel unconditional decisions. Read both the final size and the number of vetoed signatures. If a stable improvement is confined to this setting, verify it on further orders there.

### Exposure control for the word decision

The unrestricted switch study gave 311 checked results compared to 319 for shuffling on the shorter panel. The number of times the proposal bank was used was different. Condition on the actual number of switches in the exclusion and inclusion treatments. For each order use the two independently priced columns on the same 192 subsequent problems to assign exactly this many by uniform random priority. Pair priorities between orders that share the same underlying expressions. Run the same control within each type signature, so a word competes against a draw with the same type-specific exposure. Use 10,000 deterministic draws and report the distributions of checks, errors and work. These are sensitivity checks on development data.

### Before the independent ten-hour comparison

Exercise ordinary validation prices and the larger stream, rather than only the compact startup test. Use training order 7711 on the primary data. For the packed, split, roots-first acquisition protocols compare 1,536 uninterrupted jobs with interruption at 887. Test proposal placement alone, proposal placement before general admission, and the latter with both position-pair searches and full confirmation of changes to guidance. Compare the complete journal and state except time and space measurements. Exercise every arm including removals on only twelve validation tasks. This is a deterministic software check and is ineligible as a transfer measurement.

### Value dependence after a change of coordinates

In the first 200 ARC training problems, the coordinate route achieved 14 checks and five errors with both direct enumeration and pullbacks. Before attempting to enlarge the solver, estimate what a more general factorization could even express. Use only the demonstrations of the **same first 200**, in the `confirm` source. Do not open results on the other half. Retain the old extent grammar. Permit a pointwise function of one or two transported values, shared across all positions and all demonstration pairs. Build all legal address columns at local sizes through three, keeping each distinct value column once. Test single columns first, then unordered pairs. Do two columns that fail separately determine the desired output jointly? Record whether every argument tuple in a factorization has independent support in a second demonstration. Compare full dependency testing to a cache of conflicts from failed column sets. Cap work at 20M. An exact dependency on a finite sample supplies no VM body and is not a solved problem. Treat these as potential targets for a later, fully priced search.

### From a finite dependence to a program

The previous measurement found five extra supported dependencies. Now try a restricted integer factor route after the old direct pullback in the **same** quarter budget. Keep the same columns, require support of each tuple on different source rows and look for a small arithmetic expression with at most one conditional on their quotient. Include observed integers at normal integer code prices. Expand into the original language, price the whole expression by names and check it on all rows. No arbitrary table is executable. Compare the first 200, at 20M, with the earlier pullback, with conflict reuse disabled and with singletons only. Before using the remaining data, look for transfer to other types of sequences, different alphabets, lengths and negative examples. This is development. If the first route looks weak we can still change it without opening the remaining tasks.


### Counting independent rows after collapsing inputs

On the development tasks one of the new point bodies uses division and remainder where a simpler conditional appears possible. The ordinary overlap search requires 16 observations. After grouping there can be many original observations but fewer than 16 classes. Test the identical search with the original population count in that eligibility check, while continuing to charge for operations on the quotient. No change to the evidence threshold, verification or review. Also measure actual retained search work as distinct from the isolated feasibility check, since the route has a smaller budget and often stops earlier.


### Reading values across a change of position space

Before considering transfer, measure within and outside the original rectangular domain. Generate 216 integer sequence problems independently. Use ranks one to three. Select each possible axis, keep the other axes intact. Apply four pointwise rules on one reading and seven rules on a pair, on both zipped halves and the Cartesian square along that axis. Vary the input alphabet between three and five signed integers. Generate twelve examples followed by eight separate checks with different lengths and a larger alphabet. These examples need no public benchmark or library. Use the usual program, scoring and evidence rules, with a 2M search budget. Compare cold, direct pullback, single reading, paired readings with and without the conflict cache. Separately compare the older overlap rule. Report ambiguous results, errors, cost and displaced solves. Measure changes caused by using a stricter or a looser support rule separately. Never select a guard using test labels.


### Can an oracle resolve the unobserved shape?

All 72 rank-two examples in the initial paired experiment returned a fit with a rival. On an increment problem the rival measured an inner dimension on row one instead of row zero. Both fit the rectangular demonstrations and disagree on a ragged probe. Without changing that review, use the existing finite oracle. First give it three additional ordinary inputs, then one singleton boundary per axis, preserving equal halves for a zip, and two more inputs. Include signed values outside the observed alphabet only after the three ordinary rows. None comes from the test pool. Compare one pass with an oracle check, sequential addition on failure and targeted addition. Keep the original 2M total including queries and restarts. Measure the same cases with the original direct pullback and with paired readings. No such oracle exists in the ARC data.


The first 256-row veto results have 144 checked with four errors for the vocabulary, 116 with six for types and 175 with eight for shuffled words. Ordinary placement on that larger panel gave 80 with seven. As planned repeat on orders 7816, 4099, 7117 and 8461. Compare against all three controls. There is no evidence yet that the advantage comes specifically from the learned vocabulary.


### Preserving a dependency when another example arrives

The targeted oracle used only 63 extra examples compared with 200 under sequential addition. Both finished at 27 checks and zero errors. Many candidate programs disappeared on the second attempt. The original support rule is not monotone. A new tuple in one example can invalidate every previously supported tuple by disqualifying the whole mapping, even where a small expression fits all rows.

Test a positive support condition. At least two distinct input tuples must each occur across different examples. Test the point expression on **every** tuple, including new singletons, charge by the full expanded code and retain review and fuzzing. Also measure a cheaper first pass fixing every dimension whose extent is already the same on the two sides. Relax those constraints if that pass fails. Use the same caps and fixtures. These are selection heuristics. Two shared values alone prove nothing about a general function. In particular watch the false acceptance rate in the 200 development problems.


### Work outside the main search ledger

The first aligned-axis run made more checks and charged fewer cells. It also used more CPU. A likely contributor is generating the mandatory 200 probe inputs for each candidate. Every nested draw flattens the same sample and recomputes its ranges. Test a sampler that computes this information once per type path and variable, keeps row and draw order and uses the same random state. Compare actual draws, answers, charges and programs including ambiguity against the unmodified generator. Time both under the same conditions, including a separate profile of probe generation. Change no evidence, shape, row counts or fault rules.


### Delay the search on unchanged axes

Keep the same order of programs as the aligned treatment. Grow the index bank on an axis of unchanged extent only when the restricted product failed. Reuse the other banks and all conflicts. Compare the point search and all oracle controls on the same crossed designs and the development grids. Measure any changes to which problems finish within the fixed allowance.


### Spending a counterexample on more than one rival

The aligned treatment still leaves all 42 rank-three Cartesian square cases unsolved under 2M. In examples with two successive rivals the third search often spends its remaining budget before reaching the earlier program again. Measure the same controls at 8M before concluding a specific algebraic limitation.

The kernel has already evaluated alternative programs that agree on the demonstrations by the time it returns a rival. In a separate experiment use those observations. When the current candidate passes the oracle but one rival fails, also test the other recorded, no-more-expensive fits against that witness, then, if still needed, the oracle. Buy at most the same seven examples in all and charge all probes. Include every purchased counterexample in the next full search. Never accept a program directly from this shortcut. Compare at both 2M and 8M and inspect how much it can cost on other families.


The batch rule reached 134 at 2M and 162 at 8M in the crossed design. Repeat against the previous single-witness procedure at all three prefix sizes (3, 5, 10) on all 61 catalog and 192 stream problems in the original finite oracle experiment, at 5M. Reconstruct every paid trial from the logs. Also check the ordinary direct and pullback arms of the 228 position-only examples. Implementation review and default selection should distinguish a technique for resolving ambiguity under an available oracle from a claim of broad transfer.


### Independent ten-hour architecture comparison, frozen on 13 December

The independent split above still stands. Use the [replica files](versions/replica/SHA256SUMS) throughout (digest `93380081fe8219cb6d5131083d766cf9a9f85f1d3c46098395d2338614cb2e7e`). Exercise the same code on primary data under `preReplica` before using the new tasks. For both 4057 and 5581 run all six of the following configurations for ten hours each. Each process starts empty, with the original limits and retention challenges. No oracle for scoring.

| Run | Packed, split | Admission | Acquisition | Both position proposals | Confirm model at 5M |
|---|---|---|---|---|---|
| b | No | Sweep | Standard | No | No |
| c | Yes | Composition only | Roots | No | No |
| s | Yes | Witness first | Standard | No | No |
| p | Yes | Witness first | Roots | No | No |
| t | Yes | Witness first | Roots | Yes | No |
| q | Yes | Witness first | Roots | Yes | Yes |

The primary comparison on this split is **p versus b**, a combined change of search, acquisition and admission. Compare c to p for placement, s to p for acquisition, p to t for the position proposals and t to q for confirmation. Compare hourly checkpoints on the same 480 cases with the same controls and cost definitions as the primary X5 experiment. In particular, publish the price and effect of removing each deployed name at hours one and ten. Score the intervening hours both with full guidance and with each family suppressed. Controls can be scored while the next hour runs. Decisions after the freeze do not change these jobs.

Report whether the checked recovery fraction reaches all the original names, and separately all 61. For the strong compounding conclusion require the late workload to be cheaper with no reduction in checked successes or increase in wrong answers, in each order. Also report intervals, cumulative acquisition debt, and estimates conditional on repetition at this same mix. A different split means the primary timings do not supply the denominator for this comparison.

As a descriptive check on exposure in both experiments, read the recipes offline and count the checked roots whose entire generating expression occurs in a later recipe. Allow simultaneous substitution into the input leaves, preserving repeated leaves. Count tasks, once per possible supplier. Compare this opportunity in the admission panel, later new questions and transfer, and report catalog operations separately. A matched recipe need not be useful and an unmatched one can have an equivalent implementation. In particular this cannot measure reuse of learned higher-order fragments. No recipe is available to the learner.

### A controlled change in recurring structure

The opportunity count on the primary data through hour eight found only 7–8 checked stream recipes per run matching both a panel problem and a transfer problem. Before testing the new split, construct a separate intervention on the recurrence of a **pair** of operations. Compare two streams A and B sharing one catalog, the same validation and transfer problems, and the same external checks. Choose a cycle of twelve pairs of unary sequence operations. Match the inner operators across the two worlds, and permute the outer ones cyclically. This preserves the number of mentions of each individual operation in training. Pick the first qualifying cycle in a seeded search, without using search performance. Use the same contexts, input rows and ordering on the two sides. Each generated recipe contains just its own marked pair among those 24. Require distinct nondegenerate behavior on the disposable probe frame, excluding the prior experiments up to argument renaming. An earlier feasibility count found 111 possible individual pairs before requiring a cycle.

Use data seed 20261215. Give each stream 96 questions, eight per pair. One version includes the bare pair once in each eight. A second version replaces each bare pair with another contextual use. These runs ask separately whether a paid, solved question is reusable and whether the same structure can be extracted when it is **never** posed directly. Mix the questions in random order. The 192 validation problems cover both families equally with surrounding operations. Keep the original disjoint panel rules. Use 240 unseen expressions of depths 3–6 including the marked pair in different positions. Count the regular and wider samples separately and together.

Use two fresh search orders, 2633 and 4567. Run the staged agenda with `p` settings, through both passes. Compare both passes with guidance and as libraries alone. Measure how much a second pass improves on pass one, then compare solving the very same task after exposure to its own family or the opposite one. Pair counterparts by recipe, preserving the two samples. Record retained, active, called and individually necessary training definitions, training and test costs, plus wrong acceptances. Compare the streams by order. A change to validation or the grouping of tasks based on outcomes would invalidate this test. This is a designed diagnostic for the availability of reusable structure. It cannot replace the ten-hour comparison.


For an offline check on the recurrent task, generate two extra sets of 200 rows per bare pair, on usual and shifted inputs. Check whether any archived unary entry computes that function, and whether the same behavior occurs in proper parts of its body after replacing a single shared subexpression with a fresh input. Apply this to both direct and indirect worlds and to the shared first pass. A subterm match is evidence about the representation. It grants no credit for naming the part, choosing it, or applying it. Only the actual training and scoring programs can do that.


### Can solving a larger task expose the smaller one?

The matched worlds exposed 40 of 48 in-family pairs somewhere in archived programs under indirect training. Zero appeared as named unary operations. With ordinary unit node prices, calling a two-operation unary fragment replaces three nodes with two. The existing fragment heuristic subtracts seven nodes for the definition and requires a positive net saving. It thus needs **eight** distinct supporting tasks, and can miss an occurrence at a different argument. Test an alternative before weakening any utility requirement.

On the same last 80 accepted solutions the agenda can inspect, gather typed cuts that separate a ground computation from all its free inputs. Replacing the cut and substituting back must recover the original expression exactly. Restrict the initial trial to binder-free regions with one to three distinct inputs, using the same frontier bound as the higher-order experiments. Count support once per solved task and exclude definitions already present up to the names of the parameters. Price a single best site per solution by the actual term code, once with and once without the full typed definition and change in codebook width. Also compare the old node estimate. The first question is which of these computations would even be nominated. This need not agree with whether they should be deployed.

Use the same matched worlds and two orders for a follow-up with at most eight additional proposals per ordinary abstraction ticket, on the same ticket budget. Require support in two or more distinct tasks. Compare positive net bit saving and positive call-site saving. The latter buys an experiment with the proposal even if a codebook would reject it. Require all the original checks, disjoint panels and caller removals before deployment. Include the cost of examining cuts, unsuccessful placements and changes to downstream inference and acquisition. These are exploratory comparisons motivated by the baseline. Evaluate any promising change on new data before recommending it.


### Explicit input relations at review

In the first X8 run two collection programs disagreed on unequal lengths, a case outside the task. In addition to the original control try a Boolean VM precondition on the declared parameters. It may reject invalid **unlabelled** probes. Reject a problem whose stated condition fails on any given or oracle row. Withhold a fit if the sampler cannot collect the requested number of valid probes after at most 64 draws per requested sample in total, or the predicate faults on a random draw. Account for all predicate evaluation, including rejected draws. No admission or search rule gets the predicate as a hint.

Use length agreement on both aligned-column operations, collection and dependency. Do not assert length agreement for a reindexing map or for the mask task. Compare on ten matching seeds, 9701–9710 for each of the two aligned problems at the original 50M allowance. Retain 200 probes, the small exhaustive tests and 512 new large examples per fit. Count all answers according to the original evaluator on the declared domain. Test an actual within-domain ambiguity, a sparse declared domain, out-of-domain oracle inputs and a failed predicate separately. Do not treat the experiment as automatically learning the condition or reducing search cost.


### Order of constructing a value and finding its address

When all target symbols occur in the source, a direct reindexing may still fail. On the factor experiment, try the restricted pointwise stage first where equal axes supply an inexpensive initial address map. Try the ordinary direct pullback next and the unrestricted factor last, preserving both the conflict cache and the existing readings. Keep the same overall one-quarter route limit. Run the 216 crossed synthetic tasks, the separate 228 position-only tasks and the ARC development half. Compare acquisition plus review and the number of checked programs that change. Report displacement even if the net is positive. The existing reviewer and counterexample rules are unchanged here.


### Preserved value frequencies as a scheduling signal

The earlier value stage gained 20 checked answers on the 216 transformed problems with the batched oracle. It lost 17 on the separate 228 position-only problems. Every loss hit the cap. A direct pullback has a particularly informative inverse when one demonstration has unique source values. Reindexing that duplicates every position equally preserves the normalized histogram of the values, including when the multiplicity of every symbol changes. These are signals to try the direct search first, **never** sufficient to accept a solution or a warrant to discard another search. Separately try the two signals, then their disjunction. Use the same whole-task budgets, both the unaided and batched settings, and the same crossed tasks before deciding which to carry to other inputs. Charge the signal as well as any extra unsuccessful work.


### A known product of input spaces

The value experiment can be run with a genuine input contract. Use exactly the same training data, solver and checks. Declare that each input is a nonempty rectangular product of lists. Check this on supplied rows and any oracle rows. Draw one extent per axis, then draw the elements independently with the usual scalar generator. Compare using the previous minimum extent on each axis with allowing all positive extents down to one. Each upper bound remains three above the observed maximum. Charge each new dimension and generated cell. Report added review work because the default sampler has no equivalent generation charge. Do not supply a layout, a distinguished axis, a return shape, a palette or a program to search. Rectangularity is supplied by the problem setting, never inferred from a few examples. Report the unconstrained runs alongside the new prior. In particular, count any rise in false acceptances.

Use both sets of synthetic tasks without labels beyond the demonstrations, and with the batched oracle in separate runs. Keep each experiment at its previous allowance. Check the ARC development split without any oracle. The criterion for an additional optional review setting is improved checked accuracy at equal search budget with any overconfidence reported. An apparent gain just from the new precondition is distinct from a gain in the synthesis algorithm.


### Reusing the reviewed program's predictions

When review finds no rival, it may run the same candidate on the same generated environment for every fitting alternative and once more for definedness. Test reuse within **one review**. Evaluate demand first. Retain the answer in the owning review at the same evaluation fuel. Never move a result between tasks, scopes or rounds. An existing value, including false or a status, costs one retrieval. Count writes and check that unlimited review, including the first point of disagreement and definedness, returns the same verdict. Also compare filtering candidates that are too expensive before invoking the independent evaluator. These rules already determine eligibility. No solution or rival with an eligible price should move.

Compare work on ordinary and positive-rectangle reviews, including the two controlled test suites. First use the 2M search limit without any verification cap and compare all answers and rivals. Then use the same all-in 2M limit for batched oracle refinement. Such a change in price can legitimately affect later choices or allow another refinement. Keep that comparison separate.


### Faults and legal inputs

On positive rectangles, distinguish a rival producing another value on a legal input from one that only fails to return a value there. The second matters if partial functions are allowed. A genuine total-function task may exclude that explanation, while also requiring that the selected program be defined. Positive rectangles alone do not imply totality. Test this assumption separately. Even for total tasks keep any disagreement between **two defined** outputs, irrespective of faults on other rows. A fuel cutoff provides no evidence against either program.

Compare the revised review on the full positive length range (`rect6`), requiring the candidate to return a result on every sampled input (`rect7`), and also ignoring a fault in a variant compared with a defined candidate on that specific probe (`rect8`). These are alternative review semantics. The order, evaluator, fuel and draws stay fixed. Use the same 444 synthetic tasks with and without an oracle. Under the unlimited review the search terms and costs must be identical. Track incorrect results and tasks lost, including with totality alone. Probe the development split if the total-function assumption is informative. Never infer this assumption from the presence of rectangles in the observations.


### What if the reusable structure is a transition rather than a term?

An observational quotient merges two *columns*. A learned unary operator is again a deterministic map on each individual value. The same intermediate value on unrelated inputs determines the same outgoing edges, independently of the target, argument syntax, task name, other examples and enclosing term. Test whether storing some of these edges across tasks pays. In particular distinguish repeats within one search from transitions surviving into a different problem. This is different from the earlier per-graph measurement, which only affected applications made during a split.

Use the earlier one-hour b1901 and b2919 archives, both deployed and dependency-free dictionaries, unit price packed proposals up to size 12, and 1.25M per problem. Warm on the 192 earlier validation problems then measure on the 384 separate shallow problems. No manual list of operators. Restrict the trial to ordinary strict unary operations on flat integer sequences. Keep exact typed operator identity, equal arguments and evaluation fuel. A hash alone never licenses reuse. Store no exhaustion, failure, closure, rejected root or target. A hit replaces only the evaluation of one operator. Every candidate and graph edge is still required. Table lifetime ends at an operator change.

Compare no reuse, retention inside the current task only, freezing after the initial 192, online learning from an empty table on the new problems, and continuing learning from the first table. Use a single 65,537-slot table with overwrite on collision. Charge for allocation and each read, hash, argument comparison and write, including the lengths inspected. Keep an observer that runs the operator afresh on every hit and makes no intervention in billing. Compare the observer's whole search with baseline. Report cold setup, warm-up and test costs separately, including timing. A benefit on the test workload may be too small to recover training. A checked proposal still has to pass acceptance to be called a solution.


### Retain the action on positions instead

The first transition traces showed why the obvious table can lose. Hashing the sequences costs more cells than the repeats save. Try a stronger, proof-based coarsening. Ask whether the **same** discovered program also type-checks when its input sequence has opaque elements. Require the very same operator definitions throughout, with a trusted parametric interpretation of each. Reject equality on opaque values and closures, altered literal types and dependence on unknown operations. Numeric operations may only touch ordinary numbers. For an eligible map on a sequence, run it once on the sequence of indices. An output of the opaque type can only be an input projection. An output with no opaque component is constant at that length. This is a naturality statement about a restricted language, never inferred from agreement on example rows.

Use the same four scopes, budgets, corpora and online, local, frozen and continued treatments as for ordinary transitions. Precompute no answer and use no identities of benchmark functions. Charge for retyping, generating each identity sequence, building the table, consulting it and moving the result. Preserve the original evaluation fuel condition. Only the outer call in the proposal graph may use the reduced price. Keep a control recomputing every hit and compare it to the baseline. Include tests with an element-dependent body and an overload changing the meaning of an operation. Report both avoided work and actual time. If useful, test on held-out structures and under the full acceptance policy.


### Fresh carriers for the same maps

Use the proof for a second purpose independent of reducing the price of an application. If the same typed body can move elements without inspecting them, re-instantiate it over other element types as an ordinary library entry. Test that specializing one of these operations commutes with relabelling its input elements wherever defined. Compare original and new compiled executions on Boolean, tuple and nested sequence elements, including repetition and changes of length. At a tight fuel limit require the same outcome, including the precise transition to exhaustion. Include negative tests for arithmetic, untrusted operators, observed equality of elements, mixed literals, and a changed overload. These are language tests. An equation involving a *possibly partial* relabelling function is not certified this way, since evaluating a map eagerly can reach an element that a selection omits.

For a prospective transfer test, fix a collection of single-axis index transformations and compositions independently of the fitted actions. Include repetition and expansion, long compositions, input-dependent transformations as negative controls, both b1901 and b2919 dictionaries, each deployed or dependency-free. Cross carriers while keeping the same shapes and index recipes. Compare ordinary solving without a library, with integer definitions, with only the well-typed re-instantiations in the proposal grammar and with a size control. Use the same 2M search budget. Keep the original evidence and ambiguity rules. No oracle. Report data-dependent cases and true reindexing separately, including costs of classification and generalization. Check unseen lengths as well as new rows in range. Do not use a recipe to give or deny the solver a particular name.


Use the [generator](carrier-data.py) with twelve structural recipes per composition depth from one through four. Deduplicate by the entire action on lengths 0–17 before picking by a stable hash independent of the kernel. Add twelve data-dependent recipes using equality of neighbouring elements, a global repetition predicate and stable partitioning. Mix equally the three element types above. Each of the 180 problems gets 18 demonstrations and two blocks of 48 checks. Carriers keep their shapes across training and in-range checks. The other checks change the lengths and relabelling. For each dictionary compare cold, active and root integer proposals, and active and root re-instantiations. For the active size control use eight draws from re-instantiated root entries with the same return types and counts. Price classification separately from subsequent execution. The proposer uses the packed graph. No general-library names are in scope.


The first generation stopped before any search, at a composition which discarded every input at all training lengths. Require a nonempty image on at least three of lengths 1–9. The recipe file and rows now hash to `31cb131d53808ab8cf16a336515a2c97ceb32cbc92ea56adcf7c5707b55a552c` and `a8c75a01a1b2a25ada841ef203e870b23a6d554c7512aed7e25c26f4eb3c3e28` respectively. Recipe depth counts generating steps, with no claim of minimality.


### A quotient by the possible continuations

The re-instantiated library obtained 76 checked answers out of 180 in each archive with the broad proposal grammar, against 63 cold. Wrong answers rose from 14 to 23 and 24. In particular, 19 wrong answers in each broad run passed ordinary checks and failed at greater lengths. Use the same problems to diagnose two questions. Can a **proved** property of the learned library support a different state representation? Can we retrieve the equally short fits the proposal machinery discarded?

Use only unary entries whose retyping proves they move input elements. A program in this subgrammar is a word over these learned operations. For each input length, intersect over matching examples the set of possible source positions for each required output element. Two examples of the same length must request the same output length. A prefix changes positions by a known map, obtained by running the learned operator on a sequence of indices. Pull the allowed sets back along that map. If lengths become equal, every continuation uses the same positions in those rows, so intersect again. Reject empty sets. Prefixes with the same remaining relation admit **exactly the same words as completions** at the same size bound. This equivalence can hold even when the actual values left by the prefixes differ.

Check the reduction on the 180 known tasks, both orders, both scopes. Compare full columns of values, exact position maps, maps with unreachable requirements cut, and the residual relations alone. Use unit word cost, original size limit 12 including the input, a 500k proposal allowance (a quarter of the search budget), no teacher. Charge for all transitions, identity columns, lookups and relation operations. Keep equal minimum incoming edges. Record price to first fit, whether that level completed, number of shortest fits and whether a rival at that level behaves differently at a tested length. Incomplete examination is never evidence of uniqueness. Check the actual VM terms on every given example and score separately on the same held-out checks. These are proposals. No proof of correctness follows merely from being first, from having no tied alternative or from exhausting this sublanguage.

Compare to explicit unmerged words on small graphs, including content-dependent observations, repeated symbols, incompatible lengths, empty sequences and signatures that coalesce only after a first action. A fresh structural distribution is required before interpreting any changes on the development panel as transfer. None of the variants get task identifiers, generator details, or test rows.


Store the relation transposed. A bitset per currently available position marks which final slots it can supply. Selection reindexes those bitsets and merger intersects them pointwise. The union must still cover all final slots. Use lengths 1 through twice the largest given length plus three for the separate ambiguity diagnostic, in increasing order. Two different output index maps on any such length have a distinguishing input over each of these carriers. Materialize the input and verify it before counting the disagreement. Cap this review separately at 500k and label any outstanding cases. For an additional cost control run the value-column experiment once with direct calls and once using exactly the same cached position maps as the other methods.


### Integrated transport

The development experiment on 180 problems finds 41/20 and 42/20 checked/wrong for breadth-first search on residuals in the two large dictionaries. Looking for equally short rivals on fresh lengths exposes 10 and 7 errors and would lose 0 and 1 checked answers. A unique shortest program fails five times in each run. Keep this sublanguage diagnostic separate. The two mechanisms which can be reused without introducing this ranking into the solver are retyping a library definition, and calculating its action on indices once for each length.

Integrate those mechanisms in `uniform1`. The real checker now verifies the original compiled body, also after a fork. Require the current exact overload and its dependencies. Verify the packed search of all 576 tasks against the previous `base` and `continued` trials, comparing every answer, status and number of candidates. Separately try the normal solving policy on the 384, using 2M, 500k maximum witness share, with each of the same four dictionaries available only to the packed proposer, active scope guard and vocabulary off. Use the usual approval process and record both search and review charges. The table starts empty for that test. Repeat on the 180 development problems with the retyped definitions. These measurements revisit known tasks and can identify costs of integration. Use fresh problems to test generalization.


### Which improvement did the new names supply?

After the original recurrence runs, all four states in order 2633 improved substantially beyond the common first pass. None had deployed any entry born in the second pass. The differences between worlds therefore cannot by themselves be credited to transferring a named pair. In order 4567 the direct A state deployed five new entries. The offline check identifies four as instances of the relevant pairs. Remove that entire group, remove all five, and separately remove the first in dictionary order to test the intervention against the recorded single omission. Also test the other cases with any new stream definitions (one in each B state in order 4567). Use complete transitive removal and preserve the original two views and policy. Run the original scorer on temporary evaluation-only copies with distinct identities. None of these states has a vocabulary. Keep first-pass names deployed only later distinct from second-pass definitions. Report effects on all 480 inputs and on the corresponding families separately, including substitutions and wrong acceptances. These interventions diagnose the same data which prompted them.


### When the shortest definition is less general

The X6 experiment proposed more than one abstraction explaining the same uses. The accepted unary map was an integer scan with a constant seed. The step never reads the seed, yet that literal fixes the result type. A second, slightly longer abstraction based on tabulation may admit a broader typing. Test this general issue **without** replacing the seed or teaching a map implementation. Keep every primitive, literal, lambda binding and application intact. Infer a type scheme for each abstraction by unifying fresh copies of the operators' signatures. Keep numeric overloading monomorphic at its realized type. Recheck the ground instance, the exact overloads and the bindings before use. A well-typed instance is a proposal, with no inherited empirical evidence, scope guard, or normalization license.

Compare two choices. First follow the usual ranking by saving on the training applications, refusing a second abstraction covering the same site. Second, when there are alternatives covering exactly those applications, retain a less compressive variant whose inferred type admits the first one's type and also admits other types. Use positive standalone saving for each. A specialization at a new signature only needs the highest ranked compatible spelling. Compare with every positive-saving alternative as an expansion control. Distinguish the cost of storing a dictionary of alternatives from the savings of using one. No matching on the learned operator names, IDs, or bodies of particular examples.

First test the inference itself against all accepted integer examples and against the kernel's ordinary concrete derivations. For transfer, use a new distribution with one or two inputs, including sequences of rows, variable lengths and changes of result type. Include tasks with structural and value dependence. Include a comparison with ordinary ground modules alone and jointly with retyped abstractions. Use the usual acceptance policy, keep a distinct set of examples to price questions in a separate oracle experiment, and check all returned programs on other rows. Pin the actual new task recipe and costs before measuring. A development set may be used for diagnosing unsupported type cases and verifying the reporting scripts.


### Changing result type

The [recipe](scheme-data.py) specifies 137 different reference functions. It includes 40 pointwise transformations, 11 filters, 15 adjacent and 25 aligned transformations (10 with different element types), 30 compositions with outer reversal, and 16 controls needing other context. Domains include integers, Booleans, pairs, and ragged rows of integers or Booleans. A three-problem hand fixture and one input per signature on seed 919 were for development. The measured instances use seed 20261213071. This is a designed challenge of known structures, with fresh data. It cannot estimate performance on a random draw of unrelated tasks. Some scalar predicates and transformations and some short input values are familiar. Inputs repeat across tasks of the same argument types. The solver gets no task labels and does no learning between tasks.

Each problem has 16 given rows, including the empty input, 32 rows for questions, 48 further rows from lengths 0–9 and 48 from 10–20 with an increased range of inner lengths and integers. Keep rows distinct within each problem. Use the `uniform1` freeze and [driver](scheme-run.lisp). The ordinary comparison uses 2M search cells with standard acceptance, separate charges for checking and no questions. Enable the per-task problem memo. Report total ledger work plus specialization once per distinct signature. The higher-order alternatives are cold, the five selected X6 programs, those plus the single type extension, and all 16 with positive independent saving. Keep only the best compatible spelling per site set in the first two learned arms. In the expansion control use every compatible spelling. Cross these choices with absence of ground modules, and with each of the two independent first-hour ground libraries (1901 and 2919). Include every unary ground root that `retype-entry` can specialize to a sequence element type appearing anywhere in the signature. The whole grammar is available to normal synthesis. No separate witness stage. Require success on both test sets, show wrong acceptances and common success costs, keep all configurations. Report acquisition separately, including an estimate of break-even where applicable.

Also compare the cold, selected and wider higher-order grammars without the ground library using the four finite-oracle interfaces `single`, `sequential`, `counterexample`, `batch`. Use the same 2M limit here on the entire account including review, questions and repeats. For this comparison only accept if consistent with the finite sample as well as passing ordinary review. Do not conflate these figures with the no-question comparison.


### Counting a path through a function

The first 24 transfer arms use `uniform1`. A small reproduction in `path-count.lisp` found two ways to undercount the trials leading through an abstract call. Preserve the caller's explicit search multiplicity and count type-compatible data assignments before trying the observed constraints, including reserved definitions. Recompute all 24 arms on `place1`. Do not adjust any threshold.

The combined ground and higher-order grammar performed worse than the higher-order grammar alone. Test the effect of placing the ground names where the choice is made. Use the broader higher-order dictionary in general search. Use the two ground dictionaries only in a packed subgrammar at the root, on projected problems with variable leaves and determined targets, or both. Compare the full size bound with bounds 2 and 3. Both broad data types and simple repeated cells can arise in the projected space. Retain ordinary verification and competition with the general search. Use the same given inputs, no query rows, 2M work and judge as before. This is a follow-up on a known distribution. Test on a new distribution before recommending a default.


### A ground operation as an input to a learned operation

The broader signature recovered 33 of the 40 pointwise functions and zero of the 30 with an outer reversal. The present higher-order search supplies its data arguments by type-compatible injections from the task variables. It cannot supply an expression. Extend this to replacing **one** such argument with the result of a learned unary endomorphism. No operator name, recognized body or preferred order enters this rule. The initial control uses both sites and a size-two bound on the separate packed grammar. Use both independently acquired ground dictionaries and the wider X6 dictionary, the usual 2M search, no question oracle. Retain ordinary replay and the revised charge for placements. Each eligible input expression is charged even if a later observation rules it out.

Compare offering all extra expressions directly, factoring the evaluation of a common input across higher-order definitions, and delaying the extra alternatives until the direct ones leave no viable function goal. These are trials on the known 137 cases. The second and third choices retain the actual expression in the assembled result and use a local variable only during the calculation of preimages. A refutation on this space has no force outside it. Track any loss on the previously easier classes. Require fresh problems involving other combinations for any claim beyond this designed distribution.


### Composition at other positions

All the additional solves on the familiar 137 tasks involved reversing the sequence before a pointwise operation. The `defer` arm there means that a surviving direct goal for one higher-order entry suppresses transformed arguments **for that entry**, even if no program for the direct goal is ultimately found. It is a policy that can lose answers.

[Generate](composition-data.py) 332 new problems with seed 20261213072. The panel crosses 14 unary functions with 12 orders on the outer sequence and six binary functions with 22 choices of order and side. Truncation to two followed by a zip gives the same pairs regardless of side, so supply it only once. A duplicate-output check caught this while generating the inputs. A further 32 require other context. New carriers include sequences of pairs, pairs of mixed types and sequences of rows. The three comparisons of interest are direct supply against the two small banks, shared columns against direct supply, and suppressing alternatives against shared columns. Keep the unassisted and higher-only controls. Use `inputs1`, both ground libraries, the same discovery data, limits and two separate checks as before. The usual first row is empty, the other short inputs extend to length ten and the long inputs have lengths 11–18. There is no oracle. Include charged work on the common checked solves and changes in errors, separately from total work. Identify transformations and sides of binary calls responsible for gains and losses. These are new combinations within a chosen family of tasks.


### Reopening delayed arguments

A direct assignment without a structural conflict can pose a perfectly consistent but difficult or impossible function problem. Reopen delayed expressions after the queue of surviving goals is exhausted (`reserve`), or always serve all direct assignments in the first round and all remaining expressions in a second round (`late`). The second round still competes with all regular routes. A large budget spent on direct search may still leave nothing. Preserve the pre-filter charge in both cases. Test on the two existing panels using `inputs2` and the `inputs1` controls. These are scheduling trials. They offer no completeness claim under time or work limits.


### From a checkpoint alone

The combined libraries so far use a second run of the X6 recovery procedure. Assess this dependency on the actual X5 histories. First inspect the state and enumerate possible sources of typed operations. Load the solutions at hours one and ten for all four primary runs, with their own primitive and dependency environments. Do not load a test row or pinned definition. For the catalog and the full set of recorded cases check each available solution against the fitting, question and judgment rows again. Count closed definitions in the deployed dictionary and the complete discovery archive. Try extraction from a bounded set of the earliest solved training cases in case order, without alternative searches, at each checkpoint. Report the number and support of reusable operations with no training-set activation inferred from a transfer outcome. This is a read-only test of what was acquired. A proposed deployment from such a snapshot remains a separate decision from the learned policy.


### Checkpoint-only transfer

Use the known 332-case composition panel to separate using a learned policy, changing the types, exposing more names, and learning from the existing solutions again. Measure the four primary X5 histories at hours one and ten. The untimed learner does no new program search. Keep the same 2M cap, two independent judges and no questions. Include all restoration, rechecking and specialization charges the ledger records, with CPU time reported separately. Keep the total training bill separate as before.

* `native` uses the stored workshop model in its original roles with the current solver. Keep transport on for T and off for B. No type extensions.
* `active` takes only independently typable, closed definitions in the deployed library, preserving their order. The next four alternatives use the same specialization and scheduling policy as this one. Include the two-node auxiliary grammar at root and quotient, and all composed arguments with shared columns. No cross-task memo, learned ordering, vocabulary or transferred guard in these comparisons. No candidate receives credit from the source.
* `archive` uses those kinds of definitions among **all** recorded names instead. It pays for a more extensive grammar.
* `catalog` re-derives positive-saving alternatives using accepted catalog solutions only. Recheck them on their fitting, question and judgment rows. Apply the broader-type choice rule. Ground names come from the full discovery archive.
* `prefix` does the same on the first 80 available solutions in case order, including the catalog. Compare what happens when more observations move the selection.
* `thin` uses the catalog alternatives with only deployed ground names. Contrast with `catalog` to isolate their importance, and with `active` to isolate the set of abstractions.

Compare with the two earlier B dictionaries coupled to a second recovery from examples. These are post-training interventions. Neither the learning agenda nor a data-dependent policy chose to switch to one of these modes. Report all checkpoints, changes in mistakes, and workload on common successes.


### Checkpoint formats

The first native run stopped at the dictionary assertion on three checkpoints. The original X5 format stored only two types of word labels. The current identity includes every represented type and the learned declarations read. Preserve the failing assertion. Reconstruct each of the eight original vocabularies under the pinned original X5 build. Only after its own identity check succeeds, export a scoring copy with the expanded vocabulary identity, leaving all saved guard annotations untouched. A guard with an obsolete identity must fail open. Recheck the expanded dictionary through normal restoration under the new build. Neither a conversion nor a failed restoration is training. Keep the original archives. Repeat the native control on all eight under the original kernel for a genuinely version-matched comparison. Use the other five current arms with the original solutions and without restoring the deployed vocabulary as planned.


### Crossing a name-width boundary

One hour of B2919 gave **no** positive typed candidates from its catalog, although it had 21 proposals and the first hour of B1901 gave six choices from 21. A likely cause is the change in the number of bits per operator name. Report original scope sizes and the cost of changing only the width. Examine the price of each checked site and the price of adding all the chosen definitions together. Evaluate all eight catalog and prefix sets and the X6 recovery. No changes to the actual codec or acceptance threshold. Confirm costs independently by writing, reading and executing the codes.


Treat each proposed definition with its checked application sites as a unit, as in X6. Consider every disjoint subset of these units, excluding nonpositive applications at the final width and never taking credit for the same observation twice. Restrict the question to the concrete recipients already checked by extraction. At a given final width reprice the original corpus once, compute the savings for each use at that width and the cost of each definition as its prefix vocabulary grows. Definitions mention only the old library. Ones with more operator references can go first. Verify the chosen subset by actually encoding and decoding the resulting programs under the new names. Require a genuine total saving, including the boundary cost. Keep strictly broader typed alternatives only as additional proposals, with separate storage cost, and show the narrower dictionary as a control. Compare to the greedy choices and the 32-name case in particular. Use no named target functions or ability to observe outcomes on transfer in this selection.


### Do these policies transfer back?

The 332 typed problems are unusually favorable to changing element type. Return to the primary X5 distribution. Take both first-hour seeds under B and T. Use the same frozen `history2` kernel, 32 examples, 200 checks and a search cap of 5M as for the original X5 controls. Use the 192 validation tasks before applying any learned selector, then the ordered 240+240 transfer and shift tasks. Reuse only signature preparations between tasks. Judge the outcomes separately. As before these populations have already been measured, so treat results as diagnostics.

* Measure cold and the four native restorations. Only T native turns on the two relational proposals as in training. For the other conditions start from a fresh kernel containing the stored definitions but no learned routes, ordering, solver, guard or vocabulary. Use the same two-node local witness limit, packed grammar, composition of arguments and both placements as in the 332-task comparisons.
* Compare `archive` and `prefix` exactly as on typed data, using the corrected dictionary selection. One might expect the archive to be a poor approximation to the X5 policy even given its success on typed tasks. Retyping restricts which first-order operations qualify.
* Use as a further control the same closed higher-order templates as archive with the original **closed ground operations** available in the witness grammar. Keep all of those, including the nonuniform ones, without requiring a new typing proof. They can only be used at their original declared types. Do not transfer guard actions.
* Compare with all closed ground operations alone in that grammar. This separates the effect of the typed higher-order templates. Recording the best decision in retrospect is only a reference. It takes extra work to estimate it. Track every counterfactual, wins, losses, errors and paired costs. Any use of feedback for choosing the policy must be separate from judging it.


### Can a switch itself pay?

Use two disclosed sources of feedback. X5 gives 192 validation tasks of integers or sequences of integers. Add the 137 typed tasks used for the first higher-order development exercise. Use only their 32 `:query` examples as feedback. Refitting programs on those additional observations is not allowed. Test on the 480 known X5 transfer and shift problems, and evaluate the 332 different typed problems on both independent samples. The switch sees no sample counts, distribution identifiers, case numbers, costs of attempting the current case, reference code, hidden rows or previous outcomes on the same case. These are two diagnostics on known workloads. Reserve a third distribution for a new test.

Price six choices. Include the native model, primitives, archive, prefix, bank and bare as defined above. For each first-hour checkpoint take the same choices on both distributions. A task gets its original budget, 5M or 2M. Keep the price of reading features outside this search limit, adding it to total cost. Include all price trials and any additional checks used for decisions. The initial X5 training cost stays separate. Compare first the full choices and simple selectors at a few prices. Compare acquisition-inclusive returns against using one view, kept throughout. Make any supervision for the decision explicit. No grid training data enters this comparison.


### A paired learning rule

First compare the largest stored alternative (`archive`) with the deployed model (`native`). This pair is fixed before inspecting the new scores. Include the other four choices as fixed-policy references. Use the two views on each calibration problem. Train on 4, 12, 32 and 96 problems from **each** source and on the entire validation pool. Shuffle each with the same fixed order across checkpoints. Use seed 202612138. Pair observations but never use future test tasks as the training sequence.

Use the existing utility convention. A checked answer beats a miss, which beats a wrong answer. A step of rank is worth the task's budget. Score cost differences on joint successes only. Normalize by the cap to pool the two sources. A positive summed difference favors the archive. Keep a table keyed by the full ordered type signature, and a global choice, for comparison. For the main adaptive methods ask `solve-task` to express the sign after grouping by the observed Boolean profile. Use a constant for a single label. If induction fails, fall back to the global comparison. Measure lookup on the same profiles with global fallback as a control.

Use nested sets of observations. Start with the existing return and input flags of `problem-signature`. Add the applicability of existing and proposed definitions. In the native scope ask whether any closed ground name has a directly well-typed placement producing this return type, and whether such a placement uses all inputs. In the archive scope ask whether any learned function template has a placement. Compare further with whether pulling back the archive templates through the observed target yields any consistent open subgoal. Price this probe separately, cap it at 100k cells, and mark a cutoff as unknown. The final extension adds word observations from one book built from the deployed scope. Also test adding just those words to the ordinary signature. Features are for choosing search, never grounds for approving a solution or for proving an impossible completion. No labels, prior judgments or counts of rows enter the decision.

Read features only for the calibration subset and at application. Report switch work including the cost of the two paid trials, feedback, preparing both candidate views, learning, feature extraction and selection. Distinguish previous investment in X5, fixed setup, and repeated deployment. Each solver gets its nominal cap, with the cost of choosing it additional. Replay the most promising simple method in the actual solver before drawing an engineering conclusion. Test on new cases independently of whether this exercise succeeds.


### Reusing original and generalized definitions together

The first completed B1901 comparisons give a reason to try a simpler correction. In the archive comparison on X5, the preservation proof that enables a change of type excluded definitions which were **already** well typed on the incoming tasks. The bank comparison removes that restriction and gains answers on X5 but loses on the typed panel. Keep both options. Provide the closed first-order archive in original order, plus each type-correct reinstantiation on a **different** argument type. Keep original definitions at their original types. Try the union with the same closed, retyped higher-order candidates and sizes as before. This can add irrelevant operators to local subproblems. Compare coverage, displacements and false fits with the prior controls, and price all specializations. Separately compare the main binary learning schedule with the pair bank versus archive. This latter pairing was suggested by the first results.

Also ask whether it is necessary to enumerate a whole bank to learn that an operator cannot contribute. At the point of building a finite witness bank its leaves and result types are known. An application has to be reachable from the leaf types and contribute to the result at the stated maximum tree size. This condition is for that bank only. In particular a name might still supply an argument for another route on the same task. Test both accepted and rejected programs and retain the original evidence charge. 


### A new application after choosing a switch

On the known mix, the simplest strong induced selector came from the pair `native` versus `archive` after 12 cases per source using `flags`. In all four states the search returned `ret_seq`. This is a conspicuous possible proxy for the composition workload, which always asks for sequences. Freeze **that acquisition rule**, including its price, before generating new tasks. Keep the guard the learner actually returned for each run. Replay the old choices by computing that guard on the actual fitter inputs and running the selected program search. Require agreement on action, answer, status, verification and checking. No oracle at use time. The feature files in this test exist to check accounting, never as advice for the live action.

Make 192 more depth two through four integer compositions in equal proportions, excluding X4, X5, replica and graded recipes under the same exchange test. Use the existing X5 generator with a different seed and index. Make 192 typed tasks crossing eight new projections, six orders or selections, and four result kinds. Include a scalar total, an elementwise transform, a cumulative transform and an order-sensitive transform. Use the same generator for examples as in the previous composition experiment. Provide both scalar and sequence problems in both sources. Use seed 202612139. Set one work cap of 3M for **every** problem, 16 given rows, no oracle, 48 further short rows and 48 longer ones. Use a private name chosen by position only in the harness. The solver receives one identical placeholder. Compare cold, deployed, retyped archive, retained originals plus retyping, and the learned switch. Use all four first-hour states. The decision price and the 24-case acquisition cost stay additional. Restore the initial model from the same scoring copy as before. Judge again after fitting in the chosen environment. Also measure the direct choice of retaining originals only when the original library admits a direct placement with this signature (any match, as defined for the second set of observations). This is a proposed heuristic, not an inference that nothing else can help.

For the known-panel replay and the new study, learn from the already recorded calibration comparisons. Insist that the learner has access only to the aggregate utility labels of these calibration problems and their six Boolean flags. No held checks, task identifiers, family or reference expressions reach the learner. Keep each X5 state separate. Do not adjust the acquired formula or choose a different cohort if it fails. Treat any later work guided by these outcomes as development.


### Useful types at a bounded size

In the streamed packed bank, a variable has size one. A size-two tree other than a variable can only be a unary operation on a leaf, since costs are positive integers and nullary operations are outside this interface. The existing last-level type test already excludes every irrelevant result at that bound. A proposal that only adds this test should save no evaluations on the preceding two-node experiments. Test also at larger sizes.

Use two computations over the existing typed operators. First propagate minimum construction cost from the leaf types. Next propagate maximum remaining space from the target to each argument, deducting the operator and minimum construction cost of *all other* arguments at every step. A minimum exceeding that allowance, an absent source, or a negative remaining size prevents contribution. Ignore all value restrictions. Apply the test only to this finite grammar, with its exact prices and target. Keep the normal order among the remaining expressions. Charge inspection and propagation. Compare work with a fresh per-bank computation and with sharing across identical typed operators, prices, leaves, bound and result type. Keep the original price for operations which are still tried.

Use the four original first-hour X5 dictionaries in their deployed ground scope on the 192 validation tasks at sizes two and five, 1M cells, against streaming with its existing last-level check. Include the full ground proposal scope. Check every returned program and measure how often sufficient budgets give the same verdict and spelling. Independently check completeness of the filter on small typed grammars with nonuniform costs and cyclic dependencies. Keep the change experimental if it requires assuming frequent re-use or costs more than it saves.


### CPU time after transfer

Paired cell costs disagree with CPU consumption. In particular, on the mix the retained grammar got more answers and used fewer cells than the deployed one, yet consumed over twice the CPU time. Profile fixed input windows from validation in the actual solver. Check for avoidable work in the implementation before drawing conclusions about learning. For a change claiming the same semantics require paired program text, status, winners and measured charges, including verification and checking, on every trial. Keep the earlier prices even if the equivalent implementation is faster. Measure any additional persistent allocation and include repeated negative lookups. Profile setup separately from solving where possible. No returned task, identifier or reference solution may enter a cache.


### Intersecting the consequences of a conflict

A pair of rows with distinct targets licenses a type-independent necessary condition on any deterministic explanation. At least one of the proposed readings must separate the two rows. So far each candidate pair is tested separately against the list of such conflicts. Test keeping instead one bit set of positions in the **current list of columns** that fail to separate these rows. When one column is fixed, each conflict it misses can remove a whole set of second choices. Never intersect across different row spaces, observed projections or goals.

First run the exact finite diagnostic on the same 200 development grids under the same 20M-cell limit, with the old scan, the direct computation and the new rule. Charge the construction of each mask and every application, including negative lookups. Include all original checks, count newly excluded tuples and preserve enumeration order. Also check survivors and refutations against full enumeration on generated finite columns with repeated examples, aliases, target collisions and more than one machine word. Include an extension by newly arrived columns. Use these comparisons to decide how to integrate into the position and value search. Test a larger index language only as a separate change. Keep the remaining 200 training grids sealed until the final decisions have been frozen.


### Carrying the implication to the program search

The finite diagnostic reduced the work at exactly the same supports. Apply wordwise elimination to the full problem of finding a value program. Preserve early direct reindexing decisions of `factor13`, charge for histogram increments even if a later value is absent, and use the exact additional checks from the existing solver. Masked elimination also has a separate switch for ordinary charts in other domains. All of this is within a single goal.

Repeat 228 position tasks and 216 value tasks at 2M with and without batched counterexamples, in the same build on ordinary inputs. Compare the previous pullback, one argument only, direct tuple construction, a list of conflicts, and masks. Additionally repeat pullback and masks on explicitly declared positive rectangular inputs, with singleton axes always available in review. Treat these as alternative contracts and keep the original rule for reviewing partial rivals. Repeat the two contracts for cold, pullback and the mask treatment on ARC development inputs at 20M. Add list and direct ablations on the ordinary ARC contract. No oracle on ARC. Keep the old training split fixed and continue to withhold the other 200. Evaluate change in accuracy, work and the actual programs chosen. A single recipe count in an ablation can be misleading if the limits rarely bind.


### Does intersecting pay on ordinary search?

Use the original list and masks on ordinary charts with the same depth, support, extension and fallback rules. Keep the same supplied library and compare on the 339 X4 held tasks at 50M and X7 lifted at 15M. Use both early comparison and wake. Inspect changed verdicts and individual prices as well as counts of mask and cut operations. Also price trying a size-five position grammar on the same ARC training demonstrations. Test value support before running any new ARC synthesis and keep the two questions separate.


A full size-five position product produced recurring tuples on 12 problems against five at size three, but exhausted all 20M cells seven times. Keep the size-three stages in their original order with the old quarter share. When the first two products do not yield a usable expression, grow each position bank to five. Try fixing unchanged axes before trying the full product. No extra search or review allowance. Keep the old evidence price. Repeat both development grid contracts and both synthetic data and feedback panels at the previous limits. Test the effect of including all the axes at once against expanding positions one axis at a time if the larger product runs into the budget.


### Confirmation of transfer from an embedded operation

In the first forced recurrence study, allowing paid experiments on a cut with local code savings put four indirect pairs into use. Omitting three of them cost solves. This is more promising than the previous threshold, but could be specific to the cycle and to how the cohort happened to change.

Test on a fresh cycle with new contexts. Exclude the previous experiments at the same 64-row fingerprint in both argument orders. Keep the matched direct and indirect worlds, 96 training cases after the common catalog, 192 validation tasks and 240 plus 240 transfer tasks per world. Use new curriculum orders 10193 and 12409. Compare no additional proposals, positive net bits, and positive site savings. All caps, validation roles and admission rules stay the same. Use the current kernel and require a real call with reconstruction and execution at a charged training site before counting its support. No challenge rows for this. Keep the proposal price separate from validation and deployment. Count activated, used and necessary pairs in the indirect worlds, an own versus other comparison, and a paired comparison to the no-proposal control. Include wrong answers, losses and work on all questions. No inference of composition benefits from activation alone. Report any truncation or failures to generate the prescribed cycle.


### Can a conserved coordinate pay for a larger search?

Widening all readings at once (wide1) left all the old off-grid programs and verdicts unchanged. On the development grids widening earned three additional checked answers under the explicit domain and cost one when an ambiguous solution won. All three gains came with a small price and an axis of unchanged size. The whole reading route took over twenty times as much work in total.

Use that to test a scheduling hypothesis. Allow the same five-node support on *one* axis while keeping other axes of unchanged length fixed and using the small bank for lengths that changed. Compare stopping there, continuing with fixed then full widening, and a simpler control of widening only changed axes. All begin with the existing three-node and direct searches. Never discard an ordinary solver route. Measure both the preceding arms again. Use the same 200 development examples at 20M with and without an explicit rectangular domain. All judgments still use standard evidence and review.

Add a harder synthetic panel at ranks one through three. Act on one axis at a time or all simultaneously, without a change of rank. Use reversal, periodic predecessor and decimation onto odd positions. Include unary and binary point functions, two data alphabets, both counterexamples and blind review at 2M, and interactive trials with more work if binding. Record the four basic methods plus the combined ordering. Test the same input examples, feedback and independent test data in every arm. Keep the parameters and input contracts fixed before observing these outcomes.


The small fixed-axis extension, `factor-fixed`, requires at least one unchanged and one changed length column. It gets no extra stage when all or none are fixed. `factor-axis` tries each individual axis with larger expressions, holding every other unchanged length fixed. `factor-layered` adds fixed and full widening afterwards. For the 192 harder cases use all eight distinct supports (one axis at a time plus the full set at ranks two and three), increment, absolute value, subtraction and maximum, and alphabet widths three and five. Use the ordinary sequence contract, which allows changing even input lengths to odd ones. The odd-index output is empty on a selected singleton. An input with a unit axis is always legal.


### A pullback through lossy learned operations

In the new mixed workload, even combining both sets of ground operations and transferred templates solved only nine of 192 scalar reductions of projections. Existing inverse pullbacks need a definite value at each point. A different necessary condition can survive when none of the points is uniquely specified.

Consider a candidate formed entirely from checked-in-scope definitions. Supply an unknown function with integer output to a learned higher-order operator. Pass a data input directly, or through another compatible learned operator as in the previous placement experiment. Optionally pass the result to one more stored operation. Allow an intermediate sequence of integers when the parent wants an integer, including an actual specialization of a stored operator to the intermediate signature. No supplied sum, map or list of names selected on transfer. Derive each call's arguments from the syntax. A use of the same function with the same typed arguments must receive the same value. For computations affine in these unknown values the target gives equations on those classes, potentially coupling many positions and examples. An inconsistent equation can refute a family before any body is tried. A single remaining unknown can give an exact subgoal. Otherwise a projection of a candidate's column onto the equations may suffice to rule it out. No equivalence learned in this way applies in an arbitrary nonlinear continuation.

Check the equations against concrete evaluations on generated symbolic contexts, including duplication, deletion, collisions, changes of control on ordinary data, contractions, partial programs, overloads and lapsed definitions. Decline unsupported effects and control depending on an unknown. A speculative route may require defined bodies even where another computation could handle a fault. Every proposal must pass the real parent VM and ordinary acceptance. Inspect the effects of this restriction and count site alternatives. Compare to solving the same finite grammar by executing candidate programs, separating the cost of building the equations. Use training data only for induction. Revisit the previous mixed workload with each of the four archived first-hour dictionaries as a diagnostic. Include the cost of the extra scope. Validate any promising results on a fresh distribution before drawing conclusions.


On the 192 tasks at 2M the one-axis schedule found 49 checked answers with counterexamples and the full size-five product found 26. Both failed all 96 rank-three examples. Every one of those already reached the quarter share with the preceding small product. Test two subfamilies **before** that product, retaining the original early fixed-axis pass and the direct reindexer. For the first, vary one address on its own matching axis while using the output position on every other axis, subject to exact bounds. For the second, use a disjoint union of matched axis spaces to search for the same integer rule over all of them. A row of this space supplies the index and both extents. Instantiate its program at each site, with different variable bindings, to produce a tuple of addresses. This is a restriction on a proposal. It does not assume the examples determine the rule. Compare those two alone and together, keeping every usual check. Record costs at both 2M and 20M and the effect on existing ARC development tasks. Use the old value panels to check the effect of scheduling on prior solutions. Assess new examples outside this design before recommending an order.


Initially test the family by itself with one free input, no supplied post-processor, an optional endomorphism and a body bank through five nodes over the grammar with Boolean constants. Count site choices and complete integer columns. Compare executing every parent, applying the equation consistency screen then executing each surviving parent, and testing bodies by their linear images before concrete replay. Only the first tries unsupported outer programs. All three use the same symbolic inner columns to construct the bank and share its work across the outer operations of each input. Give each the previous three million cells. Run the ordinary evidence and blind review rules. This diagnostic omits the confirmation search for other solutions. Use the full solver separately before recommending deployment.


The first observation of the body search is a strict grammar boundary. Four projection functions are expressible within five nodes. The sum of a field and an inner length and the three conditional functions are outside that boundary. All four reach zero solves on the totals. All integer stream cases together show a trade of more solutions for more errors, including losses of solutions involving unsupported operations.

Test a two-way composition of any pair of complete five-node integer columns. Use addition, subtraction and a branch on each complete nonconstant Boolean column in the same bank. Require at least one surviving equation. Under a concrete guard, one branch contributes a masked vector and the other contributes its complement. The sum of their images under the linear observation must meet the target. Compare enumerating pairs, indexing on the image of each masked column, and simply running the old body search. All include formation of the relational problem and of the same body bank. Price the extra alternatives whether or not they were tried. Test whether joining up front is wasteful when the new operation can be postponed until ordinary alternatives fail. Keep the three million limit. Evaluate on the same diagnostic without interpreting it as fresh confirmation.


A full complement table was dearer on the projection tasks than early rejection of pairs. Test one equation as the table key and check the remaining conditions in their previous order, retaining all ties. In the guarded case a row entirely on one branch constrains that branch alone. For full rank the entire problem can be written in this form. Compare separating these unary equations from the coupled part. Finally try the direct leaves for a whole higher-order operation over every applicable input and output before joining. Each retained item must still be a live computation on the original observations. Compare programs whenever both enumerations complete.


### Do the dependencies of the extent expressions identify useful coordinates?

Freeze a new panel without consulting solutions. Use ranks two and three. Include each single axis, a simultaneous operation on all axes, cyclic permutation of the axes together with motion, mixed motion on two axes and at rank three motion on a proper pair. The new motions are cyclic next, keeping even positions (floor half of the extent) and duplicating each site. Draw both a small and a larger alphabet. For each position use negation or square, or combine its value with the corresponding untransformed position by addition or minimum. The latter position wraps at the original extent and follows the same axis permutation. These are fresh combinations of related operations. They shift both the rules and inputs without constituting a new application domain.

Compare the original mask search, full late widening of nonfixed axes when some extents stay unchanged, early single and shared rules in both orders, and one new schedule chosen from the syntax of inferred extents. When each output extent depends on exactly one input extent and these form a bijection, use it to align coordinates before sharing. Otherwise retain the original pairing. This is a proposal only and its failure cannot prune the general product. No motion, layout or alphabet label enters the VM. Use both contracts at two million with and without examples from the independent referee. Check batch again at twenty million on the ordinary contract. Keep the same sizes, price and route share. Report all 288 outcomes in each comparison and costs of improvements and regressions. The ARC reserve stays sealed.


For full integration of the equation method in a frozen kernel use the prior joined view with its retained ground definitions and original result signature. Vary two factors independently. Offer the linear pullback as a root route with a quarter of the remaining allowance. Separately specialize additional higher-order operations to the input type of a current unary consumer of the requested output. Use only the frozen model for these proposals. Count both setup and solving. Compare the larger of term-description and search alternatives as evidence to the alternative-count estimate alone. Keep ordinary confirmation, replay, review and miss costs. Use the same mixed panel of 384 tasks and four states. Mark programs tied to solver declarations as proposals. Do not supply any of the fixture definitions used to test the interpreter.


### Relaxing the shared operation

At the large allowance extent pairing solved 32 cyclic permutations while prior single-axis-first found none. Both missed every mixed motion on the ordinary contract. The small [index columns](results/shifted/index-programs.txt) suggest a tractable intermediate search. Of 29 valid five-node integer actions when the sizes agree, only six are permutations. When doubling there are six balanced actions. When halving there are 25. Balanced means preimage counts differ by at most one on every observed extent pair. No bound or exclusion is claimed outside that subfamily.

After the single-axis and shared rule stages and before the general small product, try independent rules up to size five on matched axes. Compare unfiltered, restricted to balanced actions in the quotient frame of each coordinate, and trying a succession of products grouped by local description length. Retain every old fallback and match against the previous dependency-based control. Require agreement of that control on the previous full records. Check both synthetic ranks and reduced budgets, including a case where the balance assumption really fails if useful. Keep the body synthesis and evidence policy unchanged.


### A surviving fit after a counterexample

On the small shifted panel the ranked balanced search had 21 additional ambiguous blind fits. Some acquired a case against a rival and used their remaining allowance without finding that original program again. With ten times as much work the method reaches 200 checked answers. Test whether a surviving hypothesis can spare the second induction. Use the existing chosen program only after the finite oracle agrees with it and specifically refutes a rival. Permit this hypothesis to compete once on the larger root with its complete description price. Check all rows, the current scope and the previous fitting alternatives again and retain independent confirmation and blind review. Do not transfer to other problems or save this root to problem memoization. Do not let this use any additional work or questions. Run the dependency and ranked schedules at 2M and 20M, the previous value and movement cases, then a non-grid control. Save program changes, work, additional examples and false acceptances. This is separate from any change to the treatment of empty fibers.


### When a coordinate disappears

Of the 74 outstanding ambiguities in the higher-budget shifted run with reuse, 50 get no counterexample, 24 get a single example and keep an ambiguity. All involve taking every other position on a halved axis. Diagnose each remaining disagreement by rechecking the programs on exactly the same probe environments and on a fresh set drawn using the explicit positive rectangular contract. Record defined disagreements and fault disagreements separately. Test both on the given and referee rows. Leave the verdicts and experiment inputs untouched.

Separately, the current extent extractor rejects a legal empty output. On a rectangular array an empty prefix hides the lengths below it. Count length zero as evidence and unobservable lengths as missing when inducing expressions. Test this hypothesis in the new coupled mode only. Require at least one observed point and a positive rectangular *input* as before. Do not change acceptance. Repeat the preceding 20M comparison. Then vary which unit axes are present among the original 12 examples. Include a layout with a many-to-one address map whose frequencies violate balance. Measure ordinary and rectangular review with and without questions and compare to the previous frozen implementation. The new input examples must be disjoint from the final checks. Check the program when a later row makes previously hidden coordinates visible.


### Describing a program made of known operations

The diagnostic count-only estimate changed 57 results on the mixed panel via scalar reductions. For the kernel try a code recoverable from the typed library. List all legal placements before considering answers. Use enough bits for the position in that list, followed by a two-bit choice of a direct body, addition, subtraction or conditional. Given that choice and the formal parameter types, encode the actual argument terms using the ordinary term codec in the primitive vocabulary. Keep the finite class count times number of sites as a lower bound on the price. Also compare paying for the full parent term under the in-scope library. A global name price, when enabled, applies normally. Do not select an evidence threshold from the trials. Continue to require the ordinary parent VM and review.

Generalize the input binding at the same time. Allow multiple data inputs and keep them distinct. At most one input may be transformed by a stored operation. Use the existing cap on the number of type-compatible injections. Allow nested integer observations and concrete structure. The grammar for bodies still stops at five, subject to the smaller caller limit. Remove the variants used only for diagnosis. Check the resulting route on fresh type signatures, on harder integer tasks and on a control with randomized training labels. Record losses and missed opportunities even when a method appears better overall.


### Fresh examples for relations on calls

Freeze the next data before the new measurements. Four existing hour-one states, one new set of 384 tasks. Use the same 3M search cells, 16 examples and 48 + 48 independent checks. Keep those check batches disjoint by input. Include 96 new integer expressions at depths 3, 4 and 5. Reject agreements on the disposable 64-row frame in either input order against the original battery, all three X5 sets, the previous order experiment and each other. This is only a finite novelty test.

Use eight new functions for each of one and two data sequences. Use identity, the tail, or every other item on the first sequence and zip by the shorter length if needed. Use sum, running totals, adjacent changes, weighted sum with alternating signs, or an unsigned range with zero included, giving 240 cases. The last two are harder controls. The range depends nonlinearly on its arguments. A final 48 cases permute the initial target rows of the sum tasks, preserving the marginals. The independent checks still describe the uncorrupted functions. Report this intervention separately. No labels or operations of the reference grammar go into the model. Compare direct placement, extended scope alone, the new route on the original scope, and the combined system with both prices. Use exactly the same data for all five. Keep the new input arity, price and schedule fixed in the first confirmation.


### Counterexamples for proposed functions

After reading the earlier 192 integer recipes and the specific regressions of the integrated code, test every such task, plus the separate 96 new integer recipes as confirmation. Use all four original checkpoints and the integrated site code. Keep the initial 16 examples identical. Independently generate 32 more rows per task using the ordinary input distribution with lengths 0 through 8. No prescription to include the observed failing inputs. Do not inspect the existing checks to construct or select these questions. Score on an entirely new, disjoint sample with 48 ordinary and 48 longer inputs. Record the original check as a secondary diagnostic only, including possible duplicates.

Use 3M cells per task **including** review, search, failed rounds and finite checks. Compare blind, blind requiring totality on probes, query once with abstention, sequential, counterexample, batch and batch with a retained fit. The totality comparison may have false negatives on problems with unstated input relations. Cap at eight searches and seven added rows. Report the additional solves over abstaining, the losses, changes in errors, extra rows and work. Resolve the three observed regression examples individually. Do not combine this comparison with the earlier search-only cap.


### Where the function search repeats itself

Time the stages of the observation route in cells. Count the work spent before cutoff, including a stage which never returned. In an initial look at 13 calls on `b1901`, counting the 5,005 sites on case 309 spent 9,662 cells. The 32 refinements spent 493,355, including 275,453 to enumerate six body languages. The same root may invoke the function on the same set of ground inputs in different orders and inside different parent programs.

Test sharing the primitive body table at a root when the function parameter types and all its actual arguments agree. If they differ by a permutation, keep a bijection and pull the observation through it. Keep all the definedness requirements even for calls with zero final coefficient. Share a negative result only for a *completed* local search with no matching bodies, with the same constraints and body classes. An offer rejected on evidence, a cutoff or a failed concrete replay gives no such license. Retain the full count of legal placements and the complete alternatives price.

First compare a diagnostic with and without reuse on the recent fresh mix, including both displaced answers. Use the same 3M allowance, same site price, same 25% limit, and same four workshops. Also check a smaller share of the search with reuse as a scheduling control. Count misses, costs, wrong answers, and preprocessing separately. Require the fixed control to agree with the archived decisions. Then check a separate workload, including the original X5 tasks, before changing the integrated relation route.


### Returning a determined question to ordinary search

When elimination on the observed calls has full rank, the integer solution gives an ordinary table for an unknown program. Test calling the existing subproblem solver there. No extra table of operators, and no fabricated row map into the root. Use the usual grammar and typed call arguments as the only inputs. Do not supply any recipe, extend the grammar cap of the small bank or tune the budget on case 288 or 309. Charge the ordinary code of the whole body in the site code and count the child alternatives. Verify the full term and price the result as before.

Compare the original shared finite search with a follow-up after the finite search has no candidate. Allow up to the cell cost of one construction of the same body table, still within the same quarter and the same 3M total. Try also using the ordinary subproblem directly for a determined target instead of the restricted grammar there. Use one attempt per distinct complete question in a root, keeping a positive proposal for a different parent to try at its own price. Unsuccessful attempts are scheduling history. A child failure does not prove a parent program impossible. Rank-deficient equations keep the finite search. First use the fresh relation mix for this development comparison, then check the retained approach on new calls or the original X5 tasks. Record whether it changed the actual choice on the two displaced problems.


### Service from the original X5 models

Use all four primary experiments, each at hours one and ten. The 480 tasks here use the original transfer and shifted samples with 32 given rows and 200 independent checks each. Retain the full set, the 448 and the 424 cuts. Verify the earlier control at hour one on the common deterministic columns. Treat this as a post hoc comparison. Neither the tasks nor these scores go back into those runs.

Test two different ways to access the same model. First, restore the deployed dictionary, vocabulary, guard tests and policies. Try the new relation method with the additional function subproblem on the **admitted** scope, with no transfer setup. Second, restrict to eligible closed proposals from the full archive, retaining original definitions and installing higher-order type instances. Compare the direct transfer control, the integrated site code, sharing tables and completed empty intersections, and sharing with the additional subproblem. Do not learn new names from the service tasks. Count application costs, setup and opportunities separately. The position treatment from the original X5 pair remains enabled for both deployed controls in that arm. The transfer views have identical settings across trajectories. A change between the two access methods includes that change of policy. The cost of acquiring the earlier X5 states remains in the ten-hour experiment.


### Isolating a new question

The first driver for feedback produced complete rows and then failed to read the end of its file. The driver for the first subproblem comparison halted partway through direct child use on all four states. An ordinary solution containing `if` could not be priced in the enumeration alphabet. Repeat the entire runs with the file corrected and all primitive constructors in the pricing alphabet respectively. Compare every complete common row except elapsed CPU. Repeat the X5 service comparison with the corrected version too.

About 15,500 additional ordinary questions yield fewer than 20 candidate bodies in the early comparison. Sharing an interrupted child bank across targets also presents a risk. Compare independent ordinary passes with their own scheduler states, sharing the enclosing ledger. Test one allowance per complete question and a total allowance of one body table per shared argument set. Keep the same fresh tasks, cap and four primary states. A failed ordinary search is scheduling information alone. Keep the more elaborate machinery only if the additional recoveries warrant the cost, and check new failures on independent tasks as well.

### Beyond parity

All eight additional successes from a determined subproblem on the 384 tasks use a fold for length parity. The shared allowance variant cuts the number of attempts roughly in half. Before using this as the default in the optional observation route, test 20 **other** functions, each under the original, suffix and strided order with four consumers (preserve, accumulate, first differences and sum). For each ordered function also shuffle the training outputs of the preserving consumer as a negative control. Use 16 examples and 96 independent checks, half longer, with the same 3M search cap and four primary models. Include reductions of both integers and bits, signed recurrences, operations on pairs, and expressions that depend on more than one argument. Keep all cases regardless of ease. Include a direct control, site, sharing with the local finite table and sharing with isolated calls under one allowance per table. All states get the same tasks. Report gains and losses against the finite control including all misses. A success here is still within the controlled language of functions and aggregates.

### Learning and deploying against the same search

The first-hour service trials suggest gains from relations in the whole archive, far smaller gains in the deployed dictionary, and losses on individual tasks. In particular the model that gets to name the operations scored previously saw a different solver from its eventual consumer. Test enabling relations throughout the agenda, including the actual admission, omission and guidance trials. Use neither the whole-archive transfer dictionary nor type specialization here. Keep the existing controls available.

This is a paired revisit to the four confirmation curricula using orders 10193 and 12409 and the previous staged, packed, split, witness-first, roots configuration without extra section pricing. The compositions and test rows stay fixed. Retrain the control on the new code too. Check that its discovery decisions and scores agree with the matched earlier confirmation where deterministic. Price both resulting dictionaries with and without relations at the end. Compare at the end of the anonymous catalog and at the end of the stream. Include all omissions on final trained deployments. Count applications of the new solver including unsuccessful attempts. Distinguish stationary effects of adding a capability from changes to the dictionary and guidance that survive into a different solver. The same tasks recur in multiple curricula and seeds.

Before this comparison a two-stage price test showed that when later stages can see the witness grammar (`:both`), a cache of general search prices indexed only by the general grammar can turn a miss into an apparent success or vice versa. Suppress independent reuse for that second stage. The X5 trials above had root-only composition, where that dependency is absent. Repeat the interrupted agenda check with the new toggle in the manifest. A forked test agenda also met a pre-existing `DISC00001`. Allocate a new name without disturbing the inherited definition.

### Old guard identities on a new kernel

Four changed checked results in each direction plus one wrong on the original 480-task hour-ten panel all come from the two states with guard annotations. The verified exports used for the earlier experiments have **never** relabeled a guard. This protects against incorrect reuse. Measure whether failing open here is responsible for the changed verdicts.

Compare every annotated original predicate, its old eligibility, inputs and output on each of the 480 original root problems, without asking the solver or judging a fit. Recompute the features from the new verified copies. Include stale annotations. Only try a scoring experiment with compatible identities if the old comparison passed, the original and rebuilt live operators agree, the same expression is still installed and every input and decision agrees on this panel. No new certification or general migration. Apply only to these cases, on separate copies, with and without relations. Report any remaining differences. Preserve the stale-identity controls.

### Service from the integrated solver

Repeat deployment with both the direct and the enabled search using one shared child allowance per table. Use the twelve eligible guard identities only on the two affected copies for this checked panel. Compare the integrated deployment without relations against the earlier restored control on every deterministic column. Repeat the largest transfer intervention with the same pooled allowance. Keep the other training choices fixed, including the price of the original experiments. The released kernel records route cost, sites and parent checks. The additional table and child counters in the detailed diagnostic build are absent in this comparison.


### Which jobs invoke the relation route?

The training event records its winner and total cost but lacks the breakdown of unsuccessful attempts available in the scorer. Repeat training with only the optional observation counters at each job. Run all eight enabled cases. Compare the complete journal after removing the time and memory readings before accepting these counts. Do not add the counters to the bill again. A job can involve several searches. A positive counter marks use within the job, without identifying how many times the method started. Include the work for validating changes even if new entries fail to become active.


### Which grammar can exploit a learned consumer?

One of the first staged release scores has zero observation work across 480 tasks with relations on. Its sole active higher-order operation occurs in the first dictionary, which is currently exposed only to the direct composition bank. A staged run can thus discover a useful consumer, then withhold it from this other form of composition. A relation switch alone is insufficient to explain whether that operation is useful.

Before looking at changes, test two alternatives against the existing enabled solver. First allow the observation route to compete in the independent composition pass within its existing quarter. Its results must still pass all root checks. Second retain those names just for indirect uses during general search, with no repeat of the direct composition bank. Disable the independent second price then. Keep the packed bank and all data, trials and budgets fixed. The pre-existing first-pass states agree across streams for the same order and training method. Score one copy each, then use all sixteen final states. Report paired gains, losses and the cost of running on tasks with no eligible site. First check the frozen scoring intervention. Any retained policy must also face re-training and the ordinary stability checks.


### Which change matters in the X5 archive?

At both hours the site experiment improves solves over direct transfer and loses a few earlier solves. It also changes the scope by installing higher-order instances returning a useful intermediate type. Repeat the two missing cells of that factorial comparison on the same eight states. Use the detailed solver without sharing or child searches to separate the original site effect from these later changes. Verify the charged setup on each pair with equal scope. No contribution should be attributed to a larger menu merely from counting how many options were available.


### Interruption in the independent order

The position arm on 4057 exhausted its 12,000 MiB dynamic space during garbage collection just after the job-6,761 checkpoint. Capture the failed trace, state, tail and first process receipt. Continue that trajectory at 36,000 MiB, preserving its training identity and cumulative time. Include both process receipts and every known reload or discarded cell. A missing count for the partial job is unknown. Do not insert the next successful job as an estimate for it.

Repeat the next job alone from the verified saved boundary under both heap limits. Check all deterministic event fields. Compare a longer replay from the sixth hour if fresh process behavior differs. Separate collector pressure and memory retained between jobs from the logical search cap. Do not change any search decisions, discovery limits, or proof rules in a rerun to prevent the crash.


### Collection at job boundaries

The isolated job matched at both limits, with a 12,000 MiB run peaking at 9,600,236 KiB resident. A long-lived process may have little headroom for a copying collector even if an individual solve fits. Test a generic job-boundary policy that runs the existing full collection and term-table compaction when reported dynamic usage exceeds a fifth of dynamic space. This reserves roughly four fifths for a large next job on the smaller heap. It is a scheduling heuristic and cannot impose a memory bound on a single search.

Use the same 107 jobs from hour six and the same small heap. Include a paired control using the same replay driver as the candidate, because periodic checkpoint output may itself affect collection. Check committed deterministic fields against the original trajectory. Measure process CPU, peak resident size, allocation, post-job dynamic size and time spent in additional collection. Only change current behavior on evidence of material improvement and with exact replay.


### Reprice the composition grammar with indirect uses enabled

The first three catalog checks reached the shared approach's extra placements. Its two relation-trained states gained a total of three checked answers versus the ordinary enabled solver and had no new wrong answers. Merely allowing a very small extra pass in the independent prefix gained none there. Opening the second stage has an important cost. It now depends on the exact composition dictionary too, so an independent second price is invalid.

Test this arrangement throughout learning. In the same four matched streams and two orders, enable the relation route as before, retaining composition names during ordinary search without giving them to ordinary enumeration and without repeating the root bank. The original first-stage prices may still be shared. Match the frozen scoring intervention on the earlier models. Run the same four first-pass checks, seven final controls and every final name omission. Contrast training cost, campaign verdicts, checked solves, wrong acceptances and work against both earlier regimes. Use the existing root-only behavior when relations are off. Treat a more capable method that fails to pay back as an option, not a default.


### Closing the ARC-AGI-1 development split

Freeze `arcHoldout` before collecting any decisions on the second half. Its [manifest](versions/arcHoldout/SHA256SUMS) has SHA-256 `f09e622d84ea5156cf2a656041b343e4e2e740c732423b9aef60b17cbb118f28`. Use all 200 reserve tasks from the public training set, in the original hashed order. Run the same eight conditions under this build on development, too. Use 20M search cells plus review, no external queries, and one answer. The independent checker receives test pairs only after all proposal workers of that run exit.

Cross four mechanisms (cold, pullback of values to positions, one or two readings plus a value body, and the latter with shared coordinate proposals and empty-output support) with two input contracts (ordinary nested lists and declared rectangular inputs). The last mechanism with declared rectangles is the development choice. Compare to cold on the same contract, to ordinary cold and to the preceding value solver. Report every condition with paired changes, all costs, and ambiguity. Count a task as correct only when an accepted program passes every test pair. The number of withheld fits passing these tests remains a diagnostic. No ensemble or choice after checking.

Test representation sensitivity on the reserve, too. Apply one fixed change of coordinates to all demonstrations and checks within each new batch. Either change every color, including zero, by `c ↦ (7c + 3) mod 10` or transpose the two axes. Rerun the unchanged solver from scratch under the rectangular contract in cold, pullback and coupled modes. These are conjugated problems under bijections, without any assumption that the original rule itself was symmetric. Compare checked gains and losses and costs case by case. Count stable successes across these copies as a subset of original successes. Copies are dependent observations. Leave the solver and candidate choices frozen even if this test reveals a weakness.


### Why did the first shared model lose ground?

At the first pass of the integrated relation learner in order 10193, suppressing guidance yielded 61 checked and six wrong, against 57 and seven with guidance. In 12409 both arms got five and one, while the earlier relation learner got eleven and three with guidance and thirteen and three with the shared scoring intervention. The shared learner admitted only five names in that order. Check guidance and dictionary membership separately before interpreting the regression.

Use the same 480 trials and answer keys, once per distinct pass-one release, with no other training. Run all four single family omissions at both orders for each learning method. Also omit each active name in the new learner at this release. The corresponding final controls are already part of the design. Validate checkpoint identity, controls, scopes, timing and deterministic decisions. Count both ways a correction can occur, through a checked solve and through abstention. For changed answers compare which definitions were present, which were actually called, and what intervention recovers the answer. This is an explanation of selected releases. It offers no independent validation of a better policy.

### Cross the observed choices on the first two releases

The earlier name table comparison found equal catalog bodies across relation learners in 10193. General membership moved from seven to five, a learned route policy appeared, and the composition membership stayed at eighteen. In 12409 only one body changed. It calls another discovered definition and now requires that name too. The composition scope changed from eleven to five. No general names, policy, words or theory enter this second case.

Keep the integrated scoring code fixed. Use just the two enabled releases for each order. At 10193 cross every subset of the two general membership changes with both recorded route policies. At 12409 compare the old and new composition dictionaries, their intersection, the effect of the new dependency on both bodies with all dependencies present, dropping the changed program and callers, and the higher-order definitions present in the old dictionary (add to new, or withdraw from old with callers). Use the same check samples, archive order, and no selection among these conditions. Confirm the native endpoints before interpreting any change. Match on definitions and types. Never transplant a program under an old dependency identity. Recompile every definition of a source archive from scratch in its own process. These are scoring interventions and cannot resume a learner. Interpret the results only as diagnostics of an observed regression, including if the intervention would improve scores.

### Could the confirmation block have caught the policy loss?

The 10193 shared learner accepted a policy at job 139. Its screen at the first epoch retained three correct and one wrong while saving 125,485 search cells. The final catalog ablation on the transfer battery showed the opposite sign. Replay to that job with identical data and code, check every deterministic journal field, and reprice the original comparison. Measure at the same 1M and at 5M cells over all 64 tasks in the model block. Compare the original 24, the other 40, and the joint 64. These additional tests are diagnostic. A fresh trajectory requiring confirmation from inception can choose different prior actions. Judge the actual before and after decisions on this fixed state. Do not use the transfer tasks to refine the policy.

### Do the policy values change the price?

The two partial controls at job 139 changed outcomes almost identically, although one disables routing advice and one disables name ordering. Both controls, like the full policy, can change the budget passed to a synchronous route from the full allowance to its first three quarters. To isolate this effect, repeat the comparison with a nonempty policy that has no reachable recommendation. Keep either flag or both. Also try the learned policy over a single window, and a switch that restores the ordinary order between steps while leaving each step the entire remaining allowance. Compare all outcomes, search prices and the selection verdict with the empty table and the unmodified policy. Use no transfer cases in deciding what caused the original admission. Reproduce the original comparison before interpreting the result.

### Reprice the whole learner after separating advice from allowance

At the policy snapshot an unreachable key reproduced the entire lost solution at 1M and 937,308 of 937,772 saved cells at 5M. A full allowance with ordinary priority restored between steps gave every baseline solution at both caps. The repair also retains the default route prior on a large held fit. The held fit's confirmation window no longer depends on the existence of a table. Keep the distinct hard reserve for tentative filters.

Run a new set of eight independent fits of the shared learner with the repaired scheduler, retaining relation search throughout and the same four curricula, two orders, budgets, admission and stopping rules. Compare at the two distinct catalog checkpoints and all eight final checkpoints. Score the old dictionaries once with the new scheduler and once with an unreachable key replacing the policy. This isolates advice from a changed cost estimate during acquisition. Compare retrained models to both. On the new models include the no-policy and no-relations comparisons and every active-name omission. Verify how many neutral schedules leave every answer and task charge unchanged. Report where they do not. Do not change admission thresholds or revise any released gates based on the outcome.

### Does pricing a guard require repeating both searches?

On the two repaired direct A runs, every removal of a name for guard supervision costs a new panel of trials. The panel is fixed for a deployed scope. Use the same scalar prices that the admission campaign uses to separate parts of a staged search. Share the price for the first grammar only with the identical ordered grammar, case and cap. Share the second price only when its allowed names are independent of the first. Disallow such reuse with relations, nested names or input composition. When prices depend on the whole alphabet or the observer needs an actual program, take the full path. Use a separate store for guard supervision. Never cross a panel, a change of the two dictionaries, or validation roles.

Compare the original and new measurements at the four distinct direct A releases of the repaired shared learner, 10193 and 12409 after the catalog and after the stream, with the relation route both enabled and disabled. Price the full dictionary and every omission on all 64 guard cases with the original 1M cap. Require all statuses and prices in order, synthesized predicates and subsequent model acceptance to be identical, including across a restart between omissions. Report replay work, hits, pricing overhead, CPU, and checkpoint cost. Also repeat training on a matching pair from primitives and check the journals for unintended change. Favor exact reuse over an arbitrary new hurdle for previously paid advice.

### Can the two views predict which prices will be read again?

The first pass at 12409 had five names and the relation route enabled. It had 384 first-pass prices, zero hits and 455 cells of extra work. The passive panel removes one name at a time. A role whose membership is smaller than the whole dictionary can keep its original column when a removal lies outside the role. Any other column can be recomputed from scratch. Retain just these potentially reusable original columns rather than storing every temporary deletion, and apply the same restrictions on shared names and pricing as before.

Repeat the previous comparison on the same states and check every observation and every resulting guard decision, the two full training trajectories, and the mid-panel checkpoint. Include empty dictionaries and dependency cones in the tests. Do not discard a measurement of a no-hit case.

### What survives rotation of a validation panel?

In progress at the eighth independent checkpoint, the two p learners repeatedly spent around 50–60M cells re-establishing the price of the currently deployed pair. The module tests are the same validation block each time, rotated each epoch. The rotation matters because a retirement must win on **both** halves.

Try retaining one complete set of passive outcomes for the adopted pair between campaigns, including when the latest proposal was rejected. Only the order changes. Do not carry a retirement verdict across the rotation. Keep the program observer and the independent checks in the loop, and count any lost reuse of prices in an individual view against the gain. Limit this to a training run with a fixed source, settings and data identity. The old prices must not influence a different panel or solver.

Measure staged training from scratch in the direct A stream of the second matched split, both orders, with and without the relation route. Use the small guard cache and isolated validation in both conditions. Check every unchanged event field, release and learned object. Report entry, removal, deployment and total costs separately. Compare a restart at a campaign boundary, including a new process with a price to reuse. Use a larger run only if this helps across the fixed staged comparison.


### A final set of new expressions after the priority repair

The earlier long runs used the original scheduler. The staged comparisons expose individual effects, including a cost that was wrongly attributed to learning a policy. They do not tell us what a learner with the repaired priorities and the higher-order search would achieve with ten hours. Use another disjoint expression sample for that question. The earlier tests share the catalog and generator, so this measures generalization to new **compositions** only.

Keep the same exact depths, counts, checks, budgets and two input distributions as the independent hourly run. Use generation seed 20261215 and orders 14503 and 17891. Exclude the earlier X4 battery, single calls and the original, replica, curriculum and both matched-pair datasets on the 64-row frame, allowing an exchange of the inputs. Check a second frame with a fresh seed before giving the data to the learner. If a new task collides, exclude the colliding cases in a sensitivity analysis. If the remaining population at depth two cannot supply all of training, replace only the depth-two **training** stratum by depth three, retaining the full test and validation samples.

Cross the two transport proposals together, as in p and t, with the relation solver off and on. Use packed composition, two ordered dictionaries, a separate prefix, witness-first nominations and root acquisition in all cases. The primary test is adding relations under transport, which has recovered all 61 in the earlier hourly runs. Use the other two arms to test the same change without transport. Recheck the same strong compounding criterion at hours one and ten, and the paired costs and returns, including training. Keep every omission at the two endpoints and the hourly guidance controls. Also score the endpoints of a frozen model with the relation solver toggled, separately from retraining. The change in transfer after training and the change on a fixed dictionary need not have the same sign.


### Which part of the rotated price should survive?

Rotating the complete price saved 137.16M and 170.43M cells on entry to the four campaigns in the two simple direct A runs. It also cost an extra 63.00M and 19.50M during ablation. The price of the whole answer does not warm the cache for the two grammars.

Retain at most one already measured price per role per task for the two deployed views, in addition to the full price. Keep its actual allowance. When several prices are available, retain the most recent insertion, then recheck the allowance at use. This bounds the state independently of campaign length. Repeat the same four comparisons and fresh-process restart. Require agreement on the complete journal semantics and both learned states. Report paid work and storage. Include the cost of retaining the unused columns at a final release.


### Separate time from measured work

At hour nine the earlier independent learners span 310.96B to 639.41B cells across the twelve runs. The requested hours remain the primary comparison. Also publish two checkpoints as each learner on the fresh split first reaches 30B and 240B committed cells. Use the **first entire job at or beyond** each threshold. Report the actual total, the preceding total, time and the cost of any discarded jobs. If the later boundary is never reached within ten hours, leave it missing.

Price cold, the unguided library, full guidance, the relation change on the same model and the four individual guidance omissions at each such boundary. Also evaluate whether the result on the same transfer tasks is actually cheaper and more reliable across the two budgets. The extra writes are outside the agenda's internal clock and inside external process time. For each run reserve 36,000 MiB of dynamic space following the collection failure of the earlier study. This is a limit per worker, with memory committed on demand. Record the observed peak.


### Freeze for the crossed comparison

I set the initial version at [beforeReplay](versions/beforeReplay/SHA256SUMS) with manifest hash `fd506d5bdd6d2a2060c94c4fafa6745fd0c41e4fc92c66ac5a1497117f2fe8bd`. Define p as before, r as p plus relations, t as p plus transport, u as t plus relations. Compare t with u first. Use the contiguous steps and original reporting panels at both hours, also reporting the middle eight hours. The threshold runs use the same underlying states. They are additional observations of each learner, not new orders.

[Both frames](results/new-frames.txt) were checked before learning. No collisions on the first. On 128 fresh rows there is one collision, entirely within training, between `stream-01025` and `stream-00247`. The input `(-1 -1)` distinguishes them, since one of the programs drops a repeated value. Keep both. Report sensitivity of the first-encounter training counts excluding both tasks. There is no collided transfer or validation task to drop. Exact agreement on a sample would not establish equality of programs.


### Amendment before running the crossed comparison

During a review of memo scope I found that changing an operation to replay-only left an earlier permission in force for a cached composition. Also a bank with early comparison off could store a replay and later take it as an input to another call. A synthetic example with a single successor operation reproduces both. The benchmark uses independent controls with early comparison, but the kernel needs to enforce this contract for every caller.

Use [cross](versions/cross/SHA256SUMS), hash `52ca6e1e47ec6e4e4f84483ecba2eb25465c236b501b067847e47a4d13b493af`, for **all eight** long runs. The changes from the initial version are the permission checks and replay comparison in `synth.lisp`, `wake.lisp` and `validation.lisp`, reporting the heap setting and checkpoint interval on each process receipt, and listing the relation comparison in the standard tables. I exercised a 12-job launch and a three-job continuation on a separate copy. No task scores from this split entered this choice. No changes to data, costs, conditions, acceptance or comparisons.


### Do changes to the second search require paying for the first?

At hour nine, the 12 earlier orders together have 24,000 first encounters on the stream. Repeating a mode on the same given rows is common on visit three, but in that case the allowance is larger. I found no recurrence of the triple of mode, allowance and given rows within a stream problem at that horizon. A generally reusable price has to come from somewhere else.

Use the repaired runner with the direct A tasks and orders 10193 and 12409, both with and without the search for relations. Hold out no new tasks for this performance measurement. These are the four trajectories used for the rotated prices, repeated with the current kernel. During admission of an inverse, an equation or an orientation, only the second stage can read the new tactic. Keep paid prices of the first stage in the incumbent's model block. Distinguish the two panels, actual allowance, and whether comparison at the current cost is enabled by the law route. Use no stored prices when testing advice, vocabulary or guards. Discard the prices on a model change or panel rotation.

Run paired staged learners from primitives. Require identical decisions, proposed and deployed programs, supervision, trial prices and other job costs. Check a restart and the separate confirmation panel. Record total and per-job charges, CPU and extra storage. A reduction of less than one percent of aggregate work on this development set is insufficient reason here to retain more persistent state. The proportion saved on a longer run could be much smaller since acquisition dominates there.


Use both regular pairs and an additional comparison with relations and confirmation at 10193. For the restart, split the ordinary learner at order 12409 just after job 169. That is the first active inverse price in the earlier trajectory. Preserve the interrupted state separately before continuing. Check that the immediately subsequent job can read a stored price.


### One rejection in the dictionary for order 12409

The two catalog snapshots in order 12409 differ in just one archived program, `disc00079`. The first final sweep for the earlier learner kept that name. The other learner kept its caller but dropped the name and therefore the caller. On examining its journal, the conflict is at position 55 in the 64-case admission panel. That single task became a miss despite four gains. This is a diagnosis of an observed veto. Do not use the scoring set to resolve it or change admission.

Reconstruct the two sets of names immediately before the first vote on the changed definition. Replay the exact comparison against the journal at 1M cells per problem. Separately change the implementation and the dictionary, requiring dependency closure in each. Run both search implementations and compare the coupled search with the relation proposal disabled. Include all 64 cases, preserve every decision and compare short and longer allowances on the veto case. Report if the larger search merely shifts the veto. These counterfactuals cannot be used for a restart.


### A refused offer during the first work comparison

Four workers stopped while scoring the pure primitive control at the first 30B boundary on [cross](versions/cross/SHA256SUMS). All four reported the same failed invariant on transfer-00129. I inspected that one example while diagnosing the failure. An intermediate fold had a new root after the first stride. A verifier rejected it and another route returned a correct answer. The test forbids even an intermediate invalid offer. A [synthetic reproduction](stride.lisp) exercises the same defect with six rows. I stopped all eight learners around 38 minutes after launch. None of this pilot contributes a score to the experiment.

Use [crossRoot](versions/crossRoot/SHA256SUMS), manifest hash `f04790c678d72d78df26a6e166a7ed07193cef5b0a747894ee27fbb9daa5035d`, for every learner and score, restarting from primitives. This also includes the independent checks on solver evidence, typed equations and the model price changes. Preserve the same generator, files, seeds, schedules, arms, budgets, full primary population and assertion. Show separately what happens to the main comparisons if transfer-00129 is removed. Include a further sensitivity check using just the shift block. These are diagnostic exclusions. Make no claim that the entire transfer block is still unseen.


### Choosing which failed problem to revisit

The first independent runs spend nearly all their later search on retries. Are they all equally promising? Test whether a record left by one failed search can order the next attempts on **different** problems. This is a retrospective scheduling experiment. It has no authority to clear or drop a problem.

Use the existing ten-hour independent runs with order 4057 first. Keep each learner separate. Repeat unchanged for order 5581, which shares problems. Use both later crossed orders for a second population. Use only the stream after the catalog. Within each visit number from two onward, take consecutive groups of 128 actual attempts, including a final partial group. Before each group, predict success from earlier groups at the same visit number. No observation from this group may update a prediction within it. A feature may use only the problem's immediately preceding attempt. Preserve the jobs' actual search regimes even when these were chosen adaptively.

Use a mixture of partitions. Give half the mass to a single common success rate and divide the other half equally over the observed status, search regime, given and added rows, oracle and verification work, solve work, conflicts, number of witness searches, separating rows, witness work, links, traversals and calls. Group nonnegative counts by integer bit length. For each cell of each partition use a Beta(½,½) prior on the learner's own successful admission check. Weight partitions by their cumulative predictive probabilities. Report calibration on these checks. Also run the mixture with only the first seven fields through solve work to separate the contribution of the last seven measures of search structure.

Rank by predicted probability. Use stable ties, equal limits within a visit number, no names or task frequencies. Judge against the independent wider rows only **after** fixing the order. Report the count returned within a quarter and half of each group's actual paid cells, including only whole jobs that fit in the prefix. Compare with original order. Report how early correct answers finish as a fraction of each group's work, also against the expected completion point under uniform permutations. Keep errors separate. The final set solved is necessarily fixed. Neither estimator work nor the effects of changing the intervening library are represented. Only a new run could show a saving. Do not move a policy into the kernel on the strength of a replay alone.


### Live trial of predicted retry order

On order 4057 the full trace predictor moves 799 to 983 checked completions by half work, on 5581 it moves 862 to 1,002. Admission log loss is essentially unchanged. Test the decision, including intervention on the underlying search history. Do not interpret a posterior value as calibrated confidence.

Use generator seed 20261216 with all of the [crossed exclusions](README.md#the-final-crossed-study) and the crossed population itself excluded. No match on the first probe frame. On the second frame transfer-00055 matches an earlier expression. Retain both presentations for the main analysis and show sensitivity to removing this pair. This input has 2,000 stream problems. Do not use any score for the learner's choices.

Compare the established mixed queue with online retry ordering. Use orders 20477 and 26317 under dependency-free acquisition first, split packed search and witness-first admission. Repeat under the same conditions with both coordinate transport and relation search enabled. Hold the admission rule, solver and acquisition sequence fixed between treatments. Each forecaster starts empty and receives only the result of an actual retry and the previous failed attempt's trace. Use the full partition mixture above. Update it online by visit number. Preserve the main queue, the random tie order, the positions of catalog questions and priority by visit number. Rank the available stream problems within each tied cohort. Never exclude a problem using a prediction. Charge for tracing, fitting and ordering.

Start all eight learners from primitives. Publish at the first whole job past 15B, 30B, 60B and 90B measured cells, stopping at 90B. Compare checked and wrong stream entries on the wider rows at each point, including first exposures and retries separately. Account for work, CPU, storage, model overhead and boundary differences. The early measurements test whether answers arrive sooner. Check whether the larger budget erases any initial benefit. Compare the actual service on the 480 problems with learned guidance and with the unguided dictionary. Track changes in membership, cold performance, time to earn back the learning cost and damage. Preserve a restart and an independent recomputation of order. An improvement on stream retries alone is insufficient to make the policy the default.


### What survives a failed requirement?

The solver often needs a program `g` such that `P(g)` is true on each row. This differs from a task giving a unique required value of `g`. An unobserved shift in `g` can have no effect on a previous refutation. Can we reuse that fact across different programs? Study this separately from input separation, equivalence on a target column, and intervals over coefficients of a missing function. Use only information from the rows the current search is allowed to see.

First measure the work at this interface on the first 40 tasks in each of LF250, DreamCoder lists, 1D-ARC and lifted, under primitives and under the pinned library with its ordinary names. Use `leaf`, the freeze after the repair to evidence on projected leaves, at 3M cells. Keep distinct counts for direct holes, holes under a binder with a known position map, and holes that must be filled by evaluating a term on a new environment. Keep checks independent of the score on hidden rows. This is a profile to guide design, separate from testing on the remaining tasks. The underlying suites have been studied before.

### Which differences could change a negative answer?

Costs in the first test range from 0.08% to 4.55% of search for all the requirement calls together. Optimizing just that check is unlikely to pay. The larger cost may be computing a whole column before a single observation can refute a candidate, especially with a finite probe grid under a fold. Moreover, off-grid observations can distinguish two programs that agree on every sampled state.

Test an alternative on finite, typed grammars of strict ground operations. Treat the actual customer of the missing expression as the source of a query. Record the valuations of the expression's input variables on an execution that failed. A deterministic context that returned false must also return false if each of those queries has the same answer. Check each valuation by splitting an existing set of derivations. On the matched path the new conflict dismisses all surviving spellings. On the other paths the failure says nothing. The evidence is private to the problem and alternative. A status or interruption is insufficient to close the search. This experiment may have fewer or more queries than a precomputed grid. A proposed program still goes to the ordinary evaluator.

Start with independent enumeration of small grammars. Include context-specific failures and collisions on probes, changes of argument order and new states produced by previous calls. Check whether the surviving answers have minimum cost within that grammar. Use different contexts including calls selected by a guard and recurrence. Measure the price of failed executions, splitting and reuse on larger examples. Compare with evaluating each candidate explicitly and with the existing kernel. Only consider integration after checking correctness, work, counterexamples and the effect on normal solving.

### Beyond a single counterexample to grid search

The crafted example in [demand-gap.lisp](demand-gap.lisp) has integer outputs intentionally restricted to the four accumulator probes. Of 21,535 expressions through cost eight, with two starts, eight solutions all alias an input on this grid. The trace experiment breaks the alias. This is a regression example. It supplies no evidence of typical coverage.

For a distributional comparison use the ten contexts of [the differential test](demand-check.lisp) with new inputs. For each, take full trees under the grammar through size seven, one spelling of each distinct behavior on a separate frame of 32 inputs. Shuffle first to avoid always favoring early syntax, generate up to 64 tasks per context and keep only targets defined on generation, given and judging rows. Use disjoint input tuples for the three roles. Search gets eight given rows, then score on 32 more. Use seed 20261217. A finite frame can still contain aliases. Report actual sizes. The two-start context permits either start. Include the direct comparison through the first fit in increasing size order, charging only the VM for its tests. Give the demand searches their full cost including producing and splitting the grammar, recording queries and checking a fit. Compare reusing and resetting failures between levels, stratify by context and the minimum size on the given data. For all complete searches require minimum size to match the explicit enumeration. Report wrong fits too. No claim of a unique program follows from eight examples.


### Offering a trace-derived fit to ordinary search

Try the new method on the full solver as a competing leaf search wherever a still open requirement is applied to a missing term. Use the existing scope and ordinary grammar. Allow only pure ground productions with positive integral costs and leaves of cost one. Decline unsupported contexts. Keep the previous enumeration alive. Count the possible syntax through the level of the answer, the different starts and the choice of search when charging an offer against the evidence margin. A change to this mode invalidates the memo key.

First use the 40-task development slices in the requirement profile. Compare plain search with the new competitor for all supported requirements and for requirements which actually have to evaluate a new term in an environment outside the bank. Use 3M cells, in both dictionary conditions as before. Log actual steps, successful returns, work and decisions. Examine whether an apparent gain comes from rescheduling. Check a constructed case separately in full search. Keep independent tests against exhaustive enumeration. Reserve the remaining cases for a subsequent comparison. These are existing public tasks and the old solver has already been measured on them.

#### What did giving this method time actually change?

The initial competitor for the term reader changed six decisions, all on tasks without a single new subproblem answer. Using it on all open requirements changed 22 decisions, including ten with a subproblem answer, and produced no new checked task with such a return. Test scheduling explicitly on the same development slice.

* Insert the same work as each competitor but discard its proposal after charging for the search and the grammar size. Reproduce the original arms exactly, including programs and costs. Compare to these shadows on both decisions and work. A shadow can continue longer after the point of non-installation.
* Try the observation tree before the original grid search or alone, retaining the normal choice among the other routes. Also give the solver the option of just omitting grid fallback to measure the opportunity cost of time spent on either approximation. This last comparison concerns the term reader. Prefixes and other determined problems are unchanged. Stopping either approximation says nothing about the existence of an answer.
* Keep the new modes off by default. Check the same 3M cap, primitives, and 51-entry setup. The remaining public cases are still reserved. A positive result on these prefixes will be exploratory.

### Revealed and hidden states in a full solve

A constructed alias can be unusually favorable. Test a new sample of small state machines. Give the end result of a sequence of integer transitions using the start, the previous state, the current input and possibly the length. In half the questions, supply the full trajectory instead. Use an independent integer interpreter and random expressions made out of the original first-order arithmetic operators. Require both the previous state and the current input in the spelling. Exclude repeated behaviors on a separate generation frame, partial functions on any sampled frame, constants and impractically large answers. This biases the sample toward total arithmetic. Include zero or one as a start, 16 training examples, 96 new checks at the training scale and 96 with longer sequences and wider entries. Require all checks for a success. Report what was generated, the observed answer lengths and whether errors appear only on the wider frame. A sampled behavior may have shorter spellings.

Give the ordinary solver and the [second prototype](versions/demand2/SHA256SUMS) the full vocabulary at 5M cells. Try skipping the probe grid, prioritizing the trace, competing and replacing the grid. Include a paid control discarding proposals. The scan version sees the intermediate states. It tests whether changing the policy for unobserved states can also affect cases where the ordinary solver has enough information. No grammar or method is selected per task. The data and the new code are separate from X5, X6 and the remaining public cases. These are purpose-built synthetic trials.
### Try the new procedure first within an off-bank call

The development comparison finds a large benefit for a hidden accumulator in generated arithmetic. It also costs extra work on exposed trajectories and loses public decisions. Freeze [demand3](versions/demand3/SHA256SUMS) before looking at any further public comparisons. Leave the switch off by default. Try only inside an open requirement whose reader must apply the term in a new environment. Give the ordinary bank another chance after a failed or interrupted observation search, charge the additional choice to either answer and retain the original size lower bound. End verification failures under the normal gate defect rule. Do not infer a contradiction from a cutoff. This integration can change the distribution of work relative to either prototype.

Recheck the 20,573 explicit grammar questions, the constructed case, all 256 generated tasks, and both dictionaries on the public prefixes with this freeze. For the primary new comparison take **all** remaining 210 LF250, 177 EClist, 860 1D-ARC and 80 lifted questions. Compare off and enabled in both dictionary conditions, not changing any other setting. Use same order and ordinary 3M search cap. Report both directions of decision changes, mistakes, total search and service work and work on common successes. The public tasks have appeared in other studies, including in building the original dictionary. These are fresh comparisons of these options, not new benchmark questions. No result may change the gate thresholds.

### Separating answers from expenditure on the larger slice

Of 23 gains in the 2,654 public decisions, eight involved subproblem returns. Freeze a [discard control](versions/demand4/SHA256SUMS) changing only the publication test of `demand3` for a new `:shadow` mode. Preserve the accounting for the two available procedures, starts and grammar. Rerun all methods on this same slice. Check that off and enabled match the first comparison exactly and that shadow and enabled match on all decisions with no returned subanswer. Measure this intervention over all tasks and all suites. No retraining or retuning.
## Can estimates of eligibility hide common internal computations?

The later X5 archives contain hundreds of checked programs. The learned bodies often call earlier learned programs, including in contexts where the intermediate call is unavailable at the top level. Test whether separate calls repeatedly compute the same intermediate function on the same values. Distinguish this from the existing bank which merges already computed columns, from result caching at the problem boundary and from generalization between types.

Start on the 192 validation questions of `plain-20477` at 90B. They were available during training. Use an isolated copy of the integrated source with optional instrumentation in the compiler of archived entries. The primitive source and adjudicator remain unchanged. Compare the deployed, dependency-free and all ground names on the exact same tasks by packed search from those names. Limit each search to 1.25M cells. First use a stride through the validation set, then use all if informative. Keep validation labels outside the search. Count proposals that pass the validation checks, including on the original method. These are proposals, not automatically admissible answers. Compare work, logical execution, time and storage. Charge for looking up and storing calls. No credit on a failed lookup. Check whether a hit inside a stored entry would still be paid for without its descendants.

Limit reuse to deterministic ground input and output data in the current search. One identity per actual compiled closure. Use only known pure definitions and their dependencies. Exclude energy measurements, faults, fuel failures, free external functions, and the final judge. Successful calls still use the same execution fuel on a hit. A successful execution with *more* fuel is not evidence it would have succeeded with less, even if its small operator count would fit. Multiplication can check a separate bound. Measure first without changing the budget, simulating hits with full fuel and charges on a separate ledger. Replay against uncached evaluation. Only after that apply savings to an actual search limit. Report any differences.

### Restrict the key or restrict the calls?

In every sixth validation case (32 cases per vocabulary) all 96 logical trials matched ordinary execution. Structural lookup cost exceeded the total credit from hits in every scope. The archive search avoided 7.53M cells, of which 7.05M were inside other functions, at a price of 17.28M. These numbers suggest separating three changes. Test all validation cases, keeping the same problems and model. No search reads the final judging rows.

* A vector used as a key may be compared by object identity. Restrict keys to `equal`, charging one access per argument where possible. Lists still have to be read. Losing hits is safe. Give the table 32,768 entries per task as before.
* When no transitive primitive involves the word-product fuel test or an unknown callback, successful work itself suffices as fuel. Otherwise keep the stronger condition of enough fuel for the recorded invocation. Confirm equality of the uncredited trials.
* Optionally bypass lookup outside a nested call. Charge one decision for a bypass. When paying from the search budget keep that charge as well. Check the tradeoff for all three scopes and include timings, memory allocations and checked answers.

### Rechallenge the eight apparent gains

In the [discard trial](results/requirements/service4/contrasts.tsv) the proposal itself gained eight checked answers. Two EC counts are division expressions. The five example checks for counting ones contain no zero. The declared API takes integer sequences. Test all eight decisions on a larger domain and include the other four `count-k` tasks in the same family. Use the task descriptions for the oracle in a **separate diagnosis after scoring**. For EC compare the existing examples, fresh nonnegative inputs and a signed extension separately. For LF250 use nonnegative inputs and the indicated singleton product, for the lifted tasks use the generator formulas. Use cold search except for the LF example which was originally found with the supplied library.

Read neither a target term nor a family label into the solver. First check the ordinary 3M answer. Then simulate a finite counterexample supplier on all still unused short lists over an alphabet including zero, one and negative values where allowed. Exclude the published input rows. Use separate, longer lists for a fresh check. Give both solvers 3M and 20M including verification and oracle calls. Keep the larger-domain check separate. Output one row per mode, even after a refutation. This is an exploratory follow-up, not a revised benchmark. If these tests motivate changing the grammar, test any such change on new functions too.
### Which child can actually affect a result?

Costly or failing computations can sit inside an untaken branch. The current open-term search admits only strict productions. Extend the same query over a grammar with `if` and `try`. In a split, evaluate the test first. Divide the selected child by its value and retain the original subgraph of the other child. Only the cost of that subgraph, and earlier observations which already constrain it, should restrict the branch. A failed argument of any strict operator likewise makes later arguments irrelevant on this query. Keep charging full syntactic choices, including both branches. Do not give the kernel any specific conditional expressions. Check the decision against a treatment that computes all inputs, and against complete finite tree enumeration on small typed grammars. Include faults and budgets. A timeout in a demanded computation is still an interruption.

Use the counting challenge as a diagnostic only. Try the generated recurrences and new functions with state-dependent and state-independent guards, with unseen decisions on larger inputs, comparing to the strict grammar at the same cost. Require the same extended grammar across subjects and include a case where choosing not to evaluate a branch is necessary for completing the test. Count both winners and wrong fits. Distinguish any benefit of making a grammar wider from any improvement in the cost of searching it.
### New guard sample and cost audit

The `conditional` development build included the price of the selected names but filtered the ordinary names earlier in the new control. On the 128 hidden states that saved 315 cells even on the nominal replay of the original search. Use [conditionalCost](versions/conditionalCost/SHA256SUMS) for the report. Recheck the earlier challenge including all 12 cases at both budgets, the previous 128 transition pairs and an independent set of guarded recurrences. Require the off and ordinary trace rows to match the original release in every field. Retain the full-arm comparison with lazy splitting and the corresponding product which evaluates every child.

Use a new frame derived from seed 20261219. Generate 64 rules in each group, split evenly across two sizes. Test a conditional reading only the current input, one that compares the accumulated state, and a recovery from an arithmetic fault. Check both outcomes actually occur and both arguments occur in the syntax. Apply the same disjointness and magnitude restrictions as before. Use the final result and the trajectory as separate questions, both at 5M, 16 examples, 96 normal and 96 wide checks. No selection by solver outcome. Conditional syntax by itself does not prove there is no other way to express these functions. Give every method the same grammar scope within a comparison of eager and lazy evaluation.
### Where else can a conditional be useful?

The guard-heavy sample improved, especially on the 64 hidden recovery rules. It contained many impostors. Reuse the public samples and the two scopes, paying up to 3M per decision with the same scheduler. Include all 1,487 questions and preserve the initial split after 40 per suite. Require the original off and feedback rows to replay. Use the same `conditionalCost` sources for this and the recurrence comparisons. Do not promise an improvement based on the transition generator.

On both sets of transitions, remove one of the two non-strict primitives in turn. Use the same conditional search, counting and skipping rule in all these comparisons. This tests which results depend on the production and which depend on spending the time another way. Check costs and error counts as well as checked solves.
### Two deployments in a nearly fixed model

In the second ten-hour comparison the p learner for order 4057 is stationary on service and the p learner for 5581 has a net gain of six after the first hour. None of the latter's new definitions joins the deployed dictionary. Its support for composition loses one name and the general grammar gains one. The later checkpoint also has a vocabulary. Reconstruct the two original endpoints and cross the two choices of general grammar with the two choices of composition grammar on the same frozen archive. For this retrospective diagnostic use both original archives. Apply full guidance, or suppress all guidance, and also suppress only words at the later endpoint. Rebuild any applicable vocabulary on the resulting names with its original seed. Require the unchanged arms to reproduce programs, verdicts and deterministic charges. Use both the 480 service cases and all 192 validation cases. A validation case can already have contributed to the decisions being compared. Report turnover, wrong fits, search plus verification and the separate one-time vocabulary bill. This isolates a change in accessibility from a change in guidance without training again.
### Challenge the five changed verdicts in the public guard test

Compared to the narrower trace search, four gained answers and one new impostor appear in the public data. Two gains select the larger element starting at zero. Check both descriptions of maximum on nonempty integer lists, including all-negative lists. Use the lifted tasks' original generators for the remaining three, again with ordinary and signed inputs. Reuse the preceding challenge's oracle, independent evaluations and 3M and 20M budgets. Keep the original labels separate from this test of a larger domain. Do not count two encodings of maximum as two algorithmic discoveries.
### Can one refutation constrain several missing expressions?

In the maximum challenge the hidden-state fold can choose among starting terms of size one. Neither a larger sample nor a smarter order can get `(at xs i)` into this particular set of starts. Test a joint grammar in which each slot has its own typed vocabulary and all consume the same size allowance. One failed evaluation can constrain several slots and several calls to the same slot. Keep all terms that gave each answer, preserve unread components and split only the component named in a query. Include the identity of the slot in each observation, even when two take identical arguments. Price the whole domain by convolution over sizes. A single-slot query should give exactly the previous results and charges.

Compare with complete enumeration on small heterogeneous grammars. Include contexts that call the same slot more than once, catch a fault, or change the argument to a later slot. Include an unread slot and a definite bound on graph and work. Measure positive and negative decisions, minimum sum of prices, explicit grammar populations, and whether a correct output survives actual substitution.

For the main empirical comparison use examples of a recurrence with a data-dependent initial state and a transition on its two arguments. Solve both without showing any state from inside the recurrence. Compare to solving transitions separately for each expression of the initial type, reporting costs of both start and transition enumeration. Include inputs and functions other than maxima and tasks with other types of application. Treat the public counterexamples that suggested this test as diagnostics. A joint search which is too costly to compete with the existing kernel stays experimental.
### Test on three uses of the same two missing expressions

Generate 96 distinct pairs from seed 20261220. The first function S of a sequence uses positions, length and arithmetic. Its value has to vary across inputs. The second F takes two integers and uses arithmetic or a guard. Form a single call F(S(xs), y), a fold starting at S(xs), and a vector containing F(S(xs), x) for each item x. Keep the same functions and rows across all three tasks. Use a disjoint generation sample to filter repetitions and constants, 16 examples to solve, and two fresh samples of 96 each, including longer inputs. Check every reference answer in the VM before solving. Select no functions by whether a solver succeeds.

Use unit prices, total bound ten and 5M cells per attempt. Compare three methods under the same syntax and summed size order. Joint demand search refines one product of two expression spaces. The other two enumerate the possible first expressions explicitly, keeping a separate growing search of F for each. The stronger baseline merges S expressions equal on every example including faults before spending on F. Here S always sees the original input, so this equivalence is safe. Give these two competitors free syntax generation and pay one cell per S expression reached, plus measured row work, storage, checks and F search. Include one run without retaining old splits for the joint method to quantify reuse. Verify every answer by substitution and compare minimum prices whenever both runs completed. Report misses and wrong answers separately from cutoffs. No claim about finding the surrounding context follows from this experiment.
### Explicit calls and cost limits

The first [joint version](versions/joint/SHA256SUMS) could validate all data but refused two of the three contexts because of `call`. Preserve that result as a control. In [jointCall](versions/jointCall/SHA256SUMS) accept the original VM primitive applied to a **literal** lambda if its body and formals pass the same recursive checks. Keep opaque and redefined functions out. Require every field on the fold sample to agree. In the fold control, 18 of 96 joint trials and 25 of 96 separate searches reached the forest's default limit of 400,000 links before the cell budget. Repeat with the link bound raised to 5M for every arm so the cell limit controls. Keep both runs. Each link costs at least one cell.
### Search for the context as well

Mark the existing second slot of a pulled-back problem explicitly. Replace the separate attempts at each of its size-one alternatives with the joint search, only in this optional arm. The companion can use the variables and ground operations of the enclosing space. Check all complete answers by substitution. Price an answer by counting **all** pairs that fit within its total size, including pairs eliminated without a call. The parent already reserves one unit for the companion, so the search route advertises the remaining size. The ordinary leaf bank is unchanged and pays for choosing between searches as before.

Use four variants with identical infrastructure. Allow the step to read the ambient variables, or restrict it to its own arguments and constants. In each case use either the size-one starts or the joint search. This is a restriction on dependency, without a test for a particular expression or task. Keep the ordinary solver without tracing for comparison. Use 5M and the same rules on all 288 tasks. Hide the original contexts too. The map and single-application tasks need not be presented as the contexts from the generator. Also run the two earlier transition samples and revisit the 12 and five challenge cases with the finite oracle. Disclose the effects on all controls even if the motivating examples fail.

## Conserving the origin of a value

A rule can depend on comparisons or arithmetic and still always return a
value taken from its arguments. Can search use that weaker invariant even
when the full law about relabelling fails? Test the following policy only at
an unresolved pair of start and update expressions with a ground result.
Ask whether each supplied answer occurs as a subvalue of a same-typed
part of that row's input. A positive answer proposes a grammar. It makes
no claim about unobserved rows. Keep the ordinary bank open and charge for
the choice, the test, grammar construction and search.

Restrict the result paths of the two expressions by treating a result as
opaque. Derive demands on children by matching the original polymorphic
signature backwards. Indexes, guards and other children outside that path
can use the full ground grammar. Permit a previously verified uniform
library definition on a result path with its proved input and output
types. Enforce the same concrete overloads throughout. Use variables as
sources. Test this restriction against direct filtering of syntax. Check
the provenance of successful values independently. Retain costs, faults
and the limits from the preceding experiments.

Use the same 128, 192 and 288 hidden-context tasks and finite feedback
tests. Compare the triggered joint search with and without the origin
restriction, with and without retaining ambient variables, to the frozen
one-expression guarded search. Report regressions too. Use a fresh sample
of selectors and near misses, including both signs, to check that the
test does not function as an identifier for a particular comparison.
Changing the proof or the policy after observing the results requires a
separate comparison. No private answer or held row may select a grammar.


The new selector panel uses seed 20261221. Prepare four blocks of 32 rules
with a signed integer comparison involving one or two arithmetic operations.
The two branches choose the state or the current item. Start at the first
or second position, allow a length in the comparison in the third block,
then start from zero in the fourth. In that last block always include zero
among the demonstrations' inputs so the hypothesis about origins can be
wrong. Require both comparison outcomes, dependence on more than a fixed
position and distinct behavior on the separate generation sample. Validate
the independent rules in the VM. Keep the earlier 16 / 96 / 96 split for
every rule with and without the intermediate trace. Use five million cells
and report all four blocks, with no selection on public solver outcomes.


## Can an independent counterexample undo a poor choice of grammar?

The 32 shifted rules lost five checked answers in the proposed restriction.
Before any feedback runs, fix all 128 selector functions (last value only).
Keep the 16 supplied examples. Draw 64 further oracle inputs with seed
20261222, alternating the ordinary and longer distributions. Exclude all
inputs already in the training and scoring panels. Validate all reference
values separately. The algorithm sees an oracle through the usual charged
queries. The two 96-input scoring panels remain private. Allow ten million
cells total, eight rounds and seven acquired examples. Compare checking a
single answer, sequential acquisition and acquisition on a disagreement.
Use the existing option to reconsider a previously consistent candidate
when a rival is refuted. Compare guarded search to both forms of the
selection policy. Record how often an acquired row actually contradicts
the observed property. A finite oracle can accept an erroneous answer.
Report all costs and shifts in checked successes and errors.


### Audit the seven public gains

Compare both selection policies with the guarded solver on all 2,974
visits. Inspect every extra checked answer against its local task
definition. The two policies each have seven. Six identifiers are common.
Two of those have the same underlying LF250 program. Evaluate the printed
terms against the original and held rows and on small complete samples.
Omit all prior inputs. Include signed inputs to the maximum tasks, which
are a change of domain for nonnegative examples. Keep the count in
`repeat` nonnegative. Test the zip on unequal and empty lengths. Include
the newly introduced public mistake in the report. This follow-up
checks known programs after examining the winners and makes no new
claim about transfer.


## Where did the selected element originate?

Two gains predicted the singleton maximum with an index as the initial
value. The task's examples were nonnegative. On signed inputs the index
can be a spurious source. A zero-step calculation also hides in some
reported gains. The update simply returns the state, so an ordinary
expression for the start would do. Test two changes separately.

* Restrict the origin of a result to actual parameters of the root
  problem still in scope. Allow an update to pass on the previous state
  and a current element when the iterated sequence is itself such a
  parameter. Keep other local variables for positions and comparisons.
* Offer the selecting grammar directly on a ground task when the example
  condition holds, including a determined subproblem under a binder.
  Race it as another ordinary route. Recheck its candidate with the
  existing evidence rule. Compare the direct search alone alongside the
  previous guarded solver and together with the first change.

Use the same solver tests, including previously unfavorable results,
and direct rule tests that do not require a fold. Distinguish admissions
and payments. The restrictive grammar remains a proposal. Do not infer
a negative result about the unrestricted bank.

### Termination of type expansion

A declared expression bound should control type construction too. In
particular the public low-level search can request a tuple constructor
by name. Unrestricted closure would manufacture arbitrarily deep types
before paying for a trial. Count at least one node per leaf and operation,
close signatures at the query bound and revisit them on cheaper
derivations. Charge prefix matching and keep interruptions distinct from
exhaustion. Unbounded callers have to use signatures with a finite depth
argument. The ordinary bank already constructs tuples separately.


### Selection without an accumulator

Draw 32 arithmetic predicates of two integer inputs with seed 20261223.
Filter degenerate or duplicate predicates on a separate generation panel.
Use each predicate in five different tasks. Return one of the tested
values, another scalar, a sequence, one of two elements of a sequence,
or a shifted number. The last can fail the condition. Supply 16 examples
in each task. Check 96 fresh with the same distribution and 96 wider.
Use a cold solver at 1.25M for every visit. No tuple of truth, output
role or family is visible to search. Pay for verification separately.
Require the reference term to pass all 208 tests before counting results.


### Rival programs in a surviving class

The direct selection test increased accepted mistakes from 26 to 53
and reduced ambiguity from 48 cases to 11. The bank keeps alternatives
for the rival check. A successful trace search returned a single program.
Test whether its equivalence classes can supply alternatives too.

Keep the surviving product and the observations from the successful
execution. Refine its components to require each of those observations,
including on later rows. Ask which completions at their minimum price
could disagree with the chosen expression on an unlabelled input.
Return competing derivations to the ordinary alternative table for final
whole-program review. Keep the existing original-row test, definition and
scope checks, prices and comparison on probes of the admitted domain.
No fabricated label can enter the fit rows. Check on small languages that
the complete refinement finds the same minimum-price observation class
as enumeration. A difference in a local answer need not change a final
answer, especially in an untaken branch. This procedure need not discover
a different trace with the same final answer, nor every way to change
several terms simultaneously.

Compare against the unchanged direct and guarded runs. Limit extra work
using the ordinary confirmation ratio and remaining budget. Distinguish
costs, successful refutations, interruptions and changes of exact verdict.
Keep the ordinary review mandatory. Try these methods on the recurrence,
selector and public controls whether or not they reduce mistakes here.


### Does a counterexample pay for losing a candidate to a rival?

Repeat the 160 tasks without recurrence with a separate pool of 64
examples per task, interleaving ordinary and wide inputs, seed 20261224.
Retain the 1.25M limit per task across up to eight rounds and seven new
examples. Compare one review, sequential acquisition and disagreement
queries. Compare guarded, direct and direct with rivals under the
confirmation ratio. Include the unhelpful shifted-number block and both
scoring panels. Test whether successful classes become a source of useful
queries and disclose how often extra examples merely postpone abstention.


## Taking a trace policy through X5

Prepare a new stream with seed 20261225 and the same exclusions as the
retry-order experiment plus its training and test populations. Use this
split only after fixing the integrated policy. Keep the reference
catalog and published criteria. Test the interaction with the empty
learner. No task name, generator, test input, reference definition or
hand-selected rule goes into the policy.

Use two orders (23873 and 29641) in paired ten-hour trials. Keep the
witness-first admission, packed graph, split accounting, acquisition
from roots and order/degree transport of the earlier complete-coverage
arm. Compare the ordinary solver with the same solver allowed to select
a grammar from input origins and investigate actual calls. Keep the
controls on the same kernel version with the same instrumentation and
strict checks. Sample whole jobs at 30B and 240B if reached, and every
hour. At least at hours one and ten score all new releases with entry
removals, the reference check, a cold comparison and a swap of this
solver option at service time. Separate changes in the trained model
from changes in how a fixed model is used. Inspect failures and
regressions. Do not redefine the gate to require a particular ablation
to win. Report the official result and the stronger question of whether
paying for continued learning was worthwhile separately.

Before using this population, use existing non-test data to check the
runtime path, state isolation, checkpoint restoration and budget
behavior. Use the earlier studies to decide which parts of the
experimental policy are stable enough to keep. Record the decision
before running on new data. Full details of the release and any
additional arms follow below.

### Fixed policy for the ten-hour trials

Use `observations`, frozen before the first training job. The manifest
SHA256 is `b33320a03b4acd8988f7657c4ecb1baea3c0016ba70834937632b661e2642e33`.
The data manifest SHA256 is
`d7d6d989ebb880af3fdd8aeb021d1e56e59e2877e1442c9b60bd2c6a46a9dd63`.
Only generator, file integrity, length and collision checks have run on
this data. The selection frame has no collisions. A 128-row diagnostic
frame finds four fingerprint matches involving two stream ids
(922 and 985) from earlier populations, none in the test groups.
Leave the generated data intact. The frame check cannot prove inequivalence.

Use the released pair of solvers in [observed.py](observed.py). `t`
disables the open trace route. `i` enables `:select`. This includes
guarded calls, a joint grammar when all observations allow selection
from root inputs, priced alternatives and rival review inside a successful
product. Omit the additional direct route because of the losses and
errors on the earlier tasks. Keep the ordinary bank available. Do not
train the linear relation or retry ranking variants in this pair. Leave
the training example acquisition policy unchanged.

The 490-job preflight on the **earlier** population used the two solver
builds `typedSearch` and `observer`, before and after instrumentation.
The latter has the same Lisp and Python code as `observations`.
Its journal showed 7,263 openings, 145 selections and 14 returns.
The learner reached the same state without meters. Switching off
`--select-inputs` mid-run was refused. After resuming with the correct
flags, both builds reproduced all 490 events and both final states agreed
up to version, instrumentation and resource measurements. The five
scoring paths were exercised on validation. Neither the new population
nor its official score was used in this choice.

Score the full service, the opposite solver at fixed model, the guarded
trace solver at fixed model, the library and four policy removals at each
eligible boundary. Include a fresh cold control at both work marks and
both endpoints. For the intermediate hours reuse the same arm's hour-one
cold prediction and verify its stability at ten hours. Include the
remaining official controls, transport removals and graph rebuild at
hours one and ten. Distinguish per-task changes on the same frozen
model, learning differences under an identical serving solver, and
differences in the two *cold* baselines. Include overhead, wrong answers,
net savings and the marginal return after hour one. The per-job and
per-visit fields beginning with `d-` are diagnostics. `d-paid` is a
subset of measured cost, `d-rival-cost` a subset of that. A trace
return in a subproblem is not a checked final answer.
## Can a failure escape the branch in which it occurred?

The description of a failed execution is currently used under one
prefix in the tree. Suppose the failed row never called one of the
unknowns decided earlier. Its answers on that row cannot be needed
to reproduce the failure. In a product grammar a stronger use of that
observation might be to skip siblings. This requires care because
different answers to a query can leave different amounts of money for
the remaining search.

Use an isolated descendant of `observer`. Keep the first valid solution,
including the assignment and price, fixed on exhaustive comparison
against ordinary traversal. Test two changes separately and together.

* Intern each question by slot and complete typed argument tuple.
  Reuse the split table for the same immutable input grammar node and
  allowance even after reaching the call by a different path. Measure
  caching descendants alone and also caching the root split. Do not
  alias holes with the same inputs, or carry anything to a new graph.
* On closing a branch, return the slots used by the refuting row.
  Resolve an exhausted query by taking the union of the reasons for
  failure and the slot it reads. If a child excludes its parent's split
  slot from its reason and kept the cheapest cost for that slot, the
  same reason can refute the whole parent. Allow the jump even if other
  children have already been tried. Do not remember that conclusion at
  a larger cost limit.

Exercise the existing direct small-grammar enumeration for one and
multiple expressions, including repeated calls, fault handling, guards,
and the two schedules of prices. Add a targeted cost trap, independent
and linked holes, satisfiable and impossible cases, different orders and
growth with arity. Count work to record supports and answer cache
queries. Include actual executions, jumps, refutations and skipped
siblings. Check for false negatives, cheaper lost fits and changed
programs **before** judging cost. A cutoff supplies no such evidence.
Report both expansion overhead and changes on earlier solver problems.
No decision about release depends on X5 evaluation queries.
## Learning the open computation from accepted programs

The backjump test raises a stronger question. Can the learner discover
several jointly useful unknowns without being told where a fold, a
condition or any other particular operation belongs?

Use only accepted programs and their task signatures as examples of
structure. Align two programs of the same signature, preserving equal
typed nodes and common binders. Turn a disagreement into a typed hole
with an explicit list of accessible variables and operations. Permit
a hole to occur more than once if the pair of disagreements and their
scope agree. Reject patterns that cannot reproduce both applications.
A learned template is a search proposal. Ground agreement licenses no
rewrite. Do not use the shape of any test program, solver verdict,
id or generator to choose a template.

For development, use the `:select` solves on the previous 1,184 generated
visits. Include all training visits in acquisition cost and keep only
programs passing both training checks. Verify reconstruction and
execution. First measure what patterns exist, their ambiguity and the
cost of using them on separate problems. Use the ordinary solver for
admission, evidence, alternative answers, budget and final verification.
Include a comparison with the very same solver and switches without
templates, at the same total budget. Test the trained proposals with
different support thresholds or orders during development. Separate
literal repetition, new combinations of previously seen pieces, and
new expressions for the slots where possible.

Prepare a new set of four generated groups with seeds 20261226 through
20261229 in the order recurrences, guards, joint, selectors. Keep these
for a frozen comparison after development. These are new draws from the
same distributions and can repeat earlier functions. Include all of
them and report sensitivity to previous functions. Distinguish a change
in the work done inside an eligible subproblem from a change in the
overall number of right and wrong answers. Compare to unrelated
problems too. Additional comparisons on existing public panels are
exploratory. Do not expose the final rows to the learner or count an
unanswered test as a generalization success.

### Two dependent proposals

The development recurrences showed a sharp drop in the existing
`:select` control. This diagnostic uses those results. The two
changes below are retrospective on that sample.

1. Separate the partial prefix argument from the general attempt to
   fill the initial value and transition. Give both to the ordinary
   step scheduler whenever the prefix argument can be made.
2. Count the prefix search and its initial-value search as a product
   against the **same** response column. Reserve a bit for the choice
   when both approaches exist. The historical fit credit could count
   observations of that column twice.

Measure each change separately and together. Also disable the prefix
argument completely. Include the default solver and `:select`. Change
the input distribution by replacing all 16 examples by the empty input
and three chains of five prefixes on the same 128 hidden functions.
Keep the 192 checks per function unchanged and exclude their inputs
when choosing chains. Count how often the true program would actually
violate its proposed prefix constraint. Check both the acquisition
panels and other public visits. Correctness of the root answer must
always be checked against the original rows. A prefix observation is
a hypothesis if the seed or step can depend on the full list.

### Controls for reuse

On the sketch development groups, the initial review could stop before
discovering even a second compatible variable. For subsequent tests
require the sketch route to finish its normal rival scan before offering
an answer. Keep that scan under the same total search share. Compare
the earlier route with this one. Also compare the leading proposal to
simple replay of all typed, alpha-normalized training answers and to
opening the same proposal with the ordinary bank's ground vocabulary.
Test it against the existing solver with prefix speculation removed
as well as the solver used for acquisition. Score the acquisition
cost from all visits, including every failed search. State which charges
are additional offline audits.

Use an offline check of duplicates. For each new problem, try every
previous program with the same signature, preserving input order. A
previous program passing the examples and both checks defines a
repeat on this sample. Report cases with matches on just the given
examples as well. For accepted completions of the leading sketch,
distinguish the same whole expression, new combinations of previously
seen expressions at their corresponding slots, and at least one new
expression at a slot. Syntax comparisons use canonical binders. No
decision during search has access to this classification.

### Fixed test for the first pattern

Freeze `sketchBank` (manifest `eba558e77f0e`) for the four draws with
seeds 20261226–29. The only development results used for this choice
were on the prior teaching panels and on the separate development
draws starting at 20261230. The selectors below have access to the
training examples and checked programs only.

The primary comparison is `grid-root` against `grid`. Both use the
ordinary `:select` solver with the prefix proposal disabled. Add
one open expression, the first by support times fixed structure, with
its learned slot vocabulary and sharing of whole questions within
that attempt. The prefix control matters because a second route could
win simply by bypassing the old ordering. Count all visits, work,
wrong answers and the changes per problem. Report the same contrast
with repeats removed and the one-time acquisition debt. A gain in
checked answers alone cannot establish a reduction in total work.

Keep `off` (original `:select`) and `root` to show dependence on
ordering. Use `grid-first` without question sharing, `grid-wide` with
the ordinary bank vocabulary, and `grid-closed` with whole programs
only. Include `grid-joint` and `grid-guarded`, two existing alternatives
for open requirements with no learned patterns. The last two are
controls for an improvement that might already be available in a
different built-in grammar. Use the same search limits as in
development. Inspect more public panels with the library present and
absent. Those public visits are retrospective. Preserve losses for
unmatched signatures as well as matches.

Do not use the results of the reserved comparison to revise this
test. Treat a subsequent change of grammar, scheduling or policy
as a new experiment.

### Supplying functions to learned operators

The first pattern study mainly recovered existing primitives. Also,
in a constructed two-function test, one extra observation resolved
a genuine ambiguity. Try the ordinary learned library as the source
of contexts. Do this without a vocabulary learned from slot fillings,
special handling for names, or deductions specific to a control
operator. The experimental version is `openCalls`. Require either
an original allowed primitive or a proof for every transitive call
against the active closure. Allow first-order function arguments.
Keep all ordinary comparisons, the alarm on invalid offers and
the check of alternative fits. Keep a quarter of remaining search
at first use as a single total cap for all placements here.

Test in the transfer views of four earlier X5 one-hour checkpoints
on the two existing panels of 384 and 300 tasks (`challenge` and
`nested`). This is a retrospective comparison. Hold the linear
consumer on. Compare `native` against `trace` with only this additional
route, then `select` against `both` with the selector search enabled
in both. Record accepted solutions, errors, all service and common
costs, per-problem transitions, visits paid, offers held and final uses.
A more expressive mechanism that spends heavily on displacing a
faster solver should remain experimental. A proof that a definition
*can* be observed is separate from evidence that its context is
worth using. Count the proposal archive and the deployed dictionary
separately.

A further test should run acquisition and later consumption in one
kernel, with checked programs containing genuinely different bodies
under a binder or missing functions in interacting positions. Separate
a learned definition from its use, analytical savings in a description
from the cost of discovery and the effort of solving new tasks. Keep
the observer out of the subsequent independent checks.

The first ten tasks with `t1901` exposed an instrumentation gap.
A placement still open when another route wins was missing from the
counts of executions and observations. Measure those per step in
`openMeasured` (`d0a152ca48a6`) for both panels. The forty initial
decisions agree across versions in setup, all three work columns,
programs, winners and verdicts. Keep the ten tasks in this retrospective
comparison.

### Choosing a compatible dictionary

After observing the pattern trials, attempt a second acquisition
on exactly the earlier 762 checked programs. Use the same structural
alignment but package disagreements as functions of local arguments
in ordinary library entries. Keep at most one observation per canonical
source term and signature for this support. Compile and check proposed
calls. Let the actual X6 description objective and disjoint-support
constraint choose a dictionary. The initial experiment with `liftOffers`
ran out of its 30M selection budget. Changing only this optimization
in `packedCalls` (`099ef9efaeb3`) permitted a full solution. Cross-check
against subset enumeration, the earlier search on smaller instances,
a separately verifiable bound on the full graph, and the codec on the
rewritten corpus. No new examples inform the choice of definition.

Use the earlier development draws (20261230–33) first. The exploratory
numbers so far suggest improved coverage and a potential increase in
wrong answers. Repeat on draws starting at 20270104, with no changes
of entries or solver. The main comparison is `full` versus `cold`,
both without any optional trace refinement in older routes.
Also compare `full` to `passive` (the same definitions through the
existing solver), `single` (only one function parameter), and `multi`
(only entries with several function parameters). Repeat the five
with `:select` enabled. Keep the prefix repair. Every solve gets
5M cells. Compare the total including review, changes in checked
success and wrong answers, and cost on common successes. Report
the same contrasts on tasks where no earlier whole program passes
both checks. The separate overlap audit cannot choose a route or
remove a case from the main result. Preserve one-time extraction and
task acquisition. These paired draws come from the same generators.
A different population will be required for claims of generality.

A harness check on the second draws initially required every winning
route to supply a returned program. Two interrupted reviews
(`extra/last/27` and `recurrences/last/119` under `select-full`)
exposed this error. A winner can be provisional. Inspect the held
candidate, require that the solver has withheld it, and count only
returned programs as uses. Preserve the original prefix hashes.
Repeat from the start with unchanged solver, cap, library and examples.
Also show the contrast omitting both tasks. This correction affects
observation and analysis only.

### Can other call traces distinguish equal-price programs?

Under `traceReview` continue after the first consistent tuple of
callback bodies. Keep pending products, split the winning product
at its first observable difference from the successful trace, and
search at the same price. Check alternatives on the original task.
Compare to the earlier review within the same trace on both main
methods above, with identical libraries. `branch` permits an incomplete
additional review on exhaustion of its local allowance. `complete`
withholds this route's offer on such an interruption. Neither proves
uniqueness. The same rival limit applies. Measure wrong answers
removed and introduced, changes in successes and work, interrupted
reviews and number of alternatives actually found. Start on development.

### Finite questions to the generators of the binding trials

Use the same 20270104–07 tasks after examining the results above.
This is a follow-up on a known distribution with the same hidden
tests. Give the generator independent inputs for a finite oracle.
Make 32 new rows per task, random lengths 2 to 10 and component
values from −9 to 9, excluding the inputs of all three existing
frames. Generate only defined rows, report rejected draws, and
do not give the solver any ground truth code, group, ID or size.
No oracle is available to ARC. These experiments assume a teacher
can generate the examples. Charge checking a candidate against
the teacher. Exclude the cost of preparing the oracle tables,
as in the earlier finite-oracle experiment.

Keep `:select`. Compare the empty library, learned open definitions
and the extra trace review (`:branch`). For each compare a single
attempt followed by oracle veto, asking for the next label, asking
for a counterexample, and asking for several if the proposed program
passes but competitors do not. Allow retention of a fit in the
latter three. Include a baseline with the first seven labels given
before one search. Check it against the same oracle. All methods
share a total cap of 5M including internal checks and finite questions.
Give at most seven additional examples in at most eight searches.
Report checked success, errors despite agreement on the finite set,
vetoes, work including failures and extra label count, and compare
with the original no-oracle runs, whose internal review was outside
the search cap. No gate thresholds depend on this result.

A failed assertion in the first question trial exposed a kernel
defect on `pairs/call/87`. After the first counterexample the
solver dropped it as an exception and the wrapper inferred that
the data conflicted. The reduced reproduction has one scalar input,
16 identity rows, one conflicting *prediction* at a new input, and
size limit two. Use `traceExact` for all 17,760 decisions. It
differs from `traceReview` only in `validation.lisp`. Keep the
complete old observations and reproduce the interrupted shard for
diagnosis. Include the task in the primary analysis. The result is
exploratory.

## Putting argument learning and consumption on one agenda

This is an additional X5 experiment following the measured open
calls, the exact-refinement defect and the first trials of the
search for different traces. Preserve the original catalog, scoring
and recovery checklist. Change the stream, validation and transfer
distribution. Four outer operations take one sequence. Generate
a typed arithmetic or conditional expression for the body of a fold,
scan, indexed transformation or filter of positions. Include
dependence on state, index or ambient sequence. Generate a fixed
population before learning. Use one fingerprint across the streams
and exclude direct single-sequence catalog operations. A quarter
of transfer tasks should have a separate pre-transformation of the
sequence. Do not supply its output. This tests changes of context.
Inputs always have at least two elements. Canonical names, recipes
and fingerprints are generation or reporting metadata only.

Use the full 61 catalog tasks, 2,000 generated stream questions,
192 validation tasks, 128 transfer tasks and the corresponding
128 extrapolations in length and magnitude. Draw the final
distribution first. Keep the three independent roles of the
validation panel, fixed recovery examples and separate retention
test. Search gets 32 demonstrations on generated tasks and the
training agenda gets 64 extra oracle rows and 200 checks. Final
service gets only the 32 demonstrations. Score on 200 further
examples. Check generated truth separately, including VM replay
on the relevant inputs. Publish counts by operator and by whether
there was an additional transformation.

The new treatment is a two-by-two comparison. `n` uses neither
new capability. `o` opens calls already available in ordinary
search and attempts the extended trace review. `l` can learn
definitions by alignment in the abstraction job. `f` can do both.
All four retain the other existing mechanisms for making and
using definitions. Use the same two orders (31981, 36913),
transport, packed and staged composition, root acquisition,
general-first placement and input selection in every cell.
Use the exact finite-refinement repair throughout. Leave the
linear consumer and retry ranking off. Nominate on the most
recent cohort of up to 80 accepted solutions. Charge a separate
25M limit for joint extraction and packing. Preserve measured
admission and retirement, unchanged validation decisions and the
vocabulary and policy learning of the ordinary agenda.

Use 5M acquisition and service limits, 1M admission trials,
panel and batch size 24. Carry all eight runs through ten hours,
keeping ordinary hourly, 30B and 240B releases. Compare early
to late and pair the four treatments at common work marks when
reached. Include cold and full, consumer switched on or off on
the frozen dictionary, library without guidance, trained guidance
ablations, and deletion of each deployed name at the endpoints.
Record acquisition, storage and service separately. Report program
mistakes, changes on individual tasks, common and total work, and
the archive, deployment and actual use of open definitions.
A successful integrated result would require gains after charging
learning on measured demand, improvement of later releases, and
robustness across orders. Catalog recovery, a shorter code or
better service in one direction alone is weaker evidence. Neither
task construction nor gate code may use the results to decide
which arm to favor.

### Restart of the argument experiment

I checked the size change to the Python scorer before scoring
the factorial. A six-task smoke test passed at three pairs. A
mismatched declaration of 240 pairs rejected the 128-pair data.
The change did not alter any of the eight training fingerprints.
Before the first 30B boundary, one training job halted at a
refused offer. Replaying the job showed the higher-order placement
route had read an original input hidden by a scalar chart.
I stopped all seven peers. No release scores from those runs
are used. The correction allows application arguments to be
drawn from the coordinates of the current problem, including
compound expressions. It preserves both the acceptance
check and the search for higher-order arguments. Restart all
eight runs empty on `quotientCalls` with the same design, orders
and population. Training case 1180 was seen in debugging.
No transfer or shift case from this study contributed to the repair.

### Clarification of the acquisition budget

The 5M limit in the argument study applies to the initial
stream visit and to service. Training keeps the existing
`agenda-stage-budget` schedule. An unsolved task can receive
20M, 80M and eventually 250M on a retry. The budget covers
search within the job. Its accounting also includes verification,
questions to the teacher and other costs. The reports check all
first visits, and compare the same journals at equal work.
No training settings changed.

### Separate admission check for open operations

Use two additional development orders, 45247 and 50417, on the
same stream with both switches enabled and 1,600 agenda jobs.
Do not score either model on transfer or shift. Freeze each
model's deployed views and inspect all operations first introduced
by the new argument learner. Count which entered a joint proposal
panel and which appeared in a checked call on it. Then price the
addition of each to the frozen general scope by itself, including
dependencies. This asks a different question from replaying the
historical campaign, since its incumbent can be different. Compare
the aggregate offer of all alignments with the incumbent as well.
Do the same for a sample of the other higher-order definitions,
in order of registration up to the same count. Use the 64 module
validation tasks with all decisions priced in full at 1M and
5M. Keep the original utility test including every rank loss.
Price with and without the new consumer. Keep tests separate from
the ten-hour measurement. These panels have already been used by
the learner. A positive difference on them can only license
further testing.

### Retaining failed calls through counterexample rounds

Use the [same programs, dictionary and finite teachers](README.md)
as `qoSecond`. Keep 16 given rows, 32 oracle rows, at most seven
additional examples, up to eight searches and a 5M-cell inclusive
limit. Keep targeted counterexamples and the earlier ability to
reconsider successful fits while varying what can be reused from
failures. Each alternative starts from a fresh kernel per problem.
Measure cold, learned definitions with same-trace review, and
learned definitions with extra review. In each condition measure
no inherited refutations, the rejecting tests, the tests with
completed cost levels, and those plus cached graph partitions.
Retain only within one teacher session and use each set of
observations at most once in the immediately following round.
An incomplete sweep cannot certify that a cost level was exhausted.
The work account includes indexing, correspondence checks and
bookkeeping. Measure search costs, CPU time and allocated bytes
including misses and oracle checks. Report verdict changes,
especially extra errors. Count common successes separately.
Do not treat lower discovery costs as lower service costs.

During implementation I used the first shard of eight on the
selector cases (32 decisions from 16 generator IDs, one in each
input regime). Those observations motivated separate counters
for actual skipped levels and for matches on problems with
closures. Include those decisions in the replication and also
report results with them excluded. This is a reanalysis of known
development tasks. Transfer needs an independent evaluation.

### A control for an unusable name

In both development orders an operation asking for two distinct
sequences passed individual utility checks at 5M despite having no
checked calls. Run the following diagnostic on the same module
panels. Keep the deployment fixed. Offer each such operation with
normal higher-order placements, with joint calls as well, and with
both kinds of route disabled. None of the incumbents has a function
argument. Also try a manufactured definition requiring four distinct
sequences and one with a result type absent from the root goals.
Verify all task signatures. Compare paired verdicts and costs. The
manufactured functions are negative controls and cannot enter any
learning, release or benchmark.

### When a definition changes the timing of the position search

In a trace with all higher-order routes disabled the cost of the next
tabulation step changes at cumulative work 53,116 on validation item
46 in order 45247. `library-has-seq-ops-p` asks about the signatures
of in-scope definitions without checking whether those operations
exist in the bank used to compute an element. A definition that
cannot be applied in this bank can delay the position search to
12,000,000 cells of element work. The original inactive control uses
this code. Reversing the order and repeating both solves produces
the same difference.

On the same fixed states compare two changes. Keep the delay only for
instantiated sequence operations in the element bank. Separately,
remove the dependence on library membership altogether, keeping the
existing readiness rule after ordinary enumeration through size three
when sequence inputs are present. Neither variant uses panel outcomes
during search. In addition check type feasibility for the two
routes that place functions at supplied arguments, including
multiplicities and the case of no data arguments. A transformation
of one argument is allowed only after a direct placement.

Use the same panel with individual and joint scopes. Evaluate schedule
cost, checked use, gains and regressions including outright mistakes.
Use the unplaceable definitions to test the causal mechanism. This
is development. No change can be called successful merely for passing
more trials on the two known panels. Check the fixed regression tests
and compare on tasks outside those panels before deciding what to ship.
Do not resume any learner with an altered fingerprint.


### Another draw of counterexamples

On the first 1,184 cases, retaining the actual graph gives six
additional checked decisions in both learned-library arms, with
no additional errors. In the joint solver it also makes 833
individual decisions more expensive. The independent grammar
enumeration checks minimum prices. It cannot establish improvement
in held-out predictions under a resource limit. Keep the solver,
library, method order, row counts and 5M allowance fixed. Generate
a new draw from the same four families starting with seed 20270317
and oracle seed 20270324. Do not pool this draw with the previous
one. Report the same deltas including all losses, CPU and allocations.
Use a separate exact teacher-expression overlap check. Repeated
teacher expressions with new rows test data variation only. Distinct
expressions can still be extensionally equivalent.


### Exposing the position search to a new panel

Use all eight first 30B checkpoints of the harder X5 experiment.
Keep the active dictionaries and the option for joint calls fixed.
Use passive service at the same two limits as the single-name
comparisons. Give all variants the same new set of 192 problems
from the functions generator, seed 20270301, validation split.
Use none of its transfer rows. Test the size-three timing rule,
the element-bank production rule and the size-three rule plus
the type check for function placements. Also report how many
decisions change on the transition between the latter two
variants. The panel is independent of the module cases in both
development runs. It is an intervention on service, with no
additional training or learned policy. It reuses generator
structure and can repeat expressions. It cannot establish X5.


### Can a result rule out every implementation of an argument?

In the placement study the combination of learned arguments and
joint calling finds new answers but spends enough on losing calls
to lose other cases under the 1M cap. Try to reject impossible
calls before constructing grammars for their function bodies.
Use the part of a result implied by the current checked definition
and actual data arguments. Examples include the length of a scan,
the support and order of selected positions and the initial value
of a reduction over an empty collection. Require original operator
identities and the current implementation. A missing premise,
a fault whose effect is uncertain, or exhaustion of working space
cannot certify a cut.

Apply this to the direct joint caller only. Keep the price for the
number of original opportunities, including rejected placements.
Charge the proof work to the joint caller. Check small programs by
enumerating concrete completions, including a callback that changes
a length, branches that ignore an argument, and a changed definition.
Then use the same fixed-state development comparisons and separate
calls avoided from overall changes to paid work and verdicts. The two
module panels are known cases. Treat the extra 192 as development
from the point of observing the schedule comparisons. Require
independent measurements for transfer.


### Return to the original placement decision

The 1,600-job release can hide or create an opportunity that did
not exist earlier. Replay the two development orders from empty
state with the training kernel, up to the last campaign containing
an inferred argument. Require agreement on every recorded job,
except for time and machine memory fields. Freeze the agenda just
after each such wide trial, before any decision on the nominated
groups. Check the incumbent, the original wide general placement,
all newly inferred arguments from the campaign together, and each
alone on the same incumbent. Repeat using the revised schedule alone
and then with output projections. Verify the original incumbent,
wide outcomes and groups against their journal. Reprice at the
training limit of 1M and at 5M. Record uses in the wide trial and in
isolation and whether the addition improves utility at this boundary.
Do not alter the actual trajectory or treat a proposal as admitted.


### The price of searching over positions

In the 192-case sample, moving position maps ahead of the next
element step after size three cost some solves. A new wrong answer
appeared across multiple dictionaries. Compare three more controls
on that same development sample with the placement check fixed.
Turn off position maps, or treat them as competing with the next
element step. For competition, quote either the existing 50,000-cell
estimate or the amount reserved for the map search, a third of
the remaining outer allowance up to the existing 1M ceiling. The
cheaper option determines both the quote and the next step. Keep
the map available if the element search closes unsuccessfully.
No per-task choice. Compare on a new draw before concluding that
a change transfers. In addition to sequences, check existing
position tests and the public suite. A policy that defers the
operation indefinitely could look good on problems requiring only
simple elements.


Independently exercise the policy on deliberately map-friendly
tasks. Include a recurrence with no sequence input, the same family
with the clock supplied by the length of a sequence, and mirrors
and pointwise calculations with a sequence input. Give each method
the same ordinary inputs and an unplaceable higher-order operation
as a counterfactual intervention. Require an accounting of whether
the map procedure was even invoked. Keep the phase-two tests unchanged.


### How much work can an attempt to find a position map consume?

The interference trial reported 334,139 cells inside the map step
after 30 cells of a 1M allowance. The internal limit was at most
333,333. Check the maximum in every attempt at the actual argument
to the procedure. The old procedure tests what is left *between*
some increments. A recursive step or a batch can run past the
intended end. The outer solve remains bounded. Test enclosing each
attempt in a nested ledger limit, allowing verified results already
accepted and giving the rest back to the normal solver after
interruption. Preserve the ceiling and fraction. First apply this
to the local eligibility policy that agrees with the original
no-library behavior on the forty map comparisons. Also test it
on the competing 50,000-cell estimate. The competing full-reserve
quote missed the existing mirror example and delayed or lost other
answers. Exclude that option. Check cost, abstentions, refusals,
extra accepted errors and controls. Require independent observations
on another draw of function problems.


### One quotient shared by the choice of inputs and the element search

The hard internal allowance lost one mirror answer at 1M. A
position map and a chart that tries to explain a sequence element
both see the same wanted column, in the same order of positions.
If positions i and j demand different values, no explanation using
only a column on which they agree can work. Share these witnesses
on the element problem. Preserve the separate fallback search for
an expression on out-of-bounds positions. A pair with an undefined
address may be separated by that expression. Only an in-bounds
collision can refute both forms early.

Check the alternative against the original sufficiency and
compression tests on small columns, including a change in the
source and an unknown pad. Disable the extra sharing first without
moving any deadlines. Compare full search both ways and require
residual map overspend to stay at zero. Report the number of
actual prior-pair hits. Column construction and VM costs are
different operations. A shorter bill for checking a dependency
does not by itself imply cheaper construction. Keep the external
and map-friendly comparisons separate.


The shared conflicts by themselves lowered the work account
but did not recover the 24-row mirror. Its earlier solution
used a compound address that acts like identity in bounds and
strays farther outside the source on the rest. The search
excluded every address of size one. A single input coordinate
can already be a meaningful partial map between spaces, even
when it does nothing as a total endomorphism. Try admitting
all integer coordinates, including constants, for this operation
with the old dependency check and with the shared one. Keep all
the ordinary support tests and the hard limit. Check that the cost
of these additional placements does not absorb the savings on
the independent sample. In particular, an uninformative constant
on one row can still be an address that works in other rows.


Simply including the input coordinates lost a second 1M case.
Tracing the mirror in a disposable process showed that enumeration
spent the entire 200,000-cell coordinate allowance before trying
even the supplied position. The resulting question needed 69,865
cells and was interrupted after 69,002. Interleave coordinate
growth with use. Visit each new column once at the price that
exposed it. Keep the cumulative coordinate allowance and size bound.
The search for recurrences over the output still needs all available
stride candidates. Compare both with and without the sharing of
conflicts, then repeat outside these deliberately chosen cases.


### Same question, different outer programs

Interleaving recovers the ordinary mirror. A negated mirror now
asks the very same 27-row question twice. The first attempt spends
150,000 cells and the next 48,751. The extra work displaces a
different use of the positions. Treat all maps that need a
particular padding subproblem as consumers of one search job.
The combined search still presents distinct full programs for
checking. A failed job has no meaning as a refutation. It shares
only a scheduling decision inside one map attempt at one element
goal. No subsequent attempt, larger allowance, sibling, or
refinement can see its result. Charge for the mask and its lookup.

Check a range of partial address maps requiring a shared question
and distinct ones. Verify that a miss does not escape its job,
and measure the impact with and without sharing observed row
conflicts. Use the same 192 examples for development. Select one
procedure for independent comparison to the original kernel and
to the bounded method with just the local eligibility change.


### An additional chance to nominate a call

At the original seven placement decisions, none of the twelve
inferred names was nominated even by the solver with output
projections. Three met the use and gain requirements alone at
1M. Give any name that competes in only one view a second way
to earn a vote. This is an option for paired admission. After
the existing groups, consider each such proposal absent from
all its view's checked groups singly against the then current
incumbent. Include its dependencies. Require the name itself
to be called in a checked answer on the module panel and the
ordinary utility criterion. A rejection can stop on an adverse
row. Final ablation, retirement and validation partitions stay
the same. No selection by name, origin, benchmark, or whether
the new abstraction procedure produced the definition.

Charge for finding these probes and producing the use information.
In particular a cached vector of scalar prices cannot answer a
question about calls. Preserve the queue in the checkpoint. Check
that the procedure both admits and rejects candidates, that an
unused name cannot pass in this way, and that a resumed vote visits
the same name with the same charges. Compare original and extra
nomination on the same corrected kernel. Keep changes of dictionary
and changes of service separately visible.


### Independent check of the position and argument changes together

The one-question treatment, `padMaps`, restored the 36 original
checked decisions in the deliberately map-friendly tests under the
hard budget, made no errors and spent fewer cells. Use it for the
next comparison, before scoring any more examples. Admit or
reject the design as a whole. Test two additional function draws
with seeds 20270412 and 20270419, each generated with `--stream 0`.
Use the 192 validation examples in each. Leave the transfer files
unopened. Compare the eight fixed 30B dictionaries under the
original solver, local eligibility with a hard ceiling, the
selected schedule with and without conflict sharing, and that
schedule with the output projections. All have the same 1M and
5M caps. Separate budget effects and pair by task, including misses.
In addition to ordinary totals, remove teacher expressions already
used in the original training or validation and the development
draw. Treat multiple models serving the same input as repeated
observations. The new admission method is a different intervention
requiring new training. This study never votes on a definition.


### Admission pilot with the repaired solver

Repeat orders 45247 and 50417 for 1,600 jobs with general-first
and probe-unseen admission. Enable both learning and joint use
of function arguments. Use the `probes` manifest throughout.
Save the jobs reaching 4B and 10B cells as matched work controls.
In addition, interrupt the second treatment on 45247 after job
80 and resume through job 120. Compare with the first 120 jobs
of the uninterrupted run, except for runtime and memory counters.
Inspect the names actually generated, tried and admitted. Compare
the additional cost and the counterfactual service of the resulting
libraries. These are pilot orders with known module panels.
Reserve the longer integration test for unseen examples and orders.


For this pilot use all 256 scored decisions from the earlier function
population at each boundary. Compare cold, the unmodified release,
the library without learned guidance, and separate removals of joint
calls, policies and vocabulary. Try one removal per deployed name at
job 1,600. A work boundary is the first job at or beyond its mark.
An admission in progress does not count until the dictionary changes.
Charge setup once per batch and keep the two 128-question sets visible
separately. Inspect the jobs in the admission path as well as the
checked programs that actually used a name. An incomplete trial can
argue against admission. Its apparent price difference is meaningless
as a measurement of what the complete panel would have cost.


## Does a wider vote improve a later dictionary?

Repeat the ten-hour function experiment on an independent and more
selective sample. Freeze the procedure with the scheduling, output
and meter changes before inspecting this population. Use the main
function generator with seed 20270428. In addition to its ordinary
checks for duplicates within the experiment, exclude the earlier
2,320 function teachers and the 576 validation teachers of the
three position experiments. Replay the original draw numbers to
recover each expression, check the printed form, and run it on the
new fingerprint panel. Reject collisions on these new probes also.
A previous expression overflowing the generator's limit on a new
probe could not pass the new test. The fixed catalog remains as
before. Report this deliberate exclusion of familiar operations.
A finite fingerprint leaves room for other kinds of overlap.

Use the empty learner in orders 55103 and 58153. Hold joint calls,
input selection, the split dictionary, root-first acquisition,
packed representations and transport fixed. Compare general-first
admission with probe-unseen, crossed with inferring function
arguments. Use `g` and `p` without inference, `a` and `b` with it,
respectively. Allow both admission procedures to use other sources
of higher-order operations. Use the earlier two work marks of 30B
and 240B and every hourly checkpoint. For a work mark use the
first finished job meeting or exceeding it and report overshoot.
Use the same scores and removals as in the previous integrated
experiment, with `no-calls` as the service intervention in all
four treatments. Score each arm once on the two input laws and
charge for the release separately. No service data will be
available to the agenda.

Primary comparisons are the admission differences `p−g` and `b−a`
and the inference differences `a−g` and `b−p` at hours one and ten.
Look for changes of checked answers, wrong answers and total paid
work on all 256 decisions. Keep within-expression comparisons
paired. A benefit in one order that reverses in the other, extra
errors or a gain paid for by additional work warrants reporting
the tradeoff. Compare one and ten hours for each learner. Look at
the full cost of training as well as what more than one future
batch would pay. Count gains with and without checked uses of
the affected names and use the removal of each active name at
both endpoints to test dependence. Separate budget displacement,
choices of other definitions, and successful direct calls wherever
the interventions permit. In particular, a gain in training with
inference enabled could occur without any direct use at service.


## Reusing the checked calls of an admission trial

The vote pilot had spent 1.267 billion of its first four billion
cells on isolated proposals in order 45247. The same staged search
is often repeated, especially when the first bank has not changed.
Test whether the earlier equivalence on a fixed panel can carry
an additional observation. Reuse the complete set of operators
in a checked answer when it was observed. An ordinary scalar
price is enough for a miss, a wrong answer, or a comparison with
no need to see the calls. It cannot identify the operations of a
checked program. Preserve the scoped key, early-stop rule and
rotation of the panel. Do not cache or export executable terms.

Compare the two nomination policies in both orders at exactly
1,600 jobs with the same code as the pilot apart from this reuse.
The separate ownership of counters is already fixed in the
overnight `probedCalls` study, whose source and agenda remain
unchanged. Verify every assignment, group, vote, price and list
of calls used to decide a vote. Also check the final definitions,
solution and policy state. Work, timing, diagnostic counters and
the cache itself may differ. Separately check interrupting a
campaign. Report total training and trial savings alongside counts
of replays that actually supplied calls. Do not count those as
new successful uses.


## How much of a counterexample is necessary?

When a failed execution evaluates a function many times, the current
conflict keeps enough replies to reproduce the whole execution. If
the required output fixes intermediate values, fewer replies might
suffice to refute every completion in an equivalence class. Test
that claim in the joint call search. Use the checked executable of
a library entry, a root equality to ground data and a constructor
whose required output determines each step's answer. A tabulation
fixes each value, a scan fixes each accumulator, and a sequence of
positions fixes each membership decision. Inputs to the iteration
and any initial state must be independent of the missing functions.
Keep control flow and caught faults within a step. Exclude a
reduction returning only its last value, recovery around the whole
constructor, and unknown operands.

Compare the unchanged search, stopping at a disagreeing step with
the prefix retained, and retaining only the replies of that step.
If earlier answers were different, the desired output has already
been lost. If they were the required ones, the next input to this
step is forced. Re-execute every winning substitution without any
of these shortcuts. Neither reaching the fuel bound nor exhausting
the work allowance gives evidence of impossibility.

Check the conflict against all members of finite grammars, including
multi-argument and repeated calls, branches, faults, invalid target
positions, empty inputs and unsupported bodies. Examine changes to
the number of leaf candidates actually executed and to the work
of partitioning. Compare using the same closure grammars, fixed
libraries and budgets on real questions. The first two pilot orders
and the prior function draws are development data. Keep the ongoing
ten-hour runs unchanged. Reserve a separate draw for any claim about
new problems. A lower charge on the call route by itself will not
justify changing the default.


### Two draws of missing function problems

Measure `ordinary`, `prefix` and `slice` at both 1M and 5M cells.
Use the active dictionaries saved at 4B and 10B, for both admission
rules and both pilot orders, with the same passive search settings.
The nominal sample sizes include repeated appearances of a question
under different models. Save the alternatives on each question
along with the aggregate. In addition to development validation
20270301, use validation 20270513 with no training stream and
exclude the expressions from the four earlier draws using the same
procedure as for 20270428. Keep each release and each policy
frozen for both comparisons. The training populations of the pilot
and the admission test differ. This is a test of service on the
pilot dictionaries, independent of the ongoing training comparison.


### Remove a learned call at its first active release

An hour-two dictionary has a definition from function-argument
learning, with six checked uses. The endpoint design removes all
names at hours one and ten. It can miss the effects of a name which
appears in between and later retires. For each learner in the
function and admission populations, take *every* such definition
(`lifted` in the inventory) at its first active hourly checkpoint.
Omit it with its dependents by the ordinary scorer. Reuse the
existing ablation for either endpoint. Keep joint search and the
rest of the release fixed. Count successful, wrong and unused
calls and report the effect of replacing the removal by the full
release, on both sets of questions, including the changes on
questions without a direct call. Include the cost of rebuilding
the omitted dictionary's vocabulary separately. This test concerns
the first observed release of each name, without any selection by
frequency or success. It is a follow-up to the tally of calls.


### Can one failure also decide a different branch?

The first comparisons with a shorter conflict point to an effect of
the order in which the search partitions programs. An earlier correct
reply can be useful if the next split partitions on that reply.
Instead of retaining just the failing step, retain the prefix and
attach a requirement to the last question it introduced. The new
hypothesis is that the test can discharge *other* answers to that
question with no further program decoding. Re-evaluate the necessary
step on its forced inputs, substituting only the replies fixed by
the path and the new branch. If this determines a mismatch, close
that branch. A new query outside these replies, or a cutoff, cannot
justify closure. Never let the predicate eliminate an alternative
solely because it did not occur on the original execution. Compare
against whole-prefix stopping with identical dictionaries and
budgets. Use the development draw only to decide which variant to
carry forward. Reserve a further draw before measuring the selected
change. The two earlier draws inform this design.


### Test the integrated check on fresh questions

The additional test on other replies saved work at both budgets
on 20270301. In 3,072 decisions against stopping at the first
mismatch, five more decisions passed and none changed to a miss
or a mistake. Use the predicate as the default within joint
function search. Keep joint search itself opt-in. The source
under test shares the definition check with output projection,
has a separate module for these obligations, and includes the
repairs to price reuse and the rival counters. In the `compulsory`
tree compare the three options `ordinary`, `prefix` and
`predicate` on the next draw 20270526, under both budgets.
Repeat the exclusions of 20270513, also excluding its validation
teachers. No performance threshold or filter based on checks enters
the solver.

Separately, apply the integrated search to the actual releases at
job 1,600 of both pilot orders. Repeat full, library without other
guidance, no joint search and one removal of every active name.
Report effects on all questions and identify the subset using any
name from an additional vote. The comparison is a test of service
on known data and unchanged training states. Require the no-joint
control to reproduce its original answers and charges exactly.


## Repeat the three-pass comparison with the integrated kernel

Use the catalog, 384 shallow compositions and 240 paired deeper
ones of the original three-pass study. This is development evidence.
Repeat both orders 1877 and 6217 with two settings from the function
experiment. `n` uses the packed witness bank, staged search, general
groups first, root acquisition, transport and selective observation.
`f` additionally infers missing functions and opens joint calls with
the integrated step checks. Freeze this point of development before
seeing any new scores for the curriculum. For both settings and both
orders train from empty, drain pass one including its decisions and
repeat for pass two. Preserve the standard passive and active
comparisons from section 4.6 of the coarsening document. At pass one compare
cold, library, wake and full service. At pass two include the changes
from removing theory, scope guards, policy or vocabulary individually.
Also report swapping joint search, disabling observation refinement
and switching linear relations on at service. Training never reads
judges, recipes or scores from the third pass.

Pass only if full after pass two has at least 20% more checked answers,
at least a 1.5 ratio in total search work on common checked answers,
and no more mistakes, independently against passive (pass one with
newly constructed wake tables) and active (pass two with guidance
removed). Keep an inactive control visible. Include training and
validation costs, disagreements and changes of coverage even on
failure. This does not establish a fresh result or justify modifying
the test. Any subsequent claim should use fresh compositions, with
earlier expressions excluded, and independently distinguish the
change to the learner from a change to its service.


## What survives a counterexample to the preferred program?

Question 123 on draw 20270526 left two membership rules in two
different orders. Previously the solver reconsidered an earlier
candidate only when the entire finite teacher agreed with it and
refuted its rival. Test the converse. When the preferred program
is refuted, keep its rivals as possible hypotheses for the next
search. Consider the first one agreeing with the rows actually
purchased. Never accept a program on that evidence. Apply the
current scope, all examples, ordinary rival review, evidence
threshold and full teacher check as usual. Charge for this choice.
Keep the old route for those who ask only for prior agreement.

Freeze all four pilot states at 10B. Serve the same 192 validation
questions per dictionary on 20270526 as in the step comparison.
This is development evidence. Use 32 demonstrations, 64 disjoint
oracle rows from the ordinary distribution (random stream
`20270526/<key>/teacher-20270601`) and the original 200 separate
checks. Replay the new rows in the VM. The query procedure can see
only its oracle and the current task. At most eight searches and
seven new labels per case, all within 5M including the oracle and
verification. Score only ordinary accepted solutions consistent
with the entire oracle. Treat coverage, errors and savings on common
successes separately. Record how many teacher labels were actually
used. Keep application to exact tasks distinct from the original
trial allowing residuals.

Compare one veto, sequential new examples, targeted counterexamples,
and targeted with earlier failures and compatible graphs kept. Use
the graph condition with and without reconsideration of the prior
candidate that agreed with the oracle, and with the new choice among
survivors. Use exactly the same passive settings and active names
as in the earlier trial. Evaluate all questions including those
unaffected by the change. Compare benefits of selecting evidence
at the same budget, of storing negative evidence, and of storing
positive alternatives. Examine the motivating example independently
of the totals. Check whether a second draw supports any gain.

### Another population of finite teachers

Use sequence draw 20270616 after excluding the validation expressions
from 20270526 as well as all the exclusions from that draw. Use
all 192 questions at 5M with the same six controls, four frozen
states and teacher protocol. Keep the solver version fixed. Treat
each question as one teacher and retain the within-teacher pairing.
This choice follows the example of task 123 and precedes the aggregate
comparison on 20270526. Count the distinct teachers on which *any*
reconsideration of alternatives changes a verdict or saves work.
An improvement on the motivating task alone would be insufficient
to change a default.

## Will failure of a general requirement also survive a changed answer?

The constructor improvement on 20270526 reached no final-value
reductions. Knowing the result of a reduction usually leaves its
earlier state undetermined. Instead ask what follows from the
replies known on the path of the decision tree. Attach the actual
failed Boolean context, its row and formal arguments to the last
new question of a failed path if it has no cheaper step test.
With a different reply available, replay the *context* on that row
by lookup in the partial path. Stop on the first unknown reply.
Do this only where the checked, pure grammar already authorizes
joint demand refinement. A final false result or an uncaught fault
closes the whole class. A fuel limit proves nothing. A true result
cannot establish a solution. The original VM must still check it.

Test three rules before changing the kernel. Keep the original
step tests only. Reuse the failed row just for rejection. Finally,
where replay encounters a new question, split the class by its
replies before decoding another candidate. Charge all traversal,
questions and lookup work, including interrupted tests. Measure
closed classes, candidate decodes, actual cost and achieved coverage
at fixed caps. Compare against explicit enumeration on finite
grammars, including recovery from faults, repeated observations,
two slots, literal functions and changing control flow. Verify
invalidation and interruption on retained graphs. Use the existing
recurrences and paired functions as development workloads. Inspect
both visible trajectories and final results. If useful, test the
intervention with whole solvers and new questions before recommending
it. A new split may change the first term or its rivals under a cap.


### Before allocating the edges

On the first 544 development tasks, replay halved candidate tests
but only saved 1.04M of 521.78M search cells. Several expensive
decisions reached the same cutoff with fewer tests. Ask whether we
can apply the very same criterion earlier. At the outermost split of
one requirement, classify a value the first time it is emitted.
A response that is already excluded by the decision tree does not
need any incoming edges. Still evaluate every applicable production
and charge traversal, evaluation, classification and all retained
links. Intern one decision per distinct resulting value. Never
filter a child or the contents of a shared partition memo. Those
values may have entirely different uses, including fault recovery.
Preserve the order among surviving classes. Keep alternatives for
rival review. A cutoff must never publish a partially built success.

Repeat the three policies and all the language checks. Also test
a cyclic grammar in which the rejected root value is a necessary
child. This change crosses two independent variables, retaining
less of the graph and discovering additional rejected answers.
Only the latter requires replay. Report how many classes and edges
no longer need to be stored and the effect on decisions.


### Does pruning carry to another sample and another solver?

After looking at the development draw, take two independent draws
from the same generators. Use 20270703 and 20270717 for recurrences
and the following seed each time for paired functions. Exclusion is
within each family and draw, so some generating terms may recur.
Keep all six conditions. Do not change the 5M allowance. Measure
both total solver cells and cost on common successes. Compare
outcomes *per task*, and tally program changes, including on misses.
Evaluate early storage without replay and the two changes together
against the original. A further split by itself only saved work on
a few classes in development. Keep it as a control.

Independently exercise all three early storage policies on the two
192-question finite teacher draws with the four frozen 10B models
and the `agreed` method above. Use the original settled-rival
experiment for ordinary storage. Check the replay control against
that frozen source on one draw. These are already inspected tasks.
This is about interaction with held graphs, costs of alternative
evaluation orders, and verification of actual programs in a changed
stack. A single excess error would count against changing a default.


## Can a class survive an increase in the price bound?

Before seeing the next two row draws, consider replacing the private
partition at each allowance with one growing partition per question
and source node. Compare with `rowBranch` without replay first.
For a source grammar and a fixed question, every answer attainable
at price k is also attainable later. More importantly an existing
edge between answer classes can already denote all future choices
of a more expensive spelling of a child. This gives a testable rule
for adding productions only once.

Use positive integer prices. Process a level only after all lower
levels for that partition are complete. Look at a production and
all distinct tuples of reachable child answers at that price. Compute
its result and add an edge only if the sum of the operator price and
the minimum prices of these child classes equals the new price. Where
execution skips a child the previous class without a new observation
stands for every spelling of that child, as before. Still widen **all**
needed children to the full allowance left by their siblings. Otherwise
an older parent edge can silently miss a new spelling. A reader asking
for a smaller bound must restrict both its choices of classes and
its use of the returned graph by price. Cycles decrease price. Even
in the presence of a cycle, a class already complete at a price cannot
later acquire a cheaper representative. Tie order between classes may
change.

For interruption discard the affected partition table. Do not infer
exhaustion from an incomplete level. Keep the usual restrictions for
carrying information to a new task. Charge scans, table access, tested
tuples including skipped old combinations, and each stored link. A
growth scheme can spend more looking for the change than rebuilding.
First try this in requirement search, including the paired grammar
and optional replay. Independently enumerate a cyclic language at
different prices and revisit old prices after growth. Check solves,
rivals, failures and cutoffs in the existing finite language tests.
Price the whole solver on the development draw before any decision
to continue. Do not assume prices in the ordinary witness bank
obey the same conditions.


### Compare the decisions behind a successful execution

A change to growing partitions changed `last` 125 on the development
draw. On its sixteen examples two different transitions agree at
the final state. The first run picked one passing all checks. The
second picked an equal-price one failing 35. Check whether both have
the same **internal** replies. The pending alternatives of a successful
requirement can distinguish programs even where the class of programs
with identical replies cannot.

Apply the existing first-difference and pending-work comparison for
open library calls to ordinary requirements. Keep the actual initial
and transition expressions together where jointly chosen. Test every
alternative in the same requirement, check use permissions and compare
the whole reconstructed program on the original problem before using
a disagreement on a legal probe. Keep the existing time allowance for
review and record interruptions. Do not infer an alternative from
price alone. A counterexample teacher can decide some of these questions
where random legal probes can at most establish ambiguity.

Look at the observed case and then the complete development workload
at 5M in both orders of evaluation. Count withdrawn correct answers
as losses. Compare with the same amount of review unavailable as a
control if the search schedule changes. This test uses no new judge
labels during solving. Keep this comparison separate from the row
replay and pruning comparisons.


### Can a finite teacher resolve the ambiguity?

Use all 544 tasks of the development draw and the same independent
teacher generator used for lifted programs. Draw a separate set of
32 inputs per task with seed 20270731 for recurrences, the following
seed for pairs. Continue to exclude the 16 original inputs and all
192 checks and recheck teacher labels independently in the Lisp VM.
Keep the private executable teachers out of both the task files
given to the solver and the solver process. Compare both traversal
orders at 5M under targeted refinement with `:graph` and the kernel
option to reconsider a previously agreed program. Allow eight
searches, up to seven purchased labels and no residuals. Compare no
additional review, the cost control and the complete review. Keep
the veto and ordinary review distinct. There is no requirement
that a proposed disagreement ever have a witness in a finite set.
In particular a withdrawal without an informative oracle row still
counts as a miss. Record the trajectory for 125.


### Check the proposed integration on two further draws

The row comparison on the first finite teachers favored early
filtering and plain rejection by a failed requirement. The additional
branch comparison withdrew every changed decision, including three
good ones in ordinary order. Test the combination on independent
draws before deciding the default. Keep the original extraction
order. Growing partitions, asking more questions during replay, and
the price-only control stay experimental. Draw recurrences with
20270814 and 20270828 and paired questions with each seed plus one.
Panel selection and deduplication remain as for the other row draws.
The additional oracle seeds are 20270821 and 20270904, respectively,
then plus one for pairs. These dates name the random streams only.

Use the early filtering implementation with general row rejection.
For each draw compare same-trace, extra work with new alternatives
withheld, and extra work with publication, both with and without
a teacher. Reproduce the original implementation without early
filtering over the same questions. Keep the 5M cap and report all
changed verdicts. A new soundly identified ambiguity can cost a
checked answer. The comparison of total work still counts it as a
loss. Do not treat a no-change control on verdicts as a proof of
identical prices. This is a test of a change to service. Learning
that used earlier code remains identified by its original manifest.


## When a finite oracle agrees with both programs

A new question was exposed by the branch test. The teacher for
`fold` 79 could distinguish the first two rules. The accepted
program and a third rule agreed on every available teacher row
and disagreed on a generated legal input. If an oracle can label
that specific input, does the kernel already know enough to decide
what to ask? Try this as a separate capability. A dataset of
examples alone does not supply such an oracle.

Use the same finite oracle with and without an additional membership
service. Consult it only after ordinary finite review found no new
counterexample, the result was withheld for a concrete rival, and
another round is possible. Use the actual probe that exposed the
rival. Validate its types and input contract. Re-evaluate both
answers, keep VM exhaustion inconclusive, and decline if there is
no disagreement. Charge queries, checks, refusals and the complete
next search. At most seven added examples over eight searches,
5M cells overall. A response can disprove either or both candidates.
Never infer a positive label from the presence of a rival or treat
an oracle decline as an observation.

Use the three earlier 544-question panels with 32 teacher rows for
development. Allow a separate oracle process to execute a teacher
on one proposed input at a time. Only the oracle can see teacher
programs. No question, program or scoring data should be supplied
to it except its own reference, the proposed input and the allowed
work. Report overlap with any earlier judgment rows. For an estimate
free of such overlap, generate a second judge after the sessions
excluding **all** attempted queries from both policies. Compare
against the same finite teacher alone with identical search and
review. Test a teacher that declines and a blind next question
under the same labeling cap whenever a request is made. These
questions are hypotheses about observability. Report the fraction
that even get to ask one.

This study is conditional on a teacher who can answer arbitrary
membership questions. It does not apply to the ARC exercises.


### Exclusions and scoring for membership

The seed streams for the new judges are 20270911, 20270918 and
20270925 for the development, 20270814 and 20270828 panels
respectively, plus one for pairs. These are numerical seeds. Use
successive `frame`s from the same generators and their usual short
and long ranges. Freeze the sessions before generating the judge.
For each teacher take the first 96 short and 96 long inputs with
defined answers. Exclude every vector attempted by *any* policy
in *any* of these three draws, including a refused query. Also
exclude all existing inputs of this particular teacher, even the
old judgment rows. Exclude on the sequence alone, even if there was
a second argument. Record skips. The question-selection comparison
uses the same judge for all four methods. A public verdict requires
finite consistency. Review replays every published result both on
the original constraints plus the added examples and on the 32
teacher observations. Log the old 192-row result as a diagnostic.

The teacher can be partial. A fault or timeout declines the question.
The solver must pay for the attempted evaluation and receives no
label. A simulated refusal costs only the request itself and the
work leading up to it. The blind control takes the first admissible
probe from the same review, skipping observations already seen.
It can spend several labels without refuting a hypothesis. The
directed arm takes the actual probe where the hypotheses differed.
A new label is a new constraint. Each further decision requires a
new search. The experimental teacher has no hint telling it which
answer to prefer.


## Fewer observations and an explicit choice of questions

One development ambiguity survived 32 finite rows, so that in 543
of 544 cases the membership teacher could give no additional help.
Test the same policies under scarcity. Generate two more panels
using 20271002 and 20271016, plus one for pairs. Use 20271009
and 20271023 for oracle generation, 20271030 and 20271106 for
the second judges, again plus one for pairs. Retain the original
problem generator, including its tests of nontrivial behavior and
its independent old checks. Do not reject a task if its prefix is
constant or ambiguous.

Give the solver only the **first four** demonstrations, with four
finite oracle examples disjoint from them. Run finite, decline,
blind and separating probes as before, including the same work and
round limits. Also test a finite oracle with **eleven** rows, the
same first four and seven more. It can inspect any of those eleven
labels without the cost of a new query. This gives a comparison
against simply providing more observations in advance. The ordinary
seven-label limit for additions to the task remains in force.
A blind probe is generated by the same procedure as the probes
used for disagreement, and it may happen to distinguish the rules.

Only an agreement accepted under the matching visible observations
qualifies. A solver has no access to the hidden suffixes.
Retain all 16 + 32 original observations as exclusions when making
the fresh sample. Also exclude all attempted probe vectors across
these two panels. Report checked, wrong, abstentions, unresolved
rivals, questions, refusals, oracle costs and total cost for
each method. A gain under a sparse teacher will only be a claim
about these two draws and the specified information regime.


## When an index set itself must be learned

The first coordinate experiment generated axis sizes from other
axis sizes. A value calculation could read the input at one or
two addresses. There is a third possibility. The **set of positions**
can be a function of observations. One partition of the input can
supply all output lengths, the maps back to the input, and the
context needed to interpret a position. This is a direct way to
combine coarsening and search over execution structure.

Use only the original 200 development tasks of ARC-AGI-1 to
investigate what survives on the demonstrations. Keep reference
answers and even the test *inputs* out of construction and
selection. The first diagnostic is descriptive. Compare shape
dependence, repeated labels, independence of a position from
everything but its own input symbol, and sufficient tuples of
nearby readings. Look for maps induced by a partition of input
cells, including the image on each axis and its interval closure.
Use neither task IDs nor a preferred label. A repeated slice or
symbol is an observation that can be checked. The solver may not
use a hand solution or a generator of the correct outputs.

The previous ARC reserve has been reported, and is no longer a
blind split. Freeze any further transfer comparison before looking
at new reserve results. Keep it separate from the original
confirmation. Also require examples from independently generated
problems, different shapes and value alphabets. Deliver ordinary
typed programs with their actual expanded sizes. Replay them in
the VM, subject to the original solver's evidence, cost and rival
checks. Count ambiguity, wrong answers and missed reference
solutions along with the new ones.

## Compiling a request for a conditional

Of 136 same-shape ARC development tasks, three are determined by
the input symbol alone. Another ten become determined with counts of
that symbol along axes and on the whole array. Only one of these
admits a single conditional with those four readings, integer literals,
and one order or equality test. Extending the readings and testing
two-way decisions are development diagnostics. Use nothing here
to change the earlier confirmation.

Use ordinary candidate values as the arms of a conditional. If
neither fits some row, reject the proposed pair. If just one fits,
that row supplies an obligation. If both fit the row supplies no
constraint on **which** branch. The guard must still be defined.
Search for either one test or a conjunction of two oriented tests.
Both orders of the arms are allowed. This is a small instance of
equivalence modulo conflict. Among oriented tests containing all
the required positives, project to the forced negatives. An
intersection only needs to know which of those negatives would
still leak through the first test. Share the search for a second
test across identical remainders. An empty remainder settles a
single test. Match the applicable tests exactly in randomized
comparisons with an exhaustive search. Test duplicates, negative
orientations, partial guards, empty obligations, row permutation
and machine-word boundaries.

Apply the same search to the positions of a rectangular input.
Use the sets of indices defined by predicates over one varying
axis. A set can depend on another index through the value at the
current position. This makes position, counts, rank and the two
ends of a set comparable in a common representation. Keep the
unrestricted search. Any speed or soundness claim for this
competitor concerns its candidate language only. Pay for host
construction and execution. Submit ordinary DSL terms for
verification, description length and rival review. No special
primitive, task identification or lookup of a held-out example.

Use earlier public ARC **development** as an exploratory ceiling.
Evaluate learning on fresh artificial tasks as well. Include at
least rank one and rank two, permutations of labels, non-square
examples, changes of scale, values outside the ARC range and
tasks outside the proposed language. The main comparisons must
include the current solver with this facility absent, the search
for a single guard, the extra coverage of pairs, and the cost of
the exact projected search against naive comparison with the
same guard pool. Change no existing gate threshold.
### Independent prediction tasks for sets of positions

Use a pilot seed of 20271127. Freeze any variant selected on
this pilot or on the earlier ARC development split before running
the two second draws, 20271211 and 20271225. There are eight
families and three ranks. Use four parameter settings per
combination, all 96 tasks per draw. Each fitting problem has
five examples. Score agreement on 12 independent ordinary inputs
and 12 larger ones using a wider set of labels. Use a disjoint
set of unseen fillers alongside the old alphabet. Keep anchors
and the intended output alphabet available. Generate all labels
without referring to the solver. Include cases in which an
anchor happens to be absent or the initial observations are
uninformative. Do not retry these. Run the solver on anonymous
inputs before invoking a separate checker. The judge requires
agreement on every row in both checks and on every demonstration
for a checked answer. Report withheld solutions separately.

Choose a random axis and, for rank above one, a different
axis. Test frequency of the current value, the first occurrence
of each value, whether the position lies strictly inside two
occurrences of a selected symbol, whether sections meet two
sets, and a guard on position combined with a symbol. Also
test reversal, local replacement using a single adjacent cell
and retention of a variable number of positions along the first
axis. These last three families measure displaced or missing
search. On rank one the two sections use the same axis. All
inputs are positive rectangles. A selected subset may be empty.
Rank two and higher include rectangular as well as square shapes.
Give the solver only the input domain, ordinary primitives and
its existing competitor settings. Score at 5M, including misses.
Charge independent verification separately.

The task families are designed tests of the proposed representation,
so unseen inputs exercise interpolation, scale and label changes,
without demonstrating discovery of this class on an unrelated domain.
The ARC screen uses its earlier 20M protocol. Use the same narrow
language to compare reading tests with direct comparison, indexed
comparison and only a single test. Keep the original reference
solver and report every transition in verdict.
### Is a fault an alternative answer?

The pilot finds a number of programs that agree with the judge
but have a concrete rival. As in the [previous value study](grids.md#ambiguity-depends-on-the-input-space),
a common rival reads the length of a second row. This rival
can fail on legal inputs with no second row. The revised solver
has already been compared on ordinary terms. Separate two further
changes. First make a VM interruption on a contracted variant
inconclusive as it is on a stored variant. Test it with and without
a later real disagreement. Replay the earlier membership sessions.

Compare three input contracts on the same pilot. In the ordinary
mode use the original interpretation. In the second mode require
definedness of the candidate on every successful probe. In the
third, assume that the caller's stated input space is total for
the task. Check the candidate on every probe, and require two
different **defined** predictions on a probe before citing an
alternative. Still withhold if the rival supplies a different
defined answer elsewhere, even if it failed on a different row.
Never use an interruption as evidence against the rival. Keep
the original sampler down to singleton axes. Check identical
search terms and cost before review and report what the extra
checks cost. The artificial tasks have defined targets on every
positive rectangular array of the declared rank. For example,
a selection can return an empty result.

Use this distinction also when checking whether definedness is
sufficient to explain the change. The original interface and
any evaluations without an explicit totality claim must continue
to use the ordinary semantics. ARC does **not** provide a guarantee
that the particular transformation should work on every positive
rectangle. Do not use the stronger interpretation in an ARC score.

The first implementation builds every comparison before using a
guard request. In `earlySites` search for a single test first, and
order expressions by actual size. The same comparison result on
opposite forced rows excludes all three order tests at once.
In the absence of a single test try two comparisons, each with
at least one ordinary operand (the original value, a literal, an
extent or an index). This is a restriction of the two-test language.
Record only one representative of the required side after checking
that a test is constant there. Preserve all tied minimum-size
witnesses in that language. Check the complete tie sets against
direct enumeration. Keep the two pilots separate.
### Frozen second draws and ARC revisit

Use `wholeDomain` unchanged for 20271211 and 20271225.
At 5M run reference, one comparison, direct pairs and shared
pairs in each of the three review modes. The information contract
changes review only. Require the original search charge and program
to be identical across modes within each arm. Score every example.
Of special interest are rank above one, additional errors and
displaced answers on the three control families. There is no
winner selection per task. Use shared pairs as the proposed search,
with single and direct as explanatory arms. Treat differences for
the explicit total contract separately. Report the ordinary results
on equal footing.

The ARC comparison uses the same build, ordinary review, only
the rectangular domain and the original 20M limit. Repeat all
four solvers on both halves because the interruption fix may
affect the reference. The first half informed the design. The
second is a revisit of a known population. Inspect changes of
verdict, reuse, unresolved answers and missed solutions including
cases where an answer not accepted would pass. No trial in this
section may inspect the ARC evaluation set.

## Can the same separator learn where a name belongs?

Use the second hourly release of all eight runs of the function
population. This is a diagnostic on a known suite. Preliminary
inspection found identical feature profiles associated with
opposite signs of marginal utility. Many comparisons gave no
evidence either way. In this experiment keep the original
definitions, prices, order, policy, laws and active subsets.
Only the scope predicates will be refitted. Do not use the final
test problems for fitting or model selection.

First repeat every omission on the original code. Compare it with
the original checkpoint. On the newer build, measure again. Drop
cached old trials. The panel is the second block of 64 validation
tasks, disjoint from admission and from deployment checks. Use
the ordinary allowance of 1M, 24-task screen on the third block
at 1M, and subsequent tasks at 5M. Fix seed for any extra
vocabulary at the agenda seed. Disable the extra dictionary for
other purposes, including wake. Leave any previously active wake
policy alone. Keep the VM and search charges of both successes
and failures. Record training separately. The independent score
includes 128 transfer and 128 shifted tasks in each run. It is
a matched comparison with repetition.

Compare no guards, the stored guards, and five proposals each
starting with empty guards. The original solver targets signs of
summed utility at a profile, treating zero as false. The four
new proposals cross two rules with and without the extra words.
`separate` retains every nonzero measurement and `balance` takes
the sum within a profile. In both, a zero is a free row. Require
both signs and seek the least expensive Boolean program consistent
on all required rows, within signed literals and conjunctions and
disjunctions of two signed literals. Use the same projected mask
search as in array problems. Keep the order of the feature schema
for ties. Without a solution leave that operator unguarded.
Replay the release under the real search policy. Include the
actual compiled predicate and the cost of looking up its inputs.

Use separate questions for fit and deployment. First price every
proposal directly to diagnose the choice, including rejected
proposals. Second ask which would actually be kept over no guards
by the ordinary screen, counting all failures. Also compare with
the stored guards on the same screen. The screen must justify
any change without loss of verdict on a single case. Charge the
whole screen, with no early cancellation or reuse across proposals
except the explicitly shared comparison data. Treat duplicate
deployed states as the same intervention, even if generated by
two learners. Rerun each distinct state independently to measure
its later effects. Keep the selector blind to transfer. Report
disagreement and costs at the individual task level.


## Opening a learned equation on a ground task

X6 has function variables. Most later tasks have no function
arguments. A row with an integer and a sequence cannot directly
instantiate a template with one or two extra functions. Try the
following intervention on a frozen dictionary. Use a tested
equation to nominate a context, bind the ordinary data by type
and leave a grammar at each *distinct* missing function. A
repeated function has one body. Charge the choices and ask the
existing joint solver to meet the entire requirement. Every
candidate must be evaluated. No equality is added to the
rewriter or the verifier. Keep the other routes, review and
work limits. Both sides compete for the same quarter when
enabled together.

Three hand probes composed a running sum with squaring, adding
the initial value or subtracting from one. At 5M the early
version missed all three. At 10M a revised version recovered
all three via the short side of a learned relation. Treat the
budget and this family as informed by development. Start with
a pilot. Freeze the primary configuration and the new seeds
before measuring the separate draws.

Draw anonymous tasks by taking a typed expression grammar
independent of the Lisp learner and binding its operators to
small functions. Reuse the expression families from the earlier
X6 transfer study. Use two or three operations with unary
sequence, mixed sequence and mixed scalar results. Check that
both missing operations can matter on a disposable frame.
Avoid duplicates on that frame. Give the solver only data
and outputs. Check the returned program in a separate process
on the demonstrations and fresh rows covering other lengths
and values. Count a wrong generalization even when its
demonstrations are exact. Record the explicit formula, cost,
first winning route and how much of the budget went through a
context. Separate improvements on the hand-probed family
from the rest.

Compare no library, the learned definitions, ordinary application
of equations, joint application of definitions, and opening
the shorter, longer or both sides. Include at least one control
with the same type signatures and similar term sizes drawn
from the actual discovery banks without reference to the later
tasks. Also try naming the contexts as library definitions so
that the existing mechanism for missing function arguments can
already reach them. Distinguish an improvement due to the
availability of compositions from a benefit of *which* ones
the law miner suggested. Report search and verification,
ambiguities, errors, gains and losses, with one-time discovery
and selection work separate. Success on this constructed
population does not suffice to switch a general default.


### Commitments after the three first pilot arms

At 10M cells on 24 tasks (20270429, four per stratum), joint
calls with ordinary equations solved 13 and missed one
generalization. Both inline short contexts and named short
contexts solved 14 with the same error count. The extra solution
was a scalar result. The other pilot arms were still running.
Use `openSides` (b33d373e) for two separate populations, seeds
20270501 and 20270502, sixteen per stratum. Exclude the previous
grounded signatures including the pilot, in order. These are
samples without replacement. Pool for paired work and display
each population separately. Draw controls with seeds 1847 and
1891 respectively, always including a draw blind to size as well
as a nearest-size draw. Use the latter for the named control too.
Keep 10M cells. Count a direct use only when the held program
from opening a root context agrees with the final program and
the answer passes. Count calls to experimental names separately.
The main comparisons are short versus passive, short versus
nearest and named short versus named nearest. Report any losses,
also against ordinary definitions without joint calls. A
better aggregate obtained at the cost of failures on other
tasks is a tradeoff.

`PROBE` in the generator is a frame for discarding aliases.
The empty sequence with no scalar parameter has just one possible
input and may also occur there. All judging inputs are disjoint
from the demonstrations. There are eight demonstrations and
65 judging rows per task. The host expression grammar and the
functions fixed by the generator never enter the search process.


### Which pass has to be reserved?

On task 0 of 20270501, adding the tested equations to the joint
solver lost a checked solution even though none could be
instantiated from the available data. Screening out the empty
equation route alone still missed it. The split of the budget
is chosen before that route is made. Also, in `openSides` the
sampled controls supplied as explicit terms remained present
in the plain reserve while the proposals sourced from equations
disappeared there. Preserve these measurements as diagnostics.

Use `liveSides` for the corrected comparison on the same tasks
including the pilot. Select the applicable equations and open
contexts by type in the paid preparation of a task, before
deciding whether to split its budget. Drop all open context
suggestions for the plain pass. Keep the existing learned
definitions under exactly the same role as in the ordinary
joint-call solver. Count a proposal against the current budget.
Report changes in the direct and sampled controls. Check every
case again with a separate judge. No task is dropped or moved
to the pilot because of these failures.


## What must an unknown body return?

An arbitrary pure function need not be a homomorphism. It
does have to give equal answers to equal questions, including
every visible parameter it can capture. In a joint search we
often know several questions before trying even the first
expression. An accumulator at a step of a successful scan
equals the preceding output. A position in a successful
`where` determines a truth value. A succession of library
calls may preserve these conditions. Test whether they can be
recovered from *the program*, without naming specific library
entries, before spending on its grammar.

Allow a conservative symbolic execution only under verified
definitions of the original pure fragment. A token stands for
a possible unknown result. Share identical queries. A demanded
concrete value may then constrain another query. Support exact
distinctions between a fault, an unknown, an interrupted
analysis, a false value and a definite conflict. Incomplete
information never licenses a cut. A pointwise observation is
conditional on the given row, the exact outer requirement and
the full environment of its slot. Supply any resulting tests
to the existing class splitter, leaving its count for pricing
and the ordinary check on the whole program in place. Check
that a later call cannot acquire a forced value from another
problem through a stale key.

Compare the old lazy checks, eager conflict rejection alone,
and preloading required responses for the grammar. Count
interpretation, successful and contradictory observations,
work in other routes, ordering effects, checked answers and
errors. Include direct finite enumeration over small bodies,
counterexamples to stronger cuts, anonymous tasks on frozen
dictionaries, and some data not used to design it. If a new
proof only helps where that proof was planted, retain the
negative evidence. No presumption of default use.


### Held deployments and an independent draw

Use `requiredAnswers`. The original two X6 panels compare
`base reject first all` in ordinary joint search, when opening
shorter sides, and when opening both sides. No plan is removed
on unsupported or incomplete analysis. Record the cost of
analysis, including aborted prefixes. Keep the same 10M budget
and judge. Halfway through collection the first draw has a
gain of one with plain joint search but none with contexts.

Before looking at the other half choose the following tests.

* Repeat on the next 96 signatures, seed 20270504, excluding
  the pilot and both earlier panels. Keep all three searches,
  all four settings, budget and judge.
* Use all eight two-hour releases from the original function
  stream, the same held tasks, no contexts, ordinary joint
  calls, 5M per task. These are the releases inspected for
  reachable sides. Compare the four settings. Check the
  baseline against the ordinary scorer on the same releases.
  Include unchanged tasks and models with no applicable calls.
  The test concerns a change in service on old dictionaries,
  with no feedback into training.
* Compare each intervention to doing nothing. Also compare
  the preloaded observations to conflict detection alone.
  Count gains, losses, added and removed wrong answers,
  work on common successes, new or missing programs, work
  by stage and direct use of joint calls. Treat different
  releases solving the same problem as repeated measures.


## Learning with necessary observations and general contexts

The service experiment with `requiredAnswers` suggested that
conflicts and short lists of obligations might make a difference.
By the time of this decision we had all the anonymous function
runs and seven of the eight two-hour releases. For example,
in the four releases of order 31981, adding one required answer
when available gained 17 checked decisions and lost none. Taking
all the answers gained 18, lost four and introduced an error.
This helps select a candidate. It cannot validate it.

A second question concerns a gap in X5. Even if X6 finds general
equations, X5 has so far nominated only their ground instances.
The two-hour single-side study also gives a reason to avoid
unconditionally adding open contexts to search. Test admission
through the *ordinary definition mechanism*. Keep the existing
production defaults unchanged.

* At a function experiment use the same tested pairs that would
  be logged, up to four. Try to name a shorter side. Keep the
  free variables as formals, in order of first use. Require at
  least one function and a data result, and skip a renaming or
  permutation of the arguments of an existing call. Avoid replay
  dependencies. Nominate at most one, minimizing definition bits
  in the available vocabulary and breaking ties by list order.
  Check for duplicates through the normal archive. No rewrite or
  automatic admission, no second lift merely for acquiring a
  name. The definition may still affect exploratory search.
* Cross this nomination with `:first`, which tests necessary
  conditions before trying programs and enters the first required
  answer if available. All four cells use joint calls, inference
  from the instance archive, the probe for untried placements,
  separate general and composition dictionaries, the ordinary
  active policy and the same original catalog. Include both
  a frozen switch for the first-answer procedure and an omission
  of all new context names with their transitive callers. Preserve
  ordinary per-name ablations. Name retrieval cannot measure the
  value of a change in acquisition history.
* Use a fresh stream (`20270711`), using the same independent
  expression grammar as the harder function test. Exclude
  previously generated expression fingerprints on the new probe
  panel across *all* available splits of 20270201, 20270301,
  20270412, 20270419, 20270428, 20270513, 20270526 and 20270616.
  Save the source and replay the teachers before training.
  There are 61 given catalog cases, 2,000 stream cases, 192
  cases for model selection, 128 transfers and the corresponding
  128 changes of support. The last two sets are unavailable for
  learning. No hand-written dictionary.
* Run orders 63587 and 64231 for ten hours. Use the 5M
  acquisition and service allowance with the existing escalation
  on retries, 1M paired trials and 24-case panels. Preserve
  hourly states and fixed cumulative work marks at 30B and
  240B cells where reached. Check recovery and ablate all
  deployed entries at hours one and ten. The primary contrasts
  are both procedures against neither, each conditional effect
  holding the other fixed, and the effect of the new solver on
  the old dictionaries. Test time and training time separately.
  Include gains and losses, wrong answers, costs including misses,
  direct uses and common successes. Compare endpoint sets as
  well as totals. Retain the pilot on earlier data as a check
  of resume, scoring and accounting. No success criterion can be
  satisfied just by increasing the number of names discovered.


### Rechecking the accepted programs

All X5 and hidden-function service results with `requiredAnswers`
are in. The odd arithmetic in the formula at first draw position
74 and the difference between the two service distributions
suggest checking extrapolation more directly. Reopen every
returned *accepted* program. Verify the demonstrations and the
original verdict before asking any more questions.

* For X5, use also the paired problem on different support
  (all 232 inputs). Separately check the box of lists of
  lengths two to four over integers from −2 through 2 plus
  repeated and alternating extreme values at lengths 8, 11
  and 14. Use the same teacher and retain its magnitude limit.
  Count any out-of-range input dropped. Report the stricter
  cut in both directions including the changes of verdict.
* For hidden functions, take lengths zero through three over
  the same five integers. If there is an initial scalar, vary
  it over the same five values. Reuse these inputs for all arms.
  For a given task these are dense tests and may overlap
  previously seen rows. They supply neither replacement
  training data nor independent repetitions.
* The question is whether the apparent gains are stable. Save
  concrete distinguishing inputs, including cases lost by the
  baseline. Neither this diagnostic nor its results can be used
  in the new X5 generation, solver or training procedure.


## Cost of a failed subsequence test

An audit after the 710-step restart pilot and extra input tests
found a missed charge in `requiredAnswers` and `contextPilot`.
The code visited the inputs while checking a subsequence, then
could reject a placement before paying for the two membership
passes. The traversal for `known-data-p` was paid. Split the
membership charge, charging twice the length before building
counts and checking order. Retain the previous combined charge
if both passes run. Check that one cell less gives a cutoff.
Fuel exhaustion in the abstract evaluation of a concrete
primitive is also recorded separately from an ordinary fault.
Both leave the search open.

The dry run for the next X5 experiment (`consequences`) was
six jobs. No training for the main comparison had begun.
Use the corrected kernel for **every** learner and score,
pin `consequencePaid`. Run the original 3,456 X6 and 8,192
X5 service decisions again with that source on their earlier
population (`answerPrice`), including each baseline. These are
sensitivity checks, since this code also incorporates the
intervening changes to the agenda and interpreter. Keep the
earlier records and compare task by task. Check that programs,
work, verdicts and the reported gains do or do not change.


## Can one unanswered call select the next question?

Selected after the necessary-answer and restart experiments.
Those data include examples where a nested observation is
available but `infer-answers` emits nothing. A compulsory final
result can itself be a request to a function at **unknown
arguments**. Preserve the computation of those arguments.
When all programs in a branch agree on one reply, use that reply
to continue the computation. At a later question, rejecting a
whole product may require only one further value. The earlier
split is a condition of that conclusion, even on another search
for the same task. There is no unconditional fact about that
later function.

Compare to `:first` on the corrected accounting. If a concrete
answer is available, use the first exactly as before. Only
otherwise try to recover one conditional observation. Start at
the earliest requested call with a determined output and
include only its ancestors in the graph of calls. A needed
symbol with no defining call prevents the proposal. Resolve
the resulting list in computation order at a node, looking up
the exact slot and visible inputs on the current path. The
first missing answer gives the next question. Only its last
step has an unconditional target within this branch. A question
can recur, even at a different step of the list. Bind it once.
An interruption or fault leaves the remaining work open.
Never combine advice from different placements.

* Compare to concrete enumeration for single and multiple slots,
  shared calls, unknown states in folds, lexical captures,
  branch guards, Boolean replies, aliases and hidden faults.
  Check the chain as well as the first acceptable program.
  Test recovery at a counterexample. Include interruptions at a
  cell boundary.
* Measure work, number of tests, questions, closed classes,
  completion and correct minimum cost on finite searches. Use
  examples in which the conditional proof should help and in
  which it might create unnecessary splits.
* Measure incidence and end-to-end effects on the same blind
  X6 problems and held X5 models as `:first`. Charge the
  proposal and all follow-up questions. Keep a separate
  counter for paid attempts without an applicable dependency.
  The current eight ten-hour learners remain pinned. Do not
  change a running experiment to include this treatment.
* If this helps a usable route on development data, reserve
  different teachers before using it as evidence of transfer.
  The historical panels alone cannot establish generality.

### Resume a conditional question inside a branch

The first implementation of conditional questions saved 17.4% of the
cell account on the finite tests. On all eight second-hour X5
deployments it avoided 79,426 tests but spent 1,035,003 **more** cells
for identical counts of successes and errors. It started 188 chains,
asked 177,640 nonterminal questions and 59,103 terminal ones, and
hit a planning or resolution limit 177 times. Only two deployments
started such a chain. The first group of X6 scores was also available
before this decision.

Try preserving each completed prefix of a conditional proof in
the node that requested its last answer. Siblings share the unanswered
question and earlier facts, never one another's answers. Keep a
persistent environment of substitutions, with the same rule for
unresolved symbols, repeated inputs and faults. Charge the reads,
lookups and extensions. A resumed search may remember a split
even when the original grammar or rows have grown. Preserve that
protocol and verify that the continuation reads just facts from
its own branch. Do not change how a solution is accepted.

Compare to restarting the proof. Check all the earlier minima,
fresh rows, invalidations and interruptions. Reuse the two known
positive deployments as development data. Report the whole cost,
including proposals that do nothing. Check the unchanged settings.
Only if this helps the integrated solver follow it up on new data.
For future confirmation keep the ten-hour learners and their
registration intact.
## Are there useful names among the missing votes?

On the completed priority and relation study, of 854 additions to
the archive between hours one and ten, only two appeared in a group
vote. No active name or role changed. Service with no guidance
was identical. The targeted admission study on the later function
families is underway, but only gives isolated votes to definitions
with one eligible role. Those results cannot tell us how many
opportunities the usual vote procedure missed in the first study.

Use [the same kernel](versions/crossRoot/SHA256SUMS) and all eight
**ten-hour** states. Reprice each of those 854 names one at a time
in each eligible role. Allow exactly the dependency closure required by
the real view. Change no other name or role. Restore the same module
panel of 64, 1M cells each. Also measure at service allowance, 5M.
Use the passive comparison including every failure. Disabling
verification shortcuts and cancelling no trials makes calls and
congestion observable in every cell. Record actual deployment utility,
checked calls of the name itself and indirect effects, the verdict and
price of every trial, acceptance, elapsed time and cost of all this
extra evidence. Keep the first-hour and ten-hour name and role
identity checks. Verify the original passive panel where possible.

An isolated success at this stage means the vote could have passed
against the finished deployment. It does not reconstruct an earlier
vote against a different deployment. A saving without a checked use
may be a scope, scheduling, price or dependency effect. Separately
price, for each learner and allowance, the collection of all additions
that individually passed with a direct checked use. Test interaction
and sensitivity to the allowance. A victory on the panel that selected
the offers cannot establish transfer. If no offers could have earned
their place this way, an efficient mechanism for extra votes alone
would have little point on this workload.
## Can a question survive a computation at its input?

On the development tests of `answerTail` the conditional search
handled 6,901 questions. A previously opaque case in those tests
is `g(1+f(x))`. Here the inner function's result does not tell us
the next input directly. However once it is known, the VM can compute
the input. More generally a strict operation on results of missing
calls gives a relation on the missing functions. The X5 follow-up
with continuations changed no programs and saved 50,300 cells on
5.61B compared with the first necessary answer alone. In the X6
development tests the second draw with either form of an equation
gained two checks on `dependent`. Retain the simple procedure
as an independent control.

Try a list of unanswered calls and deferred **primitive computations**
in the same topological ordering. Use only the exact primitive
definitions in the interpreter, with strict evaluation and data inputs
and outputs. Repeat the existing checks on any learned definition.
No operator-specific inverse. Demand a new split at a missing call,
run a deterministic computation when its inputs have been supplied
and drop the proposal if a step cannot safely run. A fault, limit or
hole behind an unresolved conditional cannot justify a conflict.
While planning, one concrete necessary answer still takes precedence.

Check every previous question and all finite minima. Add arithmetic,
indexing, noninjective functions, comparisons, faults, several arguments,
a shared value and an unaffected opaque control. Observe costs and
abstentions as well as outcomes. Compare wall and cell costs with
the direct continuation on all three development draws and inspect
the nonempty X5 cells. The goal is to find structure where there
was no determined input, without undoing the earlier gains.

### Reservation of further hidden-function tasks

Use two further independent draws in the same six strata, seeds
20271201 and 20271215, sixteen examples per stratum. Exclude the
pilot and all three earlier panels by fingerprints and exclude the
fourth panel when drawing the fifth. If there are insufficient
distinct functions use the largest equal count that can be drawn in
both panels before any solving. Freeze the source of each treatment
before scoring any of these new questions. Keep the original 10M
allowance, eight given rows and 65 checks, with separate processes
for synthesis and scoring. Check these programs again on the
stronger questions used in the development audit.

Compare the new continuations against the original `:first` on the
three X6 service arms, and include primitive steps if their
development comparison improves on the earlier continuation.
Compare equal settings and report every arm, including net saved
work, gains, losses, wrong answers and changed programs. The
primary comparison is on the short side, which recovered the extra
checks on the second earlier panel. The three arm outcomes for one
task are repeated observations. They do not make three independent
successes. No automatic change to the unrestricted solver's default.

### Do the late offers transfer?

The isolated diagnostic has already found several late offers
with checked uses at 1M. To test transfer, keep the same frozen
models and the entire earlier assessment population. It has
already been used for other analyses. Use the ordinary `library`
arm, so a changed dictionary does not inherit a policy validated
on a different scope. Form the same offers independently for
each run and each of 1M and 5M on the original **module** panel.
Keep every placement that both passed in isolation and was used
in a checked program. Evaluate each distinct set of grammar
views once per run, including the joint offer even if it failed
as a group. Also evaluate individual offers when the group is
larger than one. Check the unmodified baseline against every
deterministic field of the published service run. The service
allowance stays at 5M in all cases.

Distinguish the result of installing the whole group regardless
of its panel score from the conservative decision to install it
only if it wins the joint price. The latter is the primary
comparison. For an empty set the decision is the baseline. Keep
both panel prices separate. Report changed checks, errors, direct
uses, total work including verification, and the acquisition bill
including all unsuccessful isolated trials. This is a test of
whether the late population contains transferable calls. Turning
the diagnostic into a policy would also require a way to decide
**what to test**. Do not place a solver or abstraction label on a
privileged path.

### Can the transitions in a solved program serve as a grammar?

Motivation from X5 is the combination of a large archive and hardly
any later changes to the dictionary. An entry in the archive might
contain useful observations about **where other operations belong**,
even if using it as a new operation fails. Try learning a regular
tree grammar from the accepted program graphs. Use checked solutions,
irrespective of task number or operator name. Use only programs whose
executables are already permitted. A reading of an inactive solution
does not authorize invoking that solution by name.

For a development diagnostic, specialize each solution over the
typed interface of the new input, permitting aliases. Treat a whole
literal lambda with its instantiated captures as an indivisible
choice. This avoids treating a bound variable as a freely available
input. Keep the root separate. Compare exact subterm identity, a
state per operation and argument place, and a state per value type.
The middle grammar can combine two assignments to the same slot
from different programs. Count one unit for a terminal, including
a whole chosen closure, and charge each operator its ordinary
integer price. Report actual expansion sizes separately. This is a
price in this grammar only. Do not infer that this much syntax has
been encoded for free.

Refine the resulting cyclic graph on given input rows. The
semantic quotient at a row is computed *inside* each grammar
state. Enforce the size bound on every child. Recheck complete
programs on all given examples in the VM. A miss, timeout, fault
or empty learned grammar licenses no exclusions in other search.
First use only the validation data of the existing integer and
function studies. Measure both checked and wrong answers, changes
of answers, costs of learning and use, and solutions outside direct
replay. This diagnostic returns the first raw fit without ambiguity
review. It is outside all gate results. A policy for the solver would
have to pay the normal evidence and ambiguity checks, compete for
an existing budget and face independent tests.

### Selection before opening panels four and five

Use the direct continuation (`answerTail`) and `:first` from
that same release. The strict primitive extension helped on the
extended finite tests. Across the 864 development decisions the
ordinary and extended continuations had identical deterministic
solver rows and inference counts. On the eight archived X5
deployments, the extension made no change in verdicts, programs
or price. It does not meet the criterion for adding it to the new
service comparison. The third development draw also had two
extra checked answers with short contexts. Use the primary and
secondary comparisons as planned. Keep the independent result
even if it reverses the development gains.

### Same names in ordinary composition

The first four composition tasks made no progress with a size
bound of seven. At nine on the 192 validation questions for
p14503, the type grammar checked 41 and 38 of its successes
contain only named operations. Exact replay checked none.
Try the following controls to locate the effect. Use ordinary
packed search, first with the deployed witness names, then with
the union of both views, keeping only ground operations. For the
latter, also use the other search order, starting from the
grammar and refining by rows, with exactly those names (`flat`).
Finally take the grammar learned by type but retain only edges
for named operations on data and the parameters as terminals
(`names`). These comparisons hold either the available names
or the search algorithm fixed. Use the same initial row heuristic
and allowance at size nine. The algorithm for an ordinary bank
stops as soon as an answer fits. The learned grammar completes
a split before it looks for the best answer and treats a lambda
body as atomic. Neither search costs nor evidence rights may be
inferred from syntax sizes alone.

The first attempt at the flat control for n31981 exposed an
eligibility difference. The earlier demand grammar checks every
transitive definition against the data primitives. A ground call
can use a function internally. Its closure can use the VM's
`call`. The ordinary composition bank can evaluate it. The first
version of the learned grammar also omitted programs with this
kind of dependency. Preserve those restricted results on the
function panel. Repeat all treatments with the additional check
of actual compiled callback bodies used by the joint solver.
Require the current definitions in scope. A literal closure is
still one terminal. Keep admission for general demand search and
the interpretation of counterexamples unchanged.

### Which permission pays?

Relative to the full n31981 release the learned type grammar gets
three extra raw passes at costs below 67,000 cells each. Two involve
a call to a name licensed only for general search. Check the same
comparison with the learned grammar restricted to the original
witness view. Keep the original permission on the ordinary arm.
Also look at the earlier states from the first hour to see how far
the changes track a later set of checked solutions. Do not assume
the early dictionary was the same. When comparing old and recent
observations **as data**, hold both the executable scope and the
consumer fixed. Use only programs accepted by the earlier boundary
for that ablation. Report this on the ordinary validation data.
The point is to decide how to deploy a proposal scheme before asking
for any fresh results.

### A grammar after a failed composition search

Only on the function panel did the raw pilot improve on ordinary
composition with the same names. Every one of the twenty checked
fits by type used a lambda. At most three were extra over the
full deployment at 5M. Of these, two still appeared when restricted
to the old witness dictionary. The old composition attempts on
these questions had all spent less than 90,000. Test a continuation
of a **completed miss** in the existing witness search. This can
spend only the unspent portion of that allowance. Never erase the
first success or convert an interruption into a negative fact.
The first experiment uses the staged packed solver. Charge
compilation for this individual problem. Keep the normal general
reserve and the usual assertion, evidence and rival checks.
Keep every name and dependency in its original view. No permission
to invoke previously unlicensed calls, even within a closure.

Compare the grammar by type and by argument position. Start
with a limit of one eighth of the witness allowance (one
thirty-second of the task). This development choice covers the
three new raw fits plus construction at the measured cost.
Include a comparison without this additional limit. Score the
actual deployment both with and without this change on validation
questions, including wrong answers and regressions. Decide whether
to keep the feature optional based on results and finite
correctness tests. Never make a policy decision from the cost or
verdict on a future task.

### Can a release use the grammar that it has learned?

On the development deployment n31981 at hour eight, type sharing
with a cap of one eighth of the witness allowance gained three
checked answers, lost none, added no errors and saved 3,085,543
cells across the 192 tasks before installation cost. Spending all
remaining witness cells gained the same three and lost three other
answers. Sharing by slot gained none at either price. Select type
sharing with the smaller cap for deployment tests. Keep the frozen
kernel `grammarDev`. The control with this option disabled must
match `answerTail` with the same settings on the development tasks.
The published `quotientCalls` kernel differs from this baseline.

For **all eight** function models use the same boundary h08, 5M
service cap, staged packed solver, the original setting of open
calls and no additional required answers. Compare three arms each
on transfer and shift. Use the same libraries, learned policies and
eligibility rules. First disable the new continuation. Then permit
it to use solved bodies up to hour one, finally through hour eight.
Verify that each of the earlier solution bindings remains present
in the late archive. Charge retrieval once per installation and
specialization and interpretation on each task. Report changes in
checks, errors, total and common price, replacements and the number
of fits, failures, cutoffs and interruptions. Separate hits of the
new search path from shifts caused by its use of budget. The
primary comparison is all against off. The two observation dates
test whether accumulating solutions adds further value. No transfer
threshold or permission to change defaults. These tasks have
already been used to compare releases.


### Closure labels when inputs are renamed

An independent finite syntax test makes the new parameters
`v0` and `v1` clash with the binders of a previous solution.
The first service prototype (`grammarDev`) returned the right
program but counted the same closed lambda twice. The alpha
renaming depended on which parameter replaced another variable
elsewhere in the source. Thus one description length was too
long. Reserve the entire new interface and rename the free inputs
and binders simultaneously. Repeat both finite grammar partitions
and the same development and deployment runs under `grammarAlpha`.
Report any changes in selection or pricing from this correction.
Keep the original prototype for comparison. No threshold changes.


### Does an already compiled grammar amortize?

The archive does not change between tasks in a release. A
compiled graph of production choices can be shared across
those tasks, unlike its partition by the new target values.
Build the graph at installation for every distinct interface
observed in the solved terms. An interface is the ordered list
of free input variables with their types and the result type.
It does not contain an example, task label, runtime output,
preferred operator or metric. Never look ahead at service inputs
to pick these interfaces. Test against specialization from scratch.
Use the same kernel in both arms and verify that the specialized
arm repeats the earlier decisions.

Hold fixed the offered programs, cap within composition and
admissible operations. Share only syntax with the same input
and result types, cost bound, visible vocabulary, allowed calls,
operator definitions and prices. A blocked dependency anywhere
in a literal lambda invalidates the corresponding graph too.
Fall back to ordinary specialization on mismatch. Include
installation charges even for unused graphs and continue charging
for the check, the refinement and the actual call. All mutable
search state including observations remains private. Any service
work saved can pay for other attempts under the same caps.

Use the same eight function releases and h08. Measure first
with the development n31981 validation tasks for diagnostics.
Compare with the previously selected specialization by type with
one eighth share on both transfer and shift. Include the earlier
solution prefix as well as the whole archive. Record the cost
of preparation separately, how often the graph is used and the
service outcome. Repeat the stronger checks on the saved programs,
including the earlier arms. Treat the same 128 source expressions
under transfer and shift on eight learners as repeated observations.
This experiment is exploratory. It is motivated by the additional
cost on the first several releases and the high fraction of
completed misses that begin a second search.


Interfaces are up to renaming. For example, training uses
`x0` in a signature where these service inputs use `xs`.
The order and types must agree. Use the input variables of
the first archive occurrence for a signature. Bind new values
by position and rename the selected syntax into the caller's
interface before checking it. Revalidate all operator permissions
used in deriving the stored language, including negative choices.
Do not share any target, examples or refinement decisions.


### One limit across guard retries

In the interim raw controls for o36913 a rejected scope guard
allowed a fresh bank to run after the unassisted search was
restored. Each pass limited its learned continuation independently.
The ledger capped the whole stage at a quarter, but 114 of
256 tasks with each archive prefix exceeded the intended 156,250
cells for learned syntax. The per-task audit caught the violation.
This occurred before the prototype entered the kernel. A driver
edit also interrupted four workers as they were reading their
script. Replaying those four from a fixed copy reproduced their
deterministic rows including the overrun.

Keep both legitimate passes. Charge the cumulative learned
allowance, also enforcing each pass's own limit. The event
history should distinguish a learned fit from a later ordinary
one. Keep the original per-task assertion. Allow up to two
attempt statuses in a solve and check that their number fits
the event count. Repeat the full study on all releases using
the bounded implementations, with no selection from the
incomplete comparison. Use `boundedSyntax` for the original
renaming diagnostic, `boundedGrammar` for the corrected one
and `preparedGraph` for precompilation. Retain separate
measurements of the failed cap on both original o36913 arms.


### Would the existing policy test even install a grammar?

Before changing the learning loop, evaluate the prepared type
grammar as a proposal for ordinary guidance. Restore each of
the same eight h08 releases. Use the original model panel
(24 rotating problems at 1M) and the confirmation comparison
(also the whole 64-problem model block at 5M). Use
`utility-improves-p` unchanged, without picking a task or name.
Evaluate both panels in full even if the first would reject a
proposal. Test the prefix through the first hour and the current
history separately. They are two proposals, not permission to
select the better on the transfer questions. The primary one
is the whole available history. Track both the cost and the
number of proposals approved. Compare the approved and rejected
populations on service questions only afterwards. Treat this
as a frozen release intervention, since changing guidance during
learning could also change every subsequent proposal.


## Learning the grammar inside X5 on higher-order compositions

This trial asks whether two forms of reuse interact over many
tasks. One preserves how previous solutions were built. The other
uses information obtained during the current call to derive more
necessary observations, including calls that depend on earlier
answers. Either might interfere with discovery by using budget or
changing which solutions the agenda sees. Specify the comparison
before training the eight learners. The grammar, limits, and
dependent-call rule are exploratory choices from earlier studies.

### Population and exclusions

Use `make-specialized.py` with seed 20280201. Lower two-function
terms of `make-x6-transfer.py` to ordinary ground problems with
the function choices of `make-latent.py`. Keep only integer and
integer sequence parameters. There is no function input, skeleton,
equation, hidden name feature, or teacher recipe on the learner side.
Use three equal families, two unary functions with a sequence
result, a binary and unary function with a sequence result, and
that mixed interface with an integer result. Cost counts the
operations of the higher-order generator, before specializing or
lowering a term to the ordinary basis.

* Reject constants, identities and insensitive choices on the
  old 18-input probe, including a dead initial argument. Exclude
  each of the 504 fingerprints of the six earlier X6 ground panels.
  Remove aliases across the entire draw on that same probe. From
  each longer pool exclude even the unselected fingerprints of
  shorter eligible *syntactic* pools. This is finite filtering,
  with no claim to minimum program size or semantic uniqueness.
* For signatures with just a sequence input, additionally exclude
  finite matches on a separate 128-sequence frame to the matching
  catalog operations and to all 6,960 recipes of the three full
  X5 function draws, including training and validation. The
  screening compares ordinary inputs of lengths 2 through 7 and
  long inputs of lengths 8 through 14. Preserve the earlier
  interpreter's overflow check. Use a conservative magnitude bound
  below 2^60 on this trial's output labels throughout these ranges.
* Keep the usual blind 61-task catalog, then 1,920 shuffled tasks,
  of which 96 have cost two and the rest cost three. Use 192
  separate cost-three validation tasks. Validate all ordinary
  policies using the existing three-way split by order seed. No
  deployment score is a training signal. Supply the usual 32 rows,
  64 additional oracles for training, and 200 independent checks.
  Challenge each retained solution on 200 larger inputs separately.
* Reserve 144 further recipes divided equally between costs three
  and four and between families. Each has an ordinary and a shifted
  task, each with its own 32 examples and 200 checks. Use integer
  radius 6 for ordinary inputs and 15 with the longer sequences.
  Draw without replacement within a problem. Verify all 1,063,680
  noncatalog rows by replaying the independent implementation of
  each generator term in the Lisp VM. The solver only receives the
  ordinary X5 files at the same boundaries as in the previous trials.

### Interventions and controls

Use the `syntaxLoop` freeze and `specialized.py`. Two independent
agenda orders use seeds 71317 and 74729. Use all four settings at
each seed, all at ten hours of agenda time, with the same one and
five million allowances as in previous trials. Publish every
hour and at the first complete job crossing 30B and 240B paid
cells. Include restore work separately. Compare orders at matched
work as well as at elapsed time. Preserve both outcomes whenever
they disagree.

| Arm | Required observations | Learn syntax |
| --- | --- | --- |
| s | First | No |
| d | Dependent | No |
| g | First | Yes |
| b | Dependent | Yes |

All four use guarded scope, transport, packed split witnesses,
input selection, acquisition from roots, probing of unseen
placements, open calls, callback inference, and nominations from
equations. Enable confirmation for *every* guidance proposal in
*all* arms. Comparisons with earlier populations or earlier
runs without confirmation are descriptive only.

During an ordinary scope review and every eighth frontier round,
offer a syntax policy when the deployed composition view is
nonempty. Learn from distinct solutions in the entire checked
prefix available then. Compile the type grammar, with the shared
eighth limit after a completed miss, as in the frozen experiment.
Require a strict improvement on the rotating model panel and again
on its full block at deployment budget. Include the cost of
generation, revalidation, and rejection. Revisit a retained
model by trying to withdraw it before fitting a new prefix. Do
not change its grammar on the arrival of a later solution. Save
the prefix count and reconstruct only that prefix after reload.
Scope changes invalidate the policy. Keep dictionary admission
and guard feedback independent of these productions. Check changed
guards, omitted dependencies and all embedded operators again at
use. No rows or refinement decisions survive a solve.

### Measurements

Price every released model at 5M. At hours 1 and 10 keep all
standard controls, including every single active name removal,
dictionary alone, replay alone, route policy, words, guards,
theory, disabled conflicts and alternatives to packed witnesses.
Remove contexts and required answers on these endpoints and at
the work crossings. Also swap first and dependent answers on
each frozen dictionary. At every hour and work crossing retain
cold, library, full, no open calls, and the frozen removal of
learned productions whenever enabled. Separate learning with
an option from serving with that option off.

Report both the four-way learning comparison and paired removals,
including ties and empty deployments. Use final checked and wrong
counts, search plus verification, common-success work and
retention. Count prices, installations, withdrawals, active
grammar prefixes, uses and costs, even if no release ever contains
the grammar. Compare final against first hour, cold and dictionary
alone. Break out families and costs. The sampling unit is a
recipe, with its ordinary and shifted tasks kept together. Two
orders and the repeated hourly scores are not independent samples
of the task population. Use the ten-hour endpoint and same-work
comparisons as primary measures. Intermediate hours describe the
path to each release.


## Did a new answer need more than one example of program structure?

This diagnostic was added after observing the uncompiled results,
including the errors. Read every accepted winner of the extra bank.
Collect its distinct transitions. For the root keep the result
interface separate. For each other node use its type and its operation
instance or terminal, with the actual free inputs and canonical bound
names. A lambda stays one terminal, including its body. Recover every
eligible source from the prefix of the solution list and all allowed
bindings. Record whether the winning tree is present whole. A source
can also furnish several edges without being the answer itself.

Compute a minimum cover of the selected edges by sources. For each
nonempty mask of missing edges require the first missing edge to be
covered, then solve the smaller problem with the supplied edges removed.
Cache the minimum by remaining mask. Take all unguarded permissions in
the release's composition dictionary. These permissions can include
names the guard withheld during that particular solve. This makes the
minimum a **lower bound** on the number of different solutions needed.
Within a source grant the union over compatible bindings.

Also report the earliest prefix covering every edge with permissions
held fixed. An early origin is a statement about availability. A search
can still choose different programs or encounter different costs after
the prefix grows. Recheck accepted programs on the other member of
the pair and a separate finite box. Keep tentative answers in the raw
data but outside all credited solutions. An early version of the
reporter incorrectly assumed that every miss had a null program.
The two explicit exceptions are `underdetermined` and
`solved-with-residual`. Require zero judging work on both.


## Which definitions should the solver be allowed to call directly?

The omission of one learned function, `disc00234` in the first
hour of `b58153`, also removes a caller, `disc00261`. The former
never appears directly in a returned answer. Four gains on
restoring the pair all use the caller. This observation suggested
an experiment. A checked definition might be useful inside a
larger one and a distraction as an independent search choice.
An omission measures the two effects together.

Keep the full permission check at installation. Partition
the active library into a public interface and the definitions
that are private to compiled bodies. Passing an absent name must
never supply its definition. Withholding a name as a search
choice and revoking it must remain separate interventions. Keep
the original overloads, prices and bodies. A stale compiled
dependency, a different kernel or revocation must invalidate
the permission. Do not expose private names through a returned
tree, a saved solution, a production, a vocabulary, a remembered
equation, a newly synthesized function body or a reserve. Test
these boundaries, including nested calls. Treat the observed
feature of a prior dictionary as an exploratory lead.

### Tests on frozen dictionaries

Before looking at the private variant, use the first and last
hourly releases from the original function study for development.
It has 20 active dependencies across eight runs initially and
30 at the end. Eight and nineteen respectively occur directly in
checked answers. Count a name once per learner and release.
At each checkpoint and for **every** active dependency compare

1. omit the name and all transitive callers,
2. keep it only as an internal definition, and
3. make it independently callable as usual.

Also hide all internal definitions at once. Compare on every
scoring task with the original 5M allowance, same learner, search
settings, and verdict criteria. Use unmodified historical kernels
as controls. Require the revision with an unchanged interface to
reproduce each deterministic reference score and program. Where
a reference is missing rerun the control. Check every published
definition, every term, the eligible name sets, and the full
omission path. Verify setup, account for the interface change,
and retain the original learned policies whenever compatible.
In particular, invalidation of a vocabulary can have effects
unrelated to the use of that name.

Count changes to checked answers and to errors, retained
solutions, and net search plus verification cost. Keep the two
input laws together. Use the tasks served by each choice as the
denominator. Differences from separate removals are correlated.
Report which gains or losses involve a retained caller, including
structural uses through several definitions, and which change
only the search path. Compare against the two endpoints with
unchanged access. An intervention can change order and evidence
even without a new call. Reject any assertion of an improved
policy based on choosing the most favorable omission on test.

Aim for a single permission boundary, below 30 added complexity
points for the kernel experiment. Keep the private interface
outside the agenda until checked. If it suggests a policy, price
that policy on the existing validation partitions and reserve
an independent draw for testing selection. A gain on a single
release or a cheaper search that loses answers is insufficient
reason to change the default.

## Which productions can still contribute to the requested output?

The first packed bank works on one example. It saves edges for a
later split on another example. A context that cannot produce the
requested type within the residual size cannot consume that edge.
This is an opportunity for a reusable structural proof. It needs
no empirical law about the inputs or a trusted inverse.

First measure the opportunity on the first releases of the two
function populations (`nolf` and `sdgb`). Keep the original ordered
composition view of each of the sixteen learners. Run the packed
grammar on the 192 validation problems of each population in
`namedLiterals` with the normal size limit and a 1.25M standalone
cap per question, before charging for the proposed analysis. No
service cases enter. Separately price a relaxation over the actual
concrete signatures at the first row.

* The inside price is the minimum tree size of any inhabitant of
  that type, ignoring the requested values.
* The outside price is zero at the answer type. For each argument
  add the operation, its cheapest siblings and the outside price
  of the result. Take the minimum over all such choices. Every
  use of a repeated argument position pays independently.
* Flag a first-row evaluation only if its size plus that lower
  bound exceeds the cap. Include evaluations and their directly
  saved edges. Report failed calls with no edge. Count a VM
  interruption separately. No behavior is changed in this pass.

This is a diagnostic of work already performed. A real saving
could expose further work or leave a cap-bound miss just as
expensive. Do not award a new fit for theoretical savings.
A promising result warrants an executable variant, a finite
exhaustive comparison of returned sets, and measurements with the
construction paid for. A bound that is often exact on toy problems
but usually irrelevant on these releases need not enter the kernel.

### Execution after the type diagnostic

In both populations every first-row evaluation identified by
the full calculation was disconnected. The size test alone
added no evaluations. Use a simpler backwards pass. The goal
gets the full bound. If production `A → op(B, C, …)` is
allowed size `m` at `A`, it can allow at most
`m − price(op) − arity(op) + 1` at each argument.
Take the maximum over incoming contexts. Charge one for every
production and argument in every pass, and one lookup per
operator tested by the cursor. Apply this only on a private
streaming bank with strictly positive integral prices. The
old solver already skipped non-answer types at the final size.
Change no operator, guard, schedule share, acceptance threshold
or example. The smaller bank can change the amount of evidence
needed for a fit under search-order pricing. Measure the entire
solver as well as this bank.

The two frozen versions are `namedLiterals` and `typeOutside`.
Check both on the same 16 × 192 questions without the profiling
hooks. Also count complete typed trees using independent size
convolutions before and after the filter. Include missing leaf
types, cycles, repeated argument types, opaque functions, weighted
operations and uninhabited goals. Compare both real searchers on
the finite grammar. Pair all first-hour specialized releases in
the full solver at 5M, keeping the active dictionary and policies
fixed. Do not use a service result to select any further active
training arm.

### Does a proof about the search grammar change what gets learned?

Compare two cores differing only in `forest.lisp`, with no new runtime switch. Start new learners at both endpoints of the earlier intervention on the specialized population. The `s` profile uses the first answer requirements, and `b` uses dependent requirements and permits learned productions. Both orders, 71317 and 74729, on both cores give eight new learners. They all pay to acquire their library again. The saved source and example hashes must match across each pair except for the one file. Use identical 12,000 MiB heaps for this pair of studies. Keep the one and ten hour endpoints, intermediate hours, 30B and 240B releases where reached, ablations and the controls in `specialized.py`. Price the released program including verification. Repeat the comparison between the two cores on unchanged dictionaries to separate application from learning.

The primary comparison is paired by order and profile at equal charged work. Also compare each run with its own first-hour release. A change in scheduling, evidence or the time of a release can alter the sequence of solved tasks. Report actual jobs and work reached, new errors and symmetric gains and losses. Count distinct recipes as well as decisions. Treat timing on this shared machine as descriptive. Do not select an order, training profile, hourly release, or omission on scoring results. The sample is identical to the previous one. A saving in the first grammar can finance a longer second attempt. That is a resource change, even if the smaller grammar returns the same answers.

## How much of the dictionary did the kernel find?

The [standing metric](../plan_v2c.md#11-experiments-and-a-staged-path)
asks for a more restrictive account than the number of generated
entries. Use the already specified [definition code](dictionary.lisp)
and the per-run `h01-dictionary.tsv` and `h10-dictionary.tsv`.
The tables record the first job to make a definition and the
search route if it was a solve. A name can be reused later on
a solved task. This must not change its original attribution.
Cross-check the report by checking transitive closure
and propagating these sources and reconciling both body and full-definition
bits against the per-run `provenance.tsv` tables. Use the
deployed union once. The general and composition dictionaries
overlap, and code widths depend on the view. Keep the entire
archive separate from each.

In addition to the plain binder-free leaf and direct-search
subtotals, distinguish two conservative ancestry tests. First
retain a definition obtained by a leaf search or a witness
search only if the same holds for every definition it calls.
Then restrict the leaves of this explanation to the original
plain, binder-free subtotal and allow only the witness route
to compose them. A definition with an unclassified ancestor
fails the test even if the final call was found generically.
Report the proportions without assigning unrecorded inner
solver moves to either class. A route is evidence about how
the root was obtained. Neither graph test can recover who
supplied every node inside it. This is a retrospective analysis
of existing measurements and makes no change to selection.

## Can a shift in the input law conceal a wrong answer?

In the [comparison of type restrictions](#which-productions-can-still-contribute-to-the-requested-output)
the only reductions in total service price on the first six
frozen dictionaries were on recipe 124. The returned program
computes a maximum. The teacher takes the larger of that value
and its remainder modulo three. The two agree whenever the
maximum is nonnegative. The answer failed on ordinary inputs
and passed the shifted sample. A wider length and value range
need not make a distribution more discriminating.

Treat this observation as the reason for a retrospective
check. It is additional to the fixed score. Use the ordinary
and shifted tasks in the specialized population. Cover every
accepted program, including wrong answers, in cold, library
and full arms at hours one and ten in the eight original runs
and the eight paired learners. Include the frozen comparison.
If omitted checks are regenerated, do so without giving them
to the solver. The validation and learning streams stay closed.

Check every sequence of lengths two and three with entries in
`{−2, −1, 0, 1, 2}`, with the same five initial values when
an initial value is required. These sizes and values are in
the ordinary input range. Also use length eight with each
ordered pair from that alphabet repeated four times, including
constant sequences, and the same selection of initial values.
These belong to the shifted range. This is deliberately a
finite panel, including any coincidences with the original
samples. Record the overlaps. Compare every label to execution
of the teacher in Lisp. Do not rerun search or give credit to
any answer already known wrong. Report how many otherwise
checked answers still pass, how many *recipes* explain any
change, and the effect on paired results. A failed case is a
counterexample. Passing cannot certify an unrestricted identity.

## Restarting three admission learners on 14 December

Three processes for order 58153 stopped after the eighth
hour. Their sessions were no longer available, the runner
locks were free, and the most recent journal writes were
several minutes old. The process manager had many open
sessions. I have no exit code or Lisp diagnosis for these
stops. I preserved the last states, journals and progress
logs, checked the state and prefix hashes before resuming,
and used `admission-run.py` with the original commands
and `--resume`. The clock resumes from committed agenda time.
The pause and process startup are external.

| Arm | Last committed job | Elapsed agenda seconds | Committed cells | Uncommitted journal bytes |
|---|---:|---:|---:|---:|
| `p58153` | 8,315 | 30,593.56 | 392,280,833,928 | 0 |
| `a58153` | 7,952 | 30,800.56 | 432,820,939,190 | 0 |
| `b58153` | 8,799 | 31,397.66 | 384,577,779,306 | 0 |

For each, [recovery.py](recovery.py) checks the digest of the entire
committed prefix in the resumed learner,
and compares the progress lines on both sides of the restart.
Here I joined the two progress logs at the second initialization
line, excluding the repeated launcher command. Startup reported
zero reload cells, with 7.100, 4.828 and 8.280 seconds
respectively for initialization including reload. None had
a complete or partial event beyond the checkpoint on disk.
In-flight work and buffered writes that never reached the
journal cannot be measured. Any return estimate omitting that
expense is optimistic. A resumed job is not another seed.
The study continues to use the same orders and endpoints.

## How often does more training improve a release?

This is a retrospective accounting of the X5 releases in the
report. Its definitions use the existing two endpoints and
arms. Count every run of the original, replica, cross, trace,
function, admission, consequence, specialized and two outside
studies. Keep each study separate. Do not treat the orders or
profiles of one population as new samples of task difficulty.
Some populations were designed in light of earlier results.
The last three studies even use the same evaluation cases.

For each learner at one hour and ten, compute cold to library,
library to full, and cold to full on the same ordered problems.
Measure adding back each guidance component by its one-at-a-time
omission where it exists. Check which learners ever use a wake
bank and which actually change service with the word policy.
Compare the ten-hour library and deployed service with the same
learner at one hour. Count both directional changes, errors,
the common-success price, all service charges, the sum on
misses, training and the cost to restore for service. Compare
answers and work at the granularity of a recipe too.

Report the number of learners in each comparison that cost less
to serve, that also have at least as many checks and at most as
many errors, and that retain every earlier check without any
new error. Charge the additional training and one restoration
for the relevant release when computing repayment. A cheaper
service alone cannot establish repayment after one workload.
Keep the independent held-out judge out of service charges.
Resample task recipes within a study, taking all learners and
both input laws together for a recipe. Use the original service
judgments for comparability and report the subsequent extra
checks as a separate sensitivity test. These comparisons do
not choose a new release or an omission to deploy.

## Checking the use of conflicts in released searches

The retrospective balance for the first 36 ten-hour releases
shows an improvement in service cost on 33 when conflict
reuse is enabled. It also shows some new wrong answers.
A lower cost on common successes does not settle whether
search used a valid elimination. Recheck the actual proof at
the point of reuse.

Repeat the full service arm, with no change to the inputs,
settings, order or worker functions. Use SBCL's `trace` to
observe the X5 scorer at the two endpoints. Compare every
deterministic service field against the original. Record
how often the solver reuses an earlier pair of rows and
how many distinct records it uses. Include successful searches,
abstentions, failures and cutoffs. Treat the extra checking
as judgment, outside the solver's meter. Compare each scored
answer to the stored `no-conflicts` control on the same release.
Keep the first five studies separate from subsequent runs.
Use the same procedure on later releases where available.

* For every returned conflict used for rejection, verify that
  it belongs to that problem, the demanded outputs differ,
  and all proposed coordinates coincide.
* Under a guard, both rows must belong to the exact support
  being searched. For an address, both reads must be in bounds
  and they must yield equal values.
* Count a completed rejection only at the return. A search
  cutoff can interrupt an attempt. Do not equate conditioning
  on use with randomized assignment. The paired comparison on
  all service tasks measures the intervention. Looking at its
  individual failures can explain how much of a general
  correctness claim it supports.

The proof concerns expressions that have no other way to
distinguish those rows. It cannot certify acceptance of the
next fit. Do not tune a route, price or gate on the replays.

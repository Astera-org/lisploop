# v2 integration audit: reflection, coarsening, and the remaining loop

12 December 2026. Audited revision: `2e896cdcfb2ad718bc82706ee92599b8cdb196c4`.

## Verdict

**There is real integration and real search amortization, but not yet the general, self-improving synthesis system described by the prompts.** Reflection produces executable library entries; those entries can become coordinates, higher-order constructs, vocabulary words, and guarded search opportunities. Vocabulary-guided search demonstrably pays on the composition battery. These are substantial improvements over a collection of disconnected experiments.

The missing connections are consequential:

- Reflection is mostly a host-controlled, bounded extraction and consolidation pipeline. Calling the synthesizer to fit guards is self-application, but not the store self-description proposed in X8.
- Library compression and abstract reachability reduce effective depth and branching on some distributions. General local conflict learning, UIP/DIP explanations, and learned execution separators are not integrated into the main search.
- Coarse requirements exist, but aggregate and multi-step fold holes generally receive little informative backward restriction. The general interface is ahead of the general inference mechanism.
- The latest three-pass curriculum test is an integration test, not X5's autonomous one-hour/ten-hour compounding experiment. Its controls do not isolate the marginal contributions of the five stages.
- X6 remains incomplete: higher-order extraction is useful but structurally restricted; abstraction modulo justified equivalence and discovery of fresh-row-valid two-function laws are not established.
- Two reproduced correctness defects threaten a persistent loop: stale exhausted memo entries across search-bound changes, and mutable library entries shared by `fresh-kernel`.

**The strongest current claim is bounded, distribution-dependent reuse, with encouraging composition and ARC transfer results. “Generally amortizes search,” “learns its own local search calculus,” and “logarithmically reduces the search space” are not supported by the present implementation or gates.**

## Scope and evidence

The [reproduction directory](v2_integration_audit/README.md) contains scripts, logs, a hashed source manifest, and a navigable Markdown index. The initial corpus contains 107 Markdown and 388 Lisp files, including historical snapshots and sandbox copies. I surveyed the document corpus, followed the active architectural requirements into the current Lisp, and examined historical designs to distinguish deliberate deferrals from omissions. This is not a claim of line-by-line verification of every historical snapshot or reproduction of every historical experiment.

The principal specifications are [the original v2 prompt](plan_v2_prompt.md), [prompt4](prompt4.md), [plan_v2c](plan_v2c.md), [reflection](reflection.md), [topological synthesis](topological_synthesis.md), and especially [coarsening, physics and biology](coarsening_physics_and_biology.md). [LINEAGE](LINEAGE.md), the research reports, previous audits, and owner rulings supply provenance, not substitutes for current measurements.

Implementation review covered the current store, evaluator, terms/types, library/kernel state, certificates and probes, laws/reorientation, search routes and scheduler, derivation record, reflection, vocabulary/wake, task acceptance, tests, and gate drivers. Findings below distinguish **measured**, **source**, and **proposed** evidence. No kernel implementation was changed. Pre-existing untracked audit material was left alone.

## 1. Measurements on the current revision

### Basic contracts and public floor

| Run | Result |
|---|---|
| `make -C v2 test` | 123 tests, 42,478 checks, zero failures |
| Public LF250, 250 tasks | 125 sound, 7 impostors, 4 underdetermined, 114 unsolved; 6,392,095,693 cells |
| Public DreamCoder lists, 217 tasks | 170 sound, 7 impostors, 14 underdetermined, 26 unsolved; 1,344,374,141 cells |
| Public SyGuS, 109 tasks | 36 sound, 1 impostor, 2 underdetermined, 70 unsolved; 1,408,427,546 cells |
| Public 1D-ARC, 900 tasks | 178 sound, 28 impostors, 28 underdetermined, 666 unsolved; 13,972,996,396 cells |
| X9 | Passed; selective tasks 8/8, zero impostors; analogy and capped map-search checks pass |

All four public gates pass against their recorded floors. “Passed” does not mean absence of impostors. These public runs establish the current baseline, not the marginal benefit of reflection. See [tests](v2_integration_audit/results/tests.txt), [public](v2_integration_audit/results/public.txt), and [X9](v2_integration_audit/results/x9.txt).

### X4: vocabulary and wake really help this distribution

Measured on all 339 held-out tasks, with the harness's pinned 51-entry library:

| Arm | Sound | Impostors | Underdetermined | Unsolved | Search cells | Search wall seconds |
|---|---:|---:|---:|---:|---:|---:|
| Early comparison | 299 | 6 | 24 | 10 | 1,263,317,626 | 40.2 |
| Wake | 308 | 2 | 27 | 2 | 939,068,667 | 69.0 |

Vocabulary construction adds 11,474,714 cells and 2.2 seconds. Including that construction, wake uses approximately **24.8% fewer cells**; search alone saves 25.7%. It nevertheless takes more wall time in this run. The large label bill—234,037,919 cells—makes the distinction between abstract work and host execution cost important.

These runs overlapped other audit jobs, so their wall times are descriptive, not a controlled timing comparison. They do not establish a wall-time regression or the original plan's 3× speedup. The pinned library also has historical manual replacements documented by the repository; this is not a new recovery of every entry from primitives. The owner's [X4 relaxation](../v2/notes/x4-gate-relaxed-2026-12-03.md) is explicit and must not be misrepresented as an unauthorized gate change.

Logs: [early](v2_integration_audit/results/x4-early.txt), [wake](v2_integration_audit/results/x4-wake.txt). Per-task outputs are archived alongside them.

### X7: reflection is not a uniform improvement

The full-budget four-column run uses `cold-p4`, `placebo`, `struct-noreplay`, and `full`, with all tasks and folds. It is not the full factorial/default arm suite; in particular it does not independently identify memo, replay, guards, or wake effects.

| Suite | Cold sound / impostors | Full sound / impostors | Cold total cells | Full total cells, including reported learning | Full change | Mutual-solve speed ratio |
|---|---:|---:|---:|---:|---:|---:|
| Replay control | 10 / 0 | 10 / 0 | 23,366,432 | 21,532,108 | −7.9% | 2.21× |
| Lifted | 102 / 2 | 103 / 3 | 258,583,963 | 260,978,412 | +0.9% | 1.06× |
| DreamCoder lists | 170 / 7 | 174 / 6 | 1,344,374,141 | 1,499,655,626 | +11.6% | 0.77× |
| LF250 | 125 / 7 | 126 / 3 | 6,392,095,693 | 6,690,470,906 | +4.7% | 1.27× |
| 1D-ARC transfer | 178 / 28 | 327 / 24 | 13,972,996,396 | 11,944,794,316 | −14.5% | 1.26× |

The [complete log](v2_integration_audit/results/x7-4col.txt) reports a passing gate. ARC transfer is the strongest positive result: 149 additional sound solves, four fewer impostors, and 14.5% lower reported total work. The structural arm without replay reaches the same verdict counts and almost the same cost, which locates this gain primarily outside replay. LF250 illustrates why mutual-solve ratios and total workload must both be reported: its mutual subset gets cheaper while its whole workload gets more expensive. On lifted tasks, the placebo gives 104 sound / 2 impostors at 241,756,694 cells, outperforming full on all three aggregate measures. That is evidence against attributing the lifted gain to informed reflection alone.

The ARC transfer fixture first synthesizes 37/40 boundary tasks soundly at 19,721,058 search cells. Its five learned landmark guards admit 100% of ARC tasks, 0.5% of DreamCoder, and 3.6% of LF250. This is strong separation on these corpora; it is not yet proof of general utility prediction or separation learned without engineered features and probes.

### What X7's gate actually establishes

Source: [gate driver](../v2/gates/x7.lisp), especially its final gate calculation.

The gate requires zero `:defects`, no aggregate full-versus-cold sound-count regression by suite, and at least one non-replay suite with either fewer total cells **or** mutual-solve ratio above 1.05. Defects are not impostors. It does not require preservation of each formerly sound task, an impostor ceiling, improvement over placebo, or lower total cost on every suite.

In the four-column run, separate `:memo` and `:replay` arms are absent. The driver's replay/memo check consequently remains true without testing those two independent reductions. Do not read its printed “yes” as an independent memo/replay result from this run. Default X7 arms also do not make wake part of every full-loop comparison; `full+wake` is a distinct option.

Reported learning cells are incremental consolidation costs. They do not include all search that produced the training history; the ARC Stage-1 search is printed separately. This is a legitimate reuse accounting convention, but it is not the end-to-end primitive-to-library accounting required for X5. Host extraction, compilation, and some proxy scoring also need wall-time accounting. X7 deletes its temporary worker directory, so this audit retains the aggregate log but cannot reconstruct every worker's learned library from that log alone.

## 2. Integration against the latest five-stage proposal

### Stage 1 — One reusable library: substantially implemented, with provenance-dependent scheduling

**Source.** `reflect-record` extracts reusable terms; retained ASTs and compiled entries allow them to execute inside ordinary synthesis. Coordinates can expose useful distinctions, and higher-order entries can create subproblems. This is substantive integration, not mere replay.

However, entry provenance still changes the search language available at a particular hole:

- `eval-one-root-coord` excludes `:found` and `:replay` origins from its root-coordinate path.
- `positional-landmark-term-p` selects a particular unary sequence-to-scalar shape containing `where` and excluding `gather`.
- `aggregate-functions` excludes entries whose note is `:reflected`, not just a semantically defined class of invalid aggregates.
- `omit-from-bank-p` applies guard, child-replay, and reflected sequence-entry restrictions, including under exploded scalar children.

Sources: [synth](../v2/synth.lisp), [reflect](../v2/reflect.lisp), [library](../v2/library.lisp).

These restrictions can be sensible protections against search explosion. They are nevertheless explicit heuristics, not consequences of a single learned applicability calculus. A useful audit is to register identical programs under different provenances and compare their route availability and cost. The intended end state needs semantic eligibility plus measured utility, with provenance retained for accountability rather than silently determining capability.

### Stage 2 — Abstraction: real compression, restricted higher-order generalization

**Source.** First-order anti-unification shares structure across accepted terms, respects binders, restricts hole arity, and applies savings/support tests. It is a genuine way to shorten later searches.

Its search is bounded and syntax-led: `extract-au-items` considers the first 20 unique terms per head bucket; `collect-subterm-pools` excludes paths through scan/fold; `split-hof-spine` excludes `if`, `try`, and `fold`. `register-hof-candidate` explicitly declines simple map and simple gather/where shapes under its structural thresholds. `pull-hof-node` handles a useful selected construct set; it is not a generic interpreter for pulling requirements through arbitrary higher-order programs.

**Measured.** The boundary probe extracts a `tabulate` lambda spine but not a `fold` lambda spine. That establishes a specific restriction, not failure of every fold-related route.

Consequently, “we can learn a window/scan construct” does not imply “we have general higher-order abstraction,” and does not establish X6's `:map` rediscovery gate. There is also no search over all equivalent representatives when generalizing. The plan itself distinguishes representative-based AU from AU modulo the store's equivalences (§5.4); that distinction still matters.

### Stage 3 — Self-synthesized scope guards: genuine self-application, engineered supervision

**Source.** The kernel really calls `solve-task` to synthesize Boolean guards. But the meta-language is the selected Boolean grammar, and its inputs are 12 hand-written problem features: return/input types, sequence-length agreement, nonnegativity, zero density, entry definedness/nonconstancy, and index bounds. These are not the learned vocabulary generally lifted onto problem spaces.

The ten `*guard-probe-specs*` deliberately cover sparse/zero/nonnegative and related list regimes. Training support supplies positives; some labels come from structural validity conditions. This is not equivalent to observing counterfactual cells saved by each entry on each problem.

`quotient-guard-observations` labels a feature bucket positive if at least one observation succeeds and `32 * wins >= count`. **Measured:** one success and 31 failures with identical features become 32 positive target rows. The solver then exactly fits the constructed target. It has not discovered that all 32 original uses were beneficial. This may be a deliberate recall preference; documentation should state it as such.

`vet-entries-counterfactually` is a useful real leave-one-out mechanism. However, validation tasks are optional, normal X7 reflection does not supply them, and the comparison counts solver outcomes rather than independently checked held-out correctness. Consolidation admits `solved-entries` after its reflection/vetting step. Thus per-entry causal utility validation is not a universal admission invariant.

`run-guard-reserve-pass` runs when the first root is exhausted and budget remains. It is not a protected baseline share guaranteed before the guided search can consume the budget. A false guard can therefore still be consequential under a finite task budget.

Sources: [reflect](../v2/reflect.lisp), `problem-guard-features` in [synth](../v2/synth.lisp), [task](../v2/task.lisp). The [probe log](v2_integration_audit/results/probes.txt) demonstrates the quotient behavior directly.

### Stage 4 — Coarsening and backward reachability: useful, not generally conservative inference

**Source and measured.** Vocabulary discovery can use live library projections and additional types; Knuth-style forward/backward costs handle unary and binary transitions; the wake path is attached to actual banks. X4 shows that this integration saves work.

Four limits prevent the stronger interpretation:

1. **Empirical transition coverage is not proof.** `kw-compile-unary-edge` and its binary counterpart compile observed masks. Defaulting unseen inputs to full uncertainty does not cover a rare transition from an already-seen abstract input bucket. The resulting reachability cost is not automatically an admissible lower bound. `kw-skip-candidate-p` can decline an unevaluated candidate on this information. Exact final verification protects a returned answer's row fit, not the completeness of the search that failed to find one. This is a source-level risk; this audit did not construct a new lost-solution counterexample for that path.
2. **Lossy holes remain weakly constrained.** Aggregate element requirements start with full integer masks; they do not generally project sequence preimages into useful element restrictions. Fold masks are generally full, with informative tightening for the singleton case in `seed-fold-singleton-mask`. Selection's exact alignment fibers are stronger, but are not a general learned pullback through lossy computations.
3. **Abstract support is bounded.** Core transition propagation handles unary/binary edges; arbitrary higher arities and higher-order state transitions are not covered by that same mechanism. Wake requires explicit enabling and appropriate library/vocabulary state; it is not the universal public cold-search path.
4. **Word selection optimizes a proxy.** Replay uses small banks/row samples and fixed relative weights. Curriculum vocabulary rebuilding uses expected heuristic cost over sampled pairs, rather than observed held-out task savings. These are useful objectives to test, not demonstrated universal measures of vocabulary utility.

Sources: [wake](../v2/wake.lisp), [vocab](../v2/vocab.lisp), aggregate/fold routes in [synth](../v2/synth.lisp). The contract in [probe](../v2/probe.lisp)—tested knowledge may propose/order but cannot justify universal exclusion—should govern this boundary too.

### Stage 5 — Closed loop: an orchestrator and a curated test, not X5

`consolidate-curriculum-pass` combines reflection, solution admission, restricted reorientation, and vocabulary rebuilding. That is valuable plumbing. The normal code does not yet provide the persistent autonomous agenda of plan §7.5, with exploration choices, ambiguity-directed probes, utility-based retirement, checkpoint/restart, and one-/ten-hour accounting.

`TEST-STAGE5-CLOSED-LOOP-THREE-PASS-CURRICULUM` passes. Its passes deliberately teach arithmetic/list operations, boundary landmarks, and window examples before testing six related compositions. Its controls change several mechanisms at once: the active comparison lacks vocabulary/wake/guards/solvers/policy, while the closed-loop arm gets them. Positive consolidation work is asserted but is not included in its final task-cost comparison. It demonstrates that the machinery can cooperate on this curriculum; it neither measures long-horizon compounding nor attributes gains to each stage.

Source: [reflection implementation](../v2/reflect.lisp), [curriculum tests](../v2/tests/x7.lisp).

## 3. Topology, local policy, UIP/DIP, and the logarithmic claim

There are several distinct reductions, and the documents sometimes slide between them:

| Mechanism | Current status | What it actually buys |
|---|---|---|
| Observational equivalence | Core, active | Merges programs with the same observed value column |
| Reusable library names | Active | Replaces a repeated computation by a shorter available term |
| Vocabulary quotients | Active when enabled | Predicts possible labels and remaining abstract cost |
| Exact dependency/fiber tests | Active in selected routes | Refutes or factors a requirement on its actual rows |
| Learned scope guards | Active for selected entries | Changes applicability/scheduling using engineered features |
| General explanation-based conflict learning | Missing from current main loop | Would reuse a failure across related completions |
| Learned separator/extension-variable discovery | Partial coordinates/charts; no general loop | Would factor coupled searches around a sufficient intermediate state |
| Across-space graph matching | Implemented and tested in X9 | Finds a capped map/analogy; not automatically integrated into reflection |

The derivation record holds parent problems, requirements, outcomes, costs, classes, paths, reasons, and route steps. It does **not** hold a causal implication graph of assumptions, inference witnesses, and conflict causes from which general UIP/DIP clauses can be derived. A reason tag such as an empty fiber is not that graph. v1 contains nogood machinery; its existence in the repository is not evidence that v2's local search uses it.

`find-split` combines already-enumerated partial-fit branch classes and a guard from a shared bank. It is not a general recursive partitioning of the grammar/search space into independently searched branches. Chart routes can quotient supports and reduce contexts, but their bounded coordinate search is not discovery of arbitrary clique separators. `wl-refine`, map search, and operator analogies exist in the store/X9 path; they are not general callers inside ordinary reflection/AU.

The strongest topological insight survives: finding a useful intermediate coordinate can change the problem, not merely enumerate the same trees faster. What has sagged is the **discovery and reuse loop for that coordinate and its proof of sufficiency**, especially for local failures and lossy computations.

Neither a guard nor a quotient alone establishes logarithmic search. Repeated balanced cuts can give logarithmic decision depth under specific assumptions; they do not make finding the cuts, synthesizing each branch, or solving arbitrary programs logarithmic. Likewise, a library name reduces description length for reusable structure, not the worst-case complexity of open synthesis. Benchmarks need to measure separator width, shared-hole coupling, quotient cardinality, depth, and branching separately.

The [graph-isomorphism note](graph_isomorphism_20261211.md) should also be read narrowly. Equality of computed columns is not graph-isomorphism search; AU is generalization, not isomorphism. Ordinary graph isomorphism has a [quasipolynomial algorithm](https://arxiv.org/abs/1512.03547); it should not be casually described as NP-hard. The familiar [WL bound for neighborhood-aggregation GNNs](https://arxiv.org/abs/1810.00826) does not establish the same limitation for every transformer or hypergraph model. These analogies suggest experiments; they do not supply a complexity guarantee for the kernel.

## 4. Reproduced defects and evidence-boundary hazards

### A. Exhausted memo entries survive a larger search bound — high priority

**Measured.** Solve $x \mapsto 2x$ with grammar `{+}`, no constants, memo enabled, and maximum size 1: unsolved, ten cells. Raise maximum size to 5 in the same kernel: still unsolved, ten cells. Clear the memo and repeat at size 5: solved by `(+ x x)`, 25 cells.

The memo scope key includes substantial grammar/library/context information but omits the maximum-size bound. A negative result means “exhausted this search regime,” not “no program exists.” A growing agenda will naturally change bounds, making this directly relevant to X5.

**Proposed fix:** scope negative entries by the complete exhaustion regime, or record proven coverage and reuse only when it covers the new request. Positive candidates can be independently replayed/revalidated. Add the supplied bound-change probe as a regression test; also audit operator versions, policy restrictions, and resource-cutoff versus true-exhaustion distinctions.

### B. `fresh-kernel` shares mutable entry objects — high priority

**Measured.** An entry in a child kernel is `eq` to the parent's entry. Changing its guard in the child changes the parent's guard to `FALSE`.

The library hash table is copied, its mutable values are not. This undermines isolation of in-process ablations and persistent curriculum forks. It does not establish contamination of the X7 numbers here, whose workers use separate processes.

**Proposed fix:** immutable definitions with per-kernel mutable annotations, or explicit copying of mutable entry state. Test child guard changes, compiled guard caches, and admission/eviction independence.

### C. Sampled laws are unsafe as general normalizers — high priority before X6

**Measured with an existing instrument.** Re-ran [the prior law audit](claim_c_audit/exp_l_laws.lisp) on current v2 at size 5. It collects 199 laws / 311 rewrite rules, then applies them to 436 previously recorded sound programs. Of the changed programs, 9 LF250, 6 DreamCoder, and 98 ARC programs no longer fit their original task rows: **113 failures**. SyGuS has zero in this run.

One concrete failure is rewriting `(try (mod v0 (* v0 v1)) v1)` to `(mod v0 (* v0 v1))`: agreement on sampled defined inputs does not justify dropping fault recovery. See [full output](v2_integration_audit/results/laws-size5.txt).

This is an explicitly applied normalization experiment, **not** a claim that default synthesis currently rewrites all answers this way. It matters because X6 proposes equivalence-aware abstraction: feeding these rules into that process would convert empirical coincidence into false equivalence.

**Proposed fix:** consumers must respect law grade, guards, operator versions, definedness, and binder substitution. Certified equality may justify elimination; tested equality may propose a candidate subject to exact checking and fallback. Do not promote the raw sampled rule list into a global congruence oracle.

### D. Other hazards are limitations, not demonstrated new failures

The empirical wake masks, highly permissive guard bucket labels, provenance-specific eligibility, and limited reserve behavior are source-backed concerns. This audit separates them from the two new reproducible state bugs and the reproduced law-normalization failure. A passing or failing benchmark alone does not establish malicious patching, and I found no basis for attributing intent.

## 5. Where the goals have sagged

The recurring pattern is **a valid mechanism, followed by a narrower consumer and an accommodating test**:

- “One library” becomes several origin-sensitive admissions and exclusions.
- “Learn local applicability” becomes Boolean synthesis over fixed features and curated probe distributions.
- “Backward coarse requirements” becomes useful reachability plus mostly unconstrained lossy holes.
- “Compound across curricula” becomes a selected three-pass integration test.
- “General topology/UIP/DIP” becomes dependency checks, charts, and split fitting without an explanation-learning loop.
- “Classes support algebraic abstraction” still encounters the unsafe sampled-law boundary.

These are reasons to strengthen contracts and experiments, not to throw out the implementation. Basic container forms and host implementations of exact store operations are legitimate bootstrap choices. The problem is when a selected pattern or experiment is used to close a broader architectural requirement without measuring the gap.

Documentation also needs a current status map. The current README's opening claims coexist with older “not built” text about records, matching, and other now-partly-built facilities. Historical notes should retain their dates; the active README should link a single present-tense capability matrix. The owner-approved X4 relaxation and later size-order decisions should remain explicit. Removing a strict size-order restriction can be a practical choice, but it does not preserve a claim of general minimality automatically.

The physics/biology document is most useful as a research program: useful coarse states, selective retention, and organization across scales. Its analogies do not make an empirical abstract transition table conservative or establish autonomous adaptation. Those need kernel contracts and measurements.

## 6. Remaining work for plan_v2c

### X5 — Compounding over hours: not complete

Preserve the actual gate: start from primitives and task data only; run the agenda for one and ten hours; recover the target function set without hand-written entries; report per-kind discovery rates, held-out solves, per-entry ablations, and cheaper later tasks.

Recommended order:

1. Fix memo exhaustion scope and kernel isolation. Define stable operator/library versions and checkpoint all state needed to resume: entries, evidence, vocabulary, policies, memo coverage, utility, and random state.
2. Implement the persistent agenda of §7.5. It must select among task solving, abstraction, reorientation, law/guard work, and informative probing, with bounded accounts and a real fallback share. A script that repeatedly calls the existing fixed curriculum is not enough.
3. Make utility admission universal or explicitly record exceptions. Validate solution admissions as well as reflected candidates. Use nested held-out data for policy/entry selection; keep the final test set untouched. Evaluate entry interactions as well as leave-one-out effects.
4. Account for both incremental reuse and full acquisition. Report training synthesis, failed meta-search, probing, vocabulary rebuilds, lookup, verification, memory, and wall time. Mark arbitrary proxy weights as proxies.
5. Freeze the recovery target and publish the kernel-found fraction under the plan's definition: no operator whitelist, recursion schema, trace-shaped rows, or hand-written entries. The old 2.5% in the plan is historical, not a measurement of this revision.
6. Run independent seeds/orders and shifted curricula. Compare cold search, replay-only, passive library, policy-only, and complete loop under equal total resources. Preserve per-task transitions and snapshots at fixed intervals.

Success requires demonstrable cumulative net savings, not just a larger library or six cheaper selected tasks. Separate discovery of a correct function from a finite-row fit and from useful amortization of its acquisition cost.

### X6 — Depth two: partially prepared, not demonstrated

The AST/compiler, function-valued terms, instance-space machinery, and higher-order extraction are useful prerequisites. Remaining work:

1. Define function spaces with explicit observational scope and fresh-function/fresh-input validation. Functions agreeing on one small table are not interchangeable everywhere.
2. Repair the law/evidence boundary before normalizing or generalizing modulo laws. Handle faults, guards, and binder-safe substitution.
3. Replace structural exclusions with bounded eligibility based on types, free variables, semantics, and utility where possible. In particular, explain or remove the simple-map rejection for the X6 experiment; support fold/map interactions beyond the single-spine cases.
4. Implement bounded AU across justified equivalent representatives, rather than only the first representatives in head buckets. Charge that search separately and retain a cheap fallback.
5. Run the literal gate: rediscover `:map` with positive total description-length saving, and discover at least one two-function law, such as a correctly scoped map-fusion or fold-over-map law, that survives fresh rows/functions. Do not encode the target law or its abstraction schema in the fixture.
6. Show that the discovered abstraction/law changes subsequent synthesis cost. An algebraic identity that is stored but never consumed does not close the amortization loop.

### X8 — Self-description: still exploratory and largely absent

Current meta-synthesis is self-application at the host level. X8 asks for a different artifact: store operations written as VM programs, with at least one posed as a synthesis task. General DSL execution cannot currently inspect and transform the whole solver/store state through such a program interface.

A useful first experiment is one small operation—e.g. reindexing a finite column or testing a finite functional dependency—over an explicit immutable encoding of rows/maps/values. Write a reference VM implementation, synthesize one operation from examples, test fresh structures and fault cases, and compare against the host primitive under equal accounting. Keep learned implementation selection off the critical path until it pays. Do not require the complete kernel to interpret itself to finish the exploratory experiment.

This should follow the evidence and isolation fixes; X8 need not block X5. Conversely, calling `solve-task` from `learn-scope-guards` should not be used to mark X8 done.

### Local topological policy: a separate missing workstream

X5/X6 alone will not supply UIP/DIP. Add causal witnesses to the derivation record, then implement one narrow, exact conflict-generalization consumer. Measure whether a learned separator rules out a family of completions or merely the failed tree. Later extend to guard-conditioned sufficient coordinates and shared-hole cuts.

Use benchmarks with independently controlled separator width, serial bottlenecks, shared-wire diamonds, and lossy folds. Hold out structural families and coordinate encodings. Compare against observational equivalence and simple context reduction. This makes the topological thesis falsifiable without promising a universal logarithmic solver.

## 7. Acceptance criteria for the next integration claim

Before describing this as general reflective amortization, require:

- Independent state and correctly scoped negative caches.
- A documented boundary between certified elimination and tested prioritization, with an enforceable fallback budget.
- Admission and retirement based on measured utility, including acquisition costs and interactions.
- End-to-end experiments coupling library, vocabulary, local policy, and agenda, with matched-resource ablations.
- Per-task regressions, impostors, total work, wall time, and learning cost beside mutual-solve speedups.
- Actual X5 and X6 artifacts, and a separately labeled X8 experiment.

The right next move is to close these few semantic and experimental gaps. Adding another narrowly successful route without these contracts would make the original concern harder to resolve, even if every existing gate stayed green.

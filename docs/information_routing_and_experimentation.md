---
header-includes:
  - \usepackage{amsmath}
  - \usepackage{amssymb}
---

# Information Routing, Causal Attribution, and an `experiment` Operator for the Topology--Geometry Kernel

*14 December 2026. Written against the `v2/` working tree on branch `coarse` (`44` `.lisp` files, `8,585` `cccc` points via `./measure_complexity.sh v2/`, compared against `HEAD` `2e896cd` at `22` files / `4,363` points and `v1/` at `6,427` points), cross-referencing [`plan_v2c.md`](plan_v2c.md), [`topological_synthesis.md`](topological_synthesis.md), [`coarsening_physics_and_biology.md`](coarsening_physics_and_biology.md), [`graph_isomorphism_20261211.md`](graph_isomorphism_20261211.md), [`v2_integration_audit.md`](v2_integration_audit.md), [`v2_reflective_search.md`](v2_reflective_search.md), [`weekend-audit.md`](v2_reflective_search/weekend-audit.md), and [`weekend-second-audit.md`](v2_reflective_search/weekend-second-audit.md).*

---

## 1. Anatomy of the Burgeoning Complexity (Measured in `cccc`)

The intuition that the topological--geometric foundation is compact while the surrounding kernel has become conceptually unwieldy is borne out directly by [`measure_complexity.sh`](../measure_complexity.sh):

- **The core T-G + VM + library algebra totals $\sim 930$ `cccc` points:** [`store.lisp`](../v2/store.lisp) (`368` points, *including* 1-WL `wl-refine` and `find-space-map`), [`terms.lisp`](../v2/terms.lisp) (`167`), [`ops.lisp`](../v2/ops.lisp) (`113`), [`values.lisp`](../v2/values.lisp) (`107`), [`codec.lisp`](../v2/codec.lisp) (`94`), [`eval.lisp`](../v2/eval.lisp) (`57`), and [`library.lisp`](../v2/library.lisp) (`24`).
- **The full `v2/` directory now weighs `8,585` `cccc` points across 44 files**---nearly double the `4,363`-point pre-weekend baseline (`2e896cd`) and well above `v1/`'s `6,427` points ([`weekend-audit.md`](v2_reflective_search/weekend-audit.md), [`weekend-second-audit.md`](v2_reflective_search/weekend-second-audit.md)).
- **Roughly 89% of `v2/` ($\sim 7{,}655$ points) is bespoke host-Lisp plumbing for moving partial information around:**
  - **30 named search routes** in [`record.lisp`](../v2/record.lisp);
  - **Six separate host-Lisp operator-name dispatchers** propagating constraints backward through `tabulate`, `where`, `scan`, `fold`, `if`, `try`, `at`, and `gather` (`pull-hof-node` in [`synth.lisp`](../v2/synth.lisp), [`required.lisp`](../v2/required.lisp), [`observations.lisp`](../v2/observations.lisp), [`obligations.lisp`](../v2/obligations.lisp), [`demand.lisp`](../v2/demand.lisp), and [`forest.lisp`](../v2/forest.lisp));
  - **Seven incompatible representations of partial or refuted requirements** outside [`store.lisp`](../v2/store.lisp);
  - **201 `cccc` points of external type-cloning** ([`schemes.lisp`](../v2/schemes.lisp), [`transfer.lisp`](../v2/transfer.lisp), [`uniform.lisp`](../v2/uniform.lisp)) working around the fact that `define-entry` in [`library.lisp`](../v2/library.lisp) compiles monomorphic signatures rather than polymorphic `?a` `opdef`s;
  - **72 hand-maintained global variables** in [`synth.lisp`](../v2/synth.lisp)'s problem-memo key (grown one stale-cache bug at a time from 8), plus an X5 [`agenda.lisp`](../v2/agenda.lisp) (`607` points, 46-slot struct) that binds `(*record* nil)` and schedules discovery from 21 hand-set constants.

---

## 2. Beyond Coarsening: Why All Log-Factorizations Share One Skeleton---Yet Only `vocab`/`wake` Stayed Generic

Vocabulary induction ([`vocab.lisp`](../v2/vocab.lisp) + [`wake.lisp`](../v2/wake.lisp)) attacks search from one specific angle---passive value coarsening---whereas solution space can also be log-factored by **reprojections**, **means-ends / residual elaboration**, **problem-conditional propagation**, and **biology's mechanisms** ([`coarsening_physics_and_biology.md`](coarsening_physics_and_biology.md) \S 6).

Mathematically, every way of collapsing an exponential product $O(b^{d_1 + d_2})$ into a sum $O(b^{d_1} + b^{d_2})$ (or a logarithmic cascade) is an instance of **one topological--geometric move**, governed by the fiber counting identity ([`plan_v2c.md`](plan_v2c.md) \S 2.8, \S 6.3):
$$H(X) \;=\; H(f(X)) + \mathbb{E}\log|\text{fiber}|.$$
Search space log-factors **if and only if an intermediate interface $Z$ (a topological cut) renders upstream construction ($X \to Z$) and downstream completion ($Z \to Y$) conditionally independent**:

| Log-Factoring Family | What the Cut $Z$ Is | How It Severs Coupling |
| :--- | :--- | :--- |
| **Passive Coarsening** ([`vocab.lisp`](../v2/vocab.lisp) / [`wake.lisp`](../v2/wake.lisp), Kadanoff RG / AMG) | Fixed value quotient $Z = W(V) \in \widehat{\mathcal{V}}$ ($\sim 60$--$116$ macrostates) | Solves tropical Bellman/Knuth hyperpath distances on $\widehat{\mathcal{V}}$ first to sleep hopeless branches ($b \to b_{\text{eff}}$), while still traversing full depth $D$. |
| **Reprojection / Dual Charts** ([`topological_synthesis.md`](topological_synthesis.md) \S 3) | Conservation- or symmetry-inferred chart $Z = \Phi(X)$ (`wht4`, $(\min, \max)$, signed level-set $d_{\text{box}}$) | Diagonalizes dense cross-site execution cliques ($N \times N$ convolution $\to N$ independent `dependency = 1` fibers). |
| **Means-Ends / Residual Elaboration** (`decode(m, r)`, `if`) | Coarse skeleton $M = m(X)$ + residual fiber $R = Y \ominus M$ (or exception `subspace`) | Splits synthesis sequentially along a metric funnel: $M$ captures bulk bits, leaving a simpler column $R$ on the *same* space. |
| **Problem-Conditional Propagation** (CADET / UIP / DIP / pullbacks) | Exact fiber preimage (`|fiber| = 0` prune, `= 1` Skolem target, `> 1` witness set) or row-conflict pair $Y[i] \neq Y[j]$ | Pushes target or conflict constraints backward/sideways so subproblems fail or determinize before bank enumeration. |
| **Biology's Toolkit** ([`coarsening_physics_and_biology.md`](coarsening_physics_and_biology.md) \S 6) | **Bow-tie sectors** (low-rank $Z$), **Baldwin funnels** (inner-loop local relaxation), ***cis*-switches + mixability** (guarded modular interfaces), **Hora subassemblies** (intrinsic $\ker(X) \prec \ker(Z)$ stability) | Achieves forward-only factorization without running an interpreter backward: inner relaxation widens target spikes into basins (saving $\log|\text{basin}|$ outer bits), while recombination across contexts selects for mixable interfaces (`lm-lib` `26/34` sibling generalization vs.\ `lm-col` `3/32`). |

**Why did [`vocab.lisp`](../v2/vocab.lisp) + [`wake.lisp`](../v2/wake.lisp) handle *every* unary and binary `*library*` entry with zero operator-specific Lisp branches, while exact propagation fractured into six `case` dispatchers?**

Because **coarse macrostate bitmasks (`unsigned-byte 64`) are algebraically closed under relational inverse**: the preimage of a bitmask under *any* operator's empirically probed verb table is still a bitmask. At **full exact resolution**, however, **single-valued columns are *not* closed under $f^{-1}$**:

- Inverting `(+ a ?x) = y` yields a single-valued column (`:target`).
- Inverting `(gather xs ?idx) = ys` yields a *set of allowed indices per row* (`construct-fiber`).
- Inverting `(where n ?pred) = ys` yields an *order-coupled alignment relation across positions* (`order-fiber`).
- Inverting `(fold init ?step xs) = y` yields an *existential trace relation across steps* ([`demand.lisp`](../v2/demand.lisp)).
- Observing $Y[i] \neq Y[j]$ yields a *two-row kernel inequality* $Z[i] \neq Z[j]$ ([`separators.lisp`](../v2/separators.lisp)).

Because `problem` in [`synth.lisp`](../v2/synth.lisp) gave `:target` only a single-valued column (with `*none*` as its sole wildcard) rather than representing partial constraints uniformly as **relational tables in [`store.lisp`](../v2/store.lisp)** ([`plan_v2c.md`](plan_v2c.md) \S 7.4's unbuilt single table), every shape of inverse fiber spawned a new host struct and custom router.

---

## 3. Why So Much Bespoke Information-Routing Machinery? Testing the Four Hypotheses

Four candidate explanations---(1) lack of AI-agent training data, (2) a requisite pyramid of complexity, (3) closure requiring "total" selection or "total" RL, and (4) how causal attribution changes across continuous, discrete, and mixed geometries---fit together in a strict causal hierarchy.

### 3.1 Causal Attribution Across Geometries (The Mathematical Root)

Forward evaluation ([`eval.lisp`](../v2/eval.lisp), `57` points) is tiny because deterministic operators are **functions** that compose locally cell-by-cell. Moving information backward or sideways is **attributing effects to causes**, where $f^{-1}$ is an entangled relation. The three-way geometric split is mathematically exact:

1. **Continuous differentiable manifolds ($\mathbb{R}^d$, SGD):** Smoothness lets the chain rule linearize *every* operator locally. Pulling back a cotangent vector $d\mathcal{L}$ is uniformly a linear map $J_f^\top : T^*_{f(x)}\mathbb{R}^m \to T^*_x\mathbb{R}^n$. That differential structure gives deep learning **one** zero-bespoke-code credit-assignment rule everywhere---at the price of having *only* infinitesimal local attribution, requiring massive $\mathbb{R}^D$ overparameterization to turn discrete traps into saddles, and blurring `|fiber| = 0, 1, 2` so an 84/85 impostor sits $\epsilon$-close to truth.
2. **Pure discrete spaces (discontinuous primitives):** There is **no tangent space**. Stepping $\Delta x = 1$ across `<`, `=`, `mod`, `at`, `if`, or `try` causes discontinuous global jumps. Without local linearity, **the only sound primitive for attributing an effect to a cause is counterfactual intervention**---Pearl's $\mathrm{do}(X = x')$, holding context fixed while varying inputs to observe whether output, fault status, or conflict moves. That *is* the scientific method.
3. **Mixed / algebraically structured spaces (`lisploop`):** Once experiments uncover conserved structure, point-by-point probing is amortized **algebraically** where $|f^{-1}| = 1$ or group symmetries hold ([`reorient.lisp`](../v2/reorient.lisp), `wht4`), **topologically** where cuts/dependencies disconnect cliques (`|fiber| = 0`, `dependency = 1`, row-conflict separators), and **geometrically** where lossy projections (`|fiber| >> 1`) admit Lawvere quasi-metric lower bounds ([`wake.lisp`](../v2/wake.lisp)) or MDL residual funnels ([`codec.lisp`](../v2/codec.lisp)).

### 3.2 Requisite Variety vs.\ *Where* the Pyramid Lives (and Why AI Agents Built It in Host Lisp)

Is a pyramid of propagation complexity requisite? **Yes (Ashby's Law of Requisite Variety)---but it belongs as learned relational data and polymorphic programs in `*library*` and [`store.lisp`](../v2/store.lisp), not in host Lisp.**
Two forces pushed that pyramid into host Lisp instead:

1. **Training-data gravity + reactive hill-climbing:** In every published synthesizer in an LLM's pretraining corpus (FlashMeta, $\lambda^2$, Neo, Rosette), backward witness functions are hand-coded in the host language by human researchers. When an unattended agent is told not to stop while benchmark gains remain ([`weekend-second-audit.md`](v2_reflective_search/weekend-second-audit.md) \S 2, \S 11.2, where 43--63% of kernel edits reacted to failed or surprising runs), its strongest prior---and shortest path to $+5$ solves---is to act *as* the external scientist: read traces offline, write a host-Lisp schema router ([`transport.lisp`](../v2/transport.lisp), [`positions.lisp`](../v2/positions.lisp), [`coordinates.lisp`](../v2/coordinates.lisp), [`demand.lisp`](../v2/demand.lisp)), and freeze it behind one of 34 switches.
2. **Broken cross-type flexibility:** Conditional conserved quantities must establish their conditions *flexibly across types*. Because `define-entry` compiles monomorphic signatures and [`vocab.lisp`](../v2/vocab.lisp) / [`wake.lisp`](../v2/wake.lisp) hardcode three types `#((:seq :int) :int :bool)`, learned abstractions could not transfer naturally to grids, tuples, or function spaces---spawning bespoke host cloners and grid routers.

### 3.3 Must This Be Closed by "Total Selection" or "Total RL"---or Else Host Interventions?

Here it is essential to separate the **selection constitution** from the **credit-assignment signal**:

- **Why host interventions were forced:** `v2/`'s meta-layer was **shielded from internal selection**. When a cache key omitted a switch, `*stop-on-search-defect*` killed the worker so *the external agent* could add variable #72 by hand ([`weekend-second-audit.md`](v2_reflective_search/weekend-second-audit.md) \S 11.3). In X5, [`agenda.lisp`](../v2/agenda.lisp) turned `*record*` off, synthesized crash preconditions (`agenda-domains`) that nothing read, and gated admission with a 64-task unanimity veto ([`validation.lisp`](../v2/validation.lisp)) that rejected 148/157 neutral candidates. Whenever meta-machinery cannot be falsified, refined, or evicted internally, amortization *must* proceed via host-code surgery.
- **Why *pure* "total RL" fails, while "total selection + active experimentation" closes the loop:** Pure terminal RL over search episodes receives $\sim 1$ scalar bit (`solved` vs.\ `cutoff`) after 5M cells. In discrete combinatorial space, terminal scalar RL starves from credit-assignment variance---both black-box bandit learners tested in `v2/` (`agenda`'s regime bandit and [`retries.lisp`](../v2/retries.lisp)) lost net solves. Biology survives blind terminal selection only through massive population parallelism plus physical folding funnels. On a 1--10 hour compute budget, closing the loop requires **"total selection" as the constitution** (every cache key, law, guard, library entry, and search policy---including crashes, `fault`s, and `*fuel-out*`---is falsifiable data subject to net MDL/cell survival, zero exempt host heuristics) paired with **explicit experimentation as the credit-assignment mechanism** (spending 200 cells on a controlled probe to extract multi-bit structural witnesses instead of 5M cells for 1 bit of RL reward).

---

## 4. An `experiment` Operator in the DSL and Relational Table Stores

### 4.1 Why `call` + `try` Is Not Yet `experiment`---and How `experiment` Lives in `store.lisp`

No `experiment` operator exists in [`ops.lisp`](../v2/ops.lisp) today. The DSL provides `call` and `try`, while probing is scattered across six disconnected host routines (`observe-library` in [`vocab.lisp`](../v2/vocab.lisp), [`probe.lisp`](../v2/probe.lisp), [`laws.lisp`](../v2/laws.lisp), [`function-space.lisp`](../v2/function-space.lisp), `probe-definedness` in [`agenda.lisp`](../v2/agenda.lisp), and `:membership` in [`validation.lisp`](../v2/validation.lisp)).

Comparing `(try (call f x) fallback)` against a true `experiment` primitive pinpoints four capabilities that `call` + `try` cannot express:

1. **Bounded-fuel isolation & cost/status observation:** `try` cannot cap `*fuel*` on a sub-run, cannot catch `*fuel-out*`, cannot observe $\Delta\text{spent}$ cells, and erases *which* fault occurred once `fallback` substitutes a value. An experiment executes under an explicit cell sub-budget deducted from the active `ledger` and records `(outcome-or-status, cells-spent)` as data.
2. **Active input design (intervention & separation):** Passive evaluation runs on whatever rows a task supplied. An experiment *constructs* an interventional `Space` $S_{\text{exp}}$: vary-one-hold-rest slices (isolating causal input dependencies), quotient-stratified and boundary probes, fuel-doubling ladders ($k \to 2k$ to distinguish slow total code from divergent loops, [`plan_v2c.md`](plan_v2c.md) \S 7.5), or rival-separating queries (`where` $t_1(x) \neq t_2(x)$).
3. **Concomitant persistence in the relational tables themselves:** Observations inside `call` vanish when the cell returns. An `experiment` writes its design and outcomes **directly as columns of relational spaces in [`store.lisp`](../v2/store.lisp)** (e.g., a `:trials` space linked by `(:row ...)` maps to `:operators`, `:hypotheses`, and `:problems`, storing input columns, value/`fault`/`*fuel-out*` outcome columns, and `spent`).
4. **Zero ground-search bloat via type gating:** In [`ops.lisp`](../v2/ops.lisp), `op-instances` instantiates an operator in a bank *only* when its argument types inhabit that bank. Typing `experiment` over `(:fn ...)` / `(:term ...)` / oracle handles guarantees that ordinary ground banks (`:int, (:seq :int) -> :int`) instantiate **zero** `experiment` nodes (`0` branching tax), while meta-synthesis on `:problems`, X6 function spaces, X5 discovery, CEGIS, and [`x8.lisp`](../v2/gates/x8.lisp) store programs compose experiments natively in the VM.

### 4.2 What Internalizing `experiment` Resolves and Absolves

- **Resolved:**
  1. *Passive-row starvation & coincidental laws:* On 8 passive rows, $>54\%$ of random columns collide into spurious `dependency = 1` ([`plan_v2c.md`](plan_v2c.md) \S 6.2), $99.2\%$ of program symmetries never appear ([`symmetry.md`](../symmetry.md)), and defined-only coincidences like `(try x y) = x` broke 113/436 programs ([`v2_integration_audit.md`](v2_integration_audit.md) \S 4.C). Adversarial fault/boundary experiments refute coincidences before promotion.
  2. *Six bespoke extractors collapse into standard queries on one experimental store:* Once `experiment` populates $S_{\text{exp}}$, **laws** (class collision), **solvers/inverses** (`dependency` + small search), **crash/totality guards** (`subspace` on `fault-p`), **verb tables** (`group-rows` on word labels), **causal variable relevance** (vary-one-hold-rest `dependency`), and **rival disambiguation** (`where` $t_1 \neq t_2$) are all ordinary [`store.lisp`](../v2/store.lisp) reads.
  3. *Self-healing caches and pruning rules:* Spot-check experiments comparing cached/pruned verdicts against direct recomputation turn stale-memo bugs into conflict rows in the store that automatically split or invalidate the guard---retiring the 72-variable hand-curated memo key.
- **Absolved:**
  - Absolved from writing host-Lisp backward witness rules whenever `*library*` grows;
  - Absolved from hand-picked meta-feature menus (`*guard-feature-names*` in [`ops.lisp`](../v2/ops.lisp)) and static agenda priorities, because discriminating probe inputs are themselves selected by whether they split empirical behavior;
  - Absolved from the all-or-nothing swing on integer laws (from trusting raw coincidences globally to banning *all* sampled integer rewrites).
- **The One Honest Boundary It Does *Not* Absolve:** Internal VM experiments can buy *unlimited* bits about **operators, candidate programs, decompositions, and search policies** for VM cells alone, and can prove a static task underdetermined by finding an input $x^*$ where two fitting candidates $t_1(x^*) \neq t_2(x^*)$ disagree. They *cannot* recover an external author's hidden label on $x^*$ when no external oracle exists (e.g., 3 static ARC grids at test time). Unifying internal simulator probes and external environment queries under one metered interface---with explicit oracle availability and cost---keeps that Shannon boundary sharp.

### 4.3 Framing: Better Than, or Additional To, "Reflective and Self-Referential"?

On Pearl's Ladder of Causation, the three concepts play distinct, non-interchangeable roles:

- **Reflective** (reading `:problems` / `:steps`) = **Rung 1 (Passive Observation)**: supplies memory, but suffers confounding and survivorship bias (*"Winning a race gives no estimate of what would have happened without that competitor,"* [`counterexamples.md`](v2_reflective_search/counterexamples.md)).
- **Self-Referential** (expressing guards, strategies, and store ops in the DSL + `(compile nil ...)` Futamura lowering) = **Representational Closure**: prevents a second host language and collapses interpreter overhead, *but generates zero empirical bits on its own* (pure self-reference without experiment becomes an ungrounded hall of mirrors).
- **Experimental** (active $\mathrm{do}(X)$ perturbations & counterfactual ablations) = **Rungs 2 & 3 (Intervention & Counterfactuals)**: the **epistemic engine** that manufactures causal bits.

Mathematically, `experiment` is **additional** to self-referential closure. As a **primary architectural framing**, however, putting **experimental discovery first** (*"an experimental synthesis kernel with self-referential compilation"*) is far healthier than leading with *"reflective and self-referential"*: "reflective" tempts engineers and AI agents into passive trace-mining and meta-interpreters, whereas "experimental" insists that every routing bit be earned by a budgeted intervention and stored as relational data.

---

## 5. The Note to Colleagues (`graph_isomorphism_20261211.md`): Why "Narrow", Where to Correct, and Where to Broaden

The "read narrowly" remark appears in [`v2_integration_audit.md`](v2_integration_audit.md) (\S 3, line 169). The auditor flagged four technical conflations worth **correcting**, while missing the deeper functorial unification the note was pointing toward---where the audit's narrow reading should be **broadened**.

### 5.1 Four Concrete Corrections (Why the Auditor Pushed Back)

1. **Whole-Graph Isomorphism (GI) vs.\ Subgraph Homomorphism / Modulo-Equivalence Factorization ([`graph_isomorphism_20261211.md`](graph_isomorphism_20261211.md), lines 8--15):**
   - *Correction:* Whole-graph isomorphism (exact bijection between two equal-sized graphs) has Babai's (2016) **quasipolynomial** algorithm $\exp((\log n)^{O(1)})$ and is almost certainly *not* NP-hard (NP-completeness would collapse the polynomial hierarchy to $\Sigma_2^P$). Likewise, $O(1)$ column hashing is quotienting by an evaluation kernel ($\ker(\mathrm{eval}_S)$), and syntactic tree anti-unification (Plotkin 1970) is a linear-time $O(|T|)$ categorical meet/product on rooted ordered trees precisely because tree positions are already aligned (zero permutation search).
   - *Why the substantive complexity point survives intact once renamed:* The four cross-context factorization examples in the note (mining DAG library primitives across contexts, search-tree patterns, higher-order fiber strategies, lifted Sudoku chains) are **not whole-graph GI**---they are **subgraph homomorphism / conjunctive-query matching / smallest-grammar DAG compression modulo equivalence**, which **are genuinely NP-hard** ([`plan_v2c.md`](plan_v2c.md) \S 5.9). Replacing *"graph isomorphism"* with *"relational homomorphism / subgraph factorization"* makes the complexity claim airtight.
2. **Two-Hop Hypergraph Incidence vs.\ Higher-Arity ($k$-WL) Fibers on $C_6$ vs.\ $C_3 \sqcup C_3$ (line 17 vs.\ line 43):**
   - *Correction:* Line 17 states that a hypergraph, *"being a two-hop operation, is not bound by [1-WL] - it can tell a hexagon and two triangles apart even without position encoding."* If one turns binary edges into hyperedges (the bipartite node--edge incidence graph) and runs two-hop message passing, both $C_6$ and $C_3 \sqcup C_3$ become $(2,2)$-biregular bipartite graphs---**1-WL still assigns every node the exact same color!**
   - *Reconciling Line 17 with Line 43:* Line 43 states the true escape condition: *"To not match flattened graphs, you need signals with higher arity than the edges themselves; I think this is what Gemini means by fibers above."* Separating $C_6$ from $C_3 \sqcup C_3$ without individualization requires **genuinely higher-arity ($k \ge 3$) tuple/hyperedge relations** ($k$-WL, or multi-point fiber pullbacks binding tuple constraints simultaneously), not just two hops over binary edges.
3. **Unpacking the Parenthetical on `posenc` (line 17) and Transformers (lines 24--45):**
   - The note observes: *"(The fact that it's trivial with posenc is a lesson worth internalizing, though I do not claim to have done so.)"* In [`store.lisp`](../v2/store.lisp)'s terms, **`posenc` is symmetry-breaking individualization** (the `cg1[u] := k` step in `find-space-map`). Pinning *one* vertex in $C_6$ vs.\ $C_3 \sqcup C_3$ with a unique label lets ordinary **1-WL** separate them in 3 hops ($C_3 \sqcup C_3$ leaves 3 vertices unreached; $C_6$ colors all 6). What deep learning trades away by pinning arbitrary positional coordinates up front is **gauge/permutation invariance**: it breaks symmetry for free in $O(n)$, then must spend millions of samples re-learning approximate shift/permutation invariance (and fails when objects float to new offsets, just as raw pixel index `i` failed on floating `1D-ARC` objects until lifted to intrinsic coordinates $L, R, d_{\text{box}}$ in [`topological_synthesis.md`](topological_synthesis.md) \S 3.4). While autoregressive chain-of-thought unrolling exceeds 1-WL, the note's critique of a **fixed forward pass** (exponential storage superposition vs.\ quadratic compute efficiency, plus blurring `|fiber| = 0, 1, 2`) holds completely.
4. **Minor Typos Before Circulating Further (lines 4, 43, 50):**
   - *"Milton's utility problem"* $\to$ **Minton's** utility problem (Steven Minton, 1988); *"Amdhal's"* $\to$ **Amdahl's**; *"1-WP"* $\to$ **1-WL**.

### 5.2 Three Places Where the Note Should Be *Broadened* (Where the Audit Was Too Narrow)

1. **Broaden Symmetric "Isomorphism" ($A \cong B$) to Directed Fibrations / Homomorphisms ($A \twoheadrightarrow B$):**
   The auditor dismissed linking column equality, tree AU, HOF strategies, and space maps because they are not literal bijections. In [`store.lisp`](../v2/store.lisp)'s category of factored spaces (`pattern x context_rows`), they are **rungs 0, 1, 2, and 3 of one factorization ladder**---distinguished only by which symmetry group is unaligned (0: fixed rows; 1: leaf substitutions on aligned trees; 2: inner morphisms across lifted fiber spaces; 3: unaligned row/node permutations via `wl-refine` + `find-space-map`). Broadening *isomorphism* to **directed homomorphism / fibration** also captures irreversible many-to-one computation (Krohn--Rhodes resets and Lawvere's asymmetric quasi-metrics $d(u,v) \neq d(v,u)$), pulling coarsening, means-ends residuals, and lossy folds under the *same* theoretical roof.
2. **Make "Conservation Is Conserved" (line 47) and Causality (line 15) Operational via `experiment`:**
   - *"Conservation is conserved"* is **meta-level functoriality**: the exact same store invariant-extractor (`group-rows` + `dependency` + AU + fiber pullback) that extracts conserved structure on task data must extract laws on `:operators` and guards/policies on `:problems`. (The weekend X5 run plateaued precisely where [`agenda.lisp`](../v2/agenda.lisp) broke that symmetry---disabling `*record*` and reverting to hardcoded host constants.)
   - The open parenthetical on **causality** (line 15) closes once `experiment` is first-class: passive 8-row conservation is correlation; **conservation across interventional `experiment` spaces ($\mathrm{do}(X)$) is operational causality**.
3. **Resolving the Conjecture on Geometric Relaxation Before Topological Induction (line 51):**
   Must a system pass through a high-$d$ continuous geometric relaxation (like cortex or $\mathbb{R}^D$ embeddings) before inducing new topological spaces? Biology and `v2/`'s strongest results point to a sharper middle path: **global differentiable embeddings everywhere are unnecessary**. What is needed is **cheap local relaxation funnels / coarse quasi-metrics** ([`wake.lisp`](../v2/wake.lisp) distances, [`codec.lisp`](../v2/codec.lisp) MDL residuals, local affine/interval decoders) to *propose* candidate bottlenecks and alignments across discrete cliffs, coupled to **targeted discrete experiments and exact fiber tests** (`|fiber| = 0, 1`, `dependency = 1`) to *certify and sever* connectivity permanently---achieving the exponential compute efficiency of topological cuts without the sample cost of global SGD.

---

## 6. Architectural Bottom Line for Re-Centering `v2/`

Re-anchoring the kernel around these principles makes the path out of the `8,585`-point sprawl subtractive rather than adding a 31st route:

1. **Make `*library*` polymorphic (`?a` `opdef`s, dual compiled forward closure + AST execution graph)** and make [`vocab.lisp`](../v2/vocab.lisp) / [`wake.lisp`](../v2/wake.lisp) dynamic over active types so cross-type transfer works without host type-cloners.
2. **Unify partial requirements and conflicts into one relational constraint representation in [`store.lisp`](../v2/store.lisp)** ([`plan_v2c.md`](plan_v2c.md) \S 7.4), retiring the six parallel AST pullback walkers and seven side-stores.
3. **Introduce a type-gated, metered `experiment` move writing directly to relational spaces**, collapsing laws, solvers, totality guards, verb tables, rival splitting, and cache spot-checks into standard `group-rows` / `dependency` / `subspace` queries.
4. **Enforce "total selection" over the meta-level** (leave `*record*` on; no exempt host heuristics or 72-variable hand-curated cache keys; every cached assumption, law, guard, and library entry survives solely on falsification resistance and net `Learn + Search` cells).

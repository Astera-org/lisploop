# Mathematical and Implementation Audit of `IRAE.md` Section 2

*Audit of level-crossing cuts, quotients, and homomorphisms in Section 2 of [`information_routing_and_experimentation.md`](information_routing_and_experimentation.md) (`IRAE.md`) against the live `v2/` kernel on branch `coarse` (Stages 1--2 committed at `ee15362`; Stage 3 live in the working tree across 20 files at `4,661` `cccc` points, `max = 21`; Stages 4--5 pending) and companion design/audit documents across `docs/`, `v2/notes/`, and `origin/weekend-astra`.*

---

## 1. Implementation Status, Active Usage, and Generality in the `v2/` Kernel

Several within-task quotient and pullback mechanisms in `v2/` are actively doing heavy lifting in production search, whereas several flagship "level-crossing homomorphism" mechanisms highlighted in Section 2 of `IRAE.md` are externalized outside [`v2/load.lisp`](../v2/load.lisp), dormant (`0` callers in search or reflection), only ~20% wired, or hardcoded to root `(:seq :int)` problems.

1. **Semantic Observational Equivalence (`bank`) + Pre-Evaluation Symmetry Pruning & Leaf-Orbit Memoization**
   - **Code Locations:** [`v2/store.lisp`](../v2/store.lisp) (`bank`), [`v2/synth.lisp`](../v2/synth.lisp) (`L589--601` `symmetric-redundant-candidate-p`, `L4021--4036` `canonical-memo-leaves`, `L4038--4053` `build-problem-memo-key`), [`v2/reorient.lisp`](../v2/reorient.lisp) (`L397--428` `populate-sym-binary-ops`).
   - **Status in `v2/`:** Landed in core kernel and persisted via `:instances` version-lapsing (`store.lisp:1040--1085`).
   - **Actively Used?** **Yes** (enabled by default under `*use-symmetry* = t`).
   - **Actual Generality vs. Planned:**
     - *What works generally:* Pre-evaluation commutative, idempotent, and constant-diagonal argument pruning suppresses redundant tuples before `apply-op-column` runs, and wreath row $\times$ leaf memo canonicalization deduplicates subproblems across symmetric leaf permutations in every bank.
     - *Current limits:*
       - `populate-sym-binary-ops` (`reorient.lisp:399--401`) hardcodes concrete audit types to `:int`, `:bool`, `(:seq :int)`, and `(:seq (:seq :int))`, skipping `(:gf p)`, `(:seq :bool)`, and tuple carriers.
       - Task-level input/output equivariance probing $(x, \sigma(x))$ is not yet active (`design-experiment-space :mode :symmetry` only tests binary operator argument swaps `(a, b) <-> (b, a)`), and involutive orbifold coordinates such as `(min a b)` / `(max a b)` are not induced automatically (`map_adj_min` and siblings were solved via orbit-pruned banks + Kraft conditional support, as noted in [`symmetry_audit.md`](symmetry_audit.md) \S 3.3).
       - `build-problem-memo-key` (`synth.lisp:4038--4053`) still omits `*use-symmetry*`, `*use-laws*`, `*use-dual-charts*`, `*use-clique-cuts*`, and `(problem-fiber p)` constraints from the memo key.

2. **Row-Kernel Quotienting (`chart-route`) + Root-Once `reindex` Coordinates**
   - **Code Locations:** [`v2/synth.lisp`](../v2/synth.lisp) (`L523--563` `eval-one-root-coord` / `ensure-problem-coords`, `L2954--3041` `chart-route` / `determining-chart` / `projected-problem`), [`v2/store.lisp`](../v2/store.lisp) (`group-rows`, `dependency`, `reindex`).
   - **Status in `v2/`:** Landed in core kernel.
   - **Actively Used?** **Yes** (enabled by default under `*use-projection* = t`).
   - **Actual Generality vs. Planned:**
     - *What works generally:* Performs genuine universal-algebraic quotient factorization $S \twoheadrightarrow S / \ker(Z)$ whenever $\ker(X) \prec \ker(Z) \preceq \ker(Y)$ (`dependency = 1` on `group-rows`), shrinking both remaining depth and row cardinality $|S|$. Reflected `:landmark` and container coordinates are evaluated once at the root space and moved into child spaces via contravariant pullback (`reindex`).
     - *Current limits:* When a candidate coordinate $Z$ achieves high mutual information (`dependency < 1`) but violates $\ker(Z) \preceq \ker(Y)$ on specific row pairs $Y[r_1] \neq Y[r_2]$ with $Z[r_1] = Z[r_2]$, `determining-chart` simply discards those witness pairs instead of emitting `Z'[r_1] != Z'[r_2]` conflict constraints for separator synthesis.

3. **`tabulate` Cross-Space Pullbacks & `(:row positions)` Endomap Discovery**
   - **Code Locations:** [`v2/synth.lisp`](../v2/synth.lisp) (`L1954--1987` `try-cross-space-pullbacks`, `L2023--2067` `try-position-endomaps`, `L2431--2456` `prefix-fold-endomap`).
   - **Status in `v2/`:** Landed in core kernel.
   - **Actively Used?** **Yes** (enabled by default under `*use-endomaps* = t`).
   - **Actual Generality vs. Planned:**
     - *What works generally:* This is the cleanest live level-crossing mechanism in `v2/` today: enumerated `:int` value columns inside an exploded element space are promoted directly into `(:row positions)` morphisms and tested via `dependency = 1` on `reindex`, inducing recurrences, reflections, shifts, and periodic orbits with zero hardcoded task templates.
     - *Current limits:*
       - `try-position-endomaps` restricts attention to a single well-founded predecessor $0 \le c(r, i) < i$ (with constant or input-parameter stride $i - s$) or a 1-step involution, so 2-predecessor DAG recurrences ($c_1(i), c_2(i) < i$) or 2D grid endomaps are not yet induced.
       - `prefix-fold-endomap` (`synth.lisp:2431--2456`) still hardcodes `butlast` (`subseq s 0 (1- len)`) rather than discovering general structural catamorphism predecessors.

4. **P4a Compositional HOF AST Fiber Pullbacks & Unseeded Stage-0 Prelude**
   - **Code Locations:** [`v2/synth.lisp`](../v2/synth.lisp) (`L3090--3738` `pullback-ast-fiber`, `pull-hof-node`, `hof-library-route`), [`v2/library.lisp`](../v2/library.lisp) (`L66--226` HM principal types & `register-prelude-hof`), [`v2/gates/prelude.lisp`](../v2/gates/prelude.lisp) (`L1--517`), [`v2/gates/common.lisp`](../v2/gates/common.lisp) (`L6--10`).
   - **Status in `v2/`:** Stage 3 (uncommitted working tree).
   - **Actively Used?** **Yes in gates** (`*use-hof-routes* = t` when [`v2/gates/common.lisp`](../v2/gates/common.lisp) runs `bootstrap-stage0-prelude`), **partially dark in standalone [`v2/load.lisp`](../v2/load.lisp)**.
   - **Actual Generality vs. Planned:**
     - *What works generally:* Retires four bespoke host routes into `1..3`-hole polymorphic HOF entries (`try_repair`, `if_patch`, `where_idx`, `find_first_or`, `find_last_or`, `map_at_or`, plus reflected `:hof` entries), and synthesizes 17 polymorphic Stage-0 combinators from unseeded behavioral specifications.
     - *Current limits:*
       - Loading standalone `v2/load.lisp` without `v2/gates/common.lisp` neither installs `gather` as a built-in operator nor populates `kernel-prelude-hofs`.
       - `pull-hof-node` (`synth.lisp:3572--3586`) remains a fixed 9-head host-Lisp `cond` dispatcher (`try`, `if`, `call`, `at`, `tabulate`, `where`, `gather`, `scan`, `fold`) plus 1-hole `find-spine-solver`, and explicitly bails out (`((cdr f-vars) nil)` at `L3578`) on multi-hole sub-ASTs other than top-level `try` and `if`.
       - `extract-hof-entries` (`v2/reflect.lisp:510--555`) still extracts **1-hole** HOFs only, excludes `if`/`try`/`fold` spines (`L514`), and restricts candidate basis holes to scalar types (`scalar-reading-type-p`, `L533`, `L548`).

5. **P3 Closed Relational `fiber` & Conflict Table**
   - **Code Locations:** [`v2/store.lisp`](../v2/store.lisp) (`L1172--1361` `defstruct fiber`, `make-relational-fiber`, `propagate-fiber-conflicts`, `fiber-admits-col-p`, `fiber-intersect`, `fiber-reindex`, `construct-fiber`, `index-fiber`, `monotone-subseq-fiber`, `order-fiber`), [`v2/synth.lisp`](../v2/synth.lisp) (`L461--480`, `L1543--1560`, `L2307`).
   - **Status in `v2/`:** Data structure and algebra built in Stage 3 (working tree), but **only ~20% wired into live search**.
   - **Actively Used?** **Barely.**
   - **Actual Generality vs. Planned:**
     - *Where `fiber` IS wired:*
       - Singleton promotion (`|fiber| = 1 -> :target` upgrade) and empty-fiber refutation on `make-problem` (`synth.lisp:465--480`).
       - `fiber-masks` extraction for `wake.lisp`'s `kw-make-aim` inside `select-route`, `make-probe-grid-fold`, and `aggregate-route` (active *only* when `*use-wake* = t`, which defaults to `nil` in `v2/kernel.lisp:82`).
       - `make-forward-index-problem` fallback (`synth.lisp:2307`), where `examine-leaf-class` (`synth.lisp:1554--1556`) calls `fiber-admits-col-p` *after* enumerating candidates in `bank`---falling directly into `IRAE.md` \S 2.1's own **Amdahl trap** (post-enumeration check filtering instead of pre-enumeration generator restriction).
     - *Where `fiber` is NOT wired:*
       - `pullback-ast-fiber` (`synth.lisp:3090--3615`) **does not pass `fiber` structs at all**; it still threads a flat 1D vector `cur-w` of exact values and `*none*`, collapsing back to CADET $|\text{fiber}| \in \{0, 1, \text{all}\}$ and dropping multi-candidate sets, intervals, and conflicts whenever $|\text{fiber}| > 1$.
       - `fiber-conflicts` (pairwise inequalities `(r1 . r2)` and $k \ge 2$ tuple nogoods) has **zero producers anywhere in `synth.lisp`, `law.lisp`, or `reflect.lisp`**---it is populated only inside `monotone-subseq-fiber` (whose output is immediately tested for `fiber-singleton-p` at `synth.lisp:3491`) and in unit test `test-stage3-p3` (`v2/tests/x7.lisp`).
       - `make-relational-fiber` (`store.lisp:1220--1239`) does not cross-tighten `:exact`, `:candidates`, or `:intervals` into `:masks`.

6. **Conservation Unwinding (`law-route`), `:instances`-Cached `reorient`, and Krohn--Rhodes Tagging**
   - **Code Locations:** [`v2/law.lisp`](../v2/law.lisp) (`L1--184` `solve-for`, `law-route`), [`v2/reorient.lisp`](../v2/reorient.lisp) (`L270--430` `ensure-op-law-instance`, `scope-sym-catalog`), [`v2/synth.lisp`](../v2/synth.lisp) (`L3751--3768` `root-conservation-eligible-p`).
   - **Status in `v2/`:** Landed in core kernel with Stage-2 `:instances` caching.
   - **Actively Used?** **Yes** (`*use-laws* = :auto` under `*use-symmetry* = t`).
   - **Actual Generality vs. Planned:**
     - *What works generally:* Pre-screening `reorient-term` with `:min-share 9/10` and caching audited results in `:instances` eliminated the `190M--472M` Learn-cell explosion, powering both 1-step in-bank `try-inverses` and multi-step `law-route` meet-in-the-middle unwinding.
     - *Current limits:*
       - Under `:auto`, `law-route` is gated by `root-conservation-eligible-p` to **root problems only**, behind bank level $\le 5$ and `2,500` classes.
       - `compute-op-law-instance` (`reorient.lisp:346--362`) audits only `:int`, `(:seq :int)`, and `(:seq (:seq :int))`.
       - `sym-catalog-kr-classes` (`:group` vs. `:reset` / `:prefix-quotient`) is **purely decorative**: zero callers in `synth.lisp`, `law.lisp`, or `reflect.lisp` ever read `sym-catalog-kr-classes` (only unit tests read it), and `reorient.lisp:410` classifies integer `*` (which has annihilator `0` and is non-invertible on $\mathbb{Z}$) as `:group`.

7. **Dual Charts (`dual-chart-route`) & Exploded Quotient Clique Cuts (`clique-route` / `exploded-qsolver`)**
   - **Code Locations:** [`v2/law.lisp`](../v2/law.lisp) (`L186--280` `dual-chart-route`), [`v2/reorient.lisp`](../v2/reorient.lisp) (`L367--370` hook variables), [`v2/synth.lisp`](../v2/synth.lisp) (`L3741`, `L3770--3774`), [`v2/gates/stage0-laws.lisp`](../v2/gates/stage0-laws.lisp) (`L229--329`, `L400--442`, `L639--809`).
   - **Status in `v2/`:** **Externalized out of `v2/load.lisp` into `v2/gates/stage0-laws.lisp`**.
   - **Actively Used?** **Active when `v2/gates/common.lisp` is loaded; DEAD in standalone `(load "v2/load.lisp")`** because `*op-dual-chart-fn*`, `*op-qsolvers-fn*`, and `*clique-route-fn*` default to `nil`.
   - **Actual Generality vs. Planned:**
     - Strictly restricted to **root problems** (`(null (problem-parent p))`), **1 or 2 `(:seq :int)` leaves**, returning **`(:seq :int)`** (`law.lisp:267--268`, `stage0-laws.lisp:311, 401, 782`), audited on length-4 `(:seq :int)` sample pools (`exp-seq-pool 16 20261208 4`). Neither route applies to 2D grids `(:seq (:seq :int))`, finite fields `(:gf p)`, tuples, scalar orbifolds, or interior subproblems.
     - **The Parseval prose-vs-code gap:** `IRAE.md` (\S 2.1 `L53`, \S 2.3 `L81`) states that *Parseval conservation $\|\Phi(u)\|_2^2 = N\|u\|_2^2$ identifies `wht4`*. In actual code (`stage0-laws.lisp:299--329` `audit-one-dual-chart`), **no norm or Parseval invariant is tested at all**: `audit-one-dual-chart` simply tests whether an in-scope `(:seq :int) -> (:seq :int)` operator is bijective on 12--24 length-4 sample vectors, is not an element permutation, has 1-site exploded `dependency < 1`, and admits a synthesized left-inverse $\Psi$.

8. **Operator-Table Homomorphisms ("Analogies", `discover-operator-analogies`)**
   - **Code Locations:** [`v2/gates/stage0-laws.lisp`](../v2/gates/stage0-laws.lisp) (`L370--397` `discover-operator-analogies`, `L421--442` `ensure-op-homomorphisms`, `L746--754` `order-qsolvers-by-analogies`).
   - **Status in `v2/`:** **Externalized out of `v2/load.lisp` into `v2/gates/stage0-laws.lisp`** (`*op-homomorphisms-fn*` defaults to `nil`).
   - **Actively Used?** **Virtually unused in synthesis.**
   - **Actual Generality vs. Planned:**
     - Although `discover-operator-analogies` accepts domain/codomain signatures in standalone Gate X9 tests, its live synthesis hook `ensure-op-homomorphisms` (`stage0-laws.lisp:421--438`) hardcodes `((:seq :int) (:seq :int)) -> (:seq :int)` to `(:int :int) -> :int` with **`:grammar '(length) :constants '() :max-size 2`**. Live search therefore *only* checks whether `(length (op1 a b)) = (op2 (length a) (length b))`.
     - Even worse, its *only* consumer in the entire synthesis engine is `order-qsolvers-by-analogies` (`stage0-laws.lisp:746--754`), which merely tie-breaks the sort order of `qsolvers` inside `clique-route`. **Contrary to `IRAE.md` \S 2.3 Move B.1 (`L88`), no homomorphic transport of problems or fiber invariants across $h(\mathrm{op}_1(a,b)) = \mathrm{op}_2(h(a), h(b))$ exists anywhere in search.**

9. **1-WL Color Refinement (`wl-refine`) & Cross-Space Morphisms (`find-space-map`, `target-orbit-reps`)**
   - **Code Locations:** [`v2/store.lisp`](../v2/store.lisp) (`L124--385`, `120.5` `cccc` points).
   - **Status in `v2/`:** Landed in `store.lisp`.
   - **Actively Used?** **Completely DORMANT in search and reflection (`0` callers in `synth.lisp`, `reflect.lisp`, `law.lisp`, `reorient.lisp`, or `wake.lisp`).** Called exclusively by [`v2/gates/x9.lisp`](../v2/gates/x9.lisp) and [`v2/tests/phase4.lisp`](../v2/tests/phase4.lisp).
   - **Actual Generality vs. Planned:**
     - `find-space-map` tests **whole-space bijections (graph isomorphisms)** (`same-space-shape-p` at `store.lisp:294--298` requires equal row counts and equal edge counts), *not* subgraph homomorphisms or directed functional space homomorphisms $A \to B$ (as already flagged in `IRAE.md` \S 8.2 #1).
     - `IRAE.md` \S 2.1 (`L51`) and \S 2.4 (`L120`) still cite the `13.18x` branch cut / `3.09x--3.50x` net `AMO+ALO(9)` Sudoku/Latin result alongside 1-WL conflict motifs, whereas [`claim_c_phase3_4_second_audit.md`](claim_c_phase3_4_second_audit.md) (\S\S 5.2--5.5, \S\S 8.3--8.4) demonstrated that `phase4_suite.lisp` ran two hand-coded Sudoku appliers on planted boards where the 1-WL signature table *added 45% overhead* (`8.41x` without 1-WL learning vs. `5.81x` with 1-WL), and `:problems` in `v2/record.lisp` records **no causal implication DAG** (`1-UIP` and lifted conflict motifs remain unbuilt).

10. **P5 Conditional `simp`/`simpNF`, Store-MI `wake`, and Level-2 Reflection (`reflect.lisp`)**
    - **Code Locations:** [`v2/laws.lisp`](../v2/laws.lisp) (`L115--126` `term<`, `L215--307` `simp-normalize`, `register-stage0-functor-laws`), [`v2/wake.lisp`](../v2/wake.lisp) (`L1540--1655`), [`v2/reflect.lisp`](../v2/reflect.lisp) (`L1--928`).
    - **Status in `v2/`:** Stage 2 (`simp`, store-MI `wake`) landed; Stages 4--5 (compiled `:problems` guard trees, cooperative `wake` sleeping, Level-2 `:problems` tactic operators, derivation-DAG anti-unification) not yet started.
    - **Actively Used?** `simp-normalize` is active during HOF unfolding and library admission; `*use-wake*` defaults to `nil`; `reflect.lisp` runs offline when explicitly invoked (`Gate X7`, multi-pass curricula).
    - **Actual Generality vs. Planned:**
      - Only the **2 hardcoded `:functor-axiom` rules** from `register-stage0-functor-laws` (`laws.lisp:289--300`) inhabit `kernel-simp-rules` in production runs---no discovered equations from `reorient`, `stage0-laws`, or `X6` currently feed `simp-normalize`.
      - `term<` (`laws.lisp:124`) still falls back to `(- (term-id a) (term-id b))`, violating cross-process canonicality if two structurally distinct terms tie prior keys ([`v2/notes/decisions-beyond-the-plan.md`](../v2/notes/decisions-beyond-the-plan.md) #12).
      - `learn-scope-guards` (`reflect.lisp:807--896`) still uses the static 12-Boolean `*guard-feature-names*` (`ops.lisp:405--407`, including `has_zero` $\ge 20\%$ zeros), `(* 32 wins) >= count` bucket thresholding (`reflect.lisp:824`), and a synthetic teacher probe (`guard-probe-valid-p`).

---

## 2. Mathematical Cross-Check: Five Places Where Section 2 Is "Just-So"

Cross-checking Section 2 against [`plan_v2c.md`](plan_v2c.md), [`plan_v2c_audit.md`](plan_v2c_audit.md), [`revision-notes.md`](revision-notes.md), [`topological_synthesis.md`](topological_synthesis.md), [`coarsening_physics_and_biology.md`](coarsening_physics_and_biology.md), [`reflection.md`](reflection.md), [`claim_c_phase3_4_second_audit.md`](claim_c_phase3_4_second_audit.md), and `origin/weekend-astra:docs/v2_integration_audit.md` reveals five places where Section 2's framing is post-hoc or over-decorated---and where the true algebra in `store.lisp` is simpler, tighter, and more predictive.

1. **Faux-Grothendieck / "Cellular Sheaf" Notation ($\mathcal{E} = \text{L1/2} \ltimes \text{L0} \ltimes \text{Signals}$) vs. One Self-Indexed Lawvere Hyperdoctrine**
   - **What Section 2 Claims:** Section 2.1 (`IRAE.md` `L39--44`) defines $\mathcal{E}$ as
     $$\mathcal{E} \;=\; \text{Search \& Implication Topology (L1--2)} \;\ltimes\; \text{Execution Hypergraph (L0)} \;\ltimes\; \text{Fiber Signals}$$
     and calls $\mathcal{E}$ *"the Grothendieck total space (coupled fibration / cellular sheaf)"*.
   - **Where It Is Mathematically "Just-So":**
     - `plan_v2c.md` (Appendix B) and [`revision-notes.md`](revision-notes.md) (`L163`, `L192`) *explicitly rejected* cellular sheaves because the store has no open-cover topology, no sheaf gluing condition, and no cohomology obstruction computation.
     - Writing $\ltimes$ twice without naming a base category or an indexed functor glues three heterogeneous objects together purely by notation, making "level-crossing" look like an exotic external jump operator.
   - **Cleaner Mathematical Formulation ([`plan_v2c_audit.md`](plan_v2c_audit.md) \S 1.3.1--1.3.2):**
     - `v2/store.lisp` is a single **Lawvere Hyperdoctrine (Indexed Category)** over the base category $\mathbf{FinSet}_\bot$, whose objects are `Space`s $S$ and whose morphisms are partial row maps `(:row S)` $m : S' \rightharpoonup S$ (`*none*` $= \bot$).
     - Over each base space $S$ sit two coupled fibers:
       1. *Observational Quotient Algebra (Indexed DFTA / ground semantic e-graph):* $\mathrm{Bank}(S) = \mathrm{Im}([\![-]\!]_S : \mathrm{Term}_\Sigma(\Gamma) \to V^S)$.
       2. *Relational Subobject / Fiber Lattice:* $\mathsf{Fib}(S) \subseteq \mathcal{P}(V^S)$.
     - Every morphism $m : S' \rightharpoonup S$ induces the **adjoint triple** (Spivak 2012):
       $$\Sigma_m \;\dashv\; m^* \;\dashv\; \Pi_m$$
       where $m^*$ is `reindex` (pulling back value columns and relational fibers alike) and $\Sigma_m / \Pi_m$ are existential/universal `collect` (monoidal pushforwards).
     - **Why Levels 0, 1, and 2 need no 3-tier product:** Because `(:row S)` and `(:term T)` are *already first-class values in $V$* (`v2/values.lisp`), `:problems`, `:steps`, `:subterms`, `:trials`, and `:instances` **are ordinary objects $S \in \mathbf{FinSet}_\bot$ in the exact same base category**. "Level-crossing" is simply **internal reification**: reifying an `:int` column as a morphism `(:row positions)` in $\mathrm{Hom}(S', S)$, or reifying search traces as rows of `:problems` so the *exact same* indexed functors $(m^*, \Sigma_m, \Pi_m, S / \ker)$ act on them. That makes [`graph_isomorphism_20261211.md`](graph_isomorphism_20261211.md)'s *"conservation is conserved"* (`L47`) a literal theorem of self-indexing rather than an analogy.

2. **The 4-Row Action Table on $H(\mathcal{U}) = H_1 + H_2$ Conflates Two Entropies and Double-Counts Mechanisms**
   - **What Section 2 Claims:** Section 2.1 (`IRAE.md` `L47--55`) asserts that all exponential search reductions partition cleanly into four algebraic actions on $H(\mathcal{U}) = H_1 + H_2$: (1) Quotienting $\exp(H_1+H_2) \to \exp(H_1)$, (2) Topological Cut $\exp(H_1+H_2) \to \exp(H_1) + \exp(H_2)$, (3) Signal-Induced Topology $H(\Phi(X)) = H(X)$, and (4) Guarded Macro Re-coding $D \to D/k$.
   - **Where It Is Mathematically "Just-So":**
     - *Mid-table variable switch:* In Actions 1 and 2, $H(\mathcal{U})$ is the log-cardinality of the **program hypothesis space** $\log|\mathcal{H}|$. In Action 3 ($H(\Phi(X)) = H(X)$), $H$ silently changes meaning to the **Shannon entropy of the data distribution $X$**!
     - *Overlapping / duplicated buckets:*
       - `tabulate` is placed in Action 1, whereas `(:row positions)` endomaps appear in Action 3 *and* Move A.2 (Action 1) of \S 2.3, while [`topological_synthesis.md`](topological_synthesis.md) (\S 5.2) classifies both together as Cut Species 5.
       - CADET $|\text{fiber}| = 1$ determinization is placed in Action 3, while "Exact singleton inversion (`|fiber| = 1`)" and `subspace` splits are placed in Action 2---even though they are the *exact same Skolemization step*.
       - Serial bottlenecking (`chart-route`, $\ker(X) \prec \ker(Z) \preceq \ker(Y)$) is placed in Action 2 ($\exp(H_1) + \exp(H_2)$), yet simultaneously executes Action 1 row-quotienting ($|S| \to |S/\ker(Z)|$) and Action 3 coordinate selection.
   - **Cleaner Mathematical Formulation (One Commutative Factorization Square):**
     Every synthesis step acts on the goal relation $R \subseteq S \times \mathcal{T}_\Sigma(X)$ via **two dual universal-algebraic factorizations**, unlocked by **two representation changes**:
     - **Dual Move 1 --- Congruence Quotient (`Quot`, horizontal epi-mono factorization):** Quotient either syntax $\mathcal{T}_\Sigma / \sim$ (via $\ker([\![-]\!]_S)$ in `bank`, P5 `simpNF`, or symmetry orbits) or base rows $S / \ker(Z)$ whenever $\ker(Z) \preceq \ker(Y)$ (`group-rows` + `dependency = 1`, which is literally the universal condition of `Quot.lift`!). Coarse `wake` is a Galois-approximated quotient $\alpha : \mathcal{P}(V) \rightleftarrows \widehat{\mathcal{V}} : \gamma$.
     - **Dual Move 2 --- Relational Kan Preimage (`Lift`, vertical fiber factorization along $h = C[g_1, \dots, g_k]$):** Pulling a fiber $R \in \mathsf{Fib}(S)$ back through an outer context $C^{-1} : \mathsf{Fib}(S) \to \mathsf{Fib}(S'_1 \times \dots \times S'_k)$ splits cleanly into four regimes by **preimage rank**:
       1. $|C^{-1}(R)| = 0 \implies$ **Refutation / Nogood** (`:empty-fiber`, 1-UIP, EMC).
       2. $|C^{-1}(R)_r| = 1$ on $S_{\mathrm{det}} \subseteq S' \implies$ **CADET Skolem Determinization** (pins intermediate target $Z$ on `subspace`, turning $\exists Z.\, g(X)=Z \wedge f(Z)=Y$ from product $|\mathcal{G}|\cdot|\mathcal{F}|$ into sum $|\mathcal{G}| + |\mathcal{F}|$).
       3. $|C^{-1}(R)| > 1$ **product- or quotient-separable** ($\pi(C(u,k)) = \hat{C}(\pi(u),\pi(k))$) $\implies$ **Meet-in-the-Middle / Hash-Join Cut** (`law-route` collision hashing, `exploded-qsolver` / `clique-route`: cost $|\mathcal{G}_1| + |\mathcal{G}_2|$ via hash join over $\pi$).
       4. $|C^{-1}(R)| \gg 1$ **entangled** $\implies$ projects onto coarse Galois fiber $\alpha(C^{-1}(R))$ (`wake`) or triggers discriminative `experiment` probes.
     - **Unlocking Shift A --- Natural Conjugation ($\Phi \dashv \Psi$ or Homomorphism $h$):** Transports an entangled multi-site relation into a dual basis where `Quot` and `Lift` diagonalize fiberwise (`dependency = 1` on `explode`).
     - **Unlocking Shift B --- Kraft Measure Compression ($\Sigma \to \Sigma \cup \Delta\mathcal{L}$):** Re-codes syntax across tasks via AU/HOF abstractions whenever net two-part MDL + Minton search tax is negative.

3. **Section 2.2 Overstates Why `vocab`/`wake` Closed Generically (Independent Unary Marginals vs. Multi-Hole Relational Entanglement)**
   - **What Section 2 Claims:** Section 2.2 (`IRAE.md` `L58--70`) argues that `vocab`/`wake` handled every unary and binary library operator with zero operator-specific branches because `unsigned-byte 64` bitmasks are algebraically closed under $f^{-1}$ and $\cap$, concluding that replacing single-valued `:target` with P3's `fiber` struct closes exact routing.
   - **Where It Is Mathematically "Just-So":**
     - `wake.lisp` achieved zero-branch closure not just because $\mathcal{P}(\widehat{\mathcal{V}})$ is a Boolean algebra, **but because `wake` approximates every $k$-ary operator by a Cartesian product of independent unary per-row marginals** $\prod_{r \in S} \mathcal{P}(\widehat{\mathcal{V}})$, tabulated forward on a finite probe pool.
     - Over infinite exact domains (`:int`, `(:seq ?a)`), the exact preimage $f^{-1}(y)$ of a binary or stateful operator (`?a + ?b = 7`, `(fold ?init ?step xs) = y`, `(where ?n ?pred) = ys`) is an **infinite cross-hole or cross-step relation**, *not* a Cartesian product $F_1 \times F_2$ of per-hole sets.
     - Because P3's `defstruct fiber` (`v2/store.lisp:1172--1185`) attaches to a **single `problem` (a single hole)**, it can express cross-row constraints on *one* hole ($Z[r_1] \neq Z[r_2]$), **but cannot express cross-hole relational couplings between sibling holes**. That is the exact structural reason `pull-hof-node` (`v2/synth.lisp:3572--3586`) remained a 9-branch AST `cond` walker that bails out (`((cdr f-vars) nil)`) on general multi-hole spines!
     - Moreover, algebraic closure of `fiber` checks does *not* overcome \S 2.1's Amdahl trap unless exact candidate sets and intervals project down into pre-enumeration generator restrictions (`subspace`, exact target pinning, or `fiber-masks` bitmasks) *before* `bank` enumerates child candidates.

4. **Section 2.3's Krohn--Rhodes `:group` vs. `:reset` Dichotomy Misses Three Crucial Intermediate Algebraic Classes**
   - **What Section 2 Claims:** Section 2.3 (`IRAE.md` `L76--80`) and `v2/reorient.lisp` (`L361`, `L410--423`) divide operators into **reversible Krohn--Rhodes groups (`|fiber| = 1`, `:min-share 9/10`)** and **irreversible flip-flop resets (`|fiber| >> 1`)**.
   - **Where It Is Mathematically "Just-So":**
     - Krohn--Rhodes decomposes *finite* transformation semigroups $(Q, S)$ into finite permutation groups and aperiodic (group-free) semigroups. Over infinite carriers ($\mathbb{Z}$, `(:seq ?a)`), equating `:group` with empirical `share >= 9/10` inversion and dumping everything else into `:reset` misclassifies the three algebraic structures that actually drive program synthesis:
       1. *Guarded Sections / Injective Embeddings (Cancellative Non-Groups):* Integer multiplication `(* k u) = c` (annihilator $k = 0$, exact divisibility guard `(= (* (/ c k) k) c)` on $k \neq 0$), `dbl` ($2u = c$), `cons`, and `snoc` are **monomorphisms, not bijections**, yet have $|\text{fiber}| \le 1$: off-image targets yield immediate $|\text{fiber}| = 0$ refutation, while on-image targets yield $|\text{fiber}| = 1$ exact determinization!
       2. *Quotient-Fibered Group/Monoid Operations:* `zip_add(xs, ys)` truncates to $\min(|xs|, |ys|)$, giving $|\text{fiber}| = \infty$ (`share < 0.5`) so `reorient` tags it `:reset`---yet fibered over the prefix-length functor $\pi_\ell : \mathrm{Seq}_{\ge \ell} \twoheadrightarrow \mathrm{Seq}_{= \ell}$, `zip_add` is an exact abelian group (`exploded-qsolver`).
       3. *Aperiodic Monotone, Abelianizing, and Catamorphism Maps (True KR Complexity-0 Resets That Admit Tight Invariants!):* `sort_asc`, `min`, `max`, `<`, `sum`, and `length` have Krohn--Rhodes group complexity `0`, yet are far from featureless sinks: monotone maps form **Galois connections** (residuation -> exact P3 interval bounds); `sort_asc` preserves the **multiset abelianization** ($\mathrm{Seq}(A) \twoheadrightarrow \mathbb{N}^A$, a lossless $S_n$-orbit quotient!); and associative folds (`length`, `sum`, `max_el`) are **free-monoid catamorphism homomorphisms** from $(\mathrm{Seq}, \mathrm{concat}, \varepsilon)$.

5. **Missing Unified Functorial Kraft-MDL Law Across Level-Crossing Moves**
   - **What Section 2 Overlooks:** Level-crossing moves currently collide with two opposite MDL pricing distortions in `v2/` (cross-checked via [`reflection.md`](reflection.md) \S 2.3 & \S 5 #2, [`claim_c_phase3_4_second_audit.md`](claim_c_phase3_4_second_audit.md) \S 2.2 S3, [`symmetry_audit.md`](symmetry_audit.md) \S 6, and `IRAE.md` \S 2.5 #2 & \S 5.4 #4):
     - *Over-penalizing compiled structural transports (wrapper confirmation tax):* `law-route` uses a custom `*law-size* = :law` rule (`|L| + |R| - |y|`), whereas `build-endomap-elem` expands a 3-node recurrence into a ~15-node `(fold ... (tabulate ...))` wrapper, `dual-chart-route` wraps `(\Psi (tabulate ... (\Phi x)))`, and Stage-0 `:prelude` HOFs beta-reduce into raw `*grammar*` ASTs (`reconstruct-hof-term` at `synth.lisp:3158`), inflating size-order confirmation work.
     - *Under-penalizing short learned macros on few passive rows (visual impostors):* In `IRAE.md` \S 5.4 #4, adding learned Pass-2 macros caused `1D-ARC` impostors to jump (`27 -> 54..69`) because `v2/synth.lisp:474` still initializes `(problem-baseline p)` to unconditional `(column-bits target type)` rather than the input-conditional residual baseline $B_{\mathrm{leaf}}(Y \mid X)$ validated in `IRAE.md` \S 2.5 #2---allowing a 2-node macro `(ref_f x0)` to beat raw output bits on 3 passive rows even when $Y$ is 95% identical to $x_0$!

---

## 3. Six Concrete Mid-Implementation Upgrades for Mathematical Elegance (Stages 3--5)

Each recommendation below simplifies host-Lisp special cases while closing the gaps above within the existing Stages 3--5 roadmap.

1. **Replace Decorative `:group/:reset` With a 4-Rung Morphism Lattice in `:instances` (and Fix the `load.lisp` Boundary)**
   - **Architectural Change:**
     - Upgrade `sym-catalog-kr-classes` into an operational **4-Rung Morphism Trait Lattice** audited via `experiment` and cached in `:instances` across *all* active scope types (including `(:gf p)` and 2D grids, not just `(:seq :int)`):
       1. *Rung I --- Certified Bijection / Dual Chart ($\Phi \dashv \Psi$, $|F| = 1$ total):* enables lossless chart conjugation and bidirectional `solve-for`.
       2. *Rung II --- Guarded Section / Partial Injection ($f(g(c, k), k) = c$ on image guard $G(c, k)$, $|F| \le 1$):* covers `*`, `dbl`, `cons`, `snoc`; off-guard rows refute immediately ($|F| = 0$), on-guard rows determinize ($|F| = 1$).
       3. *Rung III --- Quotient-Fibered Homomorphism ($h(\mathrm{op}_1(a, b)) = \mathrm{op}_2(h(a), h(b))$):* covers prefix projections $\pi_\ell$ (`zip_add`), free-monoid catamorphisms (`length`, `sum`, `max_el`), parity/modular maps, and multiset abelianization (`sort_asc`).
       4. *Rung IV --- Monotone Galois / Coarse Relational Adjoint ($f^\sharp$):* interval residuation + empirical `wake` bitmasks.
     - Move the domain-blind morphism query hooks and Stage-0 `gather`/prelude bootstrap into the standard kernel startup path so standalone `(load "v2/load.lisp")` is not missing `gather`, `kernel-prelude-hofs`, `*op-dual-chart-fn*`, `*op-qsolvers-fn*`, and `*op-homomorphisms-fn*`.
   - **Mathematical Payoff:** Rung-III homomorphisms can **actually transport fiber invariants** during search---pulling $h(Y)$ back into an immediate scalar/quotient constraint on child holes (`length(wanted)`, `sum(wanted)`, multiset/prefix invariants) instead of merely tie-breaking `qsolvers` sort order.
   - **Concrete Touchpoints:** [`v2/reorient.lisp`](../v2/reorient.lisp), [`v2/law.lisp`](../v2/law.lisp), [`v2/gates/stage0-laws.lisp`](../v2/gates/stage0-laws.lisp), [`v2/load.lisp`](../v2/load.lisp).

2. **Thread P3 `fiber` End-to-End Through `pullback-ast-fiber` and Pre-Enumeration Bank Pruning**
   - **Architectural Change:**
     - Update `pullback-ast-fiber` and `pull-hof-node` (`v2/synth.lisp:3090--3586`) to pass `fiber` structs (not flat `cur-w` vectors), preserving candidate sets, intervals, bitmasks, and row inequalities across multi-step spines when $|\text{fiber}| > 1$.
     - Inside `make-relational-fiber` (`v2/store.lisp:1220--1239`), cross-reduce `:exact`, `:candidates`, and `:intervals` into `:masks` (and vice versa) so exact candidate/interval bounds tighten pre-enumeration `wake`/domain generators *before* `apply-op-column` runs, rather than filtering post-enumeration in `examine-leaf-class`.
     - When a high-MI coordinate in `chart-route` fails `dependency = 1` on witness rows $Y[r_1] \neq Y[r_2]$ with $Z[r_1] = Z[r_2]$, record `(r1 . r2)` in `fiber-conflicts` so Stage 5's separator/DIP route has concrete conflict pairs to split.
     - Include a canonical digest of `problem-fiber` and active symmetry/route switches in `build-problem-memo-key` (`synth.lisp:4038--4053`).
   - **Mathematical Payoff:** Turns P3 from a passive post-check container into a true contravariant functor $m^* : \mathsf{Fib}(S) \to \mathsf{Fib}(S')$ that beats \S 2.1's Amdahl trap.
   - **Concrete Touchpoints:** [`v2/store.lisp`](../v2/store.lisp), [`v2/synth.lisp`](../v2/synth.lisp), [`v2/wake.lisp`](../v2/wake.lisp).

3. **Unify `collect` as Parameterized Monoidal Pushforward $\Sigma_m^{(e,\oplus)}$**
   - **Architectural Change:** Following [`plan_v2c_audit.md`](plan_v2c_audit.md) (\S 1.3.2 #1), parameterize `collect` along any `(:row S)` morphism $m : S' \rightharpoonup S$ by any certified commutative/associative monoid `(e, op)` in `:instances` (`list` for `tabulate`, `and`/`every` for universal $\Pi_m$ verification, `or`/`some` for existential $\Sigma_m$ fiber pushforward, `+`/`*`/`min`/`max` for `aggregate-route`).
   - **Mathematical Payoff:** Realizes the full hyperdoctrine adjoint triple $\Sigma_m \dashv m^* \dashv \Pi_m$ in a single store primitive and naturally handles multi-sequence fiberwise reductions (such as `seq-corr`) without bespoke host-Lisp aggregation loops.
   - **Concrete Touchpoints:** [`v2/store.lisp`](../v2/store.lisp), [`v2/synth.lisp`](../v2/synth.lisp) (`aggregate-route`, `tabulate-route`).

4. **Adopt One Functorial Two-Part Kraft-MDL Law With Input-Leaf Baseline $B_{\mathrm{leaf}}(Y \mid X)$**
   - **Architectural Change:**
     - Upgrade `problem-baseline` in `v2/synth.lisp:474` from unconditional `(column-bits target type)` to the input-conditional residual baseline:
       $$B_{\mathrm{leaf}}(Y \mid X) \;=\; \min\!\Big(L(Y),\; \min_{X_i}\big[1 + \log_2 m + L_{\mathrm{corr}}(Y \mid X_i)\big]\Big)$$
       already validated on cold public suites in `IRAE.md` \S 2.5 #2.
     - Apply `plan_v2c.md` \S 6.3 Rule 1 (*"A verified bijection transfers code lengths for free"*): price certified dual-chart conjugations $(\Phi, \Psi)$, `(:row positions)` endomap transports, and certified Stage-0 combinators by $\log_2|\mathcal{C}_{\mathrm{active}}| + \sum_j L(t_j)$ (combinator/chart prefix choice + component code lengths) rather than expanded wrapper AST node count, with zero ad-hoc `:size` or `:prior` hacks.
   - **Mathematical Payoff:** Simultaneously eliminates Pass-2 short-macro impostors on 3-row visual tasks and removes artificial confirmation-size penalties on compiled level-crossing transports while keeping `offer` strictly Kraft-valid.
   - **Concrete Touchpoints:** [`v2/synth.lisp`](../v2/synth.lisp), [`v2/codec.lisp`](../v2/codec.lisp), [`v2/law.lisp`](../v2/law.lisp).

5. **Make P5 `simpNF` Process-Canonical and Populate It From Certified Functor/Homomorphism Laws**
   - **Architectural Change:**
     - Replace the non-canonical `(- (term-id a) (term-id b))` fallback in `term<` (`v2/laws.lisp:124`) with a total structural lexicographic order over operator symbols, literal payloads, and de Bruijn indices ([`v2/notes/decisions-beyond-the-plan.md`](../v2/notes/decisions-beyond-the-plan.md) #12).
     - Feed certified/subspace-verified Stage-0 and X6 equations---involution/dual-chart cancellation $\Psi(\Phi(x)) \to x$, homomorphism pushdowns $h(\mathrm{tabulate}\ \dots)$, and functor composition (`map` fusion)---into `kernel-simp-rules` alongside the 2 existing `:functor-axiom` laws.
   - **Mathematical Payoff:** Makes `simpNF` deterministic across SBCL processes and collapses syntactic duplicates in `*library*` and HOF unfolding before they consume bank slots.
   - **Concrete Touchpoints:** [`v2/laws.lisp`](../v2/laws.lisp), [`v2/library.lisp`](../v2/library.lisp), [`v2/reorient.lisp`](../v2/reorient.lisp).

6. **Keep `wl-refine` and `find-space-map` Honest Entering Stage 5**
   - **Architectural Change:**
     - Update `IRAE.md` \S 2.1 (`L51`) and \S 2.4 (`L120`) so readers can tell at a glance that `wl-refine` and `find-space-map` currently have `0` callers in `synth.lisp`/`reflect.lisp` and that `:problems` does not yet record an implication DAG.
     - Before wiring space morphisms into Stage 5, generalize `find-space-map` (`v2/store.lisp:294--385`) from equal-size whole-space bijection (`same-space-shape-p`) to **injective and functional directed space homomorphisms** $A \to B$ (`IRAE.md` \S 8.2 #1).
     - Target `target-orbit-reps` first at **exact automorphism orbit lifting of verified nogoods/subproblems** (Crawford/Shatter-style symmetry breaking, [`claim_c_phase3_4_second_audit.md`](claim_c_phase3_4_second_audit.md) \S 8.4), gating any 1-WL motif index strictly on positive counterfactual net-cell savings (`Learn + Search < Baseline`) on unplanted tasks.
   - **Mathematical Payoff:** Aligns `store.lisp`'s graph-morphism machinery with the hyperdoctrine morphism category $\mathbf{FinSet}_\bot$ and avoids paying 1-WL hashing overhead where direct orbit quotienting suffices.
   - **Concrete Touchpoints:** [`v2/store.lisp`](../v2/store.lisp), [`v2/record.lisp`](../v2/record.lisp), [`docs/information_routing_and_experimentation.md`](information_routing_and_experimentation.md).

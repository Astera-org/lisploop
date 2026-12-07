---
header-includes:
  - \usepackage{amsmath}
  - \usepackage{amssymb}
  - \usepackage{tikz}
  - \usetikzlibrary{arrows.meta,positioning,fit,backgrounds,calc}
---

# Beyond $O(c \cdot b^d)$: Program Synthesis as Topological Quotienting, Dual-Chart Discovery, and Execution-Clique Cutting

*7 December 2026.*

## Reference Prompt

> Please familiarie yourself with the progarm synthesis work here.  In `docs/reflection_datasets.md` and `docs/datasets.md`, a headline comment is that the search tree is sized as `O(c * b^d)` where `b` is the branching factor and `d` is the depth.  
> Reduction of search space is done by:
>
>   1. Changing the leading constant on the `O()` - inherently limited, as X4 shows. 
>   2. Reducing the branching factor through contextual policy
>   3. Reducing the depth with expressive library primitives (which also entails increasing `b`, if the policy is not good..)
>   4. Factorizing the problem, by turning a product into a sum.  This, I think, means cutting dependencies between search arms, which necessarily means cutting dependencies between execution cliques. 
>
> The four-part decomposition is clean and consistent, but I'm struggling to really understand how it relates to the other forms of combatting Ahmdahl's law as described in the prompts and planning docs.  
>
> a. CDCL is a means of lopping off large fractions of hypothesis space.  As has been noted in the docs, this is really only limited to SAT problems; the fraction eliminated for program synthesis problems are asymptotically small, and as observed, "semantic equivalence is often more powerful than syntactic equivalence". 
>
> b. Likewise, we've not seen rousing success of the law-based synthesis route, including symmetry-finding, that allows for lifted equivalence (expessions, not bare values), and should thereby allow stronger partitioning of the search space.  This feels distinct from merely "reducing the branching factor" -- it's **changing the search space itself** by learning connectivity rules and hence topology.  This could and can permit moving to a different, easier problem -- like time vs frequency space (which , notably, is governed/can be inferred through a conservation law!!!)
>
> c. I suppose reflection usually results in library primitives, which then do reduce depth, but I also think that reflection enables the whole spectrum of conserved-structure extraction plus scoping or guarding to the correct context, and it is the level-jumping conserved pattern + activity extraction that generalizes both policy, library, and new search space generation.  Vocabulary itself is basically a generated new 'proxy search space'; heuristics are a auxilary, approximate and possibly rather divorced space from the original problem.  And that's good! 
>
> d. In light of topological structure, ( 4) above is straightforwardly a 'cut' - which, imho, is representable in the DSL, and is searched for by the guards.  But is this as general as 4 suggests?  
>
> Based on these, I argue strongly that the reading in the datasets docs is far, far to limited, and we very much need to look beyond the enumerative and search-tree motivated perspective to generated and inferred topologies and geometries.  That is part of the core thrust of the kernel, and the core hurdle to be tackled with the reflective work.  (Program synthesis is itself the process of generating new spaces, topological or geometric, in the form of intermediate variables anyway...)
>
> Can you examine these claims, carefully cross-reference to all the (growingly extensive) list of markdown documentation here, and find syntheses?  As always, I welcome any experiments that can be run, along with literature support + different perspectives on the problem.

> **Note on methodology and metering.** Nothing under `v2/`, `v1/`, `baselines/`, or `docs/datasets/` was modified for the experiments reported here. All four Common Lisp experiment suites live in `docs/topological_synthesis/` (`457` `cccc` points total, `max: 98` via `./measure_complexity.sh docs/topological_synthesis`), load committed `v2/` (`d4d54ee`) read-only via `bash docs/topological_synthesis/run.sh parallel`, meter every candidate evaluation in `v2`'s deterministic cell ledger, and verify every synthesized program on `100`--`200` held-out rows.

---

## 1. Executive Thesis: Why the $O(c \cdot b^d)$ Framing Is Too Narrow

In `docs/datasets.md` (section 3.1, lines 204--218) and `docs/reflection_datasets.md` (section 1, line 18), search reduction is organized around an enumerative tree of size $O(c \cdot b^d)$ acted upon by four levers:

1. **Shrinking the leading constant $c$** via route weights / scheduling (capped at $\le 2.5\times$ on `X4`);
2. **Shrinking the branching factor $b$** via contextual scope/policy ($105\times$ oracle ceiling on `X4`);
3. **Shrinking the depth $d$** via expressive library primitives (which increases $b$ unless tightly guarded);
4. **Turning a product into a sum** ($b^{d_1+d_2} \to b^{d_1} + b^{d_2}$) by checking parts independently.

Your critique is mathematically and architecturally exact, and the full repository record bears it out: **$O(c \cdot b^d)$ presupposes a fixed ambient syntax/state graph and monotonic progress in raw AST size**. It treats program synthesis as *navigating a pre-existing tree*, whereas both the founding research architecture (`docs/prompt4.md:12-85`, `docs/plan_v2_prompt.md:1-15`, `docs/LINEAGE.md`) and the actual kernel algebra (`v2/store.lisp`) treat synthesis as **constructing new topological spaces and geometric charts on the fly**---where every intermediate variable, `Space`, `(:row S)` morphism, quotient fiber, and proxy vocabulary *changes the connectivity (topology) and metric (geometry) of the problem itself*.

> **Important (Three phenomena in the corpus that cannot be stated inside fixed-space $O(c \cdot b^d)$).**
>
> 1. **Non-monotonic "mountain passes"** (`docs/prompt4.md:44, 69`; `v1/plan7/plan7.md:449-457`): Basis expansions and chart transforms---Walsh--Hadamard `wht4`, projective double-angle tangents $(\cos 2\theta, \sin 2\theta) \in \mathbb{RP}^1$ (`docs/reflection_datasets.md:154-161`), or signed object level-sets $d_{\text{box}}(i)$---*increase* local AST depth $d$, yet collapse downstream coupling from exponential multi-position search to $O(1)$-depth fiberwise readout.
> 2. **Dual-space isomorphism**: Moving from primal sequences to frequency coefficients or quotient orbifolds ($\mathbb{Z}^2 \to \mathbb{Z}^2/S_2$ via `(min, max)`) does not merely delete branches of the primal tree; it transports the specification into a dual category where global convolutions become diagonal elementwise products.
> 3. **Intermediate variables as space generators**: Introducing a latent variable $Z = g(X)$ does not hold $(b, d)$ fixed on the ambient space---it induces an equivalence relation $\ker(Z)$ on the base space (`group-rows`), collapses row cardinality $\lvert S\rvert \to \lvert S/\ker(Z)\rvert$, replaces $m$ raw leaves by $r \ll m$ sufficient statistics, and severs downstream execution cliques.

\begin{center}
\resizebox{\textwidth}{!}{%
\begin{tikzpicture}[
  >=Latex,
  box/.style={draw, rounded corners=2pt, fill=white, align=center, font=\footnotesize, inner sep=5pt, minimum height=0.95cm},
  grp/.style={draw, dashed, rounded corners=3pt, inner sep=7pt},
  hdr/.style={font=\scriptsize\bfseries}
]
  \node[box, text width=2.55cm] (e1) {1. Reorder ($c$)\\$\le 2.5\times$ ceiling};
  \node[box, text width=2.55cm, right=0.35cm of e1] (e2) {2. Filter ($b$)\\contextual scope};
  \node[box, text width=2.55cm, below=0.55cm of e1] (e3) {3. Macros ($d$)\\risks $+b$ bloat};
  \node[box, text width=2.55cm, below=0.55cm of e2] (e4) {4. Parallel Split\\$b^{d_1} + b^{d_2}$};
  \node[box, text width=5.45cm, anchor=south] (e0) at ($(e1.north)!0.5!(e2.north) + (0,0.55cm)$) {Fixed Ambient Coordinates $X \to Y$\\Fixed Grammar Tree $O(c \cdot b^d)$};
  \node[hdr, above=0.14cm of e0.north] (eh) {Enumerative Tree View (\texttt{docs/datasets.md})};
  \begin{scope}[on background layer]
    \node[grp, fill=gray!6, fit=(eh)(e0)(e1)(e2)(e3)(e4)] (eg) {};
  \end{scope}
  \draw[->] (e0.south -| e1.north) -- (e1.north);
  \draw[->] (e0.south -| e2.north) -- (e2.north);
  \draw[->] (e1.south) -- (e3.north);
  \draw[->] (e2.south) -- (e4.north);

  \node[box, text width=4.15cm, right=1.25cm of e2] (t1) {(a) Lifted Conflict \& Determinicity\\(CADET / Ext.\ Res.\ / 1-WL)};
  \node[box, text width=4.15cm, right=0.40cm of t1] (t2) {(b) Conservation Dual Charts\\($\Phi \dashv \Psi$, Parseval, Orbifolds)};
  \node[box, text width=4.15cm, below=0.55cm of t1] (t3) {(c) Guarded Reflection + Proxy\\Vocab DFTA + Divorced Metrics};
  \node[box, text width=4.15cm, below=0.55cm of t2] (t4) {(d) 5 Execution-Clique Cuts\\(Guard, Quotient, Serial, Endomap)};
  \node[box, text width=8.70cm, anchor=south] (t0) at ($(t1.north)!0.5!(t2.north) + (0,0.55cm)$) {Joint Store: $\text{Search Activity} \times \text{Execution DAG} \times \text{Base Values}$\\(\texttt{v2/store.lisp}: \texttt{Space}, \texttt{(:row S)}, \texttt{dependency}, \texttt{subspace}, \texttt{group-rows})};
  \node[box, text width=8.70cm, anchor=north] (t5) at ($(t3.south)!0.5!(t4.south) - (0,0.55cm)$) {Re-Coordinatized Quotient \& Dual Spaces with Diagonal / Fiber-Local Connectivity};
  \node[hdr, above=0.14cm of t0.north] (th) {Topological--Geometric Kernel View (\texttt{docs/prompt4.md} + \texttt{v2/store.lisp})};
  \begin{scope}[on background layer]
    \node[grp, fill=gray!6, fit=(th)(t0)(t1)(t2)(t3)(t4)(t5)] (tg) {};
  \end{scope}
  \draw[->] (t0.south -| t1.north) -- (t1.north);
  \draw[->] (t0.south -| t2.north) -- (t2.north);
  \draw[->] (t1.south) -- (t3.north);
  \draw[->] (t2.south) -- (t4.north);
  \draw[->] (t3.south) -- (t5.north -| t3.south);
  \draw[->] (t4.south) -- (t5.north -| t4.south);
\end{tikzpicture}%
}
\end{center}

### 1.1 The Universal Amdahl's-Law Diagnosis Across `v1/` and `v2/`

Every time an experiment in this repository attempted to combat exponential blowup by **reordering routes** or **filtering candidates at the check boundary of an unquotiented space**, Amdahl's law defeated it. Every large win came instead from **quotienting or re-coordinatizing the space *before* bank enumeration**:

| Mechanism & Source | Where It Acted | Measured Effect | Why Amdahl's Law Blocked It (and What Broke Through) |
|:-------------------|:---------------|:----------------|:-----------------------------------------------------|
| **Scalar route weights** (`v2/notes/scheduler-predictions-2026-12-03.md:211-225`) | Priority queue over fixed routes | `1.20x`--`1.33x` ($\le 2.5\times$ ceiling; oracle leaf-only `1.49x`) | `59%`--`61%` of `X4` cells sit in losing routes, so permuting route order without altering child spaces can never exceed `~2.5x`. |
| **`v2/vocab.lisp` 1-step `aim-at`** (`v2/README.md:298`, `docs/plan_v2c_x4_audit.md:49-74`) | Level-$(S-1)$ unary goal check + `581M`-cell build | `2.4%` cell savings (`5.3%` ceiling) | Pruned only the final unary layer while leaving sizes $1 \dots S-2$ unquotiented; fixed by **multi-step backward BFS in the proxy word space** (**`3.29x`**, Exp C2 below). |
| **Equivariance check filter** (`symmetry.md:241`) | Post-generation symmetry check | `6.3%` cell savings | Enumerated asymmetric terms first, then discarded them; fixed by **quotienting positions via well-founded `(:row S)` endomaps** (`recur 8/8`, `reflect 9/9`, `period 6/6`, `docs/reflection.md:172-179`). |
| **Neo Word-EMC on shared `unnest` bank** (`docs/reflection.md:128-132`) | `meets-requirement-p` hole check (`82.1%` checks pruned!) | `0.4%` cell savings | Surjective aggregates (`sum`, `head`, `min_el`) shared one unquotiented element bank with non-negative aggregates (`len`, `count_pos`), forcing full enumeration anyway. |
| **Post-hoc law rewriting (`v1` & `v2`)** (`docs/plan_v2c.md:241`, `v2/README.md:251`) | Syntactic canonicalizer (`v1`) / 1-hop `wanted` peeling (`v2` `laws=1`) | `v1`: `385x` slowdown; `v2` `X4`: `297 -> 296`, `+14.4%` cells; `factor-zipadd`: `6 -> 2` | Rewriting inside the primal space pays per-term algebraic overhead without changing space topology; fixed by **conservation-inferred dual charts** (**`>2,630x`**--**`3,682x`**, Exp A1) and **prefix-quotient clique cuts** (**`6/80 -> 71/80`**, Exp B1). |
| **Expanded-AST confirmation debt** (`v2/notes/laws-and-symmetry-2026-12-03.md:280-360`) | `confirm-limit` sized by macro-expanded `ops.lisp` AST | Held $O(b^{d/2})$ hits hostage to $O(b^d)$ confirmation | A decomposed or dual solution compiles to a 12--15 node primal wrapper (`fold`/`tabulate`), forcing the root bank to exhaust size 12 unless priced by **component / chart description length**. |
| **Unguarded accumulation (`ladder=1`, readings)** (`docs/reflection_datasets.md:25`, `docs/reflection_audit_old.md:15-35`) | Global scope expansion without base-value guards | `LF250`: `92 -> 56`; `DreamCoder`: `150 -> 122`; `X4`: `297 -> 292` | Minton's utility problem: unguarded abstractions shrink $d$ on matching tasks but inflate $b$ everywhere else. |

---

## 2. Claim (a): CDCL, Syntactic vs. Semantic Equivalence, and Proof-Complexity Level-Jumping

### 2.1 Corpus Provenance

While the exact sentence *"semantic equivalence is often more powerful than syntactic equivalence"* is a paraphrase rather than a verbatim string in git history, the exact principle is developed step-by-step across the corpus:

- `v1/deprecated/plan2.md:569-579`, `v1/deprecated/plan3.md:198-205`, and `v1/deprecated/plan6.md:726-733` establish that observational equivalence (OE) collapses entire semantic behavioral fibers across *all* syntactic forms in $O(1)$ hash lookup, whereas syntactic law rewriting (`e-graphs` / term canonicalization) only equates terms connected by known axioms and caused `v1`'s `385x` slowdown (`docs/plan_v2c.md:214-245`).
- `docs/research/lit-search.md:38-40, 256-260` contrasts Neo's *Conflict-Driven Synthesis* (Feng, Martins, Bastani & Dillig, PLDI 2018)---where **Equivalence Modulo Conflict (EMC)** lifts one failed program into a *semantic behavioral class* pruning thousands of syntactically distinct completions---against syntactic nogoods that kill a single tree prefix.
- `docs/research/search-engine.md:873-926` diagnoses why `v1`'s CDCL engine (`1-UIP` / `DIP` in `v1/nogoods.lisp:500-560`) dominated finite-domain CSPs (17-clue Sudoku, N-Queens) yet contributed negligible pruning to open-term synthesis, motivating `docs/reflection.md:97-103`'s shift to **CADET 2QBF determinization** and **1-WL conflict motif quotienting**.

### 2.2 Why Ground CDCL Collapses SAT Yet Evaporates in Open Program Synthesis

In propositional SAT over $n$ variables, the search space is the **fixed hypercube $\{0,1\}^n$**. Every variable $x_i$ is a global coordinate shared across all branches:

1. A learned clause of width $k \ll n$ immediately amputates an exact **$2^{-k}$ constant fraction** of the *entire* space $\{0,1\}^n$.
2. Via Boolean Constraint Propagation (BCP), clauses chain across shared coordinates (`1-UIP` dominators) to force unit literals before branching.

In program synthesis over an open term algebra $\mathcal{T}(\Sigma, X)$, **there are no fixed global coordinates**:

1. At AST size $S$ with effective arity-weighted branching $b$, forbidding a specific syntactic subtree or parent-child nogood of size $k$ eliminates at most $O(S \cdot b^{S-k})$ of $O(b^S)$ trees---a fraction $O(S \cdot b^{-k})$ that decays rapidly as grammar breadth $b$ grows.
2. **Semantic Observational Equivalence (OE)** (`bank` in `v2/store.lisp:140-175`) quotients $\mathcal{T}(\Sigma, X)$ by execution value on the input rows $S$: $[\![t_1]\!]_S = [\![t_2]\!]_S$. Instead of subtracting a tiny wedge of trees, OE **changes the base of the exponent** from $b_{\text{syn}}$ to $b_{\text{sem}}$ (`99.0%`--`99.8%` collapse by depth 4--5 in `docs/research/lit-search.md:38-40`).

### 2.3 Experiment C1 (`exp_cdcl_and_proxy.lisp`): Exact Syntactic Tree Explosion vs. Semantic OE & Ground Nogoods

We measured exact dynamic-programming tree counts against `v2`'s metered semantic `bank` across `v2`'s full 60 typed operator instances (`51` library functions + core arithmetic) over 8 rows:

| AST Size $S$ | Raw Typed Syntactic Trees | OE Candidates Evaluated | Distinct Semantic Classes | Syntactic Duplicates Collapsed by OE | Upper-Bound Fraction Killed by One Size-2 Syntactic Nogood |
|-------------:|--------------------------:|------------------------:|--------------------------:|-------------------------------------:|-----------------------------------------------------------:|
| `1` | `4` | `0` *(leaves)* | `4` | `0.00%` | `25.000%` |
| `2` | `78` | `78` | `68` | `12.82%` | `1.282%` |
| `3` | `1,898` | `1,838` | `1,203` | `36.62%` | `0.211%` |
| `4` | `48,590` | `33,660` | `17,310` | **`64.38%`** | **`0.161%`** |
| `5` | `1,274,422` | *(projected)* | *(projected)* | *(`>80%`)* | **`0.148%`** |

### 2.4 Three Topological Escapes Beyond Ground CDCL (Literature + Kernel Synthesis)

Even semantic OE only quotients *forward* values on the current space; and as Neo Word-EMC showed (`docs/reflection.md:128-132`), semantic conflict clauses checked *after* enumerating an unquotiented child bank still hit Amdahl's wall (`82.1%` hole checks pruned $\to$ `0.4%` cell savings). Proof complexity and synthesis theory identify **three topological lifts** that give conflict learning exponential leverage in program synthesis:

1. **Tseitin's Extended Resolution (1968) & Dual Implication Points (DIP)** (`docs/prompt4.md:73`, `v1/nogoods.lisp:505`): Ground Resolution (and thus standard CDCL) requires exponentially large proofs on pigeonhole, parity, and Tseitin graph formulas because it is trapped in the raw input variables. **Extended Resolution** adds extension definitions $z \leftrightarrow \psi(x)$---*generating new intermediate coordinates*---which collapses exponential refutations to polynomial size. In program synthesis, introducing an intermediate fiber variable $z = g(x)$ is literally Extended Resolution over execution traces.
2. **2QBF Incremental Determinization (CADET --- Rabe & Seshia, CAV 2016)** (`docs/reflection.md:102`, `docs/reflection/exp2-cadet-determinize.lisp`): Program synthesis has quantifier prefix $\exists P.\,\forall x \in S.\,\Phi(x, P(x))$ (and per-construct hole synthesis $\forall x \in S.\,\exists y.\,R(x, y, \text{wanted})$). CADET jumps levels from 0/1 truth assignments to **functional determinicity fibers + Skolem subspaces**: wherever an inverse relation has singleton fibers, `y` becomes deterministic (`subspace` excluding `*none*`), giving child synthesis an exact `:target` column (`8.78x` geometric mean, up to **`951.4x`** speedup on `keep_after_k`).
3. **1-WL Causal Conflict Quotienting** (`docs/reflection/exp3b-wl-amo.lisp`): Taking the backward causal slice of a refutation DAG and running 1-dimensional Weisfeiler--Leman color refinement quotients out concrete indices/digits, automatically discovering lifted topological conflict schemas (Sudoku Pointing Pairs and row/column-invariant $C_4$ X-Wings).

---

## 3. Claim (b): Laws, Symmetry, Lifted Equivalence, and Conservation-Inferred Dual Spaces

### 3.1 Autopsy: Five Reasons Law-Based Synthesis & Symmetry Faltered in `v1/` and `v2/`

Cross-referencing `docs/research/laws-library.md:68-70`, `docs/plan_v2c.md:241`, `v2/law.lisp:140-185`, `symmetry.md:205-212`, and `v2/notes/laws-and-symmetry-2026-12-03.md:280-360` explains why laws and symmetry underperformed despite sound motivation:

1. **Same-space rewriting instead of chart transport:** `v1` used laws to canonicalize candidate ASTs inside the *same* search space (`385x` overhead). `v2`'s `laws=1` (`v2/law.lisp:140-185`) mines empirical identities $L(u,k) = R(u,k)$ on probes, but applies them only as **1-hop algebraic peeling on `wanted`** inside the primal root space (`X4`: `297 -> 296` sound, `+14.4%` cells; `Gate X1`: `0.016s -> 0.52s`, `32.5x` slower).
2. **Truncation blindness on binary operators:** On `factor-zipadd`, `zip_add` truncates to $\min(\lvert x_0\rvert, \lvert x_1\rvert)$, dropping unquotiented functional `dependency` below `0.5` so standard `reorient` builds *no* solver and `laws=1` regresses `6/80 -> 2/80` (`docs/reflection_datasets.md:76-78`).
3. **Passive IID rows hide symmetries:** `symmetry.md:205-212` measured that **`73.7%` of `X4` truth programs possess exact mathematical symmetries** under simulator probing, yet **only `0.6%` (`2/339`)** contain symmetric input pairs in 8 passive IID rows (`99.2%` of true symmetries are invisible without active simulator probes!).
4. **`v1` `:sampled` domain lockout:** `v1`'s `discover-laws` marked every infinite domain (`:int`, `(:seq :int)`) as `:sampled` and refused to prune or reorient with `:sampled` laws (`docs/research/laws-library.md:68-70`).
5. **Expanded-AST confirmation penalty:** When a symmetry or law route emits a `fold` or `tabulate` macro-expansion of 12--15 primal nodes, `synth.lisp`'s size-ordered confirmation forces the primal bank to exhaust up to size 12--15 before accepting it.

### 3.2 Why Lifted Equivalence Changes Search-Space Topology (Time $\leftrightarrow$ Frequency & Orbifolds)

Your insight here connects directly to classic and modern representation theory (Saul Amarel 1968 on problem reformulation; Koopman 1931 linearizing observables; Pontryagin / Fourier duality; `docs/research/cross-space.md:336-348`):

- Reducing $b$ keeps the **same vertices and edges** and merely deletes transition labels.
- **Lifted equivalence / conservation-inferred chart change** uses an algebraic law over *expressions*---such as a conservation law $E(\Phi(u)) = c \cdot E(u)$, an involution $\Psi(\Phi(u)) = u$, or an action invariance $f(g \cdot x) = f(x)$---to construct a **functor $\Phi : \mathcal{X} \to \hat{\mathcal{X}}$ into a dual or quotient space**:
  - **Quotient orbifolds:** Commutativity $f(x, y) = f(y, x)$ induces the $S_2$ orbifold chart $(lo, hi) = (\min(x,y), \max(x,y))$, folding $\mathbb{Z}^2 \to \mathbb{Z}^2/S_2$ (`6,544x` measured ceiling on `fold` tasks in `v2/notes/laws-and-symmetry-2026-12-03.md:608-614`). Stroke-reversal symmetry $\theta \simeq \theta + \pi$ induces the projective tangent bundle $\mathbb{RP}^1$ via $(\cos 2\theta, \sin 2\theta)$, slashing Omniglot 1-shot error from `62.30% -> 15.19%` (`docs/reflection_datasets.md:156-180`).
  - **Conservation-inferred spectral duality:** Unitary/orthogonal transforms (Fourier, Walsh--Hadamard) are characterized by **Parseval's energy conservation law** $\|\Phi(u)\|_2^2 = N \|u\|_2^2$ (via Noether/unitarity) and self-duality $\Phi(\Phi(u)) = N \cdot u$. In primal time/index space, dyadic convolution $(x \star y)_i = \sum_{j=0}^{N-1} x_j \, y_{i \oplus j}$ couples **every input index to every output index** (dense execution clique; single-position fiber `dependency < 1`). Under $\Phi = \texttt{wht4}$, connectivity **diagonalizes**: $\widehat{(x \star y)}_k = \hat{x}_k \cdot \hat{y}_k$, so each dual coordinate $k$ depends *only* on position $k$ (`dependency = 1.000`!).

### 3.3 Experiment A1 (`exp_dual_topology.lisp`): Automated Parseval Conservation Discovery & Time $\leftrightarrow$ Frequency Transport

We added four general unary sequence transforms (`wht4`, `div4_all`, `diff_chart`, `running_sum` --- zero convolution primitives!) to `v2`'s 51-function library:

1. **Simulator conservation & inverse audit (`1,354,081` cells total):** Probing unary `(:seq :int) -> (:seq :int)` operators on 30 random vectors automatically discovered Parseval energy conservation $E(\texttt{wht4}(u))/E(u) = 4$ (`reverse` $= 1$) and synthesized exact expression-level left-inverses via `v2`'s own `bank`: $\Psi_{\texttt{wht4}}(c) = \texttt{(div4\_all (wht4 c))}$ and $\Psi_{\texttt{diff\_chart}}(c) = \texttt{(running\_sum c)}$.
2. **Zero-smuggling topological chart selector:** Given any task, `v2` explodes output positions and measures `store.lisp`'s **lifted fiber determinicity** `dependency(Y_pos, [idx, X_pos_at_idx])` in primal vs.\ each invertible chart $(\Phi, \Psi)$. Transport fires *only* when $\Phi$ strictly lifts fiber determinicity to `1.000`, pulling the dual solution back via $\Psi(\hat{F}(\Phi(x), \Phi(y)))$:

| Task (200 held-out rows, 15M cell cap) | Fiber Determinicity (`Primal -> wht4 Dual`) | Primal `v2` Default | Primal `v2` `laws=1` | Conservation Dual-Chart Transport | Speedup & Synthesized Primal Program |
|:---------------------------------------|:-------------------------------------------:|:--------------------|:---------------------|:----------------------------------|:-------------------------------------|
| **`dyadic-convolution`** ($x \star_{\oplus} y$) | `0.600 -> 1.000` | `unsolved` (`15,000,000`) | `unsolved` (`15,000,000`) | **`sound` (`200/200`) in `5,704` cells** | **`> 2,630x`** --- `(div4_all (wht4 (tabulate (length (wht4 xs)) (lambda (v0) (* (at (wht4 xs) v0) (at (wht4 ys) v0))))))` *(Convolution Theorem!)* |
| **`dyadic-autocorrelation`** ($x \star_{\oplus} x$) | `0.100 -> 1.000` | `unsolved` (`15,000,000`) | `unsolved` (`15,000,000`) | **`sound` (`200/200`) in `4,073` cells** | **`> 3,682x`** --- `(div4_all (wht4 (tabulate ... (* (at (wht4 xs) v0) (at (wht4 xs) v0)))))` *(Wiener--Khinchin!)* |
| **`spectral-diff-conv`** ($x \star y - y \star y$) | `0.675 -> 1.000` | `unsolved` (`15,000,000`) | `unsolved` (`15,000,000`) | **`sound` (`200/200`) in `23,516` cells** | **`> 638x`** --- factors $\hat{y}_k(\hat{x}_k - \hat{y}_k)$ diagonally in frequency space |
| **`double-accum-quadratic`** *(non-spectral control)* | `0.025 -> 0.175` *(`< 1`, abstains!)* | **`sound` (`8,118,172`)** | `sound` (`11,130,251`, `+37%` slower) | **Abstains cleanly in `2,420` cells** (`0.016%` budget) | Zero regression risk when dual chart does not diagonalize fibers |

### 3.4 Experiments A2 & A2b (`exp_dual_topology.lisp`, `exp_1darc_sdf.lisp`): Intrinsic Object-Interval & Signed Level-Set Geometry on `1D-ARC`

In `docs/reflection_datasets.md:139`, 14 of 18 `1D-ARC` families sat at `0/50` because objects float at varying offsets $[L, R]$ inside zero-padded canvases (`0 0 0 4 4 4 4 0 ...`). Testing 5 canonical `1D-ARC` floating-object families (6 given rows of width 16, `200` held-out rows) reveals a sharp two-step geometric lesson:

- **Step 1 --- Endpoint coordinates $(L, R)$ alone (`Exp A2`):** Lifting raw pixels `(xs, i)` to object boundary coordinates $L = \min\{j : x_j \neq 0\}$, $R = \max\{j : x_j \neq 0\}$, mirror read $x_{L+R-i}$, and shifted read $x_{i-2}$ lifts fiber determinicity to `1.000` and solves `in-place-flip` and `translate-right-2` in **`8,136` cells** (`>1,790x` faster than raw pixels), **yet still fails on `in-place-fill`, `in-place-hollow`, and `recolor-by-span`** (`1.5M` fiber cells exhausted) because separating the open interior $(L, R)$ from boundary $\{L, R\}$ and exterior $[0, W) \setminus [L, R]$ still requires nested conjunctions.
- **Step 2 --- Signed quadratic level-set geometry (`Exp A2b`):** Introducing the discrete signed level-set coordinate
  $$d_{\text{box}}(i) \;=\; (i - L + 1)(R - i + 1), \qquad \text{span} \;=\; R - L + 1$$
  endows the 1D grid with exact **exterior / boundary / interior manifold topology**:
  - Exterior ($i < L$ or $i > R$): $d_{\text{box}}(i) \le 0 < \text{span}$;
  - Boundary $\partial\text{Obj}$ ($i \in \{L, R\}$): $d_{\text{box}}(L) = d_{\text{box}}(R) = \text{span}$;
  - Open interior $\mathrm{int}(\text{Obj})$ ($L < i < R$): $d_{\text{box}}(i) > \text{span}$.

  Now the **single comparison `(< span d_box)`** isolates $\mathrm{int}(\text{Obj})$ in depth 1, solving **all `5 / 5` families `200/200` held-out**:

| `1D-ARC` Floating-Object Family | Arm 1: Raw Pixel Topology (`15M` cap) | Arm 2: Endpoints $(L, R)$ Only (`Exp A2`) | Arm 3: Signed Level-Set Chart $d_{\text{box}}$ (`Exp A2b`) | Synthesized Intrinsic Chart Law (`c0`=xs[i], `c1`=$d_{\text{box}}$, `c2`=span, `c3`=mirror, `c4`=shift2, `c5`=$c_L$) |
|:--------------------------------|:--------------------------------------|:------------------------------------------|:-----------------------------------------------------------|:---------------------------------------------------------------------------------------------------------------------|
| **`in-place-flip`** | `unsolved` (`15,000,000`) | **`sound` (`8,136`)** | **`sound` (`200/200`) in `8,424` cells** | `c3` *(intrinsic reflection across object midpoint $(L+R)/2$)* |
| **`in-place-fill`** | `unsolved` (`15,001,188`) | `unsolved` (`1,503,391`) | **`sound` (`200/200`) in `170,336` cells** | `(if (< c2 c1) c5 c0)` *(paint interior $\mathrm{int}(\text{Obj})$ with boundary color)* |
| **`in-place-hollow`** | `unsolved` (`15,000,647`) | `unsolved` (`1,503,313`) | **`sound` (`200/200`) in `165,294` cells** | `(if (< c2 c1) 0 c0)` *(erase interior $\mathrm{int}(\text{Obj})$, preserve $\partial\text{Obj}$)* |
| **`recolor-by-span`** | `unsolved` (`15,000,076`) | `unsolved` (`1,502,856`) | **`sound` (`200/200`) in `179,375` cells** | `(* c2 (/ c0 c5))` *(recolor support indicator by intrinsic object span)* |
| **`translate-right-2`** | `sound` (`14,575,160`) | **`sound` (`8,136`)** | **`sound` (`200/200`) in `8,424` cells** | `c4` *(**`1,730x` speedup** over raw pixel coordinates)* |

---

## 4. Claim (c): Reflection as Level-Jumping Quotient + Guarding, Proxy Vocabulary Spaces, and Divorced Heuristics

### 4.1 Reflection Generalizes Policy, Library, and New Space Generation

Your claim (c) aligns directly with `docs/reflection.md:55-101`, `docs/reflection_audit_old.md:209-219`, and `docs/plan_v2c_audit.md:258-268`: **library macros are only one projection of reflection**. When search activity traces (`:problems`, winning/refuted branches, active banks) are stacked into a **Witness Space** inside `v2/store.lisp` alongside execution DAGs and base-value columns, taking a conserved-pattern quotient + synthesizing a base-value trigger guard produces the *entire* spectrum of reflective artifacts:

| Quotient Domain Across `(Search Activity x Execution DAG x Base Values)` | Synthesized Guard / Scope | Resulting Reflective Artifact | Effect on Search Topology |
|:-------------------------------------------------------------------------|:--------------------------|:------------------------------|:--------------------------|
| Subterm anti-unification across winning ASTs (Stitch / Babble; Bowers et al., POPL 2023; Cao et al., POPL 2023) | Base-value witness guard (`:scalar`, `:subseq`, `:same-len`, word cell) + $+\frac{\text{nodes}}{64}$ price tie-break | **Guarded library primitive or higher-order skeleton with holes** | Contracts frequent multi-edge paths without global $b$-bloat (`1D-ARC` `108 -> 144`, `move-1p` **`8,307x`** fewer cells; cures `ladder=1`'s `LF250` `92 -> 56` utility-problem collapse). |
| Active operator co-occurrence conditioned on task input/output signatures | Task-level word / invariant guard | **Contextual scope policy** | Restricts active operator set before bank build ($105\times$ `X4` ceiling, `docs/datasets.md:189-200`). |
| Shared bottom-up coordinate/index subterms (`first-nonzero`, $d_{\text{box}}$, $(\cos 2\theta, \sin 2\theta)$) | Structural determinicity guard (`dependency = 1` lift) | **Intrinsic coordinate chart / basis expansion** | Generates a new base-value coordinate space where target laws become depth 1--2 (`Exp A1, A2b`). |
| Index morphisms $0 \le c(r,i) < i$ on exploded output positions | Well-foundedness mask $M$ + transition `dependency = 1` | **`(:row positions)` endomap** (`recur`, `reflect`, `period`, `step`) | Collapses $L$-element output sequence space into base subspace $\bar{M}$ + 1-step fiber $M$ (`docs/reflection/exp3a-endomaps.lisp`). |
| Refutation causal slices across closed branches | 1-WL color signature / word-quotient equivalence class | **Lifted conflict nogood (EMC / 1-WL motif)** | Quotient-prunes isomorphic conflict subspaces across branches and tasks (`docs/reflection/exp1-emc-words.lisp`, `exp3b-wl-amo.lisp`). |

### 4.2 Vocabulary (`words`) as a Generated Finite Proxy Search Space (Abstract DFTA)

In `docs/prompt4.md:187-205` and `docs/plan_v2c_audit.md:159-179`, `words` were conceived as a learned semantic addressing topology---"a graph over the graph of heterogeneous experience data." Formally, in **Cousot & Cousot (1977) Abstract Interpretation** and **Wang, Polozov & Raza (OOPSLA 2017) Abstract Finite Tree Automata (Abstract DFTA)**, a tuple of $k$ small synthesized words
$$W(v) \;=\; \big(w_1(v),\, \dots,\, w_k(v)\big) \;\in\; \widehat{\mathcal{V}}$$
is a **Galois abstraction** mapping the infinite concrete domain `(:seq :int)` onto a tiny finite quotient space $\widehat{\mathcal{V}}$ (`75` occupied abstract states in our experiment below!), while each library operator $f$ induces an abstract transition relation $\hat{f} \subseteq \widehat{\mathcal{V}} \times \widehat{\mathcal{V}}$ ("verb table").

Why did committed `v2/vocab.lisp` deliver only `2.4%` on `X4`? `docs/plan_v2c_x4_audit.md:49-74` pinpointed two implementation defects---**not** a limitation of proxy spaces:

1. `build-vocabulary` evaluated full `bank` enumeration over large sequence pools, costing **`581,327,301` cells (`18.0 s`)** before search even began;
2. `aim-at` only performed a **1-step lookahead** at the final size layer $S-1$, never running multi-step graph search inside $\widehat{\mathcal{V}}$.

### 4.3 Experiment C2 (`exp_cdcl_and_proxy.lisp`): Multi-Step Backward BFS in the Generated Proxy Space vs. 1-Step Horizon

We built a 4-word abstract sequence quotient `(len_cap4, parity, sign, order)` over 25 unary `(:seq :int) -> (:seq :int)` library functions using 1,200 stratified probe vectors:

- **Proxy space construction cost:** **`436,545` cells (`0.012 s`)** --- **$1,332\times$ cheaper** than `v2/vocab.lisp`'s `581.3M` cells (`18.0 s`), yielding a 75-state abstract transition graph $\widehat{G}$.
- For each task, we run exact backward BFS inside $\widehat{G}$ from $W(\text{wanted})$ on all 8 rows to compute an abstract multi-step distance heuristic $h_{\text{bwd}}(\hat{s})$ at *every* intermediate layer $s \in \{1 \dots D-1\}$ (`h_bwd(s) <= D - size`), charging the **full plain-OE fallback cost** whenever the lossy proxy space causes a tentative miss:

| Unary Composition Benchmark (25 tasks/depth, full fallback charged on any miss) | Arm 1: Plain Semantic OE | Arm 2: 1-Step Horizon (`X4`-style `aim-at`) | Arm 3: Multi-Step Proxy-Space Backward BFS | Key Scaling Trend |
|:--------------------------------------------------------------------------------|:-------------------------|:--------------------------------------------|:-------------------------------------------|:------------------|
| **Depth 4** (3-op chains) | `4,326,321` cells (`11,744` classes) | `2,673,099` cells (**`1.62x`**) | **`1,774,280` cells (`2.44x` cells, `5.02x` RAM)** | Proxy BFS prunes intermediate layers $s=1,2$, not just $S-1$. |
| **Depth 5** (4-op chains) | `57,735,004` cells (`169,220` classes) | `37,621,554` cells (**`1.53x`** --- *decays!*) | **`17,533,340` cells (`3.29x` cells, `5.29x` RAM)** | **Multi-step proxy speedup *accelerates* with depth (`2.44x -> 3.29x`), while 1-step pruning *decays* (`1.62x -> 1.53x`)!** |

> **Tip (Why heuristics thrive even when ontologically divorced from the primal space).** Judea Pearl (*Heuristics*, 1984) proved that admissible heuristics *are* exact distances in simplified/quotiented auxiliary models; Meyer & Tepe (POPL 2026; `docs/research/lit-discrete.md`) generalize this to **oriented Lawvere quasi-metrics** $d(u,v) \neq d(v,u)$ reflecting irreversible computation (`abs_all`, `sort_asc`, projections). Even more radically, Omniglot Rung 1 (`docs/reflection_datasets.md:160-188`) computes $\mathbb{RP}^1$ orientation fields on **raw $105\times 105$ PNG ink-inertia tensors**---an auxiliary continuous field completely divorced from discrete Bezier AST tokens---achieving `16.25%` 1-shot error with zero background training, and amortizing full generative synthesis $4\times$ via a coarse 8-D topological word filter (`15.31%` error). Because `v2` couples tentative heuristic guidance to a **fallback reserve + exact root Kraft-MDL check**, an auxiliary heuristic space needs **zero isomorphism** to the primal grammar to remain `100%` sound.

---

## 5. Claim (d): Topological Cuts Across Execution Cliques --- Strictly Broader Than $b^{d_1+d_2} \to b^{d_1} + b^{d_2}$

### 5.1 Direct Answer to Question (d)

You asked: *In light of topological structure, is (4) straightforwardly a 'cut'---representable in the DSL and searched for by the guards---and is this as general as (4) suggests?*

The cross-referenced answer has **three distinct parts**:

1. **Topological cuts ARE representable in the DSL and searched for by store guards (`dependency`, `subspace`, `reindex`, quotient fibers), and as a family they are *strictly more general* than `docs/datasets.md:214-218`'s parallel split $b^{d_1+d_2} \to b^{d_1} + b^{d_2}$.** In particular, `docs/datasets.md:218` explicitly asserts: *"And `f(g(x))` does not split."* Topologically, **`f(g(x))` DOES split whenever $Z = g(X)$ forms a sufficient-statistic fiber bottleneck** ($\ker(X) \prec \ker(Z) \preceq \ker(Y)$, so `dependency(Y, [Z]) = 1`), and that serial cut is *super-additive*: it not only splits depths $d_1, d_2$, it **shrinks outer leaf arity $b(m) \to b(r)$ and quotients row cardinality $\lvert S\rvert \to \lvert S/\ker(Z)\rvert$**! Even better, when $Z$ feeds multiple downstream consumers $f(g(x), h(g(x)))$, cutting at $Z$ severs a **shared-wire diamond DAG** that tree factorization cannot express without duplicating $g(x)$.
2. **However, Boolean base-space row guards `(if G A B)` are only *one* of five DSL cut species---and cannot by themselves cut algebraic cross-wire mixing `zip_add(A(xs), B(ys))` on passive IID rows.** A Boolean predicate $G(xs, ys)$ partitions *rows* ($S = S^+ \sqcup S^-$), whereas `zip_add(A(xs), B(ys))` mixes the `{xs}` execution clique and the `{ys}` execution clique *on every single row*. Cutting cross-wire algebraic mixing requires either:
   - **Fiber-quotient inverse guards** (`reorient` / prefix-quotient $\pi_{\text{len}(c)}$, FlashMeta witness functions: Polozov & Gulwani, OOPSLA 2015), or
   - **Active simulator vary-one-hold-rest interventions** (fixing `ys = y_0` while varying `xs`, turning $A(xs) \oplus B(y_0)$ into a univariate fiber up to constant offset $B(y_0)$---the BACON / AI-Feynman separability probe noted in `docs/plan_v2_prompt.md:2` and `docs/research/lit-search.md:175`).
3. **Finally, there is a third regime where cutting an unobserved state wire is *harder* than $b^{d_1}+b^{d_2}$:** when the cut crosses a **latent non-homomorphic state** (`foldl` accumulator not exposed in the output, `docs/plan_v2c_audit.md:55`) or **non-injective aliasing** (Sudoku unobserved mutex class, `docs/prompt4.md:122-127`, `v1/plan7/plan7.md:323-331`), the intermediate column $Z$ does not exist in base values and must be co-inferred via Helly clique-partitioning / hard EM (or ExeDec subgoal prediction, Shi et al., ICLR 2023).

### 5.2 Complete Taxonomy: Five DSL Cut Species Across Three Complexity Regimes

\begin{center}
\resizebox{\textwidth}{!}{%
\begin{tikzpicture}[
  >=Latex,
  box/.style={draw, rounded corners=2pt, fill=white, align=left, font=\footnotesize, inner sep=5pt},
  reg/.style={draw, dashed, rounded corners=3pt, inner sep=6pt, fill=gray!5},
  hdr/.style={font=\scriptsize\bfseries}
]
  \node[box, text width=4.55cm] (r1a) {\textbf{1. Disconnected Product Cut}\\\texttt{(tuple A(xs) B(ys))}\\Exact projections $\pi_1, \pi_2$};
  \node[box, text width=4.55cm, below=0.50cm of r1a] (r1b) {\textbf{2. Isolated Clique + Quotient}\\\texttt{op(A(xs), B(ys))}, $X_1 \cap X_2 = \emptyset$\\Disjoint 1-leaf banks + $\pi_{\text{len}(c)}$};
  \node[hdr, above=0.14cm of r1a.north] (h1) {Regime I: Additive $O(b^{d_1} + b^{d_2})$};
  \begin{scope}[on background layer]
    \node[reg, fit=(h1)(r1a)(r1b)] (g1) {};
  \end{scope}

  \node[box, text width=5.15cm, anchor=north west] (r2a) at ($(r1a.north east) + (0.95cm, 0)$) {\textbf{3. Base-Space Guard Cut}\\\texttt{(if G A B)} via \texttt{subspace}\\Splits depth and rows $\lvert S\rvert = \lvert M\rvert + \lvert\bar{M}\rvert$};
  \node[box, text width=5.15cm, below=0.45cm of r2a] (r2b) {\textbf{4. Serial \& Diamond Fiber Cut}\\$Z = g(X)$ with $\ker(Z) \preceq \ker(Y)$\\Shrinks $b(m)\!\to\!b(r)$ and $\lvert S\rvert\!\to\!\lvert S/\ker(Z)\rvert$};
  \node[box, text width=5.15cm, below=0.45cm of r2b] (r2c) {\textbf{5. Functorial Container / Endomap}\\\texttt{tabulate}, \texttt{(:row positions)} $\phi$\\Collapses $L$ cliques into $1$ fiber};
  \node[hdr, above=0.14cm of r2a.north] (h2) {Regime II: Super-Additive Topological Cuts};
  \begin{scope}[on background layer]
    \node[reg, fit=(h2)(r2a)(r2b)(r2c)] (g2) {};
  \end{scope}

  \node[box, text width=4.45cm, anchor=north west] (r3a) at ($(r2a.north east) + (0.95cm, 0)$) {\textbf{6. Unobserved Latent Cuts}\\\texttt{(foldl step init xs)} hidden state;\\Aliased sums / Sudoku mutexes\\$\Rightarrow$ Requires Helly / EM fiber\\co-inference (\texttt{prompt4.md:124})};
  \node[hdr, above=0.14cm of r3a.north] (h3) {Regime III: Coupled Latents};
  \begin{scope}[on background layer]
    \node[reg, fit=(h3)(r3a)] (g3) {};
  \end{scope}
\end{tikzpicture}%
}
\end{center}

| Cut Species | DSL Realization | Store Guard / Topological Certificate | Complexity Effect vs. Coupled $O(\lvert S\rvert \cdot b(m)^{d_1+d_2})$ |
|:------------|:----------------|:--------------------------------------|:-----------------------------------------------------------------------|
| **1. Disconnected Product Cut** | `(tuple A B)` / independent coordinates | Zero shared wires; output projection $\pi_1, \pi_2$ exact | Exact sum $O(\lvert S\rvert(b_1^{d_1} + b_2^{d_2}))$ (`78/80` sound on `factor-tuple.sexp` in `566M` cells). |
| **2. Isolated Clique + Quotient-Inverse Join** | `op(A(X_1), B(X_2))` with partitioned variable cliques $X_1 \cap X_2 = \emptyset$ | Prefix/fiber determinicity $\text{dep}(\pi_{\text{len}(c)}(u), [k,c]) \ge 0.9$ + disjoint leaf banks | $O(\lvert S\rvert(b(m_1)^{d_1} + b(m_2)^{d_2}))$ --- shrinks **both** exponent $d_1+d_2 \to \max(d_1,d_2)$ **and** leaf base $b(m_1+m_2) \to b(m_i)$ (**`71/80` sound on `factor-zipadd`**, Exp B1 below!). |
| **3. Base-Space Guard Cut (Regime II)** | `(if G A B)` (`find-split` / `subspace`) | Complementary masks $M \sqcup \bar{M} = S$ where simple local laws hold on $M, \bar{M}$ | Splits **both** program depth $d_G + \max(d_A, d_B)$ **and** row count $\lvert S\rvert = \lvert M\rvert + \lvert\bar{M}\rvert$. |
| **4. Serial Bottleneck & Diamond Cut (Regime II)** | `(let ((z (g x))) (f z))` (or intermediate `Space` column $Z$) | Kernel refinement $\ker(X) \prec \ker(Z) \preceq \ker(Y)$ (`dependency(Y, [Z]) = 1.0`) | $O(\lvert S\rvert\,b(m)^{d_1} + \lvert S/\ker(Z)\rvert\,b(r)^{d_2})$ --- **refutes `docs/datasets.md:218`**; cuts diamond wires $f(z, h(z))$ once (**`>7.5x` & `6.14x`**, Exp B2 below). |
| **5. Functorial Container / Endomap Cut (Regime II)** | `(tabulate n (lambda (i) ...))` & `(:row positions)` endomaps $\phi$ | `explode` projection `home` + well-founded determinicity `dep(Y, [reindex(phi,Y)]) = 1` | Collapses **$L$ parallel element cliques into $1$ fiber** ($L$-fold product $\to$ single fiber subproblem; `recur 8/8`, `reflect 9/9`, `period 6/6`). |
| **Regime III: Unobserved Latent Cut** | `(foldl step init xs)` / aliased sum or mutex | Failure of `dependency < 1` induces fiber graph coloring / Helly clique cover / hard EM | Coupled latent assignment + synthesis; requires latent coordinate synthesis before Regime II applies. |

### 5.3 Experiment B1 (`exp_clique_cuts.lisp`): True Isolated Clique-Cut vs. Single Coupled Bank on `factor-zipadd.sexp`

Notice why even the out-of-tree `k1/v2 prefix-inv=1` fix in `docs/reflection_datasets.md:86-91` solved `38/40` 5-op tasks on `factor-zipadd.sexp` yet dropped to **`19/40` on 7-op tasks** (`57/80` total in `1,488M` cells): it still enumerated one **coupled two-leaf bank over `{xs, ys}`**, generating cross-terms like `zip_mul(xs, shift1(ys))` that mix both cliques.

In `exp_clique_cuts.lisp`, we performed a **true execution-clique cut**:

1. From a $10 \times 10$ probe table (`8,483,384` cells, `0.16 s`, zero hardcoded operator names), `v2` automatically discovered all 4 prefix-quotient solvers for `zip_add` and `zip_sub`.
2. It cut the input variables into **isolated single-variable banks** $\mathcal{B}_{\{xs\}}$ and $\mathcal{B}_{\{ys\}}$ (eliminating all `{xs, ys}` cross-terms), incrementally growing horizon $h = 1 \dots 5$ and joining via the learned prefix-quotient hash table:

| `factor-zipadd.sexp` (80 tasks = 40 of 5-op + 40 of 7-op, 50M cap/task) | 5-op Sound | 7-op Sound | Total Sound | Impostors | Total Cells (M) |
|:------------------------------------------------------------------------|-----------:|-----------:|------------:|----------:|----------------:|
| Committed `v2` default (`docs/reflection_datasets.md:88`) | --- | --- | `6 / 80` (`7.5%`) | `0` | `3,965` |
| Committed `v2` `laws=1` (`docs/reflection_datasets.md:89`) | --- | --- | `2 / 80` (`2.5%`) | `0` | `3,987` |
| Coupled-bank `k1/v2` `prefix-inv=1` (`docs/reflection_datasets.md:90`) | `38 / 40` | `19 / 40` | `57 / 80` (`71.3%`) | `1` | `1,488` |
| **True Clique-Cut + Learned Prefix-Quotient Join (`max-part-size=4`)** | **`38 / 40`** (`175M` cells!) | `18 / 40` | `56 / 80` (`70.0%`) | `1` | `1,276` |
| **True Clique-Cut + Learned Prefix-Quotient Join (`max-part-size=5`)** | **`38 / 40` (`87.6M` cells, `2.19M`/task!)** | **`33 / 40` (`82.5%`!)** | **`71 / 80` (`88.8%`)** | **`2`** | **`1,042`** |

> **Note.** Cutting `{xs}` and `{ys}` into disjoint single-variable banks solves **`71 / 80` (`88.8%`)**---nearly **$12\times$ more tasks** than committed `v2` (`6/80`), **$35.5\times$ more** than `laws=1` (`2/80`), and **`+14` additional 7-op tasks** (`19/40 -> 33/40`) over single-bank `prefix-inv=1`, while spending **`3.8x` fewer total cells** (`1,042M` vs.\ `3,965M`). On 5-op tasks, mean work drops to **`2.19M` cells/task** ($22.8\times$ below the 50M budget).

### 5.4 Experiment B2 (`exp_clique_cuts.lisp`): Serial Bottleneck Cuts & Diamond Shared-Wire Cuts

To directly test `Y = f(g(xs))` where `docs/datasets.md:218` claims `"f(g(x)) does not split"`, `docs/topological_synthesis/exp_clique_cuts.lisp` enumerates a small scalar bank up to size 4 (`2M` cells) to find candidate bottleneck columns $Z = g(xs)$ satisfying the topological sufficient-statistic guard `1 < card(unique(Z)) < N - 4` and **`dependency(Y, [Z]) = 1.0`** ($\ker(Z) \preceq \ker(Y)$), quotients the 28 given rows down to the $\lvert S/\ker(Z)\rvert$ unique fibers of $Z$, and solves `Y = f(Z)` on the quotient space:

| Serial / Diamond Task (`28` given rows, `100` held-out rows, `15M` cap) | Baseline `v2` Default | Serial Fiber-Cut $Z$ (`dependency(Y,[Z])=1`) | Speedup & Synthesized Factored Program |
|:------------------------------------------------------------------------|:----------------------|:---------------------------------------------|:---------------------------------------|
| **`serial-bottleneck-1`:** `tabulate(4, i -> (i+1) * count_pos(neg_all(map_adj_sub(reverse(xs)))))` | `unsolved` (`15,000,008` cells) | **`sound` (`100/100`) in `2,011,694` cells** | **`> 7.46x`** --- `(tabulate (+ 1 3) (lambda (v0) (* (count_pos (map_adj_sub xs)) (+ v0 1))))` *(also discovered reversal cancellation `count_pos(neg_all(map_adj_sub(reverse(u)))) = count_pos(map_adj_sub(u))`!)* |
| **`serial-bottleneck-3` (Diamond Shared-Wire Cut):** `tabulate(Z+1, i -> Z-i)` where $Z =$ `count_even(inc_all(xs))` drives *both* length and body | `sound` (`12,305,130` cells) | **`sound` (`100/100`) in `2,002,891` cells** | **`6.14x`** --- `(tabulate (+ (len (filter_odd xs)) 1) (lambda (v0) (- (len (filter_odd xs)) v0)))` *(cuts shared diamond wire $Z$ once for both length and element fibers!)* |
| **`serial-bottleneck-2` (Negative Reach Control):** $Z =$ `sum(sq_all(filter_odd(xs))) mod 7` (requires size 6 $>$ size-4 bottleneck scan) | `unsolved` (`15,000,000` cells) | `unsolved` (`2,005,348` cells) | Honest boundary: when no size-$\le 4$ column satisfies $\ker(Z) \preceq \ker(Y)$, the guard fires zero false cuts and stops cleanly at `2.00M` cells. |

---

## 6. Architectural & Benchmark Synthesis: Concrete Next Steps for `v2/`

### 6.1 Kernel Implications (Keeping `v2/` Compact in `cccc`)

1. **Promote Chart Transport `(Phi, Psi)` Alongside `reorient` (`~70`--`90` `cccc` points):** Upgrade `v2/law.lisp` from 1-hop root peeling to **chart discovery**: audit unary/tuple transforms on probe vectors for invertibility (`dependency(u, [Phi(u)]) = 1`) and conserved norms/homomorphisms, and trigger dual transport whenever `Phi` lifts exploded fiber `dependency` (`Exp A1`).
2. **Isolate Variable-Clique Banks Before Binary Quotient Joins (`~60` `cccc` points):** Rather than running prefix/concat quotient solvers inside one coupled multi-argument bank, partition leaf subsets (`{xs}`, `{ys}`) into isolated banks and join across quotient fibers (`Exp B1`, lifting `factor-zipadd` from `57/80 -> 71/80` while saving `446M` cells).
3. **Upgrade `vocab.lisp` from 1-Step Unary Filtering to an Adaptive, Library-Shifting Factored Multi-Step DFTA (`net +55`--`+70` `cccc` points):** Keep `vocab.lisp`'s automatic word discovery (`candidate-words` + `told-share`/`told-bits`), replace `observe-library`'s `581M`-cell size-5 bank enumeration with direct sampled depth-2 stratified probes (`<1M` cells), open `candidate-words` to cheap reflected library projections with two-speed incremental/drift re-anchoring as the library grows, and replace 1-step unary `aim-at` with multi-step backward reachability $h_{\text{bwd}}$ over factored per-word transition hypergraphs across intermediate bank layers (§6.2).
4. **Price Solutions by Chart / Component MDL Rather Than Expanded `ops.lisp` Wrapper Size (`~25` `cccc` points):** Use model-component bits (`fit-size` + Kraft residual MDL) in `confirm-limit` so decomposed endomap, dual-chart, and clique-cut solutions are not penalized for macro-expanding into 15-node `fold`/`tabulate` wrappers.
5. **Unify Witness Reflection as `(Guard, Map/Chart/Skeleton)` Pairs:** Require every reflected artifact---whether a Stitch-style lambda skeleton with holes, an intrinsic object coordinate reading (`first-nonzero`, $d_{\text{box}}$), an endomap, or a 1-WL conflict nogood---to carry an $O(\text{rows})$ store guard and $+\frac{\text{nodes}}{64}$ tie-break pricing.

### 6.2 Explainer: Adaptive Factored Proxy Vocabularies as the Library Shifts (and `cccc` Accounting)

In plain English, `Exp C2` (§4.3, `docs/topological_synthesis/exp_cdcl_and_proxy.lisp:117-140`) used a fixed 4-feature state function (`len_cap4` $\times$ `parity` $\times$ `sign` $\times$ `order`) only to isolate the *horizon* question (1-step `aim-at` vs.\ multi-step backward reachability). Hardcoding words inside the kernel would be a regression: committed `v2/vocab.lisp` (`212` `cccc` points, `max: 42`) **learns** its words from scratch by enumerating small terms (`candidate-words`), deduplicating equivalent partitions, and scoring how predictably each operator maps input labels to output labels (`told-share` / `told-bits`). Earlier `net -20` `cccc` estimates implicitly assumed replacing that ~115-point word-discovery pipeline with fixed features; keeping vocabulary *learned and library-adaptive* while adding multi-step graph guidance requires three mechanisms:

1. **Factored per-word transition hypergraphs instead of one monolithic joint product:** `Exp C2` took the Cartesian product of 4 features into a single 75-state unary graph $\widehat{G}$. Over 6--8 *learned* words of up to 8 labels each---and binary operators mapping state *pairs* $(\hat{s}_1, \hat{s}_2) \to \hat{s}_{\text{out}}$---a single joint product explodes into thousands of states, starving finite probes of rare valid transitions (`docs/measurements-words.md:57` measured `8%` lost answers even at `3,000`--`10,000` probes on a 38-state 3-word merge). Keeping **one 16-bit transition hypergraph per learned word** (plus 2-part coupled words only where single words miss interactions) keeps every table tiny ($\le 16$ labels), supports binary operators without `aim-free` disabling all filtering (`docs/plan_v2c_x4_audit.md:50-52`), and combines multi-step bitmask Bellman--Ford / Knuth hyperpath distances across words via $h_{\text{bwd}}(c) = \max_j h_{\text{bwd}}^{(j)}(w_j(c))$.
2. **Two-speed library adaptation (fast $O(\lvert\text{probes}\rvert)$ extension + drift-triggered re-anchoring):**
   - *Fast path (every new library operator $f$):* Run $f$ on the cached stratified probe pool and append $f$'s transition bitmasks to each current word's table in $O(\lvert\text{probes}\rvert)$. Newly reflected primitives get multi-step backward guidance immediately with zero solved-task training traces (solving cold-start).
   - *Re-anchoring path (when the library shifts):* Track `told-share` on newly added operators. Whenever new operators are poorly predicted by current words (mean `told-share` falls below a drift floor) or cumulative library growth crosses a milestone (e.g.\ $+25\%$ operators; `docs/measurements-words.md:98` observed 4 of 6 learned words turn over across `26 -> 45 -> 61` ops), re-run `build-vocabulary`---which costs `<1M` cells (`<0.03 s`) once `observe-library`'s `581M`-cell exhaustive size-5 bank is replaced by direct depth-2 program sampling.
3. **Unfreezing the word grammar itself:** `candidate-words` (`v2/vocab.lisp:104-106`) currently freezes candidate word syntax to `'(length at + - * / mod < = try)`. Admitting cheap unary `:seq -> :int/:bool` projections from the active `*library*` (such as reflected `first_nonzero`, `span`, `count_pos`, or delimiter readers) lets the *feature language itself* shift when reflection enters a new domain (`1D-ARC`, `SyGuS`).

| Component (`measure_complexity.sh` `mean_sum` = `round((cognitive + cyclomatic) / 2)`) | `cccc` Delta vs.\ Committed `v2/` (`vocab.lisp` = `212`) |
|:---------------------------------------------------------------------------------------|---------------------------------------------------------:|
| Retain learned partition-canonical word discovery (`candidate-words`, `two-part-words`, `told-share`/`told-bits`, `build-vocabulary`, `column-signature`) | `0` *(~156.5 existing pts kept)* |
| Remove `observe-library` exhaustive size-5 bank reservoir sampler (`v2/vocab.lisp:40-73`) | `-8.5` |
| Remove 1-step unary-only `aim-at` + `aim-view` + `labels-reach-p` (`v2/vocab.lisp:452-518`) | `-47.0` |
| Add direct stratified + depth-2 program probe sampler (`sample-library-probes`) | `+24` to `+27` |
| Open `candidate-words` grammar to live `:seq -> :int/:bool` library projections + sequence 2-part words | `+8` to `+10` |
| Add two-speed `extend-vocabulary` fast-path + lumpability-drift re-anchoring | `+18` to `+22` |
| Add multi-step arity-1/2 factored 16-bit backward reachability (`step-backward-masks`, `build-horizon-masks`, `horizon-reach-p`) | `+48` to `+52` *(near-wash vs.\ `-47.0`)* |
| Wire remaining-horizon lookup `rem = bound - level` across intermediate bank layers in `v2/synth.lisp` | `+10` to `+15` |
| **Net Kernel Complexity Cost** | **`net +55` to `+70` `cccc` points** |

### 6.3 Upgrading the Dataset Taxonomy Beyond `(b, d, d_1 + d_2)`

To prevent `docs/datasets.md:210-238` from steering reflection toward narrow tree-parameter tuning, the benchmark matrix should explicitly include **four topological rungs** alongside `make_latent`, `make_factor`, `LF250`, `DreamCoder`, `1D-ARC`, and `Omniglot`:

1. **Dual-Chart & Conservation Suite (`Exp A1` prototype):** Convolution, autocorrelation, finite-difference PDE steps, and symmetric polynomial tasks where primal depth is $>12$ but conservation-inferred dual charts solve in `<25k` cells.
2. **Intrinsic Coordinate & Level-Set Suite (`1D-ARC` floating objects + `SyGuS` delimiters, `Exp A2b`):** Specifically tests reflection of reusable coordinate charts $(L, R, d_{\text{box}}, \text{delimiter-index})$ rather than closed whole-grid macros.
3. **Serial Sufficient-Statistic & Diamond-Cut Suite (`Exp B2` prototype):** Tasks $Y = f(g(X))$ and $Y = f(g(X), h(g(X)))$ with low-entropy intermediate bottlenecks $\ker(X) \prec \ker(Z) \preceq \ker(Y)$.
4. **Active Probe / Vary-One-Hold-Rest & Latent-Fiber Suite:** Separable multi-input laws under simulator querying (`symmetry.md`'s hidden `73.7%` symmetries) and graded 17-clue Sudoku / latent-accumulator tasks testing 1-WL conflict quotienting and Regime-III fiber inference.

### 6.4 Summary of Supporting Literature & Theoretical Perspectives

| Perspective / Lineage | Key References | Synthesis with `lisploop` Kernel & Experiments |
|:----------------------|:---------------|:-----------------------------------------------|
| **Representation Change & Dual Charts** | Saul Amarel (1968); Koopman (1931) linearizing observables; Pontryagin / Walsh--Hadamard spectral duality | Changing coordinates $(\Phi, \Psi)$ rewires dense global coupling into diagonal $O(1)$-fiber readouts (`Exp A1`: `>2,630x`--`3,682x`; `Exp A2b`: signed level-set $d_{\text{box}}$ solving `5/5` `1D-ARC` families). |
| **Proof Complexity & Lifted Conflict Learning** | Tseitin (1968) *Extended Resolution*; Feng et al. (PLDI 2018) *Neo / EMC*; Rabe & Seshia (CAV 2016) *CADET 2QBF* | Ground CDCL kills $O(b^{-k}) \to 0$ in open term algebras (`Exp C1`); exponential pruning requires introducing intermediate fiber variables, CADET deterministic Skolem subspaces (`951x`), and 1-WL conflict motifs. |
| **Abstract Interpretation & Proxy Search Spaces** | Cousot & Cousot (1977) Galois abstractions; Wang, Polozov & Raza (OOPSLA 2017) *Abstract DFTA* | Learned `words` + verb tables define a finite quotient automaton $\widehat{G}$; multi-step backward BFS in $\widehat{G}$ accelerates with depth (`2.44x -> 3.29x` in `Exp C2`, built $1,332\times$ cheaper than `vocab.lisp`). |
| **Divorced Heuristic Geometries & Quasi-Metrics** | Pearl (1984) *Heuristics*; Lake et al. (*Science* 2015) *BPL*; Meyer & Tepe (POPL 2026) *Lawvere Quasi-Metrics* | Auxiliary relaxed or cross-modal spaces ($d(u,v) \neq d(v,u)$, Omniglot $7\times 7$ PNG inertia fields on $\mathbb{RP}^1$) safely guide search when backed by `v2`'s fallback reserve and exact root Kraft-MDL check. |
| **Witness Cuts, Active Separability & Subgoals** | Polozov & Gulwani (OOPSLA 2015) *FlashMeta*; Langley *BACON* / Udrescu & Tegmark (2020) *AI-Feynman*; Bowers et al. & Cao et al. (POPL 2023) *Stitch / Babble*; Shi et al. (ICLR 2023) *ExeDec* | Guarded higher-order skeletons cure Minton's (1990) utility problem; prefix-quotient witness cuts + isolated variable-clique banks lift `factor-zipadd` to `71/80`, while $\ker(Z) \preceq \ker(Y)$ cuts serial and diamond wires (`Exp B2`). |

### 6.5 Reproducibility & Audit Runner (`docs/topological_synthesis/`)

Every experiment in sections 2--5 can be reproduced and audited from `docs/topological_synthesis/` (`457` `cccc` points, `max: 98`; zero modifications to `v2/`):

- `bash docs/topological_synthesis/run.sh parallel` --- runs all four suites concurrently (~3m on multi-core SBCL; generates `factor-zipadd.sexp` on demand via `docs/datasets/make_factor.py` if absent).
- `docs/topological_synthesis/exp_cdcl_and_proxy.lisp` (`cdcl-proxy`) --- Experiments C1 (§2.3) and C2 (§4.3).
- `docs/topological_synthesis/exp_dual_topology.lisp` (`dual`) --- Experiments A1 (§3.3) and A2 (§3.4).
- `docs/topological_synthesis/exp_1darc_sdf.lisp` (`levelset`) --- Experiment A2b (§3.4).
- `docs/topological_synthesis/exp_clique_cuts.lisp` (`cuts`) --- Experiments B1 (§5.3) and B2 (§5.4).


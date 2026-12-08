---
header-includes:
  - \usepackage{amsmath}
  - \usepackage{amssymb}
  - \usepackage{tikz}
  - \usetikzlibrary{arrows.meta,positioning,fit,backgrounds,calc}
---

# Unifying Reflection in `v2/`: Critical Audit of Section 4 Claim (c), Alternative Framing, and Executable Testing & Implementation Plan

*8 December 2026. Audited against live `v2/` (`2,176` `cccc` points, `max: 74` at commit `06c1bff`), `docs/topological_synthesis.md`, `docs/multistep_reach.md`, `docs/reflection.md`, `docs/reflection_datasets.md`, `docs/reflection_audit_old.md`, `docs/datasets.md`, `docs/symmetry_audit.md`, `docs/plan_v2c.md`, `docs/plan_v2c_audit.md`, and `docs/prompt4.md`.*

---

## 1. Critical Audit & Refutations: Why Section 4 Claim (c) Lacks a Valid Test --- and Where Prior Experiments Smuggled or Regressed

Section 4 of `docs/topological_synthesis.md:219-257` makes a central architectural claim: **reflection is not merely macro extraction (`define-from-task`), nor scalar route weighting (`reflect.lisp`); it is level-jumping conserved-structure quotienting + context guarding across `(Search Activity x Execution DAG x Base Values)`, generating guarded skeletons, scope policies, intrinsic coordinate charts, proxy vocabulary spaces, and divorced heuristics.**

Inspecting every experiment script behind the planning and audit markdown files explains why the intellectual synthesis is compelling while its empirical footing has remained unstable: **none of the five rows of section 4.1's unification table has yet been produced end-to-end by `v2/` reflecting on `v2/record.lisp` without smuggling or regressions**, and **section 6.2's proposed per-word multi-step DFTA is directly refuted inside the full kernel grammar.**

### 1.1 Row-by-Row Audit of Claim (c) Against Actual Scripts & Kernel State

| Claim (c) Sub-Claim (`docs/topological_synthesis.md:225-257`) | What Was Actually Run in the Repo | Smuggling / Confound / Failure Found in Code | Empirical Verdict |
|:---|:---|:---|:---|
| **1. Guarded library primitives & higher-order skeletons with holes** (§4.1 Row 1) | `docs/reflection_datasets/learn_guarded_lib.py:73-143` (`reflection_datasets.md` §3.3) & readings in `docs/reflection_audit_old.md:377-528` | `learn_guarded_lib.py` is external Python regex code mining **only closed 0-hole unary subterms** (`gw(x0)`) with **4 hardcoded Python `op -> guard` rules** (`gather -> :subseq`, `scan -> :same-len`, `fold -> :scalar`). Zero holes, zero HOF skeletons, zero synthesized guards. Unguarded readings regressed `X4` (`297 -> 292`, `2 -> 5` impostors). | **Half-proven:** Guarding + `+nodes/64` pricing helped `1D-ARC` (`108 -> 144`), **but closed macros failed on `LF250` (`92 -> 89`) and `DreamCoder` (`150 -> 130`)** where reuse has holes/parameters. |
| **2. Contextual scope policy** (§4.1 Row 2) | Oracle `x4-only-used` (`docs/datasets.md:189-200`); IO signature k-NN (`docs/research/cross-space.md:9-15`) | `105x` on `X4` is an **oracle** given the answer's true 2--4 functions. `cross-space.md` M1 proved flat IO signatures retrieve *route form* (`3x` chance) but **fail to predict operators** (`67%` vs.\ `69%` task-blind frequency control). | **Unbuilt for operators; viable for route/construct gating.** |
| **3. Intrinsic coordinate charts (`first-nonzero`, $d_{\text{box}}$, $\mathbb{RP}^1$)** (§4.1 Row 3, §3.4 Exp A2/A2b) | `docs/topological_synthesis/exp_dual_topology.lisp:303-362` & `exp_1darc_sdf.lisp:55-116` | **Direct AST smuggling:** `l-term` (`first-nonzero`), `r-term` (`last-nonzero`), $d_{\text{box}}(i) = (i-L+1)(R-i+1)$, `span`, `xs[L+R-i]`, and even `xs[i-2]` (for `translate-right-2`) were **hand-written in Lisp inside the test script** (`C0..C5`). `v2` only synthesized the final 1--3 node readout (`c3`, `c4`, `(if (< c2 c1) c5 c0)`). | **Ceiling proof only, not a discovery test.** Proves coordinate charts collapse depth, *not* that reflection finds them. |
| **4. `(:row positions)` endomaps (`recur`, `reflect`, `period`)** (§4.1 Row 4) | `docs/reflection/exp3a-endomaps.lisp:38-214` (`docs/reflection.md` §3.3) | Zero smuggling (`8/8 recur`, `9/9 reflect`, `6/6 period`), **but not cross-task reflection**: it is a within-task `positions` map search (`X9`). Also duplicated `length-problem` (`+236M` cells on `blunt`, `-1` sound) and paid 15-node `fold+tabulate` confirmation debt. | **Valid within-task mechanism; belongs inside `tabulate-route`.** |
| **5. Lifted conflict nogoods (Word-EMC & 1-WL motifs)** (§4.1 Row 5) | `docs/reflection/exp1-emc-words.lisp` & `exp3b-wl-amo.lisp:37-181` | `exp1` pruned `82.1%` of `meets-requirement-p` checks yet saved **`0.4%` cells** because surjective `sum`/`head` shared one unquotiented `unnest` bank. `exp3b` ran on a standalone 81-cell bitmask Sudoku propagator, **never wired to `store.lisp` and never tested for forward solving speedup**. | **`exp1` hit shared-bank Amdahl wall; `exp3b` lacks closed-loop solver validation.** |
| **6. Proxy Vocabulary Multi-Step DFTA** (§4.2--4.3 Exp C2 & §6.2) | `docs/topological_synthesis/exp_cdcl_and_proxy.lisp:199-256`; audited in `docs/multistep_reach.md:16-164` | **Refuted in §6.2's per-word form:** (1) Exp C2 passed **oracle answer depth `D`** (`rem = depth - sz`); (2) Exp C2 used 25 *unary-only* ops, whereas with the kernel's binary ops, **per-word** graphs reach diameter $\le 2$ (`0.0%` multi-step gain, `0.937 -> 0.937` on `X4`); (3) **45%--52% of all cells** on `X4`, `LF250`, and `DreamCoder` sit in `:target nil` banks where label aiming cannot fire at all. | **Refuted for per-word graphs (§6.2); viable only for *merged* words (`KL` `loss=0`) if paired with a sleep/wake bank.** |
| **7. Divorced Heuristics & Omniglot Rung 1** (§4.3 Tip & `docs/reflection_datasets.md` §4) | `docs/reflection_datasets/omniglot_rung1.py` & `extensions.lisp:39-123` | On Omniglot (`docs/reflection_datasets.md:170-198`), analytic $\mathbb{RP}^1$ tangents + continuous affine/elastic MDL *with no library* drove error `62.30% -> 15.38%` (`all_runs`: `38.75% -> 6.25%`); the 64 learned background radicals improved error by **only `0.19%` (`0.25%` = `1/400` trials on `all_runs`)**. | **Omniglot Rung 1 tested hand-crafted $\mathbb{RP}^1$ geometry + continuous residual MDL, not symbolic kernel reflection.** |

> **Important (Live `v2/` Baseline Synchronization through Commit `06c1bff`).** Any executable plan must account for four changes that *already* landed in `v2/` on 7--8 December (`v2/README.md:249-363`, `v2/Makefile:50-84`):
>
> 1. **Public benchmark gates are now wired in-tree (`7d60528`):** `make -C v2 public` (`v2/gates/public.lisp`) runs all 1,476 tasks across `LF250` (250), `DreamCoder` lists (217), `SyGuS` strings (109), and `1D-ARC` (900) against tracked per-task baseline records under `v2/gates/public/*-record.sexp`.
> 2. **CADET partial determinization (`*use-determined* t`) is already live** in `v2/synth.lisp:1610-1662` for `index-route` and `aligned-route` (`LF250: 108 -> 116`, `DreamCoder: 161 -> 168`, `SyGuS: 20 -> 34`), though on `1D-ARC` `530/602` under-supported determined subproblems wasted double-confirmation work (`0` held) because `determined-problem` lacks a minimum determined-row support guard.
> 3. **Cheap `:max-cost 3` vocabulary probes (`6.8M` cells, `0.3s`, `0` `cccc`) are already live** in `v2/vocab.lisp:40-47` (`d924c21`), and `docs/multistep_reach/words.lisp` (`06c1bff`) provides an out-of-tree `KL` `loss=0` merged-word chooser.
> 4. **Strict size-order (`*use-size-order*`) was turned `nil` by default** (`v2/synth.lisp:133-138`), unlocking ahead-of-size hits with a library in scope (`423 -> 609`) **at the cost of spiking no-library impostors** (`Gate X3: 0 -> 2`, `LF250: 1 -> 13`, `DreamCoder: 5 -> 14`, `Symmetry: 2 -> 10`). Crucially, `v2/README.md:360` measured that **0 of 53 held conditionals were right under strictness, while 508 of 558 non-conditionals were right**---confirming that unguarded conditionals *require* strictness or derivation-bit pricing.

---

## 2. Alternative Framing: Unifying `v2/`'s Disparate Mechanisms via *Guarded Fiber Morphisms*

### 2.1 The Fragmentation Problem in `v2/` Today

Right now, `v2/` (`2,176` `cccc` points) contains **seven disconnected structural mechanisms**---plus five proposed reflective additions---each written as bespoke Lisp control flow:

1. `v2/reflect.lisp:105-173` (`35` `cccc`): Groups `:problems` and `:steps` into scalar count tables that **no search reads**.
2. `projection-route` (`v2/synth.lisp:1960-2055`, `~55` `cccc`): Uses `dependency` on size-$\le 2$ classes of the current bank to pose a quotiented side-problem (`projected-problem`).
3. `make-routes` (`v2/synth.lisp:2067-2135`, `~70` `cccc`): A hardcoded Lisp `cond` with ad-hoc base-value guards on `scan`/`select`/`where` and **zero guards** on `fold` (`450M` wasted cells on `X4`) or `aggregate` (`414M` wasted cells on `X4`).
4. `v2/reorient.lisp` (`71` `cccc`) + `v2/law.lisp` (`56` `cccc`) + `v2/laws.lisp` (`108` `cccc`): `reorient` is wired by default only to 7 integer ops; `law.lisp` is off by default; `laws.lisp`'s term normalizer (`normalize-by-rules`) is **dead code outside Gate X1**.
5. `determined-problem` (`v2/synth.lisp:1610-1635`): Per-task singleton-fiber subspace restriction, written separately from `reorient.lisp`'s uniqueness mask.
6. `v2/vocab.lisp` (`212` `cccc`, `10%` of the kernel): Learns quotient `words` and `verb tables`, used *only* at the final unary step of `leaf-route` and completely disconnected from `record.lisp` and `reflect.lisp`.
7. `define-from-task` (`v2/task.lisp:233-244`): Appends unguarded closed root answers to `*library*`, triggering Minton's utility collapse (`LF250: 92 -> 56`).

### 2.2 One Mathematical Object, One Store Primitive, Two Timescales

In the category of finite spaces and `(:row S)` morphisms already implemented in `v2/store.lisp:11-117`, **every single mechanism above---and every valid part of Section 4 Claim (c)---is an instance of one object: a *Guarded Chart / Construct Rule***
$$\mathcal{R} \;=\; \bigl(G,\; \Phi,\; H,\; \Psi,\; \Delta L\bigr)$$
discovered by **one store operation (`group-rows` + `dependency` + `subspace`)** across three spaces:

- **$G(X, Y_{\text{opt}}, \text{path})$ (Pre-Enumeration Store Guard):** An $O(\lvert S\rvert)$ check over universal `vocab.lisp` word invariants, structural relations (`:same-len`, `:subseq`, `:len-dec-1`), or `dependency = 1` fiber determinicity. Evaluated *before* any child or shared `unnest` bank is allocated.
- **$\Phi : S \to S'$ (Pullback / Coordinate Reading Map):** Moves the problem to a quotient, subspace, exploded container fiber, endomap fiber, or dual chart, **replacing** raw inputs with restricted chart leaves $\{r_1, \dots, r_k\}$ (respecting `docs/reflection_audit_old.md:464`'s finding that readings work by *restricting* leaves, not adding to them).
- **$H$ (Hole Sub-problem(s) on $S'$) & $\Psi$ (Pushforward Constructor $C[?h_1, \dots, ?h_m]$):** Solved recursively by `step-problem` and verified concretely on all parent rows by `offer`.
- **$\Delta L$ (Amortized Derivation MDL Cost):** Exact prefix-code cost of choosing $\mathcal{R}$ in context, governing both scheduling and confirmation.

\begin{center}
\resizebox{\textwidth}{!}{%
\begin{tikzpicture}[
  >=Latex,
  box/.style={draw, rounded corners=2pt, fill=white, align=center, font=\footnotesize, inner sep=5pt},
  grp/.style={draw, dashed, rounded corners=3pt, inner sep=7pt},
  sidehdr/.style={align=left, font=\scriptsize\bfseries, text width=2.55cm, inner sep=3pt}
]
  % Top substrate row (equal width & height across the 15.75cm main column span)
  \node[box, text width=4.85cm, minimum height=1.75cm] (store) {\textbf{Core Store (\texttt{v2/store.lisp})}\\\texttt{Space}, \texttt{(:row S)}, \texttt{group-rows},\\\texttt{dependency}, \texttt{subspace}, \texttt{explode}};
  \node[box, text width=4.85cm, minimum height=1.75cm, right=0.42cm of store] (vocab) {\textbf{Quotient Words (\texttt{v2/vocab.lisp})}\\Column signatures \& universal\\input/output invariant bitmasks};
  \node[box, text width=4.85cm, minimum height=1.75cm, right=0.42cm of vocab] (laws) {\textbf{Law Normalizer (\texttt{v2/laws.lisp})}\\Canonical term spelling via\\\texttt{normalize-by-rules} (no saturation)};

  % Timescale 1: Offline / Cross-Task Reflection
  \node[box, text width=7.40cm, minimum height=1.75cm, below=0.95cm of store.south west, anchor=north west] (probe) {\textbf{1. Algebraic Probe Audit (\texttt{reorient.lisp} + \texttt{law.lisp})}\\Discovers exact inverses, binary prefix/concat quotient\\solvers, and invertible dual charts $(\Phi, \Psi)$ on probe tables};
  \node[box, text width=7.55cm, minimum height=1.75cm, right=0.45cm of probe] (trace) {\textbf{2. Derivation Witness Harvester (\texttt{record.lisp} + \texttt{reflect.lisp})}\\Two-boundary DAG cuts on canonical answers $\to$ top HOF skeletons\\with holes + bottom coordinate readings + FCA/word route guards};
  \node[sidehdr, left=0.35cm of probe] (h1) {Timescale 1:\\\normalfont\scriptsize Between-Task \& Probe-Space Store Reflection\\(\emph{writes tables})};
  \begin{scope}[on background layer]
    \node[grp, fill=gray!6, fit=(h1)(probe)(trace)] (g1) {};
  \end{scope}

  % Timescale 2: Online Synthesis (same 15.75cm right-hand span as Timescale 1)
  \node[box, text width=3.50cm, minimum height=1.80cm, below=1.15cm of probe.south west, anchor=north west] (clique) {\textbf{Clique-Cut Joins}\\Isolated 1-leaf banks\\joined by prefix/concat\\quotient solvers};
  \node[box, text width=3.80cm, minimum height=1.80cm, right=0.32cm of clique] (chart) {\textbf{Unified \texttt{chart-route}}\\Subsumes \texttt{:project}; tests\\\texttt{dependency = 1} on bank\\cuts $Z$ \& learned readings};
  \node[box, text width=3.80cm, minimum height=1.80cm, right=0.32cm of chart] (tab) {\textbf{\texttt{tabulate} + Endomaps}\\Shares \texttt{length-problem};\\cross-space \texttt{at} \& $0 \le c < i$\\well-founded maps};
  \node[box, text width=3.29cm, minimum height=1.80cm, right=0.32cm of tab] (rgate) {\textbf{Table \texttt{make-routes}}\\Instantiates HOF\\skeletons; defers dead\\\texttt{fold}/\texttt{aggregate} banks};

  \node[box, text width=15.75cm, below=0.45cm of clique.south west, anchor=north west, minimum height=0.85cm] (accept) {\textbf{Unified MDL Acceptance (\texttt{synth.lisp}):} Amortized component \texttt{fit-size} ($1 - \tfrac{1}{4}\log_2 P + \tfrac{\text{nodes}}{64}$) + conditional-only strictness + Kraft two-mode quasi-metric \texttt{correction-bits}};
  \node[sidehdr, left=0.35cm of $(clique.west)!0.38!(accept.west)$] (h2) {Timescale 2:\\\normalfont\scriptsize Within-Task Synthesis (\texttt{v2/synth.lisp})\\(\emph{reads tables in $O(\text{rows})$})};
  \begin{scope}[on background layer]
    \node[grp, fill=gray!6, fit=(h2)(clique)(chart)(tab)(rgate)(accept)] (g2) {};
  \end{scope}

  % Edges
  \draw[->] (store.south) -- ([xshift=-1.1cm]probe.north);
  \draw[->] (store.south) -- ([xshift=-1.8cm]trace.north);
  \draw[->] (vocab.south) -- ([xshift=0.2cm]trace.north);
  \draw[->] (laws.south) -- ([xshift=2.2cm]trace.north);

  \draw[->] ([xshift=-1.8cm]probe.south) -- (clique.north);
  \draw[->] ([xshift=1.5cm]probe.south) -- ([xshift=-0.6cm]chart.north);
  \draw[->] ([xshift=-2.0cm]trace.south) -- ([xshift=0.8cm]chart.north);
  \draw[->] ([xshift=0.2cm]trace.south) -- (tab.north);
  \draw[->] ([xshift=2.3cm]trace.south) -- (rgate.north);

  \draw[->] (clique.south) -- (accept.north -| clique.south);
  \draw[->] (chart.south) -- (accept.north -| chart.south);
  \draw[->] (tab.south) -- (accept.north -| tab.south);
  \draw[->] (rgate.south) -- (accept.north -| rgate.south);
\end{tikzpicture}%
}
\end{center}

### 2.3 How This Collapses the 12 Mechanisms into 4 Cohesive Pathways

1. **`chart-route` Unifies `projection-route` + Serial/Diamond Cuts (`Exp B2`) + Reflected Readings + Intrinsic Coordinate Charts (`Exp A2/A2b`):**
   - `projection-route` (`v2/synth.lisp:1960-2055`) already tests `dependency(target, C) = 1` with non-vacuous group support (`count < n`, group size $\ge 2$) and poses `projected-problem` on the quotient space $S/\ker(C)$ with $C$ as the *only* leaves.
   - Generalizing `determining-classes` to draw candidate coordinate columns $C$ from **(a)** non-injective classes up to size 3--4 in `p`'s bank (`Exp B2` serial/diamond cuts) **and (b)** reflected coordinate readings harvested from `record.lisp` for `problem-path(p)` (including root scalar landmarks $L(xs), R(xs)$ pulled back via `reindex home` onto exploded `positions`, where `npos = 24..192` makes `dependency = 1` sharp and non-vacuous) turns `projection-route` into a **general coordinate-chart generator**---with zero smuggled domain code.
2. **Table-Driven `make-routes` Unifies Built-In Routes + Higher-Order Skeletons with Holes + Conflict/Route Guards:**
   - As `docs/reflection_audit_old.md:541-559` discovered, anti-unifying solved answers in `record.lisp` *re-derives* `scan` and `select` while automatically surfacing missing higher-order skeletons with holes: `map_adj(?f, xs)`, `zip_trunc(?f, xs, ys)` (which also fixes Gate X3's `seq-corr`), and parametric `slice/filter(?k, xs)`.
   - Recording **two-boundary DAG cuts** on solved problems in `record.lisp`---the outer *construct with holes* at the top, and the *leaf readings* at the bottom, canonicalized first via `v2/laws.lisp:163-165` `normalize-by-rules`---produces both **new guarded skeleton routes** (closing `LF250` and `DreamCoder`'s hole/parameter gap) and **refutation guards** from closed `:problems` rows that defer `fold`/`aggregate` *before* their shared `unnest`/`probe` banks are enumerated.
3. **Extended `reorient.lisp` + `law.lisp` Unifies Bijection Inversion + Prefix/Concat Quotient Cuts (`Exp B1`) + Dual Charts (`Exp A1`):**
   - Unary bijections $\Phi : T \to T$ with `reorient` share `= 1.0` are cached as **candidate dual charts $(\Phi, \Psi)$**; transport fires inside sequence problems *if and only if* $\Phi$ lifts exploded fiber `dependency` to `1.0` (`Exp A1`).
   - Binary operators failing full `reorient` (`share < 0.5`) are automatically tested on the target-length prefix quotient $\pi_{\lvert c\rvert}(u)$ and `:concat` prefix/suffix quotients, and evaluated over **isolated per-parameter leaf banks** $\mathcal{B}_{\{x_0\}}, \mathcal{B}_{\{x_1\}}$ (`Exp B1`, `71/80` on `factor-zipadd`).
4. **Amortized Derivation MDL + Conditional Strictness + Two-Mode Quasi-Metric Unifies Acceptance:**
   - **Rule 1 (Amortized Component `fit-size`):** Any construct, law, or reflected reading/skeleton $\mathcal{R}[h_1, \dots, h_m]$ has confirmation size
     $$\text{fit-size}(\mathcal{R}[\vec{h}]) \;=\; 1 \;+\; \text{as-cost}\!\left(\frac{-\log_2 P_{\text{emp}}(\mathcal{R} \mid \text{path})}{4} \;+\; \frac{\text{expanded-nodes}(\mathcal{R})}{64}\right) \;+\; \sum_{i=1}^m \text{fit-size}(h_i).$$
     Ubiquitous readings (`(at $0 v0)`) cost $\approx 1.05$ nodes (eliminating 15-node confirmation debt), rare 12-node readings pay $\approx 2.5$ nodes (blocking 24-node conditional impostors), and $+\frac{\text{nodes}}{64}$ eliminates the `107` equal-arity `:underdetermined` ties seen on `1D-ARC`.
   - **Rule 2 (Conditional-Only Strictness):** Restore strict size-order confirmation *specifically* for unguarded `(if g a b)` splits while keeping non-conditional ahead-of-size hits on `*confirm-ratio* = 1` + `*compare-own-level*` (directly implementing the winning regime identified in `v2/README.md:360` to eliminate the 7 December no-library impostor spike).
   - **Rule 3 (Kraft Two-Mode Residual Quasi-Metric):** Upgrade `correction-bits` (`v2/synth.lisp:276-292`) with prefix-free sparse/dense `two-mode-correction-bits` (`docs/reflection_datasets/extensions.lisp:116-123`), endowing `v2/` with an oriented Lawvere quasi-metric (Meyer & Tepe, POPL 2026) that safely scores divorced heuristics, coarse-to-fine staged residuals, and 1-cell noisy tasks (`309/339` on 32-row noisy `X4`, `0` clean impostors).

### 2.4 Why Specific Instances Instead of Unrestricted Graph Anti-Unification?

A natural architectural question is why Section 2.3 instantiates four concrete mechanisms---such as **guarded higher-order function (HOF) skeletons** (`window2(?f, $0)`, `zip_trunc(?f, $0, $1)`), bottom-up coordinate charts (`chart-route`), and quotient solvers (`reorient.lisp`)---rather than posing reflection as one unrestricted, generalized graph anti-unification (AU) pass with Level-1/Level-0 partitioning (`docs/prompt4.md:150-184`).

The answer has two parts, developed in full in **Appendix A**:

1. **Bootstrapping and Fuel Discipline Under a Shared Cell Ledger:** General higher-order or graph anti-unification modulo an equational theory $E$ is NP-hard, and saturating e-graphs across a corpus (as in Babble; Section 3 Row 1) incurs quadratic-to-exponential memory growth. Furthermore, running `v2/`'s own $O(b^d)$ enumerator at the meta-level over `(:term T)` and `(:row S)` columns (`X8` self-description) would both expand `ops.lisp` by roughly one fifth (`433` `cccc` points in `v1`; `v2/README.md:448`) and risk exhausting the unified cell budget (Section 4.1 Rule 5) before base-level tasks bootstrap. Specializing reflection into deterministic between-task store passes (`group-rows`, `dependency`, and $<1\text{ ms}$ bitset FCA) paired with $O(\lvert S\rvert)$ online pre-bank guards prevents offline meta-search blowup and online bottom-up bank bloat alike (Appendix A.2).
2. **Separating Temporary Scaffolding from Irreducible Structure:** Not all of Section 2.3's boundaries are permanent. Syntactic law rewriting (`laws.lisp`) can be supplemented or replaced by evaluating subterms on a shared probe `Space` ($O(\lvert S_{\text{probe}}\rvert)$ behavioral hashing), and separate Lisp miners for top HOF skeletons vs.\ bottom coordinate readings are ultimately two depth cuts of one DAG factorization pass over an unnested `(:term T)` instance `Space` (~40 lines; Appendix A.3). By contrast, **three boundaries are mathematically irreducible** even in a fully unified Level-1/Level-0 quotient engine: (i) pairing forward syntax $\Psi[?h]$ with a Level-0 backward fiber pullback $\Phi$ so binder-scoped holes receive a concrete `:target` column rather than blind `:target nil` enumeration; (ii) generalizing across Level-1 `path` partitions *before* intersecting Level-0 `sig` invariants into pre-bank guards $G$ and amortized `fit-size` $\Delta L$; and (iii) separating $O(N)$ ordered-AST canonicalization from $O(E \log V)$ 1-WL color refinement on unordered relational constraint hypergraphs (Appendix A.1 and Appendix A.3).

---

## 3. Literature Synthesis: What Precedent Supports (and Warns Against)

| Mechanism in Plan | Closest Literature Lineage | What `lisploop` Takes --- and Where We Go Beyond |
|:---|:---|:---|
| **Two-boundary `(Construct, Readings)` extraction + law canonicalization** | **Stitch** (Bowers et al., POPL 2023); **Babble** (Cao et al., POPL 2023); **LILO** (Grand et al., ICLR 2024); **AbstractBeam** (2024) | Stitch mines top-down HOF abstractions fast ($10^3\text{--}10^4\times$ over DreamCoder) but misses algebraic rewrites (`min(a,b)` branch swaps) and bottom-up shared coordinate leaves. Pre-normalizing `record.lisp` answers via `laws.lisp` (`normalize-by-rules`, zero e-graph saturation) + cutting at *both* top (`construct` route) and bottom (`chart-route` readings) captures both without Babble's quadratic e-graph blowup. |
| **Synthesized Base-Value & Word Guards on Abstractions/Routes** | **Minton (1990)** *Utility Problem in EBL*; **Truffle/Graal Tracing JITs** (trace + guards + side-exits); **Euphony** (Lee et al., PLDI 2018) | Stitch/DreamCoder add learned abstractions *globally* to the DSL, relying only on scalar PCFG weights---which fails cold-start and bloats bottom-up OE banks (`LF250: 92 -> 56`). Pairing every learned skeleton/reading/route with an $O(\lvert S\rvert)$ **guard** (Tracing-JIT style, with `leaf-route` as the exact side-exit) eliminates bank bloat before enumeration starts. |
| **Merged-Word Proxy DFTA vs.\ Per-Word Collapse** | **Abstract DFTA** (Wang et al., OOPSLA 2017); **Blaze / Atlas** (POPL / CAV 2018); **Simba** (Yoon et al., PLDI 2023); **Merge-and-Shrink** (Helmert et al., JACM 2014) | Merge-and-Shrink in AI planning proves mathematically why independent single-variable abstractions have $h_{\max} \le 1\text{--}2$ when binary operators couple variables, whereas **bisimulation-merged product states** (`docs/multistep_reach.md` §8 `KL` `loss=0` chooser, 56 states) preserve multi-step distance bounds. |
| **Partial Determinization & Extended Coordinates** | **Tseitin (1968)** *Extended Resolution*; **CADET** (Rabe & Seshia, CAV 2016); **Neo / EMC** (Feng et al., PLDI 2018) | Explains why post-bank conflict checks (`exp1-emc-words`) hit Amdahl's wall while pre-bank deterministic subspaces (`determined-problem`) and intermediate coordinate definitions (`chart-route` $Z = g(X)$) collapse exponential proof/search depth. |
| **Divorced Heuristic Spaces & Oriented Residual Metrics** | **Pearl (1984)** *Heuristics*; **Merlin / Oriented Metrics** (Meyer & Tepe, POPL 2026); **AI-Feynman** (Udrescu & Tegmark 2020) | Formalizes asymmetric information loss $H(X) = H(f(X)) + \mathbb{E}\log_2\lvert\text{fiber}\rvert$ as a Lawvere $[0,\infty]$-enriched quasi-metric, legitimizing auxiliary/divorced proposal spaces whenever gated by Kraft-MDL root acceptance. |

---

## 4. Concrete Anti-Smuggling Testing & Benchmark Plan for Claim (c)

### 4.1 Five Non-Negotiable Testing Rules (Catching Every Past Failure Mode)

> **Warning (Anti-Smuggling & Anti-Regression Contract).** No experiment on Claim (c) counts as passing unless all five invariants hold simultaneously:
>
> 1. **Zero Domain Terms in Harness:** No test script may define task-shaped ASTs (`l-term`, $d_{\text{box}}$, `wht4`, or Python `op -> guard` tables). Every reading, skeleton, solver, and guard must be emitted in-process by `reflect.lisp` / `reorient.lisp` from `record.lisp` or probe tables.
> 2. **Known Floor + Known Oracle Ceiling on Every Synthetic Set:** Every synthetic benchmark must run (i) unreflected `v2`, (ii) naive `ladder=1` accumulation, (iii) the reflective mechanism, and (iv) an oracle-ceiling arm where the true skeletons/coordinates/guards are supplied directly.
> 3. **Both Within-Family and Leave-Whole-Family-Out Splits:** Evaluate every family-structured benchmark (`DreamCoder`, `1D-ARC`, `make_skeletons`, `make_charts`) under *both* stratified within-family holdout (testing parametric hole abstraction) and **whole-family holdout** (testing compositional transfer of readings/charts to unseen task families).
> 4. **Impostor & Row-Sufficiency Discipline:** All new synthetic generators must use **32 given rows + 200 held-out rows** (eliminating 8-row coincidence impostors). On public 3--5 held-out-row benchmarks (`LF250`, `DreamCoder`, `1D-ARC` in `v2/gates/public.lisp`), **impostors must not exceed the clean `v2` baseline**, preventing size-order relaxations from trading fake "sound" hits on 3 rows for hidden overfitting.
> 5. **Unified Cell Ledger (`Total Cells = Learning + Search`):** Every cell spent in `reflect.lisp`, `reorient.lisp`, `vocab.lisp`, or `laws.lisp` canonicalization is charged to the same deterministic `ledger` and judged against the unreflected floor, accompanied by zero regression on `make -C v2 test`, `make -C v2 gates` (`X1--X3` + `public`), and flat `X4` (`>= 297` sound, $\le +3\%$ overhead).

### 4.2 Four Claim-(c) Benchmark Suites (Pairing New Ceiling Synthetics with Live `v2/gates/public.lisp` Fixtures)

Now that `LF250`, `DreamCoder` (`eclist`), `SyGuS`, and `1D-ARC` are wired into `v2/gates/public.lisp` (`make -C v2 public`), we pair them with **four small (~60-LOC Python) synthetic ceiling generators** that isolate each projection of Claim (c):

| Suite | Target Claim (c) Mechanism | Synthetic Ceiling Generator (32 given / 200 held-out rows) | Paired Public Fixture(s) (`v2/gates/public.lisp`) | What Distinguishes Reflection from Baselines |
|:---|:---|:---|:---|:---|
| **Suite C1: Guarded HOF Skeletons & Parametric Holes** | §4.1 Row 1 (Two-boundary `(Construct, Readings)` + guards) | **`make_skeletons.py`** (240 tasks: 12 hidden 1--2 hole HOF/parametric skeletons like `window2(?f, xs)`, `zip_trunc(?f, xs, ys)`, `filter_proj(?p, xs)`, `slice_k(?k, ?m, xs)` over 51 distractors; within-family & held-out-family splits) | **`DreamCoder` (`eclist`, 217)** (56 families: within-family & leave-family-out) + **`LF250` (250)** (first-100 sequential trial protocol + 2-fold 250 split) | Naive `ladder=1` collapses (`92 -> 56`, `150 -> 122`); closed 0-hole macros (`learn_guarded_lib.py`) stall (`89`, `130`); **only guarded skeletons with holes** beat unreflected `v2` with zero impostor rise. |
| **Suite C2: Emergent Coordinate & Dual Charts (Zero Smuggling)** | §4.1 Row 3 & Claim (b) (`chart-route` landmark discovery + $(\Phi, \Psi)$ dual transport) | **`make_charts.py`** (Stage 1: 40 landmark tasks `first-nonzero`, `last-nonzero`, `span`, `delim-idx`; Stage 2: 100 floating-object flip/fill/hollow/span-recolor/slice tasks in held-out families, **raw arrays only**) + **`make_spectral.py`** (40 convolution/diff-eq/symmetric-poly tasks + 40 non-spectral controls) | **`1D-ARC` (900 tasks, 18 families)** (leave-3-families-out CV, specifically tracking the 11 `0/50` and 14 `<=1/50` families where `1darc-record.sexp` currently struggles) + **`SyGuS` (109)** | Cold `v2` gets `~0%` on floating-object Stage 2; **Stage 1 $\to$ `reflect.lisp` coordinate readings $\to$ `chart-route`** unlocks Stage 2 and `1D-ARC` `flip` / `fill` / `hollow` / `recolor` with **zero hand-coded $L, R, d_{\text{box}}$**. |
| **Suite C3: Pre-Bank Route & Conflict-Quotient Guards** | §4.1 Rows 2 & 5 (Deferring dead `:target nil` banks & closed-loop 1-WL nogoods) | **`make_deadends.py`** (200 mixed tasks where `fold` / `aggregate` / `tabulate` are 85% dead ends and 15% required; oracle route ceiling known) + **`make_amo_puzzles.lisp`** (100 train + 100 held-out graded `AMO+ALO(9)` puzzles requiring Pointing Pairs / X-Wings) | **`X4` (339 held-out)** (`450M` wasted `fold` + `414M` wasted `aggregate` cells) + **`make_latent.py` (324)** | Pre-bank route/conflict guards cut `:target nil` bank cells by **$\ge 35\%$** (breaking `exp1-emc-words`'s `0.4%` shared-bank wall); 1-WL motifs must demonstrate **$\ge 3\times$ forward propagation/search speedup** on held-out puzzles to earn inclusion. |
| **Suite C4: Sleep/Wake Proxy DFTA & Clique Cuts** | §4.2--4.3 (Merged-word sleep/wake proxy bound + isolated clique joins) | **`make_deep.py`** (depths 3--6, no oracle depth `D`) + **`make_factor.py`** (`factor-zipadd`, `factor-concat`, plus serial/diamond `make_serial.py` 80 tasks) | **`X4` + `DreamCoder` (`scope=51`)** | Sleep/wake merged-word store (`KL` `loss=0`) tested across *all routes* with all label reads metered; isolated 1-leaf clique banks + prefix/concat `reorient` target $\ge 70/80$ on both `factor-zipadd` and `factor-concat`. |

> **Note (Disciplined Positioning of `ARC-AGI-1` and `Omniglot`).**
>
> - **`ARC-AGI-1`:** Keep strictly as a **Rung-2 zero-touch holdout** represented natively as `(:seq (:seq :int))` with **zero 2D grid primitives added to `ops.lisp`**. Measure how many 2D tasks become solvable *solely* through nested `tabulate`/`explode` + `chart-route` coordinate readings learned on `1D-ARC` and `LF250`.
> - **`Omniglot`:** Do not use `omniglot_rung1.py` as a gate for symbolic `record.lisp` reflection (since `>98%` of its accuracy came from continuous $\mathbb{RP}^1$ preprocessing + elastic MDL). Instead, test continuous/noisy residual reflection cleanly via **exact `LOGO` (LAPS 200/111 split) $\to$ jittered `Bongard-LOGO` $\to$ `Omniglot` image-to-program Rung 2** once Phases 1--3 pass on symbolic lists and 1D grids.

---

## 5. Staged, Executable Implementation Plan (With `cccc` Budgets & Go/No-Go Gates)

> **Tip (Overlay-First Development & Parallel Execution).** Prototype each phase first as a read-only overlay against `v2/` (using `v2/gates/public.lisp`'s `with=...` / overlay mechanism and standalone `.lisp` / `.sh` scripts rather than `sbcl --eval` one-liners), running benchmark shards across **8--16 parallel SBCL workers (`--dynamic-space-size 4000`, `<64 GB` of `192 GB` RAM on 32 cores)**, and commit to `v2/` + `make -C v2 public-record` only after each phase gate passes cleanly.

### Phase 0: Anti-Smuggling Harness & Four Ceiling Generators (`0` kernel `cccc`)
1. **Build family-holdout splitters (`family_split.py`)** on top of `v2/gates/public.lisp`'s generated `eclist.sexp` and `1darc.sexp` so every reflective run reports both within-family and leave-whole-family-out scores alongside `make -C v2 public`.
2. **Write the 4 synthetic ceiling generators** (`make_skeletons.py`, `make_charts.py`, `make_deadends.py`, `make_spectral.py` + `make_serial.py`, 32 given / 200 held-out rows each) and record baseline floors + oracle ceilings.

### Phase 1: Store Record Enrichment, Amortized Derivation Pricing & Quasi-Metric Residuals (`net +70` to `+85` `cccc`)
1. **Enrich `:problems` in `v2/record.lisp:60-125` (`+25` `cccc`):**
   - Add `path` (coded parent `(construct . hole)` chain, distinguishing root vs.\ `tabulate -> element` vs.\ `aggregate -> element`), `sig` (32-bit universal IO + `vocab.lisp` word invariant mask of `(leaves, target)`, finally connecting `vocab.lisp` to `record.lisp`), and `reason` (`:solved`, `:empty-fiber`, `:word-refuted`, `:underdetermined`, `:cutoff`).
2. **Fix Acceptance & Confirmation Debt in `v2/synth.lisp:608-676` (`+20` `cccc`):**
   - Implement amortized component `fit-size` ($1 + \frac{-\log_2 P(\mathcal{R}\mid\text{path})}{4} + \frac{\text{expanded-nodes}}{64}$ on `ops.lisp`'s $2^{-20}$ binary grid), keep strict confirmation *only* for unguarded `(if g a b)` conditionals (`*strict-conditionals-only* t`), and add a minimum determined-row support check (`>= 3` rows and `>= 1/4` share) in `determined-problem` to eliminate `1D-ARC`'s 530 wasted double-confirmations.
3. **Upgrade `correction-bits` to Kraft Two-Mode Quasi-Metric (`v2/synth.lisp:276-292`, `+35` `cccc`):**
   - Land prefix-free sparse/dense `two-mode-correction-bits` over `:int`, `(:seq T)`, and `(:tuple ...)` (verified $\sum 2^{-L} \le 1$ by unit tests).
- **Phase 1 Gate:** `make -C v2 test` + `make -C v2 gates` (`X1--X3` with **0 impostors** restored on `X3`) + clean `X4` (`>= 297` sound, `<= 2` impostors) + noisy 32-row `X4` (`>= 305/339` sound, vs.\ `0/339` today) + `LF250`/`DreamCoder` impostors cut back toward strict-baseline levels without losing the `determined-problem` gains.

### Phase 2: Within-Task Topological Unification (`net +75` to `+95` `cccc` after folding `projection-route`)
1. **Replace `projection-route` with Unified `chart-route` (`v2/synth.lisp:1960-2055`, `net +20` `cccc`):**
   - Check `dependency(target, C) = 1` (with non-vacuous group count `< n`) over **(a)** non-injective bank bottleneck classes up to size 3 (`Exp B2` serial & diamond cuts) and **(b)** reflected `*chart-readings*` keyed by `path` (including root scalar landmarks pulled back via `reindex home` onto exploded `positions`).
2. **Fold `(:row positions)` Endomap & Cross-Space Pullback into `tabulate-route` (`v2/synth.lisp:1472-1523`, `+45` `cccc`):**
   - Share `tabulate-route`'s already-solved `length-problem` (eliminating `exp3a`'s `+236M`-cell duplicate length search on `blunt`), test size-$\le 5$ coordinate classes $c$ on `positions` for cross-space `at` pullbacks and well-founded endomaps $0 \le c(r,i) < i$ via `dependency = 1`, and price via component `fit-size`.
3. **Extend `v2/reorient.lisp` + `v2/law.lisp` to Prefix/Concat Quotients & Dual Charts (`+30` `cccc`):**
   - Audit library operators once on probe tables for (i) unary bijections $(\Phi, \Psi)$ (triggering dual transport when $\Phi$ lifts exploded fiber `dependency` to `1.0`) and (ii) binary prefix/concat quotient inverses evaluated across **isolated 1-parameter clique banks** when `|params| = 2`.
- **Phase 2 Gate:** Symmetry panel `recur` (`8/8`), `reflect` (`9/9`), `period` (`6/6`) with **0 loss on `blunt` control**; `factor-zipadd` and `factor-concat` **`>= 70/80` sound**; `make_spectral` solved in `<50k` cells/task with `<0.2%` overhead on `X4`; `make_serial` solved at `>= 80%` of ceiling.

### Phase 3: Cross-Task Store Reflection in `v2/reflect.lisp` (`+85` to `+100` `cccc`)
1. **Canonical Two-Boundary Witness Harvesting (`reflect-witnesses` in `v2/reflect.lisp`, `+55` `cccc`):**
   - Canonicalize solved `answer` terms in `:problems` before structural comparison so algebraically equivalent programs (`min(a,b)` branch swaps or commutative operand permutations) merge rather than splintering support counts. In Phase 3, this canonicalization uses `v2/laws.lisp:163-165` `normalize-by-rules` and/or evaluation on a shared probe `Space` (Appendix A.3), without e-graph saturation.
   - Perform a **two-boundary DAG cut** on canonicalized derivations grouped by `path` (implementable uniformly by unnesting `(:term T)` answers into an instance `Space`; Appendix A.1 and Appendix A.3):
     - *Bottom cut (`*chart-readings*`):* Extract recurring parameter-anonymized coordinate and element subterms (such as `(at $0 v0)`, `(at $0 (+ v0 1))`, and landmark indices `first-nonzero`, `last-nonzero`, and `span`) and feed them directly into `chart-route`.
     - *Top cut (`*learned-skeletons*`):* Extract anti-unified higher-order and parametric constructs with 1--2 open holes (such as `window2(?f, $0)`, `zip_trunc(?f, $0, $1)`, and `slice(?k, $0)`) and register them as table-driven `sub-route` entries in `make-routes`.
2. **FCA / Word Guard Synthesis for Skeletons & Dead-End Routes (`reflect-guards` in `v2/reflect.lisp`, `+35` `cccc`):**
   - Using bitmask implication over `:problems`'s `sig` and `outcome`/`reason` columns (`docs/plan_v2c_audit.md` §2.3 #4, `<1 ms`), attach the **weakest positive invariant guard** to every learned skeleton/macro (preventing `ladder=1` bloat) and **deferral guards** to built-in `:target nil` routes (`fold`, `aggregate`) in `(path, sig)` cells with consistent refutations.
- **Phase 3 Gate (The Core Claim-C Proof):**
  - **Suite C1 (`make_skeletons` + `DreamCoder` + `LF250`):** Beats *both* unreflected `v2` and `ladder=1` in sound tasks and total (learning + search) cells on within-family *and* leave-whole-family-out splits, with zero impostor increase.
  - **Suite C2 (`make_charts` Stage 1 $\to$ Stage 2 + `1D-ARC` family holdout + `SyGuS`):** Stage 1 reflection autonomously discovers landmark/interval readings that unlock Stage 2 (`>= 60%` of oracle ceiling, vs.\ `~0%` cold) and unlocks previously-`0/50` floating-object families on `1D-ARC` (`> 200/900` sound total) with **zero hand-coded coordinates**.
  - **Suite C3 (`make_deadends` + `X4`):** Cuts wasted `fold`/`aggregate` cells by `>= 35%` while preserving `100%` of `X4` sound tasks (`>= 297` sound).

### Phase 4: Strictly Gated Horizon Extensions (Land *Only* If Overlay Gates Pass)
1. **Sleep/Wake Bank for Merged-Word Proxy DFTA (`docs/multistep_reach.md:346-360` Overlay Exp 2 & 3):**
   - Add a `sleeping` bucket vector indexed by wake-up bound $R = s + H_{\text{merged}}$ inside `bank` (`~35` `cccc`, eliminating round restarts) + lazy per-pass `column-signature` evaluation on `KL` `loss=0` merged words (`docs/multistep_reach/words.lisp`).
   - **Go/No-Go Gate:** Merge into `v2/` *only* if all-routes search (charging all word chooser + label read cells) beats existing 1-step `arm 6` by **$\ge 20\%$** on `make_deep` + `make_latent` with `0` extra impostors. Otherwise keep 1-step `arm 6` + cheap probes as the final vocabulary filter and use `vocab.lisp` primarily for Phase 1/3 guard signatures.
2. **1-WL Conflict Motif Quotienting (`wl-canonical-signature`, `~25` `cccc`):**
   - Run closed-loop `make_amo_puzzles.lisp` (100 train $\to$ 100 held-out Sudoku/AMO boards) and multi-sequence port matching (`X9`). Land in `store.lisp` *only* when closed-loop forward solving speedup is $\ge 3\times$ net of slicing/WL cost.

### Complexity Budget Summary (`measure_complexity.sh` `cccc`)

| Kernel Component | Live `v2/` `cccc` | Planned Delta | Unification Payoff |
|:---|---:|---:|:---|
| `record.lisp` + `reflect.lisp` | `25 + 35 = 60` | `+110` to `+125` | Turns passive `reflect.lisp` into active two-boundary `(Construct, Readings)` + FCA/word guard learner |
| `synth.lisp` (`projection-route` $\to$ `chart-route`, `tabulate` endomaps, `fit-size`, 2-mode `correction-bits`, table `make-routes`) | `808` | `+85` to `+105` *(net of `-55` folded `projection-route`)* | Unifies `projection`, serial cuts, learned coordinate charts, endomaps, HOF skeleton routes, and Kraft-MDL acceptance |
| `reorient.lisp` + `law.lisp` + `laws.lisp` | `71 + 56 + 108 = 235` | `+30` | Activates `laws.lisp` for canonicalization; unifies exact, prefix/concat-quotient clique joins, and dual charts $(\Phi, \Psi)$ |
| `vocab.lisp` | `212` | `+5` *(Phase 4 gated separately)* | Feeds universal IO signatures to `record.lisp` / `reflect.lisp` without bloating `vocab.lisp` |
| **Total `v2/` Kernel** | **`2,176` (`max: 74`)** | **`+230` to `+265` (`~11%`, `max <= 76`)** | Replaces 7 disconnected islands + external Python scripts with one store-native reflective loop |

---

## 6. Key Decisions & Open Questions for Alignment

1. **Unified `chart-route` + Table-Driven `make-routes` vs.\ External Macro Files:** Do you agree with retiring external Python macro miners (`learn_guarded_lib.py`, `learn_fragments.py`) in favor of **in-kernel two-boundary DAG cuts** in `reflect.lisp`---feeding bottom coordinate readings into `chart-route` (subsuming `projection-route`) and top HOF skeletons with holes into `make-routes`, each paired with a synthesized store guard?
2. **Conditional-Only Strictness + Amortized Component `fit-size`:** Commit `56235e4` (`*use-size-order* nil`) unlocked ahead-of-size hits with a library in scope (`423 -> 609`) but spiked no-library impostors (`LF250: 1 -> 13`, `DreamCoder: 5 -> 14`, `Gate X3: 0 -> 2`). Shall we make **conditional-only strictness + amortized component `fit-size` ($1 + \frac{-\log_2 P}{4} + \frac{\text{nodes}}{64}$)** the Phase 1 acceptance rule so non-conditional routes keep their speedup while `X3`, `LF250`, and `DreamCoder` regain impostor safety?
3. **Emergent Coordinate Curriculum (`Suite C2`) as the Anti-Smuggling Replacement for `Exp A2/A2b`:** Is the two-stage **Landmark $\to$ Floating-Object Manifold** test (Stage 1 tasks solvable from raw primitives $\to$ `reflect.lisp` harvests coordinate readings $\to$ Stage 2 & `1D-ARC` held-out floating-object families solved with *zero* hand-authored $L, R, d_{\text{box}}$) the exact standard you want for proving Claim (c)'s "new space / coordinate generation"?
4. **Hard Gate on Multi-Step `vocab.lisp` Expansion:** Given `docs/multistep_reach.md`'s proof that per-word multi-step reachability adds `0%` in the full kernel and `:target nil` banks hold 45%--52% of cells, do you agree with **holding multi-step `vocab.lisp` out of `v2/`** until Phases 1--3 land and the sleep/wake overlay (Phase 4.1) proves a $\ge 20\%$ all-routes net win?
5. **Role of `ARC-AGI-1` and `Omniglot` During Phases 1--3:** Do you confirm keeping `ARC-AGI-1` strictly as a **zero-touch Rung-2 holdout** (`(:seq (:seq :int))`, zero 2D primitives added) and parking `Omniglot` until symbolic reflection passes Suites C1--C3 (or stepping `LOGO` $\to$ `Bongard-LOGO` $\to$ `Omniglot` Rung 2)?
6. **Staging Store-Level Reflection (`X6` + `X7`) Ahead of VM Self-Description (`X8`) and Full Backtracking Map Search (`X9`):** Do you agree with keeping meta-circular `(:term T)` VM operators (`X8`) off the critical path until Phases 1--3 validate the store-level reflection pipeline, while landing functional `(:row positions)` endomaps (`X9`-lite) in Phase 2.2 and gating full 1-WL + backtracking (`X9`) in Phase 4.2 (see Appendix A.4)?

---

## Appendix A: Guarded HOF Skeletons, Generalized Graph Anti-Unification, and the Necessity of Specializations

This appendix provides the formal and empirical rationale behind Section 2.4. Specifically, it defines **guarded higher-order function (HOF) skeletons** in terms of Section 2.2's Guarded Construct Rule, contrasts them with unrestricted **generalized anti-unification (AU) over graphs with Level-1/Level-0 partitioning**, explains the three fuel walls that motivated the specialized pathways in Sections 2.3 and 5, and separates temporary bootstrapping scaffolding from mathematically irreducible boundaries.

### A.1 Guarded HOF Skeletons vs.\ Generalized Level-1/Level-0 Graph Anti-Unification

In the multi-level store architecture of `docs/reflection.md:55-101` and Section 2.2:

- **Level 0** denotes the base execution and data hypergraph in `v2/store.lisp`: finite row spaces $S$, `(:row S)` morphisms, base-value columns, functional determinicity masks (`dependency`), and universal input/output word bitmasks from `v2/vocab.lisp`.
- **Level 1** denotes the search and derivation graph recorded by `v2/synth.lisp` and `v2/record.lisp`: posed `:problems` nodes, parent-to-child `(construct . hole)` chains (`path`), winning execution DAGs (`answer`), and closed or refuted search branches (`reason`).

Within this hierarchy, **generalized anti-unification over graphs with Level-1/Level-0 partitioning** (`docs/prompt4.md:150-184`) is the overarching **Level-2 meta-operation**: partitioning the joint product of Level-1 search/execution graphs and Level-0 value columns to extract conserved structural quotients and trigger conditions. A **guarded HOF skeleton** (Section 1.1 Row 1, Section 2.3 Item 2, and Section 4.2 Suite C1) is **one concrete artifact species** produced by that meta-operation.

Rather than inserting a closed, zero-parameter macro such as `shift1(x0)` into the bottom-up operator vocabulary (which stalled on `LF250` and `DreamCoder` in Section 1.1 Row 1 because tasks vary inner predicates, combiners, or slice bounds), a guarded HOF skeleton is registered as a parameterized **top-down search route** $\mathcal{R} = (G, \Phi, H, \Psi, \Delta L)$ in `make-routes` (`v2/synth.lisp:2067-2135`), directly generalizing `v2/`'s built-in `scan-route`, `select-route`, and `where-route`:

1. **Open Higher-Order Template ($\Psi[?h_1, \dots, ?h_m]$):** The template $\Psi$ is an outer control or container construct containing one or two open holes, typically beneath a `lambda` binder---for example, `window2(?f, $0)`, which expands to `(tabulate (try (mod (- 0 1) (length $0)) 0) (lambda (v0) ?f))`, or `zip_trunc(?f, $0, $1)`, which expands to `(tabulate (if (< (length $0) (length $1)) (length $0) (length $1)) (lambda (v0) ?f))`.
2. **Pre-Enumeration Store Guard ($G(X, Y_{\text{opt}}, \text{path})$):** The guard $G$ is an $O(\lvert S\rvert)$ predicate over Level-0 length or subsequence relations and universal `vocab.lisp` word bitmasks (`sig` in Phase 1.1), and `make-routes` evaluates it *before* allocating any child space or shared `unnest` bank (Section 2.2 and Phase 3.2). When $G$ evaluates to false on a task, the skeleton allocates zero banks and consumes zero enumeration cells.
3. **Fiber Pullback and Leaf Restriction ($\Phi : S \to S'$ and $H$):** Instantiating the skeleton executes a store morphism (`explode`, `reindex`, or `subspace`) to pose the hole subproblem $H$ on the child position space $S'$, projects the parent problem's `target` column (or `requirement` predicate) onto the hole `?f`, and **replaces** raw parent inputs with the skeleton's paired bottom-cut coordinate readings (such as `{(at $0 v0), (at $0 (+ v0 1))}` for `window2`). As documented in Section 2.2 and `docs/reflection_audit_old.md:462-464`, replacing raw leaves rather than augmenting them is essential to keep child branching small.
4. **Amortized MDL Confirmation Price ($\Delta L$):** Confirmation and rival checks score the filled skeleton using Section 2.3 Item 4's amortized `fit-size` ($1 - \tfrac{1}{4}\log_2 P_{\text{emp}}(\mathcal{R}\mid\text{path}) + \tfrac{\text{expanded-nodes}(\mathcal{R})}{64} + \sum_i \text{fit-size}(h_i)$), which eliminates both the 15-node confirmation debt on expanded `tabulate` trees and the false `:underdetermined` ties observed among flat-priced macros in Section 1.1 Row 1.

Table A.1 summarizes the five concrete ways in which the guarded HOF skeleton pathway in Sections 2, 3, and 5 differs from generic graph anti-unification.

| Architectural Dimension | Generic Graph Anti-Unification with L1/L0 Partitioning | Guarded HOF Skeletons in This Plan (Sections 2.2--2.3 & Phase 3) |
|:---|:---|:---|
| **1. Scope Across Reflective Artifacts** | Generic graph AU treats quotienting over `(L1 Graph x L0 Values)` as a single pattern-extraction operation intended to cover every row of Section 1.1. | Guarded HOF skeletons represent **only the top cut of solved ASTs** (Section 1.1 Row 1). Bottom cuts feed `chart-route` coordinate readings via `dependency = 1` (Section 2.3 Item 1), whereas *refuted* L1 branches have no winning AST to anti-unify and instead yield route-deferral guards (Phase 3.2) or 1-WL conflict nogoods (Phase 4.2). |
| **2. Contiguous Subgraph vs.\ Two-Boundary Cut** | Standard tree or DAG AU extracts a single contiguous shared subgraph $F[?x_1, \dots, ?x_k]$ and inserts it as a grammar production. | Phase 3.1 cuts solved derivations at **two boundaries simultaneously**: the outer space-changing construct $\Psi$ registers as a route in `make-routes`, while the inner shared leaf accesses (`(at $0 v0)`, `(at $0 (+ v0 1))`) restrict child leaves and feed `chart-route`, leaving the middle combiner `?f` free over a compressed leaf basis. |
| **3. Equational Equivalence Handling** | General graph AU modulo equivalences requires NP-hard subgraph/equational matching or quadratic Babble-style e-graph saturation across the corpus. | This plan avoids e-graph saturation entirely (Section 3 Row 1): Phase 3.1 pre-canonicalizes solved terms deterministically (via `laws.lisp` `normalize-by-rules` or shared probe-space hashing; Section A.3) and then runs fast rooted tree/DAG anti-unification within each L1 `path` bucket. |
| **4. Staging of L1 vs.\ L0 Partitioning** | Joint partitioning groups instances by both L1 and L0 features before anti-unifying them. | Phase 3.1--3.2 applies **asymmetric staging**: it groups solved terms *before* AU strictly by **L1 `path`** so tasks with disjoint concrete L0 value tables still generalize together, and it intersects **L0 `sig` bitmasks** *after* AU via $<1\text{ ms}$ FCA implication to synthesize the weakest positive trigger guard $G$. |
| **5. Online Search Semantics** | Syntactic graph AU emits a passive macro that shortens ASTs, which still widens bottom-up candidate banks when added globally to the DSL. | Each skeleton operates as an **active top-down space transducer**: it checks $G$ pre-bank, pulls `target` or `requirement` across `(:row S)` morphisms so `?f` receives an exact target column whenever determinable, and governs confirmation races via empirical `fit-size`. |

### A.2 Why the Plan Introduced Specific Instances: Three Fuel and Bootstrapping Walls

The specialized pathways in Section 2.3 and Section 5 were deliberately chosen to prevent the kernel from exhausting fuel, heap memory, or `cccc` complexity budget during search and meta-search:

1. **The Equational Anti-Unification and E-Graph Saturation Wall (Offline Fuel & RAM):**
   Higher-order anti-unification in unrestricted $\lambda$-calculus is undecidable, and associative-commutative or arbitrary subgraph anti-unification is NP-hard. Systems such as Babble (Section 3 Row 1) quotient syntactic variations by saturating an e-graph over the corpus before extracting shared abstractions, paying quadratic-to-exponential e-node memory growth. Even on `v2/`'s 6-leaf Gate X1 benchmark, syntactic law matching took **32 times longer** than columnar behavioral evaluation (`0.52 s` vs.\ `0.016 s`; `v2/README.md:258`). Replacing general equational graph AU with deterministic pre-canonicalization plus rooted DAG cuts keeps Phase 3 reflection in the millisecond regime.
2. **The Nested Meta-Search Cold-Start Wall (Shared Cell Ledger & Missing `X8`/`X9` VM Operators):**
   Section 4.1 Rule 5 enforces a strict unified ledger (`Total Cells = Learning + Search`), because an offline reflection pass that burns hundreds of millions of cells fails to repay its cost within a benchmark---just as `vocab.lisp`'s former size-5 probe enumeration burned `599M` cells (`18 s`) up front before being reduced to size 3 (`6.8M` cells, `0.3 s`; Section 1.1 Baseline Synchronization Item 3 and `v2/README.md:303`). If `v2/` instead attempted to discover reflection rules by running its own $O(b^d)$ bottom-up synthesizer at the meta-level over `(:term T)` and `(:row S)` columns (`X8` self-description), it would pay two prohibitive costs: (a) adding term-destructuring, evaluation, and map-following primitives to `ops.lisp` required `433` `cccc` points in `v1` (one fifth of the entire `v2/` kernel; `v2/README.md:448`) and widens the object-level grammar; and (b) cold-start meta-search would exhaust per-task cell budgets before reflection had learned the heuristics needed to guide search (`docs/plan_v2c.md:1379`, Risk 8). Enforcing Section 2.2's **two-timescale architecture**---where deterministic store operations (`group-rows`, `dependency`, and bitset FCA) write tables between tasks and $O(\text{rows})$ lookups read them during tasks---guarantees rapid bootstrapping with zero nested meta-search.
3. **The Online Branching and Shared-Bank Amdahl Wall (Base-Search Fuel):**
   Even if an oracle supplied anti-unified fragments at zero offline cost, inserting them unguarded into `v2/`'s bottom-up bank enumeration triggers Minton's utility collapse (`LF250` falling from `92` to `56` sound tasks under `ladder=1`; Section 1.1 Row 1 and Section 3 Row 2). Conversely, checking conflict guards *after* enumerating a shared child bank fails to save work: in `exp1-emc-words` (Section 1.1 Row 5), pruning `82.1%` of `meets-requirement-p` checks saved only `0.4%` of cells because surjective aggregates (`sum` and `head`) still forced full enumeration of the shared `unnest` bank. Guarded routes and `chart-route` evaluate $G$ and `dependency = 1` *before* any child bank is built, cutting search depth $d$ or deferring dead banks in $O(\lvert S\rvert)$ time.

### A.3 What Is Temporary Scaffolding vs.\ What Is Mathematically Necessary?

Distinguishing contingent engineering shortcuts from fundamental computational limits clarifies where `v2/` can be unified even further without sacrificing fuel discipline.

#### Three Contingent Specializations (Unifiable Without Fuel Blowup)

1. **Syntactic Rewrite Rules (`laws.lisp` in Phase 3.1) Are Optional When Subterms Are Hashed on a Shared Probe `Space`:**
   `v2/store.lisp` already resolves semantic equivalence within any single task in $O(\lvert S\rvert)$ time by hashing value columns into observational equivalence classes (`cls`, Gate X1). Algebraic spelling splits (`(if (< a b) a b)` vs.\ `(if (< b a) b a)`, or `(+ a b)` vs.\ `(+ b a)`) reappeared across tasks in `docs/reflection_audit_old.md:565-568` only because distinct tasks carry disjoint concrete input tables, forcing cross-task comparison back onto raw AST syntax. Evaluating parameter-anonymized subterms on a **single shared canonical probe `Space`** (reusing the `0.3 s` probe rows from Section 1.1 Baseline Synchronization Item 3) collapses semantic equivalence classes by column hash in $O(\text{nodes} \times \lvert S_{\text{probe}}\rvert)$ time---achieving equational canonicalization without e-graphs and without maintaining directional rewrite sets.
2. **Separate Harvesters for Top HOF Skeletons (`make-routes`) and Bottom Readings (`chart-route`) Are One Factorization Operation:**
   Phase 3.1 lists `*learned-skeletons*` and `*chart-readings*` as two outputs because `v2/synth.lisp` currently separates top-down route dispatch (`make-routes`) from bottom-up input quotienting (`projection-route`). Mathematically, both are cuts of the same canonicalized execution DAG $Y = F(H(G(X)))$: fixing outer $F$ yields a top-down skeleton $F(?u)$, fixing inner $G$ yields a bottom-up coordinate chart $?v(G(X))$, and fixing both $(F, G)$ yields a two-boundary skeleton with restricted leaves $F(?H(G(X)))$. A single corpus-MDL branch-and-bound pass over canonicalized DAGs (Stitch, Section 3 Row 1) extracts all three cut depths in milliseconds without quadratic pairwise anti-unification.
3. **Bespoke AST Loops in `reflect.lisp` Reduce to Native `store.lisp` Quotienting Once Terms Unnest Into an Instance `Space`:**
   `v2/README.md:489` records that unnesting a column of `(:term T)` cells into a store `Space` (`docs/plan_v2c.md:1445`, Experiment `X6`) required roughly **40 lines** in a scratch prototype. Once AST nodes reside in an ordinary `Space`, `store.lisp`'s existing `group-rows` and `dependency` perform partition-aware anti-unification directly inside the store representation---without adding `433` `cccc` points of meta-circular VM opcodes to `ops.lisp`.

#### Three Mathematically Necessary Boundaries (Irreducible by Syntactic Graph AU)

1. **Forward Syntax ($\Psi$) Must Be Coupled With a Backward Level-0 Fiber Pullback ($\Phi$):**
   Pure syntactic or graph anti-unification over winning ASTs discovers only a *forward* $\lambda$-abstraction, such as `(lambda (f xs) (tabulate (try (mod (- 0 1) (length xs)) 0) (lambda (i) (f (at xs i) (at xs (+ i 1))))))`. If `window2(?f, xs)` is invoked without an inverse pullback across the `tabulate` binder, the function-typed hole `?f` has `:target nil`, forcing blind $O(b^d)$ enumeration of candidate binary functions and forward testing across whole sequences. Exponential speedup in `v2/` comes from **Level-0 fiber determinization**---using `explode`, `subspace`, `determined-problem` (Section 1.1 Baseline Synchronization Item 2), `dependency = 1` (Phase 2.1), or quotient `reorient.lisp` solvers (Phase 2.3) to compute an **exact `:target` column** for `?f` on the child space $S'$, which keeps early comparison, `decode`, and `chart-route` active inside the hole. Syntactic graph AU cannot infer $\Phi$ without Level-0 store determinization.
2. **Asymmetric Level-1/Level-0 Staging Plus Amortized MDL Pricing ($\Delta L$) Are Required for Transfer and Soundness:**
   Partitioning problems by *concrete* Level-0 values prior to anti-unification blocks cross-task transfer whenever tasks have different sequence lengths or disjoint integer ranges (`0/20` concrete memo hits vs.\ `11/20` universal-invariant hits in `docs/plan_v2c_audit.md:234-238`). Conversely, anti-unifying across Level-1 `path` buckets *without* subsequently intersecting Level-0 universal invariants (`sig`) into a pre-bank guard $G$ (Phase 3.2) and pricing confirmation via amortized `fit-size` plus conditional-only strictness (Section 2.3 Item 4 and Phase 1.2) triggers both Minton's bank bloat (`LF250: 92 -> 56` in Section 1.1 Row 1) and ahead-of-size impostor spikes (`X4` impostors rising `2 -> 5` in `docs/reflection_audit_old.md:500-519`; no-library `LF250` impostors rising `1 -> 13` in Section 1.1 Baseline Synchronization Item 4). Consequently, every reflected pattern requires an attached `(Guard, Pullback, MDL Cost)` tuple.
3. **Ordered AST Hashing ($O(N)$) Cannot Replace 1-WL Color Refinement ($O(E \log V)$) on Symmetric Relational Hypergraphs:**
   Program ASTs have typed, ordered argument ports (aside from binary commutative operators handled by probe hashing), making rooted DAG canonicalization linear in term size. By contrast, relational constraint and conflict hypergraphs---such as the `AMO+ALO(9)` unit-propagation implication slices in Section 1.1 Row 5 and Phase 4.2 (`docs/reflection.md:187-195`) or multi-space port matching in `X9`---exhibit global $S_k$ permutation symmetries across rows, columns, and digits over cyclic graphs ($C_4$ X-Wings and $K_{3,3}$ Swordfish) with **no canonical root or port numbering**. Rooted tree anti-unification cannot recognize that a row-oriented X-Wing and a transposed column-oriented X-Wing represent the same conflict motif, whereas three rounds of **1-WL color refinement** collapse them in polynomial $O(E \log V)$ time without resorting to NP-hard subgraph isomorphism.

### A.4 Implications for Roadmap Ordering: Why `X6` + `X7` Precede `X8` and Full `X9`

Mapping Sections 2.4 and A.1--A.3 onto `docs/plan_v2c.md:1445-1449`'s master experiment sequence (`X6`--`X9`) explains why Section 5 orders Phases 1--4 as it does rather than jumping directly to `X8` (VM self-description) or full `X9` (general cross-space backtracking):

1. **Why Phase 1 (`X7` Record & Acceptance Prerequisites) Must Land First:** Neither `X6`, `X7`, `X8`, nor `X9` can safely add ahead-of-size routes, readings, or skeletons until `:problems` records `path`, `sig`, and `reason` (Phase 1.1) and `synth.lisp` enforces amortized `fit-size` plus conditional-only strictness (Phase 1.2). Without Phase 1, *any* mechanism that proposes multi-node terms early suffers confirmation debt or no-library impostor regressions (Section 1.1 Baseline Synchronization Item 4).
2. **Why Phase 2 Captures Within-Task `X9`-Lite Before Cross-Task Reflection, While Deferring Full `X9` Backtracking to Phase 4.2:** Experiment `X9` (`docs/plan_v2c.md:1448`) bundles two mechanisms with sharply different cost-to-payoff profiles: (a) functional `(:row positions)` map and endomap holes verified in $O(\lvert S\rvert)$ by `dependency = 1`, and (b) 1-WL color refinement with worst-case exponential backtracking across spaces (`docs/plan_v2c.md:1382`, Risk 11). Because live `*use-determined* t` (Section 1.1 Baseline Synchronization Item 2) already handles unique subsequence and index alignment on `LF250`, `DreamCoder`, and `SyGuS` (`20 -> 34`), landing functional `(:row positions)` endomaps inside `tabulate-route` in Phase 2.2 captures the high-leverage sequence-symmetry half of `X9` (`8/8 recur`, `9/9 reflect`, and `6/6 period`) immediately, while keeping 1-WL plus backtracking gated in Phase 4.2 on closed-loop relational speedup ($\ge 3\times$).
3. **Why Phase 3 Implements `X6` + `X7` in the Store Rather Than Jumping to `X8`:** Experiment `X8` (posing store and reflection operations as VM synthesis tasks over `(:term T)` opcodes) was explicitly placed *last* and off the critical path in `docs/plan_v2c.md:1379, 1447` (Risk 8). Building Phase 3 via the ~40-line `(:term T)` instance-space unnester and shared probe-space hashing (`X6`) paired with FCA `sig` guard synthesis (`X7`) validates the complete reflective loop across Suites C1--C3 at under `1 ms` of offline cost and `+85` to `+100` `cccc` points---establishing the empirical ground-truth specification that any later exploratory `X8` self-description would aim to compile.

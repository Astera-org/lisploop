---
header-includes:
  - \usepackage{amsmath}
  - \usepackage{amssymb}
  - \usepackage{tikz}
  - \usetikzlibrary{arrows.meta,positioning,fit,backgrounds}
---

# Multi-Level Library, Close Caches, Ratified Admission, and Local `cpolicy` Tuning in `v2/`

*21 December 2026. Audited against the `v2/` working tree on branch `experiments` (`20` runtime `.lisp` files, `6,215` `cccc` points via [`measure_complexity.sh`](../measure_complexity.sh), `max = 17`), cross-referencing [`information_routing_and_experimentation.md`](information_routing_and_experimentation.md) (\S\S 2, 10, 12--14), [`pc4-arc2d.txt`](../v2/gates/results/pc4-arc2d.txt), [`reflection.md`](reflection.md), [`plan_v2c.md`](plan_v2c.md), [`claim_c_phase3_4_second_audit.md`](claim_c_phase3_4_second_audit.md), and [`v1/batteries-and-reflection.md`](../v1/batteries-and-reflection.md).*

---

## 1. Forensic Verification on `arc-e98196ab` and `PC-4` (`14 -> 15 / 400`)

The `PC-4` ARC-AGI-1 result in [`information_routing_and_experimentation.md`](information_routing_and_experimentation.md) (\S 14.6, `L1096`) and [`pc4-arc2d.txt`](../v2/gates/results/pc4-arc2d.txt) (`L21--45`) moves out-of-sample 2D ARC-AGI-1 solves from `14` (`pass0-cold-sym`) to `15 / 400` (`pass1-consol-sym` and `pass2-consol-sym`), with `arc-e98196ab` as the sole net new out-of-sample solve. Inspecting the underlying task grids and consolidated fold entries confirms your diagnosis---and exposes **both** halves of a missing middle memory tier: starvation of local interior constants during search, paired with premature pollution of persistent `*library*` during consolidation.

### 1.1 Why `arc-e98196ab` Only Needed an Interior Constant (`6`, or `5` From Its Sibling Subproblem)

In [`arc2d.sexp`](../v2/gates/results/tasks/public/arc2d.sexp) (`L2701--2710`), **every** training pair (`3` rows) and the `:held-out` test pair (`1` row) of `arc-e98196ab` is an **$11 \times 11$** grid bisected horizontally at row index `5` by a solid gray divider `(5 5 5 5 5 5 5 5 5 5 5)`. The target transformation overlays the top $5 \times 11$ subgrid (`rows 0..4`) onto the bottom $5 \times 11$ subgrid (`rows 6..10`):
$$Y[v_0][v_1] \;=\; x_0[v_0][v_1] + x_0[v_0 + 6][v_1] \qquad (0 \le v_0 < 5,\; 0 \le v_1 < 11).$$

Pass 1 and Pass 2 solved `arc-e98196ab` (`size = 27 -> base = 35.5` nodes, `3,146,661` cells; `0%` cold at `15M` and `0%` on `main` at `200M`) with:

```lisp
(tabulate 5
  (lambda (v0)
    (tabulate (length (at x0 (+ v0 (ref_4 (length x0)))))
      (lambda (v1)
        (+ (at (at x0 v0) v1)
           (at (at x0 (+ v0 (ref_4 (length x0)))) v1))))))
```

Cross-checking `base - size` across [`pc4-arc2d.txt`](../v2/gates/results/pc4-arc2d.txt) (`L40--42`)---`+8.5` nodes across two calls in `arc-e98196ab` and `+4.25` nodes across one call `(< (ref_4 v0) v0)` splitting `{0, 1}` from `{2, 3}` in `arc-4c4377d9`---identifies `ref_4($0)` (`term-size = 5.25`, containing one constant `2` priced at `1.25` nodes by `constant-size` in [`terms.lisp`](../v2/terms.lisp) `L68--80`) as `(/ (+ $0 1) 2)` (or `(- $0 (/ $0 2))`). Because `(length x0) = 11` on every row of `arc-e98196ab`, **`(ref_4 (length x0))` is strictly manufacturing the constant column `#(6 6 6)` in 3 AST nodes**:

1. **Why cold search could synthesize `5` at the root but could not reach `6` inside the body:** `*constants*` in [`terms.lisp`](../v2/terms.lisp) (`L56`) is hardcoded to `'((:int 0 1))`. `v2/`'s three algebraic out-of-bank constant completions ([`synth.lisp`](../v2/synth.lisp) `L1438--1454`, `L1538--1730`, `L1846--1850`) can only recover constants that appear *directly* as:
   - a constant `problem-target` (`const-branch-pair` in `after-leaf-level`, which is how outer `length-problem` got `5` in `(tabulate 5 ...)`),
   - a Boolean equality threshold `(= cls c)` against a `:bool` target (`try-eq-constant-inverse`), or
   - a top-level arithmetic solver residual against `target` (`extract-verified-solver-constant`).

   They are **100% blind to interior coordinate offsets** such as `6` inside `(at x0 (+ v0 6))`, where `element-problem`'s target holds pixel colors `{0, 1, 2, 3, 7, 8}` rather than row indices. Manufacturing `6` from `{0, 1}` inside `element-problem`'s bank costs `9--11` nodes (`(* (+ 1 1) (+ 1 (+ 1 1)))`), pushing the direct `23`-node base program `(tabulate 5 (lambda (v0) (tabulate (length (at x0 0)) (lambda (v1) (+ (at (at x0 v0) v1) (at (at x0 (+ v0 6)) v1))))))` past the 2D enumeration horizon.
2. **Zero intra-task close caching across sibling subproblems:** In [`synth.lisp`](../v2/synth.lisp) (`L2363--2418`), `tabulate-route` solved `length-problem` (`= 5`---which is also the divider row index and divider color in `x0`) *before* constructing `element-problem`, yet `make-tabulate-elem-problem` passed **neither** `5` nor `5 + 1 = 6` into `element-problem`'s bank (`bank-late-leaves`).

### 1.2 The Dual Pathology in `PC-4`: Unratified, Constant-Baked Persistent `*library*` Entries

Inspecting Fold 0's Pass-1 consolidated `*library*` in [`pc4-arc2d.txt`](../v2/gates/results/pc4-arc2d.txt) (`L6--11`) reveals the exact mirror failure at the persistent store boundary:

- `ref_0`: `(($0 (:seq ?a))) -> :int : (+ (length $0) (length $0))` with **`guard = nil`** (unconditionally widening every forward `:int`-consuming bank).
- `ref_2`: `(($0 (:seq ?a))) -> (:seq ?a) : (tabulate (+ (length $0) (length $0)) (lambda (v0) (try (at $0 v0) (at $0 (- 5 v0)))))` (`guard = (both sparse_edit exp_defined)`).
- `hof_0`: `((f (:fn (?a ?a) ?b)) ($0 (:seq ?a))) -> (:seq ?b) : (tabulate (+ (length $0) (length $0)) (lambda (v0) (call f (at $0 v0) (at $0 (- 5 v0)))))` (`guard = (both len_grows sparse_edit)`).

Because two $3 \times 3$ vertical-reflection tasks (`arc-6fa7a44f`, `arc-8be77c9e`) both had input height `3` (`2 * 3 - 1 = 5`), both synthesized `(- 5 v0)`. `reflect-library-entries` ([`reflect.lisp`](../v2/reflect.lisp) `L753--785`) observed support `= 2 >= :min-tasks 2`, `hm-skel` ([`library.lisp`](../v2/library.lisp) `L98--108`) generalized their signature to container-polymorphic `(:seq ?a)`, and `define-entry` installed **height-3-only functions with hardcoded `5` directly into persistent `*library*`**---without parameterizing `5`, guarding on `(= (length $0) 3)`, or ratifying net cell utility on other tasks.

> **Important (Two-sided architectural diagnosis).** `PC-4` exhibits both symptoms of a flat 1-step admission architecture simultaneously: **task-local search starves for close constants and subproblem discoveries** (`5`, `6`), while **persistent `*library*` admits coincidental 2-task magic-constant macros (`(- 5 v0)`) without cross-problem ratification or constant-hygiene guards**.

---

## 2. Codebase & Documentation Audit: Current Memory Tiers, `cpolicy`, and UIP / DIP / CADET / Neo

### 2.1 Existing Memory Structures in `v2/` (and Unported Lineage From `v1/` & `weekend-astra`)

Currently, `v2/` (`6,215` `cccc` points, `max = 17`; [`information_routing_and_experimentation.md`](information_routing_and_experimentation.md) \S 14.6) divides memory between ephemeral per-space scratch and indelible global tables, with no close or probationary tier between them:

| Existing Structure | Source Location | Scope & Lifetime | Audit Finding / Missing Middle Tier |
| :--- | :--- | :--- | :--- |
| **`shared` / `bank` + `bank-late-leaves`** | [`store.lisp`](../v2/store.lisp) `L521--631`; [`synth.lisp`](../v2/synth.lisp) `L660--828` | Single `(space, leaf-terms)` tuple inside one `solve-task` | **Already supports fractional-cost delayed entry (`enter-late-leaves`)**, but is isolated per space: sibling and exploded child spaces share zero discovered constants or subterms, and `solve-rows` resets `*search*` across `hold-back` and `:oracle` restarts ([`task.lisp`](../v2/task.lisp) `L244--318`). |
| **`*task-problem-memo*` / `problem-memo`** | [`synth.lisp`](../v2/synth.lisp) `L171--191`, `L4759--4914` | Exact `(target, leaves, 22-switch sig)` | **Off by default (`nil`)**; positive-only exact target/leaf match, unable to share constants, partial subfunctions, or DIP separators across spaces of differing arity or row count. |
| **`problem-best-hora` & `record-stepping`** | [`synth.lisp`](../v2/synth.lisp) `L1133--1163`; [`record.lisp`](../v2/record.lisp) `L68--72`, `L240--280` | Harvested at `settle-record` *after* task completion or cutoff | Persists 1 Hora stone + up to 4 solved/held `:coord` terms strictly for **inter-pass** reflection, never feeding sibling branches *live* during the search. |
| **`kernel-library-entries` (`*library*`) + `entry-guard`** | [`library.lisp`](../v2/library.lisp) `L169--202`; [`reflect.lisp`](../v2/reflect.lisp) `L951--1089` | Persistent store (`save-store` / `load-store`) | Direct 1-step jump from `:min-tasks 2` (`rank-canonical-entries`) into `*library*`. **Minton online `(saved - spent)` eviction** (built in [`x7-reflection-2026-12-10.md`](../v2/notes/x7-reflection-2026-12-10.md) `L73--80` and directed in [`claim_c_phase3_4_second_audit.md`](claim_c_phase3_4_second_audit.md) \S 8.2 / D9) **was dropped in Stages 3--4 and is absent from `v2/*.lisp`**. |
| **`kernel-route-policy` (`cpolicy`)** | [`reflect.lisp`](../v2/reflect.lisp) `L815--884`; [`synth.lisp`](../v2/synth.lisp) `L1767--1776`, `L4709--4742` | Offline corpus-wide hash table | Static during a pass; unconditioned on task features; penalizes only `:fold`, `:select`, `(:aggregate f)` and assigns a coarse `{0, 1}` `path-scope-rank`. Measured in [`claim_c_phase3_4_second_audit.md`](claim_c_phase3_4_second_audit.md) (D4) and [`x7_audit.md`](x7_audit.md) (`L89--185`) to collapse nearly to a constant `4x` prior (`0.0%` on `1darc-xfer`). |

Two prior designs in the repository explicitly anticipated a multi-tier memory hierarchy but were not unified into `v2/`:

1. **[`v1/batteries-and-reflection.md`](../v1/batteries-and-reflection.md) (\S 3.3.A, `L161--170`, "The Four-Level Lexical $\times$ Epistemic Scope Lattice"):** Defined `L0` (subtree tabu residuals) $\to$ `L1` (episode/task cache holding expressions mentioning task literals, conserved quantities $C(X,Y) = c_0$, job-pooled DIP features, UIP clauses, and partial regime hits) $\to$ `L2` (guarded conditional library, **promoted L1 $\to$ L2 only when ratified across $\ge 2$ tasks with zero unabstracted task constants and positive Levin net utility**) $\to$ `L3` (certified universal battery).
2. **`weekend-astra` X5 Admission (`x5-admission-20261214`, `agenda.lisp` `L8--99`):** Separated the *solution archive* (*"A name in the solution archive need not have earned a place in search"*) from *deployed search scope*, ratifying candidates on a disjoint validation block before deployment---though coupled to a `607`-point, 46-slot `agenda` monolith ([`information_routing_and_experimentation.md`](information_routing_and_experimentation.md) \S 1 `L65`).

---

### 2.2 How Close Caches + Local `cpolicy` Complement UIP / DIP / CADET / Neo

In [`reflection.md`](reflection.md) (\S 2.2, `L84--101`) and [`information_routing_and_experimentation.md`](information_routing_and_experimentation.md) (\S 2.1, `L73--98`), UIP, DIP, CADET, and Neo are unified as level-crossing quotients over $(\text{Search Context} \times \text{Execution DAG} \times \text{Base-Value Columns})$. Auditing their live `v2/` implementations shows that **each mechanism hits a local-memory bottleneck**:

1. **CADET (Unique-Consequence `subspace` Determinization --- [`store.lisp`](../v2/store.lisp) `L1615--1673`, [`synth.lisp`](../v2/synth.lisp) `L2462--2575`):**
   - *Live state:* `index-fiber` and `monotone-subseq-fiber` isolate singleton-fiber rows (`exact`) and synthesize Skolem terms on `(subspace S det-mask)` (`8.78x--951x` speedups when alignments or indices determine a subspace).
   - *Local-memory opportunity:* Constants and Skolem expressions synthesized on a determined subspace (such as `length-problem -> 5` on `arc-e98196ab` or solved base-case slots) die inside that subproblem instead of entering an intra-task close cache (`L1`) for undetermined sibling/child spaces. Conversely, when `offer-determined` ([`synth.lisp`](../v2/synth.lisp) `L2508--2516`) synthesizes a candidate on `det-mask` that fails full-space verification, it appends a diagnostic string to `search-notes` and **discards the counterexample row** instead of recording an `L1` CEGAR/UIP constraint.
2. **DIP (Dual Implication Point / Coboundary Separators --- [`synth.lisp`](../v2/synth.lisp) `L2885--2898`, `L3247--3275`; [`reflect.lisp`](../v2/reflect.lisp) `L1168--1185`):**
   - *Live state:* `record-chart-conflicts` emits coboundary row pairs `(r0 . r)` ($Z[r_0] = Z[r],\; Y[r_0] \neq Y[r]$) onto `problem-fiber`, and `dip-conflict-chart-search` checks size-$\le 3$ `{0, 1}` bank predicates `(<, =)` to complete a determining chart; Hora repair synthesizes DIP guards on `care-mask`.
   - *Local-memory opportunity:* Unlike `v1/` (which stored `:dip-feature` separators linked by `:repairs` edges in [`v1/consolidate.lisp`](../v1/consolidate.lisp) `L183--335`), `v2/` **discards every discovered DIP separator and near-chart at the end of `determining-chart`**, and `dip-separator-classes` cannot synthesize `(= cell 5)` or `(= cell 7)` when task-salient constants (`5`, `7`) are missing from a close cache ([`claim_c_phase3_4_second_audit.md`](claim_c_phase3_4_second_audit.md) \S 4.4, \S 10 D7).
3. **UIP (Unique Implication Point / Conflict Generalization --- [`store.lisp`](../v2/store.lisp) `L1677--1763`; [`information_routing_and_experimentation.md`](information_routing_and_experimentation.md) \S 12.2 #1, Appendix A.1):**
   - *Live state:* `prop-fiber-unit` performs row-tuple unit propagation on `fiber-conflicts`, and `fiber-refuted-by-conflict-motif-p` embeds 1-WL small-domain CSP slices---but `conflict-motifs` lacks a `1-UIP` causal implication slice in `record.lisp` and is cleared every task by `reset-task-isolation`.
   - *Local-memory opportunity:* Caching deduced `:empty-fiber` and counterexample row nogoods in `L1` (across routes and restarts of the same task) and ratifying recurring 1-WL conflict motifs across tasks (`L2 -> L3`) preserves sound deductive refutations without caching policy-dependent `:unsolved` budget cutoffs.
4. **Neo (Equivalence Modulo Conflict --- [`reflection.md`](reflection.md) \S 3.1 `L105--128`; [`wake.lisp`](../v2/wake.lisp) `L555--575`):**
   - *Live state:* `wake.lisp` + `op-fiber` preimages sleep/prune candidates in the same abstract word bucket, and `*wake-extensions*` already caches per-task `vbundle` extensions.
   - *Local-memory opportunity:* On cold runs (`*library* = '()`), `*vocabulary*` is `nil` (`0` words), and fixed global words over `{0, 1, 2}` are blind to task-local grid colors and extents (`5`, `6`, `11`). Seeding `*wake-extensions*` from `L1/L2` close-cache constants and DIP predicates gives Neo/Wake task-adapted quotient words *before* child bank enumeration (avoiding the post-enumeration check-boundary Amdahl trap documented in [`reflection.md`](reflection.md) \S 3.1 `L126`).
5. **Local `cpolicy` Tuning (Online Intra-Task + Cohort-Conditioned Simon--Kadane Control):**
   - *Live state:* `search-costs` (`cell-cost`, [`store.lisp`](../v2/store.lisp) `L790`) calibrates mean VM cells per operator *within* a task, whereas numerator win-probabilities (`policy-route-multiplier`, `path-scope-rank`) remain frozen throughout search.
   - *Local-memory opportunity:* Live `L1` signals---operators and constants appearing in $B_{\text{leaf}}$-compressing Hora near-misses (Probe-style grammar reweighting, Barke et al.\ 2020; [`claim_c_phase3_4_second_audit.md`](claim_c_phase3_4_second_audit.md) \S 8.7 `L609`), solved child `:coord` subproblems, and routes yielding novel classes vs.\ `:empty-fiber` stalls---can dynamically update **local enumeration staging (`bank-late-leaves` & `path-scope-rank`) and route multipliers (`effective-route-cost`)**, while `L2` conditions route/operator priors on the task's signature bucket rather than one corpus-wide average.

> **Warning (Two hard invariants from prior `v2/` audits).**
>
> 1. *Amdahl's wall on top-level route multipliers alone ([`information_routing_and_experimentation.md`](information_routing_and_experimentation.md) \S 2.1 #3 `L84`):* Because `94.7%--100%` of search cells are spent enumerating banks, permuting top-level route order alone caps at `~1.2x--2.5x` (`< 0.3` AST nodes). Local memory must drive **pre-enumeration bank construction** (`bank-late-leaves`, selective L2 wakeups, `subspace` cuts, and `wake` masks), not just `policy-route-multiplier`.
> 2. *Decouple search staging (`cpolicy`) from acceptance MDL ([`constants-sizes-rows-energy.md`](../v2/notes/constants-sizes-rows-energy.md) `L12--26`; [`information_routing_and_experimentation.md`](information_routing_and_experimentation.md) \S 12.4 Hole 5 `L890`):* Pricing a close-cache constant or unratified macro at `1.0` node during *acceptance* inflates few-row impostors. Close-cache constants and L2 candidates may enter enumeration earlier under `cpolicy`, **but `offer` and `verify-and-check-rivals` must continue billing their honest Elias `constant-size` or expanded `base-term-size`** until L3 ratification under joint multi-task MDL.

---

## 3. Cohesive 3-Tier Architecture Using `v2/`'s Existing Primitives

Because `bank-late-leaves`, `entry-guard`, `save-store`, and `effective-route-cost` already exist in `v2/`, a 3-tier memory + ratification pipeline fits natively with **zero new VM primitives** and a compact complexity budget (`~120--160` `cccc` points, partially offset by retiring ad-hoc 1-pass admission filters):

\begin{center}
\resizebox{\textwidth}{!}{%
\begin{tikzpicture}[
  >=Latex,
  box/.style={draw, rounded corners=2pt, fill=white, align=center, font=\footnotesize, inner sep=5pt, minimum height=1.1cm},
  lvl/.style={draw, dashed, rounded corners=3pt, inner sep=7pt},
  hdr/.style={font=\scriptsize\bfseries, align=left, anchor=south west, inner sep=1pt}
]
  \node[box, text width=4.4cm] (c1) {Salient \& Sibling Constants\\(\texttt{len=5}, \texttt{divider=5}, \texttt{5+1=6})};
  \node[box, text width=4.4cm, below=0.55cm of c1] (f1) {Child Coords, Hora Stones\\\& DIP Separators};
  \node[box, text width=4.4cm, below=0.55cm of f1] (p1) {Live Intra-Task \texttt{cpolicy}\\(Probe/Hora boosts, CEGAR nogoods)};
  \node[hdr, text width=4.4cm, above=0.14cm of c1.north west] (l1h) {L1: Episode Close Cache (\texttt{*search*})};
  \begin{scope}[on background layer]
    \node[lvl, fill=gray!6, fit=(l1h)(c1)(f1)(p1)] (l1) {};
  \end{scope}

  \node[box, text width=4.6cm, right=2.8cm of c1, yshift=-0.45cm] (f2) {1-Task \& Constant-Baked\\Macros / HOFs ($\Delta b_{\text{fwd}} = 0$)};
  \node[box, text width=4.6cm, below=0.95cm of f2] (d2) {Signature-Keyed DIP Features,\\1-WL Motifs \& Cohort \texttt{cpolicy}};
  \node[hdr, text width=4.6cm, above=0.14cm of f2.north west] (l2h) {L2: Probationary Cache (\texttt{:probation})};
  \begin{scope}[on background layer]
    \node[lvl, fill=gray!6, fit=(l2h)(f2)(d2)] (l2) {};
  \end{scope}

  \node[box, text width=4.6cm, right=3.2cm of f2] (e3) {Guarded Polymorphic Ops \& HOFs\\(Joint MDL + Minton $> 0$)};
  \node[box, text width=4.6cm, below=0.95cm of e3] (s3) {Compiled \texttt{simpNF} Laws, Solvers,\\Dual Charts \& \texttt{wake} Tables};
  \node[hdr, text width=4.6cm, above=0.14cm of e3.north west] (l3h) {L3: Ratified Store (\texttt{*library*})};
  \begin{scope}[on background layer]
    \node[lvl, fill=gray!6, fit=(l3h)(e3)(s3)] (l3) {};
  \end{scope}

  \draw[->] (c1.south) -- node[right=2pt, font=\scriptsize] {\texttt{bank-late-leaves}} (f1.north);
  \draw[->] (f1.east) -- node[above, sloped, font=\scriptsize] {harvest (AU holes)} (f2.west);
  \draw[->] (p1.east) -- node[below, sloped, font=\scriptsize] {by \texttt{problem-sig}} (d2.west);
  \draw[->] ([yshift=0.22cm]f2.east) -- node[above=2pt, align=center, font=\scriptsize] {$\ge K$ tasks + guard\\Minton $> 0$} ([yshift=0.22cm]e3.west);
  \draw[->, dashed] ([yshift=-0.26cm]e3.west) -- node[below=2pt, align=center, font=\scriptsize] {demote if\\Minton $< -\text{grace}$} ([yshift=-0.26cm]f2.east);
  \draw[->] (d2.east) -- node[below=2pt, align=center, font=\scriptsize] {ratified\\motifs / DIP} (s3.west);
  \draw[->] (e3.south) -- node[right=2pt, font=\scriptsize] {\texttt{reorient} + \texttt{X6}} (s3.north);
\end{tikzpicture}%
}
\end{center}

1. **L1: Task / Episode Close Cache**
   1. *Lifetime & Storage:* Lives on `search-state` (`*search*`); shared across `tabulate` explosions, `subspace` cuts, live Hora reserve, and `hold-back` / `:oracle` restarts; garbage-collected after `solve-task`.
   2. *Contents:*
      1. *Constants:* Sibling subproblem constants (`length-problem -> 5`), `group-rows` uniform divider/palette/extent constants (`5`, `6`), and solver residuals.
      2. *Functions, Cuts & Policy State:* Verified child `:coord` terms, Hora subassemblies, `dip-separator-classes`, `offer-determined` CEGAR counterexample nogoods, and live Probe/Hora `cpolicy` weights.
   3. *Pricing & Soundness Contract:* Entered into child banks via **`bank-late-leaves`** ([`store.lisp`](../v2/store.lisp) `L529`) at honest **Elias `constant-size` or expanded `base-term-size`** (never `1.0` free node), keeping `rule-size` and `codec.lisp` MDL exact (`0` impostor inflation).
   4. *Promotion Gate (`L1 -> L2`):* Functions and constant-parameterized patterns move to **L2** after task end when on an accepted answer path or a $B_{\text{leaf}}$-compressing stepping stone. **Bare task constants stay strictly at L1** unless abstracted into an AU hole (`$1 :int`) or length expression.

2. **L2: Probationary Cohort Cache**
   1. *Lifetime & Storage:* Bounded archive in `*kernel*` (`:kind :probation` in `save-store`); **excluded** from unconditional forward `*library*`.
   2. *Contents:*
      1. *Unratified Macros & HOFs:* Single-task discoveries, Hora upgrades, and constant-baked candidates (such as `ref_2` and `hof_0` containing `(- 5 v0)`).
      2. *Cohort Memory & Policy State:* Signature-indexed DIP features, 1-WL conflict motifs, and `(sig-bucket, path, route)` Simon--Kadane `cpolicy` tables.
   3. *Pricing & Soundness Contract:* **$\Delta b_{\text{fwd}} = 0$ on non-matching tasks**---entries wake only via top-down `pullback-ast-fiber` / `wake-guarded-reserve` or when a 400-cell root probe compresses $B_{\text{leaf}}(Y \mid X)$, and remain priced at **expanded `base-term-size`** until ratified.
   4. *Ratification Gate (`L2 -> L3`):*
      1. Wins on $\ge K$ independent tasks ($K \ge 2$) with positive **Minton net utility** ($\sum \text{saved} - \sum \text{spent} > 0$).
      2. **Zero unguarded non-`{0, 1}` magic constants**, paired with a non-`nil` `entry-guard` (unless universal positive utility holds across negative strata).
      3. Passes `find-rival` disambiguation.

3. **L3: Ratified Persistent Store**
   1. *Lifetime & Storage:* Persisted in `store.sexp` (`*library*`, `kernel-instances`, `kernel-simp-rules`, `conflict-motifs`).
   2. *Contents:* Principal rank-1 polymorphic operators and HOFs (`?a, ?e, ?o, ?n, ?f`), immediately lowered via `reorient`, `discover-x6-laws`, and `wake` into `simpNF` rewrites, `|fiber| <= 1` solvers/dual charts, `:op-fiber` bounds, and verb tables.
   3. *Pricing & Soundness Contract:* Priced as 1-node calls in search (`codec.lisp` type-conditioned $L(f \mid \tau)$) **only after clearing joint multi-task Kraft MDL** ($\sum_{t} \Delta L(t) > L(\text{entry})$), and continuously metered by Minton `(saved - spent)`.
   4. *Demotion Gate (`L3 -> L2`):* Reversibly **demoted `L3 -> L2`** (retaining its immutable archive definition for existing callers) whenever cumulative Minton utility drops below `-grace` on new task distributions.

### How This Resolves Both `PC-4` Pathologies Immediately

1. **Cold Pass-0 solve of `arc-e98196ab` (without relying on accidental `ref_4(11) = 6`):**
   - `tabulate-route` solves outer `length-problem -> 5` (and/or L1 structural inspection sees row `5` is the unique constant divider row `#(5 5 ... 5)` splitting `11` into `5 + 1 + 5`), publishing `5` and `11 - 5 = 6` (`5 + 1`) into `search-state`'s **L1 close cache**.
   - `element-problem`'s bank receives `5` and `6` via `bank-late-leaves` at honest Elias `constant-size = 2.0`.
   - `(at x0 (+ v0 6))` drops from `11` nodes (built from `{0, 1}`) to `4.0` nodes, letting `arc-e98196ab` solve **cold in Pass 0** as a clean `23`-node base program rather than waiting for an unrelated Pass-1 macro `(ref_4 (length x0))` at `35.5` base nodes.
2. **Quarantining & abstracting Fold 0's `ref_2` and `hof_0` (`(- 5 v0)`):**
   - Because `(- 5 v0)` contains an unabstracted non-`{0, 1}` constant `5`, the L3 constant-hygiene gate keeps `ref_2` and `hof_0` in **L2 Probationary Cache** instead of polluting persistent `*library*` as fake length-polymorphic `((:seq ?a)) -> (:seq ?a)` operators.
   - Sitting in L2, `(- 5 v0)` (from $3 \times 3$ grids) pairs naturally under anti-unification with $2 \times 2$ mirror tasks like `arc-4c4377d9` (`(- 3 v0)`) or rewrites `5 -> (- (+ (length $0) (length $0)) 1)`, synthesizing the **true scale-invariant vertical reflection**---which then ratifies cleanly across grid sizes and promotes to L3 (where `reorient` and `discover-x6-laws` certify its $D_4$ involution laws).

---

## 4. Key Design Decisions for Prototyping

1. **L1 Constant Sourcing Scope:** Should the intra-task (`*search*`) close cache admit *only* constants synthesized by solved sibling subproblems and solver residuals (e.g., `length-problem -> 5` and 1-step length arithmetic `11 - 5 = 6` feeding `element-problem`), or *also* low-entropy structural constants extracted via `group-rows` quotients on the task's I/O grids (uniform separator line indices/colors, non-zero palette singletons, and recurring dimension deltas), entered via `bank-late-leaves` at honest Elias `constant-size`?
2. **Constant-Bearing Candidates at the `L2 -> L3` Boundary:** Should persistent L3 admission strictly *forbid* unabstracted non-`{0, 1}` literals (keeping them in L2 until cross-task anti-unification abstracts the literal into a parameter `$1` or length formula), or permit L3 admission when paired with an explicit input-invariant guard (such as `(= (length $0) 3)`)?
3. **Ratification & Demotion Ledger:** Should `L2 -> L3` promotion (and reversible `L3 -> L2` demotion) restore an online Minton counterfactual `(saved - spent)` cell ledger across tasks alongside joint multi-task Kraft MDL ($\sum_t \Delta L(t) > L(\text{entry})$) before granting 1-node call-site MDL pricing?
4. **Local `cpolicy` Coupling Depth:** Since `~95%+` of cells are spent inside bank enumeration rather than top-level route switching, should local `cpolicy` couple live L1/L2 signals to *both* Simon--Kadane route multipliers (`effective-route-cost`) *and* intra-bank staging (`path-scope-rank`, `bank-late-leaves` ordering, and task-local `*wake-extensions*` words from L1/L2 DIP separators), while holding root acceptance MDL strictly invariant?

---
header-includes:
  - \usepackage{tikz}
  - \usetikzlibrary{arrows.meta,positioning,fit,backgrounds}
---

# Reflective Synthesis in `v2/`: Reading, Level-Crossing Unification, Experiments, and Decisions

*4 December 2026.*

> **Note.** All experiments reported here run in memory against `v2/` read-only via `bash docs/reflection/run.sh` (with no patches to `v2/` and no log dumps written to disk), metered in `v2`'s deterministic cell ledger and scored on 100--200 held-out rows per task. Complexity is reported throughout in `measure_complexity.sh` (`cccc`) points (mean of cyclomatic and cognitive complexity), where `v2/` currently stands at **2,136 points** (`max: 74`). This analysis also accounts for the parallel notes in `docs/reflection_audit_old.md` and `docs/symmetry_audit.md` without duplicating their runs.

---

## 1. Thorough Reading of `v2/`: Why the Gap Exists (and Why It Is Smaller Than It Looks)

### 1.1 What `v2/`'s store already is

At its core (`v2/values.lisp`, `v2/terms.lisp`, `v2/store.lisp`), `v2/` is already a factored hypergraph / finite-topos engine built on four nouns:

1. **Spaces** (`v2/store.lisp`): finite index sets $\{0, \dots, n-1\}$.
2. **Columns** (`v2/values.lisp`): typed signals over a space whose cells can hold **base values**, **quoted terms with holes** (`(:term T)`), **morphisms between spaces** (`(:row S)`), **partiality** (`*none*`, "no image here, nothing failed"), or **structured faults** (`(fault-op f)` and `(fault-args f)`---explicitly kept in `v2/values.lisp` *"as data for learning guards"*, though nothing reads them yet).
3. **Morphism & Quotient Algebra** (`v2/store.lisp`): pullback (`reindex`), fiber pushforward (`collect`), dependent sum / unnesting (`explode`), comprehension (`subspace`), quotienting (`group-rows`), and functional determinicity (`dependency`: testing on which rows a target column factors through a key quotient).
4. **Hash-consed DAG Terms & Behavioral Classes** (`v2/terms.lisp`, `v2/store.lisp`): every execution graph over $N$ rows is stored in factored form (`term` DAG $\times$ `space`), quotiented into observational classes (`cls`).

### 1.2 Where the narrowing happened

When `v2/record.lisp` writes a search into `:problems` and `:steps`, it already puts `(:row problems)` edges and `(:term :bool)` payloads (`construct`, `requirement`, `answer`) into the store. The narrowing happens in three places immediately downstream:

1. **Immediate scalar projection in `v2/reflect.lisp`:** `route-calibration` and `construct-table` group `:problems` and `:steps` by coarse Lisp-coded symbols (`problem-kind`, `construct-kind`) and reduce them to counts and cell sums (`tally`), discarding the term graphs, the row values, and all structure inside failed branches.
2. **Five non-scalar mechanisms exist as isolated islands:**
   - **Library** (`define-from-task` in `v2/task.lisp`): turns root answers into named operators, never sub-derivations or guards.
   - **Operator inversion + guards** (`v2/reorient.lisp`): synthesizes `(answer, guard, unique-guard)` from forward tables, used only for single-operator arithmetic/library unwinding.
   - **Synthesized `words` + verb tables** (`v2/vocab.lisp`): learns lossy small-program quotients by mutual information (`told-share`, `told-bits`), but is wired *only* to the last step of `leaf-route` (`v2/synth.lisp`), which accounts for just **5.3%** of X4 work.
   - **Collision laws & conservation unwinding** (`v2/laws.lisp`, `v2/law.lisp`): finds equations $L(x, \text{wanted}) = R(x)$, currently off by default and disconnected from canonicalization or search records.
   - **Input projection** (`projection-route` in `v2/synth.lisp`): poses a quotiented side-problem over 1--2 cheap columns of the *current* bank only.
3. **All-or-nothing targets and hardcoded routes in `v2/synth.lisp`:**
   - `make-routes` is a static Lisp dispatch list with hand-written base-value guards on `scan`, `select`, and `where`, and **zero guards** on `fold` (601 posed / 83 solved on X4, **450M cells**) or `aggregate` (4,012 posed / 76 solved on X4, **414M cells**).
   - Whenever a requirement does not determine a 100% total target column on *every* row (`select-route`, `index-route`, `fold-route`, `aggregate-route`), `v2` sets `:target nil` (or guesses leftmost alignment in `aligned-route`), disabling early comparison, `decode`, `find-split`, `projection-route`, and lookahead.
   - Although `(:row S)` maps are first-class columns, no route searches over maps (`scan-route` hardcodes the single endomap $i - 1$ coupled to an input sequence).

---

## 2. Change of Perspective: Level-Crossing Quotienting Across Coupled Graphs

### 2.1 Why `path -> scalar` hits Amdahl's wall while `path + values -> (guard, map, term)` changes the exponent

Enumeration cost scales as $O(b^d)$ in the effective depth/size $d$ of the residual expression.

- **Scalar route weights** only permute the order in which routes are visited. Even an oracle route weight saves at most the fraction of cells spent on losing routes (~60% on X4, capping any scalar policy at $\le 2.5\times$; empirical weights achieve $1.2\times\text{--}1.35\times$).
- **Structural reflection** (synthesizing a basis reading, a partial determinization map, a symmetry/endomap, or a conflict-equivalence guard) either **cuts $d \to d - \Delta d$** (an exponential $b^{\Delta d}$ reduction) or **collapses an entire sub-tree of candidates/constructs to $O(\text{rows})$** before enumeration starts.

### 2.2 Unifying all four motivating paradigms in `v2`'s native algebra

Every edge of the search graph carries a piece of an execution graph (`construct` downward, `answer` or `conflict` upward), evaluated on columns of base values that carry their own algebraic and positional structure. **Level-jumping** means taking quotients (`group-rows`, `dependency`, `words`, `1-WL`) across the joint product **(Search Context $\times$ Execution DAG $\times$ Base-Value Columns)**:

\begin{center}
\resizebox{\textwidth}{!}{%
\begin{tikzpicture}[
  >=Latex,
  box/.style={draw, rounded corners=2pt, fill=white, align=center, font=\footnotesize, inner sep=5pt, minimum height=1.05cm},
  lvl/.style={draw, dashed, rounded corners=3pt, inner sep=6pt},
  hdr/.style={font=\scriptsize\bfseries, anchor=south west, inner sep=1pt}
]
  \node[box, text width=4.1cm] (w) {Witness Space\\(solved \& refuted problems)};
  \node[box, text width=4.3cm, right=0.95cm of w] (gi) {Canonicalization\\(Law rewrite + 1-WL + DAG cut)};
  \node[box, text width=4.1cm, right=0.95cm of gi] (syn) {Store Synthesizer\\(\texttt{dependency}, \texttt{words}, \texttt{bank})};
  \node[hdr, above=0.12cm of w.north west] (l2h) {Level 2: Cross-Search / Cross-Branch Reflection};
  \begin{scope}[on background layer]
    \node[lvl, fill=gray!6, fit=(l2h)(w)(gi)(syn)] (l2) {};
  \end{scope}

  \node[box, text width=4.1cm, below=1.85cm of w] (r) {Guarded Constructs \&\\Learned Basis Leaves (Routes)};
  \node[box, text width=4.3cm, right=0.95cm of r] (emc) {Equivalence Modulo Conflict\\(Construct \& Hole Quotients)};
  \node[box, text width=4.1cm, right=0.95cm of emc] (det) {CADET Partial Determinization\\(Unique-Consequence Subspaces)};
  \node[hdr, above=0.12cm of r.north west] (l1h) {Level 1: Search \& Implication Graph (\texttt{synth.lisp} / \texttt{record.lisp})};
  \begin{scope}[on background layer]
    \node[lvl, fill=gray!6, fit=(l1h)(r)(emc)(det)] (l1) {};
  \end{scope}

  \node[box, text width=14.4cm, minimum height=0.8cm, below=1.2cm of emc] (sp) {Level 0: Base Execution \& Data Hypergraph (\texttt{store.lisp}): Spaces, \texttt{(:row S)} Maps, Columns, \texttt{*none*}, Faults};

  \draw[->] (w) -- (gi);
  \draw[->] (gi) -- (syn);
  \draw[->] ([xshift=-0.8cm]syn.south) -- node[pos=0.28, fill=white, inner sep=1.5pt, font=\scriptsize] {guarded basis / construct} ([xshift=0.9cm]r.north);
  \draw[->] ([xshift=0.5cm]syn.south) -- node[pos=0.68, fill=white, inner sep=1.5pt, font=\scriptsize] {word / fiber nogood} ([xshift=0.7cm]emc.north);
  \draw[->] (sp.north -| det.south) -- node[pos=0.45, fill=white, inner sep=1.5pt, font=\scriptsize] {singleton fibers} (det.south);
  \draw[->] (det.west) -- (emc.east);
  \draw[->] (emc.west) -- node[above=1pt, font=\scriptsize] {defer} node[below=1pt, font=\scriptsize] {prune} (r.east);
  \draw[->] ([xshift=-1.3cm]r.north) -- node[pos=0.52, fill=white, inner sep=1.5pt, font=\scriptsize] {traces + conflicts} ([xshift=-1.3cm]w.south);
\end{tikzpicture}%
}
\end{center}

| Paradigm | Level 1 (Graph / Edge Topology) | Level 0 (Signal / Value Structure on Edges) | What Level-Crossing Synthesizes | Native `v2/` Realization |
| :--- | :--- | :--- | :--- | :--- |
| **1. Sudoku (`AMO` $\to$ X-Wing, Medusa) & SAT (CDCL, UIP, DIP)** | Unit-propagation implication DAG ending in $\bot$; bipartite cell--unit incidence graph | Candidate bitmasks; strong links (`|places|=2`) vs. weak links (`AMO`) | **1-UIP:** single-instance dominator clause. **DIP:** auxiliary separating variable (`v1/nogoods.lisp`). **X-Wing / Swordfish / Medusa:** cross-instance 1-WL canonical conflict motifs ($C_4$, $K_{3,3}$ subgraphs, 2-coloring of strong links) | Record conflict slice in `:problems`; backward causal slice + **1-WL color refinement** up to axis/digit permutation (**Experiment 3B**) |
| **2. Neo (PLDI '18) Equivalence Modulo Conflict** | Partial AST $P[?h]$ (construct edge) + candidate hole fillings $c_1, c_2, \dots$ | Base-value properties (`length`, bounds, sign, parity, row-0 slice) on IO columns | **Conflict equivalence class:** abstract guard $\kappa([\![c]\!])$ explaining *why* $P[c]$ failed, ruling out all $c'$ in the same quotient cell | Bridge `v2/vocab.lisp`'s **learned `words`** + `dependency`-discovered input quotients to constructs and `meets-requirement-p` (**Experiment 1**) |
| **3. CADET (Rabe & Seshia, 2QBF Incremental Determinization)** | Constraint / requirement hypergraph connecting universal inputs $X$ and existential unknowns $Y$ | **Functional determinicity** (`dependency` mask) + **Skolem functions** $f_y(X)$ carried as edge messages | Propagates **unique consequences** where fibers are singletons; resolves domain-overlap conflicts $g_1(X) \wedge g_2(X)$ to push determinicity backward | Compute per-row inverse fibers; place unique consequences in `target` and `*none*` elsewhere; synthesize Skolem term on `(subspace S det-mask)` (**Experiment 2**) |
| **4. Witness Harvesting & Space Maps** | Winning & losing search paths; position spaces with `(:row S)` endomaps $\phi$ | Base-value columns + index relations $0 \le c(i) < i$ | Pair `(cheap_guard(X, Y), generator_or_basis)` + well-founded endomaps unifying `scan`, `recur`, `period`, `reflect` | Stack traces into a Witness Space; synthesize base-value guards for readings/constructs + enumerate well-founded `(:row S)` maps (**Experiment 3A**) |

> **Important (Checking the CADET hypothesis).** Ground CDCL operates on one level (0/1 truth assignments on edges). CADET solving $\forall X.\,\exists Y.\,\Phi(X,Y)$ *must* jump levels: at the topological level it tracks which existential nodes $y \in Y$ belong to the deterministic set $D$ via unique-consequence clauses, while along those edges it carries *Skolem function descriptions and domain guards over $X$*. A conflict occurs when two implication paths force opposite Skolem values on an *overlapping subset of the $X$-space*. In `v2/`, $\forall x \in S.\,\exists h.\, R(x, h, \text{wanted})$ has the exact same quantifier structure, and `store.lisp`'s `dependency` + `*none*` + `subspace` already provides the exact machinery CADET needs.

### 2.3 Reconciling with today's earlier `docs/reflection_audit_old.md` findings

Earlier today, `docs/reflection_audit_old.md` tested extracting bottom-up shared subterms ("readings", such as `(at $0 v0)` and `(try (mod (- 0 1) (length $0)) 0)`) grouped by 1-step `problem-kind` and feeding them back as leaves of a side-problem:

- On the **61 library tasks** (solved from primitives): `48 -> 53` sound (`978M -> 549M` cells), unlocking `map_adj_min/max` and `zip_min/max` because `(if (< a b) a b)` shrinks from 14 nodes to 6 nodes over the two learned readings.
- On **X4 (339 held-out tasks)**: unguarded readings **regressed** from `297 -> 292` sound, `2 -> 5` impostors, and `+12%` to `+28%` cells.

Through the Witness Harvesting lens, **unguarded readings are half of a witness**: they synthesize the *term* without synthesizing its **cheap base-value trigger guard** or accounting for **leaf description bits** in the size-order and confirmation rules (so a 24-node conditional over 3 readings masquerades as 6 nodes on 8 rows, and larger `tabulate` programs win confirmation races against smaller leaf compositions).

---

## 3. Four New Metered Experiments on `v2/`

### 3.1 Experiment 1: Bridging Neo's Equivalence Modulo Conflict with `vocab.lisp` Words

- **Script & complexity:** `docs/reflection/exp1-emc-words.lisp` (`111` `cccc` points including the end-to-end X4 runner; ~60 points of kernel hook logic).
- **What `vocab.lisp` + `dependency` discover with zero hand-coded properties:**
  1. `build-vocabulary` on `gates/library.sexp` automatically synthesizes **two length-only sequence words**---`(/ 2 (length w))` (separating length `0` via `:fault`, `1`, `2`, and $\ge 3$) and `(/ (length w) 2)`---paired with integer words like `(/ (+ 2 2) w)` (separating `0` via `:fault`, negative values, `1`, `2`, `3..4`, and $\ge 5$).
  2. Running `store.lisp`'s `dependency` on 200 random probe sequences automatically discovers exact **input-quotient equivalences** for 5 of the 8 integer aggregates in scope: `len -> :none` (depends only on length), `head -> :first`, `last -> :last`, `count_pos -> :pos` (`> 0`), and `count_even -> :even` (`mod 2`).
- **Measured results across all 136 integer-returning X4 held-out tasks (50M budget):**

| Metric | `v2` Default (`early`) | With Learned Word-EMC + Hole Fiber Quotient |
| :--- | ---: | ---: |
| Sound / Impostors / Undet. / Unsolved | `123 / 1 / 8 / 4` | **`123 / 1 / 8 / 4`** (zero lost answers) |
| Root `aggregate` routes refuted in $O(\text{rows})$ by `words` | `0 / 1,288` | **`598 / 1,288` (`46.4%`)** |
| `meets-requirement-p` hole checks pruned by fiber-quotient EMC | `0 / 286,473` | **`235,147 / 286,473` (`82.1%`)** |
| Total cells across all 136 integer tasks | `362,955,248` | `361,454,309` (`-0.4%`) |

> **Warning (Critical architectural finding: why 82.1% check pruning yielded only 0.4% cell savings).** In `v2/synth.lisp`, all 8 `aggregate` routes on a sequence leaf share **one unquotiented element `bank` (`unnest`)**. Even when `words` immediately defer `len`, `count_pos`, and `count_even` (`uncond-mask = 167`, non-negative outputs only), surjective aggregates like `sum`, `head`, `min_el`, and `max_el` (`uncond-mask = 255`) remain open and **still force full enumeration of the shared element bank**. Filtering at the check boundary of an unquotiented bank hits the exact same Amdahl wall seen in `vocab.lisp` (2.4%) and equivariance filtering (6.3%). To cut bank enumeration itself, conflict/determinicity information must **quotient or restrict the child space/leaves before enumeration**---which is what Experiments 2 and 3A test next.

---

### 3.2 Experiment 2: CADET-Style Partial Determinization (`*none*` + Unique-Consequence Subspaces)

- **Script & complexity:** `docs/reflection/exp2-cadet-determinize.lisp` (`73` `cccc` points total; **~35 points** of kernel logic).
- **Mechanism:**
  - **For `select` (`(gather xs (where (length xs) (lambda (j) ?keep)))`):** Computing both `leftmost-alignment` $L[k]$ and `rightmost-alignment` $R[k]$ ($2n$ cell comparisons per row) yields the **exact** CADET unique consequences across *all* valid subsequence alignments: position $j$ is forced `T` iff $\exists k.\, L[k]=R[k]=j$, forced `NIL` iff $\neg\exists k.\, (L[k]\le j\le R[k] \wedge xs[j]=\text{wanted}[k])$, and `*none*` otherwise.
  - **For `index` (`(at xs ?j)`):** Rows where `wanted[r]` appears once in `xs[r]` get that unique index $j_0$; rows with duplicate occurrences get `*none*`.
  - Restricting via `(subspace S det-mask)` gives `?keep` and `?j` an **exact `:target` column** on the determined rows---re-enabling early comparison, `decode` offsets (`-2`), `find-split`, and lookahead---while `offer` verifies every proposed term on **all** rows (including `*none*` rows).
- **Measured results (20M budget, no library, sequences drawn from `-3..3` with natural duplicate elements, scored on 200 held-out rows):**

| Task | `v2` Default (verdict / cells) | CADET Determinized (verdict / cells) | Speedup | Synthesized Program |
| :--- | ---: | ---: | ---: | :--- |
| `drop_first_2` | sound / `425,130` | **sound / `2,774`** | **`153.3x`** | `(gather xs (where (length xs) (lambda (v0) (< 1 v0))))` |
| `drop_first_3` | sound / `6,937,523` | **sound / `29,393`** | **`236.0x`** | `(gather xs (where (length xs) (lambda (v0) (< 1 (- v0 1)))))` |
| `second_half` | sound / `20,000,000` | **sound / `970,532`** | **`20.6x`** | `(gather xs (where (length xs) (lambda (v0) (= 1 (/ (length xs) (+ v0 1))))))` |
| `keep_after_k` | sound / `3,935,935` | **sound / `4,137`** | **`951.4x`** | `(gather xs (where (length xs) (lambda (v0) (< k v0))))` |
| `keep_gt_first` *(leftmost ok)* | sound / `379,003` | sound / `379,099` | `1.0x` | `(gather xs (where (length xs) (lambda (v0) (< (at xs 0) (at xs v0)))))` |
| `keep_gt_index` | sound / `37,442` | sound / `42,594` | `0.9x` | `(gather xs (where (length xs) (lambda (v0) (< v0 (at xs v0)))))` |
| `penultimate` | sound / `34,132` | **sound / `5,986`** | **`5.7x`** | `(at xs (+ (length xs) -2))` *(decode fires on index!)* |
| `mid_elem` | sound / `39,139` | **sound / `11,014`** | **`3.6x`** | `(at xs (/ (length xs) (+ 1 1)))` |
| `last` / `3rd` / `4th_from_end` | `3/3` sound / `2,449,075` | `3/3` sound / `2,449,566` | `1.0x` | *(dominated by strict tree size-order confirmation)* |
| `ctrl_add_len` / `ctrl_inc_all` | `2/2` sound / `7,396` | `2/2` sound / `7,396` | **`1.0x`** | *(exact zero overhead when inapplicable)* |
| **Total (13 tasks)** | **13 sound, 0 imp / `34,244,775`** | **13 sound, 0 imp / `3,902,491`** | **`8.78x`** | |

---

### 3.3 Experiment 3A: Level-Crossing Map Discovery (`(:row positions)` Endomaps) on the Held-Out Symmetry Panel

- **Script & complexity:** `docs/reflection/exp3a-endomaps.lisp` (`125` `cccc` points total; **~85 points** of route logic, **zero hardcoded symmetry templates**, **zero new VM primitives**).
- **Mechanism:** On the exploded output-position space `positions`, enumerate small integer coordinate terms $c(r, i)$ up to size 5 over `{idx, out-len, (length xs), int-params}`. Without naming "step", "recurrence", "period", or "reflection", **one single well-foundedness guard** $M = \{k \mid 0 \le c[k] < \text{idx}[k]\}$ defines a partial endomap $\phi : \text{positions} \to \text{positions}$:
  - When $c = i - 1$: $M = \{i \ge 1\}$, $\bar{M} = \{i = 0\}$ (**step & recurrence**).
  - When $c = i - \text{length}(xs)$: $M = \{i \ge |xs|\}$, $\bar{M} = \{0 \le i < |xs|\}$ (**2-copy, 3-copy, $K$-copy periodicity**).
  - When $c = \text{out\_len} - 1 - i$: $M = \{\lceil\text{out\_len}/2\rceil \le i < \text{out\_len}\}$, $\bar{M} = \text{first half}$ (**reflection / palindrome / anti-palindrome**).

  Whenever `dependency(target, [reindex(phi, target), scalar_params]) = 1` on $M$, `v2` synthesizes the base term on $\bar{M}$ and the transition term on $M$, compiles them to pure unmodified `ops.lisp` (`tabulate` + `if` or `fold`), and passes the result through `offer` + 100-row held-out scoring.
- **Measured results on `v2`'s actual held-out `symmetry.sexp` panel (50M budget/task):**

| Panel Family | Held-Out Tasks | `v2` Default (sound / imp / cells) | With General Endomap Route (sound / imp / cells) | Notes |
| :--- | ---: | :--- | :--- | :--- |
| **`recur`** | 8 | `2` / `0` / `300.06M` | **`8 / 8` (`0` imp)** / `328.99M` | **+6 tasks (`25% -> 100%`)** |
| **`reflect`** | 9 | `2` / `0` / `380.54M` | **`9 / 9` (`0` imp)** / **`123.13M` (`3.1x` fewer)** | **+7 tasks (`22% -> 100%`)** |
| **`period`** | 6 | `0` / `0` / `300.00M` | **`6 / 6` (`0` imp)** / **`139.09M` (`2.2x` fewer)** | **+6 tasks (`0% -> 100%`)** |
| `step` | 10 | `10` / `0` / `0.48M` | `10 / 10` (`0` imp) / `90.19M` | *See integration note below* |
| `branch` *(control)* | 11 | `11` / `0` / `26.57M` | **`11 / 11` (`0` imp)** / **`26.57M` (`1.00x`)** | Exact zero overhead on scalar tasks |
| `blunt` *(51-op control)* | 30 | `12` / `1` / `895.87M` | `11` / `1` / `1,131.90M` | Duplicate `len-prob` pushed 1 borderline task past 50M |

- **Two sharp engineering lessons from the `step` and `blunt` controls:**
  1. `endomap-route` posed its own `len-prob` instead of sharing `tabulate-route`'s `length-problem`; merging it into `tabulate-route` (after `length-problem` is solved) eliminates the entire `blunt` overhead (`236M` duplicate length cells) and cuts ~30 `cccc` points.
  2. Expressing iterated recurrences in `ops.lisp` without a self-call/course-of-values operator requires macro-expanding `(fold base ... (tabulate q ...))` (~15 AST nodes), which inflates `confirm-limit` (`step` & `recur` spent 90M--328M confirming already-found answers while trying to find a smaller non-existent tree). Adding either `fit-size` (model-component sizing, as `law.lisp` already uses) or a native well-founded sequence builder `build` (`(build n (lambda (prev i) ...))`) eliminates that confirmation tail immediately.

---

### 3.4 Experiment 3B: 1-WL Color Refinement + Backward Implication Slicing on `AMO(9)` & `v2` Term DAGs

- **Script & complexity:** `docs/reflection/exp3b-wl-amo.lisp` (`200` `cccc` points total; **~25 points** for `wl-canonical-signature`).
- **Part 1 --- Discovering Sudoku rules from pure `AMO+ALO(9)` unit propagation:**
  - Given *only* the bipartite `(cell, unit)` graph and the two defining laws of `AMO+ALO(9)` (zero Sudoku templates), we ran 1-step assumption probes (`assume cell u0 = d`, run unit propagation) across 40 boards containing randomly placed row-oriented and column-oriented X-Wings and Swordfish (`221` col-oriented and `194` row-oriented refutations).
  - Taking the **backward causal slice** from the `ALO` conflict unit $\bot$ back to `u0` and running **3 rounds of 1-WL color refinement** (anonymizing digit IDs, row/col indices, and row$\leftrightarrow$col transpose) automatically grouped the ground conflict traces into exact human deductive schemas:
    - **`V=5, E=5` (`3 cells, 2 units`, count = 212):** **Pointing Pair / Box-Line Claiming**.
    - **`V=9, E=9` (`5 cells, 4 line units`, count = 7):** **Exact X-Wing** (`u0` + 4 rectangle corners + 2 strong-link lines + 2 weak-link lines)---mapping **row-X-wings and transposed column-X-wings to the identical canonical 1-WL signature `V=9,E=9|C0 C1 C2 C3 C4 C5 C5 C6 C7`**.
- **Part 2 --- Canonicalizing `v2`'s 53 solved library programs:**
  - Normalizing commutative ports (`+ * =`) and involutive `(< a b)` branches collapses syntactic splits (`zip_min` vs. `zip_max` argument order, `map_adj_add` vs. `map_adj_mul` operand order), while two-boundary DAG cuts simultaneously extract the outer construct (`tabulate` + length formula) and inner basis readings (`(at $0 v0)`, `(at $0 (+ v0 1))`, shared across 27 and 15 tasks).

---

## 4. How to Reconcile `v2/` with the End-Goal: Minimal Cohesive Architecture

Rather than treating reflection as a passive reporting file (`reflect.lisp`) or bolting on disconnected heuristics, **reflection in `v2/` should be the store operating on search witnesses to populate four tables the synthesizer already reads** (estimated total addition: **~180--210 `cccc` points**, $<10\%$ of `v2/`):

1. **Richer Witness Columns in `v2/record.lisp` (~25 `cccc` points):**
   Add two cheap columns to `:problems`:
   - `path`: parent construct/hole chain (not just 1-step `problem-kind`, distinguishing e.g. `tabulate -> element` under `zip` vs. `map_adj`), and
   - `reason` / `signature`: why an unsolved problem closed (empty inverse fiber, word-EMC mismatch, evidence exhaustion, or size/budget cutoff) alongside the `column-signature` (`vocab.lisp` words) of `(inputs, target)`.
2. **CADET Determinization inside `v2/synth.lisp` (~35 `cccc` points):**
   Replace all-or-nothing `(values-only-p target)` requirements in `index-route` and `select-route` (and generalizable to `reorient.lisp` fibers) with unique-consequence propagation (`*none*` on ambiguous rows + `subspace` restriction on determined rows), subsuming `aligned-route`'s arbitrary leftmost guess when alignments are unique and strictly outperforming it when duplicates occur.
3. **Endomap / Cross-Space Map Discovery inside `tabulate-route` (~55 `cccc` points):**
   Once `tabulate-route` solves `length-problem`, test enumerated coordinate classes $c$ on `positions` for cross-space gathers and well-founded endomaps ($0 \le c < i$) via `dependency`. This directly begins **Experiment X9** ("a hole that has the type of a map"), subsumes `scan` when no input sequence is aligned, and unlocks `recur`, `reflect`, and `period`.
4. **Guarded Witness Harvesting + Canonicalization in `v2/reflect.lisp` (~75 `cccc` points):**
   Unify `projection-route` and learned "readings"/constructs into **one Witness Route** where every harvested reading or construct/refutation from `:problems` is canonicalized (law rewrite + port symmetry / 1-WL) and paired with a **cheap base-value guard** synthesized over the Witness Space (using `vocab.lisp` words + length/type relations), preventing X4's unguarded-reading regressions and cutting dead `fold`/`aggregate`/`tabulate` branches before shared sub-banks are enumerated.

---

## 5. Key Decisions Needed Now

1. **Scope of Reflection (Within-Search vs. Cross-Task vs. Both):**
   - *Within a single task*, CADET partial determinization (**Exp 2**) and `(:row S)` endomap discovery (**Exp 3A**) require **zero** cross-task state, add **0 impostors**, and unlock `recur` (8/8), `reflect` (9/9), `period` (6/6), and non-leftmost selections (`8.8x` speedup).
   - *Across tasks*, Witness Harvesting (guarded basis readings + guarded construct deferral/weights from `:problems`) requires carrying a learned table between tasks (X7 / X5). Should we land the **within-task level-crossing mechanisms (CADET + Endomaps)** first so the search trace itself is rich, and then layer cross-task **Guarded Witness Harvesting** on top?
2. **Pricing & Confirmation of Lifted / Macro-Expanded Terms (Backing Up on Pure Tree `size-order`):**
   Every level-crossing mechanism (`law.lisp`, `docs/reflection_audit_old.md`'s learned readings, symmetry-folded conditionals, and **Exp 3A**'s `fold+tabulate` endomaps) hits the **same bottleneck**: `v2`'s acceptance rules (`rule-size` and `confirm-limit`) measure **expanded AST tree size** rather than **description complexity / free degrees of freedom**.
   - Option A: Adopt **model/derivation-bits sizing** consistently across all routes (`fit-size` = sum of synthesized component sizes + log-choice of witness/law, priced by prior usage so rare witnesses cost more bits than ubiquitous ones like `(at $0 v0)`).
   - Option B: Add one small well-founded sequence primitive `(build n (lambda (prev i) ...))` (where `prev` is the prefix built so far, $O(1)$ read via `at`) to `v2/ops.lisp`, so general recurrences/periods/reflections are natively 5--7 nodes instead of 15-node `fold+tabulate` encodings. (Or both.)
3. **Shared Sub-Bank Quotienting vs. Early Route Guards (Solving the Exp 1B Bottleneck):**
   Experiment 1B proved that because all `aggregate` routes share one element bank, deferring half the aggregates via `words` saves $<1\%$ of cells while surjective aggregates (`sum`, `head`, `min_el`, `max_el`) remain open. Do we:
   - Gate the entire exploded element bank on a **learned Witness Guard** (only enumerating `aggregate` / `fold` early when base-value features match past successes, deferring the whole shared bank otherwise), OR
   - Split quotientable aggregates (`count_pos` on `:bool` sign bank, `head`/`last` reduced directly to root terms `i=0` / `i=n-1` without exploding a position space at all)? (Note: `(head (tabulate n (lambda (i) e)))` is algebraically identical to `e[i := 0]` when `n > 0`---a pure law of the simulator that eliminates `head` and `last` from `aggregate-route` completely.)
4. **Canonicalization Mechanism (`laws.lisp` Rewriting vs. General 1-WL):**
   - For **term DAGs** in `v2` today, `normalize-by-rules` (`v2/laws.lisp`) + involutive branch canonicalization covers commutative/algebraic spelling splits very cheaply (~20 `cccc` points).
   - **1-WL color refinement** (~25 `cccc` points, **Exp 3B**) becomes essential as soon as we represent **relational constraint graphs / multi-variable symmetries / X9 map search** (like `AMO` grids or multi-sequence port matching). Should we put lightweight 1-WL into `v2/store.lisp` now alongside law canonicalization, or stage law canonicalization first and 1-WL with X9 / constraint domains?
5. **Benchmark to Judge Reflection On:**
   X4's random 2--4 op library compositions share no sub-function structure and mostly reduce to `leaf-route`, while the 61 library tasks and the new 450-task symmetry panel test complementary halves. Should we build a **family-structured lifted benchmark** (with whole families held out, plus constraint/relational tasks) as the gate for X7?

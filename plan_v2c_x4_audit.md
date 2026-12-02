# Codebase Audit of `v2/` at Experiment X4

*Complete audit of the `v2/` topology--geometry kernel (`4,842` LOC across 16 core files; `40/40` tests and `38,779` checks passing) against `plan_v2c.md`, `plan_v2c_audit.md`, the `v1/` smuggling baseline, and the planning lineage (`prompt4.md`, `plan_v2.md`, `plan_v2b.md`). Includes the live working-tree revisions on disk (ranked multi-pass deferral and `window-blocks` in `v2/store.lisp` and `v2/synth.lisp`, `:int-score :bits` and optional integer `two-part-words` in `v2/vocab.lisp`, `v2/gates/results/x3.txt`, and `v2/gates/results/anatomy.txt`).*

---

## Executive Verdict

| Audit Dimension | Verdict | Bottom Line |
| :--- | :--- | :--- |
| **1. `vocab.lisp` Generality** | **Low (benchmark-coupled)** | Hardcoded to `(:seq :int)` and `:int`; produces **0 words** on any library lacking `seq -> seq` ops; relies on 5-node division/index-fault tricks (`(/ (+ w 2) w)`); wastes 581M cells (16--18 s) enumerating size-5 probes exhaustively just to keep 408 samples; omits transition counts, sequence two-part words, stratification, and multi-step/binary consumers. |
| **2. Complementarity vs. Goal Sagging** | **Both, and separable** | Quotient verb tables and residual/metric/synthesizer heuristics *are* mathematically complementary (`plan_v2c.md` §6.1--6.5, `plan_v2c_audit.md` §2.5), and agenda, derivation-space, and map-search pieces genuinely belong to **X5/X6/X7/X9**. **However, goals also visibly sagged inside Stages B--C:** `vocab.lisp` narrowed from an AFTA to a 1-step unary filter; `decode` and `correction-bits` regressed to integer-only `+`; acceptance regressed from Kraft-valid MDL to search-order rank; and `59.5%` of X4's cells are burned by an uncalibrated route scheduler rather than candidate enumeration. |
| **3. Gates X1, X2, X3, X4** | **X1 Soft Pass; X2 Weak Pass; X3 Strict FAIL; X4 FAIL** | **X1** misses $10\times$ like-for-like at 3-leaf and 4-leaf distributivity ($9.91\times$) and omits a memory-proportionality check. **X2** uses circular/tautological integer fuzzing ($P \Rightarrow P$) and ignores certification/fuzzing in its verdict. **X3** reaches `16/16` only by crediting a solvable task (`seq-corr`) and two 512-candidate aborts as "correctly underdetermined" while bypassing conditionals via `try`. **X4** substitutes `seqlib` for X3's lifted tasks, fails Clauses 1 and 3 ($2.5\times < 3\times$; `16s` build not repaid in 339 tasks), has zero genuine cold-start functions, and introduces an **impostor regression (`task-0091`)**. |
| **4. Anti-Smuggling vs. `v1/`** | **Major win, with 4 leaks and `synth.lisp` relapse** | Eliminated `v1`'s authored library, whitelists, recursion schemas, shape-filtered laws, and host descriptor menus in $\sim 1/4$ the LOC. Leaks remaining: **`decode` smuggles vectorized integer `+` as 1-node, fuel-exempt primitives**; `residual-proposals` injects `*` ignoring `*grammar*`; `aggregate`/`where`/`fold`/`gather` hardcode `:int` and `(length xs)`; `sufficiency.lisp` **leaks `:held-out` rows** and circularly overfits `library-tasks.sexp` to the kernel's own 51 ASTs. |
| **5. Soundness & Elegance vs. Plans** | **Better in 6 areas; 16 concrete bugs** | Ranked in-place multi-pass deferral + exact `window-blocks` genuinely beats `plan_v2c`'s round-restart + 3:1 reserve. However, 16 verified soundness and accounting bugs (type-blind class `lookup`, `subspace` fault-truthiness, closure equality on sequences, early comparison blinding `find-rival`, broken `confirm-limit`, non-transitive certificates, etc.) must be fixed before trusting X4/X5 numbers. |
| **6. Homoiconic / Reentrant / Reflective Ideal** | **Partial (Stage B met on reqs; blocked for C--D)** | Multi-hole term requirements (`§5.6`) are clean. But `:code` values were removed, `space` is limited to single-parent trees, `synth.lisp` (`1,742` LOC, 26 globals, 307-LOC `leaf-route` closure) traps derivation state inside closures and English strings, and process-global `*opdefs*`/`*ops*`/`*terms*`/`*work-limit-ledger*` break reentrancy. |

---

## 1. Vocabulary, Geometry, Residual Pricing, and Experiment X4

### 1.1 Generality Audit of `v2/vocab.lisp`

`v2/vocab.lisp` (`509` LOC) lists no words by hand and has **confirmed zero leakage** from X4's task split, but its concrete design is tightly specialized to the `seqlib.py` (`(:seq :int)` + `:int`) composition battery across eight dimensions:

1. **Hardcoded two-type universe and latent type mismatch (`v2/vocab.lisp:18-22, 52-55, 207-216, 336, 407`):**
   - `word` has only two fixed slots (`seq-term`/`seq-cells`, `int-term`/`int-cells`), `pools` and `kind` accept only `:seq` and `:int`, and `observe-library` hardcodes four probe leaves (`xs, ys : (:seq :int)` and `n, m : :int`). Types `:bool`, `(:gf p)`, `(:tuple ...)`, `(:fn ...)`, and nested sequences are silently dropped (`:216`).
   - `kind` (`:209`) accepts any `(:seq ?a)` via `seq-type-p` and `value-label` (`:336`) checks `simple-vector-p`, yet `column-signature` (`:407`) requires `(equal type (seq-of :int))`. Non-integer sequences (`(:seq :bool)`, `(:seq (:seq :int))`) would pool during build and silently read `+other+` during search.
2. **Fatal integer-vs-sequence asymmetry (`v2/vocab.lisp:273-312`):**
   - Sequence words are scored *exclusively* on pure `seq -> seq` operators (`:276`), ignoring mixed `(int, seq) -> seq` operators (`cons`, `add_k`, `mul_k`, `take_n`).
   - Integer words are **never** selected independently and **never** scored on `int -> int` or `(int, int) -> int` operators (`inc`, `dbl`, `abs`, `sq`, `+`, `*`, `min`, `max`). Each chosen sequence word is paired greedily with whichever integer word maximizes cross-type score on `seq -> int` operators (`:296-312`) with **no diversity filter across slots**:
     - Under `:int-score :share` (`v2/gates/results/x4-labels-summary.txt:6-11`), all 6 slots collapsed to 2 binary predicates: `(/ w w)` ($2\times$: is $w=0$?) and `(< w (* w w))` ($4\times$: is $w \in \{0,1\}$?).
     - Under the new default `:int-score :bits` (`v2/gates/results/ceiling.txt:5-10`), 4 of 6 slots pick the *exact same word* `(/ (+ w 2) w)` (6 labels: `0, 1, 2, -1`, $\ge 3$, $\le -2$), plus `(/ 2 (- w 2))` and `(mod (mod 1 w) 2)`. Neither integer parity `(mod w 2)` nor sign `(< w 0)` is ever chosen.
   - **Consequence:** On any pure-integer, `GF(p)`, tuple, or reduction-only library without `seq -> seq` operators, `chosen` is `NIL` and `build-vocabulary` returns an **empty 0-word vocabulary**.
3. **Starved word grammar, asymmetric two-part words, and fault gaming (`v2/vocab.lisp:77, 88-110, 148-176, 261-263`):**
   - `candidate-words` is restricted to `max-cost = 5` tree nodes, constants `'(0 1 2)`, and primitives `'(length at + - * / mod < = try)` / `'(+ - * / mod < =)`. No `if`/`sgn`, no `fold`/`scan`/`where`, and no library reductions (`min_el`, `max_el`, `sum`, `count_pos`, `count_even`). Because `(at w 0)` already consumes 3 nodes, `(last w)`, `sign`, `all-nonneg`, `all-even`, `is-sorted`, `len cap 5`, and `(mod (at w 0) 3)` are all **inexpressible**. This yields only **43** sequence and **79** integer candidates (`v2/gates/results/ceiling.txt:3`), versus `95,732` and `1,109` in `plan_v2c.md` §8.7.
   - `two-part-words` (`:148-176`) is wired *only* for integers when `:int-parts 2` (`:262`, default `1` = off) and is **never enabled for sequences**, even though all 6 winning sequence words in `plan_v2c.md` §6.5 were two-part words ($13.0\times$--$13.9\times$ vs. $10.4\times$ single-term).
   - `cell-label-key` (`:77`) turns every status (`fault`, `fuel-out`, `pending`) into a regular label `:none`, and creation-order dedupe lets `/` precede `=`, allowing division/index faults to masquerade as compact multi-label partitions (`(/ 2 (length w))`, `(/ (+ w 2) w)`, `(= 1 (at w 1))`).
4. **Asymmetric redundancy filter and missing vacuity floor (`v2/vocab.lisp:136-140, 285-290`):**
   - `told-share` guards only `(< h 1d-9)` (no vacuity floor $H_{\mathrm{out}} > 0.05$ per `plan_v2c_audit.md` §2.5.4).
   - Asymmetric `told-share(taken -> cand) > 0.70` lets `(= 1 (at w 1))` and `(= 0 (at w 1))` both pass behind `(/ 2 (length w))` because `(at w 1)` faults (`:none`) whenever `len < 2`, while the rare `T` event keeps conditional entropy above `0.30`.
5. **Hardcoded bit-width, arity, and fixnum cliffs (`v2/vocab.lisp:33, 123, 178, 380, 390-393, 459-469`):**
   - 4-bit labels (`+other+ = 15`, base-16 `labels-key`, `#xFFFF` `+any-label+`); `fast-tables` rejects `arity = 0` or `arity >= 4` and allocates dense $16^{\mathrm{arity}}$ vectors.
   - `aim-at` packs unary consumer operators via `(ash 1 bit)` in one integer. Beyond $\sim 61$ unary ops of one type, `live`/`some` in `labels-reach-p` (`:489-508`) silently spill from SBCL fixnums to heap-allocating bignums on every candidate.
6. **$O(|L|^4)$ exhaustive probe waste, domain-tuned ranges, and missing stratification (`v2/vocab.lisp:37-73`):**
   - `observe-library` **exhaustively enumerates the entire bank over all 51 library ops up to `max-cost = 5` on 96 rows** ($\sim 6\mathrm{M}$ candidates, 581,327,301 cells, 16--18.2 s) solely to reservoir-sample `per-operator = 8` candidates (408 total, discarding **99.99%** of evaluated work!). Over 96% of sampled unary calls are depth-4 terms sharing the same 96 root rows; at 100 ops, exhaustive size-5 enumeration grows $\sim 16\times$ ($\sim 9\mathrm{B}$ cells, $\sim 5\mathrm{ min}$).
   - `probe-sequence` hardcodes lengths `0..7` and integers `[-9, 9]` (matching `seqlib.py`, omitting `v2/probe.lisp`'s `*boundary-integers*`) and omits the label-pair stratification required by `plan_v2c.md` §7.5 Rule 4 and `plan_v2c_audit.md` §2.5.4 #1.
7. **Unary-only 1-step consumers, brittle `aim-free` collapse, and unprobed primitives (`v2/vocab.lisp:230-239, 443-471`):**
   - `aim-at` handles only 1-step unary consumers (`(= 1 (op-arity op))`). If *even one* consumer taking `from -> target-type` is non-unary (guaranteed under fractional `*prices*`!) or lacks a table, `from` enters `aim-free`, **disabling all label filtering for type `from`**.
   - Only unary kernel ops (`length`) get tables (`:230-239`); binary/ternary primitives (`+ - * / mod < = at try decode`) have **none**, leaving `vocab.lisp` inert on X3's ladder and lifted element subproblems.
8. **Discarded transition counts (`v2/vocab.lisp:26-27, 323-325`):**
   - `vocabulary-tables` stores only a 16-bit reachability bitmask (`logior`), discarding empirical counts needed for SoftMDL weights ($w_j = L(f) - \log_2 P_j$), graded operator ordering, and multi-rank deferral within admitted candidates.

---

### 1.2 Comparison of `v2/vocab.lisp` + X4 with `plan_v2c.md` and `plan_v2c_audit.md`

**Faithfully implemented:** partition-canonical word deduplication (`v2/vocab.lisp:79-86, 106-109`), lumpability scoring (`told-share`, `:136-140`), tested-knowledge grade with unseen keys defaulting to $\top$ (`+any-label+ = #xFFFF`, `:380`), pre-storage deferral on level $S-1$ (`v2/store.lisp:618-623`), and two-timescale offline-write / online-read separation (`plan_v2c.md` §7.2, `plan_v2c_audit.md` §2.5.1).

**Genuine improvements over the plans:** ranked in-place multi-pass deferral + exact `window-blocks` (eliminating round restarts and the 3:1 reserve penalty; §4.1), stronger plain control (`arm 2` ahead `:without` comparison), shared-memo columnar signatures (`column-signature`), and mutual-information integer scoring (`told-bits`, raising integer-target level-$(S-1)$ deferral from `33%` to `49%`).

**Where `v2/` falls short of `plan_v2c.md` and `plan_v2c_audit.md`:**

| Mechanism | `plan_v2c.md` / `plan_v2c_audit.md` | Status in `v2/` |
| :--- | :--- | :--- |
| **Sequence two-part words** | `plan_v2c.md` §6.5 step 1 (all 6 winning words; $13.0$--$13.9\times$ vs. $10.4\times$) | Missing for sequences (`vocab.lisp:262` only supports `int-parts = 2`, off by default) |
| **Stratified probes** | `plan_v2c.md` §6.5, §7.5 rule 4; `audit` §2.5.4 #1 (`0/1700` misses) | Missing (`observe-library` does exhaustive size-5 reservoir sampling) |
| **Independent per-type words + cross-type `group-by`** | `audit` §2.5.4 #3(c) and App. B.2 #3 | Missing; ints subordinated to seq words (`vocab.lisp:296-312`); 0 words without `seq -> seq` |
| **Vacuity floor & symmetric pairwise NMI** | `audit` §2.5.4 #3(a--b) ($H_{\mathrm{out}} > 0.05$, $\mathrm{NMI} < 0.65$) | Missing ($H < 10^{-9}$ only; asymmetric `told-share` lets `(= 1 (at w 1))` pass) |
| **Transition counts & SoftMDL weights** | `plan_v2c.md` §6.2, §6.4; `audit` §2.2 ($w_j = L(f) - \log_2 P_j$) | Missing (`vocabulary-tables` stores bitmask only, `vocab.lisp:324-325`) |
| **Multi-step / hyperedge AFTA DP (`g_fwd`, `h_bwd`)** | `audit` §2.2 (Knuth 1977 shortest hyperpath) | Missing; `aim-at` (`vocab.lisp:443-471`) is strictly 1-step unary |
| **G1 column-vector homomorphisms ($\mathbb{Z}^N \to \mathbb{F}_p^k$)** | `audit` §2.3 #3; `plan_v2c.md` §7.6 ($8.5$--$22.9\times$ arithmetic RAM cut) | Missing; `store.lisp:533-548` lacks a pre-insertion `can-reach` hook |
| **Step 1 Replay + Operator ordering in arm 6** | `plan_v2c.md` §7.2 step 1; `audit` §2.5.2 stage 1 | Replay unbuilt; `*label-mode*` is `nil` in `tentative`, and `ahead-p` disables itself when `*label-mode*` is set (`synth.lisp:983`) |
| **Step 4 Label look-ahead from held answers** | `plan_v2c.md` §7.2 step 4 ($36\times$ cands / $34\times$ RAM on guarded runs) | Types-only (`synth.lisp:537-588`), and `type-reach` hardcodes op cost `1` |
| **Cost-weighted MDL name pricing** | `plan_v2c.md` §6.4, §7.1 change 5; `audit` §1.3.3, §2.5.2 stage 4 | `codec.lisp:99` uses flat `index-width`; `*price-by-names*` is `nil`, so acceptance uses `1 + log2(tries)` |
| **FCA guards, verb synonyms, construct tables, agenda** | `plan_v2c.md` §6.4, §7.2, §7.4--7.5; `audit` §2.3 #4--5, §2.5.1 | Unbuilt (`build-vocabulary` invoked once manually in `x4.lisp:139`) |
| **X4 task & reporting protocol** | `plan_v2c.md` §11.2 (X3 tasks + 30 distractors, cold-start scored apart, multi-order avg) | Flat composition battery instead of X3; zero genuine cold-start ops; only 2 random orders |

---

### 1.3 Complementarity vs. Goal Sagging

Tracing the planning lineage (`prompt4.md` $\rightarrow$ `plan_v2_prompt.md` $\rightarrow$ `plan_v2.md` $\rightarrow$ `plan_v2b.md` $\rightarrow$ `plan_v2c.md` $\leftrightarrow$ `plan_v2c_audit.md`) shows that speculative geometric proposals were **deliberately and justifiably rejected** on empirical grounds (`plan_v2c.md` App. B; `plan_v2c_audit.md` App. B.1--B.2):

- **Explicitly rejected:** 256-D VSA bus / superposition subspaces (Adler & Shavit $\Omega(m \log m)$ bound, unbinding noise); cellular sheaves / cohomology nogoods; 5-extension equality-saturating e-graphs & colored `:if` forking (AC $2^n$ blowup, $2^{|xs|}$ filter worlds); bits-back symmetry refunds (Kraft violation); flat BUSTLE signatures + use-count search ordering (cold-start failure); spectral embeddings / attention routers; static Merge-and-Shrink product quotients (8% lost answers even at 3k--10k probes); Bool-only word discovery (collapses `mod 3`/`mod 5` lumpability from `1.00` to `0.55`/`0.28`); residual-label uniformity ranking; and isolated Rule-3 slice tables for binary verbs.
- **Core retained commitment:** Geometry and vocabulary unify around **one question at two complementary resolutions** (`plan_v2c.md` §§6.1--6.5; `plan_v2c_audit.md` §2.5.1--2.5.2, App. B.3), governed by the counting identity $H(X) = H(f(X)) + \mathbb{E}\log_2|\text{fiber}|$:
  1. **Coarse resolution (fingerprints / words / verb tables)** restricts target $Y$ to a **non-local algebraic fiber** $\alpha^{-1}(a)$ *before* evaluating concrete candidates. It handles cold-start operators and structural invariants (`all-even`, `sorted`, `length`) where local ambient error misleads (`running_max` has lower $L_1$ error than true step `abs_all` on `dbl(sort(abs(xs)))`, `plan_v2c_audit.md` App. B.3).
  2. **Full resolution (metrics / residuals / `decode`)** sees *within* a fiber where coarse labels are blind (`2*x*x` and `2*y*y` share every parity/sign bucket), reads exact per-row disagreement masks for `(if ?g U ?else)`, names offsets/constants directly, breaks ties among label-admitted parents, and enforces exact Kraft-valid MDL acceptance.
  3. **Synthesizer-formed heuristics (construct/route tables, FCA weakest guards, analogies, CEGAR splits)** apply the *same* `group-by` / dependency primitive to the **derivation space** (`§7.4`) and VM fault masks (`§7.5`), telling the scheduler *which route* (`leaf` vs. `tabulate` vs. `fold`) suits a problem --- something operator-level verb tables cannot express.

**Is the missing half waiting on future gates, or have the goals sagged?** **Both --- and separating them prevents making the wrong decision on X4:**

| Area | Legitimately Waiting on Future Gates (`plan_v2c.md` §11.2--11.3) | Genuine Goal Sagging Inside Stages B--C / X4 |
| :--- | :--- | :--- |
| **Vocabulary & Heuristics** | **X5 (Stage C):** self-filling agenda, periodic vocab re-selection as library grows, utility ablation. **X7 (Stage D):** derivation space, construct/route verb tables (`§7.2` Control), cross-job memo. | `vocab.lisp` narrowed from a factored quotient algebra to a 1-step unary `(:seq :int)` filter: dropped counts/SoftMDL weights, sequence two-part words, independent per-type words, stratified probes, label ordering in Arm 6, held-answer label look-ahead (`§7.2` step 4), and `G1` column-prime homomorphisms. |
| **Metrics, Residuals & `decode`** | **Post-Stage D (`§6.6`):** real-valued geometric value types (lengths, areas, orientations) with domain-specific decoders. | `decode` (`v2/ops.lisp:249-258`) regressed from learned invertible metric decoders to hardcoded `+`; `correction-bits` (`v2/synth.lisp:204-220`) computes deltas **only for `:int`** and has **zero sequence/tuple/code edit code** (contradicting `plan_v2c.md` §6.1); `correction-bits` never ranks candidates or breaks label ties; `residual-proposals` never spawns a child problem for `?r`. |
| **MDL & Acceptance** | **Stage C (`X5`/`X7`):** full library-wide utility accounting and cross-job MDL compression. | Default acceptance (`*price-by-names* = nil`) regressed to order-dependent, non-Kraft search-place pricing (`1 + log2(tries)`), destabilizing under distractors (`v2/README.md:175-197`); `codec.lisp:99` uses flat uniform operator widths instead of usage-weighted prefix codes (`§7.1` #5). |
| **Cross-Space & Depth-2** | **X9 (Stage C):** cross-space map search replacing `aligned-route`. **X6 (Stage D):** depth-2 function spaces and class-level anti-unification. **X8:** self-description of store ops. | Stage C solution replay (`§7.2` step 1, needing only `library.lisp`) is still unbuilt; hard cap `depth < 2` (`v2/synth.lisp:1608`) blocks 2-lift tasks (`best-shift`, `count_distinct`) regardless of budget. |

---

### 1.4 Diagnosis of X4's Weak Margin Over Types-Only

Across both rounds, verb tables barely beat types-only (`arm 3`):

- **Earlier 2-pass/`:share` run:** arm 6 `53 s` / `1,715M` cells vs. arm 3 `56 s` / `1,703M` cells (**`3.1 s`** saved, `304` vs. `301` sound).
- **Current 3-pass/`:bits` run (`v2/README.md:331-343, 437-456`):** arm 6 `46.7 s` / `1,697M` cells vs. arm 3 `49.2 s` / `1,703M` cells (**`2.5 s`** saved, `304` vs. `301` sound; vs. arm 1 `117.0 s` / `4,017M` cells).
- **The 3 extra sound tasks** (`x4-round7d/x4-tentative.txt` vs. `x4-types.txt`): two size-6 unary sequence tasks that barely slipped under 50M (`task-0122` at `47.4M`, `task-0704` at `45.8M`), plus `task-0928` (`head(take_n(max_el(xs), xs))`), which flipped from `underdetermined` in `types` (`3.15M` cells) to `sound` in `tentative` (`3.21M` cells) **purely because fewer `:first` comparisons kept `problem-tries` below `problem-baseline`**.

#### Four Fundamental Structural Ceilings (Even with a Zero-Cost Oracle 1-Step Vocabulary)
1. **`arm 2` ahead comparison (`:without`) already eliminates 91.6% of level-$(S-1)$ work:** In `v2/gates/results/ceiling.txt:37`, **73 of 271** solved tasks have binary-rooted answers taking no argument from level $S-1$. Those 73 tasks hold `620.0M / 676.7M` cells (`74.5%` of `bylevel` search cells) and `arm 2` skips them with *zero* vocabulary. On the remaining 198 unary-rooted tasks, types+labels put off only `25.9M` (`:share`, `3.1%`) to `28.9M` (`:bits`, `3.5%`) cells (`ceiling.txt:38`).
2. **1-step backward reachability prunes 0% at levels $\le S-2$:** Confirming `plan_v2c.md` §6.2 and §8.7, intermediate levels $2, \dots, S-2$ must finish all passes before advancing, so label lookups there strictly slow binary-rooted tasks (+9--10% time, +19--24% cells on `task-0155`, `task-0350`, `task-0386`, `task-0404`).
3. **Exact smallest-first acceptance forbids cross-level priority skipping (`v2/README.md:382`).**
4. **Unsolved-task budget floor:** The 20 unsolved tasks burn `1,007M / 1,697M` cells (`59.4%`, `anatomy.txt:57`) hitting the 50M cap across every arm, compressing the $4.9\times$ speedup on mutually solved tasks down to $2.5\times$ overall.

#### Seven Fixable Implementation Bottlenecks (Where Real Headroom Sits)
Evidence from `v2/gates/results/anatomy.txt` and code inspection shows that both failed X4 clauses are heavily driven by fixable implementation flaws:

1. **Uncalibrated route scheduler eats `59.5%` of arm 6's cells (`1,010M / 1,697M`, `anatomy.txt:1-96`, `v2/README.md:388-421`):** `predicted-level-cost` (`v2/synth.lisp:794`) charges 1 cell/row, ignoring inner `ev` cost of library functions and `meets-requirement-p`. It underpredicts `tabulate` **$9.4\times$**, `aggregate` **$10.8\times$**, and `fold` **$21.5\times$** versus `leaf` **$3.9\times$**. On the 20 unsolved tasks, `other-banks` consume `668M / 1,007M` cells (`66.3%`), starving `leaf-route` before level 5. Simply weighting routes cuts unsolved tasks **20 $\rightarrow$ 8** (`304 -> 316` sound), cuts total cells `1,697M -> 1,100M` ($3.7\times$ vs. arm 1), and raises root `level-below-first-pass` share $4\times$ (`2.6% -> 10.7%`, `anatomy.txt:17, 152`).
2. **$15{,}000\times$ wasteful probe build causes Gate Clause 3 to fail (`v2/vocab.lisp:40-73`):** Exhaustively enumerating 581M cells (16--18.2 s) just to reservoir-sample 408 candidates. Directly sampling random depth-2 stratified programs per operator + subsampling `candidate-words` values would cut build time to **$< 0.5\mathrm{ s}$**, repaying itself well inside 339 tasks.
3. **1:1 ledger tax on 2 ns table reads (`v2/synth.lisp:915, 921`):** Billing one table lookup as one full evaluation cell eats 110M--156M cells (6.5--8.1%) of the 50M task cap, artificially masking the 113M real enumeration cell savings.
4. **Zero label filtering or SoftMDL ordering in `compare-level` (`v2/synth.lisp:936, 983`, `v2/gates/x4.lisp:112`):** In `leafonly`, `compare` burns 384M cells (37.7% of the entire search; 15--23M cells on single size-6 tasks like `task-0902`, `task-0464`, `task-0704`, `task-1100`, `anatomy.txt:222-231`), yet `tentative` sets `*label-mode* = nil` and performs no ordering or `fast-tables` filtering during comparisons.
5. **Missing label look-ahead from held answers (`v2/synth.lisp:537-588`):** On the 35 sound tasks found ahead of size, **`84.3%` of work** (`83.9M / 99.5M` cells, `anatomy.txt:25-29`) is post-find confirmation using types-only look-ahead instead of `plan_v2c.md` §7.2 step 4.
6. **Shared-bank Pass-1 hijacking (`v2/synth.lisp:1082-1100`, `v2/store.lisp:595-609`):** `tabulate-route`'s `:int` `length-problem` shares the same `bank` (and therefore `bank-marks`, `bank-ranks`, `bank-cursor`, `bank-pass-starts`) as `root` (`(:seq :int)`), letting `:int` deferral hijack Pass 1 of a `(:seq :int)` root search or mix two `defer` functions mid-pass.
7. **Weak words (`v2/vocab.lisp:88-110, 273-312`):** Missing sequence two-part words (`all-nonneg`, `all-even`, `is-sorted`) and independent integer parity/sign leave huge Pass-1 levels on tasks like `task-0740` (`21.8M` cells), `task-0950`, `task-1100`, and `task-0464`.

---

## 2. Audit of Gates X1, X2, X3, X4, Benchmarks, and Test Suite

> **Cross-cutting infrastructure findings:** None of `x1.lisp`, `x2.lisp`, `x3.lisp`, or `x4.lisp` exits non-zero on failure (`make gates` always exits `0`). Also, checked-in `v2/gates/results/x4.txt` (`Dec 1 14:35`, `260` sound / `4,726M` cells) and its summary siblings (`x4-early-summary.txt`, `x4-labels-summary.txt`, `x4-orders.txt`) are stale relative to `v2/README.md` (`276` sound / `4,017M` cells), violating Plan §11.3 Rule 1 (*"Run, then write"*). (`x3.txt` was refreshed at `Dec 1 23:31` with early comparison enabled by default: `139.8M` cells vs. `210.8M` without early comparison.)

### 2.1 Gate X1 --- Classes & Law Discovery on `GF(3)` (`plan_v2c.md:1432`)

*Gate text:* Same 187 `GF(3)` equations as v1's bucket engine, plus distributivity; $\ge 10\times$ less work than v1's enumerator at the same bound; retained memory proportional to classes, not trees; measure pruning by already-found laws (`§5.8`).

| Clause | Script Check (`v2/gates/x1.lisp`) | Observed (`results/x1.txt`) | Verdict |
| :--- | :--- | :--- | :--- |
| **1. 187 `GF(3)` equations** | `x1.lisp:98-129`: Enumerates bound 5 for `obs1`, `obs2`, `obs3+`, `obs3*`; checks class membership, bottom-up `normal-form` implication, and partition preservation. | `187/187` in one class and implied; `68/68` baseline classes kept whole and apart. | **Pass (genuine)** |
| **2. Distributivity** | `x1.lisp:131-151`: Bound 7 (4 leaves), `+ *`, no literals; checks 274 classes, 3,203 baseline eqs, explicit collision, 27-row certification. | Exact 274 classes; `3,203/3,203` implied; `(+ (* x0 x1) (* x0 x2)) = (* x0 (+ x1 x2))` stated and `:certified`. | **Pass (genuine)** |
| **3. $\ge 10\times$ less work** | `x1.lisp:153-175`: Reports 3 readings across 7 bounds (3--5 leaves); prints numbers with no pass/fail threshold check. | Reading 1 (v1 ledger / cells): $84\times$--$1364\times$ (purely v1's $22\times$--$33\times$ unit inflation). Reading 2 (like-for-like op$\times$rows / cells): **$2.6\times$** (`+`, 3L), **$2.8\times$** (`+ *`, 3L), **$9.91\times$** (`+ *`, 4L distributivity), $10.3\times$ (`+`, 4L), $38.9\times$--$61.5\times$ (5L). | **Soft pass / boundary miss** (misses $10\times$ at 3L and 4L distributivity; accepted by owner ruling, `v2/README.md:64`) |
| **4. Memory $\propto$ classes** | `x1.lisp:178-193`: `dynamic-usage` after full GC at only 2 bounds (4L and 5L); `terms-before` unused; `x1.lisp:241` prints prose without checking a ratio. | 4L: `34,112 B` / 274 classes (**`124 B/class`** vs. v1 `2.85 MB`); 5L: `733,088 B` / 1,241 classes (**`591 B/class`** vs. v1 `47.9 MB`). | **Weak check** (absolute RAM is $65$--$84\times$ smaller, but bytes/class jumps **$4.77\times$** with only 2 points) |
| **5. Measure law pruning (`§5.8`)** | `x1.lisp:195-231`: Best-of-5 wall time, cell count, class parity at 4, 5, 6 leaves. | Same classes; `3.2x / 4.1x / 4.7x` fewer cells; **wall time regresses to `0.80x` (5L) and `0.64x` (6L)**. | **Honest in body; slowdown omitted from `GATE X1` summary** (`x1.lisp:242-245`, disclosed in `README.md:64`) |

### 2.2 Gate X2 --- Reorientation from Operator Tables (`plan_v2c.md:1433`)

*Gate text:* Find the eight arithmetic solvers and their guards from operator tables alone (no spec rows, no answer language beyond operators in scope): same answer terms and guards as milestone code, including unknown-divisor solver and integer divisibility guard. Composite cases `a*x + b = c` and `x + x = c` reported, not gated.

| Clause | Script Check (`v2/gates/x2.lisp`) | Observed (`results/x2.txt`) | Verdict |
| :--- | :--- | :--- | :--- |
| **1. 24 answer terms & guards (`GF(5)`, `GF(7)`, `INT` $\times$ `+ - * /` $\times$ 2 args)** | `x2.lisp:66-98`: Compares text or grid values and guard truth tables on `-4..4`. Uses permissive `(or text by-value)`. Never prints the guard terms in the 24-row table. | `24/24` text `"same"`, values `"same"`, grid guard truth tables `"same"`, incl. `INT / arg 1 -> (/ k c)` and `INT * -> (/ c k)`. | **Pass, with mechanistic caveat:** `reorient.lisp:71-74` does not search guards; it constructs the syntactic template `(try (= term[u:=ans] c) false)` (importing `try` even when omitted from `:op-names`) and hides bloated replay guards on `+`/`-`. |
| **2. Field certification** | `x2.lisp:101-112`: `certify-solver` over all `(k, c, u)` in `GF(5)` and `GF(7)`. | `8/8` sound and exact on both fields. | **Pass, but ignored by gate verdict** (`x2.lisp:155` checks only `(null failures)`!) |
| **3. Integer fuzzing** | `x2.lisp:115-126`: Calls `test-solver` (`v2/probe.lisp:95-128`) on 2,000 rows/solver. Never calls `check-solver` on arbitrary `(k, c)` for the 8 integer solvers. | Reports `:solution t`, `:unique t`, grade `:tested` on all 8 solvers. | **CRITICAL VERIFICATION FLAW (circular & tautological):** `probe.lisp:106-107` draws `(u, k)` and computes `c = term(u, k)` **forward**, so 100% of fuzzed rows for `*` are already divisible --- zero non-divisible `(k, c)` pairs are ever fuzzed! Testing `:solution` against `replay-guard` is literally checking $P \Rightarrow P$. Also ignored by `x2.lisp:155`. |
| **4. Composites (`a*x+b=c`, `x+x=c`)** | `x2.lisp:129-146`: Solved from operator tables and checked with `check-solver` on wider grids. | `(/ (- c b) a)` (`3.69M` cells) and `(/ c (+ 1 1))` (`2,393` cells); both `sound t, exact t`. | **Pass (genuine)** (note `reorient.lisp:52` drops `term-column` work, undercharging forward table eval) |

### 2.3 Gate X3 --- 16-Spec Ladder & Size-Order Rule (`plan_v2c.md:1434`)

*Gate text:* Run the 16-spec ladder with full grammar, no schemas, ordinary I/O rows: $\ge 14/16$ held-out-sound (where a spec *correctly* reported as underdetermined by its rows counts as sound); 0 impostors; no guard split accepted failing the size-order rule (`§8.8` item 2); measure size-order rule cost with and without types-only look-ahead (`§7.2` step 4).

| Clause | Script Check (`v2/gates/x3.lisp`, `ladder.lisp`) | Observed (`results/x3.txt`, refreshed Dec 1 23:31) | Verdict |
| :--- | :--- | :--- | :--- |
| **1. $\ge 14/16$ held-out-sound** | `x3.lisp:44-54` unconditionally adds `(+ sound claimed)` for ALL `:underdetermined` and `:underdetermined-with-a-fit` verdicts **with zero check that the spec is actually underdetermined**. | **12 sound** (`201/201`), **4 reported underdetermined** (`foldl`, `seq-corr`, `best-shift`, `argmax-corr`), `139.8M` cells (`7.4 s`; `210.8M` without early comparison) $\rightarrow$ reported as `"16 of 16"`. | **STRICT FAIL (inflated score):** Only `foldl` is genuinely underdetermined (`x2` constant across 9 rows). **`seq-corr` is NOT underdetermined:** both `v1` (`665k` work) and `tg-probe.lisp` (`200/200`) solve it from these exact 7 rows; `v2` fails solely because `aggregate-route` (`v2/synth.lisp:1657`) never tries `(min (length x0) (length x1))`, causing a `try` impostor tie (`109/201`) that `x3.lisp` then credits as sound! **`best-shift` and `argmax-corr`** were aborted after 512 candidates by a 10-bit heuristic (`synth.lisp:439-449`, which also falsely closes `sum-all` at 40 distractors). Strict score is **13/16** (at most **14/16** if `argmax-corr`'s 3 rows are granted). |
| **2. Zero impostors** | `x3.lisp:55-56` counts `:impostor`. | `0` impostors across budgets 1M--1B. | **Pass** (note: `no evidence rule` ablation produces 2 impostors: `best-shift` `55/201`, `argmax-corr` `30/201`) |
| **3. Size-order rule on conditionals** | `x3.lisp:58-63` counts solved programs containing `"(if "`. | **`conditionals accepted: 0`** on the ladder! | **BYPASSED BY `try`:** Adding `try` eliminates the conditional from `shift-seq`. Removing `try` (`x3.txt:203-213`) causes **`shift-seq` to FAIL (`unsolved`) even at `1B` cells ($2.5\times$ gate budget)**, stuck at 10 of 12 nodes. Meanwhile `*confirm-ratio* = 1` accepts 5 non-conditional ladder programs *before* smaller terms are ruled out (producing `(fold 0 (lambda (v0 v1) (length x0)) x0)` for `shift-seq`'s length). |
| **4. Measure types-only look-ahead** | `x3.lisp:107-143`: Part 4(a) runs 5 scalar conditional tasks; Part 4(b) runs `shift-seq` without `try`. | 4(a): confirmation costs $1\times$--$240\times$ (early comparison on; previously $11\times$--$2465\times$); look-ahead saves only **$1.00\times$--$1.15\times$** (previously $1.22\times$--$1.29\times$ vs. $36\times$ in `§8.7`). 4(b): 41.0 s on vs. 39.6 s off (unsolved). | **Measured, with duplicate-task bug:** In `x3.lisp:122-123`, `larger` (`#'max`) and `clamp-low` (`(if (< x lo) lo x)`) are **mathematically identical functions on the exact same `pairs`**, yielding duplicate `4,515`-cell rows; only 4 distinct tasks were tested. |

*(Ablation note: removing the inverse, decode, index, or scan row changes the X3 ladder's sound count by **0** (`12 sound, 4 u`).)*

### 2.4 Gate X4 --- Vocabulary Inside the Kernel (`plan_v2c.md:1435-1443`; `plan_v2c_audit.md:295-298`)

*Gate text:* On **X3's tasks** with $\ge 30$ distractor library entries (some never used in any solved task): (1) arm 6 takes $\ge 3\times$ less total search wall time than arm 1 on held-out tasks, including those needing a never-used entry; (2) no answer lost after fallback; (3) one-off vocab cost repaid within the task set; (4) arm 6 total time $<$ arm 2.

| Clause / Requirement | Implementation (`v2/gates/x4.lisp`, `vocab.lisp`) | Observed (`v2/README.md:331-343, 437-456`) | Verdict |
| :--- | :--- | :--- | :--- |
| **Task set: X3 + 30 distractors** | Runs `seqlib.py` flat `battery.sexp` (339 held-out 2--4 op tasks) with 51 found ops --- **not X3's lifted tasks**. | Zero lifted loops or conditionals in X4. | **Scope substitution** (reverts to the exact Python setting Risk 12 warned might not transfer) |
| **Clause 1: Arm 6 $\ge 3\times$ faster than Arm 1 (incl. never-used)** | Compares `tentative` vs. `plain` and 2 manual shuffled runs; never scores never-used subset. | `46.7 s` vs. `117.0 s` (**$2.50\times$**; $2.45\times$ vs. shuffled mean `114.5 s`). **Zero genuine cold-start tasks exist:** 46/51 ops appear in `counts`, and the 5 unused (`len`, `add`, `sub`, `mul`, `add_k`) are exact aliases of built-in primitives! | **FAIL** ($2.50\times < 3\times$, and cold-start split broken by alternating even/odd index) |
| **Clause 2: No answer lost after fallback** | Verified by diffing all 339 lines of `x4-plain.txt` vs. `x4-tentative.txt`. | `0` of `plain`'s 276 sound answers lost (`304` sound). **HOWEVER: `task-0091` regresses from `underdetermined-with-a-fit` in `plain` to an `impostor` in `early`/`types`/`tentative`** (6 vs. 5 impostors)! | **Met on sound count, hides soundness regression:** early comparison skips storing the winning level, blinding `find-rival`. |
| **Clause 3: One-off cost repaid within task set** | Reports vocab build cost (`16.0 s`, `581M` cells); omits payback-count printout. | `16.0 s` build vs. `7.0 s` saved over `early` (~770 tasks) and `2.5 s` saved over `types` (~2,170 tasks). | **FAIL** |
| **Clause 4: Arm 6 total time $<$ Arm 2** | `Makefile:114` compares `plain`, `early`, `tentative`. | Search-only: `46.7 s < 54 s` (`13%`, +5 sound). With build cost: **`62.7 s > 54 s`**. Against `types` (`49.2 s`, 301 sound): only `2.5 s` (`5%`) and +3 tasks. | **Search-only pass, total-time FAIL** (types do 5 of the 7.3 s saved) |
| **Budget & Arm 4 integrity** | Budget `50M` cells/task (`x4.lisp:132`); `by-counts` parses `x4-plain.txt` (`x4.lisp:86-97`). | **`tentative` exceeds `50M` on 3 tasks:** `task-0050` (`59.57M`), `task-1160` (`53.21M`), `task-0938` (`52.73M`). `by-counts` ingests wrong (`impostor`) and unaccepted (`u+`) programs and only reorders `*library*` within levels (`116 s`, 10 impostors). | **Budget & Arm 4 bugs** (post-hoc `(charge-reads)` at `synth.lisp:1076` dumps up to `+9.6M` unbudgeted reads) |

---

### 2.5 Benchmark Integrity & Anti-Cheating Audit

1. **`v2/gates/sufficiency.lisp` leaks `:held-out` rows AND circularly overfits `library-tasks.sexp` to the current kernel:**
   - `sufficiency.lisp:98-99, 107-117, 131-138` combines `(append candidates (getf form :held-out))` (all 300 rows) to decide which size-$\le 3$ pool terms and mutated AST variants are semantically distinct from `truth` when choosing how many training rows to supply. Thus **held-out test data directly informs training-set construction**.
   - `sufficiency.lisp:21-28, 40-74` mutates the **exact 51 ASTs synthesized by this kernel** (`v2/gates/references.sexp`) with constants `-2..4` --- explicitly motivated by two observed kernel impostors (`lines 26-28`) --- padding 6 tasks (`zip_sub` $10 \rightarrow 17$, `zip_mul` $10 \rightarrow 11$, `zip_min` $10 \rightarrow 19$, `filter_pos` $10 \rightarrow 11$, `init` $10 \rightarrow 12$, `running_min` $10 \rightarrow 11$; total `610 -> 690` rows) specifically until those kernel impostors fail. `library.sexp` (which feeds X4) is then built from that circularly padded task file.
2. **X4's `679/1200` filter creates exponential depth bias and semantic cherry-picking (`v2/gates/x4.lisp:64`):**
   - Dropping the 10 unfound functions (`half_all`, `map_adj_min/max`, `zip_min/max`, `sort`, `sort_desc`, `concat`, `dedup_adj`, `count_distinct`) drops `43.4%` of the battery with survival $(51/61)^n$: held-out tasks skew to `38.3%` 2-op (`130`), `36.0%` 3-op (`122`), and only `25.7%` 4-op (`87` --- **56.5% of 4-op tasks dropped!**).
   - It eliminates **100% of sorting, elementwise conditional min/max, concatenation, and deduplication** --- removing the exact ops (`sort`) that drove `order`/`sign` vocabulary gains in `plan_v2c.md` §8.7.
   - `v2/gates/make-tasks.py:104-107` restricts `battery.sexp` held-out lengths to `2..7`, never testing empty or length-1 boundary handling.
3. **`v2/vocab.lisp` leakage check --- CLEAN:** Confirmed zero leakage from either the 340 `counts` or 339 `held-out` tasks into `build-vocabulary` (synthetic probes from fixed seed `20261201`).

### 2.6 Test Suite Contract Coverage (`v2/tests/` --- 40 Tests, 38,779 Checks)

`v2/tests/` (`core.lisp` 13, `codec.lisp` 2, `algebra.lisp` 10, `synth.lisp` 15) thoroughly verifies `enumerate` budget/resumption parity, scalar integer evaluator parity, and finite-field reorientation, **but leaves major plan contracts untested:**

- **Weak / partial coverage:**
  - *§5.5 Evidence invalidation (`tests/algebra.lisp:64-84`):* Tests direct redefinition only; **transitive invalidation is untested and broken** in `evidence.lisp`.
  - *§9 Codec (`tests/codec.lisp:27-60`):* Never tests `(:gf p)`, `(:tuple ...)`, `(:seq ...)`, `:fn` constants, library ops, `*names-in-scope*`, Kraft prefix-freeness, or unused-code rejection assertions.
  - *§7.1--7.2 Synthesis budget obedience (`tests/synth.lisp:263-274`):* Never asserts per-call budget cap or total-work parity, hiding X4's `+9.6M` overruns and `projection-route`'s `most-positive-fixnum`.
  - *§9 Evaluator parity (`tests/core.lisp:283-307`):* Covers scalar integers only; zero coverage for sequences, HOFs, tuples, `GF(p)`, or work-accounting parity.
- **Completely untested (0 tests):**
  1. **`try-inverses` in synthesis:** `tests/synth.lisp:9` binds `(*solvers* '())` for every synthesis test!
  2. **`*use-early-comparison*` vs. `find-rival`:** Missed the `task-0091` impostor regression.
  3. **`correction-bits` and `column-bits` (`v2/synth.lisp:194-220`):** Kraft validity and exactness bit untested.
  4. **Two of the six defect fixes `v2/README.md:313` claims *"Each has a test now"*:** `*max-size*` conditional rejection (`synth.lisp:1668`) and the unbound-variable rival guard (`task.lisp:109`) have **no test**.
  5. **Persistence (`v2/library.lisp`):** Zero unit tests; `load-library` does not bind `*read-eval* nil`, replay specs, or recompute certificates (`plan_v2c.md` §9).
  6. **Vocabulary & label filtering:** Zero tests for `*label-mode*` (`:order`, `:filter`), `labels-admit-p`, fallback recovery, or `vocab.lisp` unit invariants (`told-share`, `told-bits`, `grouping`, `two-part-words`).
  7. **§5.6 requirement simplification** (unbuilt), `bank-skip-candidate`, `*price-by-names*`, `*size-measure*` (`:dag`/`:path`), `hold-back`, `*require-defined*`, and `eval.lisp` energy meter.

---

## 3. Smuggling Check & Historical Comparison with `v1/`

### 3.1 `v1/` Smuggling Taxonomy: Eliminated vs. Creep-Back

| `v1/` Failure Mode (`plan_v2c.md` §§2.1--2.7) | `v1/` Evidence (`17,647` + `1,304` LOC) | `v2/` Status (`4,842` LOC) & Creep-Back Watch |
| :--- | :--- | :--- |
| **1. Authored library, micro-whitelists & trace-shaped rows** | `59.1%` hand-authored (`functors.sexp` `:WORK 0`, 4 `:TRUSTED-AXIOM` laws); only `2.5%` generic-found; exact-answer `:operators` whitelists; trace-complete accumulator rows. | **Eliminated:** `library.lisp` discovers `51/61` `seqlib` ops with `:origin :found`, zero whitelists or schemas. **Watch:** `decode` hardcodes vectorized integer `+`; `sufficiency.lisp` circularly pads rows using `references.sexp`. |
| **2. Hand-steered laws & hardcoded shape recognizers** | `law-operator-fact` discarded 173/187 `GF(3)` laws keeping only `comm`/`assoc`/`id`; single-op `obs3+`/`obs3*` prevented distributivity; zero learned integer laws pruned search. | **Eliminated:** `laws.lisp` and `reorient.lisp` are completely generic and free of shape recognizers (X1 & X2). **Watch:** Discovery is still manually invoked by gate scripts (no agenda); learned solvers buy ~0% in `synth.lisp` under strict size-order confirmation. |
| **3. Unary-constraint frame hacks & host-only lift** | `row = (key, known, req)` unary over `x0`; `coupled` 256-combo brute force; 350-LOC `lift-frame` dropping edges/metrics; host-only topology. | **Eliminated:** 4-noun store (`space`, `column`, `term`, `cls`) + multi-hole term requirements (`meets-requirement-p`). **Watch:** Structural splitting laws remain host code (permitted Stage B, checked by `satisfies-p`); `projection-route` short-circuits exclusively. |
| **4. Skeletons, templates, descriptors & 158 hardcoded rules** | `recursion-schemas.lisp` (355 LOC, 5 skeletons), `proposals.lisp` (1,417 LOC), `templates.lisp` (653 LOC), `descriptors.lisp` (1,045 LOC, 10-flag menu), 158 hardcoded policy rules. | **Eliminated** as separate modules. **Relapse watch:** `synth.lisp` is already **1,742 LOC (36% of `v2/`)** with **26 global switches/state vars**, a 27-slot `problem` struct, hard caps (`*max-size* = 12`, `depth < 2`), and a **307-LOC `leaf-route` closure** multiplexing 6 state machines. |
| **5. Write-only reflection & 99% duplicate enumeration** | `messages.lisp` had zero search callers; priority predictor learned constant `0`; `laws.lisp` buckets never shared with `enumerate.lisp`. | **Partial win:** Within-space class sharing is live and `vocab.lisp` learns operator tables with zero hand words. **Missing (Stages C--D):** No derivation space, replay, cross-job memo, or ablation loop. |
| **6. Kraft-violating residuals & artifact tariffs** | 8 residual representations; `correction` summed to `1.50`/`1.41` (Kraft violation); list-position op bits; $7.5n^2$ work tariffs. | **Fixed in `correction-bits` & `codec.lisp`.** **Regression:** Default acceptance uses non-Kraft search-place pricing (`1 + log2(tries)`); `correction-bits` drops sequence/code edits. |

### 3.2 Route-by-Route Audit of `v2/synth.lisp` (`1,742` LOC)

| Route (`v2/synth.lisp`) | Construct & Mechanism | Fidelity to `plan_v2c.md` §7.2 | Concrete Bugs / Hardcoded Limits |
| :--- | :--- | :--- | :--- |
| **`projection-route`** (`:1525-1578, :1593-1599`) | Quotient by 1--2 classes of size $\le 2$ with all groups $\ge 2$. | §5.4 projection; **not** an exclusive short-circuit in §7.2. | Unbudgeted (`most-positive-fixnum`, `:1596`); **exclusive early return** drops `leaf`/`tabulate`/`fold` (violating §5.5); passes induced-space baseline directly to ambient parent (`:1578`). |
| **`leaf-route`** (`:799-1105`, **307 LOC**) | Shared bank enum + early comparison + multi-rank deferral + `decode`/`inverse`/`find-split`. | Combines §7.2 leaf, inverse, decode, conditional, and Stage C step 2 without round restarts or 3:1 reserve. | Blinds `find-rival` by default (`:97`); filters `cls-type = target-type` before `try-inverses` (`:838`); cheats `count-try` on `:filter` fallback (`:945`); shared-bank deferral corruption; check-problems bypass `offer` (`:858`); duplicate label caches. |
| **`find-split`** (`:592-646`) | `(if g a b)` from classes already in `bank`. | Implements §8.5 conditional, **not** §7.2's two sub-space child problems. | Hardcodes overhead `5` (`:627`, wrong for size-1 Boolean leaf or custom `*prices*`); exact-mask guard lookup misses guards when branches overlap on $\ge 2$ rows. |
| **`try-inverses`** (`:650-679`) | `(f ?z k)` via `*solvers*`. | Implements §7.2 inverse row. | Hardcodes `(= 1 (length knowns))` (`:662`: ignores unary/3+-ary solvers); blocked on heterogeneous ops by `:838`; buys ~0% under strict size-order confirmation. |
| **`residual-proposals`** (`:683-785`) | `(decode m c)`, `(* m c)`, `(decode m d)`. | §7.2 step 3 constant offset/scale & small-class residual. | Emits `(* term scale)` ignoring whether `*` is in `*grammar*` (`:749`); hardcodes `:int`/`(:seq :int)` arithmetic & size cap `3`; unlisted constants get `term-size = 1` (`terms.lisp:75-83`), making `(decode x 42)` smaller than `(decode x 2)` when `2` is weighted! |
| **`tabulate-route`** (`:1140-1182`) | `(tabulate ?n (lambda (i) ?e))`. | Faithful to §7.2 `tabulate` row. | Sequential blocking (`element` waits for `length`); sums child evidences bypassing parent baseline (`tabulate` pays 0 bits). |
| **`select-route`** (`:1190-1216`) | `(gather xs (where (length xs) (lambda (j) ?keep)))`. | Clean §5.6 + §7.2 pullback + `reader-under`. | **Crashes on non-`(:seq :int)` sequences** because `gather` (`task.lisp:17`) is monomorphic `(:seq :int)`. |
| **`aligned-route`** (`:1236-1268`) | Same construct with `:target` from `leftmost-alignment`. | Permitted Stage B placeholder pending X9 (`plan_v2c.md` §7.2). | `:int` elements only; passes child Boolean baseline (`|positions|` bits) directly as parent `:evidence`. |
| **`where-route`** (`:1270-1290`) | `(where (length xs) (lambda (j) ?keep))`. | Partial §7.2 `where` row. | Hardcodes `n = (length xs)` (`:1631-1637`), ignoring `:int` parameter leaves. |
| **`index-route`** (`:1294-1312`) | `(at xs ?j)` sharing `p`'s bank (`:strict t`). | §7.2 `gather` row under `tabulate`. | **Permanently disables `install-lookahead`** on `p`'s bank (leaves unclosed check-problem `sub` with `target = nil`). |
| **`scan-route`** (`:1316-1390`) | `(scan ?init (lambda (acc x) ?step) xs)`. | Faithful to §7.2 `scan` row. | `step` has `depth + 2`, disabling structural routes; `start` is a check-problem (no `tuple-route`); commits to first `step` without backtracking if no `start` fits. |
| **`fold-route`** (`:1394-1456`) | `(fold ?init (lambda (acc x) ?step) xs)` on probe grid. | §7.2 `fold` row; **violates §5.5** (no fallback on probe collision). | Hardcodes `:int`/`:bool`, probe pool `(0 1 -1 2)` cap 8, and size-1 `starts` only; unsound dedupe on 8 probe values. |
| **`aggregate-route`** (`:1460-1491`) | `(NAME (tabulate (length xs) (lambda (i) ?e)))`. | Narrower than §7.2 and `audit` §1.3.2. | Hardcodes `:int -> :int` and `(length xs)` (never searches `?n` or `(min (length x0) (length x1))`, causing X3 `seq-corr` failure); shares `:owner p`, letting distractor aggregates close `p` as `:underdetermined`. |
| **`tuple-route`** (`:1495-1521`) | `(tuple ?a ?b)`. | §7.2 `tuple` row (pairs only). | Crashes on $k$-tuples ($k \neq 2$); line `1519` sets `problem-undetermined = t` on one bad slot, killing `leaf-route` on `p`. |

*(Unbuilt §7.2 items: space-splitting `(if ?g ?a ?b)` route, coarse `(f k ?z)` verb-table refinement, `(self ?s)` recursion, solution replay, usage-weighted prefix codes, and construct-level ranking tables.)*

### 3.3 Explicit Smuggling & Leaks in `v2/`

1. **`decode` primitive smuggling (`v2/ops.lisp:249-258`):** Defines scalar-broadcast vector addition `((:seq :int) :int)` and elementwise vector addition `((:seq :int) (:seq :int))` as **1-node, 1-work-unit, fuel-exempt primitives**. Injected by `residual-proposals`, they solve `inc-all` as `(decode x0 1)`, `dbl-all` as `(decode x0 x0)`, and `zip-add` as `(decode x0 x1)` --- bypassing `tabulate` lifting, skipping $O(L)$ work/fuel metering, distorting MDL bit lengths ($\sim 12$ vs. $\sim 45+$ bits), and violating §7.1's line (*"encode the shape of a container, never the content of a domain"*).
2. **Operator/type hardcoding in routes:** `residual-proposals` injecting `'*` regardless of `*grammar*`; `aggregate-route`, `where-route`, `fold-route`, and `gather` hardcoding `:int`, `(length xs)`, and probe pool `(0 1 -1 2)`.
3. **Observed-evidence elimination:** `projection-route` (`v2/synth.lisp:1593-1599`) exclusively discards all competing routes based on an unbudgeted size-2 observation.
4. **Benchmark circularity:** `v2/gates/sufficiency.lisp` padding training rows against mutated ASTs of this kernel's own `references.sexp` using `:held-out` rows.

---

## 4. Soundness, Elegance vs. Plans, and the Homoiconic / Reentrant / Reflective Ideal

### 4.1 Where `v2/` Is *Better* Than `plan_v2c.md` and `plan_v2c_audit.md`

1. **Ranked in-place multi-pass deferral + exact `window-blocks` (`v2/store.lisp:405-623`):** Replaces `plan_v2c.md` §7.2's round restarts and 3:1 reserve with zero re-evaluation, zero reserve tax, exact smallest-first ordering, and zero lost answers (structurally resolving Risk 14).
2. **Stronger plain control (`arm 2` ahead `:without` comparison):** Closes the evaluation gap noted in `plan_v2c.md` §8.7 and avoids final-layer RAM storage altogether.
3. **Exact $2^{-20}$ binary-grid cost quantization (`v2/ops.lisp:80-88`):** Keeps `double-float` level sums/differences exact without rounding drift under fractional prices.
4. **Weak-value hash-consing + `term-key-hash` + `compact-terms` (`v2/terms.lisp:26-60`):** Diagnosed and eliminated SBCL's 4-element `equalp` list-hash cliff (`57%` runtime cost) and weak-table GC overhead.
5. **Leaner arithmetic base & OOM-safe incremental `tabulate`/`where` (`v2/ops.lisp:140-242`):** Omits `neg`, `min`, `max`, `and`, `or`, `not` that `tg-probe.lisp` granted, and hits fuel before OOM on giant lengths.
6. **Mutual-information integer word scoring (`told-bits`, `v2/vocab.lisp:142-146`):** Fixes §6.5 step 4's degenerate 2-label integer words (`33% -> 49%` deferral on integer targets).

### 4.2 Sixteen Verified Correctness, Soundness, and Accounting Bugs

| Sev | Location | Concrete Bug & Impact |
| :--- | :--- | :--- |
| **CRIT** | `v2/store.lisp:130, 171-183, 541` | **Type-blind `bank-table` / `lookup`:** Mixes all types in one hash table checking only `col=`. `:int` vs. `(:gf p)`, empty `(:seq T1)` vs. `(:seq T2)`, and `:bool` vs. `(:tuple)` silently collide, dropping classes from `bank-by` and firing cross-type `on-collision`. |
| **CRIT** | `v2/synth.lisp:97, 974-980`; `v2/task.lisp:102-113` | **`*use-early-comparison* = t` blinds `find-rival`:** Winning level is never stored in `bank`, so `*alternates*` is empty at the winning level --- **directly causing the `task-0091` impostor regression in X4**. Compounded by global `*alternates*` capped at 2 (`synth.lisp:143`) where trivial algebraic collisions (`(+ y x)`) evict behavioral rivals. |
| **CRIT** | `v2/synth.lisp:516-517, 1729` | **`confirm-limit` set before `problem-spent` updates:** `offer` computes `confirm-limit` from pre-step `spent`, then `step-problem:1729` adds the step's cost, immediately exceeding `confirm-limit` and accepting non-strict fits with **zero confirmation steps**. |
| **CRIT** | `v2/store.lisp:35-39` | **`subspace` fault-truthiness bug:** `when (svref mask r)` treats every `status` struct (`fault`, `fuel-out`, `pending`) as truthy, silently including faulted rows in the TRUE subspace (disagreeing with `if`). Must test `(eq t ...)`. |
| **HIGH** | `v2/values.lisp:58-59, 78-79`; `v2/eval.lisp:18` | **Broken `cell=` & `cell-hash` on closures / `pending` capturing sequences:** CL `equal` compares `simple-vector` (`:seq`) by `eq`, so identical closures capturing non-`eq` equal sequences never compare `cell=`. |
| **HIGH** | `v2/terms.lisp:81-94, 172-182, 231-246` | **Prices baked into `EQ` identity + capture-unsafe `substitute-term`:** Identical terms under different `*prices*`/`*constants*` are not `EQ` (breaking `match-pattern`, `derivable-p`, memos); `substitute-term` rewrites bound `:lam` variables without shadowing; `parse-term` fails round-trip on `(:seq :bool)`, nested `:seq`, and `:fn`. |
| **HIGH** | `v2/laws.lisp:154-164` | **`collect-laws` drops independent laws:** Tests 1-step `rewrite-step` on `later` instead of `derivable-p`; whenever `term<` orders `new < rep`, `cls-term` stays `rep` and all subsequent collisions involving that class are discarded as "instances". Also `term<` depends on GC-sensitive `term-id`. |
| **HIGH** | `v2/reorient.lisp:211-224`; `v2/probe.lisp:95-128` | **Unsound solver certification & circular fuzzing:** `certify-solver` attests `unique-guard` checking only `:sound` (ignoring `:unique`); `test-solver` never tests off-image `(k, c)` pairs and certifies guards with `guarded = 0`. |
| **HIGH** | `v2/synth.lisp:537-588, 1294-1312` | **`install-lookahead` disabled by `index-route` & stale/unsound:** `index-route` leaves an unclosed check-problem on the shared bank so `install-lookahead:583` returns `nil` forever; `type-reach` hardcodes op cost `1`; cached `reaches` goes stale when new types enter the bank. |
| **HIGH** | `v2/evidence.lisp:24-39` | **Non-transitive certificate invalidation:** `term-operators` walks only direct AST heads; redefining helper `g` called inside library op `f` does **not** lapse certificates on `f`. |
| **HIGH** | `v2/synth.lisp:454, 1076, 1596`; `v2/ledger.lisp:50-52` | **Budget & evidence violations:** Uncharged `defer`/`skip`/multi-pass work and post-hoc `(charge-reads)` cause `+9.6M` cell overruns in X4; `projection-route` runs unbudgeted; distractor `aggregate` routes share `:owner p` and can close `p` as `:underdetermined`; `pay-debt`/`enumerate` double-charge on `with-work-limit` cutoff. |
| **HIGH** | `v2/synth.lisp:662, 838`; `v2/store.lisp:246` | **Blocked inverses & arity-4 crash:** `leaf-route:838` filters `cls-type = target-type` before `try-inverses` (blocking heterogeneous inverses); `try-inverses:662` rejects unary/3+-ary solvers; `apply-op-column:246` crashes via `ecase` on strict ops of arity 0 or $\ge 4$. |
| **HIGH** | `v2/task.lisp:175-185`; `v2/synth.lisp:1519` | **`hold-back` contradicts spec & leaks `*classes-stored*`; `tuple-route` kills `leaf-route`:** `hold-back` computes `status` before checking held-back rows (returns `:solved` on failure) and leaks `*classes-stored*`; `tuple-route:1519` sets `problem-undetermined = t` on one bad slot, killing `leaf-route`. |
| **MED** | `v2/codec.lisp:41-46, 95, 170-182` | **Phantom overload bits & type-unsound `:fn` decode:** `overloads` reads unfiltered `*opdefs*`, charging +1 bit forever after any out-of-scope library task shares a primitive's name; `read-value` for `:fn` omits checking `(op-res op) = (third type)`. |
| **MED** | `v2/synth.lisp:1082-1100` | **Shared-bank deferral collision:** Multiple problems sharing one bank (`root` + `length-problem`) overwrite each other's `bank-marks`/`bank-ranks`/`bank-cursor`. |
| **MED** | `v2/ops.lisp:170, 176`; `v2/values.lisp:144` | **Arithmetic / status edge cases:** Truncating `/` with Euclidean `mod` breaks $a = b(a/b) + (a \bmod b)$ for $a < 0$; `(:gf p)` never checks primality; `cell=` omits `fuel-out-p` fallback and equates two `*fuel-out*` cells in `certify-equation`/`fuzz-equal`; `element-column:65` crashes on status index `i`; `primitive-fnval` breaks laziness of `if`/`try`. |

---

### 4.3 Assessment Against the Homoiconic, Reentrant, Reflective Ideal

Scoring `v2/` fairly against the staged criteria of `plan_v2c.md` §11.3 and `plan_v2c_audit.md` §2.5.1:

#### A. Homoiconicity ("Extended from Code to Data Layout")
- **Met for Stage B:** Multi-hole Boolean term requirements with literal pullback substitution (`pull-back`, `meets-requirement-p`, `satisfies-p`, `v2/synth.lisp:334-415`) and the 6 container primitives (`tabulate`, `fold`, `scan`, `where`, `length`, `at`) plus `gather` in the object language (`v2/task.lisp:17`).
- **Divergences & blockers for Stages C--D:**
  1. **`:code` values were removed (`v2/values.lisp:7-13`):** A homoiconicity regression relative to `v1`; `:fn` values are opaque host closures; `:hole` terms cannot inhabit cells or encode through `codec.lisp:88`.
  2. **Maps are not first-class columns (`v2/store.lisp:11-58`):** `space` hardcodes a single `parent` + `pmap` vector, restricting $\mathbf{FinSet}$ to rooted trees --- no endomaps for lag/recursion (`§5.2`, `§5.4`), no multi-parent pullbacks for X9 (`§5.9`), no partial maps ($\mathbf{FinSet}_\bot$), and no parameterized monoidal pushforward $m_{(e,\oplus)}$ in `collect` (`plan_v2c_audit.md` §1.3.5 #1).
  3. **Structural routes refuse pulled-back requirements:** `make-routes:1604, 1608` gates every structural route on `(problem-target p)`, preventing structural pullbacks from composing.

#### B. Reentrancy (Two-Timescale Store Reentrancy Without an Interpreter Tower)
- **Met in outline:** Offline `reorient` and `build-vocabulary` write tables that online `synth` reads in $O(1)$ without nested meta-search.
- **Divergences & blockers:**
  1. **Not host-reentrant:** Process-global mutable `*opdefs*`, `*ops*`, `*definition-versions*`, `*terms*`, `*work-limit-ledger*`, `*classes-stored*`, `*alternates*`, `*task-problems*`, `*label-counts*`, `*defer-counts*`, `*offers-refused*`. Calling `define-op` inside a nested search flushes global `*ops*` (breaking outer `EQ` term identity) and lapses outer certificates; inner `with-work-limit` disables outer limits (`v2/ledger.lisp:28, 34`); `define-op:71` silently overwrites primitives on signature collision.
  2. **Zero self-initiated agenda (`§7.5`):** `laws.lisp`, `reorient.lisp`, and `vocab.lisp` all bypass `synth.lisp` and are triggered only by external gate scripts --- repeating `v1`'s §2.4 failure. `laws.lisp` output is never read by `synth.lisp`; `*solvers*` holds only 4 hardcoded arithmetic ops from `gates/common.lisp` (never library ops) and yields $\sim 0\%$ gain under strict tree-size confirmation.
  3. **Missing pre-insertion `can-reach` hook (`v2/store.lisp:533-548`):** Prevents implementing `plan_v2c_audit.md` §2.5.3's Monotonicity RAM Rule for value-dependent or `G1` column-homomorphism pruning before inserting into `bank-table`.

#### C. Reflection ("The Search as a Space")
- **Met for Stage B:** Within-space class sharing (`ensure-bank`) and structured `fault` cells (though nothing yet consumes fault details to learn totality guards).
- **Divergences & blockers:**
  1. **Zero derivation space & opaque lexical closures:** `route` (`v2/synth.lisp:189-193`) is three anonymous lambdas; the entire derivation tree (`length`/`element`/`step`/`start` subproblems and `leaf-route`'s 20+ mutable locals) is trapped inside closures. Search events emit unstructured English `*task-notes*` strings that gate scripts literally parse (`v2/gates/x3.lisp:111-115`, `v2/gates/x4.lisp:82-93`)!
  2. **No Stage C replay, operator counts, or utility ablation yet:** Retrofitting Stage C's agenda/replay and Stage D's derivation space onto closure-encapsulated `synth.lisp` will require refactoring every route unless addressed while the kernel is still $\sim 4.8\mathrm{k}$ LOC.

---

## 5. Prioritized Remediation Plan & Open Decisions

### Phase 1 --- Fix Critical Soundness, Accounting, and Contract Bugs First
1. **Store & Values:** Key `bank-table`/`lookup` by `(type, col)` (`v2/store.lisp:171`); fix `subspace` to `(eq t (svref mask r))` (`:37`); fix `cell=`/`cell-hash` on `fnval`/`pending` (`v2/values.lisp:58-59`); support arbitrary arity in `apply-op-column` (`v2/store.lisp:246`); decouple `*prices*`/`*constants*` from `EQ` term identity and make `substitute-term` capture-avoiding (`v2/terms.lisp:81-94, 172-182`).
2. **Synthesizer & Rival Check:** Restore rival detection under `*use-early-comparison* = t` (fixing the `task-0091` impostor regression) and scope `*alternates*` per bank; fix `confirm-limit` timing (`v2/synth.lisp:516-517, 1729`); fix `index-route` disabling `install-lookahead` and stale `reaches` (`:537-588`); fix `hold-back` status and `*classes-stored*` isolation (`v2/task.lisp:175-185`); stop `tuple-route` from closing `p` while `leaf-route` is open (`v2/synth.lisp:1519`); fix `projection-route` exclusivity and unbudgeted enum (`:1596-1599`); fix `try-inverses` type/arity gates (`:662, :838`) and make `gather` polymorphic `(:seq ?a)`.
3. **Algebra, Probing, Evidence & Codec:** Use `derivable-p` in `collect-laws` (`v2/laws.lisp:159`); check `:unique` in `certify-solver` (`v2/reorient.lisp:218`) and charge forward table work; test arbitrary off-image `(k, c)` pairs and require `guarded > 0` in `test-solver` (`v2/probe.lisp:95-128`); make `evidence.lisp` dependency tracking transitive; filter `codec.lisp:overloads` by `in-scope-p` and check `(op-res op)` on `:fn` decode; fix `pay-debt`/`enumerate` double-charging on `with-work-limit`.
4. **Tests & Gate Exit Codes:** Add regression tests for every bug above plus the missing README-claimed defect tests, `try-inverses`, `correction-bits`, `library.lisp`, and budget obedience; make all gate scripts exit non-zero on failure.

### Phase 2 --- Make Experiment X4 Clean, Fair, and Decisive
1. **Fix route cost predictions:** Calibrate predicted cells/step across routes (accounting for inner `ev` cost of library ops and `meets-requirement-p`) so `other-banks` stop wasting `59.5%` of X4 cells on wrong routes --- with zero battery-specific weights.
2. **Fix `vocab.lisp` build cost & generality:** Replace exhaustive size-5 enumeration (`581M` cells / `16 s`) with direct random depth-2 stratified sampling (`< 0.5 s`); decouple per-type word selection (independent integer words + direct cross-type `group-by`, $H_{\mathrm{out}} > 0.05$, symmetric $\mathrm{NMI} < 0.65$); enable sequence two-part words; keep transition counts for SoftMDL ordering; fix shared-bank deferral collisions; wire held-answer label look-ahead (`§7.2` step 4) and `fast-tables` filtering/ordering into `compare-level`; bill lookup reads accurately within budget (no `+9.6M` overruns).
3. **Fix benchmark integrity:** Remove `:held-out` leakage and kernel-AST circularity from `v2/gates/sufficiency.lisp`; hold out 5--10 genuine non-alias functions from X4's `counts` split for cold-start evaluation; run X4 on **X3's lifted tasks + 30 distractors** alongside the flat battery; fix `aggregate-route` to allow `(min (length x0) (length x1))` so X3's `seq-corr` is judged honestly.

### Phase 3 --- Hold the Architectural Line Before Stages C--D
1. **Demote `decode` smuggling & restore Kraft MDL:** Meter `decode` honestly (or retire hardcoded vectorized `+` in favor of learned library entries), implement per-type sequence `correction-bits` (`§6.1`), and upgrade `codec.lisp` to usage-weighted Kraft-valid MDL acceptance (`§7.1` #5) with solution replay (`§7.2` step 1).
2. **Make routes inspectable and reentrant:** Decompose the 307-LOC `leaf-route` closure and route structs into explicit inspectable state (and encapsulate global `*opdefs*`/`*ops*`/`*terms*` environments) so Stage C's **agenda** and Stage D's **derivation space** sit cleanly on top of the store.

---

### Four Open Decisions Requiring Owner Input

1. **Bug-fix stop first?** Pause X4 tuning to land Phase 1 (the 16 correctness/accounting bugs + contract tests + non-zero gate exit codes) before trusting new X4 measurements?
2. **X4 gate decision:** Fix route-cost calibration and the missing §6.5/§2.5.4 vocabulary pieces and re-run X4 (including on X3's lifted tasks + true cold-start holdouts), or invoke `plan_v2c.md:1443`'s stop-rule on §§6.4--6.5 as-is?
3. **Smuggling & X3 strictness:** Demote/meter `decode` and move acceptance to usage-weighted Kraft-valid `codec.lisp` MDL before X5, and tighten X3's `seq-corr` / conditional gate checks before Stage C?
4. **Preventing `v1` relapse:** Refactor `synth.lisp` (`1,742` LOC, 26 globals, 307-LOC `leaf-route` closure) into inspectable, reentrant route state now, before Stage C's agenda and Stage D's derivation space land?


---

## 6. What Performant Reflection Subsumes (and What It Cannot)

A natural architectural question before executing Phases 1--3 is how many of the lower-level tuning, calibration, and policy problems identified in Sections 1--5 would be **subsumed automatically** if performant reflection (`plan_v2c.md` §7.4--7.5; `plan_v2c_audit.md` §2.5.1) were brought forward rather than solved by hand.

### 6.1 What "Performant Reflection" Means Here

In `plan_v2c.md` §7.4 and `plan_v2c_audit.md` §2.5.1, reflection is strictly **two-timescale and store-mediated** --- never a meta-interpreter running inside the inner candidate loop:

1. **Cheap online logging ($O(1)$ per step, not per candidate):** The Derivation Space $\mathcal{D}$ is an ordinary `Space` in the store with one row per posed problem or route step (thousands of rows per task, not millions), carrying columns `(parent, route_kind, problem_type, input_labels, target_labels, context_size, predicted_work, actual_work, elapsed_ns, classes_created, outcome, solution_bits, fault_summary)`.
2. **Offline self-query via existing store primitives:** Between tasks on the agenda (`§7.5`), the kernel runs its own `group-by`, `dependency`, empirical frequency counts, and held-out ablations over $\mathcal{D}$ and its probe spaces, writing small calibration and policy tables back to the store.
3. **Frozen $O(1)$ online reads:** During a task, the synthesizer reads those precomputed tables in $O(1)$ with all exchange rates and weights frozen, preserving exact budget-slice determinism (`§7.1`).

### 6.2 Point-by-Point Subsumption Matrix

Evaluating every lower-level tuning, calibration, mechanism, and remediation item from Sections 1--5 against performant reflection yields four sharp categories: **Fully Subsumed** (hand-tuning becomes throwaway work), **Partially Subsumed** (reflection eliminates all magic knobs once the clean substrate exists), **Diagnosed Only** (reflection exposes the waste on $\mathcal{D}$ but cannot synthesize the faster Lisp algorithm), and **Hard Prerequisite** (reflection cannot fix it and actively breaks or amplifies bugs if run on top of it).

| # | Lower-Level Tuning / Remediation Item | Status | Exact Role of Performant Reflection & Remaining Engineering |
| :--- | :--- | :--- | :--- |
| **1** | **Route cost prediction calibration** (`tabulate` $9.4\times$, `aggregate` $10.8\times$, `fold` $21.5\times$ vs. `leaf` $3.9\times$; `v2/synth.lisp:794`, `anatomy.txt`) | **Fully Subsumed** | One `group-by` over `route_kind` on $\mathcal{D}$ computes $\hat{\mu}(r) = \sum \mathrm{actual\_work} / \sum \mathrm{predicted\_work}$ (and per-op mean inner `ev` cost $\bar{c}(f)$ from probe rows), automatically eliminating the $2.4\times$--$5.5\times$ cross-route distortion as new library functions enter scope, with zero hand weights. |
| **2** | **Route / construct priority** (`59.5%` cells wasted on non-leaf routes in X4; `v2/README.md:388-405`) | **Fully Subsumed** | Directly implements `plan_v2c.md` §7.2 Control & §7.4: a `group-by` on $\mathcal{D}$ mapping `(problem_type, input_labels, target_labels)` to empirical route success rate and expected work builds **context-sensitive construct tables**. Prioritizes `leaf` on flat compositions and `tabulate`/`select` on lifted tasks without overfitting either benchmark. |
| **3** | **Lookup-vs-cell ledger exchange rate** (2 ns `:label` reads billed 1:1 with 50--500 ns cells; `110M`--`156M` cell tax; `v2/synth.lisp:915, 921`) | **Fully Subsumed** | Recording `(work_kind, units, elapsed_ns)` on $\mathcal{D}$ calibrates the exact relative cost $\kappa_{\mathrm{label}} = (\mathrm{ns/read}) / (\mathrm{ns/cell})$ offline between tasks (frozen during a search to keep budget-slice invariance), removing arbitrary hand conversion constants. |
| **4** | **Mechanism toggles & utility ablation** (the 26 global knobs in `v2/synth.lisp:68-143`: law pruning, `inverse`, `index`, `scan`, `:label-mode`, `:defer-mode`) | **Fully Subsumed** | Directly implements `§7.4` #3 (Attribution by Ablation) and Plan §11.3 Rule 3: offline ablations on $\mathcal{D}$ track marginal yield vs. marginal cost and automatically disable net-negative mechanisms (e.g., law pruning at `0.64x` wall-time on 27 rows, or `inverse` while strict tree-size confirmation holds it back). |
| **5** | **Constant & operator pricing** (`*constants*`, `*prices*`, `gates/constants.lisp`, `gates/naming.lisp`, flat `codec.lisp:99`) | **Fully Subsumed** | Empirical frequencies over accepted solutions in $\mathcal{D}$ yield Kraft-valid $-\log_2 \hat{p}(f)$ operator codes (`§7.1` #5) and smoothed Elias-delta constant prices --- fixing `naming.lisp`'s rejection of `sum-all`/`filter`, stabilizing MDL under distractors, retiring manual `*constants*` sweeps, and fixing unlisted constants costing 1 node. |
| **6** | **Cross-task reuse & fault-guard seeding** (replay `§7.2` step 1, problem memo `§7.4` #1, verb synonyms `audit §2.3 #5`, fault guards `§7.5`) | **Fully Subsumed** (purely reflective) | Exists *only* via reflection: $\mathcal{D}$ + library gives $\le 5$-candidate exact replay, cross-job subproblem memoization, Jaccard verb-synonym warm-starting ($2.16\times$--$2.34\times$ on top of AFTA), and automatic two-label word/guard seeding from recorded `fault` cells (`x = 0`, `len = 0`, out-of-bounds `at`). |
| **7** | **Vocabulary selection knobs** (`words = 6`, `repeat = 0.30`, `max-labels = 8`, `:share` vs. `:bits`, vacuity floor, NMI cap; `v2/vocab.lisp:88, 193-201`) | **Partially Subsumed** | **Subsumed:** scoring and pruning candidate words directly by measured deferral yield and solve-time reduction on $\mathcal{D}$ (including `§6.5`'s route-predicting words) replaces all magic thresholds. **Not subsumed:** reflection cannot conjure words absent from the grammar --- you must still generalize `vocab.lisp` to arbitrary types, independent integer words, and sequence two-part words. |
| **8** | **SoftMDL operator ordering & multi-rank deferral thresholds** (`v2/vocab.lisp:323-325`, `v2/README.md:384`) | **Partially Subsumed** | **Subsumed:** Pass-1 misses recorded in $\mathcal{D}$ calibrate table confidence, rank cutoffs, and targeted re-probing of failing buckets automatically. **Not subsumed:** retaining counts alongside bitmasks in `vocabulary-tables`, wiring `fast-tables` into `compare-level`, and isolating per-problem deferral on shared banks. |
| **9** | **Confirmation ratio & hard search caps** (`*confirm-ratio*`, `*max-size* = 12`, `depth < 2`, `*max-classes*`, residual cap `<= 3`) | **Partially Subsumed** | **Subsumed:** replacing hard caps with budget accounts allocated by empirical route false-positive rate and yield on $\mathcal{D}$ (`plan_v2c.md` §7.4 L955). **Not subsumed:** Kraft validity of the MDL code, root verification soundness, and fixing the `confirm-limit` timing bug (`v2/synth.lisp:516-517`). |
| **10** | **Exhaustive probe waste (`581M` cells / `16 s` in `observe-library`)** | **Diagnosed Only** | Reflection on $\mathcal{D}$ immediately flags negative ROI (`581M` cells for 408 samples, payback $\sim 770$ tasks), **but** cannot rewrite `observe-library` into direct random depth-2 stratified sampling (`< 0.5 s`) without X8-level self-modification. |
| **11** | **Fast-path pruning & metric primitives** (`compare-level` label filter, held-answer label look-ahead `§7.2` step 4, `G1` $\mathbb{F}_p^k$ column homomorphisms, pre-insertion `can-reach` hook `audit §2.5.3`, sequence `correction-bits`) | **Diagnosed Only** (substrate required) | Reflection can automatically choose *when* to activate `G1` pruning (when operators form an exact congruence `Lump = 1.0`) or label look-ahead, **but** the underlying algorithms, `file-candidate` pre-insertion hook, and sequence edit distance must be implemented in the kernel first. |
| **12** | **Expressive & structural substrates** (`aggregate-route` `(min (length x0) (length x1))`, `where-route` `n` leaf, polymorphic `gather`, first-class `space` maps/endomaps/monoidal `collect`, `:code` values, decomposing `leaf-route` closures, encapsulating global tables) | **Hard Prerequisite** | Reflection cannot overcome missing expressive power in routes or spaces. Worse, **exposing route state as inspectable data and fixing host reentrancy (`*opdefs*`, `*ops*`, `*terms*`, `*work-limit-ledger*`) are strict prerequisites for reflection to exist at all.** |
| **13** | **The 16 verified soundness, correctness, and accounting bugs** (Section 4.2) | **Hard Prerequisite** | **Never subsumed; actively hazardous under reflection.** Reflection amplifies corrupted signals: if early comparison blinds `find-rival` (`task-0091`) or `by-counts` ingests impostors, reflection learns to prefer the fastest impostor-producing routes and operators. |
| **14** | **Anti-smuggling & benchmark integrity** (`decode` hardcoded vector `+`, `sufficiency.lisp` `:held-out` leakage & `references.sexp` circularity, X3 `seq-corr` crediting, non-zero gate exit codes) | **Hard Prerequisite** | Reflection rationally exploits whatever shortcuts and objectives are given: if `decode` offers 1-unit, fuel-exempt vector addition, reflection learns to prefer `decode` over `tabulate`; leaky benchmarks corrupt ablation attribution. |

### 6.3 Quantitative Roll-Up and Revised Order of Work

Tallying the lower-level tuning and calibration items in Phases 2--3:

- **6 of 9 tuning/calibration items are fully subsumed** by performant reflection (route cost multipliers, context-sensitive route/construct priority tables, lookup-vs-cell exchange rate, mechanism/knob utility ablation retiring the 26 global switches, usage-weighted operator/constant MDL pricing, plus replay/memo/synonyms/fault-guards).
- **3 of 9 tuning/calibration items are partially subsumed** (word-selection knobs, SoftMDL/multi-rank thresholds, confirmation/depth budget accounts) --- every magic constant disappears once their clean store substrates exist.
- **0 of the 16 correctness bugs, 0 algorithmic rewrites (`observe-library`, `can-reach`, `G1`, sequence `correction-bits`), and 0 benchmark/smuggling fixes** are subsumed; rather, fixing the bugs and exposing inspectable, reentrant route state are the **enabling foundation** for reflection.

**Concrete strategic implication --- stop hand-tuning and invert Phase 2 / Phase 3:**

1. **Skip manual tuning** of route weights (`gates/anatomy.lisp`), flat `*constants*` sweeps (`gates/constants.lisp`), `vocab.lisp` scoring/repetition thresholds, lookup exchange factors, and manual switch ablations. All of that is throwaway calibration that a lean Derivation Space ($\sim 150$--$250$ LOC) subsumes generally across both X3 and X4.
2. **Execute in this tightened three-step sequence instead:**
   - **Step 1 (Correctness & Reentrancy Floor):** Fix the 16 verified bugs (Section 4.2), demote/meter `decode`, clean `sufficiency.lisp`/X3/X4 benchmarks, and encapsulate process-global mutable tables (`*opdefs*`, `*ops*`, `*terms*`, `*work-limit-ledger*`).
   - **Step 2 (Minimal Performant Reflection Substrate):** Replace anonymous route closures in `v2/synth.lisp` with inspectable structs, log one Derivation Space row per route step and solved task (including `predicted_work`, `actual_work`, `elapsed_ns`, labels, and `outcome`), and wire offline `group-by` readers for route cost calibration $\hat{\mu}(r)$, context-sensitive construct tables, usage-weighted `codec.lisp` MDL, and solution replay.
   - **Step 3 (Non-Subsumable Algorithmic Substrates for X4/X5):** Replace `observe-library`'s `581M`-cell enumeration with direct stratified depth-2 sampling (`< 0.5 s`), generalize `vocab.lisp` (all types, independent int words, sequence two-part words, transition counts), add the pre-insertion `can-reach` hook and `compare-level` / held-answer label look-ahead, and let reflection drive all calibration and ablation decisions on clean X3 + X4 tasks.

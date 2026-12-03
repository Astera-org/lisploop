# `lisploop` Design Lineage & Document Map

This file maps where active specifications, research notes, and historical records live, and summarizes the superseded drafts retired from `HEAD` on 3 December 2026 (all preserved in git history at commit `f4339b2`).

## Where Things Live Now

| Path | Role |
| :--- | :--- |
| `v2/` | **Active kernel** (~5,800 LOC Common Lisp), contract tests (`v2/tests/`), gate/measurement scripts (`v2/gates/`, with pinned `library.sexp` and vendored `seqlib.py`), and dated implementation notes (`v2/notes/`). Start with `v2/README.md`. |
| `baselines/` | Recorded `v1`/Stage-0 baselines (`x1/`, `x2/`, `x3/`) verified by `SHA256SUMS` and consumed by `v2/Makefile` (`make gates`). |
| `v1/` | Original frame-guard kernel (~17,800 LOC), libraries, tests, and plans 1–9 kept lean (generated PDFs removed; regenerable via `v1/Makefile`) as reference for X6/X7 and `measure_complexity.sh`. |
| `docs/` | Standing prompts, active architecture spec (`plan_v2c.md`), outside audits, revision notes, and vocabulary measurements. |
| `docs/research/` | Forward-looking literature surveys and technical audit reports informing Stages C–D (X5–X9 and reflection). |
| `docs/archive/` | Owner-annotated PDFs (`plan_v2b_annotated.pdf`, `plan_v2c_annotated.pdf`, `plan_v2c_audit_annotated.pdf`), whose typed notes are transcribed and answered in `docs/revision-notes.md`. |

---

## Chronological Lineage

### 1. Foundations & `v1/` (14 October – 19 November 2026)
- **`docs/prompt4.md`** — Standing 9-pillar research statement (Search, Learned Equivalence, Laws, Algebra, Lifting, Abstraction, Partitioning & Locality, Recursion/Reflection, Vocabulary & Language) plus the original motivating outline.
- **`v1/deprecated/plan.md` .. `plan6.md`** — Early relational index-frame ideas (`plan.md`, `plan2.md`), the switch to unary per-row `frame` requirements (`plan3.md`, `plan4.md`), and the transition to a homoiconic metered VM (`plan5.md`, `plan6.md`).
- **`v1/plan7/`, `v1/plan8.md`, `v1/plan9.md`, `v1/plan9-audit.md`, `v1/architecture2.md`** — Built the 25-module `v1/` kernel (prefix codec, prepaid resumable VM, Galois requirement pullbacks, 3:1 tentative/fallback reserve, finite-field law/solver certification, library anti-unification).
- **`v1/batteries-and-reflection.md`** — Diagnosed growing incidental complexity and proposed bootstrapping `.sexp` batteries and Lisp-3 reflective synthesis over search traces (`v1/messages.lisp`, `v1/experiments/yield-gate.lisp`).
- **Why `v1/` hit a wall:** Audits at commit `df33ed1` (`docs/plan_v2c.md` §2; `docs/research/bootstrap-reflection.md`, `search-engine.md`) showed that unary rows could not natively represent inter-row or index relations, lifting/indexing stayed trapped in host Lisp, 99% of enumerated trees duplicated earlier behaviours, and only 2.5% of library bits came from generic search without hand-written schemas or whitelists.

### 2. The `v2` Redesign Prompt & Superseded Drafts (20–24 November 2026)
- **`docs/plan_v2_prompt.md`** — Motivated rebuilding around a unified topology–geometry substrate with native lifting, reentrancy, reflection over search graphs, and larger search budgets.
- **Three superseded drafts** (retired from `HEAD`; preserved at commit `f4339b2`):
  - **`plan_v2.md` (20 Nov):** Proposed a slotted port-hypergraph (`egglog` + slotted + colored e-graphs + `babble`), ATMS semilattices, and a 256-D VSA/cellular-sheaf geometry bus. Rejected mechanisms (all logged in `docs/plan_v2c.md` Appendix B): VSA superposition/unbinding noise, sheaf cohomology nogoods, 5-extension e-graphs (unsoundly equated `x0 - x1` and `x1 - x0`, AC blowup, `2^n` filter worlds), and symmetry bit refunds violating Kraft's inequality.
  - **`plan_v2b.md` (20 Nov):** Strong diagnosis of `v1/`'s unary frame and missing index frames; proposed columnar attributed C-sets and conditional description length as the bedrock metric, with 6 edge kinds and colored contexts. Its core columnar `(Space, Map, Column)` model survived into `plan_v2c.md`; its extra edge silos and unmeasured estimators were dropped. Owner annotations are preserved in `docs/archive/plan_v2b_annotated.pdf` and transcribed in `docs/revision-notes.md` Part 3.
  - **`plan_v2.tex` (v2.1–v2.4, 21 Nov):** Four rapid self-audit revisions that cut VSA, sheaves, and colored e-graphs, moving toward columnar spaces + open-DAG + law-activated AC flags + Stage 0/1 prototypes in the earlier `v2/` tree (`git show a4e19fa:v2/`). Retired because dynamic AC canonicalization invalidated interned IDs, complexity rose (`19,105` LOC), and Stage 1 flags were left unwired.

### 3. The Active Architecture (`docs/plan_v2c.md`) & Outside Review (24–26 November 2026)
- **`docs/plan_v2c.md`** — Synthesized from 15 parallel audits and a standalone 874-LOC Lisp store prototype (`tg-probe.lisp`), revised on 25–26 Nov. Factors execution into four nouns (**Space**, **Column** [including maps], **Term**, **Class**), pairs exact extensional classes within a space with budgeted search across spaces (§5.9), unifies geometry and vocabulary as conditional description length at two resolutions (values and coarse quotient labels, §6), and defines Stages A–D and experiments X1–X9 (§11).
- **`docs/plan_v2c_audit.md`** — Outside mathematical review identifying the store as an indexed DFTA / attributed C-set, proposing monoidal pushforward (`collect` under an aggregate), diagnosing the Lawvere quasi-metric and Kraft-sum defect in `v1`'s `correction-bit-size`, and introducing quotient words, verb tables, and two-timescale store-mediated reflection (§2.5).
- **`docs/revision-notes.md`** & **`docs/measurements-words.md`** — Record every owner margin note from `docs/archive/*_annotated.pdf`, every verified/rejected claim from the outside review, and the full vocabulary/memory benchmark data behind `plan_v2c.md` §8.7.

### 4. Implementation of `v2/` & Transition to Reflection (27 November – 3 December 2026)
- **`v2/`** was written from scratch from `docs/plan_v2c.md` (~5,800 LOC, 84 tests). Gates X1–X3 passed (`v2/notes/gates-x1-x2-x3.md`), and X4 was built and measured (`v2/notes/x4.md`).
- **`docs/plan_v2c_x4_audit.md` (2 Dec)** — Independent audit of `v2/` at X4. Plain bugs were fixed and tested (`v2/notes/audit-2026-12-02.md`, `v2/tests/audit.lisp`), owner rulings landed (`v2/notes/rulings-2026-12-02.md`), and §6 (*What Performant Reflection Subsumes*) motivated pulling **X7 (Reflection)** forward ahead of further manual X4/scheduler tuning.
- **3 December milestones:** Derivation space (`v2/record.lisp`) and three store-native readers (`v2/reflect.lisp`) built; per-operator cell-cost prediction fix landed (`v2/notes/scheduler-predictions-2026-12-03.md`); X4 gate relaxed pending harder tasks (`v2/notes/x4-gate-relaxed-2026-12-03.md`). Current status and open reflection decisions live in `v2/README.md`.

---

## Surviving Research Reports (`docs/research/`)

| File | Why Kept (Future Work Informed) |
| :--- | :--- |
| `lit-discrete.md`, `lit-search.md`, `lit-geometry.md`, `lit-abstraction.md` | Literature baseline and maturity checks across e-graphs, enumeration, guards, abstraction, geometry, and abstract-value synthesis. |
| `cross-space.md` | Experimental design and measurements for colour refinement + backtracking map search (**X9**). |
| `bootstrap-reflection.md` | Provenance audit of `v1/`'s library and reflection plumbing (**X5**, **X7**). |
| `search-engine.md` | Inventory of `v1/`'s 158 hard-coded search decisions targeted by reflection (**X7**, `plan_v2c.md` §7.4). |
| `core-repr.md`, `laws-library.md`, `empirical.md` | Technical reference audits of `v1/` cited throughout `docs/plan_v2c.md`. |

*Open terminology note preserved from the editorial clarity pass:* "depth two" in `docs/plan_v2_prompt.md` originally referred to depth-2 operator experiments (`v1/deprecated/plan.md`), whereas X6 in `docs/plan_v2c.md` §5.4 / §11.2 uses it for spaces whose rows range over functions; keep both senses distinct when designing X6.

---

## Retrieving Retired Files from Git History

Nothing was lost from git history. Key reference commits:

- **`f4339b2`** — Tree immediately prior to the 3 December directory cleanup. Holds `plan_v2.md`, `plan_v2b.md`, `plan_v2.tex`, and the full `plan_v2c_audit/` directory (including `proto/tg-probe.lisp`, `verify-review/`, `verify-quotients/`, `cross-space/`, `scripts/`, `round3/`, and the editorial `factcheck*`/`clarity*`/`docs-*` reports).
  - Example: `git show f4339b2:plan_v2b.md`
  - Example: `git archive f4339b2 plan_v2c_audit/cross-space | tar -x -C /tmp/xs`
- **`65d1df2`** & **`a4e19fa`** — Pre-rewrite `v2/` (Stage 0 / Stage 1 modifications on top of `v1/`); `baselines/Makefile` uses `65d1df2` to rebuild X3.
- **`df33ed1`** — Original root `v1/` kernel commit cited by `plan_v2.md`, `plan_v2b.md`, and `plan_v2c.md`.

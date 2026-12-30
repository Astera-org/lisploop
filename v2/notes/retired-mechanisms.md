# Retired Kernel Mechanisms (Placeholder — Import into V3 Doc Structure)

> **Placeholder note:** This log records mechanisms retired from the `v2` runtime kernel and the rationale for each removal. Fold these entries into the `v3` documentation layout once imported.

## 1. Operator-Table Homomorphism Discovery (`discover-operator-analogies`, `ensure-op-homomorphisms`, `clique-route` `h-filters`) — U5

- **Removed from:** `v2/reorient.lisp` (`sym-catalog-analogies`, `analogy-probe-maps`, `verify-homomorphism-fresh-p`, `check-analogy-pair`, `discover-operator-analogies`, `ensure-op-homomorphisms`), `v2/synth.lisp` (`build-clique-hom-filters`, `eval-cached-hom-col`, `clique-hom-admits-p`, `collect-clique-level-hits` double-pass, `clique-route` filter sort).
- **Standalone probe preserved at:** `v2/gates/x9.lisp` (Clause 2 of `make -C v2 x9`).
- **Why retired:**
  1. **Net-negative in its sole live synthesis consumer (`clique-route`):** `clique-route` already delegates to `try-partner-inverse`, which inverts `exploded-qsolver`s and probes banks in $O(1)$ (`lookup-guarded-partner` / `read-class`). On `:exact` qsolvers (e.g. `cat`), `clique-hom-admits-p` ran *after* exact verification—a 100% tautology. Worse, `collect-clique-level-hits` re-ran the full `join-clique-qsolver` loop a second time unfiltered on every non-hit level whenever `h-filters` was non-nil (`+10.2%` cells on `p2-cat-7op`, `+1.9%` on `p2-zsub-7op`).
  2. **Subsumed across all active synthesis roles:**
     - *Redundancy pruning (e.g. De Morgan `-(max a b) = min(-a, -b)`):* handled automatically by observational-equivalence column hashing in `make-bank` / `enumerate`, plus pre-eval local symmetry pruning (`symmetric-redundant-candidate-p`) and verified rewrite mining (`discover-x6-laws`).
     - *Coordinate / chart transport:* handled directly for unary non-local bijections $(\Phi, \Psi)$ by `audit-one-dual-chart` + `dual-chart-hof-picks`, without needing binary operator pairs.
     - *Target scalar/quotient invariants (`length(Y)`, `sum(Y)`, `mod(Y, 2)`, unary `*library*` projections):* handled directly on the task's `(X, Y)` rows by `tabulate`'s `length-problem` and `install-law-projection-watcher` (`v2/law.lisp`) + `bb-promote-parked-laws!` (`v2/propagator.lisp`).
  3. **Unwired general endomorphisms:** General operator-table dualities (`f(op1(a, b)) = op2(f(a), f(b))`) require both `op1` and `op2` already in scope and had no synthesis route consuming them outside Gate X9 Clause 2.

## 2. Object-DSL `(defop experiment ...)` & `synthesize-experiment-guard` — P4

- **Removed from:** `v2/ops.lisp` (`*record-cell-trials*`, `eval-cell-experiment`, `eval-term-experiment`, 4 `defop experiment` wrappers), `v2/store.lisp` (`log-cell-trial`), `v2/library.lisp` (`exp-guard-sexp-p`, `:exp-guard` branch in `compile-entry-guard-sexp`), `v2/reflect.lisp` (`collect-exp-guard-probe-roots`, `synthesize-experiment-guard`), `v2/synth.lisp` (`eval-exp-guard-on-root`).
- **Retained & strengthened:**
  - Host `run-experiment` (`v2/store.lisp`) + memoized `bb-ask-experiment` (`v2/propagator.lisp`) remain the active engine for algebraic discovery, Erlang equivariance, X6 laws, X5 Hora, fault witnesses, and `:oracle` interventions (`v2/task.lisp`).
  - Added passive prefix-pair supervision (`fold-prefix-pairs` + `make-prefix-fold-step` in `v2/synth.lisp`) so `fold-route` turns 1-step prefix chains $xs_b = xs_a \mathbin{+\!+} [v]$ into targeted supervised step subproblems (unlocking conditional folds like `max(xs)` and Horner recurrences).
- **Why retired & design note for V3:**
  1. **Starved Tier-4 fallback:** `defop experiment` was outside `*grammar*` and only used by `synthesize-experiment-guard`, which never saw task target `Y`, lacked `at`/`fold`/arithmetic, and duplicated Tiers 1–3 (`exp_defined`, `exp_nonconst`, `exp_novel`).
  2. **Closed-math proofs vs. black-box probing:** Probing a known term on a finite grid finds *empirical identities* (already handled by `discover-x6-laws`, `reorient.lisp`, and `reflect.lisp`), not quantifier-manipulating algebraic proofs—those require symbolic rewrite/equivalence saturation (`e-graphs` / `laws.lisp` + HOF abstraction) rather than wrapping `apply-fn` in a DSL op.
  3. **Active oracle questioning:** Learning *which* queries to ask an external `:oracle` (e.g., querying prefixes to expose `fold` states, or maximally informative rival-splitting inputs) belongs in a question-selection policy over `bb-ask-experiment` / `:oracle` (`v2/task.lisp`), not inside ground program terms.

## 3. Bespoke 1-Hole HOF AST-Walker Pullbacks (`pull-hof-where-extremum`, `pull-hof-at`, `pull-hof-exploded-at`, `known-seq-index-fiber`, `pull-hof-scan`, `pull-hof-order-by`, `pull-hof-seq` `where`/`gather+where`) — Phase 2 (Generalized X2)

- **Removed from:** `v2/synth.lisp` (`where-extremum-cell`, `valid-where-extremum-p`, `pull-hof-where-extremum`, `scatter-exploded-at-fiber`, `write-exact-slice-subfib`, `group-slice-index-fiber`, `known-seq-index-fiber`, `pull-hof-exploded-at`, `pull-hof-at`, `scan-step-acc`, `pull-hof-scan`, `pull-hof-order-by`, `seq-spine-lengths`, `hof-row-fiber`, `where-call-args`, and the `where` / `gather+where` branches of `pull-hof-seq`, shrinking `pull-hof-node` by `-50%` EffCog and `-49%` AST).
- **Replaced by:** Generalized X2 traced-execution witness learning (`learn-hof-witness` / `ensure-hof-witness` in `v2/reorient.lisp`) + uniform polymorphic relational-fiber interpreter (`apply-hof-witness` in `v2/synth.lisp`), persisted as `:hof-witness` `:INSTANCES` in `v2/prelude.sexp` and pre-warmed on reflected `:hof` entries in `install-reflected-state` (`v2/reflect.lisp`).
- **Retained in `pull-hof-node`:** Multi-hole repair routes (`pull-hof-try`, `pull-hof-if`), `pull-hof-tabulate` (for `dual-chart-hof-picks` and fallback), `pull-hof-prefix-fold` (for prefix-pair fold supervision), and `pull-hof-solver` (for general `:op-fiber` algebraic spines).
- **Why retired:**
  1. **Closed the bespoke-walker patch treadmill:** Every new 1-hole higher-order combinator (`min_by`, `arg_min_or`, `update_at`, `sort_by_desc`, `rev_order_by`, `top_k_by`, `drop1(win2)`, `rev(win2)`, `scan_hof`, etc.) previously required hand-writing another AST-specific `pull-hof-*` case in `v2/synth.lisp`, and still failed whenever a composition altered the AST shape (e.g. `sort_by_desc = (order_by xs (lambda (v) (- 0 (f v))))` or `rev_order_by = (rev (order_by xs f))`).
  2. **Purely data-driven, polymorphic, and empirically honest:** `learn-hof-witness` probes any 1-hole HOF with random lookup-table closures via metered `run-experiment`, learns exact, candidate-domain, and within-row pairwise `:ord` Horn implications over 48 trace rows + 96 held-out validation rows, stores them as pure sexps (automatically rank-1 polymorphic over `:int`, `:bool`, `:tuple`, `:seq`), and honestly returns `nil` on non-invertible combinators (`fold_map`). Empirical validation even caught tie-breaking differences between `sort_by_desc` (preserves strict `<`) and `rev_order_by` (refutes strict `<` on duplicate elements, keeping sound non-strict `<=`).

## 4. Earlier Retirements in This Cleanup Pass (Brief Index)

- **Global `reflect-policy` table (U4):** Retired from `v2/reflect.lisp` / `v2/synth.lisp` / `v2/kernel.lisp` (`kernel-name-counts` retained for operator ordering/pricing); replaced by static `*targetless-route-prior* = 4` + live intra-episode blackboard Hora/Noun signals wired into `route-pid` / `problem-pid` and open exploded L1 banks.
- **`try-lifted-seq-inverse` + 5 single-caller helpers (P2):** Retired from `v2/synth.lisp` (`0.0005%` hit rate across `2.22M` calls, `0` genuine solves lost); subsumed by `tabulate`/`scan` + scalar `try-one-inverse`, Stage-0 Prelude `zip_with`, and reflected HOF pullback composition (`test-reflected-hof-subsumes-lifted-seq-inverse`).
- **Hand-authored Stage-0 / Stage-1 curricula in `multipass` (U2) & underdetermined `train-memo` fits in `x7` (P3):** Removed `charts-stage1` and `physics-stage0` injection from `v2/gates/multipass.lisp`; restricted `train-memo` in `v2/gates/x7.lisp` to `:status :solved`.

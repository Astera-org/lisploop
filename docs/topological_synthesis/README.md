# Reproduction & Audit Runner for `docs/topological_synthesis.md`

All scripts in this directory load `v2/` read-only in memory via `*load-truename*` (`common.lisp`), meter every candidate evaluation in `v2`'s deterministic cell ledger, and leave `v2/`, `v1/`, `baselines/`, and `docs/datasets/` untouched.

## Quick Start

```bash
# Run all 4 suites in parallel (~3m on multi-core SBCL):
bash docs/topological_synthesis/run.sh parallel

# Or run individual suites:
bash docs/topological_synthesis/run.sh cdcl-proxy   # §2.3 & §4.3 (~1.5s)
bash docs/topological_synthesis/run.sh dual         # §3.3 & §3.4 (~18s)
bash docs/topological_synthesis/run.sh levelset     # §3.4 (~1s)
bash docs/topological_synthesis/run.sh cuts         # §5.3 & §5.4 (~3m)

# Measure code complexity (457 cccc points total, max: 98):
./measure_complexity.sh docs/topological_synthesis
```

## File-to-Section Audit Map

| File | Report Section | What It Measures | Headline Deterministic Numbers |
|:-----|:---------------|:-----------------|:-------------------------------|
| `common.lisp` | All | Repo-relative `*load-truename*` loader for `v2/gates/common.lisp` and `v2/gates/ladder.lisp`. | `0` patches to `v2/`. |
| `exp_cdcl_and_proxy.lisp` | §2.3 (`Exp C1`) & §4.3 (`Exp C2`) | **C1:** Exact DP syntactic tree counts & width-2 syntactic nogood share vs. `v2` semantic `bank` over 60 typed op instances. **C2:** 75-state 4-word proxy DFTA built from 1,200 stratified probes + multi-step backward BFS (`h_bwd`) vs. 1-step horizon (charging full plain fallback on any miss). | **C1:** Nogood share `25.0% -> 0.148%` by size 5; OE drops `64.38%` by size 4. **C2:** Build cost `436,545` cells (`1,332x` cheaper than `vocab.lisp`); depth-5 speedup `3.29x` cells (`5.29x` RAM) vs. `1.53x` 1-step. |
| `exp_dual_topology.lisp` | §3.3 (`Exp A1`) & §3.4 (`Exp A2`) | **A1:** Parseval energy conservation audit (`E(Phi(u))/E(u) = 4` on `wht4`), inverse synthesis `(div4_all (wht4 c))`, and fiber-determinicity (`dependency = 1.000`) dual-space transport vs. primal `v2` default & `laws=1`. **A2:** Endpoint coordinates `(L, R)` on 5 `1D-ARC` floating-object families. | **A1:** `dyadic-convolution` `5,704` cells (`>2,630x`), `autocorrelation` `4,073` cells (`>3,682x`), `spectral-diff-conv` `23,516` cells (`>638x`), control abstains in `2,420` cells. **A2:** `1/5` raw pixel -> `2/5` endpoints `(L, R)`. |
| `exp_1darc_sdf.lisp` | §3.4 (`Exp A2b`) | Signed quadratic level-set coordinate $d_{\text{box}}(i) = (i - L + 1)(R - i + 1)$ vs. `span = R - L + 1` isolating exterior ($\le 0$), boundary ($= \text{span}$), and open interior ($> \text{span}$). | **`5 / 5` sound (`200/200` held-out)** in `8,424`--`179,375` cells (`in-place-flip`, `fill`, `hollow`, `recolor-by-span`, `translate-right-2`). |
| `exp_clique_cuts.lisp` | §5.3 (`Exp B1`) & §5.4 (`Exp B2`) | **B1:** Probe-learned prefix-quotient solvers (`8,483,384` cells) + isolated single-variable banks $\mathcal{B}_{\{xs\}}$, $\mathcal{B}_{\{ys\}}$ on all 80 tasks of `factor-zipadd.sexp` (`make_factor.py`). **B2:** Serial bottleneck & diamond shared-wire cuts via `dependency(Y, [Z]) = 1.0` ($\ker(Z) \preceq \ker(Y)$). | **B1:** **`71 / 80` sound (`88.8%`)** (`38/40` 5-op in `2.19M`/task; `33/40` 7-op) in `1,042.5M` total cells (vs. `6/80` baseline, `2/80` `laws=1`). **B2:** `>7.46x` (`serial-bottleneck-1`) & `6.14x` (`serial-bottleneck-3` diamond). |

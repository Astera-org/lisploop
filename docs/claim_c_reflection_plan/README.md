# Auxiliary Audit & Complexity Scripts for `docs/claim_c_reflection_plan.md`

This directory contains the read-only auxiliary scripts generated and used while auditing `v2/` (commit `06c1bff`) and the prior reflection experiment suites (`docs/topological_synthesis/`, `docs/multistep_reach/`, `docs/reflection/`, `docs/reflection_datasets/`) for `docs/claim_c_reflection_plan.md`.

Nothing under `v2/`, `baselines/`, or `docs/datasets/` is modified by these scripts. Note that `docs/claim_c_reflection_plan.md` is an **audit and staged implementation/testing plan**: the Phase 0--4 synthetic ceiling generators (`make_skeletons.py`, `make_charts.py`, `make_deadends.py`, `make_spectral.py`) and read-only kernel overlays described in §4--§5 are planned deliverables gated on the design decisions in §6, rather than already-executed benchmark runs.

## Quick Start

```bash
# Run all baseline complexity checks, record/smuggling audits, and compile the PDF (~2s):
bash docs/claim_c_reflection_plan/run.sh

# Or run individual steps:
bash docs/claim_c_reflection_plan/run.sh cccc    # Whole-kernel + per-file cccc breakdown (§2.1 & §5)
bash docs/claim_c_reflection_plan/run.sh audit   # Public gate record summary + §1.1 smuggling/oracle locators
bash docs/claim_c_reflection_plan/run.sh pdf     # Compile docs/claim_c_reflection_plan.pdf via top-level Makefile
```

## Files

| File | Report Section | Purpose |
|:-----|:---------------|:--------|
| `run.sh` | All | Top-level driver running `cccc_audit.sh`, `audit_claims.py`, and `make docs/claim_c_reflection_plan.pdf`. |
| `cccc_audit.sh` | §2.1 & §5 | Runs `./measure_complexity.sh v2` (`2,176` `cccc` points, `max: 74`) and `cccc` per `v2/*.lisp` file, printing the subsystem groupings in §5's Complexity Budget Summary (`record+reflect = 60`, `synth = 808`, `reorient+law+laws = 235`, `vocab = 212`). |
| `audit_claims.py` | §1.1 & §4.2 | Pure-stdlib Python verifier that summarizes tracked public baseline records (`v2/gates/public/{lf250,eclist,sygus,1darc}-record.sexp`, including the `11/18` `0/50`-sound and `14/18` `<=1/50`-sound `1D-ARC` families) and locates the exact AST-smuggling / oracle-depth / closed-macro lines cited in §1.1 Table. |

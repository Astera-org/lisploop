# Reproducing the v2 integration audit

Report: [../v2_integration_audit.md](../v2_integration_audit.md).
Audited HEAD: `2e896cdcfb2ad718bc82706ee92599b8cdb196c4`.

Run from the repository with SBCL, Python 3, make, and the repository's existing gate data available:

```bash
bash docs/v2_integration_audit/run.sh
```

The runner writes to `rerun/`, preserving the original `results/`. Set `AUDIT_RESULTS` to an absolute directory to choose another destination. The gates also write their usual files under `v2/gates/results/`; do not run a second audit against that same checkout concurrently. The runner does not change kernel source or fetch dependencies/data. X7 uses eight worker processes and may take several minutes. Failed commands are recorded and later independent experiments still run.

For just the new boundary probes:

```bash
sbcl --noinform --script docs/v2_integration_audit/probes.lisp
```

The probes demonstrate stale negative memo reuse across a bound change, shared mutable library entries between fresh kernels, the guard quotient's 1/32 positive threshold, and the tabulate/fold boundary of HOF spine extraction. They print observations instead of treating a known defect as an unexpected script failure.

## Contents and limitations

- `inventory.py`, `corpus.tsv`, `markdown-index.txt`: initial Markdown/Lisp corpus hashes and reading index; historical snapshots are included and should not be mistaken for current source. The index is a navigation aid, not the report's evidence by itself.
- `results/tests.txt`, `public.txt`, `x9.txt`: current contracts, public floors, and map/analogy checks.
- `results/x4-{early,wake}.txt`: arm summaries; corresponding `*-tasks.txt` files preserve per-task results.
- `results/x7-4col.txt`: all five suites, full budgets/folds, four arms. This is not every X7 ablation. X7 deletes its temporary worker directory; learned snapshots and individual worker outputs are not preserved by this harness.
- `results/laws-size5.txt`: current law discovery applied by the existing `docs/claim_c_audit/exp_l_laws.lisp` instrument to pinned historical sound programs. The experiment explicitly normalizes them; it does not modify ordinary synthesis or the pinned files.
- `results/probes.txt`: boundary observations from the unchanged kernel.
- `results/complexity.txt`: the attempted `cccc` measurement failed because `cccc` was unavailable. No substitute line-count complexity claim is made.
- `results/environment.txt`: environment and checkout metadata collected at audit completion. Initial pre-existing untracked paths were `docs/claim_c_phase3_4_second_audit/` and `v2/gates/__pycache__/`.

The original audit overlapped major experiments, so wall times are not a controlled comparison. Deterministic cells and verdicts are the main reported quantities. The runner executes major experiments serially to avoid this particular confound. No one-/ten-hour X5 agenda, exhaustive X6 experiment, or VM self-description X8 experiment was run: the report identifies those as remaining work.

To regenerate the corpus index (which reflects the checkout at execution time):

```bash
python3 docs/v2_integration_audit/inventory.py
```

The audit's own directory and report are excluded. Preserve the original manifest when comparing against a later checkout.

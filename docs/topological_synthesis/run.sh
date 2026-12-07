#!/usr/bin/env bash
# Reproduce all four metered SBCL experiment suites reported in docs/topological_synthesis.md.
# Loads committed v2/ read-only in memory via *load-truename*; modifies zero files in v2/.
#
#   bash docs/topological_synthesis/run.sh              # run all 4 suites sequentially (~3.5m)
#   bash docs/topological_synthesis/run.sh parallel     # run all 4 suites in parallel (~3m)
#   bash docs/topological_synthesis/run.sh cdcl-proxy   # §2.3 & §4.3 (Claims a & c, ~1.5s)
#   bash docs/topological_synthesis/run.sh dual         # §3.3 & §3.4 (Claim b: wht4 + endpoints, ~18s)
#   bash docs/topological_synthesis/run.sh levelset     # §3.4 (Claim b/c: 1D-ARC signed d_box, ~1s)
#   bash docs/topological_synthesis/run.sh cuts         # §5.3 & §5.4 (Claim d: 71/80 zipadd + serial, ~3m)

set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
SBCL="${SBCL:-sbcl}"
PYTHON="${PYTHON:-python3}"

ensure_factor_tasks() {
  if [[ -f "$ROOT/docs/datasets/data/factor-zipadd.sexp" ]]; then
    export FACTOR_ZIPADD_PATH="$ROOT/docs/datasets/data/factor-zipadd.sexp"
  else
    mkdir -p "$HERE/data"
    if [[ ! -f "$HERE/data/factor-zipadd.sexp" ]]; then
      (cd "$ROOT/docs/datasets" && "$PYTHON" make_factor.py "$HERE/data")
    fi
    export FACTOR_ZIPADD_PATH="$HERE/data/factor-zipadd.sexp"
  fi
}

run_cdcl_proxy() {
  "$SBCL" --noinform --dynamic-space-size 3000 --script "$HERE/exp_cdcl_and_proxy.lisp"
}

run_dual() {
  "$SBCL" --noinform --dynamic-space-size 3000 --script "$HERE/exp_dual_topology.lisp"
}

run_levelset() {
  "$SBCL" --noinform --dynamic-space-size 2000 --script "$HERE/exp_1darc_sdf.lisp"
}

run_cuts() {
  ensure_factor_tasks
  "$SBCL" --noinform --dynamic-space-size 4000 --script "$HERE/exp_clique_cuts.lisp"
}

TARGET="${1:-all}"

case "$TARGET" in
  cdcl-proxy)
    run_cdcl_proxy
    ;;
  dual)
    run_dual
    ;;
  levelset)
    run_levelset
    ;;
  cuts)
    run_cuts
    ;;
  all)
    run_cdcl_proxy
    echo
    run_dual
    echo
    run_levelset
    echo
    run_cuts
    ;;
  parallel|--parallel)
    ensure_factor_tasks
    TMPDIR_OUT="$(mktemp -d)"
    trap 'rm -rf "$TMPDIR_OUT"' EXIT
    run_cdcl_proxy > "$TMPDIR_OUT/1.out" 2>&1 & p1=$!
    run_dual       > "$TMPDIR_OUT/2.out" 2>&1 & p2=$!
    run_levelset   > "$TMPDIR_OUT/3.out" 2>&1 & p3=$!
    run_cuts       > "$TMPDIR_OUT/4.out" 2>&1 & p4=$!
    wait "$p1" "$p2" "$p3" "$p4"
    cat "$TMPDIR_OUT/1.out" "$TMPDIR_OUT/2.out" "$TMPDIR_OUT/3.out" "$TMPDIR_OUT/4.out"
    ;;
  *)
    echo "Usage: $0 [all|parallel|cdcl-proxy|dual|levelset|cuts]" >&2
    exit 1
    ;;
esac

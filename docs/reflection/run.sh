#!/usr/bin/env bash
# Reproduce the four scratch experiments reported in docs/reflection.md (§3.1–§3.4).
# Reads v2/ in memory via *load-truename* without modifying any file on disk or writing log dumps.
#
#   bash docs/reflection/run.sh          # run all 4 experiments (~3.5 minutes)
#   bash docs/reflection/run.sh exp2     # run one (exp1 | exp2 | exp3a | exp3b)

set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
SBCL="${SBCL:-sbcl}"

ensure_tasks() {
  if [[ ! -f "$ROOT/v2/gates/results/tasks/battery.sexp" ]]; then
    make -C "$ROOT/v2" tasks
  fi
  if [[ ! -f "$ROOT/v2/gates/results/tasks/symmetry.sexp" ]]; then
    make -C "$ROOT/v2" symmetry-tasks
  fi
}

TARGET="${1:-all}"

case "$TARGET" in
  exp1)
    ensure_tasks
    "$SBCL" --noinform --dynamic-space-size 3000 --script "$HERE/exp1-emc-words.lisp"
    ;;
  exp2)
    "$SBCL" --noinform --dynamic-space-size 3000 --script "$HERE/exp2-cadet-determinize.lisp"
    ;;
  exp3a)
    ensure_tasks
    "$SBCL" --noinform --dynamic-space-size 3000 --script "$HERE/exp3a-endomaps.lisp"
    ;;
  exp3b)
    "$SBCL" --noinform --dynamic-space-size 2000 --script "$HERE/exp3b-wl-amo.lisp"
    ;;
  all)
    ensure_tasks
    "$SBCL" --noinform --dynamic-space-size 3000 --script "$HERE/exp1-emc-words.lisp"
    echo
    "$SBCL" --noinform --dynamic-space-size 3000 --script "$HERE/exp2-cadet-determinize.lisp"
    echo
    "$SBCL" --noinform --dynamic-space-size 3000 --script "$HERE/exp3a-endomaps.lisp"
    echo
    "$SBCL" --noinform --dynamic-space-size 2000 --script "$HERE/exp3b-wl-amo.lisp"
    ;;
  *)
    echo "Usage: $0 [all|exp1|exp2|exp3a|exp3b]" >&2
    exit 1
    ;;
esac

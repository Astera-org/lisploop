#!/bin/bash
# The comparison of a held term's own level (*COMPARE-OWN-LEVEL* in v2/synth.lisp), measured
# beside the search without it. Each arm has an SBCL process of its own, and an arm with the
# comparison runs straight after the same arm without it, so that their seconds can be set
# side by side.
#
#   bash docs/symmetry_audit/panel/own.sh STEP...
#
# A step is one of:
#   panel   the panel's three arms (off, law, term), each without and with the comparison
#   x4      X4's arms early and laws, each without and with it (the arms own and laws-own)
#   tests   the kernel's tests
# What each arm prints is kept under v2/gates/results/laws/own/, and run.log there has a line
# for each arm with its exit code and its seconds. The lines for each task are where the
# scripts of v2/gates write them: v2/gates/results/symmetry-ARM.txt and symmetry-ARM-own.txt,
# x4-early.txt, x4-own.txt, x4-laws.txt and x4-laws-own.txt.
HERE=$(cd "$(dirname "$0")" && pwd)
V2=$(cd "$HERE/../../../v2" && pwd)
OUT=$V2/gates/results/laws/own
mkdir -p "$OUT"
cd "$V2" || exit 1
run() { sbcl --noinform --dynamic-space-size 8000 --script "$@"; }
arm() {   # arm NAME SCRIPT WORD...: one process, its output kept under NAME
  local name=$1 start
  shift
  start=$(date +%s)
  run "$@" > "$OUT/$name.txt" 2>&1
  echo "$name: exit $? after $(( $(date +%s) - start )) s" | tee -a "$OUT/run.log"
}
for step in "$@"; do
  case $step in
    tests) arm tests tests/run.lisp ;;
    panel)
      for a in off law term; do
        arm "symmetry-$a" gates/symmetry.lisp "$a"
        arm "symmetry-$a-own" gates/symmetry.lisp "$a" own
      done ;;
    x4)
      arm x4-early gates/x4.lisp early
      arm x4-own gates/x4.lisp own
      arm x4-laws gates/x4.lisp laws
      arm x4-laws-own gates/x4.lisp laws-own ;;
    *) echo "unknown step $step" ;;
  esac
done

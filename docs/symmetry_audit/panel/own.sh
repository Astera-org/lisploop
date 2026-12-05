#!/bin/bash
# The comparison of a held term's own level (*COMPARE-OWN-LEVEL* in v2/synth.lisp), measured
# beside the search without it. By default the kernel makes the comparison while the law route
# is on and not otherwise, so an arm with the law route makes it unless it is told not to, and
# the default search makes it only when it is told to. Each arm has an SBCL process of its
# own, and an arm with the comparison runs straight after the same arm without it, so that
# their seconds can be set side by side.
#
#   bash docs/symmetry_audit/panel/own.sh STEP...
#
# A step is one of:
#   tests    the kernel's tests
#   panel    the panel's three arms, each without and with the comparison: off and then
#            "off own"; "law no-own" and then law; "term no-own" and then term
#   x4       X4's arms early and then own, laws-no-own and then laws
#   compare  the arms set side by side, task by task, from the lines that the runs wrote
#            (compare.py and x4_compare.py)
# What each arm prints is kept under v2/gates/results/laws/own/, in a file named as the gate
# names the arm's lines: symmetry-law-no-own.txt, symmetry-law.txt, x4-laws.txt. run.log there
# has a line for each arm with its exit code and its seconds. The lines for each task are
# where the scripts of v2/gates write them, under the same names in v2/gates/results/.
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
      arm symmetry-off gates/symmetry.lisp off
      arm symmetry-off-own gates/symmetry.lisp off own
      for a in law term; do
        arm "symmetry-$a-no-own" gates/symmetry.lisp "$a" no-own
        arm "symmetry-$a" gates/symmetry.lisp "$a"
      done ;;
    x4)
      arm x4-early gates/x4.lisp early
      arm x4-own gates/x4.lisp own
      arm x4-laws-no-own gates/x4.lisp laws-no-own
      arm x4-laws gates/x4.lisp laws ;;
    compare)
      python3 "$HERE/compare.py" off law term > "$OUT/compare-arms.txt"
      python3 "$HERE/compare.py" off off-own > "$OUT/compare-off.txt"
      python3 "$HERE/compare.py" law-no-own law > "$OUT/compare-law.txt"
      python3 "$HERE/compare.py" term-no-own term > "$OUT/compare-term.txt"
      python3 "$HERE/x4_compare.py" early laws > "$OUT/x4-compare-arms.txt"
      python3 "$HERE/x4_compare.py" early own > "$OUT/x4-compare-early.txt"
      python3 "$HERE/x4_compare.py" laws-no-own laws > "$OUT/x4-compare-laws.txt"
      echo "compare: written" | tee -a "$OUT/run.log" ;;
    *) echo "unknown step $step" ;;
  esac
done

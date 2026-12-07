#!/bin/bash
# The measurements of v2/notes/laws-and-symmetry-2026-12-03.md, each in an SBCL process of its
# own and in turn. What each step prints is kept under v2/gates/results/laws/, and run.log
# there has a line for each step with its exit code and its seconds.
#
#   bash docs/symmetry_audit/panel/run.sh STEP...
#
# A step is one of: tests, symmetry (the panel's three arms, through `make symmetry`),
# x4-early, x4-laws, x3-quick.
HERE=$(cd "$(dirname "$0")" && pwd)
V2=$(cd "$HERE/../../../v2" && pwd)
OUT=$V2/gates/results/laws
mkdir -p "$OUT"
cd "$V2" || exit 1
run() { sbcl --noinform --dynamic-space-size 8000 --script "$@"; }
for step in "$@"; do
  start=$(date +%s)
  case $step in
    tests)    run tests/run.lisp > "$OUT/tests.txt" 2>&1 ;;
    symmetry) make symmetry > "$OUT/symmetry.txt" 2>&1 ;;
    x4-early) run gates/x4.lisp early > "$OUT/x4-early.txt" 2>&1 ;;
    x4-laws)  run gates/x4.lisp laws > "$OUT/x4-laws.txt" 2>&1 ;;
    x3-quick) run gates/x3.lisp quick > "$OUT/x3-quick.txt" 2>&1 ;;
    *) echo "unknown step $step"; continue ;;
  esac
  echo "$step: exit $? after $(( $(date +%s) - start )) s" | tee -a "$OUT/run.log"
done

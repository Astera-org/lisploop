#!/bin/bash
# The arm that is not in the kernel: a term held under the size-order rule has the level of
# its own size compared too, and the terms of that size that fit are its rivals. It is measured
# in a scratch copy of v2/ to which docs/symmetry_audit/own-level.patch is applied. In that
# copy the gate scripts read the switch from the environment (OWN_LEVEL).
#
# To make the scratch copy, from the root of the repository:
#
#   mkdir -p /tmp/own-level && cp -r v2 /tmp/own-level/v2
#   cd /tmp/own-level && patch -p1 < REPOSITORY/docs/symmetry_audit/own-level.patch
#
# and then, from anywhere:
#
#   bash docs/symmetry_audit/panel/rivals.sh /tmp/own-level/v2 STEP...
#
# A step is one of: panel (the panel's arms `law` and `term`), x4 (the arm `laws` of X4). Each
# arm has a process of its own, and they take turns. What they print and write is kept under
# v2/gates/results/laws/rivals/ of this repository.
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=$(cd "$HERE/../../../v2" && pwd)/gates/results/laws/rivals
K=${1:?give the scratch copy of v2/}
shift
mkdir -p "$OUT"
cd "$K" || exit 1
run() { OWN_LEVEL=1 sbcl --noinform --dynamic-space-size 8000 --script "$@"; }
for step in "$@"; do
  case $step in
    panel)
      for arm in law term; do
        start=$(date +%s)
        run gates/symmetry.lisp $arm > "$OUT/symmetry-$arm.out" 2>&1
        echo "panel $arm: exit $? after $(( $(date +%s) - start )) s" | tee -a "$OUT/run.log"
        cp gates/results/symmetry-$arm.txt "$OUT/symmetry-$arm.txt"
      done ;;
    x4)
      start=$(date +%s)
      run gates/x4.lisp laws > "$OUT/x4-laws.out" 2>&1
      echo "x4 laws: exit $? after $(( $(date +%s) - start )) s" | tee -a "$OUT/run.log" ;;
    *) echo "unknown step $step" ;;
  esac
done

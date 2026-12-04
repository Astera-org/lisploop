#!/bin/bash
# What the fold is worth on the panel's fold and fold-seq tasks, in six settings beside the
# tasks as the panel poses them. Two give the fold as leaves: lo and hi in place of the inputs,
# and lo and hi beside the inputs (quotient.py, quotient.lisp). Four give it as names of the
# library (scope.lisp): min, max and abs in scope; all 51 library functions; and each of those
# two with the four sequence folds that the kernel finds when min and max are in scope. Each
# setting has a process of its own.
#
#   bash docs/symmetry_audit/panel/fold.sh [off]
#
# With the word `off` it first runs the panel's arm `off` again, which the comparisons read
# for the tasks as posed (v2/gates/results/symmetry-off.txt). Leave it out when `make symmetry`
# has been run on the task file as it is now. What is printed is kept under
# v2/gates/results/laws/.
HERE=$(cd "$(dirname "$0")" && pwd)
V2=$(cd "$HERE/../../../v2" && pwd)
OUT=$V2/gates/results/laws
run() { sbcl --noinform --dynamic-space-size 8000 --script "$@"; }
if [ "$1" = off ]; then
  (cd "$V2" && run gates/symmetry.lisp off > "$OUT/symmetry-off-alone.txt" 2>&1)
  echo "arm off: exit $?"
fi
python3 "$HERE/quotient.py" write
python3 "$HERE/quotient.py" write added
run "$HERE/quotient.lisp" > "$OUT/quotient.out" 2>&1;            echo "quotient: exit $?"
run "$HERE/quotient.lisp" added > "$OUT/quotient-added.out" 2>&1; echo "quotient added: exit $?"
for scope in minmax all folds all+folds; do
  run "$HERE/scope.lisp" $scope > "$OUT/scope-$scope.out" 2>&1;   echo "scope $scope: exit $?"
  python3 "$HERE/quotient.py" compare $scope > "$OUT/scope-$scope-compare.txt"
done
python3 "$HERE/quotient.py" compare divided > "$OUT/quotient-compare.txt"
python3 "$HERE/quotient.py" compare added > "$OUT/quotient-added-compare.txt"

#!/bin/bash
# Rebuild the audit's two scratch kernels and its scripts in a directory of your choosing.
# Nothing under v2/ is touched: the kernel is taken from git, at the commit the audit was
# made on. (Since 3 December 2026 the law route is in v2/ itself, behind *USE-LAWS*, so the
# working tree is no longer the kernel that the audit measured and kernel.patch no longer
# applies to it.)
#
#   bash docs/symmetry_audit/rebuild.sh /tmp/audit
#
# It makes, under the directory given:
#   k0/v2    the kernel of commit c506ad5 (the checks of symmetry.md load this one)
#   k1/v2    the same with kernel.patch applied and law.lisp added
#   chk/     the checks, k1t/ the trials of the law route, out/ for their output
# and runs the contract tests of k1. Each script is then run in its own process:
#
#   sbcl --dynamic-space-size 7000 --script /tmp/audit/chk/check1.lisp
#   sbcl --dynamic-space-size 7000 --script /tmp/audit/k1t/try1.lisp
#   sbcl --dynamic-space-size 7000 --script /tmp/audit/k1t/x4-law.lisp > /tmp/audit/out/x4-law.txt
#
# The arms of the X4 trial are x4-off, x4-term, x4-law, x4-free and x4-law-noinv.
# trials/compare.py BASE OTHER compares two of their outputs task by task; run it from the
# directory given, where it reads out/BASE.txt and out/OTHER.txt.
set -e
S=${1:?give a scratch directory}
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
mkdir -p $S/chk $S/k1t $S/out $S/k0 $S/k1
rm -rf $S/k0/v2 $S/k1/v2
BASE=c506ad5
TASKS=$ROOT/v2/gates/results/tasks
[ -d $TASKS ] || { echo "no task files: run 'make tasks' in v2/ first"; exit 1; }
for k in k0 k1; do
  git -C $ROOT archive $BASE v2 | tar -x -C $S/$k
  # the task files are generated, and are not under git
  mkdir -p $S/$k/v2/gates/results
  cp -r $TASKS $S/$k/v2/gates/results/tasks
done
(cd $S/k1 && patch -p1 -s < $HERE/kernel.patch)
cp $HERE/law.lisp $S/k1/v2/law.lisp
for f in $HERE/checks/*.lisp; do sed "s#@S@#$S#g" $f > $S/chk/$(basename $f); done
for f in $HERE/trials/*.lisp; do sed "s#@S@#$S#g" $f > $S/k1t/$(basename $f); done
cp $HERE/trials/compare.py $S/compare.py
arm() {
  printf '(defvar cl-user::*arm* (quote %s))\n(load "%s/k1t/x4body.lisp")\n' "$2" "$S" \
    > $S/k1t/$1.lisp
}
# (law route on, how its terms are sized, inverse row on)
arm x4-off       "(nil nil t)"
arm x4-term      "(t :term t)"
arm x4-law       "(t :law t)"
arm x4-free      "(t nil t)"
arm x4-law-noinv "(t :law nil)"
(cd $S/k1/v2 && sbcl --noinform --dynamic-space-size 7000 --script tests/run.lisp | tail -1)

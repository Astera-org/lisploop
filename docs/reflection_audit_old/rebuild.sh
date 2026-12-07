#!/bin/bash
# Rebuild the experiments of docs/reflection_audit.md in a scratch directory, and run them.
#   docs/reflection_audit/rebuild.sh [DIRECTORY]        (default /tmp/reflection_audit)
# Nothing under v2/ is read from the working tree or written: the kernel is taken from the commit
# the experiments were run on (c506ad5), and kernel.patch is applied to that copy. One SBCL
# process runs at a time, with an 8 GB heap. All of it takes about fifteen minutes. Afterwards,
# verify.sh with the same directory compares what was rebuilt with the outputs saved in out/.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
root="${1:-/tmp/reflection_audit}"
mkdir -p "$root/exp"
git -C "$repo" archive c506ad5 v2 | tar -x -C "$root"
(cd "$root" && patch -p1 < "$here/kernel.patch")
# The task files are made by `make tasks` and are not tracked, so they are copied from the
# working tree. tasks.sha256 holds the sums of the two files the experiments were run on.
mkdir -p "$root/v2/gates/results/tasks"
cp "$repo/v2/gates/results/tasks/battery.sexp" "$repo/v2/gates/results/tasks/library-tasks.sexp" \
   "$root/v2/gates/results/tasks/"
(cd "$root/v2/gates/results/tasks" && sha256sum -c "$here/tasks.sha256") \
  || echo "WARNING: the task files differ from those the experiments were run on"
for f in "$here"/scripts/*; do
  sed "s#@ROOT@#$root#g" "$f" > "$root/exp/$(basename "$f")"
done
chmod +x "$root"/exp/*.sh
cd "$root"
(cd v2 && sbcl --noinform --script tests/run.lisp | tail -1)
exp/run.sh exp/peek.out exp/peek.lisp                                         # the record of six tasks, in full
exp/run.sh exp/census.out exp/census.lisp "$root/exp/census.sexp" 100000000   # experiment 1
exp/run.sh exp/tally.out exp/tally.lisp exp/census.sexp
exp/arms.sh                                                                  # experiment 2
exp/arms2.sh
exp/controls.sh                                                              # controls, and experiment 4
exp/x4.sh                                                                    # experiment 3
exp/x4w.sh
sbcl --noinform --script exp/projected-seq.lisp                              # the defect of section 6
echo "Outputs are in $root/exp; compare them with: $here/verify.sh $root"

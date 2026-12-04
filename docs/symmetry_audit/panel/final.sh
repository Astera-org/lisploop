#!/bin/bash
# The panel's figures as the note gives them, in one block: the three arms of the kernel
# (through `make symmetry`), and then the two arms of the scratch copy in which a strict
# term's own level is compared for rivals (see rivals.sh, which says how the copy is made).
# Each arm has a process of its own, and they take turns, so their seconds can be compared.
# The scratch copy is given the panel's task file as the kernel has it now.
#
#   bash docs/symmetry_audit/panel/final.sh SCRATCH-V2-DIRECTORY
HERE=$(cd "$(dirname "$0")" && pwd)
V2=$(cd "$HERE/../../../v2" && pwd)
K=${1:?give the scratch copy of v2/}
bash "$HERE/run.sh" symmetry
mkdir -p "$K/gates/results/tasks"
cp "$V2/gates/results/tasks/symmetry.sexp" "$K/gates/results/tasks/symmetry.sexp"
bash "$HERE/rivals.sh" "$K" panel

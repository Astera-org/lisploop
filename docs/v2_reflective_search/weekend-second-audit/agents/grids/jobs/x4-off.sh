#!/bin/bash
cd /tmp/claude-1000/s/059147338321/scratchpad/agents/grids
SECONDS=0; sbcl --noinform --dynamic-space-size 12000 --script /tmp/claude-1000/s/059147338321/scratchpad/agents/grids/probe-frozen.lisp /tmp/claude-1000/s/059147338321/scratchpad/work/v2 /tmp/claude-1000/s/059147338321/scratchpad/work/v2/gates/results/tasks/battery.sexp 8 1 50000000 runs/x4-off.txt x4 '(setf *separator-budget* 0 *guarded-projections* nil *use-conflict-cuts* nil)' > runs/x4-off.log 2>&1; echo $SECONDS > ${0%.sh}.secs

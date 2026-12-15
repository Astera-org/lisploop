#!/bin/bash
cd /tmp/claude-1000/s/059147338321/scratchpad/agents/grids
SECONDS=0; sbcl --noinform --dynamic-space-size 12000 --script /tmp/claude-1000/s/059147338321/scratchpad/agents/grids/probe-frozen.lisp /tmp/claude-1000/s/059147338321/scratchpad/work/v2 /tmp/claude-1000/s/059147338321/scratchpad/work/v2/gates/results/tasks/public/sygus.sexp 1 0 20000000 runs-full/sygus-off.txt none '(setf *separator-budget* 0 *guarded-projections* nil *use-conflict-cuts* nil)' > runs-full/sygus-off.log 2>&1; echo $SECONDS > jobs-full/sygus-off.secs

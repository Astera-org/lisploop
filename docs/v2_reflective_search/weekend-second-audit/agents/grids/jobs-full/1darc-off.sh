#!/bin/bash
cd /tmp/claude-1000/s/059147338321/scratchpad/agents/grids
SECONDS=0; sbcl --noinform --dynamic-space-size 12000 --script /tmp/claude-1000/s/059147338321/scratchpad/agents/grids/probe-frozen.lisp /tmp/claude-1000/s/059147338321/scratchpad/work/v2 /tmp/claude-1000/s/059147338321/scratchpad/work/v2/gates/results/tasks/public/1darc.sexp 3 1 20000000 runs-full/1darc-off.txt none '(setf *separator-budget* 0 *guarded-projections* nil *use-conflict-cuts* nil)' > runs-full/1darc-off.log 2>&1; echo $SECONDS > jobs-full/1darc-off.secs

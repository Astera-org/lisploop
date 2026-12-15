#!/bin/bash
cd /tmp/claude-1000/s/059147338321/scratchpad/agents/grids
SECONDS=0; sbcl --noinform --dynamic-space-size 12000 --script /tmp/claude-1000/s/059147338321/scratchpad/agents/grids/probe-frozen.lisp /tmp/claude-1000/s/059147338321/scratchpad/work/v2 /tmp/claude-1000/s/059147338321/scratchpad/work/v2/gates/results/tasks/public/eclist.sexp 1 0 50000000 runs-full/eclist-noguard.txt none '(setf *guarded-projections* nil)' > runs-full/eclist-noguard.log 2>&1; echo $SECONDS > jobs-full/eclist-noguard.secs

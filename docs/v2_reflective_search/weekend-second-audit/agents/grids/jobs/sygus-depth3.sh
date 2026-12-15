#!/bin/bash
cd /tmp/claude-1000/s/059147338321/scratchpad/agents/grids
SECONDS=0; sbcl --noinform --dynamic-space-size 12000 --script /tmp/claude-1000/s/059147338321/scratchpad/agents/grids/probe-frozen.lisp /tmp/claude-1000/s/059147338321/scratchpad/work/v2 /tmp/claude-1000/s/059147338321/scratchpad/work/v2/gates/results/tasks/public/sygus.sexp 3 0 20000000 runs/sygus-depth3.txt none '(setf *guarded-projections* 3)' > runs/sygus-depth3.log 2>&1; echo $SECONDS > jobs/sygus-depth3.secs

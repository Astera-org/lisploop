#!/bin/bash
cd /tmp/claude-1000/s/059147338321/scratchpad/agents/grids
SECONDS=0; sbcl --noinform --dynamic-space-size 12000 --script /tmp/claude-1000/s/059147338321/scratchpad/agents/grids/probe-frozen.lisp /tmp/claude-1000/s/059147338321/scratchpad/work/v2 /tmp/claude-1000/s/059147338321/scratchpad/work/v2/gates/results/tasks/public/eclist.sexp 4 0 50000000 runs/eclist-transport.txt none '(setf *use-order-transport* t *use-degree-transport* t)' > runs/eclist-transport.log 2>&1; echo $SECONDS > jobs/eclist-transport.secs

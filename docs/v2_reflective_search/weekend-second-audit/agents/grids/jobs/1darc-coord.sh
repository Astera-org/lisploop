#!/bin/bash
cd /tmp/claude-1000/s/059147338321/scratchpad/agents/grids
SECONDS=0; sbcl --noinform --dynamic-space-size 12000 --script /tmp/claude-1000/s/059147338321/scratchpad/agents/grids/probe-frozen.lisp /tmp/claude-1000/s/059147338321/scratchpad/work/v2 /tmp/claude-1000/s/059147338321/scratchpad/work/v2/gates/results/tasks/public/1darc.sexp 15 0 20000000 runs/1darc-coord.txt none '(setf *coordinate-mode* :factor-coupled)' > runs/1darc-coord.log 2>&1; echo $SECONDS > jobs/1darc-coord.secs

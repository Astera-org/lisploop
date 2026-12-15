#!/bin/bash
cd /tmp/claude-1000/s/059147338321/scratchpad/agents/grids
SECONDS=0; sbcl --noinform --dynamic-space-size 12000 --script /tmp/claude-1000/s/059147338321/scratchpad/agents/grids/probe-frozen.lisp /tmp/claude-1000/s/059147338321/scratchpad/head/v2 /tmp/claude-1000/s/059147338321/scratchpad/head/v2/gates/results/tasks/public/eclist.sexp 4 0 50000000 runs/eclist-head.txt none '' > runs/eclist-head.log 2>&1; echo $SECONDS > ${0%.sh}.secs

#!/bin/bash
cd /tmp/claude-1000/s/059147338321/scratchpad/agents/grids
SECONDS=0; sbcl --noinform --dynamic-space-size 12000 --script /tmp/claude-1000/s/059147338321/scratchpad/agents/grids/probe-frozen.lisp /tmp/claude-1000/s/059147338321/scratchpad/head/v2 /tmp/claude-1000/s/059147338321/scratchpad/work/v2/gates/results/tasks/battery.sexp 2 1 50000000 runs-full/x4-head.txt x4 '' > runs-full/x4-head.log 2>&1; echo $SECONDS > jobs-full/x4-head.secs

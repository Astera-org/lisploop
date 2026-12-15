#!/bin/bash
cd /tmp/claude-1000/s/059147338321/scratchpad/work/v2
SECONDS=0; sbcl --noinform --dynamic-space-size 6000 --script gates/cegis.lisp single 5000000 3 catalog > /tmp/claude-1000/s/059147338321/scratchpad/agents/grids/cegis/catalog-3-single.sexp 2> /tmp/claude-1000/s/059147338321/scratchpad/agents/grids/cegis/catalog-3-single.log; echo $SECONDS > /tmp/claude-1000/s/059147338321/scratchpad/agents/grids/cegis/catalog-3-single.secs

#!/bin/bash
# Usage: arc-run.sh ARM SPLIT ; runs the frozen working copy's ARC gate with 4 workers, output under agents/grids/arc/
G=/tmp/claude-1000/s/059147338321/scratchpad/agents/grids
W=/tmp/claude-1000/s/059147338321/scratchpad/work/v2
mkdir -p $G/arc
cd $W
SECONDS=0
PYTHONDONTWRITEBYTECODE=1 python3 -I gates/arc1.py --source /home/tlh24/sandbox/team/tlh/arc1/training --out $G/arc/$1-$2 --split $2 --arm $1 --jobs 4 > $G/arc/$1-$2.log 2>&1
echo $SECONDS > $G/arc/$1-$2.secs

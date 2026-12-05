#!/bin/bash
# Run one experiment script with one SBCL process at an 8 GB heap, writing what it prints to OUT.
#   exp/run.sh OUT SCRIPT [ARGS ...]
cd @ROOT@ || exit 1
out="$1"; script="$2"; shift 2
sbcl --noinform --dynamic-space-size 8000 --script "$script" "$@" > "$out" 2>&1
echo "exit $? -> $out"

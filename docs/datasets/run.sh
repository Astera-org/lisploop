#!/usr/bin/env bash
# run.sh LABEL NSHARDS key=value ...
# Runs bench.lisp in NSHARDS processes and writes out/LABEL.txt (one line a task, in file order
# within a shard) and out/LABEL.sum (one summary line a shard). Do not edit bench.lisp or this
# file while a run is going: SBCL and bash both read their script as they go.
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="${OUT:-$HERE/out}"
mkdir -p "$OUT"
label=$1; n=$2; shift 2
pids=()
for ((i=0;i<n;i++)); do
  sbcl --noinform --dynamic-space-size 12000 --script "$HERE/bench.lisp" out="$OUT/$label.$i.part" shard=$i/$n "$@" > "$OUT/$label.$i.sum" 2>&1 &
  pids+=($!)
done
for p in "${pids[@]}"; do wait $p; done
cat "$OUT"/$label.*.part > "$OUT/$label.txt"; rm -f "$OUT"/$label.*.part
cat "$OUT"/$label.*.sum > "$OUT/$label.sum"; rm -f "$OUT"/$label.*.sum

#!/usr/bin/env bash
# run.sh LABEL NSHARDS SCRIPT key=value ...
#
# Runs SCRIPT (reach_bench.lisp or ida_bench.lisp) in NSHARDS processes against a kernel directory
# and writes out/LABEL.txt (one line a task) and out/LABEL.sum (one summary line a shard).
#
# The kernel is whatever KERNEL names (default: a copy of v2/ at HEAD, made once under
# out/kernel/ with git archive, so that a run never reads a file that someone is editing).
# The scripts are copied beside the outputs before they start: SBCL reads a script as it goes,
# and an edit made while a run is going would reach it.
#
#   bash docs/multistep_reach/run.sh x4 6 reach_bench.lisp tasks=v2/gates/results/tasks/battery.sexp \
#        filter=x4held scope=all absn=types,hand,hand+,handj,handj+,learned,learned+,learnedj,learnedj+,kernel6
#   python3 docs/multistep_reach/summ.py docs/multistep_reach/out/x4.txt
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
OUT="${OUT:-$HERE/out}"
if [[ -z "${KERNEL:-}" ]]; then
  if [[ ! -d "$OUT/kernel/v2" ]]; then
    mkdir -p "$OUT/kernel"
    (cd "$ROOT" && git archive HEAD v2 | tar -x -C "$OUT/kernel")
  fi
  KERNEL="$OUT/kernel/v2/"
fi
label=$1; n=$2; script=$3; shift 3
src="$OUT/$label.src"; mkdir -p "$src"
cp "$HERE"/*.lisp "$src/"
pids=()
for ((i=0;i<n;i++)); do
  sbcl --noinform --dynamic-space-size 16000 --script "$src/$script" kernel="$KERNEL" \
       out="$OUT/$label.$i.part" shard=$i/$n "$@" > "$OUT/$label.$i.sum" 2>&1 &
  pids+=($!)
done
for p in "${pids[@]}"; do wait $p; done
cat "$OUT"/$label.*.part > "$OUT/$label.txt"; rm -f "$OUT"/$label.*.part
cat "$OUT"/$label.*.sum > "$OUT/$label.sum"; rm -f "$OUT"/$label.*.sum
rm -rf "$src"
grep -h "sound" "$OUT/$label.sum"

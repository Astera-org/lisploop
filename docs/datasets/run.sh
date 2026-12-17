#!/usr/bin/env bash
# run.sh LABEL [NSHARDS|auto] key=value ...
# Runs bench.lisp in parallel (via GNU parallel when available, capped to host JOBS) and writes
# out/LABEL.txt and out/LABEL.sum.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="${OUT:-$HERE/out}"
mkdir -p "$OUT"
label=$1; n=${2:-auto}; shift $(( $# >= 2 ? 2 : 1 ))

detect_jobs() {
  local model tpc
  model=$(awk -F: '/^model name/ {print $2; exit}' /proc/cpuinfo 2>/dev/null || true)
  tpc=$(lscpu 2>/dev/null | awk -F: '/^Thread\(s\) per core:/ {gsub(/ /,"",$2); print $2; exit}' || true)
  if [[ "$model" == *7950X3D* ]]; then echo 32
  elif [[ "$model" == *5950* ]]; then echo 16
  elif [[ "$tpc" == "1" ]]; then nproc
  else echo $(( ($(nproc) + 1) / 2 ))
  fi
}

jobs="${JOBS:-$(detect_jobs)}"
if [[ "$n" == "auto" ]]; then
  n=$(( jobs * 2 ))
fi

rm -f "$OUT"/$label.*.part "$OUT"/$label.*.sum
if command -v parallel >/dev/null 2>&1; then
  seq 0 $(( n - 1 )) | parallel --will-cite -j "$jobs" --halt soon,fail=1 \
    sbcl --noinform --dynamic-space-size 6000 --script "$HERE/bench.lisp" \
      "out=$OUT/$label.{}.part" "shard={}/$n" "$@" ">" "$OUT/$label.{}.sum" "2>&1"
else
  pids=()
  for ((i=0;i<n;i++)); do
    sbcl --noinform --dynamic-space-size 6000 --script "$HERE/bench.lisp" \
      out="$OUT/$label.$i.part" shard=$i/$n "$@" > "$OUT/$label.$i.sum" 2>&1 &
    pids+=($!)
  done
  for p in "${pids[@]}"; do wait "$p"; done
fi
for ((i=0;i<n;i++)); do cat "$OUT/$label.$i.part"; done > "$OUT/$label.txt"
for ((i=0;i<n;i++)); do cat "$OUT/$label.$i.sum"; done > "$OUT/$label.sum"
rm -f "$OUT"/$label.*.part "$OUT"/$label.*.sum

#!/usr/bin/env bash
# Per-file and per-subsystem cccc complexity audit for v2/, reproducing the
# baseline figures in §2.1 and §5 ("Complexity Budget Summary") of
# docs/claim_c_reflection_plan.md.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
cd "$ROOT"

if ! command -v cccc >/dev/null 2>&1; then
  echo "Error: 'cccc' is not installed or not in PATH." >&2
  exit 1
fi
if ! command -v jq >/dev/null 2>&1; then
  echo "Error: 'jq' is not installed or not in PATH." >&2
  exit 1
fi

echo "=== Whole-Kernel v2/ Complexity (measure_complexity.sh) ==="
./measure_complexity.sh v2
echo ""

echo "=== Per-File v2/*.lisp Complexity (cccc) ==="
printf "%-22s %8s %8s %8s %6s\n" "File" "MeanSum" "Cyclo" "Cogn" "Max"
printf "%-22s %8s %8s %8s %6s\n" "----------------------" "--------" "--------" "--------" "------"

declare -A FILE_SCORE
for f in v2/*.lisp; do
  read -r mean_sum cyc cog mx < <(
    cccc "$f" | jq -r '.summary | [
      (((.cyclomatic.sum + .cognitive.sum) / 2) | round),
      .cyclomatic.sum,
      .cognitive.sum,
      ([.cyclomatic.max, .cognitive.max] | max)
    ] | @tsv'
  )
  base="$(basename "$f")"
  FILE_SCORE["$base"]="$mean_sum"
  printf "%-22s %8d %8d %8d %6d\n" "$f" "$mean_sum" "$cyc" "$cog" "$mx"
done

echo ""
echo "=== §5 Subsystem Groupings ==="
rec_ref=$(( ${FILE_SCORE["record.lisp"]:-0} + ${FILE_SCORE["reflect.lisp"]:-0} ))
alg_grp=$(( ${FILE_SCORE["reorient.lisp"]:-0} + ${FILE_SCORE["law.lisp"]:-0} + ${FILE_SCORE["laws.lisp"]:-0} ))
printf "record.lisp + reflect.lisp          = %d + %d = %d cccc\n" \
  "${FILE_SCORE["record.lisp"]:-0}" "${FILE_SCORE["reflect.lisp"]:-0}" "$rec_ref"
printf "synth.lisp                          = %d cccc\n" "${FILE_SCORE["synth.lisp"]:-0}"
printf "reorient.lisp + law.lisp + laws.lisp = %d + %d + %d = %d cccc\n" \
  "${FILE_SCORE["reorient.lisp"]:-0}" "${FILE_SCORE["law.lisp"]:-0}" "${FILE_SCORE["laws.lisp"]:-0}" "$alg_grp"
printf "vocab.lisp                          = %d cccc\n" "${FILE_SCORE["vocab.lisp"]:-0}"

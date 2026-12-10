#!/usr/bin/env bash
set -euo pipefail

export PYTHONDONTWRITEBYTECODE=1

ROOT="/home/tlh24/lisploop"
V2="$ROOT/v2"
OUT="$ROOT/docs/claim_c_phase4"
RES="$OUT/results"
JOBS="${1:-14}"

mkdir -p "$RES" "$OUT/data"

echo "=== [0] Machine Load (JOBS=$JOBS) ==="
uptime
free -h

echo ""
echo "=== [A] Anti-Smuggling Check (In-Tree v2/ & Contract Tests) ==="
FORBIDDEN='(^|[^a-zA-Z0-9_-])(wht4|diff_chart|div4_all|zip_add|zip_sub|running_sum|odds_idx|map_adj_mul|filter_even|l-term|d_box|first-nonzero|last-nonzero|window2|zip_trunc)($|[^a-zA-Z0-9_-])'
PUZZLE_TERMS='(^|[^a-zA-Z0-9_-])(sudoku|x-wing|swordfish|pointing-pair)($|[^a-zA-Z0-9_-])'
SHORTCUTS='(^|[^a-zA-Z0-9_-])(concat-table-p|concat-op-p|strip-prefix-col|join-clique-concat|subsequence-p|leftmost-alignment|rightmost-alignment)($|[^a-zA-Z0-9_-])'
if grep -En "$FORBIDDEN" "$V2"/*.lisp "$V2"/tests/phase1.lisp "$V2"/tests/phase2.lisp "$V2"/tests/phase3.lisp "$V2"/tests/phase4.lisp; then
  echo "FAIL: Forbidden domain term found in v2/!" >&2
  exit 1
fi
if grep -Eni "$PUZZLE_TERMS" "$V2"/*.lisp; then
  echo "FAIL: Puzzle domain term found in v2/*.lisp!" >&2
  exit 1
fi
if grep -En "$SHORTCUTS" "$V2"/*.lisp; then
  echo "FAIL: Legacy shortcut still present in v2/*.lisp!" >&2
  exit 1
fi
echo "PASS: Zero domain terms, puzzle names, or legacy shortcuts in v2/." | tee "$RES/anti-smuggle.txt"

echo ""
echo "=== [1] Measure In-Tree cccc Complexity ==="
{
  echo "--- Whole in-tree kernel ($V2) ---"
  "$ROOT/measure_complexity.sh" "$V2"
  for f in store.lisp reorient.lisp reflect.lisp synth.lisp record.lisp kernel.lisp; do
    echo "--- $V2/$f ---"
    cccc "$V2/$f" | jq '.summary | {
      mean_sum: (((.cyclomatic.sum + .cognitive.sum) / 2) | round),
      max: ([.cyclomatic.max, .cognitive.max] | max)
    }'
  done
} | tee "$RES/cccc.txt"

echo ""
echo "=== [2] In-Tree Unit & Phase 1-4 Contract Tests (110 tests) ==="
(cd "$V2" && sbcl --noinform --script tests/run.lisp) | tee "$RES/tests.txt"

echo ""
echo "=== [3] Gate X9 (Selective Specs, Operator-Table Analogies, Store 1-WL + Capped Backtracking) ==="
(cd "$V2" && sbcl --noinform --dynamic-space-size 4000 --script gates/x9.lisp) | tee "$RES/x9.txt"

echo ""
echo "=== [4] Generate Phase 4 Relational & AMO+ALO(9) Datasets ==="
python3 -B "$OUT/make_relational_tasks.py" "$OUT/data"
python3 -B "$OUT/make_amo_puzzles.py" "$OUT/data"

echo ""
echo "=== [5] Run Phase 4A Closed-Loop Relational Suite (M3A Scaling, M3B Port Alignment, AMO+ALO >= 3x Gate) ==="
sbcl --noinform --dynamic-space-size 4500 --script "$OUT/phase4_suite.lisp" mode=all | tee "$RES/phase4-suite.txt"

echo ""
echo "=== [6] Non-Regression Gates: X1, X2, X3 ==="
(cd "$V2" && sbcl --noinform --dynamic-space-size 4000 --script gates/x1.lisp) | tee "$RES/x1.txt"
(cd "$V2" && sbcl --noinform --dynamic-space-size 4000 --script gates/x2.lisp) | tee "$RES/x2.txt"
(cd "$V2" && sbcl --noinform --dynamic-space-size 8000 --script gates/x3.lisp quick) | tee "$RES/x3.txt"

echo ""
echo "=== [7] External Public Non-Regression Gate (make -C v2 public) ==="
(cd "$V2" && sbcl --noinform --script gates/public.lisp jobs="$JOBS") | tee "$RES/public-gate.txt"

rm -rf "$OUT/__pycache__" "$V2/gates/__pycache__"
echo ""
echo "=== ALL PHASE 4A (FULL X9) GATES COMPLETE ==="

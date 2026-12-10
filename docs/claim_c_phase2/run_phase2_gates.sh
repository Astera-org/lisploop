#!/usr/bin/env bash
set -euo pipefail

export PYTHONDONTWRITEBYTECODE=1

ROOT="/home/tlh24/lisploop"
V2="$ROOT/v2"
OUT="$ROOT/docs/claim_c_phase2"
RES="$OUT/results"
JOBS="${1:-10}"
shift || true
if [ "$#" -eq 0 ]; then
  SECTIONS=(anti-smuggle core public x4 spectral serial symmetry factor)
else
  SECTIONS=("$@")
fi

rm -rf "$V2/gates/__pycache__"
mkdir -p "$RES"

has_section() {
  local want="$1"
  for s in "${SECTIONS[@]}"; do
    if [ "$s" = "$want" ] || [ "$s" = "all" ]; then
      return 0
    fi
  done
  return 1
}

echo "=== [0] Machine Load (Polite Parallelism: JOBS=$JOBS; sections: ${SECTIONS[*]}) ==="
uptime
free -h

if has_section anti-smuggle; then
  echo ""
  echo "=== [A] Section 4.1 Rule 1 & Audit Anti-Smuggling Check (In-Tree v2/ & Harness) ==="
  FORBIDDEN='(^|[^a-zA-Z0-9_-])(wht4|diff_chart|div4_all|zip_add|zip_sub|running_sum|odds_idx|map_adj_mul|filter_even|l-term|d_box|first-nonzero|last-nonzero)($|[^a-zA-Z0-9_-])'
  SHORTCUTS='(^|[^a-zA-Z0-9_-])(concat-table-p|concat-op-p|strip-prefix-col|join-clique-concat|subsequence-p|leftmost-alignment|rightmost-alignment)($|[^a-zA-Z0-9_-])'
  if grep -En "$FORBIDDEN" \
       "$OUT/phase2_suite.lisp" \
       "$V2"/*.lisp \
       "$V2"/tests/phase1.lisp \
       "$V2"/tests/phase2.lisp; then
    echo "FAIL: Forbidden domain term found in kernel, contract tests, or harness!" >&2
    exit 1
  fi
  if grep -En "$SHORTCUTS" "$V2"/*.lisp; then
    echo "FAIL: Legacy shortcut or un-unified alignment helper still present in v2/*.lisp!" >&2
    exit 1
  fi
  echo "PASS: Zero domain terms, hardcoded benchmark names, or concat/alignment shortcuts in v2/ or harness." | tee "$RES/anti-smuggle.txt"
fi

if has_section core; then
  echo ""
  echo "=== [1] Regenerate Synthetic Datasets & Measure In-Tree cccc Complexity ==="
  python3 "$OUT/make_serial.py" "$OUT/data"
  python3 "$OUT/make_spectral.py" "$OUT/data"
  rm -rf "$V2/gates/__pycache__"
  {
    echo "--- Whole in-tree kernel ($V2) ---"
    "$ROOT/measure_complexity.sh" "$V2"
    for f in record.lisp reflect.lisp reorient.lisp law.lisp synth.lisp task.lisp; do
      echo "--- $V2/$f ---"
      cccc "$V2/$f" | jq '.summary | {
        mean_sum: (((.cyclomatic.sum + .cognitive.sum) / 2) | round),
        max: ([.cyclomatic.max, .cognitive.max] | max)
      }'
    done
  } | tee "$RES/cccc.txt"

  echo ""
  echo "=== [1b] In-Tree Unit & Phase 1/2 Contract Tests (103 tests) ==="
  (cd "$V2" && sbcl --noinform --script tests/run.lisp) | tee "$RES/tests.txt"

  echo ""
  echo "=== [2] Gate X1 (GF(3) Classes & Collision Laws) ==="
  (cd "$V2" && sbcl --noinform --dynamic-space-size 4000 --script gates/x1.lisp) | tee "$RES/x1.txt"

  echo ""
  echo "=== [3] Gate X2 (Table-Based Reorientation) ==="
  (cd "$V2" && sbcl --noinform --dynamic-space-size 4000 --script gates/x2.lisp) | tee "$RES/x2.txt"

  echo ""
  echo "=== [4] Gate X3 (16-Spec Ladder --- Verifying 0 Impostors) ==="
  (cd "$V2" && sbcl --noinform --dynamic-space-size 8000 --script gates/x3.lisp quick) | tee "$RES/x3.txt"
fi

if has_section public; then
  echo ""
  echo "=== [4b] External Public Benchmark Gate (lf250, eclist, sygus, 1darc = 1,476 tasks) ==="
  (cd "$V2" && sbcl --noinform --script gates/public.lisp jobs="$JOBS") | tee "$RES/public.txt"
fi

if has_section x4; then
  echo ""
  echo "=== [5] X4 Clean 8-Row Overhead & Non-Regression Check (339 tasks) ==="
  : > "$RES/x4.txt"
  for mode in x4-floor x4-dual-only x4-p2; do
    sbcl --noinform --dynamic-space-size 4000 --script "$OUT/phase2_suite.lisp" \
      mode="$mode" jobs="$JOBS" out="$RES/run-$mode" | tee -a "$RES/x4.txt"
  done
fi

if has_section spectral; then
  echo ""
  echo "=== [6] Suite C2: make_spectral (40 spectral/diff + 40 controls, 32/200 rows) ==="
  : > "$RES/spectral.txt"
  for mode in spectral-floor spectral-ladder1 spectral-p2 spectral-ceiling; do
    sbcl --noinform --dynamic-space-size 4000 --script "$OUT/phase2_suite.lisp" \
      mode="$mode" jobs="$JOBS" out="$RES/run-$mode" | tee -a "$RES/spectral.txt"
  done
fi

if has_section serial; then
  echo ""
  echo "=== [7] Suite C4/B2: make_serial (40 serial + 40 diamond, 32/200 rows) ==="
  : > "$RES/serial.txt"
  for mode in serial-floor serial-ladder1 serial-p2 serial-ceiling; do
    sbcl --noinform --dynamic-space-size 4000 --script "$OUT/phase2_suite.lisp" \
      mode="$mode" jobs="$JOBS" out="$RES/run-$mode" | tee -a "$RES/serial.txt"
  done
fi

if has_section symmetry; then
  echo ""
  echo "=== [8] Held-Out Symmetry Panel (227 tasks: recur 8, reflect 9, period 6, blunt 30, ...) ==="
  : > "$RES/symmetry.txt"
  for mode in sym-floor sym-p2; do
    sbcl --noinform --dynamic-space-size 4000 --script "$OUT/phase2_suite.lisp" \
      mode="$mode" jobs="$JOBS" out="$RES/run-$mode" | tee -a "$RES/symmetry.txt"
  done
fi

if has_section factor; then
  echo ""
  echo "=== [9] Suite C4: factor-zipadd (80 tasks) & factor-concat (80 tasks) ==="
  : > "$RES/factor.txt"
  for mode in zipadd-floor zipadd-ladder1 zipadd-p2 zipadd-ceiling concat-floor concat-ladder1 concat-p2 concat-ceiling; do
    sbcl --noinform --dynamic-space-size 4000 --script "$OUT/phase2_suite.lisp" \
      mode="$mode" jobs="$JOBS" out="$RES/run-$mode" | tee -a "$RES/factor.txt"
  done
fi

rm -rf "$V2/gates/__pycache__"
echo ""
echo "=== REQUESTED PHASE 2 SECTIONS COMPLETE (${SECTIONS[*]}) ==="

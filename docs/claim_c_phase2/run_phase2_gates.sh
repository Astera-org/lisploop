#!/usr/bin/env bash
set -euo pipefail

export PYTHONDONTWRITEBYTECODE=1

ROOT="/home/tlh24/lisploop"
OUT="$ROOT/docs/claim_c_phase2"
SBX="$OUT/_sandbox/v2"
RES="$OUT/results"
JOBS="${1:-8}"
shift || true
if [ "$#" -eq 0 ]; then
  SECTIONS=(anti-smuggle core x4 spectral serial symmetry factor)
else
  SECTIONS=("$@")
fi

rm -rf "$ROOT/v2/gates/__pycache__"
rm -f "$OUT/diag_spectral.lisp"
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
  echo "=== [A] Section 4.1 Rule 1 Anti-Smuggling Audit (Zero Domain Terms in Kernel & Harness) ==="
  FORBIDDEN='(^|[^a-zA-Z0-9_-])(wht4|diff_chart|div4_all|zip_add|zip_sub|running_sum|odds_idx|map_adj_mul|filter_even|l-term|d_box|first-nonzero|last-nonzero)($|[^a-zA-Z0-9_-])'
  if grep -En "$FORBIDDEN" \
       "$OUT/phase2_suite.lisp" \
       "$OUT/overlay.lisp" \
       "$SBX/reorient.lisp" \
       "$SBX/law.lisp" \
       "$SBX/synth.lisp" \
       "$SBX/record.lisp" \
       "$SBX/task.lisp"; then
    echo "FAIL: Forbidden domain term found in kernel or harness!" >&2
    exit 1
  fi
  echo "PASS: Zero domain terms or hardcoded benchmark operator names in kernel, overlay, or harness." | tee "$RES/anti-smuggle.txt"
fi

if has_section core; then
  echo ""
  echo "=== [1] Regenerate Datasets, Patches, Verify Patch Dry-Run & Measure cccc Complexity ==="
  python3 "$OUT/make_serial.py" "$OUT/data"
  python3 "$OUT/make_spectral.py" "$OUT/data"
  rm -rf "$ROOT/v2/gates/__pycache__"
  bash "$OUT/make_patch.sh"
  patch -d "$ROOT" --dry-run -p1 < "$OUT/phase2-cumulative.patch"
  {
    echo "--- Base unmodified v2/ ---"
    "$ROOT/measure_complexity.sh" "$ROOT/v2"
    echo "--- Phase 1 _sandbox/v2_phase1/ ---"
    "$ROOT/measure_complexity.sh" "$OUT/_sandbox/v2_phase1"
    echo "--- Phase 2 _sandbox/v2/ ---"
    "$ROOT/measure_complexity.sh" "$SBX"
  } | tee "$RES/cccc.txt"

  echo ""
  echo "=== [1b] Sandbox Unit & Contract Tests (103 tests) + Runtime Overlay Verification ==="
  sbcl --noinform --script "$SBX/tests/run.lisp" | tee "$RES/tests-sandbox.txt"
  sbcl --noinform --script "$OUT/verify_overlay.lisp" | tee "$RES/tests-overlay.txt"

  echo ""
  echo "=== [2] Gate X1 (GF(3) Classes & Collision Laws) ==="
  (cd "$SBX" && sbcl --noinform --dynamic-space-size 4000 --script gates/x1.lisp) | tee "$RES/x1.txt"

  echo ""
  echo "=== [3] Gate X2 (Table-Based Reorientation) ==="
  (cd "$SBX" && sbcl --noinform --dynamic-space-size 4000 --script gates/x2.lisp) | tee "$RES/x2.txt"

  echo ""
  echo "=== [4] Gate X3 (16-Spec Ladder --- Verifying 0 Impostors) ==="
  (cd "$SBX" && sbcl --noinform --dynamic-space-size 8000 --script gates/x3.lisp quick) | tee "$RES/x3.txt"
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

rm -rf "$ROOT/v2/gates/__pycache__"
echo ""
echo "=== REQUESTED PHASE 2 SECTIONS COMPLETE (${SECTIONS[*]}) ==="

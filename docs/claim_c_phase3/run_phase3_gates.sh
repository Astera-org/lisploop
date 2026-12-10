#!/usr/bin/env bash
set -euo pipefail

export PYTHONDONTWRITEBYTECODE=1

ROOT="/home/tlh24/lisploop"
V2="$ROOT/v2"
OUT="$ROOT/docs/claim_c_phase3"
RES="$OUT/results"
JOBS="${1:-10}"
shift || true
FULL_RUN=0
if [ "$#" -eq 0 ]; then
  FULL_RUN=1
  SECTIONS=(anti-smuggle core x4 lib61 charts deadends skeletons public-cv public-gate)
else
  SECTIONS=("$@")
fi

rm -rf "$V2/gates/__pycache__" "$OUT/__pycache__"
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
  echo "=== [A] Section 6.1 Rule 1 Anti-Smuggling Check (In-Tree v2/, Tests & Phase 3 Harness) ==="
  FORBIDDEN='(^|[^a-zA-Z0-9_-])(wht4|diff_chart|div4_all|zip_add|zip_sub|running_sum|odds_idx|map_adj_mul|filter_even|l-term|d_box|first-nonzero|last-nonzero|window2|zip_trunc)($|[^a-zA-Z0-9_-])'
  SHORTCUTS='(^|[^a-zA-Z0-9_-])(concat-table-p|concat-op-p|strip-prefix-col|join-clique-concat|subsequence-p|leftmost-alignment|rightmost-alignment)($|[^a-zA-Z0-9_-])'
  if grep -En "$FORBIDDEN" \
       "$OUT/phase3_suite.lisp" \
       "$V2"/*.lisp \
       "$V2"/tests/phase1.lisp \
       "$V2"/tests/phase2.lisp \
       "$V2"/tests/phase3.lisp; then
    echo "FAIL: Forbidden domain term found in kernel, contract tests, or Phase 3 harness!" >&2
    exit 1
  fi
  if grep -En "$SHORTCUTS" "$V2"/*.lisp; then
    echo "FAIL: Legacy shortcut or un-unified alignment helper still present in v2/*.lisp!" >&2
    exit 1
  fi
  echo "PASS: Zero domain terms, hardcoded benchmark names, or legacy shortcuts in v2/, tests, or Phase 3 harness." | tee "$RES/anti-smuggle.txt"
fi

if has_section core; then
  echo ""
  echo "=== [1] Regenerate Phase 3 Synthetic Datasets & Measure In-Tree cccc Complexity ==="
  python3 -B "$OUT/make_charts.py" "$OUT/data"
  python3 -B "$OUT/make_skeletons.py" "$OUT/data"
  python3 -B "$OUT/make_deadends.py" "$OUT/data"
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
  echo "=== [1b] In-Tree Unit & Phase 1/2/3 Contract Tests (107 tests) ==="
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

if has_section x4; then
  echo ""
  echo "=== [5] Control: X4 8-Row Non-Regression Check (339 tasks, 2-fold w/ reflection active) ==="
  : > "$RES/x4.txt"
  for mode in x4-floor x4-p3; do
    sbcl --noinform --dynamic-space-size 4500 --script "$OUT/phase3_suite.lisp" \
      mode="$mode" jobs="$JOBS" out="$RES/run-$mode" | tee -a "$RES/x4.txt"
  done
fi

if has_section lib61; then
  echo ""
  echo "=== [6] Step 3 Gate: library-61 (61 tasks at 50M, *library* = '()) ==="
  : > "$RES/lib61.txt"
  for mode in lib61-floor lib61-wf-p3 lib61-lgo-p3; do
    sbcl --noinform --dynamic-space-size 4500 --script "$OUT/phase3_suite.lisp" \
      mode="$mode" jobs="$JOBS" out="$RES/run-$mode" | tee -a "$RES/lib61.txt"
  done
fi

if has_section charts; then
  echo ""
  echo "=== [7] Suite C2: make_charts (Stage 1 40 raw-array -> Stage 2 100 floating-object, 32/200 rows) ==="
  : > "$RES/charts.txt"
  for mode in charts-floor charts-ladder1 charts-p3 charts-ceiling; do
    sbcl --noinform --dynamic-space-size 4500 --script "$OUT/phase3_suite.lisp" \
      mode="$mode" jobs="$JOBS" out="$RES/run-$mode" | tee -a "$RES/charts.txt"
  done
fi

if has_section deadends; then
  echo ""
  echo "=== [8] Suite C3: make_deadends (100 train -> 100 test, :target nil fold/aggregate deferral) ==="
  : > "$RES/deadends.txt"
  for mode in dead-floor dead-ladder1 dead-p3 dead-ceiling; do
    sbcl --noinform --dynamic-space-size 4500 --script "$OUT/phase3_suite.lisp" \
      mode="$mode" jobs="$JOBS" out="$RES/run-$mode" | tee -a "$RES/deadends.txt"
  done
fi

if has_section skeletons; then
  echo ""
  echo "=== [9] Suite C1: make_skeletons (120 tasks over 50-op library, within-family & leave-family-out) ==="
  : > "$RES/skeletons.txt"
  for mode in skel-floor skel-ladder1 skel-wf-p3 skel-lfo-p3 skel-ceiling; do
    sbcl --noinform --dynamic-space-size 4500 --script "$OUT/phase3_suite.lisp" \
      mode="$mode" jobs="$JOBS" out="$RES/run-$mode" | tee -a "$RES/skeletons.txt"
  done
fi

if has_section public-cv; then
  echo ""
  echo "=== [10] Public K-Fold Evaluation (1darc, eclist, lf250, sygus: floor, within-family, leave-family-out) ==="
  : > "$RES/public-cv.txt"
  for ds in sygus eclist lf250 1darc; do
    for sub in floor wf-p3 lfo-p3; do
      mode="${ds}-${sub}"
      sbcl --noinform --dynamic-space-size 4500 --script "$OUT/phase3_suite.lisp" \
        mode="$mode" jobs="$JOBS" out="$RES/run-$mode" | tee -a "$RES/public-cv.txt"
    done
  done
fi

if has_section public-gate; then
  echo ""
  echo "=== [11] Unreflected External Public Record Gate (make -C v2 public) ==="
  (cd "$V2" && sbcl --noinform --script gates/public.lisp jobs="$JOBS") | tee "$RES/public-gate.txt"
fi

if [ "$FULL_RUN" -eq 1 ] || [ "${CLEAN_CACHE:-0}" = "1" ]; then
  rm -f "$RES"/cache-*.sexp
fi
rm -rf "$V2/gates/__pycache__" "$OUT/__pycache__"
echo ""
echo "=== REQUESTED PHASE 3 SECTIONS COMPLETE (${SECTIONS[*]}) ==="

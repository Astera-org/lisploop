#!/usr/bin/env bash
set -euo pipefail
ROOT="/home/tlh24/lisploop"
OUT="$ROOT/docs/claim_c_phase1"
SBX="$OUT/_sandbox/v2"

cp -a "$SBX/tests/phase1.lisp" "$OUT/test-phase1.lisp"

# Generate unified diff patch against unmodified v2/
{
  diff -u "$ROOT/v2/record.lisp" "$SBX/record.lisp" --label "a/v2/record.lisp" --label "b/v2/record.lisp" || true
  diff -u "$ROOT/v2/synth.lisp" "$SBX/synth.lisp" --label "a/v2/synth.lisp" --label "b/v2/synth.lisp" || true
  diff -u "$ROOT/v2/task.lisp" "$SBX/task.lisp" --label "a/v2/task.lisp" --label "b/v2/task.lisp" || true
  diff -u "$ROOT/v2/tests/run.lisp" "$SBX/tests/run.lisp" --label "a/v2/tests/run.lisp" --label "b/v2/tests/run.lisp" || true
  diff -uN /dev/null "$SBX/tests/phase1.lisp" --label "a/v2/tests/phase1.lisp" --label "b/v2/tests/phase1.lisp" || true
} > "$OUT/phase1.patch"

echo "Generated $OUT/phase1.patch ($(wc -l < "$OUT/phase1.patch") lines)"

#!/usr/bin/env bash
# Build out-of-tree baseline (k0/v2) and patched (k1/v2) kernels from commit d4d54ee.
# Nothing under v2/ or docs/datasets/ in the working tree is modified.
#
#   bash docs/reflection_datasets/rebuild.sh /tmp/rds_work
set -euo pipefail

S="${1:?give a scratch directory, e.g. /tmp/rds_work}"
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
BASE="d4d54ee"
TASKS="$ROOT/v2/gates/results/tasks"

if [[ ! -d "$TASKS" ]]; then
  echo "no task files in $TASKS: run 'make -C v2 tasks' first" >&2
  exit 1
fi

mkdir -p "$S/k0" "$S/k1" "$S/out"
rm -rf "$S/k0/v2" "$S/k1/v2"

for k in k0 k1; do
  git -C "$ROOT" archive "$BASE" v2 | tar -x -C "$S/$k"
  ln -sfn "$ROOT/baselines" "$S/$k/baselines"
  mkdir -p "$S/$k/v2/gates/results"
  cp -r "$TASKS" "$S/$k/v2/gates/results/tasks"
done

(cd "$S/k1" && patch -p1 -s < "$HERE/kernel.patch")
cp "$HERE/extensions.lisp" "$S/k1/v2/extensions.lisp"
cp "$HERE/test-extensions.lisp" "$S/k1/v2/tests/extensions.lisp"

echo "=== Contract tests on patched out-of-tree kernel ($S/k1/v2) ==="
(cd "$S/k1/v2" && sbcl --noinform --dynamic-space-size 6000 --script tests/run.lisp | tail -n 5)

echo "=== Code complexity (measure_complexity.sh) ==="
bash "$ROOT/measure_complexity.sh" "$S/k0/v2" "$S/k1/v2"

#!/bin/bash
# The complexity of the kernel, and of some of its files each measured alone.
# measure_complexity.sh takes a directory, so each file is copied to one of its own.
#
#   bash docs/symmetry_audit/panel/complexity.sh NAME...     (names under v2/, without .lisp)
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../../.." && pwd)
WORK=$(mktemp -d)
printf 'v2: '
"$ROOT/measure_complexity.sh" "$ROOT/v2/" | tr -d '\n' | sed 's/.*"mean_sum"/mean_sum/'
echo
for name in "$@"; do
  mkdir -p "$WORK/$name"
  cp "$ROOT/v2/$name.lisp" "$WORK/$name/"
  printf '%s: ' "$name"
  "$ROOT/measure_complexity.sh" "$WORK/$name/" | tr -d '\n' | sed 's/.*"mean_sum"/mean_sum/'
  echo
done
wc -l "$ROOT"/v2/*.lisp | tail -1
ls "$ROOT"/v2/*.lisp | wc -l

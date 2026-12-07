#!/bin/bash
# Compare what rebuild.sh produced with the outputs saved in out/.
#   docs/reflection_audit/verify.sh [DIRECTORY]        (the directory given to rebuild.sh)
# Every line of every file in out/ is compared with the same line of the rebuilt file, after the
# seconds are removed, because seconds differ from run to run. So for each run this compares
# every task's verdict, cells and program, and the totals on the last line.
here="$(cd "$(dirname "$0")" && pwd)"
root="${1:-/tmp/reflection_audit}"
same=0; bad=0
strip() { sed -E 's/,? +[0-9]+\.[0-9]+ s( |$)/\1/' "$1"; }
for f in "$here"/out/*; do
  name=$(basename "$f"); other="$root/exp/$name"
  if [ ! -f "$other" ]; then echo "not rebuilt: $name"; bad=$((bad + 1)); continue; fi
  if diff <(strip "$f") <(strip "$other") > /dev/null; then same=$((same + 1)); else
    echo "DIFFERS: $name"; diff <(strip "$f") <(strip "$other") | head -n 6 | cut -c1-200
    bad=$((bad + 1)); fi
done
echo "$same files the same, $bad different"

#!/bin/bash
# Instruments of docs/v2_reflective_search/weekend-second-audit.md.
#
# Freezes two copies of the kernel in a scratch directory and runs the checks of the report's
# section 1 on each: `head` is commit 2e896cd, `work` is the uncommitted tree as it stood when
# it was audited on 14 December 2026 (kept in snapshot/, because the tree itself may since have
# changed).  Nothing is written to v2/.  Work is counted in cells, so the figures in out/ should
# come back exactly, whatever the machine and whatever JOBS is.
#
#   run.sh snap                 # make the two copies (needs the generated task files, see below)
#   run.sh tests cccc           # under a minute
#   run.sh public x4 x7         # about 2, 1 and 10 minutes on 32 processors
#   run.sh tables               # the tables of the report from whatever has been run
#   run.sh stage                # the sub-agents' scripts under $WORK/agents, paths rewritten
#   WORK=/some/dir JOBS=10 TREE=worktree run.sh snap public   # the tree as it is now, not as audited
#
# The task files are not in git: `make -C v2 tasks public-tasks x7-tasks` once in the live tree;
# they are read from v2/gates/results/tasks.  Needs sbcl, cccc, jq and python3.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../../.." && pwd)
BASE=${BASE:-2e896cd}
TREE=${TREE:-snapshot}
WORK=${WORK:-${TMPDIR:-/tmp}/weekend-second-audit}
JOBS=${JOBS:-10}
OUT=$WORK/out
SNAPSHOT=$HERE/snapshot/v2-audited-20261214.tar.gz
# The sub-agents' scripts name the directory they were written in; `stage` rewrites it.
ORIGIN=/tmp/claude-1000/s/059147338321/scratchpad

finish_copy () {  # finish_copy DIR : task files and the baselines beside a copy of v2/
  local d=$1
  mkdir -p "$d/v2/gates/results/tasks"
  # The X5 task files are 60 MB and only the X5 static arms read them: link, do not copy.
  rsync -a --exclude 'x5/' "$ROOT/v2/gates/results/tasks/" "$d/v2/gates/results/tasks/"
  [ -d "$ROOT/v2/gates/results/tasks/x5" ] && ln -sfn "$ROOT/v2/gates/results/tasks/x5" "$d/v2/gates/results/tasks/x5"
  ln -sfn "$ROOT/baselines" "$d/baselines"
}

snap () {
  if [ ! -d "$WORK/head/v2" ]; then
    mkdir -p "$WORK/head"
    git -C "$ROOT" archive "$BASE" v2 measure_complexity.sh docs/claim_c_phase3/data | tar -x -C "$WORK/head"
    finish_copy "$WORK/head"
  fi
  if [ ! -d "$WORK/work/v2" ]; then
    mkdir -p "$WORK/work"
    if [ "$TREE" = snapshot ]; then
      (cd "$HERE/snapshot" && sha256sum -c --quiet SHA256SUMS)
      tar -xzf "$SNAPSHOT" -C "$WORK/work"
    else
      # The tree as it is now: tracked files as they stand, and untracked ones git does not ignore.
      (cd "$ROOT" && { git ls-files -z v2; git ls-files -z --others --exclude-standard v2; } \
         | grep -zv '__pycache__' | tar --null -T - -cf -) | tar -x -C "$WORK/work"
    fi
    cp "$WORK/head/measure_complexity.sh" "$WORK/work/"
    mkdir -p "$WORK/work/docs/claim_c_phase3"
    cp -r "$WORK/head/docs/claim_c_phase3/data" "$WORK/work/docs/claim_c_phase3/"
    finish_copy "$WORK/work"
  fi
  mkdir -p "$OUT"
  echo "copies under $WORK: head ($BASE) and work ($TREE)"
}

both () {  # both TAG HEAP ARGS... : run one gate script on both copies at once, keep output and time
  local tag=$1 heap=$2; shift 2
  local script=$1; shift
  for d in head work; do
    ( cd "$WORK/$d/v2" && { time sbcl --noinform --dynamic-space-size "$heap" --script "$script" "$@" \
        > "$OUT/$tag-$d.txt" 2> "$OUT/$tag-$d.err"; } 2> "$OUT/$tag-$d.time" || true ) &
  done
  wait
}

run_tests () {   # the kernel's own test suite on each copy (report, section 1)
  both test 4000 tests/run.lisp
  for d in head work; do echo "== tests, $d"; tail -3 "$OUT/test-$d.txt"; done
}

run_cccc () {    # complexity by file and by cluster (section 3)
  for d in head work; do cccc "$WORK/$d"/v2/*.lisp > "$OUT/cccc-$d.json" 2>/dev/null; done
  python3 -I "$HERE/tools/cccc_table.py" "$OUT" | tee "$OUT/cccc_tables.txt"
}

run_public () {  # the public gate: default search, no library, four outside sets (section 4.1)
  both public 8000 gates/public.lisp "jobs=$JOBS"
  for d in head work; do echo "== public, $d"; grep -E '^(lf250|eclist|sygus|1darc) |GATE|passed|failed' "$OUT/public-$d.txt" | cut -c1-200; done
  python3 -I "$HERE/tools/compare_public.py" "$WORK" | tee "$OUT/public_task_by_task.txt"
}

run_x4 () {      # X4 with the pinned library, early and wake arms (section 4.2)
  for arm in early wake; do both "x4-$arm" 20000 gates/x4.lisp "$arm"; done
  for d in head work; do for arm in early wake; do echo "== x4 $arm, $d"; tail -6 "$OUT/x4-$arm-$d.txt" | cut -c1-220; done; done
}

run_x7 () {      # X7 on the 1D-ARC transfer suite, four arms (section 4.3)
  both x7-1darc 6000 gates/x7.lisp 1darc-xfer arms=cold-p4,placebo,struct-noreplay,full "jobs=$JOBS"
  # The readers with no scope policy. The arm exists only in the tree's gate, not at 2e896cd.
  ( cd "$WORK/work/v2" && { time sbcl --noinform --dynamic-space-size 6000 --script gates/x7.lisp \
      1darc-xfer arms=cold-p4,unrestricted "jobs=$JOBS" > "$OUT/x7-1darc-unrestricted-work.txt" \
      2> "$OUT/x7-1darc-unrestricted-work.err"; } 2> "$OUT/x7-1darc-unrestricted-work.time" || true )
  for d in head work unrestricted-work; do echo "== x7 1darc-xfer, $d"; sed -n '/^Stage-/p;/^arm/,/^Elapsed/p;/^GATE/,$p' "$OUT/x7-1darc-$d.txt" | cut -c1-200; done
}

tables () {      # every table that can be made from what has been run, and the recorded X5 control
  [ -f "$OUT/cccc-head.json" ] && python3 -I "$HERE/tools/cccc_table.py" "$OUT"
  [ -f "$WORK/work/v2/gates/results/public-lf250.txt" ] && python3 -I "$HERE/tools/compare_public.py" "$WORK"
  python3 -I "$HERE/tools/tally_static.py" "$HERE/agents/x5/static"
}

stage () {       # the sub-agents' scripts, with the directory they were written in replaced by $WORK
  mkdir -p "$WORK/agents"
  rsync -a "$HERE/agents/" "$WORK/agents/"
  # Every text file, not only scripts: the job lists (*.txt) name scripts by full path.
  # The copies under agents/ here keep the original path, as the record of what was run.
  grep -rlIF "$ORIGIN" "$WORK/agents" | xargs -r sed -i "s|$ORIGIN|$WORK|g"
  # The X5 static arms ran on the kernel of 12 December that produced the agent's primary runs.
  local frozen=$ROOT/v2/gates/results/x5-frozen-20261212/v2
  [ -d "$frozen" ] && ln -sfn "$frozen" "$WORK/agents/x5/frozen1212"
  echo "staged under $WORK/agents; they read $WORK/head/v2 and $WORK/work/v2 (run 'snap' first)"
}

[ $# -gt 0 ] || { sed -n '2,20p' "$0"; exit 1; }
for word in "$@"; do
  case $word in
    snap) snap ;;
    tests) snap; run_tests ;;
    cccc) snap; run_cccc ;;
    public) snap; run_public ;;
    x4) snap; run_x4 ;;
    x7) snap; run_x7 ;;
    tables) tables ;;
    stage) stage ;;
    *) echo "unknown word: $word" >&2; exit 1 ;;
  esac
done

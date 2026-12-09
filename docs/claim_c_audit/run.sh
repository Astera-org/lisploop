#!/bin/bash
# Reproduce the measurements of docs/claim_c_audit.md. Every script reads a snapshot of v2/ at
# HEAD and changes nothing in the kernel.
#
#   docs/claim_c_audit/run.sh [a] [l] [u] [ledger] [scope] [budget10]     (none named: all but budget10)
#
# Needs the public task files: `make -C v2 public-tasks`. About 25 processes at the peak.
set -e
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd)
out=$here/out; mkdir -p "$out"
snap=$(mktemp -d); trap 'rm -rf "$snap"' EXIT
git -C "$root" archive HEAD v2 | tar -x -C "$snap"
common=$snap/v2/gates/common.lisp
tasks=$root/v2/gates/results/tasks/public; records=$root/v2/gates/public
sb="sbcl --dynamic-space-size 12000 --script"
what=${*:-a l u ledger scope}

shards() {  # shards ARM LABEL N FACTOR SET...
  local arm=$1 label=$2 n=$3 factor=$4; shift 4
  for set in "$@"; do
    case $set in lf250|eclist) budget=$((50000000*factor));; *) budget=$((20000000*factor));; esac
    for i in $(seq 0 $((n-1))); do
      # c003 of LF250 overflows the stack when the grammar is cut to (+ at tabulate): left out
      SKIP=$([ "$arm" = scope ] && echo c003) $sb "$here/exp_p_ledger.lisp" "$common" $arm $set $budget $i $n \
        "$tasks/$set.sexp" "$records/$set-record.sexp" "$out/$label-$set-part$i.txt" > "$out/$label-$set-log$i.txt" 2>&1 &
    done
  done
  wait
  for set in "$@"; do cat "$out/$label-$set-part"*.txt > "$out/$label-$set.txt"; rm -f "$out/$label-$set-part"*.txt "$out/$label-$set-log"*.txt; done
}

for w in $what; do
  case $w in
    a) $sb "$here/exp_a_determinize.lisp" "$common" 20000000 | tee "$out/a_determinize.txt";;
    l) for m in 3 5 7; do $sb "$here/exp_l_laws.lisp" "$common" $m "$tasks" "$records"; echo; done | tee "$out/l_laws.txt";;
    u) python3 "$here/au_census.py" "$records" | tee "$out/u_au_census.txt";;
    ledger) shards ledger ledger 6 1 lf250 eclist sygus 1darc; python3 "$here/ledger_tab.py" "$out" | tee "$out/p_ledger.txt";;
    scope) shards scope scope 6 1 lf250 eclist sygus 1darc; python3 "$here/scope_tab.py" "$out" scope | tee "$out/s_scope.txt";;
    budget10) shards budget budget10 4 10 lf250 eclist sygus; python3 "$here/scope_tab.py" "$out" budget10 | tee "$out/b_budget10.txt";;
  esac
done

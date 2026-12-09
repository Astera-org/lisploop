# Multi-step label reach: scripts and outputs

The measurements behind `docs/multistep_reach.md`. Every script loads a kernel directory and
changes nothing in it: the instruments are overlays (wrapped functions and the kernel's own hooks).
`run.sh` takes its kernel from `git archive HEAD v2`, so a run never reads a file someone is editing.

## Files

| File | What it is |
|:--|:--|
| `reach.lisp` | The instrument. Records every candidate of a search, builds a label graph for an abstraction from sampled probes, bounds the cost from a class's labels to the wanted labels, and says what a filter with that bound would have kept. No change of behaviour: cells with it equal cells without. |
| `reach_bench.lisp` | Runs the default search with `reach.lisp` (the ceiling audit), or with `plain=1` runs the kernel's own arms: `arm=types` (arm 3), `arm=tentative` (arm 6), `probe-cost=N` for the size of the bank the vocabulary's probes come from. |
| `ida_bench.lisp` | The real test, no oracle: the leaf route alone, either as it is (`mode=leaf`) or restarted in rounds R = 2, 3, ... where a class of size s with bound H sleeps while s + H > R (`mode=rounds`, `absn=`, `horizon=`). Counts the cells of every round, the label reads, and the last round alone. |
| `graph_stats.lisp` | Control: how far apart two values are in each label graph under four sets of operators. |
| `c2_variants.lisp` | Exp C2 of `topological_synthesis.md` §4.3 again, on 100 tasks, with one graph per word, with the depth not given, and with the answers lost counted. |
| `pool.lisp` | Probe rows drawn from the inputs of a task file (`domain=tasks`). |
| `summ.py` | Table of a ceiling audit: for each abstraction and filter, work kept, answers lost, label reads. Also `shards`, which every table script uses to take the files of one run: `NAME.SHARD.out` and no other. Until 8 December they took `NAME.[0-9]*.out`, which gave the run `a-kl-e0` the files of `a-kl-e0.02` as well (the note at the head of §8.4 of the report). |
| `openbanks.py` | Enumeration by the problem a bank serves, with or without a wanted column. |
| `sizes.py`, `moves.py`, `bydepth.py`, `verdicts.py`, `ledger.py`, `labelshare.py` | Comparisons of real runs: verdicts, cells, label reads, cells on the tasks sound in both, programs that changed or grew, the kernel's ledger by kind of work. |
| `tab.py` | The leaf-route tables of the report as markdown (expects the run names of my scratch directory; adapt the paths). |
| `words.lisp` | The word chooser of §8 of the report. Candidate words from the kernel's grammar of words, or from that grammar with the library in it; a judge that replays the bounded search, with the filter on, over banks the library makes on made-up rows; a greedy choice. Also reads a word file back as features. |
| `words_bench.lisp` | Runs the chooser and writes the chosen words: `PREFIX-POOL-eLOSS.words`. `pools=k,kl`, `epsilons=`, `shape=library\|one`, `top=`, `targets=`, `play-seed=`, `show=N` (the runners-up of each step). |
| `wtab.py` | The tables of §8 as markdown, from runs named `wSET-ARM` (`WDIR`, `WSETS` in the environment). |
| `wake.lisp` | The wake-up store of §9 of the report: one search in place of the rounds. A bank that serves a problem with a wanted column keeps a bound; a class whose size and bound exceed it stays stored and is taken out of the indexes; when the bound rises the classes it admits are put back and the stored levels are caught up, each compared before it is stored. Four kernel functions are wrapped. `(install-wake)` and `*wake-absn*`; `*wake-compare*` nil leaves the comparisons of catch-ups out; `*wake-audit*` checks the store against its definition. |
| `wake_plus.lisp` | The restored wake-up store of §10 of the report, extending `wake.lisp` without modifying `v2/`: per-row Knuth (1977) shortest-hyperpath DP seeded from actual row leaves (with true `:bool` size 3, no vacuous `try` slot-1 edge, and the `:int` decode meta-edge), pre-evaluation verb-table sleeping on enumeration and `compare-level`, lazy row-0-first class labelling, $O(1)$-cached per-row step-bound arrays, and `next-level` advancement across empty awake levels. Also provides `*strict-word-cost*` for inner-VM word metering. |
| `wake_public.lisp` | Loads the store into `v2/gates/public.lisp` (`with='(load ".../wake_public.lisp")'`, with `absn=none\|types\|handj\|words`, `words=FILE`, and `plus=1` for `wake_plus.lisp` beside it). With `WAKE_COUNTS=PREFIX` in the environment it writes the store's counts for each task. |
| `waketab.py` | The tables of §9 as markdown, from runs named `SET-ARM` (`WSETS` in the environment). |
| `wakeplustab.py` | The tables of §10 as markdown (`wakeplustab.py DIR`): leaf-route ablations, plain vs. held-ahead breakdown, strict inner-VM word-cost audit, 3-process timing block, and full all-routes search with the library in scope. |
| `pubtab.py` | The public-set table of §9 and §10: `pubtab.py DIR ARM ...` reads what `gates/public.lisp` printed for each arm (`DIR/ARM.txt`) and the counts files. |
| `make_deep_practice.py` | 300 fresh deep tasks that share no program with the deep battery: the practice set of §8. |
| `run.sh` | `run.sh LABEL NSHARDS SCRIPT key=value ...` writes `out/LABEL.txt` and `out/LABEL.sum`. |
| `out/` | Compact outputs: `ceiling_*.txt`, `banks_*.txt`, `graph_stats.txt`, `c2_variants.txt`, `real_*.txt`. `strict` in a name is the acceptance rule at `a337350`; `off` is `*use-size-order*` nil, the default from `56235e4`. For §8: `words/` (the chosen words; `a-` is the main run, `b-` the same with another self-play seed, `o4-` and `o5-` the banks of one sequence to size 4 and 5; `k` the kernel's grammar, `kl` with the library in it; `eN` the loss allowed), `chooser_*.txt` (what each run chose, step by step), `real_words.txt` (the rounds test on the four test sets and the two practice sets). |

Abstractions (`absn=`): `types` (no words); `hand` (the four sequence words of Exp C2 and three like them on integers, one graph each);
`handj` (the same, the words of a kind merged into one); `learned`, `learnedj` (words chosen with
the kernel's scoring from the sampled probes); `kernel6` (the words `build-vocabulary` chooses for
the 51 functions); `words` with `words=FILE` (in `ida_bench.lisp`: the words of a file that
`words_bench.lisp` wrote, those of a kind merged). In `reach_bench.lisp` a `+` after the name asks
for the bound that also wants a sibling for every two-argument step.

## Reproduction

LF250 and the DreamCoder list tasks are converted with `docs/datasets/` (see its README); the LF250
data is never committed. The deep battery: `python3 docs/datasets/make_deep.py DEPTH 60` for
depths 2 to 6, concatenated.

```bash
cd /path/to/lisploop
R=docs/multistep_reach
B=v2/gates/results/tasks/battery.sexp

# a kernel to read (run.sh makes the same copy on first use)
mkdir -p $R/out/kernel && git archive HEAD v2 | tar -x -C $R/out/kernel
K=$R/out/kernel/v2/

# Exp C2 and its variants; the graph control
sbcl --noinform --dynamic-space-size 8000 --script $R/c2_variants.lisp $K
sbcl --noinform --dynamic-space-size 8000 --script $R/graph_stats.lisp kernel=$K

# ceiling audit (all routes), then the tables
bash $R/run.sh x4 6 reach_bench.lisp tasks=$B filter=x4held scope=all \
     absn=types,hand,hand+,handj,handj+,learned,learned+,learnedj,learnedj+,kernel6
python3 $R/summ.py $R/out/x4.txt;  python3 $R/openbanks.py $R/out/x4.txt
bash $R/run.sh lf 8 reach_bench.lisp tasks=LF250.sexp scope=none \
     absn=types,hand,hand+,handj,handj+,learned,learned+,learnedj,learnedj+

# the kernel's own one-step arms, all routes
bash $R/run.sh x4-default 3 reach_bench.lisp tasks=$B filter=x4held plain=1
bash $R/run.sh x4-arm6    3 reach_bench.lisp tasks=$B filter=x4held plain=1 arm=tentative
bash $R/run.sh x4-arm6p3  3 reach_bench.lisp tasks=$B filter=x4held plain=1 arm=tentative probe-cost=3
python3 $R/verdicts.py $R/out/x4-default.txt $R/out/x4-arm6p3.txt
python3 $R/ledger.py $R/out/x4-arm6.txt

# the real rounds test, leaf route
bash $R/run.sh l-leaf   3 ida_bench.lisp tasks=$B filter=x4held mode=leaf
bash $R/run.sh l-arm6   3 ida_bench.lisp tasks=$B filter=x4held mode=leaf arm=tentative probe-cost=3
bash $R/run.sh l-types  3 ida_bench.lisp tasks=$B filter=x4held mode=rounds absn=types
bash $R/run.sh l-handj1 3 ida_bench.lisp tasks=$B filter=x4held mode=rounds absn=handj horizon=1
bash $R/run.sh l-handj  3 ida_bench.lisp tasks=$B filter=x4held mode=rounds absn=handj
bash $R/run.sh l-both   3 ida_bench.lisp tasks=$B filter=x4held mode=rounds absn=handj arm=tentative probe-cost=3
python3 $R/sizes.py $R/out/l-leaf.txt $R/out/l-arm6.txt $R/out/l-types.txt $R/out/l-handj1.txt $R/out/l-handj.txt $R/out/l-both.txt
```

The word chooser and its test (§8 of the report; kernel `d924c21` or later):

```bash
# choose: both pools at three limits of loss (about 3 minutes on 28 threads; writes out/words/a-*.words)
sbcl --noinform --dynamic-space-size 48000 --script $R/words_bench.lisp kernel=$K \
     out=$R/out/words/a pools=k,kl epsilons=0,0.02,0.05 targets=25 threads=28
# variants: another self-play seed; banks of one sequence to size 4 and 5
sbcl --noinform --dynamic-space-size 48000 --script $R/words_bench.lisp kernel=$K \
     out=$R/out/words/b pools=kl epsilons=0 targets=25 play-seed=20270001 show=8
sbcl --noinform --dynamic-space-size 64000 --script $R/words_bench.lisp kernel=$K \
     out=$R/out/words/o5 pools=kl epsilons=0,0.02 targets=25 shape=one top=5

# the rounds test with a word file (words= takes an absolute path), beside its references
W=$PWD/$R/out/words
bash $R/run.sh wx4-leaf     3 ida_bench.lisp tasks=$B filter=x4held mode=leaf
bash $R/run.sh wx4-arm6     3 ida_bench.lisp tasks=$B filter=x4held mode=leaf arm=tentative
bash $R/run.sh wx4-types    3 ida_bench.lisp tasks=$B filter=x4held mode=rounds absn=types
bash $R/run.sh wx4-handj    3 ida_bench.lisp tasks=$B filter=x4held mode=rounds absn=handj
bash $R/run.sh wx4-a-kl-e0  3 ida_bench.lisp tasks=$B filter=x4held mode=rounds absn=words words=$W/a-kl-e0.words
bash $R/run.sh wx4-a-kl-e0-a6 3 ida_bench.lisp tasks=$B filter=x4held mode=rounds absn=words words=$W/a-kl-e0.words arm=tentative
WDIR=$R/out WSETS="x4:X4 held-out" python3 $R/wtab.py arm6:"Arm 6" handj:"Hand words" a-kl-e0:"Chosen" a-kl-e0-a6:"Chosen and arm 6"

# the practice sets: the kept half of X4 (filter=x4kept), and fresh deep tasks
python3 $R/make_deep_practice.py docs/datasets deep-23456.sexp deep-practice.sexp
```

The wake-up store (§9 of the report; kernel `7d60528` or later). `ida_bench.lisp` takes
`mode=wake` with the same `absn=` and `words=` as `mode=rounds`; `compare=0` for catch-ups that
only store, `audit=1` for the check (small tasks), `only=NAME,NAME` for single tasks,
`probe-rows=N` for the rows behind the label graph (300). Outputs of §9: `out/wake_leaf_tables.txt`
(all of `waketab.py`), `out/wake_public_tables.txt` (`pubtab.py`), `out/wake_public_*.txt` (what
the gate printed for each arm).

```bash
E=docs/datasets                 # wherever deep-23456.sexp is
P=v2/gates/results/tasks/public # eclist.sexp and lf250.sexp: make -C v2 public-tasks
run() {                         # run SET NSHARDS ARM key=value ...: with the set's tasks
  local s=$1 n=$2 arm=$3; shift 3
  case $s in kx4) t="tasks=$B filter=x4held";; kdeep) t="tasks=$E/deep-23456.sexp";;
             kdc) t="tasks=$P/eclist.sexp";;   klf) t="tasks=$P/lf250.sexp";; esac
  bash $R/run.sh $s-$arm $n ida_bench.lisp $t "$@"
}
for s in kx4 kdeep kdc klf; do
  run $s 3 leaf     mode=leaf
  run $s 3 arm6     mode=leaf arm=tentative
  run $s 3 c-none   mode=wake absn=none            # the control: the leaf route to the cell
  for w in "types absn=types" "handj absn=handj" "kl0 absn=words words=$W/a-kl-e0.words" \
           "klb absn=words words=$W/b-kl-e0.words" "learnedj absn=learnedj"; do
    set -- $w; name=$1; shift
    run $s 3 r-$name mode=rounds "$@"
    run $s 3 c-$name mode=wake "$@"
  done
  run $s 3 n-handj  mode=wake absn=handj compare=0
  run $s 3 n-kl0    mode=wake absn=words words=$W/a-kl-e0.words compare=0
done
WSETS="kx4:X4 held-out;kdeep:Deep;kdc:DreamCoder;klf:LF250" python3 $R/waketab.py $R/out
# the probe-rows rows of §9.4: the same with a suffix on the run's name
run kx4 3 n-handj-p1200 mode=wake absn=handj compare=0 probe-rows=1200

# the four public sets, default search, no library: the control must give the record
A="(load \"$PWD/$R/wake_public.lisp\")"
(cd v2 && sbcl --noinform --script gates/public.lisp jobs=12 label=wake-none  absn=none  with="$A")
(cd v2 && sbcl --noinform --script gates/public.lisp jobs=12 label=wake-types absn=types with="$A")
(cd v2 && sbcl --noinform --script gates/public.lisp jobs=12 label=wake-handj absn=handj with="$A")
(cd v2 && sbcl --noinform --script gates/public.lisp jobs=12 label=wake-kl0   absn=words words=$W/a-kl-e0.words with="$A")
```

The restored Knuth + pre-evaluation wake-up store (§10 of the report; `wake_plus.lisp`). `ida_bench.lisp`
takes `mode=wake-plus` with optional flags `knuth=1|0`, `preeval=1|0`, `precompare=1|0`,
`table-reads=1|0` (default `1`, matching `vocab.lisp`), `strict-word=0|1`, and `routes=leaf|all`. Outputs of §10: `out/wake_plus_tables.txt`
(`wakeplustab.py`), `out/wake_plus_public_tables.txt` (`pubtab.py`), and
`out/wake_plus_public_{handj,kl0}.txt`.

```bash
for s in x4 deep dc lf; do
  case $s in x4) t="tasks=$B filter=x4held";; deep) t="tasks=$E/deep-23456.sexp";;
             dc) t="tasks=$P/eclist.sexp";;   lf)   t="tasks=$P/lf250.sexp";; esac
  bash $R/run.sh $s-leaf    3 ida_bench.lisp $t mode=leaf
  bash $R/run.sh $s-arm6    3 ida_bench.lisp $t mode=leaf arm=tentative
  bash $R/run.sh $s-c-handj 3 ida_bench.lisp $t mode=wake      absn=handj
  bash $R/run.sh $s-k-handj 3 ida_bench.lisp $t mode=wake-plus absn=handj preeval=0
  bash $R/run.sh $s-pe-handj 3 ida_bench.lisp $t mode=wake-plus absn=handj precompare=0
  bash $R/run.sh $s-p-handj 3 ida_bench.lisp $t mode=wake-plus absn=handj
  bash $R/run.sh $s-c-kl0   3 ida_bench.lisp $t mode=wake      absn=words words=$W/a-kl-e0.words
  bash $R/run.sh $s-p-kl0   3 ida_bench.lisp $t mode=wake-plus absn=words words=$W/a-kl-e0.words
done

# all-routes search WITH the 51 library functions in scope
for s in "ax4:tasks=$B filter=x4held" "adeep:tasks=$E/deep-23456.sexp"; do
  p="${s%%:*}"; t="${s#*:}"
  bash $R/run.sh $p-default 3 ida_bench.lisp $t routes=all mode=leaf
  bash $R/run.sh $p-arm6    3 ida_bench.lisp $t routes=all mode=leaf arm=tentative
  bash $R/run.sh $p-c-handj 3 ida_bench.lisp $t routes=all mode=wake      absn=handj
  bash $R/run.sh $p-p-handj 3 ida_bench.lisp $t routes=all mode=wake-plus absn=handj
  bash $R/run.sh $p-c-kl0   3 ida_bench.lisp $t routes=all mode=wake      absn=words words=$W/a-kl-e0.words
  bash $R/run.sh $p-p-kl0   3 ida_bench.lisp $t routes=all mode=wake-plus absn=words words=$W/a-kl-e0.words
done
python3 $R/wakeplustab.py $R/out

# public sets (no library) with wake_plus.lisp enabled via plus=1
(cd v2 && sbcl --noinform --script gates/public.lisp jobs=12 label=wake-plus-handj plus=1 absn=handj with="$A")
(cd v2 && sbcl --noinform --script gates/public.lisp jobs=12 label=wake-plus-kl0   plus=1 absn=words words=$W/a-kl-e0.words with="$A")
```

`run.sh` makes its copy of the kernel once: delete `out/kernel/` after a commit to `v2/` to read the
new one.

Both bench scripts take `size-order=0` or `size-order=1` to set `*use-size-order*`; without it the
default of the kernel they load stands (strict at `a337350`, off from `56235e4`). The report gives
both. `run.sh` reads `HEAD`; set `KERNEL` to a directory to read another commit's `v2/`.

Cells are exact and repeat from run to run; seconds do not. Budget is 50,000,000 cells a task
(`budget=`). A shard count changes nothing but the time.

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
| `summ.py` | Table of a ceiling audit: for each abstraction and filter, work kept, answers lost, label reads. |
| `openbanks.py` | Enumeration by the problem a bank serves, with or without a wanted column. |
| `sizes.py`, `moves.py`, `bydepth.py`, `verdicts.py`, `ledger.py`, `labelshare.py` | Comparisons of real runs: verdicts, cells, label reads, cells on the tasks sound in both, programs that changed or grew, the kernel's ledger by kind of work. |
| `tab.py` | The leaf-route tables of the report as markdown (expects the run names of my scratch directory; adapt the paths). |
| `run.sh` | `run.sh LABEL NSHARDS SCRIPT key=value ...` writes `out/LABEL.txt` and `out/LABEL.sum`. |
| `out/` | Compact outputs: `ceiling_*.txt`, `banks_*.txt`, `graph_stats.txt`, `c2_variants.txt`, `real_*.txt`. `strict` in a name is the acceptance rule at `a337350`; `off` is `*use-size-order*` nil, the default from `56235e4`. |

Abstractions (`absn=`): `types` (no words); `hand` (the four sequence words of Exp C2 and three like them on integers, one graph each);
`handj` (the same, the words of a kind merged into one); `learned`, `learnedj` (words chosen with
the kernel's scoring from the sampled probes); `kernel6` (the words `build-vocabulary` chooses for
the 51 functions). In `reach_bench.lisp` a `+` after the name asks for the bound that also wants a
sibling for every two-argument step.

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

Both bench scripts take `size-order=0` or `size-order=1` to set `*use-size-order*`; without it the
default of the kernel they load stands (strict at `a337350`, off from `56235e4`). The report gives
both. `run.sh` reads `HEAD`; set `KERNEL` to a directory to read another commit's `v2/`.

Cells are exact and repeat from run to run; seconds do not. Budget is 50,000,000 cells a task
(`budget=`). A shard count changes nothing but the time.

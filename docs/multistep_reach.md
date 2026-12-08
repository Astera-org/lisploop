# Multi-step label reach for the vocabulary: audit, tests, plan

2026-12-07. An audit of `docs/topological_synthesis.md` §6.1 item 3 (with its evidence, Exp C2 in
§4.3, and its design, §6.2), tested on a frozen copy of the kernel at commit `a337350`. Nothing
under the live `v2/` was edited; every instrument is an overlay. Scripts, commands and compact
outputs are in `docs/multistep_reach/`.

The acceptance default changed while this was under way: commit `56235e4` sets `*use-size-order*`
to nil and changes no other kernel source. The real runs were made under both: "strict" is the
rule at `a337350`, "off" is the same snapshot with the switch set to nil, which gives the cells of
`56235e4` exactly (checked on X4: 1,629,470,704). The two give the same picture.

## 1. Verdict

Item 3 bundles four proposals. They do not stand or fall together.

| Part of item 3 | Verdict | Evidence |
|:--|:--|:--|
| Replace the 581M-cell probe bank of `observe-library` with cheap probes | **Holds, and for less than proposed.** One keyword (`:max-cost 3`) builds the vocabulary in 6.8M cells instead of 598.6M, and the search does as well: fewer cells on X4 and the deep battery, within 0.2% on LF250 and DreamCoder. No new sampler is needed. | §5.1 |
| Multi-step reach over **one graph per word**, largest distance taken (what §6.2 specifies) | **Does not hold in the kernel.** With the kernel's operators every label of a word reaches every other in two cheap steps, so looking further than one step drops nothing more. | §3, §4, §5.2 |
| Multi-step reach at all (words **merged** into one state, as Exp C2 actually ran) | **A real effect in the leaf route, with conditions.** As tested (restarts, label reads counted) it only matches the kernel's existing one-step arm: 0.53 to 0.76 of the leaf route's cells on tasks solved both ways, against 0.55 to 0.74. A store that kept its classes between rounds would reach about 0.47 to 0.69. It needs hand-quality merged words, it cannot be exact, and it is diluted in the whole search. | §5.2 |
| Cost `net +55` to `+70` `cccc` | **Too low.** The bound alone is about 180 points as I wrote it, and the estimate leaves out the store change that an unknown answer size forces. | §6 |

Three things the proposal did not see:

1. **Exp C2 gave every arm the answer's depth.** The kernel does not know it, so multi-step reach
   needs rounds (a bound R = 2, 3, ... on answer size) or a store that can put classes to sleep and
   wake them. Restarting costs 1.03x to 1.40x on solved tasks before any gain.
2. **Multi-step cannot be exact.** To accept a term of size B as the smallest, every level below B
   must have been compared. One step can be put off inside a level (arm 6 does this). Putting off a
   class two or more levels down leaves its descendants unbuilt, so "smallest" then rests on
   sampled tables. Under the strict rule no answer grew in any test. With size order off the kernel
   no longer promises the smallest, and the restart frame alone returns a larger program on 1 to 5
   tasks a battery; hand words add at most one more.
3. **Most cells are out of reach of any label aim.** Work in banks that have a wanted column is
   about half of all cells on X4, and 14% to 17% on LF250 and DreamCoder with no library.
   Enumeration in banks with none (the fold "step", "keep" and aggregate problems) is 45% to 52%.
   On LF250 and DreamCoder with no library the leaf route alone solves 3 and 38 tasks.

Recommendation: take the cheap-probe change; do not put multi-step reach in the kernel yet; run
the three overlay experiments of §7 first.

## 2. Setup

- **Kernel.** `git archive a337350 v2`, read-only. `./measure_complexity.sh v2/`: 2148; `vocab.lisp` 212.
- **Datasets.** X4 held-out (339 tasks, the 51 library functions in scope); the deep battery
  (`make_deep.py`, 60 tasks at each depth 2 to 6); DreamCoder lists (217); LF250 (250). The last two
  with no library and with the 51 in scope. Budget 50,000,000 cells a task.
- **Baselines of the default search, reproduced to the cell** (sound / impostors / not determined /
  unsolved; cells):

  | | Strict | Size order off |
  |:--|:--|:--|
  | X4 | 297 / 2 / 22 / 18; 1,814,944,227 | 297 / 3 / 25 / 14; 1,629,470,704 |
  | LF250, no library | 92 / 1 / 1 / 156; 7,823,606,086 | 108 / 13 / 2 / 127; 7,541,502,766 |
  | DreamCoder, no library | 150 / 5 / 15 / 47; 2,622,683,407 | 161 / 14 / 15 / 27; 2,036,992,103 |

  The two X4 figures are the ones on record. Cells with the recorder installed equal cells without.
- **Words.** A word maps a value to one of a few labels. `hand`: the four sequence words of Exp C2
  (length capped at 4, parity, sign, order) and three like them on integers, one graph each. `handj`:
  the same words, those of a kind merged into one state (89 states on sequences with the library).
  `learned`, `learnedj`: words picked with the kernel's own scoring (`told-share`, `told-bits`) from
  sampled probes; merged they make 912 states. `kernel6`: the words `build-vocabulary` picks.
- **Bound.** For a class of size s, H is the least cost of a path of one step or more, in the label
  graph, from its labels to the wanted labels, the largest over rows and words. A class can be part
  of an answer of size B only if s + H <= B. "One step" judges only classes one node below the
  bound, as `aim-at` does. "Any horizon" judges every class.
- **Three instruments.** (a) Exp C2 run again with variants. (b) A ceiling audit: record a whole
  default search, then ask what a filter with the bound would have kept; no behaviour change, so it
  is an upper limit with an oracle for the answer's size. (c) Real runs: the kernel's own arms 3 and
  6, and a restart-rounds test of the bound in the kernel's own enumerator with no oracle.

A correction made on the way: my first bound let a path leave a word through the feature that tells
nothing and come back at any label, which put everything within two steps and hid the multi-step
effect for merged words. A control (`graph_stats.lisp`) exposed it; the bound now stays inside one
word of each kind. Every figure below is from the corrected version.

## 3. Audit of Exp C2

C2 reproduces to the cell (436,545 cells to build; 1.62x / 2.44x at depth 4, 1.53x / 3.29x at
depth 5). What its figure rests on:

| Feature of C2 | Effect |
|:--|:--|
| Every arm is told the answer's depth | The bound `h <= D - size` is unusable in the kernel as it stands. |
| A private enumerator over 25 one-argument sequence functions | Irreversible steps leave 28% of value pairs unreachable (table below). The kernel's operator set leaves none. |
| The four words are merged into one 75-state graph | §6.2 then proposes one graph per word, which C2 never ran. |
| A class that fails the bound is dropped after it is evaluated, for good | In the kernel that is a lost answer unless something brings the class back. |
| Its plain arm compares only the last layer | The kernel's leaf route compares every layer: 15,326,211 cells against C2's 17,225,233 at depth 4, 160,722,023 against 223,800,185 at depth 5. |
| Lost answers are charged the fallback in the multi-step arm only | Multi-step loses 3 of 25 before the fallback, one-step 2 of 25. |
| 25 tasks a depth | On 100 tasks, with the depth given, the speed-up is flat from depth 4 to 5 (2.05x → 2.08x). |

On 100 tasks a depth (`c2_variants.lisp`; speed-up over C2's plain arm, answers lost of 100):

| Graph, probes | One step, d4 → d5 | Any horizon, depth given | Any horizon, in rounds, against the kernel-style plain arm | Lost |
|:--|:--|:--|:--|:--|
| Merged, 600 | 1.50x → 1.36x | 2.05x → 2.08x | 1.93x → 2.25x | 5, 4 |
| Merged, 2,400 | 1.60x → 1.40x | 2.24x → 2.21x | 2.11x → 2.38x | 1, 2 |
| One per word, 600 or 2,400 | 1.21x → 1.15x | 1.38x → 1.44x | 1.30x → 1.48x | 0, 2 |

So in C2's own world the multi-step gain is about 2x for merged words and about 1.4x for one graph
per word, and merged words lose 1 to 5 answers in 100.

**Why it does not carry over.** Share of value pairs (400 x 200 sequences from library probes) by
the bound from one to the other:

| Operators | Graph | Same | 1 | 2 | 3 | 4 | Unreachable |
|:--|:--|--:|--:|--:|--:|--:|--:|
| 25 one-argument sequence functions (C2) | per word | 8.6% | 51.2% | 12.3% | 0 | 0 | **27.9%** |
| | merged | 8.6% | 38.8% | 27.4% | 12.7% | 1.5% | **11.1%** |
| The 51 library functions | per word | 8.6% | 51.2% | 32.2% | 8.1% | 0 | 0 |
| | merged | 8.6% | 38.8% | 34.9% | 17.8% | 0 | 0 |
| What a bank has (library and kernel operators) | per word | 8.6% | 51.2% | 40.2% | 0 | 0 | 0 |
| | merged | 8.6% | 38.8% | 39.1% | 13.6% | 0 | 0 |

A multi-step filter earns only where the bound exceeds 2. Per word that share is zero in a bank.
Merged it is 13.6%. A conditional in the graph changes nothing.

## 4. Ceiling audit, all routes

Where the cells of the default search go (strict / size order off):

| | X4 | DreamCoder, no library | LF250, no library |
|:--|--:|--:|--:|
| Work in banks that have a wanted column (enumeration and comparison) | 49.6% / 48.2% | 17.4% / 16.5% | 14.2% / 14.5% |
| Enumeration in banks with none | 46.8% / 48.0% | 51.0% / 51.6% | 47.8% / 45.0% |
| Largest single consumer: the fold "step" problem, no wanted column | 24.5% / 26.9% | 31.0% / 30.0% | 28.7% / 28.3% |

What a never-wrong-about-size filter would have kept of the work in banks with a wanted column
(lower is better), on X4; then for the any-horizon filter the whole-search speed-up it implies, the
same net of label reads at one cell a read, and the answers lost (of 342 banks that gave an answer
under the strict rule, 347 with size order off). Where two figures are given they are strict / off:

| X4, abstraction | One step → any horizon, strict | Size order off | Whole search | Net of reads | Lost |
|:--|:--|:--|:--|:--|:--|
| types | 1.000 → 1.000 | 1.000 → 1.000 | 1.00x | 1.000x | 0 |
| hand (per word) | 0.937 → 0.937 | 0.912 → 0.912 | 1.03x / 1.04x | 1.006x / 1.018x | 0 |
| kernel6 (per word) | 0.947 → 0.946 | 0.926 → 0.925 | 1.03x / 1.04x | 0.989x / 0.999x | 0 |
| handj (merged) | 0.896 → 0.727 | 0.867 → 0.721 | 1.16x / 1.16x | 1.135x / 1.133x | 14 / 14 |
| learnedj (merged) | 0.900 → 0.745 | 0.870 → 0.743 | 1.14x / 1.14x | 1.112x / 1.107x | 112 / 110 |

- **Per word, any horizon equals one step**, to three digits, for hand words and for the kernel's own.
- **Merged, the horizon matters** (0.90 → 0.73), and answers are lost: 4% with hand words, a third
  with learned ones, whose 912 states the probes cannot fill.
- **No library:** on DreamCoder and LF250 every label abstraction keeps within about one point of
  what types alone keep at any horizon (0.92 to 0.95). The one exception is learned merged words on
  LF250 with size order off: 0.91, with 52 answers lost. The whole search gains 1.03x at most, and
  with reads counted every label abstraction is a net loss (0.91x to 0.98x). One step saves nothing
  there: the kernel already compares the last level without storing it.
- **Deep battery** (strict; whole search, one step → any horizon, handj): 1.15x → 1.25x at depth 3,
  1.06x → 1.20x at depth 4, 1.01x → 1.16x at depth 5, 1.02x → 1.09x at depth 6. Per word: no change.

Full tables, with the variant that also demands a sibling for two-argument steps and the variant
where the filter also saves the evaluation: `out/ceiling_*.txt`, `out/banks_*.txt`.

## 5. Real runs

### 5.1 The kernel's own one-step arm, with cheap probes (all routes)

Arm 6 is `*defer-mode* :labels` with a vocabulary; it is in the kernel now, off by default. "Cheap"
takes the vocabulary's probes from a bank enumerated to size 3 instead of 5: 6,774,614 cells to
build in place of 598,592,781.

| Library in scope | Rule | Default: verdicts; cells | Arm 6, cheap probes: verdicts; cells | Tasks sound in both |
|:--|:--|:--|:--|--:|
| X4 | strict | 297 / 2 / 22 / 18; 1,814,944,227 | 298 / 2 / 22 / 17; 1,743,887,194 (0.961) | 0.934 |
| | off | 297 / 3 / 25 / 14; 1,629,470,704 | 300 / 2 / 24 / 13; 1,547,832,544 (0.950) | 0.883 |
| Deep | strict | 170 / 18 / 18 / 94; 5,948,558,472 | 172 / 18 / 19 / 91; 5,791,800,344 (0.974) | 0.929 |
| | off | 185 / 24 / 27 / 64; 5,245,868,434 | 186 / 24 / 23 / 67; 5,063,902,671 (0.965) | 0.913 |
| LF250 | strict | 84 / 0 / 5 / 161; 8,562,994,632 | 83 / 0 / 5 / 162; 8,512,435,375 (0.994) | 0.877 |
| | off | 92 / 3 / 4 / 151; 8,372,516,140 | 92 / 2 / 5 / 151; 8,298,499,375 (0.991) | 0.931 |
| DreamCoder | strict | 154 / 1 / 14 / 48; 3,141,808,081 | 157 / 1 / 14 / 45; 3,119,867,571 (0.993) | 0.984 |
| | off | 162 / 4 / 15 / 36; 2,927,429,350 | 163 / 4 / 14 / 36; 2,896,723,592 (0.990) | 0.999 |

Stock probes against cheap ones, cells of the search:

| | Stock (598.6M to build) | Cheap (6.8M to build) |
|:--|--:|--:|
| X4, strict | 1,770,904,258 | 1,743,887,194 |
| X4, off | 1,574,972,329 | 1,547,832,544 |
| Deep, strict | 5,830,970,325 | 5,791,800,344 |
| LF250, strict | 8,496,482,807 | 8,512,435,375 |
| DreamCoder, strict | 3,113,955,281 | 3,119,867,571 |

- Probes from a bank of size 2 do the same on X4 (strict: 1,743,821,638 cells; vocabulary 1,408,169).
- Under the strict rule arm 6 loses 3 or 4 sound tasks on deep and 1 on LF250. Each is a task the
  default solved with 43M to 50M of its 50M: label work pushed it over the budget. It gains 6 on
  deep and 3 on DreamCoder.
- **Label work is the large term.** The kernel's ledger books 5.5% to 9.6% of arm 6's cells as label
  work. On tasks sound in both it is 4.4% to 7.9% of the default's cells, against a saving before it
  of 5% to 19%. Between a third and, on DreamCoder, nearly all of what one step saves is paid back
  in labelling.

### 5.2 Multi-step reach in the kernel's enumerator (leaf route, no oracle)

`ida_bench.lisp`. The leaf route alone, with no inverses, so that a bank serves one problem with
one wanted column. `rounds`: the search is run again with `*max-size*` = R for R = 2, 3, ...; in
round R a class of size s is put to sleep when s + H > R, and nothing is built on it or compared
with it. Nothing is kept between rounds, so every round's cells count. Label reads (one a row and
word for each class judged) are counted beside the cells. "Last round" is the final round alone:
what a store that kept its classes between rounds would spend, bookkeeping aside. Its control is the
last round with types only, which should be 1 and is not always.

Cells plus label reads, over the leaf route's cells, **on the tasks sound in both**; library in scope.

Size order off:

| Arm | X4 | Deep | DreamCoder | LF250 |
|:--|--:|--:|--:|--:|
| Leaf route: sound / impostors / not determined / unsolved | 306 / 2 / 22 / 9 | 193 / 18 / 23 / 66 | 122 / 2 / 15 / 78 | 74 / 1 / 8 / 167 |
| Leaf route: cells | 1,295,781,543 | 5,389,547,307 | 3,394,634,640 | 8,846,630,870 |
| Arm 6, cheap probes (in the kernel now; label work inside its cells) | 0.686 | 0.697 | 0.546 | 0.695 |
| Rounds, types only (the cost of restarting) | 1.147 | 1.028 | 1.372 | 1.027 |
| Rounds, handj, one step only | 0.950 | 0.810 | 1.099 | 0.903 |
| **Rounds, handj, any horizon** | **0.703** | **0.526** | **0.679** | **0.722** |
| Rounds, learnedj, any horizon | 0.833 | 0.685 | 0.831 | 0.790 |
| Rounds, handj and arm 6 | 0.659 | 0.463 | 0.637 | 0.691 |
| Last round: types only (control) | 0.909 | 0.889 | 0.991 | 0.879 |
| Last round: handj, one step only | 0.789 | 0.723 | 0.874 | 0.802 |
| Last round: handj, any horizon | 0.574 | 0.463 | 0.505 | 0.606 |
| **The same over its control** | **0.631** | **0.521** | **0.510** | **0.689** |
| Last round: learnedj, any horizon | 0.667 | 0.583 | 0.585 | 0.583 |
| Last round: handj and arm 6 | 0.508 | 0.391 | 0.453 | 0.567 |
| The same over its control | 0.559 | 0.440 | 0.457 | 0.645 |

Strict:

| Arm | X4 | Deep | DreamCoder | LF250 |
|:--|--:|--:|--:|--:|
| Leaf route: sound / impostors / not determined / unsolved | 302 / 2 / 20 / 15 | 181 / 13 / 19 / 87 | 122 / 0 / 13 / 82 | 63 / 0 / 7 / 180 |
| Leaf route: cells | 1,387,760,068 | 5,778,229,426 | 3,445,635,749 | 9,159,295,149 |
| Arm 6, cheap probes | 0.739 | 0.680 | 0.635 | 0.707 |
| Rounds, types only | 1.293 | 1.117 | 1.398 | 1.275 |
| Rounds, hand, per word | 1.158 | 0.999 | | |
| Rounds, handj, one step only | 1.060 | 0.880 | 1.120 | 0.963 |
| **Rounds, handj, any horizon** | **0.735** | **0.573** | **0.763** | **0.696** |
| Rounds, learnedj, any horizon | 0.941 | 0.739 | 0.931 | 1.216 |
| Rounds, handj and arm 6 | 0.729 | 0.489 | 0.729 | 0.655 |
| Last round: types only (control) | 0.971 | 0.951 | 1.000 | 1.000 |
| Last round: hand, per word | 0.914 | 0.876 | | |
| Last round: handj, one step only | 0.842 | 0.771 | 0.884 | 0.782 |
| Last round: handj, any horizon | 0.574 | 0.495 | 0.578 | 0.469 |
| **The same over its control** | **0.591** | **0.521** | **0.578** | **0.469** |
| Last round: learnedj, any horizon | 0.663 | 0.611 | 0.643 | 0.685 |
| Last round: handj and arm 6 | 0.542 | 0.401 | 0.533 | 0.413 |
| The same over its control | 0.558 | 0.422 | 0.533 | 0.413 |

Whole battery, every task, unsolved ones at their budget: sound / impostors, then cells plus reads
over the leaf route's. Size order off (strict: `out/real_leaf_strict.txt`):

| Arm | X4 | Deep | DreamCoder | LF250 |
|:--|:--|:--|:--|:--|
| Leaf route | 306 / 2, 1.000 | 193 / 18, 1.000 | 122 / 2, 1.000 | 74 / 1, 1.000 |
| Arm 6, cheap probes | 309 / 2, 0.777 | 197 / 18, 0.910 | 125 / 2, 0.942 | 73 / 1, 0.990 |
| Rounds, types only | 304 / 3, 1.008 | 185 / 18, 0.994 | 121 / 2, 1.007 | 74 / 1, 1.001 |
| Rounds, handj, one step only | 305 / 3, 0.924 | 185 / 18, 0.994 | 123 / 2, 1.042 | 74 / 1, 1.044 |
| Rounds, handj, any horizon | 308 / 3, 0.735 | 193 / 17, 0.918 | 125 / 2, 1.020 | 75 / 1, 1.047 |
| Rounds, learnedj, any horizon | 305 / 6, 0.878 | 188 / 19, 1.017 | 120 / 2, 1.134 | 76 / 1, 1.078 |
| Rounds, handj and arm 6 | 308 / 3, 0.684 | 194 / 17, 0.900 | 126 / 1, 1.007 | 76 / 1, 1.038 |

Programs that differ from the leaf route's, of those found by both, and how many of them are larger:

| Arm | X4 | Deep | DreamCoder | LF250 |
|:--|:--|:--|:--|:--|
| Strict: arm 6 | 5 of 324, 0 larger | 3 of 209, 0 | 2 of 126, 0 | 1 of 70, 0 |
| Strict: rounds, types only | 0 of 324 | 0 of 203 | 0 of 124 | 0 of 70 |
| Strict: rounds, handj | 3 of 324, 0 larger | 2 of 204, 0 | 3 of 126, 0 | 0 of 70 |
| Strict: rounds, learnedj | 17 of 324, 0 larger | 12 of 203, 0 | 2 of 122, 0 | 0 of 70 |
| Off: arm 6 | 12 of 330, 2 larger | 8 of 227, 2 | 4 of 129, 1 | 3 of 80, 2 |
| Off: rounds, types only | 3 of 329, 3 larger | 5 of 225, 5 | 1 of 129, 1 | 2 of 82, 2 |
| Off: rounds, handj | 8 of 330, 4 larger | 10 of 226, 6 | 4 of 130, 1 | 2 of 83, 2 |
| Off: rounds, learnedj | 28 of 330, 10 larger | 20 of 225, 8 | 5 of 126, 3 | 3 of 83, 3 |

Reading:

1. **The horizon is real when words are merged.** In the same frame, any horizon against one step:
   0.703 against 0.950 on X4, 0.526 against 0.810 on deep (off). Per word there is nothing
   (1.158 and 0.999 with restarts, strict).
2. **As tested, it only matches arm 6.** Restarting eats the gain: 0.53 to 0.76 against arm 6's
   0.55 to 0.74. The two together reach 0.46 to 0.73: ahead of either on the deep battery, level
   with arm 6 on X4 and LF250, behind it on DreamCoder.
3. **Without restarts it would be ahead.** The last round over its control is 0.47 to 0.69, and 0.41
   to 0.65 with arm 6. This is an estimate from an overlay: wake-up bookkeeping is not in it.
4. **Solved counts barely move**: 0 to +5 sound over the leaf route with handj, -1 to +6 with arm 6.
   On whole batteries the unsolved tasks at their budget swamp the saving.
5. **Learned words do worse on every count.** Less gain (0.69 to 1.22 with restarts), 1.5 to 1.7
   times the reads, and more impostors: 6 against 2 on X4 with size order off, 4 against 2 strict.
6. **Answers.** Strict: no program grew in any arm on any dataset, and the restart frame alone
   changes none. Off: the restart frame alone returns a larger program on 1 to 5 tasks a battery,
   arm 6 on 1 or 2; hand words add at most one to the frame's count, learned words up to 7.
7. **No library.** The leaf route alone solves 38 of 217 (DreamCoder) and 3 of 250 (LF250) under
   either rule, in under 40,000 and 400 cells in all. There is nothing for a label filter to save:
   these datasets are solved by the fold and aggregate routes.

Caveats. The hand words were chosen by a person for integer lists, and all four datasets are integer
lists, so the handj rows are an upper limit for a learned vocabulary and not a result for the
kernel. A read is counted as one cell; the kernel's own label accounting charges the word's term
and is higher. The leaf route alone is the most favourable setting; in the whole search its share is
what §4 shows. Tasks that end by reaching `*max-size*` (most unsolved ones with no library) are not
comparable between `leaf` and `rounds`, because the last round does not enumerate its top level.

A side observation, not followed up: with the library in scope the leaf route alone, with no
inverses, solves more than the default search on the two library batteries and for fewer cells
(off: X4 306 sound in 1,295,781,543 cells against 297 in 1,629,470,704; deep 193 against 185), and
far fewer on the others (DreamCoder 122 against 162; LF250 74 against 92).

Tables: `out/real_leaf_off.txt`, `out/real_leaf_strict.txt`, `out/real_allroutes_*.txt`.

## 6. Complexity

| Piece | `cccc` |
|:--|--:|
| §6.2's estimate for item 3 | +55 to +70 |
| Cheap probes: a default of `observe-library` | 0 |
| Label graph from probes and the bound, as written in `reach.lisp` (`build-absn` 31.5, `ops-graph` 59.5, distances 58, row bound 23.5, merged feature 9) | about 180 |
| The judge and the rounds driver, as written in `ida_bench.lisp` | about 55 |
| A store that wakes classes instead of restarting | not written, not measured |

A kernel version would reuse the tables `vocab.lisp` already has and be smaller than 180; I have not
written it, so I give no figure. §6.2's "+10 to +15 to wire `rem = bound - level`" assumes the bound
is known, which is the part that is missing.

## 7. Plan

**Now (no change to acceptance).** `observe-library` takes its probes from a bank of size 3: one
token, 0 `cccc`, the vocabulary 88x cheaper, search cells against stock probes 0.2% worse at most
(LF250, DreamCoder) and 1.5% to 1.7% better (X4). Gate with the bootstrap byte-compare and the X4
baselines as usual. It only matters where arm 6 is switched on. I have not made the edit.

**Before any kernel work on multi-step reach, three overlay experiments, in this order.**

| # | Question | Test | Go if |
|:--|:--|:--|:--|
| 1 | Can the kernel choose merged words as good as the hand ones? The learned ones are scored for one-step prediction and make 912 states. | Score a word set by what its merged bound drops for each read on sampled probe pairs (the measure of `graph_stats.lisp`), keeping the states few. Rerun §5.2. | learnedj reaches handj within 10% on all four datasets, with no more impostors than handj. |
| 2 | Is the last-round figure real? | An overlay that wakes sleeping classes when the bound rises, in place of restarting. | Cells within 10% of the last-round rows. |
| 3 | Can label work be cut? It takes back a third or more of what arm 6 saves today. | Label only the classes a pass will consult; one table read a value. | Arm 6's label share halves. |

If 1 fails, stop: the gain is a property of hand-written words. If 1 and 2 pass, the kernel change is
a bound in the leaf route's store plus the word chooser. It then changes which program of a size is
returned, and under the strict rule it would also weaken "smallest"; with size order off that
guarantee is already gone, so the cost is the few changed programs counted in §5.2.

**Not on this path.** LF250 and DreamCoder with no library get nothing from a label aim, one step or
many, because their answers come from banks with no wanted column. Reaching those needs a wanted
column for the fold "step" and "keep" problems, which is a different mechanism from a vocabulary.

## 8. Reproduction

`docs/multistep_reach/README.md` lists the files and the commands. Cells are exact and repeat.

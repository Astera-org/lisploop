# Multi-step label reach for the vocabulary: audit, tests, plan

2026-12-07. An audit of `docs/topological_synthesis.md` §6.1 item 3 (with its evidence, Exp C2 in
§4.3, and its design, §6.2), tested on a frozen copy of the kernel at commit `a337350`. Nothing
under the live `v2/` was edited; every instrument is an overlay. Scripts, commands and compact
outputs are in `docs/multistep_reach/`.

The acceptance default changed while this was under way: commit `56235e4` sets `*use-size-order*`
to nil and changes no other kernel source. The real runs were made under both: "strict" is the
rule at `a337350`, "off" is the same snapshot with the switch set to nil, which gives the cells of
`56235e4` exactly (checked on X4: 1,629,470,704). The two give the same picture.

Later the same day: the cheap-probe change was made in the kernel and committed (`d924c21`), and
experiment 1 of the plan, a chooser for the words, was run on that commit. It is §8.

8 December: experiment 2, a store that wakes classes in place of restarting, was built as an
overlay and run on commit `7d60528`, on the four sets of §5.2 and on the four public sets. It is
§9. While making it I found a fault in the script that drew §8's tables: two of their rows held
lines of another run. They are corrected, with a note at the head of §8.4.

9 December: an audit of §9's negative result found three mechanisms of the original design
(`docs/plan_v2c.md` §6.4 & §7.2, `docs/plan_v2c_audit.md` §2.2, `docs/topological_synthesis.md`
§6.2) that `wake.lisp` had left out — pre-evaluation verb-table sleeping (`all-pre`), per-row
Knuth (1977) shortest-hyperpath DP in place of the flat binary projection, and lazy row-0-first
labelling — together with two bound/store defects and an omitted benchmark (all-routes search with
the library in scope). Restored as an overlay in `wake_plus.lisp` and run on `151027e`, they
overturn §9's tie with arm 6 wherever a library is in scope, while confirming the `:target nil`
structural limit where none is. It is §10, and reproduction is now §11.

## 1. Verdict

Item 3 bundles four proposals. They do not stand or fall together.

| Part of item 3 | Verdict | Evidence |
|:--|:--|:--|
| Replace the 581M-cell probe bank of `observe-library` with cheap probes | **Holds, and for less than proposed.** One keyword (`:max-cost 3`) builds the vocabulary in 6.8M cells instead of 598.6M, and the search does as well: fewer cells on X4 and the deep battery, within 0.2% on LF250 and DreamCoder. No new sampler is needed. | §5.1 |
| Multi-step reach over **one graph per word**, largest distance taken (what §6.2 specifies) | **Weaker than merged words; §4's diameter-2 collapse was partly an artifact of flat binary projection.** Under per-row Knuth hypergraph DP, factored `hand` recovers `8.0%` of pairs at `H >= 4`, vs. `0.0%` at `H >= 3` in `ops-graph`, though merged states (`handj`, `kl0`) still give `20.7%` and `33.6%` at `H >= 3`. | §3, §4, §5.2, §10.1 |
| Multi-step reach at all (words **merged** into one state, as Exp C2 actually ran) | **Beats arm 6 decisively wherever a library is in scope, once pre-evaluation sleeping and Knuth hypergraph DP are restored.** Post-eval `wake.lisp` (§9) tied arm 6 (`0.67–0.68` vs `0.66`). Restoring pre-eval verb-table prediction + Knuth per-row hyperpath DP + lazy row labels (`wake_plus.lisp`, §10) cuts leaf-route solved-task work to **`0.482`** (`handj`) and **`0.480`** (chosen `kl0`), solves **+16 to +21** more `Deep` tasks, and in full all-routes `scope=all` search reaches **`304` sound at `0.690` / `0.774` whole-set work on X4** (vs `297` default, `300` at `0.949` arm 6) and **`197–198` sound at `0.624–0.637` solved-task work on Deep** (vs `184` default, `185` at `0.913` arm 6). With no library (`scope=none`), `:target nil` banks and 1-cell primitive ops leave no net gain until the coarse row (§7.2) and route gating (§7.4) are built. | §5.2, §9, §10 |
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

**Since then (§8).** The cheap-probe change is in the kernel. Experiment 1 is done: a chooser that
sees only the library finds merged words that do, on the mean of the four task sets, what the hand
words do (0.64 and 0.66 of the leaf route's work against 0.66), where the words scored the
kernel's way gave 0.79. It is not even: 31% behind the hand words on the deep battery, 27% ahead
on LF250, and one impostor more on X4 and on the deep battery. It needs the library functions in
the grammar of words; the kernel's grammar alone gives 0.82. With restarts it still only matches
arm 6 (0.66); with arm 6 on as well it gives 0.57. *These figures were corrected on 8 December:
see the note at the head of §8.4.*

**Since then (§9).** Experiment 2 is done: the wake-up store is built, as an overlay, and it fails
the test as I wrote it. On the answers the search meets whole its cells are within 0.2% of the
last round, so what the bound saves is real: 0.42 to 0.57 of the leaf route with the hand words.
The rest of the last-round figure was not a store's to have. Part was a confirmation that the
rounds cut short, which is a change to acceptance. Part was distances that were too large, which
the rounds did not pay for. In all the store spends 0.52 to 0.89 of the leaf route (mean 0.67)
against arm 6's 0.55 to 0.70 (0.66), for about 385 points with its bound. In the default search
on the four public sets it costs 0.1% to 4.0% and saves nothing. The recommendation is now: do
not put multi-step reach or the store in the kernel. Experiment 3 has not been started.

**Since then (§10).** Double-checking §9 against the original design showed that §9's tie with
arm 6 came from testing a **post-evaluation** store (`all-post`) with a **flattened binary graph**
and **eager all-row labelling**, while never running all-routes search with the library in scope:

1. *Pre-evaluation verb-table sleeping (`all-pre`, `plan_v2c.md` §7.2 Step 2).* `wake.lisp`
   evaluated 100% of penultimate-level candidates before sleeping their classes, forfeiting arm 6's
   main saving and inflating `problem-spent` 2–3x before `decode`/`find-split` near-misses were met
   (multiplying `*confirm-ratio* = 1` confirmation debt on the 13–19 held-ahead tasks that hold 78%
   of LF250's leaf cells).
2. *Per-row Knuth (1977) shortest-hyperpath DP (`plan_v2c_audit.md` §2.2, `topological_synthesis.md` §6.2).*
   `wake.lisp` called `ops-graph` with `tight = nil` (allowing any probe label as a size-1 binary
   partner, plus vacuous `try` slot-1 edges) and hardcoded `(:bool . 1)` (giving a universal
   `from-branch = 3` conditional shortcut instead of `1 + 3 + 1 = 5`, clamping `H <= 3`).
3. *Lazy row-0-first class labelling (Experiment 3) and cheap-word metering.* Short-circuiting word
   reads on row 0 and skipping creation-time labelling when `max_possible_h` guarantees staying
   awake cuts class word evaluations 4x–6x. Metering actual inner-VM `*spent*` cells inside
   `kl0`'s composite `seqlib` words (`strict-word=1`) also shows that `words.lisp` under-charged
   interpreted library words ~13x (`orig-kl0` jumps from `0.781` to `1.228` on X4 when metered
   strictly, vs. `0.762` under `wake_plus`), confirming `plan_v2c.md` §6.1: words in the kernel
   must be cheap 1-pass compiled observations.

With those restored (`wake_plus.lisp`, every verb-table lookup and word read charged against the
budget as in `vocab.lisp`), leaf-route solved-task work falls to **`0.314, 0.529, 0.367, 0.717`
(mean `0.482`)** with `handj` and **`0.405, 0.541, 0.250, 0.724` (mean `0.480`)** with chosen
`kl0` words (vs. arm 6's `0.656`), plain compositional tasks run at **`0.248–0.363`** (`2.8x–4.0x`
faster than `leaf`), and `Deep` jumps from `193/18` (`leaf`) and `197/18` (`arm 6`) to
**`213/15`** (`214/15` on second-seed `klb`). In **full all-routes search with the 51 library
functions in scope** (never tested in §9), `X4` jumps from `297/3` (`1.000`) and `300/2` (`0.949`,
arm 6) to **`304/3` at `0.690` whole-set (`0.638` solved-task)** with `handj` and **`304/2` at
`0.774` (`0.710` solved-task)** with `kl0`; `Deep` jumps from `184/25` (`1.000`) and `185/25`
(`0.965`, arm 6) to **`197/22` (`0.624` solved-task)** and **`198/21` (`0.637` solved-task)**. On
the four no-library public sets (`scope=none`), §1's third point stands: 1-cell primitive ops give
no lever over 1-cell table lookups and 62–64% of enumeration sits in `:target nil` banks, which
await the plan's unbuilt **coarse row** (§7.2) and **problem-label construct tables** (§7.4).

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
last round with types only, which should be 1 and is not always. (§9.4 says why, and what the
store spends when it is built.)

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
   *§9 built the store: this holds for answers the search meets whole, and not overall.*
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
| A store that wakes classes instead of restarting, as written in `wake.lisp` (§9.7) | 226.5 |

A kernel version would reuse the tables `vocab.lisp` already has and be smaller than 180; I have not
written it, so I give no figure. §6.2's "+10 to +15 to wire `rem = bound - level`" assumes the bound
is known, which is the part that is missing.

## 7. Plan

**Now (no change to acceptance).** `observe-library` takes its probes from a bank of size 3: one
token, 0 `cccc`, the vocabulary 88x cheaper, search cells against stock probes 0.2% worse at most
(LF250, DreamCoder) and 1.5% to 1.7% better (X4). Gate with the bootstrap byte-compare and the X4
baselines as usual. It only matters where arm 6 is switched on. *Done on 7 December, commit
`d924c21`: tests pass, complexity unchanged at 2148, and the X4 gate with arm 6 gives 300 sound and
2 impostors in 1,547,832,544 cells with the vocabulary at 6,774,614.*

**Before any kernel work on multi-step reach, three overlay experiments, in this order.**

| # | Question | Test | Go if |
|:--|:--|:--|:--|
| 1 | Can the kernel choose merged words as good as the hand ones? The learned ones are scored for one-step prediction and make 912 states. | Score a word set by what its merged bound drops for each read on sampled probe pairs (the measure of `graph_stats.lisp`), keeping the states few. Rerun §5.2. | learnedj reaches handj within 10% on all four datasets, with no more impostors than handj. |
| 2 | Is the last-round figure real? | An overlay that wakes sleeping classes when the bound rises, in place of restarting. | Cells within 10% of the last-round rows. |
| 3 | Can label work be cut? It takes back a third or more of what arm 6 saves today. | Label only the classes a pass will consult; one table read a value. | Arm 6's label share halves. |

*Experiment 1 is done (§8): the test as written fails on the deep battery and passes on the other
three sets by cells, with one impostor more than the hand words on X4 and on the deep battery; on
the mean the chosen words equal the hand words. Experiment 2 is done (§9): the test as written
fails on the deep battery and LF250, and the figure it was set against was not a store's.
Experiment 3 waits, at your word.*

If 1 fails, stop: the gain is a property of hand-written words. If 1 and 2 pass, the kernel change is
a bound in the leaf route's store plus the word chooser. *(After §9: 2 does not pass, and I do not
recommend the change.)* It then changes which program of a size is
returned, and under the strict rule it would also weaken "smallest"; with size order off that
guarantee is already gone, so the cost is the few changed programs counted in §5.2.

**Not on this path.** LF250 and DreamCoder with no library get nothing from a label aim, one step or
many, because their answers come from banks with no wanted column. Reaching those needs a wanted
column for the fold "step" and "keep" problems, which is a different mechanism from a vocabulary.

## 8. Experiment 1: words chosen from the library

Kernel `d924c21` (probes of size 3, size order off), read from `git archive`. Everything here is
an overlay: `words.lisp`, `words_bench.lisp`, and one more value of `absn=` in `ida_bench.lisp`.
The leaf-route baselines and the four reference arms of §5.2 were run again on this commit and
give the figures of §5.2 to the last digit.

### 8.1 The chooser

It sees the library and nothing else: no task, no answer.

- **Candidates.** A word is a small term over one value `w` that gives between two and eight
  labels on 512 values drawn from the probes. Pool K is `candidate-words` of `vocab.lisp` as it
  stands (`length at + - * / mod < = try`, constants 0, 1, 2, five nodes): 39 words for a sequence,
  72 for an integer, 0.7 million cells. Pool KL adds the 51 library functions to that grammar and
  lets a part of a word be a sequence, to four nodes: 584 and 75 words, 121 million cells. This is
  the "unfreezing" of `topological_synthesis.md` §6.2 item 3. A Boolean has one candidate, itself.
- **The judge: the search, replayed on tasks the library makes.** Twenty banks are built as
  `new-shared-bank` builds one (grammar and library), each on 8 made-up rows with the leaves of
  `observe-library` (two sequences, two integers), and enumerated to size 4 with every candidate
  recorded: 67 million cells, 397,141 classes. From each bank 25 classes of size 4 are drawn to be
  the wanted column in turn. For each one the judge replays the round R = 4 with the filter on:
  a class is stored when the classes of its own term are awake, is labelled then, and sleeps when
  its size and H exceed R; a smaller candidate is evaluated when its arguments are awake; a
  candidate of size 4 and of the wanted type is compared row by row to the first difference when
  its arguments are awake. **Cost** is the cells still spent and the label reads, over the cells
  with no filter. **Loss** is the share of the 500 wanted columns that a class of their own term,
  asleep, puts out of reach. The graph is drawn from the probes of §5.2 and the banks from other
  random rows, so the loss is measured on programs the graph has not seen.
- **The choice.** Greedy: add the word that lowers the cost most among those that keep the loss
  within a limit; stop when none lowers it. The words of a kind are merged into one state, as
  `handj` is.

What is set by hand: the limit on loss (0, 0.02 and 0.05 are all shown; 0 needs no number and is
the one I would keep); 20 banks, 8 rows, size 4, 25 wanted columns a bank; 512 sampled values; four
nodes for a word with the library in it; a ceiling of 700 states on a set, for speed, which passed
over one candidate in one of the eleven choices made here. The kernel's own limits (eight labels, five nodes,
the constants) are as they were. There is no threshold of repetition and no count of words.

### 8.2 The judge agrees with the real test

| Words | Judge: cost | Judge: loss | Real, X4 held-out | Real, deep |
|:--|--:|--:|--:|--:|
| Types only | 1.000 | 0 | 1.147 | 1.028 |
| Hand words (`handj`) | 0.425 | 2.6% | 0.703 | 0.526 |
| Kernel-scored words (`learnedj`) | 0.474 | 19.0% | 0.833 | 0.685 |
| Chosen from K, loss 0 | 0.619 | 0 | 0.913 | 0.839 |
| Chosen from K, loss within 0.02 | 0.588 | 1.6% | 0.886 | 0.830 |
| Chosen from K, loss within 0.05 | 0.491 | 5.0% | 0.804 | 0.700 |
| Chosen from KL, loss 0 | 0.484 | 0 | 0.733 | 0.688 |
| Chosen from KL, loss within 0.02 | 0.461 | 1.8% | 0.717 | 0.628 |
| Chosen from KL, loss within 0.05 | 0.402 | 5.0% | 0.681 | 0.518 |

The real columns are §8.4's. The judge puts the six chosen sets and the hand words in the order
the real test does on these two sets, and its loss for the hand words (2.6%; 4.0% and 3.4%
on two other draws) is what the ceiling audit of §4 counted on X4 (14 answers of 347). It does not
price loss: the words scored the kernel's way cost little on the judge and a great deal in the
search, and that is why the limit on loss is needed. A first judge, built on random pools of
columns in place of banks, gave no signal at all (hand words 0.994 against 0.998 for none).

### 8.3 The words it chose

From KL with no loss, the main run:

| Word | What it reads | Labels |
|:--|:--|--:|
| `(length (take3 (init w)))` | the length less one, to 3 | 4 |
| `(/ 2 (min_el w))` | the least element: -2 or less, -1, 0 or none, 1, 2, 3 or more | 6 |
| `(count_even (filter_neg w))` | how many elements are negative and even | 6 |
| `(length (drop2 (evens_idx w)))` | a second, coarser reading of the length | 3 |
| `(/ (+ 2 2) w)`, for an integer | its sign, and its size to 5 | 8 |

56 states for a sequence (the hand words make 89) and 8 for an integer (11). With another seed for
the play banks: `(length (take3 (init w)))`, `(length (filter_odd w))`, `(< (min_el w) 0)`,
`(length (take3 (filter_even w)))`, `(length (take3 (drop2 w)))`, and for an integer
`(/ (+ 2 2) w)` and `(/ w (/ w 2))`: 63 and 11 states. Both sets read what three of the four hand
words read: a capped length, the sign of the elements through the least of them, their parity
through a count. The fourth, order, is in the pool as `(= w (running_max w))` and was never taken;
it is also the hand word that does least alone (0.92 on the judge). From K the choice is
`(/ (length w) 2)`, `(/ 2 (at w 0))`, `(mod (at w 1) 2)` and `(/ (+ 2 2) w)`: that grammar can
read an element at a place, and nothing about all of them.

### 8.4 The real test

*Corrected on 8 December.* The script that drew these tables took a run's files by the pattern
`ARM.[0-9]*.out`. For a loss-0 run that pattern also takes the files of the loss-0.02 and
loss-0.05 runs of the same name, and the lines of shard 0 of the last of them replaced the run's
own. So the rows "chosen from K, loss 0" and "chosen from KL, loss 0" were wrong on every set, by
up to 0.12, and so were the two loss-0 rows of the practice table that had such a neighbour. I
ran those arms again on `d924c21`. Putting the wrong lines back gives the old rows to the digit
(0.721 and 0.721, 0.883 and 1.011 on X4 and DreamCoder; 0.832, 0.728, 0.873 and 0.764 on the
practice sets), and the neighbouring rows I ran again came out as printed. The old figures were
0.883, 0.797, 1.011, 0.525 (mean 0.804) for K and 0.721, 0.639, 0.721, 0.511 (0.648) for KL. No
conclusion of §8 turns over. Three things move: the chosen words are 31% behind the hand words on
the deep battery where I had 21%, they are ahead of them on DreamCoder where I had them behind,
and the two seeds differ by more than I said. The scripts now take `ARM.SHARD.out` alone.

Leaf route, rounds with restarts as in §5.2, 50,000,000 cells a task, label reads counted. Cells
and reads over the leaf route's cells, on the tasks sound in both:

| Arm | X4 held-out | Deep | DreamCoder | LF250 | Mean |
|:--|--:|--:|--:|--:|--:|
| Leaf route: sound / impostors | 306 / 2 | 193 / 18 | 122 / 2 | 74 / 1 | |
| Leaf route: cells | 1,295,781,543 | 5,389,547,307 | 3,394,634,640 | 8,846,630,870 | |
| Arm 6 (one step, no restarts) | 0.686 | 0.697 | 0.546 | 0.695 | 0.656 |
| Rounds, types only | 1.147 | 1.028 | 1.372 | 1.027 | 1.144 |
| Rounds, hand words | 0.703 | 0.526 | 0.679 | 0.722 | 0.658 |
| Rounds, kernel-scored words | 0.833 | 0.685 | 0.831 | 0.790 | 0.785 |
| Rounds, chosen from K, loss 0 | 0.913 | 0.839 | 1.018 | 0.497 | 0.817 |
| **Rounds, chosen from KL, loss 0** | **0.733** | **0.688** | **0.602** | **0.524** | **0.637** |
| The same, second seed of play banks | 0.766 | 0.624 | 0.761 | 0.484 | 0.659 |
| Rounds, chosen from KL, loss within 0.02 | 0.717 | 0.628 | 0.754 | 0.721 | 0.705 |
| Rounds, chosen from KL, loss within 0.05 | 0.681 | 0.518 | 0.882 | 0.674 | 0.689 |
| Rounds, chosen from KL (loss 0), and arm 6 | 0.692 | 0.543 | 0.565 | 0.459 | 0.565 |
| Rounds, hand words, and arm 6 (§5.2) | 0.659 | 0.463 | 0.637 | 0.691 | 0.613 |

The last round alone, over the last round of the types-only rounds, on the tasks sound in all three
(an estimate of what a store that kept its classes between rounds would spend):

| Arm | X4 held-out | Deep | DreamCoder | LF250 |
|:--|--:|--:|--:|--:|
| Hand words | 0.591 | 0.511 | 0.597 | 0.668 |
| Kernel-scored words | 0.694 | 0.644 | 0.711 | 0.596 |
| Chosen from KL, loss 0 | 0.645 | 0.615 | 0.532 | 0.437 |
| The same, second seed | 0.657 | 0.611 | 0.567 | 0.407 |
| Chosen from KL (loss 0), and arm 6 | 0.569 | 0.518 | 0.503 | 0.448 |

Whole sets, sound / impostors, then programs that differ from the leaf route's and how many of
those are larger:

| Arm | X4 held-out | Deep | DreamCoder | LF250 |
|:--|:--|:--|:--|:--|
| Leaf route | 306 / 2 | 193 / 18 | 122 / 2 | 74 / 1 |
| Arm 6 | 309 / 2; 12, 2 larger | 197 / 18; 8, 2 | 125 / 2; 4, 1 | 73 / 1; 3, 2 |
| Hand words | 308 / 3; 8, 4 larger | 193 / 17; 10, 6 | 125 / 2; 4, 1 | 75 / 1; 2, 2 |
| Kernel-scored words | 305 / 6; 28, 10 larger | 188 / 19; 20, 8 | 120 / 2; 5, 3 | 76 / 1; 3, 3 |
| Chosen from KL, loss 0 | 307 / 4; 7, 4 larger | 193 / 18; 7, 4 | 126 / 2; 1, 1 | 76 / 1; 3, 2 |
| The same, second seed | 307 / 3; 7, 5 larger | 191 / 18; 6, 5 | 126 / 2; 4, 3 | 77 / 1; 2, 2 |
| Chosen from KL, loss within 0.05 | 307 / 3; 10, 5 larger | 192 / 21; 11, 5 | 125 / 2; 7, 3 | 76 / 1; 2, 2 |
| Chosen from KL (loss 0), and arm 6 | 307 / 4; 14, 4 larger | 194 / 17; 10, 4 | 126 / 1; 4, 1 | 75 / 1; 4, 2 |

Two practice sets, used to choose between variants of the judge so that the choice was not made on
the test sets: the kept half of X4 (340 tasks) and 300 fresh deep tasks that share no program with
the deep battery.

| Arm | X4 kept | Deep practice |
|:--|--:|--:|
| Leaf route: sound / impostors; cells | 311 / 6; 1,302,740,697 | 204 / 13; 4,926,133,192 |
| Arm 6 | 0.776 | 0.723 |
| Rounds, hand words | 0.764 | 0.691 |
| Rounds, kernel-scored words | 0.943 | 0.927 |
| Chosen from KL, loss 0 (banks as above) | 0.851 | 0.739 |
| The same, second seed | 0.875 | 0.757 |
| Chosen, loss within 0.05 | 0.775 | 0.690 |
| Chosen, loss 0, banks of one sequence to size 4 | 0.908 | 0.792 |
| Chosen, loss 0, banks of one sequence to size 5 | 0.842 | 0.733 |
| Chosen from KL (loss 0), and arm 6 | 0.813 | 0.673 |

All but two of the tasks take sequences and no integer (the two are DreamCoder's), and three in
four take a single sequence: 895 of the 1,200 in the X4 battery file, 214 of the 300 deep, 215 of
DreamCoder's 217, all of LF250. So I tried play banks of one sequence in place of the leaves of
`observe-library`. Banks to size 4 chose worse on the practice sets and banks to size 5 chose 1%
better. I did not take them to the test sets; that was decided on the uncorrected row, where
neither was better.

### 8.5 Reading

- **Against the test I set** (within 10% of the hand words on all four sets, no more impostors):
  it fails. The main run is 4% behind on X4, 11% ahead on DreamCoder, 27% ahead on LF250, and 31%
  behind on the deep battery, and it has one impostor more than the hand words on X4 (4 against
  3; the leaf route has 2) and on the deep battery (18 against 17; the leaf route has 18). The
  second seed is 9% and 12% behind on X4 and DreamCoder and 19% behind on deep. On the practice
  sets the two seeds are 11% and 15%, 7% and 10% behind.
- **Against the question** (are the gains a property of hand-written words?): no. On the mean of
  the four sets the chosen words give 0.637 and 0.659, the hand words 0.658, the kernel-scored
  words 0.785. The chooser was given no task and it arrived at length, sign and parity.
- **The library has to be in the word grammar.** Chosen from the kernel's grammar the mean is 0.82.
- **Loss 0 is the setting to keep.** Allowing loss lowers the judge's cost and the cells on X4 and
  deep, and it costs elsewhere: at 0.05, 0.882 on DreamCoder and 21 impostors on deep.
- **It still only matches arm 6 with restarts** (0.637 against 0.656). The chosen words with arm 6
  on give 0.565, which is 14% under arm 6 alone, all of it on deep and LF250 (0.692 against 0.686
  on X4, 0.565 against 0.546 on DreamCoder). Only the deep gain is solid: 0.543 against 0.697,
  0.533 against 0.680 without the five largest tasks, 0.72 against 0.86 at the median. On LF250
  it is 0.459 against 0.695 and, without the five largest tasks, 0.635 against 0.646. The
  last-round rows say a store that kept its classes would do better than that; they are an
  estimate, and experiment 2 is what would test it.
- **Three tasks carry DreamCoder and LF250.** The three largest are 39% to 53% of the cells of the
  tasks sound in both. Without them the hand words cost more than the leaf route on DreamCoder
  (1.10) and the chosen words nearly as much (0.95; arm 6 is 0.89), and the median DreamCoder
  task costs 6% to 10% more under the rounds arms. The advantage of the chosen words on LF250
  does hold without its largest one, three or five tasks (0.52, 0.58, 0.49 against 0.73, 0.69,
  0.63). X4 and deep do not hang on a few tasks: the gap on deep is the same without the largest
  five (0.69 against 0.54) and at the median (0.76 against 0.67).
- **Seeds matter: 3% on the mean, 4% to 26% on a set.** The two seeds of play banks give
  different words: 0.733 and 0.766 on X4, 0.688 and 0.624 on deep, 0.602 and 0.761 on DreamCoder,
  0.524 and 0.484 on LF250. A rerun with the same seed gives the same files.

**Cost of choosing.** Probes 2.1 million cells (any rounds arm needs them); play banks 67 million;
candidates of KL 121 million, and 146 million evaluations of a word's nodes to label the 62,546
sequences in hand; then six passes over the 660 candidates, about 3,900 judgings of a set, 32
seconds on 24 threads, which no ledger counts. In all about 340 million cells and ten to fifteen
minutes of one processor, once for a library, against 6.8 million cells and 0.3 seconds for the
kernel's vocabulary, and against the 1,296 million cells and about two minutes of the whole leaf
route on X4 held-out. From K it is 12 million cells and 5 seconds. The judging is the cost to cut
first: it grows with the wanted columns and the candidates.

**Complexity.** `words.lisp` is 213 points (`cccc`, largest function 79); `vocab.lisp`, the whole
of the kernel's vocabulary, is 212. The replay is 50, the play banks 35, the greedy choice 18, the
library's words 10. About 60 of the 213 repeat the graph, the distances and the merging of labels
of `reach.lisp` in a faster form. So in the kernel the chooser would be about 150 points on top of
the bound and the rounds of §6 (about 235): near 385 in all, 18% of the kernel, for a mechanism
that so far matches arm 6.

### 8.6 Are these only one-argument functions?

No, but the functions of two arguments count for little.

- A **word** always reads one value.
- **Exp C2** used 25 library functions of one argument and nothing else.
- **Arm 6** in the kernel keeps a table for a candidate's own operator whatever its arity (one to
  three arguments, read on all their labels together), and looks at the next step only when that
  step has one argument. A type that a two-argument function accepts passes freely.
- **The bound of this report** has every operator of the bank: 40 of one argument and 25 of two
  (12 of the 51 library functions take two). A two-argument operator gives an edge for each
  argument, and the other argument's label is ignored: the edge says only that some partner was
  seen to take this label there. That is why one such operator joins nearly every label to every
  other at two nodes, and why the per-word bound of §3 is empty. The play banks of the chooser hold
  the same 65 operators.
- A bound that also asks for a partner in the bank with a label the probes showed is written
  (`handj+` in the ceiling audit). On X4 it kept 0.672 where `handj` kept 0.727 and lost 28
  answers where `handj` lost 14. It has not been run in the rounds test.

### 8.7 What this changes

Experiment 1 no longer blocks: words of hand quality can be had from the library, at a price. What
is unproven is the larger claim, that many-step reach beats the one-step arm the kernel already
has. With restarts it does not. The two things that could show it are experiment 2 (a store that
wakes classes in place of restarting) and the combination with arm 6, which is already 14% under
arm 6 on the mean. I would run experiment 2 next, on the chosen words and not the hand ones, and
would not write the chooser into the kernel before it.

## 9. Experiment 2: the wake-up store

Asked on 8 December: build the store that §7 named, and test it on the four public sets as well.
Kernel `7d60528` (97 tests, 2,176 points; `*use-determined*` on, `*use-size-order*` nil), read
from `git archive`. `wake.lisp` is an overlay: nothing in `v2/` is edited. The leaf route, arm 6
and the rounds of §5.2 were run again on this commit and give §5.2's figures to the third digit.

**Result.** The test as written fails. On the tasks sound three ways the store spends 1.02 to
1.48 times the last round with the hand words, and 1.03 to 1.88 with the chosen ones. The
last-round rows held three things, and a store has one of them.

| In the last-round figure | In a store? | Size |
|:--|:--|:--|
| What the bound saves on an answer the search meets whole | Yes, all of it | The store is 0.998 of the last round on these tasks, in all four sets and with either set of words: 0.42 to 0.57 of the leaf route with the hand words. They are 77% to 93% of the tasks. |
| No price for an H that is too large | No | On 1 to 9 tasks a set a class that the answer takes wakes a level late. The store spends 2.1 to 5.6 times the leaf route there, and the last round spent 1.0 to 1.2. These tasks are under 2% of the cells. |
| A shorter confirmation | No, and it is a change to acceptance | On 7 to 19 tasks a set the answer is a term the kernel puts together and holds ahead of its size. The kernel confirms a held term for as long again as it took to find. A round stops at its cap and takes it. With no word at all that puts the last round at 0.66 to 0.84 of the leaf route on these tasks. They hold 2% to 78% of the cells. |

Over all the tasks sound in both, the store with the hand words spends 0.60, 0.68, 0.52 and 0.89
of the leaf route (mean 0.67). The rounds with their restarts spend 0.70, 0.53, 0.68 and 0.72
(0.66) and arm 6 spends 0.69, 0.70, 0.55 and 0.70 (0.66). In the default search on the four
public sets the store saves nothing: 1.001 to 1.040 of the record. I would not put it in the
kernel (§9.8).

### 9.1 What was built

One search in place of the rounds. A bank that serves a problem with a wanted column keeps a
**bound**: the level that is being compared with that column. A class of size s whose labels are
at distance H from the wanted labels (H is what `reach.lisp` computes, unchanged) is **asleep**
while s + H exceeds the bound.

- **Asleep** means stored and not indexed. The class stays in the bank's table, so a term that
  denotes its column still falls into it. It is in no `(type . size)` index, so no candidate is
  built on it and none that takes it is compared. Nothing is filtered candidate by candidate.
- **The bound rises** when a comparison of a level above it begins, or when a level is begun.
- **Waking.** The classes that the new bound admits are appended to their indexes, and the levels
  already stored are **caught up**: every candidate of those levels that takes a class new in the
  catch-up, and no class still asleep, is evaluated and filed. The candidates come from the
  kernel's own cursor over blocks sorted by the first new argument, so none is made twice.
- **A catch-up compares before it stores**, level by level, in the kernel's order: the level
  above without this one, this one stored, the level above with it. §9.4 says why.
- **Shared banks.** A second problem with a wanted column is one more aim, and a class is as far
  as its nearest aim. A problem with no wanted column switches the bank's bound off.
- **Cost.** A catch-up is charged as the kernel charges, enumeration and comparison, inside the
  budget of the step in hand. When that budget ends, or a problem takes a term, the step ends and
  the catch-up goes on in the next. A label read is one cell for each row and word of each class
  judged, charged to the ledger, so a search's cells hold them.

Four kernel functions are wrapped (`new-shared-bank`, `enumerate`, `next-candidate`,
`make-routes`). Nothing new is set by hand: the constants are the bound's (§9.7). Arm 6 is not
combined with the store, because its windows need indexes in the order of creation.

### 9.2 Controls

| Control | X4 held-out | Deep | DreamCoder | LF250 |
|:--|--:|--:|--:|--:|
| Leaf route: sound / impostors / not determined / unsolved | 306 / 2 / 22 / 9 | 193 / 18 / 23 / 66 | 122 / 2 / 15 / 78 | 74 / 1 / 8 / 167 |
| Leaf route: cells | 1,295,781,543 | 5,389,547,307 | 3,394,634,640 | 8,846,630,870 |
| The four wrappers, no bank given a bound | every task the same | every task the same | every task the same | every task the same |
| Store, types only: cells | 1,295,781,506 | 5,389,547,186 | 3,394,638,440 | 8,846,630,853 |
| Store, types only: programs that differ, of those both found | 5 of 330 | 2 of 232 | 2 of 130 | 1 of 83 |

- **The wrappers alone** give every task the verdict, the program and the cells of the leaf
  route. Through `gates/public.lisp` they give every task of the four public sets the verdict,
  the program and the cells of the record (26,200,527,906 cells in all).
- **Types only** is the control the last round never had: 1.000 on every set. It is off by tens
  to thousands of cells because a woken class joins its index after the classes that never
  slept, so the candidates of a level come in another order. That alone returns another program
  of the same size on 1 to 5 tasks, and turns one DreamCoder task (ec103) from not determined
  to impostor. It is the third impostor of most DreamCoder rows below.
- **An audit** (`audit=1`) evaluates again every candidate of every finished level that takes
  awake classes only, and asks that the bank hold its column at no more than its size. Nothing
  was missing on the 38 small tasks it was run on.
- **The rounds** of §5.2 give the same ratios on this commit, and the same cells as on `d924c21`
  where I compared them task by task (the chosen words, all four sets).

### 9.3 The test

Cells and label reads over the leaf route's cells, on the tasks sound in both. Budget 50,000,000
cells a task, library in scope.

| Arm | X4 held-out | Deep | DreamCoder | LF250 | Mean |
|:--|--:|--:|--:|--:|--:|
| Arm 6 (one step, in the kernel) | 0.686 | 0.697 | 0.546 | 0.695 | 0.656 |
| Rounds, types only: every round | 1.147 | 1.028 | 1.372 | 1.027 | 1.144 |
| Rounds, types only: the last round | 0.909 | 0.889 | 0.991 | 0.879 | 0.917 |
| Store, types only | 1.000 | 1.000 | 1.000 | 1.000 | 1.000 |
| Rounds, hand words: every round | 0.703 | 0.526 | 0.679 | 0.722 | 0.658 |
| Rounds, hand words: the last round | 0.574 | 0.463 | 0.505 | 0.606 | 0.537 |
| Store, hand words, catch-ups that only store | 0.623 | 0.661 | 0.448 | 0.832 | 0.641 |
| **Store, hand words** | **0.596** | **0.683** | **0.517** | **0.893** | **0.672** |
| Rounds, chosen words: every round | 0.733 | 0.688 | 0.602 | 0.524 | 0.637 |
| Rounds, chosen words: the last round | 0.606 | 0.590 | 0.466 | 0.457 | 0.530 |
| Store, chosen words, catch-ups that only store | 0.681 | 0.710 | 0.456 | 0.833 | 0.670 |
| **Store, chosen words** | **0.663** | **0.728** | **0.479** | **0.856** | **0.682** |
| Store, chosen words, second seed | 0.656 | 0.740 | 0.584 | 0.846 | 0.707 |
| Store, kernel-scored words | 0.723 | 0.807 | 0.653 | 1.035 | 0.805 |

The test of §7: the store over the last round, on the tasks sound in the leaf route, the rounds
and the store. "Within 10%" is 1.10 or less.

| Words | X4 held-out | Deep | DreamCoder | LF250 |
|:--|--:|--:|--:|--:|
| Types only | 1.100 | 1.125 | 1.009 | 1.138 |
| Hand words | 1.102 | 1.289 | 1.023 | 1.475 |
| Chosen words | 1.087 | 1.147 | 1.028 | 1.875 |
| Hand words, without the three largest tasks | 1.125 | 1.336 | 1.030 | 1.527 |
| Chosen words, without the three largest tasks | 1.110 | 1.172 | 1.037 | 1.552 |
| Tasks, hand words | 304 | 185 | 122 | 74 |

It passes on DreamCoder, sits at the line on X4, and fails on the deep battery and LF250. The
median task is at 1.000 in every cell of the table. The types-only row says the test was set
against the wrong figure: with no word at all the store, which then equals the leaf route, is
1% to 14% over the last round.

### 9.4 What the last-round rows left out

The same tasks, split by what the rounds did with them. The bound of the last round is the size
the rounds believed the answer to have.

| Hand words | X4 held-out | Deep | DreamCoder | LF250 |
|:--|--:|--:|--:|--:|
| **Plain** (the answer has the size of the last bound): tasks; share of the cells | 281; 0.910 | 161; 0.793 | 113; 0.979 | 57; 0.205 |
| Plain: every round, last round, store, arm 6 | 0.698, 0.569, 0.568, 0.689 | 0.547, 0.482, 0.482, 0.610 | 0.688, 0.512, 0.511, 0.548 | 0.554, 0.424, 0.423, 0.664 |
| **Late** (the rounds went a round past the answer's size): tasks; share | 9; 0.005 | 5; 0.002 | 2; 0.000 | 1; 0.016 |
| Late: every round, last round, store, arm 6 | 3.183, 1.015, 2.220, 0.978 | 3.101, 1.021, 2.106, 1.008 | 6.817, 1.186, 5.605, 1.000 | 3.587, 1.036, 2.502, 1.022 |
| **Held ahead** (the answer is larger than the last bound): tasks; share | 14; 0.085 | 19; 0.205 | 7; 0.021 | 16; 0.778 |
| Held ahead: every round, last round, store, arm 6 | 0.189, 0.172, 0.751, 0.299 | 0.426, 0.386, 1.033, 0.706 | 0.230, 0.208, 0.779, 0.442 | 0.707, 0.645, 0.984, 0.696 |
| Held ahead under types only (15, 19, 7 and 15 tasks): every round, last round | 0.842, 0.728 | 0.746, 0.668 | 0.711, 0.660 | 0.937, 0.838 |

Every figure is over the leaf route's cells on the same tasks. Arm 6's is on the tasks of the
group that arm 6 also solves: all but two of LF250's held-ahead tasks. With the chosen words the
plain tasks give the same: 287, 168, 111 and 58 tasks, last round 0.638, 0.624, 0.470 and 0.439,
store 0.638, 0.623, 0.469 and 0.438.

**Plain answers: the bound's saving is real.** The store spends what the last round spent, to
0.2%, with its catch-ups charged. On these tasks it is 12% to 26% under the rounds with their
restarts and 7% to 36% under arm 6.

**Late wake-ups: an H that is too large has a price.** H comes from a graph drawn from 300
probe rows. Where the probes never showed an edge that the answer uses, H is one too many for a
class the answer takes, and the class wakes one level late. The rounds pay a whole round more
for it, and the last-round figure shows only that round. The first store I wrote paid far more: by the time the class woke, the
level of the answer had been compared, so the answer was met only as a larger term a level or
two on (task-0223 of X4: 25,169,392 cells against the leaf route's 1,142,607). So a catch-up now
compares what it wakes, in the kernel's order, and ends the step when a term is taken:

| The store with those comparisons over the store without | X4 held-out | Deep | DreamCoder | LF250 |
|:--|--:|--:|--:|--:|
| Hand words: all tasks sound three ways | 0.957 | 1.031 | 1.154 | 1.042 |
| Hand words: on the late tasks | 0.131 (9 tasks) | 0.197 (4) | 0.254 (2) | (none sound in both) |
| Hand words: on the rest | 1.097 | 1.048 | 1.156 | 1.042 |
| Chosen words: all | 0.974 | 1.025 | 1.050 | 1.028 |
| Chosen words: on the late tasks | 0.122 (4 tasks) | 0.237 (1) | 0.124 (4) | (none) |
| Chosen words: on the rest | 1.061 | 1.027 | 1.126 | 1.028 |

It is insurance: 3% to 16% more work where nothing is late, a quarter of the work or less where
something is. The one late task of LF250 is unsolved at its budget without it. The other way to
buy the same thing is more probes, and it does not carry over from one set to the next (each
column on the tasks sound in every arm of that column):

| Hand words, catch-ups that only store, by probe rows | X4 held-out | Deep | DreamCoder | LF250 |
|:--|--:|--:|--:|--:|
| 300 rows (2,089,850 probe cells): work over the leaf route; tasks over three times the leaf route | 0.621; 7 | 0.608; 5 | 0.448; 2 | 0.832; 1 |
| 1,200 rows (4,538,172) | 0.548; 0 | 0.641; 3 | 0.505; 0 | 0.832; 1 |
| 4,800 rows (14,354,842) | 0.638; 0 | | 0.583; 0 | |

More probes fill the graph in, so fewer classes wake late, and a fuller graph is a weaker
bound. X4 is best at 1,200 rows, DreamCoder and the deep battery at 300. The 300 is a constant
set by hand, and it moves the result by more than a tenth either way.

**Answers held ahead of their size: the rounds changed acceptance.** These answers are
`(tabulate (length m) (lambda (i) (+ (at m i) r)))`, where m is a class of the bank and r a
correction read off the two columns (`residual-proposals`), and conditionals. They have 6 to 22
nodes and were taken in rounds with a cap of 2 to 6. The kernel holds such a term as soon as m
is compared, then goes on looking for a smaller one for as long again as the term took to find
(`set-confirm-limit`, `*confirm-ratio*` 1), or to the budget. A round ends when its cap is
reached, and the held term is accepted there. So the rounds cut the confirmation short. That is
a change to the acceptance rule and it needs no word (the types-only row above). It is nearly
all of the distance between the store and the last round: 0.049 of 0.055 on X4, 0.133 of 0.134
on the deep battery, 0.012 of 0.012 on DreamCoder and 0.264 of 0.287 on LF250, in units of the
leaf route's cells. On the deep battery and LF250 two and five of these tasks run to their
budget in the one search, with the bound or without, and they hold 45% and 84% of these tasks'
cells. That is why the store is at 1.03 and 0.98 there.

The cut has a price in answers, and it is the one §5.2 counted. Every program that the rounds
return larger than the leaf route's (3, 5, 1 and 2 with types only; 4, 6, 1 and 2 with the hand
words) was taken above the cap of its round. Of the eleven with types only, two were sound in
the leaf route and are impostors in the rounds, two more are not determined, and one that was
not determined is sound. The store keeps the kernel's confirmation and returns one larger
program in the four sets.

Two readings of §5.2 change with this. "Rounds, types only" was called the cost of restarting,
1.03 to 1.37. On plain answers restarting costs 1.10 to 1.39, and the row was pulled down by
the shorter confirmation on the others (0.71 to 0.94 for every round together). And "without
restarts it would be ahead" (reading 3) rested on the last round, so it holds for plain answers
only.

### 9.5 Whole sets, answers, the store's own counts, time

Every task, the unsolved ones at their budget: sound / impostors, then cells and reads over the
leaf route's cells.

| Arm | X4 held-out | Deep | DreamCoder | LF250 |
|:--|:--|:--|:--|:--|
| Leaf route | 306 / 2; 1.000 | 193 / 18; 1.000 | 122 / 2; 1.000 | 74 / 1; 1.000 |
| Arm 6 | 309 / 2; 0.777 | 197 / 18; 0.910 | 125 / 2; 0.942 | 73 / 1; 0.990 |
| Rounds, hand words | 308 / 3; 0.735 | 193 / 17; 0.918 | 125 / 2; 1.020 | 75 / 1; 1.047 |
| Store, hand words, catch-ups that only store | 308 / 2; 0.740 | 201 / 19; 0.876 | 125 / 3; 0.946 | 75 / 1; 0.997 |
| **Store, hand words** | 308 / 2; 0.736 | 201 / 18; 0.896 | 125 / 3; 0.951 | 76 / 1; 0.995 |
| Rounds, chosen words | 307 / 4; 0.775 | 193 / 18; 0.939 | 126 / 2; 0.995 | 76 / 1; 1.026 |
| **Store, chosen words** | 309 / 3; 0.781 | 198 / 20; 0.911 | 126 / 3; 0.940 | 75 / 1; 0.992 |
| Store, chosen words, second seed | 308 / 2; 0.793 | 198 / 19; 0.918 | 126 / 3; 0.944 | 76 / 1; 0.991 |
| Store, kernel-scored words | 309 / 4; 0.836 | 196 / 21; 0.942 | 121 / 2; 1.022 | 75 / 1; 1.001 |

Programs that differ from the leaf route's, of those both found:

| Arm | X4 held-out | Deep | DreamCoder | LF250 |
|:--|:--|:--|:--|:--|
| Arm 6 | 12 of 330, 2 larger, 5 smaller | 8 of 227, 2 larger, 1 smaller | 4 of 129, 1 larger | 3 of 80, 2 larger |
| Rounds, hand words | 8 of 330, 4 larger, 2 smaller | 10 of 226, 6 larger, 1 smaller | 4 of 130, 1 larger | 2 of 83, 2 larger |
| Store, hand words | 36 of 329, 0 larger, 7 smaller | 20 of 231, 1 larger, 4 smaller | 8 of 130, 0 larger, 1 smaller | 2 of 83, 0 larger, 1 smaller |
| Store, chosen words | 32 of 330, 0 larger, 8 smaller | 21 of 230, 0 larger, 4 smaller | 7 of 130, 0 larger, 1 smaller | 4 of 83, 0 larger, 1 smaller |

- **The store keeps the kernel's answers better than the rounds do.** One larger program in the
  four sets with the hand words, against 13 for the rounds and 7 for arm 6, and 13 smaller
  ones. It returns another program of the same size more often (the order inside a level, as
  with types only).
- **Solved counts.** With the hand words 2, 8, 3 and 2 more sound than the leaf route, and as
  many impostors, but for ec103. On X4 three unsolved tasks become sound, two become
  not determined, and one sound task (task-0740) is lost at its budget.
- **On whole sets it is level with arm 6**: 0.74, 0.90, 0.95 and 0.99 against 0.78, 0.91, 0.94
  and 0.99.

What the store did, hand words:

| | X4 held-out | Deep | DreamCoder | LF250 |
|:--|--:|--:|--:|--:|
| Label reads, share of its work | 0.089 | 0.091 | 0.072 | 0.053 |
| Classes put to sleep, of those judged | 0.943 | 0.939 | 0.896 | 0.887 |
| Classes woken, of those put to sleep | 0.136 | 0.275 | 0.321 | 0.375 |
| Enumeration in catch-ups, share of its work | 0.043 | 0.121 | 0.156 | 0.238 |
| Comparisons in catch-ups; terms taken from them | 4,923,484; 10 | 49,264,649; 7 | 24,602,845; 2 | 84,891,591; 1 |
| Steps ended by a catch-up | 10 | 34 | 8 | 63 |
| Bounds raised inside a level; bounds switched off; classes given a smaller term on waking | 0; 0; 0 | 0; 0; 0 | 0; 0; 0 | 0; 0; 0 |

**Time.** X4 held-out, an idle machine, three processes, seconds summed:

| Arm | Seconds | Over the leaf route | Cells and reads over the leaf route |
|:--|--:|--:|--:|
| Leaf route | 49.8 | 1.00 | 1.000 |
| The wrappers, no bank given a bound | 60.8 | 1.22 | 1.000 |
| Store, types only | 63.9 | 1.28 | 1.000 |
| Store, hand words | 48.1 | 0.97 | 0.736 |
| Store, chosen words | 95.6 | 1.92 | 0.781 |
| Rounds, hand words | 47.7 | 0.96 | 0.735 |
| Arm 6 | 34.0 | 0.68 | 0.777 |

By the clock the store with the hand words equals the leaf route and arm 6 is a third faster.
Two things are behind that. The wrappers cost 22% with nothing to do, which a kernel version
would not pay. And a read is charged one cell: a hand word is a compiled function and comes
near that, a chosen word is a term of three or four nodes that the overlay interprets, and it
takes many times a cell's time. The cell figures of the chosen words, here and in §8, flatter
them by the clock.

### 9.6 The four public sets

`make public` as it stands: the default search with no library, integer solvers, budgets of
50M, 50M, 20M and 20M cells. The overlay goes in through the gate's own `with=`. The graph of
labels is drawn from probes of the operators in scope, which here are the grammar's alone. The
chosen words are those of §8; the library's definitions are loaded so that they can be read,
and none is put in scope. Sound / impostors / not determined / unsolved, then cells over the
record.

| Arm | LF250 | DreamCoder | SyGuS | 1D-ARC |
|:--|:--|:--|:--|:--|
| The record | 116 / 10 / 2 / 122; 6,983,852,180 | 168 / 13 / 16 / 20; 1,561,277,270 | 34 / 1 / 2 / 72; 1,448,626,081 | 118 / 28 / 16 / 738; 16,206,772,375 |
| The wrappers, no bank given a bound | the record, every task | the record, every task | the record, every task | the record, every task |
| Store, types only | 116 / 10 / 2 / 122; 1.000 | 168 / 13 / 16 / 20; 1.000 | 34 / 1 / 2 / 72; 1.000 | 118 / 28 / 16 / 738; 1.000 |
| Store, hand words | 115 / 10 / 2 / 123; 1.012 | 168 / 13 / 16 / 20; 1.040 | 34 / 1 / 2 / 72; 1.003 | 117 / 28 / 16 / 739; 1.001 |
| Store, chosen words | 116 / 10 / 2 / 122; 1.003 | 168 / 13 / 16 / 20; 1.003 | 34 / 1 / 2 / 72; 1.002 | 116 / 28 / 17 / 739; 1.001 |
| Hand words: label reads, share of all cells | 0.111 | 0.119 | 0.122 | 0.033 |
| Hand words: cells without the reads, over the record | 0.899 | 0.916 | 0.881 | 0.968 |
| Chosen words: label reads, share of all cells | 0.039 | 0.044 | 0.044 | 0.012 |
| Chosen words: cells without the reads, over the record | 0.963 | 0.958 | 0.957 | 0.989 |
| Enumeration in banks with a bound in force, with one switched off, with none (types only) | 0.390, 0.079, 0.532 | 0.403, 0.107, 0.490 | 0.478, 0.054, 0.467 | 0.216, 0.582, 0.202 |
| Enumeration in banks with a bound in force, share of all cells | 0.213 | 0.262 | 0.278 | 0.083 |

- **It never saves.** With the hand words the bound takes 3% to 12% off the cells and the label
  reads put 3% to 12% back. With either set of words the net is 0.1% to 4.0% more.
- **Little is in reach.** Enumeration in banks whose bound is in force is 8% to 28% of all
  cells. About half of the enumeration of LF250, DreamCoder and SyGuS is in banks that never
  have a wanted column, and 58% of 1D-ARC's is in banks where a problem with no wanted column
  switched the bound off. This is §1's third point, measured in the default search.
- **Verdicts.** Types only moves none. The hand words lose one sound task of LF250 (c022) to
  its budget, and move five of 1D-ARC: one sound task to unsolved, one to not determined, and
  three between not determined, impostor and sound. The chosen words move four of 1D-ARC and
  none elsewhere. The impostor counts are the record's.

### 9.7 Complexity and constants

| Piece | `cccc` |
|:--|--:|
| `wake.lisp`, the whole overlay (514 lines; largest function 23) | 226.5 |
| of which the audit and the counts of §9.6, which measure and do nothing else | 21 |
| of which the comparisons in catch-ups | 33.5 |
| The bound it needs (`reach.lisp`, §6) | about 180 |
| The word chooser, if the words are to be chosen (§8.5) | about 150 |

The store and the bound together are about 385 points, 18% of the kernel's 2,176; with the
chooser about 535, a quarter. The rounds driver it replaces was 55. A kernel version would lose
the wrappers and little else: the catch-up, with its stages and its blocks, is where the points
are (`catch-up-next` 23, `wake-enumerate` 20, `wake-next-candidate` 15, `wake-catch-up` 13).

Set by hand: nothing in the store. In the bound: 300 probe rows (§9.4 shows what it moves), and
one cell for a read.

### 9.8 Reading

- **The question of experiment 2** was whether the last-round figure is real. A part of it is:
  what the bound saves on an answer the search meets whole, which a store collects in full. The
  rest was a shorter confirmation, which is a change to acceptance and should be judged as one,
  and an unpriced fault of H.
- **The larger claim is still unproven.** §8.7 asked whether many-step reach beats the one-step
  arm the kernel has. On the mean of the four sets the store is at 0.67 with the hand words and
  0.68 with the chosen ones, arm 6 at 0.66, the rounds at 0.66 and 0.64. On whole sets the
  store and arm 6 are within 5% of each other everywhere. By the clock arm 6 is ahead.
- **Where it does win.** On plain answers the store is 7% to 36% under arm 6 with the hand
  words and 5% to 37% with the chosen ones, it solves eight more of the deep battery than the
  leaf route (arm 6: four more), and it returns almost no larger program.
- **Where it cannot.** In the default search with no library, which is where the public sets
  are run, it has nothing to give.
- **Recommendation: do not put the wake-up store in the kernel.** It is about 385 points for a
  tie with an arm that is there already, on the one route where it works. I would keep
  `wake.lisp` as an instrument.
- **Two things came out that the plan did not have.** First, cutting a confirmation short at a
  size cap is worth 6% to 29% of the leaf route's cells on the tasks whose answer is held
  ahead of its size, the restarts paid for, with no vocabulary and no store. It also turned two
  sound answers into impostors and returned eleven larger programs (§9.4). Whether that trade
  is wanted is a question about the acceptance rule, which is to be revisited, so I have
  measured it and not followed it.
  Second, label reads are what is left to cut: 5% to 9% of the store's work on the library
  sets, and all of its saving on the public sets. That is experiment 3's subject. Its ceiling
  on the public sets is the "without the reads" row of §9.6, 0.88 to 0.99 of the record, and
  only if a read came free.

Tables: `out/wake_leaf_tables.txt`, `out/wake_public_tables.txt`; what the gate printed for
each arm, `out/wake_public_*.txt`.

## 10. Audit of §9 and the restored store (`wake_plus.lisp`)

Asked on 9 December: double-check whether §9's negative verdict overlooked parts of the original
multi-hop design (`docs/plan_v2c.md`, `docs/plan_v2c_audit.md`, `docs/topological_synthesis.md`),
run controlled ablations, and port the validated mechanisms into `docs/multistep_reach/`. Kernel
`151027e` (same `v2/` tree as `7d60528`; 97 tests, 2,176 points). `wake_plus.lisp` layers cleanly
over `wake.lisp` without modifying `v2/`.

### 10.1 Four omissions and defects in §9

1. **Post-evaluation sleeping (`all-post`) instead of pre-evaluation verb-table prediction (`all-pre`).**
   `docs/plan_v2c.md` (§6.4 & §7.2 Step 2: *"a tentative pass that tests labels before evaluating"*)
   and `vocab.lisp` (arm 6) use operator verb tables to test whether `(op . args)` can reach the
   goal *before* `apply-op-column` runs `op` across all rows. `wake.lisp` hooked `wake-judge` only
   into `bank-on-new` (post-evaluation) and left pre-evaluation filtering out (§9.1). That made
   the comparison against arm 6 asymmetric in two ways:
   - *Penultimate-level evaluation.* At level `B - 1` (80–90% of enumerated candidates),
     `wake.lisp` concretely evaluated every candidate over awake arguments (15–150 VM cells per
     library call), whereas 1-step arm 6 skipped 53–77% before evaluation. Section 4's own ceiling
     audits (`out/ceiling_strict_deep5.txt`, `out/ceiling_off_x4.txt`) already showed `all-pre`
     halving kept enumeration relative to `all-post` (`805M -> 360M` on Deep5; `355M -> 196M` on X4).
   - *Held-ahead confirmation debt.* In §9.4 (`wake.lisp`), the store already beat arm 6 on plain
     answers across all four sets (`0.423–0.568` vs. `0.548–0.689`), and lost its entire lead on
     the 14–19 held-ahead (`decode`/`find-split`) tasks (`0.751–1.033` vs. arm 6's `0.299–0.706`,
     which hold 77.8% of LF250's leaf cells). Because post-eval `wake.lisp` evaluated every dead
     candidate at near-miss `m`'s level before reaching `m`, `problem-spent` at discovery was 2–3x
     larger than in arm 6, inflating `*confirm-ratio* = 1` confirmation work 2–3x.
   - *`compare-level` pre-filtering.* Pre-checking `compare-level` candidates (30–38% of search
     cells) on row 0 via the verb table — and waking skipped comparisons at `min(need, level + 2)`
     so probe misses lose no answer — saves a further 4–15% of solved-task work.

2. **Flat binary projection (`ops-graph`) and two graph/store defects vs. Knuth (1977) hypergraph DP.**
   Both `docs/plan_v2c_audit.md` (§2.2) and `docs/topological_synthesis.md` (§6.2) specified
   **directed hypergraphs with Knuth's (1977) shortest-hyperpath DP**, where a binary operator
   costs `price(op) + g_fwd(partner)` on each row. Although `reach.lisp` §6b (`lines 586–595`)
   noted that flat projection collapses two-argument steps, `wake.lisp`, `ida_bench.lisp`, and
   `words.lisp` all called `ops-graph` with `tight = nil` (allowing *any* label from the 27,601-probe
   pool as a size-1 partner on every row, plus vacuous `(try non-faulting-arg0 arg1)` slot-1
   transitions). In addition:
   - *Fake `(:bool . 1)` clamp (`wake.lisp:127–130`).* Because `:bool` has no leaf in any bank
     (the smallest `:bool` term is size **3**, e.g. `(< 0 1)`), pushing `(:bool . 1)` with
     `if-edges = t` created a universal `from-branch = 1 + 1 + 1 = 3` edge between every pair of
     goal labels (instead of `1 + 3 + 1 = 5`), clamping `H <= 3` everywhere.
   - *Missing `:int` `decode` meta-edge and `next-level` all-leaves-asleep deadlock.* On `:int`
     sub-problems (`tabulate` length, `at` index), `residual-proposals` (`synth.lisp:970–986`)
     synthesizes `(+ m c)` / `(* m c)` of minimum cost `2` as soon as `m` is stored, introducing
     constants `c` not among `{0, 1}`. And once `from-branch = 5` allows all size-1 leaves `{x0, 0, 1}`
     of a no-library bank to sleep past `done = 3.0`, `(bank-levels bank)` holds only `(1.0d0)` so
     `store.lisp`'s `next-level` (`1 + 1 + 1 = 3 <= done`) returns `nil` and kills the bank at 54
     cells unless `next-level` advances while `wk-queue` / `sleep-evals` remain non-empty. Both are
     fixed in `wake_plus.lisp`.

   Distance distribution across `400 x 200` probe sequence pairs (all 65 grammar + library ops,
   1-sequence leaf bank `{xs[r], 0, 1}`):

   | Graph configuration | `same` | `H=1` | `H=2` | `H=3` | `H=4` | `H>=5` |
   |:--|--:|--:|--:|--:|--:|--:|
   | Factored `hand`: `wake.lisp` (`bool=1`, flat binary) | 8.6% | 51.2% | 40.2% | **0.0%** | **0.0%** | **0.0%** |
   | Merged `handj`: `wake.lisp` (`bool=1`, flat binary) | 8.6% | 38.8% | 39.1% | 13.6% | **0.0%** | **0.0%** |
   | Chosen `kl0`: `wake.lisp` (`bool=1`, flat binary) | 5.0% | 46.4% | 25.8% | 22.8% | **0.0%** | **0.0%** |
   | Factored `hand`: **Knuth per-row hypergraph DP** | 8.6% | 51.2% | 32.2% | 0.0% | **7.7%** | **0.3%** |
   | Merged `handj`: **Knuth per-row hypergraph DP** | 8.6% | 38.8% | 31.9% | **17.6%** | **2.9%** | **0.2%** |
   | Chosen `kl0`: **Knuth per-row hypergraph DP** | 5.0% | 46.6% | 14.9% | **24.0%** | **2.0%** | **7.6%** |

3. **Eager all-row labelling ("Experiment 3") and hidden inner-VM cost of composite `seqlib` words.**
   `wake_plus.lisp` evaluates and charges class word labels lazily row by row (short-circuiting on
   row 0 whenever row 0 excludes the class, and skipping creation-time labelling altogether when
   the verb table's upper bound `hi` already guarantees `level + hi <= bound`), cutting class word
   reads 4x–6x (`85.0M -> 13.7M` on X4; `438.7M -> 99.0M` on Deep; `463.2M -> 108.6M` on LF250).
   In line with `vocab.lisp:495–515` (`labels-reach-p`), `wake_plus.lisp` also charges `1` `:label`
   cell to the task budget for every verb-table row lookup (`*wake-charge-table-reads*` default `t`).
   Finally, `words.lisp` (`term-feature`) charged `:reads (term-size term)` (2–3 AST nodes) rather
   than the ~13–28 inner-VM sequence cells that library calls like `(count_even (filter_neg w))`
   actually execute; `strict-word=1` meters exact inner-VM word cells (§10.2).

4. **Omitted benchmark setting (`routes=all, scope=all`).** Section 9 tested `leaf-only` with
   `scope=all` (§9.3) and `all-routes` with `scope=none` (§9.6), omitting full all-routes search
   with the 51 library functions in scope — the actual X4 / `v2` setting (§10.3).

### 10.2 Leaf route with the library in scope

All runs at 50,000,000 cells a task, 51 library functions in scope, verb-table row lookups and word
reads both charged to the ledger. Controls match §9.2 to the cell (`p-none` equals `leaf` on every
task in verdict, program, and cells; `audit=1` on 20 X4 tasks gives `audit-missing = 0`).

Cells and label reads over the leaf route's cells, on the tasks sound in both:

| Arm | X4 held-out | Deep | DreamCoder | LF250 | Mean |
|:--|--:|--:|--:|--:|--:|
| Arm 6 (one step, in the kernel) | 0.686 | 0.697 | 0.546 | 0.695 | 0.656 |
| Post-eval store (`wake.lisp`), hand words | 0.596 | 0.683 | 0.517 | 0.893 | 0.672 |
| + Knuth per-row hypergraph DP alone, hand words | 0.528 | 0.653 | 0.467 | 0.845 | 0.623 |
| + pre-eval enumeration & lazy row labels, hand words | 0.358 | 0.568 | 0.427 | 0.754 | 0.527 |
| **Restored store (`wake_plus.lisp`), hand words** | **0.314** | **0.529** | **0.367** | **0.717** | **0.482** |
| Post-eval store (`wake.lisp`), chosen words (`kl0`) | 0.663 | 0.728 | 0.479 | 0.856 | 0.681 |
| + Knuth per-row hypergraph DP alone, chosen words (`kl0`) | 0.591 | 0.703 | 0.589 | 0.910 | 0.698 |
| + pre-eval enumeration & lazy row labels, chosen words (`kl0`) | 0.430 | 0.578 | 0.404 | 0.799 | 0.553 |
| **Restored store (`wake_plus.lisp`), chosen words (`kl0`)** | **0.405** | **0.541** | **0.250** | **0.724** | **0.480** |
| Post-eval store (`wake.lisp`), chosen words, second seed (`klb`) | 0.656 | 0.740 | 0.584 | 0.846 | 0.707 |
| Restored store (`wake_plus.lisp`), chosen words, second seed (`klb`) | 0.378 | 0.500 | 0.365 | 1.017 | 0.565 |

Split into plain compositional answers vs. held-ahead (`decode`/`if`) answers (tasks sound across
all core arms):

| Group / Arm | X4 held-out | Deep | DreamCoder | LF250 |
|:--|--:|--:|--:|--:|
| **Plain answers**: tasks; share of mutually-sound leaf cells | 292; 0.811 | 171; 0.800 | 114; 0.979 | 58; 0.312 |
| Plain: Arm 6 | 0.662 | 0.674 | 0.513 | 0.646 |
| Plain: Post-eval store (`wake.lisp`), hand / chosen (`kl0`) | 0.577 / 0.612 | 0.552 / 0.621 | 0.482 / 0.448 | 0.594 / 0.468 |
| **Plain: Restored store (`wake_plus.lisp`), hand / chosen (`kl0`)** | **0.291 / 0.363** | **0.271 / 0.345** | **0.269 / 0.248** | **0.276 / 0.274** |
| **Held-ahead (`decode`/`if`)**: tasks; share of leaf cells | 13; 0.189 | 16; 0.200 | 6; 0.021 | 13; 0.688 |
| Held-ahead: Arm 6 | 0.662 | 0.694 | 0.441 | 0.700 |
| Held-ahead: Post-eval store (`wake.lisp`), hand / chosen (`kl0`) | 0.677 / 0.804 | 0.846 / 0.934 | 0.778 / 0.770 | 0.974 / 0.960 |
| **Held-ahead: Restored store (`wake_plus.lisp`), hand / chosen (`kl0`)** | **0.362 / 0.500** | **1.364 / 1.105** | **4.084 / 0.329** | **0.922 / 0.928** |

*(On `Deep`'s 16 held-ahead tasks, `leaf` solved 5 of them via bloated size-13..22 `decode`/`if`
patches; with `from-branch = 5` instead of `3`, `wake_plus` slept the near-miss patch and found the
true size-5..7 compositional program on `deep4-009`, `deep4-044`, `deep4-053`, `deep4-056`, and
`deep5-007`, while paying more on 3 tasks whose only 50M-budget fit was a large `decode` residual.)*

Whole sets (unsolved tasks at 50M budget): sound / impostors; cells and reads over the leaf route:

| Arm | X4 held-out | Deep | DreamCoder | LF250 |
|:--|--:|--:|--:|--:|
| Leaf route | 306 / 2; 1.000 | 193 / 18; 1.000 | 122 / 2; 1.000 | 74 / 1; 1.000 |
| Arm 6 (one step, in the kernel) | 309 / 2; 0.777 | 197 / 18; 0.910 | 125 / 2; 0.942 | 73 / 1; 0.990 |
| Post-eval store (`wake.lisp`), hand words | 308 / 2; 0.736 | 201 / 18; 0.896 | 125 / 3; 0.951 | 76 / 1; 0.995 |
| **Restored store (`wake_plus.lisp`), hand words** | **310 / 2; 0.398** | **213 / 15; 0.775** | **129 / 1; 0.919** | **77 / 0; 0.982** |
| Post-eval store (`wake.lisp`), chosen words (`kl0`) | 309 / 3; 0.781 | 198 / 20; 0.911 | 126 / 3; 0.940 | 75 / 1; 0.992 |
| **Restored store (`wake_plus.lisp`), chosen words (`kl0`)** | **310 / 2; 0.510** | **213 / 15; 0.818** | **127 / 1; 0.922** | **76 / 1; 0.998** |
| Restored store (`wake_plus.lisp`), chosen words, second seed (`klb`) | 310 / 2; 0.465 | 214 / 15; 0.784 | 127 / 1; 0.933 | 75 / 1; 1.002 |

*(Note: if verb-table array lookups are left uncharged as in `wake.lisp`'s table lookups while still
charging all word evaluations, whole-set ratios drop further to `0.370, 0.720, 0.746, 0.764` for
`handj` and `0.481, 0.766, 0.773, 0.776` for `kl0`.)*

Strict inner-VM word-cost audit (`kl0`, `strict-word=1` charging actual inner-VM `*spent*` cells of
each word's `seqlib` calls vs. `words.lisp`'s AST-node charge):

| Arm | Set | Sound / Imp / Und / Uns | Concrete cells | Word + table reads | Whole / Leaf | SoundBoth / Leaf |
|:--|:--|--:|--:|--:|--:|--:|
| `wake.lisp` (`kl0`, AST-node charge) | X4 | 309 / 3 / 22 / 5 | 934,971,728 | 76,645,568 | 0.781 | 0.663 |
| `wake.lisp` (`kl0`, inner-VM word cells) | X4 | 301 / 2 / 22 / 14 | 572,338,805 | 1,018,601,616 | **1.228** | **1.562** |
| `wake_plus` (`kl0`, AST-node charge) | X4 | 310 / 2 / 23 / 4 | 605,615,593 | 54,896,092 | 0.510 | 0.405 |
| `wake_plus` (`kl0`, inner-VM word cells) | X4 | 309 / 2 / 22 / 6 | 475,582,059 | 512,252,303 | **0.762** | **0.698** |
| `wake.lisp` (`kl0`, AST-node charge) | Deep | 198 / 20 / 23 / 59 | 4,519,245,605 | 390,115,048 | 0.911 | 0.728 |
| `wake.lisp` (`kl0`, inner-VM word cells) | Deep | 181 / 14 / 19 / 86 | 1,812,588,328 | 4,190,493,067 | **1.114** | **1.432** |
| `wake_plus` (`kl0`, AST-node charge) | Deep | 213 / 15 / 23 / 49 | 4,021,569,042 | 387,277,728 | 0.818 | 0.541 |
| `wake_plus` (`kl0`, inner-VM word cells) | Deep | 202 / 14 / 20 / 64 | 2,613,936,241 | 2,496,420,393 | **0.948** | **0.702** |

3-process wall-clock timing on X4 held-out (`x4-t3-*`): `leaf` `62.1s`, `arm 6` `41.0s`,
`wake.lisp` (`kl0`) `110.7s`, **`wake_plus` (`kl0`) `73.5s`** (`34%` faster by the clock than
`wake.lisp` on chosen words; `wake_plus` `handj` is `77.0s` vs. `wake.lisp` `50.2s` because the
overlay dispatches ~37M candidate pre-checks through Lisp wrapper closures rather than `vocab.lisp`'s
inlined bitmask loop).

### 10.3 All-routes search: library in scope vs. no library

**With the 51 library functions in scope (`routes=all, scope=all`, 50M budget):**

| Arm | X4: Sound / Imp; Whole; SoundBoth | Deep: Sound / Imp; Whole; SoundBoth |
|:--|--:|--:|
| Default search (Arm 2) | 297 / 3; 1.000; 1.000 | 184 / 25; 1.000; 1.000 |
| Arm 6 (one step, in the kernel) | 300 / 2; 0.949; 0.884 | 185 / 25; 0.965; 0.913 |
| Post-eval store (`wake.lisp`), hand words | 298 / 2; 0.978; 0.951 | 186 / 23; 0.988; 0.940 |
| **Restored store (`wake_plus.lisp`), hand words** | **304 / 3; 0.690; 0.638** | **197 / 22; 0.846; 0.624** |
| Post-eval store (`wake.lisp`), chosen words (`kl0`) | 300 / 2; 0.971; 0.942 | 186 / 23; 0.979; 0.892 |
| **Restored store (`wake_plus.lisp`), chosen words (`kl0`)** | **304 / 2; 0.774; 0.710** | **198 / 21; 0.874; 0.637** |

In the full multi-route synthesizer with the library in scope, `wake_plus` solves **+7 more sound
tasks on X4** (`297 -> 304`, cutting unsolved tasks from 14 to 7–9) while reducing whole-set cells
by **31.0%** (`handj`) and **22.6%** (`kl0`, `24.5%` without table-lookup charges), and solves
**+13 to +14 more sound tasks on Deep** (`184 -> 197–198`, cutting impostors `25 -> 21–22`) at
**`0.624–0.637`** solved-task work — even though `:target nil` `fold`/`aggregate` banks are still
unfiltered.

**With no library in scope (`gates/public.lisp`, `scope=none`, `plus=1`):**

| Arm | LF250 | DreamCoder | SyGuS | 1D-ARC |
|:--|:--|:--|:--|:--|
| The record | 116 / 10; 6,984M | 168 / 13; 1,561M | 34 / 1; 1,449M | 118 / 28; 16,207M |
| `wake_plus`, hand words | 113 / 10; 1.056 | 165 / 13; 1.123 | 34 / 1; 1.099 (pass) | 118 / 28; 1.012 (pass) |
| `wake_plus`, chosen words (`kl0`) | 111 / 10; 1.067 | 165 / 12; 1.141 | 34 / 1; 1.028 (pass) | 116 / 28; 1.018 |
| `wake_plus` (`handj`): cells without label reads, over record | **0.822** | **0.924** | **0.819** | **0.935** |
| `wake_plus` (`handj`): bounded-bank share of enumeration (`0.213, 0.262, 0.278, 0.083` under types) | **0.122** | **0.116** | **0.137** | **0.053** |

Why `scope=all` and `scope=none` divide so cleanly:
- `wake_plus` cuts bounded-bank enumeration roughly in half even with `scope=none` (`0.819–0.935`
  concrete cells over the record, vs. `wake.lisp`'s `0.881–0.968`).
- When **no library is in scope**, every primitive operator (`+`, `<`, `at`, `length`) costs **1
  cell per row** — the same 1 cell as a verb-table lookup (`vocab.lisp` itself builds no vocabulary
  when `*library*` is empty) — while **62–64%** of enumeration sits in `:target nil` child banks
  (`fold` step, `where`, forward `select`) and **64%** of `1D-ARC`'s sits in switched-off shared
  banks (`wk-off`).
- When **a library is in scope**, evaluating one library candidate costs **15–150 cells** while a
  verb-table lookup still costs **1 cell**, giving pre-evaluation multi-hop sleeping a 15x–150x
  lever.

### 10.4 Complexity and updated recommendation

- **Complexity.** `wake_plus.lisp` is 541 `cccc` points as a standalone overlay (largest function
  68) because it duplicates and wraps `wake.lisp`'s catch-up/hook loops and replaces `reach.lisp`'s
  180-point flat graph with per-row Knuth hypergraph DP and verb-table caches; folded directly into
  `store.lisp` / `vocab.lisp` without overlay wrappers, the net delta over `wake.lisp + reach.lisp`
  is ~50–70 points.
- **Recommendation (revising §9.8).**
  1. **Activate multi-step pre-evaluation wake-sleep only when `*library*` is non-empty** (matching
     `vocab.lisp`'s existing guard), where it decisively outperforms 1-step arm 6 on both solved-task
     cells (`0.48` vs. `0.66` leaf-route; `0.62–0.71` vs. `0.88–0.91` all-routes) and solved counts
     (`+7` on X4 all-routes, `+13–14` on Deep all-routes, `+16–21` on Deep leaf-route).
  2. **Require cheap 1-pass compiled words** (`plan_v2c.md` §6.1), or cap word AST evaluation cost
     in `words.lisp` by actual inner-VM cells rather than AST node count (`strict-word=1`).
  3. **To reach the remaining ~50% of all-routes cells in `:target nil` child banks**, pair the
     wake-sleep store with the two unbuilt mechanisms of `docs/plan_v2c.md`: the **coarse row**
     (§7.2 Row 3, propagating coarse label requirements backward through aggregates/folds) and
     **problem-label construct/route tables** (§7.4, gating unproductive `fold`/`aggregate` routes).

Tables: `out/wake_plus_tables.txt`, `out/wake_plus_public_tables.txt`,
`out/wake_plus_public_handj.txt`, `out/wake_plus_public_kl0.txt`.

## 11. Reproduction

`docs/multistep_reach/README.md` lists the files and the commands. Cells are exact and repeat.

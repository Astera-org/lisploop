# Instruments of the second audit of the weekend run

Everything behind [`../weekend-second-audit.md`](../weekend-second-audit.md). Nothing here changes
`v2/`: `run.sh` freezes two copies of the kernel under a scratch directory and writes its results
there.

```bash
docs/v2_reflective_search/weekend-second-audit/run.sh tests cccc      # under a minute
docs/v2_reflective_search/weekend-second-audit/run.sh public x4 x7    # about 2, 1 and 10 minutes on 32 processors
docs/v2_reflective_search/weekend-second-audit/run.sh tables          # the report's tables from what has been run
WORK=/some/dir JOBS=10 TREE=worktree docs/v2_reflective_search/weekend-second-audit/run.sh snap public
```

- `head` is commit `2e896cd`. `work` is the uncommitted tree as audited on 14 December 2026,
  taken from `snapshot/v2-audited-20261214.tar.gz` because the tree itself may since have changed.
  `TREE=worktree` freezes the tree as it is now instead, so the same tables can be made for a later
  state.
- It needs `sbcl`, `cccc`, `jq`, `python3` and the generated task files: `make -C v2 tasks
  public-tasks x7-tasks` once in the live tree.
- Cells are deterministic, so the figures do not depend on the machine or on `JOBS`. The outputs
  in `out/` came back to the cell when `run.sh` was run again from the snapshot.
- Results go to `$WORK/out`, never to `out/` here, so a later run can be compared with the
  recorded one.

## What is here

| Path | What it is | Report |
|:--|:--|:--|
| `run.sh` | Freezes the two copies and runs the checks below | §1 |
| `snapshot/` | The audited tree's `v2/` source: tracked files as they stood, and untracked ones git does not ignore. No results, no downloaded benchmark data. `SHA256SUMS` beside it | §1 |
| `out/` | Recorded outputs of my own runs | §1, §3, §4 |
| `reports/` | The ten sub-agent reports, verbatim, as recovered from the session transcript; `briefs/` holds what each was asked; `grids-notes.md`, `tests-inventory.md` and `forensics-notes.md` are longer notes three of them left | all |
| `agents/` | Each sub-agent's scripts and small outputs, as they were run | see below |
| `tools/` | The table scripts, and `handbacks.py`, which recovered the reports | §1, §3 to §5 |

| `run.sh` word | What it measures | Output in `$WORK/out` | Report |
|:--|:--|:--|:--|
| `snap` | Makes the two copies | | §1 |
| `tests` | `tests/run.lisp` on each copy | `test-*.txt` | §1 |
| `cccc` | Complexity by file and by cluster; functions near the limit of 25 | `cccc-*.json`, `cccc_tables.txt` | §3.1, §3.3 |
| `public` | The public gate on each copy, then a comparison task by task | `public-*.txt`, `public_task_by_task.txt` | §4.1 |
| `x4` | X4 with the pinned library, arms `early` and `wake` | `x4-*-*.txt` | §4.2 |
| `x7` | X7 on the 1D-ARC transfer suite, four arms on each copy, then `unrestricted` on the tree | `x7-1darc-*.txt` | §4.3 |
| `tables` | The tables again, and a tally of the recorded X5 static-control arms | printed | §3 to §5 |
| `stage` | Copies `agents/` to `$WORK/agents` with paths rewritten to `$WORK` | | |

## The sub-agents' instruments

The scripts under `agents/` are kept as they were run, so they name the directory they were
written in. `run.sh stage` copies them beside the frozen copies and rewrites that directory to
`$WORK`; they then read `$WORK/head/v2` and `$WORK/work/v2`. I tested that for `run.sh` itself and
not for each script. Three sub-agents also made private copies of a kernel that are not kept here
(listed below); their scripts need those copies made first.

| Folder | Main instruments | Not kept |
|:--|:--|:--|
| `forensics/` | `extract1.py`, `extract2.py`, `edits.py` to `edits4.py`, `classify.py`: read the Codex session log. `narrative.txt` is every commentary message with its time; `edit_groups.txt` is the 273 kernel edits under the commentary before each; `edit_classes.json` is the classification | The bulk extracts of the log (60 MB). The log itself is under `~/.codex/sessions/2026/12/12/` |
| `plan/` | `x6-run.txt`, lists of global variables at HEAD and now | A private copy of the tree |
| `x5/` | `static.lisp`, `static-work.lisp`: the service arms of §5.1, outputs in `static/`. `votes.py`: admission votes of the first campaign. `primary.py`, `events.py`, `cohorts.py`, `functions.py`, `winners.py`: recomputations from raw results. `forms.py`: the agenda form by form against its 12 December freeze | The kernel of 12 December that produced the agent's primary runs; it is `v2/gates/results/x5-frozen-20261212/v2`, and `run.sh stage` links it |
| `x6/` | `exp1.lisp` to `exp6.lisp`: overlays on the X6 gate; `x6.txt`, `x8.txt`: the two gates | |
| `open/` | `probe1.lisp` to `probe4.lisp`: demand search against brute force, the token pullback, the fold fixture under the default grammar, maximum-of-a-list by mode | |
| `grids/` | `probe.lisp`, `compare.py`; `jobs*/` and `runs*/`: 300 and 1,215 tasks under each configuration; `arc/`: the reserve half; `cegis/`: the gate in four modes | |
| `core/` | `classify.py`: every hunk of the two diffs by class; `overlay-confirm.lisp`: HEAD's confirmation clock on the tree; `probe-*.lisp` | |
| `small/` | `diffs/`, `hunks.txt`; `gates/`: X1, X2, X9; `x7/`: four suites; `probes/` | Copies of both trees |
| `tests/` | `build.py`, `gen_report.py`; `deps*.lisp`: which test runs which module; `seeds*.lisp`; `merged.json` | |
| `reach/` | `scan.lisp`, `graph.lisp`, `manual-cuts.lisp`: the static graph; `dyn.lisp`, `check_dyn.py`: the counters; `out/tables.md`, `out/functions.tsv`, `out/switches.tsv`. Its own `run.sh` has the steps | |

Some outputs under `agents/` list per-task verdicts and the programs the kernel found for tasks of
the public sets, List Functions 250 among them. They hold no task data, only task names and the
kernel's answers. Check that against the note in `.gitignore` before committing the folder.

# Instruments for `docs/claim_c_audit.md`

Every script reads a snapshot of `v2/` at HEAD and changes nothing in the kernel.

| File | What it does |
|:--|:--|
| `run.sh` | Snapshots `v2/`, runs the arms named (`a l u ledger scope`, and `budget10` when asked), writes `out/`. |
| `exp_a_determinize.lisp` | The table of `at` and of `gather` under `where`; `dependency` against `only-position` and `kept-positions`; the inverse and its guard posed to `solve-task`. |
| `exp_l_laws.lisp` | A law book from a bank over three integers; its rules applied to the sound programs of the public records; each rewritten program checked on its task's rows. |
| `au_census.py` | Closed pieces against patterns with holes, learned on one group of recorded programs and scored on another. |
| `exp_p_ledger.lisp` | Arm `ledger`: cells by route, by wanted column, by what the problem asks for, and on the answer's path, from the record of each search. Arm `scope`: sound tasks again with the grammar cut to the operators of the recorded program. Arm `budget`: unsolved tasks again at more cells. `SKIP="name ..."` leaves tasks out. |
| `ledger_tab.py`, `scope_tab.py` | The tables of the arms above. |
| `prefix_rows.py` | Tasks with two rows of which one input is a prefix or suffix of the other. |

The task files are made by `make -C v2 public-tasks`. The ledger arm runs 24 processes for 77
seconds; `budget10` runs 12 for about eight minutes and wants 14 GB a process at the most.

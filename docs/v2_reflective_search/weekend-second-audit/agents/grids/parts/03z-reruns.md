
### Addendum to sections 6 and 7: my reruns on the present tree (measured)

ARC reserve half, present working copy (27 of the 40 hashed files differ from the frozen
`arcHoldout` build), 20M cells, 4 workers, outputs under
`/tmp/claude-1000/s/059147338321/scratchpad/agents/grids/arc/`:

| arm | sound | impostor | ambiguous-fit | unsolved | search cells | against the agent's run |
|---|---|---|---|---|---|---|
| cold-rect | 6 | 1 | 0 | 193 | 3,749,269,488 | same verdict and program on all 200 |
| factor-coupled-rect | 12 | 3 | 3 | 182 | 3,527,422,719 | same verdict and program on all 200; cells differ on 2 tasks by under 100 |
| position-rect | 13 | 4 | 5 | 178 | 3,451,905,502 | same counts as `position-results.md` |

So the 12 / 3 against 6 / 1 claim holds for the tree as it stands. Task by task, coupled against
cold: 7 tasks become sound, 1 sound task becomes ambiguous (`f25ffba3`), 2 become impostors, 2
ambiguous. Position against coupled: 1 more sound (`2bee17df`), 1 more impostor (`d5d6de2d`), 2 more
ambiguous.

CEGIS gate, present working copy, 3 given rows, 5M cells for all rounds, outputs under
`/tmp/claude-1000/s/059147338321/scratchpad/agents/grids/cegis/`; checked means right on both
200-row samples, wrong means failing either:

| panel | mode | checked | wrong | no answer | cells | rows bought |
|---|---|---|---|---|---|---|
| 61 catalog | direct (no oracle) | 31 | 18 | 12 | 11,986,018 | 0 |
| 61 catalog | single (check once) | 31 | 0 | 30 | 12,027,251 | 0 |
| 61 catalog | counterexample | 44 | 0 | 17 | 49,757,074 | 34 |
| 61 catalog | batch | 44 | 0 | 17 | 49,752,494 | 34 |
| 192 stream | direct | 5 | 57 | 130 | 345,522,531 | 0 |
| 192 stream | single | 5 | 1 | 186 | 345,531,822 | 0 |
| 192 stream | counterexample | 15 | 1 | 176 | 533,337,660 | 117 |
| 192 stream | batch | 15 | 1 | 176 | 533,337,660 | 117 |

These reproduce the agent's table exactly. Two things to read off: the error reduction (18 to 0,
57 to 1) is entirely the single check, which is verification, not search; and `:batch` is
indistinguishable from `:counterexample` on both panels (identical cells and rows on the stream).

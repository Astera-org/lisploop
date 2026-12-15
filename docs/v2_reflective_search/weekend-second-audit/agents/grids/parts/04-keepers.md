
## 8. Is anything learned and reused across tasks?

No (source). Everything in the four files is induction inside one `solve-task` call:

- Conflict pairs live in `problem-conflicts` and die with the search. `record.lisp:226-230` writes
  them (rows, the keys that exposed them, a use count), but the only readers take their *count*
  (`agenda.lisp:322`; `retries.lisp:24` as one feature of `*rank-retries*`, default nil).
- The coordinate, position, order and degree routes store nothing; their banks are private and
  local to one route step.
- The counterexample loop keeps rows inside one `refinement`; "Neither acceptance nor a successful
  program memo transfers" (docstring, `validation.lisp:366-367`).
- `*position-table*` is the one cross-request structure and no kernel or gate code constructs it
  (section 3.6).

So for this cluster the answer to "does the library learn structure as data and does general
machinery use it" is no on both halves: the structure (rectangular pullback, section statistics,
order by a relation, selection by degree, a guard with two charts) is written in Lisp, and the
machinery that uses it is specific to each structure.

## 9. Keep, simplify, park, cut

Keep (small, general, sound):

1. The conflict-pair memo in the dependency test: `conflict` struct, `split-pair-p`,
   `missed-pair`, `check-columns`, `address-conflict-p`, `conflicting-rows` (about 45 lines).
   It is the one piece here that is an instance of the motif in `docs/topological_synthesis.md`: a
   refutation kept as data and reused before work is done. Its measured value today is small (section
   5), so the case for it is what it enables, not what it saves. To make it the general thing:
   put the pair on the *space and target* (store.lisp, next to `group-rows`/`dependency`), so every
   route that tests a dependency consults it, not only the chart route and `try-one-pullback`; and
   give the record's pairs a reader, so reflection can learn which coordinates separate which
   conflicts across tasks. That reader is the missing "persistent structure" Tim describes.
2. The rectangular input contract (`task.lisp:26, 190-198`, `probe.lisp:67-83`, about 30 lines):
   a declared input domain for review probes. It should be expressed as an instance of the existing
   `domain` slot with a generator, not a second special slot.
3. The core of `solve-with-counterexamples` (`:counterexample` and `:single`, about 70 lines). It has
   a kernel caller and the measured benefit (abstention) is real.
4. Gate side, untouched: `gates/arc1.py`, `gates/arc1.lisp`, `gates/cegis.lisp`. They are clean
   instruments and cost the kernel nothing.
5. The tests that compare a pruning rule with naive enumeration (`tests/phase2.lisp:233-330`,
   `tests/discovery.lisp:686-707, 2460-2485`).

Keep the idea, replace the implementation:

6. Rank-k pullback. HEAD already has the one-dimensional case (`try-one-pullback`,
   `try-tabulate-maps`). The general form is: `explode` the output once per axis; the extent of
   each axis and the index into each input axis are ordinary integer subproblems on those position
   spaces; the cell value is an ordinary subproblem whose leaves are the readings. Done that way the
   library, vocabulary, wake and the existing chart route apply, and the 606 lines with 11 modes
   reduce to an extension of an existing route. What the current code has that this needs is one
   general thing the kernel lacks: a subproblem whose target is a *set of admissible values per row*
   (the inverse-image masks). That same generalization would absorb `find-split`'s guard search, the
   guarded chart's supports, positions' forced/free arms and transport's signed relations, which are
   four private copies of it today (section 4).

Park outside the kernel (an `experiments/` directory loaded by the gates that use it):

7. `coordinates.lisp` as it stands, with one mode (`:factor-coupled`); the ARC gate keeps working.
8. `transport.lisp`. Sorting by a key and selecting by a count are library entries the kernel should
   learn or be given as data (a `sort-by` definition and a degree coordinate through
   `eval-root-coords`), not two route schemas.
9. `guarded-chart-route` depth 1, default off, until it wins a task on a set not built for it.
10. `:reuse`, `:retain`, `:membership`, `:batch`, `:sequential` and `*position-table*`.

Cut:

11. `positions.lisp` and the gate-set (separators.lisp:570-635): 372 lines, a hand-written
    feature set for one family of ARC tasks, no blind evidence, and a loss on the agent's own panels.
12. The nested-partition machinery (separators.lisp:228-369, 440-459, and the nested branches of
    `conditional-chart`): about 162 lines for a claimed +1 task, never default.
13. The mask path (separators.lisp:22-74 and the mask branch of `map-chart-keys`): claimed 0.24%
    of cells on 918 searches, no verdict change.
14. `extend-chart`, unless a public task is found that needs it.
15. Ten of the eleven values of `*coordinate-mode*`.

Rough effect: of the four files' 1,795 kernel lines, about 100 would stay in the kernel (the
conflict memo and the chart-key loop that replaced HEAD's), about 1,050 would move to an experiments
directory (coordinates 606, transport 248, the depth-1 guard about 190), and about 600 would go
(positions 306, gate-set 66, nested partitions 162, masks 53, `extend-chart` 23). The contract and
the core counterexample loop are outside those four files.

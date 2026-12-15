# Audit synth.lisp and task.lisp diffs

You are one of several auditors working in parallel on the repository /home/tlh24/lisploop ("lisploop": a Common Lisp program-synthesis kernel in `v2/`, run with SBCL). Do the task below yourself; do not spawn sub-agents.

## Situation
The owner (Tim) left a different AI agent (Codex) running over the weekend (12 Dec 08:40 PST to 14 Dec 02:49 PST, when it hit a spend cap mid-experiment and wrote no final report). Everything it did is uncommitted in the working tree on top of commit `2e896cd` (HEAD). The kernel `v2/*.lisp` went from 11,440 to 21,723 lines (cccc complexity 4,363 to 8,585 points), with 21 new kernel files (abstraction, agenda, bindings, context, coordinates, demand, forest, function-space, obligations, observations, positions, productions, required, retries, schemes, sections, separators, transfer, transport, uniform, validation, witness), about 5,000 new lines of tests, and a 328 MB report directory `docs/v2_reflective_search/` (`contracts.md` there describes the repairs it made; `protocol.md` is its running log). `make -C v2 test` passes (314 tests).

Its mandate, in Tim's words: first an audit (it wrote `docs/v2_integration_audit.md`; §4 lists three reproduced defects: A, exhausted memo entries survive a larger search bound; B, `fresh-kernel` shares mutable entry objects; C, sampled laws are unsafe as general normalizers), then "let's proceed to fix the outstanding errors, then correct the architectural limitations of the current kernel. We can proceed with X5 and X6 when ready..."

## What Tim now asks (the audit you contribute to)
What exactly did the agent do; what is worth keeping; what remains to be done; why did the code become so much larger; are the changes in line with the planning docs; are the changes mathematically principled, or patches to get long runs through? His suspicion: the agent kept fixing particular errors seen in long runs, i.e. the AI agent closing the loop by hand where the kernel should close it through reflection and self-reference. The spec: the library learns structure as data and general machinery uses it; the kernel holds DSL semantics and general induction only. Tim distrusts mechanisms tailored to the tasks that exposed a failure, special cases keyed on provenance or names, and hand-set thresholds; he counts added cccc points as a cost needing justification.

## Ground rules
- Read-only on /home/tlh24/lisploop: do not create, edit, move or delete anything there; no git command that changes state. `git diff HEAD -- PATH`, `git show HEAD:PATH` are fine.
- The Lisp source is authoritative; comments and reports are claims to check. Label what you report as **measured** (you ran it), **source** (you read the code), or **claimed** (a doc says so).
- Frozen copies: the working tree's `v2/` at /tmp/claude-1000/s/059147338321/scratchpad/work/v2 (with generated task files under gates/results/tasks), HEAD's at /tmp/claude-1000/s/059147338321/scratchpad/head/v2. Run SBCL probes against the frozen copies. Load with `(load ".../v2/load.lisp")`; package `lisploop2`. Write only under /tmp/claude-1000/s/059147338321/scratchpad/agents/core (create it). No command over about 10 minutes, at most 4 processes. Do not write elsewhere in /tmp and delete nothing.
- Cite `file:line` (working-tree line numbers) for every specific claim.

## Your task: the changes to the core search, `v2/synth.lisp` and `v2/task.lisp`
`git diff HEAD -- v2/synth.lisp` (4,054 to 4,625 lines; about 1,430 changed lines) and `git diff HEAD -- v2/task.lisp` (369 to 676 lines). Go through every hunk.

(a) **Classify each hunk** and give line counts per class:
 1. repairs of the three audit defects (A memo scope, B kernel isolation, C law grade and the evidence boundary);
 2. other contract repairs: name each, say whether the defect was real (is there a test that demonstrates it?), and whether it reads as something found in a long run (interrupted search, cutoff, stale cache, resume) or by reasoning;
 3. hooks, routes or dispatch for the new modules: which module, behind which switch and default;
 4. changes to the behaviour of the default search: acceptance, confirmation, rivals, the scheduler, budgets, reserve;
 5. refactors and renames without a change of behaviour;
 6. deletions.
(b) Every new `defvar` / `defparameter` / `defconstant` in the two files, with default and meaning; every constant whose value changed.
(c) `*route-names*`: how many routes at HEAD and now; what each new one is and which module serves it.
(d) **What in the default `solve-task` path changed.** From the source, would default search results or cell counts differ from HEAD, and why? (The coordinator is running the public gate on both copies to measure this; your job is the explanation. If you want a quick check, a handful of tasks through both copies is enough.)
(e) `solve-with-counterexamples` and the new keywords of `solve-task` (`:require-defined`, `:membership`, `:reuse`, `:retain` and others): their size, who calls them, whether they are needed by X5 or X6 or only by side experiments.
(f) Special cases keyed on provenance, origin, entry note, name or type that look like tailoring (the audit's §2 listed several at HEAD: `eval-one-root-coord` excluding `:found`/`:replay`, `positional-landmark-term-p`, `aggregate-functions` excluding `:reflected`, `omit-from-bank-p`): were these removed, kept, or multiplied? New budget fractions and thresholds (for example "the last quarter of the allowance", "up to one quarter of the budget", `*stop-on-search-defect*`): list them with where they come from.
(g) Complexity: HEAD's and the working tree's maximum cccc per function are both 25. Were functions split mechanically to stay under a cap? Which functions grew most? You can run `cccc FILE` (it prints JSON; see /home/tlh24/lisploop/measure_complexity.sh) on both versions.
(h) Your judgment for each class: which changes should be kept as they are (real repairs), which are the price of the new modules (and go if the module is parked), and which changed the default search without a measurement to justify it.

## Deliverable
Write full notes (the hunk-by-hunk classification) to /tmp/claude-1000/s/059147338321/scratchpad/agents/core/report.md. Your final message, which is all the coordinator sees, should be at most about 1,800 words: scope; the class table with line counts; the list of repairs with a verdict each; the list of hooks by module and switch; the default-path changes; answers to (b) through (h); what you could not verify.

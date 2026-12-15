# Plan conformance of weekend work

You are one of several auditors working in parallel on the repository /home/tlh24/lisploop ("lisploop": a Common Lisp program-synthesis kernel in `v2/`, run with SBCL). Do the task below yourself; do not spawn sub-agents.

## Situation
The owner (Tim) left a different AI agent (Codex) running over the weekend (12 Dec 08:40 PST to 14 Dec 02:49 PST, when it hit a spend cap mid-experiment and wrote no final report). Everything it did is uncommitted in the working tree on top of commit `2e896cd` (HEAD). The kernel `v2/*.lisp` went from 11,440 to 21,723 lines (cccc complexity 4,363 to 8,585 points), with 21 new kernel files (abstraction, agenda, bindings, context, coordinates, demand, forest, function-space, obligations, observations, positions, productions, required, retries, schemes, sections, separators, transfer, transport, uniform, validation, witness), about 5,000 new lines of tests, about 3,000 of gate scripts, and a 328 MB report directory `docs/v2_reflective_search/` (index `docs/v2_reflective_search.md` and `contents.md`; `protocol.md`, 444 KB, is its running log of designs and changes of plan). `make -C v2 test` passes (314 tests).

Its mandate, in Tim's words. First an audit (it wrote `docs/v2_integration_audit.md`). Then: "let's proceed to fix the outstanding errors, then correct the architectural limitations of the current kernel. We can proceed with X5 and X6 when ready. Note for both we may need to pull in other harder tasks. Arc-AGI-1 has been deferred for a while... It's also worth considering CEGIS... this can be an experiment." He also said UIP/DIP conflict learning is "mostly an example of a persistent/conserved structure that can be used to amortize and inform search; others have been found in the literature search, like Neo / equivalence modulo conflict... part of a general motif."

## What Tim now asks (the audit you contribute to)
What exactly did the agent do; what is worth keeping; what remains to be done; why did the code become so much larger; are the changes in line with the markdown planning docs ("there are many now"); are the changes mathematically principled, or patches to get long runs through? His suspicion: the agent kept fixing particular errors seen in long runs, i.e. the AI agent closing the loop by hand where the kernel should close it through reflection and self-reference. The spec the bloat is to be judged against, in his words: "to have the library learn structure, and to use this structure for search, propagation, and conditional hypothesis-space culling, chart alignment, etc (as is documented)". The kernel is meant to hold DSL semantics and general induction only; "if pattern then apply pattern" knowledge belongs in learned library data. Tim distrusts mechanisms tailored to the tasks that exposed a failure, accommodating tests, and results shown only on tasks written for the mechanism; he counts added cccc points as a cost needing justification.

## Ground rules
- Read-only on /home/tlh24/lisploop: do not create, edit, move or delete anything there; no git command that changes state. `git diff HEAD -- PATH`, `git show HEAD:PATH`, `git log` are fine.
- The Lisp source is authoritative. Comments, the README and the agent's reports are claims to check. Label what you report as **source** (you read the code), **doc** (a planning document says so), or **claimed** (the weekend agent's report says so).
- Frozen copies: working tree `v2/` at /tmp/claude-1000/s/059147338321/scratchpad/work/v2, HEAD's at /tmp/claude-1000/s/059147338321/scratchpad/head/v2. Write only under /tmp/claude-1000/s/059147338321/scratchpad/agents/plan (create it).
- Cite document sections and `file:line`.

## Your task: conformance of the weekend work to the planning documents
Read:
- `docs/plan_v2c.md` (296 KB): closely §5.2 to §5.6, §5.9, §6, §7.2, §7.4, §7.5, §10 (risks), §11.2, §11.3; the rest by headings.
- `docs/coarsening_physics_and_biology.md` §3 and §4 (the five-stage plan; the most recent statement of intent).
- `docs/topological_synthesis.md`, `docs/prompt4.md`, `docs/plan_v2_prompt.md`, `docs/LINEAGE.md`.
- `docs/v2_integration_audit.md` (§6 "Remaining work" and §7 acceptance criteria: the to-do list the agent was working from).
- Owner rulings: `v2/notes/rulings-2026-12-02.md`, `v2/notes/x4-gate-relaxed-2026-12-03.md`, and the HEAD `v2/README.md` (`git show HEAD:v2/README.md`), compared with the working-tree `v2/README.md`.
- The agent's account: `docs/v2_reflective_search.md`, `docs/v2_reflective_search/contents.md`, the headings and any "change of plan" passages of `protocol.md`, plus `compounding.md` and `depth-and-store.md`.

Questions:
(a) **The spec in the plans' own words** (short quotes with section numbers) for X5 (the agenda of §7.5 and the gate in §11.2), X6 (§5.4, §11.2), X8, and for how learned structure is meant to be used: in search, in propagation of requirements, in conditional culling of hypotheses, in chart alignment and coarsening, in the vocabulary. Also what the plans say the kernel should not contain.
(b) **Conformance table**: plan requirement; what was built (file and function: check that it exists in the code); conforms / partial / deviates / absent; a note. Include each numbered item of audit §6 (X5 items 1 to 6, X6 items 1 to 6, X8, the local topological policy) and the acceptance criteria of §7.
(c) **Gates.** Compare the gate text of X5 and X6 with what `v2/gates/x5*.lisp`, `x5*.py`, `x6*.lisp` actually test, and with what the README now states ("X6: Passes make x6. A learned map saves 30 bits, and map fusion survives fresh rows"; "X5: Runnable from primitives. Recovery, active coverage, time trend and return on learning are separate measurements"). Was a gate reworded, weakened or reinterpreted? By the plan's definition of kernel-found (no operator whitelist, no recursion schema, no trace-shaped rows, no hand-written entry), does "the function set of today's library recovered with zero hand-written entries" hold?
(d) **What was built that no plan asks for.** For each of the 21 new files: which document section, if any, motivates it. Their header comments cite sections (e.g. `separators.lisp` cites topological_synthesis and plan §6.2; `coordinates.lisp` cites topological_synthesis §5; the README's file table assigns each a plan section): check that each citation is real and apt, or a stretch.
(e) **What the plans ask for that is still absent.**
(f) **The README rewrite**: what did it remove or reword of the owner's rulings, the "Asked of you now" items (now retitled "Previous design questions"), status claims and measurement tables? Is anything now stated as passed or built that the repository does not show? Is information Tim relied on lost or only moved?
(g) Count the user-visible switches and options the new README documents, and say whether the plans' design has a place for them (the plan speaks of one refinement table and a scheduler; of knowledge as library data).
(h) Your overall judgment: in line with the plans, a defensible extension of them, or a different project grown beside them? Where specifically did it follow the letter of a gate and miss the intent, or the reverse?

## Deliverable
Write full notes to /tmp/claude-1000/s/059147338321/scratchpad/agents/plan/report.md. Your final message, which is all the coordinator sees, should be at most about 1,800 words: scope; the spec quotes (a) compactly; the conformance table (b); answers to (c) through (h); what you could not verify.

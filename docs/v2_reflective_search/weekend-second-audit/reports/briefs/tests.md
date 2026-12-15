# Audit new and changed tests

You are one of several auditors working in parallel on the repository /home/tlh24/lisploop ("lisploop": a Common Lisp program-synthesis kernel in `v2/`, run with SBCL). Do the task below yourself; do not spawn sub-agents.

## Situation
The owner (Tim) left a different AI agent (Codex) running over the weekend (12 Dec 08:40 PST to 14 Dec 02:49 PST, when it hit a spend cap mid-experiment and wrote no final report). Everything it did is uncommitted in the working tree on top of commit `2e896cd` (HEAD). The kernel `v2/*.lisp` went from 11,440 to 21,723 lines (cccc complexity 4,363 to 8,585 points), with 21 new kernel files (abstraction, agenda, bindings, context, coordinates, demand, forest, function-space, obligations, observations, positions, productions, required, retries, schemes, sections, separators, transfer, transport, uniform, validation, witness). The tests went from 123 tests / 42,478 checks to 314 tests / 140,073 checks; `make -C v2 test` passes in about 15 seconds.

Its mandate, in Tim's words: first an audit (it wrote `docs/v2_integration_audit.md`), then "let's proceed to fix the outstanding errors, then correct the architectural limitations of the current kernel. We can proceed with X5 and X6 when ready..."

## What Tim now asks (the audit you contribute to)
What exactly did the agent do; what is worth keeping; why did the code become so much larger; are the changes mathematically principled, or patches to get long runs through? His suspicion, from glancing at the agent's thought chain: it kept fixing particular errors seen in long runs, "perhaps a symptom of not catching and internalizing errors properly: yet another instance of the AI agent closing the loop, that the kernel should [close] through reflection and self-reference." Tim distrusts accommodating tests and results shown only on examples written for the mechanism. He has explicitly allowed removing tests "if they induce requirements not essential to the core mission". The audit the agent itself wrote warned of "a valid mechanism, followed by a narrower consumer and an accommodating test".

## Ground rules
- Read-only on /home/tlh24/lisploop: do not create, edit, move or delete anything there; no git command that changes state. `git diff HEAD -- PATH`, `git show HEAD:PATH` are fine.
- Frozen copies: the working tree's `v2/` at /tmp/claude-1000/s/059147338321/scratchpad/work/v2, HEAD's at /tmp/claude-1000/s/059147338321/scratchpad/head/v2. Run the tests from the frozen copy: `cd .../work/v2 && sbcl --noinform --script tests/run.lisp` (it prints seconds per test), output to your own directory. Write only under /tmp/claude-1000/s/059147338321/scratchpad/agents/tests (create it). No command over about 10 minutes, at most 4 processes. Do not write elsewhere in /tmp and delete nothing.
- Label what you report as **measured**, **source** or **claimed**. Cite `file:line`.

## Your task: the tests
New files: `v2/tests/discovery.lisp` (2,610 lines), `observations.lisp` (672), `demand.lisp` (523), `bindings.lisp` (460), `required.lisp` (364), `interface.lisp` (217), `productions.lisp` (153). Changed: `algebra.lisp` (+105), `kernel.lisp` (+221), `phase2.lisp` (+233), `x7.lisp` (+25), `codec.lisp` (+19), `audit.lisp`, `phase3.lisp`, `record.lisp`, `run.lisp`.

(a) **Inventory.** Per file: the number of tests, and a class for each test, from its name and a reading of its body (read at least 80 of the roughly 190 new tests in depth, spread over all files; classify the rest from name and a skim, and say which were skimmed):
 - **C**: a general contract that any correct implementation of the kernel must satisfy (isolation of kernels, accounting of cells, soundness of a refutation, determinism, a cutoff never reported as exhaustion);
 - **R**: a regression for one specific defect. Name the defect, and say whether it reads like something observed in a long run (resume, checkpoint, journal, cutoff, interrupted search, stale cache, changed definition) or found by reasoning;
 - **M**: pins the behaviour of one particular new mechanism on a hand-built example made for it (it would block removing or simplifying that mechanism);
 - **N**: pins a number (cells, counts, bits) that would move with any change to the search.
 A test can carry two letters. Give counts per class and per file.
(b) **What goes with what.** For each of the 21 new modules, which tests would have to be removed if that module were parked outside the kernel; and which tests are independent of all new modules (they test repairs to pre-existing code and should stay regardless).
(c) **Accommodating tests**: fixtures that encode the answer or are shaped so the mechanism cannot fail; assertions of only "work > 0" or "returns something"; tests whose expected value was evidently copied from the output. Give examples with file:line, and an estimate of how common this is.
(d) **Changes to pre-existing tests**: was any test weakened, deleted, or given a different expected value? List each changed expectation, before and after (`git diff HEAD -- v2/tests/`).
(e) **The R list in full** (this is the best evidence for or against Tim's hypothesis): one line per regression test: the defect, the module, how it was probably found, and whether it is the kind of failure the kernel's own record and reflection could in principle detect and learn from (a failed check, a stale memo, a refuted guard, a policy that cost more than it saved) or plain engineering (a process interrupted, a file half-written).
(f) Timing per file, and the ten slowest tests.
(g) Your judgment: what share of the new tests protects something essential, what share pins incidental behaviour of new machinery, and which few tests are the valuable ones to keep whatever else happens.

## Deliverable
Write the full inventory to /tmp/claude-1000/s/059147338321/scratchpad/agents/tests/report.md (a table with one row per test is ideal). Your final message, which is all the coordinator sees, should be at most about 1,800 words: scope and how much was read in depth; the count tables; (b) as a compact module-to-tests map with counts; (c) with examples; (d); (e) summarized with counts by kind and the 15 most telling items; (f); (g).

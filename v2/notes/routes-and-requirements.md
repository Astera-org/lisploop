# Routes and requirements: the decode, scan and index rows, fuzzing, and requirements as terms

*Implementation notes. This text was moved out of `v2/README.md` on 3 December 2026 and is
as it stood at commit `01e2eb3`. It is a record: its figures are of the dates it gives, and later
changes are not carried into it. The current state is in `../README.md`. Where this text says
"above" or "below", or names a section, it means the README of that commit; the list of notes
at the end of `../README.md` says which note each section went to.*

## The decode, scan and index rows

These three rows of the refinement table (§7.2) were built after the gates, because the sixteen specs can be solved without them. On the ladder none of them changes a verdict: without the decode row the ladder takes 1.3% less work, without the scan row 1.9% more, and without the index row exactly the same. `make rows` measures each on small tasks made for it, with the row and without it, and scores each program on 200 held-out inputs. The table was measured again on 2 December, after the decode row was changed, the operator `decode` removed and a constant that the row writes priced by its bits (see the audit section).

| Task | Row | With the row | Without it |
|:--|:--|:--|:--|
| add 7 to every element | decode | `(scan 0 (lambda (v0 v1) (+ v1 7)) x0)`, 1,907 cells | unsolved at 162 million cells |
| multiply by 5 | decode | `(* x0 5)`, 244 cells | 12,386 cells: `x0` added five times |
| add two sequences element by element | decode | the tabulate, 93,864 cells, reported as underdetermined | the same program and the same report, 90,692 cells |
| running sum | scan | `(scan 0 (lambda (v0 v1) (+ v1 v0)) x0)`, 1,479 cells | unsolved at 156 million cells |
| running maximum | scan | `(scan (try (at x0 0) 0) (lambda (v0 v1) (if (< v1 v0) v0 v1)) x0)`, 79,274 cells | unsolved at 326 million cells |
| differences of neighbours (a control: the answer is a tabulate) | scan | 17.5 million cells | 5.8 million cells |
| element at an index; reverse; rotate | index | the same program | the same program, with 53%, 9% and 3% more cells |

- **The decode row** takes a class that is near the target and reads the correction off the two columns: a constant offset, a constant scale, or a residual that is itself the column of a small class. It is what the plan's step 3 of §7.2 calls a constant offset or scale, with a first form of the general residual. Since 2 December it writes the corrected term with the operators of the search, at the size they have: `(+ m c)` for an integer, and `(tabulate (length m) (lambda (v0) (+ (at m v0) c)))` for a sequence, which is 7 nodes and the size of `c`, where there were 3. Until then it returned `(decode m c)`, in which one node added a constant, or a whole sequence, to every element. The audit counted that a shortcut and you agreed, and the operator itself was removed at your second ruling of that day. A constant that the row writes is priced by its bits (decision 18), so the 7 of this task counts 2 nodes. A term that the row proposes is held under the size-order rule, as before. On adding 7 the row proposes the tabulate of 9 nodes at 70 cells. The scan route then asks for a step, the row gives it `(+ v1 7)`, that step is accepted at 1,817 cells when every smaller one has been ruled out, and the scan of 7 nodes is the answer. What the row supplies there is the constant 7, which is not in scope.
- **The scan row** observes the accumulator as the previous output, so the step has an exact target on the positions after the first, and the start is whatever makes the first output right. Where the answer is not a scan, as in the control, the row costs its own search beside the others: 3.0 times the cells.
- **The index row** is the plan's `gather` row: `(at xs ?j)`, with the index sought among the classes already enumerated. As built it buys little: nothing on the ladder, to the cell, and on the three tasks made for it 3% and 9% of the cells on two, and 208 cells of 598 on the smallest. (The earlier table showed under 1% the other way. It was older than the early comparison and the audit fixes, and which of them changed this was not isolated.) A term found this way is found ahead of its size, so it is held under the size-order rule until every smaller term is ruled out, and by then the plain search has reached it too. This is the same result as for the inverse row below.

Every program in the table is right on all 200 held-out inputs. Adding two sequences is reported as not determined, with the row and without it, and that is the accurate report: in every given row the two sequences have one length, so the rows do not decide whether the answer takes its length from `x0` or from `x1`. When the row returned `(decode x0 x1)`, the task was reported as solved. Without the decode row, adding 7 has an answer that the search finds and may not accept: an element of 15 nodes that builds 7 out of ones, `(+ (+ 1 (at x0 v0)) (* (+ 1 1) (+ 1 (+ 1 1))))`, found through an inverse and so held under the size-order rule. When the enumeration ended, smaller terms had been ruled out up to 12 nodes of the 14 required.

## Fuzzing

`probe.lisp` is the general validator. It makes up rows from the domain that the given rows show (the range of the integers, the lengths of the sequences) and adds boundary values. It is rules 1 and 2 of the plan's §7.5: refute before promoting, and split ambiguities.

- A law found as a collision is evaluated on fresh rows. If both sides agree on all of them its grade rises from *observed* to *tested*; one disagreement refutes it and is kept as the counterexample.
- A solver found by reorientation is run on values wider than its table (gate X2).
- A program that a task returns is compared, on made-up rows, with each program of the same size that fits the same rows. If two differ, the task is reported as not determined by its rows.

Fuzzing cannot say that a program is right, since the kernel has no other source for the answer. It can only say that the rows do not decide between two programs, or that a claimed equality is false.

One limit was measured. The rows are made up one parameter at a time, so they break relations between parameters that every given row keeps, such as two sequences having one length, or an index lying inside its sequence. A program that has no value on such a row has not failed. That finding is therefore reported in a note and does not reject the program, unless `*require-defined*` is set. The plan's rule 4 of §7.5, which draws every argument from the outputs of small programs on one underlying row, is the remedy, and belongs to Stage C.

## Requirements are terms

Every problem has a requirement, which is a Boolean term with a hole (§5.6). It must come out true on every row once the hole is filled. There are two forms.

- **The solved form** is `(= ?h wanted)`: the hole is to equal a known column, which the term calls `wanted`. A problem of this form is checked by comparing columns.
- **Any other requirement is its parent's requirement with a construct put in the hole.** That is the pullback of §5.6, and it is one substitution. For the index row it reads `(= (at x0 ?j) wanted)`. For selection it reads `(= (gather x0 (where (length x0) (lambda (v0) ?keep))) wanted)`. For a fold it has two holes, `(= (fold ?init (lambda (v0 v1) ?step) x0) wanted)`: the start and the step are coupled, which is the constraint that a frame could not hold.

One function, `meets-requirement-p`, checks every requirement of the second form, by running the evaluator with a candidate in the hole. A hole under a binder is read at the value that the bound variable has there. The five host functions that used to stand for requirements are gone.

Every term that a route offers is also checked against the requirement it was offered for, by the same evaluator, before it can be held. Gate X3 prints how many offers were refused that way, and the count is zero.

What is still written by hand is the splitting. Where a construct splits a requirement into parts of the solved form (a tabulate into a length and an element, a tuple into its slots, a scan into its step), the route computes the wanted columns of the parts in host code. The plan allows that ("seeded by hand", §7.2), and each use is now checked, because the term put together from the parts is evaluated against the requirement that was split. Stating those laws as equalities of terms, so that the store could check them or find them, is not built.

The change cost little: the ladder takes 358 million cells where it took 361 million, with the same verdicts. Selection is checked through the evaluator now, so `filter` takes 242,211 cells where it took 63,625.

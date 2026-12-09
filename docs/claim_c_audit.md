# Claim (c), audited: what it can be tested for, and a plan

*8 December 2026. Kernel at commit `6ba9d40`, read from a snapshot (`git archive HEAD v2`); nothing
in `v2/` was changed. Defaults as they stand: `*use-size-order*` nil, `*use-determined*` t. Every
figure marked [measured] is printed by a script in `docs/claim_c_audit/` and its output is in
`docs/claim_c_audit/out/`. Cells are exact and repeat. Everything marked [proposal] is mine and
has not been run.*

This note answers the request to turn `docs/topological_synthesis.md` §4, claim (c), into
something that can be tested, and to say plainly where I think the claim is wrong. It also
reviews `docs/claim_c_reflection_plan.md`.

## 1. Verdict

Claim (c) says that reflection is one operation, a quotient over the record with a guard on base
values, and that five kinds of artifact fall out of it (§4.1 of that document). I ran six
measurements on the four public sets at HEAD. They support a narrower and, I think, cleaner
statement, and they refute parts of the claim as written.

| Question | Answer | Where |
|:--|:--|:--|
| Could determinization have been discovered by reflection? | **Its test, yes; its answer as a term, no.** One `dependency` call on the table of the operator, unnested, gives exactly the rows that `only-position` and `kept-positions` determine: 238 of 238 and 2,198 of 2,198. The kernel's search then fails to write the inverse as a term (an impostor, and nothing, at 20 million cells). So for sequence operators the solver has to be the table itself, read on the task's own rows. | §3.1 |
| Why is `laws.lisp` not wired in? | **Three measured reasons, none of them the guards.** Inside a space the classes already do its work at a thirtieth of the cost (README, X1). Across spaces its rules are not sound on the integers: of 181 recorded programs that the 25 rules of a size-3 book rewrite, 112 no longer give their own rows. And there is little for it to join: sound rewriting takes 238 distinct accepted programs to 235. | §3.2 |
| Is the ad-hoc guarding the cause? | **Of the laws, no. Of the lack of generality, partly.** The guards in `make-routes` are ad hoc in form, not in content: each one asks whether the fibre of a construct is empty, and determinization asks whether the same fibre is a single value. They could be one function. | §3.1, §4 |
| Is general graph anti-unification, with more compute, the junction? | **Not at level 1.** On hash-consed answers anti-unification is a group-by and takes seconds; what it finds on the kernel's own answers is the routes the kernel already has. Nor is search compute the junction: ten times the cells solves 15 of 122 unsolved LF250 tasks, 1 of 20 DreamCoder, 4 of 72 SyGuS. Matching that is truly hard sits at level 0, between positions with no key, and its headroom is not measured. | §3.3, §3.5 |
| Where is Amdahl's remainder? | **In two problems.** All cells, to one decimal place, are enumeration in the leaf route. By what the problem asks for: the element of a `tabulate` (30% to 48%), the `init` and `step` of a `fold`, which have no wanted column (28% to 32% on the list sets), and on 1D-ARC the step of a `scan` (54%). The root's own bank takes 0.5% to 17%. | §3.4 |
| What can the artifacts of §4.1 buy? | **Rows 1, 2 and 5, and the vocabulary, are bounded below one decade on these sets.** On LF250, DreamCoder and 1D-ARC, an oracle that knows the answer's routes saves at most 3.0 to 6.0 times on solved tasks, and an oracle that knows its operators saves 3.5 to 9.7 times (SyGuS's solved tasks are too small to read). Rows 3 and 4 are not bounded in this way, and have been measured only on tasks built for them. | §3.5, §4 |

The plan is in §6. Its first step changes no behaviour and is judged on points alone.

## 2. Instruments

All are overlays or readers. None edits `v2/`.

| File | What it measures |
|:--|:--|
| `exp_a_determinize.lisp` | Builds the table of `at`, and of `gather` under `where`, as `reorient` does for `+ - * /`; asks `dependency` which rows determine the unknown; compares with the kernel's hand-written functions; then poses the inverse and its guard to `solve-task`. |
| `exp_l_laws.lisp` | Collects a law book from one bank over three integers (64 rows, values -5 to 9, operators `+ - * / mod < = if try`), rewrites every sound program of the public records by its rules, lambdas included, and checks each rewritten program on its task's rows. |
| `au_census.py` | Anti-unifies pairs of sub-terms of recorded programs from different tasks. Compares the 24 best closed pieces with the 24 best patterns of up to three holes, learned on one group and scored on another. |
| `exp_p_ledger.lisp`, arm `ledger` | Solves every public task with `*record*` on and reads the two record spaces. Gives each step its own cells (its `spent` less that of the sub-steps it contains), then sums them by route, by whether the step's problem has a wanted column (`bits` is not `none`), and by `problem-kind`. For a solved task it marks the problems whose accepted term is a sub-term of the program, and sums the cells of their steps on the routes that led there: the cells **on the answer's path**. |
| the same, arm `scope` | Solves each recorded-sound task again with `*grammar*` cut to the operators of its recorded program. |
| the same, arm `budget` | Solves each recorded-unsolved task again at ten times the cells. |
| `prefix_rows.py` | Counts the tasks in which one row's input is a prefix or suffix of another's. |

With the record on, all 1,476 tasks spend the cells of the committed record exactly, every step
is placed, and no task has more than one root [measured: `p_ledger.txt`]. The whole ledger arm
takes 77 seconds in 24 processes.

Two terms used below. The **route oracle** is the ratio of a solved task's cells to the cells on
its answer's path: what a policy would save if it stepped only the routes that the answer came
by. The **scope oracle** is the ratio of recorded cells to the cells of the `scope` arm. Both
are ceilings for a learner, on solved tasks only.

## 3. Measurements

### 3.1 Determinization is `dependency` on the table of a construct

`reorient` finds the solvers of `+ - * /` in three moves: build the operator's table, ask
`dependency` whether the unknown is a function of the known arguments and the result, then
search for a term that computes it (`reorient.lisp`). The kernel determinizes the index and aligned selection by hand, with `only-position`,
`kept-positions` and two alignment functions (README, decision 21). I ran the first two moves
of `reorient` on those two constructs
[measured: `a_determinize.txt`].

| Construct, solved for | Table | Share determined | Rows where the mask of `dependency` equals the hand-written function |
|:--|:--|--:|--:|
| `c = (at k u)`, for `u` | 60 sequences, every index: 238 rows | 0.408 | 238 of 238 (`only-position`) |
| `c = (gather k (where (length k) keep))`, for `keep` at each position | 40 sequences, every increasing choice of positions, unnested over positions: 2,198 rows | 0.696 | 2,198 of 2,198 (`kept-positions`, every way) |

The third move fails. Posed as tasks, with the other rows of the table held out:

| Task | Rows given | Result at 20 million cells |
|:--|--:|:--|
| `u` from `(k, c)` on the determined rows | 12 | `(if (= c (at k 0)) 0 (- 1 (mod (* c c) (- 1 (length k)))))`, right on 50 of 85 other rows |
| the mask from `(k, c)` | 16 | not determined; the term held is right on 127 of 222 |
| `keep` from `(k, c, i)` on the determined rows | 24 | unsolved |
| the mask from `(k, c, i)` | 24 | unsolved |

Reading. Whether a hole is determined is a fact that the store can read off a table with one
call, for these constructs as for the arithmetic ones. The term that computes the hole,
`(at (where (length k) (lambda (i) (= (at k i) c))) 0)`, is outside what the routes compose: no
route poses a sequence sub-problem under `at`. For the mask of a selection no small term exists
at all. So a solver for a sequence operator cannot be a term. It can be the table: on the
task's own rows, list the candidate values of the hole, keep those that give the wanted value,
and group by row. That is what the two hand-written functions compute, each in its own way.

The same table gives the guards of `make-routes`. A row where no candidate gives the wanted
value has an empty fibre, and the construct cannot be the answer: that is `(find y s)` for the
index and `subsequence-p` for selection. A row with one candidate is determined. A row with
several has to be searched or paid for, which is the "lift as the reverse of projection" row of
`plan_v2c.md` §5.4.

One limit. For the index the candidates are the positions of the leaf, and the table costs the
length of the leaf. For a mask the candidates are 2^n, and my table was feasible only because n
was at most 5. `kept-positions` gets the same answer in n·m steps from the leftmost and the
rightmost alignment. That is propagation of an order constraint over candidate positions, which
is what experiment X9 of `plan_v2c.md` §11.2 proposed. It is not built (README).

### 3.2 The rules of `laws.lisp` are not sound on recorded terms

[measured: `l_laws.txt`]

| Book, to size | Laws kept | Rules | Programs rewritten, of 436 sound | Of those, no longer giving their task's rows | Distinct programs, before and after |
|--:|--:|--:|--:|--:|:--|
| 3 | 21 | 25 | 181 | 112 | 238 to 235 |
| 5 | 199 | 311 | 189 | 113 | 238 to 235 |
| 7 | 1,254 | 1,950 | 281 | 222 | 238 to 180 |

The size-3 book has `(try a b) -> a` among its 25 rules: on the probe rows the variable `a`
never faults, and in a recorded program the term in its place does. Every rewritten program
that I printed breaks by that rule, and all 97 that change on 1D-ARC break. I did not trace each
of the 112.

The size-7 book is worse in kind: it holds rules that are false on its own rows. One is
`(= a b) -> (< 0 0)`, though `a` and `b` are equal on 5 of the 64 rows; it rewrites
`(= v0 (+ 1 1))` to false. I did not trace how it arises. A likely path is that the book
normalizes each colliding term by the rules it already has (`follows-p`), and a rule such as
`(try a b) -> a`, true of the variables, is not true of the faulting terms that the matcher
puts in their place. If so it is a defect of the module and not only of my probe space. The
fall from 238 to 180 distinct programs at size 7 is such rules merging programs that differ.

What is sound is small. The merges at sizes 3 and 5 are three DreamCoder programs that differ
in the order of a sum. The other 60-odd sound rewrites turn `(+ x 1)` into `(+ 1 x)` and join
nothing.

Reading. A collision in a bank is a fact about the rows of that bank. `laws.lisp` turns it into
a rule over all terms, and that step is sound only where the space is exhaustive, as on GF(3),
where `certify-equation` can check it. The public sets live on the integers, where no space is
exhaustive. Inside one space the rule is not needed, because the bank already merges the two
terms by evaluating them, at 0.016 s against 0.52 s for matching (README, X1). So the module
has no place to act: where it is sound it is redundant, and where it would add something it is
not sound. The guards of `make-routes` have no part in this.

This also bears on a step of `claim_c_reflection_plan.md` (Phase 3: canonicalize the answers
of the record before comparing them). On these records it would join 3 programs of 238 if done
soundly.

Caution. My probe space had no faulting cells and 64 rows. A space with faults among the
values of its variables would not yield `(try a b) -> a`, and might then yield none of the
false rules. I did not try to repair the book, so "not sound" is shown for the book as it is
collected today on a sampled integer space, and no further.

### 3.3 Anti-unification of the answers finds the routes

[measured: `u_au_census.txt`] The 24 best patterns, learned on one group of recorded programs
and matched on another. "Occurs" is the share of the other group's programs in which some
pattern occurs. "Saves" is the share of their operators that calls to the patterns would
replace.

| Learned on, scored on | Closed pieces: occurs / saves | Up to three holes: occurs / saves |
|:--|--:|--:|
| LF250, even places to odd | 34% / 7.4% | 81% / 28.6% |
| DreamCoder, even places to odd | 37% / 12.7% | 60% / 34.6% |
| LF250 to DreamCoder | 8% / 3.8% | 60% / 31.7% |
| DreamCoder to LF250 | 24% / 5.8% | 66% / 21.1% |
| LF250 and DreamCoder to 1D-ARC | 3% / 0.5% | 80% / 15.5% |
| LF250 and DreamCoder to SyGuS | 18% / 4.6% | 100% / 57.5% |

(Within SyGuS and within 1D-ARC both columns are near 70%: 34 programs of 9 kinds, and 118 of
20.)

Two readings, and the second matters more.

*Holes carry across sets and closed pieces do not.* This agrees with
`docs/reflection_datasets.md`, where closed macros gained on 1D-ARC and lost on LF250 and
DreamCoder.

*The patterns with holes are the routes.* The first ten learned on LF250 are
`(tabulate ?0 (lambda (at x0 ?1)))`, `(gather x0 (where (length x0) (lambda ?0)))`,
`(tabulate (+ (length x0) ?0) (lambda (at x0 ?1)))`, `(at x0 (+ ?0 ?1))`, and variants of these.
The answers were built by the routes, so what they share at the top is the routes, and below
that the few terms that fill the routes' holes. `docs/reflection_audit_old.md` (its experiment 4)
found the same on 48 answers. And §3.4 shows that the search does not pay for those operators:
the construct routes cost no cells that show at one decimal place. The 21% to 35% is a saving
in description length. It is not a saving in search.

So row 1 of §4.1, read as "anti-unify the winning programs and get new constructs", is circular
on the kernel's own answers. What the answers do hold, and the routes do not, is which terms
fill which hole under which construct. That is the lower cut that `reflection_audit_old.md`
called readings.

### 3.4 Where the cells go

[measured: `p_ledger.txt`] Every task of the four sets, default search.

| | LF250 | DreamCoder | SyGuS | 1D-ARC |
|:--|--:|--:|--:|--:|
| Cells, millions | 6,984 | 1,561 | 1,449 | 16,207 |
| Share spent on tasks that end unsolved | 87.5% | 61.0% | 99.4% | 91.2% |
| Leaf route, problems with a wanted column | 69.7% | 65.9% | 72.3% | 92.2% |
| Leaf route, problems with none | 30.3% | 34.1% | 27.7% | 7.8% |
| Every other route together | 0.0% | 0.0% | 0.0% | 0.0% |

The same cells by what the problem asks for (the names of its holes, from `problem-kind`):

| Problem | LF250 | DreamCoder | SyGuS | 1D-ARC |
|:--|--:|--:|--:|--:|
| `?e`, the element under a `tabulate` | 39.3% | 29.9% | 47.6% | 35.1% |
| `?init` and `?step` of a `fold`, pulled back, no wanted column | 28.1% | 31.6% | 27.6% | 7.8% |
| `?step` of a `scan` | 11.3% | 8.3% | 2.7% | 53.8% |
| `?j`, an index | 7.8% | 11.6% | 0.9% | 2.7% |
| `?keep`, with a wanted column and without | 9.6% | 7.6% | 3.6% | 0.0% |
| `?h`, the root | 3.7% | 10.5% | 16.6% | 0.5% |

The routes have done what they were written to do: the cost is no longer at the root. It has
moved to scalar problems on the unnested space, where a term over the index and the leaves is
enumerated, and to the fold, which is posed with no guard and no wanted column and takes a
third of the list sets' cells. A fold is the route of the root's answer in 4 of 168 sound
DreamCoder tasks and in none of 116 on LF250, where it occurs under a `tabulate`.

One figure here disagrees with `docs/multistep_reach.md` §4, which gives 14% to 17% of cells to
"banks that have a wanted column" on LF250 and DreamCoder. I count by the problem of the step,
at HEAD, after determinization joined the kernel; that table counts by bank and was made before.
The fold agrees: 28% to 32% here, 29% to 31% there. I have not reconciled the rest.

### 3.5 Three ceilings

[measured: `p_ledger.txt`, `s_scope.txt`, `b_budget10.txt`]

| | LF250 | DreamCoder | SyGuS | 1D-ARC |
|:--|--:|--:|--:|--:|
| Sound tasks in the record | 116 | 168 | 34 | 118 |
| Their cells on the answer's path | 33.7% | 26.7% | 5.8% | 16.7% |
| **Route oracle**: saves at most | 2.97x | 3.74x | 17.2x | 5.99x |
| Operators in the grammar, of 17, under the scope oracle (mean) | 4.3 | 3.2 | 3.8 | 5.1 |
| **Scope oracle**: cells saved | 5.31x | 9.67x | 0.93x | 3.54x |
| the same, median task | 3.17x | 1.43x | 1.27x | 3.39x |
| Still sound under the scope oracle | 115 of 115 | 168 | 32 | 116 |
| Unsolved tasks in the record | 122 | 20 | 72 | 738 |
| **Ten times the cells**: now sound / impostors | 15 / 3 | 1 / 0 | 4 / 0 | not run |

SyGuS's 34 sound tasks cost 3.6 million cells in all, so its two oracle figures say little.
The scope arm leaves out LF250 `c003`: with `*grammar*` cut to `(+ at tabulate)` its search
overflows the control stack. I did not find why. It is a defect of the kernel under a narrow
grammar, and a learner that narrows scope will meet it.

Reading. `docs/datasets.md` §2.1 found that ten times the cells buys less than one more function
of depth. Here it buys 12% of LF250's unsolved tasks, 5% of DreamCoder's, 6% of SyGuS's. The two
oracles are each worth less than that decade on solved tasks, and a learner gets a part of an
oracle. They do not multiply cleanly either: both remove enumeration from the same banks. So a
perfect policy over routes together with a perfect policy over scope is worth roughly a decade,
which on LF250 is some 15 tasks of 122.

### 3.6 What these do not show

- The oracles are measured on tasks the search already solves. What an unsolved task lacks is
  not known from them.
- Everything is with no library in scope and 8 or 10 rows. With the 51 in scope the scope
  oracle is 105 times (`docs/datasets.md` §2.4), so scope is a larger matter there.
- The path is inferred: the record does not say which route gave a problem its answer. I take
  the routes whose steps contain a step of a child on the path, and the leaf route for a problem
  with no such child. Taking the leaf route where another route gave the answer makes the path larger and the
  oracle smaller. I did not bound the error the other way.
- `au_census.py` works on printed programs and its learner is plain: 24 patterns by count times
  size, no search over which to keep.

## 4. Reading: one operation, on three tables

The persistent idea of the trail is that the kernel should reflect by the operation it already
computes with: partition rows by what they share. `plan_v2c.md` §5.4 states it for terms (stack
k terms as k rows; constant columns are the pattern, varying columns the parameters). The
measurements say the same two store calls, `group-rows` and `dependency`, are enough for each
thing claim (c) lists, and that what differs is the table they are pointed at.

| Table | Rows | The call | What comes out | In the kernel today |
|:--|:--|:--|:--|:--|
| **Of a construct** (level 0) | a row of the task, or of probes, with one candidate value of the hole | `dependency` of the candidate on the leaves and the result; `group-rows` by row | empty fibre: the guard. One value: a wanted column for the hole. Several: a choice to search or pay for | `reorient` for `+ - * /` and library functions with a small inverse; by hand for index and selection; by hand as guards in `make-routes` |
| **Of answers** (level 1) | a sub-term of an accepted program, one column for each position of the shared spine | `group-rows` on the constant columns | at the top, constructs; at the bottom, the terms that fill a construct's holes | not in the kernel; about 40 lines in a scratch copy (README); `au_census.py` here, in Python |
| **Of the search** (level 1, about level 0) | a problem, or a step | `tally`, which is `group-rows` and `collect` | cost and yield of each route and each operator, by what the problem asks for | `route-calibration`, `construct-table`, `names-used`; no search reads them |

This is claim (c) with one thing removed: the separate "synthesized guard". §4.1 gives each
artifact a guard of its own kind (a witness flag such as `:subseq` or `:same-len`, a word cell,
a colour signature). I think that is the unprincipled part, and the trail agrees. Each
experiment that wrote such flags by hand was later called smuggling, and each needed a new flag
for the next set. On the first table the guard is not synthesized. It is the count of the
fibre, computed by the same call that determinizes.

A regularity in the trail supports stating it this strongly. I list every reflective mechanism
that was measured against a control, by what it gave the search.

| Mechanism | Gave the search | Gain measured | Loss measured |
|:--|:--|:--|:--|
| 24 learned pieces in scope (`datasets.md` §2.3, §4.1) | more operators in every bank | hidden library: 63 to 86 sound | X4: 297 to 284 sound, 1,815M to 2,787M cells |
| Accumulated library (`datasets.md` §5) | more operators | | LF250: 92 to 56 sound. DreamCoder: 150 to 122 |
| Readings as a side problem (`reflection_audit_old.md`) | more problems, each with fewer leaves | library-61: 48 to 53 sound, 978M to 549M cells | X4: +12% to +28% cells, 297 to 292 sound, impostors 2 to 5 |
| Law route (`datasets.md` §4.2) | a second bank | | sum of two parts: 6 to 2 of 80; the pair: the same 78, 8% more cells |
| Wake-up store over merged words (`multistep_reach.md` §9) | an order within a bank | leaf route alone: 0.52 to 0.89 of its cells | public sets, default search: 0.1% to 4.0% more cells, nothing saved |
| Determinization (README, decision 21 and its measurement) | a wanted column | 2,684 tasks: 1,249 to 1,274 sound, impostors 91 to 85, 2.8% fewer cells | X4: no verdict changes, 0.8% more cells. Library-61: 51 to 49 sound |
| Projection route (README, decision 3) | a problem on fewer columns, posed only when `dependency` holds | in the default search | I found no ablation |

Whatever added candidates to a bank, or problems to the agenda, without a test, won on the set
it was made for and lost on the control, by up to 54% of the cells and by tasks. The one
mechanism that gave a wanted column and was measured both ways moved the control by 0.8% and
gained over all sets; it did lose two tasks on library-61, where a row leaves the index open and
the answer is confirmed twice (README). That is one case, not a law. It is still the only
pattern in the trail that separates what held from what did not, and it suggests the rule I
would adopt for further work on claim (c):

> **Reflection may propose a construct to pull the requirement back through. It may enter a
> search only when `dependency`, on the task's own rows, says the pull-back is determined.**

Such an artifact costs one table for each proposal and problem, a cost known before it runs, and
it adds no candidate to any bank. The cost that grows is the number of proposals, and that is
counted in cells like the rest. It is also a rule that can be checked in code review, unlike "do
not smuggle".

### 4.1 Where I think claim (c) is wrong

1. **Row 1 is circular as stated** (§3.3). Anti-unifying the kernel's answers returns the
   kernel's routes. The useful residue is the lower cut, and it has to pass the rule above.
2. **The rows are not of one size.** Scope policy (row 2), conflict motifs (row 5) and the
   vocabulary of §4.2 all reduce the branching inside leaf banks. Their joint ceiling on the
   public sets is about a decade (§3.5), and the measured mechanisms get 0.5 to 0.9 of the leaf
   route (`multistep_reach.md`). Charts and endomaps (rows 3 and 4) change what is enumerated.
   A decade of cells solves 5% to 12% of the unsolved tasks (§3.5), so whatever the rest need,
   it is not less branching alone.
3. **§4.2 and §4.3 are already refuted** for the kernel by `multistep_reach.md` §9: experiment
   C2 gave every arm the answer's depth, and the store that does without it ties the one-step
   arm.
4. **"More compute on graph isomorphism" is aimed at the wrong level.** Level 1 is cheap and
   nearly exhausted on these records (§3.2: 3 programs differ by spelling; §3.3: seconds). The
   matching that is not cheap is between positions of a target and positions of a leaf when no
   term gives the key. That is level 0, it is the map search of `plan_v2c.md` §5.9, and it is
   where I would spend a budget for refinement and backtracking, after a census (§6, step 5).

## 5. On `claim_c_reflection_plan.md`

| Part of that plan | I would | Why |
|:--|:--|:--|
| The audit of §4.1's rows: none was produced end to end | keep | It is right, and §3.3 adds a reason for row 1. |
| The anti-smuggling rules | keep, and add the rule of §4 | The rule of §4 is the one that can be checked mechanically. |
| Record enrichment: `path`, `reason` (Phase 1, item 1) | keep `reason`; derive `path`; drop `sig` | The path is `construct` re-indexed along `parent`, so it needs no column. §3.6 shows one more column is needed that the plan lacks: the route that gave the answer. `sig` is a 32-bit mask of input-output relation flags and word invariants chosen by hand, the guard language again. |
| Acceptance changes: amortized `fit-size`, strict conditionals only, two-mode correction bits (Phase 1, items 2 and 3) | take out of this plan | They reopen a ruling that is on hold, and none of them is reflection. They should be judged alone, against the impostor counts. |
| Table-driven `make-routes` with learned skeletons (Phase 2) | keep the table, drop the learning | §3.3: the skeletons learned are the routes; §3.4: routes cost nothing to try. The gain is in points, not in search. |
| Extended `reorient` for prefix and concatenation quotients | defer | It is a particular table. It should come out of step 1 below or not at all. |
| Canonicalize answers by laws (Phase 3) | drop | §3.2. |
| Multi-step reach (Phase 4, item 1) | drop | `multistep_reach.md` §9. |
| Six synthetic generators, one per artifact | replace | A generator written for a mechanism cannot refute it. §6 names the sets and their roles. |
| +230 to +265 points | replace by a gate per step | No step below is given points before its ceiling is measured. |

A note on work in flight. While I was measuring, `docs/claim_c_phase1/` appeared: an overlay of
903 lines for Phase 1 of that plan, from another session. It redefines `offer`, `leaf-route`,
`index-route`, `tabulate-route`, `solve-task` and `correction-bits`. I have not run or reviewed
it. Two things in it meet this note: its `reason` column is the one I ask for in step 0, and
its acceptance changes are the ones I would take out.

## 6. Plan

Rules for every step.

1. An overlay first, on a snapshot; a change to `v2/` only after its gate, with points reported.
2. A floor, a ceiling and a control, named before the run. The control is X4 (339 held-out
   tasks: 297 sound, 3 impostors, 1,642M cells), on which a mechanism must not lose.
3. Whatever is learned is learned on other families than those it is scored on, and the
   learner's cells are counted.
4. Impostors beside every gain.
5. A step meant to be mechanical leaves the four public records without a difference
   (`make -C v2 public`), and the bootstrap byte-compare unchanged.
6. The rule of §4.

**Step 0. Three columns in the record** [proposal]. A step's own cells; the route that gave a
problem its answer; why a problem was closed. With them the ledger of §3.4 and the path of §3.5
are `tally` over the record and need no inference, and the overlay of §2 becomes a fourth reader
in `reflect.lisp`. Gate: rule 5, and `p_ledger.txt` reproduced by the reader. This is the
only step I would take without a further experiment.

**Step 1. The fibre of a construct, as one function** [proposal].

- 1a, census, no kernel change. For each of the 51 library functions and each argument, the
  share of its table that `dependency` determines, beside whether `library-solvers` finds a
  term. The arguments that are determined with no term are what a solver by table would add.
  No ceiling is known for this; the census is what gives one.
- 1b, mechanical. In an overlay, `determined-problem` for the index takes its wanted column
  from a general function: candidates from `explode`, the construct evaluated on them, the
  matches grouped by row. The guard of the index route is the same function's count. Gate: rule
  5. Judged on points: if the general function costs more than `only-position` and the guard it
  replaces, it stays a reading of the code and is not merged.
- 1c, new behaviour. The same function on the arguments 1a found. Sets: X4, library-61 (49
  sound, 4 impostors at 50M), the hidden library (floor 63 and 61, true macros 100 and 117).
  Gate: no fewer sound, no more impostors, fewer cells, on all three.
- 1d, selection. Express `kept-positions` as propagation of an order constraint over candidate
  positions, the first piece of X9. Gate: rule 5. This is the piece that decides whether
  selection, `where`, and the recurrences of `reflection.md` (experiment 3A) are one mechanism
  or stay four.

**Step 2. One table for the choices inside a bank** [proposal]. From the record of other
families, by what a problem asks for: the order of its routes, and the operators its bank tries
first, with the full grammar as the fallback. `route-calibration` and `names-used` already
compute both; this gives them a reader. Ceiling: §3.5. Floor: the records. Gate: on held-out
families of LF250 and DreamCoder, at least 2 times fewer cells on the tasks sound both ways, no
sound task lost after the fallback, impostors not up; rule 2 on X4. Stop rule: under 1.3 times,
no further work on rows 2 and 5 or on the vocabulary.
A number for each route alone gave 302 sound and 17% fewer cells on X4 and nothing on
library-61 (`reflection_audit_old.md`), so I expect the scope half to carry this.

**Step 3. Readings, admitted by `dependency`** [proposal]. The lower cut of §3.3, by what the
problem asks for, from other families. At a problem with a wanted column the readings are
evaluated as columns, with no bank made, and the projection route's own test is asked of them:
do one or two of them, with the leaves, determine the wanted column in fewer groups than rows?
Only then is the projected problem posed. This is the context route of
`reflection_audit_old.md` with the rule of §4 put in front of it. Floor and ceiling: library-61,
49 and 53. Gate: at least 52 there with fewer cells; rule 2 on X4, where the ungated version
cost 12% to 28%; more sound tasks on held-out families of the public sets than step 2 alone.
This is the step that tests claim (c) proper: an artifact taken from the record, by a quotient,
entering a new search under a test on base values.

**Step 4. The fold** [a decision, see §7]. 28% to 32% of the list sets' cells go to a problem
with no wanted column that is the answer's route at the root in 4 tasks of 284. Ordering it last could
recover at most its share, which is 1.4 times. The other way is a wanted column for the step from
rows of which one is a prefix of another (`plan_v2c.md` §7.3, case 4). Such rows exist in 85 of
215 DreamCoder tasks, 16 of 250 LF250, 1 of 109 SyGuS and none of 1D-ARC [measured:
`prefix_rows.txt`], so it would be a result on DreamCoder alone.

**Step 5. Matching positions with no key** [proposal, census first]. 1D-ARC has 738 unsolved
tasks and spends 54% of its cells on the step of a `scan`. Before any code: for each unsolved
task, does a map from output positions to input positions exist on every row under each of a
few constraint classes (equal, shifted, increasing, reflected within a run), and on how many
rows is it unique? That is the table of step 1 with positions of a second leaf as candidates.
Only a census that finds determined maps on unsolved tasks justifies refinement and
backtracking.

Not in the plan: the rule book of `laws.lisp` in any search or over the record; multi-step
reach; closed macros as operators; a generator per artifact; acceptance changes.

### 6.1 Sets and their roles

| Set | Role | Why |
|:--|:--|:--|
| LF250, DreamCoder | the test, by held-out family | hand-built families; 122 and 20 unsolved; closed pieces fail and holes carry (§3.3) |
| X4 | control | random compositions: nothing to learn (`datasets.md` §2.2), so a gain there is suspect and a loss is a fault |
| Hidden library; ladder of factorization | known ceilings for depth and for the product | `datasets.md` §4 |
| Symmetry panel | step 1d only | built for recurrences |
| 1D-ARC | step 5 | position correspondence is the whole task |
| SyGuS | report only | 34 sound tasks at 3.6M cells: no oracle can be read from it |
| Omniglot | not a test of reflection | its gain came from the geometry of the strokes, with nothing learned between tasks (`reflection_datasets.md`), as suspected |

The synthetic rungs of `topological_synthesis.md` §6.3 are each built around one mechanism. I
would build one only after the matching step passes on the public sets, and then as a ceiling.

## 7. Decisions that are not mine

1. Whether step 0 goes into the kernel now. It adds three columns to the record and nothing to
   the search.
2. Whether the fold may be touched. A note of mine from an earlier session says the banks with
   no wanted column are deferred. §3.4 is new data on it.
3. Whether `laws.lisp` (108 points, read by gate X1 only) stays. §3.2 says it has no sound use
   on the integers. X1 is a gate of the store's classes on GF(3) and still passes with it.
4. Whether the acceptance changes of the Phase 1 overlay are judged apart from reflection.
5. Whether the overflow on `c003` under a narrow grammar is looked at before step 2, which will
   narrow grammars.

## 8. Reproduction

```
make -C v2 public-tasks                        # the task files, if absent
docs/claim_c_audit/run.sh                      # a l u ledger scope: about three minutes
docs/claim_c_audit/run.sh budget10             # the unsolved list and string tasks at ten times the cells: about eight minutes in 12 processes
python3 docs/claim_c_audit/prefix_rows.py v2/gates/results/tasks/public
```

`run.sh` snapshots `v2/` at HEAD into a temporary directory and loads the kernel from there.
Outputs: `out/a_determinize.txt`, `out/l_laws.txt`, `out/u_au_census.txt`, `out/p_ledger.txt`,
`out/s_scope.txt`, `out/b_budget10.txt`, `out/prefix_rows.txt`, and the per-task lines they were
made from.

## 9. Revisited: what holds, what is overstated, and cross-references to `v2/` and `hof`

*9 December 2026. Second-pass reading of [§1](#1-verdict)–[§7](#7-decisions-that-are-not-mine) against `v2/` and the parallel Phase 1 / Phase 2 overlays (`docs/claim_c_phase1/`, `docs/claim_c_phase2/` on branch `hof`).*

### 9.1 Determinization and "the unbuilt X9"

Re-reading [§3.1](#31-determinization-is-dependency-on-the-table-of-a-construct):

- **Why a per-task fiber table is better than a synthesized term, not a fallback.** Neither `only-position` nor `kept-positions` (`v2/synth.lisp:1597, 1693`) ever appears in an emitted program; both run at search time to supply a `:target` column to `determined-problem` (`v2/synth.lisp:1610`). `reorient.lisp` needed a closed-form DSL term only because `try-inverses` (`v2/synth.lisp:864`) operates over unbounded `:int` domains where candidates cannot be listed per row. Over finite container positions (`0..n-1`), evaluating candidates on the task's own rows via `explode` and `dependency` (`v2/store.lisp:48, 100`) is `:observed`-exact, adds no candidates to any bank, avoids probe-boundary unsoundness, and unifies route guards (`|fiber| = 0`) with determinization (`|fiber| = 1`).
- **Why `solve-task` missed the inverse of `at` vs. selection.** The two failures in `exp_a_determinize.lisp` have different causes:
  1. *Indexing (`c = (at k u)`):* An exact 11-node DSL inverse—`(at (where (length k) (lambda (i) (= (at k i) c))) 0)`—and an 11-node uniqueness guard—`(= 1 (length (where ...)))`—do exist. The modulo impostor returned in `out/a_determinize.txt` is an artifact of feeding `solve-task` only 12 of the 97 determined rows with `*use-size-order*` off. The structural reason `v2/` misses the true `:int` term is two-layered: bottom-up `bank` enumeration (`v2/store.lisp:592`) deliberately excludes `lambda` binders so every class has a concrete column on one fixed space, while top-down `make-routes` (`v2/synth.lisp:2079–2134`) pins `index-route` to an existing sequence leaf `(at xs ?j)` (since `(at ?seq ?j) = u` with both holes open leaves `?seq` unconstrained) and restricts `aggregate-route` to `(NAME (tabulate ...))` rather than `(NAME (where ...))`. Posed instead for the fiber `(:seq :int)` (`(k, c) -> #(u)`), `where-route` (`v2/synth.lisp:1664, 2105`) activates immediately and finds `(where (length k) (lambda (v0) (= (at k v0) c)))` in ~1,000 cells.
  2. *Downstream bootstrap consequence in `claim_c_phase2`:* Leaving `(at (where ...) 0)` uncomposable when `*library* = '()` creates a real gap for cross-task landmark discovery. In `docs/claim_c_phase2/test-phase2.lisp:42–50`, the 1D-ARC interval-fill test (`p2-fill`) had to manually seed `(try (at (where (length xs) (lambda (j) (< 0 (at xs j)))) 0) (length xs))` into `*chart-readings*`, because unseeded `make-routes` still cannot synthesize `first-nonzero` (`L`) or `last-nonzero` (`R`) as winning ASTs for Phase 3 to harvest.
  3. *Selection (`kept-positions`) and X9:* For subsequence selection, no small closed-form scalar term exists in the base grammar, so the audit is right there. However, pointing to "the unbuilt X9" makes selection sound dependent on general 1-WL color refinement and backtracking (`docs/plan_v2c.md` §5.9, §11.2). Because `<` over output positions is a 1-D chain (treewidth 1), 2-pass interval arc consistency over $D_p = \{j \mid k[j] = c[p]\}$ (one forward pass tightening lower bounds, one backward pass tightening upper bounds) is globally exact in $O(n + m)$ with zero backtracking—and is mathematically identical to `leftmost-alignment` and `rightmost-alignment` ([§6](#6-plan), Step 1d).

### 9.2 How `laws.lisp` poisons itself at size 7

The verdict of [§3.2](#32-the-rules-of-lawslisp-are-not-sound-on-recorded-terms) on `laws.lisp` holds, and the size-7 failure noted there as untraced (`(= a b) -> (< 0 0)`) follows directly from `collect-laws` and `follows-p` (`v2/laws.lisp:188–228`):

1. On the 64 non-faulting integer probe rows, `(try a b)` collides with `a` at size 3, recording `(try x y) -> x`. In call-by-value with partial operators (`/`, `mod`, `at`) and non-strict `try`, variables range over *values*, so substituting faulting expressions into `x` is unsound (`match-pattern`, `v2/laws.lisp:106`).
2. At size 5, `(try (/ 0 a) 0)` evaluates to `0` on *every* integer `a` (both `a = 0`, where `0/0` faults and `try` yields `0`, and `a != 0`). When `(try (/ 0 a) 0)` collides with `0`, `follows-p` normalizes both sides using existing rules *before* storing the new law: `(try x y) -> x` strips `try`, recording the **false rule `(/ 0 a) -> 0`**, which cascades through `(- a b)` at size 7 into `(= a b) -> (< 0 0)`.
3. Adding static `:fault` rows to independent probe variables `a, b` would not fully repair this, because compound expressions like `(/ 0 (- a b))` fault *conditionally* on correlations (`a = b`). Keeping `laws.lisp` out of integer search and dropping Phase 3 law-canonicalization (`238 -> 235` sound merges) is right; note that this applies to syntactic `laws.lisp`, not `law.lisp`'s within-task conservation route.

### 9.3 Anti-unification: outer route wrappers vs. inner leaf-bank cuts

Re-reading [§3.3](#33-anti-unification-of-the-answers-finds-the-routes):

- **What holds:** Ranking AST anti-unifications across `make-routes` winners by `frequency * (ops - 1)` (`au_census.py:85`) inevitably floats outer `tabulate` and `gather`/`where` skeletons to the top, and turning those outer wrappers into routes saves `0.0%` of search cells because `make-routes` already poses them essentially for free ([§3.4](#34-where-the-cells-go)). Likewise, `10x` raw search compute rescuing only `5%–12%` of unsolved tasks ([§3.5](#35-three-ceilings)) confirms the $O(b^d)$ wall, and shifts hard matching from Level-1 ASTs to Level-0 position correspondences ([§4.1](#41-where-i-think-claim-c-is-wrong), item 4).
- **Where [§3.3](#33-anti-unification-of-the-answers-finds-the-routes) is too pessimistic:**
  1. *Outer wrappers vs. inner subterms:* In patterns like `(tabulate ?0 (lambda (at x0 (+ v0 ?1))))` (`out/u_au_census.txt:18, 26`), the outer `tabulate` was posed by a route, **but `(at x0 (+ v0 ?1))` and `(- (length x0) ?0)` were enumerated inside `?e`'s leaf bank (`30%–48%` of all cells)**. Contracting 3–4 nodes *inside* `?e` cuts bank depth $d \to d - \Delta d$—an exponential $b^{\Delta d}$ saving when gated as a chart/reading ([§6](#6-plan), Step 3), not merely a 21%–35% description-length saving.
  2. *Pass-0 survivor bias:* `au_census.py` only sees programs solved *without* a library in pass 0 (mean `4.2–6.0` operators; `1D-ARC`'s 118 solutions are 20 tiny templates). Multi-pass curriculum abstractions (`min` $\to$ `zip_min` $\to$ `fold-seq`, `140x` in `v2/README.md:357`) only emerge across passes once shallower building blocks enter scope.

### 9.4 Amdahl's sinks, a missing `scan` fiber guard, and the scope of §4's rule

Re-reading [§3.4](#34-where-the-cells-go), [§3.5](#35-three-ceilings), and [§4](#4-reading-one-operation-on-three-tables):

- **An immediate corollary of [§3.4](#34-where-the-cells-go) + [§4](#4-reading-one-operation-on-three-tables) on `1D-ARC`'s `53.8%` `scan` sink:** `scan-route` (`v2/synth.lisp:1734–1764, 2088`) guards only on `(= (length y) (length s))`—true on nearly all 900 `1D-ARC` tasks—and never checks `dependency(target, all_step_leaves) = 1` on `:later-positions` before enumerating `?step`. On any zero-padded `1D-ARC` row where two positions share `(acc = out[i-1], x = xs[i])` on the same row `xs` yet have different `out[i]` (e.g. a translated or filled object), **no deterministic `scan` step of any size can exist** (its fiber is provably empty in $O(\text{pixels})$), yet `v2/` (and `hof`) currently enumerates `?step`'s bank to budget exhaustion (`8.7B` cells).
- **Reading the rule of [§4](#4-reading-one-operation-on-three-tables) without over-pruning:** Requiring `dependency` to hold before a pulled-back problem enters search (which `hof`'s Phase 2 `chart-route`, `dual-chart-route`, and `tabulate-route` pullbacks/endomaps follow, keeping `X4` at `297` sound and `+1.57%` cells) must explicitly admit:
  1. *Supported partial determinization (`0 < share < 1`)* on the `subspace` of determined rows—even in [§3.1](#31-determinization-is-dependency-on-the-table-of-a-construct), `at` has `share = 0.408` and selection `0.696` (Phase 1's `supported-determined-problem` gates on `>= 3` rows and `>= 1/4` share, cutting `499/604` wasted `1D-ARC` index banks while keeping `34/34` on `SyGuS`); and
  2. *Quotient determinization*, where a projection of the unknown (prefix length, dual spectrum) is determined (`share = 1`) even when the full unknown is not (`claim_c_phase2/overlay.lisp:115, 278`; note however that `concat-table-p` at `L100` is still special-cased for `subseq` rather than derived from a general fiber table, and passive size-3..4 `chart-route` cuts at `L602` require `n >= 16` rows).
- **Why the `"< 1 decade"` ceiling in [§1](#1-verdict) and [§3.5](#35-three-ceilings) is understated outside pass-0 `public`:**
  1. *`*library* = '()` compression:* With 0 library functions, 17 typed primitives leave only ~4–6 operators per type, capping the Scope Oracle at `3.5x–9.7x`. With the 51-function library in scope ([§3.6](#36-what-these-do-not-show)), the Scope Oracle is **`105x`** (`docs/datasets.md` §2.4), making scope policy decisive once a library grows.
  2. *Mean-of-sums vs. per-task Route Oracle:* On already-solved tasks, summing cells weights hard `?e`-dominated tasks heaviest (`3.0x–6.0x`), whereas per-task `total / path` medians are `5.4x–10.7x` and upper quartiles `18x–21x` (`out/p_ledger.txt:10, 22, 45`).
  3. *Domain of `words` quotients:* Multi-step `words` pruning little on no-library `public` reflects scalar integer arithmetic mixing labels in one step; sequence-operator compositions over a library preserve stronger multi-step invariants.

### 9.5 Comparing §§5–7 against Phases 1, 2 (`hof`), and 3

| Area | `claim_c_reflection_plan.md` + `hof` (Phases 1–3) | This audit ([§5](#5-on-claim_c_reflection_planmd)–[§6](#6-plan)) | Reconciliation |
|:--|:--|:--|:--|
| **Record schema** (Step 0 vs. Phase 1.1) | Phase 1 added `path`, `sig` (30-bit IO + `vocab` mask, `+43` `cccc`), and `reason`; lacks winning `route` and step-exclusive cells. | Step 0 adds **winning `route`**, **step's own cells**, and `reason`; derives `path` along `parent`; drops `sig`. | Land Step 0's two missing columns (`winning route`, `own cells`) so `reflect.lisp` reads exact ledgers without heuristic path inference; drop hand-picked structural IO flags from `sig` (fiber counts replace them). |
| **Acceptance & MDL** ([§5](#5-on-claim_c_reflection_planmd) vs. Phase 1.2–1.3) | Phase 1 bundled `*strict-conditionals-only* t`, amortized `component-fit-size`, 2-mode `correction-bits`, noisy `*residual-mdl*`, and `supported-determined-problem`. | Judge acceptance rules apart from reflection against `public` impostor and sound counts. | Keep `supported-determined-problem` (`>= 3` rows, `>= 1/4` share) unconditionally (`499/604 -> 0/3` wasted `1D-ARC` index banks). Ablate `component-fit-size` and `*strict-conditionals-only*` on `make -C v2 public` before Phase 3 (`lf250` dropped `116 -> 101` in Phase 1, and `hof` Phase 2 has not yet reported `public`). |
| **Construct fibers & quotients** (Step 1 vs. Phase 2) | `hof` Phase 2 (`+342` `cccc`) built `chart-route` (`n >= 16` passive cuts + `*chart-readings*`), shared-length `tabulate` pullbacks & endomaps, `dual-chart-route`, and `:prefix`/`:concat` `clique-route`, leaving `make-routes` guards, `only-position`, `kept-positions`, and `(at (where ...) 0)` untouched. | Step 1 (1a–1d): census 51-op determined tables without inverse terms; unify construct fiber table + route guards; express `kept-positions` as 1-D `<` propagation; derive quotients from Step 1. | `hof` Phase 2 proved the endomap, dual-chart, and 2-leaf clique ceilings, but skipped Step 1. A compact Step 1 pass plus `(at (where ...) 0)` composition and `scan-route`'s empty-fiber `dependency` check closes `test-phase2.lisp`'s hand-seeded `1D-ARC` landmark gap ([§9.1](#91-determinization-and-the-unbuilt-x9)) and replaces hardcoded `concat-table-p`. |
| **Cross-task AST reflection** (Steps 2–3 vs. Phase 3) | Planned Phase 3: (1) canonicalize via `laws.lisp` or probe hashing; (2) two-boundary cut $\to$ top `*learned-skeletons*` in `make-routes` + bottom `*chart-readings*` in `chart-route`; (3) FCA `sig` guards for skeletons and `fold`/`aggregate`. | Step 2: route + operator priority table inside banks from `route-calibration` & `names-used` (`>= 2x` gate, `< 1.3x` stop rule). Step 3: bottom-cut readings admitted strictly by `chart-route`'s `dependency` test. Drop `laws.lisp` and learned outer skeletons. | Audit Step 3 and Phase 3's bottom cut into `hof`'s `chart-route` converge directly. Simplify Phase 3 by (1) canonicalizing via **shared probe-space hashing** (`claim_c_reflection_plan.md` §A.3 #1), never `laws.lisp` ([§3.2](#32-the-rules-of-lawslisp-are-not-sound-on-recorded-terms)); (2) dropping top-cut `*learned-skeletons*` unless paired with child leaf replacement (outer routes cost `0.0%` cells, [§3.4](#34-where-the-cells-go)); and (3) using Step 2's direct `path -> route/op` calibration table instead of `sig` bitmask FCA. |
| **Hard walls: `fold` & `1D-ARC`** (Steps 4–5 vs. Phase 4) | Phase 3.2 defers `fold` by `sig`; Phase 4.1 tests sleep/wake `words`; Phase 4.2 tests 1-WL on `AMO(9)` + `X9`. | Step 4: defer `fold` (`1.4x` max) or determinize `fold` on prefix rows (`85/215` DreamCoder tasks). Step 5: census determined output$\to$input position maps on unsolved `1D-ARC` (`738` tasks) before building refinement/backtracking. | Steps 4 and 5 aim directly at the measured `public` Amdahl walls (`30%` `fold` on lists, `54%` `scan` + non-keyed position maps on `1D-ARC`). Run Step 5's `1D-ARC` map census before writing general `X9` backtracking. |

**On the five decisions of [§7](#7-decisions-that-are-not-mine):**

1. *Step 0 in `record.lisp` now:* **Yes**—zero search change, removes heuristic path reconstruction, and feeds exact ledgers to `reflect.lisp`.
2. *Touching `fold`:* **Yes**—ordering `:target nil` `fold` after target-bearing routes (Step 2) is low-risk, and prefix-row determinization covers `85/215` DreamCoder tasks; pair with `scan-route`'s 1-line `dependency = 1` empty-fiber check ([§9.4](#94-amdahls-sinks-a-missing-scan-fiber-guard-and-the-scope-of-4s-rule)).
3. *Keeping `laws.lisp` (`108` `cccc` points):* **Quarantine to Gate X1** (`GF(3)` exhaustive certification), or relocate to `v2/gates/` if `cccc` headroom tightens (`hof` stands at `2,640` points); keep out of `:int` search and Phase 3.
4. *Judging Phase 1 acceptance changes apart from reflection:* **Yes**—run `hof` Phase 2 on `make -C v2 public` with an ablation of `*strict-conditionals-only*` and `component-fit-size` so Phase 3 is scored against an unconfounded public baseline.
5. *`c003` stack overflow under `*grammar* = (+ at tabulate)`:* **Fix before Step 2 or Phase 3**—uncaught SBCL control-stack exhaustion kills the worker process whenever scope narrowing hits that grammar subset.

## 10. The partitioning-quotienting motif across levels

Fast semantic deduplication inside a table (`cls` in `v2/store.lisp`) and cross-space graph matching / anti-unification (`docs/prompt4.md:150–210`, `docs/plan_v2c.md` §5.4 and §5.9) are instances of **one mathematical operation** ([§4](#4-reading-one-operation-on-three-tables)):

- Given a set of objects $X$ (candidate terms, task rows, container positions, AST subtrees, or derivation steps) and observable probes $\Pi = \{\pi_k : X \to V_k\}$, form the **kernel partition** $X / \ker(\Pi)$ (`group-rows`, `v2/store.lisp:82`) and test whether one partition refines another, $\ker(\Pi) \preceq \ker(Y)$ (`dependency`, `v2/store.lisp:100`).

### 10.1 One motif, ordered by coordinate gauge $G$

What changes along the axis from bottom-up bank hashing to full `X9` graph matching is **only the symmetry group $G$ under which coordinates lack a fixed alignment**:

| Level along the motif axis | Coordinate alignment ($G$) | Exact complexity & store realization |
|:--|:--|:--|
| **1. Within one space** (`cls` in `bank`, `projection-route`) | Fixed row indices ($G = \{1\}$) | **$O(n)$ — 1 hash pass** (`group-rows` / `col-hash`). |
| **2. Syntactic rooted ASTs** (`X6` instance-space AU) | Fixed ordered argument ports ($G = \{1\}$ on tree paths) | **$O(\text{nodes})$ — 1 hash pass** once `(:term T)` unnests into an instance `Space` (`docs/plan_v2c.md:522`). |
| **3. Cross-task equational ASTs** (`a+b` vs. `b+a`, `min` branch swaps) | Disjoint task spaces ($S_1 \neq S_2$), *functional* subterms | **$O(\lvert S_{\text{probe}}\rvert)$ — 1 hash pass** by evaluating anonymized subterms on **one shared canonical probe `Space`** (`docs/claim_c_reflection_plan.md` §A.3 #1), restoring $G = \{1\}$ without e-graphs or `laws.lisp`. |
| **4. 1-D ordered containers / time** (`kept-positions`, `endomaps`) | Monotonic maps $\phi(0) < \phi(1) < \dots$ (treewidth 1) | **$O(n + m)$ — 2-pass interval propagation** (forward/backward bounds, zero backtracking; [§9.1](#91-determinization-and-the-unbuilt-x9)). |
| **5. Unlabelled relational graphs / sets** (`1D-ARC` non-keyed objects, `AMO(9)` conflict motifs, full `X9`) | Permutation symmetry ($G = S_k$, no canonical port or index order) | **$O(E \log V)$ 1-WL color refinement** (iterated `group-rows` + `collect`/`reindex`) **+ capped branch-and-refine** (individualization) only where symmetric orbits tie (`docs/plan_v2c.md:620–622`). |

### 10.2 How deep learning relaxes this in $\mathbb{R}^d$, and what it trades away

In deep learning (`docs/prompt4.md:187–200`), GNN message passing and Transformer attention implement **continuous, differentiable 1-WL quotienting**: pooling transformed neighbor vectors ($\sum_j \alpha_{ij} V x_j$) is a permutation-invariant multiset hash into $\mathbb{R}^d$. Isomorphic subgraphs map to identical embeddings and approximate matches land nearby, allowing **one uniform linear-algebra primitive (GEMM + softmax)** to perform $O(1)$ approximate addressing across every level without combinatorial search.

Why discrete program synthesis cannot simply replace `store.lisp` with a smooth $\mathbb{R}^d$ embedding—and how the two complement each other:

1. **Exact fiber boundaries (`|fiber| = 0`, `1`, `>1`) collapse under smooth relaxation.** In $\mathbb{R}^d$, an impostor right on 84 of 85 rows sits adjacent to truth. In `store.lisp`, `|fiber| = 0` certifies **100% branch elimination**, and `|fiber| = 1` materializes an **exact `:target` column** that cuts search from $O(b^{d_1+d_2})$ to $O(b^{d_1} + b^{d_2})$.
2. **The 1-WL ceiling applies equally to neural encoders.** Message-passing GNNs and un-anchored attention are bounded by 1-WL; breaking regular symmetries still requires discrete individualization (positional encodings, random node features, or autoregressive token commitment).
3. **Where coarse geometry belongs in `v2/`:** As the **lossy heuristic addressing layer** (`vocab.lisp`'s `words` tuple $W(v) \in \widehat{\mathcal{V}}$ is a low-dimensional discrete quotient embedding)—ranking *which* operator or candidate pairing to try first when `|fiber| > 1`, while `dependency` and root MDL enforce exactness.

### 10.3 What the fiber-learning trajectory says about algorithmic specialization

Nearly every costly digression recorded in [§4](#4-reading-one-operation-on-three-tables) came from building a **specialized syntactic or hand-flagged subsystem** where pushing columns into `store.lisp`'s own partition primitive worked better:

- *Syntactic law rewriting (`laws.lisp`, [§3.2](#32-the-rules-of-lawslisp-are-not-sound-on-recorded-terms)):* 32x slower within a space and unsound across spaces under `try` $\to$ replaced by shared probe-space column hashing (`group-rows`).
- *Bespoke guard flags (`:subseq`, `:same-len`, 30-bit `sig` IO masks, `concat-table-p`):* brittle and prone to domain smuggling $\to$ replaced by construct fiber counts on task rows (`|fiber| = 0` guard, `|fiber| = 1` target; [§3.1](#31-determinization-is-dependency-on-the-table-of-a-construct), [§4](#4-reading-one-operation-on-three-tables)).
- *Unguarded macros and unguarded side-problem readings:* bank bloat (`LF250: 92 -> 56`) $\to$ replaced by `dependency = 1` + group-compression admission (`chart-route`).

Once that scaffolding is stripped away, the motif axis does **not** require a separate specialized algorithm at every rung—only **three irreducible primitives**:

1. **`group-rows` + `reindex`/`collect` (`dependency`):** Executes Levels 1–3 in a single pass, and **is also the exact step of 1-WL color refinement** (iterating `group-rows` over `[cell_color, neighbor_color_histogram]` until group count stabilizes).
2. **2-pass relational domain propagation (`<`, `!=`):** Resolves 1-D monotonic order constraints (`kept-positions`, Step 1d) in $O(n + m)$ without enumerating $2^n$ subsets.
3. **Capped branch-and-refine (individualization) + heuristic ordering (`words` / priors):** Invoked *only* at Level 5 when `|fiber| > 1` survives partition refinement (symmetric orbits, non-keyed `1D-ARC` position maps in Step 5, or unobserved latent `fold` state).

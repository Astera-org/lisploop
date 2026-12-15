import json, collections

D = '/tmp/claude-1000/s/059147338321/scratchpad/agents/tests/'
m = json.load(open(D + 'merged.json'))
med = json.load(open(D + 'median_secs.json'))
cls, work, head, onhead, st, dy, dates, flags, lines = (m[k] for k in
    ('cls', 'work', 'head', 'onhead', 'st', 'dy', 'dates', 'flags', 'lines'))
NEW = m['NEW']
files = m['files']
allst = {}
for l in open(D + 'deps_static.tsv'):
    p = l.rstrip('\n').split('\t')
    allst[p[1]] = {x.rsplit(':', 1)[0]: int(x.rsplit(':', 1)[1]) for x in p[2:] if x}
BASE = {'values', 'terms', 'kernel', 'ops', 'eval', 'ledger', 'package'}

def S(t): return [x for x in st[t].split(',') if x and x != '-']
def Dy(t): return [x.split(':')[0] for x in dy[t].split(',') if x and x != '-']
def short(t): return t[5:].lower()
def loc(t): return f"{lines[t][0]}.lisp:{lines[t][1]}"
def headres(t):
    o = onhead[t]
    if o[3] == 'TIMEOUT': return 'timeout'
    if o[1] == 0: return 'pass'
    if o[2] > 0: return 'undef'
    return 'value'
def oldfiles(t):
    d = {k: v for k, v in allst.get(t, {}).items() if k not in NEW and k not in BASE}
    return ' '.join(k for k, _ in sorted(d.items(), key=lambda x: -x[1])[:3]) or '-'
ORIGIN = {'AU': 'audit probe', 'LR': 'long run / pilot / trace', 'PR': 'probe or reasoning', 'TS': 'suite', '-': ''}
INV = {'I1': 'cache = cold', 'I2': 'cut is no verdict', 'I3': 'accounting', 'I4': 'scope', 'I5': 'hygiene',
       'I6': 'isolation', 'I7': 'soundness / = reference', 'det': 'determinism', '-': ''}
new = list(cls)
out = []
w = out.append

w("# Audit of the tests added between 12 and 14 December (uncommitted, on top of 2e896cd)\n")
w("Auditor: tests. Written 14 December 2026. Everything here was produced from the frozen copies "
  "`/tmp/claude-1000/s/059147338321/scratchpad/work/v2` (working tree) and "
  "`/tmp/claude-1000/s/059147338321/scratchpad/head/v2` (HEAD). Nothing in the repository was changed.\n")
w("Labels: **measured** = I ran it; **source** = read in the test or kernel text; **claimed** = taken from the agent's "
  "own narrative (the tool-call log extracted by the forensics auditor) and not checked by me.\n")

w("## 1. Scope and method\n")
w("- **measured** The suite on the frozen working copy: `314 tests, 140073 checks, 0 failures`, three runs. HEAD: 123 tests, 42,478 checks. "
  "No HEAD test is missing. 191 tests are new: 166 in seven new files, 25 added to five old files.")
nD = sum(1 for t in new if cls[t]['depth'] == 'D'); nS = len(new) - nD
w(f"- **source** All 191 new test bodies were read. {nD} were read in depth (fixture, every assertion, and the kernel functions they call); "
  f"{nS} were read once and classified from that reading (column `read` = S). The S group is mostly the agenda and campaign pricing tests "
  "in `discovery.lisp` and the later parts of `demand.lisp`, `required.lisp` and `bindings.lisp`. None was classified from its name alone.")
w("- **measured** Instruments, all in this directory: per-test check counts and seconds on both kernels (`percheck_work.tsv`, `percheck_head.tsv`); "
  "HEAD's tests on the working kernel (`headtests_on_work.out`); the working tests on HEAD's kernel (`worktests_on_head.tsv`, `new_on_head.txt`); "
  "for each test the kernel files whose functions it names (`deps_static.tsv`, through `sb-introspect`) and whose functions it executes "
  "(`deps_dynamic.tsv`, by wrapping every kernel function); the new default-off switches each test binds (`flags_table.tsv`); the first time each "
  "test name appears in the agent's log (`test_dates.tsv`); a re-run of 13 seeded tests under other seeds (`seeds.out`, `seeds2.out`).")
w("- Classes: **C** general contract; **R** regression for one defect; **M** pins one new mechanism on an example built for it; "
  "**N** pins a number that would move with any change to the search. A test can carry several letters; the first is the primary one. "
  "The classification, the invariant, and the K/E column are my judgment. The origin of a regression is my attribution from the agent's narrative (**claimed**).\n")

w("## 2. (a) Counts\n")
w("| file | new tests | carry C | carry R | carry M | carry N | primary C | primary R | primary M | read in depth | checks | seconds |")
w("|---|---|---|---|---|---|---|---|---|---|---|---|")
tot = collections.Counter()
for f in files:
    ts = [t for t in new if cls[t]['file'] == f]
    c = collections.Counter(); p = collections.Counter()
    for t in ts:
        for ch in cls[t]['classes']: c[ch] += 1
        p[cls[t]['classes'][0]] += 1
    d = sum(1 for t in ts if cls[t]['depth'] == 'D')
    chk = sum(work[t][1] for t in ts); sec = sum(med[t] for t in ts)
    w(f"| {f} | {len(ts)} | {c['C']} | {c['R']} | {c['M']} | {c['N']} | {p['C']} | {p['R']} | {p['M']} | {d} | {chk:,} | {sec:.2f} |")
    for k in 'CRMN': tot['c' + k] += c[k]
    for k in 'CRM': tot['p' + k] += p[k]
    tot['n'] += len(ts); tot['d'] += d; tot['chk'] += chk; tot['sec'] += sec
w(f"| **all** | {tot['n']} | {tot['cC']} | {tot['cR']} | {tot['cM']} | {tot['cN']} | {tot['pC']} | {tot['pR']} | {tot['pM']} | {tot['d']} | {tot['chk']:,} | {tot['sec']:.2f} |\n")
sets = collections.Counter(cls[t]['classes'] for t in new)
canon = collections.Counter(''.join(sorted(cls[t]['classes'], key='CRMN'.index)) for t in new)
w("Letter combinations (order ignored): " + ", ".join(f"{k} {v}" for k, v in canon.most_common()) + ".\n")
pure = sum(1 for t in new if set(cls[t]['classes']) <= set('MN'))
w(f"- {pure} of 191 tests ({100*pure//191}%) carry only M or M+N: they show that a new mechanism does what it was built to do on its own example, and nothing else.")
w(f"- {sum(1 for t in new if set(cls[t]['classes']) & set('CR'))} carry C or R; of these {sum(1 for t in new if 'C' in cls[t]['classes'] and 'M' in cls[t]['classes'])} "
  "state the contract for a new mechanism (so they go if the mechanism goes).")
w("- **measured** Checks are concentrated: 97,594 new checks, of which 85,605 (88%) are in two loop-generated tests "
  "(`test-exhaustive-support-pruning` 80,095; `test-persistent-conflict-cuts` 5,510). The median new test has 12 checks; 82 have ten or fewer.")
w("- **measured** On HEAD's kernel, of the 191 new tests: 1 passes (`test-generator-reuse-preserves-draws`), 2 time out "
  "(`test-actual-enumeration-limits`, `test-bounded-type-construction`: the defects are real), "
  f"{sum(1 for t in new if headres(t)=='value')} fail on values with every function present (true regressions of code that existed), "
  f"{sum(1 for t in new if headres(t)=='undef')} fail at least partly because a function or keyword does not exist at HEAD.\n")

w("By invariant (all classes):\n")
w("| invariant | tests | of which carry R |")
w("|---|---|---|")
ic = collections.Counter(cls[t]['inv'] for t in new); ir = collections.Counter(cls[t]['inv'] for t in new if 'R' in cls[t]['classes'])
for k in ('I1', 'I3', 'I7', 'I2', 'I6', 'I5', 'I4', 'det', '-'):
    w(f"| {INV[k] or 'none (behaviour of one mechanism)'} | {ic[k]} | {ir[k]} |")
w("")

w("## 3. One row per new test\n")
w("Columns: class (first letter primary); read D = in depth, S = once; invariant; for R: origin and K/E "
  "(K = the failure is a discrepancy the kernel's own record could expose: two paths to one question disagree, an offer is refused, a guard is refuted, "
  "a cost is anomalous; E = plain engineering); new modules named by the test (static); new modules executed; new default-off switches bound; "
  "checks; seconds (median of 3); result on HEAD's kernel (pass, value = fails on values, undef = needs functions absent at HEAD, timeout); first seen in the agent's log (day hour, PST).\n")
w("| # | where | test | class | read | what it pins, or the defect | invariant | origin | K/E | static | executed | switches | checks | s | HEAD | first seen |")
w("|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|")
for i, t in enumerate(new, 1):
    c = cls[t]
    w(f"| {i} | {loc(t)} | {short(t)} | {c['classes']} | {c['depth']} | {c['note']} | {INV[c['inv']]} | {ORIGIN[c['origin']]} | "
      f"{c['ke'] if c['ke']!='-' else ''} | {' '.join(S(t)) or '-'} | {' '.join(Dy(t)) or '-'} | {flags.get(t,'-')} | {work[t][1]} | {med[t]:.2f} | {headres(t)} | {dates[t]} |")
w("")

w("## 4. (b) What goes with what\n")
w("**measured** `static` = the test body or its helper functions name a symbol defined in the module, so the test must be removed or rewritten if the module "
  "leaves the kernel. `executed` = the test runs at least one function of the module (a broader set: the test might still pass with the module's switch off, "
  "or might not). Counts are of new tests; the last column counts pre-existing tests.\n")
w("| module | static | static, and no other new module named | executed | pre-existing tests that execute it | primary class of the static set |")
w("|---|---|---|---|---|---|")
OLD_DYN = {'separators': 54, 'abstraction': 10, 'validation': 7}
for mod in NEW:
    s = [t for t in new if mod in S(t)]
    only = [t for t in s if S(t) == [mod]]
    d = [t for t in new if mod in Dy(t)]
    pc = collections.Counter(cls[t]['classes'][0] for t in s)
    w(f"| {mod} | {len(s)} | {len(only)} | {len(d)} | {OLD_DYN.get(mod, 0)} | " + ' '.join(f"{k} {v}" for k, v in pc.most_common()) + " |")
w("")
optin = set(NEW) - {'separators', 'abstraction', 'validation'}
w(f"- Only `separators`, `abstraction` and `validation` are on the default path: 54 of the 123 pre-existing tests execute `separators`, 10 `abstraction`, 7 `validation`. "
  "The other 19 modules are executed by no pre-existing test.")
w(f"- {sum(1 for t in new if set(S(t)) & optin)} new tests name one of the 19 opt-in modules; {sum(1 for t in new if set(Dy(t)) & optin)} execute one.")
ind = [t for t in new if not Dy(t)]
w(f"- {len(ind)} new tests execute no function of any new module and stay whatever is parked. "
  f"{sum(1 for t in ind if cls[t]['classes'][0] in 'RC')} of them guard repairs to code that existed at HEAD (primary R or C); "
  f"the other {sum(1 for t in ind if cls[t]['classes'][0] == 'M')} pin new functions that were added inside pre-existing files (`reflect`, `task`, `synth`, `ops`). The list: "
  + ', '.join(f"{short(t)} ({cls[t]['file']}, {cls[t]['classes']})" for t in ind) + ".")
nostat = [t for t in new if not S(t) and Dy(t)]
w(f"- {len(nostat)} more name no new module but execute one (they call `solve-task` and the default path or a switch takes them there): "
  + ', '.join(f"{short(t)} [{' '.join(Dy(t))}]" for t in nostat) + ".\n")
w("Tests to remove with each module (static set):\n")
for mod in NEW:
    s = [t for t in new if mod in S(t)]
    w(f"- **{mod}** ({len(s)}): " + ', '.join(short(t) + ('' if S(t) == [mod] else '*') for t in s))
w("\n(* = the test names other new modules as well.)\n")
groups = [('outer loop', ['agenda', 'validation', 'retries', 'transfer', 'context', 'sections', 'abstraction']),
          ('demand and witness search', ['forest', 'witness', 'demand', 'obligations', 'required', 'bindings', 'productions']),
          ('routes and charts', ['separators', 'coordinates', 'positions', 'transport', 'observations']),
          ('typing and laws', ['schemes', 'uniform', 'function-space'])]
w("Grouped:\n")
w("| group | modules | static | static within the group only | executed | carry C |")
w("|---|---|---|---|---|---|")
for g, ms in groups:
    s = [t for t in new if set(S(t)) & set(ms)]
    only = [t for t in new if S(t) and set(S(t)) <= set(ms)]
    d = [t for t in new if set(Dy(t)) & set(ms)]
    w(f"| {g} | {' '.join(ms)} | {len(s)} | {len(only)} | {len(d)} | {sum(1 for t in s if 'C' in cls[t]['classes'])} |")
w("")

w("""## 5. (c) Accommodating tests

What I looked for: fixtures that encode the answer, assertions that cannot fail, expected values copied from output.

**Fixtures built from the mechanism's own template (source).**
- `bindings.lisp:49-62` `callback-lessons`: ten tasks generated from one template, `scan 0 (lambda (s x) (if (< x 0) BODY s))`. `test-learning-and-calling-an-open-operation` solves nine, learns the callback from the record, and shows the tenth is cheaper. The curriculum is the answer. (claimed in the narrative: "Search fell from 247,923 to 7,390 cells in that constructed case".)
- `demand.lisp:70-78` `fold-gap-task`: 16 inputs "derived by docs/v2_reflective_search/demand-gap.lisp", mined so that the previous probe grid misses and the demand route hits (`test-fold-beyond-probe-grid`).
- `discovery.lisp:2433-2434` `test-policy-on-classes`: `(check-equal 12 a)`, `(check-equal 9 b)` for two scope keys, then a rule learnt from six hand-written gains.
- `observations.lisp` `install-observation-fixture` (used by `test-learned-observation-route`, `test-projected-price-columns`, `test-staged-indirect-consumers`): one target, sum((b-a)*a), with exactly the two operations the linear-pullback route needs installed beforehand.
- The four coordinate and transport route tests (`test-coordinate-search`, `test-coupled-coordinates`, `test-transport-through-degrees`, `test-order-conservation`) each build the one task shape their route decomposes and assert that this route wins.

**Assertions that are weak (source).**
- `discovery.lisp:757` `(check (or (null answer) (fits-rows-p answer tk (task-rows tk))))`: passes when nothing is found.
- `observations.lisp:121` and `:156` `(check (member (outcome-status run) '(:solved :underdetermined)))`.
- `(check (plusp (ledger-...)))`, "some work was done": 45 occurrences in the new files (33 in `discovery.lisp`). Almost always a secondary check beside a real equality.
- Bare `(check variable)`, "something came back": 12 occurrences.
- Tests whose whole content is trivial: `test-rank-all-eligible-proposals` (a sort and a truncation), `test-step-choice` (evaluation order of `cheapest-step`).

**Numbers copied from output (source).**
- 51 checks of the form `(check-equal <literal> (ledger-count ...))` in the new files (discovery 25, productions 9, demand 8, required 4, observations 3, bindings 2).
- `discovery.lisp:1526-1563` cache hit and miss counts 4, 2, 6, 5, 7, 0, 9, 1, 13, 11 in `test-independent-price-columns`; `discovery.lisp:1066` vector `(1 2 1 2 1 3 3 7 3 4)`; `discovery.lisp:1236` feature vector `#(:constant :cutoff :plain 4 0 0 0 10 7 0 0 0 0 0 0)`; `discovery.lisp:1252` a pinned order of five pairs; `discovery.lisp:2502` `13` shape cells; `phase2.lisp:389` `(check-equal 29 (chart-depth p))`.
- A few literals are derived in a comment and are not copies: 74 = 2 + 8 + 64 (`test-failure-as-an-observation`), 2*2*20 and 2*2*(4+16*4*4) in `demand.lisp`, and the table at `discovery.lisp:2332` is re-verified against actual encoded bits at `:2351-2365`.

**Assertions that the new route wins (source).** 26 checks compare `outcome-winner` with a route keyword (`:witness` 7, `:memo` 6, `:callback` 4, `:coordinate` 3, and one each for `:degree`, `:fold`, `:observation`, `:partition`, `:reconsider`). A correct answer found by another route would fail them.

**Seed sensitivity (measured, `seeds.out`, `seeds2.out`).** 13 tests with a seeded fixture were re-run under other seeds.
- 11 pass under every alternative seed tried (12 seeds each; 6 and 4 for the two slow ones): transport-through-degrees, coupled-coordinates, nested-chart-route, learned-observation-route, staged-indirect-consumers, projected-price-columns, joint-policy-and-memo, learning-and-calling-an-open-operation, disagreement-hidden-by-a-call, conflict-packing, generator-reuse-preserves-draws. These fixtures are not tuned to their seed.
- `test-callback-atomicity-and-refinement` passes under 2 of 12. The cause is benign: the test needs a sample without the input value 1, so that the first answer is underdetermined and the counterexample loop has work (checked: the passing seeds are exactly those whose sample has no 1; the callback route itself found a fit on 24 of 24 other samples). The condition is not written in the test.
- `test-mixed-function-columns` passes under 8 of 12; with the others `closure-panels` returns fewer than 8 and the test errors.

**How common.** 47 of 191 tests (25%) pin at least one number taken from output. About 10 tests have a fixture that is the mechanism's own template or was mined for it. Tests that cannot fail at all are rare (4 or 5). The dominant form of accommodation is different: 140 of 191 tests have M as the primary class, so the example was written after the mechanism and for it; such a test shows the mechanism exists, not that it generalizes. Against that, 50 tests carry M and C together, and 11 of those check the mechanism against an independent reference over a whole small space (section 9).
""")

w("""## 6. (d) Changes to pre-existing tests

**measured** `git diff HEAD --numstat -- v2/tests/`: three lines removed in pre-existing tests, none deleted outright. No test was removed. HEAD's 123 tests run on the working kernel: 122 pass, 1 fails.

| file | before | after | verdict |
|---|---|---|---|
| `record.lisp:314` `test-the-readers-of-the-record` | operator uses counted over every outcome that has a program | counted only over outcomes with status `:solved`; one check added that the number of `:solved` outcomes equals `(length (accepted-instances record))` | **changed expectation**. The HEAD version fails on the working kernel: `(length used)` expected 10, got 7. The kernel changed (an underdetermined fit no longer feeds learned prices) and the test followed. claimed, 12 Dec 10:48: "A record-reader test exposed a mismatch. It counted every fitting program as a success, including answers the kernel later marked underdetermined." |
| `phase3.lisp:287` | `(check (some (lambda (e) (= 2 (length (entry-params e)))) entries))` | some entry has parameter types `((:seq :int) :int)`, returns `(:seq :int)`, and computes filter-greater-than-k on all sequences for k = 0..4 | strengthened |
| `audit.lisp:275` `test-a-library-file-is-data-and-reads-back` | ran in the ambient kernel | binds `(*kernel* (fresh-kernel))` | isolation added; expectation unchanged |
| `run.lisp:9` | 14 files | 21 files | load list |

Unchanged test text over changed behaviour (measured): `test-stage5-closed-loop-three-pass-curriculum` (x7) has the same text and the same 41 checks and takes 13.0 s on HEAD's kernel, 2.4 s on the working kernel. The pre-existing tests assert outcomes, not work, so a change of that size passes silently.
""")

w("## 7. (e) The regression list in full\n")
R = [t for t in new if 'R' in cls[t]['classes']]
oc = collections.Counter(cls[t]['origin'] for t in R); kc = collections.Counter(cls[t]['ke'] for t in R)
w(f"{len(R)} tests carry R ({sum(1 for t in R if cls[t]['classes'][0]=='R')} as the primary class). Origin (claimed, my attribution): "
  f"probe or reasoning {oc['PR']}, long run / benchmark pilot / run trace {oc['LR']}, the initial audit's probes {oc['AU']}, caught by the suite {oc['TS']}. "
  f"Kind (my judgment): K {kc['K']}, E {kc['E']}. "
  f"{sum(1 for t in R if not Dy(t))} of the {len(R)} execute no new module (the defect was in code that existed at HEAD); "
  f"{sum(1 for t in R if Dy(t))} concern or pass through new code.\n")
x = collections.Counter((cls[t]['origin'], cls[t]['ke']) for t in R)
w("| origin | K | E |")
w("|---|---|---|")
for o in ('LR', 'PR', 'AU', 'TS'):
    w(f"| {ORIGIN[o]} | {x[(o,'K')]} | {x[(o,'E')]} |")
w("")
w("| # | test | file | defect | where (kernel files named; new modules) | origin | first seen | K/E | invariant |")
w("|---|---|---|---|---|---|---|---|---|")
for i, t in enumerate(new, 1):
    c = cls[t]
    if 'R' not in c['classes']: continue
    where = oldfiles(t) + ('; new: ' + ' '.join(S(t) or Dy(t)) if (S(t) or Dy(t)) else '')
    w(f"| {i} | {short(t)} | {c['file']} | {c['note']} | {where} | {ORIGIN[c['origin']]} | {dates[t]} | {c['ke']} | {INV[c['inv']]} |")
w("")
w("""Reading of the list:

- The largest single family is **one question answered through two paths that disagree**: a warm memo, price cache, certificate or vocabulary against a cold computation (15 R tests under "cache = cold", and 30 tests in all assert some form of it). Each was repaired by adding a field to a key or a lapse condition, and each repair left one test with one example. No test exercises a general facility that compares a cached verdict with a recomputed one and records the difference, and the kernel has no switch with a name of that kind (source: `defvar` names in `work/v2/*.lisp` matched against audit, recheck, verify, cross-check, shadow, self-check, consistent: none).
- **A cut treated as a verdict** (5 R tests, 12 tests in all): fuel-out as disagreement, an inner cap as completion, "exhausted" under a smaller bound.
- **Cost anomalies** read from traces by the agent: 500,000 empty confirmation steps; an answer found at 35.6M cells and credited at 50M; 834,144 cells used against 800,000; 937,308 of 937,772 "saved" cells due to an unrelated policy entry. These are figures the ledger and the record already contain.
- **Refused offers**: `kernel-offers-refused` existed at HEAD (`head/v2/kernel.lisp:50`). In the working kernel it is still written only by `offer` (`work/v2/synth.lisp:1149`) and read only by tests; the addition is `*stop-on-search-defect*` (`work/v2/synth.lisp:1126`), which turns a refusal into a Lisp error for whoever is driving the run. The kernel detects; the operator learns.
- **Plain engineering** (23): crashes on untyped constants or a monomorphic `gather` in benchmark pilots, name capture (an input called `true`, `V0`, `WANTED`), 18! permutations, a shared mutable library, name collision and cache identity in the outer loop's checkpoints.
- 23 of the 56 are of the family named in the brief (stale cache, changed definition, cutoff, interrupted search, restart). By the narrative 8 of the 23 were found in a long run or its trace; the others were found by small probes, most of them after the first of the family had been seen.
- Against the hypothesis as a full account: 28 of 56 regressions are for code that existed at HEAD (several from the audit's own probes before any long run), and the regression tests are a minority, 56 of 191. The growth in tests is mostly M (158 carry it), written with new mechanisms at a steady rate of about five tests an hour over 41 hours, not a tail of fixes.
""")

w("## 8. (f) Timing\n")
w("**measured** Three runs of `tests/run.lisp` on the frozen working copy: wall 15.1, 17.3, 18.2 s; test bodies 9.8, 11.0, 11.7 s (the rest is loading and compiling). "
  "HEAD: test bodies 17.5 s, of which 13.0 s is one test. Median of three runs per file:\n")
w("| file | tests | seconds | of which new tests |")
w("|---|---|---|---|")
order = ['core', 'codec', 'algebra', 'synth', 'law', 'audit', 'record', 'kernel', 'phase1', 'phase2', 'phase3', 'phase4', 'x7',
         'discovery', 'observations', 'demand', 'bindings', 'required', 'productions', 'interface']
for f in order:
    ts = [t for t in work if work[t][0] == f]
    w(f"| {f} | {len(ts)} | {sum(med[t] for t in ts):.2f} | {sum(med[t] for t in ts if t in cls):.2f} |")
w(f"| **all** | {len(work)} | {sum(med.values()):.2f} | {sum(med[t] for t in cls):.2f} |\n")
w("Ten slowest (median of three):\n")
w("| seconds | file | test | new? |")
w("|---|---|---|---|")
for t, s in sorted(med.items(), key=lambda x: -x[1])[:10]:
    w(f"| {s:.2f} | {work[t][0]} | {short(t)} | {'new' if t in cls else 'pre-existing'} |")
w("")
w(f"{sum(1 for t in cls if med[t] <= 0.01)} of the 191 new tests take 0.01 s or less; two take more than 0.2 s (both in `observations.lisp`, 3.2 s together). "
  "The suite is cheap; cost is no reason to cut any of it.\n")

w("""## 9. (g) Judgment

**Share that protects something essential.** By my classification about a fifth, and a quarter with the reference-checked tests below.
- 38 tests (20%) execute no new module. 28 of them guard repairs to code that existed at HEAD (26 with R as primary class, 2 with C); 22 of the 38 state a general contract. The other 10 pin new functions added inside old files.
- About 10 more state a contract that any kernel with a budget and a verifier must meet, though they reach it through new code: `test-cutoff-cannot-supply-a-counterexample`, `test-interrupted-demand-is-not-a-proof`, `test-no-free-rejection-on-an-impossible-subsequence`, `test-fuel-reports-no-necessary-observation`, `test-split-root-accounting`, `test-actual-enumeration-limits`, `test-priority-without-advice`, `test-equation-context-and-recertification`, `test-inverse-evidence-and-interruption`, `test-bounded-type-construction`.
- The remaining 153 minus those 10 pin the behaviour of new machinery and leave with it: 76 name the outer-loop modules (41 `agenda`, 39 `validation`), 52 the demand and witness search, 24 the routes and charts, 15 typing and laws (a test can name several). 78 of the 153 carry nothing but M or M+N.

**Within the machinery tests, the ones that are real specifications.** They compare a pruning or caching rule with an independent reference over a whole small space, so they would catch a wrong rule, and the property they state (pruned search = unpruned search; cached = direct; every cap below the price gives a cut with an exact ledger) is the principled one: `test-exhaustive-support-pruning`, `test-persistent-conflict-cuts` (phase2) and `test-intersecting-conflicts` for `separators`; `test-all-two-axis-boolean-fibres` and `test-projected-axis-constraints` for `coordinates`; `test-position-table` and `test-position-table-in-forest` for the position table in `uniform`; `test-conflict-packing` and `test-joint-definition-cost` for `abstraction`; `test-packed-refinement` and `test-paused-refinement` for `forest` and `witness`. If one of these modules stays, these are the tests that justify it. The other new modules (agenda, validation, demand, obligations, required, bindings, productions, observations, schemes, function-space, transfer, transport, retries, context, sections, positions) have no test against an independent reference: they are covered by contracts on budgets and cuts at best, and otherwise by examples written for them.

**Candidates for removal if the suite is to stop inducing incidental requirements.** The 47 tests that carry N, first of all the cache hit/miss and meter counts in the agenda pricing tests (`test-independent-price-columns`, `test-independent-guard-price-columns`, `test-price-of-unchanged-model-prefix`, `test-retained-campaign-prices`, `test-reuse-after-voting-on-a-different-half`, `test-retry-evidence`), the 26 route-winner assertions, and the trivial pins (`test-rank-all-eligible-proposals`, `test-step-choice`). They fix the order and the bookkeeping of the present search, and any change to the search will have to edit them.

**Keep whatever else happens** (all pass now; all but the last three fail on HEAD's kernel for a reason that is a real defect):
1. `test-independent-library-state` (kernel): kernels are isolated.
2. `test-memo-across-search-bounds` (kernel): a miss under one bound is not a miss under a larger one.
3. `test-effective-prices-in-memo`, `test-memo-leaf-codes`, `test-permissions-on-warm-memo` (kernel) and `test-memo-evidence-allowance` (observations): a warm memo answers as a cold search does.
4. `test-tentative-reserve-and-work-accounting` (kernel): no step escapes the budget.
5. `test-transitive-library-scope` (kernel) and `test-named-function-scope` (interface): a removed or redefined definition is unreachable, and proofs lapse.
6. `test-rewrite-scope-and-definedness` and `test-inverse-evidence-and-interruption` (algebra): a rewrite is sound on faulting arguments; a guard that ran out of fuel proves nothing.
7. `test-variable-and-literal-round-trip`, `test-code-length-needs-available-name` (codec): the code is a code.
8. `test-search-contract-boundaries` (discovery): an invalid offer is visible; a wrong answer is `:unverified`.
9. `test-hygienic-abstraction`, `test-private-requirement-bindings` (discovery): no capture of names.
10. `test-cutoff-cannot-supply-a-counterexample`, `test-contraction-review-interruption` (observations): running out of fuel is not evidence.
11. `test-actual-enumeration-limits` (discovery): a cap is not completion.
12. `test-pullback-keeps-the-source-element-type`, `test-parametric-selection` (discovery): constants are typed; selection is polymorphic.
13. `test-priority-without-advice` (discovery): an entry of a policy that is never consulted changes nothing (the ablation identity behind every claimed saving).
14. `test-generator-reuse-preserves-draws` (kernel): determinism of generated rows.
15. The changed expectation in `test-the-readers-of-the-record`: only finally accepted programs feed learned prices.

**On the question asked.** The tests do show the pattern the owner suspects, in a specific form. 33 of the 56 regressions are for failures that present as a discrepancy the kernel could itself observe, and the commonest by far is "cached answer differs from recomputed answer". Every one was closed by the agent with a narrower key or a lapse condition and a single example; the suite contains no test of a kernel facility that finds such discrepancies, because none was added. The one self-check the kernel already had (refused offers) was made louder for the operator, not connected to the record. But this is a quarter of the new tests. The bulk of the growth is a different thing: one example-test, or a few, for each of about twenty new mechanisms, written at a steady rate, three quarters of them default-off, with expectations taken from what the mechanism did.
""")

w("""## 10. Files in this directory

`run1.out`, `run2.out`, `run3.out` suite output; `percheck.lisp`, `percheck_work.tsv`, `percheck_head.tsv`; `showfail.lisp`, `headtests_on_work.out`; `cross.lisp`, `worktests_on_head.tsv`, `new_on_head.txt`; `deps.lisp`, `deps_fn.lisp`, `deps_static.tsv`, `deps_dynamic.tsv`, `deps_dynfn.tsv`, `mods.py`, `deps_table.tsv`; `flags.py`, `flags_table.tsv`, `specials_bound.txt`; `dating.py`, `test_dates.tsv`; `seeds.lisp`, `seeds.out`, `seeds2.lisp`, `seeds2.out`, `seeds3.lisp`; `classes.txt` (the hand classification, one line per test); `build.py`, `merged.json`, `median_secs.json`, `gen_report.py` (this report is generated from them).
""")
open(D + 'report.md', 'w').write('\n'.join(out))
print("written", len(out), "blocks;", sum(len(x) for x in out), "chars")
print("value-fail on HEAD:", sum(1 for t in new if headres(t) == 'value'), "undef:", sum(1 for t in new if headres(t) == 'undef'))
print("R independent:", sum(1 for t in R if not Dy(t)), "R dependent:", sum(1 for t in R if Dy(t)))
print("MC both:", sum(1 for t in new if 'C' in cls[t]['classes'] and 'M' in cls[t]['classes']))
print("primary M:", sum(1 for t in new if cls[t]['classes'][0] == 'M'))
print("I1 all:", sum(1 for t in new if cls[t]['inv'] == 'I1'), "I2 all:", sum(1 for t in new if cls[t]['inv'] == 'I2'))
fam = [t for t in R if cls[t]['inv'] in ('I1', 'I2')]
print("R in I1/I2:", len(fam), collections.Counter(cls[t]['origin'] for t in fam))
ind = [t for t in new if not Dy(t)]
print("independent carrying C:", sum(1 for t in ind if 'C' in cls[t]['classes']), "R-primary:", sum(1 for t in ind if cls[t]['classes'][0] == 'R'))
keep = """independent-library-state memo-across-search-bounds effective-prices-in-memo memo-leaf-codes permissions-on-warm-memo memo-evidence-allowance tentative-reserve-and-work-accounting transitive-library-scope named-function-scope rewrite-scope-and-definedness inverse-evidence-and-interruption variable-and-literal-round-trip code-length-needs-available-name search-contract-boundaries hygienic-abstraction private-requirement-bindings cutoff-cannot-supply-a-counterexample contraction-review-interruption actual-enumeration-limits pullback-keeps-the-source-element-type parametric-selection priority-without-advice generator-reuse-preserves-draws""".split()
for k in keep:
    t = 'TEST-' + k.upper(); print(f"  keep {k}: HEAD={headres(t)} dyn={' '.join(Dy(t)) or '-'}")

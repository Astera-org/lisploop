import csv, collections
rows = [l.rstrip('\n').split('\t') for l in open('/tmp/claude-1000/s/059147338321/scratchpad/agents/x5/agenda-forms.tsv')]
# (start_line_inclusive, label, class) ; class: I=induction/proposal, D=decision(admission/pricing), S=schedule, C=cost cache/run infrastructure, P=persistence/state
bands = [
 (1,   'state structs, seeded PRNG/permutation', 'P'),
 (45,  'ticket queue + choose rule', 'S'),
 (62,  'initial agenda (catalog-first enqueue)', 'S'),
 (72,  'validation panel partition/rotation', 'D'),
 (92,  'archive and dictionary scopes (dependency closure, register, archive-options)', 'P'),
 (168, 'policy table load/save, trial summaries, dominance wrapper', 'D'),
 (190, 'acquisition: budgets, coverage ledger, counterexample memory, nominate', 'S'),
 (248, 'acquisition: regimes/witness grammars, attempt-case, learn-case', 'I'),
 (329, 'acquisition-mode bandit (Thompson over regimes)', 'S'),
 (375, 'campaign switches + view plumbing', 'D'),
 (409, 'price caches for campaigns (columns, module price, rotation reuse)', 'C'),
 (509, 'nomination by checked calls, groups, placements, unseen probes', 'D'),
 (592, 'campaign start/cohort pricing', 'D'),
 (631, 'archive sync, reset model on scope change', 'P'),
 (652, 'campaign finish/vote/next (admission and retirement state machine)', 'D'),
 (767, 'abstraction proposals (AU, fragments, factors, sections, callbacks)', 'I'),
 (858, 'probe questions: definedness, inverses, equations on an operator', 'I'),
 (1019,'guidance model pricing (screen/confirm, prefix cache, adopt)', 'D'),
 (1090,'orientations: dual charts / quotient solvers validate+propose', 'I'),
 (1173,'guidance proposals: inverse, equations, policy, vocabulary', 'D'),
 (1245,'guard pricing columns + omission trials + guard fitting', 'D'),
 (1314,'scheduler: initial-discovery, frontier/retries, replenish, curriculum stages', 'S'),
 (1413,'restore from checkpoint, with-workshop-model', 'P'),
 (1447,'dispatch, tallies, retry learning hook, discovery-step', 'S'),
 (1529,'depth-two lift questions, context nomination (X6 on the agenda)', 'I'),
]
tot = collections.OrderedDict(); cls = collections.Counter(); cnt = collections.Counter()
for s,e,n,kind,name in rows:
    s=int(s); n=int(n)
    band = [b for b in bands if b[0] <= s][-1]
    key=(band[0], band[1], band[2])
    tot[key] = tot.get(key,0)+n; cnt[key]+=1; cls[band[2]]+=n
for (s,label,c),n in tot.items():
    print(f'{s:5d} {c} {n:5d} lines {cnt[(s,label,c)]:3d} defs  {label}')
print(dict(cls), sum(cls.values()))

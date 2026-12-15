import re, sys, collections
from pathlib import Path
R = Path('/home/tlh24/lisploop/v2/gates/results/x5-frozen-20261212/v2/gates/results')
head = re.compile(r'^\(:step (\d+) :job :(\S+) :payload (\S+|\(.*?\)) :epoch (\d+) :round (\d+) :new-time (\S+) :cpu (\S+) :wall (\S+) :work (\d+) ')
def f(x): return float(x.replace('d','e'))
for run in sys.argv[1:]:
    kinds = collections.defaultdict(lambda: [0,0,0.0])
    byhour = collections.defaultdict(lambda: collections.defaultdict(lambda: [0,0]))
    cat = {}
    first_stream = None
    n=0
    solved_first=0; solve_jobs=0
    regimes = collections.Counter(); regime_hit = collections.Counter(); regime_work = collections.Counter()
    for line in open(R/run/'events.sexp'):
        m = head.match(line)
        if not m: print('bad', line[:100]); continue
        step, job, payload, epoch, rnd, nt, cpu, wall, work = m.groups()
        step=int(step); work=int(work); wall=f(wall); nt=f(nt)
        k = kinds[job]; k[0]+=1; k[1]+=work; k[2]+=nt
        hour = int((wall-nt)//3600)+1
        b = byhour[hour][job]; b[0]+=1; b[1]+=work
        if job=='solve':
            pm = re.match(r'\((\d+) (\d+) :(\S+)\)', payload)
            pid, level, mode = int(pm.group(1)), int(pm.group(2)), pm.group(3)
            st = re.search(r':details \(:status :(\S+) :learned (\S+) :regime :(\S+)', line)
            status, learned, regime = st.groups()
            regimes[(regime, pid<61)] += 1; regime_work[(regime, pid<61)] += work
            if status=='consistent' and learned!='nil':
                regime_hit[(regime, pid<61)] += 1
                if pid<61 and pid not in cat: cat[pid]=(step, round(wall,1), level, regime, work)
    print('==', run, 'jobs by kind (count, cells B, wall s):')
    tot = sum(v[1] for v in kinds.values()); totw = sum(v[2] for v in kinds.values())
    for k,v in sorted(kinds.items(), key=lambda kv:-kv[1][1]):
        print(f'  {k:12} {v[0]:6d} {v[1]/1e9:9.2f}B {100*v[1]/tot:5.1f}%  {v[2]:9.0f}s {100*v[2]/totw:5.1f}%')
    print('  total', tot/1e9, 'B', totw, 's')
    print('  hour-1 by kind:', {k:(v[0], round(v[1]/1e9,2)) for k,v in byhour[1].items()})
    print('  catalog solved:', len(cat), 'by step<=61:', sum(1 for v in cat.values() if v[0]<=61))
    late = sorted((v,k) for k,v in cat.items() if v[0]>61)
    print('  late catalog solves (step, wall, level, regime, work) id:', late)
    print('  solve regimes (regime, catalog?) jobs/hits/cellsB:', {k:(regimes[k], regime_hit[k], round(regime_work[k]/1e9,2)) for k in regimes})

import re, sys, collections
from pathlib import Path
R = Path('/home/tlh24/lisploop/v2/gates/results/x5-frozen-20261212/v2/gates/results')
for run in ('b1901','b2919','t1901','t2919'):
    seen=set(); firsts=[]
    for line in open(R/run/'events.sexp'):
        m = re.match(r'^\(:step (\d+) :job :solve :payload \((\d+) (\d+) :(\S+)\) .*?:wall (\S+) :work (\d+) ', line)
        if not m: continue
        step,pid,level,mode,wall,work = m.groups(); pid=int(pid)
        if pid<61 or pid in seen: continue
        seen.add(pid)
        st = re.search(r':details \(:status :(\S+) :learned (\S+) :regime :(\S+)', line).groups()
        firsts.append((int(step), float(wall.replace('d','e')), int(work), st[0]=='consistent' and st[1]!='nil', st[2]))
    out=[]
    for i in range(0,len(firsts),500):
        blk=firsts[i:i+500]
        out.append((len(blk), sum(b[3] for b in blk), round(sum(b[2] for b in blk)/1e9,2), round(sum(b[2] for b in blk if b[3])/max(1,sum(b[3] for b in blk))/1e3), int(blk[0][1]), int(blk[-1][1])))
    print(run, 'first visits', len(firsts), '(n, hits, cellsB, mean-cells-per-hit K, wall start, wall end):', out)

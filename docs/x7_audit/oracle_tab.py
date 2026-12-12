"""Table from oracle.lisp output: where the cells of the default search go.
usage: oracle_tab.py FILE..."""
import sys,re,collections
def plist(line):
    d={}
    for k in ('idx','cells','total','on','on-leaf','root-leaf','problems','on-problems'):
        m=re.search(r':%s (\d+)'%k,line); d[k]=int(m.group(1)) if m else 0
    d['verdict']=re.search(r':verdict :(\S+)',line).group(1)
    m=re.search(r':root-winner :?(\S+)',line); d['win']=m.group(1).lower() if m else 'nil'
    br=re.search(r':by-route \((.*)\)\)$',line)
    d['by']={a.lower():int(b) for a,b in re.findall(r'\(:?([A-Za-z-]+) \. (\d+)\)',br.group(1))} if br else {}
    return d
for f in sys.argv[1:]:
    rows=[plist(l) for l in open(f) if l.strip()]
    name=f.split('/')[-1].split('.')[0]
    solved=[r for r in rows if r['verdict'] in ('sound','impostor')]
    uns=[r for r in rows if r['verdict'] not in ('sound','impostor')]
    T=sum(r['cells'] for r in rows); Ts=sum(r['cells'] for r in solved)
    on=sum(r['on'] for r in solved); onleaf=sum(r['on-leaf'] for r in solved)
    print(f'== {name}: {len(rows)} tasks, {len(solved)} returned a program ({sum(r["verdict"]=="sound" for r in rows)} sound)')
    print(f'   cells, all tasks            {T:>16,}')
    print(f'   cells, tasks with no program {T-Ts:>15,}  ({100*(T-Ts)/T:.1f}% of all)')
    print(f'   cells, tasks with a program {Ts:>16,}')
    print(f'     on the answer             {on:>16,}  ({100*on/Ts:.2f}% of those; of which leaf route {onleaf:,})')
    print(f'     ratio total / on-answer   {Ts/max(1,on):>16.1f}x   (/2 for the confirmation rule: {Ts/max(1,2*on):.1f}x)')
    import statistics
    ratios=sorted(r['cells']/max(1,r['on']) for r in solved)
    print(f'     per-task ratio: median {statistics.median(ratios):.1f}x, quartiles {ratios[len(ratios)//4]:.1f}x .. {ratios[3*len(ratios)//4]:.1f}x')
    by=collections.Counter()
    for r in rows:
        for k,v in r['by'].items(): by[k]+=v
    print('   cells by route, all tasks:  '+', '.join(f'{k} {100*v/T:.1f}%' for k,v in by.most_common(8)))
    bys=collections.Counter()
    for r in solved:
        for k,v in r['by'].items(): bys[k]+=v
    print('   cells by route, with program: '+', '.join(f'{k} {100*v/max(1,Ts):.1f}%' for k,v in bys.most_common(8)))
    w=collections.Counter(r['win'] for r in solved)
    print('   route that won the root:    '+', '.join(f'{k} {v}' for k,v in w.most_common()))
    print(f'   problems posed per task: mean {sum(r["problems"] for r in rows)/len(rows):.1f}; on the answer: mean {sum(r["on-problems"] for r in solved)/max(1,len(solved)):.2f}')

import re, sys
def rd(p, n):
    out=[]
    for line in open(p):
        m = re.match(r'^\(:step (\d+) :job :(\S+) :payload (\S+|\(.*?\)) :epoch (\d+) :round (\d+) :new-time (\S+) :cpu (\S+) :wall (\S+) :work (\d+) ', line)
        st = re.search(r':details \(:status :(\S+) :learned (\S+) :regime :(\S+) :given (\d+) :winner (\S+)', line)
        out.append((int(m.group(1)), m.group(2), m.group(3), int(m.group(9)), float(m.group(8).replace('d','e')), st.groups() if st else None))
        if len(out)>=n: break
    return out
a = rd('/home/tlh24/lisploop/v2/gates/results/x5-frozen-20261212/v2/gates/results/b1901/events.sexp', 100)
b = rd('/tmp/claude-1000/s/059147338321/scratchpad/agents/x5/runs/default1901/events.sexp', 100)
same_job = sum(x[1:3]==y[1:3] for x,y in zip(a,b)); same_work = sum(x[1:4]==y[1:4] for x,y in zip(a,b))
print('steps', len(a), len(b), 'same job+payload', same_job, 'same job+payload+work', same_work)
sa = {x[2]:x for x in a if x[1]=='solve'}; sb={x[2]:x for x in b if x[1]=='solve'}
sol_a = {k for k,v in sa.items() if v[5] and v[5][0]=='consistent'}; sol_b = {k for k,v in sb.items() if v[5] and v[5][0]=='consistent'}
print('solve payloads solved frozen', len(sol_a), 'now', len(sol_b), 'only frozen', sorted(sol_a-sol_b), 'only now', sorted(sol_b-sol_a))
print('catalog pass (first 61): cells frozen', sum(x[3] for x in a[:61]), 'now', sum(x[3] for x in b[:61]), 'wall frozen', a[60][4], 'now', b[60][4])
print('first 100: cells frozen', sum(x[3] for x in a), 'now', sum(x[3] for x in b), 'wall', a[-1][4], b[-1][4])
import collections
print('kinds frozen', collections.Counter(x[1] for x in a), 'now', collections.Counter(x[1] for x in b))
for i in range(61, 75): print(a[i][:4], '|', b[i][:4])
wa = collections.Counter(v[5][4] for v in sa.values() if v[5] and v[5][0]=='consistent'); wb = collections.Counter(v[5][4] for v in sb.values() if v[5] and v[5][0]=='consistent')
print('winners frozen', dict(wa)); print('winners now   ', dict(wb))

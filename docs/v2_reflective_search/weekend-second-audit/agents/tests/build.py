import re, collections, json
W='/tmp/claude-1000/s/059147338321/scratchpad/work/v2/tests/'
NEW="abstraction agenda bindings context coordinates demand forest function-space obligations observations positions productions required retries schemes sections separators transfer transport uniform validation witness".split()
head={}
for l in open('percheck_head.tsv'):
    p=l.rstrip('\n').split('\t')
    if p[0]!='TOTAL': head[p[1]]=(int(p[2]),float(p[4]))
work=collections.OrderedDict()
for l in open('percheck_work.tsv'):
    p=l.rstrip('\n').split('\t')
    if p[0]!='TOTAL': work[p[1]]=(p[0],int(p[2]),float(p[4]))
onhead={}
for l in open('worktests_on_head.tsv'):
    p=l.rstrip('\n').split('\t')
    if len(p)>=6: onhead[p[1]]=(int(p[2]),int(p[3]),int(p[4]),p[5])
st={};dy={}
for l in open('deps_table.tsv'):
    p=l.rstrip('\n').split('\t'); st[p[1]]=p[3]; dy[p[1]]=p[4]
dates={}
for l in open('test_dates.tsv'):
    p=l.rstrip('\n').split('\t'); dates[p[1]]=p[2]
flags={}
for l in open('flags_table.tsv'):
    p=l.rstrip('\n').split('\t'); flags[p[1]]=p[2]
lines={}
for f in set(v[0] for v in work.values()):
    for i,l in enumerate(open(W+f+'.lisp'),1):
        m=re.match(r'\(deftest ([^\s)]+)',l)
        if m: lines['TEST-'+m.group(1).upper()[5:] if m.group(1).upper().startswith('TEST-') else m.group(1).upper()]=(f,i)
cls=collections.OrderedDict(); cur=None
for l in open('classes.txt'):
    l=l.rstrip('\n')
    if l.startswith('## '): cur=l[3:]; continue
    if l.startswith('#') or not l.strip(): continue
    p=[x.strip() for x in l.split('|')]
    assert len(p)==7, l
    cls['TEST-'+p[0].upper()]=dict(file=cur,classes=p[1],depth=p[2],inv=p[3],origin=p[4],ke=p[5],note=p[6])
newtests=[t for t in work if t not in head]
missing=[t for t in newtests if t not in cls]; extra=[t for t in cls if t not in newtests]
wrongfile=[t for t in cls if t in work and work[t][0]!=cls[t]['file']]
print("new tests",len(newtests),"classified",len(cls),"missing",missing,"extra",extra,"wrongfile",wrongfile)
files="codec algebra kernel phase2 x7 discovery observations demand bindings required productions interface".split()
# counts
def tab(key):
    rows=[]
    for f in files:
        ts=[t for t in cls if cls[t]['file']==f]
        rows.append((f,len(ts),key(ts)))
    return rows
letters='CRMN'
print("\nper file: tests | carrying C R M N | primary C R M N | depth D S")
tot=collections.Counter(); totp=collections.Counter(); totd=collections.Counter(); n=0
out=[]
for f in files:
    ts=[t for t in cls if cls[t]['file']==f]
    c=collections.Counter(); p=collections.Counter(); d=collections.Counter()
    for t in ts:
        for ch in cls[t]['classes']: c[ch]+=1
        p[cls[t]['classes'][0]]+=1; d[cls[t]['depth']]+=1
    tot+=c; totp+=p; totd+=d; n+=len(ts)
    chk=sum(work[t][1] for t in ts); sec=sum(work[t][2] for t in ts)
    row=(f,len(ts),[c[x] for x in letters],[p[x] for x in letters],d['D'],d['S'],chk,sec)
    out.append(row); print(row)
print(('ALL',n,[tot[x] for x in letters],[totp[x] for x in letters],totd['D'],totd['S']))
only=collections.Counter(''.join(sorted(cls[t]['classes'])) for t in cls)
print("letter sets:",only.most_common())
# R list
R=[t for t in cls if 'R' in cls[t]['classes']]
print("\nR tests:",len(R),"origin",collections.Counter(cls[t]['origin'] for t in R),"KE",collections.Counter(cls[t]['ke'] for t in R))
print("origin x KE",collections.Counter((cls[t]['origin'],cls[t]['ke']) for t in R))
print("R by invariant",collections.Counter(cls[t]['inv'] for t in R))
print("all by invariant",collections.Counter(cls[t]['inv'] for t in cls))
print("C by invariant",collections.Counter(cls[t]['inv'] for t in cls if 'C' in cls[t]['classes']))
# independence
ind=[t for t in cls if dy[t]=='-' ]
print("\nnew tests executing no new module:",len(ind),collections.Counter(cls[t]['classes'][0] for t in ind))
indst=[t for t in cls if st[t]=='-']
print("no static ref:",len(indst))
# module map
mod_static=collections.OrderedDict((m,[t for t in cls if m in st[t].split(',')]) for m in NEW)
mod_dyn=collections.OrderedDict((m,[t for t in cls if m in [x.split(':')[0] for x in dy[t].split(',')]]) for m in NEW)
for m in NEW:
    s=mod_static[m]; d=mod_dyn[m]
    excl=[t for t in s if all(x==m for x in st[t].split(','))]
    print(f"{m:15s} static {len(s):3d} (only this module: {len(excl):3d}) dynamic {len(d):3d}  primary: {dict(collections.Counter(cls[t]['classes'][0] for t in s))}")
json.dump(dict(cls=cls,work=work,head=head,onhead=onhead,st=st,dy=dy,dates=dates,flags=flags,lines=lines,files=files,NEW=NEW),open('merged.json','w'))
# switch-gated
sw=[t for t in cls if flags.get(t,'-')!='-']
print("tests turning on a new default-off switch:",len(sw))
# N tests
print("N:",len([t for t in cls if 'N' in cls[t]['classes']]))

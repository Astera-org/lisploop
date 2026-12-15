import re, glob, collections, os
W='/tmp/claude-1000/s/059147338321/scratchpad/work/v2/'; H='/tmp/claude-1000/s/059147338321/scratchpad/head/v2/'
def defvars(root):
    d={}
    for f in glob.glob(root+'*.lisp'):
        for m in re.finditer(r'^\(def(?:var|parameter) (\*[^\s)]+\*)\s*([^\s)]*)', open(f).read(), re.M):
            d[m.group(1)]=(os.path.basename(f)[:-5], m.group(2))
    return d
w=defvars(W); h=defvars(H)
new={k:v for k,v in w.items() if k not in h}
print("defvars: HEAD", len(h), "work", len(w), "new", len(new), "of which default NIL/absent:", sum(1 for v in new.values() if v[1] in ('nil','')))
head=set(l.split('\t')[1] for l in open('percheck_head.tsv') if not l.startswith('TOTAL'))
# split tests files into forms by deftest
tests=collections.OrderedDict(); helpers={}
for name in "codec algebra kernel phase2 x7 discovery observations demand bindings required productions interface".split():
    src=open(W+'tests/'+name+'.lisp').read()
    parts=re.split(r'^(?=\((?:deftest|defun) )', src, flags=re.M)
    for p in parts:
        m=re.match(r'\((deftest|defun) ([^\s)]+)', p)
        if not m: continue
        if m.group(1)=='deftest': tests[m.group(2).upper()]=(name,p)
        else: helpers[m.group(2)]=p
def body(t):
    name,p=tests[t]; seen=set(); out=p
    changed=True
    while changed:
        changed=False
        for hname,hp in helpers.items():
            if hname not in seen and re.search(r'[(\s\']'+re.escape(hname)+r'[\s)]', out):
                seen.add(hname); out+=hp; changed=True
    return out
rows=[]
cnt=collections.Counter(); offcnt=collections.Counter()
for t in tests:
    if t in head: continue
    b=body(t)
    fl=sorted(set(re.findall(r'\*[a-z0-9-]+\*', b)) & set(new))
    off=[f for f in fl if new[f][1] in ('nil','')]
    meters=[f for f in fl if f.endswith('-meter*') or f in ('*index-counts*','*linear-meter*')]
    switches=[f for f in off if f not in meters and f not in ('*scope-policy*','*witness-ops*','*reserved-inputs*','*validation-uses*','*validation-prices*','*refutation-book*','*refinement-fits*','*position-table*','*verification-ledger*','*function-laws*','*call-contexts*')]
    rows.append((tests[t][0],t,fl,switches))
    for f in switches: offcnt[f]+=1
n=len(rows); withsw=sum(1 for r in rows if r[3])
print("new tests:", n, "| bind at least one NEW default-off switch:", withsw)
print("by file:", collections.Counter(r[0] for r in rows if r[3]))
print("switch -> #new tests that turn it on:"); 
for k,v in offcnt.most_common(): print("  ",k,v,"default",new[k][1] or '(unbound)', new[k][0])
with open('flags_table.tsv','w') as f:
    for r in rows: f.write(f"{r[0]}\t{r[1]}\t{','.join(r[3]) or '-'}\t{','.join(r[2]) or '-'}\n")

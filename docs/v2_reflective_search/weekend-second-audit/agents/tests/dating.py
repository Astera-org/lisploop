import json, re, collections, datetime
F='/tmp/claude-1000/s/059147338321/scratchpad/agents/forensics/'
head=set(l.split('\t')[1] for l in open('percheck_head.tsv') if not l.startswith('TOTAL'))
order=[(l.split('\t')[0], l.split('\t')[1]) for l in open('percheck_work.tsv') if not l.startswith('TOTAL')]
new=[(f,t) for f,t in order if t not in head]
names={t.lower():(f,t) for f,t in new}
first={}; count=collections.Counter()
calls=[]
for l in open(F+'tool_calls.jsonl'):
    d=json.loads(l); inp=d.get('input') or ''
    if 'deftest' not in inp and 'test-' not in inp: continue
    for m in re.finditer(r'deftest\s+(test-[a-z0-9-]+)', inp):
        n=m.group(1)
        if n in names:
            count[n]+=1
            if n not in first: first[n]=(d['ts'], d['line'])
msgs=[json.loads(l) for l in open(F+'assistant_msgs.jsonl')]
def pst(ts):
    t=datetime.datetime.strptime(ts[:19],'%Y-%m-%dT%H:%M:%S')-datetime.timedelta(hours=8)
    return t.strftime('%d %H:%M')
out=open('test_dates.tsv','w')
missing=[]
for f,t in new:
    n=t.lower()
    if n not in first: missing.append(t); out.write(f"{f}\t{t}\t?\t?\t\n"); continue
    ts,line=first[n]
    prev=[m for m in msgs if m['line']<line][-2:]
    txt=' || '.join((pst(m['ts'])+' '+m['text'].replace('\n',' ')[:420]) for m in prev)
    out.write(f"{f}\t{t}\t{pst(ts)}\t{count[n]}\t{txt}\n")
print("dated", len(first), "missing", len(missing), missing[:40])
# histogram by 4-hour block
h=collections.Counter()
for n,(ts,line) in first.items():
    t=datetime.datetime.strptime(ts[:19],'%Y-%m-%dT%H:%M:%S')-datetime.timedelta(hours=8)
    h[t.strftime('%d ')+f"{(t.hour//4)*4:02d}h"]+=1
for k in sorted(h): print(k, h[k])

"""Match hidden and revealed calls at each transition. Validate all trial receipts."""
import argparse
import runpy
from collections import defaultdict
from pathlib import Path

tools = runpy.run_path(str(Path(__file__).with_name('demand-service.py')))
stats, read, write, ok, wrong = (tools[k] for k in ('stats','inspect','write','ok','wrong'))


def trials(folder, bound, methods, n):
    cases = defaultdict(dict)
    for file in sorted(folder.glob("*.tsv")):
        for r in read(file):
            tag, i, method = r['suite'], int(r['i']), r['method']
            assert tag in ('trace','last') and 1 <= i <= n and method in methods
            choices = cases[tag, i]
            assert method not in choices and 0 <= int(r["d-paid"]) <= int(r["work"]) <= bound
            assert int(r['work']) <= int(r['paid']) and r['verdict'] != 'defect'
            assert r['d-unverified']=='0'
            assert 0 <= int(r['far']) <= 96 and 0 <= int(r['near']) <= 96
            if ok(r) or wrong(r):
                assert r['program'] != 'none' and (int(r['near'])==int(r['far'])==96) == ok(r)
            if method in ('off','skip','shadow'):
                assert r['d-hit']=='0'
            choices[method] = r
    assert len(cases)==2*n
    for (tag,i), rows in cases.items():
        assert set(rows)==set(methods)
        if 'shadow' in rows and rows['feedback']['d-hit']=='0':
            assert {**rows['feedback'],'method':'shadow'}==rows['shadow']
        assert all(r['size']==cases["last",i]["off"]["size"] for r in rows.values())
    return cases


def describe(name, first, last, pairs):
    row=stats(name, last, pairs)
    row.update(base=first, base_checked=sum(ok(a) for a,b in pairs),
               base_wrong=sum(wrong(a) for a,b in pairs),
               base_paid=sum(int(a['paid']) for a,b in pairs),
               base_work=sum(int(a['work']) for a,b in pairs),
               cheaper=sum(ok(a) and ok(b) and int(a['work'])>int(b['work']) for a,b in pairs),
               dearer=sum(ok(a) and ok(b) and int(a['work'])<int(b['work']) for a,b in pairs),
               different_work=sum(a['work']!=b['work'] for a,b in pairs),
               wide_only=sum(wrong(b) and int(b['near'])==96 for a,b in pairs),
               length=sum(int(b['length']) for a,b in pairs if ok(b)),
               judge=sum(int(b['judge']) for a,b in pairs))
    return row


def band(size):
    return '3-5' if size<=5 else '6-7' if size<=7 else '8-9'


def report(o):
    cases=trials(o.folder/'trials',o.budget,o.arms,o.n)
    parts=defaultdict(list)
    changes=[]
    contrasts=[("off",m) for m in o.arms]+[tuple(k.split('/')) for k in o.pairs]
    for (tag,i),rows in sorted(cases.items()):
        for base,m in contrasts:
            a,b=rows[base],rows[m]
            size = int(b["size"])
            if o.guard_groups:
                group = ("item","state","fault")[(i-1)//64]
                assert size == (7 if group=="fault" else 8) + 2*((i-1)//32%2)
                labels = (tag, tag+'/'+group, tag+'/'+group+'/'+str(size))
            else:
                labels = (tag, tag+'/'+band(size))
            for label in labels:
                parts[label,base,m].append((a,b))
            if (a['program'],a['verdict'])!=(b['program'],b['verdict']):
                changes.append({**b, **{'base-'+k:a[k] for k in ('method','program','verdict','work','winner')}})
    write(o.folder/'decisions.tsv',changes)
    write(o.folder/'contrasts.tsv',[describe(*key,v) for key,v in parts.items()])


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("folder",type=Path)
    p.add_argument("--n",type=int,default=128)
    p.add_argument("--guard-groups",action="store_true",help="Six groups from make-guards.py in order.")
    p.add_argument("--budget",type=int,default=5000000)
    p.add_argument("--arms",nargs="+",default="off feedback priority only skip shadow".split())
    p.add_argument("--pairs",nargs="*",default=["shadow/feedback","skip/only","only/priority"])
    report(p.parse_args())

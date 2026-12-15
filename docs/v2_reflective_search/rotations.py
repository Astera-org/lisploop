"""Check complete journals, restored releases and prices after panel rotation."""

from argparse import ArgumentParser
from collections import Counter
from itertools import product
import json
from pathlib import Path
import re
import runpy
from types import SimpleNamespace

HERE = Path(__file__).resolve().parent
M = runpy.run_path(str(HERE / 'inference.py'))
check = runpy.run_path(str(HERE/'check_resume.py'))['check']
parts = ('campaign', 'ablate')


def path(kernel, name):
    return kernel / 'gates/results' / name


def verified(kernel, name, seed, relations, restart_after=141):
    run = path(kernel, name)
    tools = runpy.run_path(str(kernel / 'gates/x5.py'))
    raw = (run/'manifest.json').read_text()
    p = json.loads(raw)['settings']
    assert p['staged'] and p['seed']==seed and p['relations']==relations
    assert p['admission']=='witness-first' and p['split'] and p['packed'] and p['acquisition']=='roots'
    doc, key = tools['fingerprint'](SimpleNamespace(sbcl='sbcl', **p))
    assert doc==raw
    end = (run/'events.sexp').stat().st_size
    assert 0 < tools['verify_checkpoint'](run/'pass1.sexp') < end
    assert tools['verify_checkpoint'](run/'state.sexp')==end
    proc = [json.loads(l) for l in (run/'process.jsonl').read_text().splitlines()]
    assert all(not x['status'] and not x['seconds'] for x in proc)
    if name.startswith('restart'):
        assert [(x['steps'],x['resume']) for x in proc] == [(restart_after,False),(0,True)]
    else:
        assert len(proc)==1 and not (proc[0]['steps'] or proc[0]['resume'])
    return key,p,round(sum(x['cpu'] for x in proc),3)


def state(run, phase, key, trained):
    raw, = M['canonical'](run/(phase+'.sexp'))
    assert key.encode() in raw and b' :campaign nil :model-price ' in raw
    # The full state must agree except for the certificate itself, its
    # charge, the number of trials actually executed and the source ID.
    data = re.sub(rb' :identity .*? :seed ',b' :seed ',raw,count=1)
    data = re.sub(rb' :ledger .*? :jobs ',b' :jobs ',data,count=1)
    data = re.sub(rb' :statistics .*? :round ',b' :round ',data,count=1)
    trials = int(re.search(rb' :trials (\d+) :campaign nil ',data)[1])
    data = re.sub(rb' :trials \d+ :campaign nil ',b' :campaign nil ',data,count=1)
    saved = re.search(rb' :module-price (.*?) :catalog-complete ',data)
    extra = 0
    if saved:
        assert trained and key.encode() in saved[1]
        assert len(re.findall(rb'\(:(?:checked|miss|wrong) \. \d+\)',saved[1]))==64
        extra = len(saved[1])-len(b'nil')
        data = data[:saved.start()] + b' :catalog-complete ' + data[saved.end():]
    return data,trials,extra


def compare(before, after, arm, seed, journal):
    name = arm+str(seed)
    left,right = [path(root,name) for root in (before,after)]
    prev,settings,old_cpu = verified(before,name,seed,arm=='rel')
    now,target,cpu = verified(after,name,seed,arm=='rel')
    assert settings==target and prev!=now
    events = [M['canonical'](x/'events.sexp') for x in (left,right)]
    costs = Counter(), Counter()
    count,hits = 0,0
    for step,(a,b) in enumerate(zip(*events,strict=True),1):
        kind = re.search(rb' :job :([^ ]+)',a)[1].decode()
        reuse = re.findall(rb'\(:module-reuse \. (\d+)\)',b)
        assert not reuse or (kind=='campaign' and reuse==[b'64'])
        hits += len(reuse)
        count += kind=='campaign'
        work = []
        for price,line in zip(costs,(a,b)):
            work.append(int(re.search(rb' :work (\d+)',line)[1]))
            price[kind] += work[-1]
            assert sum(price.values())==int(re.search(rb' :total (\d+) :archive ',line)[1])
        x,y = (re.sub(rb' :total \d+ :archive ',b' :archive ',s) for s in (a,b))
        if kind in parts:
            if kind=='campaign' or work[0]!=work[1]:
                journal.append(dict(run=name,step=step,job=kind,carry=int(bool(reuse)),
                                    old=work[0],new=work[1],saved=work[0]-work[1]))
            x,y = (re.sub(rb' :work \d+ :counts .*? :archive ',b' :archive ',s) for s in (x,y))
        # Includes the verdict, ordered prices and supervision as well as
        # generation, policy choices, budgets and all other charges.
        assert x==y,(name,step)
    assert hits==count-1
    extra = 0
    for phase in M['PHASES']:
        x,n,_ = state(left,phase,prev,False)
        y,m,size = state(right,phase,now,True)
        extra=max(extra,size)
        upto = int(re.search(rb' :steps (\d+)',x)[1])
        prior = sum(1 for line in events[1][:upto] if b'(:module-reuse . ' in line)
        assert x==y and n-m==prior, (name,phase,n,m,prior)
    old,new = map(lambda p:sum(p.values()),costs)
    c,d = costs
    return dict(run=name,jobs=len(events[0]),campaigns=count,reused=hits,old=old,new=new,
                saved=old-new,entry_before=c['campaign'],entry_after=d['campaign'],
                ablate_before=c['ablate'],ablate_after=d['ablate'],
                other=new-d['campaign']-d['ablate'],extra=extra,old_cpu=old_cpu,cpu=cpu)


def main(o):
    rows, details = [], []
    for arm,seed in product(('basic','rel'),M['SEEDS']):
        row = compare(o.before,o.after,arm,seed,details)
        print(row,flush=True)
        rows.append(row)
    verified(o.after,'restart12409',12409,False)
    check(path(o.after,'basic12409'),path(o.after,'restart12409'))
    o.out.mkdir(parents=True,exist_ok=True)
    M['save'](o.out/'training.tsv',rows)
    M['save'](o.out/'jobs.tsv',details)
    if o.pack:
        o.pack.mkdir(parents=True)
        for tag,root in [('fresh',o.before),('rotate',o.after)]:
            names = [r['run'] for r in rows] + (['restart12409'] if tag=='rotate' else [])
            for name in names:
                M['RR']['X5']['pack'](path(root,name),o.pack/f'{tag}-{name}.tar.xz',
                                      M['PHASES'],training_only=True)


if __name__=='__main__':
    cli=ArgumentParser(description=__doc__)
    cli.add_argument('before',type=Path)
    cli.add_argument('after',type=Path)
    cli.add_argument('out',type=Path)
    cli.add_argument('--pack',type=Path)
    main(cli.parse_args())

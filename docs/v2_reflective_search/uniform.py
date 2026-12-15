"""Cross-check the integrated position index and full-policy comparisons."""
import argparse
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
import csv
from pathlib import Path
from runpy import run_path
from subprocess import run
import sys

HERE = Path(__file__).resolve().parent
PREVIOUS = HERE/'results/transitions'
CARRIERS = HERE/'results/carriers'
COMMON = run_path(str(HERE/'carriers.py'))


def trials():
    for mode in ['proposal','solve','carrier','closure']:
        for arm in ['base','table']:
            for model in COMMON['MODELS']:
                for scope in ['active','roots']:
                    if mode!='closure' or scope=='active':
                        yield model,scope,mode,arm


def stem(model,scope,mode,arm):
    tag = 'un1fix' if mode=='closure' else 'un1'
    return '-'.join([tag,model,scope,mode,arm])


def execute(o,q):
    model,scope,mode,arm = q
    script = 'uniform-replay' if mode=='closure' else 'uniform-trial'
    path = o.folder/stem(*q)
    state = o.work/'x5/v2/gates/results'/model/'h01.sexp'
    data = o.carrier/'carrier.sexp' if mode=='carrier' else o.stream
    with path.with_suffix('.tsv').open('w') as out,path.with_suffix('.log').open('w') as err:
        run(['sbcl','--dynamic-space-size','7800','--script',HERE/(script+'.lisp'),
             state.resolve(),scope,mode,arm,data.resolve()],
             cwd=o.work/'uniform1/v2',stdout=out,stderr=err,check=True)


def read(path):
    return list(csv.DictReader(COMMON['raw'](path).splitlines(),delimiter='\t'))


def load(root,q):
    model,scope,mode,arm = q
    name = root/stem(*q)
    data = read(name.with_suffix('.tsv'))
    setups = {}
    for line in COMMON['raw'](name.with_suffix('.log')).splitlines():
        label,s,a,setup,n,names = line.split('\t')
        assert scope==s and arm==a and label not in setups
        ops = names.split(',') if names else []
        assert len(ops)==len(set(ops)) and (arm=='table')==(int(n)>0)
        setups[label] = (int(setup),len(ops),int(n))
    proposals = mode in ('closure','proposal')
    expected = dict(bool=60,tuple=60,seq=60) if mode=='carrier' else (
        dict(early=192,new=384) if proposals else dict(new=384))
    seen = Counter()
    for r in data:
        k = r['panel']
        assert seen[k]==int(r['id']) and r['arm']==arm
        seen[k]+=1
        assert setups[k if mode=='carrier' else mode][:2]==(int(r['setup']),int(r['grammar']))
        assert 0<=int(r['search'])<=(1250000 if proposals else 2000000)
        assert int(r['charged'])>=int(r['search'])
        if proposals:
            assert r['charged']==r['search'] and r['winner']=='proposal'
        else:
            assert r['status'] in ('solved','unsolved','partial','underdetermined'),r['status']
        fit = r['status'] in ('solved','fit')
        assert fit==(int(r['ordinary'])!=0)==(int(r['judge'])!=0)
        assert (fit and mode=='carrier')==(int(r['wide'])!=0)
        r['result'] = int(r['ordinary'])
        if mode=='carrier':
            r['result'] = min(r['result'],int(r['wide']))
        assert r['result'] in (-1,0,1)
    assert seen==expected
    return data,setups


def crosscheck(q,rows):
    m,s,mode,arm = q
    if mode=='closure' or (mode=='proposal' and s=='roots'):
        old = f'tr2-{m}-{s}-base' if arm=='base' else f'sh1-{m}-{s}-continued'
        prior = read(PREVIOUS/(old+'.tsv'))
        for i,(a,b) in enumerate(zip(prior,rows,strict=True)):
            for k in ['panel','id','grammar','status','judge','candidates','classes','rows',
                      'index','specialize','move','program','work','checked']:
                assert a[k]==b[{'checked':'ordinary','work':'search'}.get(k,k)],(q,i,k,a[k],b)
    if mode=='carrier' and arm=='base':
        prior = read(CARRIERS/f'carr1-{m}-lift-{s}.tsv')
        for i,(a,b) in enumerate(zip(prior,rows,strict=True)):
            for k in ['id','status','judge','winner','program','search','charged','ordinary','wide','carrier','names']:
                assert a[k]==b[{'carrier':'panel','names':'grammar'}.get(k,k)],(q,i,k,a[k],b)


def report(model,scope,mode,panel,arm,ref,a,b,setup):
    pair = [(r,s) for r,s in zip(a,b,strict=True) if panel in ('all',r['panel'])]
    hits = [(r,s) for r,s in pair if r['result']==s['result']==1]
    return dict(model=model,scope=scope,mode=mode,panel=panel,arm=arm,reference=ref,n=len(pair),
                setup=sum(p[0] for p in setup.values()),indexed=sum(p[2] for p in setup.values()),
                checked=sum(s['result']==1 for r,s in pair),wrong=sum(s['result']==-1 for r,s in pair),
                gain=sum(s['result']==1 and r['result']!=1 for r,s in pair),
                loss=sum(r['result']==1 and s['result']!=1 for r,s in pair),
                new_wrong=sum(s['result']==-1 and r['result']!=-1 for r,s in pair),
                fixed=sum(s['result']!=-1 and r['result']==-1 for r,s in pair),
                common=len(hits),prior=sum(int(r['charged']) for r,s in hits),
                current=sum(int(s['charged']) for r,s in hits),
                different=sum(r['program']!=s['program'] for r,s in pair),
                won=sum(s['winner']=='witness' and s['result']==1 for r,s in pair),
                saved=sum(int(r['charged'])-int(s['charged']) for r,s in pair),
                **{k:sum(int(s[k]) for r,s in pair) for k in
                   ['search','charged','judge','index','specialize','move','cpu-us']})


def aggregate(o):
    results = {}
    for q in trials():
        model,scope,mode,arm = q
        data,setup = load(o.folder,q)
        crosscheck(q,data)
        if o.compare:
            old,code = load(o.compare,q)
            assert code==setup
            COMMON['equivalent'](data,old)
        results[q] = data
        base = results[model,scope,mode,'base']
        for p in ['early','new'] if mode in ('proposal','closure') else ['all']:
            yield report(model,scope,mode,p,arm,'base',base,data,setup)
            if mode=='closure':
                strict = results[model,scope,'proposal',arm]
                yield report(model,scope,mode,p,arm,'restricted',strict,data,setup)


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('folder',type=Path)
    ap.add_argument('--work',type=Path)
    ap.add_argument('--stream',type=Path)
    ap.add_argument('--carrier',type=Path)
    ap.add_argument('--compare',type=Path)
    ap.add_argument('--jobs',type=int,default=3)
    o = ap.parse_args()
    if o.work:
        assert o.stream and o.carrier
        o.folder.mkdir(parents=True,exist_ok=True)
        with ThreadPoolExecutor(o.jobs) as pool:
            list(pool.map(lambda q: execute(o,q),trials()))
    data = list(aggregate(o))
    out = csv.DictWriter(sys.stdout,fieldnames=data[0],delimiter='\t',lineterminator='\n')
    out.writeheader()
    out.writerows(data)


if __name__=='__main__':
    main()

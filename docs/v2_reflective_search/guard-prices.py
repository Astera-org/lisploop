"""Check every guard label and model decision on restored X5 releases."""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from itertools import product
import json
from pathlib import Path
import re
import runpy
import subprocess
import tarfile
from types import SimpleNamespace

HERE = Path(__file__).resolve().parent
M = runpy.run_path(str(HERE / 'inference.py'))
X5 = M['RR']['X5']
MODES = ('full','share','restart')
METRICS = 'names passive total hits misses base_bytes added_bytes reload guards kept cpu_us'.split()


def cases():
    return list(product(M['SEEDS'], M['PHASES'], ('basic','rel')))


def runpath(kernel, seed):
    return kernel / 'gates/results' / ('rel' + str(seed))


def verify(kernel,seed):
    x5 = runpy.run_path(str(kernel / 'gates/x5.py'))
    run = runpath(kernel,seed)
    raw = (run / 'manifest.json').read_text()
    args = json.loads(raw)['settings']
    assert args['seed']==seed and args['staged'] and args['split'] and args['relations']
    data,key = x5['fingerprint'](SimpleNamespace(sbcl='sbcl', **args))
    assert data==raw
    end = (run/'events.sexp').stat().st_size
    assert x5['verify_checkpoint'](run/'pass1.sexp') < end
    assert x5['verify_checkpoint'](run/'state.sexp') == end
    proc = json.loads((run/'process.jsonl').read_text())
    assert not any(proc[k] for k in ('resume','seconds','steps','status'))
    return key,args


def contrast(o,seed):
    base,cached = [runpath(p,seed) for p in (o.source,o.kernel)]
    prior,opts = verify(o.source,seed)
    identity,new = verify(o.kernel,seed)
    assert new == opts
    for phase in M['PHASES']:
        left,right = [M['canonical'](d / (phase+'.sexp'))[0] for d in (base,cached)]
        assert prior.encode() in left and identity.encode() in right
        def clean(text):
            # Keep the deployed object, learned predicates, pending jobs,
            # estimates, attempt histories and every stored paired price.
            text = re.sub(rb' :identity .*? :seed ', b' :seed ', text, count=1)
            text = re.sub(rb' :ledger .*? :jobs ', b' :jobs ', text, count=1)
            text = re.sub(rb' :statistics .*? :round ', b' :round ', text, count=1)
            return text.replace(b' :guard-prices nil', b'')
        assert clean(left)==clean(right), (seed,phase)
    old,now = [M['canonical'](d / 'events.sexp') for d in (base,cached)]
    cost = [0,0]
    paid = [0,0]
    count, changed, hits, misses = 0,0,0,0
    for a,b in zip(old,now,strict=True):
        guard = b' :job :guards ' in a
        for j, event in enumerate((a,b)):
            work = int(re.search(rb' :work (\d+)',event)[1])
            cost[j] += work
            assert cost[j] == int(re.search(rb' :total (\d+) :archive',event)[1])
            if guard:
                paid[j] += work
        # Outside the guard jobs only the running total may differ.
        x,y = (re.sub(rb' :total \d+ :archive',b' :archive',e) for e in (a,b))
        if guard:
            count += 1
            changed += x!=y
            hits += sum(map(int,re.findall(rb'\(:price-hit \. (\d+)\)',b)))
            misses += sum(map(int,re.findall(rb'\(:price-miss \. (\d+)\)',b)))
            x,y = (re.sub(rb' :work \d+ :counts .*? :archive',b' :archive',e) for e in (x,y))
        assert x==y,(seed,x[:89],y[:89])
    assert cost[0]-cost[1] == paid[0]-paid[1]
    return dict(seed=seed,jobs=len(old),guard_jobs=count,changed_cost=changed,
                old=cost[0],new=cost[1],saved=cost[0]-cost[1],
                guard_before=paid[0],guard_after=paid[1],hits=hits,misses=misses)


def measure(o, case):
    seed,phase,method = case
    price = verify(o.source,seed)[0]
    src = runpath(o.source,seed)/(phase+'.sexp')
    for mode in MODES:
        target = o.folder/f'{seed}-{phase}-{method}-{mode}'
        with target.with_suffix('.txt').open('x') as out, target.with_suffix('.err').open('x') as err:
            cmd = ['sbcl','--dynamic-space-size','8000','--script',HERE/'guard-prices.lisp',
                    src,price,method,mode,target.with_suffix('.sexp')]
            subprocess.run(cmd,cwd=o.kernel,stdout=out,stderr=err,check=True)
        print(target.name,flush=True)


def report(o):
    paired,details = [],[]
    o.out.mkdir(parents=True,exist_ok=True)
    if o.pack:
        o.pack.mkdir(parents=True)
    for seed,phase,method in cases():
        data = {}
        raw = None
        for mode in MODES:
            name = f'{seed}-{phase}-{method}-{mode}'
            p = o.folder/name
            assert not p.with_suffix('.err').read_bytes()
            label,order,*metrics = p.with_suffix('.txt').read_text().split()
            assert label==mode and int(order)==seed
            d = data[mode] = dict(zip(METRICS,map(int,metrics),strict=True))
            obs = p.with_suffix('.sexp').read_bytes()
            if raw is None:
                raw = obs
            assert raw==obs, name
            assert obs.count(b' :observations ')==d['names']+1 and obs.count(b':trials-after')==1
            # Count only the complete passive panels here. Later guidance
            # comparisons can end early with skipped cases.
            n = (d['names']+1)*64
            assert len(re.findall(rb'\(:(?:wrong|miss|checked) \. \d+\)',obs.split(b' :trials-before')[0]))==n
            assert (b':keep t' in obs) == bool(d['kept'])
            details.append(dict(seed=seed,phase=phase,method=method,mode=mode,**d,
                                digest=sha256(obs).hexdigest()))
        a,b,c = (data[k] for k in MODES)
        assert all(b[k]==c[k] for k in METRICS if k not in ('reload','cpu_us'))
        assert not (a['hits'] or a['misses'] or a['added_bytes'])
        assert a['total']-b['total']==a['passive']-b['passive']
        paired.append(dict(seed=seed,phase=phase,method=method,names=a['names'],cases=n,
                           hits=b['hits'],misses=b['misses'],before=a['passive'],after=b['passive'],
                           saved=a['total']-b['total'],old_cpu_us=a['cpu_us'],new_cpu_us=b['cpu_us'],
                           extra=b['added_bytes'],kept=b['kept'],guards=b['guards']))
    M['save'](o.out/'panels.tsv',paired)
    M['save'](o.out/'measurements.tsv',details)
    M['save'](o.out/'training.tsv',[contrast(o,s) for s in M['SEEDS']])
    if o.pack:
        for seed in M['SEEDS']:
            X5['pack'](runpath(o.kernel,seed),o.pack/f'rel{seed}.tar.xz',M['PHASES'],training_only=True)
        with tarfile.open(o.pack/'panels.tar.xz','x:xz') as archive:
            for f in sorted(o.folder.iterdir()):
                if f.suffix in {'.sexp','.err','.txt'}:
                    m = tarfile.TarInfo(f.name)
                    m.size = f.stat().st_size
                    with f.open('rb') as stream:
                        archive.addfile(m,stream)


if __name__=='__main__':
    cli = ArgumentParser(description=__doc__)
    cli.add_argument('source',type=Path,help='priority-directA/v2')
    cli.add_argument('kernel',type=Path,help='guardPrices/v2')
    cli.add_argument('folder',type=Path)
    cli.add_argument('--jobs',type=int,default=1)
    cli.add_argument('--out',type=Path)
    cli.add_argument('--pack',type=Path)
    arg = cli.parse_args()
    if arg.out:
        report(arg)
    else:
        arg.folder = arg.folder.resolve()
        arg.folder.mkdir(parents=True)
        with ThreadPoolExecutor(arg.jobs) as pool:
            list(pool.map(lambda x:measure(arg,x),cases()))

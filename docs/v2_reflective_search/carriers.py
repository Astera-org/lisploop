"""Check programs and held-out transfers of learned positional functions."""
import argparse
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
import csv
from hashlib import sha256
import json
import lzma
from pathlib import Path
from runpy import run_path
from subprocess import run
import sys

HERE = Path(__file__).resolve().parent
MODELS = ['b1901','b2919']
ARMS = ['cold','active','roots','lift-active','lift-roots']+[str(k) for k in range(8)]
SHAPE = {'bool':'bool','seq':'ragged','tuple':'pair'}


def stem(model,arm):
    return f'carr1-{model}-{arm}'


def execute(item):
    folder,work,data,model,arm = item
    path = folder/stem(model,arm)
    with path.with_suffix('.tsv').open('w') as out, path.with_suffix('.log').open('w') as err:
        run(['sbcl','--dynamic-space-size','7600','--script',HERE/'carriers.lisp',
             work/'x5/v2/gates/results'/model/'h01.sexp', data/'carrier.sexp', arm],
            check=True,cwd=work/'transition1/v2',stdout=out,stderr=err)


def raw(path):
    if not path.is_file():
        return lzma.decompress(Path(str(path)+'.xz').read_bytes()).decode()
    return path.read_text()


def load(root,model,arm,index):
    path = root/stem(model,arm)
    rows = list(csv.DictReader(raw(path.with_suffix('.tsv')).splitlines(),delimiter='\t'))
    setups = {}
    for line in raw(path.with_suffix('.log')).splitlines():
        k,mode,price,modules = line.split('\t')
        assert mode==arm and k not in setups
        choices = modules.split(',') if modules else []
        assert len(choices)==len(set(choices))
        setups[k] = (int(price),len(choices))
    assert set(setups)==set(SHAPE)
    for i,(r,label) in enumerate(zip(rows,index,strict=True)):
        assert i%60==int(r['id']) and r['mode']==arm and label['kind']==SHAPE[r['carrier']]
        assert setups[r['carrier']]==(int(r['setup']),int(r['names']))
        assert 0<=int(r['search'])<=2_000_000 and int(r['charged'])>=int(r['search'])
        assert r['status'] in ('solved','unsolved','underdetermined','partial')
        for column in ('ordinary','wide'):
            assert int(r[column]) in (-1,0,1)
            assert (r['status']=='solved')==(int(r[column])!=0)
        if r['status']=='solved':
            assert r['program']!='nil' and int(r['judge'])>0
        r['result'] = min(int(r['ordinary']),int(r['wide']))
    return rows


def equivalent(test,standard):
    for i,(a,b) in enumerate(zip(test,standard,strict=True)):
        assert all(a[k]==b[k] for k in a if k!='cpu-us'), (i,a['mode'])


def group(label):
    return ['all',label['kind'],label['method'],label['kind']+'-'+label['method'],
            label['method']+'-'+str(len(label['recipe']))]


def stats(index,results,model,arm,reference,part):
    ids = [i for i,lab in enumerate(index) if part in group(lab)]
    rows = [results[arm][i] for i in ids]
    base = [results[reference][i] for i in ids]
    paired = list(zip(base,rows))
    hits = [(a,b) for a,b in paired if a['result']==b['result']==1]
    def cost(key):
        return sum(int(r[key]) for r in rows)
    return dict(model=model,arm=arm,reference=reference,part=part,n=len(ids),names=int(rows[0]['names']),
                setup=sum(dict((r['carrier'],int(r['setup'])) for r in rows).values()),
                right=sum(r['result']==1 for r in rows),wrong=sum(r['result']==-1 for r in rows),
                only_wide_error=sum(r['wide']=='-1' and r['ordinary']=='1' for r in rows),
                unknown=sum(r['status']=='underdetermined' for r in rows),
                gain=sum(a['result']!=1 and b['result']==1 for a,b in paired),
                loss=sum(a['result']==1 and b['result']!=1 for a,b in paired),
                new_error=sum(a['result']!=-1 and b['result']==-1 for a,b in paired),
                via_witness=sum(r['winner']=='witness' and r['result']==1 for r in rows),
                changed=sum(a['program']!=b['program'] for a,b in paired),
                ref_common=sum(int(a['charged']) for a,b in hits),
                arm_common=sum(int(b['charged']) for a,b in hits),
                search=cost('search'),charged=cost('charged'),judge=cost('judge'),cpu_us=cost('cpu-us'))


def aggregate(options):
    index = options.data/'carrier.json'
    assert sha256(index.read_bytes()).hexdigest()=='31cb131d53808ab8cf16a336515a2c97ceb32cbc92ea56adcf7c5707b55a552c'
    assert sha256((options.data/'carrier.sexp').read_bytes()).hexdigest()=='a8c75a01a1b2a25ada841ef203e870b23a6d554c7512aed7e25c26f4eb3c3e28'
    index = json.loads(index.read_text())
    assert Counter(x['method'] for x in index)=={'index':144,'content':36}
    parts = sorted(set(p for l in index for p in group(l)))
    for model in MODELS:
        results = {a:load(options.folder,model,a,index) for a in ARMS}
        if model==MODELS[0]:
            cold = results['cold']
        equivalent(cold,results['cold'])
        for arm,rows in results.items():
            if arm.isdigit():
                assert all(a['names']==b['names'] for a,b in zip(rows,results['lift-active'],strict=True))
            if options.compare:
                equivalent(rows,load(options.compare,model,arm,index))
            for ref in ['cold'] + ([arm[5:]] if arm.startswith('lift-') else []):
                for part in parts:
                    yield stats(index,results,model,arm,ref,part)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('folder',type=Path)
    p.add_argument('data',type=Path)
    p.add_argument('--work',type=Path,help='Regenerate results using x5 and transition1 in the working directory.')
    p.add_argument('--jobs',type=int,default=2)
    p.add_argument('--compare',type=Path)
    o = p.parse_args()
    if not o.data.exists():
        run_path(str(HERE/'carrier-data.py'))['generate'](o.data,False)
    if o.work:
        o.folder.mkdir(parents=True,exist_ok=True)
        with ThreadPoolExecutor(o.jobs) as workers:
            list(workers.map(execute,[(o.folder,o.work.resolve(),o.data.resolve(),m,a)
                                      for a in ARMS for m in MODELS]))
    summary = list(aggregate(o))
    out = csv.DictWriter(sys.stdout,fieldnames=summary[0],delimiter='\t',lineterminator='\n')
    out.writeheader()
    out.writerows(summary)


if __name__=='__main__':
    main()

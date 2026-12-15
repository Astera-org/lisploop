"""Reproduce and check the five movement searches and their shortest-word sets."""
import argparse
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
import csv
import itertools
import json
import lzma
from pathlib import Path
from runpy import run_path
from subprocess import run
import sys

HERE = Path(__file__).resolve().parent
COMMON = run_path(str(HERE/'carriers.py'))
MODELS = COMMON['MODELS']
ARMS = ['direct','columns','maps','prefix','demand']
SCOPES = ['active','roots']


def stem(model,scope,arm):
    return f'movement-{model}-{scope}-{arm}'


def run_trial(o,key):
    path = o.folder/stem(*key)
    model,scope,arm = key
    cmd = ['sbcl','--dynamic-space-size','6500','--script',HERE/'movement-trial.lisp',
           o.work.resolve()/'x5/v2/gates/results'/model/'h01.sexp',
           o.data.resolve()/'carrier.sexp',scope,arm]
    with path.with_suffix('.tsv').open('w') as out, path.with_suffix('.log').open('w') as err:
        run(cmd,check=True,cwd=o.work/'transition1/v2',stdout=out,stderr=err)


def read(root,model,scope,arm,index):
    path = root/stem(model,scope,arm)
    table = COMMON['raw'](path.with_suffix('.tsv'))
    rows = list(csv.DictReader(table.splitlines(),delimiter='\t'))
    setups = {}
    for line in COMMON['raw'](path.with_suffix('.log')).splitlines():
        k,bank,mode,price,modules = line.split('\t')
        assert mode==arm and bank==scope and k not in setups
        choices = tuple(modules.split(',')) if modules else ()
        assert len(choices)==len(set(choices))
        setups[k] = (int(price),choices)
    assert len(setups)>=1
    seen = Counter()
    for i,(r,label) in enumerate(zip(rows,index,strict=True)):
        k = r['carrier']
        assert int(r['id'])==seen[k] and r['mode']==arm and r['scope']==scope
        assert label['kind']==COMMON['SHAPE'].get(k,k)
        seen[k]+=1
        assert int(r['setup'])==setups[k][0] and int(r['names'])==len(setups[k][1])
        assert r['status'] in ('complete','miss','cutoff','fuel')
        assert 0<int(r['search'])<=500000 and 0<=int(r['extra'])<=500000
        if r['status']=='cutoff':
            assert int(r['search'])==500000
        if arm!='demand':
            assert int(r['unions'])==0
        # An interrupted insertion can have paid for the new state but
        # still be checking acceptance before linking its incoming edge.
        delta = int(r['ties'])+max(0,int(r['states'])-1)-int(r['edges'])
        assert delta==0 or (r['status']=='cutoff' and delta==1)
        assert int(r['edges'])+int(r['pruned'])<=int(r['transitions'])
        fit = r['program']!='nil'
        assert (int(r['paths'])>0)==(int(r['judge'])>0)==(int(r['verify'])>0)==fit
        assert fit==(r['review']!='none')
        assert (r['length']!='nil')==(r['rival']!='nil')==(r['review']=='rival')
        for col in ('ordinary','wide'):
            assert int(r[col]) in (-1,0,1) and (int(r[col])!=0)==fit
        if fit:
            assert 0<int(r['first'])<=int(r['search']) and int(r['depth'])<=11
            assert r['status']!='miss'
            if r['status']!='complete':
                assert r['review']=='incomplete'
            else:
                assert (r['review']=='single')==(int(r['paths'])==1)
                assert r['review'] in ('single','same','rival','cutoff','fuel')
        else:
            assert r['depth']==r['first']=='nil' and r['status']!='complete'
        r['result'] = min(int(r['ordinary']),int(r['wide']))
    assert set(seen)==set(setups)
    return rows,setups


def check(rows,model,scope):
    data = [value[0] for value in rows.values()]
    assert all(v[1]==rows['direct'][1] for v in rows.values())
    for i,group in enumerate(zip(*data,strict=True)):
        def consistent(claim,columns):
            select = [r for r in group if claim(r)]
            for col in columns:
                vals = set(r[col] for r in select)
                assert len(vals)<=1,(model,scope,i,col,vals)
        consistent(lambda r:r['status'] in ('complete','miss'),['status','paths','review','length'])
        consistent(lambda r:r['result']!=0,['depth','program','ordinary','wide','verify','judge'])
        if any(r['result'] for r in group):
            assert all(r['status']!='miss' for r in group)


def stats(model,scope,arm,rows,base,setups,index,part):
    ids = [i for i,l in enumerate(index) if part in COMMON['group'](l)]
    data = [rows[i] for i in ids]
    def count(rule):
        return sum(rule(r) for r in data)
    def amount(key):
        return sum(int(r[key]) for r in data)
    common = [i for i in ids if base[i]['result']==rows[i]['result']==1]
    prices = {k:sum(int(rows[i][k]) for i in common) for k in ('first','search','transitions')}
    return dict(model=model,scope=scope,mode=arm,part=part,tasks=len(data),
                names=','.join(str(len(x[1])) for x in setups.values()),
                setup=sum(x[0] for x in setups.values()),
                checked=count(lambda r:r['result']==1),wrong=count(lambda r:r['result']==-1),
                miss=count(lambda r:r['status']=='miss'),complete=count(lambda r:r['status']=='complete'),
                unfinished=count(lambda r:r['review']=='incomplete'),
                tied=count(lambda r:r['status']=='complete' and int(r['paths'])>1),
                rival_correct=count(lambda r:r['review']=='rival' and r['result']==1),
                rival_wrong=count(lambda r:r['review']=='rival' and r['result']==-1),
                unique_wrong=count(lambda r:r['review']=='single' and r['result']==-1),
                shift=count(lambda r:r['ordinary']=='1' and r['wide']=='-1'),
                common=len(common),direct_first=sum(int(base[i]['first']) for i in common),
                common_first=prices['first'],common_search=prices['search'],
                common_steps=prices['transitions'],
                **{k:amount(k) for k in ['states','transitions','pruned','unions','ties','search',
                                        'verify','extra','judge','cpu-us']})


def aggregate(o):
    index = json.loads((o.data/'carrier.json').read_text())
    assert Counter(r['kind'] for r in index)=={'bool':60,'pair':60,'ragged':60}
    parts = sorted(set(p for l in index for p in COMMON['group'](l)))
    for m,s in itertools.product(MODELS,SCOPES):
        batches = {a:read(o.folder,m,s,a,index) for a in ARMS}
        check(batches,m,s)
        for a,(rows,setups) in batches.items():
            if o.compare:
                others,bank = read(o.compare,m,s,a,index)
                assert bank==setups
                COMMON['equivalent'](rows,others)
            for p in parts:
                yield stats(m,s,a,rows,batches['direct'][0],setups,index,p)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('folder',type=Path)
    p.add_argument('data',type=Path)
    p.add_argument('--work',type=Path)
    p.add_argument('--compare',type=Path)
    p.add_argument('--jobs',type=int,default=2)
    o = p.parse_args()
    if not o.data.exists():
        run_path(str(HERE/'carrier-data.py'))['generate'](o.data,False)
    if o.work:
        o.folder.mkdir(parents=True,exist_ok=True)
        with ThreadPoolExecutor(o.jobs) as pool:
            list(pool.map(lambda key:run_trial(o,key),itertools.product(MODELS,SCOPES,ARMS)))
    records = list(aggregate(o))
    out = csv.DictWriter(sys.stdout,fieldnames=records[0],delimiter='\t',lineterminator='\n')
    out.writeheader()
    out.writerows(records)


if __name__=='__main__':
    main()

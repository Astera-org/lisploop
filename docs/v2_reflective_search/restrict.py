"""Intervene on the active sets from the matched recurrence runs."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import csv
from hashlib import sha256
import json
import lzma
from pathlib import Path
from runpy import run_path
from subprocess import run
import sys
from tempfile import TemporaryDirectory

HERE = Path(__file__).resolve().parent
SUMMARY = HERE/'results/recurrence/cycle'
N = 4567
SBCL = ['sbcl','--noinform','--dynamic-space-size','7000','--script']


def table(path):
    if path.exists():
        data = path.read_text()
    else:
        data = lzma.decompress(Path(str(path)+'.xz').read_bytes()).decode()
    return list(csv.DictReader(data.splitlines(),delimiter='\t'))


def symbols(text):
    return set(text.split(',')) if text else set()


def situations(prefix):
    pairs = table(SUMMARY/'pairs.tsv')
    for world in ('directA','directB','indirectA','indirectB'):
        tree = Path(str(prefix)+'-'+world).resolve()/'v2'
        root = tree/f'gates/results/cycle{N}'
        prior = table(root/'score/pass1/info/entries.tsv')
        now = table(root/'score/state/info/entries.tsv')
        first = {r['name'] for r in prior}
        added = {r['name'] for r in now if int(r['active'])}-first
        exact = set()
        for r in pairs:
            if (r['mode']+r['world']==world and int(r['seed'])==N and int(r['own'])):
                exact.update(symbols(r['entries'])&added)
        if exact:
            assert world=='directA' and len(exact)==4
            yield tree,world,'single',sorted(exact)[:1]
            yield tree,world,'bare',sorted(exact)
        if added:
            yield tree,world,'new',sorted(added)


def info(tree,world,kind,drops):
    root = tree/f'gates/results/cycle{N}'
    score = root/'score/state'
    base = json.loads((score/'score.json').read_text())
    assert base['settings']['packed'] and base['settings']['split'] and not base['settings']['transport']
    state = root/'state.sexp'
    assert sha256(state.read_bytes()).hexdigest()==base['state']
    body = dict(original=base['state'],world=world,group=kind,names=drops,seed=N)
    identity = sha256(json.dumps(body,sort_keys=True).encode()).hexdigest()
    body['identity'] = identity
    return root,score,body


def prepare(job):
    opts,tree,world,kind,drops = job
    root,score,meta = info(tree,world,kind,drops)
    path = opts.out/(world+'-'+kind)
    path.mkdir(parents=True)
    with TemporaryDirectory(prefix='l2-ablation-') as folder:
        tmp = Path(folder)/'evaluation-only.sexp'
        with (path/'worker.log').open('w') as log:
            result = run([*SBCL,HERE/'restrict.lisp',root/'state.sexp',tmp,meta['identity'],*drops],
                         cwd=tree,text=True,stderr=log,capture_output=False,stdout=-1,check=True)
            meta['scope'] = result.stdout.strip()
            assert not symbols(meta['scope']).intersection(drops)
            (path/'settings.json').write_text(json.dumps(meta,sort_keys=True,indent=2)+'\n')
            for arm in ['full'] if len(drops)==1 else ['full','library']:
                dest = path/arm
                dest.mkdir()
                run([*SBCL,'gates/x5-score.lisp',tmp,meta['identity'],str(dest.resolve())+'/',arm,
                     '-','0','1','5000000','0','0','1'],check=True,cwd=tree,stdout=log,stderr=log)


def data(folder,scope):
    setup, = table(folder/'setup.tsv')
    assert symbols(setup['names'])==scope
    rows = table(folder/'tasks.tsv')
    assert len(rows)==480
    for r in rows:
        assert symbols(r['used'])<=scope and int(r['search'])<=5_000_000
    return {r['task']:r for r in rows}


def stable(x):
    return {k:{f:v for f,v in row.items() if f not in ('allocated','seconds','cpu')} for k,row in x.items()}


def compare(opts,jobs):
    for tree,world,kind,drops in jobs:
        root,score,meta = info(tree,world,kind,drops)
        helpers = run_path(str(tree/'gates/x5-summary.py'))
        index = json.loads((tree/'gates/results/tasks/x5/index.json').read_text())
        path = opts.out/(world+'-'+kind)
        saved = json.loads((path/'settings.json').read_text())
        scope = symbols(saved.pop('scope'))
        assert meta==saved
        entries = table(score/'info/entries.tsv')
        names = {r['name'] for r in entries if int(r['active'])}
        assert scope==names-set(drops)-{r['name'] for r in entries if symbols(r['deps']).intersection(drops)}
        for arm in ['full'] if len(drops)==1 else ['full','library']:
            complete = data(score/arm,names)
            reduced = data(path/arm,scope)
            assert len(reduced)==480 and set(reduced)==set(complete)
            if len(drops)==1:
                assert stable(reduced)==stable(data(score/('omit-'+drops[0]),scope))
            for sample in ['all','own','other','transfer','shift']:
                ids = sorted(k for k in complete if sample in ('all',k.split('-')[0],
                             'own' if index[k]['family']==world[-1] else 'other'))
                p = helpers['pair'](reduced,complete,ids)
                yield dict(world=world,treatment=kind,arm=arm,sample=sample,requested=','.join(drops),
                           deleted=','.join(sorted(names-scope)),
                           reduced=p['checked']-p['gains']+p['losses'],
                           errors=sum(reduced[k]['verdict']=='wrong' for k in ids),
                           **{k:p[k] for k in ('n','checked','wrong','gains','losses','new_wrong',
                                              'common_base','common_arm','search','verification','net_saved')})


if __name__=='__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('prefix')
    p.add_argument('out',type=Path)
    p.add_argument('--jobs',type=int,default=1)
    p.add_argument('--run',action='store_true')
    o = p.parse_args()
    jobs = list(situations(o.prefix))
    assert len(jobs)==5
    if o.run:
        with ThreadPoolExecutor(o.jobs) as pool:
            list(pool.map(prepare,[(o,*t) for t in jobs]))
    records = list(compare(o,jobs))
    writer = csv.DictWriter(sys.stdout,fieldnames=records[0],delimiter='\t',lineterminator='\n')
    writer.writeheader()
    writer.writerows(records)

"""Run or validate the two transfer tables built from packed proposals."""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
import csv
import lzma
from pathlib import Path
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ARMS = ('base','observe','local','online','frozen','continued')
SETS = [(m,s) for m in ('b1901','b2919') for s in ('active','roots')]
PANELS = {'early':192,'new':384}
MATCH = ('status','work','judge','grammar','candidates','classes','rows','checked','program')
LABELS = {'tr2':'exact','sh1':'positions'}


def cases():
    for model,scope in SETS:
        for tag in LABELS:
            for arm in ARMS:
                if tag == 'sh1' and arm == 'base':
                    continue
                yield tag,model,scope,arm


def trial(tree, folder, data):
    tag,model,scope,arm = data
    name = '-'.join(data)
    with (folder / (name+'.tsv')).open('w') as out, (folder / (name+'.log')).open('w') as err:
        subprocess.run(['sbcl','--dynamic-space-size','6500','--script',HERE/'transition.lisp',
                        *(['--positions'] if tag == 'sh1' else []),
                        tree/'x5/v2/gates/results'/model/'h01.sexp',scope,
                        tree/'school-data/stream.sexp',arm],
                       cwd=tree/'transition1/v2',check=True,stdout=out,stderr=err)


def table(path):
    with path.open() if path.is_file() else lzma.open(str(path)+'.xz','rt') as f:
        return list(csv.DictReader(f,delimiter='\t'))


def load(root, *data):
    rows = table(root / ('-'.join(data)+'.tsv'))
    assert [(r['panel'],int(r['id'])) for r in rows] == [(p,i) for p,n in PANELS.items() for i in range(n)]
    assert all(r['arm'] == data[-1] for r in rows)
    assert all(len({r[k] for r in rows}) == 1 for k in ('setup','grammar'))
    for r in rows:
        assert int(r['checked']) in (-1,0,1)
        assert (r['status']=='fit') == (r['program']!='nil') == (r['checked']!='0')
        assert 0 <= int(r['work']) <= 1_250_000
        assert r['status']!='cutoff' or r['work']=='1250000'
        assert int(r['intra']) + int(r['from-early']) <= int(r['hits']) <= int(r['first'])+int(r['refine'])
    return {p:[r for r in rows if r['panel']==p] for p in PANELS}


def identical(a,b,fields=MATCH):
    for r,s in zip(a,b,strict=True):
        assert all(r[k]==s[k] for k in fields), (r['id'], r['arm'], [k for k in fields if r[k]!=s[k]])


def validate(root, model, scope, prefix):
    base = load(root,'tr2',model,scope,'base')
    for panel,rows in base.items():
        old = HERE/'results/retain'/f'retain-{model}-{scope}-{panel}-keep.tsv'
        identical(rows, table(old))
    data = {'base':base}
    for arm in ARMS[1:]:
        data[arm] = load(root,prefix,model,scope,arm)
        for panel,rows in data[arm].items():
            if arm=='observe' or (arm=='online' and panel=='early'):
                identical(rows,base[panel])
            for r,s in zip(rows,base[panel],strict=True):
                if r['status'] in ('miss','fit') and s['status'] in ('miss','fit'):
                    identical([r],[s],('status','checked','program','judge','rows','candidates','classes'))
                if arm=='local':
                    assert r['intra']==r['hits']
                if arm=='frozen' and panel=='new':
                    assert r['writes']=='0' and r['hits']==r['from-early']
                if arm=='online':
                    assert r['from-early']=='0'
    fields = set(base['early'][0])-{'cpu-us','arm'}
    identical(data['continued']['early'],data['frozen']['early'],fields)
    return data


def performance(rows, base, **labels):
    def total(field, items=rows):
        return sum(int(r[field]) for r in items)
    shared = [(r,s) for r,s in zip(rows,base,strict=True) if s['checked']==r['checked']=='1']
    right = sum(r['checked']=='1' for r in rows)
    wrong = sum(r['checked']=='-1' for r in rows)
    return dict(**labels,n=len(rows),checked=right,wrong=wrong,
                gain=right-len(shared),loss=sum(r['checked']=='1' for r in base)-len(shared),
                introduced=sum(r['checked']=='-1' and s['checked']!='-1' for r,s in zip(rows,base)),
                prior_both=sum(int(s['work']) for r,s in shared),both=sum(int(r['work']) for r,s in shared),
                changed=sum(r['program']!=s['program'] for r,s in zip(rows,base)),
                setup=int(rows[0]['setup']),occupied=int(rows[-1]['occupied']),
                **{k:total(k) for k in ('first','refine','hits','intra','from-early','writes','reused',
                                         'index','specialize','move','work','judge','cpu-us')},
                saved=total('work',base)-total('work'))


def report(root,method):
    for tag,kind in LABELS.items():
        if method and method!=kind:
            continue
        for model,scope in SETS:
            data = validate(root,model,scope,tag)
            for p in PANELS:
                for arm,run in data.items():
                    yield performance(run[p],data['base'][p],method=kind,model=model,bank=scope,panel=p,arm=arm)


def main():
    cli = ArgumentParser(description=__doc__)
    cli.add_argument('path',type=Path)
    cli.add_argument('--work',type=Path,help='Rerun using restored transition1 and x5, plus school-data.')
    cli.add_argument('--jobs',type=int,default=2)
    cli.add_argument('--compare',type=Path)
    cli.add_argument('--method',choices=LABELS.values())
    opts = cli.parse_args()
    if opts.work:
        opts.path.mkdir(parents=True,exist_ok=True)
        with ThreadPoolExecutor(opts.jobs) as pool:
            list(pool.map(lambda t:trial(opts.work.resolve(),opts.path,t),cases()))
    if opts.compare:
        for t in cases():
            a,b = (load(root,*t) for root in (opts.path,opts.compare))
            for panel in PANELS:
                identical(a[panel], b[panel], set(a[panel][0])-{'cpu-us'})
    rows = list(report(opts.path,opts.method))
    writer = csv.DictWriter(sys.stdout, fieldnames=rows[0], delimiter='\t', lineterminator='\n')
    writer.writeheader()
    writer.writerows(rows)


if __name__ == '__main__':
    main()

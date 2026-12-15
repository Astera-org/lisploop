"""Separate the effect of the priority repair on scoring from its effect on training."""
from argparse import ArgumentParser
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from itertools import product
from pathlib import Path
from types import SimpleNamespace
import json
import runpy
import subprocess
import tarfile
import time

HERE = Path(__file__).resolve().parent
M = runpy.run_path(str(HERE / 'inference.py'))
R = M['RR']
MODES = ('full', 'neutral', 'no-policy')


def specs():
    for phase, stream, seed in product(M['PHASES'], M['STREAMS'], M['SEEDS']):
        if phase == 'state' or stream == 'directA':
            yield phase, stream, seed


def root(prefix, stream):
    return Path(prefix + '-' + stream).resolve() / 'v2'


def where(kernel, seed):
    return kernel / 'gates/results' / ('rel' + str(seed))


def diagnostic(o, spec):
    phase, stream, seed = spec
    start = time.monotonic()
    kernel = root(o.new, stream)
    before = root(o.old, stream)
    run = where(before, seed)
    folder = o.scores.resolve() / f'{phase}-{stream}-{seed}'
    folder.mkdir()
    tools = runpy.run_path(str(before / 'gates/x5.py'))
    raw = (run / 'manifest.json').read_text()
    cfg = json.loads(raw)['settings']
    actual, identity = tools['fingerprint'](SimpleNamespace(sbcl='sbcl', **cfg))
    assert cfg['seed'] == seed and cfg['relations'] and raw == actual
    data = Path('gates/results/tasks/x5')
    for name in ('transfer.sexp','shift.sexp','SHA256SUMS'):
        assert (kernel/data/name).read_bytes() == (before/data/name).read_bytes()
    original = run / (phase + '.sexp')
    tools['verify_checkpoint'](original)
    changed = folder / 'neutral.sexp'
    with (folder / 'copy.txt').open('x') as log:
        subprocess.run(['sbcl','--script',HERE/'no-advice.lisp',original,identity,changed],
                       cwd=kernel, check=True, stdout=log)
    for mode in MODES:
        output = folder / mode
        output.mkdir()
        file, digest, arm = ((changed, 'scoring-only', 'full') if mode == 'neutral'
                             else (original, identity, mode))
        with (output/'run.log').open('x') as log:
            subprocess.run(['sbcl','--dynamic-space-size','8000','--script','gates/x5-score.lisp',
                            file,digest,str(output)+'/',arm,'-','0','1','5000000','0','0','1','1'],
                           cwd=kernel, check=True, stdout=log, stderr=subprocess.STDOUT)
        print(*spec,mode,round(time.monotonic()-start,2),flush=True)


def main():
    cli = ArgumentParser(description=__doc__)
    cli.add_argument('old')
    cli.add_argument('new')
    cli.add_argument('scores',type=Path)
    cli.add_argument('--out',type=Path)
    cli.add_argument('--releases',type=Path, help="unpacked catalog controls of old models")
    cli.add_argument('--pack',type=Path)
    cli.add_argument('--jobs',type=int,default=1)
    o = cli.parse_args()
    if o.out:
        report(o)
        return
    assert not o.pack
    o.scores.mkdir(parents=True)
    with ThreadPoolExecutor(o.jobs) as pool:
        list(pool.map(lambda spec:diagnostic(o,spec),specs()))


def previous_scores(t, o, spec, x, records, files):
    phase, stream, seed = spec
    src = o.scores / f'{phase}-{stream}-{seed}'
    files[src.name] = src
    label, value, jobs, n, policy, size = (src/'copy.txt').read_text().split()
    assert (label, jobs, policy) == ('Seed','jobs','policy')
    assert int(value) == seed and int(n) == len(x.jobs)
    info = dict(checkpoint=phase,stream=stream,seed=seed,prior_policy=int(size))
    data = {}
    for mode in MODES:
        path = src / mode
        setup, = t['table'](path/'setup.tsv')
        assert not (path/'run.log').read_bytes()
        assert all('seconds' in k or setup[k]==v for k,v in x.setup['full'].items())
        rows = t['table'](path/'tasks.tsv')
        data[mode] = {r['task']:r for r in rows}
        assert list(data[mode]) == list(x.arms['full']) and len(rows) == 480
        for r in rows:
            assert t["names"](r["used"]) <= x.active
            assert 0 <= int(r["search"]) <= 5_000_000
            assert r['verdict'] in ('checked','wrong','miss')
            assert (r['verdict']=='miss') == (r['status']!='solved')
        records['fixed'].append(M['totals'](t,data[mode],setup,**info,mode=mode))
    for mode, base in (("neutral",data["no-policy"]), ("no-policy",x.arms["no-policy"])):
        # Check every receipt, including the winning program, work by category and judge.
        test = data[mode]
        first, second = (R['stable'](z.values()) for z in (base,test))
        count = sum(y!=z for y,z in zip(first,second,strict=True))
        if mode=="neutral":
            assert not count, (info,count)
        records['identity'].append(dict(**info,test=mode,cases=len(test),differences=count))
    return info, data


def compare(t, records, info, old, cross, new):
    fixed, plain = cross['full'], cross['no-policy']
    prior, post = old.arms['full'], new.arms['full']
    ids = sorted(prior)
    assert ids == sorted(post)
    controls = (
        ('repair',prior,fixed), ('prior-policy',old.arms['no-policy'],prior),
        ('fixed-policy',plain,fixed), ('neutral',plain,cross['neutral']),
        ('retrain',fixed,post), ('overall',prior,post),
        ('use-policy',new.arms["no-policy"],post), ('use-relations',new.arms["no-relations"],post),
        ('use-guidance',new.arms["library"],post))
    for view, left, right in controls:
        label = dict(**info,view=view)
        for section in ('all','transfer','shift'):
            selected = [i for i in ids if section=='all' or i.startswith(section+'-')]
            assert len(selected) == (480 if section=='all' else 240)
            row = M["paired"](t,left,right,selected,**label,section=section)
            row["witness_delta"] = sum(int(right[i]['witness-cells'])-int(left[i]['witness-cells'])
                                       for i in selected)
            records['paired'].append(row)
        for i in ids:
            a,b = left[i],right[i]
            if a['verdict']!=b['verdict'] or a['program']!=b['program']:
                records['changes'].append(dict(**label,task=i,before=a['verdict'],after=b['verdict'],
                    old_winner=a['winner'],winner=b['winner'],old_search=a['search'],search=b['search'],
                    old_bank=a['witness-cells'],bank=b['witness-cells'],old_program=a['program'],program=b['program']))


def report(o):
    release = runpy.run_path(str(HERE/'releases.py'))
    records, archives, files = defaultdict(list), {}, {}
    o.out.mkdir(parents=True,exist_ok=True)
    if o.pack:
        o.pack.mkdir(parents=True)
    for stream,seed in product(M["STREAMS"],M["SEEDS"]):
        old, new = root(o.old,stream), root(o.new,stream)
        t = runpy.run_path(str(new/'gates/x5-summary.py'))
        different = runpy.run_path(str(old/'gates/x5-summary.py'))
        assert (old/'gates/results/tasks/x5/SHA256SUMS').read_bytes() == (
            new/'gates/results/tasks/x5/SHA256SUMS').read_bytes()
        a,b = where(old,seed),where(new,seed)
        originals, repaired = M["inspect"](different,a,seed,True),M["inspect"](t,b,seed,True)
        baseline = archives.setdefault(seed,repaired[0])
        assert R['stable'](repaired[0].jobs)==R['stable'](baseline.jobs) and repaired[0].items==baseline.items
        for k,y in repaired[0].arms.items():
            assert R['stable'](y.values())==R['stable'](baseline.arms[k].values())
        if stream=='directA':
            for label, item, kernel, run in (("shared",originals[0],different,a),("priority",repaired[0],t,b)):
                item.tools = kernel
                folder = run/"first"
                if label=="shared" and o.releases:
                    folder = o.releases/f"shared-{seed}"
                if label=="priority":
                    if not folder.is_dir():
                        folder = o.scores/f"first-{seed}"
                    files[f"first-{seed}"] = folder
                extra = defaultdict(list)
                release['explain'](extra,item,folder,seed,label)
                if label=="priority":
                    records['omissions'].extend(extra["omissions"])
        for phase,x,y in zip(M["PHASES"],originals,repaired,strict=True):
            case = dict(stream=stream,seed=seed,checkpoint=phase)
            base = repaired[0] if phase=="state" else None
            records["learning"].append(M["training"](t,y,base,case))
            for mode,rows in sorted(y.arms.items()):
                if not mode.startswith("omit-"):
                    records["scores"].append(M["totals"](t,rows,y.setup[mode],**case,mode=mode))
            if phase=="state" or stream=="directA":
                info, saved = previous_scores(t,o,(phase,stream,seed),x,records,files)
                compare(t,records,info,x,saved,y)
        last = repaired[1]
        label = f'{stream}-{seed}'
        last.stats = dict(run=label,hour="state")
        records["omissions"].extend(R["RET"]["relevance"](t,last))
        if o.pack:
            R["X5"]["pack"](b,o.pack/(label+".tar.xz"),M["PHASES"])
        print("Verified",label,flush=True)
    for name,rows in records.items():
        M['save'](o.out/(name+'.tsv'),rows)
    if o.pack:
        with tarfile.open(o.pack/'fixed.tar.xz','x:xz') as archive:
            for name,folder in files.items():
                for file in sorted(folder.rglob('*')):
                    if not file.is_file() or file.name=='neutral.sexp' or file.name.endswith('.lock'):
                        continue
                    m = tarfile.TarInfo((Path(name)/file.relative_to(folder)).as_posix())
                    m.size = file.stat().st_size
                    with file.open('rb') as f:
                        archive.addfile(m,f)


if __name__ == '__main__':
    main()

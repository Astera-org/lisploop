"""Check work checkpoints with simultaneous thresholds, cutoffs and resumption."""

from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import re
import runpy
import subprocess
import sys

HERE = Path(__file__).resolve().parent
resume = runpy.run_path(str(HERE/'check_resume.py'))
PYTHON = [sys.executable,'-I']
marks = [1,2,5_000_001,10_000_000]


def check(o):
    train = runpy.run_path(str(o.kernel/'gates/x5.py'))
    scoring = runpy.run_path(str(o.kernel/'gates/x5-score.py'))
    o.folder.mkdir(parents=True)
    uninterrupted, split = [o.folder / s for s in ('direct','split')]

    def run(args, reject=False):
        p = subprocess.run([*PYTHON,*map(str,args)],cwd=o.kernel,text=True,capture_output=True)
        if reject:
            assert p.returncode==2, (args,p.stdout,p.stderr)
        elif p.returncode:
            raise SystemExit(p.stdout+p.stderr)

    def fit(name, *args, reject=False):
        run(['gates/x5.py','--out',name,'--seed',4057,'--packed','--split',
             '--acquisition','roots','--admission','witness-first','--relations',*args],reject)

    def first():
        fit(split,'--cells',1,'--at-cells',2,1,2,marks[-1])
        early = (split/'c1.sexp').read_bytes()
        assert early==(split/'state.sexp').read_bytes()==(split/'c2.sexp').read_bytes()
        assert len((split/'events.sexp').read_bytes().splitlines())==1
        fit(split,'--resume','--steps',12,'--at-cells',*marks)
        assert early==(split/'c1.sexp').read_bytes()
        p,q = map(json.loads,(split/'process.jsonl').read_text().splitlines())
        assert p['cells']==1 and p['at_cells']==[1,2,marks[-1]]
        assert q['steps']==12 and q['at_cells']==marks and q['resume']

    for args in [('--steps',1,'--at-cells',0),('--cells',-1),('--at-cells',1)]:
        fit(split,*args,reject=True)
    with ThreadPoolExecutor(2) as pool:
        whole = pool.submit(fit,uninterrupted,'--steps',12)
        first()
        whole.result()
    resume['check'](uninterrupted,split)
    journal = (split/'events.sexp').read_bytes().splitlines(keepends=True)
    totals = [int(re.search(rb' :total (\d+) :archive',row)[1]) for row in journal]
    assert len(journal)==12
    for mark in marks:
        file = split/f'c{mark}.sexp'
        end = train['verify_checkpoint'](file)
        k = next(i+1 for i,w in enumerate(totals) if w>=mark)
        assert sum(map(len,journal[:k]))==end
        assert int(re.search(rb' :steps (\d+)',file.read_bytes())[1])==k
        print('threshold',mark,'job',k,'before',totals[k-2] if k>1 else 0,'actual',totals[k-1])
    score = ['gates/x5-score.py',split,'--arms','cold','full','--skip-ablations',
             '--diagnostic','--budget',100000,'--limit',2,'--jobs',1,'--checkpoint']
    for name in ('c0','c1234/..','h00'):
        run([*score,name],reject=True)
    run([*score,'c1'])
    for arm in ('cold','full'):
        assert scoring['verified_report'](split/'diagnostic/c1'/arm)['tasks']==2
    print('Scored the first work checkpoint after resumption.')


if __name__=='__main__':
    cli = ArgumentParser(description=__doc__)
    cli.add_argument('kernel',type=Path)
    cli.add_argument('folder',type=Path)
    opts=cli.parse_args()
    opts.folder=opts.folder.resolve()
    check(opts)

"""Run the X5 service with offers chosen on module validation only.

The frozen version's scorer sees no evidence about how the sets were
selected. Identification is by source hash and actual placements.
"""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from pathlib import Path
import json
import runpy
import subprocess
from tempfile import TemporaryDirectory

D=Path(__file__).resolve().parent
X=runpy.run_path(str(D/"late-report.py"))
read,write=X["read"],X["write"]
items=X["items"]
cfg=X["CONFIG"]
IGNORE={"seconds","cpu","allocated"}


def plan(o,run):
    # Do not read the service rows when forming an offer.
    src=o.kernel/"gates/results"/run
    manifest=(src/"manifest.json").read_bytes()
    identity=sha256(manifest).hexdigest()
    m=json.loads(manifest)["settings"]
    assert (m["seed"],m["packed"],m["split"],m["budget"])==(int(run[1:]),True,True,5_000_000)
    assert (m["transport"],m["relations"])==(run[0] in "tu",run[0] in "ru")
    first,last,choices=X["states"](src)
    programs={}
    decisions=[]
    def record(kind,cap,offers,passage,price):
        known={k:set(first[k]) for k in first}
        for role,n in offers:
            assert (role,n) in choices
            known[role].add(n)
            known[role].update(items(last[n]["deps"]))
        key=tuple(tuple(n for n in last if n in known[k]) for k in ("general","witness"))
        if key not in programs:
            tag=sha256((identity+repr(key)).encode()).hexdigest()
            handle="base" if not offers else tag[:16]
            programs[key]=dict(run=run,tag=tag,handle=handle,src=src,identity=identity,m=m,key=key,changes=offers)
        decisions.append(dict(run=run,method=kind,cap=cap,scope=programs[key]["handle"],take=int(passage),
                              roles=",".join(k for k,n in offers),names=",".join(n for k,n in offers),trial_cells=price))
    record("base",0,[],True,0)
    for cap in o.cells:
        rows=X["examine"](o,run,cap,(first,last,choices))
        paid=sum(row["work"] for row in rows)
        proposals=[r for r in rows if r["label"]=="single" and r["used_and_passes"]]
        additions=[(r["view"],r["names"]) for r in proposals]
        record("group",cap,additions,rows[-1]["passes"],paid)
        for offer,row in zip(additions,proposals,strict=True):
            record("single",cap,[offer],True,row["work"])
    return list(programs.values()),decisions


def check(folder,job,limit=0,reference=None):
    def view(records):
        return [{k:v for k,v in a.items() if k not in IGNORE} for a in records]
    rows=read(folder/"tasks.tsv")
    setup,=read(folder/"setup.tsv")
    assert set(items(setup["names"]))==set(sum(job["key"],()))
    assert not setup["removed"] and int(setup["vocab-cells"])==0
    assert len(rows)==2*(limit or 240)
    assert len({r["task"] for r in rows})==len(rows)
    assert all(0<=int(r["search"])<=5000000 and int(r["verification"])>=0 for r in rows)
    if job["handle"]=="base":
        published=read(job["src"]/"score/h10/library/tasks.tsv")
        if limit:
            published=published[:limit]+published[240:240+limit]
        assert view(rows)==view(published)
    if reference:
        baseline=read(reference/job["run"]/job["handle"]/"tasks.tsv")
        assert view(rows)==view(baseline)
    return rows


def execute(o,job):
    folder=o.out/job["run"]/job["handle"]
    if folder.is_dir() and o.resume:
        check(folder,job,reference=o.against)
        return
    folder.mkdir(parents=True)
    m=job["m"]
    with TemporaryDirectory() as tmp:
        scratch=Path(tmp)/"changed.sexp"
        def lisp(script,*args):
            cmd=["sbcl","--dynamic-space-size","9000","--script",script,*map(str,args)]
            p=subprocess.run(cmd,cwd=o.kernel,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
            if p.returncode:
                print(p.stdout.decode(errors="replace")[-3000:],flush=True)
                p.check_returncode()
        lisp(D/"late-service.lisp",job["src"]/"h10.sexp",job["identity"],scratch,job["tag"],
             *(x for pair in job["changes"] for x in pair))
        lisp("gates/x5-score.lisp",scratch,job["tag"],str(folder)+"/","library","-",
             int(m["transport"]),1,m["budget"],o.limit,0,1,int(m["relations"]))
    cases=check(folder,job,o.limit,o.against)
    print(job["run"],job["handle"],len(cases),sum(r["verdict"]=="checked" for r in cases),
          sum(r["verdict"]=="wrong" for r in cases),flush=True)


def options(desc):
    p=ArgumentParser(description=desc)
    for k in ("kernel","raw","out"):
        p.add_argument(k,type=lambda f:Path(f).resolve())
    p.add_argument("--names",choices=cfg["NAMES"],nargs="+",default=cfg["NAMES"])
    p.add_argument("--cells",type=int,nargs="+",choices=cfg["BUDGETS"],default=cfg["BUDGETS"])
    p.set_defaults(reference=None)
    return p


if __name__=="__main__":
    p=options(__doc__)
    p.add_argument("--jobs",type=int,default=2)
    p.add_argument("--limit",type=int,default=0)
    p.add_argument("--against",type=Path)
    p.add_argument("--resume",action="store_true")
    o=p.parse_args()
    assert not (o.resume and o.limit)
    jobs=[job for run in o.names for job in plan(o,run)[0]]
    with ThreadPoolExecutor(max_workers=o.jobs) as pool:
        list(pool.map(lambda j:execute(o,j),jobs))


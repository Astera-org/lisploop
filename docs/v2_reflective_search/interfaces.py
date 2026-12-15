"""Hide an authorized dependency as a search choice and retain its callers.

Use fresh hiddenQuotient and quotientCalls trees. Neither tree needs to
contain the other. Validation and predictions use neither task IDs nor
the identities of the returned programs to decide which choices to try.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import csv
from hashlib import sha256
import json
from pathlib import Path
import runpy
import subprocess
from types import SimpleNamespace

D = Path(__file__).resolve().parent
I = runpy.run_path(str(D/"integrated-report.py"))
P, O, X = (I[k] for k in ("P","O","X"))


def table(p):
    with p.open() as f:
        return list(csv.DictReader(f,delimiter="\t"))


def digest(p):
    return sha256(p.read_bytes()).hexdigest()


def pin(path, revision):
    manifest=path/"SHA256SUMS"
    assert manifest.read_bytes()==(D/"versions"/revision/"SHA256SUMS").read_bytes()
    for line in manifest.read_text().splitlines():
        h,key=line.split("  ",1)
        assert digest(path/key)==h,key


def model(source,run,hour,t):
    src=source/"v2/gates/results"/run
    raw=(src/"manifest.json").read_text()
    settings=json.loads(raw)["settings"]
    expected,identity=t["SCORING"]["TRAIN"]["fingerprint"](SimpleNamespace(sbcl="sbcl",**settings))
    assert expected==raw
    score,answers,meta=X["check_score"](src,hour,identity,t)
    assert meta["ablations"] and meta["expressions"]==128 and meta["settings"]==settings
    entries=t["table"](score/"info/entries.tsv")
    active=t["expected_names"](entries,"full")
    deps={r["name"]:t["names"](r["deps"]) for r in entries if r["name"] in active}
    hidden=sorted(set().union(*deps.values()))
    assert set(hidden)<=active and all(n not in v for n,v in deps.items())
    for k,ds in deps.items():
        assert all(deps[n]<=ds for n in ds),k
    assert all(settings[k] for k in ("select_inputs","split","packed","transport"))
    assert not settings["relations"] and settings["open_calls"]==(run[0] in "of")
    return SimpleNamespace(run=run,hour=hour,state=src/(hour+".sexp"),identity=identity,
                           score=score,answers=answers,entries=entries,active=active,deps=deps,
                           hidden=hidden,calls=settings["open_calls"])


def settings(m):
    # Include a no-change control for every source. If there is a single
    # helper, use one observation for the joint and single interventions.
    yield "exposed",[]
    for n in m.hidden:
        yield n,[n]
    if len(m.hidden)>1:
        yield "joint",m.hidden


def validate(t,m,path,names):
    install,=table(path/"interface.tsv")
    setup,=table(path/"setup.tsv")
    exports=m.active-set(names)
    assert t["names"](install["installed"])==m.active
    assert t["names"](install["private"])==set(names)==t["names"](setup["removed"])
    assert t["names"](install["exported"])==exports==t["names"](setup["names"])
    assert (int(install["cells"])>0)==bool(names)
    data=table(path/"tasks.tsv")
    cases={r["task"]:r for r in data}
    assert len(cases)==len(data) and cases.keys()==m.answers.keys()
    for r in data:
        assert 0<=int(r["search"])<=5000000 and int(r["verification"])>=0
        assert r["verdict"] in ("checked","miss","wrong") and t["names"](r["used"])<=exports
        assert all(n not in r["program"] for n in names)
    if not names:
        assert O["fixed"](cases)==O["fixed"](m.answers),(m.run,m.hour)
    return cases,install,setup


def run(o,t,m,arm,names):
    folder=Path(m.run)/m.hour/arm
    dest=o.out/folder
    marker=dest/"verified.json"
    files=["setup.tsv","interface.tsv","tasks.tsv","sbcl.log"]
    if not (o.read or (o.resume and marker.is_file())):
        dest.mkdir(parents=True,exist_ok=o.resume)
        cmd=["sbcl","--dynamic-space-size","6500","--script","gates/x5-score.lisp",
             m.state,m.identity,str(dest)+"/","full","-","1","1","5000000","0","0","1","0",
             "1",str(int(m.calls)),*names]
        with (dest/"sbcl.log").open("w") as log:
            subprocess.run(cmd,cwd=o.tree/"v2",stdout=log,stderr=subprocess.STDOUT,check=True)
        validate(t,m,dest,names)
        marker.write_text(json.dumps({k:digest(dest/k) for k in files},sort_keys=True)+"\n")
    assert json.loads(marker.read_text())=={k:digest(dest/k) for k in files}
    cases,receipt,setup=validate(t,m,dest,names)
    if o.reference:
        ref,ticket,prep=validate(t,m,o.reference/folder,names)
        assert O["fixed"](cases)==O["fixed"](ref) and receipt==ticket
        assert all(prep[k]==v for k,v in setup.items() if not k.endswith("seconds"))
    print(folder,len(cases),sum(r["verdict"]=="checked" for r in cases.values()),flush=True)


def models(o):
    pin(o.tree,"hiddenQuotient")
    pin(o.source,"quotientCalls")
    t=runpy.run_path(str(o.source/"v2/gates/x5-summary.py"))
    releases=[model(o.source,tag+str(seed),hour,t)
              for hour in P["ENDPOINTS"] for seed in P["SEEDS"] for tag in P["VARIANTS"]]
    assert [sum(len(m.hidden) for m in releases if m.hour==h) for h in P["ENDPOINTS"]]==[20,30]
    return t,releases


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    for k in ("source","tree","out"):
        cli.add_argument(k,type=lambda p:Path(p).resolve())
    cli.add_argument("--reference",type=Path)
    cli.add_argument("--jobs",type=int,default=1)
    mode=cli.add_mutually_exclusive_group()
    mode.add_argument("--read",action="store_true")
    mode.add_argument("--resume",action="store_true")
    o=cli.parse_args()
    t,items=models(o)
    jobs=[(m,a,n) for m in items for a,n in settings(m)]
    with ThreadPoolExecutor(max_workers=o.jobs) as pool:
        list(pool.map(lambda job:run(o,t,*job),jobs))
    print("Verified",len(jobs),"interfaces")


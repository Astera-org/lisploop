"""Reprice the four pilot models under the integrated service, with leave-one-out."""
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import argparse
import runpy
import subprocess

D=Path(__file__).resolve().parent
P=runpy.run_path(str(D/"unseen-report.py"))
NAMES=P["P"]["NAMES"][:-1]
DIAGNOSTIC=runpy.run_path(str(D/"count-rivals.py"))["OMIT"]


def read(t,src,entries,arm):
    setup,=t["table"](src/"setup.tsv")
    permitted=t["expected_names"](entries,arm)
    assert t["names"](setup["names"])==permitted
    rows=t["table"](src/"tasks.tsv")
    cases={r["task"]:r for r in rows}
    assert len(cases)==len(rows)==256
    for r in rows:
        assert t["names"](r["used"])<=permitted and r["verdict"] in ("wrong","checked","miss")
        assert 0<=int(r["c-paid"])+int(r["d-paid"])<=int(r["search"])<=5000000
        assert int(r["c-unverified"])==int(r["d-unverified"])==0
        assert not int(r["c-retained"]) or int(r["c-paid"])>0
    return cases,setup


def compare(t,name,before,after,source,scope,trial,lifted,tables,stable):
    assert set(after)==set(before)
    for method,arm in sorted(after.items()):
        setup=t["ledger_setup"](scope[method],method)
        old=t["ledger_setup"](source[method],method)
        overhead=setup["restore"]+setup["rebuild"]
        assert old["restore"]+old["rebuild"]==overhead
        past=before[method]
        assert set(past)==set(arm)
        for i,r in sorted(arm.items()):
            x=past[i]
            if method in ("cold","no-calls"):
                if stable:
                    assert {k:v for k,v in r.items() if k not in DIAGNOSTIC}=={
                               k:v for k,v in x.items() if k not in DIAGNOSTIC}
                    assert int(r["d-retained"])==int(x["d-retained"])
                assert not any(int(r[k]) for k in ("c-paid","c-retained","c-projection","c-disproved"))
            if x["verdict"]!=r["verdict"] or (method=="full" and
                     (t["names"](r["used"]) | t["names"](x["used"])) & (trial | lifted)):
                tables["changes"].append(dict(run=name,arm=method,id=i,before=x["verdict"],after=r["verdict"],
                  was=x["winner"],now=r["winner"],old_paid=t["paid"](x),paid=t["paid"](r),
                  old=x["program"],program=r["program"]))
        for subset in ("all","transfer","shift"):
            keys=sorted(k for k in arm if subset=="all" or k.startswith(subset+"-"))
            group=[arm[k] for k in keys]
            called=[t["names"](r["used"]) for r in group if r["verdict"]=="checked"]
            base=dict(run=name,arm=method,subset=subset,setup=overhead,
                      used_trial=sum(bool(s&trial) for s in called),
                      used_inferred=sum(bool(s&lifted) for s in called),
                      joint=sum(r["winner"]=="callback" and r["verdict"]=="checked" for r in group),
                      on_calls=t["total"](group,"c-paid"),tested=t["total"](group,"c-tested"))
            for label,ref in (("prior",past),("full",after["full"])):
                tables[label].append(dict(base,**t["pair"](ref,arm,keys)))


def run(o):
    t=runpy.run_path(str(o.source/"v2/gates/x5-summary.py"))
    paths=t["table"](o.pilot/"path.tsv")
    work=[]
    originals={}
    for name in NAMES:
        origin=o.source/"v2/gates/results"/name
        _,identity,_=P["identify"](t,origin)
        meta,entries,old,setup=t["load_score"](origin/"score/state")
        assert identity==meta["training"] and t["SCORING"]["sha"](origin/"state.sexp")==meta["state"]
        assert meta["budget"]==5000000 and meta["limit"]==0 and meta["expressions"]==128
        settings=meta["settings"]
        originals[name]=entries,old,setup
        options=[str(int(settings[k])) for k in (
            "transport","packed","split","relations","select_inputs","open_calls")]
        selected=["cold","no-calls","full","library","no-words","no-policy"]
        selected+=sorted(arm for arm in old if arm.startswith("omit-"))
        for arm in selected:
            work.append((name,arm,origin,identity,options))

    def score(task):
        name,arm,src,identity,options=task
        a,b,c,d,e,f=options
        path=o.output/"raw"/name/arm
        if not o.read:
            path.mkdir(parents=True)
            mode,omit=("omit",arm[5:]) if arm.startswith("omit-") else (arm,"-")
            subprocess.run(["sbcl","--dynamic-space-size","7500","--script","gates/x5-score.lisp",
                    src/"state.sexp",identity,str(path)+"/",mode,omit,a,b,"5000000","0","0",c,d,e,f],
                    cwd=o.solver/"v2",check=True)
        data,setup=read(t,path,originals[name][0],arm)
        print(name,arm,sum(r["verdict"]=="checked" for r in data.values()),
              sum(r["verdict"]=="wrong" for r in data.values()),flush=True)
        return name,arm,data,setup

    revised=defaultdict(dict)
    scope=defaultdict(dict)
    with ThreadPoolExecutor(max_workers=o.jobs) as pool:
        for name,arm,data,setup in pool.map(score,work):
            revised[name][arm]=data
            scope[name][arm]=setup
    tables=defaultdict(list)
    for name in NAMES:
        entries,old,setup=originals[name]
        path=[r for r in paths if r["run"]==name and r["boundary"]=="state"]
        trials={r["name"] for r in path if int(r["approved"]) and int(r["admitted"])}
        inferred={r["name"] for r in path if int(r["lifted"])}
        if o.previous:
            controls = {arm:read(t,o.previous/"raw"/name/arm,entries,arm) for arm in revised[name]}
            old = {arm:parts[0] for arm,parts in controls.items()}
            setup = {arm:parts[1] for arm,parts in controls.items()}
        compare(t,name,old,revised[name],setup,scope[name],trials,inferred,tables,not o.previous)
    for seed in P["S"]["SEEDS"]:
        g,p=[revised[k+str(seed)] for k in "gp"]
        for arm in ("full","library","no-calls","no-words","no-policy"):
            tables["paired"].append(dict(seed=seed,arm=arm,**t["pair"](g[arm],p[arm],sorted(g[arm]))))
    dest=o.report or o.output
    dest.mkdir(exist_ok=True,parents=True)
    for table,rows in tables.items():
        t["save"](dest,table,rows)


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    for k in ("source","pilot","solver","output"):
        cli.add_argument(k,type=lambda p:Path(p).resolve())
    cli.add_argument("--read",action="store_true")
    cli.add_argument("--previous",type=Path,help="Compare with the four step-only runs on the same releases")
    cli.add_argument("--report",type=Path)
    cli.add_argument("--jobs",type=int,default=2)
    run(cli.parse_args())

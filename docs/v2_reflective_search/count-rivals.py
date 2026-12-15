"""Reclassify early alternatives by caller with a paired replay on unmodified states."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import argparse
import csv
import hashlib
import json
import runpy
import subprocess

D = Path(__file__).resolve().parent
W = runpy.run_path(str(D/"isolated.py"))["write"]
NAMES = ("o31981","f31981","o36913","f36913")
ARMS = ("no-requirements","full")
OMIT = {"cpu","allocated","seconds","d-retained","c-retained","c-projection","c-disproved"}


def data(file):
    with file.open() as stream:
        rows = list(csv.DictReader(stream,delimiter="\t"))
    assert len(rows)==len(set(r["task"] for r in rows))==256
    return rows


def run(o):
    raw = o.out.resolve()/"raw"
    source = o.source.resolve()/"v2"
    scoring = runpy.run_path(str(source/"gates/x5-score.py"))
    def work(pair):
        name,arm = pair
        base = source/"gates/results"/name
        state = base/"h01.sexp"
        score = base/"score/h01"
        identity = hashlib.sha256((base/"manifest.json").read_bytes()).hexdigest()
        meta = json.loads((score/"score.json").read_text())
        assert identity==meta["training"] and meta["state"]==scoring["sha"](state)
        scoring["TRAIN"]["verify_checkpoint"](state)
        scoring["verified_report"](score/arm)
        assert meta["limit"]==0 and meta["expressions"]==128 and not meta["diagnostic"]
        src = score/arm/"tasks.tsv"
        folder = raw/name/arm
        if o.solver:
            kernel = o.solver.resolve()/"v2"
            settings = meta["settings"]
            a,b,c,d,e,f = (str(int(settings[k])) for k in (
                "transport","packed","split","relations","select_inputs","open_calls"))
            folder.mkdir(parents=True)
            subprocess.run(["sbcl","--dynamic-space-size","9000","--script","gates/x5-score.lisp",
                state,identity,str(folder)+"/",arm,"-",a,b,str(meta["budget"]),"0","0",c,d,e,f],
                cwd=kernel,check=True)
        report = dict(run=name,arm=arm,tasks=256,affected=0,old=0,demand=0,calls=0,search=0)
        for x,y in zip(data(src),data(folder/"tasks.tsv"),strict=True):
            assert {k:v for k,v in x.items() if k not in OMIT}=={k:v for k,v in y.items() if k not in OMIT}
            assert int(y["c-projection"])==int(y["c-disproved"])==0
            n,m = int(y["d-retained"]),int(y["c-retained"])
            assert n+m==int(x["d-retained"]) and min(n,m)>=0
            assert not n or (arm=="full" and int(y["d-paid"])>0)
            assert not m or int(y["c-paid"])>0
            report["affected"]+=bool(m)
            report["old"]+=int(x["d-retained"])
            report["demand"]+=n
            report["calls"]+=m
            report["search"]+=int(y["search"])
        return report
    with ThreadPoolExecutor(max_workers=o.jobs) as pool:
        W(o.out/"comparison.tsv",list(pool.map(work,[(n,a) for a in ARMS for n in NAMES])))


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("source",type=Path)
    p.add_argument("out",type=Path)
    p.add_argument("--solver",type=Path)
    p.add_argument("--jobs",type=int,default=2)
    run(p.parse_args())

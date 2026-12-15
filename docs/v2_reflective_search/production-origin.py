"""Identify the source transitions required by each selected program."""
from argparse import ArgumentParser
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import runpy
from tempfile import TemporaryDirectory

D = Path(__file__).resolve().parent
X = runpy.run_path(str(D/"scope-fit.py"))
R = runpy.run_path(str(D/"production-deploy.py"))
read, write = R["read"], R["write"]


def explain(kernel,state,digest,calls,file,items):
    with TemporaryDirectory() as tmp:
        key = Path(tmp)/"choices.sexp"
        log = Path(tmp)/"origin.log"
        with key.open("x") as out:
            for (arm,label),(count,data) in items.items():
                print(f'({arm} {label} {count} {data["program"]})',file=out)
        try:
            X["checked_program"]([D/"production-origin.lisp",state,digest,str(int(calls)),key,file,
                                  "transfer.sexp","shift.sexp"],kernel,log)
        except Exception:
            print(log.read_text()[:1800])
            raise


def trace(o,name):
    merged,selected = {},{}
    for arm in ("off",*o.arms):
        path = o.study/"raw"/"held"/name/arm
        n = (path/"read.txt").read_text().split()[1]
        rows = read(path/"tasks.tsv")
        assert len(rows)==256
        for r in rows:
            label = r["task"]
            merged[arm,label] = r
            if r["selected"]=="1" and r["status"]=="solved":
                assert arm!="off" and int(r["offered"]) and r["winner"]=="witness"
                selected[arm,label] = n,r
    dest = o.output/(name+".tsv")
    if o.kernel:
        state,digest = X["origin"](o,name)
        explain(o.kernel,state,digest,name[0] in "of",dest,selected)
    else:
        dest = o.record/(name+".tsv")
    tested = {(r["setting"],r["id"]):r for r in read(o.study/"stress"/(name+".tsv"))}
    def verdict(arm,label):
        x = merged[arm,label]["verdict"]
        if x=="miss":
            return x
        check = tested[arm,label]
        assert (check["original"]=="nil")== (x=="checked")
        return "checked" if all(check[k]=="nil" for k in ("original","paired","box")) else "wrong"
    records = []
    for detail in read(dest):
        arm,key = detail["arm"],detail["task"]
        n,r = selected.pop((arm,key))
        assert n==detail["through"]
        ng = int(detail["needed"])
        prior = merged["off",key]
        assert 1<=ng<=int(detail["edges"]) and 1<=int(detail["first"])<=int(n)
        assert len(set(detail["bodies"].split(",")))==ng
        assert ng==1 or detail["exact"]=="nil"
        category = "whole" if detail["exact"]!="nil" else "single" if ng==1 else "multiple"
        h01 = int((o.study/"raw"/"held"/name/"early/read.txt").read_text().split()[1])
        records.append(dict(run=name,**detail,category=category,late=int(int(detail["first"])>h01),
                            original=prior["verdict"],verdict=r["verdict"],
                            control=verdict("off",key),stress=verdict(arm,key),
                            saved=int(prior["paid"])-int(r["paid"]),program=r["program"]))
    assert not selected
    return records


def main(o):
    if o.kernel:
        o.kernel = o.kernel/"v2"
        o.releases = o.functions/"v2/gates/results"
        o.checkpoint = "h08"
    o.output.mkdir(parents=True)
    with ThreadPoolExecutor(max_workers=o.jobs) as pool:
        groups = pool.map(lambda name: trace(o,name),R["NAMES"])
        records = [row for items in groups for row in items]
    write(o.output/"origins.tsv",records)
    totals = {}
    for r in records:
        added = r["verdict"]=="checked" and r["original"]!="checked"
        robust = r["stress"]=="checked" and r["control"]!="checked"
        for kind in ("all",r["category"]):
            totals.setdefault((r["arm"],kind),Counter()).update(
                selected=1,checked=r["verdict"]=="checked",added=added,robust=robust,
                sound=r["stress"]=="checked",late=r["late"],late_added=added and r["late"],
                late_robust=robust and r["late"],called=bool(r["calls"]),saved=r["saved"])
    write(o.output/"counts.tsv",[dict(arm=k,source=s,**totals[k,s]) for k,s in sorted(totals)])


if __name__=="__main__":
    p = ArgumentParser(description=__doc__)
    for key in ("study","output","--kernel","--functions","--record"):
        p.add_argument(key,type=lambda x:Path(x).resolve())
    p.add_argument("--arms",nargs="+",default=["early","prefix","types","prepared"])
    p.add_argument("--jobs",type=int,default=2)
    args = p.parse_args()
    if bool(args.kernel)!=bool(args.functions) or bool(args.kernel)==bool(args.record):
        p.error("Supply kernel and functions to recompute or record to read")
    main(args)


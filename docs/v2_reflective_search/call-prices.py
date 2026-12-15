"""Replay each recorded nomination, comparing both policies to their uncached histories."""
from pathlib import Path
import argparse
import runpy
import subprocess
import tarfile

D = Path(__file__).resolve().parent
R = runpy.run_path(str(D/"unseen-report.py"))
L = R["L"]
P = R["P"]


def unpack(src,dest):
    with tarfile.open(src) as f:
        for item in f.getmembers():
            assert item.isfile() and Path(item.name).parts[0] in P["NAMES"]
            assert not (dest/item.name).exists()
        f.extractall(dest,filter="data")


def main(o):
    tree = o.after.resolve()/"v2"
    base = tree/"gates/results"
    old = o.before.resolve()/"v2"
    if o.read:
        unpack(o.read,base)
    out = o.out.resolve()
    out.mkdir(parents=True,exist_ok=True)
    args = []
    results = {}
    jobs = o.names or P["NAMES"]
    def identify(kernel,tag):
        t = runpy.run_path(str(kernel/"gates/x5-summary.py"))
        return R["identify"](t,kernel/"gates/results"/tag)
    files = []
    for tag in jobs:
        first = old/"gates/results"/tag
        second = base/tag
        a,ida,x = identify(old,tag)
        b,idb,y = identify(tree,tag)
        assert ida!=idb and a==b and x["state"][0]==y["state"][0]
        results[tag] = (x["state"],y["state"])
        args += [tag,str(first)+"/",str(second)+"/"]
        raw = out/"raw"/tag
        if tag[0]=="m":
            L["read"](tree,second,raw,"resume",str(base/"p45247")+"/")
        else:
            L["read"](tree,second,raw,b,"state.sexp")
        files += [second/f for f in ("manifest.json","events.sexp","process.jsonl")]
        files += [second/(k+".sexp") for k in y]
    with (out/"jobs.tsv").open("w") as f:
        subprocess.run(["sbcl","--dynamic-space-size","9500","--script",D/"call-prices-journal.lisp",*args],
                       cwd=tree,check=True,stdout=f)
    index = []
    totals = []
    data = R["table"](out/"jobs.tsv")
    for tag,(a,b) in results.items():
        rows = [r for r in data if r["run"]==tag]
        assert len(rows)==a[0] and sum(int(r["saving"]) for r in rows)==a[-1]-b[-1]
        for k in ("all","campaign","ablate","probe"):
            group = [r for r in rows if k in ("all",r["job"],r["mode"])]
            def amount(field):
                return sum(int(r[field]) for r in group)
            totals.append(dict(run=tag,kind=k,jobs=len(group),before=amount("before"),after=amount("after"),
                saving=amount("saving"),faster=sum(int(r["saving"])>0 for r in group),
                slower=sum(int(r["saving"])<0 for r in group),
                solver=amount("old-solve")-amount("solve"),hits=amount("hit")-amount("old-hit"),
                misses=amount("miss")-amount("old-miss"),replayed=amount("calls"),
                uses=amount("used"),extra_nomination=amount("nominate")-amount("old-nominate")))
        index.append(dict(run=tag,steps=a[0],old_wall=a[1],wall=b[1],old_cpu=a[2],cpu=b[2],old=a[-1],new=b[-1]))
    R["write"](out/"totals.tsv",totals)
    R["write"](out/"training.tsv",index)
    if o.pack:
        assert not o.names
        with tarfile.open(o.pack,"x:xz",preset=3) as f:
            for path in files:
                f.add(path,path.relative_to(base))


if __name__=="__main__":
    p = argparse.ArgumentParser(description=__doc__)
    for arg in ("before","after","out"):
        p.add_argument(arg,type=Path)
    p.add_argument("--names",nargs="+",choices=P["NAMES"])
    g = p.add_mutually_exclusive_group()
    g.add_argument("--read",type=Path)
    g.add_argument("--pack",type=Path)
    main(p.parse_args())

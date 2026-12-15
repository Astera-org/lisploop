"""Rebuild the validation measurements in 'Can the transitions in a solved program serve as a grammar?'."""
from argparse import ArgumentParser
from collections import Counter
from pathlib import Path
import runpy
import subprocess

D=Path(__file__).resolve().parent
R=runpy.run_path(str(D/"release-path.py"))
read,write=R["read"],R["write"]
METHODS="exact slots types normal paid flat names"
ROOTS={"functions":("n31981","h08"),"cross":("p14503","h10")}


def cases():
    for study,(key,h) in ROOTS.items():
        yield study,key,h,"all",METHODS
        if study=="functions":
            yield study,key,h,"restricted","restricted exact slots types"
        yield study,key,h,"witness","witness slots types"
        yield study,key,h,"earlier","earlier slots types"
        yield study,key,"h01","first","slots types paid normal"


def source(o,study):
    return getattr(o,study)/"v2"


def run(o):
    o.raw.mkdir(parents=True)
    for study,(key,h) in ROOTS.items():
        subprocess.run(["python3","-I","gates/x5-score.py","gates/results/"+key,"--checkpoint",h,
                        "--diagnostic","--arms","full","--skip-ablations","--jobs","1",
                        "--out",o.raw/key],cwd=source(o,study),check=True)
    for study,key,h,tag,flags in cases():
        base=source(o,study)/"gates/results"
        subprocess.run(["sbcl","--dynamic-space-size","7000","--script",D/"production-pilot.lisp",
                        base/key/(h+".sexp"),base/"tasks/x5/validation.sexp",o.raw/(key+"-"+tag+".tsv"),
                        "0","9","1250000",*flags.split()],cwd=o.experimental/"v2",check=True)


def compare(path,ref):
    # Time and allocation are measurements of this execution.
    skip={"seconds","cpu","allocated","build"}
    for a,b in zip(read(path),read(ref),strict=True):
        assert set(a)==set(b)
        assert all(a[k]==b[k] for k in set(a)-skip),(path,a,b)


def summarize(o):
    table=[]
    offers=[]
    pairs=[]
    evidence={}
    for study,key,h,tag,flags in cases():
        ref=Path(key)/"full/tasks.tsv"
        filename=key+"-"+tag+".tsv"
        if o.reference:
            compare(o.raw/ref,o.reference/ref)
            compare(o.raw/filename,o.reference/filename)
        full=read(o.raw/ref)
        data=read(o.raw/filename)
        methods=[m for m in flags.split() if m in METHODS.split()]
        assert len(data)==len(methods)*len(full) and len(full)==192
        assert all(r["task"]=="validation-%05d"%i for i,r in enumerate(full))
        assert all(r["method"]==methods[i%len(methods)] and int(r["id"])==i//len(methods)
                   for i,r in enumerate(data))
        for method in methods:
            subset=[r for r in data if r["method"]==method]
            evidence[key,tag,method]=subset
            count=Counter()
            def hits(r):
                return r["verdict"]=="checked"
            for old,r in zip(full,subset,strict=True):
                assert r["verdict"] in {"miss","checked","wrong"}
                assert 0<=int(r["search"])<=1250000
                assert int(r["level"])<=9
                assert (r["status"]=="fit")==bool(r["verdict"]!="miss")
                if r["status"]=="fit" and method=="exact":
                    assert r["exact"]=="1"
                c=hits(r)
                count.update(n=1,checked=c,wrong=r["verdict"]=="wrong",exact=c and r["exact"]=="1",
                             named=c and "disc" in r["program"],closure=c and "lambda" in r["program"],
                             pure_name=c and is_named(r),truncated=r["status"] in ("limited","cutoff"),
                             fuel=r["status"]=="fuel",unverified=r["status"]=="unverified",miss=r["status"]=="miss",
                             full_checked=hits(old),full_wrong=old["verdict"]=="wrong",
                             extra=c and not hits(old),common=c and hits(old),earlier=c and hits(old) and int(r["search"])<int(old["search"]),
                             new_wrong=r["verdict"]=="wrong" and old["verdict"]!="wrong",
                             full_cost=int(old["search"])+int(old["verification"]))
                if tag=="all" and r["verdict"]!="miss":
                    offers.append(dict(run=key,method=method,id=r["id"],verdict=r["verdict"],work=r["search"],
                                       normal=old["verdict"],usual_work=old["search"],earliest=r["level"],
                                       program=r["program"],normal_program=old["program"]))
                for k in ("search","judge","setup","excluded","links","splits","calls","tested"):
                    count[k]+=int(r[k])
            elapsed=lambda k:round(sum(float(r[k].replace("d","e")) for r in subset),6)
            table.append(dict(run=key,release=h,source=tag,method=method,**count,build_s=elapsed("build"),search_s=elapsed("seconds")))
    for study,(run,h) in ROOTS.items():
        comparisons=[(("all",a),("all",b)) for a,b in
                     (("normal","paid"),("paid","flat"),("flat","names"),("paid","types"),
                      ("names","types"),("exact","slots"),("slots","types"))]
        for m in ("slots","types"):
            comparisons.extend([((variant,m),("all",m)) for variant in ("restricted","witness","earlier","first")
                                 if (run,variant,m) in evidence])
        for (left,m),(right,n) in comparisons:
            a=evidence[run,left,m]
            b=evidence[run,right,n]
            old=sum(int(x["search"])+int(x["setup"]) for x in a)
            new=sum(int(x["search"])+int(x["setup"]) for x in b)
            pairs.append(dict(run=run,source=left,method=m,after=right,procedure=n,
                         wins=sum(x["verdict"]!="checked"==y["verdict"] for x,y in zip(a,b)),
                         losses=sum(x["verdict"]=="checked"!=y["verdict"] for x,y in zip(a,b)),
                         added_error=sum(x["verdict"]!="wrong"==y["verdict"] for x,y in zip(a,b)),
                         fixed_error=sum(x["verdict"]=="wrong"!=y["verdict"] for x,y in zip(a,b)),
                         change=sum(x["program"]!=y["program"] for x,y in zip(a,b)),
                         same_fit=sum(x["verdict"]==y["verdict"]=="checked" and x["program"]==y["program"]
                                      for x,y in zip(a,b)),
                         setup_and_search_saved=old-new))
    o.tables.mkdir(parents=True)
    for name,fields in (("results",table),("offers",offers),("pairs",pairs)):
        write(o.tables/(name+".tsv"),fields)


def is_named(row):
    import re
    heads=re.findall(r"\(([^ ()]+)",row["program"])
    return bool(heads) and all(h.startswith("disc") for h in heads)


if __name__=="__main__":
    p=ArgumentParser(description=__doc__)
    for k in ("raw","tables","--experimental","--functions","--cross","--reference"):
        p.add_argument(k,type=lambda x:Path(x).resolve())
    o=p.parse_args()
    if o.experimental:
        if not (o.functions and o.cross):
            p.error("Choose a source for both studies")
        run(o)
    summarize(o)


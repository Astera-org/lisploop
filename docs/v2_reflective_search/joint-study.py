"""Compare solving for a tuple of expressions with a separate search at each start."""
import argparse
import hashlib
import runpy
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

D=Path(__file__).resolve().parent
io=runpy.run_path(str(D/"demand-service.py"))
read,write=io["inspect"],io["write"]
methods=("joint","reset","serial","distinct")
kinds=("call","fold","each")
versions={"original":"joint","calls":"jointCall","cells":"jointCall"}
cap=5000000


def price(row):
    return int(float(row["price"].split("d")[0]))


def fit(row):
    return row["status"]=="fit"


def correct(row):
    return row["near"]==row["wide"]=="96"


def records(out,mode):
    cases={}
    for f in sorted((out/mode).glob("*.tsv")):
        for r in read(f):
            key=r["kind"],int(r["id"])
            assert key[0] in kinds and 1<=key[1]<=96 and r["method"] in methods
            case=cases.setdefault(key,{})
            assert r["method"] not in case, (mode,f,key)
            assert 0<=int(r["work"])<=cap
            if mode=="original" and r["kind"]!="fold":
                assert r["status"]=="unsupported"
            else:
                assert r["status"] in (("fit","cutoff") if mode=="cells" else ("fit","cutoff","memory"))
            assert fit(r)==(price(r)>0)==(r["first"]!="nil" and r["second"]!="nil")
            assert price(r)<=int(r["size"])<=10
            assert 0<=int(r["near"])<=96 and 0<=int(r["wide"])<=96
            if not fit(r):
                assert r["near"]==r["wide"]=="0"
            case[r["method"]]=r
    assert len(cases)==288
    for case in cases.values():
        assert set(case)==set(methods)
        assert len({price(r) for r in case.values() if fit(r)})<=1
        a,b=case["joint"],case["reset"]
        if fit(a) and fit(b):
            assert (a["first"],a["second"])==(b["first"],b["second"])
    return cases


def summary(mode,kind,name,pairs):
    both=[(a,b) for a,b in pairs if correct(a) and correct(b)]
    out=dict(mode=mode,kind=kind,method=name,n=len(pairs),
             fits=sum(fit(b) for a,b in pairs),
             checked=sum(correct(b) for a,b in pairs),
             wrong=sum(fit(b) and not correct(b) for a,b in pairs),
             wide_only=sum(b["near"]=="96" and not correct(b) for a,b in pairs),
             memory=sum(b["status"]=="memory" for a,b in pairs),
             cutoff=sum(b["status"]=="cutoff" for a,b in pairs),
             gain_vs_joint=sum(correct(b) and not correct(a) for a,b in pairs),
             lost_vs_joint=sum(correct(a) and not correct(b) for a,b in pairs),
             common=len(both),joint_work=sum(int(a["work"]) for a,b in both),
             common_work=sum(int(b["work"]) for a,b in both),
             dearer=sum(int(a["work"])<int(b["work"]) for a,b in both),
             cheaper=sum(int(a["work"])>int(b["work"]) for a,b in both))
    for k in "work tests starts read closed links splits calls judge".split():
        out[k]=sum(int(b[k]) for a,b in pairs)
    return out


def compare(out):
    original=records(out,"original")
    ordinary=records(out,"calls")
    large=records(out,"cells")
    for key, case in ordinary.items():
        if key[0]=="fold":
            assert original[key]==case
        for m,r in case.items():
            if r["status"]!="memory":
                assert large[key][m]==r
    stats=[]
    for mode,cases in (("calls",ordinary),("cells",large)):
        for kind in (*kinds,"all"):
            for method in methods:
                pairs=[(v["joint"],v[method]) for (t,_),v in cases.items() if kind in (t,"all")]
                stats.append(summary(mode,kind,method,pairs))
    write(out/"comparisons.tsv",stats)
    a,b=read(out/"exhaustive.tsv"),read(out/"recheck.tsv")
    assert a==b and len(a)==18
    assert (out/"single.tsv").read_bytes()==(D/"results/requirements/conditional/lazy.tsv").read_bytes()

def rerun(work,out,jobs):
    data=work/"list.sexp"
    out.mkdir(parents=True)
    for version in sorted(set(versions.values())):
        subprocess.run([sys.executable,"-I",D/"versions.py","restore",version,work/version],check=True)
    subprocess.run([sys.executable,"-I",D/"make-joint.py",data],check=True)
    (out/"SHA256SUMS").write_text(hashlib.sha256(data.read_bytes()).hexdigest()+"  list.sexp\n")
    def run(item):
        version, destination, *args=item
        with (out/destination).open("x") as stream:
            subprocess.run(["sbcl","--dynamic-space-size","12000","--script",*map(str,args)],
                           cwd=work/version/"v2",stdout=stream,check=True)
    run(("joint","truth.txt",D/"joint-study.lisp",data,0,1,0))
    assert (out/"truth.txt").read_text()=="All 288 programs matched 208 observations each.\n"
    tasks=[("joint","exhaustive.tsv",D/"joint-check.lisp"),
           ("jointCall","recheck.tsv",D/"joint-check.lisp"),
           ("joint","single.tsv",D/"guard-check.lisp","lazy")]
    for mode,version in versions.items():
        (out/mode).mkdir()
        for i in range(4):
            extra=[cap] if mode=="cells" else []
            tasks.append((version,f"{mode}/{i}.tsv",D/"joint-study.lisp",data,i,4,cap,*extra))
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        list(pool.map(run,tasks))


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("work",type=Path)
    p.add_argument("--jobs",type=int,default=3)
    p.add_argument("--tables",action="store_true")
    o=p.parse_args()
    work=o.work.resolve()
    out=work/"experiments"
    if not o.tables:
        rerun(work,out,o.jobs)
    compare(out)

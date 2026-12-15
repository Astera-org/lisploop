"""Check the public comparisons against the previous full service control."""
from argparse import ArgumentParser
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import runpy
import subprocess

D = Path(__file__).resolve().parent
S = runpy.run_path(str(D/"sketch-experiment.py"))
read, write = S["read"], S["write"]
P = D/"results"/"requirements"/"typed"/"public"
METHODS = "off root grid grid-joint grid-guarded grid-root grid-first grid-wide grid-closed".split()
SUITES = ("public/eclist", "x7-lifted", "public/lf250", "public/1darc")


def run(tree, teachers, out, jobs):
    out.mkdir(parents=True)
    lessons = sorted(teachers.glob("*-teachers.sexp"))
    assert len(lessons) == 4

    def job(args):
        suite, role = args
        file = out / (Path(suite).name+"-"+role+".tsv")
        print(file, flush=True)
        with file.open("x") as target:
            subprocess.run(["sbcl","--noinform","--dynamic-space-size","13000","--script",
                            D/"sketch-public.lisp",suite,role,*lessons],
                           cwd=tree/"v2",stdout=target,check=True)
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        list(pool.map(job,[(s,r) for s in SUITES for r in ("cold","lib")]))


def check(out):
    groups, diff = defaultdict(list), []
    for ref in sorted(P.glob("*.tsv")):
        tag = ref.stem
        rows = iter(read(out / ref.name))
        original = (r for r in read(ref) if r["method"]=="select")
        for old in original:
            bundle = {}
            for m in METHODS:
                r = next(rows)
                assert all(old[k]==r[k] for k in ("suite","dictionary","i","name"))
                assert r["method"]==m and r["s-unverified"]=="0" and r["verdict"]!="defect"
                assert 0<=int(r["s-paid"])+int(r["demands"])<=int(r["work"])<=min(3_000_000,int(r["paid"]))
                if m=="off":
                    assert all(old[k]==r[k] for k in old.keys() & r.keys() if k!="method"), (tag,r["i"])
                    assert r["demands"]==old["d-paid"]
                bundle[m]=dict(r,judge=0)
            for key in ("all",tag,old["dictionary"],"eligible" if r["eligible"]=="1" else "other"):
                groups[key].append(bundle)
            for m in METHODS:
                a = "grid" if m.startswith("grid-") else "off"
                l,r = bundle[a],bundle[m]
                if (l["verdict"],l["program"])!=(r["verdict"],r["program"]):
                    diff.append(dict(panel=tag,i=r["i"],name=r["name"],method=m,base=a,eligible=r["eligible"],
                                     before=l["verdict"],after=r["verdict"],winner=r["winner"],
                                     saved=int(l["paid"])-int(r["paid"]),prior=l["program"],program=r["program"]))
        assert next(rows,None) is None
    assert len(groups["all"])==2974
    summary=[]
    for key, records in sorted(groups.items()):
        for a in ("off","grid"):
            for m in METHODS:
                stat=S["comparison"](key,m,records,a)
                del stat["judge"]
                summary.append(stat)
    write(out/"totals.tsv",summary)
    if diff:
        write(out/"changes.tsv",diff)


if __name__=="__main__":
    cli=ArgumentParser(description=__doc__)
    cli.add_argument("out",type=Path)
    cli.add_argument("--tree",type=Path)
    cli.add_argument("--teachers",type=Path)
    cli.add_argument("--jobs",type=int,default=3)
    opts=cli.parse_args()
    if opts.tree:
        run(opts.tree.resolve(),opts.teachers.resolve(),opts.out.resolve(),opts.jobs)
    check(opts.out)

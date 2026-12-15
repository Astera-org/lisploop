"""Compare the original placement decision to its missing subtrials."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import runpy
import subprocess

D = Path(__file__).resolve().parent
S = runpy.run_path(str(D / "isolated.py"))
read = runpy.run_path(str(D / "inactive.py"))["load"]
FIELDS = ("passes","checked","wrong","calls","gains","losses","new_wrong","fixes","added_calls",
          "dominated","common_saved","callback","paid","saved","work")
ARMS = ("original","placed","coarseCalls")


def trial(solver, name, paths, folder, event, identity):
    src = paths / event["file"]
    dest = folder/name/src.with_suffix(".tsv").name
    cmd = ["sbcl","--dynamic-space-size","9000","--script",D/"admission-trial.lisp",src,
           identity,name,dest]
    subprocess.run(cmd,cwd=solver.resolve()/"v2",check=True)


def collect(raw, event, key):
    seed = int(event["seed"])
    step = int(event["step"])
    names = event["names"].split(",")
    out = []
    for cap in S["CAPS"]:
        rows = [r for r in raw if int(r["cap"])==cap]
        assert [r["kind"] for r in rows] == ["base","wide","all-lifted"]+["lifted"]*len(names)
        assert rows[2]["names"]==event["names"] and names==[r["names"] for r in rows[3:]]
        proposed = rows[1]["names"].split(",")
        assert len(proposed)==len(set(proposed))==int(event["proposals"]) and set(names)<=set(proposed)
        for row in rows:
            assert int(row["seed"])==seed and row["consumer"]=="branch" and row["active"]=="0"
            one = row["kind"]=="lifted"
            if one:
                assert int(row["campaign"])==step
                if key=="original" and cap==1000000:
                    assert not int(row["nominations"])
            if len(names)==1 and one:
                assert all(rows[2][k]==v for k,v in row.items() if k not in ("seconds","kind","work"))
            summary = S["compare"](rows[0],row)
            out.append(dict(solver=key,seed=seed,step=step,cap=cap,kind=row["kind"],
                            names=row["names"] if row["kind"]!="wide" else "",
                            width=row["width"],nominated=row["nominations"] if one else "",
                            **{k:int(summary[k]) for k in FIELDS}))
    assert len(out)==len(raw)
    return out


def report(o,events,arms):
    tr = []
    for key in arms:
        for event in events:
            name = Path(event["file"]).with_suffix(".tsv").name
            tr.extend(collect(read(o.out/"raw"/key/name),event,key))
    S["write"](o.out/"campaigns.tsv",tr)
    totals = []
    for key in arms:
        for cap in S["CAPS"]:
            for kind in ("base","wide","all-lifted","lifted"):
                rows = [r for r in tr if (r["kind"],r["cap"],r["solver"])==(kind,cap,key)]
                assert len(rows)==(sum(len(e["names"].split(",")) for e in events) if kind=="lifted" else len(events))
                votes = sum(bool(int(r["nominated"] or 0)) for r in rows)
                totals.append(dict(solver=key,cap=cap,kind=kind,n=len(rows),nominated=votes,
                    used=sum(r["calls"]>0 for r in rows),passing_calls=sum(r["passes"] for r in rows if r["calls"]),
                    passing_nominated=sum(r["passes"] for r in rows if int(r["nominated"] or 0)),
                    **{k:sum(r[k] for r in rows) for k in FIELDS}))
    S["write"](o.out/"totals.tsv",totals)


def run(o):
    events = read(o.replay/"index.tsv")
    assert len(events)==len(set((e["seed"],e["step"]) for e in events))
    solvers = dict(o.extra)
    assert not set(solvers).intersection(ARMS) and len(o.extra)==len(solvers)
    arms = [*ARMS,*solvers]
    if o.train:
        src = o.train.resolve()/"v2"
        ids = {s:S["source"](runpy.run_path(str(src/"gates/x5.py")),src/"gates/results",s)[0]
               for s in S["SEEDS"]}
        solvers.update(zip(ARMS,(o.train,o.placed,o.projected),strict=True))
        raw = o.out.resolve()/"raw"
        todo = []
        for key in (list(dict(o.extra)) if o.only else arms):
            (raw/key).mkdir(parents=True)
            todo.extend((key,event) for event in events)
        def work(item):
            key,event = item
            trial(Path(solvers[key]),key,o.replay.resolve(),raw,event,ids[int(event["seed"])])
        with ThreadPoolExecutor(max_workers=o.jobs) as pool:
            list(pool.map(work,todo))
    report(o,events,arms)


if __name__=="__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("replay",type=Path)
    p.add_argument("out",type=Path)
    for k in ("train","placed","projected"):
        p.add_argument("--"+k,type=Path)
    p.add_argument("--extra",action="append",nargs=2,default=[],metavar=("NAME","TREE"))
    p.add_argument("--only",action="store_true",help="Run just the extra solvers, read other arms from out")
    p.add_argument("--jobs",type=int,default=2)
    run(p.parse_args())

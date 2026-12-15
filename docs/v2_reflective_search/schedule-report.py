"""Validate matched fixed-state interventions and compare costs and verdicts."""
from pathlib import Path
import argparse
import json
import runpy

D = Path(__file__).resolve().parent
R = runpy.run_path(str(D / "schedule-run.py"))
S = runpy.run_path(str(D / "isolated.py"))
L = runpy.run_path(str(D / "inactive.py"))["load"]
V = R["VERSIONS"]
CAPS = S["CAPS"]
write = S["write"]
rank = {"checked":1,"wrong":-1,"miss":0}


def load(path, versions=None):
    versions = versions or V
    rows = {}
    for solver in versions:
        for r in L(path / (solver+".tsv")):
            cap, i = int(r["cap"]),int(r["id"])
            assert r["run"] in R["NAMES"] and 0<=i<192 and cap in CAPS
            assert 0<=int(r["paid"])<=cap and r["verdict"] in rank
            key = r["run"],cap,i
            slots = rows.setdefault(key,{})
            assert not slots or all(a["width"]==r["width"] for a in slots.values())
            assert r["verdict"]=="checked" or not r["calls"]
            assert solver not in slots
            slots[solver] = r
    assert len(rows)==len(CAPS)*len(R["NAMES"])*192 and all(len(v)==len(versions) for v in rows.values())
    return rows


def difference(row):
    a,b = row
    return int(a["paid"])-int(b["paid"])


def summary(block,old,new,**info):
    pairs = [(s[old],s[new]) for s in block]
    def changes(k):
        return sum(y["verdict"]==k!=x["verdict"] for x,y in pairs), sum(x["verdict"]==k!=y["verdict"] for x,y in pairs)
    mutual = [(x,y) for x,y in pairs if x["verdict"]==y["verdict"]=="checked"]
    gains,losses = changes("checked")
    errors,fixes = changes("wrong")
    return dict(before=old,solver=new,**info,n=len(pairs),
                checked=len(mutual)+gains,wrong=sum(b["verdict"]=="wrong" for _,b in pairs),
                gains=gains,losses=losses,errors=errors,fixes=fixes,
                moved=sum(difference(p)!=0 for p in pairs),
                calls=sum(bool(y["calls"]) for x,y in pairs),
                changed_calls=sum(x["calls"]!=y["calls"] for x,y in mutual),
                common=len(mutual),common_saved=sum(map(difference,mutual)),
                paid=sum(int(y["paid"]) for x,y in pairs),saved=sum(map(difference,pairs)))


def outside(o):
    rows = load(o.raw)
    index = json.loads((o.data / "index.json").read_text())
    other = json.loads((o.original / "index.json").read_text())
    seen = {v["expression"] for k,v in other.items() if k.startswith(("stream-","validation-"))}
    task = {i:index[f"validation-{i:05d}"] for i in range(192)}
    groups = {"all":list(task),"different":[i for i,t in task.items() if t["expression"] not in seen]}
    for root in ("scan","fold","tabulate","where"):
        groups[root] = [i for i,t in task.items() if t["root"]==root]
    stats = []
    changes = []
    for old,new in [(V[0],t) for t in V]+[(V[1],V[2]),(V[2],V[3])]+[(V[3],t) for t in V[4:]]:
        for cap in CAPS:
            for run in ["all",*R["NAMES"]]:
                for group,ids in groups.items():
                    if run!="all" and group!="all":
                        continue
                    sample = [rows[k,cap,i] for k in R["NAMES"] if run in ("all",k) for i in ids]
                    assert sample
                    stats.append(summary(sample,old,new,cap=cap,run=run,group=group))
            for (name,budget,i),by_method in sorted(rows.items()):
                a,b = by_method[old],by_method[new]
                if budget==cap and a["verdict"]!=b["verdict"]:
                    changes.append(dict(before=old,solver=new,cap=cap,run=name,id=i,root=task[i]["root"],
                                        baseline=a["verdict"],after=b["verdict"],saved=difference((a,b))))
    write(o.out/"outside.tsv",stats)
    if changes:
        write(o.out/"changes.tsv",changes)


def controls(o):
    stats = []
    for name in R["VERSIONS"]:
        base = o.prior if name==V[0] else o.positions/name
        for cap in CAPS:
            trial = [r for r in L(base/"isolated"/"trials.tsv") if int(r["cap"])==cap]
            controls = [r for r in L(base/"inactive"/"ineligible.tsv") if int(r["cap"])==cap]
            for key in ("enabled","traditional","inactive"):
                tests = [r for r in controls if r["kind"]==key]
                assert len(tests)==6 and not any(int(r["calls"]) for r in tests)
                stats.append(dict(solver=name,cap=cap,route=key,tests=len(tests),
                                  moved=sum(int(r["moved"]) for r in tests),
                                  accepted=sum(int(r["passes"]) for r in tests),
                                  gains=sum(int(r["gains"]) for r in tests),
                                  losses=sum(int(r["losses"]) for r in tests),
                                  errors=sum(int(r["new_wrong"]) for r in tests),
                                  fixes=sum(int(r["fixes"]) for r in tests),
                                  changed_work=sum(int(r["saved"])!=0 for r in tests)))
            for seed in S["SEEDS"]:
                ref, = (r for r in trial if r["kind"]=="base" and int(r["seed"])==seed and r["consumer"]=="branch")
                test, = (r for r in controls if r["kind"]=="base" and int(r["seed"])==seed)
                assert all(ref[k]==test[k] for k in ("work","checked","wrong","paid"))
    write(o.out/"controls.tsv",stats)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    for arg in ("raw","data","original","positions","prior","out"):
        p.add_argument(arg,type=Path)
    p.add_argument("--extra",action="append",default=[])
    arg = p.parse_args()
    assert len(set(arg.extra))==len(arg.extra) and not set(arg.extra).intersection(V)
    V = V+tuple(arg.extra)
    arg.out.mkdir(exist_ok=True,parents=True)
    outside(arg)
    controls(arg)

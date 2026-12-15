"""Paired interventions at two caps, grouped by distinct validation task as well as by release."""
from pathlib import Path
import argparse
import collections
import json
import runpy

D = Path(__file__).resolve().parent
B = runpy.run_path(str(D / "schedule-report.py"))
P = B["R"]
V = ("quotientCalls","boundedMaps","padBase","padMaps","probes")
PAIRS = [(V[0],v) for v in V]+list(zip(V[1:],V[2:]))+[(V[1],V[-1])]
DRAWS = ("20270412","20270419")


def read(index_file, streams):
    index = json.loads(index_file.read_text())
    return [r for k,r in sorted(index.items()) if k.startswith(streams)]


def confirm(o):
    seen = read(o.population/"index.json", ("stream-","validation-"))
    seen += read(o.development/"index.json", "validation-")
    assert len(seen)==2384
    old = {t["expression"] for t in seen}
    table = {}
    teacher = {}
    for s in DRAWS:
        tasks = read(o.draws/("draw-"+s)/"index.json","validation-")
        assert len(tasks)==192
        for i,t in enumerate(tasks):
            teacher[s,i] = t
        for (name,cap,i),by in B["load"](o.raw/s,V).items():
            if name[0] in "nl":
                # Projected output conflicts concern joint calls only.
                assert by["padMaps"]==by["probes"], (s,name,cap,i,by)
            table[s,i,name,cap] = by
    o.out.mkdir(parents=True,exist_ok=True)
    changes,stats = [],[]
    for (s,i,name,cap),by in sorted(table.items()):
        for before,after in PAIRS:
            a,b = by[before],by[after]
            if a["verdict"]!=b["verdict"] or a["calls"]!=b["calls"]:
                changes.append(dict(draw=s,id=i,root=teacher[s,i]["root"],name=name,
                              cap=cap,before=before,after=after,was=a["verdict"],now=b["verdict"],
                              old_calls=a["calls"],calls=b["calls"],saved=B["difference"]((a,b))))
    frequency = collections.Counter(t["expression"] for t in teacher.values())
    for s in ("all",*DRAWS):
        units = [k for k in teacher if s in ("all",k[0])]
        for group in ("all","different","unique","scan","fold","where","tabulate"):
            if s!="all" and group not in ("all","different"):
                continue
            tasks = [k for k in units if keep(teacher[k],group,old,frequency)]
            assert tasks
            for names in (P["NAMES"],[k for k in P["NAMES"] if k[0] in "of"]):
                for cap in B["CAPS"]:
                    for before,after in PAIRS:
                        count = collections.Counter()
                        pairs = []
                        for draw,i in tasks:
                            diff = set()
                            for name in names:
                                by = table[draw,i,name,cap]
                                pairs.append(by)
                                x,y = (by[v]["verdict"] for v in (before,after))
                                if x!=y:
                                    diff.update(("lost" if x=="checked" else "gain",) if "checked" in (x,y) else ())
                                    diff.update(("fix" if x=="wrong" else "error",) if "wrong" in (x,y) else ())
                            count.update(diff)
                            count["changed"] += bool(diff)
                            count["mixed"] += {"gain","lost"}<=diff
                        stats.append(B["summary"](pairs,before,after,draw=s,group=group,cap=cap,
                                 mode="all" if len(names)==len(P["NAMES"]) else "branch",
                                 tasks=len(tasks),expressions=len({teacher[k]["expression"] for k in tasks}),
                                 **{"task_"+k:count[k] for k in ("gain","lost","error","fix","changed","mixed")}))
    B["write"](o.out/"totals.tsv",stats)
    if changes:
        B["write"](o.out/"changes.tsv",changes)


def keep(t,group,old,frequency):
    if group in ("different","unique"):
        return t["expression"] not in old and (group!="unique" or frequency[t["expression"]]==1)
    return group=="all" or group==t["root"]


if __name__=="__main__":
    p = argparse.ArgumentParser(description=__doc__)
    for k in ("raw","population","development","draws","out"):
        p.add_argument(k,type=Path)
    confirm(p.parse_args())

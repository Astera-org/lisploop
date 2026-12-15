"""Separate an observable library role from actual occurrences on the test."""
from collections import Counter,defaultdict
import argparse
from pathlib import Path
import runpy

D=Path(__file__).resolve().parent
M=runpy.run_path(str(D/"interface-report.py"))


def summarize(o):
    comparisons=M["read"](o.tables/"comparisons.tsv")
    changes=defaultdict(list)
    def rowkey(r):
        return r["run"],r["hour"],r["helpers"],r["test"]
    for r in M["read"](o.tables/"changes.tsv"):
        changes[rowkey(r)].append(r)
    source=o.tree/"v2/gates/results"
    catalog={}
    used={rowkey(r)[:3]:int(r["direct"] or 0)>0 for r in comparisons if r["test"]=="total"}
    assert len(used)==50
    groups=defaultdict(list)
    for r in comparisons:
        run,hour,name,test=rowkey(r)
        groups[test,"all"].append(r)
        if test=="joint":
            continue
        if (run,hour) not in catalog:
            rows=M["read"](source/run/"score"/hour/"info/entries.tsv")
            catalog[run,hour]={x["name"]:x for x in rows}
        e=catalog[run,hour][name]
        role="composed-hof" if e["kind"]=="hof" and e["general"]=="0" else "other"
        groups[test,role].append(r)
        groups[test,"occurred" if used[run,hour,name] else "absent"].append(r)
    for (test,label),rows in sorted(groups.items()):
        ups,downs=set(),set()
        c=Counter()
        for r in rows:
            c.update({k:int(r[k] or 0) for k in "n gains losses fixed new_wrong through_gain saved common_saved net changed_price changed_program".split()})
            if test!="joint":
                c.update(used=int(used[rowkey(r)[:3]]))
            moved=changes[rowkey(r)]
            def changed(a,b):
                return [x["task"] for x in moved if x[a]=="checked"!=x[b]]
            gained,lost=changed("after","before"),changed("before","after")
            assert len(gained)==int(r["gains"]) and len(lost)==int(r["losses"])
            ups.update(gained)
            downs.update(lost)
        def recipes(ids):
            return len({k.split("-")[-1] for k in ids})
        yield dict(test=test,group=label,comparisons=len(rows),**c,won_tasks=len(ups),lost_tasks=len(downs),
                   won_recipes=recipes(ups),lost_recipes=recipes(downs))


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    for arg in ("tree","tables","out"):
        cli.add_argument(arg,type=Path)
    options=cli.parse_args()
    M["write"](options.out,list(summarize(options)))

"""Per-problem contrasts for learned entries. Coverage metadata is joined after solving."""
from collections import defaultdict
import argparse
from pathlib import Path
import runpy

D = Path(__file__).resolve().parent
driver = runpy.run_path(str(D / "lift-run.py"))
read, write = [driver[name] for name in ("read", "write")]
COSTS = D / "results/requirements/sketch/checks/teachers.tsv"
BILLS = D / "results/requirements/bindings/packed/learn.log"


def right(r):
    return r["verdict"] == "sound"


def wrong(r):
    return r["verdict"] == "impostor"


def contrast(group, method, control, pairs):
    common = [(x,y) for x,y in pairs if right(x) and right(y)]
    gains = [y for x,y in pairs if right(y) and not right(x)]
    def saving(source):
        return sum(int(a["paid"])-int(b["paid"]) for a,b in source)
    rows = [y for _,y in pairs]
    uses = [r for r in rows if r["used"]!="none"]
    callbacks = [r for r in rows if r["winner"]=="callback" and r["program"]!="none"]
    multiple = [r for r in callbacks if int(r["width"])>1]
    return dict(group=group, method=method, base=control, n=len(rows), checked=sum(map(right,rows)),
                wrong=sum(map(wrong,rows)), gained=len(gains), lost=sum(map(right,(x for x,y in pairs)))-len(common),
                introduced=sum(not wrong(x) and wrong(y) for x,y in pairs),
                removed=sum(wrong(x) and not wrong(y) for x,y in pairs),
                cost=sum(int(r["paid"]) for r in rows), saved=saving(pairs),
                common=len(common), common_saved=saving(common),
                cheaper=sum(int(x["paid"])>int(y["paid"]) for x,y in common),
                dearer=sum(int(x["paid"])<int(y["paid"]) for x,y in common),
                route=sum(int(r["c-paid"]) for r in rows), demands=sum(int(r["demands"]) for r in rows),
                library=len(uses), library_checked=sum(map(right,uses)), library_wrong=sum(map(wrong,uses)),
                new_calls=sum(r["used"]!="none" for r in gains),
                callback=len(callbacks), trace_checked=sum(map(right,callbacks)),
                trace_wrong=sum(map(wrong,callbacks)), multi=len(multiple), multi_checked=sum(map(right,multiple)),
                multi_wrong=sum(map(wrong,multiple)), gained_multi=sum(int(r["width"])>1 for r in gains),
                judge=sum(int(r["judge"]) for r in rows))


def summarize(a):
    data=driver["collect"](a)
    groups=defaultdict(list)
    for r in read(a.coverage):
        key = panel, suite, i = r["panel"], r["suite"], int(r["id"])
        seen = int(r["known"])>0
        kind = "repeat" if seen else "new"
        for group in ("all", kind, panel, panel+"/"+suite, kind+"/"+panel):
            groups[group].append(key)
        if not seen:
            groups["false-match" if int(r["given"]) else "no-match"].append(key)
        if key not in {("extra", "last", 27), ("recurrences", "last", 119)}:
            groups["minus-inspected"].append(key)
    assert set(groups["all"]) == {sig for sig, _ in data} and len(set(groups["all"])) == len(groups["all"])
    totals, changes, use, cost = [], [], [], []
    bill = BILLS.read_text().splitlines()[1]
    learned = int(bill.split("total ")[1])
    acquired = sum(int(r["paid"])+int(r["judge"]) for r in read(COSTS))
    for method in a.methods:
        prefix = "select-" if method.startswith("select-") else ""
        bases = [prefix+"cold"]
        if method == prefix+"full":
            bases.extend([prefix+"passive",prefix+"single",prefix+"multi"])
        if method == "full":
            bases.append("select-cold")
        for base in bases:
            if base not in a.methods:
                continue
            for group, keys in groups.items():
                pairs = [(data[k,base],data[k,method]) for k in keys]
                result = contrast(group,method,base,pairs)
                totals.append(result)
                if group!="all" or base==method:
                    continue
                for (panel,suite,i), (x,y) in zip(keys,pairs,strict=True):
                    if x["verdict"]!=y["verdict"]:
                        changes.append(dict(panel=panel,suite=suite,i=i,method=method,base=base,
                                            before=x["verdict"],after=y["verdict"],winner=y["winner"],
                                            name=y["name"],width=y["width"],saved=int(x["paid"])-int(y["paid"]),
                                            first=x["program"],program=y["program"]))
                if base.endswith("cold") and method==prefix+"full":
                    s=result["saved"]
                    total=learned+acquired
                    cost.append(dict(method=method,base=base,service=result["cost"],saved=s,learning=learned,
                                     acquisition=acquired,net=s-total,at_reuse=s-learned,
                                     panels=(total+s-1)//s if s>0 else "never"))
        selected = defaultdict(list)
        for k in groups["all"]:
            y = data[k,method]
            if y["name"]!="none":
                selected[y["name"]].append((data[k,prefix+"cold"],y))
        for name, pairs in sorted(selected.items()):
            use.append(contrast(name,method,prefix+"cold",pairs))
    for name,rows in (("totals",totals),("changes",changes),("use",use),("cost",cost)):
        write(a.output/(name+".tsv"), rows)


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("output", type=Path)
    cli.add_argument("coverage", type=Path)
    cli.add_argument("--shards", type=int, default=2)
    cli.add_argument("--budget", type=int, default=5_000_000)
    cli.add_argument("--methods", nargs="+", default=driver["METHODS"])
    summarize(cli.parse_args())

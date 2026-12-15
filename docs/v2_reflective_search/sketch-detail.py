"""Offline overlap, fixed-position composition, and service costs for the leading sketch."""
from argparse import ArgumentParser
from collections import Counter, defaultdict
from pathlib import Path
import runpy

D = Path(__file__).resolve().parent
S = runpy.run_path(str(D / "sketch-experiment.py"))
read, write = S["read"], S["write"]


def parts(source):
    # These are flat-printed Lisp lists of ground expression trees.
    # The experiment has no strings, comments, dotted pairs or quoting.
    assert source.startswith("(") and source.endswith(")")
    assert not set(source).intersection(';"|\\')
    depth, start = 0, 1
    for i in range(1, len(source)):
        if depth == 0 and source[i] in " )":
            assert start < i
            yield source[start:i]
            start = i + 1
        elif source[i] == "(":
            depth += 1
        elif source[i] == ")":
            depth -= 1
    assert depth == 0 and start == len(source)


def index(path):
    positions, aligned = defaultdict(set), set()
    for r in read(path):
        ref = (r["signature"], r["context"])
        key = (ref, r["fillings"])
        assert key not in aligned
        aligned.add(key)
        for i, expr in enumerate(parts(key[1])):
            positions[ref, i].add(expr)
    return positions, aligned


def evaluate(out, census, inventory, teachers):
    methods = [r["method"] for r in read(out/"totals.tsv") if r["panel"]=="all"]
    assert len(methods)==len(set(methods)) and "off" in methods and "grid" in methods
    labels = {(r["panel"],r["suite"],r["id"]):r for r in read(census)}
    assert len(labels) == 1184
    positions, aligned = index(inventory)
    costs = list(read(teachers/"cost.tsv"))
    assert sum(int(r["tasks"]) for r in costs)==1184
    acquisition = sum(int(r["paid"])+int(r["judge"]) for r in costs)
    groups, sources, uses = defaultdict(list), defaultdict(Counter), []
    for panel in S["PANELS"]:
        files=sorted(out.glob(f"{panel}-[0-9]*.tsv"))
        for shard, file in enumerate(files):
            data = S["validate"](file,panel,shard,len(files),methods)
            for (suite,n), rows in sorted(data.items()):
                sample=labels.pop((panel,suite,str(n)))
                common=sample["known"]!="0"
                plausible=sample["given"]!="0"
                assert 0 <= int(sample["known"]) <= int(sample["given"]) <= int(sample["tested"])
                for k in ("all", "repeat" if common else "new", "given" if plausible else "no-fit"):
                    groups[k].append(rows)
                if not common:
                    groups[panel+"/new"].append(rows)
                if not common and plausible:
                    groups["false-match"].append(rows)
                for arm,r in rows.items():
                    if r["winner"]!="sketch":
                        continue
                    ref = (sample["signature"], r["context"])
                    if r["program"]=="none":
                        kind = "withdrawn"
                    elif arm.endswith("closed"):
                        kind = "closed"
                    else:
                        fills = r["fillings"]
                        terms = list(parts(fills))
                        assert len(terms)==int(r["slots"]) and positions[ref,0]
                        kind = ("literal" if (ref,fills) in aligned else
                                "combined" if all(expr in positions[ref,i] for i,expr in enumerate(terms)) else
                                "new-piece")
                    verdict = r["verdict"]
                    accepted = verdict == "sound"
                    if accepted and kind in ("closed","literal"):
                        assert common, (sample, arm, r["program"])
                    baseline = rows["grid" if arm.startswith("grid-") else "off"]
                    for k in ("all", "repeat" if common else "new"):
                        cnt = sources[k, arm, kind]
                        cnt["n"]+=1
                        cnt["checked"]+=accepted
                        cnt["wrong"]+=verdict=="impostor"
                        cnt["gained"]+=accepted and baseline["verdict"]!="sound"
                        cnt["lost"]+=not accepted and baseline["verdict"]=="sound"
                    uses.append(dict(panel=panel,suite=suite,id=n,method=arm,kind=kind,known=int(common),
                                     given=int(plausible),verdict=verdict,before=baseline["verdict"],
                                     program=r["program"],slots=r["fillings"]))
    assert not labels
    write(out/"sources.tsv", [dict(cohort=k,method=m,kind=t,**v)
                              for (k,m,t),v in sorted(sources.items())])
    write(out/"usage.tsv",uses)
    write(out/"overlap.tsv", [S["comparison"](k,m,rows,base) for k,rows in groups.items()
                              for base in ("off","grid") for m in methods])
    cost = []
    for m in methods:
        if m in ("off","grid","grid-joint","grid-guarded"):
            continue
        base = "grid" if m.startswith("grid-") else "off"
        c = S["comparison"]("all", m, groups["all"], base)
        extract = 3615821 if m.endswith("closed") else 17388929
        fee=acquisition+extract
        saving=c["saved"]
        cost.append(dict(method=m,base=base,acquire=acquisition,build=extract,
                         service=c["paid"],saving=saving,net=saving-fee,
                         panels=(fee+saving-1)//saving if saving>0 else "never"))
    write(out/"cost.tsv",cost)


if __name__=="__main__":
    p=ArgumentParser(description=__doc__)
    for name in ("out","coverage","inventory","teachers"):
        p.add_argument(name,type=Path)
    opts=p.parse_args()
    evaluate(opts.out,opts.coverage,opts.inventory,opts.teachers)

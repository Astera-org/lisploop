"""Check birth provenance and carry it through the deployed dependency graph.

The per-run dictionary is a typed, sequential code. Traverse each
view independently. A cheaper code width in a separate view must never
be added to the width in the union. No search is run here.
"""
from argparse import ArgumentParser
from collections import Counter, defaultdict
import csv
from hashlib import sha256
from pathlib import Path

VIEWS=("deployed","archive","general","witness")
SIZES={"x5":4,"replica":12,"cross":8,"trace-x5":4,"functions-x5":8,
       "admission-x5":8,"consequence-x5":8,"specialized-x5":8,
       "outside-before":4,"outside-after":4}
SUBSETS=("plain","composition","routes","independent","direct","label")


def table(file):
    with file.open() as s:
        return list(csv.DictReader(s,delimiter="\t"))


def save(out,name,rows):
    with (out/(name+".tsv")).open("x") as f:
        w=csv.DictWriter(f,delimiter="\t",fieldnames=rows[0],lineterminator="\n")
        w.writeheader()
        w.writerows(rows)


def charge(r,seen):
    name=r["name"]
    deps=set(filter(None,r["deps"].split(",")))
    assert name not in seen and deps<=seen.keys()
    assert all(seen[d]["deps"]<=deps and int(r["step"])>=seen[d]["step"] for d in deps)
    direct=r["job"]=="solve"
    assert direct==(r["task"]!="nil")
    independent=direct and all(seen[d]["direct"] for d in deps)
    assert bool(int(r["derived-dependency"]))==any(not seen[d]["direct"] for d in deps)
    plain=bool(int(r["plain-leaf"]))
    assert not plain or (direct and not deps and r["regime"]=="plain" and r["winner"]=="leaf")
    routes=direct and r["winner"] in ("leaf","witness") and all(seen[d]["routes"] for d in deps)
    composed=plain or (direct and r["winner"]=="witness" and deps and
                       all(seen[d]["composition"] for d in deps))
    assert plain<=bool(composed)<=routes<=independent<=direct
    seen[name]=dict(direct=direct,step=int(r["step"]),deps=deps,routes=routes,composition=bool(composed))
    tags=dict(plain=plain,composition=bool(composed),routes=routes,independent=independent,
              direct=direct,label=r["kind"]=="found")
    header,body,bits=(int(r[k]) for k in ("signature","body","bits"))
    assert header+body==bits
    totals=Counter(count=1,bits=bits,header=header,body=body,
        found_derived=bits*(tags["label"] and not direct),derived_dependency=bits*(direct and not independent),
        catalog=bits*(direct and bool(int(r["catalog"]))))
    for label,included in tags.items():
        totals[label+"_count"]=int(included)
        totals[label]=bits*included
        totals[label+"_body"]=body*included
    return totals


def summary(key,c):
    row=dict(key,**c)
    for label in SUBSETS:
        for suffix,den in (("","bits"),("_body","body")):
            row[label+suffix+"_pct"]=round(100*c[label+suffix]/c[den],3) if c[den] else ""
    return row


def records(study,hour,run,data):
    official=run/"provenance.tsv"
    path=run/(hour+"-dictionary.tsv")
    known={(r["scope"],r["origin"]):r for r in table(official) if r["checkpoint"]==hour}
    rows=table(path)
    members={}
    for view in VIEWS:
        seen={}
        group=defaultdict(Counter)
        group["all"]=Counter()
        for r in rows:
            if r["scope"]!=view:
                continue
            result=charge(r,seen)
            origin=r["winner"] if r["job"]=="solve" else r["job"]
            group["all"].update(result)
            group[origin].update(result)
        members[view]=set(seen)
        for origin,c in group.items():
            k=(study,hour,view,origin)
            q=known.pop((view,origin))
            for name,target in (("count","definitions"),("bits","bits"),("header","header"),
                                ("body","body"),("direct_count","direct"),("direct","direct_bits"),
                                ("independent","direct_independent_bits"),("plain","plain_leaf_bits"),
                                ("catalog","catalog_bits")):
                assert c[name]==int(q[target]),(k,run,name,c[name],q[target])
            data[k].update(c)
            if origin=="all":
                yield summary(dict(study=study,run=run.name,hour=hour,view=view),c)
    assert not known
    assert members["general"]|members["witness"]==members["deployed"]<=members["archive"]


def main(o):
    totals=defaultdict(Counter)
    runs,inputs=[],[]
    for experiment in o.study:
        src=o.results/experiment
        base=sorted(f.parent for f in src.glob("*/provenance.tsv"))
        assert len(base)==SIZES[experiment],(experiment,base)
        for run in base:
            for hour in ("h01","h10"):
                runs.extend(records(experiment,hour,run,totals))
            for name in ("provenance.tsv","h01-dictionary.tsv","h10-dictionary.tsv"):
                p=run/name
                inputs.append(dict(path=p.relative_to(o.results),sha256=sha256(p.read_bytes()).hexdigest()))
    panel=defaultdict(list)
    for (study,hour,view,route),c in sorted(totals.items()):
        main=dict(study=study,hour=hour,view=view,learners=SIZES[study])
        if route=="all":
            panel["studies"].append(summary(main,c))
        else:
            panel["routes"].append(summary(dict(main,route=route),c))
    o.out.mkdir(parents=True)
    for label,rows in dict(panel,learners=runs,inputs=inputs).items():
        save(o.out,label,rows)


if __name__=="__main__":
    p=ArgumentParser(description=__doc__)
    p.add_argument("results",type=Path)
    p.add_argument("out",type=Path)
    p.add_argument("study",choices=list(SIZES),nargs="+")
    main(p.parse_args())

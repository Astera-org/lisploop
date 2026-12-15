"""Count common successes and their prices again after independent rejudging.

Join original service rows, accepted programs and the independent Lisp
outputs. Reconstruct and compare every digest and the per-release tables.
Resample whole recipes, together across learners and input distributions.
No new score, search or model selection uses the extra labels.
"""
from argparse import ArgumentParser
from collections import Counter, defaultdict
from pathlib import Path
import runpy
from tempfile import TemporaryDirectory
from types import SimpleNamespace

D=Path(__file__).resolve().parent
S=runpy.run_path(str(D/"specialized-stress.py"))
X=S["X"]


def load(o,stage,tree,hours):
    old=o.input/stage
    with TemporaryDirectory() as tmp:
        fresh=Path(tmp)/"read"
        config=SimpleNamespace(study=stage.removeprefix("fixed-"),tree=tree,hours=hours,
            jobs=1,models=None,original=o.fixed[2] if o.fixed else None,
            switch=o.fixed[3] if o.fixed else None,out=fresh,read=old)
        cases=S["main"](config)
        ready={file.name:file.read_bytes() for file in fresh.glob("*.tsv")}
        assert ready=={file.name:file.read_bytes() for file in old.glob("*.tsv")}
        assert {p.stem for p in (old/"observations").glob("*.tsv")}=={
            name+"-"+hour for (name,hour,_) in cases}
        return config.tools,config.index,cases


def compute(t,index,name,hour,arm,items):
    recipes=defaultdict(Counter)
    verdicts=defaultdict(Counter)
    price=t["paid"]
    for model,a,b in items:
        assert a.keys()==b.keys() and a.keys()<=index.keys() and len(a)==2*S["N"]
        for key in sorted(a):
            before,after=a[key],b[key]
            recipe=key.split("-")[1]
            change=before["verdict"],after["verdict"]
            delta=price(before)-price(after)
            prior=before["original"],after["original"]
            assert all(x==y or (x,y)==("checked","wrong") for x,y in zip(prior,change))
            common=change==("checked","checked")
            was=prior==("checked","checked")
            counter=recipes[recipe]
            counter.update(tests=1,checked_before=change[0]=="checked",checked=change[1]=="checked",
                wrong_before=change[0]=="wrong",wrong=change[1]=="wrong",
                lost_before=prior[0]!=change[0],lost_after=prior[1]!=change[1],
                gains=change[0]!="checked" and change[1]=="checked",losses=change[0]=="checked" and change[1]!="checked",
                new_wrong=change[0]!="wrong" and change[1]=="wrong",fixed=change[0]=="wrong" and change[1]!="wrong",
                mutual=common,prior_common=was,saved=delta,cheaper=delta>0,dearer=delta<0,
                prior_shared=delta*was,shared=delta*common)
            verdicts[prior,change].update(tests=1,saved=delta,cheaper=delta>0,dearer=delta<0)
    assert len(recipes)==S["N"] and all(v["tests"]==2*len(items) for v in recipes.values())
    parts=Counter()
    for row in recipes.values():
        parts.update(row)
    tags=dict(contrast=name,hour=hour,arm=arm)
    fields=dict(tags,**parts)
    fields["disallowed"]=parts["prior_shared"]-parts["shared"]
    for k in ("lost_before","lost_after","gains","losses","new_wrong","cheaper","dearer"):
        fields[k+"_recipes"]=sum(v[k]>0 for v in recipes.values())
    assert parts["checked"]-parts["checked_before"]==parts["gains"]-parts["losses"]
    assert parts["wrong"]-parts["wrong_before"]==parts["new_wrong"]-parts["fixed"]
    samples,draws=t["clusters"](sorted(items[0][1]),index)
    for k in ("saved","shared"):
        values=[recipes[pair[0].split("-")[1]][k] for pair in samples]
        fields[k+"_low"],fields[k+"_high"]=t["interval"](values,draws)
    changes=[dict(tags,before=p0,after=p1,stress_before=q0,stress_after=q1,**costs)
             for ((p0,p1),(q0,q1)),costs in sorted(verdicts.items())]
    exceptional=[dict(tags,recipe=k,**v) for k,v in sorted(recipes.items())
                 if v["lost_before"] or v["lost_after"]]
    return fields,changes,exceptional


def main(o):
    if o.fixed:
        studies={"fixed-before":o.fixed[0],"fixed-after":o.fixed[1]}
        hours=["h01"]
    else:
        studies={"original":o.original} if o.original else dict(zip(("before","after"),o.trained))
        hours=o.hours
    series={}
    groups=defaultdict(list)
    for stage,tree in studies.items():
        t,index,records=load(o,stage,tree,hours)
        if series:
            assert first==index and set(records)==set(next(iter(series.values())))
        else:
            first=index
        series[stage]=records
        if o.fixed:
            continue
        for (name,hour,arm),trial in sorted(records.items()):
            if arm!="full":
                continue
            for test,left in [("deployment","cold"),("guidance","library")]:
                groups[stage+"-"+test,hour,arm].append((name,records[name,hour,left],trial))
            if name.startswith("b"):
                groups[stage+"-both",hour,arm].append((name,records["s"+name[1:],hour,arm],trial))
            if hour=="h10" and "h01" in hours:
                groups[stage+"-growth",hour,arm].append((name,records[name,"h01",arm],trial))
    if len(series)==2:
        a,b=series.values()
        for (name,hour,arm),old in sorted(a.items()):
            groups["frozen" if o.fixed else "learned",hour,arm].append((name,old,b[name,hour,arm]))
    checks,verdicts,witnesses=[],[],[]
    for key,items in groups.items():
        row,changes,cases=compute(t,index,*key,items)
        checks.append(row)
        verdicts.extend(changes)
        witnesses.extend(cases)
    o.out.mkdir(parents=True)
    for label,rows in (("prices",checks),("classes",verdicts),("affected",witnesses)):
        if rows:
            S["save"](o.out/(label+".tsv"),rows)


if __name__=="__main__":
    parser=ArgumentParser(description=__doc__)
    parser.add_argument("input",type=Path)
    parser.add_argument("out",type=Path)
    mode=parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--fixed",type=Path,nargs=4,metavar=("OLD","NEW","ORIGINAL","SWITCH"))
    mode.add_argument("--trained",type=Path,nargs=2,metavar=("OLD","NEW"))
    mode.add_argument("--original",type=Path)
    parser.add_argument("--hours",nargs="+",choices=["h01","h10"],default=["h01","h10"])
    main(parser.parse_args())

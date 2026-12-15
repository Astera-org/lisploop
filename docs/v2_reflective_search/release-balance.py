"""Recompute per-study returns at the two X5 endpoints from the scored releases.

One row in the data is one service decision. One bootstrap unit is an
entire recipe, with both input laws for every learner of the study.
No measurement or resample combines task populations. Never select the
best order, hour, configuration or ablation from the score.
"""
from argparse import ArgumentParser
from collections import Counter,defaultdict
from hashlib import sha256
from pathlib import Path
import csv
import io
import json
import math
import tarfile

import numpy as np


SEED,DRAWS=20261213,10000
STUDIES={"x5":4,"replica":12,"cross":8,"trace-x5":4,"functions-x5":8,"admission-x5":8,
         "consequence-x5":8,"specialized-x5":8,"outside-before":4,"outside-after":4}
OMISSIONS=("words","guards","policy","theory","conflicts","calls","contexts","productions","requirements")
CONTROLS=("cold","library","full",*["no-"+x for x in OMISSIONS])
HOURS=(1,10)


def digest(raw):
    return sha256(raw).hexdigest()


def table(raw):
    return list(csv.DictReader(io.StringIO(raw.decode()),delimiter="\t"))


def subset(path):
    """Load only the two endpoint receipts. Do not extract archive paths."""
    files={}
    needed={(f"h{h:02d}",a) for h in HOURS for a in CONTROLS}
    with tarfile.open(path,"r|xz") as archive:
        for f in archive:
            parts=f.name.split("/")
            if not f.isfile() or parts[0]!="score":
                continue
            if (len(parts)==4 and tuple(parts[1:3]) in needed) or (
                    len(parts)==3 and parts[1] in ("h01","h10") and parts[2]=="score.json"):
                key=tuple(parts[1:])
                assert key not in files
                files[key]=archive.extractfile(f).read()
    return files


def restore(files,hour):
    h=f"h{hour:02d}"
    meta=json.loads(files[h,"score.json"])
    assert meta["checkpoint"]==h and not meta.get("diagnostic") and meta["budget"]==5_000_000
    assert not meta.get("limit") and meta["ablations"]
    result={}
    for arm in CONTROLS:
        if arm not in meta["arms"]:
            assert arm.startswith("no-")
            continue
        record=json.loads(files[h,arm,"complete.json"])
        assert record["arm"]==arm
        for item in ("tasks.tsv","setup.tsv"):
            assert digest(files[h,arm,item])==record["sha256"][item]
        setup,=table(files[h,arm,"setup.tsv"])
        data=table(files[h,arm,"tasks.tsv"])
        assert all(0<=int(r["search"])<=meta["budget"] and int(r["verification"])>=0 and
                   r["verdict"] in ("checked","miss","wrong") for r in data)
        assert all(sum(int(r[key]) for r in data)==record[key] for key in ("search","verification"))
        assert all(sum(r["verdict"]==key for r in data)==record[key] for key in ("checked","wrong"))
        rows={r["task"]:r for r in data}
        assert len(rows)==len(data)==record["tasks"]==2*meta.get("expressions",240)
        assert {k.replace("transfer-","shift-") for k in rows if k.startswith("transfer-")}=={
               k for k in rows if k.startswith("shift-")}
        result[arm]=setup,rows
    return meta["inputs"],result


def paid(r):
    return int(r["search"])+int(r["verification"])


def decisions(a,b):
    x,y=a["verdict"],b["verdict"]
    ac,bc=x=="checked",y=="checked"
    aw,bw=x=="wrong",y=="wrong"
    p,q=paid(a),paid(b)
    common=ac and bc
    return dict(n=1,before=ac,checked=bc,old_wrong=aw,wrong=bw,gains=bc and not ac,
        losses=ac and not bc,new_wrong=bw and not aw,fixed=aw and not bw,
        changed=x!=y,different=a["program"]!=b["program"],mutual=common,prior=p,paid=q,saved=p-q,
        common_before=p*common,common_paid=q*common,common_saved=(p-q)*common,
        miss_before=p*(x=="miss"),miss_after=q*(y=="miss"),cheaper=p>q,dearer=q>p,
        prior_verification=int(a["verification"]),verification=int(b["verification"]),
        prior_judge=int(a["judge"]),judge=int(b["judge"]),
        wake_before=int(a["wake-banks"]),wake=int(b["wake-banks"]))


def assessments(c):
    assert c["checked"]-c["before"]==c["gains"]-c["losses"]
    assert c["wrong"]-c["old_wrong"]==c["new_wrong"]-c["fixed"]
    assert c["saved"]==c["prior"]-c["paid"]
    assert c["common_saved"]==c["common_before"]-c["common_paid"]
    paid=c["saved"]>0
    holds=c["checked"]>=c["before"] and c["wrong"]<=c["old_wrong"]
    return dict(lower=paid,qualified=paid and holds,retains=paid and c["losses"]==c["new_wrong"]==0,
                net_once=c["saved"]-c["investment"],
                repays=paid and holds and c["saved"]>=c["investment"],
                changed_answers=c["changed"]>0,changed_prices=c["cheaper"]+c["dearer"]>0,
                wake_used=c["wake"]>0)


def contrasts(hours):
    for h in HOURS:
        for title,a,b in (("deployment","cold","full"),("library","cold","library"),
                          ("guidance","library","full")):
            yield title,h,a,h,b
        for a in hours[h]:
            if a.startswith("no-"):
                yield a.removeprefix("no-"),h,a,h,"full"
    for arm in ("library","full"):
        yield "growth-"+arm,1,arm,10,arm


def investment(snapshot,arm,setup):
    if arm=="cold":
        return 0
    return int(snapshot["work"])+int(snapshot["extra_known"])+int(setup["restore-cells"])


def analyze(root,study,output):
    folder=root/study
    contents={}
    for file in ("snapshots.tsv","returns.tsv"):
        path=folder/"returns"/file
        raw=path.read_bytes()
        output["inputs"].append(dict(study=study,path=str(path.relative_to(root)),sha256=digest(raw)))
        contents[file]=table(raw)
    snapshots={(r["run"],int(r["hour"])):r for r in contents["snapshots.tsv"]}
    accounts={(r["before"],int(r["h0"]),r["left"],int(r["h1"]),r["right"]):r
              for r in contents["returns.tsv"] if r["before"]==r["after"]}
    names=sorted({key[0] for key in snapshots})
    assert len(names)==STUDIES[study] and len(snapshots)==len(names)*2
    recipe=defaultdict(lambda:defaultdict(Counter))
    classes=defaultdict(lambda:defaultdict(Counter))
    results=defaultdict(list)
    inputs=None
    for name in names:
        path=folder/(name+".tar.xz")
        output["inputs"].append(dict(study=study,path=str(path.relative_to(root)),sha256=digest(path.read_bytes())))
        files=subset(path)
        releases={}
        for h in HOURS:
            current,releases[h]=restore(files,h)
            if inputs is None:
                inputs=current
            assert current==inputs
            assert int(releases[h]["full"][0]["restore-cells"])==int(snapshots[name,h]["restore"])
        for test,h0,left,h1,right in contrasts(releases):
            setup0,a=releases[h0][left]
            setup1,b=releases[h1][right]
            assert a.keys()==b.keys()
            key=test,h0,left,h1,right
            row=Counter()
            for task in sorted(a):
                delta=decisions(a[task],b[task])
                row.update(delta)
                recipe[key][task.split("-")[1]].update(delta)
                change=(a[task]["verdict"],b[task]["verdict"])
                classes[key][change].update(delta)
            cost=investment(snapshots[name,h1],right,setup1)-investment(snapshots[name,h0],left,setup0)
            row.update(investment=cost,setup_before=int(setup0["restore-cells"]),
                       setup_after=int(setup1["restore-cells"]))
            if (name,h0,left,h1,right) in accounts:
                ref=accounts[name,h0,left,h1,right]
                assert int(ref["net_saved"])==row["saved"]
                assert all(int(ref[k])==row[k] for k in ("gains","losses","new_wrong","checked","wrong","paid"))
                if right=="full" and left in ("full","cold"):
                    assert int(ref["known_extra"])==cost
            special=assessments(row)
            row.update({k:int(v) for k,v in special.items()})
            label=dict(study=study,test=test,h0=h0,left=left,h1=h1,right=right)
            output["learners"].append(dict(label,run=name,**row))
            results[key].append(row)
    size=len(next(iter(recipe.values())))
    rng=np.random.default_rng(SEED)
    counts=rng.multinomial(size,np.full(size,1/size),size=DRAWS)
    for key,items in results.items():
        test,h0,left,h1,right=key
        total=Counter()
        for row in items:
            total.update(row)
        joint=assessments(total)
        assert total["net_once"]==joint["net_once"]
        blocks=recipe[key]
        assert len(blocks)==size and all(v["n"]==2*len(items) for v in blocks.values())
        out=dict(study=study,test=test,h0=h0,left=left,h1=h1,right=right,learners=len(items),
                 recipes=size,**total)
        for metric in ("gains","losses","new_wrong","cheaper","dearer"):
            out[metric+"_recipes"]=sum(v[metric]>0 for v in blocks.values())
        for field,metric in (("saved",lambda r:r["saved"]),("common",lambda r:r["common_saved"]),
                             ("checks",lambda r:r["checked"]-r["before"]),
                             ("errors",lambda r:r["wrong"]-r["old_wrong"])):
            values=np.array([metric(blocks[i]) for i in sorted(blocks)],dtype=np.int64)
            assert sum(values)==metric(total)
            low,high=np.quantile(counts@values,[0.025,0.975])
            out[field+"_low"],out[field+"_high"]=int(round(low)),int(round(high))
        tags=dict(study=study,test=test,h0=h0,left=left,h1=h1,right=right)
        for (x,y),block in sorted(classes[key].items()):
            output["transitions"].append(dict(tags,before=x,after=y,
                **{k:block[k] for k in ("n","prior","paid","saved","cheaper","dearer","different")}))
        assert sum(block["saved"] for block in classes[key].values())==total["saved"]
        assert classes[key]["checked","checked"]["saved"]==total["common_saved"]
        # Count all copies of one recipe as a single unit, even when
        # some orders gain and others lose. No clipping of negative costs.
        top=max(blocks,key=lambda k:blocks[k]["saved"])
        out.update(net_cheaper_recipes=sum(v["saved"]>0 for v in blocks.values()),
                   net_dearer_recipes=sum(v["saved"]<0 for v in blocks.values()),
                   max_recipe=top,max_saved=blocks[top]["saved"],
                   without_max=total["saved"]-blocks[top]["saved"])
        out["batches"]=math.ceil(total["investment"]/total["saved"]) if (
            total["saved"]>0 and total["investment"]>0) else ""
        out["qualifies_together"]=int(joint["qualified"])
        output["studies"].append(out)
    print(study,len(names),"releases",2*len(names),"recipes",size,flush=True)


if __name__=="__main__":
    p=ArgumentParser(description=__doc__)
    p.add_argument("root",type=Path,help="Path to published results")
    p.add_argument("out",type=Path)
    p.add_argument("--studies",choices=STUDIES,nargs="+",default=list(STUDIES))
    o=p.parse_args()
    assert len(set(o.studies))==len(o.studies)
    data=defaultdict(list)
    for study in o.studies:
        analyze(o.root,study,data)
    o.out.mkdir(parents=True)
    for label,rows in data.items():
        with (o.out/(label+".tsv")).open("x") as f:
            writer=csv.DictWriter(f,fieldnames=rows[0],delimiter="\t",lineterminator="\n")
            writer.writeheader()
            writer.writerows(rows)

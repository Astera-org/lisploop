"""Price the change to the consumer or compare the two newly trained releases.

Run hourly.py first for the training study. In the consumer study the
trajectories are fixed. The report on frozen scores compares the earlier
release's own serving code too, without treating it as either intervention.
"""
from argparse import ArgumentParser
from collections import defaultdict, Counter
from pathlib import Path
import json
import runpy

D=Path(__file__).resolve().parent
F=runpy.run_path(str(D/"type-service.py"))
H,G,P=F["H"],F["G"],F["P"]
digest=F["digest"]
table=F["I"]["table"]
FIXED_FIELDS={"seconds","cpu","allocated"}
EXTRA_FIELDS={"g-memory","g-fuel"}


def cases(t,path):
    report=t["SCORING"]["verified_report"](path)
    data=table(path/"tasks.tsv")
    rows={r["task"]:r for r in data}
    assert len(data)==len(rows)==report["tasks"]==2*P["PAIRS"]
    for r in data:
        assert int(r["witness-cells"])<=int(r["search"])<=5_000_000
    return rows


def core(path):
    return runpy.run_path(str(path/"v2/gates/x5-summary.py"))


def compare(t,index,tables,study,hour,arm,observations):
    lookup=defaultdict(list)
    for model,a,b in observations:
        assert a.keys()==b.keys()
        for task in sorted(a):
            item=(model,task,a[task],b[task])
            for name in ["all",model,model[0],model[1:],index[task]["family"],task.split("-")[0]]:
                lookup[name].append(item)
            if study=="frozen" and t["paid"](a[task])!=t["paid"](b[task]):
                x,y=a[task],b[task]
                tables["prices"].append(dict(run=model,task=task,family=index[task]["family"],
                     prior=x["verdict"],after=y["verdict"],program=x["program"],
                     winner=x["winner"],new_winner=y["winner"],new_program=y["program"],
                     before=t["paid"](x),paid=t["paid"](y),saved=t["paid"](x)-t["paid"](y),
                     witness_before=x["witness-cells"],witness_after=y["witness-cells"]))
            if a[task]["verdict"]!=b[task]["verdict"] or a[task]["program"]!=b[task]["program"]:
                row=dict(study=study,hour=hour,arm=arm,run=model,task=task,family=index[task]["family"])
                for label,trial in (("old",a[task]),("new",b[task])):
                    for field in "verdict status winner search verification witness-cells used program".split():
                        row[label+"_"+field]=trial[field]
                tables["changes"].append(row)
    for group,items in lookup.items():
        c=Counter()
        delta=defaultdict(Counter)
        gains,losses,setwrong=set(),set(),set()
        for model,task,a,b in items:
            recipe=task.split("-")[1]
            old,new=[r["verdict"]=="checked" for r in (a,b)]
            poor,bad=[r["verdict"]=="wrong" for r in (a,b)]
            before,after=[t["paid"](r) for r in (a,b)]
            w,z=[int(r["witness-cells"]) for r in (a,b)]
            price=before-after
            shared=price if old and new else 0
            if new and not old:
                gains.add(recipe)
            if old and not new:
                losses.add(recipe)
            if bad and not poor:
                setwrong.add(recipe)
            c.update(tasks=1,prior_checked=old,checked=new,prior_wrong=poor,wrong=bad,
                     gains=new and not old,losses=old and not new,changed=a["program"]!=b["program"],
                     fixed=poor and not bad,new_wrong=bad and not poor,prior=before,paid=after,
                     saved=price,shared=shared,judge=int(a["judge"])-int(b["judge"]),
                     cheaper=price>0,dearer=price<0,witness_before=w,witness_after=z,witness_saved=w-z,
                     elsewhere=price-w+z,capped_before=int(a["search"])==5000000,
                     capped_after=int(b["search"])==5000000)
            delta[task].update(checked=new-old,wrong=bad-poor,saved=price,shared=shared)
        assert c["saved"]==c["prior"]-c["paid"]==c["witness_saved"]+c["elsewhere"]
        tags=dict(study=study,hour=hour,arm=arm,group=group)
        tables["comparisons"].append(dict(tags,gain_recipes=len(gains),lost_recipes=len(losses),
                                           wrong_recipes=len(setwrong),**c))
        if group=="all" or len(group)==1:
            samples,draws=t["clusters"](sorted(delta),index)
            assert len(samples)==P["PAIRS"]
            fields=dict(tags,recipes=len(samples))
            for metric in ("checked","wrong","saved","shared"):
                values=[sum(delta[k][metric] for k in pair) for pair in samples]
                fields[metric]=sum(values)
                fields[metric+"_low"],fields[metric+"_high"]=t["interval"](values,draws)
            tables["resampling"].append(fields)


def fixed(o,readers,tables,index):
    src,receipts=o.fixed
    G["PIN"](src,"syntaxLoop")
    baseline=core(src)
    checked=[]
    for flag in P["VARIANTS"]:
        for n in P["SEEDS"]:
            name=f"{flag}{n}"
            saved=receipts/name
            original=src/"v2/gates/results"/name
            score=original/"score"/o.hour
            manifest=json.loads((score/"score.json").read_text())
            receipt=saved/"score.json"
            assert manifest["budget"]==5_000_000 and manifest["checkpoint"]==o.hour
            assert manifest["state"]==digest(original/(o.hour+".sexp"))
            assert all(manifest[k]==v for k,v in json.loads(receipt.read_text()).items()
                       if k not in ("ablations","arms"))
            previous=cases(baseline,score/"full")
            arms=[]
            for tree,t,tag in zip((o.old,o.new),readers,H["VERSIONS"]):
                identities=dict(training=manifest["training"],state=manifest["state"],version=tag,
                                 receiver=digest(tree/"SHA256SUMS"),score=digest(receipt))
                folder=saved/tag
                assert identities==json.loads((folder/"consumer.json").read_text())
                arms.append(cases(t,folder/"full"))
            num=Counter()
            for task,row in previous.items():
                control=arms[0][task]
                assert row.keys()<=control.keys() and control.keys()-row.keys()==EXTRA_FIELDS
                assert all(not int(control[k]) for k in EXTRA_FIELDS)
                for k in row.keys()-FIXED_FIELDS:
                    num[k]+=int(row[k]!=control[k])
            tables["baseline"].append(dict(run=name,**dict(sorted(num.items()))))
            checked.append((name,*arms))
    compare(readers[0],index,tables,"frozen",o.hour,"full",checked)


def trained(o,readers,tables,index):
    roots=(o.old,o.new)
    books=[]
    for path in o.trained:
        data=table(path/"syntax/training.tsv")
        books.append({(r["run"],r["hour"]):r for r in data})
        assert len(books[-1])==len(data)
    panels=defaultdict(list)
    for name,hour in sorted(books[0].keys()|books[1].keys()):
        if (name,hour) not in books[0] or (name,hour) not in books[1]:
            assert hour in P["WORK"]
            continue
        a,b=[book[name,hour] for book in books]
        info=dict(run=name,hour=hour)
        for k in "steps work restore extra_known stream stream_wrong catalog active archived".split():
            info["old_"+k],info["new_"+k]=int(a[k]),int(b[k])
        tables["effort"].append(info)
        dirs=[root/"v2/gates/results"/name/"score"/hour for root in roots]
        manifests=[json.loads((d/"score.json").read_text()) for d in dirs]
        for field in ("inputs","settings","budget","checkpoint","expressions","arms","ablations"):
            assert manifests[0][field]==manifests[1][field]
        for arm in ("full","library"):
            panels[hour,arm].append((name,*(cases(reader,d/arm) for reader,d in zip(readers,dirs))))
    for (hour,arm),pairs in sorted(panels.items()):
        if hour in P["CLOCK"]:
            assert len(pairs)==4
        compare(readers[0],index,tables,"learned",hour,arm,pairs)


def main(o):
    for path,tag in zip((o.old,o.new),H["VERSIONS"]):
        G["PIN"](path,tag)
    readers=list(map(core,(o.old,o.new)))
    maps=[json.loads((t["SCORING"]["DATA"]/"index.json").read_text()) for t in readers]
    assert maps[0]==maps[1]
    tables=defaultdict(list)
    (fixed if o.fixed else trained)(o,readers,tables,maps[0])
    o.dest.mkdir(parents=True)
    for label,rows in tables.items():
        G["save"](o.dest/(label+".tsv"),rows)


if __name__=="__main__":
    p=ArgumentParser(description=__doc__)
    for key in ("old","new","dest"):
        p.add_argument(key,type=Path)
    mode=p.add_mutually_exclusive_group(required=True)
    mode.add_argument("--fixed",nargs=2,type=Path,metavar=("SOURCE","SCORES"))
    mode.add_argument("--trained",nargs=2,type=Path,metavar=("OLD_REPORT","NEW_REPORT"))
    p.add_argument("--hour",default="h01",choices=P["CLOCK"])
    main(p.parse_args())

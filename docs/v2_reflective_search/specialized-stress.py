"""Replay every released answer on new inputs.

Use the restored agendas from hourly.py. The small domain is exhaustive
within its stated alphabet and lengths. The longer inputs test repetition.
Include the paired demonstration and held rows as separate checks. All
work here happens after learning and scoring are complete.
"""
from argparse import ArgumentParser
from collections import Counter,defaultdict
from concurrent.futures import ThreadPoolExecutor
from itertools import product
import json
from pathlib import Path
import runpy
from tempfile import TemporaryDirectory

D=Path(__file__).resolve().parent
X=runpy.run_path(str(D/"type-transfer.py"))
M=runpy.run_path(str(D/"make-specialized.py"))
R=runpy.run_path(str(D/"required-stress.py"))
read,save,digest=X["table"],X["G"]["save"],X["digest"]
FIVE=range(-2,3)
ALL=X["P"]["VARIANTS"]
SEEDS=X["P"]["SEEDS"]
N=X["P"]["PAIRS"]
PINS={"original":"syntaxLoop","before":"namedLiterals","after":"typeOutside"}


def panel(o):
    data=o.tools["SCORING"]["DATA"]
    ticket=D/"results/specialized-population/population.txt"
    assert (data/"SHA256SUMS").read_bytes()==ticket.read_bytes()
    index=json.loads((data/"index.json").read_text())
    writer=runpy.run_path(str(o.source/"v2/gates/make-x5-tasks.py"))["writer"]
    short=[xs for n in (2,3) for xs in product(FIVE,repeat=n)]
    long=[pair*4 for pair in product(FIVE,repeat=2)]
    assert len(set(short+long))==175
    metadata=[]
    with o.box.open("x") as f:
        for i in range(N):
            task=f"transfer-{i:05d}"
            item=index[task]
            assert item==index[f"shift-{i:05d}"]
            p,q=M["functions"](item)
            initials=FIVE if item["initial"] else [0]
            rows=[]
            row=dict(recipe=i,family=item["family"],cost=item["cost"],initial=int(item["initial"]))
            for group,seq in (("short",short),("long",long)):
                start=len(rows)
                for a,xs in product(initials,seq):
                    inputs=(a,xs) if item["initial"] else (xs,)
                    rows.append((inputs,M["L"]["evaluate"](item["tree"],p,q,a,xs)))
                row[group]=len(rows)-start
            assert len(dict(rows))==len(rows)
            for law,blocks in zip(("transfer","shift"),M["panels"](task,item)):
                for field,old in blocks:
                    row[law+field[1:]]=len(set(dict(old))&set(dict(rows)))
            M["emit"](writer,f,task,item,[(":rows",rows)])
            metadata.append(row)
    save(o.out/"challenge.tsv",metadata)
    print("New inputs",sum(x["short"]+x["long"] for x in metadata),digest(o.box),flush=True)
    return index


def source(o,setting,name,hour):
    folder=o.source/"v2/gates/results"/name
    state=folder/(hour+".sexp")
    original=folder/"score"/hour
    target=original if not o.switch else o.switch/name
    release=json.loads((target/"score.json").read_text())
    assert release["checkpoint"]==hour and release["state"]==digest(state)
    assert release["budget"]==5_000_000 and release["expressions"]==N
    for f,h in release["inputs"].items():
        assert digest(o.tools["SCORING"]["DATA"]/f)==h
    if o.switch:
        assert setting=="full" and hour=="h01"
        target=target/PINS[o.study]
        tag=json.loads((target/"consumer.json").read_text())
        assert tag["receiver"]==digest(o.tree/"SHA256SUMS") and tag["state"]==release["state"]
    return state,X["cases"](o.tools,target/setting)


def replay(o,job):
    name,hour=job
    label=name+"-"+hour
    input_path=o.work/(label+".sexp")
    output=(o.read or o.out)/"observations"/(label+".tsv")
    accepted={}
    scores={}
    with input_path.open("x") as out:
        for i in range(N):
            key=f"transfer-{i:05d}"
            print(f"(teacher {key} {i} nil {o.index[key]['expression']} checked)",file=out)
            accepted["teacher",key]="checked"
        for arm in (("full",) if o.switch else ("cold","library","full")):
            state,cases=source(o,arm,name,hour)
            scores[arm]=cases
            for key,r in cases.items():
                if r["verdict"]=="miss":
                    assert r["status"] in ("unsolved","underdetermined","solved-with-residual")
                    continue
                assert r["status"]=="solved" and r["program"]!="nil"
                accepted[arm,key]=r["verdict"]
                i=int(key.split("-")[1])
                shift="t" if key.startswith("shift") else "nil"
                print(f"({arm} {key} {i} {shift} {r['program']} {r['verdict']})",file=out)
    if not o.read:
        data=o.tools["SCORING"]["DATA"]
        log=o.work/(label+".log")
        try:
            R["X"]["checked_program"]([D/"required-stress.lisp","x5",state,
                data/"transfer.sexp",data/"shift.sexp",o.box,input_path,output],o.tree/"v2",log)
        except Exception:
            print(log.read_text()[-1300:],flush=True)
            raise
    raw=read(output)
    assert len(raw)==len(accepted)
    for entry in raw:
        arm,key=entry["setting"],entry["id"]
        old=accepted.pop((arm,key))
        assert (old=="checked")==(entry["original"]=="nil")
        pair=entry["paired"]!="nil"
        box=entry["box"]!="nil"
        if arm=="teacher":
            assert not (box or pair)
            continue
        r=scores[arm][key]
        r.update(original=old,other=pair,box=box,cells=int(entry["cells"]))
        if pair or box:
            r["verdict"]="wrong"
    assert not accepted
    summary=dict(model=label,state=digest(state),programs=digest(input_path),answers=digest(output),
                 panel=digest(o.box),judging=sum(int(x["cells"]) for x in raw))
    print(label,len(raw)-N,flush=True)
    return summary,{(name,hour,arm):tasks for arm,tasks in scores.items()}


def summarize(o,records):
    tables=defaultdict(list)
    groups=defaultdict(list)
    costs=o.tools["paid"]
    for (name,hour,arm),tasks in sorted(records.items()):
        for key,r in tasks.items():
            if r["verdict"]=="miss":
                r.update(original="miss",other=False,box=False,cells=0)
            if r["verdict"]!=r["original"]:
                tables["counterexamples"].append(dict(run=name,hour=hour,arm=arm,task=key,
                    family=o.index[key]["family"],box=int(r["box"]),paired=int(r["other"]),
                    program=r["program"],teacher=o.index[key]["expression"]))
            for scope in ("all",name,key.split("-")[0],o.index[key]["family"]):
                groups[hour,arm,scope].append(r)
    for (hour,arm,group),data in sorted(groups.items()):
        ok=[r for r in data if r["original"]=="checked"]
        keep=[r for r in ok if r["verdict"]=="checked"]
        lost=[r for r in ok if r["verdict"]!="checked"]
        tables["verdicts"].append(dict(hour=hour,arm=arm,group=group,tasks=len(data),
            accepted=sum(r["verdict"]!="miss" for r in data),checked=len(ok),after=len(keep),
            prior_wrong=sum(r["original"]=="wrong" for r in data),wrong=sum(r["verdict"]=="wrong" for r in data),
            paired=sum(r["other"] for r in ok),box=sum(r["box"] for r in ok),
            only_box=sum(r["box"] and not r["other"] for r in ok),
            lost=len(lost),tasks_lost=len({r["task"] for r in lost}),
            recipes_lost=len({r["task"][-5:] for r in lost}),paid=sum(map(costs,data)),
            additional_judge=sum(r["cells"] for r in data)))
    def pair(test,left,right):
        if right not in records or left not in records:
            return
        tags=dict(test=test,run=right[0],hour=right[1],before=left[0],hour0=left[1])
        for mode in ("original","stress"):
            def scored(tag):
                return {k:dict(v,verdict=v["original"] if mode=="original" else v["verdict"])
                        for k,v in records[tag].items()}
            a,b=scored(left),scored(right)
            p=o.tools["pair"](a,b,sorted(b))
            saved=sum(costs(a[k])-costs(b[k]) for k in b if a[k]["verdict"]==b[k]["verdict"]=="checked")
            tables["paired"].append(dict(tags,judging=mode,common_saved=saved,
                **{k:p[k] for k in ("checked","wrong","gains","losses","new_wrong","mutual","paid","net_saved")}))
    for k in sorted(records):
        name,hour,arm=k
        if arm=="full":
            pair("deployment",(name,hour,"cold"),k)
            pair("guidance",(name,hour,"library"),k)
            if hour=="h10":
                pair("growth",(name,"h01","full"),k)
            if name[0]=="b":
                pair("both",("s"+name[1:],hour,"full"),k)
    for tag,rows in tables.items():
        save(o.out/(tag+".tsv"),rows)


def main(o):
    o.tree=o.tree.resolve()
    X["G"]["PIN"](o.tree,PINS[o.study])
    o.source=o.original.resolve() if o.switch else o.tree
    if o.switch:
        assert o.study!="original" and o.hours==["h01"]
        X["G"]["PIN"](o.source,"syntaxLoop")
    o.tools=X["core"](o.tree)
    o.out.mkdir(parents=True)
    if not o.read:
        (o.out/"observations").mkdir()
    variants=ALL if o.switch or o.study=="original" else "sb"
    models=[v+str(n) for v in variants for n in SEEDS]
    if o.models:
        assert set(o.models)<=set(models)
        models=o.models
    jobs=[(n,h) for n in models for h in o.hours]
    records={}
    with TemporaryDirectory() as tmp, ThreadPoolExecutor(max_workers=o.jobs) as pool:
        o.work=Path(tmp)
        o.box=o.work/"test.sexp"
        o.index=panel(o)
        runs=[]
        for meta,scores in pool.map(lambda job:replay(o,job),jobs):
            runs.append(meta)
            records.update(scores)
        save(o.out/"receipts.tsv",runs)
        summarize(o,records)
    return records


if __name__=="__main__":
    p=ArgumentParser(description=__doc__)
    p.add_argument("study",choices=PINS)
    p.add_argument("tree",type=Path)
    p.add_argument("out",type=Path)
    p.add_argument("--original",type=Path,help="Frozen syntaxLoop releases when switching consumers")
    p.add_argument("--switch",type=Path,help="Receipts from type-service.py")
    p.add_argument("--hours",nargs="+",choices=["h01","h10"],default=["h01","h10"])
    p.add_argument("--models",nargs="+")
    p.add_argument("--jobs",type=int,default=1)
    p.add_argument("--read",type=Path)
    args=p.parse_args()
    if bool(args.original)!=bool(args.switch):
        p.error("Supply both the original and switched scores")
    main(args)

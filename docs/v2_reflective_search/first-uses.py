"""Leave out each inferred higher-order name on its first active release."""
import argparse
import json
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from types import SimpleNamespace
import runpy


def first_releases(rows):
    seen=set()
    for r in sorted(rows,key=lambda r:(r["run"],r["hour"],r["name"])):
        run,hour,name=r["run"],r["hour"],r["name"]
        if not hour.startswith("h") or not int(r["active"]) or r["note"]!="lifted":
            continue
        if (run,name) not in seen:
            yield run,hour,name
            seen.add((run,name))


def inspect(t, directory, entries, arm, budget, size):
    report=t["SCORING"]["verified_report"](directory)
    setup,=t["table"](directory/"setup.tsv")
    allowed=t["names"](setup["names"])
    assert allowed==t["expected_names"](entries,arm)
    data=t["table"](directory/"tasks.tsv")
    rows={r["task"]:r for r in data}
    assert len(rows)==len(data)==report["tasks"]==2*size
    assert set(rows)=={f"{s}-{i:05d}" for s in ("transfer","shift") for i in range(size)}
    for verdict in ("checked","wrong"):
        assert sum(r["verdict"]==verdict for r in data)==report[verdict]
    for metric in ("search","verification"):
        assert t["total"](data,metric)==report[metric]
    assert all(0<=int(r["search"])<=budget and t["names"](r["used"])<=allowed and
               r["verdict"] in ("checked","wrong","miss") for r in data)
    return rows, t["ledger_setup"](setup,arm),allowed


def intervene(o,t,key):
    scorer=t["SCORING"]
    run,hour,name=key
    src=o.kernel/"v2/gates/results"/run
    score=src/"score"/hour
    omit="omit-"+name
    active=t["table"](score/"info/entries.tsv")
    scorer["verified_report"](score/"info")
    arm=score/omit
    meta=json.loads((score/"score.json").read_text())
    budget=meta["budget"]
    size=meta["expressions"]
    state=src/(hour+".sexp")
    assert name in t["expected_names"](active,"full")
    assert scorer["sha"](state)==meta["state"] and budget==5000000
    if hour not in ("h01","h10"):
        parent=o.extra/run/hour/name
        args=SimpleNamespace(run=src,checkpoint=hour,state=state,sbcl="sbcl",heap=6000,
                             budget=budget,out=parent,limit=0,diagnostic=False,
                             expressions=size,resume=o.resume or o.read,arms=[omit],skip_ablations=True)
        if not o.read:
            parent.mkdir(parents=True,exist_ok=args.resume)
        else:
            assert (parent/"score.json").is_file()
        runtime=scorer["configure"](args)
        if not o.read:
            scorer["worker"](args,runtime,"omit",name)
        arm=parent/omit
    before,setup_a,names_a=inspect(t,arm,active,omit,budget,size)
    after,setup_b,names_b=inspect(t,score/"full",active,"full",budget,size)
    assert before.keys()==after.keys() and names_a<names_b and name in names_b-names_a
    key=dict(run=run,hour=hour,name=name)
    results=[]
    lost=names_b-names_a  # includes the full reverse dependency closure
    classes={k:("direct" if name in t["names"](r["used"]) else
                "through" if lost & t["names"](r["used"]) else "neither") for k,r in after.items()}
    for label in ("all","transfer","shift","outside","direct","through","neither"):
        ids=sorted(k for k,group in classes.items() if label=="all" or k.startswith(label+"-") or
                   (label=="outside" and group!="direct") or label==group)
        dif=t["pair"](before,after,ids)
        results.append(dict(key,group=label,removed=",".join(sorted(names_b-names_a)),
                  from_ok=sum(before[i]["verdict"]=="checked" for i in ids),
                  from_wrong=sum(before[i]["verdict"]=="wrong" for i in ids),
                  from_paid=sum(t["paid"](before[i]) for i in ids),**dif,
                  before_setup=setup_a["restore"]+setup_a["rebuild"] if label=="all" else 0,
                  after_setup=setup_b["restore"]+setup_b["rebuild"] if label=="all" else 0))
    decisions=[]
    for k,r in sorted(after.items()):
        b=before[k]
        if classes[k]!="neither" or b["verdict"]!=r["verdict"]:
            decisions.append(dict(key,task=k,direct=int(classes[k]=="direct"),route=classes[k],
                                  affected=",".join(sorted(lost & t["names"](r["used"]))),
                                  was=b["verdict"],now=r["verdict"],before=t["paid"](b),after=t["paid"](r),
                                  omitted_program=b["program"],full_program=r["program"]))
    return results,decisions


def judge(o):
    t=runpy.run_path(str(o.kernel/"v2/gates/x5-summary.py"))
    keys=list(first_releases(t["table"](o.report/"functions.tsv")))
    o.out.mkdir(parents=True,exist_ok=True)
    print("First active definitions",keys,flush=True)
    with ThreadPoolExecutor(max_workers=o.jobs) as workers:
        tables=list(workers.map(lambda k:intervene(o,t,k),keys))
    for n,label in enumerate(["first","differences"]):
        t["save"](o.out,label,[r for pair in tables for r in pair[n]])


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    for name in ("kernel","report","extra","out"):
        p.add_argument(name,type=lambda x:Path(x).resolve())
    p.add_argument("--resume",action="store_true")
    p.add_argument("--read",action="store_true")
    p.add_argument("--jobs",type=int,default=1)
    judge(p.parse_args())

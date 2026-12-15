"""Decompose the cost of a learned call and of access to its implementation."""
from argparse import ArgumentParser
from collections import Counter,defaultdict
from pathlib import Path
import runpy

D=Path(__file__).resolve().parent
Q=runpy.run_path(str(D/"interfaces.py"))
read,write=Q["table"],Q["X"]["save"]


def intervention(m,folder,arm,helpers,t):
    cases,receipt,setup=Q["validate"](t,m,folder/arm,helpers)
    return cases,int(receipt["cells"])+int(setup["restore-cells"]),int(receipt["words"])


def omitted(m,helper,t):
    label="omit-"+helper
    path=m.score/label
    summary=t["SCORING"]["verified_report"](path)
    setup,=read(path/"setup.tsv")
    removed={n for n,ds in m.deps.items() if helper in ds}|{helper}
    assert t["names"](setup["removed"])==removed
    assert t["names"](setup["names"])==m.active-removed
    data=read(path/"tasks.tsv")
    rows={r["task"]:r for r in data}
    assert len(data)==summary["tasks"] and rows.keys()==m.answers.keys()
    assert all(not (t["names"](r["used"]) & removed) for r in data)
    return rows,int(setup["restore-cells"])+int(setup["vocab-cells"]),int(setup["vocab-cells"])>0


def effect(t,a,b,helpers,callers,meta,changes):
    old,paid_a,words_a=a
    new,paid_b,words_b=b
    assert old.keys()==new.keys()
    entry=dict(meta,helpers=",".join(sorted(helpers)),callers=",".join(sorted(callers)))
    totals=Counter()
    for task in sorted(old):
        p,r=old[task],new[task]
        x,y=p["verdict"],r["verdict"]
        base=x=="checked"
        checked=y=="checked"
        saved=t["paid"](p)-t["paid"](r)
        uses=t["names"](r["used"])
        direct=bool(helpers & uses)
        wrapper=bool(callers & uses)
        kind="direct" if direct else ("through" if wrapper else "outside")
        totals.update(n=1,before=base,after=checked,prior_wrong=x=="wrong",wrong=y=="wrong",
                      gains=checked and not base,losses=base and not checked,
                      new_wrong=y=="wrong"!=x,fixed=x=="wrong"!=y,
                      prior=t["paid"](p),paid=t["paid"](r),saved=saved,
                      mutual=base and checked,common_saved=saved if base and checked else 0,
                      changed_price=saved!=0,changed_program=p["program"]!=r["program"])
        totals[kind]+=int(checked)
        totals[kind+"_gain"]+=int(checked and not base)
        if x!=y or p["program"]!=r["program"]:
            changes.append(dict(entry,task=task,route=kind,before=x,after=y,
                                old=p["program"],new=r["program"],saved=saved))
    # Every name in a term is a visible direct occurrence. A term can
    # use both helper and caller. In that case, count it as direct.
    assert totals["direct"]+totals["through"]+totals["outside"]==totals["after"]
    if meta["test"] in ("private","joint","caller"):
        assert not totals["direct"]
    return dict(entry,**totals,setup_before=paid_a,setup=paid_b,net=totals["saved"]+paid_a-paid_b,
                words_before=int(words_a),words=int(words_b))


def report(o):
    t,releases=Q["models"](o)
    main,changes=[],[]
    for m in releases:
        folder=o.raw/m.run/m.hour
        arms={k:intervention(m,folder,k,ns,t) for k,ns in Q["settings"](m)}
        exposed=arms["exposed"]
        meta=dict(run=m.run,hour=m.hour)
        def pair(names,test,a,b):
            hidden=set(names)
            internal={k for k,v in m.deps.items() if v & hidden}-hidden
            main.append(effect(t,a,b,hidden,internal,dict(meta,test=test),changes))
        for n in m.hidden:
            deleted=omitted(m,n,t)
            pair([n],"total",deleted,exposed)
            pair([n],"caller",deleted,arms[n])
            pair([n],"private",exposed,arms[n])
            total,caller,private=main[-3:]
            for k in ("saved","net","after","wrong"):
                def delta(r):
                    return r[k]-(r["before"] if k=="after" else r["prior_wrong"] if k=="wrong" else 0)
                assert delta(caller)==delta(total)+delta(private)
        group="joint" if len(m.hidden)>1 else (m.hidden or ["exposed"])[0]
        pair(m.hidden,"joint",exposed,arms[group])
    out=o.out
    out.mkdir(parents=True)
    blocks=defaultdict(Counter)
    for r in main:
        for hour in (r["hour"],"both"):
            group=blocks[hour,r["test"]]
            group.update({k:v for k,v in r.items() if type(v) is int})
            group.update(measurements=1,more=r["after"]>r["before"],less=r["after"]<r["before"],
                         cheaper=r["saved"]>0,changed_vocab=r["words_before"]!=r["words"],
                         strong=(r["after"]>=r["before"] and r["prior_wrong"]>=r["wrong"] and
                                 r["net"]>0 and r["common_saved"]>0))
    write(out/"totals.tsv",[dict(hour=h,test=k,**r) for (h,k),r in sorted(blocks.items())])
    write(out/"comparisons.tsv",main)
    if changes:
        write(out/"changes.tsv",changes)


if __name__=="__main__":
    p=ArgumentParser(description=__doc__)
    for name in ("source","tree","raw","out"):
        p.add_argument(name,type=lambda x:Path(x).resolve())
    report(p.parse_args())

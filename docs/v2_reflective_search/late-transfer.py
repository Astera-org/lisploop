"""Report actual effects on 480 X5 service questions of panel-selected offers."""
from pathlib import Path
import runpy

L=runpy.run_path(str(Path(__file__).with_name("late-service.py")))
items,write=L["items"],L["write"]


def total(rows,k):
    return sum(int(r[k]) for r in rows)


def cost(r):
    return int(r["search"])+int(r["verification"])


def compare(trial,prior,after):
    same=all(a==b for a,b in zip(prior,after,strict=True))
    names=set(items(trial["names"]))
    used=won=lost=added=fixed=shared=cheaper=saved=used_won=changed_program=changed_price=0
    assert trial["scope"]!="base" or same
    for a,b in zip(prior,after,strict=True):
        assert a["task"]==b["task"]
        direct=bool(names.intersection(items(b["used"])))
        x,y=a["verdict"],b["verdict"]
        changed_price+=cost(a)!=cost(b)
        changed_program+=a["program"]!=b["program"]
        added+=x!="wrong"==y
        fixed+=x=="wrong"!=y
        won+=x!="checked"==y
        lost+=x=="checked"!=y
        if direct and y=="checked":
            used+=1
            used_won+=x!="checked"
        if x==y=="checked":
            shared+=1
            cheaper+=cost(a)>cost(b)
            saved+=cost(a)-cost(b)
    before=sum(map(cost,prior))
    after_cost=sum(map(cost,after))
    return dict(**trial,n=len(prior),base=sum(r["verdict"]=="checked" for r in prior),
                checked=sum(r["verdict"]=="checked" for r in after),
                base_wrong=sum(r["verdict"]=="wrong" for r in prior),wrong=sum(r["verdict"]=="wrong" for r in after),
                gains=won,losses=lost,added_error=added,fixed_error=fixed,direct=used,win_direct=used_won,
                changed_program=changed_program,changed_price=changed_price,
                common=shared,cheaper=cheaper,common_saved=saved,prior=before,
                search=total(after,"search"),verification=total(after,"verification"),
                price=after_cost,saved=before-after_cost,
                wall=round(sum(float(r["seconds"].replace("d","e")) for r in after),6),
                cpu=round(sum(float(r["cpu"].replace("d","e")) for r in after),6))


def summarize(o):
    out=[]
    diffs=[]
    for run in o.names:
        jobs,tests=L["plan"](o,run)
        raw={j["handle"]:L["check"](o.scored/run/j["handle"],j) for j in jobs}
        prior=raw["base"]
        for trial in tests:
            rows=raw[trial["scope"]]
            result=compare(trial,prior,rows)
            out.append(result)
            if trial["method"]=="group":
                # Report the bill for the whole screening exercise even
                # in runs that ultimately change no name at all.
                choice=dict(trial,method="conservative")
                if not trial["take"]:
                    choice.update(scope="base",names="",roles="")
                    rows=prior
                out.append(compare(choice,prior,rows))
        for key,rows in raw.items():
            for a,b in zip(prior,rows,strict=True):
                if a["verdict"]==b["verdict"] and a["program"]==b["program"]:
                    continue
                diffs.append(dict(run=run,scope=key,task=a["task"],
                                  before=a["verdict"],after=b["verdict"],saved=cost(a)-cost(b),
                                  prior=a["program"],program=b["program"]))
    o.out.mkdir(parents=True,exist_ok=False)
    write(o.out/"service.tsv",out)
    if diffs:
        write(o.out/"changes.tsv",diffs)
    combined=[]
    for cap in o.cells:
        for label in ("group","conservative"):
            group=[r for r in out if r["cap"]==cap and r["method"]==label]
            assert len(group)==len(o.names)
            numeric=[k for k in group[0] if k not in ("run","method","cap","scope","roles","names","cpu","wall")]
            combined.append(dict(cap=cap,method=label,runs=len(group),
                                 **{k:total(group,k) for k in numeric}))
    write(o.out/"summary.tsv",combined)


if __name__=="__main__":
    p=L["options"](__doc__)
    p.add_argument("scored",type=Path)
    summarize(p.parse_args())

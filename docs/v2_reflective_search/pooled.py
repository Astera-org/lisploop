"""Resample recipes jointly across the two input laws and all eight learners.

Use the restored scores checked by hourly.py. A recipe is drawn once,
with its entire vector of outcomes and charges. The intervals describe
the generator conditional on these fitted models and orders. They say
nothing about fresh training or statistical selection among arms.
"""
from argparse import ArgumentParser
from collections import Counter,defaultdict
import csv
from functools import lru_cache
import json
from pathlib import Path
import runpy


def read(p):
    with p.open() as f:
        return list(csv.DictReader(f,delimiter="\t"))


def contrasts(rows):
    for r in rows:
        if r["h1"] not in ("h01","h10","c30000000000","c240000000000"):
            continue
        if r["test"]=="restore":
            r["test"]="restore-"+r["left"]
        yield r
        if r["test"]=="growth":
            yield dict(r,test="library-growth",left="library",right="library")


def blocked(t,left,right):
    shared=left["verdict"]==right["verdict"]=="checked"
    return dict(checked=int(right["verdict"]=="checked")-int(left["verdict"]=="checked"),
                wrong=int(right["verdict"]=="wrong")-int(left["verdict"]=="wrong"),
                saved=t["paid"](left)-t["paid"](right),
                shared=(t["paid"](left)-t["paid"](right)) if shared else 0)


def pooled(o):
    kernel=o.tree/"v2"
    tables=o.report
    t=runpy.run_path(str(kernel/"gates/x5-summary.py"))
    scores=kernel/"gates/results"
    index=json.loads((t["SCORING"]["DATA"]/"index.json").read_text())
    costs={(r["run"],r["hour"]):sum(int(r[k]) for k in ("work","restore","extra_known"))
           for r in read(tables/"training.tsv")}

    @lru_cache(maxsize=96)
    def cases(name,key,arm):
        d=scores/name/"score"/key/arm
        info=t["SCORING"]["verified_report"](d)
        rows=read(d/"tasks.tsv")
        answers={r["task"]:r for r in rows}
        assert len(answers)==len(rows)==info["tasks"]
        return answers

    def price(name,key,arm):
        return 0 if arm=="cold" else costs[name,key]

    groups=defaultdict(list)
    for r in contrasts(read(tables/"paired.tsv")):
        g=(r["h0"],r["h1"],r["test"])
        groups[g].append(r)
    tasks=sorted(cases(*next(iter(costs)),"full"))
    samples,draws=t["clusters"](tasks,index)
    summary,block,orders=[],[],[]
    for (k0,k1,kind),pairs in sorted(groups.items()):
        label=dict(start=k0,end=k1,test=kind)
        members={(r["before"],r["after"]) for r in pairs}
        assert len(members)==len(pairs)
        per_case=defaultdict(Counter)
        by_seed=defaultdict(Counter)
        total=Counter()
        won,lost=set(),set()
        for r in pairs:
            lft=(r["before"],k0,r["left"])
            rgt=(r["after"],k1,r["right"])
            a,b=cases(*lft),cases(*rgt)
            assert sorted(a)==sorted(b)==tasks
            p=t["pair"](a,b,tasks)
            if kind!="library-growth":
                assert all(int(r[k])==p[k] for k in ("gains","losses","net_saved","new_wrong","checked","wrong"))
            common=sum(t["paid"](a[k])-t["paid"](b[k]) for k in tasks
                       if a[k]["verdict"]==b[k]["verdict"]=="checked")
            charge=price(*rgt)-price(*lft)
            q=Counter(prior=sum(t["paid"](x) for x in a.values()),investment=charge,
                      before=p["checked"]-p["gains"]+p["losses"],
                      old_wrong=sum(x["verdict"]=="wrong" for x in a.values()),
                      common_saved=common, common_search_saved=p["common_base"]-p["common_arm"],
                      improves=int(p["gains"]>p["losses"]),falls=int(p["gains"]<p["losses"]),
                      fixed=sum(b[k]["verdict"]!="wrong"==a[k]["verdict"] for k in tasks))
            q.update({k:p[k] for k in "n checked wrong gains losses new_wrong mutual search verification paid net_saved".split()})
            total.update(q)
            by_seed[r["seed"]].update(q)
            for key in tasks:
                delta=blocked(t,a[key],b[key])
                per_case[key].update(delta)
                if delta["checked"]>0:
                    won.add(key[-5:])
                if delta["checked"]<0:
                    lost.add(key[-5:])
        assert total["prior"]-total["paid"]==total["net_saved"]
        stats={}
        for metric,control in (("checked",total["gains"]-total["losses"]),("wrong",total["new_wrong"]-total["fixed"]),
                               ("saved",total["net_saved"]),("shared",total["common_saved"])):
            values=[sum(per_case[k][metric] for k in sample) for sample in samples]
            assert sum(values)==control
            stats[metric+"_low"],stats[metric+"_high"]=t["interval"](values,draws)
        summary.append(dict(label,models=len(pairs),recipes=len(samples),gain_recipes=len(won),
                            loss_recipes=len(lost),both=len(won&lost),**total,**stats))
        for seed,counts in sorted(by_seed.items()):
            orders.append(dict(label,seed=seed,**counts))
        for k,tally in sorted(per_case.items()):
            block.append(dict(label,task=k,**tally))
    o.out.mkdir(parents=True)
    for kind,rows in (("study",summary),("order",orders),("decisions",block)):
        t["save"](o.out,kind,rows)


if __name__=="__main__":
    p=ArgumentParser(description=__doc__)
    p.add_argument("tree",type=Path)
    p.add_argument("report",type=Path,help="Study-specific tables including training.tsv and paired.tsv")
    p.add_argument("out",type=Path)
    pooled(p.parse_args())


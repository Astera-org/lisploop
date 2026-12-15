"""Replay the syntax and dependent observations study from verified X5 journals.

Keep a training intervention separate from the effect of switching a
consumer on a frozen scope. Recompute the two independent price tests,
prefix lifetime, and every vote from the original job and service rows.
"""
from argparse import ArgumentParser
from collections import Counter, defaultdict
import json
from pathlib import Path
import re
import runpy

HERE = Path(__file__).resolve().parent
P = runpy.run_path(str(HERE/"specialized.py"))
C = runpy.run_path(str(HERE/"consequence-report.py"))
I, O, L, X = (C[k] for k in ("I","O","L","X"))
M, R = I["M"], I["R"]
votes = runpy.run_path(str(HERE/"syntax-votes.py"))["decisions"]
FIELDS = "shared fit miss cutoff unverified paid offered".split()
SYNTAX_OFF = "cold empty policy general replay flat witness library wake no-productions".split()


def costs(rows, allowed, mode, **info):
    proofs = C["proofs"](rows,mode,**info)
    counts = Counter()
    for row in rows:
        data = {k:int(row["g-"+k]) for k in FIELDS}
        assert min(data.values())>=0 and data["offered"]<=data["fit"]
        if not allowed:
            assert not any(data.values())
        independent = sum(int(row[k+"-paid"]) for k in ("c","d","g"))
        assert independent<=int(row["cells"] if "kind" in info else row["search"])
        if "arm" in info:
            assert data["paid"]<=156250
        counts.update(data)
    return dict(proofs,enabled=int(allowed),g_tasks=sum(int(r["g-paid"])>0 for r in rows),
                **{"g_"+k:counts[k] for k in FIELDS})


def receipt(x, jobs, cfg, run, tables, key):
    grades, live, lost = votes(run,len(jobs))
    current = re.findall(r" :grammar-through (nil|[0-9]+) ",x.jobs.with_name("model.sexp").read_text())
    assert current==[str(live) if live else "nil"]
    assert cfg["learn_productions"] or not live
    x.plain = "no-productions" if "no-productions" in x.arms else "full"
    x.first, x.dependent = (("full","required-dependent") if cfg["required_answers"]=="first"
                            else ("required-first","full"))
    trials = [v for v in grades if v["kind"]=="productions"]
    experiment = [r for r in jobs if r["kind"]=="productions"]
    assert cfg["learn_productions"] or not experiment
    for v in trials:
        j=jobs[v["step"]-1]
        assert j["kind"]=="productions"
        if v["work"]:
            assert (j["mode"],int(j["generation"]),int(j["through"]),int(j["cells"])) == (
                v["mode"],v["generation"],v["through"],v["work"])
    tasks = sum(int(j["status"]=="inactive") for j in experiment)
    assert len(experiment)==tasks+sum(bool(v["work"]) for v in trials)
    if not live:
        assert O["fixed"](x.arms[x.plain])==O["fixed"](x.arms["full"])
    tables["installs"].append(dict(key, enabled=int(cfg["learn_productions"]), through=live,
        solutions=jobs[-1]["solved"], experiments=len(experiment), inactive=tasks, invalidated=lost,
        work=sum(int(r["cells"]) for r in experiment),
        generation=sum(r["generation"] for r in trials),
        fits=sum(r["mode"]=="fit" for r in trials),
        withdrawals=sum(r["mode"]=="withdraw" for r in trials),
        installed=sum(r["mode"]=="fit" and r["keep"] for r in trials),
        withdrawn=sum(r["mode"]=="withdraw" and r["keep"] for r in trials)))
    return live,grades


def measure(t, x, jobs, cfg, run, tables, key, removed):
    through, grades=receipt(x,jobs,cfg,run,tables,key)
    mode = cfg["required_answers"]
    for kind in ["all",*sorted({j["kind"] for j in jobs})]:
        subset = jobs if kind=="all" else [j for j in jobs if j["kind"]==kind]
        tables["training-proof"].append(costs(subset,cfg["learn_productions"],mode,kind=kind,**key))
    for arm, cases in sorted(x.arms.items()):
        policy = {"no-calls":"off","replay":"off","required-off":"off","required-first":"first",
                  "required-dependent":"dependent"}.get(arm,mode)
        enabled = bool(through) and arm not in SYNTAX_OFF
        price = costs(cases.values(),enabled,policy,arm=arm,**key)
        for verdict in ("checked","wrong"):
            rows = [v for v in cases.values() if v["verdict"]==verdict]
            for name,group in (("context",x.contexts),("dependent",removed),
                               ("lifted",x.lifted),("trial",x.probed)):
                price[verdict+"_"+name]=sum(bool(t["names"](r["used"])&group) for r in rows)
            price[verdict+"_offered"]=sum(int(r["g-offered"])>0 for r in rows)
            price[verdict+"_witness_offered"]=sum(int(r["g-offered"])>0 and r["winner"]=="witness" for r in rows)
        if arm=="no-contexts":
            assert not (price["checked_dependent"] or price["wrong_dependent"])
        tables["service-proof"].append(price)
        for task,r in cases.items():
            if int(r["g-offered"]):
                tables["offers"].append(dict(key,arm=arm,task=task,through=through,winner=r["winner"],
                    verdict=r["verdict"],paid=t["paid"](r),extra=r["g-paid"],program=r["program"]))
    return grades


def learner(t, opt, tag, seed, tables):
    run = opt.kernel/"gates/results"/f"{tag}{seed}"
    keys = opt.keys or P["CLOCK"]+[k for k in P["WORK"] if (run/(k+".sexp")).exists()]
    inventory = I["inventory"](t,opt.kernel,run,keys)
    top = max(keys,key=lambda k:t["SCORING"]["TRAIN"]["verify_checkpoint"](run/(k+".sexp")))
    observations = L["read"](opt.kernel,run,opt.output/"votes"/run.name,"probe-unseen",top+".sexp")
    config = dict(seed=seed,panel=24,batch=24,budget=5000000,trial=1000000,staged=False,
                  transport=True,packed=True,split=True,joint=False,nominate_uses=False,
                  acquisition="roots",admission="probe-unseen",confirm_model=True,sections="off",
                  relations=False,rank_retries=False,select_inputs=True,open_calls=True,infer_callbacks=True,
                  required_answers="dependent" if tag in "db" else "first",nominate_contexts=True,
                  learn_productions=tag in "gb")

    def observe(x,jobs,rows):
        key = dict(run=run.name,hour=x.stats["hour"])
        I["account"](t,x,jobs,rows,inventory[key["hour"]],tables,config,stream=1920)
        entries = {r["name"]:r for r in t["table"](x.jobs.with_name("entries.tsv"))}
        removed = C["nominations"](t,x,jobs,rows,entries,observations,config,tables,key)
        grades=measure(t,x,jobs,config,run,tables,key,removed)
        if key["hour"]==top:
            tables["guidance"].extend(grades)

    return O["read_learner"](t,opt,P,tag,seed,config,tables,observe)


def compare(t, seed, series, index, tables):
    base=next(iter(series["s"].values()))
    tasks=sorted(base.arms["full"])
    assert tasks==sorted(f"{s}-{i:05d}" for s in ("transfer","shift") for i in range(P["PAIRS"]))
    ref=O["fixed"](base.arms["cold"])
    assert all(x.inputs==base.inputs and O["fixed"](x.arms["cold"])==ref
               for runs in series.values() for x in runs.values())
    sample=t["clusters"](tasks,index)
    assert len(sample[0])==144
    groups={"all":tasks}
    for k in tasks:
        m=index[k]
        frame=k.split("-")[0]
        family=m["family"]
        cost="cost-"+str(m["cost"])
        for group in (frame,family,cost,frame+"-"+family,frame+"-"+cost,family+"-"+cost):
            groups.setdefault(group,[]).append(k)
    assert set(m["cost"] for k,m in index.items() if k in tasks)=={3,4}
    assert sorted(Counter((index[k]["cost"],index[k]["family"]) for k in tasks).values())==[48]*6

    def pair(test,a,left,b,right,focus):
        d=R["compare"](t,a,left,b,right,sample)
        meta=dict(seed=seed,test=test,source=d["before"],h0=d["h0"],left=left,
                  destination=d["after"],h1=d["h1"],right=right)
        src,dst=a.arms[left],b.arms[right]
        q=M["paired"](t,src,dst,tasks,group="all",**meta)
        gains=[k for k in tasks if dst[k]["verdict"]=="checked"!=src[k]["verdict"]]
        lost=[k for k in tasks if src[k]["verdict"]=="checked"!=dst[k]["verdict"]]
        tables["paired"].append(dict(seed=seed,test=test,**d,prior_checked=q["before"],
            prior_wrong=q["prior_wrong"],prior_paid=q["prior_paid"],fixed=q["fixed"],changed=q["changed"],
            mutual=q["mutual"],common_saved=q["common_base"]-q["common_arm"],
            gain_recipes=len({k.split("-")[-1] for k in gains}),
            lost_recipes=len({k.split("-")[-1] for k in lost}),
            callback_gain=sum(dst[k]["winner"]=="callback" for k in gains),
            context_gain=sum(bool(t["names"](dst[k]["used"])&b.contexts) for k in gains),
            offered_gain=sum(int(dst[k]["g-offered"])>0 for k in gains)))
        if focus:
            for group,ids in groups.items():
                if group!="all":
                    tables["by-group"].append(M["paired"](t,src,dst,ids,group=group,**meta))
            for k in tasks:
                if src[k]["verdict"]==dst[k]["verdict"] and src[k]["program"]==dst[k]["program"]:
                    continue
                row=dict(meta,task=k,family=index[k]["family"],cost=index[k]["cost"])
                for label,case in (("from",src[k]),("to",dst[k])):
                    for field in ("verdict","winner","used","program","search","verification",
                                  "p-paid","c-paid","g-paid","g-offered"):
                        row[label+"_"+field]=case[field]
                tables["changes"].append(row)

    def primary(k):
        return k in P["WORK"] or k in P["ENDPOINTS"]

    for runs in series.values():
        for key,x in runs.items():
            focus=primary(key)
            for test,left,right in [("deployment","cold","full"),("library","cold","library"),
                                    ("guidance","library","full"),("enable",x.off,x.on),
                                    ("syntax",x.plain,"full"),("dependent",x.first,x.dependent)]:
                pair(test,x,left,x,right,focus)
            if focus:
                pair("contexts",x,"no-contexts",x,"full",True)
                pair("require",x,"required-off",x,"full",True)
                pair("same",x,x.off,x,"same-trace",True)
                pair("separate",x,"same-trace",x,x.on,True)
                for drop in O["G"]["ARMS"][1:]:
                    pair("restore",x,drop,x,"full",False)
            if key.startswith("h") and key!="h01":
                pair("growth",runs["h01"],"full",x,"full",focus)
        lo,hi=P["WORK"]
        if lo in runs and hi in runs:
            pair("growth",runs[lo],"full",runs[hi],"full",True)

    for key in P["CLOCK"]+P["WORK"]:
        here={tag:runs[key] for tag,runs in series.items() if key in runs}
        focus=primary(key)
        services=["full","first","dependent","plain","library","off"]
        if focus:
            services+=["required-off","no-contexts"]
        for code in ("sd","gb","sg","db","sb"):
            if not all(c in here for c in code):
                continue
            a,b=(here[c] for c in code)
            pair(code,a,"full",b,"full",focus)
            if focus:
                for svc in services[1:]:
                    pair(code+"-"+svc,a,getattr(a,svc,svc),b,getattr(b,svc,svc),False)
        if len(here)!=4:
            continue
        for svc in services:
            for group,ids in groups.items():
                if not focus and group!="all":
                    continue
                measures={tag:I["totals"](t,x.arms[getattr(x,svc,svc)],ids) for tag,x in here.items()}
                for metric in ("checked","wrong","paid"):
                    values={tag:measures[tag][metric] for tag in "sdgb"}
                    s,d,g,b=values.values()
                    tables["factorial"].append(dict(seed=seed,hour=key,service=svc,group=group,metric=metric,
                        **values,both=b-s,dependent=d-s,dependent_with_syntax=b-g,syntax=g-s,
                        syntax_with_dependent=b-d,interaction=b-g-d+s))


def report(o):
    t=runpy.run_path(str(o.kernel/"gates/x5-summary.py"))
    index=json.loads((t["SCORING"]["DATA"]/"index.json").read_text())
    tables=defaultdict(list)
    flags="sb" if o.paired else P["VARIANTS"]
    for seed in P["SEEDS"]:
        runs={tag:learner(t,o,tag,seed,tables) for tag in flags}
        compare(t,seed,runs,index,tables)
    for name,rows in tables.items():
        if rows:
            X["save"](o.output/(name+".tsv"),rows)


if __name__=="__main__":
    cli=ArgumentParser(description=__doc__)
    cli.add_argument("kernel",type=Path)
    cli.add_argument("output",type=Path)
    cli.add_argument("--evidence",type=Path,required=True)
    cli.add_argument("--paired",action="store_true",help="The two endpoints on one of the paired cores")
    cli.add_argument("--keys",nargs="+",choices=P["CLOCK"]+P["WORK"])
    opt=cli.parse_args()
    if opt.keys and any(k.startswith("h") for k in opt.keys) and "h01" not in opt.keys:
        cli.error("Supply h01 with the other clock releases")
    report(opt)

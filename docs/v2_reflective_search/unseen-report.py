"""Account for the extra votes at fixed work and fixed job count, including their downstream service."""
from collections import defaultdict
from pathlib import Path
from types import SimpleNamespace
import argparse
import hashlib
import json
import runpy
import tarfile

D = Path(__file__).resolve().parent
R = runpy.run_path(str(D/"unseen-score.py"))
P = R["P"]
L = runpy.run_path(str(D/"unseen-choices.py"))
S = runpy.run_path(str(D/"isolated.py"))
table, write = L["table"], S["write"]


def identify(t, folder):
    name = folder.name
    special = name.startswith("m")
    policy = "general-first" if name[0]=="g" else "probe-unseen"
    options = dict(seed=int(name[1:]), panel=24,batch=24,budget=5000000,trial=1000000,staged=False,
                   transport=True,packed=True,split=True,joint=False,nominate_uses=False,acquisition="roots",
                   admission=policy,confirm_model=False,sections="off",relations=False,rank_retries=False,
                   select_inputs=True,open_calls=True,infer_callbacks=True)
    train = t["SCORING"]["TRAIN"]
    spec, identity = train["fingerprint"](SimpleNamespace(sbcl="sbcl",**options))
    assert spec==(folder/"manifest.json").read_text()
    receipts = [json.loads(x) for x in (folder/"process.jsonl").read_text().splitlines()]
    assert [r["steps"] for r in receipts]==([80,120] if special else [1600])
    for i,r in enumerate(receipts):
        assert r["at_cells"]==list(P["WORK"]) and r["status"]==0 and bool(i)==r["resume"]
    keys = ["prefix","state"] if special else R["KEYS"]
    releases = {k:S["SNAPSHOT"]["checkpoint"](train,folder,k,identity) for k in keys}
    assert releases["state"][0]==(120 if special else 1600)
    if special:
        assert releases["prefix"][0]==80
    return policy,identity,releases


def count(t, folder, key, identity, boundary, observed, frozen, tables):
    score = folder/"score"/key
    n,wall,cpu,work = boundary
    who = dict(run=folder.name,boundary=key)
    config,rows,arms,setup = t["load_score"](score)
    assert config["state"]==hashlib.sha256((folder/(key+".sexp")).read_bytes()).hexdigest()
    assert config["training"]==identity and config["checkpoint"]==key and not config["diagnostic"]
    assert config["budget"]==5000000 and config["expressions"]==128 and config["limit"]==0
    assert config["arms"]==sorted(R["ARMS"]) and config["ablations"]==(key=="state")
    assert set(arms["cold"])=={f"{g}-{i:05d}" for i in range(128) for g in ("transfer","shift")}
    fixed = {k:{s:v for s,v in r.items() if s not in ("allocated","cpu","seconds")}
             for k,r in arms["cold"].items()}
    assert not frozen or frozen==fixed
    frozen.update(fixed)
    jobs = table(score/"info/jobs.tsv")
    assert len(jobs)==n and int(jobs[-1]["total"])==work==sum(int(j["cells"]) for j in jobs)
    assert all(int(j["step"])==i for i,j in enumerate(jobs,1))
    if key.startswith("c"):
        assert int(jobs[-2]["total"]) < int(key[1:]) <= work
    entries = {e["name"]:e for e in rows}
    assert len(entries)==len(rows)==int(jobs[-1]["definitions"])
    active = t["expected_names"](rows,"full")
    assert len(active)==int(jobs[-1]["active"])
    passed,lifted = L["at"](observed,entries,jobs,active,tables,**who)
    retention = table(score/"info/recovery.tsv")
    assert len(retention)==2061
    known = [r for r in retention if r["entry"] in entries]
    assert len(known)==int(jobs[-1]["solved"])
    assert all((int(r["id"])<61)==(r["held"] in ("checked","wrong")) for r in known)
    good = [r for r in known if r["wide"]=="checked" and r["held"]!="wrong"]
    areas = dict(campaign=lambda j:j["kind"]=="campaign",voting=lambda j:j["kind"]=="ablate",
                 probes=lambda j:j["mode"]=="probe",solve=lambda j:j["kind"]=="solve")
    areas = {k:sum(int(j["cells"]) for j in jobs if p(j)) for k,p in areas.items()}
    tables["train"].append(dict(who,steps=n,work=work,prior=jobs[-2]["total"],wall=wall,cpu=cpu,**areas,
        nominate=sum(int(j["nomination"]) for j in jobs),active=len(active),entries=len(entries),
        admitted_by_probe=len(passed),active_probes=len(passed&active),active_lifted=len(active&lifted),
        archive_checked=len(good),archive_wrong=len(known)-len(good),
        active_checked=sum(r["entry"] in active for r in good),catalog=sum(int(r["id"])<61 for r in good)))
    for k in sorted(arms):
        arm = arms[k]
        for item in arm.values():
            assert int(item["c-unverified"])==int(item["d-unverified"])==0
            assert int(item["c-paid"])+int(item["d-paid"])<=int(item["search"])
        for subset in ("all","transfer","shift"):
            keys = sorted(i for i in arm if subset=="all" or i.startswith(subset+"-"))
            restore = t["ledger_setup"](setup[k],k)
            extra = restore["restore"]+restore["rebuild"]
            pair = t["pair"](arms["full"] if k!="full" else arms["cold"],arm,keys)
            called = [t["names"](arm[i]["used"]) for i in keys if arm[i]["verdict"]=="checked"]
            tables["service"].append(dict(who,arm=k,subset=subset,base="cold" if k=="full" else "full",
                setup=extra,release=pair["paid"]+extra,used_probe=sum(bool(passed&n) for n in called),
                used_lifted=sum(bool(lifted&n) for n in called),**pair))
    return arms


def run(o):
    v = o.kernel.resolve()/"v2"
    scores = v/"gates/results"
    t = runpy.run_path(str(v/"gates/x5-summary.py"))
    summary = defaultdict(list)
    out = o.out.resolve()
    data = {}
    cold = {}
    if o.read:
        with tarfile.open(o.read) as f:
            members = f.getmembers()
            for member in members:
                path = Path(member.name)
                assert member.isfile() and not path.is_absolute() and ".." not in path.parts
                assert path.parts[0] in P["NAMES"] or (len(path.parts)==1 and member.name.endswith(".log"))
                assert not (scores/path).exists()
            f.extractall(scores,filter="data")
    selected = o.names or P["NAMES"]
    for name in selected:
        folder = scores/name
        policy,code,releases = identify(t,folder)
        if name[0]=="m":
            assert code==identify(t,scores/"p45247")[1]
            L["read"](v,folder,out/"raw"/name,"resume",str(scores/"p45247")+"/")
        else:
            observations = L["read"](v,folder,out/"raw"/name,policy,"state.sexp")
            for k,release in releases.items():
                data[name,k] = count(t,folder,k,code,release,observations,cold,summary)
    for seed in S["SEEDS"]:
        for key in R["KEYS"]:
            if not all((a+str(seed),key) in data for a in "gp"):
                continue
            left,right = [data[a+str(seed),key] for a in "gp"]
            for arm in R["ARMS"]:
                for subset in ("all","transfer","shift"):
                    ids = sorted(i for i in cold if subset=="all" or i.startswith(subset+"-"))
                    item=t["pair"](left[arm],right[arm],ids)
                    summary["paired"].append(dict(seed=seed,boundary=key,arm=arm,subset=subset,**item))
    for k,rows in summary.items():
        write(out/(k+".tsv"),rows)
    if o.pack:
        assert not (o.names or o.read)
        with tarfile.open(o.pack,"x:xz",preset=3) as f:
            for tag in P["NAMES"]:
                for path in sorted([*(scores/tag).rglob("*"),*scores.glob(tag+"-*.log")]):
                    if path.is_file() and not path.name.endswith(".lock"):
                        f.add(path,path.relative_to(scores))


if __name__=="__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("kernel",type=Path)
    p.add_argument("out",type=Path)
    p.add_argument("--names",nargs="+",choices=P["NAMES"])
    files = p.add_mutually_exclusive_group()
    files.add_argument("--pack",type=Path)
    files.add_argument("--read",type=Path)
    run(p.parse_args())

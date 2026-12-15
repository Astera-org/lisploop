"""Recompute both the accounting and conditional-question comparisons."""
from argparse import ArgumentParser
from collections import Counter
from itertools import product
from pathlib import Path
import runpy
import tarfile
from tempfile import TemporaryDirectory
from types import SimpleNamespace

HOME = Path(__file__).resolve().parent
S = runpy.run_path(str(HOME/"required-report.py"))
read, write = S["rows"], S["write"]
ARM, METHODS = S["K"]["ARMS"], S["METHODS"]
MODELS = S["K"]["X"]["NAMES"]
METERS = "considered planning started split required satisfied conflict open limited paid".split()


def small(folder, out, expected=11):
    coverage = read(folder/"chains.tsv")
    languages = read(folder/"grammar.tsv")
    questions = read(folder/"questions.tsv")
    old = read(HOME/"results/required/coverage.tsv")
    assert len(coverage) == len(old) == 18
    for a, b in zip(coverage, old, strict=True):
        assert all(a[k] == b[k] for k in ("case", "programs", "faults"))
    specs = {r["label"]: r for r in languages}
    assert len(specs) == len(languages) == expected
    fields = list(questions[0])[4:]
    assert len(questions) == len(set((r["label"],r["question"],r["mode"]) for r in questions))
    assert len(questions)%2 == 0
    totals = []
    for label in [*specs, "all"]:
        rows = [r for r in questions if r["label"]==label or label=="all"]
        assert rows and len(rows)%2==0
        for a,b in zip(rows[::2],rows[1::2],strict=True):
            assert a["mode"]=="first" and b["mode"]=="dependent"
            assert all(a[k]==b[k] for k in ("label","question","cost"))
            assert (int(a["question"])>=0)==(int(a["cost"])>0)
            assert 0<=int(a["cost"])<=int(specs[a["label"]]["bound"])
            assert all(int(b[k])>=0 and int(a[k])>=0 for k in fields)
        for mode in ("first","dependent"):
            v = [r for r in rows if r["mode"]==mode]
            sols = sum(int(r["cost"])>0 for r in v)
            assert sols == sum(int(n["images"]) for k,n in specs.items() if label in ("all",k))
            for group,items in (("all",v), ("fit",[r for r in v if int(r["cost"])]),
                                ("miss",[r for r in v if not int(r["cost"])])):
                totals.append(dict(context=label, group=group, mode=mode, questions=len(items),
                                   **{k:sum(int(r[k]) for r in items) for k in fields}))
    write(out/"minima.tsv",totals)


def records(path, count, method):
    result = []
    cases, observations = read(path/"table.tsv"),read(path/"proof.tsv")
    assert len(cases)==count
    for i,(case,p) in enumerate(zip(cases,observations,strict=True)):
        key = str(i) if count==96 else ("transfer" if i<128 else "shift")+f"-{i%128:05d}"
        assert case["id"]==p.pop("id")==key
        del case["cpu"]
        assert case["verdict"] in {"checked","miss","wrong"}
        assert int(case["search"])+int(case["verify"])==int(case["paid"])
        assert 0<=int(p["paid"])<=int(case["callback"])<=int(case["search"])<=(10 if count==96 else 5)*1000000
        assert all(int(x)>=0 for x in p.values())
        extra = {k:int(p.pop("d-"+k)) if method=="dependent" else 0 for k in METERS}
        assert extra["planning"]+extra["paid"]<=int(p["paid"])
        assert extra["started"]<=extra["considered"]
        assert set(p)==set(S["PROOFS"]) - {"inference"} | {"paid"}
        result.append(SimpleNamespace(id=key,raw=case,meta=p,chain=extra))
    return result


def pair(tables, changes, study, name, section, old, new):
    key = dict(study=study,view=name,group=section)
    counters = Counter()
    for a,b in zip(old,new,strict=True):
        assert a.id==b.id
        before,after=a.raw,b.raw
        if study in ("conditional","continued","overall") and not b.chain["considered"]:
            assert a.raw==b.raw and a.meta==b.meta
            if study=="continued":
                assert a.chain==b.chain
        ok0,ok1=(q["verdict"]=="checked" for q in (before,after))
        bad0,bad1=(q["verdict"]=="wrong" for q in (before,after))
        delta=int(before["paid"])-int(after["paid"])
        counters.update(dict(n=1, prior=ok0, checked=ok1, prior_wrong=bad0, wrong=bad1,
                     wins=ok1 and not ok0, losses=ok0 and not ok1,
                     new_error=bad1 and not bad0, gone_error=bad0 and not bad1,
                     mutual=ok0 and ok1, common_saved=delta if ok0 and ok1 else 0,
                     old_price=int(before["paid"]), price=int(after["paid"]), saved=delta,
                     price_changes=delta!=0, cheaper=delta>0,
                     programs=before["program"]!=after["program"],
                     proof_before=int(a.meta["paid"]), proof_after=int(b.meta["paid"]),
                     joint_saved=int(before["callback"])-int(after["callback"]),
                     tests_avoided=int(before["tested"])-int(after["tested"]),
                     eligible=b.chain["considered"]>0, applied=b.chain["started"]>0,
                     followed=b.chain["required"]>0, closed=b.chain["conflict"]>0,
                     audit_judge=int(after["judge"])))
        counters.update({"chain_"+k:v for k,v in b.chain.items()})
        if section!="all" and (before["program"]!=after["program"] or before["verdict"]!=after["verdict"]):
            change=dict(key, id=b.id)
            for label,c in [("old",a),("new",b)]:
                for col in ("verdict","winner","paid","program"):
                    change[label+"_"+col] = c.raw[col]
            change.update(b.chain)
            changes.append(change)
    tables.append(dict(key,**counters))

def study(root, out, quick):
    price, candidate = root/"cost", root/"dependent"
    tables, changes = [], []
    for view in (("x5",) if quick else ("x5",*ARM)):
        models = MODELS if view=="x5" else ("first","second","third")
        pool = {}
        for tag in models:
            section = (Path("held")/tag if view=="x5" else Path("raw")/tag/view)
            n = 256 if view=="x5" else 96
            def get(bucket, method):
                return records(bucket/section/method,n,method)
            common = get(price, "first")
            control = get(candidate,"first")
            assert all(a.raw==b.raw and a.meta==b.meta for a,b in zip(common,control,strict=True))
            comparisons = {f"account-{m}":(get(HOME/"results/required",m),get(price,m)) for m in METHODS}
            resumed = get(candidate,"dependent")
            comparisons["conditional"] = (control,resumed)
            if (root/"continued").is_dir():
                incremental = get(root/"continued","dependent")
                comparisons["continued"] = (resumed,incremental)
                comparisons["overall"] = (control,incremental)
                if (root/"computed").is_dir():
                    extra = get(root/"computed","dependent")
                    comparisons["expressions"] = (incremental,extra)
                    comparisons["combined"] = (control,extra)
            for k,(u,v) in comparisons.items():
                pair(tables, changes, k,view,tag,u,v)
                a,b = pool.setdefault(k,([],[]))
                a.extend(u)
                b.extend(v)
        for k,(a,b) in pool.items():
            pair(tables,changes,k,view,"all",a,b)
    write(out/"service.tsv", tables)
    if changes:
        write(out/"changes.tsv",changes)


def archive(source, target):
    with tarfile.open(target,"x:xz",preset=6) as tar:
        for entry in sorted(source.rglob("*")):
            if entry.is_file() and entry.suffix in {".json",".log",".sexp",".tsv"}:
                info = tarfile.TarInfo(entry.relative_to(source).as_posix())
                info.size=entry.stat().st_size
                with entry.open("rb") as f:
                    tar.addfile(info,f)


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    p.add_argument("small", type=Path, help="grammar, questions and chains TSVs")
    p.add_argument("out", type=Path)
    mode = p.add_mutually_exclusive_group()
    mode.add_argument("--source",type=Path,help="folder with cost/ and dependent/ measurements")
    mode.add_argument("--read",type=Path,help="saved service archive")
    p.add_argument("--pack", type=Path)
    p.add_argument("--extended", action="store_true", help="also expect the twelve primitive-operation cases")
    p.add_argument("--held", action="store_true", help="intermediate comparison on X5 only")
    options = p.parse_args()
    options.out.mkdir(parents=True)
    small(options.small,options.out,23 if options.extended else 11)
    if options.pack and (not options.source or options.held):
        p.error("--pack requires a complete --source folder")
    if options.source:
        study(options.source,options.out,options.held)
        if options.pack:
            archive(options.source, options.pack)
    elif options.read:
        with TemporaryDirectory() as temp:
            root = Path(temp)/"results"
            runpy.run_path(str(HOME/"hourly.py"))["extract"](options.read,root)
            study(root,options.out,options.held)


"""Compare position search on both halves of ARC-AGI-1 training. No learner imports."""
from pathlib import Path
from collections import Counter
from hashlib import sha256
from concurrent.futures import ThreadPoolExecutor
from shutil import copyfile
from subprocess import run
from argparse import ArgumentParser, Namespace
import csv
import json
import runpy

ARMS = ("factor-coupled", "position-single", "position-direct", "position")
PAIRS = (("timedReview", ARMS[:1]), ("fibreMap", ARMS[1:]),
         ("earlySites", ARMS[1:]), ("wholeDomain", ARMS))
TIMING = {"seconds", "allocated", "cpu"}


def trials():
    for tag, arms in PAIRS:
        for arm in arms:
            for split in (("develop", "reserve") if tag == "wholeDomain" else ("develop",)):
                yield tag, arm, split


def rows(path):
    with path.open() as f:
        return list(csv.DictReader(f, delimiter="\t"))


def save(path, table):
    with path.open("x") as f:
        writer = csv.DictWriter(f, list(table[0]), delimiter="\t", lineterminator="\n")
        writer.writeheader()
        writer.writerows(table)


def normalized(items):
    return [{k:v for k,v in r.items() if k not in TIMING} for r in items]


def inspect(opts, trial):
    tag, arm, split = trial
    name = "-".join([tag, arm, "rect", split])
    f = opts.raw / name
    rec = json.loads((f / "manifest.json").read_text())
    report = json.loads((f / "summary.json").read_text())
    answers = f / "tasks.tsv"
    data = rows(answers)
    assert sha256(answers.read_bytes()).hexdigest() == report["sha256"]
    assert rec["budget"] == 20000000 and rec["split"] == split and rec["arm"] == arm+"-rect"
    assert len(rec["source"]) == len(data) == report["n"] == 200
    assert len((f / "worker-0.answers").read_text().splitlines()) == len(data)
    keys = sorted(rec["source"], key=lambda k:sha256(k.encode()).digest())
    assert [r["file"] for r in data] == keys
    assert dict(Counter(r["verdict"] for r in data)) == report["counts"]
    assert dict(Counter(r["winner"] for r in data if r["verdict"]=="sound")) == report["winners"]
    for i,r in enumerate(data):
        assert int(r["index"]) == i and int(r["tests"]) > 0
        assert 0 <= int(r["coordinate"]) <= int(r["search"]) <= rec["budget"]
        assert int(r["search"]) <= int(r["charged"]) and int(r["judge"]) >= 0
        assert (r["matches"]=="nil") == (r["program"]=="nil")
        if r["status"]=="solved":
            assert r["verdict"] == ("sound" if r["matches"] == r["tests"] else "impostor")
        else:
            assert r["verdict"] in ("unsolved","ambiguous","ambiguous-fit")
    for k in ("search","charged","judge"):
        assert sum(int(r[k]) for r in data) == report[k]
    if opts.kernels:
        kernel = opts.kernels / tag / "v2"
        tool = runpy.run_path(str(kernel / "gates/arc1.py"))
        assert rec["code"] == tool["code"](), tag
    if opts.source:
        files = sorted(opts.source.glob("*.json"),key=lambda p:sha256(p.name.encode()).digest())
        assert len(files)==400
        files = files[:200] if split=="develop" else files[200:]
        assert keys==[p.name for p in files]
        work = opts.replay / name
        work.mkdir(parents=True)
        args = Namespace(out=work, arm=arm+"-rect", budget=rec["budget"], jobs=1, sbcl="sbcl")
        if opts.solve:
            tool["run_stage"](args, files, 0, rec["source"], "solve")
        else:
            tool["encode"](files, range(len(files)), "train", work / "worker-0.given", rec["source"])
            copyfile(f / "worker-0.answers", work / "worker-0.answers")
        tool["run_stage"](args, files, 0, rec["source"], "check")
        tool["merge"](args, files)
        actual = rows(work/"tasks.tsv")
        if opts.solve:
            assert normalized(actual) == normalized(data), name
        else:
            assert actual == data, name
        print("Verified", name, flush=True)
    return rec, data


def main(opts):
    all_runs = list(trials())
    with ThreadPoolExecutor(max_workers=opts.jobs) as pool:
        results = list(pool.map(lambda key:inspect(opts,key), all_runs))
    reports = dict(zip(all_runs, results))
    totals, paired, changes = [], [], []
    sources = {}
    for key, (meta, data) in reports.items():
        tag,arm,split = key
        assert sources.setdefault(split,meta["source"]) == meta["source"]
        if tag == "earlySites" or tag == "timedReview":
            assert normalized(data) == normalized(reports["wholeDomain",arm,split][1])
        info = dict(version=tag, arm=arm, split=split)
        cnt = Counter(r["verdict"] for r in data)
        total = dict(**info, checked=cnt["sound"], wrong=cnt["impostor"], unresolved=cnt["ambiguous-fit"],
                     withheld_passing=sum(r["verdict"]=="ambiguous-fit" and r["matches"]==r["tests"]
                                          for r in data))
        for k in ("coordinate","search","charged","judge"):
            total[k] = sum(int(r[k]) for r in data)
        totals.append(total)
        if arm == ARMS[0]:
            continue
        for base in (ARMS[:1] if arm!="position" else ARMS[:3]):
            ref = (tag,base,split)
            if ref not in reports:
                ref = ("timedReview",base,split)
            old = reports[ref][1]
            change = dict(**info, reference=ref[0], earlier=ref[1])
            pair = dict(**change, gains=0, losses=0, added_errors=0, removed_errors=0,
                        same_program=0, common=0, common_saved=0, charged_saved=0, coordinate_saved=0)
            for a,b in zip(old,data):
                assert a["file"]==b["file"] and a["index"]==b["index"]
                for k,verdict,x,y in (("gains","sound",a,b),("losses","sound",b,a),
                                      ("added_errors","impostor",a,b),("removed_errors","impostor",b,a)):
                    pair[k] += x["verdict"]!=verdict and y["verdict"]==verdict
                if a["program"]==b["program"]:
                    pair["same_program"]+=1
                paid = int(a["charged"])-int(b["charged"])
                pair["charged_saved"]+=paid
                pair["coordinate_saved"]+=int(a["coordinate"])-int(b["coordinate"])
                if a["verdict"]==b["verdict"]=="sound":
                    pair["common"]+=1
                    pair["common_saved"]+=paid
                if a["program"]!=b["program"] or a["verdict"]!=b["verdict"]:
                    changes.append(dict(**change,index=a["index"],file=a["file"],
                                        old=a["verdict"],new=b["verdict"],matches=b["matches"],
                                        tests=b["tests"],paid_saved=paid,program=b["program"]))
            paired.append(pair)
    assert len(set(sources["develop"])|set(sources["reserve"])) == 400
    opts.dest.mkdir(parents=True)
    save(opts.dest/"totals.tsv",totals)
    save(opts.dest/"paired.tsv",paired)
    save(opts.dest/"changes.tsv",changes)
    if opts.source:
        # Re-solve only changed decisions with category counters.
        with (opts.replay/"residuals.tsv").open("x") as f:
            print("split","index","arm","status","search","charged","coordinate",
                  "arms","sites","order","gate","residue","cover",sep="\t",file=f)
            for split in ("develop", "reserve"):
                given=opts.replay/f"wholeDomain-position-rect-{split}"/"worker-0.given"
                ids=[r["index"] for r in changes if r["version"]=="wholeDomain" and
                     r["split"]==split and r["arm"]=="position" and r["earlier"]=="factor-coupled"]
                f.flush()
                run(["sbcl","--dynamic-space-size","6500","--script",
                     Path(__file__).resolve().with_name("arc-residuals.lisp"),
                     given.resolve(),split,opts.raw.resolve(),*ids],
                    cwd=opts.kernels/"wholeDomain"/"v2",stdout=f,check=True)


if __name__=="__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("raw", type=Path)
    cli.add_argument("dest", type=Path)
    cli.add_argument("--kernels", type=Path)
    cli.add_argument("--source", type=Path, help="ARC-AGI-1 training folder")
    cli.add_argument("--replay", type=Path)
    cli.add_argument("--solve", action="store_true")
    cli.add_argument("--jobs", type=int, default=2)
    args = cli.parse_args()
    if args.solve and not args.source:
        cli.error("Solving requires --source")
    if args.source and not (args.kernels and args.replay):
        cli.error("Replaying requires --replay and --kernels")
    main(args)


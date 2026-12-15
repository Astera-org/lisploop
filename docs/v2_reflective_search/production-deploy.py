"""Score an installed learned grammar on a frozen X5 service with fixed permissions.

Supply --functions and --kernel to run, or leave both out to read saved results.
The functions tree contains the eight original learning checkpoints. The kernel
tree contains the grammar extension and the same X5 inputs.
"""
from argparse import ArgumentParser
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from itertools import product
import json
from pathlib import Path
import runpy
import subprocess

D = Path(__file__).resolve().parent
R = runpy.run_path(str(D / "productions-report.py"))
read, write = R["read"], R["write"]
VALIDATE = ["off", "types", "slots", "types-all", "slots-all"]
HELD = ["off", "early", "types"]
NAMES = [c + str(s) for s in (31981, 36913) for c in "nolf"]
COSTS = "search verification paid judge witnesses witness-cells extra missed fit offered limited memory unverified fuel".split()


def panels(selected):
    if selected in ("all", "validation"):
        for method in VALIDATE:
            yield "validation", "n31981", method
    if selected in ("all", "held"):
        for name, method in product(NAMES, HELD):
            yield "held", name, method


def paths(o, spec, folder):
    part, name, method = spec
    path = o.functions / "v2/gates/results" / name
    manifest = (path / "manifest.json").read_bytes()
    identity = sha256(manifest).hexdigest()
    settings = json.loads(manifest)["settings"]
    assert settings["packed"] and settings["transport"] and settings["split"] and settings["select_inputs"]
    assert not settings["relations"] and settings["open_calls"] == (name[0] in "of")
    assert settings["budget"] == 5_000_000
    files = ["validation"] if part == "validation" else ["transfer", "shift"]
    dataset = o.functions / "v2/gates/results/tasks/x5"
    inputs = [dataset / (k + ".sexp") for k in files]
    for p in inputs:
        assert p.read_bytes() == (o.kernel / "v2/gates/results/tasks/x5" / p.name).read_bytes()
    args = [path / "h08.sexp", identity]
    calls = "1" if settings["open_calls"] else "0"
    share = "1" if method.endswith("-all") else "8"
    sbcl = ["sbcl", "--dynamic-space-size", "8500", "--script"]
    with (folder / "read.txt").open("x") as f:
        subprocess.run([*sbcl, D / "production-service.lisp", *args, calls, "off", method.split("-")[0],
                        share, "0", folder / "tasks.tsv", "5000000", *inputs],
                       cwd=o.kernel / "v2", stdout=f, check=True)
    if o.parent and method == "off" and part == "validation":
        check = folder / "parent"
        check.mkdir()
        subprocess.run([*sbcl, "gates/x5-score.lisp", *args, str(check) + "/", "full", "-",
                        "1", "1", "5000000", "0", "1", "1", "0", "1", calls],
                       cwd=o.parent / "v2", check=True)


def collect(o, spec):
    part, name, method = spec
    relative = Path(part) / name / method
    folder = o.raw / relative
    if o.kernel and not (o.resume and (folder / "done").exists()):
        folder.mkdir(parents=True)
        paths(o, spec, folder)
    g = folder / "tasks.tsv"
    price = folder / "read.txt"
    if o.reference:
        ref = o.reference / relative
        R["compare"](g, ref / g.name)
        assert price.read_bytes() == (ref / price.name).read_bytes()
    charge, observed, allrows = map(int, price.read_text().split())
    assert 0 < observed <= allrows and ((method == "off") == (charge == 0))
    assert (observed == allrows) == (method not in ("early", "prefix"))
    cases = read(g)
    if part == "validation":
        ids = ["validation-%05d" % i for i in range(192)]
    else:
        ids = [f"{k}-{i:05d}" for k in ("transfer", "shift") for i in range(128)]
    assert [r["task"] for r in cases] == ids
    if part == "validation" and method == "off":
        compare = read(folder / "parent/tasks.tsv")
        for x, y in zip(cases, compare, strict=True):
            for key in "task status verdict program winner search verification judge witness-cells".split():
                assert x[key] == y[key], (key, x, y)
            assert x["witnesses"] == y["witness"]
    limit = 1_250_000 if method.endswith("-all") else 156_250
    for x in cases:
        for k in COSTS:
            x[k] = int(x[k])
            assert x[k] >= 0
        if "shared" in x:
            assert 0 <= int(x["shared"]) <= 2
        assert x["verdict"] in ("checked", "miss", "wrong")
        assert x["paid"] == x["search"] + x["verification"]
        assert x["extra"] <= limit and x["extra"] <= x["witness-cells"] <= 1_250_000
        assert x["witness-cells"] <= x["search"] <= 5_000_000
        assert int(x["selected"]) in (0, 1)
        assert int(x["selected"]) <= x["offered"] <= x["fit"] <= 2
        assert not x["unverified"] and x["status"] != "unverified"
        attempts = sum(x[k] for k in ("fit", "limited", "memory", "fuel", "missed"))
        assert attempts <= min(2, x["witnesses"] // 2)
        assert int(x.get("shared", 0)) <= attempts
        assert method != "off" or not x["extra"]
    if o.kernel:
        (folder / "done").touch()
        print(*spec, observed, charge, sum(x["verdict"] == "checked" for x in cases),
              sum(x["verdict"] == "wrong" for x in cases), sum(x["paid"] for x in cases), flush=True)
    return spec, (cases, charge, observed)


def comparison(old, new, label, changes):
    a, ca, na = old
    b, cb, nb = new
    count = Counter({"tasks": len(a), "previous_setup": ca, "setup": cb})
    for x, y in zip(a, b, strict=True):
        assert x["task"] == y["task"]
        prior = x["verdict"] == "checked"
        later = y["verdict"] == "checked"
        wrong = x["verdict"] == "wrong"
        err = y["verdict"] == "wrong"
        hit = int(y["selected"]) == 1
        saved = x["paid"] - y["paid"]
        count.update({k.replace("-", "_"): y[k] for k in COSTS})
        if "shared" in y:
            count.update(shared=int(y["shared"]))
        count.update(prior=prior, checked=later, prior_wrong=wrong, wrong=err,
                     gains=later and not prior, losses=prior and not later,
                     added_error=err and not wrong, fixed_error=wrong and not err,
                     wins_here=hit and later and not prior, checked_here=hit and later,
                     wrong_here=hit and err, mutual=prior and later, cost_changes=saved != 0,
                     common_saved=saved if prior and later else 0, common_cheaper=prior and later and saved > 0,
                     different=x["program"] != y["program"], previous=x["paid"], saved=saved)
        if changes is not None and (x["program"] != y["program"] or x["verdict"] != y["verdict"] or y["fit"]):
            trace = dict(label, task=x["task"])
            for k in ("verdict", "winner", "paid", "program"):
                trace["old_" + k], trace[k] = x[k], y[k]
            for k in ("extra", "fit", "offered", "limited", "memory", "fuel"):
                trace[k] = y[k]
            changes.append(trace)
    count["net"] = count["saved"] + ca - cb
    return count


def tables(o, runs):
    summary, changes, blocks = [], [], {}
    for (part, name, method), new in runs.items():
        if method == "off":
            continue
        for previous in (["off", "early"] if part == "held" and method == "types" else ["off"]):
            old = runs[part, name, previous]
            labels = dict(panel=part, run=name, before=previous, after=method)
            windows = {"all": slice(None)}
            if part == "held":
                windows.update(transfer=slice(128), shift=slice(128, None))
            for k, section in windows.items():
                a = (old[0][section], old[1], old[2])
                b = (new[0][section], new[1], new[2])
                count = comparison(a, b, labels, changes if k == "all" else None)
                summary.append(dict(labels, population=k, observed=new[2], **count))
                if part == "held":
                    blocks.setdefault((previous, method, k), Counter()).update(count)
    aggregate = [dict(before=previous, after=method, population=k, **v)
                 for (previous, method, k), v in blocks.items()]
    o.tables.mkdir(parents=True)
    write(o.tables / "pairs.tsv", summary)
    if changes:
        write(o.tables / "changes.tsv", changes)
    if aggregate:
        write(o.tables / "overall.tsv", aggregate)


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    for key in ("raw", "tables", "--kernel", "--functions", "--parent", "--reference"):
        cli.add_argument(key, type=lambda s: Path(s).resolve())
    cli.add_argument("--part", choices=("validation", "held", "all"), default="all")
    cli.add_argument("--jobs", type=int, default=2)
    cli.add_argument("--resume", action="store_true")
    args = cli.parse_args()
    if bool(args.kernel) != bool(args.functions) or (args.kernel and args.part != "held" and not args.parent):
        cli.error("Supply functions and kernel together, plus parent for validation")
    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        tables(args, dict(pool.map(lambda spec: collect(args, spec), panels(args.part))))


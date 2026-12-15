"""Bijective changes of representation on the second half of ARC-AGI-1 training.

Use 'prepare' to make private input copies and 'report' to compare paired
receipts. The same scorer reads all inputs. No image or test data are in
the archived tables. Verify the conjugated hashes with --source.
"""
from argparse import ArgumentParser
import csv
from hashlib import sha256
from itertools import product
import json
from pathlib import Path
import runpy

HERE = Path(__file__).resolve().parent
LOAD = runpy.run_path(str(HERE / "arc-evidence.py"))["load"]
ORDER = ("cold", "pullback", "factor", "factor-coupled")
ARMS = tuple(m + suffix for m, suffix in product(ORDER, ("", "-rect")))
TEST = ("cold-rect", "pullback-rect", "factor-coupled-rect")
CHANGES = ("color", "transpose")
VERSION = "arcHoldout"


def change_grid(rows, kind, inverse=False):
    if kind == "transpose":
        return [list(column) for column in zip(*rows, strict=True)]
    assert kind == "color"
    # 3 * 7 = 1 mod 10.
    return [[3*(x-3)%10 if inverse else (7*x+3)%10 for x in row] for row in rows]


def encode(original, kind):
    task = json.loads(original)
    for key in ("train", "test"):
        for row in task[key]:
            for side in ("input", "output"):
                previous = row[side]
                result = change_grid(previous, kind)
                assert change_grid(result, kind, True) == previous
                row[side] = result
    return (json.dumps(task, sort_keys=True, separators=(",", ":"))+"\n").encode()


def fingerprints(source, output=None):
    files = sorted(source.glob("*.json"), key=lambda p:sha256(p.name.encode()).digest())
    assert len(files) == 400
    if output:
        for kind in CHANGES:
            (output / kind).mkdir(parents=True)
    receipts = []
    for i, file in enumerate(files):
        reserve = i>=200
        data = file.read_bytes()
        item = dict(file=file.name, split="reserve" if reserve else "develop", original=sha256(data).hexdigest())
        for kind in CHANGES:
            # Retain all filenames for the split. Only the second half
            # runs under a change of coordinates.
            value = encode(data, kind) if reserve else data
            item[kind] = sha256(value).hexdigest()
            if output:
                (output / kind / file.name).write_bytes(value)
        receipts.append(item)
    return receipts


def save(file, rows):
    with file.open("w") as out:
        w = csv.DictWriter(out, fieldnames=rows[0].keys(), delimiter="\t", lineterminator="\n")
        w.writeheader()
        w.writerows(rows)


def compare(old, current, **case):
    keys = sorted(old)
    assert keys == sorted(current)
    def verdict(x, y):
        return {i for i in keys if x[i]["verdict"] == y}
    hits, prior = verdict(current,"sound"), verdict(old,"sound")
    errors, was = verdict(current,"impostor"), verdict(old,"impostor")
    unknown = [r for r in current.values() if r["status"]=="underdetermined"]
    def total(x, f="charged", panel=keys):
        return sum(int(x[k][f]) for k in panel)
    return dict(**case, n=len(keys), before=len(prior), before_wrong=len(was),
                right=len(hits), wrong=len(errors), common=len(prior&hits),
                gains=len(hits-prior), losses=len(prior-hits), new_wrong=len(errors-was), fixed=len(was-errors),
                ambiguous=len(unknown), withheld_matches=sum(r["matches"]==r["tests"] for r in unknown),
                search=total(current,"search"), judge=total(current,"judge"), route=total(current,"coordinate"),
                charged=total(current), saved=total(old)-total(current),
                common_ref=total(old,panel=prior&hits), common_new=total(current,panel=prior&hits),
                gained=",".join(sorted(hits-prior)), lost=",".join(sorted(prior-hits)),
                new_errors=",".join(sorted(errors-was)))


def load_all(directory, hashes):
    results = {}
    for split in ("develop", "reserve"):
        for change in (("original",) if split=="develop" else ("original", *CHANGES)):
            source = {r["file"]:r[change] for r in hashes if r["split"]==split}
            assert len(source) == 200
            for arm in ARMS if change=="original" else TEST:
                prefix = VERSION if change=="original" else change
                manifest, rows = LOAD(directory / f"{prefix}-{arm}-{split}", VERSION)
                assert manifest["source"] == source and manifest["arm"] == arm
                assert manifest["split"] == split and manifest["budget"] == 20_000_000
                by_id = {r["file"]:r for r in rows}
                assert set(source) == by_id.keys() and len(rows)==200
                results[split,change,arm]=by_id
    return results

def report(o):
    with (o.folder / "files.tsv").open() as f:
        hashes = list(csv.DictReader(f,delimiter="\t"))
    if o.source:
        assert hashes == fingerprints(o.source)
    assert len(hashes)==400 and len({r["file"] for r in hashes})==400
    order = sorted(hashes, key=lambda r:sha256(r["file"].encode()).digest())
    assert hashes == order and all(r["split"]==("reserve" if i>=200 else "develop")
                                   for i,r in enumerate(hashes))
    table = load_all(o.folder, hashes)
    pairs, stability = [], []
    for (split, transform, arm), decisions in table.items():
        target = dict(split=split, version=transform, arm=arm)
        if transform != "original":
            pairs.append(compare(table[split,"original",arm], decisions, **target, base="original"))
            pairs.append(compare(table[split,transform,"cold-rect"], decisions, **target, base="cold-rect"))
        else:
            for ref in ARMS:
                if ref != arm:
                    pairs.append(compare(table[split,"original",ref], decisions, **target, base=ref))
    for arm in TEST:
        source = table["reserve","original",arm]
        for file,row in source.items():
            matches = {k:table["reserve",k,arm][file] for k in CHANGES}
            assert all(r["tests"]==row["tests"] for r in matches.values())
            results = dict(original=row["verdict"], **{k:r["verdict"] for k,r in matches.items()})
            stability.append(dict(arm=arm, file=file, route=row["winner"], **results,
                always=int(all(v=="sound" for v in results.values())),
                ever=int("sound" in results.values()), ever_wrong=int("impostor" in results.values())))
    o.out.mkdir(exist_ok=True,parents=True)
    save(o.out / "comparisons.tsv", pairs)
    save(o.out / "stability.tsv", stability)
    # A cheap wrong answer can look like a considerable saving. Break out
    # each transition, including withheld fits and budgets at the ceiling.
    costs = []
    for part in ("develop", "reserve"):
        base, current = [table[part, "original", a] for a in ("cold-rect","factor-coupled-rect")]
        groups = {}
        for k, old in base.items():
            groups.setdefault((old["verdict"], current[k]["verdict"]), []).append(k)
        for (x,y), ids in sorted(groups.items()):
            out = dict(split=part,before=x,after=y,n=len(ids))
            for name, rows in (("base",base),("current",current)):
                out[name] = sum(int(rows[k]["charged"]) for k in ids)
                out[name+"_capped"] = sum(int(rows[k]["search"]) == 20_000_000 for k in ids)
            costs.append(dict(out,saved=out["base"]-out["current"]))
    save(o.out / "cost.tsv", costs)


if __name__=="__main__":
    cli = ArgumentParser(description=__doc__)
    commands = cli.add_subparsers(dest="mode", required=True)
    make = commands.add_parser("prepare")
    make.add_argument("source", type=Path)
    make.add_argument("dest", type=Path)
    p = commands.add_parser("report")
    p.add_argument("folder", type=Path)
    p.add_argument("out", type=Path)
    p.add_argument("--source", type=Path)
    opt = cli.parse_args()
    if opt.mode=="prepare":
        save(opt.dest / "files.tsv", fingerprints(opt.source, opt.dest))
    else:
        report(opt)

"""Compare each change on the same calls, including cross-version controls."""
from argparse import ArgumentParser
from collections import Counter, defaultdict
from pathlib import Path
import csv
import json
import lzma
import runpy

P = Path(__file__).resolve().parent
ops = runpy.run_path(str(P / "responses.py"))


def read(root, tag):
    modes = defaultdict(dict)
    with lzma.open(root / tag / "probes.tsv.xz", "rt") as f:
        for r in csv.DictReader(f, delimiter="\t"):
            key = r["state"], int(r["id"].split("-")[1])
            branch = modes[r["mode"]]
            assert key not in branch
            branch[key] = r
    assert all(len(d) == 1536 for d in modes.values())
    return modes


def replicate(before, after):
    assert before.keys() == after.keys()
    for key in before:
        diff = [k for k in before[key] if k != "us" and before[key][k] != after[key][k]]
        if diff:
            raise ValueError((key, diff, before[key], after[key]))


def merged(target, extra):
    shared = set(extra) & set(target)
    assert shared
    for mode in shared:
        replicate(target[mode], extra[mode])
    target.update(extra)


def main(args):
    meta = json.loads(args.tasks.with_suffix(".json").read_text())
    parts = defaultdict(list)
    modes = read(args.source, "rfresh")
    merged(modes, read(args.source, "frames"))
    if not args.frames_only:
        merged(modes, read(args.source, "subcalls"))
    for who, i in sorted(modes["direct"]):
        info = meta[i]
        kind = ("shuffled-" if info["group"] == "shuffled" else "") + str(info["kind"])
        for group in ("all", who, info["group"], kind):
            parts[group].append((who, i))
    totals, changes = [], []
    baseline = ["direct", "site", "both"]
    if args.extra:
        baseline.append("augment")
        for tag in args.extra:
            source = read(args.source, tag)
            assert list(source) == ["augment"] and tag not in modes
            modes[tag] = source["augment"]
    for mode, by_key in modes.items():
        if mode in {"scope", "existing", "full"}:
            continue
        for ref in baseline:
            for group, panel in parts.items():
                prior = [modes[ref][k] for k in panel]
                rows = [by_key[k] for k in panel]
                uses = Counter(k[1] for k, r in zip(panel, rows) if ops["right"](r))
                row = dict(mode=mode, ref=ref, group=group, n=len(rows), unique=len(uses),
                           every=sum(n == len(ops["KEYS"]) for n in uses.values()))
                for k in ("reuse", "permuted", "empty", "calls", "bodies", "replayed"):
                    row[k] = 0
                totals.append(ops["compare"](rows, prior, row))
                if group == "all" and mode != ref:
                    for key, a, b in zip(panel, rows, prior, strict=True):
                        if a["truth"] != b["truth"]:
                            changes.append(dict(mode=mode, ref=ref, state=key[0], id=key[1],
                                                recipe=meta[key[1]]["recipe"], before=b["truth"], after=a["truth"],
                                                earlier=b["program"], later=a["program"]))
    args.out.mkdir(exist_ok=True, parents=True)
    for fname, contents in (("effect.tsv", totals), ("changes.tsv", changes)):
        ops["table"](args.out / fname, contents)
        if args.compare:
            assert (args.compare / fname).read_bytes() == (args.out / fname).read_bytes()
    print("Identical controls except CPU. Changes by mode, relative to the direct and full-site controls:")
    for r in totals:
        if r["group"] == "all":
            print(*(r[k] for k in ("mode", "ref", "right", "wrong", "gained", "lost", "new_wrong", "fixed",
                                   "common_before", "common_after", "total")))


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("source", type=Path)
    cli.add_argument("tasks", type=Path)
    cli.add_argument("out", type=Path)
    cli.add_argument("--frames-only", action="store_true")
    cli.add_argument("--extra", nargs="+", help="Further variants of augment, one folder for each.")
    cli.add_argument("--compare", type=Path)
    main(cli.parse_args())

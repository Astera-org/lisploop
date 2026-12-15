"""Separate version changes and the effect of still-meaningful old guard annotations."""
import argparse
from collections import Counter
from pathlib import Path
import runpy

lib = runpy.run_path(str(Path(__file__).with_name("service-report.py")))
read, write = lib["read"], lib["write"]
TARGETS = ("b2919", "t2919")
RENAME = dict(task="id", verdict="truth", status="review", search="cells", verification="verify",
              winner="winner", program="program", judge="judge")
RENAME["wake-banks"] = "wake"


def probes(folder):
    all_rows, receipt = [], []
    for key, n in zip(TARGETS, (8, 11), strict=True):
        p = folder / (key + "-10")
        assert p.with_suffix(".old").read_bytes() == p.with_suffix(".new").read_bytes()
        rows = read(p.with_suffix(".new"))
        by_task = Counter(r["id"] for r in rows)
        assert len(rows) == 480*n == len({(r["id"], r["entry"]) for r in rows})
        assert len(by_task) == 480 and set(by_task.values()) == {n}
        assert all(r["active"] == "1" and (r["value"] == r["admitted"] or
                   (r["eligible"] == "0" and r["admitted"] == "t")) for r in rows)
        for k in ("oldlog", "newlog"):
            msg = p.with_suffix("." + k).read_text()
            assert msg.startswith(key + "-10 " + str(n) + " annotations.")
            receipt.append(dict(state=key, kernel=k[:-3], entries=n, rows=len(rows),
                                eligible=len({r["entry"] for r in rows if r["eligible"] == "1"}),
                                rejections=sum(r["admitted"] == "nil" for r in rows),
                                restore_and_check=int(msg.split()[3])))
        all_rows.extend(rows)
    return all_rows, receipt


def legacy(folder, key, hour):
    rows = read(folder / key / "score" / ("h" + hour) / "full/tasks.tsv")
    return {r["task"]: {new:r[old] for old,new in RENAME.items()} for r in rows}


def pooled_receipts(args, updated):
    # This intermediate freeze uses a single allowance per argument table
    # and records the first three observation counters only.
    methods = ("deployed", "serving", "augment")
    partial = ("reuse", "permuted", "empty", "calls", "bodies", "replayed")
    source = dict(updated)
    against, selected = [], []
    for (s, h, mode), original in updated.items():
        if mode not in methods:
            continue
        name = s + "-" + h
        p = args.pooled / (name + "-" + mode + ".tsv")
        assert not p.with_suffix(".err").read_bytes()
        rows = read(p)
        by_id = {r["id"]: r for r in rows}
        assert len(rows) == 480 and by_id.keys() == original.keys()
        for i, r in by_id.items():
            assert r["state"] == name and r["mode"] == mode
            assert r["truth"] in ("miss", "checked", "wrong")
            assert r["review"] != "unverified" and (r["review"] == "solved") == (r["truth"] != "miss")
            assert 0 <= int(r["route"]) <= int(r["cells"]) <= 5000000
            assert r["program"] != "nil" or r["truth"] == "miss"
            assert all(int(r[k]) == 0 for k in partial)
            if mode == "deployed":
                assert all(original[i][k] == v for k, v in r.items() if k != "us"), (s, h, i)
        source[s, h, mode] = by_id
        selected.extend(rows)
        against.append(lib["summarize"](by_id, original, dict(state=s, hour=h, mode=mode)))
    _, summary, setup = lib["calculate"](source, args.tasks)

    def reported(rows):
        return [{k:v for k,v in r.items() if k not in partial} for r in rows if r["mode"] in methods]

    write(args.out / "pooled-cases.tsv.xz", reported(selected))
    write(args.out / "pooled.tsv", reported(summary))
    write(args.out / "allowance.tsv", reported(against))
    write(args.out / "pooled-setup.tsv", reported(setup))


def evaluate(args):
    rows, receipts = probes(args.features)
    args.out.mkdir(exist_ok=True, parents=True)
    write(args.out / "features.tsv.xz", rows)
    write(args.out / "annotation-check.tsv", receipts)
    if not args.copies:
        return
    normal, _ = lib["inputs"](argparse.Namespace(raw=args.raw, results=args.results, partial=False))
    updated = dict(normal)
    rescored, contrasts, changed = [], [], []
    for k in TARGETS:
        for method in ("deployed", "serving"):
            path = args.copies / (k + "-10-" + method + ".tsv")
            assert not path.with_suffix(".err").read_bytes()
            d = read(path)
            tag = k, "10", method
            assert len(d) == 480 and all(r["state"] == k+"-10" and r["mode"] == method for r in d)
            updated[tag] = {r["id"]:r for r in d}
            assert updated[tag].keys() == normal[tag].keys()
            rescored.extend(d)
    for s in lib["keys"]:
        for h in lib["hours"]:
            key = s, h, "deployed"
            before = legacy(args.states, s, h)
            for label, answers in (("unchanged",normal[key]), ("eligible",updated[key])):
                assert len(before) == 480 and before.keys() == answers.keys()
                summary = lib["summarize"](answers, before, dict(state=s, hour=h, guards=label))
                for field in RENAME.values():
                    summary["different_"+field] = sum(r[field]!=answers[i][field] for i,r in before.items())
                contrasts.append(summary)
                for i,r in before.items():
                    q = answers[i]
                    if q["program"] != r["program"] or q["truth"] != r["truth"]:
                        changed.append(dict(state=s, hour=h, guards=label, task=i, prior=r["truth"],
                                            current=q["truth"], old_route=r["winner"], new_route=q["winner"],
                                            old_cells=r["cells"], current_cells=q["cells"],
                                            original=r["program"], now=q["program"]))
    _, cases, _ = lib["calculate"](updated, args.tasks)
    for name, data in (("copies.tsv.xz",rescored), ("earlier.tsv",contrasts),
                       ("changes.tsv",changed), ("with-guards.tsv",cases)):
        write(args.out / name, data)
    files = ["features.tsv.xz", "annotation-check.tsv", "copies.tsv.xz",
             "earlier.tsv", "changes.tsv", "with-guards.tsv"]
    if args.pooled:
        pooled_receipts(args, updated)
        files += ["pooled-cases.tsv.xz", "pooled.tsv", "allowance.tsv", "pooled-setup.tsv"]
    if args.compare:
        for name in files:
            def stable(d):
                return [{k:v for k,v in r.items() if k != "us"} for r in read(d/name)]
            assert stable(args.out)==stable(args.compare), name


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    for field in ("features","out"):
        cli.add_argument(field, type=Path)
    for field in ("copies", "raw", "states", "results", "tasks", "compare", "pooled"):
        cli.add_argument("--"+field, type=Path)
    evaluate(cli.parse_args())

"""Reproduce the nested-support studies, verify their costs and replay all submitted programs."""
import argparse
from collections import Counter, defaultdict
from concurrent.futures import ThreadPoolExecutor
import csv
import io
from pathlib import Path
import subprocess
import tarfile

HERE = Path(__file__).resolve().parent
ORIGINAL = {
    "tree1": "none one fresh reuse",
    "tree2": "bank balance purity balanced-fresh",
    "tree3": "early-bank early-balance early-purity early-hybrid hybrid",
    "tree4": "early-bank early-balance early-purity early-hybrid",
    "tree5": "early-key key",
    "tree6a": "index-only limited unindexed limited-fresh",
    "treeLimit": "wide more both",
    "tree7": "limited wide viable extended raw-viable",
    "tree8": "transpose narrow many transpose-fresh",
    "tree9": "unit unit-sides weighted weighted-sides weighted-wide",
    "treeNew": "none one wide unit weighted weighted-sides unit-sides transpose limited-fresh early-bank unindexed",
}
MARKS = {
    "tree10": "association early-bank",
    "treeCap": "small medium large",
    "tree11a": "naive-medium small medium full side-small side-medium side",
    "tree12": "side-loose-medium loose-medium medium side-medium side-small side small",
}
TRANSFER = {"tree13": "medium small", "panel13": "none one medium small"}
PRICING = {
    "tree14": "plain repeated prefix-plain prefix index-plain index all-plain all",
    "tree15": "medium small",
    "panel15": "medium small",
}
SERIES = {"original": ORIGINAL, "marks": MARKS, "transfer": TRANSFER, "pricing": PRICING}
PANELS = {"panel13", "panel15"}
LATER = MARKS.keys() | TRANSFER.keys() | PRICING.keys()
VERSIONS = {"treeNew": "tree9", "treeLimit": "tree6a", "treeCap": "tree10", "panel13": "tree13", "panel15": "tree15"}
COSTS = "work paid judge cpu_us dependency cut support repeated index conflicts guard_bank priority branches tested packing".split()


def cases():
    for study, names in STUDIES.items():
        depths = {"tree7": [2, 3], "treeLimit": [3], "treeNew": [2, 3]}.get(study, [1, 2, 3])
        encodings = ("given", "comparison")
        if study == "treeNew" or study in LATER:
            depths = [2, 3]
            modes = ("uneven", "echo", "length") if study in PANELS else ("shared", "chain", "local")
            encodings = [form+"-"+code for form in modes for code in ("flag", "pair")]
        for mode in encodings:
            for d in depths:
                for arm in names.split():
                    yield f"{study}-{mode}-{d}-{arm}.tsv", study, mode, d, arm


def seeds(study):
    if study in PANELS:
        return range(601, 617)
    return range(31, 43) if study == "treeNew" or study in LATER else range(8)


def launch(item, path, work):
    name, study, mode, depth, arm = item
    program = "tree-transfer.lisp" if study == "treeNew" else "trees.lisp"
    if study in LATER:
        program = "tree-panel.lisp" if study in PANELS else "tree-search.lisp"
    if study == "tree14":
        program = "tree-quote.lisp"
    runs = seeds(study)
    with (path / name).open("x") as out, (path / name).with_suffix(".log").open("x") as log:
        subprocess.run(["sbcl", "--dynamic-space-size", "5000", "--script", HERE / program,
                        mode, str(depth), arm, str(runs.start), str(len(runs))],
                       cwd=work / VERSIONS.get(study, study) / "v2", stdout=out, stderr=log, check=True)


def pack(path, destination):
    with tarfile.open(destination, "w:xz") as bundle:
        for name, *_ in cases():
            file = path / name
            assert not file.with_suffix(".log").read_bytes()
            item = tarfile.TarInfo(name)
            item.size = file.stat().st_size
            with file.open("rb") as f:
                bundle.addfile(item, f)


def load(file):
    ans = {}
    with tarfile.open(file) as bundle:
        assert bundle.getnames() == [x[0] for x in cases()]
        for name, stage, code, depth, arm in cases():
            f = io.TextIOWrapper(bundle.extractfile(name))
            rows = [{k.lower(): v for k, v in r.items()} for r in csv.DictReader(f, delimiter="\t")]
            assert [int(r["seed"]) for r in rows] == list(seeds(stage))
            for r in rows:
                assert int(r["depth"]) == depth and r["arm"].lower() == arm and r["encoding"].lower() == code
                limit = 20_000_000 if stage == "treeLimit" and arm in ("more", "both") else 5_000_000
                assert 0 < int(r["work"]) <= min(limit, int(r["paid"]))
                assert (r["status"] == "SOLVED") == (r["verdict"] != "MISS") == (r["program"] != "NIL")
                assert (r["program"] == "NIL") == (r["judge"] == "0")
                assert int(r["path"]) <= 3
                assert r["verdict"] in ("CHECKED", "WRONG", "MISS")
                if r["verdict"] != "MISS":
                    assert r["winner"] == "PARTITION" or (stage in PANELS and r["winner"] != "NIL")
                assert int(r.get("repeated", "0")) == 0 or arm not in ("fresh", "limited-fresh", "transpose-fresh")
                # Extra diagnostics were added during development. Keep an
                # unrecorded cost distinct from a measured zero.
                required = {"tree1": 10, "tree2": 10, "tree3": 10, "tree4": 12, "tree5": 12,
                            "tree6a": 12, "treeLimit": 12, "tree7": 13, "tree8": 14}.get(stage, 15)
                assert all(int(r[col]) >= 0 for col in COSTS[:required])
            ans[stage, code, depth, arm] = rows
    return ans


def solved(r):
    return int(r["verdict"] == "CHECKED")


def compare(actual, expected):
    assert set(actual) == set(expected)
    for k in actual:
        for x, y in zip(actual[k], expected[k], strict=True):
            for field in y:
                if field != "cpu_us":
                    assert x[field] == y[field], (k, x["seed"], field, x[field], y[field])


def reports(groups):
    detail, totals, pairs = (io.StringIO() for _ in range(3))
    file, all_file, changes = (csv.writer(out, delimiter="\t", lineterminator="\n")
                               for out in (detail, totals, pairs))
    stats = ["n", "checked", "wrong", "unaccepted", "max_path", *COSTS]
    file.writerow(["stage", "code", "depth", "arm", *stats])
    all_file.writerow(["stage", "arm", *stats])
    changes.writerow("stage base arm gain loss both before after gained lost wrong".split())
    combined, by_task = defaultdict(list), defaultdict(dict)

    def counts(rows):
        return [len(rows), sum(map(solved, rows)), sum(x["verdict"] == "WRONG" for x in rows),
                sum(x["winner"] != "NIL" and x["program"] == "NIL" for x in rows),
                max(int(x["path"]) for x in rows), *(sum(int(x[k]) for x in rows) if k in rows[0] else "" for k in COSTS)]

    for (study, code, depth, arm), rows in groups.items():
        file.writerow([study, code, depth, arm, *counts(rows)])
        combined[study, arm].extend(rows)
        for r in rows:
            key = f"{code}-{depth}-{r['seed']}"
            by_task[study, arm][key] = r
    for (study, arm), rows in combined.items():
        all_file.writerow([study, arm, *counts(rows)])
        a = by_task[study, arm]
        for before in STUDIES[study].split():
            if before == arm:
                continue
            b = by_task[study, before]
            assert set(a) == set(b) and all((a[k]["columns"], a[k]["rows"]) == (b[k]["columns"], b[k]["rows"])
                                             for k in a)
            gain = [k for k in a if solved(a[k]) > solved(b[k])]
            loss = [k for k in a if solved(a[k]) < solved(b[k])]
            same = [k for k in a if solved(a[k]) and solved(b[k])]
            sums = [sum(int(table[k]["work"]) for k in same) for table in (b, a)]
            errors = [k for k in a if a[k]["verdict"] == "WRONG"]
            changes.writerow([study, before, arm, len(gain), len(loss), len(same), *sums,
                              ",".join(gain), ",".join(loss), ",".join(errors)])
    return {"detail": detail.getvalue(), "totals": totals.getvalue(), "pairs": pairs.getvalue()}


def replay(groups, tree):
    by_task = Counter()
    for (_, code, depth, _), rows in groups.items():
        for row in rows:
            if row["verdict"] != "MISS":
                by_task[depth, row["seed"], code, *[row[k] for k in
                        ("rows", "columns", "program", "verdict", "judge", "size", "path")]] += 1
    text = "".join(f"({d} {i} :{code} {count} {n} {cols} {tm} :{ok} {judge} {cost} {height})\n"
                   for (d, i, code, n, cols, tm, ok, judge, cost, height), count in by_task.items())
    result = subprocess.run(["sbcl", "--script", HERE / "tree-replay.lisp"], cwd=tree / "v2",
                            input=text, text=True, stdout=subprocess.PIPE, check=True)
    return result.stdout


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder", type=Path)
    start = cli.add_mutually_exclusive_group()
    start.add_argument("--work", type=Path, help="Parent of restored trees, runs all stages")
    start.add_argument("--pack", type=Path, help="Folder with completed raw tables")
    start.add_argument("--tables-only", action="store_true")
    cli.add_argument("--replay", type=Path, help="Directory of a restored tree for a replay without search")
    cli.add_argument("--jobs", type=int, default=4)
    cli.add_argument("--compare", type=Path)
    cli.add_argument("--series", choices=SERIES, default="original")
    args = cli.parse_args()
    STUDIES = SERIES[args.series]
    folder = args.folder.resolve()
    path = folder / "decisions.tar.xz"
    if args.work:
        raw = folder / "raw"
        raw.mkdir(parents=True)
        with ThreadPoolExecutor(max_workers=args.jobs) as pool:
            tasks = [pool.submit(launch, item, raw, args.work.resolve()) for item in cases()]
            for job in tasks:
                job.result()
        args.pack = raw
        args.replay = args.work / {"original": "tree9", "marks": "tree12", "transfer": "tree13", "pricing": "tree15"}[args.series]
    if args.pack:
        folder.mkdir(exist_ok=True, parents=True)
        pack(args.pack, path)
    groups = load(path)
    if args.compare:
        compare(groups, load(args.compare / path.name))
        print("Search results reproduced, excluding CPU time")
    texts = {k+".tsv": v for k, v in reports(groups).items()}
    if args.replay:
        texts["replay.txt"] = replay(groups, args.replay.resolve())
    for file, data in texts.items():
        if args.tables_only:
            assert (folder / file).read_text() == data
            print("Verified", file)
        else:
            (folder / file).write_text(data)

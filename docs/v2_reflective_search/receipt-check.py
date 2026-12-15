"""Replay submissions from receipt.py and tabulate fresh wider checks by depth."""
import argparse
import csv
import io
import json
from pathlib import Path
import runpy
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
LAB = runpy.run_path(str(HERE / "receipt.py"))


def submissions(folder, seed):
    models = LAB["LAB"]["RECORD"]("(:sets " + (folder / f"receipt-{seed}-prepared.sexp").read_text() + ")")
    sets = {k[1:]: names for k, *names in models[":sets"]}
    for arm in LAB["ARMS"]:
        for r in LAB["run"](folder, seed, arm)[0]:
            if r["phase"] == "test" and r["program"] != "nil":
                yield arm, r, " ".join(sets[arm])


def launch(source, target, tree, seed):
    with tempfile.TemporaryDirectory() as work:
        path = Path(work) / "answers.sexp"
        with path.open("w") as out:
            for arm, r, scope in submissions(source, seed):
                print(f"(:{arm} {r['id']} :{r['status']} ({scope}) {r['program']})", file=out)
        with (target / f"wide-{seed}.tsv").open("x") as judge:
            subprocess.run(["sbcl", "--dynamic-space-size", "6000", "--script", HERE / "receipt-check.lisp",
                            str(seed), "judge", path], check=True, stdout=judge, cwd=tree / "v2")


def report(source, folder):
    buf = io.StringIO()
    out = csv.writer(buf, delimiter="\t", lineterminator="\n")
    out.writerow("seed arm depth tasks accepted checked wrong extra_loss wide_only both failed_either cost".split())
    for seed in LAB["ORDERS"]:
        data = LAB["LAB"]["READ"](folder / f"wide-{seed}.tsv")
        for (arm, r, _), w in zip(submissions(source, seed), data, strict=True):
            assert w["arm"] == arm and all(r[k] == w[k] for k in ("id", "status"))
            assert w["judging"] == r["judge"] and w["wide"] in ("checked", "wrong")
        for arm in LAB["ARMS"]:
            for depth in ("all", 2, 3, 4, 5, 6):
                nums = {i for i in range(1536, 2000) if depth == "all" or i % 5 + 2 == depth}
                part = [r for r in data if r["arm"] == arm and int(r["id"]) in nums]
                sound = sum(r["status"] == "checked" for r in part)
                both = sum(r["status"] == r["wide"] == "checked" for r in part)
                wide = sum(r["wide"] == "checked" for r in part)
                out.writerow([seed, arm, depth, len(nums), len(part), sound, len(part)-sound,
                              sound-both, wide-both, both, len(part)-both, sum(int(r["cost"]) for r in part)])
    return buf.getvalue()


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder", type=Path)
    cli.add_argument("--source", type=Path, default=HERE / "results/receipt")
    cli.add_argument("--tree", type=Path)
    cli.add_argument("--tables-only", action="store_true")
    opt = cli.parse_args()
    if opt.tree and not opt.tables_only:
        opt.folder.mkdir(exist_ok=True, parents=True)
        index = json.loads((opt.tree / "v2/gates/results/tasks/x5/index.json").read_text())
        assert all(index[f"stream-{i:05d}"]["depth"] == i % 5 + 2 for i in range(1536, 2000))
        for seed in LAB["ORDERS"]:
            launch(opt.source, opt.folder, opt.tree.resolve(), seed)
    table = report(opt.source, opt.folder)
    path = opt.folder / "depth.tsv"
    if opt.tables_only:
        assert path.read_text() == table
        print("Verified", path.name)
    else:
        path.write_text(table)

"""Compare the whole solver on validation and separate shallow tasks."""
import argparse
from collections import Counter
import csv
from pathlib import Path
import runpy
import sys

HERE = Path(__file__).resolve().parent
read = runpy.run_path(str(HERE / "retrieve.py"))["read"]
MODELS = ("b1901", "b2919", "t1901", "t2919")
PANELS = ("select", "serve", "new")
ARMS = ("library", "full", "packed", "packed-full", "both", "roots", "roots-only", "roots-stage",
        "used", "used-only", "used-stage")


def outcomes(folder, model, panel, arm):
    rows = read(folder / f"capacity-{model}-{panel}-{arm}.tsv")
    assert [int(r["id"]) for r in rows] == list(range(384 if panel == "new" else 192))
    groups = Counter(r["panel"] for r in rows)
    assert groups == (dict(new=384) if panel == "new" else dict(modules=64, guards=64, model=24, reserved=40))
    assert all(len({r[k] for r in rows}) == 1 for k in ("index", "normal", "bank"))
    for r in rows:
        assert 0 <= int(r["packed"]) <= int(r["work"]) <= int(r["paid"])
        assert int(r["work"]) <= int(r["budget"]) == (1_000_000 if panel == "select" else 5_000_000)
        assert (r["checked"] in {"1", "-1"}) == (r["status"] == "solved") == (int(r["judge"]) > 0)
        if r["status"] == "solved":
            assert r["program"] != "nil"
        if "full" not in arm:
            assert int(r["wake"]) == 0
    return rows


def compare(base, rows):
    assert all(a["id"] == b["id"] and a["panel"] == b["panel"] for a, b in zip(base, rows, strict=True))
    differences = [int(b["checked"]) - int(a["checked"]) for a, b in zip(base, rows)]
    before = sum(a["checked"] == "1" for a in base)
    after = sum(a["checked"] == "1" for a in rows)
    matched = [(a, b) for a, b in zip(base, rows) if a["checked"] == b["checked"] == "1"]
    count = len(matched)
    changed = sum(a["program"] != b["program"] for a, b in matched)
    shared = sum(int(a["work"]) - int(b["work"]) for a, b in matched)
    saved = sum(int(a["work"]) - int(b["work"]) for a, b in zip(base, rows))
    win = (min(differences) >= 0 and (max(differences) > 0 or (saved > 0 and shared > 0)))
    return [len(base), *(int(rows[0][k]) for k in ("index", "normal", "bank")),
            after, sum(a["checked"] == "-1" for a in rows), after - count, before - count,
            sum(b["checked"] == "-1" and a["checked"] != "-1" for a, b in zip(base, rows)),
            sum(x > 0 for x in differences), sum(x < 0 for x in differences), int(win), changed,
            sum(int(a["work"]) for a, _ in matched), sum(int(b["work"]) for _, b in matched),
            *(sum(int(r[k]) for r in rows) for k in ["work", "paid", "judge", "cpu_us", "wake", "packed"]),
            sum(a["checked"] == "1" and a["winner"] == "witness" for a in rows)]


def sections(panel, rows):
    yield "all", rows
    if panel != "new":
        for which in ["model", "reserved", "modules", "guards"]:
            yield which, [r for r in rows if r["panel"] == which]


def analyze(folder, panels=PANELS):
    for model in MODELS:
        for panel in panels:
            data = {arm: dict(sections(panel, outcomes(folder, model, panel, arm))) for arm in ARMS}
            for baseline in ["full", "library", "packed"]:
                for arm in ARMS:
                    for sample, rows in data[arm].items():
                        yield [model, baseline, panel, sample, arm, *compare(data[baseline][sample], rows)]


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder", type=Path)
    cli.add_argument("--panel", choices=PANELS)
    o = cli.parse_args()
    out = csv.writer(sys.stdout, delimiter="\t", lineterminator="\n")
    out.writerow("model base panel sample arm n index general bank checked wrong gain loss new_wrong up down "
                 "dominates changed prior_both both work paid judge cpu_us wake packed winners".split())
    out.writerows(analyze(o.folder, (o.panel,) if o.panel else PANELS))

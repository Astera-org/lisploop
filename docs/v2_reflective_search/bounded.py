"""Check bounded type reachability against exhaustive and paired data."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from collections import defaultdict
from pathlib import Path
import runpy
import subprocess

ROOT = Path(__file__).resolve().parent
ch = runpy.run_path(str(ROOT / "choice.py"))
STATES = [s[:-3] for s in ch["STATES"]]


def run(args, name):
    driver = "bounded-reference.lisp" if name == "reference" else "bounded.lisp"
    extra = [] if name == "reference" else [args.initial.resolve() / name / "h01.sexp"]
    with (args.inputs / (name + ".tsv")).open("x") as out:
        subprocess.run(["sbcl", "--dynamic-space-size", "6500", "--script", ROOT / driver, *extra],
                       cwd=args.run, stdout=out, check=True)


def report(args):
    groups = defaultdict(dict)
    trials, comparisons = [], []
    for state in STATES:
        for r in ch["table"](args.inputs / (state + ".tsv")):
            trials.append(dict(state=state, **r))
            assert r["status"] in ("miss", "fit", "cutoff") and 0 <= int(r["search"]) <= int(r["cap"])
            assert (r["status"] == "fit") == (r["verdict"] != "miss")
            for source in (state, "all"):
                g = groups[source, r["scope"], r["size"], r["policy"]]
                k = state, r["task"]
                assert k not in g
                g[k] = r
    assert len(trials) == 9216 and len(groups) == 60
    for (label, pool, size, mode), data in sorted(groups.items()):
        ref = groups[label, pool, size, "off"]
        assert data.keys() == ref.keys() and len(data) == (768 if label == "all" else 192)
        complete = [i for i in ref if "cutoff" not in (ref[i]["status"], data[i]["status"])]
        for i in complete:
            for field in ("verdict", "status", "program"):
                assert ref[i][field] == data[i][field]
            if size == "2":
                assert ref[i]["candidates"] == data[i]["candidates"]

        def wins(x, y):
            return sum(x[i]["verdict"] == "checked" and y[i]["verdict"] != "checked" for i in ref)

        def total(field):
            return sum(int(r[field]) for r in data.values())

        comparisons.append(dict(state=label, scope=pool, size=size, mode=mode, tasks=len(data),
                                complete=len(complete), checked=sum(x["verdict"] == "checked" for x in data.values()),
                                wrong=sum(x["verdict"] == "wrong" for x in data.values()),
                                gained=wins(data, ref), lost=wins(ref, data),
                                **{k: total(k) for k in ("search", "bounds", "candidates", "classes", "judge", "cpu-us")}))
    args.out.mkdir(parents=True, exist_ok=True)
    text = (args.inputs / "reference.tsv").read_text()
    assert "All covered" in text
    (args.out / "reference.txt").write_text(text)
    if args.compare:
        assert (args.compare / "reference.txt").read_text() == text
    for name, records in (("summary.tsv", comparisons), ("decisions.tsv.xz", trials)):
        ch["ar"]["table"](args.out / name, records)
        if args.compare:
            def strip(folder):
                return [{k: v for k, v in r.items() if k != "cpu-us"} for r in ch["table"](folder / name)]
            assert strip(args.out) == strip(args.compare)
    print(len(trials), "paired trials and", text.strip())


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("inputs", type=Path)
    p.add_argument("out", type=Path)
    p.add_argument("--run", type=Path)
    p.add_argument("--initial", type=Path)
    p.add_argument("--jobs", type=int, default=1)
    p.add_argument("--compare", type=Path)
    a = p.parse_args()
    if a.run:
        a.inputs.mkdir(parents=True)
        with ThreadPoolExecutor(max_workers=a.jobs) as ex:
            jobs = [ex.submit(run, a, k) for k in ["reference", *STATES]]
            for job in jobs:
                job.result()
    report(a)

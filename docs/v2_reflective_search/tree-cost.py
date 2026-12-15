"""Check independent X4 and public runs and explain changed verdicts by replaying their traces."""
import argparse
import csv
import io
from pathlib import Path
import subprocess
import tarfile

HERE = Path(__file__).resolve().parent
ARMS = ["flat", "one", "nested", "wide", "deep"]
COUNTS = {"x4-early": 339, "x4-wake": 339, "public-lf250": 250,
          "public-eclist": 217, "public-sygus": 109, "public-1darc": 900}


def pack(source, output):
    with tarfile.open(output, "x:xz") as archive:
        for arm in ARMS:
            for name in COUNTS:
                archive.add(source / arm / "v2/gates/results" / (name+".txt"), arm+"/"+name+".txt")
            for mode in ("early", "wake", "public"):
                archive.add(source / f"{arm}-{mode}.log", arm+"/"+mode+".log")


def extract(archive, name):
    return archive.extractfile(name).read().decode().splitlines()


def parse(lines, name):
    ans = {}
    x4 = name.startswith("x4")
    for line in lines:
        stats, *fields = line.split(" | ")
        tokens = stats.split()
        key = tokens[0]
        verdict, work, seconds = tokens[3 if x4 else 2:6 if x4 else 5]
        assert key not in ans and len(fields) >= 2
        limit = 20_000_000 if name in ("public-sygus", "public-1darc") else 50_000_000
        assert 0 <= int(work) <= limit and float(seconds) >= 0
        assert verdict in {"sound", "impostor", "unsolved", "underdetermined",
                           "underdetermined-with-a-fit", "rejected-by-fuzzing"}
        ans[key] = (verdict, int(work), fields[1], float(seconds))
    assert len(ans) == COUNTS[name]
    return ans


def load(file):
    data = {}
    with tarfile.open(file) as archive:
        for arm in ARMS:
            for name in COUNTS:
                data[name, arm] = parse(extract(archive, arm+"/"+name+".txt"), name)
            output = extract(archive, arm+"/public.log")
            assert sum(line.startswith("GATE public ") for line in output) == 4
    return data


def summary(data):
    totals, changes = io.StringIO(), io.StringIO()
    report, cases = (csv.writer(doc, delimiter="\t", lineterminator="\n") for doc in (totals, changes))
    report.writerow("suite arm n sound wrong cells seconds gained lost common flat_common arm_common new_wrong".split())
    cases.writerow("suite arm task before now original_work work".split())
    rerun = {}
    for (name, arm), rows in data.items():
        base = data[name, "flat"]
        assert base.keys() == rows.keys()
        old = {k for k in rows if base[k][0] == "sound"}
        good = {k for k in rows if rows[k][0] == "sound"}
        bad = {k for k in rows if rows[k][0] == "impostor"}
        common = old & good
        report.writerow([name, arm, len(rows), len(good), len(bad), sum(r[1] for r in rows.values()),
                         round(sum(r[3] for r in rows.values()), 3), len(good-old), len(old-good),
                         len(common), sum(base[k][1] for k in common), sum(rows[k][1] for k in common),
                         sum(base[k][0] != "impostor" for k in bad)])
        for key in rows:
            x, y = base[key], rows[key]
            if x[0] != y[0]:
                cases.writerow([name, arm, key, x[0], y[0], x[1], y[1]])
                if name != "x4-wake":
                    rerun.setdefault(name, set()).add(key)
    return {"costs.tsv": totals.getvalue(), "changes.tsv": changes.getvalue()}, rerun


def explain(data, requests, tree):
    traces = {}
    for name, keys in requests.items():
        mode = "x4" if name == "x4-early" else name.removeprefix("public-")
        output = subprocess.check_output(["sbcl", "--dynamic-space-size", "8000", "--script",
                                          HERE / "tree-trace.lisp", mode, *sorted(keys)],
                                         cwd=tree / "v2", text=True)
        seen = set()
        for row in csv.DictReader(io.StringIO(output), delimiter="\t"):
            key, arm = row["task"], row["arm"]
            expected = data[name, arm][key]
            assert int(row["cells"]) == expected[1], (name, key, arm, row["cells"], expected[1])
            assert row["answer"] == (expected[2] or "nil"), (name, key, row["answer"], expected)
            seen.add((key, arm))
        assert seen == {(key, arm) for key in keys for arm in ARMS}
        traces["trace-"+mode+".tsv"] = output
    return traces


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    parser.add_argument("--pack", type=Path)
    parser.add_argument("--trace", type=Path, help="Restored tree13")
    parser.add_argument("--compare", type=Path)
    parser.add_argument("--trace-prior", type=Path, help="Include all cases changed in these earlier gates")
    parser.add_argument("--tables-only", action="store_true")
    args = parser.parse_args()
    file = args.out / "gates.tar.xz"
    if args.pack:
        args.out.mkdir(parents=True, exist_ok=True)
        pack(args.pack, file)
    data = load(file)
    if args.compare:
        original = load(args.compare / file.name)
        for k in data:
            assert data[k].keys() == original[k].keys()
            for key in data[k]:
                assert data[k][key][:3] == original[k][key][:3], (k, key)
    tables, requests = summary(data)
    if args.trace:
        if args.trace_prior:
            _, more = summary(load(args.trace_prior / file.name))
            for name, keys in more.items():
                requests.setdefault(name, set()).update(keys)
        tables.update(explain(data, requests, args.trace))
    for name, text in tables.items():
        if args.tables_only:
            assert text == (args.out / name).read_text(), name
            print("Checked", name)
        else:
            (args.out / name).write_text(text)

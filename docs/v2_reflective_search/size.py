"""Compare the whole kernel to the audited revision using measure_complexity.sh's definition."""
import argparse
import csv
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

BEFORE = "2e896cdcfb2ad718bc82706ee92599b8cdb196c4"
ROOT = Path(__file__).resolve().parents[2]


def execute(*cmd):
    return subprocess.check_output(cmd, cwd=ROOT)


def point(c):
    return (c["cognitive"] + c["cyclomatic"]) / 2


def measure(folder):
    result = json.loads(execute("cccc", *sorted(folder.glob("*.lisp"))))
    stats = result["summary"]
    assert stats["parse_error_count"] == 0
    # File-level counts can include top-level expressions excluded
    # from the function summary used by measure_complexity.sh.
    files = {}
    for f in result["files"]:
        p = Path(f["path"])
        stats_p = json.loads(execute("cccc", p))["summary"]
        files[p.stem] = {k:stats_p[k]["sum"] for k in ("cognitive", "cyclomatic")}
    total = (stats["cognitive"]["sum"] + stats["cyclomatic"]["sum"]) / 2
    assert sum(point(f) for f in files.values()) == total
    return files, dict(files=len(files), functions=stats["function_count"], mean=total,
                       max=max(stats[k]["max"] for k in ("cyclomatic", "cognitive")))


def main(dest):
    with TemporaryDirectory() as work:
        names = execute("git", "ls-tree", "--name-only", BEFORE + ":v2").decode().splitlines()
        for name in names:
            if name.endswith(".lisp"):
                (Path(work) / name).write_bytes(execute("git", "show", BEFORE + ":v2/" + name))
        a, old = measure(Path(work))
    b, new = measure(ROOT / "v2")
    print(execute("cccc", "--version").decode().strip())
    print("baseline", old)
    print("working", new)
    dest.mkdir(exist_ok=True, parents=True)
    rows = []
    for k in sorted(a.keys() | b.keys()):
        left = point(a[k]) if k in a else 0
        right = point(b[k]) if k in b else 0
        rows.append(dict(source=k + ".lisp", before=left, after=right, difference=right-left))
    with (dest / "complexity.tsv").open("w") as f:
        w = csv.DictWriter(f, rows[0].keys(), delimiter="\t", lineterminator="\n")
        w.writeheader()
        w.writerows(rows)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("out", type=Path)
    main(p.parse_args().out)

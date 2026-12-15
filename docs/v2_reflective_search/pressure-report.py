"""Check the tails against the independently resumed learner and compare heap costs."""
import argparse
import csv
import json
from pathlib import Path
import re
import runpy

HERE = Path(__file__).resolve().parent
stable = runpy.run_path(str(HERE / "check_resume.py"))["TIMES"]
END = 6762
MODES = ("12000", "36000", "12000h6", "original", "collect")


def measure(rows):
    # The regular learner reports usage only after its own collector.
    for line in rows:
        step = int(re.match(rb"\(:step (\d+)", line)[1])
        delta, live = map(int, re.search(rb":allocated (\d+) :dynamic (\d+)\)$", line).groups())
        yield step, live, live, delta, 0, 0


def summarize(mode, ref, dest, prefix):
    offset = END - 1 if mode.isdecimal() else 6655
    paired = mode in ("original", "collect")
    heap = 36000 if mode == "36000" else 12000
    directory = dest / mode
    if prefix:
        source = Path(prefix + mode)
        directory.mkdir(parents=True, exist_ok=True)
        names = ["process.jsonl"] + (["tail.sexp", "samples"] if paired else [])
        for name in names:
            (directory / name).write_bytes((source / name).read_bytes())
        if not paired:
            jobs = (source / "events.sexp").read_bytes().splitlines(keepends=True)
            assert jobs[:offset] == ref[:offset]
            (directory / "tail.sexp").write_bytes(b"".join(jobs[offset:]))
    p = json.loads((directory / "process.jsonl").read_text())
    tail = (directory / "tail.sexp").read_bytes().splitlines(keepends=True)
    expected = ref[offset:END]
    assert 0 < len(tail) <= len(expected) == END-offset
    if p["status"] == 0:
        assert len(tail) == len(expected)
    for found, wanted in zip(tail, expected):
        assert stable.sub(b"", found) == stable.sub(b"", wanted)
    if paired:
        assert p["start"] == offset and p["heap"] == heap and p["mode"] == mode
        samples = [tuple(map(int, line.split())) for line in (directory / "samples").read_text().splitlines()]
    else:
        assert p["resume"] and p["steps"] == END
        samples = list(measure([line.rstrip() for line in tail]))
    assert len(samples) == len(tail)
    for i, (step, before, after, allocated, trigger, usec) in enumerate(samples, offset + 1):
        assert step == i and min(before, after, allocated, usec) >= 0
        assert trigger == int(mode == "collect" and before > heap * 2**20 // 5)
    return dict(mode=mode, heap_mib=heap, first=offset + 1, jobs=len(tail), status=p["status"],
                cpu_s=round(p["cpu"], 3), elapsed_s=round(p["elapsed"], 3), peak_kib=p["peak_kib"],
                allocated=sum(x[3] for x in samples), max_post=max(x[2] for x in samples),
                last_post=samples[-1][2], extra_gc=sum(x[4] for x in samples),
                extra_gc_us=sum(x[5] for x in samples if x[4]))


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("learner", type=Path, help="t4057 directory from replica")
    ap.add_argument("dest", type=Path)
    ap.add_argument("--prefix", help="capture from paths ending in a mode name")
    ap.add_argument("--modes", nargs="+", choices=MODES, default=MODES)
    args = ap.parse_args()
    ref = (args.learner / "events.sexp").read_bytes().splitlines(keepends=True)
    assert ref[END-1].startswith(b"(:step 6762 ")
    rows = [summarize(m, ref, args.dest, args.prefix) for m in args.modes]
    with (args.dest / "pressure.tsv").open("w") as f:
        out = csv.DictWriter(f, fieldnames=rows[0], delimiter="\t", lineterminator="\n")
        out.writeheader()
        out.writerows(rows)
    print((args.dest / "pressure.tsv").read_text(), end="")


if __name__ == "__main__":
    main()

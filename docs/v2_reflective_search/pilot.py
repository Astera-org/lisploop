"""Account for the interrupted pilot. No scores from the aborted run are read."""

import argparse
import csv
import json
from pathlib import Path
import re
import runpy
import tarfile
from types import SimpleNamespace

MARK = 30_000_000_000
BOUNDARY = f"c{MARK}"
STATE = re.compile(rb" :steps (\d+) :wall (\S+) :cpu (\S+) :ledger #S\(ledger :total (\d+) ")


def checkpoint(tool, run, stamp, identity):
    file = run / (stamp + ".sexp")
    end = tool["verify_checkpoint"](file)
    raw = file.read_bytes()
    assert identity.encode() in raw[:140]
    steps, wall, cpu, total = STATE.search(raw).groups()
    events = (run / "events.sexp").read_bytes()[:end].splitlines()
    assert len(events) == int(steps)
    cost = lambda line: int(re.search(rb" :total (\d+) :archive ", line)[1])
    assert cost(events[-1]) == int(total)
    if stamp == BOUNDARY:
        assert cost(events[-2]) < MARK <= int(total)
    return int(steps), float(wall.replace(b'd', b'e')), float(cpu.replace(b'd', b'e')), int(total)


def check(tool, run, files):
    spec = (run / "manifest.json").read_text()
    settings = json.loads(spec)["settings"]
    expected, identity = tool["fingerprint"](SimpleNamespace(sbcl="sbcl", **settings))
    assert spec == expected
    assert settings["seed"] == int(run.name[1:]) and settings["relations"] == (run.name[0] in "ru")
    assert settings["transport"] == (run.name[0] in "tu")
    early = checkpoint(tool, run, BOUNDARY, identity)
    last = checkpoint(tool, run, "state", identity)
    assert early[0] <= last[0] and early[-1] <= last[-1]
    files.extend(run / f for f in ("events.sexp", "manifest.json", "state.sexp", BOUNDARY + ".sexp"))
    files.append(run.with_suffix(".log"))
    cold = ""
    if not settings["relations"]:
        scorer = run / "score" / BOUNDARY
        failure, = scorer.glob(".cold-*/worker.log")
        data = failure.read_text()
        assert "kernel-offers-refused" in data and "TRANSFER-00129 " in data and ":COLD " in data
        assert not (scorer / "totals.json").exists()
        files.extend([failure, scorer / "score.json"])
        cold = "transfer-00129"
    return (run.name, *early, *last, cold)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("v2", type=Path)
    cli.add_argument("output", type=Path)
    cli.add_argument("--pack", type=Path)
    o = cli.parse_args()
    tool = runpy.run_path(str(o.v2 / "gates/x5.py"))
    groups = o.v2 / "gates/results"
    files = []
    rows = [check(tool, groups / f"{a}{seed}", files)
            for a in "ptru" for seed in (14503, 17891)]
    with o.output.open("w") as out:
        w = csv.writer(out, delimiter="\t", lineterminator="\n")
        w.writerow(["run", *(f"{phase}_{k}" for phase in ("mark", "last")
                             for k in ("jobs", "wall", "cpu", "paid")), "failed_control"])
        w.writerows(rows)
    if o.pack:
        with tarfile.open(o.pack, "x:xz") as archive:
            for path in sorted(files):
                info = tarfile.TarInfo(path.relative_to(groups).as_posix())
                info.size = path.stat().st_size
                with path.open("rb") as f:
                    archive.addfile(info, f)


if __name__ == "__main__":
    main()

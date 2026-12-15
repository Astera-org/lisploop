"""Post hoc intervention on the trajectory of the primary agenda.

Each input is an untouched original run plus a folder containing separately
priced library and single omissions at intermediate hours. The supplemental
archive omits the duplicate general-purpose checkpoint reports.
"""

import argparse
import json
from pathlib import Path
import runpy
import tarfile
from types import SimpleNamespace

REPORT = runpy.run_path(str(Path(__file__).with_name("x5-reports.py")))
ARMS = ["library", "no-guards", "no-policy", "no-theory", "no-words"]


def read_control(tools, folder, arm, keys, entries):
    root = folder / arm
    rec = tools["SCORING"]["verified_report"](root)
    by_id = {r["task"]: r for r in tools["table"](root / "tasks.tsv")}
    setup, = tools["table"](root / "setup.tsv")
    actual = tools["names"](setup["names"])
    want = tools["expected_names"](entries, arm)
    if actual != want or any(not tools["names"](r["used"]) <= actual for r in by_id.values()):
        raise ValueError(f"Changed scope {arm}")
    if (any(int(r["search"]) > 5000000 for r in by_id.values()) or sorted(by_id) != keys
            or rec["tasks"] != len(keys) or rec["arm"] != arm):
        raise ValueError(f"Changed task set {arm}")
    return by_id


def write_archive(files, extra, dest):
    with tarfile.open(dest, "x:xz", preset=6) as tar:
        for p in sorted(files):
            info = tarfile.TarInfo(p.relative_to(extra).as_posix())
            info.size = p.stat().st_size
            with p.open("rb") as f:
                tar.addfile(info, f)


def reports(run, extra, kernel, out, hours, pack):
    tools = runpy.run_path(str(kernel / "gates/x5-summary.py"))
    raw = (run / "manifest.json").read_text()
    fresh, code = tools["SCORING"]["TRAIN"]["fingerprint"](
        SimpleNamespace(sbcl="sbcl", **json.loads(raw)["settings"]))
    assert raw == fresh
    rows, trends, files = [], [], []
    for h in range(1, hours + 1):
        key = f"h{h:02d}"
        info, full, spec = REPORT["check_score"](run, key, code, tools)
        keys = sorted(full)
        entries = tools["table"](info / "info/entries.tsv")
        active = {e["name"] for e in entries if int(e["active"])}
        if h in (1, 10):
            folder = info
        else:
            folder = extra / key
            meta = folder / "score.json"
            assert json.loads(meta.read_text()) == dict(spec, arms=ARMS, ablations=False)
            files.append(meta)
            for arm in ARMS:
                files.extend(folder / arm / k for k in ("complete.json", "tasks.tsv", "setup.tsv"))
        controls = {k: read_control(tools, folder, k, keys, entries) for k in ARMS}
        if h == 1:
            first = controls["library"]
            first_full = full
            old = active
        trend = dict(hour=h, active=len(active), entered=len(active - old), exited=len(old - active))
        old = active
        for name, this in dict(**controls, full=full).items():
            if name in ("full", "library"):
                ref = first if name == "library" else first_full
                stats = tools["pair"](ref, this, keys)
                trend.update({name + "_" + k: stats[k] for k in
                              ("checked", "wrong", "gains", "losses", "paid", "net_saved")})
            if name == "full":
                continue
            rows.append(dict(hour=h, control=name, prior=sum(x["verdict"] == "checked" for x in this.values()),
                             prior_wrong=sum(x["verdict"] == "wrong" for x in this.values()),
                             different=sum(x["program"] != full[k]["program"] for k, x in this.items()),
                             **tools["pair"](this, full, keys)))
        trends.append(trend)
    out.mkdir(parents=True)
    REPORT["save"](out / "guidance.tsv", rows)
    REPORT["save"](out / "growth.tsv", trends)
    if pack:
        write_archive(files, extra, pack)
    print((out / "growth.tsv").read_text())


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("run", type=Path)
    cli.add_argument("supplement", type=Path)
    cli.add_argument("out", type=Path)
    cli.add_argument("--kernel", type=Path, required=True)
    cli.add_argument("--hours", type=int, default=10, choices=range(1, 11))
    cli.add_argument("--pack", type=Path)
    args = cli.parse_args()
    reports(args.run, args.supplement, args.kernel.resolve(), args.out, args.hours, args.pack)

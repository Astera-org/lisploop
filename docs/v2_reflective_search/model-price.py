"""Verify the paid policy trial and separate budget effects from the choice of cases."""
import argparse
import csv
import json
from pathlib import Path
import runpy
import tarfile
from types import SimpleNamespace

HERE = Path(__file__).resolve().parent
stable = runpy.run_path(str(HERE / "check_resume.py"))["canonicalized"]
save = runpy.run_path(str(HERE / "x5-reports.py"))["save"]


def check(kernel, path, run):
    x5 = runpy.run_path(str(kernel / "gates/x5.py"))
    raw = (run / "manifest.json").read_text()
    args = json.loads(raw)["settings"]
    assert args["seed"] == 10193 and args["staged"] and args["relations"] and args["split"]
    assert raw == x5["fingerprint"](SimpleNamespace(sbcl="sbcl", **args))[0]
    assert raw == (path/"manifest.json").read_text()
    length = x5["verify_checkpoint"](path / "state.sexp")
    events = stable(path / "events.sexp")
    assert length == (path / "events.sexp").stat().st_size
    assert len(events) == 139 and events == stable(run / "events.sexp")[:139]
    assert b" :job :policy " in events[-1] and b" :work 53834221 " in events[-1]
    assert json.loads((path / "process.jsonl").read_text())["status"] == 0


def measure(a, b, keys):
    def count(d, status):
        return {i for i in keys if d[i]["status"] == status}
    def work(d):
        return sum(int(d[i]["cells"]) for i in keys)
    ac, bc = count(a,"checked"), count(b,"checked")
    aw, bw = count(a,"wrong"), count(b,"wrong")
    common = ac & bc
    gain = sum(int(a[i]["cells"])-int(b[i]["cells"]) for i in common)
    right = (ac <= bc and aw >= bw)
    ok = right and (ac != bc or aw != bw or (work(b) < work(a) and gain > 0))
    return dict(n=len(keys), checked=len(bc), wrong=len(bw), gained=len(bc-ac), lost=len(ac-bc),
                new_wrong=len(bw-aw), removed_wrong=len(aw-bw), search=work(b), saved=work(a)-work(b),
                common_saved=gain, qualifies=int(ok), learning=sum(int(b[i]["learning"]) for i in keys),
                us=sum(int(b[i]["us"]) for i in keys))


def read(source):
    with source.open() as f:
        return list(csv.DictReader(f, delimiter="\t"))


def report(source, condition="advice"):
    rows = read(source)
    modes = dict(advice=("base","full","order","route"),
                 controls=("base","full","empty","empty-route","empty-order","off","unsplit","switch","empty-switch"),
                 repaired=("base","full","empty"))[condition]
    assert len(rows) == 2*len(modes)*64
    screen = {r["id"] for r in rows if r["screen"]=="1"}
    all_ids = {r["id"] for r in rows}
    assert len(all_ids) == 64 and len(screen) == 24
    for limit in (1_000_000, 5_000_000):
        base = None
        for mode in modes:
            trial = {r["id"]:r for r in rows if int(r["limit"]) == limit and r["mode"] == mode}
            assert trial.keys() == all_ids
            assert all(r["status"] in ("miss","wrong","checked") and 0 <= int(r["cells"]) <= limit
                       and (r["screen"]=="1") == (i in screen) for i,r in trial.items())
            if base is None:
                base = trial
            for label, ids in (("screen",screen), ("other",all_ids-screen), ("all",all_ids)):
                row = measure(base, trial, ids)
                if limit == 1_000_000 and label == "screen" and mode == "full" and condition != "repaired":
                    assert row["qualifies"] and row["saved"] == 125485
                yield dict(limit=limit, mode=mode, panel=label, **row)


def contrast(original, controls, repaired):
    # Compare decisions, charged learning and search at every task. CPU
    # measurements do not enter the evidence used to admit a policy.
    def results(path):
        table = {}
        for row in read(path):
            table.setdefault(row['mode'], {})[row['limit'], row['id']] = (
                row['screen'],row['status'],row['cells'],row['learning'])
        return table
    a,b,c = map(results, (original,controls,repaired))
    assert a["base"] == b["base"] == b["off"] == b["empty-switch"] == c["empty"] == c["base"]
    assert a["full"] == b["full"]
    assert b["empty"] == b["empty-order"] == b["empty-route"]
    # Isolate a change in when we switch from a change in the other
    # priority calculations. Record any residual differences per task.
    for chain, left, right in (("learned",b["empty"],b["full"]),
                                ("switch",b["unsplit"],b["switch"]),
                                ("fit",b["switch"],c["full"])):
        for limit in ("1000000","5000000"):
            ids = sorted(k for k in left if k[0]==limit)
            assert len(ids)==64
            yield dict(check=chain,limit=limit,changed=sum(left[k]!=right[k] for k in ids),
                       verdict=sum(left[k][1]!=right[k][1] for k in ids),
                       saved=sum(int(left[k][2])-int(right[k][2]) for k in ids))


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("kernel", type=Path)
    cli.add_argument("cut", type=Path)
    cli.add_argument("dest", type=Path)
    cli.add_argument("--pack", type=Path)
    cli.add_argument("--schedule", type=Path, nargs=2, metavar=("CONTROLS","REPAIRED"))
    o = cli.parse_args()
    check(o.kernel, o.cut, o.kernel / "gates/results/rel10193")
    raw = o.cut / "prices.tsv"
    save(o.dest, list(report(raw)))
    if o.schedule:
        controls, repaired = o.schedule
        save(o.dest.parent/"schedule.tsv",list(report(controls,"controls")))
        save(o.dest.parent/"repaired.tsv",list(report(repaired,"repaired")))
        save(o.dest.parent/"contrast.tsv",list(contrast(raw, controls, repaired)))
    if o.pack:
        with tarfile.open(o.pack, "x:xz") as t:
            for key in ("process.jsonl","manifest.json","state.sexp","events.sexp","prices.tsv"):
                file = o.cut / key
                m = tarfile.TarInfo(key)
                m.size = file.stat().st_size
                with file.open("rb") as source:
                    t.addfile(m, source)

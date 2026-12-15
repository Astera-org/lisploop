"""Where did the attempts on the X5 stream go?

An outcome on the agenda is an admission check. "checked" here additionally
requires the later independent wide sample, as in returns.py. Same mode,
given rows and allowance do not imply the definitions were unchanged.
"""
import argparse
from collections import Counter, defaultdict
import csv
from pathlib import Path


def read(path):
    with path.open() as f:
        yield from csv.DictReader(f, delimiter="\t")


def visit_groups(run, key, stream=2000):
    info = run / "score" / key / "info"
    recovered = {r["id"]: r for r in read(info / "recovery.tsv")}
    assert len(recovered) == 61 + stream
    assert sum(int(d["pinned"]) for d in recovered.values()) == 51
    assert all(recovered[str(j)]["task"] == f"stream-{j-61:05d}" for j in range(61, 61 + stream))
    entries = {r["name"]: r for r in read(info / "entries.tsv")}
    groups, attempted, paid = defaultdict(Counter), defaultdict(list), 0
    rows = list(read(info / "jobs.tsv"))
    for job in rows:
        work = int(job["cells"])
        paid += work
        if job["kind"] != "solve":
            for field in ("visits", "modes"):
                groups[field, "other", "all"].update(jobs=1, work=work)
            continue
        case = job["id"]
        data = recovered[case]
        cohort = "stream" if int(case) >= 61 else ("reference" if int(data["pinned"]) else "extra")
        prior = attempted[case]
        if prior:
            last = prior[-1]
            assert last["learned"] == "nil"
            assert int(last["given"]) + int(last["added"]) == int(job["given"])
        attempt = str(1 + len(prior))
        ret = job["regime"]
        same = [p for p in prior if p["regime"] == ret and p["given"] == job["given"]]
        accepted = job["learned"] != "nil"
        assert accepted == (job["status"] == "consistent")
        if accepted:
            assert job["learned"] == data["entry"] and data["wide"] in ("checked", "wrong")
        built = entries[job["learned"]] if accepted else None
        new = accepted and built["step"] == job["step"]
        # Only credit the job that first installed this name with its
        # deployment. Other uses of that name remain separate successes.
        for field, label in (("visits", attempt), ("modes", ret)):
            groups[field, cohort, label].update(
                jobs=1, work=work,
                checked=int(accepted and data["wide"] == "checked"),
                wrong=int(accepted and data["wide"] == "wrong"),
                failed_check=int(job["status"] == "failed-check"),
                new=int(new), new_deployed=int(new and int(built["active"])),
                added=int(job["added"]), with_more_rows=int(bool(prior and prior[0]["given"] != job["given"])),
                same_mode_rows=int(bool(same)),
                same_cap_too=int(any(p["budget"] == job["budget"] for p in same)),
                witness_work=int(job["witness-cells"]), oracle=int(job["oracle"]),
                conflicts=int(job["conflicts"]), splits=int(job["splits"]))
        prior.append(job)
    assert paid == int(rows[-1]["total"])
    assert sum(v[-1]["learned"] != "nil" for v in attempted.values()) == int(rows[-1]["solved"])
    for case, data in recovered.items():
        if data["entry"] != "nil":
            assert attempted[case][-1]["learned"] == data["entry"]
    for field in ("visits", "modes"):
        assert sum(c["work"] for (k, _, _), c in groups.items() if k == field) == paid
    for (field, cohort, label), c in sorted(groups.items()):
        yield dict(run=run.name, checkpoint=key, by=field, cohort=cohort, group=label, **c)


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("out", type=Path)
    p.add_argument("runs", nargs="+", type=Path)
    p.add_argument("--keys", nargs="+", default=["h01", "h10"])
    p.add_argument("--stream", type=int, default=2000)
    o = p.parse_args()
    data = [r for run in o.runs for k in o.keys for r in visit_groups(run, k, o.stream)]
    with o.out.open("x") as f:
        output = csv.DictWriter(f, fieldnames=list(dict.fromkeys(k for r in data for k in r)),
                                delimiter="\t", lineterminator="\n")
        output.writeheader()
        output.writerows(data)

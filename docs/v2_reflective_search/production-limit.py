"""Reproduce a rejected accounting result on an uncorrected grammar prototype.

Pass --kernel and --functions to regenerate the old pair. --after points
at the raw boundedSyntax deployment, if available.
"""
from argparse import ArgumentParser
from pathlib import Path
import runpy

D = Path(__file__).resolve().parent
R = runpy.run_path(str(D / "production-deploy.py"))
NAME = "o36913"
LIMIT = 156250


def scan(o, method):
    key = ("held", NAME, method)
    where = o.raw / method
    if o.kernel:
        where.mkdir(parents=True)
        R["paths"](o, key, where)
    current = R["read"](where / "tasks.tsv")
    assert len(current) == 256
    # Earlier pilot records predate the selected-event column.
    if o.reference:
        older = R["read"](o.reference / method / "tasks.tsv")
        for x, y in zip(older, current, strict=True):
            assert all(x[k] == y[k] for k in x.keys() - {"cpu", "seconds", "selected"})
    for row in current:
        assert int(row["extra"]) <= int(row["witness-cells"]) <= 1250000
    high = [x for x in current if int(x["extra"]) > LIMIT]
    assert high and all(int(x["witnesses"]) == 4 for x in high)
    result = dict(run=NAME, method=method, tasks=len(current), violations=len(high),
                  highest=max(int(x["extra"]) for x in high),
                  total_excess=sum(int(x["extra"])-LIMIT for x in high))
    if o.after:
        bounded = R["read"](o.after / Path(*key) / "tasks.tsv")
        changed = checks = errors = saving = 0
        assert all(int(y["extra"]) <= LIMIT for y in bounded)
        for a, b in zip(current, bounded, strict=True):
            assert a["task"] == b["task"]
            checks += (b["verdict"] == "checked") - (a["verdict"] == "checked")
            errors += (b["verdict"] == "wrong") - (a["verdict"] == "wrong")
            changed += a["program"] != b["program"]
            saving += int(a["paid"]) - int(b["paid"])
        result.update(highest_after=max(int(y["extra"]) for y in bounded),
                      changed=changed, checks_delta=checks, errors_delta=errors, savings=saving)
    return result


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    for key in ("raw", "table", "--kernel", "--functions", "--after", "--reference"):
        cli.add_argument(key, type=lambda s: Path(s).resolve())
    cli.set_defaults(parent=None)
    opts = cli.parse_args()
    if bool(opts.kernel) != bool(opts.functions):
        cli.error("Supply both kernel and functions to regenerate the measurements")
    R["write"](opts.table, [scan(opts, k) for k in ("early", "types")])


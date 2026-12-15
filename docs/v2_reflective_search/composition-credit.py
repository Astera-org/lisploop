"""Attribution for X5 -> X6. Identify actual input, route and losses.

This is post-hoc accounting. A call in a program is different from a
causally necessary call. A gain below compares a complete policy to its
matched control. X5 roots are indexed before trying each specialization.
"""
from collections import Counter, defaultdict
from pathlib import Path
import argparse
import csv
import re
import runpy

here = Path(__file__).resolve().parent
api = runpy.run_path(str(here / "scheme-summary.py"))
identity = runpy.run_path(str(here / "scheme-identity.py"))


def origins(file):
    sources, counts = {}, {}
    with file.open() as f:
        for r in csv.DictReader(f, delimiter="\t"):
            s = r["base"]
            counts[s] = int(r["count"])
            sources[s, int(r["id"])] = r
    assert len(sources) == sum(counts.values())
    return sources, counts


def audit(roots, base, results, path):
    sources, counts = origins(roots)
    rows = api["comparable"](base)
    before = {(r["ground"], r["id"]): r for r in rows if r["control"] in ("base", "both-2")}
    trace = []
    for result in results:
        _, tables = identity["names"](result)
        for r in api["comparable"](result):
            policy, seed, i = r["control"], r["ground"], r["id"]
            if policy in ("plain", "base"):
                continue
            old = before[seed, i]
            assert all(old[k] == r[k] for k in ("name", "group", "input", "output"))
            correct = r["checked"] == "True"
            wrong = r["wrong"] == "True"
            gain = correct and old["checked"] == "False"
            loss = old["checked"] == "True" and not correct
            tm = identity["translate"](r, tables)
            data = re.findall(r"\(g([0-9]+)#0 x([0-9]+)\)", tm)
            name, param, kind = "-", "-", "-"
            if data and "(hof_" in tm:
                assert len(data) == 1
                label, param = data[0]
                source = sources[seed, int(label) % counts[seed]]
                name, kind = source["operation"], source["kind"]
            actions = ",".join(re.findall(r"\((hof_\d+)#", tm))
            side = r["name"].split("-")[0]
            if "-" not in r["name"] or side not in ("one", "first", "second"):
                side = "-"
            trace.append(dict(policy=policy, seed=seed, id=i, group=r["group"], side=side, goal=r["name"],
                              checked=int(correct), wrong=int(wrong), gain=int(gain), loss=int(loss),
                              roles=int(gain and name != "-"), ground=name, kind=kind, x=param,
                              abstract=actions, saved=int(old["charged"]) - int(r["charged"])))
    path.mkdir(parents=True, exist_ok=True)
    api["table"](path / "credit.tsv.xz", trace)
    for field in ("group", "side", "ground"):
        sums = defaultdict(Counter)
        for r in trace:
            block = sums[r["policy"], r["seed"], r[field]]
            block["n"] += 1
            block.update({k: r[k] for k in ("checked", "wrong", "gain", "loss", "roles", "saved")})
        api["table"](path / (field + ".tsv"), [dict(policy=p, seed=s, **{field: cat}, **sums[p, s, cat])
                                               for p, s, cat in sorted(sums)])


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("roots", type=Path)
    p.add_argument("base", type=Path)
    p.add_argument("path", type=Path)
    p.add_argument("results", type=Path, nargs="+")
    args = p.parse_args()
    audit(args.roots, args.base, args.results, args.path)

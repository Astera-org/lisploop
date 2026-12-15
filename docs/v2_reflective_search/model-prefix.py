"""Check that reusing the first search during a change of theory preserves all model choices."""
from argparse import ArgumentParser
from collections import Counter
from pathlib import Path
import re
import runpy

R = runpy.run_path(str(Path(__file__).resolve().with_name("rotations.py")))
M, path, verify = (R[k] for k in ("M", "path", "verified"))
THEORY = ("equations", "inverse", "orientation")
MODEL = (*THEORY, "vocabulary", "policy", "guards")
CHARGE = re.compile(rb" :work (\d+) :counts (.*?) :total (\d+) :archive ")


def state(file, key, augmented):
    raw, = M["canonical"](file)
    assert key.encode() in raw and raw.endswith(b")")
    data = raw.replace(key.encode(), b"identity")
    total = int(re.search(rb" :ledger #S\(ledger :total (\d+) ", data)[1])
    data = re.sub(rb" :ledger .*? :jobs ", b" :jobs ", data, count=1)
    data = re.sub(rb" :statistics .*? :round ", b" :round ", data, count=1)
    left, sep, prefix = data.partition(b" :model-prefix ")
    assert bool(sep) == augmented
    return left + (b")" if sep else b""), total, len(sep) + len(prefix) - int(augmented)


def counts(field):
    c = Counter()
    for key, qty in re.findall(rb"\(:(\S+) \. (\d+)\)", field):
        c[key.decode()] += int(qty)
    return c


def compare(before, after, arm, seed, journal):
    name = arm + str(seed)
    a, b = [path(kernel, name) for kernel in (before, after)]
    rel = arm != "basic"
    prev, config, cpu0 = verify(before, name, seed, rel)
    key, target, cpu1 = verify(after, name, seed, rel)
    assert config == target and prev != key and target["confirm_model"] == (arm == "confirm")
    traces = [M["canonical"](run / "events.sexp") for run in (a, b)]
    bills = [Counter(), Counter()]
    hits = misses = 0
    for step, pair in enumerate(zip(*traces, strict=True), 1):
        kind = re.search(rb" :job :(\S+) ", pair[0])[1].decode()
        costs, entries, checks = [], [], []
        for bill, raw in zip(bills, pair):
            m = CHARGE.search(raw)
            work = int(m[1])
            bill[kind] += work
            detail = counts(m[2])
            assert work == sum(detail.values()) and sum(bill.values()) == int(m[3])
            costs.append(work)
            entries.append(detail)
            checks.append(raw[:m.start()] + raw[m.end():])
        assert checks[0] == checks[1], (name, step)
        if entries[0] != entries[1]:
            assert kind in MODEL, (name, step, kind)
            delta = entries[1].copy()
            delta.subtract(entries[0])
            assert {k for k,v in delta.items() if v} <= {
                "price-hit", "price-miss", "solve", "validation", "verify", "comparison"}
            got, wrote = delta["price-hit"], delta["price-miss"]
            assert 0 <= wrote and 0 <= got and (kind in THEORY or got == 0)
            hits += got
            misses += wrote
            journal.append(dict(run=name, step=step, kind=kind, hits=got, writes=wrote,
                                old=costs[0], new=costs[1], saved=costs[0]-costs[1]))
    costs = [sum(b.values()) for b in bills]
    extra = []
    for phase in M["PHASES"]:
        x, u, _ = state(a/(phase+".sexp"), prev, False)
        y, v, n = state(b/(phase+".sexp"), key, True)
        assert x == y, (name, phase)
        index = int(re.search(rb" :steps (\d+)", x)[1]) - 1
        assert [u,v] == [int(CHARGE.search(trace[index])[3]) for trace in traces]
        extra.append(n)
    assert hits > 0
    return dict(run=name, jobs=len(traces[0]), hits=hits, writes=misses, old=costs[0], new=costs[1],
                saved=costs[0]-costs[1], catalog_bytes=extra[0], end_bytes=extra[1],
                old_cpu=cpu0, cpu=cpu1)


def main(o):
    rows, details = [], []
    for arm, seed in [*((a, s) for a in ("basic", "rel") for s in M["SEEDS"]), ("confirm", 10193)]:
        rows.append(compare(o.before, o.after, arm, seed, details))
        print(rows[-1], flush=True)
    name = "restart12409"
    key, _, _ = verify(o.after, name, 12409, False, restart_after=169)
    run = path(o.after, name)
    partial = run/"partial.sexp"
    R["check"](path(o.after, "basic12409"), run)
    tools = runpy.run_path(str(o.after/"gates/x5.py"))
    end = tools["verify_checkpoint"](partial)
    first = (run / "events.sexp").read_bytes()[:end].splitlines()
    raw, total, width = state(partial, key, True)
    assert b" :steps 169 " in raw and len(first)==169 and width > len(b" :model-prefix nil")
    assert int(CHARGE.search(first[-1])[3]) == total
    assert any(r["run"]=="basic12409" and r["step"]==170 and r["hits"] > 0 for r in details)
    o.out.mkdir(parents=True, exist_ok=True)
    M["save"](o.out/"training.tsv", rows)
    M["save"](o.out/"jobs.tsv", details)
    if o.pack:
        o.pack.mkdir(parents=True)
        for tag, root in (("fresh",o.before), ("reuse",o.after)):
            names = [r["run"] for r in rows] + ([name] if tag=="reuse" else [])
            for n in names:
                phases = [*M["PHASES"]] + (["partial"] if n==name else [])
                M["RR"]["X5"]["pack"](path(root,n), o.pack/f"{tag}-{n}.tar.xz",
                                      phases, training_only=True)


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("before", type=Path)
    cli.add_argument("after", type=Path)
    cli.add_argument("out", type=Path)
    cli.add_argument("--pack", type=Path)
    main(cli.parse_args())

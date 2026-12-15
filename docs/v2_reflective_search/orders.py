"""Deploy the fitted selector and check it against the exact trials it selects."""

import argparse
from collections import Counter, defaultdict
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
import json
import lzma
from pathlib import Path
import runpy
import subprocess

HERE = Path(__file__).resolve().parent
learn = runpy.run_path(str(HERE / "orders-learn.py"))
ch = learn["ch"]
ar = ch["ar"]
read = ch["table"]
STATIC = ("native", "archive", "joined")
LIVE = ("orders", "direct")
WORK = {**ar["BUDGET"], "orders": 3000000, "direct": 3000000}
STATES = ar["STATES"]
INTS = ("search", "verify", "judge", "size", "cpu-us", "setup")


def sessions():
    yield "solo", "cold"
    for state in STATES:
        for view in (*STATIC, *WORK):
            yield state, view


def run(a, state, view):
    kernel = a.live_kernel if view in WORK else a.static_kernel
    inputs = a.data.resolve().with_suffix(".sexp")
    if view in WORK:
        prefix = a.live / (state + "-" + view)
        rule = "direct" if view == "direct" else a.live.resolve() / (state + ".lessons")
        kind = "orders" if view == "direct" else view
        examples = {"orders": inputs, "x5": "-", "typed": a.cross.resolve()}[kind]
        args = [HERE / "orders-live.lisp", state, a.copies.resolve() / (state + ".sexp"), rule, kind, examples]
    else:
        prefix = a.static / (state + "-" + view)
        path = "-" if state == "solo" else a.initial.resolve() / state[:-3] / "h01.sexp"
        if view == "native":
            path = a.copies.resolve() / (state + ".sexp")
        args = [HERE / "orders-static.lisp", state, path, view, inputs]
    with prefix.with_suffix(".tsv").open("x") as out, prefix.with_suffix(".log").open("x") as log:
        subprocess.run(["sbcl", "--dynamic-space-size", "7000", "--script", *args],
                       cwd=kernel, stdout=out, stderr=log, check=True)


def trial(row):
    assert None not in row and row["verdict"] in ("checked", "wrong", "miss")
    assert (row["verdict"] == "miss") == (row["status"] != "solved")
    assert row["status"] != "unverified"
    for key in INTS:
        row[key] = int(row[key])
        assert row[key] >= 0
    row["total"] = row["search"] + row["verify"]
    return row


def deployment(a, state, view, log):
    switch = view in WORK
    parent = (a.live if switch else a.static) / (state + "-" + view)
    items, by_sig, sizes = {}, Counter(), {}
    limit = WORK.get(view, WORK["orders"])
    for r in read(parent.with_suffix(".tsv")):
        x = trial(r)
        k = x["task"]
        assert k not in items and x["state"] == state and x["search"] <= limit
        items[k] = x
        assert x["view"] in (("archive", "joined") if view == "direct" else
                             ("archive", "native") if switch else (view,))
        by_sig[x["sig"], x["view"], x["setup"]] += 1
        sizes.setdefault(x["sig"], x["size"])
        assert sizes[x["sig"]] == x["size"]
    cost = dict(formula="-", fit=0, decide=0, setup=max(r["setup"] for r in items.values()))
    lines = parent.with_suffix(".log").read_text().splitlines()
    log.extend(state + "\t" + view + "\t" + line for line in lines)
    assert len(by_sig) == len(sizes)
    if switch:
        what, formula, fit, start = lines[0].split("\t")
        assert what == "policy" and len(lines) == len(sizes) + 1
        assert formula == ("match" if view == "direct" else "ret_seq")
        cost.update(formula=formula, fit=int(fit))
        last = int(start)
        for line in lines[1:]:
            tag, sig, arm, num, read_fee, fixed = line.split("\t")
            assert tag == "use" and by_sig.pop((sig, arm, int(fixed))) == int(num)
            assert last <= int(fixed) and cost["decide"] <= int(read_fee)
            cost["decide"], last = int(read_fee), int(fixed)
        assert not by_sig and cost["setup"] == last
    elif view in ("archive", "joined"):
        assert len(lines) == len(sizes)
        for line in lines:
            label, sig, fee, names = line.split("\t")
            assert label == "view" and (sig, view, int(fee)) in by_sig
            assert sizes[sig] == (len(names.split(",")) if names else 0)
    else:
        assert not lines
    return items, cost


def calibration(a):
    previous = defaultdict(dict)
    for r in read(a.back / "decisions.tsv.xz"):
        if r["view"] in ("archive", "native") and r["sample"] in ch["PANEL"]:
            previous[r["state"], r["task"]][r["view"]] = trial(r)

    def fixed(r):
        return r["features"] == "flags" and r["method"] == "solve"

    study = {r["state"]: r for r in read(a.study / "summary.tsv") if fixed(r) and
             r["sample"] == "24" and r["panel"] == "all"}
    actions = {(r["state"], r["task"]): r["view"] for r in read(a.study / "actions.tsv.xz")
               if fixed(r) and r["n"] == "24"}
    assert previous.keys() == actions.keys() and len(previous) == 3248 and len(study) == 4
    return previous, study, actions


def replay(state, view, data, paid, previous, actions, study, fresh):
    if view in LIVE:
        target = fresh["cold"].keys()
    else:
        included = ("transfer-", "shift-") if view == "x5" else ("compose-",)
        target = {i for s, i in actions if s == state and i.startswith(included)}
    assert data.keys() == target
    if view != "direct":
        assert study["formula"] == paid["formula"] and int(study["fit"]) == paid["fit"]
    # Setup and CPU vary between environments. Every other field is
    # predicted by the trial of the chosen arm, including the program.
    for i, got in data.items():
        if view in LIVE:
            expected = fresh[got["view"]][i]
        else:
            expected = previous[state, i][actions[state, i]]
        for key in got:
            if key not in ("cpu-us", "setup"):
                assert expected[key] == got[key], (state, view, i, key, expected[key], got[key])
    return dict(state=state, panel=view, n=len(data), formula=paid["formula"],
                induction=paid["fit"], choices=paid["decide"], setup=paid["setup"],
                **{k: sum(r["view"] == k for r in data.values()) for k in STATIC})


def subsets(meta):
    yield "all", sorted(meta)
    for group in ("integer", "projection"):
        pool = [i for i, r in meta.items() if r["group"] == group]
        yield group, pool
        for kind in sorted({meta[i]["kind"] for i in pool}):
            yield f"{group}-{kind}", [i for i in pool if meta[i]["kind"] == kind]
        for typ in (":int", "(:seq :int)"):
            yield f"{group}-{typ}", [i for i in pool if meta[i]["returns"] == typ]

def summarize(a):
    previous, studies, actions = calibration(a)
    meta = {"orders-%05d" % r["id"]: r for r in json.loads(a.data.with_suffix(".json").read_text())}
    assert len(meta) == 384
    reports, summaries, pairs, cost_rows, trials, logs = [], [], [], [], [], []
    cold, empty = deployment(a, "solo", "cold", logs)
    trials.extend(dict(policy="cold", **cold[i]) for i in sorted(cold))
    for state in STATES:
        study = studies[state]
        data, prices = {"cold": cold}, {"cold": empty}
        for role in (*STATIC, *WORK):
            d, price = deployment(a, state, role, logs)
            trials.extend(dict(policy=role, **d[i]) for i in sorted(d))
            if role in WORK:
                reports.append(replay(state, role, d, price, previous, actions, study, data))
            if role in (*STATIC, *LIVE):
                data[role], prices[role] = d, price
        budget = {}
        for role, rows in data.items():
            assert rows.keys() == meta.keys() and all(rows[i]["sig"] == cold[i]["sig"] for i in rows)
            for name, keys in subsets(meta):
                summaries.append(dict(state=state, policy=role, panel=name, **ar["counts"](rows, keys)))
            fixed = prices[role]
            # Pay for both paired trials, old feature reads and full old
            # activation. Separately charge for starting up on new data.
            learn_fee = int(study["acquisition"]) if role == "orders" else 0
            use = sum(x["total"] for x in rows.values()) + fixed["decide"]
            budget[role] = use, use + learn_fee + fixed["setup"]
            cost_rows.append(dict(state=state, policy=role, **fixed, acquisition=learn_fee, repeated=use,
                                  combined=budget[role][1]))
        for role, rows in data.items():
            for ref in ("cold", *STATIC):
                if ref == role:
                    continue
                cmp = ar["pair"](data[ref], rows, list(meta))
                pairs.append(dict(state=state, before=ref, policy=role,
                                  repeated=budget[ref][0] - budget[role][0],
                                  net=budget[ref][1] - budget[role][1], **cmp))
    assert len(trials) == 13 * 384 + 4 * (812 + 768)
    a.out.mkdir(exist_ok=True, parents=True)
    for name, data in (("replay.tsv", reports), ("summary.tsv", summaries), ("pairs.tsv.xz", pairs),
                       ("costs.tsv", cost_rows), ("decisions.tsv.xz", trials)):
        ar["table"](a.out / name, data)
        if a.compare:
            def fixed_data(base):
                return [{k: v for k, v in r.items() if k != "cpu-us"} for r in read(base / name)]
            assert fixed_data(a.out) == fixed_data(a.compare), name
    (a.out / "views.txt.xz").write_bytes(lzma.compress(("\n".join(logs) + "\n").encode()))
    (a.out / "inputs.txt").write_text("".join(sha256(a.data.with_suffix(ext).read_bytes()).hexdigest()
                                              + "  " + ext + "\n" for ext in (".json", ".sexp")))
    if a.compare:
        for name in ("views.txt.xz", "inputs.txt"):
            assert (a.out / name).read_bytes() == (a.compare / name).read_bytes(), name
    print(len(trials), "trials,", sum(r["n"] for r in reports), "exact live replays")


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    for field in ("back", "study", "data", "static", "live", "out"):
        p.add_argument(field, type=Path)
    p.add_argument("--static-kernel", type=Path, help="join1/v2")
    p.add_argument("--live-kernel", type=Path, help="views1/v2")
    p.add_argument("--copies", type=Path)
    p.add_argument("--initial", type=Path)
    p.add_argument("--cross", type=Path)
    p.add_argument("--jobs", type=int, default=1)
    p.add_argument("--compare", type=Path)
    args = p.parse_args()
    if args.static_kernel or args.live_kernel:
        if args.static_kernel:
            args.static.mkdir(parents=True)
        if args.live_kernel:
            args.live.mkdir(parents=True)
            learn["lessons"](args.back, args.study, args.live)
        with ThreadPoolExecutor(max_workers=args.jobs) as pool:
            jobs = [pool.submit(run, args, s, v) for s, v in sessions()
                    if (args.live_kernel if v in WORK else args.static_kernel)]
            for job in jobs:
                job.result()
    summarize(args)

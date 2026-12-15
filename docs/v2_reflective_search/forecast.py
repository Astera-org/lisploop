"""Can a previous failed search predict when a revisit is worth doing?

Use a new predictor for every learner and visit number. Only the
scoring step reads the independent evaluations of the final archive.
"""
from argparse import ArgumentParser
from collections import Counter, defaultdict
from dataclasses import dataclass, field
from pathlib import Path
import csv
import math

BASIC = ("status", "regime", "given", "added", "oracle", "verify", "solve")
STRUCTURE = ("conflicts", "witness", "splits", "witness-cells", "links", "traversals", "calls")
METHODS = {"baseline": (), "basic": BASIC, "structure": BASIC + STRUCTURE}
WIDTH = 128


def read(path):
    with path.open() as f:
        yield from csv.DictReader(f, delimiter="\t")


def feature(row, key):
    if key == "constant":
        return None
    if key in ("regime", "status"):
        return row[key]
    n = int(row[key])
    assert n >= 0
    return n.bit_length()


@dataclass
class Partition:
    key: str
    log_weight: float
    attempts: Counter = field(default_factory=Counter)
    hits: Counter = field(default_factory=Counter)

    def predict(self, previous):
        k = feature(previous, self.key)
        return (self.hits[k] + 0.5) / (self.attempts[k] + 1)

    def observe(self, previous, success):
        k, p = feature(previous, self.key), self.predict(previous)
        self.log_weight += math.log(p if success else 1 - p)
        self.attempts[k] += 1
        self.hits[k] += int(success)


def mixture(fields):
    if not fields:
        return [Partition("constant", 0.0)]
    return [Partition("constant", -math.log(2)),
            *(Partition(key, -math.log(2 * len(fields))) for key in fields)]


def weights(parts):
    mx = max(p.log_weight for p in parts)
    raw = [math.exp(p.log_weight - mx) for p in parts]
    scale = math.fsum(raw)
    return [x / scale for x in raw]


def probability(previous, parts, weights):
    return math.fsum(w * p.predict(previous) for p, w in zip(parts, weights))


def histories(info):
    seen, visits, groups = {}, Counter(), defaultdict(list)
    for r in read(info / "jobs.tsv"):
        if r["kind"] != "solve" or int(r["id"]) < 61:
            continue
        case = r["id"]
        visits[case] += 1
        if case in seen:
            prev = seen[case]
            assert int(prev["step"]) < int(r["step"]) and prev["learned"] == "nil"
            assert int(prev["given"]) + int(prev["added"]) == int(r["given"])
            groups[visits[case]].append((prev, r))
        seen[case] = r
    return groups


def accepted(current):
    value = current["status"] == "consistent"
    assert value == (current["learned"] != "nil")
    return value


def predict(group, visit):
    """Only previous attempts and previously closed groups enter the forecasts."""
    assert len(set(r["id"] for _, r in group)) == len(group)
    assert len(set(r["budget"] for _, r in group)) == 1
    models = {name: mixture(keys) for name, keys in METHODS.items()}
    for start in range(0, len(group), WIDTH):
        block = group[start:start+WIDTH]
        for method, parts in models.items():
            prior = weights(parts)
            scores = [probability(prev, parts, prior) for prev, _ in block]
            order = sorted(range(len(block)), key=lambda i: -scores[i])
            if method == "baseline" or not start:
                assert order == list(range(len(block)))
            yield method, visit, start // WIDTH, block, scores, order, dict(zip((p.key for p in parts), prior))
        for parts in models.values():
            for prev, r in block:
                for p in parts:
                    p.observe(prev, accepted(r))


def judge(r, recovered):
    if not accepted(r):
        return 0
    data = recovered[r["id"]]
    assert data["entry"] == r["learned"] and data["wide"] in ("checked", "wrong")
    return 1 if data["wide"] == "checked" else -1


def score(block, scores, order, recovered):
    costs = [int(r["cells"]) for _, r in block]
    total = sum(costs)
    verdicts = [judge(r, recovered) for _, r in block]
    labels = [int(accepted(r)) for _, r in block]
    result = dict(n=len(block), checked=verdicts.count(1), wrong=verdicts.count(-1), work=total,
                  predicted=sum(scores), brier=sum((s-y)**2 for s, y in zip(scores, labels)),
                  bits=-sum(math.log2(s if y else 1-s) for s, y in zip(scores, labels)))
    used = 0
    completion = uniform = 0
    for k in ("quarter", "half"):
        result.update({k + suffix: 0 for suffix in ("", "_wrong", "_paid", "_count")})
    for i in order:
        used += costs[i]
        for den, k in ((4, "quarter"), (2, "half")):
            if den * used <= total:
                result[k] += int(verdicts[i] == 1)
                result[k+"_wrong"] += int(verdicts[i] == -1)
                result[k+"_paid"] = used
                result[k+"_count"] += 1
        if verdicts[i] == 1:
            completion += used / total
            uniform += (total + costs[i]) / (2 * total)
    assert total == used
    return dict(result, finish=completion, random_finish=uniform)

def save(path, rows):
    with path.open("w") as f:
        w = csv.DictWriter(f, list(rows[0]), delimiter="\t", lineterminator="\n")
        w.writeheader()
        w.writerows(rows)


def report(dest, runs, stream=2000):
    blocks, priors, totals = [], [], defaultdict(Counter)
    for run in sorted(runs):
        info = run / "score/h10/info"
        groups = histories(info)
        recovered = {r["id"]: r for r in read(info / "recovery.tsv")}
        assert len(recovered) == 61 + stream
        for visit in sorted(groups):
            for method, n, i, block, probs, order, ws in predict(groups[visit], visit):
                assert n == visit
                prefix = dict(run=run.name, method=method, visit=n, block=i)
                result = score(block, probs, order, recovered)
                blocks.append(dict(prefix, **result))
                if method == "structure":
                    priors.append(dict(prefix, **ws))
                for who in (run.name, run.name[1:], "all"):
                    for v in (n, "all"):
                        totals[who, method, v].update(result)
    summary = []
    for (run, method, visit), counts in totals.items():
        row = dict(run=run, method=method, visit=visit, **counts)
        for field in ("finish", "random_finish", "brier", "bits"):
            n = counts["checked"] if "finish" in field else counts["n"]
            row[field + "_mean"] = counts[field]/n if n else ""
        summary.append(row)
    dest.mkdir(parents=True, exist_ok=True)
    for name, rows in (("blocks", blocks), ("weights", priors), ("totals", summary)):
        save(dest / (name + ".tsv"), rows)


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    p.add_argument("dest", type=Path)
    p.add_argument("runs", type=Path, nargs="+")
    p.add_argument("--stream", type=int, default=2000)
    opt = p.parse_args()
    report(opt.dest, opt.runs, opt.stream)

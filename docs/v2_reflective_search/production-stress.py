"""Replay the fitted programs independently on both X5 supports and a dense finite set."""
from argparse import ArgumentParser
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from pathlib import Path
import runpy
from tempfile import TemporaryDirectory

D = Path(__file__).resolve().parent
R = runpy.run_path(str(D / "production-deploy.py"))
H = runpy.run_path(str(D / "required-stress.py"))
read, write = R["read"], R["write"]


def assess(o, tmp, model):
    state = None if o.record else H["X"]["origin"](o, model)[0]
    programs = tmp / (model + ".fits")
    checked = (o.record or o.out) / (model + ".tsv")
    expected = {}
    rows = {}
    with programs.open("x") as f:
        for arm in o.arms:
            data = read(o.raw / "held" / model / arm / "tasks.tsv")
            assert len(data) == 256
            for i, raw in enumerate(data):
                key = ("transfer" if i < 128 else "shift") + f"-{i%128:05d}"
                assert key == raw["task"]
                record = dict(raw)
                for k in R["COSTS"]:
                    record[k] = int(raw[k])
                rows[arm, key] = record
                if raw["verdict"] == "miss":
                    # The solver preserves candidates on two nonterminal
                    # statuses. Neither was accepted, hence neither may
                    # be credited even if it agrees on every test row.
                    assert raw["status"] in ("unsolved","underdetermined","solved-with-residual")
                    assert (raw["program"] == "nil") == (raw["status"] == "unsolved")
                    assert int(raw["judge"]) == 0
                    continue
                assert raw["status"] == "solved" and raw["program"] != "nil"
                wide = "t" if i >= 128 else "nil"
                expected[arm, key] = raw["verdict"]
                print(f"({arm} {key} {i%128} {wide} {raw['program']} {raw['verdict']})", file=f)
    if not o.record:
        log = tmp / (model + ".log")
        try:
            H["X"]["checked_program"]([D / "required-stress.lisp", "x5", state, o.data / "transfer.sexp",
                                       o.data / "shift.sexp", tmp / "x5.sexp", programs, checked], o.kernel, log)
        except Exception:
            print(log.read_text()[-1500:])
            raise
    audit = read(checked)
    assert len(audit) == len(expected)
    for item in audit:
        tag = item["setting"], item["id"]
        previous = expected.pop(tag)
        assert (previous == "checked") == (item["original"] == "nil")
        if any(item[k] != "nil" for k in ("original", "paired", "box")):
            rows[tag]["verdict"] = "wrong"
    assert not expected
    return {a: [r for (b, _), r in rows.items() if a == b] for a in o.arms}


def main(o):
    o.out.mkdir(parents=True)
    changes, pairs, totals = [], [], {}
    with TemporaryDirectory() as d:
        tmp = Path(d)
        gold = [x for x in read(D / "results/required-stress/inputs.tsv") if x["group"] == "x5"]
        if o.record:
            assert read(o.record/"inputs.tsv") == gold
        else:
            n, skip = H["x5box"](o, tmp)
            identity = sha256((tmp / "x5.sexp").read_bytes()).hexdigest()
            assert gold == [dict(group="x5", examples=str(n), skipped=str(skip), digest=identity)]
        write(o.out / "inputs.tsv", gold)
        with ThreadPoolExecutor(max_workers=o.jobs) as pool:
            cases = pool.map(lambda model: assess(o, tmp, model), R["NAMES"])
            for model, rows in zip(R["NAMES"], cases, strict=True):
                # Only the prepared arms expose the sharing meter.
                # The others build locally and have zero such hits.
                if any(block and "shared" in block[0] for block in rows.values()):
                    for block in rows.values():
                        for entry in block:
                            entry.setdefault("shared", "0")
                for i, arm in enumerate(o.arms):
                    for earlier in o.arms[:i]:
                        def unit(s):
                            cost, count, _ = map(int, (o.raw / "held" / model / s / "read.txt").read_text().split())
                            return rows[s], cost, count
                        labels = dict(run=model, before=earlier, after=arm)
                        values = R["comparison"](unit(earlier), unit(arm), labels, changes)
                        totals.setdefault((earlier, arm), Counter()).update(values)
                        pairs.append(dict(labels, **values))
    write(o.out / "paired.tsv", pairs)
    write(o.out / "overall.tsv", [dict(before=k[0], after=k[1], **v) for k, v in totals.items()])
    if changes:
        write(o.out / "changes.tsv", changes)


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    for k in ("kernel", "functions", "raw", "out"):
        cli.add_argument(k, type=lambda s: Path(s).resolve())
    cli.add_argument("--record", type=Path, help="Rebuild comparisons from a verified set of stress checks")
    cli.add_argument("--arms", nargs="+", default=R["HELD"])
    cli.add_argument("--jobs", type=int, default=2)
    p = cli.parse_args()
    p.kernel = p.kernel / "v2"
    p.releases = p.functions / "v2/gates/results"
    p.data = p.releases / "tasks/x5"
    p.checkpoint = "h08"
    main(p)


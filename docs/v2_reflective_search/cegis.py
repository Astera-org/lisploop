"""Paired analysis of the v2 finite-oracle experiment. Use a prefix through .../cegis."""
from argparse import ArgumentParser
from collections import Counter
from pathlib import Path
import runpy

load = runpy.run_path(str(Path(__file__).with_name("partition.py")))["load"]
ARMS = ("direct", "single", "sequential", "counterexample")


def verify(rows, panel, arm, n):
    assert [r[":id"] for r in rows] == list(range(61 if panel == "catalog" else 192))
    assert len({r[":name"] for r in rows}) == len(rows)
    for r in rows:
        assert r[":mode"] == ":" + arm and r[":given"] == n
        assert 0 <= r[":work"] <= 5_000_000
        assert sum(v for k, dot, v in r[":counts"] if dot == ".") == r[":work"]
        assert 0 <= r[":solve"] + r[":oracle"] <= r[":work"]
        added = r[":added"]
        if arm == "batch":
            assert 0 <= r[":rounds"] - 1 <= len(added) < 8
        else:
            assert 0 <= len(added) == r[":rounds"] - 1 < 8
        assert len(set(added)) == len(added)
        assert all(0 <= k < (90 if panel == "catalog" else 64) for k in added)
        if arm == "direct":
            assert r[":oracle"] == 0
        if arm in ("direct", "single"):
            assert not added
        accepted = r[":status"] == (":solved" if arm == "direct" else ":consistent")
        assert accepted == (r[":program"] != ()) == (r[":judge"] > 0)
        for k in (":held", ":wide"):
            assert accepted == (r[k] in (":checked", ":wrong"))


def summarize(prefix):
    print("Each task is scored on two samples. Gains and losses require both samples to agree.")
    print("suite n arm both wrong held wide gain_direct loss_direct gain_sequential loss_sequential "
          "attempts rows_added work solve oracle verify judge cpu_sec elapsed_sec statuses")
    for panel in ("catalog", "stream"):
        for n in (3, 5, 10):
            raw = {a: load(f"{prefix}-{panel}-{n}-{a}") for a in ARMS}
            passed = {a: {r[":name"] for r in rows if r[":held"] == r[":wide"] == ":checked"}
                      for a, rows in raw.items()}
            for arm, rows in raw.items():
                verify(rows, panel, arm, n)
                base = raw["direct"]
                assert [r[":name"] for r in base] == [r[":name"] for r in rows]
                assert all(a[":program"] == b[":program"] for a, b in zip(rows, base)
                           if arm == "single" and a[":program"] != ())
                correct = passed[arm]
                wrong = sum(":wrong" in (r[":held"], r[":wide"]) for r in rows)
                direct, seq = passed["direct"], passed["sequential"]
                def total(key):
                    return sum(r[key] for r in rows)
                print(panel, n, arm, len(correct), wrong, sum(r[":held"] == ":checked" for r in rows),
                      sum(r[":wide"] == ":checked" for r in rows), len(correct-direct), len(direct-correct),
                      len(correct-seq), len(seq-correct), total(":rounds"), sum(len(r[":added"]) for r in rows),
                      total(":work"), total(":solve"), total(":oracle"),
                      total(":work")-total(":solve")-total(":oracle"), total(":judge"),
                      round(total(":cpu-us")/1e6, 3), round(total(":elapsed-us")/1e6, 3),
                      dict(Counter(r[":status"] for r in rows)))


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("prefix")
    summarize(cli.parse_args().prefix)

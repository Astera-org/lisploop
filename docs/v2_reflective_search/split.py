"""Check every split admission path and price, then pair its stream outcomes."""

import argparse
import csv
from pathlib import Path
import runpy
import sys

HERE = Path(__file__).resolve().parent
TOOLS = runpy.run_path(str(HERE / "factor.py"))
LIB, RECORD, IMPROVES = (TOOLS[k] for k in ("LIB", "RECORD", "improves"))
TALLY, LOAD, BASE = (LIB[k] for k in ("tally", "load", "BASE"))


def audit_vector(raw, summary, cap, size=64):
    assert len(raw) == size
    assert all(0 <= item[2] <= cap for item in raw)
    counts = RECORD(summary)
    assert counts[":search"] == sum(t[2] for t in raw)
    assert all(counts[k] == sum(item[0] == state for item in raw)
               for k, state in ((":right", ":checked"), (":wrong", ":wrong"), (":skipped", ":skipped")))
    return counts[":skipped"]


def audit_path(path, cap=1_000_000, size=64):
    choices = 0
    for fields in path:
        pair = RECORD(fields)
        if ":keep" not in pair:
            continue
        assert not pair[":incumbent"]
        full, alt = pair[":trials-with"], pair[":trials-without"]
        extra = audit_vector(full, pair[":with"], cap, size)
        assert not audit_vector(alt, pair[":without"], cap, size)
        if extra:
            # Early termination must already have a witnessed loss.
            assert pair[":mode"] == ":groups"
            rank = {":checked": 1, ":miss": 0, ":wrong": -1}
            assert any(a[0] in rank and rank[a[0]] < rank[b[0]] for a, b in zip(full, alt))
        assert bool(pair[":keep"]) == (not extra and IMPROVES(full, alt))
        choices += 1
    return choices


def seconds(row):
    return float(row[":cpu"].replace("d", "e"))


def pair(folder, order, scope, tag, baseline):
    stem = f"split1-{order}-{scope}"
    live, fresh = (LOAD(folder / f"{stem}-{mode}") for mode in ("live", "fresh"))
    control = (f"{tag}-{order}-bank-same" if scope == "only" else
               f"{tag.replace('Groups', 'Pair').replace('groups', 'pair')}-{order}-bank")
    old = LOAD(baseline / control)
    ref, now, plain = (TALLY(records, order) for records in (old, live, fresh))
    # Initial proposals, every group trial and sweep, admission, full
    # independent recheck, and all stream statuses and prices must match.
    assert live[:3] == fresh[:3] and live[4:] == fresh[4:]
    a, b = live[3], fresh[3]
    assert a[":path"] == b[":path"] and a[":trials"] == b[":trials"]
    assert a[":archive"] == b[":archive"] and a[":hits"] > 0 and a[":misses"] > 0
    assert not (b[":hits"] or b[":misses"])
    assert a[":work"] - a[":vetting"] == b[":work"] - b[":vetting"]
    decisions = audit_path(a[":path"])
    review = live[4]
    general, witness = set(review[":general"]), set(review[":witness"])
    assert general | witness == set(RECORD(live[2][":finish"])[":active"])
    assert (scope == "bank") or not general
    pairs = [(x, y) for x, y in zip(old[-193:-1], live[-193:-1])
             if x[":result"] == y[":result"] == ":checked"]
    return [order, scope, old[3][":archive"], a[":archive"], len(general), len(witness),
            ref["active"], now["active"], ref["panel"], now["panel"], decisions, a[":hits"], a[":misses"],
            ref["vetting"], plain["vetting"], now["vetting"], now["training"], seconds(b), seconds(a),
            ref["right"], ref["wrong"], now["right"], now["wrong"],
            now["right"] - len(pairs), ref["right"] - len(pairs),
            sum(x[":work"] for x, _ in pairs), sum(y[":work"] for _, y in pairs),
            ref["paid"], now["paid"]]


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder", type=Path)
    cli.add_argument("--original", type=Path, default=BASE)
    args = cli.parse_args()
    writer = csv.writer(sys.stdout, delimiter="\t", lineterminator="\n")
    writer.writerow("seed view prior_archive archive ordinary witness prior_scope scope prior_panel panel decisions "
                    "hit miss prior_vetting fresh_vetting vetting training fresh_cpu cpu prior_checked prior_wrong "
                    "checked wrong gain loss prior_both both prior_paid paid".split())
    for tag, _, orders in LIB["RUNS"]:
        for order in orders:
            for view in ("only", "bank"):
                writer.writerow(pair(args.folder, order, view, tag, args.original))

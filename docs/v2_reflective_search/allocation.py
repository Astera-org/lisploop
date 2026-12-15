"""Rebuild and pair the two-view admission experiments with their controls."""

from argparse import ArgumentParser
from pathlib import Path
import runpy

TOOLS = runpy.run_path(str(Path(__file__).with_name("groups.py")))
BASE, load, tally = (TOOLS[k] for k in ("BASE", "load", "tally"))


def trial(data, name, order):
    source = data / name
    rows = load(source)
    result = tally(rows, order)
    return rows, result


def compare(data):
    print("First campaign. Gains and losses compare to proposing only for the packed bank.")
    print("order offer_first general bank overlap active panel vetting training recheck stream_checked "
          "stream_wrong gain loss search paid")
    for tag, baseline, orders in TOOLS["RUNS"]:
        for seed in orders:
            stem = f"{tag.replace('Groups', 'Pair').replace('groups', 'pair')}-{seed}"
            old, ref = trial(BASE, f"{tag}-{seed}-bank-same", seed)
            def print_stats(label, result, general, bank):
                assert len(general | bank) == result["active"]
                gains = sum(a != ":checked" and b == ":checked"
                            for a, b in zip(ref["verdicts"], result["verdicts"]))
                losses = gains - result["right"] + ref["right"]
                print(seed, label, len(general), len(bank), len(general & bank), result["active"],
                      result["panel"], result["vetting"], result["training"], result["recheck"],
                      result["right"], result["wrong"], gains, losses, result["search"], result["paid"])
            print_stats("bank-only", ref, set(), set(TOOLS["record"](old[2][":finish"])[":active"]))
            for first in ("bank", "general"):
                events, result = trial(data, f"{stem}-{first}", seed)
                controls = result["start"]
                views = dict(controls[":views"])
                assert controls[":channel"] == ":paired" and controls[":initial"] == ref["start"][":initial"]
                assert views[":witness"] == ref["start"][":joint"] and len(views) == 2
                assert [x[1:] for x in result["sets"] if x[0] == ":witness"] == list(ref["sets"])
                assert events[0][":order"][0] == (":witness" if first == "bank" else ":general")
                if first == "bank":
                    before, offers = views, result["sets"]
                else:
                    assert views == before and sorted(result["sets"]) == sorted(offers)
                review = events[4]
                print_stats(first, result, set(review[":general"]), set(review[":witness"]))


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("folder", type=Path)
    compare(cli.parse_args().folder)

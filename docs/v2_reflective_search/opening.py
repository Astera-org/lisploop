"""Recheck three nominations on the remaining development orders."""
from argparse import ArgumentParser
from pathlib import Path
import csv
import lzma
import runpy
import sys

HERE = Path(__file__).resolve().parent
R = runpy.run_path(str(HERE / "rescue.py"))
P, LOAD, RECORD, parse = (R[k] for k in ("P", "LOAD", "RECORD", "parse"))


def table(folder, prior):
    report = csv.writer(sys.stdout, delimiter="\t", lineterminator="\n")
    report.writerow(("seed arm opening omit accepted panel decisions names cold cold_wrong selected selected_wrong "
                     "fees recheck cpu_us checked wrong gain loss prior_both both search paid").split())
    for seed in (7816, 4099, 7117, 8461):
        for arm in ("plain", "all", "trim"):
            stem = f"opening-{seed}-base-{arm}"
            rows = LOAD(folder / stem)
            prior_run = LOAD(prior / f"served-{seed}-only-1")
            log = folder / f"{stem}.log"
            with (log.open() if log.is_file() else lzma.open(str(log) + ".xz", "rt")) as src:
                text = src.read()
            opening, cuts, accepted = (), [], 0
            if arm == "plain":
                assert not text
                assert rows[1] == prior_run[1] and rows[-4] == RECORD(prior_run[2][":finish"])
                assert rows[2:-4] == [RECORD(r) for r in prior_run[3][":path"][:-1]]
                assert rows[-2][":full"] == prior_run[4][":verdicts"]
                ref = rows[-1][":scores"]
                initial, old = rows[0], RECORD(rows[1][":start"])
            else:
                trace = parse(text)
                opening = trace[':bid']
                trial = RECORD(rows[1][":start"])
                assert rows[0] == initial and trial[":groups"] == (opening, *old[":groups"])
                assert rows[2][":name"] == opening
                accepted = int(bool(rows[2][":keep"]))
                for info in map(RECORD, trace[":trace"]):
                    assert arm == "trim"
                    if info[":omit"]:
                        assert info[":omit"] == max(info[':scores'], key=lambda t: t[2])[0]
                        cuts.append(info[":omit"])
                full = {nm for group in old[":groups"] for nm in group}
                assert set(opening) <= full and not set(opening).intersection(cuts)
                if not cuts:
                    assert set(opening) == full
            summary, _ = P["audit"](folder, seed, "base", prior, None, stem, reference=ref)
            report.writerow([seed, arm, len(opening), ",".join(cuts), accepted, *summary[2:]])


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--prior", type=Path)
    args = parser.parse_args()
    table(args.folder, args.prior or args.folder.parent / "served")

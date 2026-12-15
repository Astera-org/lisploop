"""Credit the learned-function consumer separately from the linear route."""
from collections import defaultdict
import csv
import lzma
from pathlib import Path
import sys


def write(file, rows):
    with file.open("w") as handle:
        w = csv.DictWriter(handle, fieldnames=list(rows[0]), delimiter="\t", lineterminator="\n")
        w.writeheader()
        w.writerows(rows)


def total(r):
    return int(r["cells"]) + int(r["verify"])


def paired(name, method, before, after):
    right = lambda r: r["review"] == "solved" and r["truth"] == "checked"
    wrong = lambda r: r["review"] == "solved" and r["truth"] == "wrong"
    used = lambda r: r["winner"] == "callback"
    trials = list(zip(before, after, strict=True))
    assert all((a["state"], a["id"]) == (b["state"], b["id"]) for a,b in trials)
    common = [(a,b) for a,b in trials if right(a) and right(b)]
    wins = [b for a,b in trials if right(b) and not right(a)]
    return dict(panel=name, mode=method, n=len(trials), checked=sum(map(right, after)),
                wrong=sum(map(wrong, after)), gained=len(wins),
                lost=sum(map(right, before))-len(common),
                added=sum(wrong(b) and not wrong(a) for a,b in trials),
                removed=sum(wrong(a) and not wrong(b) for a,b in trials),
                paid=sum(map(total, after)), saved=sum(total(a)-total(b) for a,b in trials),
                common=len(common), common_saved=sum(total(a)-total(b) for a,b in common),
                visited=sum(int(r["paid"])>0 for r in after),
                trace_cost=sum(int(r["paid"]) for r in after),
                offers=sum(int(r["held"]) for r in after),
                used=sum(map(used, after)), accepted=sum(used(r) and right(r) for r in after),
                impostors=sum(used(r) and wrong(r) for r in after), new=sum(map(used,wins)))


def main(out):
    totals, changes = [], []
    for folder in ("challenge", "nested"):
        with lzma.open(out / folder / "probes.tsv.xz", "rt") as f:
            rows = list(csv.DictReader(f, delimiter="\t"))
        assert len(rows) == 16 * (384 if folder=="challenge" else 300)
        by_key = defaultdict(lambda: defaultdict(list))
        for r in rows:
            for key in (folder, folder+"/"+r["state"]):
                by_key[key][r["mode"]].append(r)
        for key, methods in by_key.items():
            for m, r in methods.items():
                base = "native" if m in ("native", "trace") else "select"
                totals.append(paired(key, m, methods[base], r))
                if key != folder or m==base:
                    continue
                for a,b in zip(methods[base], r, strict=True):
                    if (a["truth"],a["review"]) != (b["truth"],b["review"]) or b["winner"]=="callback":
                        changes.append(dict(panel=folder, model=a["state"], problem=a["id"], mode=m,
                                            before=a["truth"], after=b["truth"], status=b["review"],
                                            winner=b["winner"], saved=total(a)-total(b),
                                            first=a["program"], program=b["program"]))
    write(out/"paired.tsv", totals)
    write(out/"changes.tsv", changes)


if __name__=="__main__":
    main(Path(sys.argv[1]))

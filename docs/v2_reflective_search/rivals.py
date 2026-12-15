"""Report a paid extra diagnostic on accepted answers. No oracle feedback."""
import argparse
from collections import Counter
import csv
import lzma
from pathlib import Path


def read(prefix, order, kind):
    p = prefix / f"rivals-{order}-{kind}.tsv"
    with (p.open() if p.exists() else lzma.open(str(p)+".xz", "rt")) as f:
        rows = list(csv.DictReader(f, delimiter="\t"))
    assert len(rows) == 576
    for r in rows:
        assert int(r["search"]) <= 5000000 and r["verdict"] in ("missing", "checked", "wrong")
        for key in ("same", "before", "after"):
            assert (r[key] == "skip") == (r["verdict"] == "missing")
            assert (r[key] == "rival") == (r[key + "-rival"] != "nil")
            assert 0 <= int(r[key+"-work"]) <= 1250000
    return rows


def report(directory):
    print("base = checked and wrong, then surviving checked and wrong after abstaining on a rival")
    print("order acquisition sample rule checked wrong kept errors lost prevented cutoff additional_cells")
    for n in (4195, 1877):
        for kind in ("off", "both"):
            rows = read(directory, n, kind)
            for sample, size in (("validation", 192), ("stream", 384)):
                data = [r for r in rows if r["sample"] == sample]
                assert [int(r["id"]) for r in data] == list(range(size))
                base = Counter(r["verdict"] for r in data)
                for key in ("same", "before", "after"):
                    kept = Counter(r["verdict"] for r in data if r[key] != "rival")
                    print(n, kind, sample, key, base["checked"], base["wrong"], kept["checked"],
                          kept["wrong"], base["checked"] - kept["checked"], base["wrong"] - kept["wrong"],
                          sum(r[key] == "cutoff" for r in data), sum(int(r[key+"-work"]) for r in data))


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder", type=Path)
    report(cli.parse_args().folder)

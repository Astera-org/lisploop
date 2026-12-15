"""Cross-check access to examples and prices in two oracle strategies."""
import csv
import lzma
from pathlib import Path
import runpy
import sys

here = Path(__file__).resolve().parent
old = runpy.run_path(str(here / "cegis.py"))
out = csv.writer(sys.stdout, delimiter='\t', lineterminator='\n')
out.writerow("group n method checked wrong rounds added work oracle judge gains losses".split())


def compare(label, n, get):
    before = None
    for mode in ("counterexample", "batch"):
        result = list(get(mode))
        assert all(0 <= k-1 <= extras <= 7 and 0 <= oracle <= cost
                   for _, k, extras, cost, oracle, _ in result)
        checked = {i for i, (verdict, *_) in enumerate(result) if verdict == 1}
        wrong = {i for i, (verdict, *_) in enumerate(result) if verdict == -1}
        if before is None:
            before = checked
        out.writerow([label, n, mode, len(checked), len(wrong),
                      *(sum(row[f] for row in result) for f in range(1,6)),
                      len(checked-before), len(before-checked)])


def verify(prefix):
    for panel in ("catalog","stream"):
        for n in (3,5,10):
            names = []
            def cases(mode):
                rows = old["load"](f"{prefix}-{panel}-{n}-{mode}")
                old["verify"](rows, panel, mode, n)
                names.append([r[":name"] for r in rows])
                for r in rows:
                    v = 1 if r[":held"] == r[":wide"] == ":checked" else -int(":wrong" in (r[":held"], r[":wide"]))
                    yield v, r[":rounds"], len(r[":added"]), r[":work"], r[":oracle"], r[":judge"]
            compare(panel,n,cases)
            assert names[0] == names[1]
    for arm in ("cold","pullback"):
        keys = []
        def cases(mode):
            path = Path(f"{prefix}-axis-{arm}-{mode}.txt")
            with path.open() if path.is_file() else lzma.open(str(path)+".xz","rt") as src:
                header = next(src).split()
                names = []
                for line in src:
                    r = dict(zip(header, line.split(" ", len(header)-1), strict=True))
                    names.append((r["rank"],r["id"],r["repeats"]))
                    assert r["arm"] == arm and 0 <= int(r["charged"]) == int(r["cells"]) <= 2_000_000
                    yield ({"sound":1,"wrong":-1}.get(r["verdict"],0),
                           *(int(r[x]) for x in ("rounds","added","charged","oracle","judge")))
                keys.append(names)
        compare("axes-"+arm,6,cases)
        assert keys[0] == keys[1] and len(set(keys[0])) == len(keys[0]) == 228


if __name__ == "__main__":
    verify(sys.argv[1])


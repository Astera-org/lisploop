"""Separate consumer type instantiation and relational search on the original X5 panel."""
from argparse import ArgumentParser
from itertools import product
from pathlib import Path
import runpy

lib = runpy.run_path(str(Path(__file__).with_name("service-report.py")))
read, write = lib["read"], lib["write"]
conditions = ("direct", "scope", "existing", "site")


def main(args):
    orig = read(args.service / "decisions.tsv.xz")
    base = {(r["state"], r["mode"], r["id"]): r for r in orig if r["mode"] in conditions}
    assert len(base) == 8*480*2
    ids = sorted({key[-1] for key in base})
    assert len(ids)==480
    extra, summaries, source, setup = [], [], {}, []
    for key, hour in product(lib["keys"], lib["hours"]):
        k = key + "-" + hour
        for mode in conditions:
            if mode in ("direct", "site"):
                rows = [base[k, mode, i] for i in ids]
            else:
                filename = args.raw / (k + "-" + mode + ".tsv")
                assert not filename.with_suffix(".err").read_bytes()
                rows = read(filename)
                assert len(rows) == 480 and sorted(r["id"] for r in rows) == ids
                extra.extend(rows)
            for r in rows:
                assert (r["state"], r["mode"]) == (k, mode)
                assert r["review"] != "unverified" and r["truth"] in ("checked", "wrong", "miss")
                assert (r["truth"] != "miss") == (r["review"] == "solved")
                assert 0 <= int(r["route"]) <= int(r["cells"]) <= 5000000
                assert not any(int(r[v]) for v in ("reuse", "empty", "calls", "bodies"))
                if mode in ("scope", "direct"):
                    assert not int(r["route"])
                matched = "direct" if mode in ("direct", "existing") else "site"
                assert all(r[v] == base[k, matched, r["id"]][v] for v in ("names", "higher", "setup"))
            source[key, hour, mode] = {r["id"]:r for r in rows}
            setup.append(dict(state=key, hour=hour, mode=mode, setup=max(int(r["setup"]) for r in rows)))
    for hour in lib["hours"]:
        for tag, names in [*((k,[k]) for k in lib["keys"]), ("all",lib["keys"])]:
            def take(m):
                return {(k,i):source[k,hour,m][i] for k in names for i in ids}
            for ref, mode in (("direct","scope"), ("direct","existing"), ("scope","site"),
                              ("existing","site"), ("direct","site")):
                summary = lib["summarize"](take(mode),take(ref),dict(hour=hour,state=tag,base=ref,mode=mode))
                summaries.append(summary)
    args.out.mkdir(exist_ok=True, parents=True)
    for name, data in (("scope.tsv.xz", extra), ("effects.tsv", summaries), ("setup.tsv", setup)):
        write(args.out / name, data)
        if args.compare:
            def stable(root):
                return [{k:v for k,v in r.items() if k != "us"} for r in read(root/name)]
            assert stable(args.out)==stable(args.compare)


if __name__ == "__main__":
    p = ArgumentParser(description=__doc__)
    for name in ("raw", "service", "out"):
        p.add_argument(name, type=Path)
    p.add_argument("--compare",type=Path)
    main(p.parse_args())

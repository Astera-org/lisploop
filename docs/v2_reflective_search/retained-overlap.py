"""Identify exact repeated teacher syntax, independently of any solver output."""
import argparse
from pathlib import Path
import runpy
from collections import Counter

D = Path(__file__).resolve().parent
A = runpy.run_path(str(D / "retained-report.py"))


def syntax(seed):
    result = {}
    for i,(panel,(module,n,suites)) in enumerate(A["panels"].items()):
        gen = runpy.run_path(str(D / ("make-"+module+".py")))
        generator = gen.get("tasks",gen.get("problems"))
        for form in generator(seed+i):
            item = dict(zip(form[::2],form[1::2],strict=True))
            suite = item.get(":kind",item.get(":case"))[1:]
            key = panel,suite,item[":id"]
            assert key not in result and suite in suites and 1<=key[2]<=n
            args = (":left",":right") if panel=="pairs" else (":start",":body")
            result[key] = (suite,)+tuple(item[x] for x in args)
    assert len(result)==1184
    return result


def categories():
    acquisition = set(syntax(20261230).values())
    pilot = set(syntax(20270104).values())
    sample = syntax(20270317)
    counts = Counter(sample.values())
    rows = []
    for (panel,suite,i),body in sorted(sample.items()):
        rows.append(dict(panel=panel,suite=suite,id=i,earlier=int(body in acquisition),
                         development=int(body in pilot),multiplicity=counts[body]))
    return rows


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("dest",type=Path)
    p.add_argument("--results",type=Path)
    a = p.parse_args()
    a.dest.mkdir(parents=True,exist_ok=True)
    rows = categories()
    A["write"](a.dest/"teachers.tsv",rows)
    seen = {(r["panel"],r["suite"],r["id"]) for r in rows if r["earlier"] or r["development"]}
    print(len(rows),len(seen),"overlap",sum(r["multiplicity"]>1 for r in rows),"repeated")
    if a.results:
        db, keys = A["collect"](a.results,2)
        rest = [s for s in keys if s not in seen]
        assert len(rest)+len(seen)==len(rows)
        report = [A["group"](db,subset,label,arm+"-fresh",arm+"-"+m)
                  for label,subset in (("different",rest),("overlap",sorted(seen))) if subset
                  for arm in A["arms"] for m in A["modes"]]
        A["write"](a.dest/"overlap.tsv",report)


if __name__ == "__main__":
    main()

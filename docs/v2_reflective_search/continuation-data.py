"""Draw the two reserved hidden-function sets before service."""
from argparse import ArgumentParser
from contextlib import redirect_stdout
import io
import json
from pathlib import Path
import runpy
from types import SimpleNamespace

HERE=Path(__file__).resolve().parent
BUILD=runpy.run_path(str(HERE/"make-latent.py"))
DRAWS={"fourth":20271201,"fifth":20271215}


def try_count(old,source):
    for n in range(16,0,-1):
        pool=list(old)
        try:
            for seed in DRAWS.values():
                pool.extend(BUILD["population"](source,n,seed,pool))
        except AssertionError as e:
            if not (e.args and isinstance(e.args[0],tuple) and len(e.args[0])==3):
                raise
            print(n,"failed in",*e.args[0])
            continue
        return n
    raise ValueError("No complete common draw")


def draw(kernel, out):
    data=HERE/"results"
    exclude=[data/"latent"/k/"data" for k in ("pilot","first","second")]
    exclude.append(data/"required"/"third"/"data")
    source=runpy.run_path(str(kernel/"gates/make-x6-transfer.py"))
    old=[r for folder in exclude for r in json.loads((folder/"recipes.json").read_text())]
    seen={r["fingerprint"] for r in old}
    n=try_count(old,source)
    for group,seed in DRAWS.items():
        dest=out/group/"data"
        BUILD["main"](SimpleNamespace(kernel=kernel,exclude=exclude,seed=seed,n=n,dest=dest))
        new={r["fingerprint"] for r in json.loads((dest/"recipes.json").read_text())}
        assert not seen&new and len(new)==6*n
        print(group, seed, len(new), len(seen))
        seen.update(new)
        exclude.append(dest)


if __name__=="__main__":
    p=ArgumentParser(description=__doc__)
    for k in ("kernel","out"):
        p.add_argument(k,type=Path)
    o=p.parse_args()
    o.out.mkdir(parents=True)
    with (o.out/"sizes.txt").open("w") as f,redirect_stdout(f):
        draw(o.kernel,o.out)

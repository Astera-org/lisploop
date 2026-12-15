"""Verify that the evidence repairs preserve the decisions of the model pricing study."""
from argparse import ArgumentParser
from pathlib import Path
import runpy

R = runpy.run_path(str(Path(__file__).resolve().with_name("rotations.py")))
M = R["M"]


def compare(a, b, arm, seed):
    name = arm + str(seed)
    reference, p, _ = R["verified"](a, name, seed, arm != "basic")
    revision, q, cpu = R["verified"](b, name, seed, arm != "basic")
    assert p == q and reference != revision and p["confirm_model"] == (arm == "confirm")
    u, v = (R["path"](f,name) for f in (a,b))
    for key in ("events", *M["PHASES"]):
        def normalized(folder, identity):
            data = M["canonical"](folder/(key+".sexp"))
            return [line.replace(identity.encode(),b"training-id") for line in data]
        x,y = normalized(u,reference), normalized(v,revision)
        assert len(x)==len(y)
        for i,(old,new) in enumerate(zip(x,y),1):
            assert old==new, (name,key,i)
        if key=="events":
            n = len(x)
    return dict(run=name, identical_jobs=n, releases=len(M["PHASES"]), cpu=cpu,
                reference=reference, revision=revision)


if __name__=="__main__":
    p = ArgumentParser(description=__doc__)
    for arg in ("source","after","dest"):
        p.add_argument(arg,type=Path)
    p.add_argument("--pack",type=Path)
    o = p.parse_args()
    cases = [(a,s) for a in ("basic","rel") for s in M["SEEDS"]]
    rows = [compare(o.source,o.after,arm,seed) for arm,seed in cases+[("confirm",10193)]]
    M["save"](o.dest,rows)
    if o.pack:
        o.pack.mkdir(parents=True,exist_ok=True)
        for r in rows:
            M["RR"]["X5"]["pack"](R["path"](o.after,r["run"]), o.pack/("tested-"+r["run"]+".tar.xz"),
                                   M["PHASES"],training_only=True)

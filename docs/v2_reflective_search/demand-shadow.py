"""Compare the charged-return and charged-discard experiments.
Include all tasks in each comparison, including identical pairs.
"""
import argparse
from pathlib import Path
import runpy

def compare(node, names, keys, sections=False):
    read, stats = keys["inspect"], keys["stats"]
    groups = {}
    for source in sorted((node/"visits").glob("*.tsv")):
        for r in read(source):
            case = groups.setdefault((r["suite"],r["dictionary"],r["i"]), {})
            assert r["method"] not in case
            case[r["method"]] = r
    assert groups
    out = []
    scopes = [()] + (sorted({k[:2] for k in groups}) if sections else [])
    for first,last in names:
        for scope in scopes:
            pairs = [(g[first],g[last]) for k,g in groups.items() if not scope or k[:2] == scope]
            ent = stats("/".join((first,*scope)), last, pairs)
            ent.update(different_cost=sum(a["work"]!=b["work"] for a,b in pairs),
                       prior_work=sum(int(a["work"]) for a,b in pairs),
                       prior_checked=sum(keys["ok"](a) for a,b in pairs),
                       prior_wrong=sum(keys["wrong"](a) for a,b in pairs))
            out.append(ent)
    return out

def check(root,previous,keys):
    read=keys["inspect"]
    visits={p.name for p in (root/"visits").glob('*.tsv')}
    assert visits=={p.name for p in (previous/"visits").glob('*.tsv')}
    for f in visits:
        before=read(previous/"visits"/f)
        subset=[r for r in read(root/"visits"/f) if r["method"] in ("off","feedback","t")]
        if before!=subset:
            raise ValueError(f"Competitor decisions changed in {f}")
    for plain,mode in (("shadow","feedback"),("shadow-all","t")):
        for f in visits:
            rows=read(root/"visits"/f)
            cases={}
            for r in rows:
                if r["method"]==plain:
                    assert r["d-hit"]=="0"
                cases.setdefault(r["i"],{})[r["method"]]=r
            for i,g in cases.items():
                if mode not in g:
                    assert plain not in g
                    continue
                if not keys["installed"](g[mode]):
                    assert {**g[mode],"method":plain}==g[plain], (f,i,mode)

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("node",type=Path)
    p.add_argument("--sections", action="store_true")
    p.add_argument("--verify",type=Path)
    p.add_argument("--contrasts",nargs="+",default=["shadow/feedback","shadow-all/t",
                                                       "skip/only","skip/priority","only/priority"])
    o=p.parse_args()
    keys=runpy.run_path(str(Path(__file__).with_name("demand-service.py")))
    if o.verify:
        check(o.node,o.verify,keys)
    summary=compare(o.node,[x.split('/') for x in o.contrasts],keys,o.sections)
    keys["write"](o.node/"contrasts.tsv",summary)

if __name__=="__main__":
    main()

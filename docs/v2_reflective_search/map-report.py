"""Check map procedure service, spending and interference on matched tasks."""
import argparse
from itertools import product
from pathlib import Path
import runpy

D = Path(__file__).resolve().parent
S = runpy.run_path(str(D / "isolated.py"))
read = runpy.run_path(str(D / "inactive.py"))["load"]
TAGS = ("quotientCalls","placed","quotedMaps","reservedMaps","noMaps","boundedMaps","boundedQuote")
FAMILIES = ("clock","stride","length","even-odd","mirror","negative","pad","running","point","reverse")


def load(folder, tag):
    data = {}
    for t in read(folder/(tag+".tsv")):
        key = (t["family"],int(t["rows"]),int(t["cap"]),int(t["hint"]))
        assert key not in data
        assert t["verdict"] in ("checked","wrong","miss")
        assert 0<=int(t["excess"])<=int(t["maps"])<=int(t["paid"])<=key[2]
        if int(t["attempts"])==0:
            assert int(t["first"])==-1 and not int(t["maps"])
        else:
            assert 0<=int(t["first"])<=int(t["paid"])
        if tag.startswith("bounded"):
            assert not int(t["excess"])
        if tag=="noMaps":
            assert not int(t["attempts"])
        data[key] = {k:v for k,v in t.items() if k!="hint"}
    assert set(data)==set(product(FAMILIES,(6,24),S["CAPS"],(0,1)))
    return data


def run(o):
    totals,changes = [],[]
    base = load(o.raw,TAGS[0])
    for tag in [*TAGS,*o.extra]:
        data = load(o.raw, tag)
        for hint in (0,1):
            for cap in (0,*S["CAPS"]):
                rows = [(data[t],data[t[:3]+(0,)],base[t[:3]+(0,)]) for t in data
                        if t[3]==hint and t[2]==(cap or t[2])]
                tested = [r[0] for r in rows]
                totals.append(dict(solver=tag,hint=hint,cap=cap,n=len(tested),
                    checked=sum(t["verdict"]=="checked" for t in tested),
                    wrong=sum(t["verdict"]=="wrong" for t in tested),
                    affected=sum(r!=s for r,s,_ in rows),
                    changes=sum(r["verdict"]!=s["verdict"] for r,s,_ in rows),
                    baseline_losses=sum(s["verdict"]=="checked"!=r["verdict"] for r,_,s in rows),
                    baseline_gains=sum(r["verdict"]=="checked"!=s["verdict"] for r,_,s in rows),
                    attempts=sum(int(t["attempts"]) for t in tested),
                    over=sum(int(t["excess"])>0 for t in tested),
                    excess=sum(int(t["excess"]) for t in tested),
                    peak=max(int(t["excess"]) for t in tested),
                    maps=sum(int(t["maps"]) for t in tested),paid=sum(int(t["paid"]) for t in tested)))
                if not cap:
                    for r,_,s in rows:
                        if r["verdict"]!=s["verdict"]:
                            changes.append(dict(solver=tag,hint=hint,family=r["family"],rows=r["rows"],
                                cap=r["cap"],before=s["verdict"],after=r["verdict"],
                                old_attempts=s["attempts"],new_attempts=r["attempts"]))
    o.out.mkdir(exist_ok=True,parents=True)
    S["write"](o.out/"service.tsv",totals)
    S["write"](o.out/"versus-empty.tsv",changes)


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("raw",type=Path)
    p.add_argument("out",type=Path)
    p.add_argument("--extra",action="append",default=[])
    run(p.parse_args())

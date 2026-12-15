"""Identify where rejecting an impossible placement changes search."""
import argparse
from pathlib import Path
import runpy

D = Path(__file__).resolve().parent
S = runpy.run_path(str(D / "isolated.py"))
read = runpy.run_path(str(D / "inactive.py"))["load"]
rank = {"checked":1,"miss":0,"wrong":-1}


def cases(row):
    return list(zip(row["verdicts"].split(","),map(int,row["costs"].split(",")),
                    map(int,row["uses"].split(",")),strict=True))


def details(before,after,out):
    totals = []
    moves = []
    data = read(after/"projection.tsv")
    for cap in S["CAPS"]:
        for kind in ("lifted","other","all-lifted","all-other"):
            totals.append(dict(cap=cap,kind=kind))
            line = totals[-1]
            rows = [r for r in data if r["kind"]==kind and int(r["cap"])==cap]
            for k in ("plans","opened","disproved","projection","prior","paid","caller_saved",
                      "service_saved","better","worse","pass_before","pass_after","uses_before","uses_after"):
                line[k] = sum(int(r[k]) for r in rows)
            sample = []
            for seed in S["SEEDS"]:
                name = f"{seed}-branch-{cap}.tsv"
                base,new = (read(k/"raw"/name) for k in (before,after))
                assert cases(base[0])==cases(new[0])
                for a,b in zip(base,new,strict=True):
                    if a["kind"]!=kind:
                        continue
                    assert a["names"]==b["names"] and a["kind"]==b["kind"]
                    for i,(initial,plain,projected) in enumerate(zip(cases(base[0]),cases(a),cases(b),strict=True)):
                        key = plain[0]!=projected[0] or plain[2]!=projected[2]
                        sample.append((initial,plain,projected))
                        if key:
                            moves.append(dict(seed=seed,cap=cap,kind=kind,names=a["names"],position=i,
                                incumbent=initial[0],before=plain[0],after=projected[0],
                                used_before=plain[2],used_after=projected[2],saved=plain[1]-projected[1]))
            assert len(sample)==64*len(rows)
            line["changed_uses"] = sum(a[2]!=b[2] for _,a,b in sample)
            line["restored"] = sum(rank[a[0]]<rank[b[0]]==rank[s[0]] for s,a,b in sample)
            line["called_saved"] = sum(a[1]-b[1] for _,a,b in sample if b[2])
            line["uncalled_saved"] = sum(a[1]-b[1] for _,a,b in sample if not b[2])
            assert line["service_saved"]==line["called_saved"]+line["uncalled_saved"]
            assert line["better"]==sum(rank[a[0]]<rank[b[0]] for _,a,b in sample)
            assert line["worse"]==sum(rank[a[0]]>rank[b[0]] for _,a,b in sample)
    out.mkdir(parents=True,exist_ok=True)
    S["write"](out/"effects.tsv",totals)
    if moves:
        S["write"](out/"changes.tsv",moves)


if __name__=="__main__":
    p = argparse.ArgumentParser(description=__doc__)
    for name in ("before","after","out"):
        p.add_argument(name,type=Path)
    o = p.parse_args()
    details(o.before,o.after,o.out)

"""Summaries of the long experiments from the reconstructed hourly reports."""
import argparse
from collections import Counter, defaultdict
import csv
from pathlib import Path


def read(file):
    with file.open() as f:
        return list(csv.DictReader(f,delimiter="\t"))


def write(file, rows):
    rows=list(rows)
    with file.open("w") as f:
        t = csv.DictWriter(f,fieldnames=list(rows[0]),delimiter="\t",lineterminator="\n")
        t.writeheader()
        t.writerows(rows)


def summarize(root, out):
    out.mkdir(parents=True, exist_ok=True)
    data = root/"returns"
    snapshots = read(data/"snapshots.tsv")
    names = sorted({r["run"] for r in snapshots})
    assert len(snapshots)==2*len(names)
    totals = defaultdict(Counter)
    modes = defaultdict(Counter)
    result=[]
    for name in names:
        curve = read(root/name/"trajectory.tsv")
        assert [int(r["hour"]) for r in curve] == list(range(1,11))
        for row in curve:
            totals[row["hour"]].update({k:int(row[k]) for k in
                "training jobs archived active checked wrong paid since_h01_net_saved".split()})
        for hour in (1,10):
            folder = root/name/f"h{hour:02d}"
            record = curve[hour-1]
            tests = {r["group"]:r for r in read(folder/"recovery.tsv") if r["sample"]=="wide"}
            arms = {r["arm"]:r for r in read(folder/"arms.tsv")}
            assert len(read(folder/"ablations.tsv")) == int(record["active"])
            assert all(record[k]==arms["full"][k] for k in ("checked","wrong","paid"))
            summary = dict(run=name, hour=hour, work=record["training"], archived=record["archived"],
                           active=record["active"], stream_deployed=tests["stream"]["deployed"])
            for group in ("pinned","catalog","stream"):
                for k in ("checked","wrong"):
                    summary[group+"_"+k]=tests[group][k]
            for arm in ("cold","library","full"):
                for k in ("checked","wrong","paid"):
                    summary[arm+"_"+k]=arms[arm][k]
            for k in ("gains","losses","net_saved","common_ratio"):
                summary["since_h01_"+k]=record["since_h01_"+k]
            result.append(summary)
    assert all(r["since_h01_net_saved"]==totals["1"]["paid"]-r["paid"] for r in totals.values())
    write(out/"endpoints.tsv",result)
    write(out/"hours.tsv",(dict(hour=k,**r) for k,r in totals.items()))
    for row in read(data/"visits.tsv"):
        if row["cohort"]=="stream" and row["checkpoint"]=="h10":
            modes[row["by"],row["group"]].update({k:int(row[k]) for k in list(row)[5:]})
    write(out/"visits.tsv",(dict(by=k,group=g,**r) for (k,g),r in sorted(modes.items())))
    for key in ("names","margins"):
        bill=defaultdict(Counter)
        for r in read(data/(key+".tsv")):
            fields = list(r)[2:] if key=="names" else ("gain","loss","paid_saved","strict_on_test")
            t=bill[r["hour"]]
            t.update({k:int(r[k]) for k in fields})
            if key=="margins" and int(r["born"])>1:
                t.update(late_direct=int(int(r["direct"])>0), late_saves=int(int(r["paid_saved"])>0),
                         late_all=int(int(r["direct"])>0 and int(r["paid_saved"])>0 and int(r["strict_on_test"])))
        write(out/(key+".tsv"),(dict(hour=h,**r) for h,r in sorted(bill.items(),reverse=True)))


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("reports",type=Path)
    p.add_argument("out",type=Path)
    o=p.parse_args()
    summarize(o.reports,o.out)

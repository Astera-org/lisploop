"""Joint verdict on old and new judges, and outcomes conditional on a request."""
from collections import Counter,defaultdict
from pathlib import Path
import csv
import sys


def compare(folder):
    counts=defaultdict(Counter)
    candidates=Counter()
    with (folder/"cases.tsv").open() as src:
        for row in csv.DictReader(src,delimiter="\t"):
            method=row["method"]
            old,new=row["old"],row["verdict"]
            assert (old=="miss")==(new=="miss")
            joint="miss" if old=="miss" else "checked" if old==new=="checked" else "wrong"
            for panel in (row["draw"],"all"):
                trial=counts[panel,method]
                for key in ("n",joint,"old_"+old,"fresh_"+new):
                    trial[key]+=1
                if int(row["asks"]):
                    trial["asked_"+joint]+=1
                if row["status"]=="underdetermined" and row["rival"]!="nil":
                    trial["rivals"]+=1
                trial["changed"]+=int(old!=new)
                trial["overlap"]+=int(row["overlap"])
            if method=="finite" and row["status"]=="underdetermined" and row["rival"]!="nil":
                assert int(row["errors"])>=0 and int(row["rival_errors"])>=0
                left,right=(int(row[k])==0 for k in ("errors","rival_errors"))
                candidates["both" if left and right else "original" if left else "rival" if right else "neither"]+=1
    keys=("n old_checked old_wrong fresh_checked fresh_wrong checked wrong miss changed "
          "overlap rivals asked_checked asked_wrong asked_miss").split()
    draws={draw for draw,_ in counts if draw!="all"}
    for (panel,method),trial in sorted(counts.items()):
        assert not trial["overlap"] and trial["n"]==544*(len(draws) if panel=="all" else 1)
        yield [folder.name,panel,method]+[trial[k] for k in keys]+[
            candidates[k] if (panel,method)==("all","finite") else "-"
            for k in ("both","original","rival","neither")]


if __name__=="__main__":
    print("panel draw method n old_checked old_wrong fresh_checked fresh_wrong checked wrong "
          "miss changed overlap rivals asked_checked asked_wrong asked_miss both original rival neither".replace(" ","\t"))
    for arg in sys.argv[1:]:
        for row in compare(Path(arg)):
            print(*row,sep="\t")

"""Post hoc interpretation of two returned terms. Never loaded by the solver."""
from pathlib import Path
from hashlib import sha256
import csv
import json
import sys

def main(folder):
    root=Path(__file__).parent/"results/position-arc/raw/wholeDomain-position-rect-reserve"
    manifest=json.loads((root/"manifest.json").read_text())
    with (root/"tasks.tsv").open() as f:
        rows=list(csv.DictReader(f,delimiter="\t"))
    print("index","phase","pair","height","width","cells","mismatch","matches",sep="\t")
    for index in (37,108):
        name=rows[index]["file"]
        path=folder/name
        assert sha256(path.read_bytes()).hexdigest()==manifest["source"][name]
        data=json.loads(path.read_text())
        for phase in ("train","test"):
            good=0
            for r,pair in enumerate(data[phase]):
                x,y=pair["input"],pair["output"]
                h,w=len(x),len(x[0])
                assert len(y)==h and all(len(row)==w for row in x+y)
                bad=0
                for i,row in enumerate(x):
                    for j,v in enumerate(row):
                        if index==37:
                            pred=3 if sum(x[k][j]!=v for k in range(i+1,h))==1 else 0
                        else:
                            diff=(sum(x[k][j]!=v for k in range(h)),sum(z!=v for z in row))
                            pred=3 if 2 in diff else v
                        bad+=pred!=y[i][j]
                print(index,phase,r,h,w,h*w,bad,int(bad==0),sep="\t")
                good+=bad==0
            assert good==(len(data[phase]) if phase=="train" else int(rows[index]["matches"]))

if __name__=="__main__":
    main(Path(sys.argv[1]))


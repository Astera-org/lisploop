"""Count the original diagnostic errors and cross-check the patched trial."""
from argparse import ArgumentParser
from hashlib import sha256
from pathlib import Path
import runpy

Q = runpy.run_path(str(Path(__file__).with_name("lift-oracle-run.py")))


def compare(a):
    a.methods = Q["METHODS"]
    prefix = b"".join((a.historical/"pairs-0.tsv").read_bytes().splitlines(True)[:1938])
    # Includes the header. The old job aborted just before the first
    # mislabeled conflict. All earlier decisions have to match.
    assert sha256(prefix).hexdigest()=="a3ee8f2f800f36dcfdfc94f936e5075ac7f58cc1567f030c8cee43e7935399a2"
    a.output = a.historical
    before = Q["collect"](a,history=True)
    a.output = a.current
    after = Q["collect"](a)
    assert before.keys()==after.keys()
    rows=[]
    for method in ["all", *Q["METHODS"]]:
        pairs = [(x,after[k]) for k,x in before.items() if method in ("all",k[1])]
        def count(status,at):
            return sum(pair[at]["verdict"]==status for pair in pairs)
        rows.append(dict(method=method,n=len(pairs),
            inconsistent=count("inconsistent",0),prior=count("sound",0),checked=count("sound",1),
            wrong_before=count("impostor",0),wrong_after=count("impostor",1),
            gained=sum(x["verdict"]!="sound" and y["verdict"]=="sound" for x,y in pairs),
            lost=sum(x["verdict"]=="sound" and y["verdict"]!="sound" for x,y in pairs),
            saved=sum(int(x["paid"])-int(y["paid"]) for x,y in pairs),
            changed=sum(x["verdict"]!=y["verdict"] for x,y in pairs)))
    failures=[dict(panel=p,suite=s,i=i,method=m,former=x["status"],prior=x["verdict"],
                   now=after[k]["verdict"],labels=x["labels"],rounds=x["rounds"])
              for k,x in before.items() for (p,s,i),m in [k] if x["verdict"]=="inconsistent"]
    write=Q["driver"]["write"]
    write(a.output/"repair.tsv",rows)
    write(a.output/"incidents.tsv",failures)


if __name__=="__main__":
    p=ArgumentParser(description=__doc__)
    p.add_argument("historical",type=Path)
    p.add_argument("current",type=Path)
    p.add_argument("--shards",type=int,default=2)
    p.add_argument("--budget",type=int,default=5_000_000)
    compare(p.parse_args())

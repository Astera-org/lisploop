"""Challenge proposed programs on further inputs. All original inputs are removed in Lisp."""
import argparse
from csv import DictReader
from itertools import product
from pathlib import Path
import subprocess

D=Path(__file__).resolve().parent
ref=D/"results"/"requirements"/"selection"


def emit(x):
    return str(x) if isinstance(x,int) else "("+ " ".join(map(emit,x))+")"


def sample(name,wide):
    pair=name=="x7-z_min"
    alphabet=range(-2,2) if wide else range(4)
    if name=="c111" and wide:
        alphabet=range(11,15)
    low=0 if pair else 2 if name=="c031" else 3 if name=="c054" else 1
    arrays=[xs for size in range(low,4 if pair else 6) for xs in product(alphabet, repeat=size)]
    return product(arrays,repeat=2 if pair else 1)


def run(tree,out,source,methods):
    out.mkdir(parents=True)
    inputs=out/"programs.sexp"
    with (source/"service-decisions.tsv").open() as rows,inputs.open("w") as stream:
        for row in DictReader(rows,delimiter="\t"):
            if (row["old-method"]!="guarded" or row["method"] not in methods
                  or row["old-verdict"]=="sound" or row["verdict"]!="sound"):
                continue
            key=row["name"]
            marker="large" if key=="c111" else "signed"
            groups=" ".join(f"(:{tag} {emit(sample(key,wide))})" for wide,tag in enumerate(["small",marker]))
            lib="t" if row["dictionary"]=="lib" else "nil"
            print(f'("{row["suite"]}" {key} :{row["method"]} {row["program"]} ({groups}) {lib})',file=stream)
    with (out/"gains.tsv").open("w") as stream:
        subprocess.run(["sbcl","--script",D/"selection-gains.lisp",inputs],
                       cwd=tree/"v2",stdout=stream,check=True)


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("tree",type=Path)
    p.add_argument("folder",type=Path)
    p.add_argument("--source",type=Path,default=ref)
    p.add_argument('--methods',nargs='+',default=['source','source-full'])
    o=p.parse_args()
    run(o.tree.resolve(),o.folder.resolve(),o.source.resolve(),o.methods)

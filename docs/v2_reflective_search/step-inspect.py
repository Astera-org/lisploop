"""Replay both sides of every change in checked, wrong or missing on the last draw."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import runpy
import subprocess
import tempfile

D = Path(__file__).resolve().parent
R = runpy.run_path(str(D/"step-report.py"))


def main(o):
    table = R["load"](o.raw, ("ordinary","prefix","predicate"))
    verify = runpy.run_path(str(o.states.resolve()/"v2/gates/x5.py"))["verify_checkpoint"]
    with tempfile.TemporaryDirectory() as directory:
        source = Path(directory)/"requests.sexp"
        with source.open("w") as file:
            for name in R["P"]["NAMES"]:
                for key in R["P"]["KEYS"]:
                    base = o.states.resolve()/"v2/gates/results"/name
                    state = base/(key+".sexp")
                    verify(state)
                    identity = sha256((base/"manifest.json").read_bytes()).hexdigest()
                    print("(", *(json.dumps(str(x),ensure_ascii=False) for x in
                                 (name,key,state,identity)), "(", file=file)
                    for (tag,mark,cap,i), entry in sorted(table.items()):
                        if (tag,mark)!=(name,key) or len({v["verdict"] for v in entry.values()})==1:
                            continue
                        for mode,r in entry.items():
                            case="nil" if mode=="ordinary" else ":"+mode
                            print(f'({i} {cap} {case} :{r["verdict"]} {r["paid"]})',file=file)
                    print("))",file=file)
        subprocess.run(["sbcl","--dynamic-space-size","7500","--script",D/"step-inspect.lisp",
                        o.data.resolve()/"validation.sexp", source],
                       cwd=o.kernel.resolve()/"v2",check=True)


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    for field in ("raw","data","kernel","states"):
        p.add_argument(field,type=Path)
    main(p.parse_args())

"""Check that the directed policy survived removing the blind control.
Run the same solver inputs and a separate copy of each service.
Compare every byte of the reported sessions, including questions and charges.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from subprocess import PIPE, Popen

D=Path(__file__).resolve().parent
ORDER=("dev","20270814","20270828","20271002","20271016")


def replay(kernel, root):
    vm=["sbcl","--dynamic-space-size","7500","--script"]
    rows=[line for line in (root/"sessions.sexp").read_text().splitlines(keepends=True)
          if " :method :separate " in line]
    assert len(rows)==(256 if root.name=="recurrences" else 288)
    solver=vm+[D/"member-study.lisp",root/"input.sexp","5000000","0","288","separate"]
    service=vm+[D/"member-reference.lisp","serve",root/"reference.sexp"]
    def open_process(cmd):
        return Popen(cmd,cwd=kernel/"v2",stdin=PIPE,stdout=PIPE,bufsize=1,text=True)
    n=0
    asked=0
    with open_process(service) as oracle, open_process(solver) as solve:
        try:
            for line in solve.stdout:
                if line.startswith("(:ask "):
                    oracle.stdin.write(line)
                    answer=oracle.stdout.readline()
                    if not answer.startswith("("):
                        raise RuntimeError("Teacher failed")
                    solve.stdin.write(answer)
                    asked+=1
                else:
                    assert line==rows[n], (root,n,line,rows[n])
                    n+=1
            oracle.stdin.close()
            assert n==len(rows) and solve.wait()==0 and oracle.wait()==0
        finally:
            for child in (solve,oracle):
                if child.poll() is None:
                    child.terminate()
    return root.parent.name,root.name,n,asked


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("kernel",type=Path)
    cli.add_argument("full",type=Path)
    cli.add_argument("sparse",type=Path)
    cli.add_argument("--jobs",type=int,default=2)
    opts=cli.parse_args()
    dirs=[(opts.full if i<3 else opts.sparse).resolve()/draw/panel
          for i,draw in enumerate(ORDER) for panel in ("recurrences","pairs")]
    print("draw\tpanel\tidentical\treplies")
    with ThreadPoolExecutor(max_workers=opts.jobs) as pool:
        for fields in pool.map(lambda root:replay(opts.kernel.resolve(),root),dirs):
            print(*fields,sep="\t",flush=True)

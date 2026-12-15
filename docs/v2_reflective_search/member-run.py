"""Run each panel with one solver, a separate teacher and a line relay."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from subprocess import PIPE, DEVNULL, Popen, run
import argparse

D = Path(__file__).resolve().parent
MODES = ["finite", "decline", "blind", "separate"]
PANELS = ["recurrences", "pairs"]


def trial(opts, panel):
    cwd = opts.kernel.resolve() / "v2"
    local = opts.out.resolve()/panel
    local.mkdir(parents=True)
    clean, teacher = local / "input.sexp", local / "reference.sexp"
    vm = ["sbcl", "--dynamic-space-size", "7500", "--script"]
    ref = vm + [D/"member-reference.lisp"]
    name = panel+".sexp"
    extra = [local/"expanded.sexp"] if opts.sparse else []
    run([*ref, "split", opts.raw.resolve()/name, opts.data.resolve()/name, clean, teacher, *extra],
        cwd=cwd,check=True)
    study = vm + [D/"member-study.lisp",clean,str(opts.cap),str(opts.start),str(opts.end),*MODES]
    results = local/"sessions.sexp"
    source = local/"original.sexp" if opts.sparse else results
    with source.open("x") as log, (local/"channel.sexp").open("x") as wire:
        def proc(cmd):
            return Popen(cmd, cwd=cwd, text=True, stdin=PIPE, stdout=PIPE, bufsize=1)
        with proc([*ref,"serve",teacher]) as oracle, proc(study) as solver:
            try:
                n=0
                for line in solver.stdout:
                    if line.startswith("(:ask "):
                        wire.write(line)
                        oracle.stdin.write(line)
                        reply=oracle.stdout.readline()
                        if not reply or not reply.startswith("("):
                            raise RuntimeError(f"Teacher failed {reply!r}")
                        wire.write(reply)
                        solver.stdin.write(reply)
                    elif line.startswith("(:key "):
                        n+=1
                        log.write(line)
                        if n%128==0:
                            log.flush()
                            wire.flush()
                            print(panel,n,flush=True)
                    else:
                        raise RuntimeError(f"Unexpected solver output {line!r}")
                oracle.stdin.close()
                if solver.wait() or oracle.wait():
                    raise RuntimeError("Failed session")
            finally:
                for child in (solver,oracle):
                    if child.poll() is None:
                        child.terminate()
    total = sum(1 for x in clean.open() if x.strip())
    assert n==len(MODES)*(min(opts.end,total)-opts.start)
    if opts.sparse:
        # The enlarged finite pool is available only in a new solver process.
        command = vm + [D/"member-study.lisp",*extra,str(opts.cap),str(opts.start),str(opts.end),"larger"]
        batch=run(command,stdin=DEVNULL,stdout=PIPE,text=True,cwd=cwd,check=True)
        added=batch.stdout.splitlines(keepends=True)
        assert n==len(added)*len(MODES)
        with source.open() as first, results.open("x") as all_rows:
            for more in added:
                for _ in MODES:
                    all_rows.write(next(first))
                assert more.startswith("(:key ")
                all_rows.write(more)
            assert not first.read()
        n+=len(added)
    print(panel,n,"finished",flush=True)


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    for name in ("raw","data","kernel","out"):
        p.add_argument(name,type=Path)
    p.add_argument("--panels",nargs="+",choices=PANELS,default=PANELS)
    p.add_argument("--start",type=int,default=0)
    p.add_argument("--end",type=int,default=288)
    p.add_argument("--cap",type=int,default=5000000)
    p.add_argument("--jobs",type=int,default=1)
    p.add_argument("--sparse",action="store_true")
    opts=p.parse_args()
    with ThreadPoolExecutor(max_workers=opts.jobs) as pool:
        list(pool.map(lambda x:trial(opts,x),opts.panels))

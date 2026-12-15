"""Reproduce the experiments with lazy branches and verify paired controls."""
import argparse
import hashlib
import runpy
import subprocess
import sys
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

D = Path(__file__).resolve().parent
reference = D / "results" / "requirements"
tools = runpy.run_path(str(D / "recurrences.py"))
view = tools["tools"]
read, write = view["inspect"], view["write"]
base = "off feedback strict eager guarded".split()
remove_one = "off guarded no-if no-try".split()
public = "off feedback guarded".split()
sets = ("public/lf250", "public/eclist", "public/1darc", "x7-lifted")
full, limited = "conditionalCost", "isolatedGuards"


def script(name, *args):
    subprocess.run([sys.executable, "-I", D / (name+".py"), *args], check=True)


def rerun(work, out, jobs):
    def run(args):
        version, destination, program, *options = args
        destination.parent.mkdir(parents=True, exist_ok=True)
        print(version, destination.relative_to(out), flush=True)
        with destination.open("x") as stream:
            subprocess.run(["sbcl", "--noinform", "--dynamic-space-size", "13000", "--script",
                            D / (program+".lisp"), *map(str, options)],
                           stdout=stream, cwd=work/version/"v2", check=True)

    for version in full, limited:
        script("versions", "restore", version, work/version)
    cmds = [(full, out/"fuel.txt", "branch-fuel"),
            (full, out/"challenge.tsv", "refute-folds", *base)]
    for kind in "lazy", "eager":
        cmds.append((full, out/(kind+".tsv"), "guard-check", kind))
    for panel, gen, n in (("recurrences", "make-recurrences", 2), ("extra", "make-guards", 3)):
        data = work/(panel+".sexp")
        script(gen, data)
        digest = hashlib.sha256(data.read_bytes()).hexdigest() + "  list.sexp\n"
        if panel == "recurrences":
            assert (reference/panel/"SHA256SUMS").read_text() == digest
        else:
            (out/"SHA256SUMS").write_text(digest)
            cmds.append((full, out/"truth.txt", "recurrences", data, 0, 1, 0))
        for tag, folder, m, arms in ((full, panel, n, base),
                                      (limited, "isolated-"+panel, n-1, remove_one)):
            for i in range(m):
                cmds.append((tag, out/folder/"trials"/f"{i}.tsv", "recurrences",
                             data, i, m, 5000000, *arms))
    # Run long jobs first. Source and generated data are immutable.
    for suite in sets:
        for scope in ("cold", "lib"):
            file = f"{Path(suite).name}-{scope}.tsv"
            item = (full, out/"public"/file, "demand-service", suite, scope, "all", 3000000, *public)
            cmds.insert(0, item)
    with ThreadPoolExecutor(max_workers=jobs) as ex:
        list(ex.map(run, cmds))


def equal_part(old, new, arms):
    assert set(old) == set(new)
    for case in old:
        for arm in arms:
            assert old[case][arm] == new[case][arm], (case, arm)


def transitions(folder, panel, arms, pairs):
    options = argparse.Namespace(folder=folder, budget=5000000, n=192 if panel=="extra" else 128,
                                 guard_groups=panel=="extra", arms=arms, pairs=pairs)
    tools["report"](options)
    return tools["trials"](folder/"trials", options.budget, arms, options.n)


def challenges(out):
    a, b = (read(q/"challenge.tsv") for q in (reference, out))
    assert [r for r in b if r["method"] in ("off", "feedback")] == a
    assert len(a)==72 and len(b)==180
    for arm in base:
        rows = [r for r in b if r["method"]==arm]
        assert len(set((r["name"],r["cap"],r["mode"]) for r in rows))==36
        for r in rows:
            if r["mode"]=="counterexample":
                assert int(r["work"])<=int(r["cap"])
                if r["status"]=="consistent":
                    assert all(r[k]==r[k+"-ok"] for k in ("pool","new","signed","held"))
    for a,b in zip(read(out/"lazy.tsv"),read(out/"eager.tsv"),strict=True):
        assert all(a[k]==b[k] for k in list(a)[:9])

def service(out):
    grouped = defaultdict(list)
    files = sorted((out/"public").glob("*.tsv"))
    assert len(files)==8
    for file in files:
        visits = read(file)
        before = [r for name in ("first","rest")
                  for r in read(reference/"service3"/name/"visits"/file.name)]
        assert [r for r in visits if r["method"] in ("off","feedback")] == before
        seen = set()
        for j in range(0,len(visits),3):
            a, b, c = visits[j:j+3]
            assert [r["method"] for r in (a,b,c)] == public
            assert c["d-unverified"]=="0" and c["verdict"]!="defect"
            assert 0 <= int(c["d-paid"]) <= int(c["work"]) <= min(3000000,int(c["paid"]))
            assert all(c[k]==a[k]==b[k] for k in ("suite","i","name","dictionary"))
            assert c["i"] not in seen
            seen.add(c["i"])
            for split in ("all", "first" if int(c["i"])<=40 else "rest"):
                for key in ("all", file.stem):
                    for x,y in ((a,a),(a,b),(a,c),(b,c)):
                        grouped[split+"/"+key,x["method"],y["method"]].append((x,y))
    assert len(grouped["all/all","off","guarded"]) == 2974
    write(out/"service.tsv", [dict(**view["stats"](k,method,pairs), base=first)
                               for (k,first,method),pairs in grouped.items()])


def verify(out):
    challenges(out)
    old = tools["trials"](reference/"service3"/"integrated"/"trials", 5000000, base[:2],128)
    for panel in ("recurrences","extra"):
        c = transitions(out/panel,panel,base,["feedback/strict","eager/guarded","strict/guarded"])
        if panel=="recurrences":
            equal_part(old,c,base[:2])
        d = transitions(out/("isolated-"+panel),panel,remove_one,["no-if/guarded","no-try/guarded"])
        equal_part(c,d,remove_one[:2])
    service(out)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("work",type=Path)
    parser.add_argument("--jobs",type=int,default=3)
    parser.add_argument("--tables",action="store_true",help="Rebuild tables from existing receipts.")
    o = parser.parse_args()
    work = o.work.resolve()
    out = work/"conditional"
    if not o.tables:
        out.mkdir(parents=True)
        rerun(work,out,o.jobs)
    verify(out)

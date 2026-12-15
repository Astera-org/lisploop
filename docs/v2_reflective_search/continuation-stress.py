"""Independent checks of every solution from the conditional question experiment.

Without --new, re-evaluate the development panels including the eight
frozen X5 deployments. With --new, use only the two reserved populations.
"""
from argparse import ArgumentParser
from collections import Counter, defaultdict
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from pathlib import Path
import runpy
from tempfile import TemporaryDirectory

D=Path(__file__).resolve().parent
SOURCE=runpy.run_path(str(D/"required-stress.py"))
C=runpy.run_path(str(D/"conditional-report.py"))
X=SOURCE["X"]
read,write=C["read"],C["write"]


def methods(o):
    if o.new:
        result={"first":("continued","first")}
    else:
        result={"first":("cost","first"),"restart":("dependent","dependent")}
    result["continued"]=("continued","dependent")
    if (o.records/"computed").is_dir():
        result["computed"]=("computed","dependent")
    return result


def cases(o,group):
    if group in X["NAMES"]:
        return o.data/"transfer.sexp",o.data/"shift.sexp"
    home=SOURCE["source"](o,group)
    return home/"given.sexp",home/"judge.sexp"


def decisions(o,group,view):
    x5=view=="x5"
    section=Path("held")/group if x5 else Path("raw")/group/view
    for k,(stage,method) in methods(o).items():
        path=o.records/stage/section/method
        yield k,path,C["records"](path,256 if x5 else 96,method)


def verify(o,tmp,group):
    x5=group in X["NAMES"]
    challenge=tmp/(("x5" if x5 else group)+".sexp")
    entries=X["origin"](o,group)[0] if x5 else None
    views=("x5",) if x5 else C["ARM"]
    programs=tmp/(group+".fits")
    verdicts={}
    book={}
    with programs.open("x") as f:
        for view in views:
            for method,path,rows in decisions(o,group,view):
                if not x5:
                    library=path/"entries.sexp"
                    if entries is None:
                        entries=library
                    assert entries.read_bytes()==library.read_bytes()
                tag=view+"-"+method
                book[view,method]=rows
                for i,r in enumerate(rows):
                    if r.raw["verdict"]=="miss":
                        continue
                    verdicts[tag,r.id]=r.raw["verdict"]
                    wide="t" if x5 and i>=128 else "nil"
                    print(f"({tag} {r.id} {i%128} {wide} {r.raw['program']} {r.raw['verdict']})",file=f)
    result=o.out/(group+".tsv")
    try:
        X["checked_program"]([D/"required-stress.lisp","x5" if x5 else "x6",entries,
                              *cases(o,group),challenge,programs,result],o.kernel,tmp/(group+".log"))
    except Exception:
        print((tmp/(group+".log")).read_text()[-2000:])
        raise
    raw=read(result)
    assert len(raw)==len(verdicts)
    assert {(r["setting"],r["id"]):("checked" if r["original"]=="nil" else "wrong")
            for r in raw}==verdicts
    more={(r["setting"],r["id"]) for r in raw
          if r["original"]=="nil" and (r["paired"]!="nil" or r["box"]!="nil")}
    for (view,method),rows in book.items():
        for r in rows:
            r.strong="wrong" if (view+"-"+method,r.id) in more else r.raw["verdict"]
    return group,book

def summarize(o,checks):
    pool=defaultdict(list)
    data={}
    for group,book in checks:
        for (view,method),rows in book.items():
            data[view,method,group]=rows
            pool[view,method].extend(rows)
    data.update({(view,method,"all"):rows for (view,method),rows in pool.items()})
    summary,changes=[],[]
    for (view,method,group),rows in data.items():
        if method=="first":
            continue
        before=data[view,"first",group]
        C["pair"](summary,changes,method,view,group,before,rows)
        extra=Counter()
        for x,y in zip(before,rows,strict=True):
            extra.update(prior_dense=int(x.strong=="checked"),dense=int(y.strong=="checked"),
                         prior_failed=int(x.strong=="wrong"),failed=int(y.strong=="wrong"),
                         won=int(x.strong!="checked" and y.strong=="checked"),
                         lost=int(x.strong=="checked" and y.strong!="checked"),
                         wrong_added=int(x.strong!="wrong" and y.strong=="wrong"),
                         wrong_removed=int(x.strong=="wrong" and y.strong!="wrong"),
                         unchanged_examples=int(x.raw["program"]==y.raw["program"]))
        summary[-1].update(extra)
    write(o.out/"paired.tsv",summary)
    if changes:
        write(o.out/"changes.tsv",changes)


def main(o):
    groups=["fourth","fifth"] if o.new else ["first","second","third",*X["NAMES"]]
    if o.new:
        o.latent=o.new
    elif not (o.releases and o.data):
        raise ValueError("Development needs releases and data")
    o.out.mkdir(parents=True)
    specs=[]
    with TemporaryDirectory() as tmp:
        folder=Path(tmp)
        for k in (["fourth","fifth"] if o.new else ["first","second","third","x5"]):
            n,skipped=SOURCE["x5box"](o,folder) if k=="x5" else SOURCE["x6box"](o,folder,k)
            specs.append(dict(group=k,examples=n,skipped=skipped,
                              digest=sha256((folder/(k+".sexp")).read_bytes()).hexdigest()))
        write(o.out/"inputs.tsv",specs)
        if not o.new:
            old=read(D/"results/required-stress/inputs.tsv")
            assert sorted(read(o.out/"inputs.tsv"),key=lambda r:r["group"])==sorted(old,key=lambda r:r["group"])
        with ThreadPoolExecutor(max_workers=o.jobs) as pool:
            summarize(o,list(pool.map(lambda k:verify(o,folder,k),groups)))


if __name__=="__main__":
    parser=ArgumentParser(description=__doc__)
    for k in ("kernel","records","out","--new","--releases","--data"):
        parser.add_argument(k,type=lambda s:Path(s).resolve())
    parser.add_argument("--jobs",type=int,default=2)
    parser.set_defaults(checkpoint="h02",artifacts=D/"results/required",latent=D/"results/latent")
    main(parser.parse_args())

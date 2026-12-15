"""Independent truth-table audit of the evidence used to learn scope predicates."""
from collections import Counter, defaultdict
from itertools import product
from pathlib import Path
import argparse
import csv
import re

ATOMS="ret_int ret_bool ret_seq has_seq two_seqs has_int same_len nonneg_seq has_zero m_defined m_nonconst m_in_bounds".split()
ATOMS += [f"w{i}-{what}" for i in range(6) for what in ("same","nonzero","conserved")]
RANK={"checked":1,"miss":0,"wrong":-1}
RUNS=tuple(v+str(seed) for seed in (31981,36913) for v in "nolf")


def rows(path):
    with path.open() as f:
        return list(csv.DictReader(f,delimiter="\t"))


def write(path,values):
    with path.open("x") as f:
        w=csv.DictWriter(f,list(values[0]),delimiter="\t",lineterminator="\n")
        w.writeheader()
        w.writerows(values)


def lookup(loc,version="current"):
    info=(loc/(version+".log")).read_text().split()
    seed=int(info[0])
    stats={k:int(v) for k,v in zip(info[1::2],info[2::2])}
    assert seed==int(loc.name[1:]) and not stats["awake"]
    data=defaultdict(list)
    for r in rows(loc/(version+".tsv")):
        for k in "a b profile words gain case general witness observed".split():
            r[k]=int(r[k])
        assert r["observed"]==1 and (r["witness"] or r["general"])
        assert 0<=r["profile"]<2**12 and 0<=r["words"]<2**18
        assert r["case"]==len(data[r["name"]])
        assert 0<=min(r["a"],r["b"])<=max(r["a"],r["b"])<=1000000
        benefit=(RANK[r["on"]]-RANK[r["off"]])*64000001
        if r["on"]==r["off"]=="checked":
            benefit+=r["b"]-r["a"]
        assert r["gain"]==benefit
        data[r["name"]].append(r)
    assert stats["size"]==stats["saved"]==len(data)
    assert all(len(d)==64 for d in data.values())
    assert len({tuple((r["on"],r["a"]) for r in d) for d in data.values()})==1
    if version=="original":
        assert stats["size"]==stats["matched"]
    return data,stats


def profiles(rs,words,balance):
    def key(r):
        return r["profile"] + ((r["words"]<<12) if words else 0)
    pos,neg=set(),set()
    amounts=Counter()
    for r in rs:
        k=key(r)
        amounts[k]+=r["gain"]
        if r["gain"]:
            (pos if r["gain"]>0 else neg).add(k)
    if balance:
        pos={k for k,w in amounts.items() if w>0}
        neg={k for k,w in amounts.items() if w<0}
    return pos,neg


def exhaustive(pos,neg,width):
    if not pos or not neg or pos&neg:
        return None
    # Encode truth assignments of each literal on the constrained rows.
    values=sorted(pos)+sorted(neg)
    n=len(values)
    full=(1<<n)-1
    wanted=(1<<len(pos))-1
    best=6
    columns=[]
    for k in range(width):
        mask=sum(bool(v&(1<<k))<<i for i,v in enumerate(values))
        for bits,size in ((mask,1),(full^mask,2)):
            if bits==wanted:
                best=min(best,size)
            for alt,cost in columns:
                if (alt|bits)==wanted or (alt&bits)==wanted:
                    best=min(best,size+cost+1)
            columns.append((bits,size))
    return None if best==6 else best


def decision(test,positive,negative,words):
    optimum=exhaustive(positive,negative,30 if words else 12)
    if test=="nil":
        assert optimum is None
        return
    tokens=test.replace("("," ").replace(")"," ").split()
    assert len(tokens)==optimum
    def parse(it,features):
        op=next(it)
        if op in ("both","either"):
            a,b=parse(it,features),parse(it,features)
            return a and b if op=="both" else a or b
        if op=="not_b":
            return not parse(it,features)
        i=ATOMS.index(op)
        assert words or i<12
        return bool(features&(1<<i))
    for v in positive|negative:
        it=iter(tokens)
        assert parse(it,v)==(v in positive)
        assert next(it,None) is None


def compare(folder,dest):
    counts=[]
    observations=[]
    for k in RUNS:
        a,prev=lookup(folder/k,"original")
        b,now=lookup(folder/k)
        assert list(a)==list(b)
        totals=dict(run=k,original=prev["paid"],current=now["paid"],original_hits=prev["matched"],
                    current_hits=now["matched"],trial_changes=0,verdict_changes=0,
                    sign_changes=0,word_build=now["vocab"])
        for name,rr in b.items():
            for i,(x,y) in enumerate(zip(a[name],rr)):
                for key in ("name","kind","general","witness","entry-guard","case","profile","words"):
                    assert x[key]==y[key]
                totals["trial_changes"]+=x!=y
                totals["verdict_changes"]+=(x["on"],x["off"])!=(y["on"],y["off"])
                totals["sign_changes"]+=((x["gain"]>0)-(x["gain"]<0))!=((y["gain"]>0)-(y["gain"]<0))
            positive=sum(r["gain"]>0 for r in rr)
            negative=sum(r["gain"]<0 for r in rr)
            record=dict(run=k,name=name,guarded=int(rr[0]["entry-guard"]!="nil"),
                        positive=positive,negative=negative,zero=64-positive-negative,
                        helps=int(positive>0),hurts=int(negative>0),mixed=int(positive>0 and negative>0))
            for words,balance in product((False,True),repeat=2):
                pos,neg=profiles(rr,words,balance)
                size=exhaustive(pos,neg,30 if words else 12)
                key=("balance" if balance else "separate")+("_words" if words else "")
                record[key+"_conflict"]=int(bool(pos&neg))
                record[key+"_one"]=int(size in (1,2))
                record[key+"_either"]=int(size is not None)
                record[key+"_size"]=size or 0
            observations.append(record)
        counts.append(totals)
    summary=[]
    for key in (*RUNS,"all"):
        items=[r for r in observations if key=="all" or r["run"]==key]
        summary.append(dict(run=key,entries=len(items),
                            **{c:sum(r[c] for r in items) for c in list(items[0])[2:]}))
    dest.mkdir(parents=True)
    write(dest/"reprice.tsv",counts)
    write(dest/"entries.tsv",observations)
    write(dest/"summary.tsv",summary)


def check_panel(raw,profiles_by_name):
    seen=set()
    for i,line in enumerate((raw/"trials.sexp").read_text().splitlines()):
        name=line.split(" ",1)[0][1:]
        assert name==(["nil"]+list(profiles_by_name))[i] and name not in seen
        seen.add(name)
        base=profiles_by_name[name] if i else next(iter(profiles_by_name.values()))
        keys=("off","b") if i else ("on","a")
        out=re.findall(r"\(:(\w+) \. (\d+)\)",line)
        assert out==[(r[keys[0]],str(r[keys[1]])) for r in base]
    assert len(seen)==len(profiles_by_name)+1
    for r in rows(raw/"policies.tsv"):
        if r["arm"].startswith(("separate","balance")):
            words=r["arm"].endswith("-words")
            pos,neg=profiles(profiles_by_name[r["name"]],words,r["arm"].startswith("balance"))
            decision(r["test"],pos,neg,words)
            assert int(r["word"])==int(bool(re.search(r"\bw\d-",r["test"])))


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("evidence",type=Path)
    cli.add_argument("tables",type=Path)
    cli.add_argument("--panels",type=Path)
    args=cli.parse_args()
    compare(args.evidence,args.tables)
    if args.panels:
        for k in RUNS:
            check_panel(args.panels/k,lookup(args.evidence/k)[0])


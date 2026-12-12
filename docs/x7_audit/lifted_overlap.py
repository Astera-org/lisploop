"""Which functions of the X7 `lifted` suite are, as functions, equal to one in another family?
Imports the generator's own specs and compares them on a common panel of random inputs.
usage: lifted_overlap.py PATH/TO/make-x7-tasks.py"""
import importlib.util,random,sys,collections
spec=importlib.util.spec_from_file_location('gen',sys.argv[1]); gen=importlib.util.module_from_spec(spec); spec.loader.exec_module(gen)
specs=gen.build_lifted_specs()
rng=random.Random(1)
def seq(lo=0,hi=7): return tuple(rng.randint(-6,6) for _ in range(rng.randint(lo,hi)))
panel1=[(seq(),) for _ in range(400)]
panel2=[]
for _ in range(400):
    a=seq(1,6); panel2.append((a,tuple(rng.randint(-6,6) for _ in a)))
def sig(fn,panel):
    out=[]
    for args in panel:
        try: out.append(fn(args))
        except Exception: out.append('ERR')
    return tuple(out)
by=collections.defaultdict(list)
for fam,sid,params,ret,desc,fn,mode in specs:
    panel=panel2 if len(params)==2 else panel1
    by[(len(params),sig(fn,panel))].append((fam,sid))
fams=sorted({s[0] for s in specs})
print(len(specs),'functions in',len(fams),'families')
twins=[g for g in by.values() if len({f for f,_ in g})>1]
same=[g for g in by.values() if len(g)>1 and len({f for f,_ in g})==1]
n=sum(len(g) for g in twins)
print('functions equal to a function of another family:',n)
for g in twins: print('   '+'  ==  '.join(f'{s} [{f[4:]}]' for f,s in g))
print('functions equal to another of the same family:',sum(len(g) for g in same))
for g in same: print('   '+'  ==  '.join(f'{s} [{f[4:]}]' for f,s in g))
# shared scalar step / combiner: the descriptions the generator itself gives

import sys,re,collections
def parse(path):
    rows={}
    for line in open(path):
        line=line.strip()
        if not line: continue
        m=re.match(r'\((\d+) (\S+) (\S+) (\S+) (\d+) (.*)\)$',line)
        idx,name,fam,verd,cells,prog=m.groups()
        rows[int(idx)]=dict(name=name,fam=fam,v=verd.lstrip(':'),cells=int(cells),prog=prog)
    return rows
def short(v):
    v=v.upper()
    return {'SOUND':'S','IMPOSTOR':'I','UNSOLVED':'U','UNDERDETERMINED':'N','UNDERDETERMINED-WITH-A-FIT':'N'}.get(v,v[:3])
if __name__=='__main__':
    d,suite,base,arm=sys.argv[1:5]
    A=parse(f'{d}/{suite}-{base}.rows.sexp'); B=parse(f'{d}/{suite}-{arm}.rows.sexp')
    fam=collections.defaultdict(lambda:[0,0,0,0,0])
    tot=0; flips=[]; deltas=[]
    for i in sorted(A):
        a=A[i]; b=B[i]; f=fam[a['fam']]
        f[0]+=a['cells']; f[1]+=b['cells']; f[2]+= a['v'].upper()=='SOUND'; f[3]+= b['v'].upper()=='SOUND'; f[4]+=1
        d_=b['cells']-a['cells']; tot+=d_
        deltas.append((d_,a['name'],short(a['v']),short(b['v']),a['cells'],b['cells']))
        if a['v']!=b['v']: flips.append((a['name'],a['v'],b['v'],a['cells'],b['cells']))
    print(f'{suite}: {arm} vs {base}: delta cells {tot:,}')
    print('family                 n  sound base->arm   cells base -> arm        delta')
    for k,f in sorted(fam.items()):
        print(f'{k:22s} {f[4]:3d}  {f[2]:3d} -> {f[3]:3d}   {f[0]:>13,} -> {f[1]:>13,}  {f[1]-f[0]:>+13,}')
    print('verdict flips:',len(flips))
    for x in flips: print('   %-28s %s -> %s   %s -> %s'%(x[0],x[1],x[2],f'{x[3]:,}',f'{x[4]:,}'))
    deltas.sort()
    print('largest savings:')
    for x in deltas[:12]: print('   %+13d %-28s %s->%s  %s -> %s'%(x[0],x[1],x[2],x[3],f'{x[4]:,}',f'{x[5]:,}'))
    print('largest costs:')
    for x in deltas[-8:][::-1]: print('   %+13d %-28s %s->%s  %s -> %s'%(x[0],x[1],x[2],x[3],f'{x[4]:,}',f'{x[5]:,}'))
    for k in (1,3,5,10):
        print(f'   top-{k} savings carry {sum(x[0] for x in deltas[:k]):,} of {tot:,}')

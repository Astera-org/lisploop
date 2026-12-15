import json,sys
def load(p):
    d=json.load(open(p)); f=d['files'][0]
    out={}
    def tot(fn):
        c=fn['cognitive']; y=fn['cyclomatic']; m=max(fn['cognitive'],fn['cyclomatic']); n=1
        for ch in fn.get('children',[]):
            a,b,mm,nn=tot(ch); c+=a; y+=b; m=max(m,mm); n+=nn
        return c,y,m,n
    for fn in f['functions']:
        c,y,m,n=tot(fn)
        nm=fn['name']
        if nm in out: nm=nm+'#'+str(fn['line'])
        out[nm]=dict(line=fn['line'],cog=c,cyc=y,pts=(c+y)/2,max=m,n=n,own=max(fn['cognitive'],fn['cyclomatic']))
    return out,d['summary']
for f in ['synth','task']:
    h,hs=load(f'out/cccc-head-{f}.json'); w,ws=load(f'out/cccc-work-{f}.json')
    hp=(hs['cognitive']['sum']+hs['cyclomatic']['sum'])/2; wp=(ws['cognitive']['sum']+ws['cyclomatic']['sum'])/2
    print(f"== {f}: HEAD pts {hp} (fns {hs['function_count']}, max cog {hs['cognitive']['max']} cyc {hs['cyclomatic']['max']}) -> WORK pts {wp} (fns {ws['function_count']}, max cog {ws['cognitive']['max']} cyc {ws['cyclomatic']['max']}); delta {wp-hp}")
    new=[(k,v) for k,v in w.items() if k not in h]; gone=[(k,v) for k,v in h.items() if k not in w]
    print(' new functions pts:',sum(v['pts'] for k,v in new),' gone functions pts:',sum(v['pts'] for k,v in gone))
    ch=[(w[k]['pts']-h[k]['pts'],k,h[k]['pts'],w[k]['pts'],w[k]['line'],h[k]['max'],w[k]['max']) for k in w if k in h and w[k]['pts']!=h[k]['pts']]
    print(' changed functions net:',sum(c[0] for c in ch))
    ch.sort(reverse=True)
    print(' top growth:'); 
    for c in ch[:22]: print('   %+6.1f %-34s %5.1f -> %5.1f  @%d  max %d->%d'%c)
    print(' top shrink:')
    for c in ch[-14:]: print('   %+6.1f %-34s %5.1f -> %5.1f  @%d  max %d->%d'%c)
    print(' new (top):')
    for k,v in sorted(new,key=lambda kv:-kv[1]['pts'])[:45]: print('   %5.1f %-34s @%d max %d'%(v['pts'],k,v['line'],v['max']))
    print(' gone:')
    for k,v in sorted(gone,key=lambda kv:-kv[1]['pts']): print('   %5.1f %-34s @%d max %d'%(v['pts'],k,v['line'],v['max']))
    # functions at max >= 20
    print(' at/near cap (own or nested max>=20):')
    for nm,d in (('HEAD',h),('WORK',w)):
        print('  ',nm,sorted([(v['max'],k) for k,v in d.items() if v['max']>=20],reverse=True))

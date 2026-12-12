"""Complexity of the X7 commit by mechanism: cccc points (mean of cyclomatic and cognitive) of each
function at OLD and NEW, summed over hand-assigned groups.  usage: cc_x7.py OLD/v2 NEW/v2"""
import json,subprocess,sys,glob,os
def funcs(d):
    out={}
    j=json.loads(subprocess.run(['cccc']+sorted(glob.glob(d+'/*.lisp')),capture_output=True,text=True).stdout)
    for f in j['files']:
        fn=os.path.basename(f['path'])
        def walk(n): return (n.get('cognitive',0)+n.get('cyclomatic',0))/2+sum(walk(c) for c in n.get('children',[]))
        for fu in f.get('functions',[]):
            key=('wake.lisp:' if fn=='wake.lisp' else '')+fu['name']
            out[key]=out.get(key,0)+walk(fu)
    return out,(j['summary']['cyclomatic']['sum']+j['summary']['cognitive']['sum'])/2
(old,ot),(new,nt)=funcs(sys.argv[1]),funcs(sys.argv[2])
G={
'X7 (1) Kraft guard for conditionals':'macro-conditional-supported-p has-exploded-ancestor-p offer',
'X7 (2) replay: route and learner':'replay-route replay-candidates-for reflect-replay problem-has-replay-p replay-term-matches-p term-in-active-scope-p',
'X7 (3) problem memo':'try-problem-memo store-problem-memo instantiate-by-leaves templatize-by-leaves build-problem-memo-key canonical-problem-row-order memoizable-problem-p memo-var-p memo-keys-equal-p active-problem-memo-table memo-var-name memo-var',
'X7 (4) counts: route multipliers, scope vectors, name counts':'policy-route-multiplier reflect-scope-vectors aggregate-key-of-construct path-scope-rank reflect-policy record-aggregate-policy-stats route-confirm-limit order-ops-for-problem order-library-by-counts targetless-route-key-p simon-kadane-efficiency new-shared-bank use-prices confirming-under-policy-p effective-route-cost names-used best-constructive-rate deferred-route-multiplier route-cost-per-win-rate leaf-route',
'X7 (5) Minton utility':'commit-minton-utility collect-term-item-keys reading-item-key note-item-source note-items-spent note-item-spent item-evicted-p minton-utility-summary skeleton-item-key learned-skeleton-route eval-entry-classes reflected-chart-classes scalar-landmark-classes expanded-landmark-classes',
'readers of readings and skeletons, rewritten (reflect.lisp)':'unnest-subterm-tree unnest-answer-subterms collect-subterm-readings parse-subterm-skeleton-row group-identical-term-items place-specs-of-anon compound-place-reading-p uses-place-sequence-p probe-var-columns boundary-probe-cell eval-probe-vector reflect-skeletons harvest-subterms-at-path program-generated-probe-seq harvest-fill-readings parse-root-tabulate-skeleton canonical-probe-envs dedup-raw-probe-items compound-reading-p uses-root-sequence-p canonical-var-column reflect-readings reflect-record',
'not X7: prefix fold':'fold-route prefix-fold-endomap make-probe-grid-fold make-prefix-fold-step make-prefix-fold-start',
'not X7: pull-back witness (D3)':'pullback-witness-route unique-monotone-witness dominant-pad-cell complement-split-term try-one-pullback',
'not X7: pad as a hole, row constants (D7)':'solve-oob-pad-hole oob-mode-value infer-oob-fill-constant try-one-endomap extract-recurring-int-constants collect-cell-ints',
'not X7: wake store hooks outside wake.lisp':'raw-enumerate raw-next-candidate next-candidate enumerate next-level build-vocabulary',
'not X7: dual charts, fit sizes (D8)':'dual-chart-route solve-dual-fiber problem-term-size component-overhead component-fit-size',
'shared wiring: step-problem, add-sequence-routes, solve-task, make-routes':'step-problem add-sequence-routes solve-task make-routes determined-problem live-routes problem-has-readings-p determining-chart-level1 clique-route chart-route',
}
seen=set(); rows=[]; tot=0
for g,names in G.items():
    d=sum(new.get(n,0)-old.get(n,0) for n in names.split()); seen.update(names.split())
    rows.append((g,d)); tot+=d
wake=sum(v for k,v in new.items() if k.startswith('wake.lisp:'))-sum(v for k,v in old.items() if k.startswith('wake.lisp:'))
rest=sum(new.get(n,0)-old.get(n,0) for n in set(new)|set(old) if n not in seen and not n.startswith('wake.lisp:'))
print('total %.1f -> %.1f  (%+.1f)'%(ot,nt,nt-ot))
for g,d in rows: print('%+7.1f  %s'%(d,g))
print('%+7.1f  not X7: wake.lisp (functions)'%wake)
print('%+7.1f  everything else (functions)'%rest)
print('%+7.1f  sum over functions; the remainder to the total is top-level forms'%(tot+wake+rest))
print(sorted([(round(new.get(n,0)-old.get(n,0),1),n) for n in set(new)|set(old) if n not in seen and not n.startswith('wake.lisp:') and abs(new.get(n,0)-old.get(n,0))>=1],reverse=True)[:10])

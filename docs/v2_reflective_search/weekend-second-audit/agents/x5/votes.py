import re, sys, collections
from pathlib import Path
R = Path('/home/tlh24/lisploop/v2/gates/results/x5-frozen-20261212/v2/gates/results')
for run in sys.argv[1:]:
    n=0; kept=0; rej=collections.Counter(); first=[]
    fin=[]
    for line in open(R/run/'events.sexp'):
        m = re.match(r'^\(:step (\d+) :job :(ablate|campaign) ', line)
        if not m: continue
        step=int(m.group(1))
        d = re.search(r':details \(:name (\S+) :epoch (\d+) :channel :(\S+) :mode :(\S+) :keep (\S+) :with \(:right (\d+) :wrong (\d+) :skipped (\d+) :search (\d+)\) :without \(:right (\d+) :wrong (\d+) :skipped (\d+) :search (\d+)\).*?:incumbent (\S+) ', line)
        if d:
            name, epoch, chan, mode, keep, wr, ww, ws, wsr, or_, ow, os_, osr, inc = d.groups()
            n+=1
            rec = dict(step=step, name=name, epoch=int(epoch), chan=chan, mode=mode, keep=keep!='nil', wr=int(wr), ww=int(ww), ws=int(ws), or_=int(or_), ow=int(ow), os=int(os_), inc=inc!='nil')
            first.append(rec)
        f = re.search(r':details \(:channel :(\S+) :admitted (\(.*?\)|nil) :retired (\(.*?\)|nil) :active', line)
        if f: fin.append((step, f.group(1), len(f.group(2).split()) if f.group(2)!='nil' else 0, len(f.group(3).split()) if f.group(3)!='nil' else 0))
    print('==', run, 'votes', n, 'campaign finishes', len(fin), 'first 6 finishes (step, channel, admitted, retired):', fin[:6])
    e0 = [r for r in first if r['epoch']==0]
    print('  epoch-0 votes:', len(e0), 'by (chan, mode, incumbent, keep):', dict(collections.Counter((r['chan'], r['mode'], r['inc'], r['keep']) for r in e0)))
    newrej = [r for r in e0 if not r['inc'] and not r['keep']]
    # for a removal-mode vote on a new candidate: 'with' = current (has the name), 'without' = alternative
    print('  new candidates rejected:', len(newrej), '; of these, trial with the name incomplete (early stop/skip in either):', sum(1 for r in newrej if r['ws'] or r['os']),
          '; with-right >= without-right (complete):', sum(1 for r in newrej if not r['ws'] and not r['os'] and r['wr']>=r['or_']),
          '; with-right > without-right:', sum(1 for r in newrej if not r['ws'] and not r['os'] and r['wr']>r['or_']))
    tot = collections.Counter((r['inc'], r['keep']) for r in first)
    print('  all votes (incumbent, keep):', dict(tot), 'by mode', dict(collections.Counter(r['mode'] for r in first)))
    print('  sample epoch-0 rows:', [(r['name'], r['mode'], r['keep'], r['wr'], r['ww'], r['ws'], r['or_'], r['ow'], r['os']) for r in e0[:12]])

import re, collections
from pathlib import Path
R = Path('/home/tlh24/lisploop/v2/gates/results/x5-frozen-20261212/v2/gates/results')
for run in ('b1901','t1901'):
    cat = collections.Counter(); stream = collections.Counter(); catreg=collections.Counter()
    for line in open(R/run/'events.sexp'):
        m = re.match(r'^\(:step (\d+) :job :solve :payload \((\d+) (\d+) :(\S+)\)', line)
        if not m: continue
        st = re.search(r':details \(:status :(\S+) :learned (\S+) :regime :(\S+) :given (\d+) :winner (\S+)', line)
        if st.group(1)!='consistent' or st.group(2)=='nil': continue
        pid=int(m.group(2))
        (cat if pid<61 else stream)[st.group(5)] += 1
        if pid<61: catreg[st.group(3)] += 1
    print(run, 'catalog winners', dict(cat), 'regimes', dict(catreg), '| stream winners', dict(stream))

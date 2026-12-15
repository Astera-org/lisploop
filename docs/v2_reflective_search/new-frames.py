"""Look for collisions on a frame used for selection and on a fresh frame.

Runs entirely outside the kernel. Nothing in an index enters X5 learning.
"""

from argparse import ArgumentParser
from collections import Counter
import hashlib
from pathlib import Path
import random
import runpy

here = Path(__file__).resolve().parent
old = runpy.run_path(str(here/'overlap.py'))
g, seq = old['gen'], old['seq']


def verify(folder):
    sums = (folder/'SHA256SUMS').read_bytes()
    for row in sums.decode().splitlines():
        digest, file = row.split()
        assert hashlib.sha256((folder/file).read_bytes()).hexdigest()==digest
    return hashlib.sha256(sums).hexdigest()


def check(o):
    terms = old['index'](o.dataset)
    depths = {'transfer':[2,3,5,6],'validation':[2,3,4,5],'stream':[2,3,4,5,6]}
    assert len(terms)==2432
    for label,n in zip(depths,[240,192,2000]):
        found = Counter(g['depth'](e) for key,e in terms.items() if key.startswith(label+'-'))
        assert found=={k:n//len(depths[label]) for k in depths[label]}
        print(label,sorted(found.items()))
    excluded = [term for _,term in g['earlier_examples'](o.tasks)]
    for p in o.exclude:
        print('excluded', verify(p))
        excluded.extend(old['index'](p).values())
    print('selected',verify(o.dataset))
    for seed,n in ((g['SEED'],64),(20261216,128)):
        sample = seq.make_inputs(random.Random(seed),['xs','ys'],rows=n,lo_len=0,hi_len=9)
        frames = (sample,g['exchange'](sample))
        taken = set()
        for term in excluded:
            taken.update(old['fingerprints'](term,frames))
        seen = {}
        duplicates = []
        for key, term in terms.items():
            fp = old['fingerprints'](term,frames)
            for f in fp:
                if f in seen or f in taken:
                    duplicates.append((key, seen.get(f, 'earlier')))
                seen[f] = key
        print('frame',seed,n,'earlier',len(taken),'current',len(seen),'collisions',len(duplicates))
        if duplicates:
            # A collision can be refuted by a single row. Neither a test
            # example nor a training example is needed to construct it.
            example = {'xs':((-1,-1),),'ys':((-1,-1),)}
            for key,other in sorted(set(duplicates)):
                print('match',key,other)
                if other in terms:
                    for k in (key,other):
                        print(k,seq.term_str(terms[k]),'on (-1, -1)',seq.eval_term(terms[k],example)[0])
        if n==64:
            assert not duplicates


if __name__=='__main__':
    cli=ArgumentParser(description=__doc__)
    cli.add_argument('dataset',type=Path)
    cli.add_argument('tasks',type=Path)
    cli.add_argument('exclude',type=Path,nargs='+')
    check(cli.parse_args())

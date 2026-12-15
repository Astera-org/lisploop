"""Independent non-integer inputs for the type transfer test."""
from hashlib import sha256
from itertools import product
from pathlib import Path
from random import Random
import argparse
import json

STEPS = {
    'reverse':lambda x:x[::-1],
    'left':lambda x:x[1:]+x[:1],
    'right':lambda x:x[-1:]+x[:-1],
    'back':lambda x:x[len(x)//2:],
    'front':lambda x:x[:len(x)//2],
    'double':lambda x:x+x,
    'stretch':lambda x:[a for a in x for _ in range(2)],
    'even':lambda x:x[::2],
    'odd':lambda x:x[1::2],
    'init':lambda x:x[:-1],
    'tail':lambda x:x[1:],
    'interleave':lambda x:x[::2]+x[1::2],
}


def apply(x, recipe):
    for step in recipe:
        if step in STEPS:
            x = STEPS[step](x)
        elif step=='changes':
            x = [v for i,v in enumerate(x) if not i or v != x[i-1]]
        elif step=='same':
            x = [v for i,v in enumerate(x) if i and v==x[i-1]]
        elif step=='branch':
            if any(a==b for a,b in zip(x,x[1:])):
                x = x[::-1]
        else:
            assert step=='partition'
            x = sorted(x,key=lambda a:a!=x[0])
    return x


def recipes():
    def signature(r):
        return tuple(tuple(apply(list(range(n)),r)) for n in range(18))
    seen = {signature(())}
    for depth in range(1,5):
        count = 0
        for recipe in sorted(product(STEPS,repeat=depth),
                             key=lambda r:sha256('/'.join(r).encode()).digest()):
            action = signature(recipe)
            if action in seen or not action[-1] or len(action[-1])>100 or sum(map(bool, action[1:10]))<3:
                continue
            seen.add(action)
            yield 'index', recipe
            count += 1
            if count==12:
                break
        assert count==12
    for step in ('changes','same','branch','partition'):
        for after in ((),('left',),('double',)):
            yield 'content',(step,)+after


def carrier(value, kind, wide):
    if kind=='bool':
        return value % 2 == 1
    n = 173+value*67 if wide else value-3
    if kind=='pair':
        return [n, value%2==1]
    assert kind=='ragged'
    return [n+i for i in range(value%4)]


def rows(index, kind, recipe, stage):
    rng = Random(f'13122026/{index}/{stage}')
    examples = []
    for i in range(18 if stage=='given' else 48):
        n = (i%9)+1 if stage!='wide' else (i%13)+10
        width = 2 if i%3==0 else 7 if stage!='wide' else 19
        values = [carrier(rng.randrange(width),kind,stage=='wide') for _ in range(n)]
        examples.append([values,apply(values,recipe)])
    return examples


def lisp(v):
    if isinstance(v,list):
        return '('+' '.join(lisp(x) for x in v)+')'
    if isinstance(v,bool):
        return 't' if v else 'nil'
    return str(v)


def generate(root, verbose=True):
    root.mkdir(parents=True)
    index = []
    types = dict(bool=':bool',pair='(:tuple :int :bool)',ragged='(:seq :int)')
    with (root/'carrier.sexp').open('w') as f:
        for kind,element in types.items():
            seen = set()
            for i,(method,recipe) in enumerate(recipes()):
                data = [rows(i,kind,recipe,stage) for stage in ('given','ordinary','wide')]
                assert all(any(y for x,y in block) for block in data)
                sig = tuple(lisp([y for x,y in group]) for group in data)
                assert sig not in seen
                seen.add(sig)
                index.append(dict(kind=kind,method=method,recipe=recipe))
                print(lisp([element,*data]),file=f)
    assert len(index)==180
    (root/'carrier.json').write_text(json.dumps(index,indent=2)+'\n')
    for p in sorted(root.glob('carrier.*')):
        if verbose:
            print(sha256(p.read_bytes()).hexdigest(),p.name)


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('output',type=Path)
    generate(p.parse_args().output)

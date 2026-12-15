"""Two worlds with equal counts of each operation and different adjacency.

Build only the offline tasks. The learner sees types and examples. All
filters act on disposable inputs independent of any actual task rows.
"""
from argparse import ArgumentParser
from collections import Counter, defaultdict
import hashlib
from itertools import pairwise, product
import json
from pathlib import Path
import random
import runpy

O = runpy.run_path(str(Path(__file__).with_name('overlap.py')))
g, seq = O['gen'], O['seq']
SEED = 20261215
N = 12
OPS = [name for name, ty, ret, _ in seq.OPS if ty == (seq.L,) and ret == seq.L]


def expr(chain):
    tree = 'xs'
    for op in chain:
        tree = (op, tree)
    return tree


def earlier(options):
    f = seq.make_inputs(random.Random(g['SEED']), ['xs', 'ys'], rows=64, lo_len=0, hi_len=9)
    frames = (f, g['exchange'](f))
    seen = set()
    for _, term in g['earlier_examples'](options.prior):
        seen.update(O['fingerprints'](term, frames))
    for path in (options.replica, options.school, *getattr(options, "exclude", ())):
        for term in O['index'](path).values():
            seen.update(O['fingerprints'](term, frames))
    return seen, frames


def cycles(seen, frames):
    """Walk an alternating cycle in the bipartite inner / outer operator graph."""
    rng = random.Random(SEED)
    edges, by_outer, by_inner = {}, defaultdict(list), defaultdict(list)
    for i, j in product(OPS, repeat=2):
        term = expr((i, j))
        keys = O['fingerprints'](term, frames)
        if not keys & seen and seq.nondegenerate(term, frames[0]):
            edges[i, j] = keys
            by_outer[j].append(i)
            by_inner[i].append(j)

    def path(outer, now, ins, outs, used, pairs):
        order = by_outer[now].copy()
        rng.shuffle(order)
        for i in order:
            if i in ins:
                continue
            a = edges[i, now]
            if a & used:
                continue
            last = len(ins) == N - 1
            choices = by_inner[i].copy()
            rng.shuffle(choices)
            for then in choices:
                if not (then == outer if last else then not in outs):
                    continue
                b = edges[i, then]
                if b & (a | used):
                    continue
                extended = pairs + [((i, now), (i, then))]
                if last:
                    yield extended, used | a | b
                else:
                    yield from path(outer, then, ins | {i}, outs | {then}, used | a | b, extended)

    pool = OPS.copy()
    rng.shuffle(pool)
    for o in pool:
        yield from path(o, o, set(), {o}, set(), [])


def contexts(cycle, known, frames, rng):
    """Use the same prefix and suffix on both sides of a comparison."""
    marked = {p for pair in cycle for p in pair}
    assert len(marked) == N * 2
    # A fourth use at depth four is shared. The fifth replaces the bare
    # pair in the indirect condition. Hold back even the unused outputs.
    plan = {'transfer': [3, 3, 4, 4, 5, 5, 5, 6, 6, 6],
            'validation': [3] * 4 + [4] * 4, 'stream': [3] * 3 + [4] * 5}
    found = {}
    for role, levels in plan.items():
        for k, depth in enumerate(levels):
            for idx, pair in enumerate(cycle):
                positions = list(range(depth - 1))
                rng.shuffle(positions)
                choices = list(product(OPS, repeat=depth - 2)) if depth <= 4 else None
                if choices:
                    rng.shuffle(choices)
                for attempt in range((depth - 1) * len(choices) if choices else 2500):
                    pos = positions[attempt % len(positions)]
                    context = choices[attempt // len(positions)] if choices else tuple(rng.choices(OPS, k=depth-2))
                    chains = [context[:pos] + p + context[pos:] for p in pair]
                    if any(sum(ij in marked for ij in pairwise(c)) != 1 for c in chains):
                        continue
                    terms = list(map(expr, chains))
                    if not all(seq.nondegenerate(t, frames[0]) for t in terms):
                        continue
                    a, b = (O['fingerprints'](t, frames) for t in terms)
                    if a & b or (a | b) & known:
                        continue
                    found[role, k, idx] = [(t, pos) for t in terms]
                    known.update(a | b)
                    break
                else:
                    return None
    return found


def emit(folder, cycle, found, world, indirect):
    folder.mkdir(parents=True)
    g['writer']['library_tasks'](folder / 'catalog.sexp', training_only=True)
    manifest = {}
    with (folder / 'shift.sexp').open('w') as shifted, (folder / 'retention.sexp').open('w') as test:
        g['catalog_challenges'](test, SEED)
        for role in ('stream', 'validation', 'transfer'):
            train = role == 'stream'
            items = [(k, idx, w) for r, k, idx in found if r == role for w in ([world] if train else [0, 1])]
            random.Random(f'{SEED}/{role}').shuffle(items)
            with (folder / (role + '.sexp')).open('w') as dst:
                for j, (k, idx, w) in enumerate(items):
                    term, pos = found[role, k, idx][w]
                    if train and k == 7 and not indirect:
                        term, pos = expr(cycle[idx][w]), 0
                    key = f'{role}-{j:05d}'
                    g['emit'](dst, term, key, training=train, seed=SEED)
                    manifest[key] = dict(depth=g['depth'](term), count=len(seq.term_ops(term)),
                                         expression=seq.term_str(term), family='AB'[w],
                                         cycle=idx, offset=pos, case=k)
                    if train:
                        g['challenge'](test, term, key, SEED)
                    if role == 'transfer':
                        other = f'shift-{j:05d}'
                        g['emit'](shifted, term, other, shift=True, seed=SEED)
                        manifest[other] = manifest[key]
    (folder / 'index.json').write_text(json.dumps(manifest, sort_keys=True, indent=1) + '\n')
    files = sorted(folder.iterdir())
    (folder / 'SHA256SUMS').write_text(''.join(
        f'{hashlib.sha256(f.read_bytes()).hexdigest()}  {f.name}\n' for f in files))


def verify(folder, cycle, seen, frames):
    shared, mixes, fresh = {}, {}, {}
    for label in ('directA', 'directB', 'indirectA', 'indirectB'):
        path = folder / label
        for item in ('catalog', 'validation', 'transfer', 'shift'):
            digest = hashlib.sha256((path / (item + '.sexp')).read_bytes()).hexdigest()
            assert shared.setdefault(item, digest) == digest
        counts = Counter()
        roles = Counter()
        all_keys = seen.copy()
        for task, term in O['index'](path).items():
            keys = O['fingerprints'](term, frames)
            assert not all_keys & keys
            all_keys.update(keys)
            for key in keys:
                assert fresh.setdefault(key, term) == term
            role = task.split('-')[0]
            roles[role] += 1
            if role == 'stream':
                counts.update(seq.term_ops(term))
        assert roles == {'stream': 96, 'validation': 192, 'transfer': 240}
        assert mixes.setdefault(label[:-1], counts) == counts
    print('World pairs', cycle)
    print('Prior, new fingerprints', len(seen), len(fresh))
    print('Shared inputs', shared)
    print('Training operators per world', {k: v.total() for k, v in mixes.items()})


def generate(o):
    seen, frames = earlier(o)
    for j, (cycle, marks) in enumerate(cycles(seen, frames)):
        uses = contexts(cycle, seen | marks, frames, random.Random(f'{SEED}/contexts/{j}'))
        if uses is not None:
            break
    else:
        raise ValueError('No complete cycle')
    print('Cycle index', j)
    for kind in ('direct', 'indirect'):
        for idx, w in enumerate('AB'):
            emit(o.out / (kind + w), cycle, uses, idx, kind == 'indirect')
    verify(o.out, cycle, seen, frames)


if __name__ == '__main__':
    p = ArgumentParser(description=__doc__)
    for arg in ('prior', 'replica', 'school', 'out'):
        p.add_argument(arg, type=Path)
    p.add_argument('--seed', type=int, default=SEED)
    p.add_argument('--exclude', nargs='+', type=Path, default=())
    args = p.parse_args()
    SEED = args.seed
    generate(args)

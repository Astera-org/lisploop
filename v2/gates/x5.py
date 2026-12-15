"""Launch one bounded X5 agenda, optionally resuming a matching checkpoint.

Examples, from v2 after make x5-tasks
    python3 -I gates/x5.py --out gates/results/x5/s1 --seed 1901 --seconds 3600
    python3 -I gates/x5.py --out gates/results/x5/s1 --seed 1901 --seconds 36000 --resume
Stop at the first completed job reaching a cumulative time, job or cell
limit. A single job can overshoot. --at-cells N ... saves additional
releases cN without changing the next decision.
"""

import argparse
import fcntl
import hashlib
import json
from pathlib import Path
import resource
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]
GATES = ROOT / 'gates'
DATA = GATES / 'results' / 'tasks' / 'x5'
POLICIES = ('standard', 'roots', 'adaptive')
ADMISSION = ('sweep', 'compositions', 'witness-first', 'general-first', 'probe-unseen')
SECTIONS = ('off', 'net', 'gross')
REQUIRED = ('off', 'reject', 'first', 'all', 'dependent')
SETTINGS = ('seed', 'panel', 'batch', 'budget', 'trial', 'transport', 'packed', 'joint',
            'nominate_uses', 'staged', 'acquisition', 'admission', 'split', 'confirm_model', 'sections', 'relations',
            'rank_retries', 'select_inputs', 'open_calls', 'infer_callbacks', 'required_answers', 'nominate_contexts', 'learn_productions')


def fingerprint(options):
    code = sorted(ROOT.glob('*.lisp')) + [GATES / f for f in (
        'common.lisp', 'discovery.lisp', 'x5-data.lisp', 'x5.lisp', 'x5.py')]
    training = [DATA / (f + '.sexp') for f in ('catalog', 'stream', 'validation')]
    manifest = {
        'sbcl': subprocess.check_output([options.sbcl, '--version'], text=True).strip(),
        'settings': {name: getattr(options, name) for name in SETTINGS},
        'sha256': {str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest()
                   for p in code + training},
    }
    raw = json.dumps(manifest, sort_keys=True, indent=2) + '\n'
    return raw, hashlib.sha256(raw.encode()).hexdigest()


def verify_checkpoint(path):
    """Check the state and its committed journal prefix before either is read in Lisp.

    An interrupted writer may have appended arbitrary bytes after the prefix.
    Only the runner that holds the lock may discard that uncommitted tail.
    """
    state, marker, stamp = path.read_bytes().rpartition(b'\n; sha256 ')
    if not marker or len(stamp.split()) != 3:
        raise SystemExit(f'Incomplete checkpoint {path}')
    expected, offset, prefix = stamp.decode('ascii').split()
    if hashlib.sha256(state + b'\n').hexdigest() != expected:
        raise SystemExit(f'State checksum mismatch in {path}')
    remaining = int(offset)
    log_digest = hashlib.sha256()
    with path.with_name('events.sexp').open('rb') as f:
        while remaining > 0:
            chunk = f.read(min(remaining, 1024 * 1024))
            if not chunk:
                raise SystemExit(f'Short journal for {path}')
            log_digest.update(chunk)
            remaining -= len(chunk)
    if remaining or log_digest.hexdigest() != prefix:
        raise SystemExit(f'Journal checksum mismatch for {path}')
    return int(offset)


def launch(options, out):
    raw, digest = fingerprint(options)
    manifest = out / 'manifest.json'
    state = out / 'state.sexp'
    if options.resume:
        if not state.exists() or manifest.read_text() != raw:
            raise SystemExit('Missing checkpoint or mismatch in kernel, task data or training parameters')
        verify_checkpoint(state)
    else:
        if manifest.exists() or state.exists() or (out / 'events.sexp').exists():
            raise SystemExit('X5 run already present. Pass --resume or select a fresh output folder.')
        manifest.write_text(raw)
    enums = {'acquisition': POLICIES, 'admission': ADMISSION, 'sections': SECTIONS,
             'required_answers': REQUIRED}
    args = [enums[name].index(getattr(options, name)) if name in enums else int(getattr(options, name))
            for name in SETTINGS]
    # Publication and stopping boundaries, like the heap, are external
    # to the learner. The manifest pins everything that can affect a job.
    cells = getattr(options, 'cells', 0)
    marks = sorted(set(getattr(options, 'at_cells', ())))
    args += [options.seconds, options.steps, options.interval, int(options.resume), cells, *marks]
    cmd = [options.sbcl, '--noinform', '--dynamic-space-size', str(options.heap),
           '--script', 'gates/x5.lisp', str(out) + '/', digest] + list(map(str, args))
    start = time.monotonic()
    result = subprocess.run(cmd, cwd=ROOT)
    usage = resource.getrusage(resource.RUSAGE_CHILDREN)
    record = dict(status=result.returncode, resume=options.resume, steps=options.steps,
                  heap_mib=options.heap, interval=options.interval,
                  seconds=options.seconds, cells=cells, at_cells=marks, elapsed=time.monotonic() - start,
                  cpu=usage.ru_utime + usage.ru_stime, peak_kib=usage.ru_maxrss)
    with (out / 'process.jsonl').open('a') as f:
        f.write(json.dumps(record, sort_keys=True) + '\n')
    print(record, flush=True)
    if not result.returncode:
        verify_checkpoint(state)
    return result.returncode


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--resume', action='store_true')
    parser.add_argument('--sbcl', default='sbcl')
    parser.add_argument('--heap', type=int, default=12000)
    parser.add_argument('--interval', type=int, default=120)
    parser.add_argument('--seed', type=int, default=1901)
    parser.add_argument('--panel', type=int, default=24)
    parser.add_argument('--batch', type=int, default=24)
    parser.add_argument('--budget', type=int, default=5000000)
    parser.add_argument('--trial', type=int, default=1000000)
    parser.add_argument('--transport', action='store_true',
                        help='enable the experimental pairwise ordering and degree routes')
    parser.add_argument('--packed', action='store_true',
                        help='refine a graph of alternative derivations in the witness bank')
    parser.add_argument('--split', action='store_true',
                        help='try the witness bank first and share exact prices within passive comparisons')
    parser.add_argument('--confirm-model', action='store_true',
                        help='also require improvements on the full model panel at the initial budget')
    parser.add_argument('--relations', action='store_true',
                        help='use observation constraints on admitted functions in training and scoring')
    parser.add_argument('--sections', choices=SECTIONS, default='off',
                        help='also try recurring sections priced by net or gross savings')
    parser.add_argument('--joint', action='store_true',
                        help='admit and retire the same names in both search views')
    parser.add_argument('--nominate-uses', action='store_true',
                        help='try additions called by checked answers before the removal sweep')
    parser.add_argument('--acquisition', choices=POLICIES, default='standard',
                        help='Training stream search strategy, independent of deployment approval')
    parser.add_argument('--select-inputs', action='store_true',
                        help='Use open requirements and select input values when the examples permit it')
    parser.add_argument('--open-calls', action='store_true',
                        help='Infer a tuple of callback bodies for an existing operation and review rival traces')
    parser.add_argument('--required-answers', choices=REQUIRED, default='off',
                        help='Test necessary function results before enumeration (implies --open-calls)')
    parser.add_argument('--nominate-contexts', action='store_true',
                        help='Propose definitions from general equations on functions')
    parser.add_argument('--learn-productions', action='store_true',
                        help='Price a syntax model learned from solutions (implies --packed --split)')
    parser.add_argument('--infer-callbacks', action='store_true',
                        help='Nominate open definitions learned from checked programs in each abstraction job')
    parser.add_argument('--rank-retries', action='store_true',
                        help='Order equally visited stream problems using earlier failed search traces')
    parser.add_argument('--admission', choices=ADMISSION, default='sweep',
                        help='Price a cohort, nominate joint calls, or also probe unseen single-view proposals')
    parser.add_argument('--staged', action='store_true',
                        help='finish the initial cohort before the stream, then drain a single pass')
    parser.add_argument('--seconds', type=int, default=0)
    parser.add_argument('--steps', type=int, default=0)
    parser.add_argument('--cells', type=int, default=0, help='stop after reaching this cumulative work at a job boundary')
    parser.add_argument('--at-cells', type=int, nargs='+', default=[],
                        help='publish cN on first crossing each N, only future crossings on resume')
    options = parser.parse_args()
    if options.required_answers != 'off':
        options.open_calls = True
    if options.learn_productions:
        options.packed = options.split = True
    if options.rank_retries and options.staged:
        parser.error('Staged training has no stream retries to order')
    if options.admission != 'sweep' and (options.joint or options.nominate_uses):
        parser.error('--joint and --nominate-uses apply only to sweep admission')
    if min(options.seconds, options.steps, options.cells) < 0 or not (
            options.seconds or options.steps or options.cells or options.staged):
        parser.error('Provide a positive time, step or cell limit or use --staged')
    if any(mark <= 0 for mark in options.at_cells):
        parser.error('Cell release thresholds must be positive')
    if not (0 < options.panel <= 64 and min(options.batch, options.budget, options.trial, options.interval) > 0):
        parser.error('Use 1 to 64 panel tasks and positive budgets, batch size and interval')
    out = options.out.resolve()
    out.mkdir(exist_ok=True, parents=True)
    with (out / 'run.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        return launch(options, out)


if __name__ == '__main__':
    raise SystemExit(main())

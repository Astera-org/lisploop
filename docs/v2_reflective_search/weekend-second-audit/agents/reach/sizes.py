#!/usr/bin/env python3
"""Sizes per reachability class, switch census, structure census, dynamic comparison.

    python3 -I sizes.py WORK_V2 HEAD_V2 OUT_DIR

Reads what scan.lisp, graph.lisp and dyn.lisp wrote to OUT_DIR, runs cccc on every kernel file
of both trees, and writes functions.tsv, switches.tsv, structs.tsv, files.tsv, tables.md.
"""
import collections
import csv
import glob
import json
import os
import re
import subprocess
import sys

WORK, HEAD, OUT = sys.argv[1].rstrip('/'), sys.argv[2].rstrip('/'), sys.argv[3].rstrip('/')
DOCS = sys.argv[4].rstrip('/') if len(sys.argv) > 4 else '/home/tlh24/lisploop/docs'   # only read
CLASSES = ['R0', 'R1', 'R2a', 'R2b', 'R2c', 'R3', 'R4']
FUNCTION_KINDS = ('defun', 'defmacro', 'defmethod', 'defgeneric')


def read_tsv(path):
    with open(path, newline='') as f:
        return list(csv.DictReader(f, delimiter='\t', quoting=csv.QUOTE_NONE))


def write_tsv(path, header, rows):
    with open(path, 'w') as f:
        f.write('\t'.join(header) + '\n')
        for r in rows:
            f.write('\t'.join(str(r.get(h, '')) for h in header) + '\n')


def lisp_files(root):
    return sorted(os.path.basename(p) for p in glob.glob(root + '/*.lisp'))


def wc(path):
    with open(path, 'rb') as f:
        return f.read().count(b'\n')


# ---------------------------------------------------------------- cccc

def cccc(path):
    """Per toplevel function entry of cccc: (line, cyclomatic, cognitive), children included; and
    the file's own totals."""
    data = json.loads(subprocess.run(['cccc', '--no-config', path], capture_output=True, text=True, check=True).stdout)
    f = data['files'][0]
    def total(fn):
        cy, co = fn['cyclomatic'], fn['cognitive']
        for c in fn.get('children', []):
            a, b = total(c)
            cy += a
            co += b
        return cy, co
    entries = [(fn['line'],) + total(fn) for fn in f['functions']]
    # The file's own figures can exceed the sum over its functions. measure_complexity.sh reads
    # the summary, which is the sum over functions, so that is what a file's total is here.
    return entries, sum(e[1] for e in entries), sum(e[2] for e in entries)


work_files, head_files = lisp_files(WORK), lisp_files(HEAD)
new_files = [f for f in work_files if f not in head_files]
cc_work = {f: cccc(f'{WORK}/{f}') for f in work_files}
cc_head = {f: cccc(f'{HEAD}/{f}') for f in head_files}


def points(cy, co):
    return (cy + co) / 2


# ---------------------------------------------------------------- nodes, spans, status

nodes = read_tsv(f'{OUT}/nodes.tsv')
wforms = read_tsv(f'{OUT}/work-forms.tsv')
hforms = read_tsv(f'{OUT}/head-forms.tsv')
node_at = {(n['file'], int(n['line0'])): n for n in nodes}

head_index = collections.defaultdict(list)
for h in hforms:
    head_index[(h['kind'], h['name'])].append(h)
head_hash = collections.defaultdict(list)
for h in hforms:
    head_hash[(h['kind'], h['code_hash'])].append(h)

# every line of a file belongs to the next toplevel form at or after it; lines after the last
# form are 'trailing'
span_of = {}
meta_lines = collections.Counter()      # in-package, declaim, defpackage and trailing lines
by_file = collections.defaultdict(list)
for w in wforms:
    by_file[w['file']].append(w)
file_lines = {f: wc(f'{WORK}/{f}') for f in work_files}
head_lines = {f: wc(f'{HEAD}/{f}') for f in head_files}
for f, forms in by_file.items():
    prev_end = 0
    for w in sorted(forms, key=lambda w: int(w['line0'])):
        span = int(w['line1']) - prev_end
        prev_end = int(w['line1'])
        key = (f, int(w['line0']))
        if key in node_at:
            span_of[key] = span
            node_at[key]['code_hash'] = w['code_hash']
            node_at[key]['form_kind'] = w['kind']
        else:
            meta_lines[f] += span
    meta_lines[f] += file_lines[f] - prev_end


def added_lines(f):
    """Line numbers of the present file that a line diff against HEAD marks as added or changed."""
    if f not in head_lines:
        return set(range(1, file_lines[f] + 1))
    text = subprocess.run(['diff', '--unified=0', f'{HEAD}/{f}', f'{WORK}/{f}'], capture_output=True, text=True).stdout
    lines = set()
    for line in text.split('\n'):
        if line.startswith('@@'):
            plus = line.split()[2][1:].split(',')
            start, count = int(plus[0]), int(plus[1]) if len(plus) > 1 else 1
            lines.update(range(start, start + count))
    return lines


owner = {}                              # (file, line) -> node key, by span
for f, forms in by_file.items():
    prev_end = 0
    for w in sorted(forms, key=lambda w: int(w['line0'])):
        key = (f, int(w['line0']))
        for line in range(prev_end + 1, int(w['line1']) + 1):
            owner[(f, line)] = key if key in node_at else None
        prev_end = int(w['line1'])
added_in = collections.Counter()
added_meta = 0
for f in work_files:
    for line in added_lines(f):
        key = owner.get((f, line))
        if key:
            added_in[key] += 1
        else:
            added_meta += 1

# cccc points of each form at HEAD, by kind and name
head_points = collections.Counter()
head_seen = set()
for f in head_files:
    ranges = sorted((int(h['line0']), int(h['line1']), (h['kind'], h['name'])) for h in hforms if h['file'] == f)
    for line, cy, co in cc_head[f][0]:
        hit = [key for a, b, key in ranges if a <= line <= b]
        if hit:
            head_points[hit[0]] += (cy + co) / 2


def status(n):
    kind = n.get('form_kind', n['kind'])
    cands = head_index.get((kind, n['name']), [])
    if any(c['code_hash'] == n['code_hash'] and c['file'] == n['file'] for c in cands):
        return 'unchanged'
    if any(c['code_hash'] == n['code_hash'] for c in cands) or \
       any(c['name'] == n['name'] for c in head_hash.get((kind, n['code_hash']), [])):
        return 'moved'
    if cands:
        return 'changed'
    return 'new'


# cccc entries to nodes
entry_points = collections.Counter()
unattributed = collections.Counter()
for f in work_files:
    ranges = sorted((int(n['line0']), int(n['line1']), (f, int(n['line0']))) for n in nodes if n['file'] == f)
    for line, cy, co in cc_work[f][0]:
        hit = [key for a, b, key in ranges if a <= line <= b]
        if hit:
            entry_points[hit[0]] += points(cy, co)
        else:
            unattributed[f] += points(cy, co)

# ---------------------------------------------------------------- dynamic

def dyn_counts(pattern, skip=('name', 'file', 'line', 'load')):
    total = collections.Counter()
    files = sorted(glob.glob(f'{OUT}/{pattern}'))
    for p in files:
        for r in read_tsv(p):
            total[(r['name'], r['file'])] += sum(int(v) for k, v in r.items() if k not in skip)
    return total, files


dyn_default, dyn_default_files = dyn_counts('dyn-default*.tsv')
dyn_x5, dyn_x5_files = dyn_counts('dyn-x5.tsv')
dyn_x5_opts, dyn_x5_opt_files = dyn_counts('dyn-x5-*.tsv')

# ---------------------------------------------------------------- per-node table

for n in nodes:
    key = (n['file'], int(n['line0']))
    n['span'] = span_of.get(key, int(n['lines']))
    n['cccc'] = entry_points.get(key, 0.0)
    n['status'] = status(n)
    n['added'] = added_in.get(key, 0)
    kn = (n.get('form_kind', n['kind']), n['name'])
    n['cccc_added'] = n['cccc'] - (head_points.get(kn, 0.0) if n['status'] in ('changed', 'unchanged', 'moved') else 0.0)
    n['group'] = 'new file' if n['file'] in new_files else ('old file, new' if n['status'] == 'new' else
                                                            'old file, changed' if n['status'] == 'changed'
                                                            else 'old file, unchanged')
    k = (n['name'], n['file'])
    n['ran_default'] = dyn_default.get(k, 0) if n['kind'] == 'defun' else ''
    n['ran_x5'] = dyn_x5.get(k, 0) if n['kind'] == 'defun' else ''
    n['ran_x5_options'] = dyn_x5_opts.get(k, 0) if n['kind'] == 'defun' else ''
    if n['class'] == 'R1':
        n['gate'] = ('any of: ' + n['unlocked_by']) if n['unlocked_by'] else ('all of: ' + n['needs'] if n['needs'] else '?')
    elif n['class'] == 'R2b':
        n['gate'] = ('x5 option: ' + n['x5_unlocked_by']) if n['x5_unlocked_by'] else \
                    ('x5 options together' if n['in_x5_runner_options'] == '1' else 'x5-score / x5-account arms only')
    elif n['class'] == 'R2c':
        n['gate'] = 'agenda roots, a kernel switch with no x5 flag'
    elif n['class'] == 'R3':
        n['gate'] = '+'.join(x for x, on in (('gates', n['in_gates']), ('tests', n['in_tests'])) if on == '1')
    else:
        n['gate'] = ''

write_tsv(f'{OUT}/functions.tsv',
          ['name', 'kind', 'file', 'line0', 'lines', 'span', 'added', 'cccc', 'cccc_added', 'class', 'gate', 'status', 'group',
           'ran_default', 'ran_x5', 'ran_x5_options', 'in_x5_default', 'in_gates', 'in_tests', 'n_callers', 'r0_via', 'first_via'],
          nodes)

# ---------------------------------------------------------------- tables

md = []
def out(line=''):
    md.append(line)


def table(header, rows, align=None):
    out('| ' + ' | '.join(header) + ' |')
    out('|' + '|'.join('---' if i == 0 else '---:' for i in range(len(header))) + '|')
    for r in rows:
        out('| ' + ' | '.join(str(x) for x in r) + ' |')
    out()


def fmt(x):
    return f'{x:,.0f}' if x else '·'


def cell(lines, pts):
    return f'{lines:,.0f} / {pts:,.0f}' if (lines or pts) else '·'


def agg(rows, key=lambda n: n['class']):
    lines, pts = collections.Counter(), collections.Counter()
    for n in rows:
        lines[key(n)] += n['span']
        pts[key(n)] += n['cccc']
    return lines, pts


def class_key(n):
    """R0 split by whether the function ran in the default dynamic sample."""
    if n['class'] == 'R0':
        if n['kind'] == 'defun':
            return 'R0 ran' if n['ran_default'] else 'R0 not run'
        return 'R0 data'
    return n['class']


COLS = ['R0 ran', 'R0 not run', 'R0 data', 'R1', 'R2a', 'R2b', 'R2c', 'R3', 'R4']

tot_work = sum(points(c[1], c[2]) for c in cc_work.values())
tot_head = sum(points(c[1], c[2]) for c in cc_head.values())
out(f'# Reach of the kernel: sizes by class')
out()
out(f'Kernel now: {sum(file_lines.values()):,} lines, {tot_work:,.1f} cccc points '
    f'(mean of cyclomatic {sum(c[1] for c in cc_work.values()):,} and cognitive {sum(c[2] for c in cc_work.values()):,}). '
    f'At HEAD: {sum(head_lines.values()):,} lines, {tot_head:,.1f} points.')
out()
out('Each cell is lines / cccc points. Lines are counted with the comment and blank lines that precede a '
    'toplevel form, so a row sums to the file. "meta" is in-package, declaim and trailing lines. '
    '"R0 ran": functions that ran in the dynamic sample of default solve-task; "R0 not run": static R0 functions '
    'that did not; "R0 data": structures, variables and load-time forms in R0.')
out()

def file_row(f, rows, extra=()):
    lines, pts = agg(rows, class_key)
    return [f, *extra, *[cell(lines[c], pts[c]) for c in COLS], fmt(meta_lines[f])]

out('## The 21 new files')
out()
rows = []
for f in new_files:
    rows.append(file_row(f[:-5], [n for n in nodes if n['file'] == f],
                         (f'{file_lines[f]:,} / {points(cc_work[f][1], cc_work[f][2]):,.0f}',)))
lines, pts = agg([n for n in nodes if n['file'] in new_files], class_key)
rows.append(['**all new files**', f'{sum(file_lines[f] for f in new_files):,} / '
             f'{sum(points(cc_work[f][1], cc_work[f][2]) for f in new_files):,.0f}',
             *[cell(lines[c], pts[c]) for c in COLS], fmt(sum(meta_lines[f] for f in new_files))])
table(['file', 'file total', *COLS, 'meta'], rows)

for title, group in (('Pre-existing files: forms that are new since HEAD', 'old file, new'),
                     ('Pre-existing files: forms that existed at HEAD and whose code changed (the whole form is counted)', 'old file, changed'),
                     ('Pre-existing files: unchanged since HEAD (moved forms count as unchanged)', 'old file, unchanged')):
    out('## ' + title)
    out()
    rows = []
    for f in work_files:
        if f in new_files:
            continue
        sel = [n for n in nodes if n['file'] == f and n['group'] == group]
        if not sel:
            continue
        l, p = agg(sel, class_key)
        rows.append([f[:-5], cell(sum(l.values()), sum(p.values())), *[cell(l[c], p[c]) for c in COLS]])
    sel = [n for n in nodes if n['group'] == group]
    l, p = agg(sel, class_key)
    rows.append(['**all**', cell(sum(l.values()), sum(p.values())), *[cell(l[c], p[c]) for c in COLS]])
    table(['file', 'total', *COLS], rows)

out('## Totals per class')
out()
rows = []
groups = ['new file', 'old file, new', 'old file, changed', 'old file, unchanged']
for g in groups + ['all']:
    sel = [n for n in nodes if g == 'all' or n['group'] == g]
    l, p = agg(sel, class_key)
    rows.append([g, cell(sum(l.values()), sum(p.values())), *[cell(l[c], p[c]) for c in COLS]])
table(['group', 'total', *COLS], rows)
out(f'meta lines (not in any class): {sum(meta_lines.values()):,}. cccc points outside any toplevel form: '
    f'{sum(unattributed.values()):,.1f}.')
out()

out('### The same, as shares of the new code (new files plus new forms of old files)')
out()
sel = [n for n in nodes if n['group'] in ('new file', 'old file, new')]
l, p = agg(sel, class_key)
tl, tp = sum(l.values()), sum(p.values())
table(['', *COLS], [['lines', *[f'{l[c]:,.0f} ({100 * l[c] / tl:.0f}%)' for c in COLS]],
                    ['cccc', *[f'{p[c]:,.0f} ({100 * p[c] / tp:.0f}%)' for c in COLS]]])

out('### Added lines and added cccc points by class')
out()
out('Added lines: lines of the present file that `diff` against HEAD marks as added or changed, counted in the '
    'form that holds them (a new file is all added). Added cccc: the points of a new form, or the points of a '
    'changed form minus the points of the form of the same kind and name at HEAD. This is the best measure here of '
    '"the new code".')
out()
rows = []
for label, sel in (('new files', [n for n in nodes if n['group'] == 'new file']),
                   ('old files', [n for n in nodes if n['group'] != 'new file']),
                   ('all', nodes)):
    l, p = collections.Counter(), collections.Counter()
    for n in sel:
        l[class_key(n)] += n['added']
        p[class_key(n)] += n['cccc_added']
    rows.append([label, cell(sum(l.values()), sum(p.values())), *[cell(l[c], p[c]) for c in COLS]])
    if label == 'all':
        tl, tp = sum(l.values()), sum(p.values())
        rows.append(['share of lines', '100%', *[f'{100 * l[c] / tl:.1f}%' for c in COLS]])
        rows.append(['share of cccc', '100%', *[f'{100 * p[c] / tp:.1f}%' for c in COLS]])
table(['', 'total', *COLS], rows)
removed = [(k, v) for k, v in head_points.items() if k not in {(n.get('form_kind', n['kind']), n['name']) for n in nodes}]
out(f"Added lines outside any form (meta): {added_meta}. Forms of HEAD that no longer exist: "
    f"{len([h for h in hforms if (h['kind'], h['name']) not in {(n.get('form_kind', n['kind']), n['name']) for n in nodes} and h['kind'] in FUNCTION_KINDS])} "
    f"functions, {sum(v for k, v in removed):,.0f} cccc points, so the net growth is "
    f"{tot_work - tot_head:,.0f} points and {sum(file_lines.values()) - sum(head_lines.values()):,} lines.")
out()

out('## Functions only (defun, defmacro, defmethod), counts')
out()
rows = []
for g in groups + ['all']:
    sel = [n for n in nodes if (g == 'all' or n['group'] == g) and n['kind'] in FUNCTION_KINDS]
    c = collections.Counter(class_key(n) for n in sel)
    rows.append([g, len(sel), *[c[k] or '·' for k in COLS]])
table(['group', 'functions', *COLS], rows)

# cccc and lines per file at HEAD and now
out('## Lines and cccc points per file, HEAD and now')
out()
rows = []
for f in work_files:
    hl = head_lines.get(f)
    hp = points(cc_head[f][1], cc_head[f][2]) if f in cc_head else None
    wp = points(cc_work[f][1], cc_work[f][2])
    rows.append([f[:-5], hl if hl is not None else 'new', file_lines[f],
                 f'{file_lines[f] - (hl or 0):+,}', f'{hp:,.1f}' if hp is not None else 'new', f'{wp:,.1f}',
                 f'{wp - (hp or 0):+,.1f}'])
rows.append(['**total**', sum(head_lines.values()), sum(file_lines.values()),
             f'{sum(file_lines.values()) - sum(head_lines.values()):+,}', f'{tot_head:,.1f}', f'{tot_work:,.1f}',
             f'{tot_work - tot_head:+,.1f}'])
table(['file', 'lines HEAD', 'lines now', 'change', 'cccc HEAD', 'cccc now', 'change'], rows)
write_tsv(f'{OUT}/files.tsv', ['file', 'lines_head', 'lines_now', 'cccc_head', 'cccc_now'],
          [dict(file=f, lines_head=head_lines.get(f, ''), lines_now=file_lines[f],
                cccc_head=points(cc_head[f][1], cc_head[f][2]) if f in cc_head else '',
                cccc_now=points(cc_work[f][1], cc_work[f][2])) for f in work_files])

# ---------------------------------------------------------------- R1 by switch

out('## R1 by switch')
out()
out('"alone": functions that become reachable from solve-task when this one special is made free and every other '
    'stays at its default. "needed": R1 functions that no single switch unlocks and that stay unreachable '
    'while this special keeps its default. Lines / cccc as above.')
out()
alone, needed = collections.defaultdict(list), collections.defaultdict(list)
for n in nodes:
    if n['class'] != 'R1':
        continue
    for s in n['unlocked_by'].split():
        alone[s].append(n)
    if not n['unlocked_by']:
        for s in n['needs'].split():
            needed[s].append(n)
values = {r['special']: r for r in read_tsv(f'{OUT}/special-values.tsv')}
rows = []
for s in sorted(set(alone) | set(needed), key=lambda s: -sum(n['span'] for n in alone[s] + needed[s])):
    a, b = alone[s], needed[s]
    rows.append([f'`{s}`', values.get(s, {}).get('load_value', ''),
                 len([n for n in a if n['kind'] in FUNCTION_KINDS]), cell(sum(n['span'] for n in a), sum(n['cccc'] for n in a)),
                 len([n for n in b if n['kind'] in FUNCTION_KINDS]), cell(sum(n['span'] for n in b), sum(n['cccc'] for n in b)),
                 ', '.join(f'{k[:-5]} {v}' for k, v in collections.Counter(n['file'] for n in a + b).most_common(4))])
table(['special', 'default', 'fns alone', 'lines / cccc alone', 'fns needed', 'lines / cccc needed', 'files'], rows)
r1 = [n for n in nodes if n['class'] == 'R1']
def lines_of(sel):
    return sum(n['span'] for n in sel)


out('R1 against the X5 agenda (lines / cccc; static columns nest left to right):')
out()
rows = []
for label, sel in (('all R1', r1), ('R1 in the 21 new files', [n for n in r1 if n['group'] == 'new file'])):
    a = [n for n in sel if n['in_x5_default'] == '1']
    b = [n for n in sel if n['in_x5_runner_options'] == '1']
    c = [n for n in sel if n['in_x5_anyswitch'] == '1']
    ran_a = [n for n in sel if n['kind'] == 'defun' and n['ran_x5']]
    ran_b = [n for n in sel if n['kind'] == 'defun' and (n['ran_x5'] or n['ran_x5_options'])]
    pts = lambda v: sum(n['cccc'] for n in v)
    rows.append([label, cell(lines_of(sel), pts(sel)), cell(lines_of(a), pts(a)), cell(lines_of(b), pts(b)),
                 cell(lines_of(c), pts(c)), cell(lines_of(sel) - lines_of(c), pts(sel) - pts(c)),
                 cell(lines_of(ran_a), pts(ran_a)), cell(lines_of(ran_b), pts(ran_b))])
table(['', 'total', 'static: default X5 agenda', 'static: x5.py options free', 'static: agenda, any kernel switch',
       'no agenda reach', 'ran: X5 quick, defaults', 'ran: X5 quick, defaults or 13 flags on'], rows)

out('## R2b by x5.py option (the runner of gates/x5.lisp)')
out()
x5alone = collections.defaultdict(list)
r2b = [n for n in nodes if n['class'] == 'R2b']
for n in r2b:
    for s in n['x5_unlocked_by'].split():
        x5alone[s].append(n)
rows = [[f'`{s}`', len([n for n in v if n['kind'] in FUNCTION_KINDS]), cell(sum(n['span'] for n in v), sum(n['cccc'] for n in v)),
         ', '.join(f'{k[:-5]} {c}' for k, c in collections.Counter(n['file'] for n in v).most_common(4))]
        for s, v in sorted(x5alone.items(), key=lambda kv: -sum(n['span'] for n in kv[1]))]
table(['special set by an x5.py flag', 'fns', 'lines / cccc', 'files'], rows)
rest = [n for n in r2b if not n['x5_unlocked_by']]
out(f"R2b forms no single option unlocks: {len(rest)} "
    f"({sum(n['span'] for n in rest):,} lines); of these {len([n for n in rest if n['in_x5_runner_options'] != '1'])} "
    f"({sum(n['span'] for n in rest if n['in_x5_runner_options'] != '1'):,} lines) are reached only from "
    f"gates/x5-score.lisp or gates/x5-account.lisp.")
out()

# ---------------------------------------------------------------- dynamic comparison

out('## Dynamic cross-check')
out()
defuns = [n for n in nodes if n['kind'] == 'defun']
ran = [n for n in defuns if n['ran_default']]
out(f"Default solve-task, {len(dyn_default_files)} result files: {len(ran)} functions ran "
    f"({sum(n['span'] for n in ran):,} lines, {sum(n['cccc'] for n in ran):,.0f} cccc). "
    f"Static R0 has {len([n for n in defuns if n['class'] == 'R0'])} functions. "
    f"Ran but not static R0: {len([n for n in ran if n['class'] != 'R0'])}.")
out()
rows = []
for g in groups:
    s0 = [n for n in defuns if n['group'] == g and n['class'] == 'R0']
    r = [n for n in defuns if n['group'] == g and n['ran_default']]
    rows.append([g, len([n for n in defuns if n['group'] == g]), len(s0), cell(sum(n['span'] for n in s0), sum(n['cccc'] for n in s0)),
                 len(r), cell(sum(n['span'] for n in r), sum(n['cccc'] for n in r))])
table(['group', 'functions', 'static R0', 'lines / cccc', 'ran', 'lines / cccc'], rows)
for g in ('new file', 'old file, new', 'old file, changed'):
    r = sorted((n for n in defuns if n['group'] == g and n['ran_default']), key=lambda n: (n['file'], int(n['line0'])))
    out(f'Functions that ran, {g} ({len(r)}):')
    out()
    byf = collections.defaultdict(list)
    for n in r:
        byf[n['file']].append(n['name'] + ('' if n['status'] != 'changed' else '*'))
    for f, names in byf.items():
        out(f'- {f}: ' + ', '.join(names))
    out()
    nr = sorted((n for n in defuns if n['group'] == g and n['class'] == 'R0' and not n['ran_default']),
                key=lambda n: (n['file'], int(n['line0'])))
    out(f'Static R0 that did not run, {g} ({len(nr)}):')
    out()
    byf = collections.defaultdict(list)
    for n in nr:
        byf[n['file']].append(f"{n['name']} (via {n['r0_via']})")
    for f, names in byf.items():
        out(f'- {f}: ' + ', '.join(names))
    out()
out('(* marks a function that existed at HEAD and was changed.)')
out()
if dyn_x5_files:
    rx = [n for n in defuns if n['ran_x5']]
    out(f"X5 quick agenda at the defaults of x5.py: {len(rx)} functions ran "
        f"({sum(n['span'] for n in rx):,} lines). Static default-X5 reach has "
        f"{len([n for n in defuns if n['in_x5_default'] == '1'])} functions. Ran but not in it: "
        f"{len([n for n in rx if n['in_x5_default'] != '1'])}.")
    out()
    rows = []
    for g in groups:
        for label, pred in (('ran in default solve-task too', lambda n: n['ran_default']),
                            ('ran in X5 only', lambda n: not n['ran_default'])):
            r = [n for n in rx if n['group'] == g and pred(n)]
            c = collections.Counter(n['class'] for n in r)
            rows.append([g, label, len(r), cell(sum(n['span'] for n in r), sum(n['cccc'] for n in r)),
                         *[c[k] or '·' for k in CLASSES]])
    table(['group', '', 'functions', 'lines / cccc', *CLASSES], rows)
    byf = collections.Counter()
    for n in rx:
        if n['group'] == 'new file':
            byf[n['file']] += 1
    out('X5 quick run, functions that ran per new file: ' + ', '.join(f'{f[:-5]} {c}' for f, c in sorted(byf.items())))
    out()
    static_x5 = [n for n in defuns if n['in_x5_default'] == '1' and n['group'] == 'new file']
    out(f"New-file functions in the static default-X5 reach: {len(static_x5)}; of these {len([n for n in static_x5 if n['ran_x5']])} ran.")
    out()
if dyn_x5_opt_files:
    ro = [n for n in defuns if n['ran_x5_options'] and not n['ran_x5'] and not n['ran_default']]
    out(f"X5 runs with option flags ({', '.join(os.path.basename(p) for p in dyn_x5_opt_files)}): "
        f"{len(ro)} more functions ran that ran in neither run above; by class: "
        + ', '.join(f'{k} {v}' for k, v in sorted(collections.Counter(n['class'] for n in ro).items())))
    out()

# ---------------------------------------------------------------- switch census

CATEGORY = {
    # feature switches: a value turns a mechanism on or selects a variant
    'switch': '''*use-order-transport* *use-degree-transport* *coordinate-mode* *use-linear-pullbacks*
        *stage-witnesses* *witness-sites* *use-packed-witnesses* *pace-witnesses* *choose-witness-row*
        *refine-witnesses* *refine-requirements* *open-calls* *required-answers* *call-contexts* *observe-steps*
        *use-conflict-cuts* *guarded-projections* *stop-on-search-defect* *use-validation-witnesses*
        *rank-retries* *learn-productions* *acquisition-policy* *use-nomination-support* *joint-dictionary*
        *nominate-solutions* *composition-only* *placement-order* *share-validation-prices* *fixed-module-panel*
        *probe-unseen-placements* *section-pricing* *infer-callbacks* *confirm-model* *nominate-contexts*''',
    # numeric caps; *separator-budget* 0 also turns its route off
    'cap': '*forest-limit* *separator-budget* *local-witness-size*',
    # learned or supplied data whose presence turns a mechanism on
    'data': '*scope-policy* *function-laws* *quotient-solvers* *witness-basis*',
    # per-task state, derived values and caches
    'state': '''*library-interface* *refinement-fits* *witness-ops* *witness-events* *step-start* *reserved-inputs*
        *wake-banks* *wake-extensions* *production-reserve* *position-table* *validation-uses* *validation-prices*
        *refutation-book*''',
    # optional counters and observers, nil by default
    'meter': '''*verification-ledger* *index-counts* *observe-variants* *partition-meter* *refutation-meter*
        *linear-meter* *step-meter* *demand-meter* *callback-meter* *observe-call-offer* *answer-meter*
        *dependent-meter* *production-meter*''',
    'table': '*guard-word-names* *uniform-primitives* *acquisition-modes* *response-primitives*',
    'constant': '+demand-fuel+',
}
category = {name: cat for cat, names in CATEGORY.items() for name in names.split()}


def var_table(path):
    best = {}
    for r in read_tsv(path):
        if r['name'] not in best or (best[r['name']]['init_form'] == '<unbound>' and r['init_form'] != '<unbound>'):
            best[r['name']] = r
    return best


wv, hv = var_table(f'{OUT}/work-vars.tsv'), var_table(f'{OUT}/head-vars.tsv')
new_vars = [r for r in wv.values() if r['name'] not in hv]
missing = [r['name'] for r in new_vars if r['name'] not in category]
if missing:
    print('UNCLASSIFIED NEW VARIABLES (add them to CATEGORY in sizes.py):', missing)
# who binds or assigns each new variable: a textual search for "(NAME " and "(setf NAME "
source_groups = {'kernel': glob.glob(f'{WORK}/*.lisp'),
          'gates': glob.glob(f'{WORK}/gates/*.lisp') + glob.glob(f'{WORK}/gates/*.py'),
          'tests': glob.glob(f'{WORK}/tests/*.lisp'),
          'docs': glob.glob(f'{DOCS}/**/*.lisp', recursive=True)}
texts = {p: open(p, errors='replace').read().lower() for v in source_groups.values() for p in v}


def binders(name, group, own_file=None):
    pat = re.compile(r'\((?:setf\s+|setq\s+)?' + re.escape(name) + r'[\s)]')
    return sorted(os.path.basename(p) for p in source_groups[group] if pat.search(texts[p]))


rows = []
for r in new_vars:
    r['bound_in_kernel'] = ' '.join(binders(r['name'], 'kernel'))
    r['bound_in_gates'] = ' '.join(binders(r['name'], 'gates'))
    r['bound_in_tests'] = ' '.join(binders(r['name'], 'tests'))
    r['docs_scripts'] = len(binders(r['name'], 'docs'))
    r['category'] = category.get(r['name'], 'unclassified')
    r['r0_value'] = values.get(r['name'], {}).get('r0_value', '')
    r['x5_default_value'] = values.get(r['name'], {}).get('x5_default_value', '')
    r['r1_forms_alone'] = len(alone.get(r['name'], []))
    r['r1_lines_alone'] = sum(n['span'] for n in alone.get(r['name'], []))
    rows.append(r)
write_tsv(f'{OUT}/switches.tsv', ['name', 'file', 'line', 'kind', 'category', 'init_form', 'load_value', 'r0_value',
                                 'x5_default_value', 'r1_forms_alone', 'r1_lines_alone', 'bound_in_kernel',
                                 'bound_in_gates', 'bound_in_tests', 'docs_scripts', 'doc_or_comment'], rows)
out('## Census of new special variables')
out()
out(f'{len(new_vars)} new defvar / defparameter / defconstant since HEAD ({len(hv)} at HEAD, {len(wv)} now). '
    f"Removed: {', '.join(sorted(set(hv) - set(wv))) or 'none'}.")
out()
cats = list(CATEGORY)
per_file = collections.defaultdict(collections.Counter)
for r in new_vars:
    per_file[r['file']][r['category']] += 1
table(['file', 'new', *cats],
      [[f[:-5], sum(c.values()), *[c[k] or '·' for k in cats]] for f, c in sorted(per_file.items(), key=lambda kv: -sum(kv[1].values()))]
      + [['**total**', len(new_vars), *[sum(c[k] for c in per_file.values()) for k in cats]]])
out('Feature switches (category by hand, see CATEGORY in sizes.py):')
out()
table(['switch', 'where', 'default', 'first line of docstring or comment'],
      [[f"`{r['name']}`", f"{r['file']}:{r['line']}", f"`{r['load_value']}`", r['doc_or_comment'][:110]]
       for r in new_vars if r['category'] == 'switch'])
out('Who sets each of these (a textual search for a binding or assignment; "docs" counts the Lisp scripts under '
    'docs/ that do, which are not roots of any class):')
out()
table(['variable', 'category', 'default', 'kernel files', 'gates', 'tests', 'docs'],
      [[f"`{r['name']}`", r['category'], f"`{r['load_value'][:12]}`", r['bound_in_kernel'].replace('.lisp', '') or '·',
        r['bound_in_gates'].replace('.lisp', '') or '·', r['bound_in_tests'].replace('.lisp', '') or '·', r['docs_scripts']]
       for r in new_vars if r['category'] in ('switch', 'cap', 'data')])
only_tests = [r['name'] for r in new_vars if r['category'] in ('switch', 'cap') and not r['bound_in_kernel'] and not r['bound_in_gates']]
out(f"Switches and caps that no kernel file and no gate ever sets ({len(only_tests)}): " + ', '.join(f'`{n}`' for n in only_tests) + '.')
out()
out('Caps and data that enable a mechanism:')
out()
table(['variable', 'where', 'category', 'default', 'first line of docstring or comment'],
      [[f"`{r['name']}`", f"{r['file']}:{r['line']}", r['category'], f"`{r['load_value'][:40]}`", r['doc_or_comment'][:100]]
       for r in new_vars if r['category'] in ('cap', 'data')])
changed = [(n, hv[n], wv[n]) for n in wv if n in hv and hv[n]['init_form'] != wv[n]['init_form']]
out('Changed defaults of variables that existed at HEAD: ' + ('none.' if not changed else ''))
out()
for n, h, w in changed:
    out(f"- `{n}` ({w['file']}:{w['line']}): `{h['init_form']}` -> `{w['init_form']}`")
out()

# literals
lits = read_tsv(f'{OUT}/work-literals.tsv')
out('## Numeric literals in the new files (not exhaustive)')
out()
pd = [l for l in lits if l['file'] in new_files and l['kind'] == 'parameter default']
lc = [l for l in lits if l['file'] in new_files and l['kind'] == 'literal in code']
out(f"{len(pd)} optional or keyword parameters default to a number, and {len(lc)} comparison or arithmetic calls have "
    f"a literal other than 0, 1, -1, 2 or 1/2 as an argument (out/work-literals.tsv). Per file: "
    + ', '.join(f'{f[:-5]} {c}' for f, c in collections.Counter(l['file'] for l in pd + lc).most_common()) + '.')
out()
out('Parameter defaults: ' + '; '.join(f"{l['function']} {l['text']}" for l in pd if l['text'].split(' = ')[1] not in ('0', '1', '2')))
out()

# ---------------------------------------------------------------- structures

ws, hs = read_tsv(f'{OUT}/work-structs.tsv'), read_tsv(f'{OUT}/head-structs.tsv')
hnames = {s['name'] for s in hs}
out('## Structures')
out()
out(f"{len(hs)} defstructs at HEAD, {len(ws)} now: {len([s for s in ws if s['name'] not in hnames])} new, "
    f"{len([s for s in hs if s['name'] not in {w['name'] for w in ws}])} removed. "
    f"Slots: {sum(int(s['nslots']) for s in hs)} at HEAD, {sum(int(s['nslots']) for s in ws)} now.")
out()
cw, ch = collections.Counter(s['file'] for s in ws), collections.Counter(s['file'] for s in hs)
table(['file', 'HEAD', 'now'], [[f[:-5], ch.get(f, '·'), cw[f]] for f in work_files if cw.get(f) or ch.get(f)]
      + [['**total**', len(hs), len(ws)]])
node_class = {(n['name'], n['file']): n['class'] for n in nodes if n['kind'] == 'defstruct'}
hslots = {s['name']: s for s in hs}
rows = []
for s in ws:
    s['class'] = node_class.get((s['name'], s['file']), '')
    s['new'] = '' if s['name'] in hnames else 'new'
    if s['name'] not in hnames:
        rows.append([s['name'], f"{s['file']}:{s['line0']}", s['class'], s['nslots'], s['slots'][:150]])
write_tsv(f'{OUT}/structs.tsv', ['name', 'file', 'line0', 'new', 'class', 'nslots', 'slots', 'numeric_slot_defaults', 'options'], ws)
c = collections.Counter(s['class'] for s in ws if s['name'] not in hnames)
out('New structures by class: ' + ', '.join(f'{k} {c[k]}' for k in CLASSES if c[k]) + '.')
out()
table(['new structure', 'where', 'class', 'slots', 'slot names'], rows)
grown = [(s['name'], int(hslots[s['name']]['nslots']), int(s['nslots'])) for s in ws
         if s['name'] in hslots and int(hslots[s['name']]['nslots']) != int(s['nslots'])]
out('Structures of HEAD whose slot count changed: ' + ', '.join(f'{n} {a}->{b}' for n, a, b in grown) + '.')
out()

# ---------------------------------------------------------------- cut table

def test_line(file, line0, line1, test, switches):
    """Line of the test inside the function: the first line that holds the start of the test as
    printed, else the first that names one of its specials, else the function's first line."""
    with open(f'{WORK}/{file}') as f:
        text = f.read().split('\n')[line0 - 1:line1]
    keys = [' '.join(test.split())[:24].lower()] + [w.lower() for w in switches.split() if w.startswith('*')]
    for key in keys:
        if not key:
            continue
        for i, line in enumerate(text):
            if key in ' '.join(line.split()).lower():
                return line0 + i
    return line0


cuts = read_tsv(f'{OUT}/cuts.tsv')
for c in cuts:
    c['line'] = c['line0'] if c['how'] == 'manual' else test_line(c['file'], int(c['line0']), int(c['line1']), c['test'], c['switches'])
    c['where'] = f"{c['file']}:{c['line']}"
write_tsv(f'{OUT}/cut-table.tsv', ['switches', 'where', 'function', 'how', 'test', 'functions_cut', 'dead_code'], cuts)
effective = [c for c in cuts if c['functions_cut']]
out('## Cuts applied for R0')
out()
out(f"{len(cuts)} tests in live R0 code are decided by the load-time value of a special or of a structure slot "
    f"({len(effective)} of them remove a reference to a kernel function, structure or variable; the rest only "
    f"remove inline code). {len([c for c in cuts if c['how'] == 'manual'])} cut is by hand (manual-cuts.lisp). "
    f"The table is out/cut-table.tsv. Cut sites that remove a reference, counted under every special the test names:")
out()
named = collections.Counter(w for c in effective for w in set(c['switches'].split())
                            if w.startswith('*') and w not in ('*kernel*', '*library*'))
out(', '.join(f'`{k}` {v}' for k, v in named.most_common()))
out()

with open(f'{OUT}/tables.md', 'w') as f:
    f.write('\n'.join(md) + '\n')
print('\n'.join(md))

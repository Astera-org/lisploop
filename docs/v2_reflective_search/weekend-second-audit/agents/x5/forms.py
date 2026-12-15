import re, sys
path = sys.argv[1]
lines = open(path).read().split('\n')
forms = []
cur = None
for i, l in enumerate(lines, 1):
    m = re.match(r'^\((def\w+|declaim)\s+\(?([^\s()]+)', l)
    if m and l.startswith('('):
        if cur: cur[2] = i-1
        cur = [m.group(2) if m.group(1)!='declaim' else 'declaim', i, None, m.group(1)]
        forms.append(cur)
if cur: cur[2] = len(lines)
for name, s, e, kind in forms:
    # trim trailing blank/comment lines belonging to next form
    ee = e
    while ee > s and (lines[ee-1].strip()=='' or lines[ee-1].lstrip().startswith(';;;')): ee -= 1
    print(f'{s}\t{ee}\t{ee-s+1}\t{kind}\t{name}')

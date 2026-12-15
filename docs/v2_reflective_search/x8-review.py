"""Check the X8 acquisition, withheld candidates and compiled evaluations."""
import argparse
from pathlib import Path
import re


def read(path):
    rows = path.read_text().splitlines()
    acquire = [r for r in rows if r.startswith('(:acquire ')]
    assert rows[:20] == acquire
    blocks = [m.splitlines() for m in '\n'.join(rows[20:]).split('(:host ')[1:]]
    assert len(blocks) == len(acquire) == 20
    for i, (r, group) in enumerate(zip(acquire, blocks)):
        _, op, _, seed, _, declared, _, count, _, host, _, status, _, route, _, price, _, paid, *_ = r.split()
        assert int(seed) == 9701 + i % 10 and count == '64' and int(price) <= 50_000_000
        assert int(paid) >= int(price) and group[0].startswith(op + ' :small ')
        assert ':wide 512 ' in group[0]
        checks = {a.split()[3]: a for a in group[1:] if a.startswith('(:program ')}
        for line in checks.values():
            assert ':errors 0 ' in line and ':fuel :stopped ' in line
        if i < 10:
            assert op == ':collect' and ':small 944 ' in group[0]
            if declared == 't':
                assert status == ':solved' and set(checks) == {':written', ':search'}
                expr = re.search(r' :answer (.+) :withheld nil :rival nil\)$', r)[1]
                assert ' :expr ' + expr + ' :bits ' in checks[':search']
            else:
                assert status == ':underdetermined' and set(checks) == {':written', ':withheld', ':rival'}
                assert group[-1].startswith('(:outside :collect') and ':distinct t' in group[-1]
        else:
            assert op == ':dependency' and status == ':unsolved' and set(checks) == {':written'}
        yield op[1:], seed, host, group[0].split(' :host-us ')[0], declared, status[1:], route.removeprefix(':'), price, int(paid)


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('control', type=Path)
    p.add_argument('aligned', type=Path)
    args = p.parse_args()
    print('operator\tseed\tbaseline\taligned\troute\tsearch\tpaid_control\tpaid_aligned')
    for a, b in zip(read(args.control), read(args.aligned), strict=True):
        assert a[:4] == b[:4] and (a[4], b[4]) == ('nil', 't') and a[6:8] == b[6:8]
        print(a[0], a[1], a[5], b[5], a[6], a[7], a[8], b[8], sep='\t')

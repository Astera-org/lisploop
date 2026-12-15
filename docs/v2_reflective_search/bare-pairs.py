"""Make an analyst-only probe of each latent function on 400 fresh rows."""
from argparse import ArgumentParser
import json
from pathlib import Path
import runpy

m = runpy.run_path(str(Path(__file__).with_name('recurrence.py')))
g, seed = m['g'], m['SEED']


def generate(folder, out):
    with out.open('x') as dst:
        for world in ('A', 'B'):
            data = json.loads((folder / ('direct' + world) / 'index.json').read_text())
            terms = {r['cycle']: g['parse_expression'](r['expression'])
                     for k, r in data.items() if k.startswith('stream-') and r['depth'] == 2}
            assert len(terms) == m['N']
            for idx in range(m['N']):
                name = f'{world}{idx:02d}'
                dst.write(f'(:name {name} :params ((pairprobe (:seq :int))) :returns (:seq :int)\n')
                for key, wide in ((':rows', False), (':wide', True)):
                    tag = f'{seed}/probe/{name}/{key}'
                    rows = g['rows'](terms[idx], ['xs'], tag, 200, wide)
                    g['writer']['write_rows'](dst, key, rows)
                dst.write(')\n')


if __name__ == '__main__':
    p = ArgumentParser(description=__doc__)
    p.add_argument('folder', type=Path)
    p.add_argument('out', type=Path)
    args = p.parse_args()
    generate(args.folder, args.out)

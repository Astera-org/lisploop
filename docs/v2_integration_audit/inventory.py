"""Reproduce the corpus manifest and navigable Markdown reading index (stdlib only)."""
from pathlib import Path
import hashlib
import re

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(__file__).resolve().parent
files = sorted(p for p in ROOT.rglob('*') if p.suffix in ('.md', '.lisp')
               and '.git' not in p.parts and OUT not in p.parents
               and p != OUT.with_suffix('.md'))
with (OUT / 'corpus.tsv').open('w') as out:
    out.write('path\tbytes\tsha256\n')
    for p in files:
        b = p.read_bytes()
        out.write(f'{p.relative_to(ROOT)}\t{len(b)}\t{hashlib.sha256(b).hexdigest()}\n')
with (OUT / 'markdown-index.txt').open('w') as out:
    for p in files:
        if p.suffix != '.md':
            continue
        out.write(f'\nFILE {p.relative_to(ROOT)}\n')
        text = p.read_text()
        for i, line in enumerate(text.splitlines(), 1):
            if re.match(r'^#{1,3} ', line):
                out.write(f'{i}: {line}\n')
        # Index design claims throughout every document, not merely its introduction.
        paras = re.split(r'\n\s*\n', text)
        selected = [s for s in paras if re.search(
            r'(?i)not built|not started|verdict|remaining|must |not yet|open question|UIP|DIP|self-description|kernel-found|agenda', s)]
        for s in selected[:12]:
            out.write(re.sub(r'\s+', ' ', s)[:900] + '\n')
print(f'{sum(p.suffix == ".md" for p in files)} Markdown, '
      f'{sum(p.suffix == ".lisp" for p in files)} Lisp files indexed')

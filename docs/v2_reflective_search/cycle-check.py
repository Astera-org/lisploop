"""Verify the compressed recurrence traces against rebuilt tasks and frozen code."""
from pathlib import Path
from runpy import run_path
from subprocess import run
from argparse import ArgumentParser
import tarfile

HERE = Path(__file__).resolve().parent
EVIDENCE = HERE/'results/recurrence'
restore = run_path(str(HERE/'versions.py'))['restore']
FOLLOW = ('same2', 'price2', 'local2')


def verify(o,tag):
    root = o.work/tag
    probes = root/'probes'
    probes.mkdir(parents=True)
    seeds = [10193,12409] if tag in FOLLOW else [2633,4567]
    for side in ('directA','directB','indirectA','indirectB'):
        version = 'follow-'+side if tag in FOLLOW else 'cycle-'+side+('-'+tag if tag!='cycle' else '')
        tree = root/(tag+'-'+side)
        restore(tree,HERE/'versions'/version,o.data/side)
        for seed in seeds:
            key = f'{side}-{seed}'
            folder = tree/f'v2/gates/results/{tag}{seed}'
            with tarfile.open(EVIDENCE/(tag+'-archives')/(key+'.tar.xz')) as tar:
                tar.extractall(folder,filter='data')
            for phase in ['pass1','state']:
                name = key+'-'+phase+'.tsv'
                path = probes/name
                data = (EVIDENCE/(tag+'-probes')/name).read_bytes()
                if o.repeat:
                    with path.open('wb') as out:
                        run(['sbcl','--script',HERE/'bare-pairs.lisp',folder/(phase+'.sexp'),o.repeat],
                            check=True,cwd=tree/'v2',stdout=out)
                    assert path.read_bytes()==data
                else:
                    path.write_bytes(data)
            if tag=='cycle' and o.repeat:
                path = probes/(key+'-cuts.tsv')
                with path.open('wb') as out:
                    run(['sbcl','--script',HERE/'cut-counts.lisp',folder/'pass1.sexp',folder/'state.sexp'],
                        check=True,cwd=tree/'v2',stdout=out)
                assert path.read_bytes()==(EVIDENCE/'cuts'/(key+'.tsv')).read_bytes()
    prefix = root/tag
    dest = root/'reports'
    run(['python3','-I',HERE/'recurrence-report.py',prefix,probes,dest,'--tag',tag,
         '--seeds', *map(str, seeds)],check=True)
    for path in (EVIDENCE/tag).glob('*.tsv'):
        assert path.read_bytes()==(dest/path.name).read_bytes(),path
    if tag=='cycle':
        rule = EVIDENCE/'restrict'
        for script,args,report in [('restrict',[prefix,rule],rule/'summary.tsv'),
                                    ('interaction',[root/'cycle-directA/v2'],EVIDENCE/'interaction.tsv')]:
            answer = run(['python3','-I',HERE/(script+'.py'),*args],capture_output=True,check=True)
            assert answer.stdout==report.read_bytes(),report
    print('Verified',tag,flush=True)


if __name__=='__main__':
    p = ArgumentParser(description=__doc__)
    p.add_argument('work',type=Path)
    p.add_argument('data',type=Path)
    p.add_argument('--repeat',type=Path,help='Rerun the offline probes with the generated pair-probes.sexp file.')
    p.add_argument('--tags',nargs='+',default=['cycle','bitcut','sitecut'])
    o = p.parse_args()
    o.work,o.data = o.work.resolve(),o.data.resolve()
    if o.repeat:
        o.repeat = o.repeat.resolve()
    for tag in o.tags:
        verify(o,tag)

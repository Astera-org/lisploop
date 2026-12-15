import re, sys, glob, os
for f in sorted(glob.glob(os.path.dirname(os.path.abspath(__file__))+'/*.sexp')):
    n=chk=wrong=miss=0; work=0; added=0
    for line in open(f):
        if not line.startswith('('): continue
        n+=1
        held=re.search(r':held :(\w+)',line).group(1).lower(); wide=re.search(r':wide :(\w+)',line).group(1).lower()
        work+=int(re.search(r':work (\d+)',line).group(1))
        a=re.search(r':added (\([^)]*\)|nil)',line, re.I).group(1)
        added+=0 if a.lower()=='nil' else len(a.strip('()').split())
        if held=='checked' and wide=='checked': chk+=1
        elif 'wrong' in (held,wide): wrong+=1
        else: miss+=1
    print(f'{os.path.basename(f):34s} n={n:3d} checked={chk:3d} wrong={wrong:3d} missing={miss:3d} work={work:>13,d} added-rows={added}')

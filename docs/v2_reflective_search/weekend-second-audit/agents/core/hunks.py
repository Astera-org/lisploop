import re,sys
def hunks(path):
    out=[]; cur=None
    for line in open(path):
        if line.startswith('@@'):
            m=re.match(r'@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@(.*)',line)
            cur=dict(old=int(m.group(1)),new=int(m.group(3)),newlen=int(m.group(4) or 1),ctx=m.group(5).strip(),add=0,rem=0,first_new=None,lines=[])
            cur['pos']=cur['new']
            out.append(cur)
        elif cur is not None:
            if line.startswith('+') and not line.startswith('+++'):
                cur['add']+=1
                if cur['first_new'] is None: cur['first_new']=cur['pos']
                cur['last_new']=cur['pos']
                cur['pos']+=1
            elif line.startswith('-') and not line.startswith('---'):
                cur['rem']+=1
                if cur['first_new'] is None: cur['first_new']=cur['pos']
            elif line.startswith(' '):
                cur['pos']+=1
    return out
for f in sys.argv[1:]:
    hs=hunks(f)
    print(f, len(hs), sum(h['add'] for h in hs), sum(h['rem'] for h in hs))
    for i,h in enumerate(hs,1):
        print(f"{i:3d} new@{h['new']:5d} first+{h['first_new']} +{h['add']:3d} -{h['rem']:3d}  {h['ctx'][:70]}")

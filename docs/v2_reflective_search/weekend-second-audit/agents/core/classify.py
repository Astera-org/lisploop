# hunk -> list of (class, add, rem). Classes:
# 1A memo scope, 1B kernel isolation, 1C evidence boundary/reserve
# 2  other contract repairs
# 3off hooks for modules off by default, 3on hooks for separators (default on)
# 4  default-search behaviour (4c confirm, 4a place/evidence accounting, 4m tabulate maps, 4f fold split,
#    4s scheduler/budget, 4r rivals, 4p provenance-rule removals, 4g guard features, 4h HOF pullback extension)
# 5  refactor  6 deletion
S={1:[('3off',2,1)],2:[('3off',43,0)],3:[('4f',2,3),('3off',9,0)],4:[('3off',23,0)],5:[('3on',12,0)],6:[('4c',1,0)],
7:[('3off',3,0)],8:[('2',1,1),('4g',1,0),('3on',2,0),('4a',1,0)],9:[('4a',1,0)],10:[('2',8,1)],11:[('2',1,1)],12:[('3on',7,0)],
13:[('4p',1,1)],14:[('6',0,4),('4p',1,4),('2',24,0)],15:[('3off',2,1),('4p',1,1)],16:[('2',1,1)],17:[('2',3,2)],18:[('2',2,2)],
19:[('3off',1,1)],20:[('4a',6,1)],21:[('4p',1,3)],22:[('4c',8,3)],23:[('4p',1,4)],24:[('2',21,2)],25:[('4a',1,1)],
26:[('3off',4,3)],27:[('3off',2,2)],28:[('2',8,0)],29:[('4p',1,1)],30:[('2',1,0)],31:[('2',3,2)],32:[('2',1,0)],
33:[('5',1,2)],34:[('5',3,3)],35:[('2',3,0),('5',2,2)],36:[('2',10,1)],37:[('2',6,2),('4a',1,1)],
38:[('2',23,14),('4m',61,43)],39:[('2',3,3),('4a',3,2)],40:[('4m',30,16),('6',0,6)],41:[('4m',5,4)],42:[('4m',2,1)],
43:[('4a',1,1)],44:[('4a',1,1)],45:[('4a',1,1)],46:[('4a',2,1)],47:[('5',16,0)],48:[('5',2,16)],49:[('4f',2,1)],
50:[('3off',4,1)],51:[('3off',1,0),('4f',66,59)],52:[('4p',5,6)],53:[('5',12,0)],54:[('5',1,1),('4a',1,0)],
55:[('5',17,9),('4a',11,0)],56:[('3on',2,2)],57:[('3on',2,3)],58:[('4g',9,2),('6',0,7)],59:[('4g',3,2)],
60:[('2',12,5),('4g',13,5)],61:[('5',0,9)],62:[('2',2,2)],63:[('3on',7,6)],64:[('4s',6,1)],65:[('4a',1,1),('3on',2,1)],
66:[('2',1,1)],67:[('4h',8,3)],68:[('4p',1,1)],69:[('4p',1,2)],70:[('2',1,1)],71:[('4h',63,0)],72:[('4p',2,2)],
73:[('4h',22,13),('3off',45,0),('4a',11,0)],74:[('4a',17,1)],75:[('4s',10,10)],76:[('6',0,3)],77:[('2',9,4)],78:[('2',3,5)],
79:[('2',19,27)],80:[('4a',1,1)],81:[('3off',1,0)],82:[('4f',1,1)],83:[('4p',1,1)],84:[('3off',53,3),('3on',8,1)],
85:[('3off',6,1)],86:[('4c',3,4)],87:[('4s',5,7)],88:[('1A',1,1)],89:[('1A',2,1)],90:[('1A',3,2)],91:[('1A',77,4)],
92:[('1A',33,35)],93:[('4c',4,4)],94:[('2',15,1),('5',1,2),('4c',1,0)],95:[('4s',7,0)]}
T={1:[('4r',3,3),('2',4,2),('3off',2,0)],2:[('3off',7,0),('5',9,7)],3:[('1C',70,26),('3off',52,0)],
4:[('6',0,13),('4r',43,16),('3off',3,0),('5',19,0)],5:[('5',0,7)],6:[('2',4,2)],
7:[('2',10,6),('1C',7,0),('3off',101,0),('5',87,50),('3off',14,0)],8:[('3off',6,2)],9:[('2',1,1)]}
import re,collections
def actual(path):
    hs=[];cur=None
    for l in open(path):
        if l.startswith('@@'): cur=[0,0]; hs.append(cur)
        elif cur is not None:
            if l.startswith('+') and not l.startswith('+++'): cur[0]+=1
            elif l.startswith('-') and not l.startswith('---'): cur[1]+=1
    return hs
for name,tab,path in (('synth',S,'synth.diff'),('task',T,'task.diff')):
    act=actual(path); tot=collections.Counter(); bad=0
    for i,(a,r) in enumerate(act,1):
        sa=sum(x[1] for x in tab[i]); sr=sum(x[2] for x in tab[i])
        if (sa,sr)!=(a,r): bad+=1; print(' MISMATCH',name,i,(a,r),(sa,sr))
        for c,x,y in tab[i]: tot[c+'+']+=x; tot[c+'-']+=y
    cls=sorted(set(k[:-1] for k in tot))
    print(name,'mismatches',bad)
    for c in cls: print('  %-5s +%4d -%4d'%(c,tot[c+'+'],tot[c+'-']))
    grp=collections.Counter()
    for c in cls:
        g=c[0]; grp[g+'+']+=tot[c+'+']; grp[g+'-']+=tot[c+'-']
    print('  by class:',{g:(grp[g+'+'],grp[g+'-']) for g in '123456'}, 'total',sum(grp[g+'+'] for g in '123456'),sum(grp[g+'-'] for g in '123456'))

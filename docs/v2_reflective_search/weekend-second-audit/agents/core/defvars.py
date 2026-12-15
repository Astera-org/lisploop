import re,sys
def dv(path):
    d={}
    txt=open(path).read()
    for m in re.finditer(r'^\((defvar|defparameter|defconstant)\s+(\S+)\s*([^\n]*)',txt,re.M):
        name=m.group(2); rest=m.group(3).strip()
        line=txt[:m.start()].count('\n')+1
        d[name]=(m.group(1),rest,line)
    return d
for f in ['synth.lisp','task.lisp']:
    h=dv('head/v2/'+f); w=dv('work/v2/'+f)
    print('==',f,'HEAD',len(h),'WORK',len(w))
    for k in w:
        if k not in h: print('NEW  ',f,w[k][2],k,w[k][1][:90])
    for k in h:
        if k not in w: print('GONE ',f,h[k][2],k,h[k][1][:90])
    for k in w:
        if k in h:
            a=h[k][1].split('"')[0].strip(); b=w[k][1].split('"')[0].strip()
            if a!=b: print('CHG  ',f,w[k][2],k,'|',a,'->',b)

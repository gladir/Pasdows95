# genere e1c_uni.pas : tables Unicode (proprietes) compactees
import json,re
P=json.load(open('/tmp/jx/props.json'))
NF=[c for c in range(35,81) if c!=39]; FI=list(range(81,126))
assert len(NF)==45 and len(FI)==45
def enc(v):
    d=[]
    while True:
        d.append(v%45); v//=45
        if v==0: break
    d.reverse()
    return ''.join(chr(NF[x]) for x in d[:-1])+chr(FI[d[-1]])
sets=[]; setidx={}; ents=[]
PFX={'General_Category=':'G','gc=':'G','Script=':'S','sc=':'S','Script_Extensions=':'X','scx=':'X'}
for k in sorted(P):
    rs,al=P[k]
    t=tuple(map(tuple,rs))
    if t not in setidx: setidx[t]=len(sets); sets.append(t)
    vals=[]; typ=None
    for a in al:
        tt='B'; v=a
        for p,c in PFX.items():
            if a.startswith(p): tt=c; v=a[len(p):]; break
        if k.startswith('General_Category'): tt='G'
        if tt=='B' and k.startswith('General_Category'): tt='G'
        typ=tt if typ in (None,'B') or tt!='B' else typ
        if v not in vals: vals.append(v)
    ents.append((typ,vals,setidx[t]))
data=''; off=[]; cnt=[]
for s in sets:
    off.append(len(data)); cnt.append(len(s)); prev=-1
    for a,b in s:
        data+=enc(a-prev-1)+enc(b-a); prev=b
CH=250
chunks=[data[i:i+CH] for i in range(0,len(data),CH)]
o=[]
o.append('{ ==================================================================== }')
o.append('{ Moteur Jx : tables Unicode 17 (proprietes des expressions regulieres)  }')
o.append('{ genere par gen/genuni.py                                               }')
o.append('{ ==================================================================== }')
o.append('Const')
o.append('  UNI_NSETS = %d; UNI_NENTS = %d; UNI_NCH = %d;'%(len(sets),len(ents),len(chunks)))
o.append('  UniPD : Array[0..%d] Of String[%d] = ('%(len(chunks)-1,CH))
o.append(',\n'.join("    '"+c+"'" for c in chunks)+');')
def larr(name,a):
    o.append('  %s : Array[0..%d] Of LongInt = ('%(name,len(a)-1))
    for i in range(0,len(a),12): o.append('    '+', '.join(str(x) for x in a[i:i+12])+(',' if i+12<len(a) else ');'))
larr('UniSetOff',off); larr('UniSetCnt',cnt); larr('UniEntSet',[e[2] for e in ents])
mx=max(len(e[0]+'|'+'|'.join(e[1])+'|') for e in ents)
o.append('  UniEnt : Array[0..%d] Of String[%d] = ('%(len(ents)-1,mx))
o.append(',\n'.join("    '%s|%s|'"%(e[0],'|'.join(e[1])) for e in ents)+');')
open('/tmp/jx/unitab.inc','w').write('\n'.join(o)+'\n')
print(len(data),'chars data',len(chunks),'chunks; ents',len(ents),'maxname',mx)

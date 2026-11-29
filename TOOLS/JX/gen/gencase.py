def runs(m):
    rem=dict(m); out=[]
    while rem:
        k=min(rem); d=rem[k]-k; best=(1,1)
        for st in (1,2):
            n=1
            while (k+n*st) in rem and rem[k+n*st]-(k+n*st)==d: n+=1
            if n>best[1]: best=(st,n)
        st,n=best
        for j in range(n): del rem[k+j*st]
        out.append((k,n,d,st))
    return out
up={};lo={};fold={};spup={}
for c in range(0x110000):
    if 0xD800<=c<=0xDFFF: continue
    ch=chr(c); u=ch.upper(); l=ch.lower(); f=ch.casefold()
    if len(u)==1 and u!=ch: up[c]=ord(u)
    elif len(u)>1: spup[c]=u
    if len(l)==1 and l!=ch: lo[c]=ord(l)
    if len(f)==1 and f!=ch: fold[c]=ord(f)
    elif len(f)>1 and len(l)==1 and l!=ch: fold[c]=ord(l)
fold[0x1FD3]=0x390; fold[0x1FE3]=0x3B0; fold[0xFB05]=0xFB06
o=['','{ correspondances de casse (generees par gen/gencase.py) }','Const']
def arr(name,r):
    flat=[x for t in r for x in t]
    o.append('  %s : Array[0..%d] Of LongInt = ('%(name,len(flat)-1))
    for i in range(0,len(flat),16): o.append('    '+', '.join(str(x) for x in flat[i:i+16])+(',' if i+16<len(flat) else ');'))
    o.append('  %s_N = %d;'%(name,len(r)))
arr('UniUpR',runs(up)); arr('UniLoR',runs(lo)); arr('UniFoR',runs(fold))
sp=sorted(spup.items())
arr('UniSpU',[(k,len(v))+tuple(ord(x) for x in v)+(0,)*(3-len(v)) for k,v in sp])
open('/tmp/jx/casetab.inc','w').write('\n'.join(o)+'\n')
print(len(runs(up)),len(runs(lo)),len(runs(fold)),len(sp))

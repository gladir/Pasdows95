import os,re,json,sys
import os
D=os.environ.get('T262','/tmp/test262')+'/test/built-ins/RegExp/property-escapes/generated'
props={}   # canonical file -> (ranges, aliases)
def parse_set(txt):
    lone=[int(x,16) for x in re.findall(r'0x([0-9A-Fa-f]+)',txt.split('ranges')[0])]
    rng=re.findall(r'\[\s*0x([0-9A-Fa-f]+)\s*,\s*0x([0-9A-Fa-f]+)\s*\]',txt.split('ranges',1)[1]) if 'ranges' in txt else []
    r=[(c,c) for c in lone]+[(int(a,16),int(b,16)) for a,b in rng]
    r.sort(); out=[]
    for a,b in r:
        if out and a<=out[-1][1]+1: out[-1]=(out[-1][0],max(out[-1][1],b))
        else: out.append((a,b))
    return out
for f in sorted(os.listdir(D)):
    if not f.endswith('.js'): continue
    s=open(os.path.join(D,f)).read()
    m=re.search(r'const matchSymbols = buildString\(\{(.*?)\}\);',s,re.S)
    if not m: continue
    rs=parse_set(m.group(1))
    al=sorted(set(re.findall(r'/\^\\p\{([^}]+)\}\+\$/u',s)))
    props[f[:-3]]=(rs,al)
json.dump({k:[v[0],v[1]] for k,v in props.items()},open('/tmp/jx/props.json','w'))
tot=sum(len(v[0]) for v in props.values())
uniq={}
for k,v in props.items(): uniq.setdefault(tuple(v[0]),[]).append(k)
print(len(props),'props',tot,'ranges; unique sets',len(uniq),sum(len(k) for k in uniq))
print(sum(len(v[1]) for v in props.values()),'aliases')
big=sorted(props.items(),key=lambda kv:-len(kv[1][0]))[:15]
for k,v in big: print(k,len(v[0]))

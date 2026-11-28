#!/usr/bin/env python3
# run262.py [filtre...] : execute test262 dans le moteur JS du navigateur
import os, re, sys, subprocess, collections, json, concurrent.futures as cf
T=os.environ.get('T262','/tmp/test262'); EXE=os.environ.get('JXEXE','/tmp/jx/jx'); TMP=os.environ.get('JXTMP','/tmp/jx/tmp')
os.makedirs(TMP, exist_ok=True)
H={}
def harness(n):
    if n not in H: H[n]=open(os.path.join(T,'harness',n),encoding='utf-8').read()
    return H[n]
def meta(src):
    m=re.search(r'/\*---(.*?)---\*/', src, re.S)
    y=m.group(1) if m else ''
    d={'includes':[], 'flags':[], 'features':[], 'negative':None}
    for key in ('includes','flags','features'):
        mm=re.search(r'^\s*'+key+r':\s*\[(.*?)\]', y, re.M|re.S)
        if mm: d[key]=[x.strip() for x in mm.group(1).split(',') if x.strip()]
        else:
            mm=re.search(r'^\s*'+key+r':\s*\n((?:\s+-\s*.*\n)+)', y, re.M)
            if mm: d[key]=[x.strip()[1:].strip() for x in mm.group(1).splitlines() if x.strip()]
    mm=re.search(r'negative:\s*\n\s*phase:\s*(\w+)\s*\n\s*type:\s*(\w+)', y)
    if mm: d['negative']=(mm.group(1),mm.group(2))
    return d
def run(path):
    src=open(path,encoding='utf-8').read()
    d=meta(src)
    if 'CanBlockIsTrue' in d['flags']: return path, 'skip', d
    SKIPF={'decorators','source-phase-imports','import-defer','explicit-resource-management','Atomics','SharedArrayBuffer','tail-call-optimization','import-attributes','json-modules','ShadowRealm','Temporal','Intl.DurationFormat','regexp-modifiers','iterator-sequencing','uint8array-base64','Math.sumPrecise','upsert','canonical-tz','legacy-regexp','RegExp.escape','Error.isError','await-dictionary','immutable-arraybuffer','nonextensible-applies-to-private','joint-iteration','Atomics.pause','json-parse-with-source','iterator-chunking','iterator-includes','Iterator.prototype.join'}
    if any(f in SKIPF for f in d['features']): return path, 'skip', d
    if '/intl402/' in path or '/staging/' in path: return path, 'skip', d
    parts=[]
    if 'raw' not in d['flags']:
        parts.append(harness('assert.js')); parts.append(harness('sta.js'))
        if 'async' in d['flags']: parts.append(harness('doneprintHandle.js'))
        for inc in d['includes']: parts.append(harness(inc))
    body=src
    if 'onlyStrict' in d['flags']: parts.insert(0,'"use strict";')
    parts.append(body)
    code='\n'.join(parts)
    # page de code : les caracteres hors ASCII en \u
    data=code.encode('utf-8')
    fn=os.path.join(TMP,'%d.js'%(abs(hash(path))%10**9))
    open(fn,'wb').write(data)
    try:
        args=[EXE]+(['-module'] if 'module' in d['flags'] else [])+[fn,'-base',path]
        out=subprocess.run(args,capture_output=True,timeout=10).stdout.decode('latin-1')
    except subprocess.TimeoutExpired:
        return path,'timeout',d
    finally:
        try: os.remove(fn)
        except: pass
    lines=out.strip().splitlines()
    last=lines[-1] if lines else '#CRASH'
    ok = last=='#OK'
    if 'async' in d['flags']:
        ok = ok and 'Test262:AsyncTestComplete' in out
    if d['negative']:
        ok = last.startswith('#ERR')
    return path, ('pass' if ok else 'fail'), d, (last if not ok else '')
def main():
    filt=sys.argv[1:] or ['test/language','test/built-ins']
    files=[]
    for f in filt:
        p=os.path.join(T,f)
        if os.path.isfile(p): files.append(p); continue
        for r,_,fs in os.walk(p):
            for x in fs:
                if x.endswith('.js') and '_FIXTURE' not in x: files.append(os.path.join(r,x))
    files.sort()
    res=[]
    with cf.ThreadPoolExecutor(8) as ex:
        for r in ex.map(run, files): res.append(r)
    bydir=collections.defaultdict(lambda:[0,0,0]); byfeat=collections.defaultdict(lambda:[0,0])
    tot=collections.Counter()
    fails=[]
    for r in res:
        path,st,d=r[0],r[1],r[2]
        tot[st]+=1
        rel=os.path.relpath(path,T).split('/')
        key='/'.join(rel[1:3])
        if st=='pass': bydir[key][0]+=1
        elif st!='skip': bydir[key][1]+=1; fails.append((os.path.relpath(path,T), r[3] if len(r)>3 else st))
        for ft in d['features']:
            if st=='pass': byfeat[ft][0]+=1
            elif st!='skip': byfeat[ft][1]+=1
    json.dump({'tot':tot,'bydir':bydir,'byfeat':byfeat},open(os.environ.get('OUT','/tmp/jx/')+'last.json','w'))
    open(os.environ.get('OUT','/tmp/jx/')+'fails.txt','w').write('\n'.join('%s\t%s'%f for f in fails))
    n=tot['pass']+tot['fail']+tot['timeout']
    print('total %d  reussis %d (%.1f %%)  echecs %d  delais %d  ignores %d'%(n,tot['pass'],100.0*tot['pass']/max(1,n),tot['fail'],tot['timeout'],tot['skip']))
    for k in sorted(bydir, key=lambda k:-(bydir[k][1])) [:40]:
        p,f,_=bydir[k]; print('  %-45s %5d/%5d'%(k,p,p+f))
main()

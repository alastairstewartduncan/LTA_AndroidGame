"""Make an update for phones that already have the game: a pack with only the files that changed since each full app, plus update/latest.json.
usage: publish.py CODE NAME BASECODE=base.pck[,BASECODE=base.pck]   (base.pck is kept by build_apk.sh in dist/base/)"""
import sys,os,json,hashlib,subprocess,time
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__)));code,name=int(sys.argv[1]),sys.argv[2];U=R+'/update/';os.makedirs(U,exist_ok=True);G=os.environ.get('GODOT','godot');PART=45<<20
json.dump(dict(code=code,name=name),open(R+'/game/data/version.json','w'));old=json.load(open(U+'latest.json')) if os.path.exists(U+'latest.json') else {};packs={}
for b in sys.argv[3].split(',') if len(sys.argv)>3 else []:
    n,f=b.split('=');out=f'/tmp/u{code}-{n}.pck';subprocess.run([G,'--headless','--path',R+'/game','--export-patch','Android',out,'--patches',os.path.abspath(f)],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    d=open(out,'rb').read();fs=[]
    for i in range(0,len(d),PART):fn=f'update/{code}-on-{n}.{i//PART}';open(R+'/'+fn,'wb').write(d[i:i+PART]);fs.append(fn)
    packs[n]=dict(size=len(d),sha256=hashlib.sha256(d).hexdigest(),files=fs);print(f'{name} on {n}: {len(d)/1e6:.1f} MB in {len(fs)} part(s)')
json.dump(dict(game='LTA',code=code,name=name,date=time.strftime('%Y-%m-%d'),packs=packs),open(U+'latest.json','w'),indent=1)
for p in old.get('packs',{}).values():      # the one before is no longer offered
    for f in p['files']:
        if f not in[x for q in packs.values() for x in q['files']] and os.path.exists(R+'/'+f):os.remove(R+'/'+f)

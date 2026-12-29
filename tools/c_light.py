"""Bakes sky light for every built 200 m square: how much open sky each square metre sees at ankle, first-floor and eaves height, and how near the closest wall is."""
import json,ctypes as C,numpy as np,cv2,os,sys,struct,collections
L=C.CDLL('/tmp/lightbake.so');P=np.ctypeslib.ndpointer(np.float32,flags='C')
L.rast.argtypes=[P,C.c_int,P,C.c_int,C.c_float,C.c_float,C.c_float,C.c_int];L.sky.argtypes=[P,P,C.c_int,C.c_float,C.c_int,C.c_int,P]
D='/home/claude/dl/';G='../game/data/';cs=.5;SQ={};trees=collections.defaultdict(list)
for d in('world','gw'):   # later folders replace earlier squares, as in the game
    w=json.load(open(f'{D}{d}/world.json'))
    for c in w['chunks']:SQ[(c['x'],c['z'])]=(f"{D}{d}/c_{c['x']}_{c['z']}.bin",c)
    if d=='gw':
        for k in w['drop']:trees.pop((k[0],k[1]),None)
    if d=='world':
        for t in w['props']['trees']:trees[(int(t[0]//200),int(t[2]//200))].append(t)
    else:
        for k,v in w['trees'].items():trees[tuple(map(int,k.split('_')))]=v
def load(k):
    f,c=SQ[k];b=open(f,'rb').read();o=0;r={}
    for n,cnt in c['s']:
        cnt=int(cnt);r[n]=np.frombuffer(b,np.float32,cnt*3,o).copy();o+=cnt*56
    return r
N=400;cache=collections.OrderedDict()
def grids(k):
    if k in cache:cache.move_to_end(k);return cache[k]
    if k not in SQ:v=None
    else:
        r=load(k);g=np.full((N,N),-1e4,np.float32)
        for n in('ground','ground2'):
            if n in r:L.rast(r[n],len(r[n])//9,g,N,-100,-100,cs,1)
        bad=g<-9e3
        if bad.all():g[:]=0
        elif bad.any():g=cv2.inpaint(g,bad.astype(np.uint8),1,cv2.INPAINT_NS) if False else np.where(bad,np.median(g[~bad]),g).astype(np.float32)
        t=g.copy();built=0
        for n in('shell','detail'):
            if n in r:L.rast(r[n],len(r[n])//9,t,N,-100,-100,cs,0);built+=len(r[n])
        v=(g,t,built if (t-g>1.5).sum()>60 else 0)
    cache[k]=v
    if len(cache)>90:cache.popitem(False)
    return v
def bake(k):
    c=grids(k);pad=128;n=N+2*pad;top=np.full((n,n),-1e4,np.float32);gnd=np.full((n,n),-1e4,np.float32);any_=c[2]
    for i in(-1,0,1):
        for j in(-1,0,1):
            q=grids((k[0]+i,k[1]+j))
            if q is None:continue
            any_=max(any_,q[2] if i or j else 0);X0,Z0=pad+i*N,pad+j*N;a0,a1=max(X0,0),min(X0+N,n);b0,b1=max(Z0,0),min(Z0+N,n)
            gnd[b0:b1,a0:a1]=q[0][b0-Z0:b1-Z0,a0-X0:a1-X0];top[b0:b1,a0:a1]=q[1][b0-Z0:b1-Z0,a0-X0:a1-X0]
    if not any_ and not trees.get(k):return None
    o=np.ones((200,200,3),np.float32);L.sky(np.ascontiguousarray(top),np.ascontiguousarray(gnd),n,cs,pad,200,o)
    dt=cv2.distanceTransform((top-gnd<.7).astype(np.uint8),cv2.DIST_L2,5)[pad:-pad,pad:-pad]*cs;dt=cv2.resize(dt,(200,200),interpolation=cv2.INTER_AREA)
    tm=np.zeros((200,200),np.float32)
    for i in(-1,0,1):
        for j in(-1,0,1):
            for t in trees.get((k[0]+i,k[1]+j),()):
                x,z=t[0]-k[0]*200,t[2]-k[1]*200;R=(4.2 if t[4]==0 else 2.6)*float(t[3])
                if -9<x<209 and -9<z<209:
                    x0,x1,z0,z1=max(int(x-R-2),0),min(int(x+R+3),200),max(int(z-R-2),0),min(int(z+R+3),200)
                    if x1>x0 and z1>z0:
                        zz,xx=np.mgrid[z0:z1,x0:x1];q=np.clip(1.25-np.hypot(xx+.5-x,zz+.5-z)/(R*1.15),0,1);tm[z0:z1,x0:x1]=np.maximum(tm[z0:z1,x0:x1],q)
    o[...,0]*=1-.55*tm;o[...,1]*=1-.38*tm
    # smooth a touch, never across walls
    return np.dstack([np.clip(o,0,1),np.clip(dt/8,0,1)])
if __name__=='__main__':
    ks=sorted(SQ);out=open(G+'light.bin','wb') if len(sys.argv)<2 else None;ix=[];blob=b'';n=0
    for k in ks if out else [tuple(map(int,a.split(','))) for a in sys.argv[1:]]:
        a=bake(k)
        if a is None:continue
        im=(a*255+.5).astype(np.uint8);im[...,3]=np.maximum(im[...,3],1)   # keep colour under zero alpha
        if out:
            rgb=cv2.imencode('.webp',im[...,2::-1].copy(),[cv2.IMWRITE_WEBP_QUALITY,82])[1].tobytes();al=cv2.imencode('.webp',cv2.cvtColor(im[...,3],cv2.COLOR_GRAY2BGR),[cv2.IMWRITE_WEBP_QUALITY,60])[1].tobytes()
            ix.append([k[0],k[1],n,len(rgb),len(al)]);out.write(rgb+al);n+=len(rgb)+len(al)
        else:cv2.imwrite(f'/tmp/l_{k[0]}_{k[1]}.png',np.hstack([cv2.resize(im[...,i],(500,500),interpolation=0) for i in range(4)]))
    if out:json.dump(ix,open(G+'light.json','w'));print(len(ks),len(ix),n/1e6,'MB')

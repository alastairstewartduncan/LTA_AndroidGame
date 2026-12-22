"""People from the CC0 MakeHuman base mesh, dressed and skinned to a 20 bone rig; gait clips from the CMU mocap set."""
import numpy as np,json,math,os,re,trimesh,fast_simplification as fs
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation as Ro, Slerp
MH='/home/claude/dl/mh/makehuman/data/';MC='/home/claude/dl/mc/data/';OUT='/home/claude/dl/people/';os.makedirs(OUT,exist_ok=True)
V=[];G={};g=None
for l in open(MH+'3dobjs/base.obj'):
    if l[0]=='v' and l[1]==' ':V.append(list(map(float,l.split()[1:4])))
    elif l[0]=='g':g=l.split()[1];G.setdefault(g,[])
    elif l[0]=='f':G[g].append([int(q.split('/')[0])-1 for q in l.split()[1:]])
V=np.array(V)
def tris(fs_):return np.array([t for f in fs_ for t in([f[0],f[1],f[2]],[f[0],f[2],f[3]])[:len(f)-2]])
def tgt(v,p,w):
    if w==0:return
    for l in open(MH+'targets/'+p+'.target'):
        if l[0]=='#' or not l.strip():continue
        a=l.split();v[int(a[0])]+=w*np.array(list(map(float,a[1:4])))
B=['hips','spine','chest','upchest','neck','head','clavL','armL','foreL','handL','clavR','armR','foreR','handR','thighL','shinL','footL','thighR','shinR','footR']
PAR=[-1,0,1,2,3,4,3,6,7,8,3,10,11,12,0,14,15,0,17,18]
SK=json.load(open(MH+'rigs/default.mhskel'))
def mapb(n):
    while n:
        s=n.split('.');sd=s[-1] if s[-1] in'LR' else '';b=s[0]
        t={'root':'hips','pelvis':'hips','spine05':'hips','spine04':'spine','spine03':'spine','spine02':'chest','spine01':'upchest','neck01':'neck','neck02':'neck','neck03':'neck','head':'head','clavicle':'clav'+sd,'shoulder01':'clav'+sd,'upperarm01':'arm'+sd,'upperarm02':'arm'+sd,'lowerarm01':'fore'+sd,'lowerarm02':'fore'+sd,'wrist':'hand'+sd,'upperleg01':'thigh'+sd,'upperleg02':'thigh'+sd,'lowerleg01':'shin'+sd,'lowerleg02':'shin'+sd,'foot':'foot'+sd}.get(b)
        if b.startswith('breast'):t='upchest'
        if t:return B.index(t)
        n=SK['bones'][n]['parent']
    return 0
W=np.zeros((len(V),20))
for b,ws in json.load(open(MH+'rigs/default_weights.mhw'))['weights'].items():
    i=mapb(b)
    for v,w in ws:W[v,i]+=w
body=tris(G['body']);bv=np.unique(body);has=W.sum(1)>.01
def J(v,n):
    j=SK['joints'][n];return v[j].mean(0)
HD={'hips':'root','spine':'spine04','chest':'spine02','upchest':'spine01','neck':'neck01','head':'head','clavL':'clavicle.L','armL':'upperarm01.L','foreL':'lowerarm01.L','handL':'wrist.L','thighL':'upperleg01.L','shinL':'lowerleg01.L','footL':'foot.L'}
for k in list(HD):
    if k[-1]=='L' and k!='L':HD[k[:-1]+'R']=HD[k][:-1]+'R'
def vnorm(v,f):
    n=np.zeros_like(v);fn=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])
    for i in range(3):np.add.at(n,f[:,i],fn)
    return n/(np.linalg.norm(n,axis=1)[:,None]+1e-12)
SKIN,SHIRT,TROU,SHOE,HAIR,EYE,EXTRA=range(7)
def person(name,tg,hair,skirt=False,hat=None,jacket=.016,fat=0):
    v=V.copy()
    for p,w in tg:tgt(v,p,w)
    v*=.1;t0=cKDTree(v[bv]);w=W.copy();nz=~has;w[nz]=W[bv][t0.query(v[nz])[1]];w/=w.sum(1)[:,None]
    j=np.array([J(v,SK['bones'][HD[b]]['head']) for b in B]);fl=v[bv][:,1].min()
    parts=[]
    def add(vv,f,reg,n,near=None,col=None,sm=True):
        u=np.unique(f);m=np.full(len(vv),-1);m[u]=np.arange(len(u));p=vv[u].astype(np.float32);ff=m[f].astype(np.int32)
        if len(ff)>n:p2,f2=fs.simplify(p,ff,target_count=n);p2=np.asarray(p2,float);f2=np.asarray(f2)
        else:p2,f2=p.astype(float),ff
        q=cKDTree(p).query(p2)[1];ww=(near if near is not None else w[u])
        ww=ww[q] if near is None else np.tile(near,(len(p2),1));c=(col[u][q] if col is not None else np.ones((len(p2),3)));parts.append((p2,f2,ww,np.full(len(p2),reg),c))
    dom=w.argmax(1);wh=w[:,[5]].sum(1)+w[:,4]*1.0;hand=w[:,9]+w[:,13]
    n0=vnorm(v,body)
    # skin colour detail on head
    c=np.ones((len(v),3));hj=j[5];eyeL=v[np.unique(tris(G['helper-l-eye']))].mean(0);eyeR=v[np.unique(tris(G['helper-r-eye']))].mean(0);ey=(eyeL[1]+eyeR[1])/2;fz=eyeL[2]
    top=v[bv][:,1].max();mouth=v[np.unique(tris(G['helper-upper-teeth']))].mean(0)
    for e in(eyeL,eyeR):
        d=v-e;br=(np.abs(d[:,0]*1.0)<.026)&(np.abs(d[:,1]-.021)<.0055)&(d[:,2]>-.02);c[br]*=[.42,.36,.32];sh=(np.linalg.norm(d*[1,1.4,1],axis=1)<.020);c[sh]*=[.86,.78,.76]
    d=v-mouth;lip=(np.abs(d[:,0])<.024)&(np.abs(d[:,1]+.004)<.0095)&(d[:,2]>.0);c[lip]*=[.86,.60,.58]
    if hair=='short' or hair=='bald':  # stubble shade
        st=(v[:,1]<mouth[1]+.012)&(v[:,2]>hj[2]+.03)&(wh>.5)&~lip;c[st]*=[.90,.88,.88]
    fh=body[(wh[body]>.35).any(1)&(v[body][:,:,1].mean(1)>j[4][1]-.045)];add(v,fh,SKIN,2300,col=c)
    fh=body[(hand[body]>.45).any(1)];add(v,fh,SKIN,700,col=c)
    for g_ in('helper-l-eye','helper-r-eye'):
        f=tris(G[g_]);u=np.unique(f);ce=v[u].mean(0);cc=np.ones((len(v),3))*.92;d=v-ce;ir=(np.hypot(d[:,0],d[:,1])<.0062)&(d[:,2]>0);cc[ir]=[.12,.14,.16];add(v,f,EYE,220,near=np.eye(20)[5],col=cc)
    # clothes from the tights helper
    T=tris(G['helper-tights']);nt=vnorm(v,T);waist=j[0][1]+.03;ank=j[16][1];wr=np.minimum(np.linalg.norm(v-j[9],axis=1),np.linalg.norm(v-j[13],axis=1))
    neckY=j[4][1]+.012;legw=w[:,14:20].sum(1);armw=w[:,7:10].sum(1)+w[:,11:14].sum(1)
    cv=v+nt*jacket;hem=np.clip((waist+.10-v[:,1])/.14,0,1)*(armw<.3);cv+=nt*(hem*.014)[:,None]
    rng=np.random.RandomState(3);fold=(np.sin(v[:,1]*95+np.sin(v[:,0]*40)*1.5)*np.clip(1-np.abs(v[:,1]-waist-.06)/.13,0,1)+np.sin((v[:,0]+v[:,1])*80)*np.clip(armw,0,1)*.6)*.0028;cv+=nt*fold[:,None]
    fy=v[T][:,:,1].mean(1);sel=(((fy>waist-.075)&(fy<neckY))|(armw[T].mean(1)>.5))&(wr[T].min(1)>.018)&(wh[T].mean(1)<.75);cs=np.ones((len(v),3));zf=(np.abs(v[:,0])<.006)&(v[:,2]>0)&(v[:,1]>waist-.1);cs[zf]*=.55;cs*=(1-.18*np.clip(-fold/.0028,0,1))[:,None];add(cv,T[sel],SHIRT,1500,col=cs)
    # collar
    a=np.linspace(0,2*np.pi,17);r=[(.066,.0),(.075,.0),(.068,.045),(.058,.04)];ce=j[4]+[0,.012,.006];P=np.array([[ce[0]+q*math.sin(t),ce[1]+h-.012*(math.cos(t)>0)*math.cos(t)*2,ce[2]+q*1.08*math.cos(t)] for t in a for q,h in r]);F=np.array([f for i in range(16) for k in range(3) for f in((i*4+k,(i+1)*4+k,(i+1)*4+k+1),(i*4+k,(i+1)*4+k+1,i*4+k+1))]);parts.append((P,F,np.tile(np.eye(20)[4]*.5+np.eye(20)[3]*.5,(len(P),1)),np.full(len(P),SHIRT),np.ones((len(P),3))*.86))
    k=np.clip((j[15][1]-v[:,1])/(j[15][1]-ank),0,1);tv=v+nt*(.010+.017*k*(1 if not skirt else 0)+.004*np.sin(v[:,1]*120)*np.clip((v[:,1]-ank-.12)/-.1,0,1))[:,None];sel=(fy<waist+.03)&(fy>ank+.005)&(armw[T].mean(1)<.4);ct=np.ones((len(v),3))
    add(tv,T[sel],TROU,1200,col=ct)
    # shoes: hull of the foot
    for q,(an,sx) in enumerate(((16,1),(19,-1))):
        m=(w[:,an]>.6);m[[i for i in range(len(v)) if i not in set()][:0]]=0;pv=v[bv][w[bv][:,an]>.6];pv=pv[pv[:,1]<j[an][1]+.02];ce=pv.mean(0);pv=(pv-ce)*[1.12,1.05,1.07]+ce;pv[:,1]=np.maximum(pv[:,1],fl-.012);sole=pv[pv[:,1]<fl+.03].copy();sole[:,1]=fl-.014;sole=(sole-ce)*[1.05,1,1.02]+ce
        h=trimesh.convex.convex_hull(np.vstack([pv,sole]));hv=np.array(h.vertices);cc=np.ones((len(hv),3));cc[hv[:,1]<fl+.012]=[2.2,2.2,2.2];hf=np.array(h.faces)
        if len(hf)>260:
            p2,f2=fs.simplify(hv.astype(np.float32),hf.astype(np.int32),target_count=260);cc=cc[cKDTree(hv).query(p2)[1]];hv,hf=np.asarray(p2,float),np.asarray(f2)
        parts.append((hv,hf,np.tile(np.eye(20)[an],(len(hv),1)),np.full(len(hv),SHOE),cc))
    if hair in('short','crop'):
        hl=lambda p:ey+.062-np.clip((fz+.005-p[:,2])/.09,0,1)*.075-np.clip((fz-.10-p[:,2])/.05,0,1)*.035
        m=(wh>.8)&(v[:,1]>hl(v))&np.isin(np.arange(len(v)),bv);f=body[m[body].all(1)];hv=v+n0*(.013 if hair=='short' else .005)+np.array([0,.006 if hair=='short' else 0,0])*(np.clip((v[:,1]-ey)/.1,0,1))[:,None];hv+=n0*(np.sin(v[:,0]*260+v[:,2]*190)*.0022)[:,None];cc=np.ones((len(v),3))*(.85+.25*np.sin(v[:,0]*300+v[:,2]*90))[:,None];add(hv,f,HAIR,700,col=cc)
    elif hair=='long':
        f=tris(G['helper-hair']);cc=np.ones((len(v),3))*(.85+.2*np.sin(v[:,0]*330+v[:,2]*200))[:,None];keep=v[f][:,:,1].min(1)>j[4][1]-.10;add(v,f[keep],HAIR,900,near=np.eye(20)[5],col=cc)
    if hat=='police':
        ce=np.array([hj[0],ey+.055,hj[2]+.012]);P=[];F=[]
        prof=[(.105,-.012,.0),(.107,.03,.02),(.128,.055,.62),(.118,.078,.62),(.0,.088,.62)]
        for t in np.linspace(0,2*np.pi,21):
            for r_,h,_ in prof:P.append([ce[0]+r_*.9*math.sin(t),ce[1]+h+.012*math.cos(t)*(h>.04),ce[2]+r_*1.08*math.cos(t)])
        for i in range(20):
            for q in range(4):a_=i*5+q;F+=[(a_,a_+5,a_+6),(a_,a_+6,a_+1)]
        o=len(P)
        for i in range(9):
            t=-1+i*.25;P+=[[ce[0]+.094*math.sin(t),ce[1]-.010,ce[2]+.112*math.cos(t)],[ce[0]+.108*math.sin(t),ce[1]-.030,ce[2]+.112*math.cos(t)+.052]]
        for i in range(8):a_=o+i*2;F+=[(a_,a_+1,a_+3),(a_,a_+3,a_+2),(a_,a_+3,a_+1),(a_,a_+2,a_+3)]
        cc=np.ones((len(P),3))*.03;cc[[i for i in range(o) if i%5==1]]=[.9,.9,.9];parts.append((np.array(P),np.array(F),np.tile(np.eye(20)[5],(len(P),1)),np.full(len(P),EXTRA),cc))
    # assemble, face -Z
    P=[];N=[];Wt=[];R=[];C=[];I=[];o=0;gy=fl-.014
    for p,f,ww,r,c_ in parts:
        n=vnorm(p,f);P.append((p-[0,gy,0])*[-1,1,-1]);N.append(n*[-1,1,-1]);Wt.append(ww);R.append(r);C.append(c_);I.append(f+o);o+=len(p)
    P,N,Wt,R,C,I=map(np.concatenate,(P,N,Wt,R,C,I));bi=np.argsort(-Wt,1)[:,:4];bw=np.take_along_axis(Wt,bi,1);bw/=bw.sum(1)[:,None]
    I=I[:,[0,2,1]]
    with open(OUT+name+'.bin','wb') as f_:
        for a,t in((P,'f4'),(N,'f4'),(np.c_[np.clip(C/2.5,0,1),R/10.],'f4'),(bi,'i4'),(bw,'f4'),(I,'i4')):f_.write(a.astype(t).tobytes())
    jj=(j-[0,gy,0])*[-1,1,-1];print(name,len(P),'v',len(I),'t height',round(P[:,1].max(),2));return dict(nv=len(P),ni=len(I),joints=np.round(jj,4).tolist())
u='macrodetails/universal-';info={}
ad=lambda s,a,m,w,k=1.:(f'{u}{s}-{a}-{m}-{w}',k)
info['m1']=person('m1',[('macrodetails/caucasian-male-young',1),ad('male','young','averagemuscle','averageweight')],'short')
info['m2']=person('m2',[('macrodetails/caucasian-male-old',.7),('macrodetails/caucasian-male-young',.3),ad('male','old','averagemuscle','maxweight',.7),ad('male','young','averagemuscle','averageweight',.3)],'crop')
info['m3']=person('m3',[('macrodetails/african-male-young',.8),('macrodetails/caucasian-male-young',.2),ad('male','young','maxmuscle','averageweight')],'crop')
info['f1']=person('f1',[('macrodetails/caucasian-female-young',1),ad('female','young','averagemuscle','averageweight')],'long',jacket=.012)
info['f2']=person('f2',[('macrodetails/asian-female-young',.5),('macrodetails/caucasian-female-old',.5),ad('female','old','averagemuscle','averageweight',.5),ad('female','young','averagemuscle','averageweight',.5)],'short',jacket=.013)
info['cop']=person('cop',[('macrodetails/caucasian-male-young',1),ad('male','young','maxmuscle','averageweight',.6),ad('male','young','averagemuscle','averageweight',.4)],'crop',hat='police',jacket=.028)
# ----------------- mocap
def bvh(p):
    L=open(p).read().split('\n');st=[];J_=[];i=0;ch=0
    while not L[i].startswith('MOTION'):
        t=L[i].split()
        if t and t[0] in('ROOT','JOINT'):J_.append(dict(n=t[1],p=st[-1] if st else -1,c=[],o=None));cur=len(J_)-1
        elif t and t[0]=='End':cur=-9
        elif t and t[0]=='{':st.append(cur)
        elif t and t[0]=='}':st.pop()
        elif t and t[0]=='OFFSET' and st[-1]>=0:J_[st[-1]]['o']=np.array(list(map(float,t[1:4])))
        elif t and t[0]=='OFFSET':J_[st[-2]]['e']=np.array(list(map(float,t[1:4])))
        elif t and t[0]=='CHANNELS':J_[st[-1]]['c']=[(ch+k,q) for k,q in enumerate(t[2:])];ch+=int(t[1])
        i+=1
    M=np.array([list(map(float,l.split())) for l in L[i+3:] if l.strip()]);return J_,M
MP={'hips':'Hips','spine':'LowerBack','chest':'Spine','upchest':'Spine1','neck':'Neck','head':'Head','clavL':'LeftShoulder','armL':'LeftArm','foreL':'LeftForeArm','handL':'LeftHand','thighL':'LeftUpLeg','shinL':'LeftLeg','footL':'LeftFoot','clavR':'RightShoulder','armR':'RightArm','foreR':'RightForeArm','handR':'RightHand','thighR':'RightUpLeg','shinR':'RightLeg','footR':'RightFoot'}
CHI={'armL':'foreL','foreL':'handL','armR':'foreR','foreR':'handR','thighL':'shinL','shinL':'footL','thighR':'shinR','shinR':'footR','clavL':'armL','clavR':'armR'}
def clip(p,mode,lo,hi,nf,rng=None):
    J_,M=bvh(MC+p);ix={q['n']:i for i,q in enumerate(J_)};T=len(M);Gq=[None]*len(J_);rest=np.zeros((len(J_),3))
    for i,q in enumerate(J_):
        rot=[(c,n) for c,n in q['c'] if 'rotation' in n];r=Ro.from_euler(''.join(n[0] for _,n in rot),M[:,[c for c,_ in rot]],degrees=True)
        Gq[i]=r if q['p']<0 else Gq[q['p']]*r;rest[i]=q['o']+(rest[q['p']] if q['p']>=0 else 0)
    pos=M[:,[c for c,n in J_[0]['c'] if 'position' in n]]
    jt=np.array(info['m1']['joints'])*[-1,1,-1]
    out={}
    for b in B:
        r=Gq[ix[MP[b]]]
        if b in CHI:
            a=jt[B.index(CHI[b])]-jt[B.index(b)];c=rest[ix[MP[CHI[b]]]]-rest[ix[MP[b]]];a/=np.linalg.norm(a);c/=np.linalg.norm(c);ax=np.cross(a,c);s=np.linalg.norm(ax);al=Ro.from_rotvec(ax/(s+1e-9)*math.atan2(s,a@c));r=r*al
        elif b in('handL','handR'):r=out['fore'+b[-1]]
        out[b]=r
    fr=120.
    f0,f1=rng or (10,T-1)
    if mode=='cycle':
        ks=['thighL','thighR','shinL','shinR','armL','armR'];Q=np.stack([out[k].as_matrix() for k in ks],1);best=(9e9,)
        for a in range(f0,f1-int(lo*fr),2):
            for n in range(int(lo*fr),min(int(hi*fr),f1-a),2):
                d=((Q[a]-Q[a+n])**2).sum()+((Q[min(a+3,T-1)]-Q[min(a+n+3,T-1)])**2).sum()
                if d<best[0]:best=(d,a,n)
        _,a,n=best;print(p,'loop',a,n,'err',round(best[0],3))
    else:a,n=f0,f1-f0
    d=pos[a+n]-pos[a];hd=out['hips'][a:a+n+1].as_matrix()[:,:,2].mean(0);yaw=math.atan2(d[0],d[2]) if mode=='cycle' else math.atan2(hd[0],hd[2]);un=Ro.from_euler('y',-yaw)
    ts=np.linspace(0,n,nf+(1 if mode=='cycle' else 0))[:nf];F=[];flip=Ro.from_euler('y',180,degrees=True)
    y=pos[a:a+n+1,1];tilt=y.mean();leg=np.linalg.norm(rest[ix['LeftUpLeg']]-rest[ix['LeftFoot']]);sc=np.linalg.norm(jt[14]-jt[16])/leg;hp=[]
    glob={b:(un*out[b][a:a+n+1]) for b in B}
    res=np.zeros((nf,20,4))
    for bi_,b in enumerate(B):
        q=glob[b]
        if mode=='cycle': # remove seam drift
            e=(q[-1].inv()*q[0]).as_rotvec();q=q*Ro.from_rotvec(np.outer(np.arange(n+1)/n,e))
        s=Slerp(np.arange(n+1),q)(ts);s=flip*s*flip.inv();res[:,bi_]=s.as_quat()
    lat=(un.apply(pos[a:a+n+1]-pos[a]))
    hy=np.interp(ts,np.arange(n+1),y-(y[-1]-y[0])*np.arange(n+1)/n*(mode=='cycle'))*sc
    sp=np.linalg.norm(d[[0,2]])*sc/(n/fr)
    print(p,'speed',round(sp,2),'dur',n/fr,'hip',hy.min().round(3),hy.max().round(3));return dict(q=np.round(res,4).reshape(nf,-1).tolist(),hy=np.round(hy-jt[0][1],4).tolist(),dur=n/fr,speed=sp,loop=mode=='cycle')
A={}
A['walk']=clip('007/07_01.bvh','cycle',.85,1.4,24);A['walk2']=clip('035/35_01.bvh','cycle',.85,1.4,24);A['jog']=clip('016/16_35.bvh','cycle',.55,.95,20);A['run']=clip('009/09_01.bvh','cycle',.5,.85,20)
A['punch']=clip('002/02_05.bvh','one',0,0,30,rng=(300,420))
json.dump(dict(bones=B,parents=PAR,people=info,clips=A),open(OUT+'people.json','w'))

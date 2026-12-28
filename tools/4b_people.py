"""Second generation people: MakeHuman's public-domain body, skins, hair, clothes and shoes, fitted to each body shape,
textured through one 1024 px atlas per person, fingers relaxed, with eyelid and mouth movement stored per vertex."""
import re,sys,cv2
src=open('4_people.py').read();exec(src[:src.index('def person(')])
PX='/home/claude/dl/mha/x/package/public/data/';ATL=OUT+'atlas/';os.makedirs(ATL,exist_ok=True)
# ---- base mesh with its texture coordinates
VT=[];BF=[];BT=[];cur=''
for l in open(MH+'3dobjs/base.obj'):
    if l.startswith('vt '):VT.append(list(map(float,l.split()[1:3])))
    elif l[0]=='g':cur=l.split()[1]
    elif l[0]=='f' and cur=='body':
        q=[tuple(int(x) for x in p.split('/')[:2]) for p in l.split()[1:]]
        for t in((0,1,2),(0,2,3))[:len(q)-2]:BF.append([q[i][0]-1 for i in t]);BT.append([q[i][1]-1 for i in t])
VT=np.array(VT);BF=np.array(BF);BT=np.array(BT)
# ---- relaxed fingers: curl every joint a little, using the full MakeHuman hand weights
FW={}
for b,ws in json.load(open(MH+'rigs/default_weights.mhw'))['weights'].items():
    if b.startswith('finger'):FW[b]=ws
def relax(v,amt):
    v=v.copy()
    for sd in 'LR':
        wr=J(v,'wrist.'+sd+'____head') if 'wrist.'+sd+'____head' in SK['joints'] else J(v,SK['bones']['wrist.'+sd]['head'])
        a=J(v,SK['bones']['finger2-1.'+sd]['head'])-wr;b=J(v,SK['bones']['finger5-1.'+sd]['head'])-wr;pn=np.cross(a,b);pn/=np.linalg.norm(pn);pn*=1 if pn[1]<0 else -1     # out of the palm
        for f in range(1,6):
            T=np.eye(4);jt=[J(v,SK['bones'][f'finger{f}-{k}.{sd}']['head']) for k in(1,2,3)]+[J(v,SK['bones'][f'finger{f}-3.{sd}']['tail'])];acc=np.zeros((len(v),3));tw=np.zeros(len(v))
            for k in range(3):
                d=jt[k+1]-jt[k];ax=np.cross(d,pn);ax/=np.linalg.norm(ax);an=np.radians(((10,16,12) if f==1 else (16+3*f,30+2*f,20))[k])*amt;R4=np.eye(4);R4[:3,:3]=Ro.from_rotvec(ax*an).as_matrix();R4[:3,3]=jt[k]-R4[:3,:3]@jt[k];T=T@R4
                w=np.zeros(len(v));q=np.array(FW[f'finger{f}-{k+1}.{sd}']);w[q[:,0].astype(int)]=q[:,1];acc+=w[:,None]*(v@T[:3,:3].T+T[:3,3]);tw+=w
            v=v*(1-np.minimum(tw,1))[:,None]+acc/np.maximum(tw,1)[:,None]
    return v
import ctypes as C_
from meshoptimizer._loader import lib as mlib
def simp(ix,P,A,w,n,err):
    f=mlib.meshopt_simplifyWithAttributes;p=C_.c_void_p;z=C_.c_size_t;f.argtypes=[p,p,z,p,z,z,p,z,p,z,p,z,C_.c_float,C_.c_uint,p];f.restype=z;d=np.zeros(len(ix),np.uint32)
    k=f(d.ctypes.data,ix.ctypes.data,len(ix),P.ctypes.data,len(P),12,A.ctypes.data,A.shape[1]*4,w.ctypes.data,A.shape[1],None,n,err,0,None);return d[:k]
CACHE={}
def proxy(path):
    if path in CACHE:return CACHE[path]
    d=json.load(open(f"{PX}proxies/{path}/{path.split('/')[-1]}.json"));m=d['metadata'];f=d['faces'];i=0;F=[];U=[]
    while i<len(f):
        t=f[i];n=4 if t&1 else 3;vs=f[i+1:i+1+n];i+=1+n
        if t&2:i+=1
        if t&8:us=f[i:i+n];i+=n
        else:us=[0]*n
        assert not t&~11,t
        for k in((0,1,2),(0,2,3))[:n-2]:F.append([vs[a] for a in k]);U.append([us[a] for a in k])
    r=dict(F=np.array(F),U=np.array(U),uv=np.array(d['uvs'][0]).reshape(-1,2),ref=np.array(d['ref_vIdxs']),w=np.array(d['weights'],float),o=np.array(d['offsets'],float),dele=np.array(m.get('deleteVerts') or [0]*len(V),bool));CACHE[path]=r;return r
def fit(p,v):return (v[p['ref']]*p['w'][:,:,None]).sum(1)+p['o']
def tex(path):
    a=cv2.imread(path,-1)
    if a.ndim==2:a=cv2.cvtColor(a,cv2.COLOR_GRAY2BGR)
    if a.shape[2]==3:a=np.dstack([a,np.full(a.shape[:2],255,np.uint8)])
    return a
def bleed(a):   # colour under transparent texels, so mips don't go dark at the edges
    m=(a[...,3]<60).astype(np.uint8);s=cv2.resize(a,(64,64),interpolation=cv2.INTER_AREA).astype(np.float32);w=s[...,3:]/255.;c=cv2.GaussianBlur(s[...,:3]*w,(0,0),6)/(cv2.GaussianBlur(w.repeat(3,2),(0,0),6)+1e-3);c=cv2.resize(c,a.shape[1::-1]);o=a.copy();o[...,:3]=np.where(m[...,None]>0,np.clip(c,0,255),a[...,:3]).astype(np.uint8);return o
def delogo(a):  # shop-floor plain: paint out the orange print on the T-shirts
    h=cv2.cvtColor(a[...,:3],cv2.COLOR_BGR2HSV);k=((h[...,0]>5)&(h[...,0]<24)&(h[...,1]>90)&(h[...,2]>70)).astype(np.uint8);k=cv2.dilate(k,np.ones((9,9),np.uint8));g=cv2.cvtColor(a[...,:3],cv2.COLOR_BGR2HSV)[...,1].astype(np.int32);m_=cv2.medianBlur(h[...,1],31).astype(np.int32);S_=a.shape[0]/512;ys,xs=np.mgrid[:a.shape[0],:a.shape[1]];ring=((np.abs(g-m_)>22)&(ys<a.shape[0]*.48)&(ys>a.shape[0]*.04)&(xs>a.shape[1]*.36)&(xs<a.shape[1]*.92)).astype(np.uint8);ring=cv2.morphologyEx(ring,cv2.MORPH_OPEN,np.ones((2,2),np.uint8));k|=cv2.dilate(ring,np.ones((7,7),np.uint8));o=a.copy();o[...,:3]=cv2.inpaint(a[...,:3],k*255,5,cv2.INPAINT_TELEA);return o
CELL=dict(head=(0,0,576,576),skin=(576,0,448,320),shoe=(576,320,256,256),hat=(832,320,192,256),cloth=(0,576,448,448),hair=(448,576,448,448),eye=(896,576,128,128),brow=(896,704,128,128),lash=(896,832,128,128),plain=(896,960,128,64))
SKIN,TOP,TROU,SHOE,HAIR,EYE,HAT,BROW,LASH,TOPP=range(10);PLAIN={'male_casualsuit02','male_casualsuit04','male_casualsuit06','female_casualsuit01','female_casualsuit02','female_sportsuit01'}
rngf=np.random.RandomState(11)
TARG=lambda v,p,w:tgt(v,p,w)
def person2(name,tg,skin,suit,shoe,hair,brow='eyebrow001',eye='brownlight_eye',lash='eyelashes02',hat=None,curl=1.,police=False,hue=None,old=False,lipk=1.,feat=()):
    v=V.copy()
    for p,w in list(tg)+list(feat):tgt(v,p,w)
    def disp(ps):
        q=v.copy()
        for p,w in ps:tgt(q,p,w)
        return relax(q,curl)*.1
    et='caucasian';bl=disp([(f'expression/units/{et}/eye-left-closure',1.),(f'expression/units/{et}/eye-right-closure',1.)]);mo=disp([(f'expression/units/{et}/mouth-open',.55)])
    vr=relax(v,curl);v=vr*.1;dB,dM=bl-v,mo-v
    t0=cKDTree(v[bv]);w=W.copy();nz=~has;w[nz]=W[bv][t0.query(v[nz])[1]];w/=w.sum(1)[:,None]
    j=np.array([J(v,SK['bones'][HD[b]]['head']) for b in B]);waist=j[0][1]+.03
    P_,N_,W_,U_,R_,I_,D_,K_=[],[],[],[],[],[],[],[];o=[0]
    AT=np.zeros((1024,1024,4),np.uint8);AT[...,3]=255
    def cellput(c,im,rect=None):
        x,y,cw,ch=CELL[c];h_,w_=im.shape[:2]
        if rect is not None:x0,y0,x1,y1=[int(round(q)) for q in(rect[0]*w_,rect[1]*h_,rect[2]*w_,rect[3]*h_)];im=im[max(y0,0):y1,max(x0,0):x1]
        im=cv2.resize(im,(cw-4,ch-4),interpolation=cv2.INTER_AREA if im.shape[0]>ch else cv2.INTER_LANCZOS4);AT[y:y+ch,x:x+cw]=cv2.copyMakeBorder(im,2,2,2,2,cv2.BORDER_REPLICATE)
    def mapuv(c,uv,rect=(0,0,1,1)):   # uv with v up -> atlas
        x,y,cw,ch=CELL[c];u=(uv[:,0]-rect[0])/(rect[2]-rect[0]);t=((1-uv[:,1])-rect[1])/(rect[3]-rect[1]);return np.c_[(x+2+u*(cw-4))/1024,(y+2+t*(ch-4))/1024]
    def add(p,f,uvi,uv,reg,ww,db=None,dm=None,nrm=None):
        n=vnorm(p,f) if nrm is None else nrm;key=f.ravel().astype(np.int64)*100000+uvi.ravel();k,ix,inv=np.unique(key,return_index=True,return_inverse=True);vi=f.ravel()[ix];ti=uvi.ravel()[ix]
        P_.append(p[vi]);N_.append(n[vi]);W_.append(ww[vi]);U_.append(uv[ti]);R_.append((reg[vi] if np.ndim(reg) else np.full(len(vi),reg)));I_.append(inv.reshape(-1,3)+o[0]);o[0]+=len(vi)
        a=np.zeros((len(vi),3)) if db is None else db[vi];b=np.zeros((len(vi),3)) if dm is None else dm[vi];la,lb=np.linalg.norm(a,axis=1),np.linalg.norm(b,axis=1);u=la>=lb;D_.append(np.where(u[:,None],a,b));K_.append(np.where(np.maximum(la,lb)<2e-4,0,np.where(u,1,2)))
    suitp=proxy('clothes/'+suit);shp=proxy('clothes/'+shoe);dele=suitp['dele']|shp['dele']
    # skin
    st=tex(glob_one(PX+f'skins/{skin}/textures'));st=st.astype(np.float32)
    uvb=VT;hx=np.where(((w[:,5]+w[:,4])>.5))[0]
    tri_uv=uvb[BT];isH=(tri_uv[:,:,0].min(1)>.625)&(tri_uv[:,:,1].max(1)<.83)&(tri_uv[:,:,1].min(1)>.145);keep=~dele[BF].any(1)
    hr=tri_uv[isH&keep].reshape(-1,2);rect=(hr[:,0].min()-.004,1-hr[:,1].max()-.004,hr[:,0].max()+.004,1-hr[:,1].min()+.004)
    big=cv2.resize(st,(2048,2048),interpolation=cv2.INTER_CUBIC);rs=np.random.RandomState(5)
    lum=big[...,:3].mean(2);pn=cv2.GaussianBlur(rs.randn(2048,2048).astype(np.float32),(0,0),1.1)*3.0+cv2.GaussianBlur(rs.randn(2048,2048).astype(np.float32),(0,0),5)*7.0;fine=big[...,:3]-cv2.GaussianBlur(big[...,:3],(0,0),5)
    big[...,:3]=np.clip(big[...,:3]+fine*.9+pn[...,None]*(.35+lum[...,None]/255*.75),0,255);big=big.astype(np.uint8)
    cellput('head',big,rect);cellput('skin',big)
    n0=vnorm(v,BF)
    uvs=np.vstack([mapuv('head',uvb,rect),mapuv('skin',uvb)]);T=np.where(isH[:,None],BT,BT+len(uvb));k=keep
    add(v,BF[k],T[k],uvs,SKIN,w,dB,dM,nrm=n0)
    # things worn
    def wear(path,c,texp,reg,rigid=None,prep=None,lift=0.,rn=None,dsp=True):
        p=proxy(path);q=fit(p,vr)*.1;ww=(w[p['ref']]*p['w'][:,:,None]).sum(1);ww=np.maximum(ww,0);ww/=ww.sum(1)[:,None]+1e-9
        if rigid is not None:ww=np.tile(np.eye(20)[rigid],(len(q),1))
        a=tex(texp);a=prep(a) if prep else a;cellput(c,a);db=(dB[p['ref']]*p['w'][:,:,None]).sum(1) if dsp else None;dm=(dM[p['ref']]*p['w'][:,:,None]).sum(1) if dsp else None
        n=vnorm(q,p['F']);
        if lift:q=q+n*lift
        if rn is not None:c0=rn;s=(q-c0);s/=np.linalg.norm(s,axis=1)[:,None]+1e-9;n=n*.45+s*.55;n/=np.linalg.norm(n,axis=1)[:,None]+1e-9
        if callable(reg):
            rg=reg(q,p)
            if suit in PLAIN:a=plain(a,p,rg);cellput(c,a);rg=np.where(rg==TOP,TOPP,rg)
        else:rg=reg
        add(q,p['F'],p['U'],mapuv(c,p['uv']),rg,ww,db,dm,nrm=n);return q,p
    def parts(q,p):    # shirt or trousers? decide for each separate piece of cloth
        import scipy.sparse as sp;from scipy.sparse.csgraph import connected_components as cc
        F=p['F'];g=sp.coo_matrix((np.ones(len(F)*2),(np.r_[F[:,0],F[:,1]],np.r_[F[:,1],F[:,2]])),(len(q),len(q)));_,lb=cc(g,False);r=np.full(len(q),TOP)
        for i in np.unique(lb):
            m=lb==i
            if q[m][:,1].min()<waist-.28:r[m]=TROU
        if (r==TROU).all():r[q[:,1]>waist+.03]=TOP
        return r
    def plain(a,p,rg):   # a plain garment becomes neutral cloth that the game can dye any colour
        h_,w_=a.shape[:2];m=np.zeros((h_,w_),np.uint8);t=p['F'][(rg[p['F']]==TOP).all(1)];uu=p['U'][(rg[p['F']]==TOP).all(1)]
        for q in p['uv'][uu]:cv2.fillConvexPoly(m,np.round(np.c_[q[:,0]*w_,(1-q[:,1])*h_]).astype(np.int32),1)
        m=cv2.dilate(m,np.ones((5,5),np.uint8))>0;l=a[...,:3].astype(np.float32).mean(2);k=150/np.median(l[m]);l=np.clip((l*k-150)*1.25+150,0,255);a=a.copy();a[m,:3]=l[m][:,None].astype(np.uint8);return a
    def cprep(a):
        ao=PX+f'proxies/clothes/{suit}/textures/{suit}_ao.png';a=delogo(a) if suit in('male_casualsuit02','male_casualsuit04','male_casualsuit06','female_casualsuit01','female_casualsuit02','female_sportsuit01') else a
        if os.path.exists(ao):g=cv2.imread(ao,0);g=cv2.resize(g,a.shape[1::-1]).astype(np.float32)/255.;a=a.copy();a[...,:3]=np.clip(a[...,:3]*(.45+.62*g)[...,None],0,255).astype(np.uint8)
        return a
    wear('clothes/'+suit,'cloth',PX+f'proxies/clothes/{suit}/textures/{suit}_diffuse.png',parts,prep=cprep,dsp=False)
    wear('clothes/'+shoe,'shoe',PX+f'proxies/clothes/{shoe}/textures/{shoe}_diffuse.png',SHOE,dsp=False)
    hj=j[5];hc=v[np.unique(BF[isH])].mean(0)
    if hair:wear('hair/'+hair,'hair',glob_one(PX+f'proxies/hair/{hair}/textures'),HAIR,rigid=5 if hair in('short01','short02','short03','short04','afro01','bob01','bob02') else None,prep=bleed,rn=hc,dsp=False)
    if hat:wear('clothes/'+hat,'hat',PX+f'proxies/clothes/{hat}/textures/{hat}_texture_grey.png',HAT,rigid=5,dsp=False)
    wear('eyes/Low-Poly','eye',PX+f'proxies/eyes/Low-Poly/textures/{eye}.png',EYE,rigid=5,dsp=False)
    wear('eyebrows/'+brow,'brow',PX+f'proxies/eyebrows/{brow}/textures/{brow}.png',BROW,prep=bleed,rn=None)
    wear('eyelashes/'+lash,'lash',glob_one(PX+f'proxies/eyelashes/{lash}/textures'),LASH,prep=bleed)
    if police:
        x,y,cw,ch=CELL['hat'];AT[y:y+ch,x:x+cw]=(14,12,11,255);AT[y:y+ch//4,x:x+cw]=(225,225,225,255);AT[y:y+ch//8,x:x+cw:32]=(14,12,11,255)
        for q in range(0,cw,24):AT[y:y+ch//8,x+q:x+q+12]=(14,12,11,255);AT[y+ch//8:y+ch//4,x+q+12:x+q+24]=(14,12,11,255)
        ec=v[np.unique(tris(G['helper-l-eye']))].mean(0);ey=ec[1];ce=np.array([hj[0],ey+.062,hc[2]-.004]);P=[];U=[];F=[];pr=[(.104,-.016,.0,.24),(.106,.030,.02,.01),(.132,.056,.62,.3),(.122,.079,.62,.6),(.0,.090,.62,.95)]
        for i,t in enumerate(np.linspace(0,2*np.pi,25)):
            for r_,h,_,tv in pr:P.append([ce[0]+r_*.88*math.sin(t),ce[1]+h+.012*math.cos(t)*(h>.04),ce[2]+r_*1.10*math.cos(t)]);U.append([i/24,1-tv])
        for i in range(24):
            for q in range(4):a_=i*5+q;F+=[(a_,a_+5,a_+6),(a_,a_+6,a_+1)]
        o0=len(P)
        for i in range(9):t=-1+i*.25;P+=[[ce[0]+.092*math.sin(t),ce[1]-.012,ce[2]+.113*math.cos(t)],[ce[0]+.104*math.sin(t),ce[1]-.034,ce[2]+.113*math.cos(t)+.050]];U+=[[.5,.3],[.5,.2]]
        for i in range(8):a_=o0+i*2;F+=[(a_,a_+1,a_+3),(a_,a_+3,a_+2)]
        P=np.array(P);F=np.array(F);add(P,F,F,mapuv('hat',np.array(U)),HAT,np.tile(np.eye(20)[5],(len(P),1)))
    P,N,Wt,U,R,I,Dp,K=map(np.concatenate,(P_,N_,W_,U_,R_,I_,D_,K_));gy=P[:,1].min();P=(P-[0,gy,0])*[-1,1,-1];N=N*[-1,1,-1];Dp=Dp*[-1,1,-1]
    up=np.where(np.abs(N[:,1:2])<.9,np.array([[0,1,0]]),np.array([[1,0,0]]));T=np.cross(up,N);T/=np.linalg.norm(T,axis=1)[:,None]+1e-9;Bn=np.cross(N,T);c1=np.c_[(Dp*T).sum(1),(Dp*Bn).sum(1),(Dp*N).sum(1),K]
    bi=np.argsort(-Wt,1)[:,:4];bw=np.take_along_axis(Wt,bi,1);bw/=bw.sum(1)[:,None];I=I[:,[0,2,1]]
    with open(OUT+name+'.bin','wb') as f_:
        for a,t in((P,'f4'),(N,'f4'),(np.c_[T,np.ones(len(T))],'f4'),(U,'f4'),(np.c_[P,R+16*LAY[0]],'f4'),(c1,'f4'),(bi,'i4'),(bw,'f4'),(I,'i4')):f_.write(np.asarray(a).astype(t).tobytes())
    # lighter versions for further off, keeping every texture seam where it is
    Pf=np.ascontiguousarray(P,np.float32);attr=np.ascontiguousarray(np.c_[N,U*6.],np.float32);cur=np.ascontiguousarray(I.ravel(),np.uint32);lods=[]
    for tgt_ in(len(I)//2,5200,2300,950):
        d_=simp(cur,Pf,attr,np.array([.25,.25,.25,.6,.6],np.float32),tgt_*3,.12);cur=np.ascontiguousarray(d_);lods.append(cur)
    with open(OUT+name+'.lod','wb') as f_:np.array([len(q) for q in lods],np.int32).tofile(f_);[q.astype(np.int32).tofile(f_) for q in lods]
    cv2.imwrite(ATL+f'{LAY[0]:02d}.png',AT);LAY[0]+=1
    jj=(j-[0,gy,0])*[-1,1,-1];print(name,len(P),'v',len(I),'t lods',[len(q)//3 for q in lods],'height',round(P[:,1].max(),2),flush=True);return dict(nv=len(P),ni=len(I),joints=np.round(jj,4).tolist())
import glob
def glob_one(d):return [f for f in sorted(glob.glob(d+'/*.png')) if 'special' not in f][0]
LAY=[0];u='macrodetails/universal-';info={}
ad=lambda s,a,m,w,k=1.:(f'{u}{s}-{a}-{m}-{w}',k);md=lambda e,s,a,k=1.:(f'macrodetails/{e}-{s}-{a}',k)
YM=[md('caucasian','male','young'),ad('male','young','averagemuscle','averageweight')];MM=[md('caucasian','male','young',.35),md('caucasian','male','old',.65),ad('male','old','averagemuscle','maxweight',.6),ad('male','young','averagemuscle','averageweight',.4)]
BM=[md('african','male','young',.9),md('caucasian','male','young',.1),ad('male','young','maxmuscle','averageweight',.7),ad('male','young','averagemuscle','averageweight',.3)];YF=[md('caucasian','female','young'),ad('female','young','averagemuscle','averageweight')]
MF=[md('caucasian','female','young',.5),md('caucasian','female','old',.5),ad('female','old','averagemuscle','averageweight',.5),ad('female','young','averagemuscle','averageweight',.5)];AF=[md('asian','female','young'),ad('female','young','averagemuscle','averageweight')];AM=[md('asian','male','young'),ad('male','young','averagemuscle','averageweight')]
f_=lambda *q:[(p,k) for p,k in q]
N1=f_(('nose/nose-hump-incr',.5),('chin/chin-width-incr',.5),('head/head-rectangular',.4));N2=f_(('nose/nose-point-up',.4),('head/head-oval',.5),('chin/chin-height-decr',.3));N3=f_(('nose/nose-scale-vert-incr',.4),('head/head-invertedtriangular',.5),('chin/chin-prominent-incr',.4));N4=f_(('nose/nose-volume-incr',.5),('head/head-round',.6));N5=f_(('nose/nose-width2-decr',.5),('head/head-diamond',.4),('nose/nose-point-up',.3));N6=f_(('head/head-square',.5),('nose/nose-curve-convex',.4),('head/head-fat-incr',.3))
ALL=dict(
 m1a=(YM,'young_caucasian_male','male_casualsuit05','shoes01','short02',dict(eye='blue_eye',feat=N1)),
 m1b=(YM,'young_caucasian_male','male_casualsuit04','shoes05','short03',dict(eye='green_eye',feat=N2)),
 m1c=(YM,'middleage_caucasian_male','male_casualsuit01','shoes03','short01',dict(eye='brown_eye',feat=N3,brow='eyebrow003')),
 m1d=(AM,'young_asian_male','male_casualsuit02','shoes06','short04',dict(eye='brown_eye',feat=N6,brow='eyebrow002')),
 m2a=(MM,'old_caucasian_male','male_casualsuit03','shoes01','short04',dict(eye='grey_eye',feat=N4)),
 m2b=(MM,'middleage_caucasian_male','male_elegantsuit01','shoes03','short02',dict(eye='blue_eye',feat=N6)),
 m2c=(MM,'old_caucasian_male','male_worksuit01','shoes02',None,dict(eye='brownlight_eye',feat=N1,hat='fedora')),
 m3a=(BM,'young_african_male','male_casualsuit06','shoes05','afro01',dict(eye='brown_eye',brow='eyebrow002')),
 m3b=(BM,'middleage_african_male','male_casualsuit05','shoes01','short04',dict(eye='brown_eye',feat=N6)),
 f1a=(YF,'young_caucasian_female','female_casualsuit01','shoes06','long01',dict(eye='green_eye',brow='eyebrow005',lash='eyelashes04')),
 f1b=(YF,'middleage_caucasian_female','female_elegantsuit01','shoes04','ponytail01',dict(eye='blue_eye',feat=N5,brow='eyebrow004',lash='eyelashes04')),
 f1c=(YF,'young_caucasian_female','female_casualsuit02','shoes05','bob02',dict(eye='brownlight_eye',feat=N2,brow='eyebrow004',lash='eyelashes04')),
 f1d=(AF,'young_asian_female','female_casualsuit01','shoes02','bob01',dict(eye='brown_eye',brow='eyebrow005',lash='eyelashes04')),
 f2a=(MF,'old_caucasian_female','female_elegantsuit01','shoes04','bob02',dict(eye='grey_eye',feat=N4,brow='eyebrow004')),
 f2b=(MF,'middleage_caucasian_female','female_casualsuit01','shoes02','short03',dict(eye='blue_eye',feat=N3,brow='eyebrow005')),
 cop=(YM,'young_caucasian_male','male_casualsuit05','shoes03','short04',dict(eye='blue_eye',feat=N3,police=True)))
sel=sys.argv[1:] or list(ALL)
for n in ALL:
    if n in sel:a=ALL[n];info[n]=person2(n,*a[:5],**a[5])
if not sys.argv[1:]:
    info['m1']=info['m1a'];i=src.index('# ----------------- mocap');m_=src[i:].replace("json.dump(dict(","info.pop('m1');json.dump(dict(layers=LAY[0],");exec(m_)

"""Trees from scans (CC0): fir and pine cut into bough cards, broadleaf trees grown limb by limb and hung with sprays of scanned leaves; far trees are pictures of the same trees."""
import sys,math;sys.path.insert(0,'.')
from veg import *
OUT='/home/claude/kd/veg/';AT=np.zeros((2048,4096,4),np.float32);J={}
def put(o,x,y):AT[y:y+o.shape[0],x:x+o.shape[1]]=bleed(o)
def tint(o,c,sat=1.):
    a=o[...,3:];m=(o[...,:3].sum((0,1))/a.sum());g=o[...,:3].mean(2,keepdims=True);t=np.array(c[::-1])/255.;o[...,:3]=np.clip((g+(o[...,:3]-g)*sat)*t/(m.mean()+(m-m.mean())*sat),0,1)*(a>0);o[...,:3]=np.minimum(o[...,:3],a);return o
# ---- leaf sprays
def leaves(n,mn=4000):
    c=cv2.imread(f'{SRC}{n}/c.jpg');a=cv2.imread(f'{SRC}{n}/a.jpg',0);k,l,st,_=cv2.connectedComponentsWithStats((a>90).astype(np.uint8));o=[]
    for i in range(1,k):
        x,y,w,h,s=st[i]
        if s>mn*4:o.append((c[y:y+h,x:x+w].copy(),((l[y:y+h,x:x+w]==i)*a[y:y+h,x:x+w]).astype(np.uint8)))
    return o
def spray(n,size,cnt,col,seed,stem=(38,52,66),spread=.95,flip=False):
    r=np.random.RandomState(seed);S=1024;im=np.zeros((S,S,4),np.float32);L=leaves(n);tw=[];cx=S/2
    def line(p,q,w):
        m=np.zeros((S,S),np.uint8);cv2.line(m,tuple(int(v) for v in p),tuple(int(v) for v in q),255,max(1,int(w)),cv2.LINE_AA);m=m[...,None]/255.;im[...,:3]=im[...,:3]*(1-m)+np.array(stem)/255*m;im[...,3:]=np.maximum(im[...,3:],m)
    pts=[np.array([cx,S-2.])];d=np.array([0,-1.])
    for i in range(9):d=d+[r.normal(0,.10),0];d/=np.hypot(*d);pts.append(pts[-1]+d*S*.092)
    for i in range(9):line(pts[i],pts[i+1],9-i*.8);tw+=[(pts[i+1],d,1)]*(1 if i<2 else 2)
    for i in range(1,9):
        for s in(-1,1):
            a=s*r.uniform(.65,1.15);l=S*r.uniform(.24,.42)*spread*math.sin(math.pi*(.18+.72*i/9));p=pts[i].copy();dd=np.array([math.sin(a),-math.cos(a)])
            for q in range(4):e=p+dd*l/4;line(p,e,4);p=e;dd=dd+[r.normal(0,.12),-.05];dd/=np.hypot(*dd);tw.append((p.copy(),dd.copy(),0))
    for i in range(cnt):
        p,d,_=tw[r.randint(len(tw))];c,a=L[r.randint(len(L))];h,w=a.shape;z=size*r.uniform(.72,1.15)/h;fs=1 if r.rand()<.5 else -1;an=math.atan2(d[0],-d[1])+r.normal(0,.75)+r.choice([-.6,.6]);fx=r.uniform(.55,1.);ca,sa=math.cos(an),math.sin(an)
        # leaf stands on its stalk (bottom centre) at p
        M=np.float32([[ca*z*fx*fs,-sa*z,0],[sa*z*fx*fs,ca*z,0]]);b=np.array([w/2,h if not flip else 0]);
        if flip:M[:,1]*=-1
        M[:,2]=p+r.normal(0,8,2)-M[:,:2]@b;m=cv2.warpAffine(a,M,(S,S),flags=cv2.INTER_AREA)[...,None]/255.;q=cv2.warpAffine(c,M,(S,S),flags=cv2.INTER_LINEAR)/255.;v=(.42+.62*i/cnt)*r.uniform(.8,1.15)
        sh=cv2.GaussianBlur(m[...,0],(0,0),5)[...,None];im[...,:3]*=1-.30*sh*(1-m);im[...,:3]=im[...,:3]*(1-m)+q*v*m;im[...,3:]=np.maximum(im[...,3:],m)
    o=np.dstack([im[...,:3]*np.minimum(im[...,3:],1),im[...,3]]).astype(np.float32);return tint(cv2.resize(o,(512,512),interpolation=cv2.INTER_AREA),col,.85)
SP={'oak':(0,0),'syc':(512,0),'beech':(0,512),'birch':(512,512)}
put(spray('LeafSet016',118,150,(82,98,44),1),0,0);put(spray('LeafSet010',165,95,(76,100,44),2),512,0);put(spray('LeafSet024',98,190,(84,106,46),3,flip=True),0,512);put(spray('LeafSet014',62,260,(98,118,56),4,(70,74,82)),512,512)
# ---- conifers: eight upright slices out from the trunk, and four level fans of boughs
def conifer(name,k,sc,ax,dx,col):
    nm,P=gltf(name)[k];H=max(p[0][:,1].max() for p in P);tr=[p for p in P if 'trunk' in p[4]][0][0];hi=tr[tr[:,1]>1];cx,cz=np.median(hi[:,0]),np.median(hi[:,2]);R=3.9
    P=[(p[0]-np.array([cx,0,cz],np.float32),*p[1:]) for p in P];V=[]
    fol=[p for p in P if 'trunk' not in p[4]]
    for i in range(8):
        a=i*math.pi/4;d=np.array([math.cos(a),0,math.sin(a)]);s=np.array([-math.sin(a),0,math.cos(a)])
        def m(c,n,d=d,s=s):u=c@d;w=c@s;return (u>0)&(np.abs(w)<u*.55+.12)
        o=tint(shoot(fol,d,(0,1,0),0,R,H*.18,H*1.01,256,512,ss=2,shade=.35,mask=m,thin=.5),col,.8);put(o,ax+(i%4)*256,(i//4)*512)
        V.append(('s',a,R*sc,H*.18*sc,H*1.01*sc,ax+(i%4)*256,(i//4)*512))
    for i in range(4):
        y0,y1=H*(.36+.15*i),H*(.36+.15*(i+1));o=tint(shoot(fol,(1,0,0),(0,0,-1),-R,R,-R,R,256,256,ss=2,shade=.4,mask=lambda c,n:(c[:,1]>y0)&(c[:,1]<y1),thin=.5),col,.8);put(o,dx[0]+i*256,dx[1]);V.append(('d',(y0+y1)/2*sc,R*sc,0,0,dx[0]+i*256,dx[1]))
    A=shoot(P,(1,0,0),(0,1,0),-H/4,H/4,0,H,512,1024,ss=2,shade=.45,thin=.6);return V,P,H*sc,sc,A
W,HH=4096,2048
def mesh():return dict(v=[],n=[],t=[],c=[],bv=[],bn=[],bt=[])
def quad(M,q,uv,nn,cs):
    for a in(0,2,1,0,3,2):M['v'].append(q[a]);M['n'].append(nn[a]);M['t'].append(uv[a]);M['c'].append(cs[a])
def unit(a):a=np.asarray(a,float);return a/(np.linalg.norm(a)+1e-9)
def tube(M,pts,rad,sg,fl=1.):
    pts=[np.array(p,float) for p in pts];L=0
    fr=[]
    for i,p in enumerate(pts):
        d=unit(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]);u=unit(np.cross(d,[.31,.1,.95]));fr.append((u,np.cross(d,u)))
    for i in range(len(pts)-1):
        l=np.linalg.norm(pts[i+1]-pts[i])
        for s in range(sg):
            q=[]
            for ii,ss in((i,s),(i,s+1),(i+1,s+1),(i+1,s)):t=ss/sg*2*math.pi;n=fr[ii][0]*math.cos(t)+fr[ii][1]*math.sin(t);q.append((pts[ii]+n*rad[ii],n,(ss/sg*max(1,round(rad[0]*7)),(L+(l if ii>i else 0))*.7)))
            for a in(0,1,2,0,2,3):M['bv'].append(q[a][0]);M['bn'].append(q[a][1]);M['bt'].append(q[a][2])
        L+=l
def broad(kind,seed,top,R,base,n1,size,ang,droop=0.):
    r=np.random.RandomState(seed);M=mesh();sx,sy=SP[kind];rb={'oak':.027,'syc':.023,'beech':.023,'birch':.014}[kind]*top;pts=[np.zeros(3)];d=np.array([0,1.,0])
    for i in range(6):d=unit(d+r.normal(0,.07,3)*[1,.2,1]);pts.append(pts[-1]+d*top*.86/6)
    rad=[rb*(1.45 if i==0 else (1-i/6.4)**.9) for i in range(7)];tube(M,pts,rad,7);cen=np.array([0,(base+top)/2,0]);rx=np.array([R,(top-base)/2,R]);tips=[]
    def at(t):t=np.clip(t,0,.999)*6;i=int(t);return pts[i]*(1-(t-i))+pts[i+1]*(t-i)
    def limb(p,d,l,ra,lev):
        k=4 if lev==1 else 2;q=[p];dd=np.array(d,float)
        for i in range(k):dd=unit(dd+r.normal(0,.16,3)+[0,(.10 if lev==1 else .02)-droop*(i+1)*.35,0]);q.append(q[-1]+dd*l/k)
        tube(M,q,[ra*(1-.85*i/k) for i in range(k+1)],4 if lev==1 else 3);return q,dd
    a0=r.uniform(0,6.28)
    for i in range(n1):
        t=(i+.5)/n1;y=base*.92/top+(1-base*.92/top)*t**.9*.98;p=at(y/.86);a=a0+i*2.4+r.normal(0,.25);env=math.sin(math.pi*(.16+.74*t))**.75 if kind!='birch' else (1-t)**.6*.9+.22;e=ang*(1-t)+.30*t+r.normal(0,.08)
        d=np.array([math.cos(a)*math.sin(e),math.cos(e),math.sin(a)*math.sin(e)]);l=R*env*1.02/max(math.sin(e),.55)*.80*(1-.42*t);q,dd=limb(p,d,l,rb*.42*(1-.6*t),1);tips.append((q[-1],dd));tips.append((q[-2],dd))
        for j in range(6):
            s=.30+.68*j/6;x=s*4;ii=int(x);pp=np.array(q[ii])*(1-x+ii)+np.array(q[ii+1])*(x-ii);ld=unit(q[ii+1]-q[ii]);sd=unit(np.cross(ld,[0,1,0])*(1 if j%2 else -1)+r.normal(0,.35,3));q2,d2=limb(pp,unit(ld*.75+sd*.9+[0,.12,0]),l*(.42-.10*s)*r.uniform(.8,1.2)+.25,rb*.13,2);tips+=[(q2[-1],d2),(q2[-1],unit(d2+r.normal(0,.5,3))),(q2[-2],unit(d2+r.normal(0,.6,3))),(q2[1],unit(d2+sd*.6+r.normal(0,.4,3))),(q2[-1],unit(d2+r.normal(0,.7,3))),(pp,unit(sd+[0,.5,0]+r.normal(0,.5,3)))]
    for i in range(9):tips.append((at(1.)+r.normal(0,.25,3),unit(r.normal(0,.6,3)+[0,1,0])))
    for p,d in tips:
        s=size*r.uniform(.8,1.25);d=unit(d+[0,-droop,0]);w=unit(np.cross(d,unit(r.normal(0,1,3))));p=p-d*s*.22;q=[p-w*s*.5,p+w*s*.5,p+w*s*.5+d*s,p-w*s*.5+d*s];uv=[(sx,sy+511),(sx+511,sy+511),(sx+511,sy+1),(sx,sy+1)]
        if r.rand()<.5:uv=[uv[1],uv[0],uv[3],uv[2]]
        nn=[];cs=[]
        for v in q:
            o=(v-cen)/rx;rr=np.linalg.norm(o);nn.append(unit(unit(o)*.85+unit(np.cross(w,d))*np.sign(np.cross(w,d)@o)*.25+[0,.30,0]));k=np.clip(.30+.62*rr**1.5,.3,1.02)*(.80+.24*np.clip(o[1]*.5+.5,0,1));cs.append((k,k,k))
        quad(M,q,[(u/W,v/HH) for u,v in uv],nn,cs)
    f=top/max(v[1] for v in M['v']);M['v']=[v*f for v in M['v']];M['bv']=[v*f for v in M['bv']];return M
def con_mesh(V,P,H,sc,col):
    M=mesh();tr=[p for p in P if 'trunk' in p[4]][0][0];top=H*.93;ys=[0,.35,1.5,H*.35,H*.65,top];pts=[]
    rad=[H*.030,H*.0175,H*.0145,H*.012,H*.0075,.01]
    for y in ys:
        k=np.abs(tr[:,1]*sc-y)<.35;c=tr[k].mean(0)*sc if k.sum()>4 and y>.3 and y<top*.9 else (pts[-1] if pts else np.zeros(3));pts.append(np.array([c[0],y,c[2]]))
    tube(M,pts,rad,8)
    for z in V:
        if z[0]=='s':
            _,a,R,y0,y1,x,y=z;d=np.array([math.cos(a),0,math.sin(a)]);q=[[0,y0,0],d*R+[0,y0,0],d*R+[0,y1,0],[0,y1,0]];uv=[(x+1,y+511),(x+255,y+511),(x+255,y+1),(x+1,y+1)]
            nn=[unit([.0,.5,.0]+d*.4),unit(d+[0,.25,0]),unit(d+[0,.7,0]),unit(d*.3+[0,1,0])];cs=[(.55,)*3,(.92,)*3,(1.05,)*3,(.85,)*3]
        else:
            _,yy,R,_,_,x,y=z;q=[[-R,yy-.25,R],[R,yy-.25,R],[R,yy-.25,-R],[-R,yy-.25,-R]];uv=[(x+1,y+255),(x+255,y+255),(x+255,y+1),(x+1,y+1)];nn=[unit([v[0]*.3,1,v[2]*.3]) for v in q];cs=[(.9,)*3]*4
        quad(M,[np.array(v,float) for v in q],[(u/W,v/HH) for u,v in uv],nn,cs)
    return M
Vf,Pf,Hf,sf,If=conifer('fir_tree_01',0,.62,1024,(3072,0),(62,84,50));Vp,Pp,Hp,sp,Ip=conifer('pine_tree_01',1,.80,2048,(3072,256),(66,84,56))
T={'oak':broad('oak',3,9.4,4.3,2.1,11,1.35,1.25),'syc':broad('syc',8,9.8,3.7,2.2,12,1.35,1.02),'beech':broad('beech',21,9.6,3.9,1.7,12,1.30,1.12),'birch':broad('birch',5,9.4,2.3,1.8,13,1.05,.85,.28),'birch2':broad('birch',17,8.2,2.0,1.4,12,1.0,.8,.35),'fir':con_mesh(Vf,Pf,Hf,sf,0),'pine':con_mesh(Vp,Pp,Hp,sp,0)}
bark=cv2.imread(SRC+'Bark001/c.jpg');bark=cv2.resize(np.concatenate([bark,bark],1),(512,512),interpolation=cv2.INTER_AREA);bk=np.dstack([(bark*np.array([.62,.68,.72])).clip(0,255).astype(np.uint8),np.full((512,512),255,np.uint8)])
cv2.imwrite(OUT+'bark.png',(bark.astype(np.float32)*np.array([.80,.86,.90])).clip(0,255).astype(np.uint8));bn=cv2.imread(SRC+'Bark001/n.jpg');cv2.imwrite(OUT+'bark_n.png',cv2.resize(np.concatenate([bn,bn],1),(512,512),interpolation=cv2.INTER_AREA))
# ---- far trees: a picture of each
at8=(np.dstack([AT[...,:3],AT[...,3]])*255).clip(0,255).astype(np.uint8);IM={}
for i,(k,M) in enumerate(T.items()):
    H=float(max(v[1] for v in M['v']))*1.02;ext=max(np.abs(np.array(M['v'])[:,[0,2]]).max()*1.02,H/4)
    if k=='fir':o=tint(If,(62,82,50),.85)
    elif k=='pine':
        o=Ip;fg=np.zeros_like(o);o=tint(Ip,(70,82,58),1.)
    else:
        v=np.array(M['v'],np.float32);c=np.array(M['c'],np.float32);n=len(v);t=np.array(M['t'],np.float32);bv=np.array(M['bv'],np.float32);bt=np.array(M['bt'],np.float32)
        o=shoot([(v,t,np.arange(n,dtype=np.int32).reshape(-1,3),at8,'leaf'),(bv,bt,np.arange(len(bv),dtype=np.int32).reshape(-1,3),bk,'bark')],(1,0,0),(0,1,0),-ext,ext,0,H,512,1024,ss=2,shade=.55,thin=0)
        if k in('oak','syc','beech'):pass
    IM[k]=(o,H,H/4 if k in('fir','pine') else ext)
for i,(k,(o,H,hw)) in enumerate(IM.items()):
    w=float(hw*2);M=T[k];ext=max(abs(np.array(M['v'])[:,0]).max(),abs(np.array(M['v'])[:,2]).max()) ;AT[1024:2048,i*512:(i+1)*512]=bleed(o);J[k]=dict(H=H,w=w,u=i*512/W,n=[len(M['v']),len(M['bv'])],r=float(ext))
cv2.imwrite(OUT+'veg.png',(AT*255).clip(0,255).astype(np.uint8))
for k,M in T.items():
    with open(OUT+k+'.bin','wb') as f:
        for x in('v','n','t','c','bv','bn','bt'):f.write(np.asarray(M[x],np.float32).tobytes())
json.dump(J,open(OUT+'veg.json','w'));print({k:(v['n'][0]//3,v['n'][1]//3,round(v['H'],1),round(v['r'],1)) for k,v in J.items()})
p=AT[...,:3]*AT[...,3:]+(1-AT[...,3:])*np.array([.9,.85,.8]);cv2.imwrite('/tmp/x.jpg',cv2.resize((p*255).clip(0,255).astype(np.uint8),(2048,1024),interpolation=cv2.INTER_AREA))

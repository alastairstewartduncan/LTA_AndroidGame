"""Bake Longridge: terrain, streets with kerbs, houses, landmarks, props -> binary chunks for Godot."""
import sys,cv2,numpy as np,json,math,struct,os,random,shapely,triangle as TR
from collections import defaultdict
from shapely.geometry import LineString,Point,Polygon,box,MultiPolygon
from shapely.ops import unary_union,linemerge
from shapely.strtree import STRtree
from shapely import contains_xy
from scipy.interpolate import RBFInterpolator
from scipy.ndimage import gaussian_filter,map_coordinates
import survey as SV
random.seed(11);np.random.seed(11)
D='/home/claude/dl/';OUT=D+'world/';os.makedirs(OUT,exist_ok=True)
OX,OY,MPP=1485.75,1437.49,0.8862837
w2=lambda x,y:((x-OX)*MPP,(y-OY)*MPP)
RD=json.load(open('roads.json'));LAY=json.load(open('layers.json'));L={n:i for i,n in enumerate(LAY['layers'])}
SH=[s.split('|')[0] for s in LAY['shops']]
CH=200;N=7   # chunk size, half-count
# ---------------- heights
HG=5.0;HM=2200;gx=np.arange(-HM,HM+1,40.);gg=np.stack(np.meshgrid(gx,gx),-1).reshape(-1,2)
# measured ground heights (LiDAR-based terrain tiles), 5 m grid
n=int(2*HM/HG)+1;zz,xx=np.mgrid[0:n,0:n];H=SV.ground(xx*HG-HM,zz*HG-HM).astype(np.float32);print('ground',H.min(),H.max())
def hs(x,z):
    x=np.atleast_1d(np.asarray(x,float));z=np.atleast_1d(np.asarray(z,float))
    return map_coordinates(H,[(z+HM)/HG,(x+HM)/HG],order=1,mode='nearest')
def h1(x,z):return float(hs(x,z)[0])
# ---------------- land use from the map
M=cv2.cvtColor(cv2.imread(D+'mosaic.png'),cv2.COLOR_BGR2RGB).astype(int)
CL=dict(res=(224,223,223),ret=(255,214,209),com=(242,218,217),ind=(235,219,232),sch=(255,255,229),field=(242,239,233),grass=(205,235,176),park=(200,250,204),rec=(223,252,226),pitch=(136,224,190),wood=(173,209,158),water=(170,211,223),camp=(222,246,192),cem=(170,203,175),bld=(217,208,201),prk=(238,238,238))
ks=list(CL);dist=np.stack([np.abs(M-np.array(CL[k])).sum(2) for k in ks],-1);lab=dist.argmin(-1).astype(np.uint8);bad=dist.min(-1)>9
_,li=cv2.distanceTransformWithLabels(bad.astype(np.uint8),cv2.DIST_L2,5,labelType=cv2.DIST_LABEL_PIXEL)
lut=np.zeros(li.max()+1,np.uint8);lut[li[~bad]]=lab[~bad];lab=lut[li]
lab[2720:,:][:,1492:]=ks.index('field');lab=cv2.medianBlur(lab,9)
labnb=lab.copy();b=ks.index('bld');m=(labnb==b);_,li=cv2.distanceTransformWithLabels(m.astype(np.uint8),cv2.DIST_L2,5,labelType=cv2.DIST_LABEL_PIXEL)
lut=np.zeros(li.max()+1,np.uint8);lut[li[~m]]=labnb[~m];labnb=lut[li]
def zone(x,z):
    i,j=int(z/MPP+OY),int(x/MPP+OX)
    return ks[labnb[i,j]] if 0<=i<labnb.shape[0] and 0<=j<labnb.shape[1] else 'field'
def polys(mask,mn,eps=1.6):
    cs,hi=cv2.findContours(mask.astype(np.uint8),cv2.RETR_CCOMP,cv2.CHAIN_APPROX_NONE);out=[]
    for i,c in enumerate(cs):
        if hi[0][i][3]>=0 or cv2.contourArea(c)*MPP**2<mn:continue
        c=cv2.approxPolyDP(c,eps,True)[:,0]
        if len(c)<3:continue
        p=Polygon([w2(x+.5,y+.5) for x,y in c]).buffer(0)
        out+= [g for g in getattr(p,'geoms',[p]) if g.area>mn]
    return out
Z={k:polys(labnb==ks.index(k),120,2.2) for k in ks if k not in('bld','field')}
# reservoirs continue off the captured area
wat=[w for w in Z['water'] if w.area>900]
wat=[(w.union(box(w.bounds[2]-2,w.bounds[1]+30,w.bounds[2]+90,w.bounds[3]-12)).buffer(-1).buffer(1) if abs(w.bounds[2]-w2(1492,0)[0])<6 else w) for w in wat]
Z['water']=[max(getattr(w,'geoms',[w]),key=lambda g:g.area).simplify(2) for w in wat]
# ---------------- roads
E=RD['edges'];lines=[LineString(e['p']) for e in E]
URB={'res','ret','com','ind','sch','grass','park','rec','cem','bld','prk','pitch'}
for e,l in zip(E,lines):
    cnt=0;k=max(2,int(l.length/15))
    for i in range(k+1):
        p=l.interpolate(i/k,normalized=True);t=l.interpolate(min(1,i/k+.02),normalized=True);q=l.interpolate(max(0,i/k-.02),normalized=True);d=np.array([t.x-q.x,t.y-q.y]);d/=np.linalg.norm(d)+1e-9
        for s in(-14,14):cnt+=zone(p.x-d[1]*s,p.y+d[0]*s) in URB
    e['urb']=cnt/(2*(k+1))>.45
TIGHT={'Berry Lane','Market Place','Derby Road','Humber Street','Severn Street','Lee Street','Trent Street','Little Lane','Mersey Street'}
RND=[(911,1085,8.5),(862,826,9),(1152,1258,7.5),(906,2417,9.5)]
road=unary_union([l.buffer(e['w']/2,cap_style=1) for e,l in zip(E,lines)]+[Point(*w2(x,y)).buffer(q) for x,y,q in RND]).buffer(5).buffer(-5).buffer(.01).simplify(.12)
carpk=unary_union([p.buffer(2).buffer(-2) for p in Z['prk']]).difference(road.buffer(1.2)).buffer(-.3).buffer(.3)
pav=unary_union([l.buffer(e['w']/2+(2.27 if e['n'] in TIGHT else 2.0),cap_style=1) for e,l in zip(E,lines) if e['urb'] and e['c']!='V']+[Point(*w2(x,y)).buffer(q+2) for x,y,q in RND]).buffer(3).buffer(-3).difference(road).simplify(.12)
corr=unary_union([road,pav]);print('road m2',road.area,'pav',pav.area)
# level reservoirs
zz,xx=np.mgrid[0:n,0:n];XX=xx*HG-HM;ZZ=zz*HG-HM;lev=[]
for w in Z['water']:
    x0,y0,x1,y1=w.bounds;c=np.array(w.exterior.coords);ci=w.buffer(-min(12,.2*math.sqrt(w.area)));ci=ci if not ci.is_empty else w;q=np.array([(p.x,p.y) for g in getattr(ci,'geoms',[ci]) for p in [g.representative_point(),g.centroid]]);lv=float(np.median(hs(q[:,0],q[:,1])));lev.append(lv)
    s=(XX>x0-70)&(XX<x1+70)&(ZZ>y0-70)&(ZZ<y1+70);pts=shapely.points(XX[s],ZZ[s]);d=shapely.distance(pts,w)
    k=np.clip(1-d/9,0,1);k=k*k*(3-2*k);tgt=np.where(d<=0,lv-2.5,np.maximum(H[s],lv+.5));H[s]=H[s]*(1-k)+tgt*k
# flatten under roads crossfall: smooth heights strongly near roads
Hs=gaussian_filter(H,2.6);rm=np.zeros((n,n),np.uint8)
for e,l in zip(E,lines):cv2.polylines(rm,[((np.array(l.coords)+HM)/HG).astype(np.int32)],False,255,3)
k=gaussian_filter((rm>0).astype(np.float32),2)*2;k=np.clip(k,0,1)
wm=np.zeros((n,n),np.float32)
for w in Z['water']:cv2.fillPoly(wm,[((np.array(w.exterior.coords)+HM)/HG).astype(np.int32)],1.)
k*=1-np.clip(gaussian_filter(wm,2)*3,0,1);H=H*(1-k)+Hs*k
# ---------------- mesh accumulators
class Acc:
    __slots__=('p','n','u','l','c')
    def __init__(s):s.p=[];s.n=[];s.u=[];s.l=[];s.c=[]
S=defaultdict(lambda:defaultdict(Acc));COLT=defaultdict(list)
def ck(x,z):return (int(math.floor(x/CH)),int(math.floor(z/CH)))
def tri(surf,key,ps,uvs,layer,col=(1,1,1),nr=None,em=0.,colr=None):
    a=S[key][surf]
    if nr is None:
        v=np.cross(np.subtract(ps[1],ps[0]),np.subtract(ps[2],ps[0]));nr=v/(np.linalg.norm(v)+1e-12)
    for i in(0,2,1):
        a.p.append(ps[i]);a.n.append(nr);a.u.append(uvs[i]);a.l.append((layer,em));a.c.append(colr[i] if colr else col)
def quad(surf,key,a,b,c,d,uv,layer,col=(1,1,1),em=0.,cb=None,coll=False):
    v=np.cross(np.subtract(b,a),np.subtract(d,a));nr=v/(np.linalg.norm(v)+1e-12)
    cc=[cb or col,cb or col,col,col]
    A=S[key][surf]
    for i in(0,2,1,0,3,2):
        A.p.append((a,b,c,d)[i]);A.n.append(nr);A.u.append(uv[i]);A.l.append((layer,em));A.c.append(cc[i])
    if coll:COLT[key]+= [a,b,c,a,c,d]
def tint(c,k):return tuple(q*k for q in c)
class F:   # local frame: origin front-centre at ground, r right (seen from street), n outward
    def __init__(s,x,z,nx,nz,y,key):s.o=(x,z);s.n=(nx,nz);s.r=(nz,-nx);s.y=y;s.k=key
    def P(s,a,h,b):return (s.o[0]+s.r[0]*a+s.n[0]*b,s.y+h,s.o[1]+s.r[1]*a+s.n[1]*b)
SC={'rubble':3.,'ashlar':3.,'stone':3.,'brick':1.35,'render':2.,'slate':2.4,'tile':2.4,'cladding':4.,'drystone':2.,'timber':1.8,'hedge':1.5,'plain':2.,'concrete':3.,'lawn':3.,'pasture':5.,'asphalt':4.,'flags':2.4,'gravel':2.,'blockpave':2.}
def wall(f,a0,b0,a1,b1,h0,h1,mat,col,surf='shell',coll=True,ao=True):
    """vertical wall from (a0,b0) to (a1,b1), left->right seen from outside"""
    w=math.hypot(a1-a0,b1-b0);s=SC[mat];o=((a0*(a1-a0)+b0*(b1-b0))/w/s)%1. if w>1e-6 else 0.   # stones run on from one wall to the next
    p=[f.P(a0,h0,b0),f.P(a1,h0,b1),f.P(a1,h1,b1),f.P(a0,h1,b0)]
    if ao and h1-h0>2.5:
        m=min(h1,max(h0,0)+.9);q=[f.P(a0,m,b0),f.P(a1,m,b1)];dk=tint(col,.62)
        quad(surf,f.k,p[0],p[1],q[1],q[0],[(o,-h0/s),(o+w/s,-h0/s),(o+w/s,-m/s),(o,-m/s)],L[mat],col,cb=dk)
        quad(surf,f.k,q[0],q[1],p[2],p[3],[(o,-m/s),(o+w/s,-m/s),(o+w/s,-h1/s),(o,-h1/s)],L[mat],col)
        if coll:COLT[f.k]+=[p[0],p[1],p[2],p[0],p[2],p[3]]
    else:quad(surf,f.k,*p,[(o,-h0/s),(o+w/s,-h0/s),(o+w/s,-h1/s),(o,-h1/s)],L[mat],col,coll=coll)
def boxx(f,a0,a1,b0,b1,h0,h1,mat,col=(1,1,1),surf='shell',coll=True,top=None,tc=None,ao=False):
    wall(f,a0,b1,a1,b1,h0,h1,mat,col,surf,coll,ao);wall(f,a1,b1,a1,b0,h0,h1,mat,col,surf,coll,ao);wall(f,a1,b0,a0,b0,h0,h1,mat,col,surf,coll,ao);wall(f,a0,b0,a0,b1,h0,h1,mat,col,surf,coll,ao)
    t=top or mat;s=SC[t];quad(surf,f.k,f.P(a0,h1,b1),f.P(a1,h1,b1),f.P(a1,h1,b0),f.P(a0,h1,b0),[(a0/s,-b1/s),(a1/s,-b1/s),(a1/s,-b0/s),(a0/s,-b0/s)],L[t],tc or col,coll=coll)
WINL={L[n] for n in('win_upvc','win_sash','win_wide','door')}
TRIMS=[(.98,.90,.74),(.86,.78,.64),(1.06,.99,.86),(.76,.70,.60)]
PLAINT=[(1.12,1.12,1.10),(1.12,1.12,1.10),(.86,.84,.80)];SURR=[1]
SHOPF=[]
def around(f,ac,h0,w,h,b,side,door=False):
    """dressed stone round an opening, standing proud so the glass sits back in shadow"""
    q=lambda a,y,o:{'f':(a,y,b+o),'b':(-a+2*ac,y,b-o),'r':(b+o,y,-a+2*ac),'l':(b-o,y,a)}[side];G=lambda a,y,o:f.P(*q(a,y,o));hv_=int(abs(f.o[0])*7)^int(abs(f.o[1])*5);c=TRIMS[hv_%len(TRIMS)] if SURR[0] else PLAINT[hv_%len(PLAINT)];m,e=(.115,.10) if SURR[0] else (.045,.05);x0,x1,y0,y1=ac-w/2,ac+w/2,h0,h0+h;l=L['ashlar'] if SURR[0] else L['plain'];s=3.
    def Q(p,k=1.):
        u=math.dist(p[0],p[1])/s;v=math.dist(p[1],p[2])/s;o=(p[0][0]*.37+p[0][1]*.21)%1;quad('fine',f.k,*[G(*t) for t in p],[(o,0),(o+u,0),(o+u,-v),(o,-v)],l,tint(c,k))
    lt=.20 if SURR[0] else -.04
    if not SURR[0]:   # newer houses: just a sill standing proud
        if not door:Q([(x0-.05,y0-.07,.12),(x1+.05,y0-.07,.12),(x1+.05,y0+.01,.12),(x0-.05,y0+.01,.12)],1.05);Q([(x0-.05,y0+.01,.12),(x1+.05,y0+.01,.12),(x1+.05,y0+.04,.03),(x0-.05,y0+.04,.03)],1.05)
        return
    for a0,a1 in((x0-.05,x0+m),(x1-m,x1+.05)):Q([(a0,y0,e),(a1,y0,e),(a1,y1,e),(a0,y1,e)])
    Q([(x0-.10,y1-.06,e+.015),(x1+.10,y1-.06,e+.015),(x1+.10,y1+lt,e+.015),(x0-.10,y1+lt,e+.015)],1.06);Q([(x0-.10,y1-.06,0),(x1+.10,y1-.06,0),(x1+.10,y1-.06,e+.015),(x0-.10,y1-.06,e+.015)],.5)
    Q([(x0+m,y0,e),(x0+m,y0,.03),(x0+m,y1,.03),(x0+m,y1,e)],.72);Q([(x1-m,y0,.03),(x1-m,y0,e),(x1-m,y1,e),(x1-m,y1,.03)],.72)
    if not door:o=e+.075;Q([(x0-.12,y0-.12,o),(x1+.12,y0-.12,o),(x1+.12,y0+.02,o),(x0-.12,y0+.02,o)],1.05);Q([(x0-.12,y0+.02,o),(x1+.12,y0+.02,o),(x1+.12,y0+.07,.03),(x0-.12,y0+.07,.03)],1.05);Q([(x0-.12,y0-.12,0),(x1+.12,y0-.12,0),(x1+.12,y0-.12,o),(x0-.12,y0-.12,o)],.45)
def dec(f,ac,h0,w,h,b,layer,col=(1,1,1),side='f',uv=(0,0,1,1),em=None,surf='detail'):
    """textured panel on a wall. side f/b/l/r ; b = wall offset"""
    e=.035;em=random.random() if em is None else em;u0,v0,u1,v1=uv
    if surf=='detail' and side!='b' and uv==(0,0,1,1) and layer in WINL and .7<w<3.2 and h>.7:around(f,ac,h0,w,h,b,side,layer==L['door'])
    if side=='f':p=[f.P(ac-w/2,h0,b+e),f.P(ac+w/2,h0,b+e),f.P(ac+w/2,h0+h,b+e),f.P(ac-w/2,h0+h,b+e)]
    elif side=='b':p=[f.P(ac+w/2,h0,b-e),f.P(ac-w/2,h0,b-e),f.P(ac-w/2,h0+h,b-e),f.P(ac+w/2,h0+h,b-e)]
    elif side=='r':p=[f.P(b+e,h0,ac+w/2),f.P(b+e,h0,ac-w/2),f.P(b+e,h0+h,ac-w/2),f.P(b+e,h0+h,ac+w/2)]
    else:p=[f.P(b-e,h0,ac-w/2),f.P(b-e,h0,ac+w/2),f.P(b-e,h0+h,ac+w/2),f.P(b-e,h0+h,ac-w/2)]
    quad(surf,f.k,*p,[(u0,v1),(u1,v1),(u1,v0),(u0,v0)],layer,col,em=em)
def rq(f,a,b,c,d,mat,col,w,l):quad('shell',f.k,a,b,c,d,[(0,0),(w/SC[mat],0),(w/SC[mat],-l/SC[mat]),(0,-l/SC[mat])],L[mat],col,coll=True)
def gable(f,a0,a1,b0,b1,he,rise,mat,col,wm,wc,ov=.28,fc=(.92,.92,.9),ends=(True,True),along=True):
    """ridge along 'a' axis. b1 front, b0 back"""
    bm=(b0+b1)/2;l=math.hypot((b1-b0)/2+ov,rise*(1+ov/((b1-b0)/2)));dz=rise*ov/((b1-b0)/2);x0,x1=a0-(ov*.6 if ends[0] else 0),a1+(ov*.6 if ends[1] else 0);w=x1-x0;t=.14
    rq(f,f.P(x0,he-dz+t,b1+ov),f.P(x1,he-dz+t,b1+ov),f.P(x1,he+rise+t,bm),f.P(x0,he+rise+t,bm),mat,col,w,l)
    rq(f,f.P(x1,he-dz+t,b0-ov),f.P(x0,he-dz+t,b0-ov),f.P(x0,he+rise+t,bm),f.P(x1,he+rise+t,bm),mat,col,w,l)
    for b,s in((b1+ov,1),(b0-ov,-1)):   # fascia + gutter
        A,B=(x0,x1) if s>0 else (x1,x0);quad('shell',f.k,f.P(A,he-dz-.1,b),f.P(B,he-dz-.1,b),f.P(B,he-dz+t,b),f.P(A,he-dz+t,b),[(0,0),(1,0),(1,1),(0,1)],L['plain'],fc)
        quad('shell',f.k,f.P(B,he-dz-.1,b),f.P(A,he-dz-.1,b),f.P(A,he-.05,b-s*ov),f.P(B,he-.05,b-s*ov),[(0,0),(1,0),(1,1),(0,1)],L['plain'],tint(fc,.55))
    gc=(.045,.047,.05) if fc[0]>.5 or fc[0]<.2 else tint(fc,.7);pl=L['plain'];U=[(0,0),(1,0),(1,.1),(0,.1)]
    if he>2.6 and x1-x0>3:
        for b,s in((b1+ov,1),(b0-ov,-1)):
            A,B=(x0,x1) if s>0 else (x1,x0);y=he-dz+.03;o=b+s*.115;i=b+s*.005
            quad('fine',f.k,f.P(A,y-.05,o),f.P(B,y-.05,o),f.P(B,y+.055,o),f.P(A,y+.055,o),U,pl,gc);quad('fine',f.k,f.P(A,y-.09,b+s*.05),f.P(B,y-.09,b+s*.05),f.P(B,y-.05,o),f.P(A,y-.05,o),U,pl,tint(gc,.7));quad('fine',f.k,f.P(A,y+.01,o-s*.01),f.P(B,y+.01,o-s*.01),f.P(B,y+.01,i),f.P(A,y+.01,i),U,pl,tint(gc,.35))
            wb=b1 if s>0 else b0;xd=(a1-.20) if s>0 else (a0+.20);j=.042;bb=wb+s*.13;y0=-.15
            for (p,q) in(((-j,j),(j,j)),((j,j),(j,-j)),((-j,-j),(-j,j))):quad('fine',f.k,*[f.P(xd+t[0]*s,h_,bb+t[1]*s) for t,h_ in((p,y0),(q,y0),(q,he-.32),(p,he-.32))],U,pl,gc)
            quad('fine',f.k,f.P(xd-j*s,he-.36,bb+s*j),f.P(xd+j*s,he-.36,bb+s*j),f.P(xd+j*s,y-.04,o-s*.02),f.P(xd-j*s,y-.04,o-s*.02),U,pl,gc)
    if mat in('slate','tile'):   # ridge tiles
        rc=(.52,.50,.48) if mat=='slate' else (.42,.30,.26);yr=he+rise+t;rw=.17;rd=.17*rise/((b1-b0)/2)
        for s_ in(1,-1):
            A,B=(x0,x1) if s_>0 else (x1,x0);v=[(0,0),((x1-x0)/2,0),((x1-x0)/2,-.1),(0,-.1)];quad('shell',f.k,f.P(A,yr+.045-rd,bm+s_*rw),f.P(B,yr+.045-rd,bm+s_*rw),f.P(B,yr+.07,bm),f.P(A,yr+.07,bm),v,L['concrete'],rc)
    s=SC[wm]
    for a,sg in((a1,1),(a0,-1)):
        p=[f.P(a,he,b1),f.P(a,he,b0),f.P(a,he+rise,bm)]
        if sg<0:p=[p[1],p[0],p[2]]
        tri('shell',f.k,p,[(0,-he/s),((b1-b0)/s,-he/s),((b1-b0)/2/s,-(he+rise)/s)],L[wm],wc)
        e=ends[0 if sg<0 else 1]
        if e:
            x=a+sg*ov*.6
            for (bb,sb) in((b1+ov,1),(b0-ov,-1)):
                q=[f.P(x,he-dz-.1,bb),f.P(x,he+rise-.1,bm),f.P(x,he+rise+t,bm),f.P(x,he-dz+t,bb)]
                if sg*sb<0:q=[q[1],q[0],q[3],q[2]]
                quad('shell',f.k,*q,[(0,0),(1,0),(1,1),(0,1)],L['plain'],fc)
def hip(f,a0,a1,b0,b1,he,rise,mat,col,ov=.35,fc=(.92,.92,.9)):
    bm=(b0+b1)/2;x0,x1,y0,y1=a0-ov,a1+ov,b0-ov,b1+ov;ins=min((y1-y0)/2,(x1-x0)/2-.4);l=math.hypot((y1-y0)/2,rise);w=x1-x0;s=SC[mat];r0,r1=x0+ins,x1-ins
    A,B,C_,D_=f.P(x0,he,y1),f.P(x1,he,y1),f.P(x1,he,y0),f.P(x0,he,y0);R0,R1=f.P(r0,he+rise,bm),f.P(r1,he+rise,bm)
    quad('shell',f.k,A,B,R1,R0,[(0,0),(w/s,0),((w-ins)/s,-l/s),(ins/s,-l/s)],L[mat],col,coll=True);quad('shell',f.k,C_,D_,R0,R1,[(0,0),(w/s,0),((w-ins)/s,-l/s),(ins/s,-l/s)],L[mat],col,coll=True)
    d=y1-y0
    for p in((B,C_,R1),(D_,A,R0)):tri('shell',f.k,list(p),[(0,0),(d/s,0),(d/2/s,-l/s)],L[mat],col);COLT[f.k]+=list(p)
    for p,q in((A,B),(B,C_),(C_,D_),(D_,A)):
        lo=lambda v:(v[0],v[1]-.22,v[2]);quad('shell',f.k,lo(p),lo(q),q,p,[(0,0),(1,0),(1,1),(0,1)],L['plain'],fc)
    quad('shell',f.k,f.P(x0,he-.2,y0),f.P(x1,he-.2,y0),f.P(x1,he-.2,y1),f.P(x0,he-.2,y1),[(0,0),(1,0),(1,1),(0,1)],L['plain'],tint(fc,.5))
def chim(f,a,b,h,mat,col,w=.55,d=1.0,hh=1.5):
    boxx(f,a-w/2,a+w/2,b-d/2,b+d/2,h-1.2,h+hh,mat,tint(col,.8),coll=False)
    boxx(f,a-w/2-.07,a+w/2+.07,b-d/2-.07,b+d/2+.07,h+hh,h+hh+.14,'concrete',(.75,.72,.68),'detail',False)
    for o in((-.30,0.,.30) if d>.95 and int(abs(f.o[0]*3))%3==0 else (-.26,.22)):
        y0=h+hh+.14;pc=[(.60,.33,.22),(.66,.42,.28),(.74,.64,.46)][int(abs(f.o[1]*3+o*10))%3];rg=[(y0,.125),(y0+.33,.10),(y0+.42,.14)]
        for (ya,ra),(yb,rb_) in zip(rg,rg[1:]):
            for i in range(6):t0,t1=i/6*6.2832,(i+1)/6*6.2832;quad('fine',f.k,f.P(a+math.sin(t0)*ra,ya,b+o+math.cos(t0)*ra),f.P(a+math.sin(t1)*ra,ya,b+o+math.cos(t1)*ra),f.P(a+math.sin(t1)*rb_,yb,b+o+math.cos(t1)*rb_),f.P(a+math.sin(t0)*rb_,yb,b+o+math.cos(t0)*rb_),[(0,0),(.1,0),(.1,.1),(0,.1)],L['plain'],pc)
        if int(abs(f.o[0]*3))%2:
            for i in range(6):t=(i+.5)/6*6.2832;boxx(F(*f.P(a+math.sin(t)*.115,0,b+o+math.cos(t)*.115)[::2],f.n[0],f.n[1],f.y,f.k),-.03,.03,-.03,.03,y0+.40,y0+.50,'plain',pc,'fine',False)
        tri('fine',f.k,[f.P(a-.12,y0+.42,b+o+.1),f.P(a+.12,y0+.42,b+o+.1),f.P(a,y0+.42,b+o-.13)],[(0,0),(.1,0),(.05,.1)],L['plain'],(.02,.02,.02))
STONES=[(1.,1.,1.),(.92,.92,.95),(1.05,1.02,.95),(.82,.82,.84),(.96,.93,.88)]
DOORS=[(.42,.08,.08),(.08,.18,.32),(.08,.24,.14),(.12,.12,.13),(.78,.78,.76),(.34,.42,.46),(.46,.3,.14),(.05,.11,.10)]
props=dict(lamps=[],trees=[],post=[],bins=[],park=[],bench=[],peds=[],signs=[])
placed=[]
def terrace(x,z,nx,nz,w,seed,shop=None,fl=2,ends=(True,True),wide=False,d=9.2):
    SURR[0]=1
    r=random.Random(seed);key=ck(x,z)
    pts=[(x+nz*a+nx*b,z-nx*a+nz*b) for a in(-w/2,w/2) for b in(0,-d)];hh=hs([p[0] for p in pts],[p[1] for p in pts]);y=float(max(hh[0],hh[2]))+.12;lo=float(hh.min())-y-.6
    f=F(x,z,nx,nz,y,key);he=(3.0 if shop is None else 3.35)+2.75*(fl-1);c=r.choice(STONES);rn=r.random()
    bk_=random.Random(int(x//42)*911+int(z//42)*37).random();wm=('rubble' if bk_<.34 else 'stone') if rn<.88 else 'render';wc=c if wm!='render' else r.choice([(1,1,.97),(.93,.9,.82),(.85,.88,.9)])
    wall(f,-w/2,0,w/2,0,lo,he,wm,wc);wall(f,w/2,0,w/2,-d,lo,he,wm,wc);bk='brick' if r.random()<.35 else wm;wall(f,w/2,-d,-w/2,-d,lo,he,bk,(1,1,1) if bk=='brick' else wc);wall(f,-w/2,-d,-w/2,0,lo,he,wm,wc)
    rs=d*.27;gable(f,-w/2,w/2,-d,0,he,rs,'slate',tint((1,1,1),r.uniform(.85,1.1)),wm,wc,ov=.22,ends=ends,fc=r.choice([(.9,.9,.88),(.12,.12,.13),(.3,.2,.14)]))
    chim(f,w/2-.32,-d/2,he+rs,'stone' if r.random()<.6 else 'brick',(1,1,1))
    boxx(f,-w/2+.02,w/2-.02,-.02,.035,he-.32,he-.1,'concrete',(.8,.74,.62),'detail',False)
    ww=1.12;W='win_sash' if r.random()<.45 else 'win_upvc';wl=L[W]
    nwin=2 if w>4.6 else 1
    if wide:nwin=5
    for k in range(1,fl):
        yb=(3.0 if shop is None else 3.35)+.75+(k-1)*2.75
        for i in range(nwin):dec(f,(i-(nwin-1)/2)*(w/(nwin+.25)),yb,ww,1.6,0,wl)
        dec(f,-w/4,yb,ww,1.4,-d,wl,side='b');dec(f,w/4,yb,.8,1.1,-d,wl,side='b')
    if shop is None:
        dc=r.choice(DOORS);sd=r.choice((-1,1));dec(f,sd*w*.28,.02,1.0,2.35,0,L['door'],dc,em=0.);boxx(f,sd*w*.28-.62,sd*w*.28+.62,-.02,.06,2.38,2.6,'concrete',(.8,.74,.62),'detail',False)
        boxx(f,sd*w*.28-.55,sd*w*.28+.55,0,.3,-.4,.02,'concrete',(.8,.76,.68),'detail',False)
        if w>4.2:dec(f,-sd*w*.2,.8,1.5,1.55,0,wl)
        dec(f,0,.8,1.4,1.3,-d,wl,side='b');dec(f,w*.33,.0,.9,2.1,-d,L['door'],(.8,.8,.78),side='b',em=0.)
    else:
        ps=r.choice([(.10,.22,.18),(.12,.16,.3),(.36,.08,.1),(.14,.14,.15),(.75,.74,.7),(.28,.2,.12)])
        if shop==20:ps=(.42,.05,.07)
        k=2 if wide else 1
        for i in range(k):dec(f,(i-(k-1)/2)*(w-.3)/k,-.1,(w-.35)/k,2.75,.0,L['shop0' if (seed+i)%2 else 'shop1'],ps,em=.9)
        s0=shop//8;s1=shop%8;sw=min(w-.3,8.);boxx(f,-w/2+.12,w/2-.12,0,.12,2.68,3.36,'plain',tint(ps,.8),'detail',False)
        dec(f,0,2.7,sw,sw/8 if sw/8<.64 else .64,.12,L[f'sign{s0}'],uv=(0,s1/8+.004,1,(s1+1)/8-.004),em=.95)
        if r.random()<.45 or shop==20: # awning
            q=[f.P(-w/2+.2,2.25,1.25),f.P(w/2-.2,2.25,1.25),f.P(w/2-.2,2.66,.13),f.P(-w/2+.2,2.66,.13)];
            for i in range(int(w/.4)):
                a0=-w/2+.2+i*.4;a1=min(a0+.4,w/2-.2);cc=ps if i%2 else (.92,.9,.86);quad('detail',key,f.P(a0,2.25,1.25),f.P(a1,2.25,1.25),f.P(a1,2.66,.13),f.P(a0,2.66,.13),[(0,0),(1,0),(1,1),(0,1)],L['plain'],cc);quad('detail',key,f.P(a1,2.24,1.25),f.P(a0,2.24,1.25),f.P(a0,2.65,.13),f.P(a1,2.65,.13),[(0,0),(1,0),(1,1),(0,1)],L['plain'],tint(cc,.6))
        SHOPF.append((f,w,seed))
        props['signs'].append([SH[shop],round(float(f.P(0,0,1.5)[0]),1),round(y,1),round(float(f.P(0,0,1.5)[2]),1)])
def drape(f,a0,a1,b0,b1,mat,col=(1,1,1),up=.03,seg=2.):
    k=max(1,int(abs(b1-b0)/seg));s=SC[mat]
    for i in range(k):
        q0=b0+(b1-b0)*i/k;q1=b0+(b1-b0)*(i+1)/k;P4=[f.P(a0,0,q1),f.P(a1,0,q1),f.P(a1,0,q0),f.P(a0,0,q0)];hh=hs([p[0] for p in P4],[p[2] for p in P4])
        P4=[(p[0],float(h)+up,p[2]) for p,h in zip(P4,hh)];quad('ground2',f.k,*P4,[(a0/s,-q1/s),(a1/s,-q1/s),(a1/s,-q0/s),(a0/s,-q0/s)],L[mat],col)
def fence(p0,p1,hgt,mat,col=(1,1,1),t=.12,surf='shell',coll=True):
    l=math.dist(p0,p1)
    if l<.6:return
    k=max(1,round(l/4));dx,dz=(p1[0]-p0[0])/l,(p1[1]-p0[1])/l;nx,nz=-dz*t/2,dx*t/2;s=SC[mat]
    xs=[p0[0]+(p1[0]-p0[0])*i/k for i in range(k+1)];zs=[p0[1]+(p1[1]-p0[1])*i/k for i in range(k+1)];hh=hs(xs,zs);key=ck((p0[0]+p1[0])/2,(p0[1]+p1[1])/2)
    for i in range(k):
        a,b_=(xs[i],zs[i],float(hh[i])),(xs[i+1],zs[i+1],float(hh[i+1]));u0,u1=i*l/k/s,(i+1)*l/k/s
        lo=lambda q,sg,h_:(q[0]+nx*sg,q[2]+h_,q[1]+nz*sg)
        A=lo(a,1,-.4);B=lo(b_,1,-.4);C_=lo(b_,1,hgt);D_=lo(a,1,hgt);uv=[(u0,.4/s),(u1,.4/s),(u1,-hgt/s),(u0,-hgt/s)];dk=tint(col,.7)
        quad(surf,key,A,B,C_,D_,uv,L[mat],col,cb=dk,coll=coll);A2,B2,C2,D2=lo(b_,-1,-.4),lo(a,-1,-.4),lo(a,-1,hgt),lo(b_,-1,hgt);quad(surf,key,A2,B2,C2,D2,uv,L[mat],col,cb=dk,coll=coll)
        quad(surf,key,D_,C_,D2,C2,[(0,0),(l/k/s,0),(l/k/s,t/s),(0,t/s)],L[mat],tint(col,1.1))
        if i==0:quad(surf,key,B2,A,D_,C2,[(0,0),(t/s,0),(t/s,-hgt/s),(0,-hgt/s)],L[mat],col)
        if i==k-1:quad(surf,key,B,A2,D2,C_,[(0,0),(t/s,0),(t/s,-hgt/s),(0,-hgt/s)],L[mat],col)
def semi(x,z,nx,nz,style,seed,setb,plot,w=None,d=None,across=False,joined=False,pal=None,drv=True,mat=None):
    SURR[0]=0
    r=random.Random(seed);key=ck(x,z);w=w or {'semi':6.6,'det':9.2,'bung':10.5,'new':8.2}[style];d=d or {'semi':8,'det':8.4,'bung':8.8,'new':8.6}[style]
    pts=[(x+nz*a+nx*b,z-nx*a+nz*b) for a in(-w/2,w/2) for b in(0,-d)];hh=hs([p[0] for p in pts],[p[1] for p in pts]);y=float(hh.mean()*.4+hh.max()*.6)+.1;lo=float(hh.min())-y-.8
    f=F(x,z,nx,nz,y,key);fl=1 if style=='bung' else 2;he=2.55+2.6*(fl-1);srnd=random.Random(seed//50 if pal is None else pal)  # estates share a palette
    if style=='new':wm=srnd.choice(['brick','stone','brick']);wc=srnd.choice([(1,1,1),(1.08,1.0,.92),(.9,.86,.84)])
    else:wm=srnd.choice(['brick','render','brick','stone']);wc=(1,1,1) if wm!='render' else r.choice([(1,1,1),(.95,.92,.84),(.88,.9,.92)])
    if mat:wm=mat;wc=r.choice(STONES) if mat=='stone' else (1,1,1)
    rm,rc=srnd.choice([('tile',(1,1,1)),('tile',(.62,.66,.72)),('slate',(1,1,1)),('tile',(.8,.62,.55))]);upper='render' if (wm=='brick' and srnd.random()<.45 and fl==2) else wm
    for a in[(-w/2,0,w/2,0),(w/2,0,w/2,-d),(w/2,-d,-w/2,-d),(-w/2,-d,-w/2,0)]:
        if upper!=wm:wall(f,*a,lo,2.6,wm,wc);wall(f,*a,2.6,he,upper,(1,1,1),ao=False)
        else:wall(f,*a,lo,he,wm,wc)
    rise=min(3.4,(w if across else d)*.29)
    if across:   # gable end to the street
        g=F(*f.P(0,0,-d/2)[::2],f.r[0],f.r[1],y,key);gable(g,-d/2,d/2,-w/2,w/2,he,rise,rm,rc,upper,wc if upper==wm else (1,1,1))
    elif not joined and style=='semi' and srnd.random()<.5 or (style=='bung' and srnd.random()<.6):hip(f,-w/2,w/2,-d,0,he,rise+.2,rm,rc)
    else:gable(f,-w/2,w/2,-d,0,he,rise,rm,rc,upper,wc if upper==wm else (1,1,1))
    if (r.random()<.7 or style!='new') and style!='shed':chim(f,(w/2-.5 if not across else 0.),-d/2,he+rise-.4,'brick',(1,1,1),hh=1.1)
    if style=='new' and not across and not joined and w>7 and r.random()<.6: # projecting gable
        gx=r.choice((-1,1))*w*.22;gw=w*.46;ff=F(*f.P(gx,0,0)[::2],nx,nz,y,key)
        # rotate: gable end faces street
        g=F(*f.P(gx,0,-1.2)[::2],f.r[0],f.r[1],y,key)  # local: a along -n? 
        wall(f,gx-gw/2,.7,gx+gw/2,.7,lo,he,wm,wc);wall(f,gx+gw/2,.7,gx+gw/2,0,lo,he,wm,wc);wall(f,gx-gw/2,0,gx-gw/2,.7,lo,he,wm,wc)
        rs2=1.7;s=SC[wm];tri('shell',key,[f.P(gx-gw/2,he,.7),f.P(gx+gw/2,he,.7),f.P(gx,he+rs2,.7)],[(0,-he/s),(gw/s,-he/s),(gw/2/s,-(he+rs2)/s)],L[wm],wc)
        l=math.hypot(gw/2+.3,rs2);dz=rs2*.3/(gw/2)
        rq(f,f.P(gx+gw/2+.3,he-dz+.12,1.0),f.P(gx+gw/2+.3,he-dz+.12,-3.2),f.P(gx,he+rs2+.12,-3.2),f.P(gx,he+rs2+.12,1.0),rm,rc,4.2,l);rq(f,f.P(gx-gw/2-.3,he-dz+.12,-3.2),f.P(gx-gw/2-.3,he-dz+.12,1.0),f.P(gx,he+rs2+.12,1.0),f.P(gx,he+rs2+.12,-3.2),rm,rc,4.2,l)
        for sg in(-1,1):
            q=[f.P(gx+sg*(gw/2+.3),he-dz-.08,1.01),f.P(gx,he+rs2-.08,1.01),f.P(gx,he+rs2+.13,1.01),f.P(gx+sg*(gw/2+.3),he-dz+.13,1.01)]
            if sg>0:q=[q[1],q[0],q[3],q[2]]
            quad('shell',key,*q,[(0,0),(1,0),(1,1),(0,1)],L['plain'],(.93,.93,.92))
        fb=.7;fx=gx
    else:fb=0;fx=None
    wl=L['win_upvc'];dc=r.choice(DOORS);gar=drv and w>8 and (style in('det','new') or (style=='bung' and r.random()<.5))
    if style=='semi':
        dec(f,-w*.18,.65,2.4,1.55,0,L['win_wide']);dec(f,w*.33,.02,1.,2.15,0,L['door'],dc,em=0.);dec(f,-w*.18,3.3,2.1,1.35,0,wl);dec(f,w*.3,3.3,1.1,1.2,0,wl)
        q=boxx(f,w*.33-.8,w*.33+.8,0,.8,2.25,2.4,'plain',(.9,.9,.88),'detail',False)
        if srnd.random()<.6: # bay window
            boxx(f,-w*.18-1.3,-w*.18+1.3,0,.6,lo,.7,wm,wc,'detail',False);boxx(f,-w*.18-1.3,-w*.18+1.3,0,.6,.7,2.25,'plain',(.93,.93,.92),'detail',False);dec(f,-w*.18,.72,2.5,1.5,.6,L['win_wide']);boxx(f,-w*.18-1.4,-w*.18+1.4,0,.7,2.25,2.42,'tile',(1,1,1),'detail',False)
    else:
        g=-1 if r.random()<.5 else 1;gx=g*w*.27
        dec(f,gx,-.02,2.4,2.15,fb if fx is not None and abs(gx-fx)<1.5 else 0,L['garage'],r.choice([(.9,.9,.88),(.25,.27,.3),(.3,.2,.14)]),em=0.) if gar else dec(f,gx,.7,1.9,1.4,0,wl)
        dec(f,0 if fx is None else -fx*.12,.02,1.,2.15,0,L['door'],dc,em=0.);dec(f,-g*w*.29,.65,2.,1.5,fb if fx is not None and (-g*w*.29)*fx>0 else 0,L['win_wide'])
        if fl==2:
            for a in(-w*.27,w*.27):dec(f,a,3.3,1.5,1.3,fb if fx is not None and a*fx>0 else 0,wl)
            dec(f,0,3.4,.8,1.1,0,wl)
        else:pass
    for a in(-w*.25,w*.25):
        dec(f,a,.7,1.7,1.35,-d,L['win_wide'],side='b')
        if fl==2:dec(f,a,3.3,1.4,1.25,-d,wl,side='b')
    dec(f,-d*.5,3.3 if fl==2 else .9,.8,1.,w/2,wl,side='r')
    # garden
    dx=((gx if style!='semi' else w*.5+.9) if setb>4 else None) if drv else None
    if dx is not None:
        dw=1.45;drape(f,dx-dw,dx+dw,0,setb+.1,'blockpave' if r.random()<.55 else 'asphalt',tint((1,1,1),r.uniform(.8,1.1)))
        if r.random()<.55 and setb>5.2:
            p=f.P(dx,0,setb*.5);props['park'].append([round(p[0],2),round(p[2],2),round(math.atan2(nx,nz)+(math.pi if r.random()<.5 else 0),3)])
    t=srnd.random();a0,a1=-plot/2,plot/2
    bm,bh,bt=('hedge',1.15,.55) if t<.35 else(('stone',.75,.3) if t<.6 else(('brick',.7,.24) if t<.85 else (None,0,0)))
    G=lambda a,b_:(f.P(a,0,b_)[0],f.P(a,0,b_)[2])
    if style=='new' and r.random()<.6:bm=None
    if bm and setb>2:
        if dx is None:fence(G(a0,setb-.3),G(-.6,setb-.3),bh,bm,t=bt);fence(G(.6,setb-.3),G(a1,setb-.3),bh,bm,t=bt)
        else:
            if dx-1.6>a0:fence(G(a0,setb-.3),G(dx-1.6,setb-.3),bh,bm,t=bt)
            if dx+1.6<a1:fence(G(dx+1.6,setb-.3),G(a1,setb-.3),bh,bm,t=bt)
    if r.random()<.3 and setb>4:
        p=G(-(dx or 0)*.8 or 2,setb*.55);props['trees'].append([round(p[0],1),round(p[1],1),round(r.uniform(.35,.6),2),r.randint(0,2)])
    q0,q1=G(-plot/2,-d),G(-plot/2,-d-9);q2=G(plot/2,-d-9)
    if plot>0 and not corr.intersects(LineString([q0,q1,q2]).buffer(1.)) and not RB.intersects(LineString([q0,q1,q2]).buffer(.5)):
        fence(q0,q1,1.7,'timber',t=.06);fence(q1,q2,1.7,'timber',t=.06)
        if r.random()<.35:p=G(r.uniform(-3,3),-d-7);props['trees'].append([round(p[0],1),round(p[1],1),round(r.uniform(.45,.9),2),r.randint(0,2)])
# ---------------- real buildings from the survey
church={'paul':w2(1408,1305),'wilf':w2(838,1246),'law':w2(1334,2064)}
SH_,SW_=3600,3840;rmask=np.zeros((SH_,SW_),np.uint8)
def rast(img,g,v):
    for p in getattr(g,'geoms',[g]):
        if p.geom_type!='Polygon' or p.is_empty:continue
        t=lambda q:np.stack(SV.w2s(*np.array(q.coords).T),1).round().astype(np.int32)
        cv2.fillPoly(img,[t(p.exterior)]+[t(q) for q in p.interiors],v)
rast(rmask,corr,1);bm=SV.footprints(rmask);osm=np.zeros_like(bm)
for p in polys(lab==ks.index('bld'),35,1.5):rast(osm,p,1)
n_,lb_=cv2.connectedComponents(osm)
for q in range(1,n_):          # newer estates that only the street map has
    m_=lb_==q
    if (bm[m_]>0).mean()<.12:bm[m_]=1
n_,lb_,st_,_=cv2.connectedComponentsWithStats(bm,connectivity=4);RECT=[];ODD=[]
for q in range(1,n_):
    x_,y_,w_,h_,a_=st_[q]
    if a_*SV.S**2<9:continue
    c_=(lb_[y_:y_+h_,x_:x_+w_]==q).astype(np.uint8);cx_,cz_=SV.s2w(x_+w_/2,y_+h_/2)
    if any(math.dist((cx_,cz_),c)<24 for c in church.values()):continue
    A_=a_*SV.S**2;rs_=SV.decomp(cv2.copyMakeBorder(c_,2,2,2,2,cv2.BORDER_CONSTANT),(x_-2,y_-2));cov=sum(t[4]*t[5] for t in rs_)
    zn_=zone(float(cx_),float(cz_))
    if (A_>420 and max(t[5] for t in rs_)>13) or (zn_ in('ind','sch') and A_>150):
        cs_,_h=cv2.findContours(cv2.copyMakeBorder(c_,2,2,2,2,cv2.BORDER_CONSTANT),cv2.RETR_EXTERNAL,cv2.CHAIN_APPROX_NONE);g_=cv2.approxPolyDP(max(cs_,key=cv2.contourArea),2.,True)[:,0]
        u_,v_=SV.s2w(g_[:,0]+x_-2+.5,g_[:,1]+y_-2+.5);p=Polygon(list(zip(u_,v_))).buffer(.35,join_style=2).buffer(0) if len(g_)>2 else Polygon();p=p.difference(corr.buffer(.4));p=max(getattr(p,'geoms',[p]),key=lambda g:g.area) if not p.is_empty else p
        if p.area>120:ODD.append((p,zn_,rs_ if len(rs_)==1 else None));continue
    RECT+=[(t,q,len(rs_)) for t in rs_]
RP=lambda t:Polygon([(t[0]+t[2]*a*t[4]/2-t[3]*b*t[5]/2,t[1]+t[3]*a*t[4]/2+t[2]*b*t[5]/2) for a,b in((-1,-1),(1,-1),(1,1),(-1,1))])
RB=unary_union([RP(t).buffer(-.2) for t,_,_ in RECT if t[5]>1]+[p for p,_,_ in ODD]);shapely.prepare(RB)
print('real buildings',len(RECT),'large',len(ODD))
def rectof(p):
    q=np.array(p.minimum_rotated_rectangle.exterior.coords)[:4];a,b_=q[1]-q[0],q[2]-q[1];return q.mean(0),a,b_
nr=lambda x,z:min(((l.distance(Point(x,z)),i) for i,l in enumerate(lines)))
def bigb(p,zn):
    p=p.simplify(1.2);p=shapely.geometry.polygon.orient(p,1.);c=p.representative_point();cx,cz=c.x,c.y;key=ck(cx,cz)
    co=np.array(p.exterior.coords)[:-1];hh=hs(co[:,0],co[:,1]);y=float(hh.max())+.15;lo=float(hh.min())-y-.8;A=p.area
    if zn=='ind':he=7.5 if A>800 else 5.2;wm,wc=('cladding',random.choice([(1,1,1),(.5,.62,.72),(.55,.66,.55),(.8,.78,.72)])) if random.random()<.65 else ('stone',(1,1,1));wn='win_ind'
    elif zn=='sch':he=4.2 if A>900 else 3.6;wm,wc='brick',(1,1,1);wn='win_wide'
    else:he=5.2 if A>500 else 6.2;wm,wc='stone',(1,1,1);wn='win_sash' if A<500 else 'win_ind'
    if abs(cx-w2(895,1370+360)[0])<60 and abs(cz-w2(0,1740)[1])<70:he,wm,wc,wn=11,'stone',(.95,.93,.9),'win_ind'   # Stonebridge Mill
    n_=len(co)
    for i in range(n_):   # exterior ring CCW in (x,z) => outward = (dz,-dx)
        a,b_=co[i],co[(i+1)%n_];l=np.linalg.norm(b_-a)
        if l<.3:continue
        d=(b_-a)/l;out=(d[1],-d[0]);m=(a+b_)/2;f=F(m[0],m[1],out[0],out[1],y,key)
        wall(f,-l/2,0,l/2,0,lo,he+.6,wm,wc);quad('shell',key,f.P(l/2,he-.1,-.25),f.P(-l/2,he-.1,-.25),f.P(-l/2,he+.6,-.25),f.P(l/2,he+.6,-.25),[(0,0),(l,0),(l,1),(0,1)],L['concrete'],(.6,.6,.6));quad('shell',key,f.P(-l/2,he+.6,.03),f.P(l/2,he+.6,.03),f.P(l/2,he+.6,-.28),f.P(-l/2,he+.6,-.28),[(0,0),(l/3,0),(l/3,.1),(0,.1)],L['concrete'],(.9,.88,.84))
        k=int(l/4.6);rl=random.randrange(max(k,1)) if zn=='ind' and k>2 else -1
        for q in range(k):
            a_=(q-(k-1)/2)*l/k
            if q==rl:dec(f,a_,0,3.6,4.,0,L['shutter'],random.choice([(.3,.4,.5),(.7,.7,.7),(.5,.2,.15)]),em=0.);continue
            for lv in range(int(he//3.4)):
                if zn=='ind' and he<9 and lv==0:continue
                dec(f,a_,1.+lv*3.3,2.6,1.7,0,L[wn])
    T=TR.triangulate(dict(vertices=co,segments=[[i,(i+1)%n_] for i in range(n_)]),'p');V=T['vertices']
    for t in T['triangles']:
        q=[(V[i][0],y+he,V[i][1]) for i in t]
        if np.cross(np.subtract(q[1],q[0]),np.subtract(q[2],q[0]))[1]<0:q=[q[0],q[2],q[1]]
        tri('shell',key,q,[(v[0]/4,v[2]/4) for v in q],L['cladding'] if zn=='ind' else L['concrete'],(.62,.64,.66));COLT[key]+=q
    f=F(cx,cz,1,0,y+he,key)
    for _ in range(int(min(7,A/300))):
        a,b_=random.uniform(-9,9),random.uniform(-9,9)
        if p.buffer(-3).contains(Point(*f.P(a,0,b_)[::2])):boxx(f,a-1.2,a+1.2,b_-.9,b_+.9,0,1.3,'cladding',(.8,.8,.8),'detail',False)
def shedroof(p,t):   # big single-span works and barns: shallow pitched roof
    x,z,ux,uz,l,w=t;k=max(1,round(w/22));y=float(hs(*zip(*[(q[0],q[1]) for q in p.exterior.coords[:-1]])).max())+.15;lo=float(hs(*zip(*[(q[0],q[1]) for q in p.exterior.coords[:-1]])).min())-y-.8
    he=6.4 if l*w>700 else 4.6;f=F(x,z,-uz,ux,y,ck(x,z));wm,wc=random.choice([('cladding',(1,1,1)),('cladding',(.5,.62,.72)),('cladding',(.55,.66,.55)),('stone',(1,1,1)),('brick',(1,1,1))]);n0=w/k
    for a in[(-l/2,w/2,l/2,w/2),(l/2,w/2,l/2,-w/2),(l/2,-w/2,-l/2,-w/2),(-l/2,-w/2,-l/2,w/2)]:
        wall(f,*a,lo,2.4,'brick' if wm=='cladding' else wm,(.9,.85,.8) if wm=='cladding' else wc);wall(f,*a,2.4,he,wm,wc,ao=False)
    for q in range(k):gable(f,-l/2,l/2,-w/2+q*n0,-w/2+(q+1)*n0,he,n0*.15,'cladding',(.62,.66,.68),wm,wc,ov=.15)
    for sd,b in(('f',w/2),('b',-w/2)):
        m=int(l/7)
        for q in range(m):
            a=(q-(m-1)/2)*l/m
            if (q+len(props['signs']))%4==1:dec(f,a,0,3.8,4.0,b,L['shutter'],random.choice([(.3,.4,.5),(.7,.7,.7),(.5,.2,.15)]),side=sd,em=0.)
            elif he>5:dec(f,a,3.6,3.0,1.5,b,L['win_ind'],side=sd)
for p,zn,rs_ in ODD:
    if rs_ and rs_[0][4]*rs_[0][5]>140 and zn in('ind','field','grass') and not corr.intersects(RP(rs_[0]).buffer(-.6)):shedroof(p,rs_[0])
    else:bigb(p,zn)
    placed.append(p.buffer(.6))
for k_,c in church.items():placed.append(Point(*c).buffer(24))
# ---------------- churches
def church_(c,ang,Ln,Wd,tw,th,name,spire=0,tb=1):
    nx,nz=math.sin(ang),math.cos(ang);y=float(hs(*c)[0])+.4;f=F(c[0],c[1],nx,nz,y,ck(*c));he=6.4
    # nave: long axis = a
    boxx(f,-Ln/2,Ln/2,-Wd/2,Wd/2,-2.5,he,'stone',(.95,.93,.9),ao=True);gable(f,-Ln/2,Ln/2,-Wd/2,Wd/2,he,Wd*.52,'slate',(1,1,1),'stone',(.95,.93,.9),ov=.35)
    for sd in(1,-1): # aisles
        b0,b1=(Wd/2,Wd/2+3.4) if sd>0 else(-Wd/2-3.4,-Wd/2);boxx(f,-Ln/2+3,Ln/2-3,b0,b1,-2.5,3.3,'stone',(.95,.93,.9),ao=True,top='slate')
        for i in range(5):
            a=(i-2)*(Ln-8)/5;dec(f,a,1.,1.7,2.,b1 if sd>0 else b0,L['win_gothic'],side='f' if sd>0 else 'b');dec(f,a,4.1,1.4,1.9,sd*Wd/2,L['win_gothic'],side='f' if sd>0 else 'b')
            boxx(f,a+(Ln-8)/10-.35,a+(Ln-8)/10+.35,b1 if sd>0 else b0-.7,b1+.7 if sd>0 else b0,-2.5,2.6,'stone',(.9,.88,.85))
    dec(f,0,2.2,3.6,5.2,Ln/2,L['win_gothic'],side='r')
    ta=-Ln/2-tw/2+.4
    bt=-tw/2 if tb else -Wd/2-1;boxx(f,ta-tw/2,ta+tw/2,bt,bt+tw,-2.5,th,'stone',(.92,.9,.86),ao=True,top='concrete')
    for q in(6.5,12.,th-.9):boxx(f,ta-tw/2-.14,ta+tw/2+.14,bt-.14,bt+tw+.14,q,q+.3,'concrete',(.72,.67,.56),'detail',False)
    for sd,b_ in(('f',bt+tw),('b',bt)):dec(f,ta,th-5.2,2.,3.3,b_,L['win_gothic'],side=sd)
    dec(f,bt+tw/2,th-5.2,2.,3.3,ta-tw/2,L['win_gothic'],side='l');dec(f,bt+tw/2,0,2.,3.2,ta-tw/2,L['door'],(.3,.16,.08),side='l',em=0.)
    for i in range(5): # battlements
        o=-tw/2+.3+i*(tw-.6)/4
        for a,b_ in((ta+o,bt+.2),(ta+o,bt+tw-.2),(ta-tw/2+.2,bt+tw/2+o),(ta+tw/2-.2,bt+tw/2+o)):boxx(f,a-.38,a+.38,b_-.22,b_+.22,th,th+.95,'stone',(.88,.86,.82),coll=False)
    for a in(-1,1):
        for b_ in(-1,1):boxx(f,ta+a*(tw/2-.2)-.3,ta+a*(tw/2-.2)+.3,bt+tw/2+b_*(tw/2-.2)-.3,bt+tw/2+b_*(tw/2-.2)+.3,th,th+2.2,'stone',(.88,.86,.82),coll=False)
    if spire:
        ap=f.P(ta,th+spire,bt+tw/2);cs=[f.P(ta-tw/2+.4,th,bt+tw-.4),f.P(ta+tw/2-.4,th,bt+tw-.4),f.P(ta+tw/2-.4,th,bt+.4),f.P(ta-tw/2+.4,th,bt+.4)]
        for i in range(4):tri('shell',f.k,[cs[i],cs[(i+1)%4],ap],[(0,0),(2,0),(1,-6)],L['slate'],(.9,.9,.95))
    # clock
    for sd,b_ in(('f',bt+tw),('b',bt)):dec(f,ta,th-7.6,1.5,1.5,b_,L['plain'],(.08,.09,.12),side=sd,em=0.);dec(f,ta,th-7.0,.08,.55,b_+(.02 if sd=='f' else -.02),L['plain'],(.9,.75,.3),side=sd,em=0.)
church_(church['paul'],math.radians(-52),27,9.5,6.2,21,'St Paul');church_(church['wilf'],0,25,10,5,11,'St Wilfrid',spire=7);church_(church['law'],math.radians(12),19,9,5,14,'St Lawrence')
# ---------------- houses along streets
stone_st={'Berry Lane','Derby Road','Market Place','Stonebridge Terrace','Humber Street','Severn Street','Mersey Street','Warwick Street','Fleet Street','Neville Street','Regent Street','Victoria Street','Lee Street','Trent Street','Chatburn Road','Little Lane','Fell Brow','Church Street','Irwell Street','Brewery Street','Chapel Street','Kestor Lane','Barclay Road','Towneley Road','Ashton Street','Blackpool Road','Dixon Road','Chapel Brow','Doctors Row','Southern Close','Lodge View'}
bung={'Willows Park Lane','Thornfield Avenue','Crumpax Avenue','Poplar Drive','Birchfield Drive','Redwood Drive','Highfield Drive','Risedale Drive','Hoghton Road','Lune Street','Mill Court','Jeffrey Avenue','Hesketh Road'}
newb={'Primrose Road','Snowdrop Reach','Ivy Parade','Bramall Way','Carnation Drive','Tulip Street','Cortusa Drive','Fuchsia Way','Camellia Street','Foxglove Drive','Bluebell Crescent','Teasel Grove','Oystercatcher Lane','Bainbridge Road','Birch Field Street','Hollin Hall Drive','Tan Yard Court','Topping Rise','School Close','Broomfield Road','Stone Cross Way','Chapel Rise','Tootle Drive','Ivy Farm Close','Radcliffe Farm Close','Mosses Farm Road','Sapling Drive','Hall Barn Drive','Acreage Close','Keepers Chase','Croft Way','Pasture Grove','The Ridings','Water Meadows'}
corrT=corr;water=unary_union(Z['water']);nogo=unary_union([water]+[p for k_ in('wood','pitch','cem') for p in Z[k_]]+[carpk])
okz={'res','ret','com','ind','field2'}
shapely.prepare(corrT);shapely.prepare(nogo)
def free(p,tol=.12):
    q=p.buffer(-tol)
    if corrT.intersects(q) or nogo.intersects(q):return False
    return not any(b.intersects(q) for b in near(q))
grid=defaultdict(list)
def addp(p):
    x0,y0,x1,y1=p.bounds
    for i in range(int(x0//40),int(x1//40)+1):
        for j in range(int(y0//40),int(y1//40)+1):grid[i,j].append(p)
def near(p):
    x0,y0,x1,y1=p.bounds;o=[]
    for i in range(int(x0//40),int(x1//40)+1):
        for j in range(int(y0//40),int(y1//40)+1):o+=grid[i,j]
    return o
for p in placed:addp(p)
pool=[i for i in range(32) if i not in(20,24,25,26,27)];random.shuffle(pool);pi=0;cnt=defaultdict(int)
andT=w2(893,1140);andDone=False
special={24:w2(930,1100),25:w2(838,1665)}
ordr=sorted(range(len(E)),key=lambda i:(E[i]['n'] not in('Berry Lane','Derby Road','Market Place'),E[i]['n'] not in stone_st,E[i]['c']=='V',i))
def rect(x,z,nx,nz,w,d,fr=0.):
    r=(nz,-nx);return Polygon([(x+r[0]*a+nx*b_,z+r[1]*a+nz*b_) for a,b_ in((-w/2,fr),(w/2,fr),(w/2,-d),(-w/2,-d))])
def at(l,s):
    p=l.interpolate(s);q0=l.interpolate(max(0,s-2.5));q1=l.interpolate(min(l.length,s+2.5));d=np.array([q1.x-q0.x,q1.y-q0.y]);d/=np.linalg.norm(d)+1e-9;return p,d
LT=STRtree(lines);TERR={'Berry Lane','Market Place','Derby Road','Stonebridge Terrace','Humber Street','Severn Street','Lee Street','Trent Street','Little Lane','Mersey Street'}
shrun=[];real=0;edgeb=defaultdict(float)
def frontof(t):
    x,z,ux,uz,l,w=t;best=None
    for i_ in LT.query(Point(x,z).buffer(45)):
        if E[i_]['c']=='V' and best and best[0]<30:continue
        g=lines[i_];q=g.interpolate(g.project(Point(x,z)));d=math.hypot(q.x-x,q.y-z)+(12 if E[i_]['c']=='V' else 0)
        if best is None or d<best[0]:best=(d,i_,q.x-x,q.y-z)
    return best
jobs=[]
for t,comp,nr_ in RECT:
    b=frontof(t);x,z,ux,uz,l,w=t;jobs.append((t,comp,nr_,b))
for t,comp,nr_,b in jobs:
    x,z,ux,uz,l,w=t;A_=l*w;zn=zone(x,z)
    if w<1.5:continue
    if zn=='camp' and A_<75: # static caravans exactly where they stand
        if corr.intersects(Point(x,z).buffer(2)):continue
        y=float(hs([x],[z])[0])+.5;f=F(x-uz*2,z+ux*2,-uz,ux,y,ck(x,z));c=random.choice([(.9,.88,.8),(.7,.78,.7),(.85,.85,.85)]);h_=max(4.,min(6.,l/2));boxx(f,-h_,h_,-3.9,0,-1.5,2.4,'plain',c);gable(f,-h_,h_,-3.9,0,2.4,.6,'cladding',(.6,.6,.62),'plain',c,ov=.1);dec(f,-3,.8,2.4,1.2,0,L['win_wide']);dec(f,.4,0,.9,2,0,L['door'],(.9,.9,.9),em=0.);dec(f,3,.9,1.5,1,0,L['win_upvc']);addp(RP(t));cnt['caravan']+=1;continue
    nm=E[b[1]]['n'] if b else '';hw=E[b[1]]['w']/2+2 if b else 0
    v=np.array([b[2],b[3]]) if b else np.array([-uz,ux]);v=v/(np.linalg.norm(v)+1e-9)
    st='t' if nm in stone_st and (b is None or b[0]<38) else('bung' if nm in bung else('new' if nm in newb else 'semi'))
    if st=='semi' and l>17 and w<13 and b and E[b[1]]['c'] in'AS' and nm not in('Calfcote Lane','Little Lane'):st='t'
    lng,d1_,d2_=SV.ridge_long(x,z,ux,uz,l,w)
    na=np.array([-uz,ux]);na=na if na@v>0 else -na;nb=np.array([ux,uz]);nb=nb if nb@v>0 else -nb
    if l>12.5 or (na@v)>(nb@v)-.12:N_,W_,D_,acr=na,l,w,not lng
    else:N_,W_,D_,acr=nb,w,l,lng
    if l>13 or (nm in('Berry Lane','Market Place') and b[0]<30):acr=False
    if st=='t' and nm in TERR and l<13 and D_>W_*1.05 and nr_==1:acr=False
    c0=np.array([x,z]);fr=c0+N_*D_/2
    # fronts sit under the wide road symbol on the source map: bring terrace fronts out to the pavement, trim anything that overlaps it
    if A_>24:
        ln=LineString([tuple(c0),tuple(c0+N_*(D_/2+7))]);hit=ln.intersection(corr);dd=hit.distance(Point(*c0)) if not hit.is_empty else None
        if dd is not None:
            gap=dd-D_/2
            tgt=.2 if nm in TERR else 1.6
            if gap<tgt:mv=gap-tgt
            elif st=='t' and gap<(3.4 if nm in TERR else 2.4) and nr_<4:mv=gap-tgt
            else:mv=0.
            if D_+mv<4.5:
                if D_+mv<1.5 or A_<60:continue
                c0=c0-N_*(4.6-D_-mv);D_=4.6
                fr=c0+N_*D_/2;fr=c0+N_*(D_/2+0.)
            else:fr=c0+N_*(D_/2+mv);D_+=mv
    r_=(N_[1],-N_[0]);sq=lambda a,b_:(fr[0]+r_[0]*a+N_[0]*b_,fr[1]+r_[1]*a+N_[1]*b_);PL=Polygon([sq(-W_/2,0),sq(W_/2,0),sq(W_/2,-D_),sq(-W_/2,-D_)])
    if corr.intersects(PL.buffer(-.5)):
        while W_>5 and corr.intersects(Polygon([sq(-W_/2,0),sq(W_/2,0),sq(W_/2,-D_),sq(-W_/2,-D_)]).buffer(-.5)):W_-=1.
        PL=Polygon([sq(-W_/2,0),sq(W_/2,0),sq(W_/2,-D_),sq(-W_/2,-D_)])
        if corr.intersects(PL.buffer(-.5)):cnt['skip']+=1;continue
    setb=fr_d=max(0.,Point(*fr).distance(corr));pal=sum(map(ord,nm))*7+int(x//160)*3+int(z//160);seed=int(abs(x*13+z*7))
    if b and E[b[1]]['c']!='V' and setb<30:edgeb[b[1]]+=W_
    addp(PL.buffer(-.08));real+=1
    if A_<36 or min(W_,D_)<3.4:   # garages, sheds, outbuildings
        y=float(hs(*np.array(PL.exterior.coords)[:4].T).max())+.05;lo=float(hs(*np.array(PL.exterior.coords)[:4].T).min())-y-.5;f=F(fr[0],fr[1],N_[0],N_[1],y,ck(*fr));wm='stone' if st=='t' and seed%3 else ('brick' if seed%4 else 'timber');q_=(-W_/2,W_/2,-D_,0)
        for a in[(q_[0],0,q_[1],0),(q_[1],0,q_[1],-D_),(q_[1],-D_,q_[0],-D_),(q_[0],-D_,q_[0],0)]:wall(f,*a,lo,2.35,wm,(1,1,1),ao=False)
        if W_>=D_:gable(f,-W_/2,W_/2,-D_,0,2.35,D_*.26,'slate' if st=='t' else 'tile',(1,1,1),wm,(1,1,1),ov=.12)
        else:g=F(*f.P(0,0,-D_/2)[::2],f.r[0],f.r[1],y,ck(*fr));gable(g,-D_/2,D_/2,-W_/2,W_/2,2.35,W_*.26,'slate' if st=='t' else 'tile',(1,1,1),wm,(1,1,1),ov=.12)
        if W_>2.6:dec(f,0,0,min(2.4,W_-.4),2.05,0,L['garage'],random.choice([(.9,.9,.88),(.25,.27,.3),(.3,.2,.14)]),em=0.)
        cnt['outbuilding']+=1;continue
    if zn in('ind','sch') and A_>90:bigb(PL,zn);cnt['works']+=1;continue
    back=0.
    if D_>12.5 and W_>D_*.5 and not acr:back=D_-9.6;D_=9.6
    berry=nm in('Berry Lane','Market Place') or (nm=='Derby Road' and z<w2(0,1330)[1]) or (nm=='Stonebridge Terrace' and z<w2(0,1700)[1])
    if st=='t' and not acr or (W_>21 and st!='bung'):
        u_=5.6 if berry else(4.9 if st=='t' else 5.8);n_=max(1,round(W_/u_));uw=W_/n_
        for q in range(n_):
            a=(q-(n_-1)/2)*uw;p_=sq(a,0);shp=None;fl=2;wide=False
            if berry and setb<9 and D_>5:shrun.append((p_[0],p_[1],N_[0],N_[1],uw,seed+q*17,D_,q,n_,nm));continue
            if st=='t':terrace(p_[0],p_[1],N_[0],N_[1],uw,seed+q*17,None,2,d=D_,ends=(q==0,q==n_-1));cnt['terrace']+=1
            else:semi(p_[0],p_[1],N_[0],N_[1],'semi',seed+q,setb,0,w=uw,d=D_,joined=True,pal=pal,drv=False);cnt['town house']+=1
            if setb>1.5 and st=='t' and setb<9:
                f=F(p_[0],p_[1],N_[0],N_[1],0,ck(*p_));G=lambda a,b_:(f.P(a,0,b_)[0],f.P(a,0,b_)[2]);fence(G(-uw/2,setb-.2),G(uw*.1,setb-.2),.8,'stone',(.9,.88,.84),t=.25);fence(G(uw*.42,setb-.2),G(uw/2,setb-.2),.8,'stone',(.9,.88,.84),t=.25)
    else:
        mat='stone' if st=='t' or (nm in('Higher Road','Chapel Hill','Lower Lane','Dilworth Lane','Halfpenny Lane') and seed%3==0) or zn=='field' else None
        sty={'t':'det','semi':'det','bung':'bung','new':'new'}[st];n_=2 if (W_>11.2 and sty!='bung' and not acr) else(2 if W_>19 else 1);uw=W_/n_
        for q in range(n_):
            p_=sq((q-(n_-1)/2)*uw,0);side=RB.intersects(Point(*sq((q-(n_-1)/2)*uw+(uw/2+1.8)*(1 if q or n_==1 else -1),-2)).buffer(.6))
            semi(p_[0],p_[1],N_[0],N_[1],sty if n_==1 else('semi' if sty!='bung' else 'bung'),seed+q*3,min(setb,14),uw+2.4 if setb<16 else 0,w=uw,d=D_,across=acr,joined=n_>1,pal=pal,drv=setb>4 and (n_==1 or not side),mat=mat);cnt[sty if n_==1 else 'semi']+=1
    if back>1.5:   # rear wing
        bx,bz=sq(0,-D_-back/2);f=F(*sq(0,-D_),N_[0],N_[1],float(hs(*np.array(PL.exterior.coords)[:4].T).max())+.05,ck(bx,bz));wm='stone' if st=='t' else 'brick';boxx(f,-W_/2+.3,W_/2-.3,-back,0,-3,3.1,wm,(1,1,1),top='concrete',tc=(.6,.6,.62));m=int(W_/5)
        for q in range(m):dec(f,(q-(m-1)/2)*W_/max(m,1),1.,1.4,1.2,-back,L['win_upvc'],side='b')
# shops: every frontage on the shopping streets, in street order
wa=min(range(len(shrun)),key=lambda q:math.dist(shrun[q][:2],andT)+(0 if shrun[q][9]=='Derby Road' else 60));sp={}
if math.dist(shrun[wa][:2],andT)>13:wa=-1
else:andDone=True
for k_,c in list(special.items()):
    q=min((q for q in range(len(shrun)) if q!=wa),key=lambda q:math.dist(shrun[q][:2],c))
    if math.dist(shrun[q][:2],c)<30:sp[q]=k_;special.pop(k_)
for q,(x,z,nx,nz,uw,sd_,D_,j_,n_,nm) in enumerate(shrun):
    if q==wa:shp=20;print('Andertons at',x,z)
    elif q in sp:shp=sp[q]
    elif nm=='Berry Lane' or nm=='Market Place' and q%3 or q%4==0:shp=pool[pi%len(pool)];pi+=1
    else:shp=None
    fl=3 if (sd_//17)%9==0 and D_>7 else 2;terrace(x,z,nx,nz,uw,sd_,shp,fl,d=D_,ends=(j_==0,j_==n_-1));cnt['shop' if shp is not None else 'terrace']+=1
print('real houses',real,dict(cnt),'shop fronts',len(shrun))
cov={}
for i_,c in edgeb.items():cov[E[i_]['n']]=cov.get(E[i_]['n'],0)+c
tl=defaultdict(float)
for e_,l_ in zip(E,lines):tl[e_['n']]+=l_.length
hidden=stone_st|{'Higher Road','King Street','Calder Avenue','Parlick Avenue','Fairsnape Avenue','Dilworth Lane'}
newest={n_ for n_ in tl if cov.get(n_,0)/(2*tl[n_])<.13};print('streets newer than the survey',sorted(newest))
for pas in(0,1):
  for i in ordr:
    e,l=E[i],lines[i]
    if e['c']=='V' or l.length<12 or not e['urb']:continue
    scan=e['n'] not in newest or e['n'] in hidden
    if scan and e['n'] not in hidden:continue
    nm=e['n'];st='t' if nm in stone_st else('bung' if nm in bung else('new' if nm in newb else 'semi'))
    half=e['w']/2+2.0
    for sd in(1,-1):
        s=2.;run=0;prev=None
        while s<l.length-1:
            p,d=at(l,s);n_=np.array([-d[1],d[0]])*sd      # from road toward the house
            zn=zone(p.x+n_[0]*(half+7),p.y+n_[1]*(half+7));sty=st
            if not(zn in('res','ret','com') or (zn=='ind' and nm in('Derby Road','Chatburn Road','Lee Street','Trent Street','Berry Lane','Warwick Street'))):s+=3;prev=None;continue
            if st=='semi' and e['c'] in'AS' and nm in('Higher Road','Dilworth Lane','Whittingham Road','Chapel Hill','Preston Road','Lower Lane','Inglewhite Road') and (int(s/45)+i)%3==0:sty='t'
            if sty=='t':
                berry=nm=='Berry Lane' or nm=='Market Place' or (nm=='Derby Road' and p.y<w2(0,1330)[1]) or(nm=='Stonebridge Terrace' and p.y<w2(0,1700)[1])
                w=random.Random(i*97+int(s)).choice([4.6,4.9,5.2]);sb=.25 if berry or nm in('Humber Street','Severn Street','Lee Street','Trent Street','Little Lane','Mersey Street') else 2.2
                if berry:w+=.7
                wide=False;x,z=p.x+n_[0]*(half+sb),p.y+n_[1]*(half+sb)
                if nm=='Derby Road' and not andDone and math.hypot(x-andT[0],z-andT[1])<17 and sd*d[1]>0:
                    wide=True;w=11.4
                dt_=8.4 if scan else 9.2;R_=rect(x,z,-n_[0],-n_[1],w,dt_)
                if free(R_) and (not scan or SV.built(x,z,-n_[0],-n_[1],w,dt_)):
                    shp=None;fl=2
                    if wide:shp=20;andDone=True;print('Andertons at',x,z)
                    elif berry and (nm=='Berry Lane' or random.random()<.45 or any(math.hypot(x-c[0],z-c[1])<30 for c in special.values())):
                        for k_,c in list(special.items()):
                            if math.hypot(x-c[0],z-c[1])<30:shp=k_;special.pop(k_);break
                        else:shp=pool[pi%len(pool)];pi+=1
                        fl=3 if random.random()<.22 else 2
                    terrace(x,z,-n_[0],-n_[1],w,i*131+int(s*7),shp,fl,wide=wide,d=dt_);R_=R_.buffer(-.08);addp(R_);cnt['terrace']+=1
                    if sb>1.5 and shp is None:
                        f=F(x,z,-n_[0],-n_[1],0,ck(x,z));G=lambda a,b_:(f.P(a,0,b_)[0],f.P(a,0,b_)[2]);fence(G(-w/2,sb-.2),G(w*.1,sb-.2),.8,'stone',(.9,.88,.84),t=.25);fence(G(w*.42,sb-.2),G(w/2,sb-.2),.8,'stone',(.9,.88,.84),t=.25)
                    s+=w+(0 if (int(s/52)%2==0 or berry) else .02);run+=1
                    if run%9==0 and not berry:s+=2.2
                else:s+=1.3
            else:
                w={'semi':6.6,'bung':10.5,'new':8.2}[sty];rr=random.Random(i*77+int(s));sb=5.4+(rr.random()*.8 if sty!='new' else rr.choice((0,.6,1.6)));dp=9.2
                pw=(6.6+ (3.4 if run%2 else .05)) if sty=='semi' else w+2.2
                x,z=p.x+n_[0]*(half+sb),p.y+n_[1]*(half+sb);R_=rect(x,z,-n_[0],-n_[1],w+.1,dp,fr=1.2)
                if free(R_) and (not scan or SV.built(x,z,-n_[0],-n_[1],w,8.)):
                    semi(x,z,-n_[0],-n_[1],sty,(i*50+(run//2)*2%50)if sty!='semi' else i*50+run//2%50,sb,w+2.2,w=w);addp(R_);cnt[sty]+=1;s+=pw;run+=1
                else:s+=1.7;run+=run%2
    # end
  break
print(dict(cnt),'shops',len(props['signs']),'left',special)
SB_=[q[1:4:2] for q in props['signs']]
if os.environ.get('DBG'):print(len(SB_))
if os.environ.get('DBG'):
    im=cv2.cvtColor(cv2.imread(SV.R+'lid.png',0),cv2.COLOR_GRAY2BGR);im=(im*.5).astype(np.uint8)+60
    def dr(g,col,t=1):
        for p in getattr(g,'geoms',[g]):
            if p.geom_type=='Polygon':cv2.polylines(im,[np.stack(SV.w2s(*np.array(p.exterior.coords).T),1).round().astype(np.int32)],True,col,t)
    im[bm>0]=(150,190,230);dr(corr,(60,60,60),1);
    for t,_,_ in RECT:dr(RP(t),(0,0,255))
    for p,_,_ in ODD:dr(p,(255,0,255),2)
    for g in grid.values():
        for p in g:dr(p,(0,200,0))
    cv2.imwrite('/tmp/dbg.png',im);sys.exit()
# ---------------- station, bandstand, war memorial, stone bridge, supermarket forecourts
def ball(f,a,y,b,r,mat,col,sq=.8):
    n,R_=(6,[(-.75,.55),(-.1,1.),(.55,.8),(1.,.05)]) if r>.2 else (5,[(-.55,.75),(.3,.95),(1.,.05)])
    for (h0,q0),(h1_,q1) in zip(R_,R_[1:]):
        for i in range(n):t0,t1=i/n*6.2832,(i+1)/n*6.2832;quad('fine',f.k,*[f.P(a+math.sin(t)*r*q,y+h*r*sq,b+math.cos(t)*r*q) for t,h,q in((t0,h0,q0),(t1,h0,q0),(t1,h1_,q1),(t0,h1_,q1))],[(i*.3,0),(i*.3+.3,0),(i*.3+.3,-.25),(i*.3,-.25)],L[mat],col)
FLW=[(.85,.12,.22),(.92,.45,.62),(.95,.88,.30),(.70,.30,.80),(.95,.95,.92),(.92,.35,.10)]
def blooms(f,a,y,b,r,n,rr):
    for _ in range(n):
        t=rr.uniform(0,6.28);u=rr.uniform(-.1,.95);q=math.sqrt(max(0,1-u*u))*r*1.03;X,Y,Z=a+math.sin(t)*q,y+u*r*.8,b+math.cos(t)*q;s=rr.uniform(.025,.045);c=rr.choice(FLW)
        X,Z=X-a,Z-b;l_=math.hypot(X,Z)+1e-6;ux,uz=Z/l_*s,-X/l_*s;X+=a;Z+=b;quad('fine',f.k,f.P(X-ux,Y-s*.6,Z-uz),f.P(X+ux,Y-s*.6,Z+uz),f.P(X+ux,Y+s,Z+uz),f.P(X-ux,Y+s,Z-uz),[(0,0),(.05,0),(.05,.05),(0,.05)],L['plain'],c)
def disc(f,a,y,b,r,col,n=10,th=.03,lay='plain'):
    P_=[(math.sin(i/n*6.2832)*r,math.cos(i/n*6.2832)*r) for i in range(n)]
    for i in range(n):
        p,q=P_[i],P_[(i+1)%n];tri('fine',f.k,[f.P(a,y,b),f.P(a+p[0],y,b+p[1]),f.P(a+q[0],y,b+q[1])],[(.5,.5),(.5+p[0],.5+p[1]),(.5+q[0],.5+q[1])],L[lay],col);quad('fine',f.k,f.P(a+p[0],y-th,b+p[1]),f.P(a+q[0],y-th,b+q[1]),f.P(a+q[0],y,b+q[1]),f.P(a+p[0],y,b+p[1]),[(0,0),(.1,0),(.1,.1),(0,.1)],L[lay],tint(col,.7))
def cafe_set(f,a,b,rr,par=False):
    m=rr.choice([(.10,.11,.12),(.52,.54,.55),(.12,.22,.18)]);disc(f,a,.73,b,.34,rr.choice([(.40,.27,.16),(.62,.63,.64),(.85,.84,.80)]));boxx(f,a-.022,a+.022,b-.022,b+.022,0,.70,'plain',m,'fine',False);disc(f,a,.03,b,.22,m,8)
    for t in(rr.uniform(0,1.5),rr.uniform(2.6,3.8)):
        X,Z=a+math.sin(t)*.68,b+math.cos(t)*.68;g=F(*f.P(X,0,Z)[::2],-(f.r[0]*math.sin(t)+f.n[0]*math.cos(t)),-(f.r[1]*math.sin(t)+f.n[1]*math.cos(t)),f.y,f.k)
        boxx(g,-.20,.20,-.20,.20,.43,.455,'plain',m,'fine',False)
        for u in(-.18,.18):
            for v in(-.18,.18):boxx(g,u-.012,u+.012,v-.012,v+.012,0,.88 if v<0 else .43,'plain',m,'fine',False)
        for y in(.60,.72,.84):boxx(g,-.18,.18,-.19,-.17,y,y+.05,'plain',m,'fine',False)
    if par:
        c=rr.choice([(.55,.07,.09),(.08,.22,.16),(.10,.16,.32),(.90,.86,.76)]);boxx(f,a-.02,a+.02,b-.02,b+.02,.7,2.55,'plain',(.6,.58,.52),'fine',False);n=8
        for i in range(n):t0,t1=i/n*6.2832,(i+1)/n*6.2832;p,q=[f.P(a+math.sin(t)*1.25,2.12,b+math.cos(t)*1.25) for t in(t0,t1)];z=f.P(a,2.6,b);k=1. if i%2 else .86;tri('shell',f.k,[p,q,z],[(0,0),(.4,0),(.2,.5)],L['plain'],tint(c,k));tri('fine',f.k,[q,p,(z[0],z[1]-.03,z[2])],[(0,0),(.4,0),(.2,.5)],L['plain'],tint(c,.45))
def planter(f,a,b,rr,l=.9):
    c=rr.choice([(.30,.22,.15),(.42,.44,.45),(.16,.18,.18)]);boxx(f,a-l/2,a+l/2,b-.2,b+.2,0,.46,'timber' if c[0]<.35 and c[0]>.2 else 'concrete',tint(c,1.6),'fine',False)
    for i in range(max(1,int(l/.33))):x=a-l/2+.18+i*.33;ball(f,x,.55,b,.22,'hedge',(1.25,1.2,1.));blooms(f,x,.55,b,.22,9,rr)
def basket(f,a,y,rr):
    boxx(f,a-.012,a+.012,.0,.42,y+.52,y+.545,'plain',(.04,.04,.04),'fine',False);boxx(f,a-.006,a+.006,.34,.352,y+.1,y+.53,'plain',(.04,.04,.04),'fine',False);ball(f,a,y,.34,.24,'hedge',(1.2,1.2,1.),1.);blooms(f,a,y,.34,.24,16,rr)
def aboard(f,a,b,rr):
    c=rr.choice([(.06,.07,.07),(.36,.08,.08),(.08,.20,.15)])
    for s_ in(1,-1):
        p=[f.P(a-.27*s_,0,b+.2*s_),f.P(a+.27*s_,0,b+.2*s_),f.P(a+.27*s_,.95,b+.02*s_),f.P(a-.27*s_,.95,b+.02*s_)];quad('fine',f.k,*p,[(0,0),(.3,0),(.3,.5),(0,.5)],L['timber'],(.8,.7,.6));g=[f.P(a-.22*s_,.12,b+.2*s_),f.P(a+.22*s_,.12,b+.2*s_),f.P(a+.22*s_,.88,b+.055*s_),f.P(a-.22*s_,.88,b+.055*s_)];quad('fine',f.k,*g,[(0,0),(.3,0),(.3,.5),(0,.5)],L['plain'],c)
        for i in range(5):
            y=.76-i*.12;w_=rr.uniform(.09,.18);o=.2-(y/.95)*.18+.028;quad('fine',f.k,f.P(a-w_*s_,y,b+o*s_),f.P(a+w_*s_,y,b+o*s_),f.P(a+w_*s_,y+.035,b+(o-.006)*s_),f.P(a-w_*s_,y+.035,b+(o-.006)*s_),[(0,0),(.1,0),(.1,.1),(0,.1)],L['plain'],(.9,.88,.8))
def crates(f,a,b,rr):
    for i in range(3):
        for j in range(2):
            x=a-.55+i*.55;h_=.22+.22*(1-j);z=b+(j-.5)*.42;boxx(f,x-.25,x+.25,z-.2,z+.2,h_-.22 if j else 0,h_+.2,'timber',(1.1,1.,.85),'fine',False);c=rr.choice([(.72,.10,.07),(.80,.48,.08),(.24,.42,.10),(.60,.50,.22),(.35,.10,.20)])
            for q in range(4):ball(f,x-.15+(q%2)*.28,h_+.22,z-.09+(q//2)*.18,.085,'plain',tint(c,rr.uniform(.8,1.15)),.9)
def dress_shops(rd_,ok=None):
    """tables, planters, baskets and A-boards outside the shops, wherever the pavement is wide enough"""
    n=0
    for f,w,seed in SHOPF:
        rr=random.Random(seed*31+7);clear=lambda a,b:not rd_.contains(Point(*f.P(a,0,b)[::2])) and (ok is None or ok(*f.P(a,0,b)[::2]))
        y=lambda a,b:F(*f.P(a,0,b)[::2],f.n[0],f.n[1],h1(*f.P(a,0,b)[::2])+.03,ck(*f.P(a,0,b)[::2]))
        if rr.random()<.45:
            for a in((-w/2+.55,w/2-.55) if w>4 else (0.,)):basket(F(f.o[0],f.o[1],f.n[0],f.n[1],f.y,f.k),a,2.75+0*seed,rr) if rr.random()<.9 else None
        k=rr.random();deep=clear(0,3.4) and clear(-w/2,3.4) and clear(w/2,3.4);mid=clear(0,1.9)
        if k<.34 and deep:
            for i in range(max(1,int((w-.6)/1.9))):a=-w/2+1.1+i*1.9;cafe_set(y(a,1.9),0,0,rr,par=rr.random()<.45);n+=1
            planter(y(-w/2+.1,1.6),0,0,rr,.7)
        elif k<.50 and mid:
            for a in(-w/2+.5,w/2-.5):planter(y(a,.55),0,0,rr,.7);n+=1
        elif k<.66 and mid:crates(y(-w*.22,.62),0,0,rr);n+=1
        if rr.random()<.42 and mid:aboard(y(w*.30,1.35),0,0,rr);n+=1
    print('shop dressing',n,'of',len(SHOPF))
def small():
    x,z=w2(1137,1287);f=F(x,z,.6,-.8,h1(x,z),ck(x,z))
    for i in range(8):
        a=i*math.pi/4
    bx,bz=w2(1072,1262);y=h1(bx,bz);f=F(bx,bz,0,1,y,ck(bx,bz)) # Towneley Gardens bandstand
    boxx(f,-3,3,-3,3,-.5,.6,'stone')
    for a in(-2.6,2.6):
        for b_ in(-2.6,2.6):boxx(f,a-.1,a+.1,b_-.1,b_+.1,.6,3.4,'plain',(.1,.25,.18))
    hip(f,-2.9,2.9,-2.9,2.9,3.4,1.6,'slate',(1,1,1))
    wx,wz=w2(1128,1262);y=h1(wx,wz);f=F(wx,wz,0,1,y,ck(wx,wz)) # memorial
    boxx(f,-1.5,1.5,-1.5,1.5,-.6,.35,'stone');boxx(f,-1,1,-1,1,.35,.75,'stone');boxx(f,-.4,.4,-.4,.4,.75,2.2,'stone');boxx(f,-.2,.2,-.2,.2,2.2,5,'stone');boxx(f,-.8,.8,-.18,.18,3.9,4.25,'stone')
small();dress_shops(road.buffer(.6))
# street furniture
for i,(e,l) in enumerate(zip(E,lines)):
    if e['urb'] and e['c']!='V':
        k=int(l.length//(27 if e['c'] in'AS' else 34))
        for j in range(k):
            s=(j+.5)*l.length/k;p,d=at(l,s);sd=1 if j%2 else -1;q=(p.x-d[1]*sd*(e['w']/2+1.75),p.y+d[0]*sd*(e['w']/2+1.75))
            if not road.contains(Point(q)):
                props['lamps'].append([round(q[0],2),round(h1(*q),2),round(q[1],2),round(math.atan2(d[1]*sd,-d[0]*sd),3)])
                f=F(q[0],q[1],0,1,h1(*q),ck(*q));p4=[f.P(a,0,b_) for a,b_ in((-.1,.1),(.1,.1),(.1,-.1),(-.1,-.1))]
                for t in range(4):
                    a,b_=p4[t],p4[(t+1)%4];up=lambda v:(v[0],v[1]+5,v[2]);COLT[f.k]+=[a,b_,up(b_),a,up(b_),up(a)]
        if e['c'] in'SR' and e['n']!='Berry Lane': # kerb-side parking
            s=9.
            while s<l.length-9:
                if random.random()<(.33 if e['n'] in stone_st else .12):
                    p,d=at(l,s);sd=1 if random.random()<.5 else -1;o=e['w']/2-.75+(1.0 if e['c']=='R' else .35);q=(p.x-d[1]*sd*o,p.y+d[0]*sd*o);props['park'].append([round(q[0],2),round(q[1],2),round(math.atan2(d[0]*sd,d[1]*sd)+(0 if sd>0 else 0),3)])
                s+=7
for g in getattr(carpk,'geoms',[carpk]):
    if g.area<250:continue
    x0,y0,x1,y1=g.bounds;c,a,b_=rectof(g);a=a if np.linalg.norm(a)>np.linalg.norm(b_) else b_;u=a/np.linalg.norm(a);v=np.array([-u[1],u[0]]);R0=np.linalg.norm([x1-x0,y1-y0])/2
    q0=-R0
    while q0<R0:
        q1=-R0
        while q1<R0:
            p=c+u*q1+v*q0
            if g.buffer(-2.6).contains(Point(*p)) and random.random()<.5:props['park'].append([round(p[0],2),round(p[1],2),round(math.atan2(v[0],v[1]),3)])
            q1+=2.7
        q0+=10.5
deg=defaultdict(list)
for i,e in enumerate(E):deg[e['a']].append(i);deg[e['b']].append(i)
seen=set()
for nd,es in deg.items():
    if len(es)<3:continue
    for i in es:
        e,l=E[i],lines[i]
        if (nd,e['n']) in seen or l.length<16 or e['c']=='V':continue
        seen.add((nd,e['n']));s=11. if e['a']==nd else l.length-11.;p,d=at(l,s)
        if e['b']==nd:d=-d
        o=e['w']/2+2.15;x,z=p.x-d[1]*o,p.y+d[0]*o
        if corr.buffer(-.4).contains(Point(x,z)) and road.contains(Point(x,z)):continue
        t=LAY['streets'].index(e['n']);f=F(x,z,d[1],-d[0],h1(x,z),ck(x,z));lay=L[f'street{t//32}'];c_,r_=t%2,(t%32)//2;uv=(c_*.5+.004,r_/16+.002,c_*.5+.496,(r_+1)/16-.002)
        dec(f,0,.45,1.5,.24,0,lay,uv=uv,em=0.);dec(f,0,.45,1.5,.24,-.04,lay,uv=uv,side='b',em=0.)
        for a in(-.6,.6):boxx(f,a-.03,a+.03,-.035,.0,-.2,.68,'plain',(.12,.12,.12),'detail',False)
# ---------------- markings
def mark(l,off,s0,s1,w,col=(.92,.92,.9),up=.03):
    if s1-s0<.2:return
    k=max(1,int((s1-s0)/3));A=[]
    for j in range(k+1):
        p,d=at(l,s0+(s1-s0)*j/k);nx,nz=-d[1],d[0];A.append(((p.x+nx*(off-w/2),p.y+nz*(off-w/2)),(p.x+nx*(off+w/2),p.y+nz*(off+w/2))))
    for j in range(k):
        a,b_,c,d_=A[j][0],A[j][1],A[j+1][1],A[j+1][0];hh=hs([q[0] for q in(a,b_,c,d_)],[q[1] for q in(a,b_,c,d_)])-RDR+up
        P4=[(q[0],float(h_),q[1]) for q,h_ in zip((a,b_,c,d_),hh)]
        if np.cross(np.subtract(P4[1],P4[0]),np.subtract(P4[3],P4[0]))[1]<0:P4=P4[::-1]
        quad('ground2',ck(P4[0][0],P4[0][2]),*P4,[(0,0),(.1,0),(.1,.1),(0,.1)],L['plain'],col)
RDR=.11
for i,(e,l) in enumerate(zip(E,lines)):
    ja=6.5 if len(deg[e['a']])>2 else 0;jb=6.5 if len(deg[e['b']])>2 else 0
    if e['c'] in'AS':
        s=ja+1
        while s<l.length-jb-2:mark(l,0,s,min(s+2.4,l.length-jb),.11);s+=6.4
        if e['n']=='Berry Lane' or e['c']=='A':
            for o in(-1,1):
                for q in((.28,.42) if e['urb'] else()):
                    if e['urb']:mark(l,o*(e['w']/2-q),ja+1,l.length-jb-1,.075,(.86,.68,.12))
                if not e['urb']:mark(l,o*(e['w']/2-.25),0,l.length,.1)
    if e['c']=='R':
        for nd,at0 in((e['a'],True),(e['b'],False)):
            if len(deg[nd])>2 and l.length>18 and any(E[j]['c'] in'AS' for j in deg[nd]):
                g=6.2
                for q in range(5):
                    o=(q+.5)*e['w']/10
                    for t in(0,.35):
                        s=g+t if at0 else l.length-g-t;oo=(o if not at0 else -o)*1.;oo=-oo
                        p,d=at(l,s);mark(LineString([(p.x-d[1]*(oo-.17),p.y+d[0]*(oo-.17)),(p.x-d[1]*(oo+.17),p.y+d[0]*(oo+.17))]),0,0,.34,.16)
bl=[i for i,e in enumerate(E) if e['n']=='Berry Lane' and lines[i].length>45]
for i in bl[:2]+bl[-1:]:
    l=lines[i];s=l.length*.5;w=E[i]['w']
    for q in range(int(w/1.0)):
        if q%2==0:mark(l,-w/2+.5+q*1.0,s-1.6,s+1.6,.55)
for x,y,q in RND:
    c=w2(x,y);pts=[(c[0]+math.cos(t)*1.7,c[1]+math.sin(t)*1.7) for t in np.linspace(0,2*math.pi,17)[:-1]];key=ck(*c);yc=h1(*c)-RDR+.10
    for j in range(16):
        a,b_=pts[j],pts[(j+1)%16];tri('ground2',key,[(c[0],yc+.05,c[1]),(b_[0],h1(*b_)-RDR+.035,b_[1]),(a[0],h1(*a)-RDR+.035,a[1])],[(0,0),(.1,0),(0,.1)],L['plain'],(.92,.92,.9))
# ---------------- countryside: walls, hedges, woods
occ=unary_union([corr.buffer(2.5),water.buffer(6)]+[p.buffer(3) for k_ in Z for p in Z[k_] if k_ not in('water',)]);shapely.prepare(occ)
EXT=1700
def cut(l):
    g=l.difference(occ);return [q for q in getattr(g,'geoms',[g]) if q.geom_type=='LineString' and q.length>14]
x_0,z_0=SV.s2w(20,20);x_1,z_1=SV.s2w(3820,3580);SURV=box(float(x_0),float(z_0),float(x_1),float(z_1))
fl=[]
for fam,(ang,sp) in enumerate(((.62,150),(2.2,190))):
    u=np.array([math.cos(ang),math.sin(ang)]);v=np.array([-u[1],u[0]])
    for k in np.arange(-2600,2600,sp):
        k+=random.uniform(-40,40);pts=[];t=-2600
        while t<2600:pts.append(u*t+v*(k+random.uniform(-14,14)));t+=130
        g=LineString(pts).intersection(box(-EXT,-EXT,EXT,EXT))
        for q in getattr(g,'geoms',[g]):
            if q.geom_type=='LineString':fl+=[(c,fam) for c in cut(q)]
fl=[(g_,fam) for q,fam in fl for g in [q.difference(SURV)] for g_ in getattr(g,'geoms',[g]) if g_.length>14]
for q,fam in fl:
    cs=list(q.segmentize(28).coords);ty=random.random()
    for a,b_ in zip(cs,cs[1:]):
        if random.random()<.07:continue
        if ty<.5:fence(a,b_,1.15,'drystone',(1,1,1),t=.5)
        else:fence(a,b_,1.5,'hedge',(.85,.9,.8),t=1.1)
        if random.random()<.32:props['trees'].append([round(a[0],1),round(a[1],1),round(random.uniform(.8,1.35),2),random.randint(0,2)])
bset=unary_union([p.buffer(1) for g in grid.values() for p in g]);shapely.prepare(bset)
bm2=np.zeros_like(bm);rast(bm2,bset,1);wmk=np.zeros_like(bm);rast(wmk,water.buffer(3),1);urbz=np.zeros_like(bm)
for k_ in('res','ret','com','ind','camp'):
    for p in Z[k_]:rast(urbz,p.buffer(3),1)
veg=SV.vegetation(np.maximum(bm2,wmk),rmask);ntr=0;HG_=SV.hedges(veg,1-urbz);rh=random.Random(5)
for cs,wd in HG_:
    if LineString(cs).length<9:continue
    q=LineString(cs).difference(corr.buffer(.7)).difference(bset)
    for g in getattr(q,'geoms',[q]):
        if g.geom_type!='LineString' or g.length<4:continue
        c_=list(g.segmentize(26).coords);wl=wd<.95 and rh.random()<.75
        for a,b_ in zip(c_,c_[1:]):fence(a,b_,1.15 if wl else 1.55,'drystone' if wl else 'hedge',(1,1,1) if wl else (.85,.9,.8),t=.5 if wl else max(.8,min(1.6,wd*1.3)))
cb6=corr.buffer(.6);shapely.prepare(cb6)
for x,z,q in SV.trees(veg):
    zn=zone(x,z)
    if zn in('res','ret','com','ind') and q<1.9 and rh.random()<.6:continue
    if (q<1.7 and rh.random()<.72) or (q>=2.6 and rh.random()<.5):continue
    if not cb6.contains(Point(x,z)) and not bset.contains(Point(x,z)):props['trees'].append([round(x,1),round(z,1),round(min(1.5,max(.42,q/2.9)),2),rh.choice((0,0,0,1,1,1,1,2))]);ntr+=1
print('real hedges and walls',len(HG_),'real trees',ntr)
for e,l in zip(E,lines):   # roadside walls in the lanes
    if e['urb'] or e['c']=='V' or SURV.contains(l):continue
    for sd in(1,-1):
        g=l.offset_curve(sd*(e['w']/2+1.9)).difference(corr.buffer(.8)).difference(bset)
        for q in getattr(g,'geoms',[g]):
            if q.geom_type!='LineString' or q.length<5:continue
            cs=list(q.segmentize(24).coords);hd=random.random()<.5
            for a,b_ in zip(cs,cs[1:]):
                if random.random()<.06:continue
                fence(a,b_,1.4 if hd else 1.1,'hedge' if hd else 'drystone',(.85,.9,.8) if hd else (1,1,1),t=.9 if hd else .45)
                if random.random()<.25:props['trees'].append([round(a[0],1),round(a[1],1),round(random.uniform(.8,1.3),2),random.randint(0,2)])
def scat(ps,den,smin,smax,ty=None):
    for p in ps:
        x0,y0,x1,y1=p.bounds
        for _ in range(int((x1-x0)*(y1-y0)*den)):
            x,z=random.uniform(x0,x1),random.uniform(y0,y1);q=Point(x,z)
            if p.contains(q) and not corr.buffer(1.5).contains(q) and not bset.contains(q):props['trees'].append([round(x,1),round(z,1),round(random.uniform(smin,smax),2),random.randint(0,2) if ty is None else ty])
corr1=corr
# gravestones
for p in Z['cem']:
    x0,y0,x1,y1=p.bounds
    for x in np.arange(x0,x1,3.6):
        for z in np.arange(y0,y1,4.6):
            q=Point(x,z)
            if p.buffer(-2).contains(q) and q.distance(Point(*church['law']))>22 and not corr.buffer(2).contains(q) and random.random()<.6:
                f=F(x,z,.2,.98,h1(x,z),ck(x,z));hh_=random.uniform(.6,1.2);boxx(f,-.35,.35,-.07,.07,-.3,hh_,'stone',(.7,.7,.7),'detail',False)
# ---------------- ground triangulation
G={'asphalt':[carpk]+[p for p in Z['prk']]*0,'flags':[],'concrete':[p for k_ in('ret','com','ind') for p in Z[k_]],'lawn':[p for k_ in('res','sch','grass','park','rec','pitch','camp','cem') for p in Z[k_]],'wood':Z['wood']}
GU={k_:unary_union([p for p in v if not p.is_empty]) if v else Polygon() for k_,v in G.items()}
for v in GU.values():shapely.prepare(v)
shapely.prepare(road);shapely.prepare(pav);shapely.prepare(water)
bl_=[road.boundary,pav.boundary,water.boundary,carpk.boundary]
for k_ in('concrete','lawn','wood'):bl_.append(GU[k_].boundary.simplify(1.).difference(corr.buffer(.7)))
bl_=[q for g in bl_ for q in getattr(g,'geoms',[g]) if q.geom_type in('LineString','LinearRing')]
bt=STRtree(bl_);tot=0;rsamp=np.array([p for l in lines for p in [l.interpolate(s).coords[0] for s in np.arange(2,l.length-1,5)]])
import sys
for i in range(-9,9):
    for j in range(-9,9):
        x0,z0=i*CH,j*CH;B=box(x0,z0,x0+CH,z0+CH);loc=[bl_[q] for q in bt.query(B)]
        step=12.5 if loc else 25;e_=np.arange(0,CH+.1,step);ring=[(x0+t,z0) for t in e_]+[(x0+CH,z0+t) for t in e_[1:]]+[(x0+CH-t,z0+CH) for t in e_[1:]]+[(x0,z0+CH-t) for t in e_[1:-1]]
        segs=[q.intersection(B) for q in loc];U=unary_union([shapely.set_precision(g,.02) for g in segs if not g.is_empty]+[shapely.set_precision(LineString(ring+[ring[0]]),.02)])
        V={};SG=set()
        def vi(p):
            k_=(round(p[0],2),round(p[1],2));return V.setdefault(k_,len(V))
        for g in getattr(U,'geoms',[U]):
            if g.geom_type!='LineString':continue
            c=[vi(p) for p in g.coords]
            for a,b_ in zip(c,c[1:]):
                if a!=b_:SG.add((min(a,b_),max(a,b_)))
        pts=list(V.keys());ex=[]
        ug=unary_union(loc).buffer(1.6) if loc else None
        for gx_ in np.arange(x0+step/2,x0+CH,step):
            for gz in np.arange(z0+step/2,z0+CH,step):
                if ug is None or not ug.intersects(Point(gx_,gz)):ex.append((gx_,gz))
        m=(rsamp[:,0]>x0+1)&(rsamp[:,0]<x0+CH-1)&(rsamp[:,1]>z0+1)&(rsamp[:,1]<z0+CH-1);ex+=[tuple(p) for p in rsamp[m]]
        T=TR.triangulate(dict(vertices=np.array(pts+ex),segments=np.array(sorted(SG))),'pY' );v=T['vertices'];t=T['triangles']
        c=v[t].mean(1);X,Zc=c[:,0],c[:,1];cls=np.full(len(t),L['pasture'])
        if loc or True:
            cls[contains_xy(GU['lawn'],X,Zc)]=L['lawn'];cls[contains_xy(GU['wood'],X,Zc)]=L['gravel']+100;cls[contains_xy(GU['concrete'],X,Zc)]=L['concrete'];cls[contains_xy(carpk,X,Zc)]=L['asphalt'];cls[contains_xy(pav,X,Zc)]=L['flags'];isr=contains_xy(road,X,Zc);cls[isr]=L['asphalt']
        a2=(v[t[:,1]]-v[t[:,0]]);b2=(v[t[:,2]]-v[t[:,0]]);cr=a2[:,0]*b2[:,1]-a2[:,1]*b2[:,0];ok=np.abs(cr)>1e-4;t,cls,isr,cr=t[ok],cls[ok],isr[ok],cr[ok]
        t=np.where((cr>0)[:,None],t[:,[0,2,1]],t)  # make normals point up (CCW from above in x,z => flip)
        hv=hs(v[:,0],v[:,1]);e2=1.5;nx_=(hs(v[:,0]-e2,v[:,1])-hs(v[:,0]+e2,v[:,1]))/(2*e2);nz_=(hs(v[:,0],v[:,1]-e2)-hs(v[:,0],v[:,1]+e2))/(2*e2);nn=np.stack([nx_,np.ones_like(nx_),nz_],1);nn/=np.linalg.norm(nn,axis=1)[:,None]
        key=(i,j);A=S[key]['ground'];order=t[:,[0,2,1]]
        sc=np.array([SC.get(n_,3.) for n_ in LAY['layers']]+[0]*200)
        yy=hv[order]-np.where(isr,RDR,0)[:,None];P3=np.stack([v[order][...,0],yy,v[order][...,1]],-1).reshape(-1,3)
        lay=np.where(cls>=100,L['lawn'],cls);cc=np.ones((len(t),3));cc[cls>=100]=(.62,.6,.42);cc[(cls==L['concrete'])]=(.62,.62,.62);cc[(cls==L['asphalt'])&~isr]=(1.15,1.13,1.1)
        uv=(v[order]/sc[lay][:,None,None]).reshape(-1,2)
        uv-=np.floor(np.array([x0,z0])/sc[lay].repeat(3)[:,None])
        A.p.append(P3);A.n.append(nn[order].reshape(-1,3));A.u.append(uv);A.l.append(np.stack([lay.repeat(3),np.zeros(len(lay)*3)],1));A.c.append(cc.repeat(3,0))
        COLT[key].append(P3[np.arange(len(P3)).reshape(-1,3)[:,[0,2,1]].ravel()])
        # kerbs
        em=defaultdict(list)
        for q,(tt,ir) in enumerate(zip(t,isr)):
            for a,b_ in((0,1),(1,2),(2,0)):em[(min(tt[a],tt[b_]),max(tt[a],tt[b_]))].append((ir,q,tt[a],tt[b_]))
        for kk,ls in em.items():
            if len(ls)==2 and ls[0][0]!=ls[1][0]:
                q=[z_ for z_ in ls if not z_[0]][0];a,b_=q[2],q[3];pa,pb=v[a],v[b_]
                up=cls[q[1]]==L['flags'];l_=math.dist(pa,pb)
                quad('ground2',key,(pa[0],hv[a]-RDR-.05,pa[1]),(pb[0],hv[b_]-RDR-.05,pb[1]),(pb[0],hv[b_]+.001,pb[1]),(pa[0],hv[a]+.001,pa[1]),[(0,.05),(l_/3,.05),(l_/3,0),(0,0)],L['concrete'] if up else L['gravel'],(.80,.79,.76) if up else (.7,.7,.55))
        tot+=len(t)
print('ground tris',tot)
# ---------------- write
idx=[];nv=0
for key,sf in S.items():
    if not(-9<=key[0]<9 and -9<=key[1]<9):continue
    ent=dict(x=key[0],z=key[1],s=[]);fn=f'c_{key[0]}_{key[1]}.bin'
    o=np.array([key[0]*CH+CH/2,0,key[1]*CH+CH/2]);bb=b''
    def packs(A):
        ps=[np.asarray(q,np.float32).reshape(-1,3) for q in A.p];return ps
    for name in('ground','ground2','shell','detail','fine'):
        if name not in sf:continue
        A=sf[name]
        if name=='ground':p,n_,u,l_,c=[np.concatenate(q).astype(np.float32) for q in(A.p,A.n,A.u,A.l,A.c)]
        else:p,n_,u,l_,c=[np.asarray(q,np.float32) for q in(A.p,A.n,A.u,A.l,A.c)]
        p=p-o.astype(np.float32);c=np.concatenate([np.clip(c/1.25,0,1),np.ones((len(c),1),np.float32)],1).astype(np.float32)
        for q in(p.astype(np.float32),n_,u,l_,c):bb+=np.ascontiguousarray(q,np.float32).tobytes()
        ent['s'].append([name,len(p)]);nv+=len(p)
    ct=np.concatenate([np.asarray(q,np.float32).reshape(-1,3) for q in COLT[key]]) if COLT[key] else np.zeros((0,3),np.float32);bb+=(ct-o).astype(np.float32).tobytes();ent['col']=len(ct)
    open(OUT+fn,'wb').write(bb);idx.append(ent)
print('verts',nv,'chunks',len(idx),{k_:len(v) for k_,v in props.items()})
wo=[]
for w,lv in zip(Z['water'],lev):
    c=np.array(w.buffer(1.5).simplify(1).exterior.coords)[:-1];T=TR.triangulate(dict(vertices=c,segments=[[i,(i+1)%len(c)] for i in range(len(c))]),'p');wo.append(dict(y=round(lv,2),v=[round(float(q),1) for q in T['vertices'].ravel()],t=[int(q) for q in T['triangles'].ravel()]))
tr=np.array([[t[0],t[1]] for t in props['trees']]);hh=hs(tr[:,0],tr[:,1]);props['trees']=[[t[0],round(float(h_)-.1,2),t[1],t[2],t[3]] for t,h_ in zip(props['trees'],hh) if not corr.contains(Point(t[0],t[1]))]
if props['park']:
    q=np.array(props['park']);hh=hs(q[:,0],q[:,1]);props['park']=[[a[0],round(float(h_),2),a[1],a[2]] for a,h_ in zip(props['park'],hh)]
json.dump(dict(chunk=CH,chunks=idx,props=props,water=wo),open(OUT+'world.json','w'),default=float)
# height field for gameplay (5 m, same grid as the ground mesh)
g=H.astype(np.float32);g.tofile(OUT+'height.bin');print('hf',g.shape,g.min(),g.max())
for e in E:
    e['h']=[round(h1(*p)-RDR,2) for p in e['p']]
json.dump(dict(nodes=[[a[0],round(h1(*a)-RDR,2),a[1]] for a in RD['nodes']],edges=[dict(n=e['n'],c=e['c'],w=e['w'],u=int(e['urb']),a=e['a'],b=e['b'],p=[c for (x,z),y in zip(e['p'],e['h']) for c in(x,y,z)]) for e in E]),open(OUT+'roads.json','w'))
# ---------------- map art for minimap / pause map
import cairocffi as C
ms=2048;sc=ms/2800;sf=C.ImageSurface(C.FORMAT_ARGB32,ms,ms);c=C.Context(sf);c.scale(sc,sc);c.translate(1400,1400)
def fill(g,col):
    for p in getattr(g,'geoms',[g]):
        if p.geom_type!='Polygon':continue
        for q in[p.exterior]+list(p.interiors):
            for k_,v in enumerate(q.coords):(c.move_to if k_==0 else c.line_to)(*v)
            c.close_path()
        c.set_fill_rule(1);c.set_source_rgb(*col);c.fill()
c.set_source_rgb(.23,.27,.22);c.paint();fill(GU['lawn'],(.28,.33,.27));fill(unary_union(Z['res']),(.27,.28,.30));fill(GU['concrete'],(.31,.31,.34));fill(GU['wood'],(.17,.25,.17));fill(water,(.22,.36,.48));fill(bset.buffer(-1),(.40,.41,.44));fill(road.buffer(1.6),(.10,.11,.12));fill(road,(.80,.81,.83))
fill(unary_union([l.buffer(e['w']/2) for e,l in zip(E,lines) if e['c']=='A']),(.95,.82,.45));sf.write_to_png(OUT+'map.png')
# ---------------- ground cover mask for grass tufts and clutter (1 px = 1 m, 2800 m square)
gm=np.zeros((2800,2800),np.uint8);tf=lambda q:((np.array(q)+1400)).astype(np.int32)
def fp(g,v):
    for p in getattr(g,'geoms',[g]):
        if p.geom_type=='Polygon':
            cv2.fillPoly(gm,[tf(p.exterior.coords)],v)
gm[:]=2;fp(GU['lawn'],1);fp(GU['concrete'],0);fp(GU['wood'],2);fp(water.buffer(2),0);fp(carpk,0);fp(corr.buffer(.4),0) if False else None
cm=np.zeros_like(gm)
for e,l in zip(E,lines):cv2.polylines(cm,[tf(l.coords)],False,255,int(round(e['w']+(5 if e['urb'] and e['c']!='V' else 1))))
gm[cm>0]=0
for p in getattr(bset,'geoms',[bset]):cv2.fillPoly(gm,[tf(p.exterior.coords)],0)
gm.tofile(OUT+'ground.bin');cv2.imwrite(OUT+'ground.png',gm);print('ground mask',[(gm==i).mean().round(3) for i in range(3)])

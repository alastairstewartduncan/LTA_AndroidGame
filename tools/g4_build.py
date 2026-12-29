"""Bake Grimsargh and the B6243 from Longridge as 200 m squares, with the same kit and format as the town."""
import sys,cv2,numpy as np,json,math,os,random,re,shapely,triangle as TR
from collections import defaultdict
from shapely.geometry import LineString,Point,Polygon,box
from shapely.ops import unary_union,substring
from shapely.strtree import STRtree
from shapely import contains_xy
from scipy.ndimage import gaussian_filter,map_coordinates
import g1_map as C,survey as SV
random.seed(17);np.random.seed(17);T0=__import__('time').time()
def say(*a):print(f'[{__import__("time").time()-T0:.0f}s]',*a,flush=True)
D='/home/claude/dl/';OUT=D+'gw/';os.makedirs(OUT,exist_ok=True);CH=200;EMP=Polygon();src=open('3_world.py').read()
def grab(a,b,t=None):
    t=t or src;i=t.index(a);return t[i:t.index(b,i+1)]
def fdef(name,t=None):
    t=t or src;a=t.index('def '+name+'(');ls=t[a:].split('\n');o=[ls[0]]
    for q in ls[1:]:
        if q and not q[0].isspace():break
        o.append(q)
    return '\n'.join(o)
LAY=json.load(open('layers.json'));L={n:i for i,n in enumerate(LAY['layers'])};SH=[s.split('|')[0] for s in LAY['shops']]
RD=json.load(open('gr_roads.json'));E=RD['edges'];NN=RD['nodes'];R0=json.load(open('roads.json'))
# ---------------- which squares
nl=[LineString(e['p']) for e in E];rch=unary_union([l.buffer(230 if e['c'] in'AS' else 170) for e,l in zip(E,nl)]);thr=unary_union([l.buffer(24) for l in nl]);cells=set();OV=set()
for i in range(-21,2):
    for j in range(5,24):
        b=box(i*CH,j*CH,i*CH+CH,j*CH+CH);old=-9<=i<9 and -9<=j<9
        if old:
            if thr.intersects(b) and j>=6:cells.add((i,j));OV.add((i,j))
        elif rch.intersects(b):cells.add((i,j))
# fill one-square gaps so the country has no holes in it
for _ in range(2):
    for i in range(-21,2):
        for j in range(9,24):
            if (i,j) not in cells and sum(((i+a,j+b) in cells) or (-9<=i+a<9 and j+b<9) for a,b in((1,0),(-1,0),(0,1),(0,-1)))>=3:cells.add((i,j))
say('squares',len(cells),'rebuilt',sorted(OV));ovb=unary_union([box(i*CH,j*CH,i*CH+CH,j*CH+CH) for i,j in OV]);b2n={}
for e in E:e['old']=0
j0=min(range(len(R0['nodes'])),key=lambda i:math.dist(R0['nodes'][i],(-460.4,1217.95)));b2n[j0]=0;assert math.dist(NN[0],R0['nodes'][j0])<1,(NN[0],R0['nodes'][j0])
nodes_=list(NN)
for e in R0['edges']:
    if LineString(e['p']).intersects(ovb):
        ab=[]
        for k in'ab':
            if e[k] not in b2n:b2n[e[k]]=len(nodes_);nodes_.append(R0['nodes'][e[k]])
            ab.append(b2n[e[k]])
        E.append(dict(n=e['n'],c=e['c'],w=e['w'],a=ab[0],b=ab[1],p=e['p'],old=1))
lines=[LineString(e['p']) for e in E]
# ---------------- heights
X0,Z0,X1,Z1=-4400.,800.,600.,5000.;HG=5.;nx,nz=int((X1-X0)/HG)+1,int((Z1-Z0)/HG)+1;XX,ZZ=np.meshgrid(X0+np.arange(nx)*HG,Z0+np.arange(nz)*HG);H=C.ground(XX,ZZ).astype(np.float32)
oh=np.fromfile('../game/data/height.bin',np.float32).reshape(881,881)
def old_h(x,z):return map_coordinates(oh,[(np.asarray(z,float)+2200)/5,(np.asarray(x,float)+2200)/5],order=1,mode='nearest')
def hs(x,z):x=np.atleast_1d(np.asarray(x,float));z=np.atleast_1d(np.asarray(z,float));return map_coordinates(H,[(z-Z0)/HG,(x-X0)/HG],order=1,mode='nearest').astype(float)
def h1(x,z):return float(hs(x,z)[0])
# ---------------- land use from the map
MPP=C.MP;w2=lambda x,y:(C.F['x0']+x*MPP,C.F['z0']+y*MPP)
M=cv2.cvtColor(cv2.imread(C.R+'map.png'),cv2.COLOR_BGR2RGB).astype(np.int16);CL=eval(re.search(r'^CL=(dict\(.*\))\s*$',src,re.M).group(1));CL.update(mead=(238,240,213),scrub=(200,215,171),allot=(244,222,190),play=(223,252,226),park=(205,235,176),pk2=(205,247,201));CL.pop('grass')
ks=list(CL);dist=np.full(M.shape[:2],999,np.int16);lab=np.zeros(M.shape[:2],np.uint8)
for q,k in enumerate(ks):d=np.abs(M-np.array(CL[k],np.int16)).sum(2,dtype=np.int16);m=d<dist;lab[m]=q;dist[m]=d[m]
bad=dist>9;_,li=cv2.distanceTransformWithLabels(bad.astype(np.uint8),cv2.DIST_L2,5,labelType=cv2.DIST_LABEL_PIXEL);lut=np.zeros(li.max()+1,np.uint8);lut[li[~bad]]=lab[~bad];lab=lut[li]
BLD=((lab==ks.index('bld'))&(dist<=12)).astype(np.uint8);I_=ks.index
for a,b in(('mead','field'),('camp','field'),('allot','field'),('pk2','park'),('play','rec')):lab[lab==I_(a)]=I_(b)
lab=cv2.medianBlur(lab,9);m=lab==I_('bld');_,li=cv2.distanceTransformWithLabels(m.astype(np.uint8),cv2.DIST_L2,5,labelType=cv2.DIST_LABEL_PIXEL);lut=np.zeros(li.max()+1,np.uint8);lut[li[~m]]=lab[~m];labnb=lut[li]
def zone(x,z):
    i,j=int((z-C.F['z0'])/MPP),int((x-C.F['x0'])/MPP);return ks[labnb[i,j]] if 0<=i<labnb.shape[0] and 0<=j<labnb.shape[1] else 'field'
exec(fdef('polys'))
rcl=unary_union([box(i*CH,j*CH,i*CH+CH,j*CH+CH) for i,j in cells]).buffer(40);shapely.prepare(rcl)
Z={k:[p for g in polys(labnb==I_(k),140,2.2) if g.intersects(rcl) for p in [g]] for k in ks if k not in('bld','field')}
Z={k:[p for p in v if not(k=='water' and p.area<330)] for k,v in Z.items()};Z['camp']=[]
Z['water']=[w.simplify(1.6).buffer(0) for w in Z['water'] if w.centroid.y>1250]
say({k:len(v) for k,v in Z.items() if v},'ponds',[round(w.area) for w in Z['water']])
# ---------------- roads and pavements
URB={'res','ret','com','ind','sch','park','rec','cem','bld','prk','pitch'}
for e,l in zip(E,lines):
    cnt=0;k=max(2,int(l.length/15))
    for i in range(k+1):
        p=l.interpolate(i/k,normalized=True);t=l.interpolate(min(1,i/k+.02),normalized=True);q=l.interpolate(max(0,i/k-.02),normalized=True);d=np.array([t.x-q.x,t.y-q.y]);d/=np.linalg.norm(d)+1e-9
        for s in(-14,14):cnt+=zone(p.x-d[1]*s,p.y+d[0]*s) in URB
    e['urb']=cnt/(2*(k+1))>.42 or bool(e['old'])
TIGHT=set();J=lambda x,y:(C.F['x0']+(1700+x/1.05)*MPP,C.F['z0']+(1850+y/1.05)*MPP)     # x,y on the village plan
RB_=[(*J(337,331),7.),(*J(808,279),6.)]
road=unary_union([l.buffer(e['w']/2,cap_style=1) for e,l in zip(E,lines)]+[Point(x,z).buffer(r) for x,z,r in RB_]).buffer(2.2).buffer(-2.2).buffer(.01).simplify(.12)
carpk=unary_union([p.buffer(2).buffer(-2) for p in Z['prk']]).difference(road.buffer(1.2)).buffer(-.3).buffer(.3) if Z['prk'] else EMP
pav=unary_union([l.buffer(e['w']/2+2.0,cap_style=1) for e,l in zip(E,lines) if e['urb'] and e['c']!='V']+[Point(x,z).buffer(r+2) for x,z,r in RB_]).buffer(3).buffer(-3).difference(road).simplify(.12)
corr=unary_union([road,pav]);shapely.prepare(corr);say('road m2',round(road.area),'pav',round(pav.area))
lev=[]
for w in Z['water']:
    x0,y0,x1,y1=w.bounds;c=np.array(w.exterior.coords);lv=float(np.median(hs(c[:,0],c[:,1])));lev.append(lv-.35)
    s=(XX>x0-40)&(XX<x1+40)&(ZZ>y0-40)&(ZZ<y1+40);d=shapely.distance(shapely.points(XX[s],ZZ[s]),w);k=np.clip(1-d/8,0,1);k=k*k*(3-2*k);H[s]=H[s]*(1-k)+np.where(d<=0,lv-1.7,np.maximum(H[s],lv+.15))*k
Hs=gaussian_filter(H,2.6);rm=np.zeros((nz,nx),np.uint8)
for l in lines:cv2.polylines(rm,[((np.array(l.coords)-[X0,Z0])/HG).astype(np.int32)],False,255,3)
wm=np.zeros((nz,nx),np.float32)
for w in Z['water']:cv2.fillPoly(wm,[((np.array(w.exterior.coords)-[X0,Z0])/HG).astype(np.int32)],1.)
k=np.clip(gaussian_filter((rm>0).astype(np.float32),2)*2,0,1)*(1-np.clip(gaussian_filter(wm,2)*3,0,1));H=H*(1-k)+Hs*k
# the party house: a level plot on the outside of Carbis Avenue's long bend
ce=[l for e,l in zip(E,lines) if e['n']=='Carbis Avenue'];cp=Point(*J(520,812));cl=min(ce,key=lambda l:l.distance(cp));s=cl.project(cp);p=cl.interpolate(s);a,b=cl.interpolate(s-2),cl.interpolate(s+2);u=np.array([b.x-a.x,b.y-a.y]);u/=np.linalg.norm(u);n=np.array([-u[1],u[0]]);n=n if n[0]>0 else -n   # n: from house to road, so the house is on the west side
PH=dict(n=n,r=np.array([n[1],-n[0]]),o=np.array([p.x,p.y])-n*(2.9+2.0+11.0));Pq=lambda a,b:PH['o']+PH['r']*a+PH['n']*b
PLOT=Polygon([Pq(-14,10.6),Pq(14,10.6),Pq(14,-33),Pq(-14,-33)]);PAD=Polygon([Pq(-11,4),Pq(11,4),Pq(11,-26),Pq(-11,-26)]);py=float(np.median(hs(*zip(*[Pq(a,b) for a in(-8,0,8) for b in(3,-6,-14)]))))
d=shapely.distance(shapely.points(XX,ZZ),PAD);k=np.clip(1-d/9,0,1);k=k*k*(3-2*k);H=H*(1-k)+py*k;say('party house at',PH['o'].round(1),'level',round(py,1),'road',h1(p.x,p.y))
# squares that stay as they are keep their ground exactly
kept=np.zeros((nz,nx),np.uint8)
for i in range(-9,9):
    for j in range(-9,9):
        if (i,j) not in OV and j>=4 and i<3:cv2.rectangle(kept,(int((i*CH-X0)/HG),int((j*CH-Z0)/HG)),(int((i*CH+CH-X0)/HG),int((j*CH+CH-Z0)/HG)),1,-1)
dt=cv2.distanceTransform(1-kept,cv2.DIST_L2,5)*HG;k=np.clip(1-dt/60,0,1);k=k*k*(3-2*k);H=(H*(1-k)+old_h(XX,ZZ)*k).astype(np.float32);say('ground',H.min(),H.max())
# ---------------- the town's kit
exec(grab('# ---------------- mesh accumulators','# ---------------- real buildings from the survey'))
RB=EMP;placed=[];SHOPF=[]
# brick and render village: the kit's stone is for Longridge
q=fdef('semi').replace("srnd.choice(['brick','stone','brick'])","srnd.choice(['brick','brick','brick','render'])").replace("srnd.choice(['brick','render','brick','stone'])","srnd.choice(['brick','render','brick','render','brick','brick','stone'])");assert q!=fdef('semi');exec(q)
for q in('shedroof','rectof'):exec(fdef(q))
exec(fdef('bigb').replace("if abs(cx-w2(895,1370+360)[0])<60 and abs(cz-w2(0,1740)[1])<70","if False").replace("he=5.2 if A>500 else 6.2;wm,wc='stone',(1,1,1)","he=5.2 if A>500 else 4.6;wm,wc=random.choice([('brick',(1,1,1)),('render',(1,1,.98))])"));exec(fdef('church_'));exec(fdef('at'));exec(grab('def ball(f,a,y,b,r','def dress_shops'));exec(fdef('dress_shops'))
deg=defaultdict(list)
for i,e in enumerate(E):deg[e['a']].append(i);deg[e['b']].append(i)
_fence=fence;corin=corr.buffer(-.5);shapely.prepare(corin)
def fence(p0,p1,*a,**k):      # nothing runs out over a road
    l=LineString([tuple(p0),tuple(p1)])
    if not corin.intersects(l):return _fence(p0,p1,*a,**k)
    for g in getattr(l.difference(corin),'geoms',[l.difference(corin)]):
        if g.geom_type=='LineString' and g.length>1.:_fence(np.array(g.coords[0]),np.array(g.coords[-1]),*a,**k)
MARKS=dict(labels=[],spots={})
exec(open('g_marks.py').read());say('landmarks',len(placed));placed.append(PLOT);MARKS['party']=[float(PH['o'][0]),py,float(PH['o'][1]),math.atan2(*PH['n'])]
LM=unary_union(placed);shapely.prepare(LM)
# ---------------- real footprints, where the map has them
RECT=[];ODD=[];cn=0;nb_,lb,st,_=cv2.connectedComponentsWithStats(BLD,connectivity=4)
for q in range(1,nb_):
    x_,y_,w_,h_,a_=st[q];A_=a_*MPP**2
    if A_<30:continue
    cx,cz=w2(x_+w_/2,y_+h_/2)
    if not rcl.contains(Point(cx,cz)) or LM.contains(Point(cx,cz)) or cz<1215 or a_/(w_*h_)<.25:continue
    c_=np.pad((lb[y_:y_+h_,x_:x_+w_]==q).astype(np.uint8),2);zn=zone(cx,cz);rs=[];cn+=1
    for x,z,c,s_,a,b in SV.decomp(cv2.resize(c_,None,fx=1.25,fy=1.25,interpolation=0),(0,0)):u,v=SV.w2s(x,z);rs.append([*w2(float(u)/1.25-2+x_,float(v)/1.25-2+y_),c,s_,a/SV.S*MPP/1.25+.6,b/SV.S*MPP/1.25+.6])
    if A_>230 and zn!='res':
        cs_,_h=cv2.findContours(c_,cv2.RETR_EXTERNAL,cv2.CHAIN_APPROX_NONE);g_=cv2.approxPolyDP(max(cs_,key=cv2.contourArea),1.5,True)[:,0]
        if len(g_)>2:
            p=Polygon([w2(u-1.5+x_,v-1.5+y_) for u,v in g_]).buffer(.3,join_style=2).buffer(0).difference(corr.buffer(.4));p=max(getattr(p,'geoms',[p]),key=lambda g:g.area)
            if p.area>120:ODD.append((p,zn,rs if len(rs)==1 else None));continue
    RECT+=[(t,cn,len(rs)) for t in rs if t[4]*t[5]>14]
exec(grab('RP=lambda t:','RB=unary_union'));RECT=[t for t in RECT if not corr.contains(Point(t[0][0],t[0][1])) and not LM.intersects(RP(t[0]).buffer(-.9))]
RB=unary_union([RP(t).buffer(-.2) for t,_,_ in RECT if t[5]>1]+[p for p,_,_ in ODD]+[LM]);shapely.prepare(RB);say('real footprints',len(RECT),'large',len(ODD))
for p,zn,rs_ in ODD:
    if rs_ and rs_[0][4]*rs_[0][5]>140 and zn in('ind','field') and not corr.intersects(RP(rs_[0]).buffer(-.6)):shedroof(p,rs_[0])
    else:bigb(p,zn)
    placed.append(p.buffer(.6))
# ---------------- houses along the streets
stone_st=set()
bung={'Ribblesdale Drive','Waingate','Cedar Close','Maple Grove','Fell View','Yew Tree Avenue','Lynwood Avenue','Nook Crescent','Blackleach Avenue','Tunbrook Avenue','Moss Nook Drive'}
newb={'Hedgerow Drive','Combine Road','Hopper Close','Cradle Court','Hock Drive','Cotton Street','Villa Drive','Long Sight Road','The Hills','Pendle Hill Close','Lapwing Avenue','Swallow Grove','Parr Way','Starling Way','The Park','Betula Drive','Spout Lane','Alston Meadows','Oban Court','Smith Close','Old Station Close','Ploughmans Court','Alexander Place','Swallowfold','The Pastures','Douglas Lane','Salisbury Avenue','Swarbrick Avenue','Brindle Place','Crofts Drive','Silver Birches','Elston Green','Langden Fold','Carbis Avenue','Wood Top Avenue','Billington Court'}
class SVX:
    ridge_long=staticmethod(lambda x,z,ux,uz,l,w:(True,1.,0.));built=staticmethod(lambda *a:True)
_SV=SV;SV=SVX
hc=grab('corrT=corr;water=','# ---------------- station, bandstand');a=hc.index('# shops: every frontage');b=hc.index("print('real houses'");hc=hc[:a]+hc[b:];hc=hc[:hc.index("SB_=[q[1:4:2]")]
hc=re.sub(r"special=\{24:.*?\}","special={}",hc).replace("print('streets newer","None and print('streets newer").replace("newest={n_ for n_ in tl if cov.get(n_,0)/(2*tl[n_])<.13}","newest={n_ for n_ in tl if cov.get(n_,0)/(2*tl[n_])<.30}").replace("andT=w2(893,1140)","andT=(9e6,9e6)").replace("    if e['c']=='V' or l.length<12 or not e['urb']:continue\n","    if e['c']=='V' or l.length<12 or not e['urb'] or e['old'] and l.distance(ovb)>0:continue\n")
hc=hc.replace("                if free(R_) and (not scan or SV.built(x,z,-n_[0],-n_[1],w,8.)):","                if z>1212 and ck(x,z) in cells and free(R_):").replace("                if free(R_) and (not scan or SV.built(x,z,-n_[0],-n_[1],w,dt_)):","                if z>1212 and ck(x,z) in cells and free(R_):")
hc=hc.replace('(int(s/45)+i)%3==0','(int(s/45)+i)%6==0');exec(hc);SV=_SV;say('houses',real,dict(cnt));dress_shops(road.buffer(.6))
# ---------------- lamps, parked cars, name plates, paint
exec(grab('# street furniture\n','deg=defaultdict(list)').replace("'Berry Lane'","'-'"))
seen=set()
for nd,es in deg.items():
    if len(es)<3:continue
    for i in es:
        e,l=E[i],lines[i]
        if not e['n'] or (nd,e['n']) in seen or l.length<16 or e['c']=='V' or e['old']:continue
        seen.add((nd,e['n']));s=9. if e['a']==nd else l.length-9.;p,d=at(l,s)
        if e['b']==nd:d=-d
        o=e['w']/2+1.9;x,z=p.x-d[1]*o,p.y+d[0]*o
        if road.contains(Point(x,z)):continue
        w=max(.9,.115*len(e['n'])+.16);y=h1(x,z);f=F(x,z,d[1],-d[0],y,ck(x,z));boxx(f,-w/2,w/2,-.03,.02,.42,.70,'plain',(1.05,1.05,1.03),'detail',False)
        for a in(-w*.32,w*.32):boxx(f,a-.03,a+.03,-.04,.0,-.2,.60,'plain',(.12,.12,.12),'detail',False)
        q=f.P(0,.56,.035);MARKS['labels'].append([e['n'].upper(),round(q[0],2),round(q[1],2),round(q[2],2),round(math.atan2(*f.n),3),.20,.03,.03,.03,70])
exec(fdef('mark'));RDR=.11
mk=grab("for i,(e,l) in enumerate(zip(E,lines)):\n    ja=6.5","bl=[i for i,e in");exec(mk)
for x,z,r in RB_:
    c=(x,z);pts=[(x+math.cos(t)*r*.42,z+math.sin(t)*r*.42) for t in np.linspace(0,2*math.pi,17)[:-1]];yc=h1(x,z)-RDR+.10
    for j in range(16):a,b_=pts[j],pts[(j+1)%16];tri('ground2',ck(x,z),[(x,yc+.08,z),(b_[0],h1(*b_)-RDR+.035,b_[1]),(a[0],h1(*a)-RDR+.035,a[1])],[(0,0),(.1,0),(0,.1)],L['plain'],(.92,.92,.9))
bset=unary_union([p.buffer(1) for g in grid.values() for p in g]+placed);shapely.prepare(bset)
# ---------------- hedged fields: this is dairy country, hedges and old oaks rather than stone walls
occ=unary_union([corr.buffer(2.5),water.buffer(4),bset.buffer(3)]+[p.buffer(2) for k_ in Z for p in Z[k_] if k_ not in('water','scrub')]);shapely.prepare(occ);rh=random.Random(4)
def hedge(l,t=1.,hh=1.5,tr=.3,gap=.05):
    g=l.difference(occ)
    for q in getattr(g,'geoms',[g]):
        if q.geom_type!='LineString' or q.length<9:continue
        cs=list(q.segmentize(26).coords)
        for a,b_ in zip(cs,cs[1:]):
            if rh.random()<gap or ck(*a) not in cells:continue
            fence(a,b_,hh,'hedge',(.85,.9,.8),t=t)
            if rh.random()<tr:props['trees'].append([round(a[0],1),round(a[1],1),round(rh.uniform(.75,1.35),2),0 if rh.random()<.75 else 1])
area=rcl.buffer(-45);nh=0
for ang,sp in((.62,135),(2.16,175)):
    u=np.array([math.cos(ang),math.sin(ang)]);v=np.array([-u[1],u[0]]);c0=np.array([-2200,2900])
    for k in np.arange(-3200,3200,sp):
        k+=rh.uniform(-34,34);g=LineString([c0+u*t+v*(k+rh.uniform(-13,13)) for t in range(-3200,3201,130)]).intersection(area)
        for q in getattr(g,'geoms',[g]):
            if q.geom_type=='LineString' and q.length>20:hedge(q);nh+=1
for e,l in zip(E,lines):
    if e['c']=='V' or (e['urb'] and e['c']=='R'):continue
    for sd in(1,-1):
        g=l.offset_curve(sd*(e['w']/2+(1.9 if not e['urb'] else 2.7)))
        for q in getattr(g,'geoms',[g]):
            if e['urb']:
                for a,b in zip(np.arange(0,q.length,14),np.arange(14,q.length+14,14)):
                    m=q.interpolate((a+b)/2)
                    if zone(m.x,m.y)=='field' and zone(*(np.array([m.x,m.y])+rh.uniform(-1,1)))=='field':
                        t=substring(q,a,min(b,q.length))
                        if t.length>9 and not bset.intersects(t):
                            cs=list(t.coords);[fence(a_,b_,1.35,'hedge',(.85,.9,.8),t=.8) for a_,b_ in zip(cs,cs[1:])]
            else:
                oc=unary_union([corr.buffer(.8),bset]);t=q.difference(oc)
                for r_ in getattr(t,'geoms',[t]):
                    if r_.geom_type!='LineString' or r_.length<6:continue
                    cs=list(r_.segmentize(24).coords)
                    for a_,b_ in zip(cs,cs[1:]):
                        if rh.random()<.05:continue
                        fence(a_,b_,1.4,'hedge',(.85,.9,.8),t=.9)
                        if rh.random()<.2:props['trees'].append([round(a_[0],1),round(a_[1],1),round(rh.uniform(.8,1.3),2),0 if rh.random()<.8 else 1])
def scat(ps,den,s0,s1,near=None):
    av=unary_union([corr.buffer(2.6),bset.buffer(2.5),water.buffer(1)]+(MARKS['clear']));shapely.prepare(av)
    for p in ps:
        g=p.intersection(rcl.buffer(-40))
        if g.is_empty:continue
        x0,y0,x1,y1=g.bounds;n=int((x1-x0)*(y1-y0)*den);x=np.random.uniform(x0,x1,n);y=np.random.uniform(y0,y1,n);ok=contains_xy(g,x,y)&~contains_xy(av,x,y)
        for a,b in zip(x[ok],y[ok]):props['trees'].append([round(float(a),1),round(float(b),1),round(rh.uniform(s0,s1),2),rh.choice((0,0,0,1))])
scat(Z['wood'],.0115,.8,1.4);scat(Z['scrub'],.006,.5,1.);scat(Z['park']+Z['cem'],.0011,.8,1.3);scat(Z['res'],.0011,.4,.85)
for p in Z['cem']:
    q0=p.buffer(-2).difference(bset).difference(corr.buffer(2));x0,y0,x1,y1=p.bounds;shapely.prepare(q0)
    for x in np.arange(x0,x1,3.4):
        for z in np.arange(y0,y1,4.4):
            if q0.contains(Point(x,z)) and rh.random()<.6:f=F(x,z,.98,.2,h1(x,z),ck(x,z));boxx(f,-.35,.35,-.07,.07,-.3,rh.uniform(.6,1.2),'stone',(.7,.7,.7),'detail',False)
say('hedge lines',nh,'trees',len(props['trees']))
# ---------------- ground
G={'asphalt':[],'concrete':[p for k_ in('ret','com','ind') for p in Z[k_]],'lawn':[p for k_ in('res','sch','park','rec','pitch','cem') for p in Z[k_]]+MARKS['lawn'],'wood':Z['wood']+Z['scrub']+MARKS['rough']}
GU={k_:unary_union([p for p in v if not p.is_empty]) if v else Polygon() for k_,v in G.items()};GU['lawn']=GU['lawn'].buffer(.4)
for v in GU.values():shapely.prepare(v)
shapely.prepare(road);shapely.prepare(pav);shapely.prepare(water);shapely.prepare(carpk)
bl_=[road.boundary,pav.boundary,water.boundary,carpk.boundary]
for k_ in('concrete','lawn','wood'):
    if not GU[k_].is_empty:bl_.append(GU[k_].boundary.simplify(1.).difference(corr.buffer(.7)))
bl_=[q for g in bl_ for q in getattr(g,'geoms',[g]) if q.geom_type in('LineString','LinearRing') and q.length>.5]
def chop(q,n=160):c=list(q.coords);return [LineString(c[i:i+n+1]) for i in range(0,len(c)-1,n)]
bl_=[r for q in bl_ for r in chop(q)];bt=STRtree(bl_);tot=0;rsamp=np.array([p for l in lines for p in [l.interpolate(s).coords[0] for s in np.arange(2,l.length-1,5)]])
loop=grab("for i in range(-9,9):\n    for j in range(-9,9):","print('ground tris',tot)").replace("for i in range(-9,9):\n    for j in range(-9,9):\n        x0","for i,j in sorted(cells):\n    if True:\n        x0");exec(loop);say('ground tris',tot)
# ---------------- write
idx=[];nv=0;exec(grab("for key,sf in S.items():\n    if not(-9","print('verts'").replace("if not(-9<=key[0]<9 and -9<=key[1]<9):continue","if key not in cells:continue"));say('verts',nv,'chunks',len(idx))
wo=[]
for w,lv in zip(Z['water'],lev):c=np.array(w.buffer(1.5).simplify(1).exterior.coords)[:-1];T=TR.triangulate(dict(vertices=c,segments=[[i,(i+1)%len(c)] for i in range(len(c))]),'p');wo.append(dict(y=round(lv,2),v=[round(float(q),1) for q in T['vertices'].ravel()],t=[int(q) for q in T['triangles'].ravel()]))
tb=defaultdict(list);tr=np.array([[t[0],t[1]] for t in props['trees']]);hh=hs(tr[:,0],tr[:,1]);cb=corr.buffer(.6);shapely.prepare(cb)
for t,h_ in zip(props['trees'],hh):
    if ck(t[0],t[1]) in cells and not cb.contains(Point(t[0],t[1])) and not PLOT.contains(Point(t[0],t[1])):tb[ck(t[0],t[1])].append([t[0],round(float(h_)-.1,2),t[1],t[2],t[3]])
pk=[p for p in props['park'] if ck(p[0],p[1]) in cells and not PLOT.contains(Point(p[0],p[1]))];pk=[[p[0],round(h1(p[0],p[1]),2),p[1],p[2]] for p in pk]
MARKS={k:v for k,v in MARKS.items() if k not in('clear','lawn','rough')}
json.dump(dict(chunk=CH,chunks=idx,trees={f'{k[0]}_{k[1]}':v for k,v in tb.items()},park=pk,water=wo,signs=props['signs'],lamps=[p for p in props['lamps'] if ck(p[0],p[2]) in cells],marks=MARKS,drop=[list(c) for c in sorted(OV)]),open(OUT+'world.json','w'),default=float)
order=sorted(cells);T=np.zeros((len(order),41,41),np.uint16);Gc=np.zeros((len(order),50,50),np.uint8);gw,gh=int((X1-X0)/4),int((Z1-Z0)/4);gm=np.full((gh,gw),2,np.uint8)
def fp(g,v):
    for p in getattr(g,'geoms',[g]):
        if p.geom_type=='Polygon' and not p.is_empty:cv2.fillPoly(gm,[((np.array(p.exterior.coords)-[X0,Z0])/4*16).round().astype(np.int32)],v,shift=4)
# lawns and roads have holes in them, so they are sampled point by point instead
gx_,gz_=np.meshgrid(X0+(np.arange(gw)+.5)*4,Z0+(np.arange(gh)+.5)*4);gm[contains_xy(GU['lawn'],gx_,gz_)]=1;gm[contains_xy(GU['concrete'],gx_,gz_)|contains_xy(carpk,gx_,gz_)|contains_xy(corr.buffer(1.),gx_,gz_)]=0;gm[contains_xy(bset,gx_,gz_)|contains_xy(water.buffer(2),gx_,gz_)|contains_xy(PLOT,gx_,gz_)]=0
for q,(i,j) in enumerate(order):
    a,b_=int((i*CH-X0)/5),int((j*CH-Z0)/5);T[q]=np.round((H[b_:b_+41,a:a+41]+20)*64).astype(np.uint16);a,b_=int((i*CH-X0)/4),int((j*CH-Z0)/4);Gc[q]=gm[b_:b_+50,a:a+50]
(T.astype(np.float32)/64-20).astype(np.float32).tofile(OUT+'height.bin');Gc.tofile(OUT+'ground.bin');json.dump([[int(a),int(b)] for a,b in order],open(OUT+'cells.json','w'))
E2=[e for e in E if not e['old']]
json.dump(dict(join={'0':j0},nodes=[[a[0],round(h1(*a)-RDR,2),a[1]] for a in NN],edges=[dict(n=e['n'],c=e['c'],w=e['w'],u=int(e['urb']),a=e['a'],b=e['b'],p=[c for (x,z) in e['p'] for c in(x,round(h1(x,z)-RDR,2),z)]) for e in E2]),open(OUT+'roads.json','w'))
# the country round about, every 50 m
fx,fz=np.meshgrid(np.arange(-5200,401,50.),np.arange(1000,6001,50.));C.ground(fx,fz).astype(np.float32).tofile(OUT+'far.bin')
# ---------------- pause map
import cairocffi as CC
x0,z0,x1,z1=-4200,1200,0,4600;sc=.5;sf=CC.ImageSurface(CC.FORMAT_ARGB32,int((x1-x0)*sc),int((z1-z0)*sc));c=CC.Context(sf);c.scale(sc,sc);c.translate(-x0,-z0);exec(grab('def fill(g,col)',"c.set_source_rgb(.23").replace('C.','CC.'))
c.set_source_rgb(.23,.27,.22);c.paint();fill(GU['lawn'],(.28,.33,.27));fill(unary_union(Z['res']),(.27,.28,.30));fill(GU['concrete'],(.31,.31,.34));fill(GU['wood'],(.17,.25,.17));fill(water,(.22,.36,.48));fill(bset.buffer(-1),(.40,.41,.44));fill(road.buffer(1.8),(.10,.11,.12));fill(road.buffer(.4),(.80,.81,.83));fill(unary_union([l.buffer(e['w']/2+.6) for e,l in zip(E,lines) if e['c']=='A']),(.95,.82,.45));sf.write_to_png(OUT+'map.png');say('done')

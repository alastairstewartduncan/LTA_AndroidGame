# Grimsargh's landmarks, placed from the map. Runs inside g4_build.py. J(x,y) reads a point off the village plan, O(x,y) off the overview.
O=lambda x,y:(C.F['x0']+x/.42*MPP,C.F['z0']+y/.42*MPP);MARKS['clear']=[];MARKS['lawn']=[];MARKS['rough']=[]
def label(t,x,y,z,ry,size,col=(.95,.93,.85),far=120):MARKS['labels'].append([t,round(x,2),round(y,2),round(z,2),round(ry,3),size,*col,far])
rad=lambda f:math.atan2(f.n[0],f.n[1])
def front(x,z):       # nearest road and the way from here to it
    l=min(lines,key=lambda l:l.distance(Point(x,z)));p=l.interpolate(l.project(Point(x,z)));v=np.array([p.x-x,p.y-z]);return v/np.linalg.norm(v)
def frame(x,z,n,w,d):
    hh=[h1(x+n[1]*a+n[0]*b,z-n[0]*a+n[1]*b) for a in(-w/2,0,w/2) for b in(0,-d)];return F(x,z,n[0],n[1],max(hh)+.12,ck(x,z)),min(hh)-max(hh)-.7
def own(f,a,b,d):placed.append(Polygon([f.P(-a,0,b)[::2],f.P(a,0,b)[::2],f.P(a,0,-d)[::2],f.P(-a,0,-d)[::2]]))
def hall(x,z,n,w,d,he,wm,wc,rm,name,sub='',rise=None,win='win_wide',door=(.10,.18,.30)):
    f,lo=frame(x,z,n,w,d);SURR[0]=int(wm!='brick')
    for a in((-w/2,0,w/2,0),(w/2,0,w/2,-d),(w/2,-d,-w/2,-d),(-w/2,-d,-w/2,0)):wall(f,*a,lo,he,wm,wc)
    gable(f,-w/2,w/2,-d,0,he,rise or d*.27,rm,(1,1,1),wm,wc,ov=.35);dec(f,0,.02,1.9,2.3,0,L['door'],door,em=0.);k=int((w/2-1.6)/2.6)
    for i in range(k):
        for s in(-1,1):
            a=s*(2.6+i*2.6);dec(f,a,.9,1.9,1.4,0,L[win]);dec(f,a,.9,1.9,1.4,-d,L[win],side='b')
            if he>4.6:dec(f,a,3.55,1.5,1.35,0,L['win_sash']);dec(f,a,3.55,1.5,1.35,-d,L['win_sash'],side='b')
    sw=max(3.,.30*len(name));boxx(f,-sw/2,sw/2,0,.10,2.52,3.12,'plain',(.10,.16,.14),'detail',False);q=f.P(0,2.82,.13);label(name,*q,rad(f),.40)
    if sub:q=f.P(0,2.42,.13);label(sub,*q,rad(f),.16,(.2,.2,.2),30)
    rd_=min(40.,max(1.,LineString([f.P(0,0,0)[::2],f.P(0,0,60)[::2]]).intersection(corr).distance(Point(*f.P(0,0,0)[::2])) if LineString([f.P(0,0,0)[::2],f.P(0,0,60)[::2]]).intersects(corr) else 1.)-.4);own(f,w/2+1.4,rd_,d+.6)
    if rd_>3:drape(f,-w/2-.6,w/2+.6,.2,rd_,'asphalt' if rd_>9 else 'flags',(1,1,1),.03)
    return f
def post(x,z,n,t,w=2.6,col=(.05,.20,.12)):
    f=F(x,z,n[0],n[1],h1(x,z),ck(x,z))
    for a in(-w*.42,w*.42):boxx(f,a-.05,a+.05,-.05,.05,-.4,2.3,'plain',(.5,.5,.5),'detail',False)
    boxx(f,-w/2,w/2,-.04,.05,1.3,2.3,'plain',col,'detail',False)
    for i,s in enumerate(t):
        for sd in((1,) ):q=f.P(0,2.02-i*.38,.09);label(s,*q,rad(f),.34 if i==0 else .19)
    placed.append(Point(x,z).buffer(1.2))
# --- St Michael's: sandstone, slate, west tower
c=O(780,1187);church_(c,-.17,23,8.4,5.6,15.5,'St Michael');placed.append(Polygon([(c[0]-24,c[1]-15),(c[0]+34,c[1]-15),(c[0]+34,c[1]+15),(c[0]-24,c[1]+15)]).difference(corr.buffer(.3)));MARKS['spots']['church']=[c[0],h1(*c),c[1]]
# --- Our Lady and St Michael RC, Alston Lane
c=O(1478,684);f=hall(c[0],c[1],front(*O(1470,676)),12,22,5.2,'stone',(.95,.93,.9),'slate','OUR LADY & ST MICHAEL',rise=4.2,win='win_gothic',door=(.3,.16,.08))
# --- the green: cricket square, pavilion, swings, benches
g=O(701,868);y=h1(*g);f=F(g[0],g[1],.94,.34,y,ck(*g));drape(f,-1.6,1.6,-11,11,'lawn',(1.35,1.3,.85),.02)
for b in(-10,10):
    for a in(-.12,0,.12):boxx(F(*f.P(a,0,b)[::2],.94,.34,h1(*f.P(a,0,b)[::2]),f.k),-.02,.02,-.02,.02,0,.72,'plain',(.9,.78,.5),'detail',False)
MARKS['clear'].append(Point(*g).buffer(52));MARKS['spots']['green']=[g[0]+34,h1(g[0]+34,g[1]+6),g[1]+6]
hall(*J(130,222),np.array([-.95,.3]),12,7,3.0,'render',(1,1,.97),'tile','GRIMSARGH CRICKET CLUB',door=(.1,.3,.18))
px,pz=J(88,242);MARKS['clear'].append(Point(px,pz).buffer(17))
f=F(px,pz,0,1,h1(px,pz),ck(px,pz))
for a0,col in((-5,(.75,.1,.08)),(4,(.08,.3,.6))):
    for a in(a0-2.4,a0+2.4):
        for b in(-.9,.9):quad('shell',f.k,*[f.P(p,h_,q) for p,h_,q in((a-.05,-.1,b),(a+.05,-.1,b),(a+.05,2.4,0),(a-.05,2.4,0))],[(0,0),(.1,0),(.1,1),(0,1)],L['plain'],col);quad('shell',f.k,*[f.P(p,h_,q) for p,h_,q in((a+.05,-.1,b),(a-.05,-.1,b),(a-.05,2.4,0),(a+.05,2.4,0))],[(0,0),(.1,0),(.1,1),(0,1)],L['plain'],col)
    boxx(f,a0-2.45,a0+2.45,-.05,.05,2.35,2.45,'plain',col,'detail',False)
    for s in(-1.1,1.1):
        for k in(-.22,.22):boxx(f,a0+s+k-.012,a0+s+k+.012,-.012,.012,.5,2.36,'plain',(.3,.3,.3),'detail',False)
        boxx(f,a0+s-.26,a0+s+.26,-.1,.1,.46,.51,'plain',(.05,.05,.05),'detail',False)
boxx(f,-1.2,-.2,-5.4,-4.6,0,1.9,'plain',(.85,.65,.1));quad('shell',f.k,f.P(-1.1,.12,-1.2),f.P(-.3,.12,-1.2),f.P(-.3,1.9,-4.6),f.P(-1.1,1.9,-4.6),[(0,0),(1,0),(1,1),(0,1)],L['plain'],(.75,.75,.78),coll=True)
placed.append(Point(*f.P(-.7,0,-3.4)[::2]).buffer(3.4))
# --- the middle of the village
hall(*J(588,270),front(*J(588,270)),19,10.5,5.2,'render',(1.02,1.02,.98),'slate','THE PLOUGH','Real ales  -  Good food',win='win_sash',door=(.08,.09,.1))
hall(*J(500,340),front(*J(500,340)),13,11,4.9,'brick',(1,1,1),'slate','GRIMSARGH CLUB')
hall(*J(893,330),np.array([0.1,-1.]),21,16,3.7,'brick',(1.02,.96,.9),'tile','GRIMSARGH VILLAGE HALL',rise=3.2,door=(.12,.3,.2));MARKS['spots']['hall']=[J(893,300)[0],0,J(893,300)[1]]
def shops(x,y,ids,fl=2):
    p=J(x,y);n=front(*p);r=np.array([n[1],-n[0]])
    for i,s in enumerate(ids):
        q=np.array(p)+r*(i-(len(ids)-1)/2)*6.;terrace(q[0],q[1],n[0],n[1],6.,900+i*17+x,s,fl,d=8.8,ends=(i==0,i==len(ids)-1));placed.append(Polygon([q+r*a+n*b for a,b in((-3.05,.3),(3.05,.3),(3.05,-9.2),(-3.05,-9.2))]))
shops(474,337,(26,5));shops(372,341,(2,));shops(474,303,(4,0));post(*J(412,344),front(*J(412,344)),['PHARMACY'],2.,(.03,.35,.16))
# --- schools' names, wetlands, parish signs
post(*O(803,1062),front(*O(803,1062)),["ST MICHAEL'S","Church of England Primary School"],3.2,(.08,.12,.32));post(*O(1492,658),front(*O(1492,658)),['ALSTON LANE','Catholic Primary School'],3.,(.30,.06,.10))
wx,wz=O(1030,868);post(wx,wz,front(wx,wz),['GRIMSARGH','Wetlands nature reserve'],2.8)
MARKS['spots']['wet']=[*O(1028,800)[:1],0,O(1028,800)[1]]
fen=Polygon([O(*p) for p in((1232,742),(1300,722),(1316,776),(1244,800))]);MARKS['rough'].append(fen);MARKS['clear'].append(fen.buffer(3));rr=random.Random(5)
for _ in range(900):      # reeds
    x0,z0,x1,z1=fen.bounds;x,z=rr.uniform(x0,x1),rr.uniform(z0,z1)
    if not fen.contains(Point(x,z)):continue
    t=rr.uniform(0,3.14);w=rr.uniform(.5,1.1);hh_=rr.uniform(1.1,1.9);y=h1(x,z);c_,s_=math.cos(t)*w,math.sin(t)*w;P4=[(x-c_,y-.1,z-s_),(x+c_,y-.1,z+s_),(x+c_*.8,y+hh_,z+s_*.8),(x-c_*.8,y+hh_,z-s_*.8)];cc=rr.choice([(.72,.66,.38),(.60,.62,.30),(.80,.72,.46)])
    for q in(P4,[P4[1],P4[0],P4[3],P4[2]]):quad('detail',ck(x,z),*q,[(0,0),(w,0),(w,-hh_/1.5),(0,-hh_/1.5)],L['hedge'],cc)
for w in Z['water']:
    if w.area>6000:MARKS['clear'].append(w.buffer(11))
def on_road(nm,s,side=1,off=2.6):
    l=max((l for e,l in zip(E,lines) if e['n']==nm and not e['old']),key=lambda l:l.length);return l
pr=[(e,l) for e,l in zip(E,lines) if e['n']=='Preston Road' and not e['old']]
for (x,y),s in(((1342,775),1),((813,1318),-1)):       # as you drive in from Longridge, and from Preston
    p0=O(x,y);e,l=min(pr,key=lambda t:t[1].distance(Point(*p0)));q=l.interpolate(l.project(Point(*p0)));a=l.interpolate(max(0,l.project(q)-2));b=l.interpolate(l.project(q)+2);u=np.array([b.x-a.x,b.y-a.y]);u/=np.linalg.norm(u);u=u if (u@(np.array(O(960,900))-p0))>0 else -u
    left=np.array([u[1],-u[0]]);z_=np.array([q.x,q.y])+left*(e['w']/2+3.1);post(z_[0],z_[1],-u,['GRIMSARGH','Please drive carefully'],3.4,(.96,.96,.94));[MARKS['labels'][-i].__setitem__(slice(6,9),[.05,.05,.05]) for i in(1,2)]
# --- the roads out are shut at the edge of the map
for n_,g in deg.items():
    if len(g)!=1:continue
    e,l=E[g[0]],lines[g[0]]
    if e['old'] or e['n'] not in('Preston Road','Whittingham Lane','Elston Lane','Pinfold Lane'):continue
    at0=e['a']==n_
    if at0 and n_==0:continue
    p,d=at(l,3. if at0 else l.length-3.);d=d if at0 else -d;f=F(p.x,p.y,d[0],d[1],h1(p.x,p.y)-.1,ck(p.x,p.y))
    for i in range(-3,4):boxx(f,i*1.12-.5,i*1.12+.5,-.22,.22,-.1,.85,'plain',(.85,.10,.06) if i%2 else (.95,.95,.93))
    boxx(f,-1.1,1.1,-.05,.05,.95,1.65,'plain',(.80,.06,.05),'detail',False);q=f.P(0,1.30,.08);label('ROAD CLOSED',*q,rad(f),.30,(1,1,1));print('shut',e['n'])
# --- Mayhem Lodge, the party house on Carbis Avenue. Invented: no real house is copied. Rooms, crowd and guns are built in party.gd
def party():
    SURR[0]=0;f=F(PH['o'][0],PH['o'][1],PH['n'][0],PH['n'][1],py,ck(*PH['o']));W2,Dp,he=7.5,11.,5.35;br,rn=(.98,.94,.90),(1.03,1.03,1.0);lo=-.8
    def seg(b0,sd,ops):      # one long wall with openings [a0,a1,top] left out of it; sd=1 front, -1 back
        a=-W2;P=lambda x0,x1,h0,h1,m,c:wall(f,*((x0,b0,x1,b0) if sd>0 else (x1,b0,x0,b0)),h0,h1,m,c,ao=False)
        for o0,o1,tp in ops:P(a,o0,lo,2.75,'brick',br);P(o0,o1,tp,2.75,'brick',br);a=o1
        P(a,W2,lo,2.75,'brick',br);P(-W2,W2,2.75,he,'render',rn)
    seg(0,1,[(-1.,1.,2.4)]);seg(-Dp,-1,[(-6.2,-1.2,2.45)])
    for a0,b0,a1,b1 in((W2,0,W2,-Dp),(-W2,-Dp,-W2,0)):wall(f,a0,b0,a1,b1,lo,2.75,'brick',br,ao=False);wall(f,a0,b0,a1,b1,2.75,he,'render',rn,ao=False)
    gable(f,-W2,W2,-Dp,0,he,3.1,'tile',(.55,.58,.62),'render',rn,ov=.45,fc=(.10,.10,.11));chim(f,W2-1.,-Dp/2,he+2.7,'brick',br)
    for a in(-5.4,-3.,3.2,5.6):dec(f,a,.85,2.0,1.45,0,L['win_wide'],em=.95);dec(f,a,3.4,1.9,1.4,0,L['win_wide'],em=.95);dec(f,a,3.4,1.7,1.3,-Dp,L['win_wide'],side='b',em=.95)
    dec(f,0,3.3,2.2,1.6,0,L['win_wide'],em=.95);boxx(f,-1.6,1.6,0,1.5,2.52,2.68,'plain',(.10,.10,.11),'detail',True)
    for a in(-1.5,1.5):boxx(f,a-.07,a+.07,1.32,1.46,-.3,2.52,'plain',(.10,.10,.11))
    boxx(f,-2.6,2.6,0,2.2,lo,.10,'concrete',(.8,.8,.78),top='flags',tc=(1,1,1))
    drape(f,-12.6,12.6,.25,10.95,'blockpave',(.95,.92,.9),.03);drape(f,-13.4,13.4,-Dp-9.5,-Dp-.02,'flags',(1,1,1),.05)
    G_=lambda a,b:(f.P(a,0,b)[0],f.P(a,0,b)[2])
    for p,q in((( -13.8,-1.),(-13.8,-32.6)),((13.8,-32.6),(13.8,-1.)),((-13.8,-32.6),(13.8,-32.6)),((-13.8,-1.),(-7.6,-1.)),((7.6,-1.),(13.8,-1.))):fence(G_(*p),G_(*q),1.8,'timber',t=.07)
    for s in(-1,1):
        fence(G_(s*13.8,-1.),G_(s*13.8,9.6),.75,'brick',br,t=.24);boxx(f,s*13.6-.3,s*13.6+.3,9.5,10.1,-.4,1.7,'brick',br);boxx(f,s*13.6-.38,s*13.6+.38,9.42,10.18,1.7,1.84,'concrete',(.85,.83,.78))
    fence(G_(-13.4,9.8),G_(-9.2,9.8),.75,'brick',br,t=.24);fence(G_(9.2,9.8),G_(13.4,9.8),.75,'brick',br,t=.24)
    q=f.P(0,2.98,.10);label('MAYHEM LODGE',*q,rad(f),.42,(1.,.82,.35),70)
    MARKS['lawn'].append(PLOT)
party()

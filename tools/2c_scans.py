"""Real scanned surfaces (CC0: Poly Haven, ambientCG) over the drawn layers. Run after 2_textures.py.
Each entry: scan, metres the scan covers, target mean colour, saturation kept, contrast. The shader reads metres/tile from layers.json -> layer_scale."""
import cv2,numpy as np,json,os
S=1024;SRC='/home/claude/dl/scan/src/';OUT='/home/claude/dl/tex';OLD='/home/claude/dl/tex_old'
J=json.load(open('layers.json'));names=[n for n in J['layers'] if n not in('rock','bark','moss','rubble','ashlar')]
SC={'stone':3.,'brick':1.35,'render':2.,'slate':2.4,'tile':2.4,'drystone':2.,'hedge':1.5,'concrete':3.,'lawn':3.,'pasture':5.,'asphalt':4.,'flags':2.4,'gravel':2.,'blockpave':2.,'rubble':3.,'ashlar':3.}
def rd(n,k,S=S):
    p=f'{SRC}{n}/{k}.jpg'
    if not os.path.exists(p):return None
    a=cv2.imread(p);h,w=a.shape[:2]
    if h!=w:a=np.concatenate([a,a],0 if h<w else 1)
    return cv2.resize(a,(S,S),interpolation=cv2.INTER_AREA).astype(np.float32)/255
def noise(f,seed,oct=4):
    r=np.random.RandomState(seed);o=np.zeros((S,S),np.float32);a=1
    for i in range(oct):
        k=int(f*2**i);g=np.pad(r.rand(k,k).astype(np.float32),((2,3),(2,3)),mode='wrap');X=(np.arange(S)+.5)/S*k+1.5;mx,my=np.meshgrid(X.astype(np.float32),X.astype(np.float32));o+=a*cv2.remap(g,mx,my,cv2.INTER_CUBIC);a*=.55
    return (o-o.mean())/o.std()
def flat(a,s=90,k=.75):    # take out broad light/dark patches, so repeats don't show
    p=np.pad(a,((S//4,)*2,(S//4,)*2,(0,0)),mode='wrap');q=cv2.resize(p,None,fx=.125,fy=.125,interpolation=cv2.INTER_AREA);q=cv2.GaussianBlur(q,(0,0),s/8);q=cv2.resize(q,(p.shape[1],p.shape[0]),interpolation=cv2.INTER_LINEAR)[S//4:-S//4,S//4:-S//4]
    return a*(1-k+k*a.mean((0,1))/np.maximum(q,.02))
def grade(a,rgb,sat=1.,con=1.):
    t=np.array(rgb[::-1],np.float32)/255;m=a.mean((0,1));g=a.mean(2,keepdims=True);a=g/g.mean()*t+ (a/m-g/g.mean())*t*sat*1.
    return np.clip((np.maximum(a,0)/t)**con*t,0,1)
def scan(n,rgb,sat=.8,con=1.,ao=.6,fl=.7,nk=1.,rk=1.):
    c,nm,r,o=rd(n,'c'),rd(n,'n'),rd(n,'r'),rd(n,'o')
    if o is not None:c=c*(1-ao+ao*o)
    c=grade(flat(c,k=fl),rgb,sat,con);nxy=np.clip((nm[...,[2,1]]-.5)*nk+.5,0,1);return [c,nxy,np.clip(r[...,0]*rk,.05,1)]
def mixl(a,b,m):m=m[...,None];return [a[0]*(1-m)+b[0]*m,a[1]*(1-m)+b[1]*m,a[2]*(1-m[...,0])+b[2]*m[...,0]]
def sst(x,a,b):x=np.clip((x-a)/(b-a),0,1);return x*x*(3-2*x)
extra={};order=list(names)
def put(n,l,metres):
    if n not in order:order.append(n)
    i=order.index(n);c,nn,r=l;cv2.imwrite(f'{OUT}/a{i:02d}.png',(np.clip(c,0,1)*255).astype(np.uint8));cv2.imwrite(f'{OUT}/n{i:02d}.png',(np.dstack([r,nn[...,1],nn[...,0],np.zeros((S,S),np.float32)]).clip(0,1)*255).astype(np.uint8));extra[n]=round(SC.get(n,metres)/metres,4);print(n,i,extra[n],(c.mean((0,1))[::-1]*255).round())
moss=scan('Moss002',(78,92,36),.9);n1=noise(5,1);n2=noise(9,2);n3=noise(3,3)
# road: coarse aggregate from one scan, wear and hairline cracks from another
a=scan('Asphalt031',(78,79,80),.3,1.25,nk=1.2);b=rd('Asphalt024B','c');b=cv2.GaussianBlur(b,(0,0),1.2).mean(2);a[0]*=(b/b.mean())[...,None]**.8;put('asphalt',a,3.2)
a=scan('PavingStones028',(136,132,122),.12,1.12,nk=1.2);sl=np.clip(noise(4,8),-1.5,1.5);a[0]*=(1+.05*sl)[...,None];put('flags',a,2.4)
put('concrete',scan('Concrete034',(150,147,140),.5,1.2),2.)
g1,g3,g4=scan('Grass001',(82,98,44),.9,1.12),scan('Grass003',(86,98,46),.9,1.12),scan('Grass004',(100,112,54),.95,1.15)
put('lawn',mixl(g1,g3,sst(n1,-.4,1.)),1.5)
gr=scan('Ground037',(112,118,64),.8,1.1);put('pasture',mixl(mixl(g4,g3,sst(n1,.1,1.1)),gr,sst(n3,.7,1.6)*.75),2.4)

put('gravel',scan('gray_rocks',(122,112,96),.8,1.1),.95)
# Longridge walls, after the conservation area appraisal: squared local sandstone in courses, sooty in patches; cottages of rubble with thick lime joints; fine ashlar
soot=sst(noise(5,11),.3,1.7)[...,None]*.16;grain=noise(110,71,2)[...,None]*.035
a=scan('rock_wall_08',(166,152,128),.38,.86,.6,nk=1.2);a[0]=np.clip(a[0]*(1-soot)*(1+grain),0,1);put('stone',a,2.7)
a=scan('castle_wall_slates',(164,150,124),.5,.84,.6,nk=1.15);a[0]=np.clip(a[0]*(1-soot*.8),0,1);put_=a
a=scan('stacked_stone_wall',(124,117,102),.3,1.15,.9,nk=1.35);m_=sst(n1+.4*noise(40,21),1.0,1.7)*.75;put('drystone',mixl(a,moss,m_),2.1)
put('brick',scan('brick_wall_006',(138,80,64),.75,1.05,.7,nk=1.1),2.0)
# render: fine roughcast, rain streaks and a breath of green
a=scan('white_stucco_02',(222,219,208),.5,1.12,.5,nk=1.6);w=rd('worn_mossy_plasterwall','c').mean(2);w=cv2.GaussianBlur(w,(0,0),2);w=np.clip(w/w.mean(),.5,1.1);a[0]*=(w**.16)[...,None];put('render',a,2.)
a=scan('RoofingTiles003',(92,94,102),.8,.8,.6,nk=1.3);lich=sst(noise(16,31)+.5*noise(60,32),1.5,2.3)[...,None]*.45;a[0]=a[0]*(1-lich)+np.array([100,132,130],np.float32)/255*lich;a[2]=np.clip(a[2]*1.05,.35,1);put('slate',mixl(a,moss,sst(n2+.5*noise(50,33),1.6,2.3)*.45),2.7)
put('tile',scan('clay_roof_tiles_03',(116,76,62),.55,1.05,.8),2.4)
put('blockpave',scan('PavingStones046',(118,104,96),.7,1.3,.9,nk=1.35),2.2)
# hedge: real leaves laid over each other
c,al=rd('LeafSet024','c',1536),rd('LeafSet024','a',1536)[...,0];im=np.zeros((S,S,3),np.float32);im[:]=(.05,.09,.07);hh=np.zeros((S,S),np.float32);r=np.random.RandomState(4);N=5200
tiles=[(c[y*512:(y+1)*512,x*512:(x+1)*512],al[y*512:(y+1)*512,x*512:(x+1)*512]) for x in range(3) for y in range(3)]
for i in range(N):
    t,a_=tiles[r.randint(9)];z=int(r.uniform(38,64));M=cv2.getRotationMatrix2D((256,256),r.uniform(0,360),z/512);M[:,2]+=z/2-256;q=cv2.warpAffine(t,M,(z,z),flags=cv2.INTER_AREA);k=cv2.warpAffine(a_,M,(z,z),flags=cv2.INTER_AREA)[...,None];v=(.18+.82*(i/N)**1.3)*r.uniform(.75,1.15);x,y=r.randint(0,S,2);iy=(np.arange(z)+y)%S;ix=(np.arange(z)+x)%S
    gg=np.ix_(iy,ix);sh=im[gg]*(1-.35*k);im[gg]=sh*(1-k)+q*v*k;hh[gg]=hh[gg]*(1-k[...,0])+i/N*k[...,0]+0*hh[gg]
h=cv2.GaussianBlur(hh,(0,0),1.5)*7;nx=-(np.roll(h,-1,1)-np.roll(h,1,1));ny=np.roll(h,-1,0)-np.roll(h,1,0);l=1/np.sqrt(nx*nx+ny*ny+1);put('hedge',[grade(im,(58,70,34),.9),np.dstack([nx*l*.5+.5,ny*l*.5+.5]),np.full((S,S),.7,np.float32)],1.0)
put('rock',scan('Rock030',(112,112,108),.6,1.2),3.);put('bark',scan('Bark001',(96,90,78),.6,1.1),1.);put('moss',moss,1.);put('rubble',put_,3.);put('ashlar',scan('medieval_blocks_03',(176,162,136),.6,1.05,.7),2.4)
J['layers']=order;J['layer_scale']=[extra.get(n,1.) for n in order];json.dump(J,open('layers.json','w'));print(len(order))
open('../game/shaders/layers.gdshaderinc','w').write('const float LS[%d] = float[](%s);\n'%(len(order),', '.join('%.4f'%v for v in J['layer_scale'])))
g=[cv2.resize(cv2.imread(f'{OUT}/a{order.index(n):02d}.png'),(300,300),interpolation=3) for n in extra]
while len(g)%7:g.append(g[0]*0)
cv2.imwrite('/tmp/mat.jpg',np.vstack([np.hstack(g[i:i+7]) for i in range(0,len(g),7)]))

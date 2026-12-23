"""Real Longridge: building footprints (OS OpenMap Local), roof lines and vegetation (EA LiDAR), ground heights (Terrain Tiles)."""
import cv2,numpy as np,math,os
from scipy.ndimage import map_coordinates,maximum_filter,uniform_filter,label
R='/home/claude/dl/geo/'
OX,OY,MPP=1485.75,1437.49,0.8862837
X0,Y0=16533060,10798750                    # web-mercator z17 pixel of the survey images' corner
GX,GY,K=16533105.608,10798761.166,1.2562814  # z17 pixel of the street map's corner, z17 px per map px
S=MPP/K                                    # metres per survey pixel
def s2w(u,v):return ((np.asarray(u,float)+X0-GX)/K-OX)*MPP,((np.asarray(v,float)+Y0-GY)/K-OY)*MPP
def w2s(x,z):return (np.asarray(x,float)/MPP+OX)*K+GX-X0,(np.asarray(z,float)/MPP+OY)*K+GY-Y0
_h=np.load(R+'h14.npy')
def ground(x,z):
    u,v=w2s(x,z);return map_coordinates(_h,[(v+Y0)/8-5272*256-.5,(u+X0)/8-8072*256-.5],order=1,mode='nearest')
def footprints(road_mask):
    """road_mask(u,v image) -> list of rectangles (cx,cz,ux,uz,L,W, touches_road) in metres, plus raw components for odd shapes"""
    M=cv2.imread(R+'os.png').astype(int)
    b=(np.abs(M-np.array([186,216,250])).sum(2)<48)&(M[...,1]<229)&(M[...,0]>158);b=b.astype(np.uint8)
    lum=M.sum(2);unk=((M.min(2)>=253)|(lum<560)).astype(np.uint8);b=cv2.morphologyEx(b,cv2.MORPH_OPEN,np.ones((3,3),np.uint8))
    n,lb,st,_=cv2.connectedComponentsWithStats(b,connectivity=4)
    b=np.isin(lb,np.flatnonzero(st[:,4]>=14)&~0).astype(np.uint8);b[lb==0]=0
    cl=cv2.morphologyEx(b,cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(17,17)))
    fill=cl&unk&(1-road_mask);b2=cv2.morphologyEx(b|fill,cv2.MORPH_OPEN,np.ones((3,3),np.uint8))|b      # street names printed over buildings
    return b2
def decomp(comp,off):
    """cover a component with oriented rectangles: rotate to its main axis, then peel off the largest boxes"""
    ys,xs=np.nonzero(comp);cs,_=cv2.findContours(comp,cv2.RETR_EXTERNAL,cv2.CHAIN_APPROX_NONE);c=max(cs,key=cv2.contourArea)
    (cx,cy),(w,h),a=cv2.minAreaRect(c);w+=1;h+=1;area=len(xs)
    out=[]
    if area/(w*h)>.80:out=[(cx,cy,w,h,math.radians(a))]
    else:
        ar=math.radians(a);D=int(math.hypot(*comp.shape))+8;T=np.array([[math.cos(ar),math.sin(ar),D/2-cx*math.cos(ar)-cy*math.sin(ar)],[-math.sin(ar),math.cos(ar),D/2+cx*math.sin(ar)-cy*math.cos(ar)]])
        r=(cv2.warpAffine(comp*255,T,(D,D),flags=cv2.INTER_LINEAR)>120).astype(np.uint8);left=r.copy();tot=r.sum()
        for _ in range(7):
            B=(0,);H=np.zeros(D,int)
            for y in range(D):
                H=np.where(left[y]>0,H+1,0);stk=[]
                for x in range(D+1):
                    hh=H[x] if x<D else 0;s0=x
                    while stk and stk[-1][1]>=hh:
                        s0,q=stk.pop();A=q*(x-s0)
                        if A>B[0]:B=(A,s0,y-q+1,x-s0,q)
                    stk.append((s0,hh))
            if B[0]<max(26,.07*tot) or min(B[3],B[4])<5:break
            _,x,y,w,h=B;left[max(0,y-1):y+h+1,max(0,x-1):x+w+1]=0;u,v=x+w/2-D/2,y+h/2-D/2
            out.append((cx+u*math.cos(ar)-v*math.sin(ar),cy+u*math.sin(ar)+v*math.cos(ar),w,h,ar))
        if not out:out=[(cx,cy,w,h,math.radians(a))]
    res=[]
    for cx,cy,w,h,a in out:
        if h>w:w,h,a=h,w,a+math.pi/2
        x,z=s2w(cx+off[0]+.5,cy+off[1]+.5);res.append([float(x),float(z),math.cos(a),math.sin(a),w*S,h*S])
    return res
_L=cv2.imread(R+'lid.png',0).astype(np.float32)
def ridge_long(x,z,ux,uz,l,w):
    """True if the scan shows the ridge running along the long side (halves either side of it lit differently)"""
    a,b=np.meshgrid(np.linspace(-.38,.38,9)*l,np.linspace(-.38,.38,7)*w);u,v=w2s(x+ux*a-uz*b,z+uz*a+ux*b);I=map_coordinates(_L,[v,u],order=1,mode='nearest')
    d1=abs(I[:3].mean()-I[4:].mean());d2=abs(I[:,:4].mean()-I[:,5:].mean());return d1+6>=d2,d1,d2
def built(x,z,nx,nz,w,d):
    """does the laser scan show a roof here? (x,z = middle of the frontage, n = facing the street)"""
    a,b=np.meshgrid(np.linspace(-.42,.42,6)*w,np.linspace(-.12,-.88,8)*d);u,v=w2s(x+nz*a+nx*b,z-nx*a+nz*b);I=map_coordinates(_L,[v,u],order=1,mode='nearest');return I.std()>26 and (np.abs(I-140)>32).mean()>.5
def vegetation(bmask,road_mask):
    m=uniform_filter(_L,3);sd=np.sqrt(np.maximum(uniform_filter(_L*_L,3)-m*m,0));t=(sd>26).astype(np.uint8)
    t[cv2.dilate(bmask,np.ones((7,7),np.uint8))>0]=0;t[road_mask>0]=0
    t=cv2.morphologyEx(t,cv2.MORPH_CLOSE,np.ones((3,3),np.uint8));n,lb,st,_=cv2.connectedComponentsWithStats(t);k=st[:,4]>=10;k[0]=False;return k[lb].astype(np.uint8)
def trees(veg):
    d=cv2.distanceTransform(veg,cv2.DIST_L2,5);pk=(d==maximum_filter(d,9))&(d>2.1)&(d<9);ys,xs=np.nonzero(pk);o=[(x,y,d[y,x]*S) for x,y in zip(xs,ys)]
    rng=np.random.RandomState(3);H,W=veg.shape
    for y in range(4,H,14):
        for x in range(4,W,14):
            yy,xx=int(min(H-1,y+rng.randint(-4,5))),int(min(W-1,x+rng.randint(-4,5)))
            if d[yy,xx]>=8:o.append((xx,yy,2.6+rng.rand()*2.2))
    used={};r=[]
    for x,y,q in sorted(o,key=lambda t:-t[2]):
        k=(int(x//6),int(y//6))
        if any((k[0]+i,k[1]+j) in used for i in(-1,0,1) for j in(-1,0,1) if abs(i)+abs(j)<2 and q<3.2):continue
        used[k]=1;wx,wz=s2w(x,y);r.append((float(wx),float(wz),q))
    return r
def hedges(veg,rural):
    from skimage.morphology import skeletonize
    d=cv2.distanceTransform(veg,cv2.DIST_L2,5);v=veg.copy();v[d>6]=0;v[rural==0]=0;v=cv2.morphologyEx(v,cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(9,9)));sk=skeletonize(v>0).astype(np.uint8)
    nb=cv2.filter2D(sk,-1,np.ones((3,3),np.uint8),borderType=cv2.BORDER_CONSTANT);sk[(nb>3)]=0;n,lb,st,_=cv2.connectedComponentsWithStats(sk,connectivity=8);out=[]
    ys,xs=np.nonzero(sk);g={}
    for x,y in zip(xs,ys):g.setdefault(lb[y,x],[]).append((x,y))
    for k,p in g.items():
        if len(p)<14:continue
        ps=set(p);end=[q for q in p if sum((q[0]+i,q[1]+j) in ps for i in(-1,0,1) for j in(-1,0,1))<=2];cur=end[0] if end else p[0];path=[cur];ps.discard(cur)
        while True:
            c=[(cur[0]+i,cur[1]+j) for i in(-1,0,1) for j in(-1,0,1) if (cur[0]+i,cur[1]+j) in ps]
            if not c:break
            cur=min(c,key=lambda q:abs(q[0]-path[-1][0])+abs(q[1]-path[-1][1]));path.append(cur);ps.discard(cur)
        if len(path)<14:continue
        a=cv2.approxPolyDP(np.array(path,np.int32)[:,None],1.8,False)[:,0];x,z=s2w(a[:,0],a[:,1]);out.append(([tuple(map(float,q)) for q in zip(x,z)],float(np.mean([d[y,x] for x,y in path])*S)))
    return out

"""Verge plants from scans (CC0): eight upright cards of grass, seed heads, bracken, nettles and dandelions."""
import sys;sys.path.insert(0,'.')
from veg import *
C_=256;AT=np.zeros((512,1024,4),np.float32);r=np.random.RandomState(3)
def grass(n,count,w,h,seed,col,extra=None,big=0):
    M=gltf(n);r=np.random.RandomState(seed);pr=[]
    sz=[(max(p[0][:,1].max() for p in P)) for _,P in M];good=[i for i in range(len(M)) if sz[i]>big]
    for i in range(count):
        for P,T,ix,im,nm in M[good[r.randint(len(good))]][1]:
            a=r.uniform(0,6.28);c,s=np.cos(a),np.sin(a);Q=P-[np.median(P[:,0]),0,np.median(P[:,2])];k=h/max(Q[:,1].max(),1e-3)*r.uniform(.55,1.);Q=Q*k;Q=np.stack([Q[:,0]*c-Q[:,2]*s+r.normal(0,w*.17),Q[:,1],Q[:,0]*s+Q[:,2]*c+r.normal(0,w*.15)],1).astype(np.float32);pr.append((Q,T,ix,im,nm))
    o=shoot(pr,(1,0,0),(0,1,0),-w/2,w/2,0,h*1.02,C_,C_,ss=3,shade=.5,thin=.7);return o
def tint(o,c,sat=.9):
    a=o[...,3];m=o[...,:3].sum((0,1))/a.sum();g=o[...,:3].mean(2,keepdims=True);t=np.array(c[::-1])/255.;o[...,:3]=np.minimum(np.clip((g+(o[...,:3]-g)*sat)*t/(m.mean()+(m-m.mean())*sat),0,1),a[...,None])
    y=np.linspace(1.12,.50,C_)[:,None,None];o[...,:3]*=y;return o
def seeds(o):
    c=cv2.imread(SRC+'Foliage002/c.jpg');a=cv2.imread(SRC+'Foliage002/a.jpg',0);S=C_*2;im=np.zeros((S,S,4),np.float32);w=c.shape[1]//4
    for i in range(11):
        k=r.randint(4);q=c[:,k*w:(k+1)*w];al=a[:,k*w:(k+1)*w];z=S*r.uniform(.72,.97)/2048;an=r.normal(0,9);M=cv2.getRotationMatrix2D((w/2,2000),an,z);M[:,2]+=[S/2+r.normal(0,S*.15)-w/2,S-4-2000];m=cv2.warpAffine(al,M,(S,S),flags=cv2.INTER_AREA)[...,None]/255.;p=cv2.warpAffine(q,M,(S,S),flags=cv2.INTER_AREA)/255.*r.uniform(.8,1.1);m=np.clip(cv2.GaussianBlur(m,(0,0),.8)[...,None]*1.7,0,1);im[...,:3]=im[...,:3]*(1-m)+p*.95*m*np.array([.72,.95,1.]);im[...,3:]=np.maximum(im[...,3:],m)
    im=cv2.resize(im,(C_,C_),interpolation=cv2.INTER_AREA);b=im[...,3:];o=o*(1-b);o[...,:3]+=im[...,:3]*b;o[...,3:]=np.maximum(o[...,3:],b);return o
import math,cairocffi as CC
def bracken(seed,cols,n=7):   # drawn: triangular fronds, thrice divided, arching over
    r=np.random.RandomState(seed);S=C_*4;sf=CC.ImageSurface(CC.FORMAT_ARGB32,S,S);c=CC.Context(sf);c.set_line_cap(1)
    def pinna(x,y,a,l,k,dep):
        m=max(4,int(l/(9 if dep else 20)));px,py=x,y
        for i in range(m):
            t=(i+1)/m;a2=a+.25*t*(1 if math.cos(a)>0 else -1);nx,ny=px+math.cos(a2)*l/m,py+math.sin(a2)*l/m;c.set_source_rgb(*[v*k*.7 for v in col]);c.set_line_width(2.2 if dep==0 else 1.6);c.move_to(px,py);c.line_to(nx,ny);c.stroke();px,py=nx,ny;w=l*.40*(1-t)**.8+3
            for sg in(-1,1):
                b=a2+sg*1.15
                if dep==0:pinna(px,py,b,w,k*r.uniform(.85,1.15),1)
                else:
                    v=k*r.uniform(.82,1.2);c.save();c.translate(px,py);c.rotate(b);c.set_source_rgb(*[min(1,q*v) for q in col]);c.scale(max(w*.62,4),3.3);c.arc(.5,0,.62,0,6.3);c.fill();c.restore()
    for f in range(n):
        col=cols[r.randint(len(cols))];x=S/2+r.normal(0,S*.05);lean=(f-(n-1)/2)/(n/2)*.95+r.normal(0,.1);h=S*r.uniform(.62,.9);k=.55+.5*f/n if seed%2 else r.uniform(.65,1.05);px,py=x,S;a=-math.pi/2+lean*.35;M=26
        for i in range(M):
            t=i/M;a+=lean*.075;nx,ny=px+math.cos(a)*h/M,py+math.sin(a)*h/M;c.set_source_rgb(*[v*k*.55 for v in col]);c.set_line_width(7*(1-t)+1.5);c.move_to(px,py);c.line_to(nx,ny);c.stroke();px,py=nx,ny
            if t>.26 and i%2==0:
                l=S*.24*(1-t)**.75+6
                for sg in(-1,1):pinna(px,py,a+sg*1.12,l,k,0)
    q=np.frombuffer(sf.get_data(),np.uint8).reshape(S,S,4).astype(np.float32)/255;return cv2.resize(q,(C_,C_),interpolation=cv2.INTER_AREA)
G1=[(.25,.36,.11),(.21,.32,.10),(.30,.40,.13)];G2=[(.30,.30,.12),(.36,.27,.12),(.25,.33,.12)]
cells=[tint(grass('grass_medium_01',9,.42,.30,1,0,big=.05),(92,112,48)),tint(grass('grass_medium_01',8,.46,.30,2,0,big=.08),(98,112,50)),tint(grass('grass_medium_02',12,.46,.30,3,0,big=.05),(126,120,66)),seeds(tint(grass('grass_medium_01',9,.46,.20,4,0,big=.05),(98,112,52))),
 bracken(5,G1),bracken(9,G2),tint(grass('nettle_plant',7,.75,.8,7,0,big=.15),(70,98,46)),None]
d=grass('dandelion_01',3,.55,.36,8,0);y=np.linspace(1.1,.6,C_)[:,None,None];d[...,:3]*=y*1.15;cells[7]=d
for i,o in enumerate(cells):AT[(i//4)*C_:(i//4+1)*C_,(i%4)*C_:(i%4+1)*C_]=bleed(np.minimum(o,1))
cv2.imwrite('/home/claude/kd/veg/tuft.png',(AT*255).clip(0,255).astype(np.uint8));p=AT[...,:3]*AT[...,3:]+(1-AT[...,3:])*.85;cv2.imwrite('/tmp/x.jpg',(p*255).clip(0,255).astype(np.uint8))

"""Trees: tapered branching trunks with leaf-cluster cards, plus the leaf texture."""
import numpy as np,math,json,os,cairocffi as C,cv2
OUT='/home/claude/dl/trees/';os.makedirs(OUT,exist_ok=True)
S=512;r=np.random.RandomState(1);sf=C.ImageSurface(C.FORMAT_ARGB32,S*2,S);c=C.Context(sf)
def leaf(x,y,a,l,col):
    c.save();c.translate(x,y);c.rotate(a);c.set_source_rgb(*col);c.move_to(0,0);c.curve_to(l*.25,-l*.32,l*.75,-l*.28,l,0);c.curve_to(l*.75,l*.28,l*.25,l*.32,0,0);c.fill();c.set_source_rgba(1,1,.7,.13);c.set_line_width(1.4);c.move_to(0,0);c.line_to(l,0);c.stroke();c.restore()
for i in range(16):
    a=r.uniform(0,2*math.pi);d=r.uniform(.2,.42)*S;c.set_source_rgb(.23,.17,.11);c.set_line_width(4);c.move_to(S/2,S*.5);c.line_to(S/2+math.cos(a)*d,S*.5+math.sin(a)*d);c.stroke()
for i in range(430):
    a=r.uniform(0,2*math.pi);d=S*.44*math.sqrt(r.uniform(0,1));k=.42+.58*i/430;g=np.array([.30,.37,.15])*r.uniform(.75,1.2)*k*1.25;leaf(S/2+math.cos(a)*d*.9,S/2+math.sin(a)*d*.9,a+r.normal(0,.9),r.uniform(30,50),g)
# conifer spray in the right half
for i in range(26):
    y=S*(.05+.9*i/26);w=S*.45*(1-.55*abs(i/26-.45)*2)
    for sx in(-1,1):
        for q in range(26):
            x=S*1.5+sx*w*q/26;ln=26;k=r.uniform(.6,1.15);c.set_source_rgb(.13*k,.24*k,.12*k);c.set_line_width(4.5);c.move_to(x,y+q*1.8);c.line_to(x+sx*ln*.6,y+q*1.8+r.uniform(-16,26));c.stroke()
a=np.frombuffer(sf.get_data(),np.uint8).reshape(S,S*2,4).copy();rgb=a[...,:3].astype(float);al=a[...,3:].astype(float)/255;m=al[...,0]>.5;rgb=np.where(al>0,rgb/np.maximum(al,1e-3),0)
bl=cv2.GaussianBlur(rgb*m[...,None],(0,0),12)/(cv2.GaussianBlur(m.astype(float),(0,0),12)[...,None]+1e-3);rgb=np.where(m[...,None],rgb,bl)
cv2.imwrite(OUT+'leaf.png',np.dstack([rgb.clip(0,255),a[...,3]]).astype(np.uint8))
# bark goes in a small strip: use separate vertex colour + uv onto a flat area -> trunk is its own surface
def build(kind,seed):
    r=np.random.RandomState(seed);V=[];N=[];T=[];Cc=[];W=[];bv=[];bn=[];bu=[];bc=[]
    def limb(p,d,l,r0,r1,dep):
        k=3 if dep==0 else 2;pts=[np.array(p,float)];dd=np.array(d,float)
        for i in range(k):dd=dd+r.normal(0,.12 if dep else .05,3);dd/=np.linalg.norm(dd);pts.append(pts[-1]+dd*l/k)
        sg=8 if dep==0 else 5;rs=np.linspace(r0,r1,k+1);u=np.cross(dd,[.3,.1,.9]);u/=np.linalg.norm(u);w=np.cross(dd,u)
        for i in range(k):
            for s in range(sg):
                q=[]
                for(ii,ss)in((i,s),(i,s+1),(i+1,s+1),(i+1,s)):
                    t=ss/sg*2*math.pi;n=u*math.cos(t)+w*math.sin(t);q.append((pts[ii]+n*rs[ii]*(1.5 if(dep==0 and ii==0)else 1),n,(ss/sg*2,ii*l/k*.8)))
                for a_ in(0,1,2,0,2,3):bv.append(q[a_][0]);bn.append(q[a_][1]);bu.append(q[a_][2])
        return pts,dd
    def card(p,s,cen,u0,shade):
        n=r.normal(0,1,3);n[1]*=.6;n/=np.linalg.norm(n);u=np.cross(n,[0,1,0.01]);u/=np.linalg.norm(u);v=np.cross(u,n);a=r.uniform(0,6.28);u,v=u*math.cos(a)+v*math.sin(a),v*math.cos(a)-u*math.sin(a)
        q=[p-u*s-v*s,p+u*s-v*s,p+u*s+v*s,p-u*s+v*s];t=[(u0,1),(u0+.5,1),(u0+.5,0),(u0,0)]
        for a_ in(0,2,1,0,3,2):
            nn=q[a_]-cen;nn=nn/(np.linalg.norm(nn)+1e-6)+[0,.35,0];nn/=np.linalg.norm(nn);V.append(q[a_]);N.append(nn);T.append(t[a_]);Cc.append(shade);W.append(1.)
    if kind=='con':
        limb((0,0,0),(0,1,0),9.6,.2,.02,0)
        for i in range(26):
            y=1.2+i*.355;R=2.5*(1-i/26.5)**.9+.18
            for q in range(6):
                a=q/6*2*math.pi+i*1.1;d=np.array([math.cos(a),-.55+r.uniform(-.1,.1),math.sin(a)]);sd=np.array([-math.sin(a),0,math.cos(a)]);p0=np.array([0,y,0]);h=R*.5;sh=.55+.45*i/26
                Q=[p0-sd*h*.35,p0+sd*h*.35,p0+d*R+sd*h,p0+d*R-sd*h];t=[(.68,0),(.82,0),(1,1),(.5,1)]
                for a_ in(0,2,1,0,3,2):n=np.array([math.cos(a)*.7,.75,math.sin(a)*.7]);V.append(Q[a_]);N.append(n/np.linalg.norm(n));T.append(t[a_]);Cc.append((sh,sh,sh));W.append(.6)
    else:
        H=dict(oak=3.0,birch=3.6)[kind];cen=np.array([0,H+2.6 if kind=='oak' else H+2.2,0.]);ex=np.array([3.7,2.7,3.7]) if kind=='oak' else np.array([2.1,3.2,2.1])
        pts,_=limb((0,0,0),(0,1,0),H,.30 if kind=='oak' else .16,.18 if kind=='oak' else .09,0)
        for i in range(7):
            a=i*2.4+r.uniform(-.3,.3);limb(pts[-1]-[0,r.uniform(0,.9),0],(math.cos(a)*.8,r.uniform(.6,1.2),math.sin(a)*.8),3.,.10,.03,1)
        k=0
        while k<(150 if kind=='oak' else 105):
            q=r.normal(0,1,3);q=q/np.linalg.norm(q)*r.uniform(.62,1.)**.6;lump=1+.22*math.sin(q[0]*5+seed)*math.cos(q[2]*4+q[1]*3);p=cen+q*ex*lump
            if q[1]<-.72:continue
            sh=.50+.34*(q[1]+1)/2+.22*np.linalg.norm(q);card(p,r.uniform(1.15,1.75) if kind=='oak' else r.uniform(.85,1.25),cen,0,(sh,sh*1.0,sh*.95));k+=1
    o=dict(v=V,n=N,t=T,c=Cc);b=dict(v=bv,n=bn,t=bu)
    with open(OUT+f'{kind}.bin','wb') as f:
        for x in(V,N,T,Cc,bv,bn,bu):f.write(np.asarray(x,np.float32).tobytes())
    return [len(V),len(bv)]
json.dump({k:build(k,s) for k,s in(('oak',3),('birch',5),('con',7))},open(OUT+'trees.json','w'));print('ok')

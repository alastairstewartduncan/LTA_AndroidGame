"""Parametric car builder: lofted, boolean-cut bodies with conformed lamps, shut lines, glasshouse, interior and wheels."""
import numpy as np,math,json,os,trimesh,manifold3d as mf
from scipy.spatial import cKDTree
OUT='/home/claude/dl/cars/';os.makedirs(OUT,exist_ok=True)
lerp=lambda a,b,t:a+(b-a)*t
def ss(a,b,x):t=np.clip((x-a)/(b-a+1e-9),0,1);return t*t*(3-2*t)
class Part:
    def __init__(s):s.v=[];s.n=[];s.c=[];s.m=[]
    def tris(s,V,F,col,rough=.6,metal=0.,emi=0.,ang=38,flat=False):
        V=np.asarray(V,float);F=np.asarray(F,int)
        if len(F)==0:return
        fn=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]);ar=np.linalg.norm(fn,axis=1);k=ar>1e-9;F,fn,ar=F[k],fn[k],ar[k];un=fn/ar[:,None]
        P=V[F].reshape(-1,3)
        if flat:N=np.repeat(un,3,0)
        else:
            key=np.unique(np.round(P,4),axis=0,return_inverse=True)[1].ravel();fi=np.repeat(np.arange(len(F)),3);order=np.argsort(key,kind='stable');sk=key[order];st=np.flatnonzero(np.r_[True,sk[1:]!=sk[:-1]]);en=np.r_[st[1:],len(sk)];N=np.zeros((len(P),3));ca=math.cos(math.radians(ang))
            for a,b in zip(st,en):
                g=order[a:b];f=fi[g];d=un[f]@un[f].T;w=(d>ca)*ar[f][None,:];nn=w@un[f];N[g]=nn/(np.linalg.norm(nn,axis=1)[:,None]+1e-12)
        s.v.append(P);s.n.append(N);C=np.asarray(col,float);s.c.append(np.repeat(C,3,0) if C.ndim==2 else np.tile(C,(len(P),1)));s.m.append(np.tile([rough,metal,emi],(len(P),1)))
    def out(s):
        if not s.v:return None
        ix=np.arange(sum(len(q) for q in s.v)).reshape(-1,3)[:,[0,2,1]].ravel()   # engine winds clockwise
        return dict(v=np.concatenate(s.v)[ix],n=np.concatenate(s.n)[ix],c=np.concatenate(s.c)[ix],m=np.concatenate(s.m)[ix])
def box(c,s_,r=None):
    b=trimesh.creation.box(extents=s_);V=b.vertices.copy()
    if r is not None:V=V@np.array(r).T
    return V+np.array(c),b.faces
def rx(a):c,s=math.cos(a),math.sin(a);return np.array([[1,0,0],[0,c,-s],[0,s,c]])
def rbox(c,s_,bev=.03,r=None):  # bevelled box
    x,y,z=[q/2 for q in s_];b=min(bev,x*.9,y*.9,z*.9);pts=[]
    for sx in(-1,1):
        for sy in(-1,1):
            for sz in(-1,1):pts+=[(sx*(x-b),sy*(y-b),sz*z),(sx*(x-b),sy*y,sz*(z-b)),(sx*x,sy*(y-b),sz*(z-b))]
    h=trimesh.convex.convex_hull(np.array(pts));V=h.vertices.copy()
    if r is not None:V=V@np.array(r).T
    return V+np.array(c),h.faces
def cyl(r,w,seg=24,ax='x'):
    m=trimesh.creation.cylinder(radius=r,height=w,sections=seg);V=m.vertices.copy()
    if ax=='x':V=V[:,[2,1,0]]*[1,1,-1]
    if ax=='y':V=V[:,[0,2,1]]*[1,1,-1]
    return V,m.faces
def grid_faces(n,m,flip=False):
    F=[]
    for i in range(n-1):
        for j in range(m-1):
            a,b,c,d=i*m+j,i*m+j+1,(i+1)*m+j+1,(i+1)*m+j;F+=[(a,b,c),(a,c,d)] if not flip else [(a,c,b),(a,d,c)]
    return np.array(F)
class Ray:
    def __init__(s,V,F):s.a=V[F[:,0]];s.e1=V[F[:,1]]-s.a;s.e2=V[F[:,2]]-s.a
    def hit(s,o,d):
        d=np.asarray(d,float);p=np.cross(d,s.e2);det=(s.e1*p).sum(1);ok=np.abs(det)>1e-10;inv=np.where(ok,1/np.where(ok,det,1),0);out=[]
        for q in np.atleast_2d(o):
            t0=q-s.a;u=(t0*p).sum(1)*inv;k=np.cross(t0,s.e1);v=(k@d)*inv;t=(s.e2*k).sum(1)*inv;g=ok&(u>=-1e-4)&(v>=-1e-4)&(u+v<=1.0001)&(t>1e-4);out.append(t[g].min() if g.any() else np.nan)
        return np.array(out)
def build(c):
    L,W,Hh=c['L'],c['W'],c['H'];wb0=c['fa'];wb1=c['ra'];R=c['R'];gc=c.get('gc',.17);zb=c['belt'];hood=c['hood'];ta,tb,tc,td=c['cab'];deck=c.get('deck',zb);nose=c.get('nose',hood-.14);tail=c.get('tail',deck-.06)
    hw=W/2;taper=c.get('taper',.13);rt=c.get('rt',.09);el=c.get('el',.5);flare=c.get('flare',.018)
    t=np.unique(np.round(np.concatenate([[0,.025,.07,.13,.2,.3,.42,.56],np.arange(.7,L-.6,.13),L-np.array([.56,.42,.3,.2,.13,.07,.025,0])]),3));n=len(t)
    fe=np.clip(t/el,0,1);re=np.clip((L-t)/(el*.8),0,1);w=hw*(1-taper*(1-np.sqrt(1-(1-fe)**2)))*(1-rt*(1-np.sqrt(1-(1-re)**2)))
    w=w+flare*(np.exp(-((t-wb0)/.34)**2)+np.exp(-((t-wb1)/.36)**2))
    # deck line: hood -> belt -> boot
    top=np.where(t<ta,lerp(nose,hood,np.clip(t/ta,0,1)**c.get('hp',.55)),0);top=np.where((t>=ta)&(t<=td),lerp(hood,deck,ss(ta,td,t)),top);top=np.where(t>td,lerp(deck,tail,ss(td,L,t)),top)
    top=top-np.where(t<.14,(1-np.sqrt(1-(1-np.clip(t/.14,0,1))**2))*.13,0)-np.where(t>L-.1,(1-np.sqrt(1-(1-np.clip((L-t)/.1,0,1))**2))*.08,0)
    beltl=np.minimum(top,lerp(zb-.03,deck-.01,np.clip((t-ta)/(td-ta),0,1)));beltl=np.where(t<ta,top-.015,beltl)
    zs=gc+.10*np.clip(1-t/.55,0,1)**2+.14*np.clip(1-(L-t)/.6,0,1)**1.6
    cr=c.get('crown',.035);tum=c.get('tum',.045);wa=c.get('waist',.03)
    rows=[]
    for i in range(n):
        wi,z0,zt,zbl=w[i],zs[i],top[i],beltl[i];h=zbl-z0
        half=[(0,z0),(wi*.86,z0),(wi-.035,z0+.025),(wi-.008-wa*.3,z0+.11*h/.6),(wi-wa*.55,z0+h*.30),(wi-wa*.35,z0+h*.50),(wi,z0+h*.70),(wi+.004,z0+h*.76),(wi-.012,z0+h*.86),(wi-tum*.7,zbl-.018),(wi-tum-.02,zbl),(wi*.80,lerp(zbl,zt,.6)+cr*.25),(wi*.62,zt+cr*.45),(wi*.35,zt+cr*.85),(0,zt+cr)]
        rows.append(half)
    H_=np.array(rows);m=H_.shape[1]
    V=np.zeros((n,2*m-2,3))
    V[:,:m,0]=H_[:,:,0];V[:,:m,1]=H_[:,:,1];V[:,m:,0]=-H_[:,m-2:0:-1,0];V[:,m:,1]=H_[:,m-2:0:-1,1];V[:,:,2]=(t-L/2)[:,None]
    if c.get('rake'):V[:,:,2]+=0
    # nose shaping: push centre forward
    nb=c.get('nb',.07);k=np.clip(1-t/.9,0,1)[:,None];V[:,:,2]+=nb*k*(np.abs(V[:,:,0])/hw)**2*1.2;k=np.clip(1-(L-t)/.7,0,1)[:,None];V[:,:,2]-=c.get('tb',.05)*k*(np.abs(V[:,:,0])/hw)**2
    k=np.clip(1-t/.35,0,1)[:,None];zr=np.clip((V[:,:,1]-zs[:,None])/(top-zs+1e-6)[:,None],0,1);V[:,:,2]+=k*c.get('lean',.10)*np.abs(zr-.38)**1.5
    k=np.clip(1-(L-t)/.35,0,1)[:,None];V[:,:,2]-=k*c.get('tlean',.08)*np.abs(zr-.45)**1.5
    M=2*m-2;P=V.reshape(-1,3);F=[]
    for i in range(n-1):
        for j in range(M):
            a,b,c_,d=i*M+j,i*M+(j+1)%M,(i+1)*M+(j+1)%M,(i+1)*M+j;F+=[(a,b,c_),(a,c_,d)]
    P=np.vstack([P,[P[:M].mean(0)],[P[-M:].mean(0)]]);ia,ib=n*M,n*M+1
    for j in range(M):F+=[(ia,(j+1)%M,j),(ib,(n-1)*M+j,(n-1)*M+(j+1)%M)]
    F=np.array(F);tm=trimesh.Trimesh(P,F,process=False)
    if tm.volume<0:F=F[:,[0,2,1]]
    man=mf.Manifold(mf.Mesh(np.asarray(P,np.float32),np.asarray(F,np.uint32)))
    ar=R+c.get('ag',.055);tw=c.get('tw',.22)
    for za in(wb0,wb1):
        for sx in(-1,1):
            q,f=cyl(ar,.42,36);q=q+[sx*(hw-.10),R+c.get('al',.01),za-L/2];man=man-mf.Manifold(mf.Mesh(np.asarray(q,np.float32),np.asarray(f,np.uint32)))
    me=man.to_mesh();BV=np.array(me.vert_properties)[:,:3].astype(float);BF=np.array(me.tri_verts).astype(int)
    paint,trim,glass=Part(),Part(),Part()
    cen=BV[BF].mean(1);arch=np.zeros(len(BF),bool)
    for za in(wb0,wb1):
        d=np.hypot(cen[:,2]-(za-L/2),cen[:,1]-(R+c.get('al',.01)));arch|=(d<ar-.002)
    fn=np.cross(BV[BF[:,1]]-BV[BF[:,0]],BV[BF[:,2]]-BV[BF[:,0]]);fn/=np.linalg.norm(fn,axis=1)[:,None]+1e-12
    for za in(wb0,wb1):
        d=np.hypot(cen[:,2]-(za-L/2),cen[:,1]-(R+c.get('al',.01)));arch|=(d<ar+.012)&(np.abs(fn[:,0])>.95)&(np.abs(cen[:,0])<hw-.25)
        arch|=(np.abs(d-ar)<.02)&(np.abs(fn[:,0])<.3)
    under=(fn[:,1]<-.7)&(cen[:,1]<gc+.2);sillz=gc+c.get('sill',.10)
    low=(cen[:,1]<sillz)&~arch&~under;dark=arch|under
    if c.get('clad'):dark|=(cen[:,1]<sillz)
    paint.tris(BV,BF[~dark],(1,1,1),ang=32);trim.tris(BV,BF[dark],(.025,.025,.028),.9)
    ray=Ray(BV,BF)
    # -------- cabin
    roof=Hh;wr=hw*c.get('wr',.74);
    if ta is not None:
        a_,b_=tb-ta,td-tc;tt=[ta,ta+.05]+list(np.linspace(ta+a_*.25,ta+a_*.85,4))+[tb-.03,tb+.07,tb+.18]
        bp=c.get('bp',[(tb+tc)/2]);mid=[]
        for q in bp:mid+=[q-.045,q+.045]
        tt+=mid+list(np.linspace(tb+.3,tc-.25,4))+[tc-.12,tc-.02,tc+.06]+list(np.linspace(tc+b_*.2,tc+b_*.85,4))+[td-.04,td];tt=np.array(sorted(set(np.round([q for q in tt if ta<=q<=td],3))));keep=[tt[0]]
        for q in tt[1:]:
            if q-keep[-1]>.02:keep.append(q)
        tt=np.array(keep);tt[-1]=td
        def zroof(q):
            z=np.interp(q,[ta,tb,(tb+tc)/2,tc,td],[0,1,1.0,1,0]);rr=np.interp(q,[ta,ta+(tb-ta)*.8,tb,tb+.35,tc-.35,tc,tc+(td-tc)*.2,td],[0,.80,.955,1.,1.,.955,.80,0]) if c.get('soft',1) else z
            return rr
        g=[];
        for q in tt:
            zt=np.interp(q,t,top)+.01;zbq=np.interp(q,t,beltl)-.02;wbq=np.interp(q,t,w)-tum-.035;r=zroof(q);rz=roof-.05*max(0,(q-(tb+tc)/2)/(L/2))*c.get('slope',1.)
            zr=lerp(zt,rz,r);wt=lerp(wbq-.02,wr,(zr-zbq)/(rz-zbq+1e-6));cr2=.035*r+cr*(1-r)
            zs_=max(zr-.055,zbq+.012);ws_=lerp(wbq,wt+.035,min(1,(zs_-zbq)/(rz-zbq+1e-6)*1.05))
            g.append([(wbq,zbq),(lerp(wbq,ws_,.14),lerp(zbq,zs_,.14)),(lerp(wbq,ws_,.90),lerp(zbq,zs_,.90)),(ws_,zs_),(wt-.03,zr-.012),(wt*.80,zr+cr2*.35),(wt*.42,zr+cr2*.85),(0,zr+cr2)])
        g=np.array(g);mm=g.shape[1];n2=len(tt);solid=c.get('panel',None)
        for sx in(1,-1):
            VV=np.zeros((n2,mm,3));VV[:,:,0]=g[:,:,0]*sx;VV[:,:,1]=g[:,:,1];VV[:,:,2]=(tt-L/2)[:,None];Q=VV.reshape(-1,3);pf,gf,bf=[],[],[]
            for i in range(n2-1):
                tm_=(tt[i]+tt[i+1])/2;zside=g[i:i+2,3,1].min()-g[i:i+2,0,1].max()
                for j in range(mm-1):
                    a,b,c_,d=i*mm+j,i*mm+j+1,(i+1)*mm+j+1,(i+1)*mm+j;f=[(a,c_,b),(a,d,c_)] if sx>0 else [(a,b,c_),(a,c_,d)]
                    if j==1:
                        if any(abs(tm_-q)<.05 for q in bp):bf+=f
                        elif zside<.10 or tm_>c.get('sg',td-.12) or tm_<ta+.12 or(solid and tm_>solid):pf+=f
                        else:gf+=f
                    elif j in(0,2):(bf if j==2 and c.get('blk') else pf).extend(f)
                    elif j>=4 and tm_<tb-.02:gf+=f
                    elif j>=4 and tm_>tc+.02 and not c.get('norear'):gf+=f
                    elif j>=4 and c.get('gr') and tb+.15<tm_<tc-.15:gf+=f
                    else:pf+=f
            Pq=Q;paint.tris(Pq,pf,(1,1,1),ang=40);glass.tris(Pq,gf,(.05,.06,.07),.03,ang=40);trim.tris(Pq,bf,(.02,.02,.022),.25,ang=40)
            # inner headliner
            trim.tris(Q*[.985,1,1]-[0,.015,0],[(x,z,y) for x,y,z in pf],(.10,.10,.105),.95)
    # -------- conformed decals
    def patch(fun,nu,nv,face,col,off=.004,rough=.3,metal=0,emi=0,P_=trim):
        """fun(u,v)-> 2D coords. face: 'f','r','s+','s-','t'"""
        uv=np.array([fun(i/(nu-1),j/(nv-1)) for i in range(nu) for j in range(nv)])
        o,d={'f':(np.c_[uv[:,0],uv[:,1],np.full(len(uv),-9.)],(0,0,1)),'r':(np.c_[uv[:,0],uv[:,1],np.full(len(uv),9.)],(0,0,-1)),'s+':(np.c_[np.full(len(uv),9.),uv[:,1],uv[:,0]],(-1,0,0)),'s-':(np.c_[np.full(len(uv),-9.),uv[:,1],uv[:,0]],(1,0,0)),'t':(np.c_[uv[:,0],np.full(len(uv),9.),uv[:,1]],(0,-1,0))}[face]
        h=ray.hit(o,d);ok=~np.isnan(h)
        if not ok.any():return
        d=np.array(d,float);X=o+d*(np.where(ok,h,0)-off)[:,None];Fc=grid_faces(nu,nv);Fc=Fc[ok[Fc].all(1)]
        if len(Fc)==0:return
        nn=np.cross(X[Fc[:,1]]-X[Fc[:,0]],X[Fc[:,2]]-X[Fc[:,0]])
        if (nn@d).sum()>0:Fc=Fc[:,[0,2,1]]
        P_.tris(X,Fc,col,rough,metal,emi,ang=50)
    qd=lambda a,b,c_,d:(lambda u,v:tuple(lerp(lerp(np.array(a),np.array(b),u),lerp(np.array(d),np.array(c_),u),v)))
    def rr(cx,cy,w_,h_,p=4):  # superellipse disc
        return lambda u,v:(cx+w_/2*v*np.sign(math.cos(2*math.pi*u))*abs(math.cos(2*math.pi*u))**(2/p),cy+h_/2*v*np.sign(math.sin(2*math.pi*u))*abs(math.sin(2*math.pi*u))**(2/p))
    hl=c['hl'];BL=(.012,.012,.014)
    for sx in(1,-1):
        if hl[0]=='round':
            _,x,z,r=hl;patch(rr(sx*x,z,r*2.25,r*2.25,2),25,4,'f',(.8,.8,.82),.006,.12,1.);patch(rr(sx*x,z,r*1.9,r*1.9,2),25,5,'f',(.95,.96,1.),.012,.06,.0,1.)
        else:
            _,x0,x1,z0,z1,sk=hl;q=qd((sx*x0,z0),(sx*x1,z0+sk),(sx*x1,z1+sk),(sx*x0,z1));patch(q,12,5,'f',(.05,.05,.06),.004,.08,.3)
            q=qd((sx*(x0+.02),z0+.018),(sx*(x1-.02),z0+sk+.018),(sx*(x1-.02),z1+sk-.012),(sx*(x0+.02),z1-.012));cx=lerp(x0,x1,.36);cz=lerp(z0,z1,.5)
            rd=min((z1-z0)*.42,.075)
            for k_ in(.30,.68):patch(rr(sx*lerp(x0,x1,k_),lerp(z0,z1,.52)+sk*k_,rd*2,rd*2,2),17,4,'f',(.9,.93,1.),.008,.05,.2,1.)
            patch(qd((sx*(x0+.02),z0+.01),(sx*(x1-.01),z0+sk+.01),(sx*(x1-.01),z0+sk+.028),(sx*(x0+.02),z0+.028)),12,2,'f',(1,1,1),.009,.1,0,1.)
        tl=c['tl'];x0,x1,z0,z1=tl;patch(qd((sx*x0,z0),(sx*x1,z0),(sx*x1,z1),(sx*x0,z1)),8,6,'r',(.42,.01,.012),.006,.08,0,2.)
        patch(qd((sx*x0,lerp(z0,z1,.42)),(sx*x1,lerp(z0,z1,.42)),(sx*x1,lerp(z0,z1,.58)),(sx*x0,lerp(z0,z1,.58))),8,3,'r',(.9,.88,.85),.010,.08)
        # shut lines, handles
        sf='s+' if sx>0 else 's-'
        for q in c['doors']:
            z=lambda v,q=q:lerp(gc+.13,np.interp(q,t,beltl)-.01,v);patch(lambda u,v,q=q:(q-L/2+(u-.5)*.009,z(v)),2,16,sf,BL,.0015,.9)
        for q in c.get('hand',[]):
            zz=np.interp(q,t,beltl)-.13;wq=np.interp(q,t,w);a,b=rbox((sx*(wq+.005),zz,q-L/2),(.035,.028,.17),.012);paint.tris(a,b,(1,1,1))
        a0,a1=c['doors'][0],c['doors'][-1]
        if len(c['doors'])>1:patch(lambda u,v:(lerp(a0,a1,u)-L/2,gc+.13+(v-.5)*.009),24,2,sf,BL,.0015,.9)
        # mirrors
        mz=np.interp(ta+.32,t,beltl)+.07;mw=np.interp(ta+.32,t,w)
        a,b=rbox((sx*(mw+.075),mz+.02,ta+.38-L/2),(.17,.12,.10),.035);paint.tris(a,b,(1,1,1));a,b=box((sx*(mw+.075),mz+.02,ta+.432-L/2),(.145,.095,.006));trim.tris(a,b,(.55,.6,.65),.02,1.,flat=True)
        a,b=box((sx*(mw-.01),mz-.03,ta+.37-L/2),(.08,.025,.04));trim.tris(a,b,BL,.6)
        # wheel arch lips
        for za in(wb0,wb1):
            if c.get('clad'):
                th=np.linspace(-.12,math.pi+.12,22);patch(lambda u,v:(za-L/2+math.cos(lerp(-.12,math.pi+.12,u))*(ar+.002+v*.055),R+math.sin(lerp(-.12,math.pi+.12,u))*(ar+.002+v*.055)),22,4,sf,(.03,.03,.032),.022,.8)
    # grille / intakes / plates
    for x0,x1,z0,z1,kind in c['grille']:
        patch(qd((x0,z0),(x1,z0),(x1,z1),(x0,z1)),18,5,'f',BL,.003,.5)
        if kind=='chrome':
            for e in((z0,z0+.014),(z1-.014,z1)):patch(qd((x0,e[0]),(x1,e[0]),(x1,e[1]),(x0,e[1])),18,2,'f',(.8,.8,.82),.009,.12,1.)
        nb_=max(2,int((z1-z0)/.035))
        for i in range(1,nb_):
            z=lerp(z0,z1,i/nb_);patch(qd((x0+.01,z-.004),(x1-.01,z-.004),(x1-.01,z+.004),(x0+.01,z+.004)),18,2,'f',(.10,.10,.11) if kind!='chrome' else (.6,.6,.62),.007,.3,.6)
    pz=c.get('pz',.40);patch(qd((-.26,pz-.055),(.26,pz-.055),(.26,pz+.055),(-.26,pz+.055)),6,3,'f',(.88,.88,.85),.02,.5);patch(qd((-.26,c.get('pr',.62)-.055),(.26,c.get('pr',.62)-.055),(.26,c.get('pr',.62)+.055),(-.26,c.get('pr',.62)+.055)),6,3,'r',(.88,.66,.05),.012,.5)
    r0=np.random.RandomState(int(L*1000))
    for fc,z in(('f',pz),('r',c.get('pr',.62))):
        x=-.21
        for i in range(7):
            if i==4:x+=.03
            patch(qd((x,z-.032),(x+.036,z-.032),(x+.036,z+.032),(x,z+.032)),2,3,fc,(.02,.02,.02),.024 if fc=='f' else .016,.6)
            if r0.rand()<.75:patch(qd((x+.011,z-.018 if i%2 else z),(x+.025,z-.018 if i%2 else z),(x+.025,z+.02),(x+.011,z+.02)),2,3,fc,(.88,.88,.85) if fc=='f' else (.88,.66,.05),.028 if fc=='f' else .020,.5)
            x+=.055
    patch(qd((-hw*.72,gc+.06),(hw*.72,gc+.06),(hw*.72,gc+.17),(-hw*.72,gc+.17)),16,4,'r',(.03,.03,.032),.006,.8)
    # bonnet + boot lines
    if ta>.7 and not c.get('van'):
        for sx in(1,-1):patch(lambda u,v:(sx*(np.interp(lerp(.12,ta-.03,u),t,w)*.84+(v-.5)*.008),lerp(.12,ta-.03,u)-L/2),16,2,'t',BL,.0015,.9)
        patch(lambda u,v:(lerp(-1,1,u)*hw*.72,.10-L/2+nb*abs(lerp(-1,1,u))**2+v*.008),14,2,'t',BL,.0015,.9)
        # wipers
    for sx in(-.35,.28):
        a,b=box((sx,np.interp(ta,t,top)+cr+.03,ta+.03-L/2),(.55,.012,.02),rx(0));trim.tris(a,b,BL,.7)
    for q in c.get('ex',[(-.45,)]):
        a,b=cyl(.032,.16,14,'z');trim.tris(a+[q[0],gc+.05,L/2-.06],b,(.7,.7,.72),.2,1.)
    # -------- interior
    fl=gc+.10;ic=(.055,.055,.06);sc=c.get('seatc',(.09,.09,.10));x=hw*.42
    a,b=rbox((0,(np.interp(ta,t,top)-.03+fl+.35)/2+.06,ta+.26-L/2),(hw*1.66,.30,.42),.06);trim.tris(a,b,ic,.8)
    a,b=box((0,fl,(ta+td)/2-L/2),(hw*1.6,.03,td-ta-.3));trim.tris(a,b,ic,.95)
    rowsS=c.get('rows',[tb+.42]+([tb+1.25] if tc-tb>1.1 else []))
    for ri,q in enumerate(rowsS):
        for sx in((-1,1) if ri==0 or True else (0,)):
            a,b=rbox((sx*x,fl+.24,q-L/2),(.46,.16,.48),.05);trim.tris(a,b,sc,.85);a,b=rbox((sx*x,fl+.55,q+.27-L/2),(.44,.60,.13),.05,rx(.25));trim.tris(a,b,sc,.85);a,b=rbox((sx*x,fl+.92,q+.37-L/2),(.24,.15,.09),.04);trim.tris(a,b,sc,.85)
    tor=trimesh.creation.torus(.175,.014,major_sections=20,minor_sections=6);trim.tris(tor.vertices@rx(-.45).T+[x,fl+.62,ta+.60-L/2],tor.faces,(.03,.03,.03),.6)   # right-hand drive (+x is right when facing -z)
    # -------- extras
    for e in c.get('extra',[]):
        k=e[0]
        if k=='lightbar':
            zc=(tb+tc)/2-L/2-.1;a,b=rbox((0,roof+.09,zc),(1.15,.09,.26),.03);trim.tris(a,b,(.05,.05,.06),.4)
            for sx,cl in((-1,3.),(1,4.)):a,b=rbox((sx*.36,roof+.105,zc),(.36,.085,.24),.03);trim.tris(a,b,(.02,.08,.9),.1,0,cl)
        elif k=='spoiler':
            z,zz,ww=e[1:];a,b=rbox((0,z,zz-L/2),(ww,.035,.24),.015);paint.tris(a,b,(1,1,1))
            for sx in(-1,1):a,b=box((sx*ww*.33,z-.09,zz-L/2),(.03,.17,.12));trim.tris(a,b,BL,.5)
        elif k=='rails':
            for sx in(-1,1):a,b=rbox((sx*wr*.86,roof+.055,(tb+tc)/2-L/2),(.035,.035,tc-tb-.1),.012);trim.tris(a,b,(.5,.5,.52),.25,.9);[trim.tris(*box((sx*wr*.86,roof+.025,q-L/2),(.03,.05,.05)),BL,.5) for q in(tb+.1,(tb+tc)/2,tc-.1)]
        elif k=='taxi':a,b=rbox((0,roof+.10,(tb+tc)/2-.2-L/2),(.62,.14,.2),.03);trim.tris(a,b,(1.,.72,.12),.3,0,5.)
        elif k=='stripes':
            for sx in(-1,1):
                patch(lambda u,v:(sx*.17+(v-.5)*.2,lerp(.03,ta-.01,u)-L/2),24,4,'t',(.93,.93,.92),.002,.2);patch(lambda u,v:(sx*.17+(v-.5)*.2,lerp(td+.02,L-.03,u)-L/2),10,4,'t',(.93,.93,.92),.002,.2)
                a=np.array([[sx*.17+q,roof+.0365-.012*(abs(sx*.17+q)/.3)**2,z-L/2] for z in(tb+.1,tc-.1) for q in(-.1,.1)])+[0,.003,0];trim.tris(a,[(0,2,3),(0,3,1)],(.93,.93,.92),.2)
        elif k=='battenburg':
            for sf in('s+','s-'):
                kx=int((L-.5)/.42)
                for r_ in range(2):
                    for q in range(kx):
                        u0=.28+q*.42;z0=gc+.28+r_*.17;cl=(.95,.95,.05) if (q+r_)%2 else (.02,.10,.55);patch(qd((u0-L/2,z0),(u0+.42-L/2,z0),(u0+.42-L/2,z0+.17),(u0-L/2,z0+.17)),5,3,sf,cl,.004,.35)
            for q in range(6):
                x0=-.75+q*.25;patch(qd((x0,.36+.25),(x0+.12,.36+.25),(x0+.25,1.0),(x0+.13,1.0)),2,5,'r',(.95,.35,.03) if q%2 else (.95,.9,.05),.003,.35)
        elif k=='bull':
            for z in(.55,.78):a,b=rbox((0,z,-L/2-.10),(1.0,.05,.05),.02);trim.tris(a,b,(.04,.04,.04),.4,.5)
            for sx in(-.45,.45):a,b=rbox((sx,.6,-L/2-.09),(.05,.5,.05),.02);trim.tris(a,b,(.04,.04,.04),.4,.5)
        elif k=='spare':a,b=cyl(R*.92,.2,24,'z');trim.tris(a+[0,.95,L/2+.09],b,(.03,.03,.03),.8);a,b=cyl(R*.5,.215,18,'z');trim.tris(a+[0,.95,L/2+.09],b,(.5,.5,.5),.3,.8)
        elif k=='rack':
            a,b=rbox((0,roof+.10,(tb+tc)/2-L/2),(wr*1.7,.04,tc-tb),.015);trim.tris(a,b,(.05,.05,.05),.6)
        elif k=='bed':
            z0,t0,t1=e[1:];trim.tris(*box((0,z0+.003,(t0+t1)/2-L/2),(W-.34,.02,t1-t0)),(.02,.02,.02),.9)
            for sx in(-1,1):a,b=rbox((sx*(hw-.09),z0+.17,(t0+t1)/2-L/2),(.10,.36,t1-t0),.03);paint.tris(a,b,(1,1,1))
            a,b=rbox((0,z0+.17,t1-L/2),(W-.16,.36,.07),.03);paint.tris(a,b,(1,1,1))
        elif k=='sidestripe':
            for sf in('s+','s-'):patch(qd((.5-L/2,e[1]),(L-.4-L/2,e[1]),(L-.4-L/2,e[1]+e[2]),(.5-L/2,e[1]+e[2])),34,3,sf,e[3],.003,.3)
        elif k=='wood':
            for sf in('s+','s-'):patch(qd((wb0+.5-L/2,.52),(L-.25-L/2,.52),(L-.25-L/2,.80),(wb0+.5-L/2,.80)),30,3,sf,(.33,.17,.07),.004,.35)
    return dict(paint=paint.out(),trim=trim.out(),glass=glass.out(),info=dict(L=L,W=W,H=Hh,fa=wb0-L/2,ra=wb1-L/2,R=R,track=hw-tw/2-.02,seat=[round(x,2),round(fl+.30,2),round(rowsS[0]-L/2,2)],hood=round(hood,2)))
def wheel(R,tw,style):
    p=Part();rr_=R*c_r[style] if style in c_r else R*.68;prof=[(-tw/2+.02,rr_),(-tw/2,rr_+.02),(-tw/2+.005,(R+rr_)/2),(-tw/2+.03,R-.015),(-tw/2+.055,R),(tw/2-.055,R),(tw/2-.03,R-.015),(tw/2-.005,(R+rr_)/2),(tw/2,rr_+.02),(tw/2-.02,rr_)];n=32
    V=[(x,r*math.cos(a),r*math.sin(a)) for a in np.linspace(0,2*math.pi,n+1) for x,r in prof];F=grid_faces(n+1,len(prof));p.tris(V,F,(.022,.022,.024),.85,ang=50)
    fn=np.cross(np.array(V)[F[5,1]]-np.array(V)[F[5,0]],np.array(V)[F[5,2]]-np.array(V)[F[5,0]]);ce=np.array(V)[F[5]].mean(0)
    if fn@(ce*[0,1,1])<0:p=Part();p.tris(V,F[:,[0,2,1]],(.022,.022,.024),.85,ang=50)
    al={'alloy5':(.62,.63,.66),'alloy10':(.5,.51,.54),'black':(.05,.05,.055),'steel':(.45,.46,.48),'classic':(.8,.8,.82),'gold':(.62,.44,.16)}[style];ox=tw/2-.035
    bar=[(-tw/2+.03,rr_*.97),(ox,rr_*.97)];V=[(x,r*math.cos(a),r*math.sin(a)) for a in np.linspace(0,2*math.pi,n+1) for x,r in bar];F=grid_faces(n+1,2);p.tris(V,np.vstack([F,F[:,[0,2,1]]]),tuple(q*.5 for q in al),.4,.9)
    ring=[(ox,rr_*.90),(ox+.012,rr_*.95),(ox+.008,rr_*1.02)];V=[(x,r*math.cos(a),r*math.sin(a)) for a in np.linspace(0,2*math.pi,n+1) for x,r in ring];F=grid_faces(n+1,3);p.tris(V,np.vstack([F,F[:,[0,2,1]]]),al,.25,.95,ang=60)
    a,b=cyl(rr_*.72,.02,24);p.tris(a+[ox-.075,0,0],b,(.32,.31,.30),.35,.9);a,b=rbox((ox-.07,rr_*.5,rr_*.38),(.07,rr_*.5,rr_*.3),.02);p.tris(a,b,(.5,.04,.03) if style in('black','gold','alloy10') else (.2,.2,.2),.5)
    k={'alloy5':5,'alloy10':10,'black':7,'steel':0,'classic':14,'gold':10}[style]
    if k==0:
        V=[(ox-.03+.03*math.sin(i*1.2),r*math.cos(a),r*math.sin(a)) for a in np.linspace(0,2*math.pi,25) for i,r in enumerate((0.0,rr_*.3,rr_*.55,rr_*.75,rr_*.93))];F=grid_faces(25,5);p.tris(V,np.vstack([F,F[:,[0,2,1]]]),al,.45,.6)
        for i in range(8):a=i*math.pi/4;q,b=cyl(rr_*.07,.012,8);p.tris(q+[ox-.005,rr_*.72*math.cos(a),rr_*.72*math.sin(a)],b,(.02,.02,.02),.9)
    for i in range(k):
        a=i*2*math.pi/k;ws={5:.17,10:.075,7:.11,14:.03}[k]*rr_*1.5;q,b=rbox((0,rr_*.52,0),(.032,rr_*.92,ws),.012);q[:,2]*=np.where(q[:,1]>rr_*.5,.8,1.25);q[:,0]+=ox-.012-.03*np.clip(1-q[:,1]/rr_,0,1);q=q@rx(a).T;p.tris(q,b,al,.25,.95)
    a,b=cyl(rr_*.17,.03,14);p.tris(a+[ox-.022,0,0],b,al if k else (.3,.3,.3),.3,.9);a,b=cyl(R*.9,.02,20);p.tris(a+[-tw/2+.03,0,0],b,(.02,.02,.02),.9)
    return p.out()
c_r={'alloy5':.70,'alloy10':.74,'black':.74,'steel':.62,'classic':.66,'gold':.72}
B=(-.55,.55)
CARS=dict(
 supermini=dict(L=3.85,W=1.70,H=1.46,fa=.72,ra=3.24,R=.305,belt=.93,hood=.92,nose=.70,cab=(.86,1.62,3.05,3.62),deck=.98,tail=.93,doors=[1.18,2.28],hand=[2.12],hl=('sq',.42,.72,.62,.75,.05),tl=(.52,.76,.72,1.0),grille=[(-.36,.36,.60,.68,'chrome'),(-.52,.52,.25,.38,'b')],w='steel',bp=[2.32],pr=.80,sg=3.2),
 hothatch=dict(L=4.28,W=1.80,H=1.44,fa=.84,ra=3.47,R=.325,belt=.95,hood=.93,nose=.70,cab=(1.05,1.88,3.35,4.02),deck=1.0,tail=.95,doors=[1.38,2.38,3.18],hand=[2.24,3.06],hl=('sq',.44,.80,.60,.73,.05),tl=(.52,.80,.74,.96),grille=[(-.42,.42,.58,.70,'b'),(-.62,.62,.22,.40,'b')],w='black',bp=[2.42],extra=[('spoiler',1.40,4.02,1.15)],ex=[(-.5,),(.5,)],flare=.035,pr=.82,sg=3.62,gc=.14),
 saloon=dict(L=4.72,W=1.83,H=1.44,fa=.86,ra=3.70,R=.33,belt=.95,hood=.93,nose=.72,cab=(1.30,2.10,3.22,4.02),deck=1.02,tail=.98,doors=[1.58,2.60,3.48],hand=[2.46,3.34],hl=('sq',.42,.82,.62,.74,.04),tl=(.46,.82,.78,.92),grille=[(-.36,.36,.52,.72,'chrome'),(-.62,.62,.22,.36,'b')],w='alloy5',bp=[2.64],ex=[(-.55,),(.55,)],pr=.70,sg=3.72),
 estate=dict(L=4.78,W=1.84,H=1.49,fa=.86,ra=3.72,R=.33,belt=.96,hood=.94,nose=.74,cab=(1.28,2.06,4.18,4.66),deck=1.02,tail=.99,doors=[1.56,2.58,3.46],hand=[2.44,3.32],hl=('sq',.44,.82,.63,.75,.04),tl=(.58,.83,.78,1.02),grille=[(-.40,.40,.54,.72,'chrome'),(-.62,.62,.24,.38,'b')],w='alloy5',bp=[2.62,3.50],extra=[('rails',)],pr=.84,sg=4.32,rows=[2.5,3.35]),
 suv=dict(L=4.66,W=1.90,H=1.70,fa=.88,ra=3.62,R=.37,belt=1.10,hood=1.08,nose=.88,cab=(1.18,1.96,3.92,4.52),deck=1.15,tail=1.10,doors=[1.50,2.52,3.38],hand=[2.38,3.24],hl=('sq',.44,.84,.82,.93,.03),tl=(.56,.86,.92,1.10),grille=[(-.42,.42,.66,.92,'chrome'),(-.62,.62,.32,.46,'b')],w='alloy5',bp=[2.56,3.42],extra=[('rails',)],gc=.23,clad=1,sill=.16,pz=.56,pr=.74,sg=4.2,rows=[2.42,3.24],ag=.07),
 fellranger=dict(L=4.35,W=1.86,H=1.96,fa=.72,ra=3.30,R=.40,belt=1.18,hood=1.12,nose=1.08,cab=(1.40,1.62,4.10,4.32),deck=1.18,tail=1.14,doors=[1.46,2.40,3.20],hand=[2.28,3.08],hl=('round',.62,.90,.095),tl=(.72,.84,.80,.98),grille=[(-.44,.44,.74,1.0,'b')],w='steel',bp=[2.44,3.24],extra=[('rack',),('spare',),('bull',)],gc=.32,clad=1,sill=.10,wr=.86,taper=.05,rt=.02,el=.25,nb=.01,tb=.01,lean=.02,tlean=.02,tum=.02,waist=.01,flare=.05,hp=.9,pz=.55,pr=.60,sg=4.0,rows=[2.1,2.95],ag=.08,slope=.2),
 coupe=dict(L=4.52,W=1.86,H=1.33,fa=.86,ra=3.50,R=.335,belt=.88,hood=.86,nose=.60,cab=(1.42,2.22,2.95,3.98),deck=.96,tail=.94,doors=[1.66,2.98],hand=[2.82],hl=('sq',.46,.84,.56,.66,.07),tl=(.40,.84,.76,.85),grille=[(-.40,.40,.44,.58,'b'),(-.66,.66,.18,.32,'b')],w='alloy10',bp=[2.98],ex=[(-.6,),(-.48,),(.48,),(.6,)],flare=.045,gc=.13,pr=.56,sg=3.45),
 supercar=dict(L=4.52,W=1.98,H=1.17,fa=.96,ra=3.60,R=.345,belt=.80,hood=.76,nose=.46,cab=(1.18,2.12,2.55,3.95),deck=.90,tail=.88,doors=[1.60,2.72],hand=[],hl=('sq',.52,.88,.52,.60,.10),tl=(.46,.88,.72,.79),grille=[(-.86,-.36,.17,.36,'b'),(.36,.86,.17,.36,'b')],w='black',bp=[2.70],extra=[('spoiler',1.08,4.30,1.6)],ex=[(-.16,),(.16,)],flare=.07,gc=.10,taper=.20,nb=.16,pz=.24,pr=.50,wr=.64,sg=3.0,tw=.29,hp=.8,crown=.05,rows=[2.2],slope=.5,norear=0),
 classicmini=dict(L=3.06,W=1.42,H=1.34,fa=.48,ra=2.52,R=.255,belt=.84,hood=.83,nose=.74,cab=(.80,1.16,2.42,2.86),deck=.86,tail=.80,doors=[.98,1.86],hand=[1.72],hl=('round',.50,.64,.085),tl=(.52,.62,.52,.72),grille=[(-.32,.32,.50,.70,'chrome')],w='classic',bp=[1.90],extra=[('stripes',)],taper=.09,el=.3,pr=.48,pz=.33,sg=2.62,nb=.04,rows=[1.38,2.05],tw=.17,wr=.78,seatc=(.32,.08,.06),gc=.15),
 roadster=dict(L=4.30,W=1.66,H=1.22,fa=1.02,ra=3.38,R=.325,belt=.80,hood=.84,nose=.55,cab=(1.98,2.42,2.92,3.92),deck=.86,tail=.66,doors=[2.10,2.88],hand=[2.76],hl=('round',.56,.60,.085),tl=(.56,.68,.56,.66),grille=[(-.30,.30,.36,.48,'chrome')],w='classic',bp=[],ex=[(-.07,),(.07,)],taper=.26,rt=.18,nb=.2,el=1.1,flare=.05,crown=.07,pz=.27,pr=.46,sg=3.35,tw=.18,seatc=(.36,.22,.12),rows=[2.62],wr=.70),
 muscle=dict(L=4.80,W=1.92,H=1.36,fa=.94,ra=3.72,R=.35,belt=.93,hood=.95,nose=.84,cab=(1.72,2.38,3.02,4.12),deck=1.0,tail=.98,doors=[1.92,3.12],hand=[2.96],hl=('round',.70,.72,.085),tl=(.40,.84,.80,.90),grille=[(-.58,.58,.62,.82,'b'),(-.62,.62,.22,.36,'b')],w='gold',bp=[3.14],extra=[('stripes',)],flare=.05,taper=.08,el=.35,lean=-.05,nb=.05,pr=.60,sg=3.55,gc=.15,ex=[(-.55,),(.55,)]),
 van=dict(L=5.35,W=2.0,H=2.32,fa=.98,ra=4.10,R=.35,belt=1.22,hood=1.16,nose=.96,cab=(1.02,1.86,5.18,5.30),deck=1.24,tail=1.20,doors=[1.42,2.40,3.50],hand=[2.26,2.56],hl=('sq',.56,.88,.86,1.06,.06),tl=(.84,.95,.80,1.25),grille=[(-.50,.50,.74,.92,'b'),(-.70,.70,.36,.56,'b')],w='steel',bp=[2.36],panel=2.36,van=1,norear=1,wr=.86,clad=1,sill=.12,gc=.22,taper=.08,rt=.02,tum=.03,pz=.52,pr=.70,rows=[2.05],slope=.1,extra=[('sidestripe',.95,.10,(.1,.3,.55))]),
 pickup=dict(L=5.25,W=1.90,H=1.80,fa=.92,ra=4.02,R=.39,belt=1.14,hood=1.12,nose=.96,cab=(1.36,2.06,3.02,3.36),deck=1.12,tail=1.08,doors=[1.62,2.56,3.24],hand=[2.42,3.12],hl=('sq',.48,.84,.86,1.0,.02),tl=(.78,.92,.72,1.06),grille=[(-.46,.46,.70,.96,'chrome'),(-.62,.62,.38,.54,'b')],w='alloy5',bp=[2.60],extra=[('bed',1.13,3.46,5.18)],gc=.30,clad=1,sill=.14,pz=.60,pr=.62,rows=[2.42],ag=.08,flare=.04,sg=3.2),
 police=dict(L=4.78,W=1.84,H=1.49,fa=.86,ra=3.72,R=.33,belt=.96,hood=.94,nose=.74,cab=(1.28,2.06,4.18,4.66),deck=1.02,tail=.99,doors=[1.56,2.58,3.46],hand=[2.44,3.32],hl=('sq',.44,.82,.63,.75,.04),tl=(.58,.83,.78,1.02),grille=[(-.40,.40,.54,.72,'b'),(-.62,.62,.24,.38,'b')],w='alloy5',bp=[2.62,3.50],extra=[('battenburg',),('lightbar',)],pr=.84,sg=4.32,rows=[2.5,3.35]),
 taxi=dict(L=4.72,W=1.83,H=1.46,fa=.86,ra=3.70,R=.33,belt=.95,hood=.93,nose=.72,cab=(1.30,2.10,3.22,4.02),deck=1.02,tail=.98,doors=[1.58,2.60,3.48],hand=[2.46,3.34],hl=('sq',.42,.82,.62,.74,.04),tl=(.46,.82,.78,.92),grille=[(-.36,.36,.52,.72,'b'),(-.62,.62,.22,.36,'b')],w='alloy5',bp=[2.64],extra=[('taxi',),('sidestripe',.62,.08,(.95,.75,.1))],pr=.70,sg=3.72),
 bus=dict(L=9.2,W=2.4,H=2.95,fa=2.0,ra=6.9,R=.45,belt=1.35,hood=1.30,nose=1.15,cab=(.06,.42,8.95,9.12),deck=1.35,tail=1.30,doors=[.5,1.55],hand=[],hl=('sq',.76,1.06,.72,.90,.02),tl=(1.0,1.12,.95,1.35),grille=[(-.6,.6,.42,.58,'b')],w='steel',bp=[1.6,3.0,4.4,5.8,7.2],wr=.93,taper=.05,rt=.02,el=.25,tum=.01,waist=.005,flare=.0,nb=.03,gc=.26,clad=0,pz=.45,pr=.75,rows=[.95]+[2.6+i*.85 for i in range(7)],slope=0,sg=9.0,tw=.28,ag=.08,extra=[('sidestripe',.98,.22,(.12,.35,.16))],van=1),
)
if __name__=='__main__':
    info={}
    def dump(n,o):
        with open(OUT+n+'.bin','wb') as f:
            for k in('v','n','c','m'):f.write(np.asarray(o[k],np.float32).tobytes())
        return len(o['v'])
    for n,c in CARS.items():
        o=build(c);d=o['info'];d['parts']={}
        for k in('paint','trim','glass'):
            if o[k]:d['parts'][k]=dump(f'{n}_{k}',o[k])
        d['tw']=c.get('tw',.22);d['wheel']=c['w'];info[n]=d;print(n,{k:v//3 for k,v in d['parts'].items()})
    wh={}
    for s in c_r:wh[s]=dump('wheel_'+s,wheel(.33,.22,s));print(s,wh[s]//3)
    json.dump(dict(cars=info,wheels=wh),open(OUT+'cars.json','w'))

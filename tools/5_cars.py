"""Parametric car builder: lofted, boolean-cut bodies with conformed lamps, shut lines, glasshouse, interior and wheels."""
import numpy as np,math,json,os,trimesh,manifold3d as mf
from scipy.spatial import cKDTree
OUT='/home/claude/dll/cars/';os.makedirs(OUT,exist_ok=True)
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
GC={}
def glyphs(txt,width,height,font='DejaVu Sans',weight='bold',stretch='condensed'):
    k=(txt,width,height)
    if k in GC:return GC[k]
    from matplotlib.textpath import TextPath;from matplotlib.font_manager import FontProperties;from shapely.geometry import Polygon as PG;import shapely.ops as so,mapbox_earcut as me
    tp=TextPath((0,0),txt,size=100,prop=FontProperties(family=font,weight=weight,stretch=stretch));V=[];F=[];rings=[PG(p) for p in tp.to_polygons() if len(p)>3];rings=[(q if q.is_valid else q.buffer(0)) for q in rings];rings.sort(key=lambda q:-q.area);sh=None
    for q in rings:sh=q if sh is None else sh.symmetric_difference(q)
    for g in getattr(sh,'geoms',[sh]):
        g=g.simplify(1.2);rs=[np.array(g.exterior.coords)[:-1]]+[np.array(i.coords)[:-1] for i in g.interiors];pts=np.vstack(rs).astype(np.float64);en=np.cumsum([len(q) for q in rs]).astype(np.uint32);t=me.triangulate_float64(pts,en).reshape(-1,3);o=sum(len(a) for a in V);V.append(pts);F.append(t.astype(int)+o)
    V=np.vstack(V);F=np.vstack(F);lo,hi=V.min(0),V.max(0);V=(V-(lo+hi)/2)/(hi-lo)*[width,height];GC[k]=(V,F);return V,F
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
    if c.get('cut'):man=man-mf.Manifold.cube((W+1,3.,L)).translate((-(W+1)/2,c['cut'][1],c['cut'][0]-L/2))   # chassis behind a lorry cab
    sillz=gc+c.get('sill',.10);BV,BF=np.zeros((0,3)),np.zeros((0,3),int)
    for hf_,sg in zip(man.split_by_plane((0.,1.,0.),float(sillz)),(1,-1)):
        me=hf_.to_mesh();v_=np.array(me.vert_properties)[:,:3].astype(float);f_=np.array(me.tri_verts).astype(int)
        if len(f_)==0:continue
        cap=(np.abs(v_[f_][:,:,1]-sillz)<1e-4).all(1);BF=np.vstack([BF,f_[~cap]+len(BV)]);BV=np.vstack([BV,v_])
    paint,trim,glass=Part(),Part(),Part()
    cen=BV[BF].mean(1);arch=np.zeros(len(BF),bool)
    for za in(wb0,wb1):
        d=np.hypot(cen[:,2]-(za-L/2),cen[:,1]-(R+c.get('al',.01)));arch|=(d<ar-.002)
    fn=np.cross(BV[BF[:,1]]-BV[BF[:,0]],BV[BF[:,2]]-BV[BF[:,0]]);fn/=np.linalg.norm(fn,axis=1)[:,None]+1e-12
    for za in(wb0,wb1):
        d=np.hypot(cen[:,2]-(za-L/2),cen[:,1]-(R+c.get('al',.01)));arch|=(d<ar+.012)&(np.abs(fn[:,0])>.95)&(np.abs(cen[:,0])<hw-.25)
        inw=(fn[:,1]*((R+c.get('al',.01))-cen[:,1])+fn[:,2]*((za-L/2)-cen[:,2]))>0
        arch|=(np.abs(d-ar)<.02)&(np.abs(fn[:,0])<.3)&inw
        if za==wb0:pass
    arch&=~((fn[:,1]>.45)&(np.abs(cen[:,0])<hw-.02));under=(fn[:,1]<-.7)&(cen[:,1]<gc+.2)
    low=(cen[:,1]<sillz)&~arch&~under;dark=arch|under
    if c.get('clad'):dark|=(cen[:,1]<sillz)
    tz=BV[BF][:,:,2]+L/2;wx=np.interp(cen[:,2]+L/2,t,w)*.80+.01;lid=(fn[:,1]>.5)&(cen[:,1]>gc+.25)&(tz.min(1)>ta+.05)&(tz.max(1)<td-.05)&(np.abs(BV[BF][:,:,0]).max(1)<=wx)&(cen[:,1]>np.interp(cen[:,2]+L/2,t,top)-.08)
    if c.get('panel'):lid&=cen[:,2]+L/2<c['panel']
    paint.tris(BV,BF[~dark&~lid],(1,1,1),ang=40);trim.tris(BV,BF[dark],(.025,.025,.028),.9)
    lin=(tz.min(1)>ta-.15)&(tz.max(1)<td+.10)&~lid&(cen[:,1]>gc+.10)&(np.abs(fn[:,1])<.8)&~arch;ip=BV.copy();ip[:,0]*=.955;ip[:,1]-=.012;trim.tris(ip,BF[lin][:,[0,2,1]],(.085,.085,.09) if not c.get('van') else (.20,.195,.185),.85)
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
            zt=np.interp(q,t,top)+(.012 if ta+.03<q<td-.03 else -.05);zbq=np.interp(q,t,beltl)-.02;wbq=np.interp(q,t,w)-tum-.035;r=zroof(q);rz=roof-.05*max(0,(q-(tb+tc)/2)/(L/2))*c.get('slope',1.)
            zr=lerp(zt,rz,r);wt=lerp(wbq-.02,wr,(zr-zbq)/(rz-zbq+1e-6));cr2=.035*r+cr*(1-r)
            zs_=max(zr-.055,zbq+.012);ws_=lerp(wbq,wt+.035,min(1,(zs_-zbq)/(rz-zbq+1e-6)*1.05))
            g.append([(wbq,zbq),(lerp(wbq,ws_,.14),lerp(zbq,zs_,.14)),(lerp(wbq,ws_,.90),lerp(zbq,zs_,.90)),(ws_,zs_),(wt-.03,zr-.012),(wt*.80,zr+cr2*.35),(wt*.42,zr+cr2*.85),(0,zr+cr2)])
        g=np.array(g);mm=g.shape[1];n2=len(tt);solid=c.get('panel',None)
        for sx in(1,-1):
            VV=np.zeros((n2,mm,3));VV[:,:,0]=g[:,:,0]*sx;VV[:,:,1]=g[:,:,1];VV[:,:,2]=(tt-L/2)[:,None];Q=VV.reshape(-1,3);pf,gf,bf=[],[],[]
            for i in range(n2-1):
                tm_=(tt[i]+tt[i+1])/2;zside=g[i:i+2,3,1].min()-g[i:i+2,0,1].max()
                for j in range(mm-1):
                    a,b,c_,d=i*mm+j,i*mm+j+1,(i+1)*mm+j+1,(i+1)*mm+j;f=[(a,b,c_),(a,c_,d)] if sx>0 else [(a,c_,b),(a,d,c_)]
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
    def patchT(V2,F2,face,col,off,rough=.5,metal=0,emi=0):
        o,d={'f':(np.c_[V2[:,0]*-1,V2[:,1],np.full(len(V2),-9.)],(0,0,1)),'r':(np.c_[V2[:,0],V2[:,1],np.full(len(V2),9.)],(0,0,-1)),'s+':(np.c_[np.full(len(V2),9.),V2[:,1],-V2[:,0]],(-1,0,0)),'s-':(np.c_[np.full(len(V2),-9.),V2[:,1],V2[:,0]],(1,0,0))}[face];d=np.array(d,float)
        h=ray.hit(o,d);h=np.where(np.isnan(h),np.nanmedian(h),h);X=o+d*(h-off)[:,None];nn=np.cross(X[F2[:,1]]-X[F2[:,0]],X[F2[:,2]]-X[F2[:,0]]);bad=(nn@d)>0;F3=F2.copy();F3[bad]=F2[bad][:,[0,2,1]];trim.tris(X,F3,col,rough,metal,emi,ang=50)
    qd=lambda a,b,c_,d:(lambda u,v:tuple(lerp(lerp(np.array(a),np.array(b),u),lerp(np.array(d),np.array(c_),u),v)))
    def rr(cx,cy,w_,h_,p=4):  # superellipse disc
        return lambda u,v:(cx+w_/2*v*np.sign(math.cos(2*math.pi*u))*abs(math.cos(2*math.pi*u))**(2/p),cy+h_/2*v*np.sign(math.sin(2*math.pi*u))*abs(math.sin(2*math.pi*u))**(2/p))
    hl=c['hl'];BL=(.012,.012,.014)
    for sx in(1,-1):
        if hl[0]=='round':
            _,x,z,r=hl;patch(rr(sx*x,z,r*2.25,r*2.25,2),25,4,'f',(.8,.8,.82),.006,.12,1.);patch(rr(sx*x,z,r*1.95,r*1.95,2),25,5,'f',(.22,.23,.25),.012,.06,.6,1.);patch(rr(sx*x,z,r*.8,r*.8,2),17,3,'f',(.55,.57,.6),.018,.06,.3,1.);patch(rr(sx*x,z-r*1.75,r*.9,r*.5,2),13,3,'f',(.62,.25,.03),.008,.15)
        else:
            _,x0,x1,z0,z1,sk=hl;hh=z1-z0;x1b=x1+.05;P4=lambda u0,u1,v0,v1:qd((sx*lerp(x0,x1b,u0),lerp(z0,z1,v0)+sk*u0),(sx*lerp(x0,x1b,u1),lerp(z0,z1,v0)+sk*u1),(sx*lerp(x0,x1b,u1),lerp(z0,z1,v1)+sk*u1*1.15),(sx*lerp(x0,x1b,u0),lerp(z0,z1,v1)+sk*u0))
            patch(P4(-.02,1.02,-.06,1.06),14,6,'f',(.012,.012,.014),.003,.35);patch(P4(0,1,0,1),14,6,'f',(.055,.058,.065),.005,.10,.75)
            for q in range(5):patch(P4(.03,.97,.16+q*.15,.19+q*.15),14,2,'f',(.16,.165,.175),.006,.2,.8)
            ux=(z1-z0)/(x1b-x0)
            for k_,rr_ in((.30,.40),(.66,.34)):
                cxx,czz=sx*lerp(x0,x1b,k_),lerp(z0,z1,.47)+sk*k_;patch(rr(cxx,czz,hh*rr_*2.25,hh*rr_*2.25,2),21,3,'f',(.62,.63,.66),.009,.12,1.);patch(rr(cxx,czz,hh*rr_*1.9,hh*rr_*1.9,2),21,4,'f',(.035,.04,.05),.012,.03,.4,1.);patch(rr(cxx,czz,hh*rr_*.8,hh*rr_*.8,2),15,3,'f',(.30,.33,.38),.015,.03,.5,1.)
            patch(P4(.02,.98,.85,.95),16,2,'f',(.75,.77,.80),.010,.12,0,6.);patch(P4(.02,.075,.10,.90),2,6,'f',(.75,.77,.80),.010,.12,0,6.);patch(P4(.90,.985,.10,.80),3,5,'f',(.62,.25,.03),.010,.12)
        tl=c['tl'];x0,x1,z0,z1=tl;patch(qd((sx*(x0-.012),z0-.012),(sx*(x1+.012),z0-.012),(sx*(x1+.012),z1+.012),(sx*(x0-.012),z1+.012)),8,6,'r',(.012,.012,.014),.003,.3);patch(qd((sx*x0,z0),(sx*x1,z0),(sx*x1,z1),(sx*x0,z1)),8,6,'r',(.20,.006,.008),.006,.05,.1);patch(qd((sx*lerp(x0,x1,.05),lerp(z0,z1,.62)),(sx*lerp(x0,x1,.95),lerp(z0,z1,.62)),(sx*lerp(x0,x1,.95),lerp(z0,z1,.92)),(sx*lerp(x0,x1,.05),lerp(z0,z1,.92))),8,3,'r',(.40,.01,.012),.009,.08,0,2.);patch(qd((sx*lerp(x0,x1,.62),lerp(z0,z1,.06)),(sx*lerp(x0,x1,.95),lerp(z0,z1,.06)),(sx*lerp(x0,x1,.95),lerp(z0,z1,.36)),(sx*lerp(x0,x1,.62),lerp(z0,z1,.36))),5,3,'r',(.60,.22,.03),.010,.08)
        patch(qd((sx*lerp(x0,x1,.05),lerp(z0,z1,.06)),(sx*lerp(x0,x1,.55),lerp(z0,z1,.06)),(sx*lerp(x0,x1,.55),lerp(z0,z1,.36)),(sx*lerp(x0,x1,.05),lerp(z0,z1,.36))),5,3,'r',(.55,.55,.56),.010,.08)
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
    txt_=c.get('reg','PX19 LTA')
    for fc,z,hh in(('f',pz,.062),('r',c.get('pr',.62),.062)):
        V2,F2=glyphs(txt_,.44,hh);V2=V2+[0,z];
        if fc=='r':V2=V2*[1,1]
        patchT(V2 if fc=='f' else V2,F2,fc,(.015,.015,.017),.026 if fc=='f' else .018,.6)
        z0=z;patch(qd((-.255,z0-.05),(-.225,z0-.05),(-.225,z0+.05),(-.255,z0+.05)) if fc=='r' else qd((.225,z0-.05),(.255,z0-.05),(.255,z0+.05),(.225,z0+.05)),3,3,fc,(.01,.05,.30),.024 if fc=='f' else .016,.5)
    bz=c.get('bz',(nose+hood)/2-.035)          # badge
    if not c.get('van'):patch(rr(0,min(bz,nose+.02),.085,.085,2),19,3,'f',(.75,.76,.78),.012,.15,1.);patch(rr(0,min(bz,nose+.02),.06,.06,2),15,3,'f',(.22,.02,.03),.016,.2,.3)
    # lower front: splitter, fog lamp recesses
    if not c.get('old'):
        for sx in(1,-1):
            q0=lambda u,v:(sx*lerp(hw*.66,hw*.86,u),gc+lerp(.13,.24,v)+.03*u);patch(q0,5,4,'f',(.012,.012,.014),.004,.5);patch(rr(sx*hw*.76,gc+.20,.075,.055,3),15,3,'f',(.45,.47,.5),.010,.1,.5)
        patch(qd((-hw*.80,gc+.025),(hw*.80,gc+.025),(hw*.80,gc+.075),(-hw*.80,gc+.075)),20,2,'f',(.02,.02,.022),.010,.6)
    # fuel flap, rear bumper shut line, reflectors
    patch(lambda u,v:(wb1+.36-L/2+.09*math.cos(2*math.pi*u)*(.93+.07*v),gc+(np.interp(wb1+.36,t,beltl)-gc)*.74+.075*math.sin(2*math.pi*u)*(.93+.07*v)),22,2,'s+',BL,.0015,.9) if L-wb1>.55 and not c.get('van') else None
    zb_=c.get('pr',.62)-.13;patch(qd((-hw*.94,zb_-.004),(hw*.94,zb_-.004),(hw*.94,zb_+.004),(-hw*.94,zb_+.004)),20,2,'r',BL,.0015,.9)
    for sx in(1,-1):patch(qd((sx*hw*.62,gc+.20),(sx*hw*.80,gc+.20),(sx*hw*.80,gc+.235),(sx*hw*.62,gc+.235)),5,2,'r',(.45,.01,.01),.006,.12)
    patch(qd((-hw*.72,gc+.06),(hw*.72,gc+.06),(hw*.72,gc+.17),(-hw*.72,gc+.17)),16,4,'r',(.03,.03,.032),.006,.8)
    # bonnet + boot lines
    if ta>.7 and not c.get('van'):
        for sx in(1,-1):patch(lambda u,v:(sx*(np.interp(lerp(.12,ta-.03,u),t,w)*.84+(v-.5)*.008),lerp(.12,ta-.03,u)-L/2),16,2,'t',BL,.0015,.9)
        patch(lambda u,v:(lerp(-1,1,u)*hw*.72,.10-L/2+nb*abs(lerp(-1,1,u))**2+v*.008),14,2,'t',BL,.0015,.9)
        # wipers
    for sx in(-.35,.28):
        a,b=box((sx,np.interp(ta,t,top)+cr+.03,ta+.03-L/2),(.55,.012,.02),rx(0));trim.tris(a,b,BL,.7)
    for q in c.get('ex',[(-.45,)]):
        a,b=cyl(.032,.16,14,'z');trim.tris(a+[q[0],gc+(.05 if not c.get('sx') else .125),L/2-(.06 if not c.get('sx') else .035)],b,(.7,.7,.72),.2,1.)
    # -------- interior
    fl=gc+.10;ic=(.055,.055,.06);sc=c.get('seatc',(.09,.09,.10));x=hw*.42
    a,b=rbox((0,(np.interp(ta,t,top)-.03+fl+.35)/2+.06,ta+.26-L/2),(hw*1.66,.30,.42),.06);trim.tris(a,b,ic,.8)
    a,b=box((0,fl,(ta+td)/2-L/2),(hw*1.6,.03,td-ta-.3));trim.tris(a,b,ic,.95)
    rowsS=c.get('rows',[tb+.42]+([tb+1.25] if tc-tb>1.1 else []))
    for ri,q in enumerate(rowsS):
        for sx in((-1,1) if ri==0 or True else (0,)):
            a,b=rbox((sx*x,fl+.24,q-L/2),(.46,.16,.48),.05);trim.tris(a,b,sc,.85);a,b=rbox((sx*x,fl+min(.55,Hh-.55-fl),q+.27-L/2),(.44,.60,.13),.05,rx(.25));trim.tris(a,b,sc,.85);a,b=rbox((sx*x,min(fl+.92,Hh-.24),q+.37-L/2),(.24,.15,.09),.04);trim.tris(a,b,sc,.85)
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
        elif k=='poptop':
            a,b=rbox((0,roof+.075,(tb+tc)/2-L/2+.05),(wr*1.62,.15,tc-tb-.35),.07);paint.tris(a,b,(1,1,1),ang=40);a,b=box((0,roof+.02,(tb+tc)/2-L/2+.05),(wr*1.60,.05,tc-tb-.40));trim.tris(a,b,(.03,.03,.03),.8)
        elif k=='rack':
            for q in np.arange(tb+.05,tc,.22):a,b=rbox((0,roof+.10,q-L/2),(wr*1.7,.025,.05),.01);trim.tris(a,b,(.05,.05,.05),.6)
            for sx in(-1,1):
                a,b=rbox((sx*wr*.85,roof+.115,(tb+tc)/2-L/2),(.04,.045,tc-tb),.015);trim.tris(a,b,(.04,.04,.04),.5)
                for q in(tb+.15,(tb+tc)/2,tc-.15):a,b=box((sx*wr*.85,roof+.05,q-L/2),(.03,.12,.04));trim.tris(a,b,(.04,.04,.04),.6)
        elif k=='bed':
            z0,t0,t1=e[1:];trim.tris(*box((0,z0+.003,(t0+t1)/2-L/2),(W-.34,.02,t1-t0)),(.02,.02,.02),.9)
            for sx in(-1,1):a,b=rbox((sx*(hw-.09),z0+.17,(t0+t1)/2-L/2),(.10,.36,t1-t0),.03);paint.tris(a,b,(1,1,1))
            a,b=rbox((0,z0+.17,t1-L/2),(W-.16,.36,.07),.03);paint.tris(a,b,(1,1,1))
        elif k=='sidestripe':
            for sf in('s+','s-'):patch(qd((.5-L/2,e[1]),(L-.4-L/2,e[1]),(L-.4-L/2,e[1]+e[2]),(.5-L/2,e[1]+e[2])),34,3,sf,e[3],.003,.3)
        elif k=='wood':
            for sf in('s+','s-'):patch(qd((wb0+.5-L/2,.52),(L-.25-L/2,.52),(L-.25-L/2,.80),(wb0+.5-L/2,.80)),30,3,sf,(.33,.17,.07),.004,.35)
    return dict(paint=paint.out(),trim=trim.out(),glass=glass.out(),info=dict(L=L,W=W,H=Hh,fa=wb0-L/2,ra=wb1-L/2,R=R,track=hw-tw/2-.02,seat=[round(x,2),round(fl+.30,2),round(rowsS[0]-L/2,2)],hood=round(hood,2)))
def mkpatch(ray,trim):
    dirs={'f':(0,0,1),'r':(0,0,-1),'s+':(-1,0,0),'s-':(1,0,0),'t':(0,-1,0)}
    def org(uv,face):
        n=len(uv);return {'f':np.c_[uv[:,0],uv[:,1],np.full(n,-9.)],'r':np.c_[uv[:,0],uv[:,1],np.full(n,9.)],'s+':np.c_[np.full(n,9.),uv[:,1],uv[:,0]],'s-':np.c_[np.full(n,-9.),uv[:,1],uv[:,0]],'t':np.c_[uv[:,0],np.full(n,9.),uv[:,1]]}[face]
    def put(uv,Fc,face,col,off,rough,metal,emi,P_):
        o=org(uv,face);d=np.array(dirs[face],float);h=ray.hit(o,d);ok=~np.isnan(h)
        if not ok.any():return
        X=o+d*(np.where(ok,h,0)-off)[:,None];Fc=Fc[ok[Fc].all(1)]
        if len(Fc)==0:return
        nn=np.cross(X[Fc[:,1]]-X[Fc[:,0]],X[Fc[:,2]]-X[Fc[:,0]]);bad=(nn@d)>0;Fc=Fc.copy();Fc[bad]=Fc[bad][:,[0,2,1]];(P_ or trim).tris(X,Fc,col,rough,metal,emi,ang=50)
    def patch(fun,nu,nv,face,col,off=.004,rough=.3,metal=0,emi=0,P_=None):put(np.array([fun(i/(nu-1),j/(nv-1)) for i in range(nu) for j in range(nv)]),grid_faces(nu,nv),face,col,off,rough,metal,emi,P_)
    def text(tx,cx,cy,w,h,face,col,off=.006,rough=.4,emi=0,**kw):V2,F2=glyphs(tx,w,h,**kw);m={'f':-1,'r':1,'s+':-1,'s-':1}[face];put(V2*[m,1]+[cx,cy],F2,face,col,off,rough,0,emi,None)
    return patch,text
QD=lambda a,b,c_,d:(lambda u,v:tuple(lerp(lerp(np.array(a),np.array(b),u),lerp(np.array(d),np.array(c_),u),v)))
RQ=lambda x0,x1,z0,z1:QD((x0,z0),(x1,z0),(x1,z1),(x0,z1))
def RR(cx,cy,w_,h_,p=6):return lambda u,v:(cx+w_/2*v*np.sign(math.cos(2*math.pi*u))*abs(math.cos(2*math.pi*u))**(2/p),cy+h_/2*v*np.sign(math.sin(2*math.pi*u))*abs(math.sin(2*math.pi*u))**(2/p))
def rnd(pts,rad,n=6):     # polygon with rounded corners; rad per corner
    P=np.array(pts,float);o=[];m=len(P);rad=[rad]*m if np.isscalar(rad) else rad
    for i in range(m):
        p,a,b=P[i],P[i-1],P[(i+1)%m];r_=min(rad[i],np.linalg.norm(a-p)*.49,np.linalg.norm(b-p)*.49);s0=p+(a-p)/np.linalg.norm(a-p)*r_;s1=p+(b-p)/np.linalg.norm(b-p)*r_
        for k in range(n+1):t=k/n;o.append((1-t)**2*s0+2*t*(1-t)*p+t*t*s1)
    return np.array(o)
def coach(side,W,rp=.10,re=.05):
    """a coachbuilt body: the side profile (z,y) carried across the width, corners rounded in plan and in section"""
    ex=lambda poly,h:mf.CrossSection([np.asarray(poly,np.float64)[::(1 if sum((poly[i-1][0]*poly[i][1]-poly[i][0]*poly[i-1][1]) for i in range(len(poly)))>0 else -1)]]).extrude(h)
    z0,z1=side[:,0].min(),side[:,0].max();y0,y1=side[:,1].min(),side[:,1].max()
    a=ex(side,W).translate((0,0,-W/2)).rotate((0,-90,0)) # (z,y,x) -> x across
    m=a.to_mesh();v=np.array(m.vert_properties)[:,:3];a=mf.Manifold(mf.Mesh(np.asarray(np.c_[v[:,0],v[:,1],v[:,2]],np.float32),m.tri_verts))
    plan=rnd([(-W/2,z0),(W/2,z0),(W/2,z1),(-W/2,z1)],rp);b=ex(np.c_[plan[:,0],-plan[:,1]],y1-y0+2).rotate((-90,0,0)).translate((0,y0-1,0))
    sec=rnd([(-W/2,y0),(W/2,y0),(W/2,y1),(-W/2,y1)],[.03,.03,re*2,re*2]);c_=ex(sec,z1-z0+2).translate((0,0,z0-1));q=a^b^c_
    me=q.to_mesh();return np.array(me.vert_properties)[:,:3].astype(float),np.array(me.tri_verts).astype(int),q
def windowp(patch,cx,cy,w,h,face,blind=.35):
    patch(RR(cx,cy,w+.07,h+.07,7),33,3,face,(.02,.02,.022),.004,.45);patch(RR(cx,cy,w,h,7),33,5,face,(.035,.042,.048),.009,.04,.0);patch(RQ(cx-w*.44,cx+w*.44,cy+h*(.44-blind),cy+h*.44),6,2,face,(.42,.40,.36),.0095,.7)
    patch(RQ(cx-w*.44,cx+w*.44,cy-h*.44,cy-h*.36),6,2,face,(.10,.10,.11),.011,.5)
def caravan(c):
    L,W,H,gy=c['L'],c['W'],c['H'],.46;z0,z1=-L/2,L/2;paint,trim,glass=Part(),Part(),Part()   # body only; the drawbar reaches out in front
    side=rnd([(z0+.10,gy),(z0-.0,gy+.62),(z0+.18,H-.34),(z0+.62,H),(z1-.30,H-.03),(z1,H-.45),(z1-.03,gy)],[.12,.35,.30,.5,.25,.35,.06],8);BV,BF,man=coach(side,W,.14,.05)
    R=c['R'];za=c['ax'];q,f=cyl(R+.07,.40,32);
    for sx in(-1,1):man=man-mf.Manifold(mf.Mesh(np.asarray(q+[sx*(W/2-.12),R+.02,za],np.float32),np.asarray(f,np.uint32)))
    me=man.to_mesh();BV=np.array(me.vert_properties)[:,:3].astype(float);BF=np.array(me.tri_verts).astype(int);cen=BV[BF].mean(1);fn=np.cross(BV[BF[:,1]]-BV[BF[:,0]],BV[BF[:,2]]-BV[BF[:,0]]);fn/=np.linalg.norm(fn,axis=1)[:,None]+1e-12
    dk=((fn[:,1]<-.7)&(cen[:,1]<gy+.05))|((np.hypot(cen[:,2]-za,cen[:,1]-R-.02)<R+.085)&(np.abs(fn[:,0])<.95))|((np.hypot(cen[:,2]-za,cen[:,1]-R-.02)<R+.05)&(np.abs(cen[:,0])<W/2-.05));paint.tris(BV,BF[~dk],(1,1,1),ang=32);trim.tris(BV,BF[dk],(.03,.03,.033),.9)
    patch,text=mkpatch(Ray(BV,BF),trim);G1,G2=c['stripe']
    # sides: skirt, swooping decals, windows, door on the nearside
    for sf,sx in(('s+',1),('s-',-1)):
        patch(RQ(z0+.12,z1-.05,gy+.015,gy+.13),44,3,sf,(.55,.56,.57),.004,.5)
        for k,(col,o) in enumerate(((G1,0.),(G2,.075))):patch(lambda u,v,o=o:(lerp(z0+.35,z1-.12,u),gy+.42+o+.30*u**2.2+(v-.5)*.05),40,3,sf,col,.004+.0005*k,.35)
        ws=[(z0+1.15,1.15),(z0+L*.56 if sx<0 else z0+L*.45,.75),(z1-.85,.95)] if sx>0 else [(z0+1.15,1.15),(z1-.95,.95)]
        for cx,w in ws:windowp(patch,cx,gy+1.28,w,.60,sf)
        text(c['name'],z0+1.45 if sx<0 else z1-1.3,H-.32,1.15,.12,sf,(.10,.13,.22),.006,.35)
        for q in(z0+.25,z1-.25):patch(RQ(q-.03,q+.03,gy+.2,gy+.23),2,2,sf,(.7,.30,.03),.01,.15)
        if sx<0:
            dz=z0+L*.52;patch(RR(dz,gy+1.00,.66,1.86,9),41,2,sf,(.02,.02,.022),.003,.8);patch(RR(dz,gy+1.00,.645,1.845,9),41,8,sf,(.72,.72,.70),.0045,.30);windowp(patch,dz,gy+1.45,.40,.42,sf,.2);patch(RQ(dz+.24,dz+.29,gy+.92,gy+1.04),3,3,sf,(.04,.04,.04),.02,.4)
            a,b=rbox((sx*(W/2+.03),gy-.10,dz),(.26,.05,.60),.015);trim.tris(a,b,(.10,.10,.11),.8)
            patch(RQ(dz+.62,dz+1.02,gy+.36,gy+.62),4,3,sf,(.63,.63,.62),.005,.5)
        else:patch(RQ(z1-1.55,z1-1.13,gy+.25,gy+.62),4,3,sf,(.62,.62,.61),.005,.5);patch(RQ(z1-1.5,z1-1.18,gy+.70,gy+.73),3,2,sf,(.2,.2,.2),.006,.6)
    # front: three windows in one band, gas locker lid
    for cx,w in((0,.92),(-.76,.42),(.76,.42)):windowp(patch,cx,gy+1.33,w,.58,'f')
    patch(RR(0,gy+.52,W*.80,.56,9),41,2,'f',(.02,.02,.022),.003,.8);patch(RR(0,gy+.52,W*.80-.015,.545,9),41,5,'f',(.70,.70,.68),.0045,.3);patch(RQ(-.10,.10,gy+.70,gy+.74),3,2,'f',(.05,.05,.05),.02,.4)
    for sx in(-1,1):
        patch(RQ(sx*(W/2-.13)-.03,sx*(W/2-.13)+.03,H-.60,H-.55),2,2,'f',(.8,.8,.8),.01,.2)
        a,b=cyl(.014,.36,8,'x');trim.tris(a+[sx*(W/2-.32),gy+.92,z0-.045],b,(.75,.75,.76),.3,.8)
        # rear lamp clusters
        x=sx*(W/2-.17);patch(RR(x,gy+.55,.20,.78,6),25,3,'r',(.02,.02,.022),.005,.4)
        for dy,cl,em in((.80,(.42,.01,.012),2.),(.62,(.62,.25,.03),0),(.46,(.6,.6,.6),0),(.30,(.42,.01,.012),2.)):patch(RR(x,gy+dy,.13,.13,2),19,3,'r',cl,.014,.1,0,em)
        patch(RQ(sx*(W/2-.20)-.05,sx*(W/2-.20)+.05,H-.38,H-.345),3,2,'r',(.42,.01,.012),.01,.15,0,2.)
        a,b=cyl(.014,.50,8,'y');trim.tris(a+[sx*(W/2-.36),gy+1.0,z1+.03],b,(.75,.75,.76),.3,.8)
    windowp(patch,0,gy+1.30,1.35,.58,'r');patch(RQ(-.27,.27,gy+.36,gy+.48),4,3,'r',(.88,.66,.05),.012,.5);text(c['reg'],0,gy+.42,.45,.065,'r',(.015,.015,.017),.018);text(c['name'],0,gy+.80,.95,.13,'r',(.10,.13,.22),.006,.35);patch(RQ(-W/2+.05,W/2-.05,gy+.02,gy+.20),20,3,'r',(.55,.56,.57),.004,.5)
    # roof: lights and vents
    for x,z,w,l in((0,-L*.18,.72,.72),(.25,L*.22,.42,.42),(-.45,L*.34,.30,.30)):a,b=rbox((x,H+.035,z),(w,.10,l),.04);trim.tris(a,b,(.62,.63,.64),.35)
    a,b=cyl(.02,.5,8,'y');trim.tris(a+[.7,H+.22,L*.05],b,(.6,.6,.6),.4);a,b=rbox((.7,H+.47,L*.05),(.36,.05,.10),.02);trim.tris(a,b,(.6,.6,.6),.4)
    # chassis: A-frame, coupling, jockey wheel, steadies, spats
    hz=z0-1.18
    for sx in(-1,1):
        p0,p1=np.array([sx*.55,gy-.06,z0+.5]),np.array([sx*.04,gy-.04,hz+.18]);d=p1-p0;l=np.linalg.norm(d);d/=l;xx=np.cross([0,1,0],d);xx/=np.linalg.norm(xx);M=np.c_[xx,np.cross(d,xx),d];V_,f=rbox((0,0,0),(.055,.10,l),.012);trim.tris(V_@M.T+(p0+p1)/2,f,(.33,.34,.35),.45,.7)
        for z in(z0+.55,z1-.4):a,b=box((sx*(W/2-.35),gy-.03,z),(.05,.06,.42));trim.tris(a,b,(.30,.31,.32),.5,.6)
    a,b=rbox((0,gy-.02,hz+.12),(.10,.12,.34),.03);trim.tris(a,b,(.10,.10,.11),.5);a,b=rbox((0,gy+.07,hz+.22),(.05,.05,.32),.015,rx(-.35));trim.tris(a,b,(.45,.02,.02),.4);a,b=cyl(.025,.70,10,'y');trim.tris(a+[.13,gy-.02,hz+.42],b,(.6,.61,.62),.3,.8);a,b=cyl(.085,.06,16);trim.tris(a+[.13,.10,hz+.42],b,(.03,.03,.03),.8);a,b=rbox((0,gy+.01,z0-.30),(.80,.03,.62),.012);trim.tris(a,b,(.25,.26,.27),.7,.3)
    return dict(paint=paint.out(),trim=trim.out(),glass=None,info=dict(L=L,W=W,H=H,fa=za,ra=za,R=R,track=W/2-.17,seat=[0,1,0],hood=1.2,hitch=round(hz,3),hy=round(gy-.02,3)))
def motorhome(c):
    o=build(c);W,H,L=2.26,c['HB'],c['L'];paint,trim=Part(),Part();gy=.50;zf=2.12-L/2;zp=1.02-L/2;z1=L/2
    side=rnd([(zf,gy),(zf,2.02),(zp+.10,2.06),(zp,2.24),(zp+.42,H),(z1-.10,H-.02),(z1,H-.35),(z1-.02,gy)],[.03,.03,.12,.12,.35,.10,.25,.05],7);BV,BF,man=coach(side,W,.09,.05);R=c['R'];za=c['ra']-L/2;q,f=cyl(R+.08,.40,32)
    for sx in(-1,1):man=man-mf.Manifold(mf.Mesh(np.asarray(q+[sx*(W/2-.12),R+.02,za],np.float32),np.asarray(f,np.uint32)))
    me=man.to_mesh();BV=np.array(me.vert_properties)[:,:3].astype(float);BF=np.array(me.tri_verts).astype(int);cen=BV[BF].mean(1);fn=np.cross(BV[BF[:,1]]-BV[BF[:,0]],BV[BF[:,2]]-BV[BF[:,0]]);fn/=np.linalg.norm(fn,axis=1)[:,None]+1e-12
    dk=((fn[:,1]<-.7)&(cen[:,1]<gy+.05))|((np.hypot(cen[:,2]-za,cen[:,1]-R-.02)<R+.095)&(np.abs(fn[:,0])<.95))|((np.hypot(cen[:,2]-za,cen[:,1]-R-.02)<R+.06)&(np.abs(cen[:,0])<W/2-.05));paint.tris(BV,BF[~dk],(1,1,1),ang=32);trim.tris(BV,BF[dk],(.03,.03,.033),.9);patch,text=mkpatch(Ray(BV,BF),trim);G1,G2=c['stripe']
    for sf,sx in(('s+',1),('s-',-1)):
        patch(RQ(zf+.04,z1-.05,gy+.01,gy+.12),30,2,sf,(.55,.56,.57),.004,.5)
        for col,o_ in((G1,0.),(G2,.085)):patch(lambda u,v,o_=o_:(lerp(zf+.08,z1-.1,u),gy+.52+o_+.22*u**2+(v-.5)*.055),30,3,sf,col,.004,.35)
        for cx,w in(((zf+.95,.95),(z1-1.0,.95)) if sx>0 else ((zf+.75,.75),(z1-.75,.8))):windowp(patch,cx,gy+1.32,w,.55,sf)
        windowp(patch,zp+.85,2.56,.62,.30,sf);text(c['name'],z1-1.35,H-.28,1.2,.13,sf,(.10,.13,.22),.006,.35)
        if sx<0:
            dz=(zf+z1)/2+.05;patch(RR(dz,gy+.98,.64,1.82,9),41,2,sf,(.02,.02,.022),.003,.8);patch(RR(dz,gy+.98,.625,1.805,9),41,8,sf,(.72,.72,.70),.0045,.30);windowp(patch,dz,gy+1.42,.38,.40,sf,.2)
        a,b=rbox((sx*(W/2+.05),H-.10,.55),(.10,.12,3.0),.04);trim.tris(a,b,(.70,.71,.72),.35) if sx<0 else None
    for sx in(-1,1):
        x=sx*(W/2-.13);patch(RR(x,gy+.62,.16,.80,6),25,3,'r',(.02,.02,.022),.005,.4)
        for dy,cl,em in((.88,(.42,.01,.012),2.),(.66,(.62,.25,.03),0),(.46,(.42,.01,.012),2.)):patch(RR(x,gy+dy,.12,.15,3),19,3,'r',cl,.014,.1,0,em)
    windowp(patch,0,gy+1.42,1.0,.45,'r');patch(RQ(-.27,.27,gy+.20,gy+.32),4,3,'r',(.88,.66,.05),.012,.5);text(c['reg'],0,gy+.26,.45,.065,'r',(.015,.015,.017),.018)
    for sx in(-1,1):                 # bike rack rails
        a,b=rbox((sx*.42,gy+.95,z1+.06),(.035,1.1,.035),.01);trim.tris(a,b,(.6,.61,.62),.3,.8)
    a,b=rbox((0,gy+.42,z1+.20),(1.5,.04,.30),.012);trim.tris(a,b,(.5,.51,.52),.3,.8)
    for x,z,w in((0,-.4,.6),(.3,1.4,.42)):a,b=rbox((x,H+.03,z),(w,.09,w),.03);trim.tris(a,b,(.62,.63,.64),.35)
    a,b=rbox((-.35,H+.035,.6),(.98,.03,1.5),.01);trim.tris(a,b,(.015,.02,.05),.12,.3)          # solar panel
    for k,p in(('paint',paint.out()),('trim',trim.out())):o[k]={q:np.concatenate([o[k][q],p[q]]) for q in 'vncm'}
    o['info'].update(W=2.28,H=H);return o
def tail_(patch,text,W,y,reg,name,ny):
    for sx in(-1,1):
        x=sx*(W/2-.24);patch(RR(x,y,.38,.15,6),25,3,'r',(.02,.02,.022),.005,.4)
        for dx,cl,em in((-.11,(.42,.01,.012),2.),(0,(.62,.25,.03),0),(.11,(.42,.01,.012),2.)):patch(RR(x+dx,y,.095,.11,3),17,3,'r',cl,.014,.1,0,em)
        patch(RQ(sx*(W/2-.10)-.05,sx*(W/2-.10)+.05,ny+.42,ny+.46),3,2,'r',(.42,.01,.012),.01,.15,0,2.)
    if reg:patch(RQ(-.27,.27,y-.055,y+.055),4,3,'r',(.88,.66,.05),.012,.5);text(reg,0,y,.45,.065,'r',(.015,.015,.017),.018)
def cargo(paint,trim,z0,z1,W,y0,y1,name,col,reg,R=0,arch=(),curtain=0):   # a lorry box: panels, straps or ribs, rear doors, reflective tape
    side=rnd([(z0,y0),(z0,y1),(z1,y1),(z1,y0)],[.03,.10,.06,.03],5);BV,BF,man=coach(side,W,.06,.03);cen=BV[BF].mean(1);fn=np.cross(BV[BF[:,1]]-BV[BF[:,0]],BV[BF[:,2]]-BV[BF[:,0]]);fn/=np.linalg.norm(fn,axis=1)[:,None]+1e-12
    dk=(fn[:,1]<-.7);paint.tris(BV,BF[~dk],(1,1,1),ang=32);trim.tris(BV,BF[dk],(.03,.03,.033),.9);patch,text=mkpatch(Ray(BV,BF),trim);L=z1-z0;h=y1-y0
    for sf,sx in(('s+',1),('s-',-1)):
        patch(RQ(z0+.03,z1-.03,y0+.01,y0+.12),40,2,sf,(.30,.31,.32),.006,.5,.6);patch(RQ(z0+.03,z1-.03,y1-.09,y1-.03),40,2,sf,(.45,.46,.47),.006,.5,.6)
        patch(RQ(z0+.10,z1-.10,y0+.14,y0+h*.30),40,3,sf,col,.004,.45)
        n=int(L/(.62 if curtain else 1.25))
        for i in range(1,n):
            z=z0+L*i/n;patch(RQ(z-.018,z+.018,y0+.10,y1-.09 if not curtain else y0+.62),2,8,sf,(.16,.16,.17) if curtain else (.62,.63,.64),.008,.6)
        text(name,(z0+z1)/2,y0+h*.62,min(L*.72,5.4),h*.20,sf,tuple(q*.8 for q in col),.007,.4)
        for i in range(int(L/.55)):patch(RQ(z0+.2+i*.55,z0+.45+i*.55,y0+.045,y0+.085),2,2,sf,(.80,.42,.03),.009,.25)
        patch(RQ(z0+.05,z0+.13,y0+.3,y0+.36),2,2,sf,(.8,.8,.8),.01,.2)
    patch(RQ(-W/2+.05,W/2-.05,y0+.02,y1-.03),14,14,'r',(.60,.61,.62),.004,.4);patch(RQ(-.012,.012,y0+.04,y1-.05),2,12,'r',(.05,.05,.05),.008,.8)
    for x in(-.30,-.62,.30,.62):patch(RQ(x-.016,x+.016,y0+.06,y1-.06),2,12,'r',(.38,.39,.40),.02,.35,.8);patch(RQ(x-.05,x+.05,y0+h*.36,y0+h*.40),2,2,'r',(.25,.26,.27),.03,.35,.8)
    for i in range(6):x0=-W/2+.12+i*(W-.24)/6;patch(RQ(x0,x0+(W-.24)/6*.96,y0+.05,y0+.15),2,2,'r',(.75,.04,.03) if i%2 else (.80,.55,.05),.012,.25)
    text(name,0,y0+h*.70,W*.72,h*.10,'r',tuple(q*.8 for q in col),.007,.4)
def under(trim,z0,z1,W,y):                                  # chassis rails, side guards
    for sx in(-1,1):
        a,b=box((sx*.42,y-.16,(z0+z1)/2),(.09,.24,z1-z0));trim.tris(a,b,(.05,.05,.055),.7,.3)
def merge(o,**pp):
    for k,p in pp.items():
        q=p.out();o[k]={x:np.concatenate([o[k][x],q[x]]) for x in 'vncm'}
def deflect(paint,z,W,y,h,d):                                # wind deflector over the cab
    V=np.array([(sx*W/2*w_,yy,zz) for sx in(-1,1) for w_,yy,zz in((.86,y,z),(.94,y,z+d),(.80,y+h,z+d),(.72,y+h*.93,z+d*.80))]);F=[(0,1,2),(0,2,3),(4,6,5),(4,7,6),(0,3,7),(0,7,4),(3,2,6),(3,6,7),(1,5,6),(1,6,2)];paint.tris(V,np.array(F),(1,1,1),ang=25)
def tankandbits(trim,W,z,y=.62):
    for sx in(-1,1):a,b=cyl(.27,1.0,20,'z');trim.tris(a+[sx*(W/2-.32),y,z],b,(.55,.56,.58),.3,.9);[trim.tris(*box((sx*(W/2-.32),y,z+q),(.57,.57,.04)),(.1,.1,.1),.6) for q in(-.3,.3)]
def lorry(c):
    o=build(c);L=c['L'];paint,trim=Part(),Part();z0=c['cab'][3]+.12-L/2;z1=L/2;cargo(paint,trim,z0,z1,2.46,1.10,3.62,c['name'],c['stripe'],c['reg'])
    under(trim,z0-.2,z1-.1,2.4,1.1);tankandbits(trim,2.46,z0+1.1);deflect(paint,c['cab'][1]+.15-L/2,2.2,c['H']-.02,.72,z0-(c['cab'][1]+.15-L/2)-.05)
    a,b=rbox((0,.50,z1+.03),(2.36,.20,.10),.02);trim.tris(a,b,(.06,.06,.065),.6);P2,t2=mkpatch(Ray(*(a,b)),trim);tail_(P2,t2,2.36,.50,'','',2.9)
    merge(o,paint=paint,trim=trim);o['info'].update(W=2.46,H=3.62);return o
def tractor(c):
    o=build(c);L=c['L'];paint,trim=Part(),Part();za=c['ra']-L/2;a,b=cyl(.50,.07,28,'y');trim.tris(a+[0,1.10,za-.1],b,(.03,.03,.032),.5,.6);under(trim,c['cab'][3]-L/2,L/2-.1,2.3,1.02);tankandbits(trim,2.4,c['cab'][3]+.75-L/2)
    z=c['cab'][1]+.10-L/2;deflect(paint,z,2.25,c['H']-.02,.80,c['cab'][3]-c['cab'][1]-.12)
    for sx in(-1,1):a,b=cyl(.07,1.9,14,'y');trim.tris(a+[sx*.98,2.1,c['cab'][3]+.16-L/2],b,(.7,.7,.72),.2,.95);a,b=box((sx*(2.4/2-.22),1.13,za),(.50,.03,1.15));trim.tris(a,b,(.03,.03,.03),.8)
    merge(o,paint=paint,trim=trim);o['info'].update(H=c['H']+.78,fw=round(za-.1,3),fwh=1.14);return o
def semi(c):
    L,W,H,R=c['L'],c['W'],c['H'],c['R'];paint,trim=Part(),Part();cargo(paint,trim,-L/2,L/2,W,1.18,H,c['name'],c['stripe'],c['reg'],curtain=1);under(trim,-L/2+.3,L/2-.1,W,1.18);za=c['ax']
    for z in(za-1.32,za+1.32):
        w=wheel(R,.34,'steel')
        for sx in(-1,1):
            v=w['v'].reshape(-1,3).copy();n_=w['n'].reshape(-1,3).copy()
            if sx<0:v[:,[0,2]]*=-1;n_[:,[0,2]]*=-1
            v=v+[sx*(W/2-.20),R,z];trim_x.append(dict(v=v.astype(np.float32),n=n_.astype(np.float32),c=w['c'],m=w['m']))
    for sx in(-1,1):
        a,b=box((sx*(W/2-.20),2*R+.05,za),(.36,.03,3.7));trim.tris(a,b,(.03,.03,.03),.8);a,b=box((sx*(W/2-.05),.72,-.9),(.03,.12,L*.38));trim.tris(a,b,(.5,.51,.52),.4,.7);a,b=box((sx*(W/2-.05),.95,-.9),(.03,.12,L*.38));trim.tris(a,b,(.5,.51,.52),.4,.7);a,b=box((sx*.75,.62,-L/2+2.5),(.12,1.1,.12));trim.tris(a,b,(.2,.2,.21),.6)
    a,b=rbox((0,.62,L/2-.10),(2.4,.22,.10),.02);trim.tris(a,b,(.06,.06,.065),.6);P2,t2=mkpatch(Ray(a,b),trim);tail_(P2,t2,2.4,.62,c['reg'],'',3.0)
    t=trim.out();n0=len(t['v'])
    for w in trim_x:
        for k in'vncm':t[k]=np.concatenate([t[k],np.asarray(w[k]).reshape(-1,np.asarray(t[k]).shape[1] if np.asarray(t[k]).ndim>1 else 1) if np.asarray(t[k]).ndim>1 else np.asarray(w[k]).ravel()])
    trim_x.clear();return dict(paint=paint.out(),trim=t,glass=None,info=dict(L=L,W=W,H=H,fa=za,ra=za,R=R,track=W/2-.20,seat=[0,1,0],hood=1.2,hitch=round(-L/2+1.05,3),hy=1.14))
trim_x=[]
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
 supermini=dict(reg='MF12 WNG',L=3.85,W=1.70,H=1.46,fa=.72,ra=3.24,R=.305,belt=.93,hood=.92,nose=.70,cab=(.86,1.62,3.05,3.62),deck=.98,tail=.93,doors=[1.18,2.28],hand=[2.12],hl=('sq',.42,.72,.62,.75,.05),tl=(.52,.76,.72,1.0),grille=[(-.36,.36,.60,.68,'chrome'),(-.52,.52,.25,.38,'b')],w='steel',bp=[2.32],pr=.80,sg=3.2),
 hothatch=dict(reg='PO68 RST',L=4.28,W=1.80,H=1.44,fa=.84,ra=3.47,R=.325,belt=.95,hood=.93,nose=.70,cab=(1.05,1.88,3.35,4.02),deck=1.0,tail=.95,doors=[1.38,2.38,3.18],hand=[2.24,3.06],hl=('sq',.44,.80,.60,.73,.05),tl=(.52,.80,.74,.96),grille=[(-.42,.42,.58,.70,'b'),(-.62,.62,.22,.40,'b')],w='black',bp=[2.42],extra=[('spoiler',1.40,4.02,1.15)],ex=[(-.5,),(.5,)],flare=.035,pr=.82,sg=3.62,gc=.14),
 saloon=dict(reg='BX15 EXC',L=4.72,W=1.83,H=1.44,fa=.86,ra=3.70,R=.33,belt=.95,hood=.93,nose=.72,cab=(1.30,2.10,3.22,4.02),deck=1.02,tail=.98,doors=[1.58,2.60,3.48],hand=[2.46,3.34],hl=('sq',.42,.82,.62,.74,.04),tl=(.46,.82,.78,.92),grille=[(-.36,.36,.52,.72,'chrome'),(-.62,.62,.22,.36,'b')],w='alloy5',bp=[2.64],ex=[(-.55,),(.55,)],pr=.70,sg=3.72),
 estate=dict(reg='PK17 FEL',L=4.78,W=1.84,H=1.49,fa=.86,ra=3.72,R=.33,belt=.96,hood=.94,nose=.74,cab=(1.28,2.06,4.18,4.66),deck=1.02,tail=.99,doors=[1.56,2.58,3.46],hand=[2.44,3.32],hl=('sq',.44,.82,.63,.75,.04),tl=(.58,.83,.78,1.02),grille=[(-.40,.40,.54,.72,'chrome'),(-.62,.62,.24,.38,'b')],w='alloy5',bp=[2.62,3.50],extra=[('rails',)],pr=.84,sg=4.32,rows=[2.5,3.35]),
 suv=dict(reg='PJ70 HIL',L=4.66,W=1.90,H=1.70,fa=.88,ra=3.62,R=.37,belt=1.10,hood=1.08,nose=.88,cab=(1.18,1.96,3.92,4.52),deck=1.15,tail=1.10,doors=[1.50,2.52,3.38],hand=[2.38,3.24],hl=('sq',.44,.84,.82,.93,.03),tl=(.56,.86,.92,1.10),grille=[(-.42,.42,.66,.92,'chrome'),(-.62,.62,.32,.46,'b')],w='alloy5',bp=[2.56,3.42],extra=[('rails',)],gc=.23,clad=1,sill=.16,pz=.56,pr=.74,sg=4.2,rows=[2.42,3.24],ag=.07),
 fellranger=dict(old=1,reg='H110 FEL',L=4.35,W=1.86,H=1.96,fa=.72,ra=3.30,R=.40,belt=1.18,hood=1.12,nose=1.08,cab=(1.40,1.62,4.10,4.32),deck=1.18,tail=1.14,doors=[1.46,2.40,3.20],hand=[2.28,3.08],hl=('round',.62,.90,.095),tl=(.72,.84,.80,.98),grille=[(-.44,.44,.74,1.0,'b')],w='steel',bp=[2.44,3.24],extra=[('rack',),('spare',),('bull',)],gc=.32,clad=1,sill=.10,wr=.86,taper=.05,rt=.02,el=.25,nb=.01,tb=.01,lean=.02,tlean=.02,tum=.02,waist=.01,flare=.05,hp=.9,pz=.55,pr=.60,sg=4.0,rows=[2.1,2.95],ag=.08,slope=.2),
 coupe=dict(reg='D3 RWT',L=4.52,W=1.86,H=1.33,fa=.86,ra=3.50,R=.335,belt=.88,hood=.86,nose=.60,cab=(1.42,2.22,2.95,3.98),deck=.96,tail=.94,doors=[1.66,2.98],hand=[2.82],hl=('sq',.46,.84,.56,.66,.07),tl=(.40,.84,.76,.85),grille=[(-.40,.40,.44,.58,'b'),(-.66,.66,.18,.32,'b')],w='alloy10',bp=[2.98],ex=[(-.6,),(-.48,),(.48,),(.6,)],flare=.045,gc=.13,pr=.56,sg=3.45),
 supercar=dict(sx=1,reg='V10 LTA',L=4.52,W=1.98,H=1.17,fa=.96,ra=3.60,R=.335,ag=.035,al=0.,belt=.83,hood=.81,nose=.50,cab=(1.18,2.12,2.55,3.95),deck=.90,tail=.88,doors=[1.60,2.72],hand=[],hl=('sq',.52,.88,.52,.60,.10),tl=(.46,.88,.72,.79),grille=[(-.86,-.36,.17,.36,'b'),(.36,.86,.17,.36,'b')],w='black',bp=[2.70],extra=[('spoiler',1.08,4.30,1.6)],ex=[(-.16,),(.16,)],flare=.07,gc=.10,taper=.20,nb=.16,pz=.24,pr=.50,wr=.64,sg=3.0,tw=.29,hp=.8,crown=.05,rows=[2.2],slope=.5,norear=0),
 classicmini=dict(old=1,reg='KAO 64C',L=3.06,W=1.42,H=1.34,fa=.48,ra=2.52,R=.255,belt=.84,hood=.83,nose=.74,cab=(.80,1.16,2.42,2.86),deck=.86,tail=.80,doors=[.98,1.86],hand=[1.72],hl=('round',.50,.64,.085),tl=(.52,.62,.52,.72),grille=[(-.32,.32,.50,.70,'chrome')],w='classic',bp=[1.90],extra=[('stripes',)],taper=.09,el=.3,pr=.48,pz=.33,sg=2.62,nb=.04,rows=[1.38,2.05],tw=.17,wr=.78,seatc=(.32,.08,.06),gc=.15),
 roadster=dict(old=1,reg='CUM 1E',L=4.30,W=1.66,H=1.22,fa=1.02,ra=3.38,R=.325,belt=.80,hood=.84,nose=.55,cab=(1.98,2.42,2.92,3.92),deck=.86,tail=.66,doors=[2.10,2.88],hand=[2.76],hl=('round',.56,.60,.085),tl=(.56,.68,.56,.66),grille=[(-.30,.30,.36,.48,'chrome')],w='classic',bp=[],ex=[(-.07,),(.07,)],taper=.26,rt=.18,nb=.2,el=1.1,flare=.05,crown=.07,pz=.27,pr=.46,sg=3.35,tw=.18,seatc=(.36,.22,.12),rows=[2.62],wr=.70),
 muscle=dict(old=1,reg='427 HKT',L=4.80,W=1.92,H=1.36,fa=.94,ra=3.72,R=.35,belt=.93,hood=.95,nose=.84,cab=(1.72,2.38,3.02,4.12),deck=1.0,tail=.98,doors=[1.92,3.12],hand=[2.96],hl=('round',.70,.72,.085),tl=(.40,.84,.80,.90),grille=[(-.58,.58,.62,.82,'b'),(-.62,.62,.22,.36,'b')],w='gold',bp=[3.14],extra=[('stripes',)],flare=.05,taper=.08,el=.35,lean=-.05,nb=.05,pr=.60,sg=3.55,gc=.15,ex=[(-.55,),(.55,)]),
 hyper=dict(sx=1,reg='W16 LTA',L=4.56,W=2.04,H=1.15,fa=.98,ra=3.66,R=.35,ag=.03,al=0.,belt=.84,hood=.84,nose=.52,cab=(1.10,2.00,2.50,3.75),deck=.94,tail=.86,doors=[1.55,2.68],hand=[],hl=('sq',.50,.90,.60,.67,.06),tl=(.05,.92,.74,.79),grille=[(-.24,.24,.24,.56,'chrome'),(-.92,-.42,.16,.34,'b'),(.42,.92,.16,.34,'b')],w='alloy10',bp=[2.66],extra=[('spoiler',1.02,4.36,1.5)],ex=[(-.20,),(0,),(.20,)],flare=.09,gc=.095,taper=.17,nb=.12,pz=.24,pr=.52,wr=.62,sg=3.0,tw=.33,hp=.7,crown=.07,rows=[2.12],slope=.5),
 lm=dict(sx=1,reg='LM24 LTA',L=4.80,W=2.06,H=1.12,fa=1.02,ra=3.84,R=.345,ag=.03,al=0.,belt=.80,hood=.815,nose=.53,cab=(1.26,2.12,2.58,3.70),deck=.84,tail=.80,doors=[1.72,2.74],hand=[],hl=('sq',.58,.92,.46,.60,.14),tl=(.60,.94,.62,.70),grille=[(-.50,.50,.13,.24,'b'),(-.94,-.58,.13,.30,'b'),(.58,.94,.13,.30,'b')],w='black',bp=[2.72],extra=[('spoiler',1.16,4.62,1.92),('stripes',)],ex=[(-.10,),(.10,)],flare=.12,gc=.075,taper=.16,nb=.20,pz=.20,pr=.48,wr=.54,sg=3.0,tw=.34,hp=.9,crown=.04,rows=[2.24],slope=.5),
 volt=dict(ex=[],reg='E2 VOLT',L=4.66,W=2.00,H=1.20,fa=.90,ra=3.72,R=.355,ag=.03,al=0.,belt=.86,hood=.80,nose=.54,cab=(.98,1.96,2.66,4.02),deck=.96,tail=.92,doors=[1.46,2.70],hand=[],hl=('sq',.36,.92,.62,.655,.03),tl=(.03,.94,.78,.81),grille=[(-.70,.70,.16,.27,'b')],w='alloy5',bp=[2.66],extra=[],flare=.06,gc=.10,taper=.15,nb=.10,pz=.24,pr=.52,wr=.66,sg=3.2,tw=.30,hp=.6,crown=.06,rows=[2.10],slope=.5),
 lorry=dict(van=1,old=1,ex=[],reg='PX68 HGV',name='RIBBLE HAULAGE',stripe=(.06,.22,.42),L=8.6,W=2.36,H=2.92,fa=1.32,ra=6.30,R=.48,belt=1.66,hood=1.62,nose=1.50,cab=(.10,.52,2.00,2.14),deck=1.62,tail=1.60,doors=[.62,1.74],hand=[1.62],hl=('sq',.70,1.04,.66,.86,.03),tl=(.9,1.0,.95,1.05),grille=[(-.66,.66,.92,1.34,'b'),(-.60,.60,.42,.60,'b')],w='steel',bp=[1.75],panel=1.75,norear=1,wr=.93,taper=.05,rt=.02,el=.25,tum=.01,waist=.005,nb=.03,gc=.34,clad=1,sill=.16,pz=.62,pr=.80,rows=[1.10],slope=0,sg=8.4,tw=.32,ag=.08,cut=(2.10,1.02)),
 tractor=dict(ex=[],van=1,old=1,reg='PO21 ART',L=5.9,W=2.42,H=3.06,fa=1.34,ra=4.80,R=.50,belt=1.70,hood=1.66,nose=1.52,cab=(.10,.54,2.16,2.30),deck=1.66,tail=1.64,doors=[.64,1.78],hand=[1.66],hl=('sq',.70,1.08,.62,.84,.03),tl=(.7,1.0,.76,.90),grille=[(-.72,.72,.96,1.42,'chrome'),(-.62,.62,.42,.62,'b')],w='alloy10',bp=[1.80],panel=1.80,norear=1,wr=.93,taper=.05,rt=.02,el=.25,tum=.01,waist=.005,nb=.03,gc=.32,clad=1,sill=.16,pz=.62,pr=.80,rows=[1.14],slope=0,sg=5.6,tw=.34,ag=.08,cut=(2.26,1.00)),
 van=dict(reg='PF14 VAN',L=5.35,W=2.0,H=2.32,fa=.98,ra=4.10,R=.35,belt=1.22,hood=1.16,nose=.96,cab=(1.02,1.86,5.18,5.30),deck=1.24,tail=1.20,doors=[1.42,2.40,3.50],hand=[2.26,2.56],hl=('sq',.56,.88,.86,1.06,.06),tl=(.84,.95,.80,1.25),grille=[(-.50,.50,.74,.92,'b'),(-.70,.70,.36,.56,'b')],w='steel',bp=[2.36],panel=2.36,van=1,norear=1,wr=.86,clad=1,sill=.12,gc=.22,taper=.08,rt=.02,tum=.03,pz=.52,pr=.70,rows=[2.05],slope=.1,extra=[('sidestripe',.95,.10,(.1,.3,.55))]),
 campervan=dict(van=1,reg='CA53 MPR',L=4.95,W=1.92,H=2.02,fa=.92,ra=3.92,R=.335,belt=1.16,hood=1.12,nose=.94,cab=(.92,1.70,4.72,4.90),deck=1.18,tail=1.14,doors=[1.30,2.30,3.45],hand=[2.16,2.46],hl=('sq',.52,.84,.82,1.0,.05),tl=(.80,.91,.80,1.25),grille=[(-.48,.48,.72,.88,'chrome'),(-.68,.68,.34,.52,'b')],w='classic',bp=[2.28,3.52],wr=.86,sill=.12,gc=.20,taper=.09,rt=.03,tum=.03,pz=.50,pr=.70,rows=[1.95,3.6],slope=.1,extra=[('rails',),('poptop',),('sidestripe',1.02,.16,(.85,.84,.80))],sg=4.72),
 motorhome=dict(van=1,reg='CA68 ROM',HB=3.0,name='WINDERMERE',stripe=((.05,.20,.36),(.30,.55,.62)),L=6.70,W=1.98,H=2.10,fa=.98,ra=5.05,R=.35,belt=1.22,hood=1.16,nose=.96,cab=(1.02,1.86,2.95,3.10),deck=1.24,tail=1.20,doors=[1.42,2.40],hand=[2.26],hl=('sq',.56,.88,.86,1.06,.06),tl=(.84,.95,.80,1.25),grille=[(-.50,.50,.74,.92,'b'),(-.70,.70,.36,.56,'b')],w='steel',bp=[2.36],panel=2.36,norear=1,wr=.84,clad=1,sill=.12,gc=.22,taper=.08,rt=.02,tum=.03,pz=.52,pr=.70,rows=[2.05],slope=.1),
 pickup=dict(reg='PN66 HAY',L=5.25,W=1.90,H=1.80,fa=.92,ra=4.02,R=.39,belt=1.14,hood=1.12,nose=.96,cab=(1.36,2.06,3.02,3.36),deck=1.12,tail=1.08,doors=[1.62,2.56,3.24],hand=[2.42,3.12],hl=('sq',.48,.84,.86,1.0,.02),tl=(.78,.92,.72,1.06),grille=[(-.46,.46,.70,.96,'chrome'),(-.62,.62,.38,.54,'b')],w='alloy5',bp=[2.60],extra=[('bed',1.13,3.46,5.18)],gc=.30,clad=1,sill=.14,pz=.60,pr=.62,rows=[2.42],ag=.08,flare=.04,sg=3.2),
 police=dict(reg='PX71 PCS',L=4.78,W=1.84,H=1.49,fa=.86,ra=3.72,R=.33,belt=.96,hood=.94,nose=.74,cab=(1.28,2.06,4.18,4.66),deck=1.02,tail=.99,doors=[1.56,2.58,3.46],hand=[2.44,3.32],hl=('sq',.44,.82,.63,.75,.04),tl=(.58,.83,.78,1.02),grille=[(-.40,.40,.54,.72,'b'),(-.62,.62,.24,.38,'b')],w='alloy5',bp=[2.62,3.50],extra=[('battenburg',),('lightbar',)],pr=.84,sg=4.32,rows=[2.5,3.35]),
 taxi=dict(reg='PE19 CAB',L=4.72,W=1.83,H=1.46,fa=.86,ra=3.70,R=.33,belt=.95,hood=.93,nose=.72,cab=(1.30,2.10,3.22,4.02),deck=1.02,tail=.98,doors=[1.58,2.60,3.48],hand=[2.46,3.34],hl=('sq',.42,.82,.62,.74,.04),tl=(.46,.82,.78,.92),grille=[(-.36,.36,.52,.72,'b'),(-.62,.62,.22,.36,'b')],w='alloy5',bp=[2.64],extra=[('taxi',),('sidestripe',.62,.08,(.95,.75,.1))],pr=.70,sg=3.72),
 bus=dict(old=1,reg='PO08 FEL',L=9.2,W=2.4,H=2.95,fa=2.0,ra=6.9,R=.45,belt=1.35,hood=1.30,nose=1.15,cab=(.06,.42,8.95,9.12),deck=1.35,tail=1.30,doors=[.5,1.55],hand=[],hl=('sq',.76,1.06,.72,.90,.02),tl=(1.0,1.12,.95,1.35),grille=[(-.6,.6,.42,.58,'b')],w='steel',bp=[1.6,3.0,4.4,5.8,7.2],wr=.93,taper=.05,rt=.02,el=.25,tum=.01,waist=.005,flare=.0,nb=.03,gc=.26,clad=0,pz=.45,pr=.75,rows=[.95]+[2.6+i*.85 for i in range(7)],slope=0,sg=9.0,tw=.28,ag=.08,extra=[('sidestripe',.98,.22,(.12,.35,.16))],van=1),
)
if __name__=='__main__':
    info={}
    def dump(n,o):
        with open(OUT+n+'.bin','wb') as f:
            for k in('v','n','c','m'):f.write(np.asarray(o[k],np.float32).tobytes())
        return len(o['v'])
    CV=dict(caravan=dict(L=5.35,W=2.24,H=2.56,R=.325,ax=.30,name='FELL WANDERER',reg='PX19 LTA',stripe=((.04,.12,.34),(.45,.50,.58)),w='alloy5'),caravan2=dict(L=4.15,W=2.05,H=2.42,R=.31,ax=.22,name='SCAFELL 2',reg='PK17 FEL',stripe=((.38,.05,.06),(.62,.45,.20)),w='steel'),semi=dict(L=10.6,W=2.50,H=3.95,R=.48,ax=2.9,w='steel',name='FYLDE & BOWLAND FREIGHT',reg='PO21 ART',stripe=(.42,.05,.05)))
    for n,c in list(CARS.items())+list(CV.items()):
        o={'semi':semi,'caravan':caravan,'caravan2':caravan,'motorhome':motorhome,'lorry':lorry,'tractor':tractor}.get(n,build)(c);d=o['info'];d['parts']={}
        for k in('paint','trim','glass'):
            if o[k]:d['parts'][k]=dump(f'{n}_{k}',o[k])
        d['tw']=c.get('tw',.34 if n=='semi' else .22);d['wheel']=c['w'];info[n]=d;print(n,{k:v//3 for k,v in d['parts'].items()})
    wh={}
    for s in c_r:wh[s]=dump('wheel_'+s,wheel(.33,.22,s));print(s,wh[s]//3)
    json.dump(dict(cars=info,wheels=wh),open(OUT+'cars.json','w'))

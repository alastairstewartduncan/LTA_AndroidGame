"""Town streets straight off the plan: road-coloured pixels -> centre lines -> a tidy network."""
import cv2,numpy as np,math,json,sys
from skimage.morphology import skeletonize
from shapely.geometry import LineString,Point
import g1_map as C
COL=dict(R=[(255,255,255)],A=[(252,214,164)],S=[(247,250,191)],T=[(249,178,156)])
def masks(img):
    I=cv2.cvtColor(img,cv2.COLOR_BGR2RGB).astype(np.int16);m={k:np.zeros(I.shape[:2],np.uint8) for k in COL}
    for k,v in COL.items():
        for c in v:m[k]|=(np.abs(I-np.array(c)).sum(2)<=(10 if k=='R' else 24)).astype(np.uint8)
    return m
def network(name,F,minw=6.4,keep=None):
    img=cv2.imread(C.R+name+'.png');mk=masks(img);al=np.maximum.reduce(list(mk.values()))
    # lettering printed over a street is dark on white: close it up, then drop anything narrower than a street
    I=cv2.cvtColor(img,cv2.COLOR_BGR2GRAY);cl=cv2.morphologyEx(al,cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(7,7)))
    d=cv2.distanceTransform(cl,cv2.DIST_L2,5);core=(d>=minw/2).astype(np.uint8);r=int(minw/2+1);op=cv2.dilate(core,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(2*r+1,2*r+1)))&cl
    op=cv2.morphologyEx(op,cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(11,11)))
    n,l,s,_=cv2.connectedComponentsWithStats(op);k=s[:,4]>900;k[0]=False;op=k[l].astype(np.uint8)
    inv=1-op;n,l,s,_=cv2.connectedComponentsWithStats(inv,connectivity=4);small=s[:,4]<130;small[0]=False;op[small[l]]=1    # specks inside a junction
    d=cv2.distanceTransform(op,cv2.DIST_L2,5);sk=skeletonize(cv2.GaussianBlur((op*255).astype(np.uint8),(0,0),1.6)>127).astype(np.uint8)
    H,W=sk.shape;nb=cv2.filter2D(sk,-1,np.ones((3,3),np.uint8),borderType=cv2.BORDER_CONSTANT)-1;ys,xs=np.nonzero(sk);px=set(zip(xs.tolist(),ys.tolist()))
    N8=[(1,0),(-1,0),(0,1),(0,-1),(1,1),(1,-1),(-1,1),(-1,-1)]
    def nbs(p):
        o=[]
        for dx,dy in N8:
            q=(p[0]+dx,p[1]+dy)
            if q in px and not(dx and dy and((p[0]+dx,p[1]) in px or(p[0],p[1]+dy) in px)):o.append(q)
        return o
    dg={p:len(nbs(p)) for p in px};J=[p for p in px if dg[p]!=2];segs=[];seen=set()
    for p in J:
        for q in nbs(p):
            if (p,q) in seen:continue
            path=[p,q];seen.add((p,q))
            while dg[path[-1]]==2:
                nx=[t for t in nbs(path[-1]) if t!=path[-2]]
                if not nx:break
                path.append(nx[0])
            seen.add((path[-1],path[-2]));segs.append(path)
    # nodes: junction pixels merged when closer than a road is wide
    nodes=[];
    def nd(p):
        b=min(range(len(nodes)),key=lambda i:math.dist(nodes[i][:2],p),default=None)
        if b is not None and math.dist(nodes[b][:2],p)<9:return b
        nodes.append([p[0],p[1]]);return len(nodes)-1
    E=[]
    for p in segs:
        a,b=nd(p[0]),nd(p[-1])
        if a==b and len(p)<40:continue
        E.append([a,b,p])
    # prune hairs: a loose end no longer than the road is wide
    while True:
        dgn={};[dgn.__setitem__(i,dgn.get(i,0)+1) for e in E for i in e[:2]]
        bad=[e for e in E if (dgn[e[0]]==1 or dgn[e[1]]==1) and len(e[2])<17]
        if not bad:break
        for e in bad:E.remove(e)
        break
    # straight through nodes of degree two
    ch=True
    while ch:
        ch=False;inc={}
        for i,e in enumerate(E):
            for v in e[:2]:inc.setdefault(v,[]).append(i)
        for v,ii in inc.items():
            if len(ii)==2 and ii[0]!=ii[1]:
                e,f=E[ii[0]],E[ii[1]];pe=e[2] if e[1]==v else e[2][::-1];pf=f[2] if f[0]==v else f[2][::-1];a=e[0] if e[1]==v else e[1];b=f[1] if f[0]==v else f[0]
                if a==b:continue
                E=[g for i,g in enumerate(E) if i not in ii]+[[a,b,pe+pf]];ch=True;break
    out=[]
    for a,b,p in E:
        c=np.array(p,float);wd=float(np.median([d[y,x] for x,y in p]))*2;cs={k:int(sum(mk[k][max(0,y-1):y+2,max(0,x-1):x+2].any() for x,y in p[::3])) for k in COL};cls=max(cs,key=cs.get)
        c=np.vstack([nodes[a],c[2:-2],nodes[b]]) if len(c)>6 else np.array([nodes[a],nodes[b]],float)
        s=np.r_[0,np.cumsum(np.hypot(*np.diff(c,axis=0).T))];m=max(2,int(s[-1]/4));t=np.linspace(0,s[-1],m+1);c=np.stack([np.interp(t,s,c[:,0]),np.interp(t,s,c[:,1])],1)
        for _ in range(10):c[1:-1]=c[1:-1]*.4+(c[:-2]+c[2:])*.3
        l=LineString(c).simplify(.35);out.append(dict(a=a,b=b,c=cls,wd=round(wd,1),p=[[F['x0']+(x+.5)*F['mp'],F['z0']+(y+.5)*F['mp']] for x,y in l.coords],L=round(l.length*F['mp'])))
    N=[[F['x0']+(x+.5)*F['mp'],F['z0']+(y+.5)*F['mp']] for x,y in nodes];return N,out,img
if __name__=='__main__':
    F=C.F;N,E,img=network('map',F,minw=6.);s=1.;im=(img*.55+90).clip(0,255).astype(np.uint8);print('nodes',len(N),'edges',len(E),'km',round(sum(e['L'] for e in E)/1e3,1))
    for i,e in enumerate(E):
        q=((np.array(e['p'])-[F['x0'],F['z0']])/F['mp']);cv2.polylines(im,[(q*8).astype(np.int32)],False,dict(R=(200,40,0),A=(0,110,230),S=(0,130,0),T=(0,0,220))[e['c']],3,cv2.LINE_AA,3);m=q[len(q)//2];cv2.putText(im,str(i),(int(m[0]),int(m[1])),0,.7,(0,0,160),2,cv2.LINE_AA)
    for x,z in N:cv2.circle(im,(int((x-F['x0'])/F['mp']),int((z-F['z0'])/F['mp'])),5,(160,0,160),-1)
    cv2.imwrite('/tmp/st_map.png',im);json.dump(dict(N=N,E=E),open(C.R+'net.json','w'))
    cv2.imwrite('/tmp/x1.jpg',cv2.resize(im[1850:3250,1700:3450],None,fx=1.05,fy=1.05))

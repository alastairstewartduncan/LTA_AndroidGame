"""Snap hand-named streets to the traced OSM centre lines and build a noded road graph (metres, x=east z=south)."""
import cv2,numpy as np,json,math,sys
from shapely.geometry import LineString,Point
from shapely.ops import unary_union,nearest_points,substring
D='/home/claude/dl/'
mask=cv2.imread(D+'roadmask.png',0)>0
OX,OY,MPP=1485.75,1437.49,0.8862837
W={'A':7.6,'S':6.8,'R':5.6,'V':4.2}
def mk(x,y):
    x,y=int(round(x)),int(round(y))
    return 0<=x<mask.shape[1] and 0<=y<mask.shape[0] and mask[y,x]
def dens(p,s):
    L=LineString(p);n=max(1,int(round(L.length/s)))
    return [L.interpolate(i/n,normalized=True).coords[0] for i in range(n+1)]
roads=[]
for ln in open('streets.txt'):
    nm,c,ps=ln.strip().split('|')
    p=[tuple(map(float,q.split(','))) for q in ps.split()]
    d=np.array(dens(p,5));n=len(d);t=np.gradient(d,axis=0);t/=np.linalg.norm(t,axis=1)[:,None]+1e-9
    nr=np.stack([-t[:,1],t[:,0]],1);off=np.full(n,np.nan)
    for i in range(n):
        s=[k*.5 for k in range(-18,19) if mk(*(d[i]+nr[i]*k*.5))]
        if len(s)>4 and max(s)-min(s)<16 and len(s)*.5>(max(s)-min(s))*.7: off[i]=(max(s)+min(s))/2
    ok=~np.isnan(off)
    if ok.sum()>1: off=np.interp(np.arange(n),np.flatnonzero(ok),off[ok])
    else: off=np.zeros(n)
    pad=np.pad(off,3,mode='edge');off=np.array([np.median(pad[i:i+7]) for i in range(n)])
    pad=np.pad(off,2,mode='edge');off=np.convolve(pad,np.ones(5)/5,'valid')
    q=d+nr*off[:,None]
    q=np.stack([(q[:,0]-OX)*MPP,(q[:,1]-OY)*MPP],1)
    # light smoothing
    for _ in range(2): q[1:-1]=q[1:-1]*.5+(q[:-2]+q[2:])*.25
    L=LineString(q).simplify(.35)
    roads.append([nm,c,L])
# snap end points
order={'A':0,'S':1,'R':2,'V':3}
idx=sorted(range(len(roads)),key=lambda i:order[roads[i][1]])
ends=[]  # cluster of shared end points first
def setend(i,e,pt):
    c=list(roads[i][2].coords)
    c[0 if e==0 else -1]=pt;roads[i][2]=LineString(c)
clus=[]
for i in idx:
    for e in (0,-1):
        p=np.array(roads[i][2].coords[e])
        for c in clus:
            if np.linalg.norm(c-p)<9: setend(i,e,tuple(c));break
        else: clus.append(p)
for i in idx:
    for e in (0,-1):
        p=Point(roads[i][2].coords[e]);best=None
        for j in range(len(roads)):
            if j==i: continue
            L=roads[j][2];dd=L.distance(p)
            if 1e-6<dd<11 and (best is None or dd<best[0]):best=(dd,j)
            if dd<=1e-6: best=None;break
        if best:
            L=roads[best[1]][2];s=L.project(p)
            if s<6:s=0
            if s>L.length-6:s=L.length
            q=L.interpolate(s).coords[0];setend(i,e,q)
            if 0<s<L.length:
                a=substring(L,0,s);b=substring(L,s,L.length)
                roads[best[1]][2]=LineString(list(a.coords)[:-1]+[q]+list(b.coords)[1:])
# node
nodes={};N=[]
def nid(p):
    k=(round(p[0],1),round(p[1],1))
    for a in (0,.1,-.1):
        for b in (0,.1,-.1):
            kk=(round(k[0]+a,1),round(k[1]+b,1))
            if kk in nodes:return nodes[kk]
    nodes[k]=len(N);N.append([round(p[0],2),round(p[1],2)]);return nodes[k]
E=[]
allpts=[]
for i,(nm,c,L) in enumerate(roads):
    cuts={0.0,L.length}
    for j,(m2,c2,L2) in enumerate(roads):
        if i==j: continue
        x=L.intersection(L2)
        for g in getattr(x,'geoms',[x]):
            if g.is_empty: continue
            for p in ([g.coords[0],g.coords[-1]] if g.geom_type!='Point' else [g.coords[0]]):cuts.add(round(L.project(Point(p)),3))
        for p in (L2.coords[0],L2.coords[-1]):
            if L.distance(Point(p))<.3:cuts.add(round(L.project(Point(p)),3))
    cs=sorted(cuts);cc=[cs[0]]
    for s in cs[1:]:
        if s-cc[-1]>3: cc.append(s)
        elif s==cs[-1]: cc[-1]=s if len(cc)>1 else cc[-1]
    for a,b in zip(cc,cc[1:]):
        g=list(substring(L,a,b).coords);u,v=nid(g[0]),nid(g[-1])
        if u==v and len(g)<4: continue
        g[0]=tuple(N[u]);g[-1]=tuple(N[v])
        E.append(dict(n=nm,c=c,w=W[c],a=u,b=v,p=[[round(x,2),round(y,2)] for x,y in g]))
import networkx as nx
G=nx.Graph();[G.add_edge(e['a'],e['b']) for e in E]
cc=sorted(nx.connected_components(G),key=len,reverse=True);print('nodes',len(N),'edges',len(E),'components',[len(c) for c in cc])
for c in cc[1:]:
    print({e['n'] for e in E if e['a'] in c})
json.dump(dict(nodes=N,edges=E),open('roads.json','w'))
v=cv2.imread(D+'mosaic.png');v=(v*.6+100).clip(0,255).astype(np.uint8)
f=lambda p:(int(p[0]/MPP+OX),int(p[1]/MPP+OY))
rng=np.random.RandomState(1)
for e in E:
    cv2.polylines(v,[np.array([f(p) for p in e['p']])],False,tuple(int(x) for x in rng.randint(0,200,3)),4)
dg=dict(G.degree())
for i,n in enumerate(N): cv2.circle(v,f(n),5,(0,0,255) if dg.get(i,0)>2 else (0,200,0),-1)
cv2.imwrite(D+'graph.jpg',cv2.resize(v,None,fx=.55,fy=.55,interpolation=cv2.INTER_AREA))
print('km',sum(LineString(e['p']).length for e in E)/1000)

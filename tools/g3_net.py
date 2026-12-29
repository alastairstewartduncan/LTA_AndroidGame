"""Grimsargh's named road network, followed street by street along the map and joined to Longridge's Preston Road."""
import json,math,numpy as np,cv2
from skimage.graph import route_through_array
from scipy.ndimage import gaussian_filter1d as g1
from shapely.geometry import LineString,Point
from shapely.ops import substring
import g1_map as C
F=C.F;I=cv2.cvtColor(cv2.imread(C.R+'map.png'),cv2.COLOR_BGR2RGB).astype(np.int16);m=np.zeros(I.shape[:2],np.uint8)
for c,t in(((255,255,255),10),((247,250,191),24)):m|=(np.abs(I-np.array(c)).sum(2)<=t).astype(np.uint8)
m=cv2.morphologyEx(m,cv2.MORPH_CLOSE,np.ones((3,3),np.uint8));d=np.minimum(cv2.distanceTransform(m,cv2.DIST_L2,5),5);cost=np.where(m>0,1+10*np.exp(-d*.9),20.).astype(np.float32)
V=dict(k=(1700,1850,1.05),n=(3560,180,1.6),o=(0,0,.42),s=(1500,3150,1.8))
def trace(t,smooth):
    k='o';q=[]
    for w in t.split():
        if w in V:k=w;continue
        x,y=map(float,w.split(','));a,b,s=V[k];q.append((a+x/s,b+y/s))
    s=[]
    for x,y in q:
        a,b=int(x),int(y);r=6;a=min(max(a,r),m.shape[1]-r-1);b=min(max(b,r),m.shape[0]-r-1);w=m[b-r:b+r+1,a-r:a+r+1]
        if w.any():D=d[b-r:b+r+1,a-r:a+r+1]-.25*np.hypot(*np.mgrid[-r:r+1,-r:r+1]);j,i=np.unravel_index(np.where(w>0,D,-99).argmax(),D.shape);s.append((a-r+i,b-r+j))
        else:s.append((a,b))
    o=[s[0]]
    for a,b in zip(s,s[1:]):
        x0,x1=max(0,min(a[0],b[0])-22),max(a[0],b[0])+23;y0,y1=max(0,min(a[1],b[1])-22),max(a[1],b[1])+23
        p,_=route_through_array(cost[y0:y1,x0:x1],(a[1]-y0,a[0]-x0),(b[1]-y0,b[0]-x0),fully_connected=True,geometric=True);o+=[(c+x0+.5,r_+y0+.5) for r_,c in p][1:]
    L=np.array(o,float)*F['mp']+[F['x0'],F['z0']];s=np.r_[0,np.cumsum(np.hypot(*np.diff(L,axis=0).T))];n=max(3,int(s[-1]/3));t=np.linspace(0,s[-1],n+1);L=np.stack([np.interp(t,s,L[:,0]),np.interp(t,s,L[:,1])],1)
    w=min(18,n-1);a,b=L[0].copy(),L[-1].copy();E_=np.concatenate([2*a-L[1:w+1][::-1],L,2*b-L[-w-1:-1][::-1]]);L=g1(E_,smooth/3,axis=0)[w:-w];L[0]=a;L[-1]=b;return LineString(L).simplify(.2)
T=[l.rsplit('|',3) for l in '''Preston Road|A|7.6|n 779,177 770,330 777,500 752,908 737,1030 690,1150 585,1312 o 1597,508 1533,588 1465,655 1403,728 1370,752 1326,785 k 1483,70 1385,150 1300,208 1205,230 1110,240 1001,257 926,266 827,283 752,288 663,304 553,312 447,318 337,331 290,358 255,410 250,512 251,570 245,650 233,789 234,818 215,926 205,990 200,1086 214,1150 240,1280 246,1390 s 745,190 632,430 585,525 550,593 440,840
Whittingham Lane|S|6.8|k 337,331 304,253 270,197 108,172 0,148 o 710,834 655,863 610,877 575,868 550,770 530,690 514,640 514,592 490,587 440,596 370,598
Alston Meadows|R|5.6|n 770,411 671,420 549,434 516,468 490,475 415,449 305,405
Lapwing Avenue|R|5.6|n 280,190 337,215 462,319 437,403 415,449
Lapwing Avenue|R|5.6|n 462,319 534,340
Swallow Grove|R|5.6|n 415,449 364,550 316,652
Parr Way|R|5.6|n 244,498 364,550
Starling Way|R|5.6|n 364,550 458,590 378,720
Starling Way|R|5.6|n 516,468 495,545 458,590
The Park|R|5.6|n 247,633 316,652 378,720 568,830 650,880 752,882
Betula Drive|R|5.6|n 671,420 660,480 640,550 605,610 583,643 568,830
Betula Drive|R|5.6|n 583,643 505,618
Spout Lane|R|5.6|n 777,296 863,311 921,350
Spout Lane|R|5.6|n 863,311 890,190
Spout Lane|R|5.6|n 814,180 890,190 1040,266
Pinfold Lane|R|5.2|n 753,908 800,895 940,799 1109,686
Alston Lane|S|5.8|o 1632,453 1655,540 1669,612
Alston Lane|S|5.8|o 1535,588 1552,611 1669,612
Alston Lane|R|4.8|o 1462,667 1509,702 1552,611
Villa Drive|R|5.6|o 1326,783 1316,750 1308,728
Long Sight Road|R|5.6|o 1316,752 1349,738
Hedgerow Drive|R|5.6|k 1578,0 1632,72 1700,209
Cradle Court|R|5.6|k 1632,72 1583,96
Combine Road|R|5.6|k 1483,72 1535,137 1570,190 1552,262
Hopper Close|R|5.6|k 1535,137 1500,174 1450,175
Hock Drive|R|5.6|k 1427,251 1552,262 1643,306 1710,345 1708,418
Cotton Street|R|5.6|k 1643,306 1672,239 1700,209
Elston Lane|S|5.4|k 1385,150 1407,245 1420,320 1400,369 1480,480 1553,670 1690,820 1755,997
Elston Green|R|5.6|k 1400,369 1310,394
Tunbrook Avenue|R|5.6|k 1407,268 1355,280 1288,311 1226,307 1155,317
Woodlands Grove|R|5.6|k 1205,230 1226,307
Oban Court|R|5.6|k 1001,257 1007,300 990,332
Lindale Avenue|R|5.6|k 1110,240 1126,320 1075,412 1062,452
Lindale Avenue|R|5.6|k 1062,452 1147,462
Maple Grove|R|5.6|k 1062,452 1048,480 1085,540
Cedar Close|R|5.6|k 941,396 1075,412
|R|5.6|k 926,266 941,396 955,460 1030,530 1055,592
Douglas Lane|R|5.8|k 827,283 801,380 822,420 800,468 845,512 822,580 800,618 740,618 700,610 677,630 672,710 663,754
Douglas Lane|R|5.6|k 663,754 700,810 662,836
Douglas Lane|R|5.6|k 801,386 770,388
Swarbrick Avenue|R|5.6|k 800,468 762,474 732,556
Swarbrick Avenue|R|5.6|k 735,530 657,540
Salisbury Avenue|R|5.6|k 845,512 910,545 901,588 945,605 994,554
Crofts Drive|R|5.6|k 672,710 770,695 797,737 767,758
Brindle Place|R|5.6|k 677,630 632,614
Billington Court|R|5.2|k 608,754 607,682
Carbis Avenue|R|5.8|k 663,754 608,754 555,770 505,850 524,899
Carbis Avenue|R|5.8|k 524,899 457,920
Carbis Avenue|R|5.8|k 524,899 560,902 584,880
The Pastures|R|5.8|k 663,304 665,339 597,401 556,458 500,448 459,490 458,530 441,558
Ploughmans Court|R|5.6|k 665,339 690,390 730,408
Alexander Place|R|5.6|k 597,401 646,434
Swallowfold|R|5.6|k 556,458 590,495 624,514
Old Station Close|R|5.6|k 563,313 558,360 579,367
Langden Fold|R|5.6|k 553,312 549,276 572,215
Yew Tree Avenue|R|5.6|k 447,318 436,227 428,161 422,108
Lynwood Avenue|R|5.6|k 304,253 362,233 436,227
Fell View|R|5.6|k 350,86 358,160 428,161
Dixons Lane|R|5.6|k 270,197 291,128 301,93
Silver Birches|R|5.6|k 108,172 114,150 132,70
Nook Glade|R|5.6|k 393,325 395,410 360,475 250,512
Nook Crescent|R|5.6|k 251,570 300,570 327,588
Smith Close|R|5.6|k 273,385 305,414
Ribblesdale Drive|R|5.8|k 215,926 317,922 353,920 385,880 422,790 438,762 475,679 487,645 555,580 603,599
Waingate|R|5.6|k 317,922 311,800 357,731 437,643 487,645
Waingate|R|5.6|k 437,643 385,615
Blackleach Avenue|R|5.6|k 475,679 555,712
Moss Nook Drive|R|5.6|k 353,920 402,1023 435,1055 482,1034 558,999 630,950 708,890 720,830 769,798 850,740 902,717
Moss Nook Drive|R|5.2|k 402,1023 333,1048
Wood Top Avenue|R|5.6|k 482,1034 460,950 531,926 590,900 602,919
Wood Top Avenue|R|5.6|k 531,926 558,999
Cow Hill|S|5.4|o 575,873 498,938 235,1251
Cow Hill|S|5.4|o 498,938 580,1080 510,1140 370,1250 290,1312 235,1251
The Hills|R|5.6|s 549,593 460,514 379,475 350,476 229,446 161,409 166,363 83,338
The Hills|R|5.6|s 229,446 205,520 116,519
The Hills|R|5.6|s 350,476 332,596
The Hills|R|5.6|s 379,475 393,370 336,353
Pendle Hill Close|R|5.6|s 460,514 502,461 518,385'''.split('\n')]
nodes=[];edges=[]
def deg():
    g={}
    for i,e in enumerate(edges):g.setdefault(e['a'],[]).append(i);g.setdefault(e['b'],[]).append(i)
    return g
def split_at(k,s):
    e=edges[k];l=LineString(e['p'])
    if s<7:return e['a']
    if s>l.length-7:return e['b']
    h=l.interpolate(s);nodes.append([h.x,h.y]);nd=len(nodes)-1;f=dict(e);f['p']=[list(q) for q in substring(l,s,l.length).coords];f['a']=nd;e['p']=[list(q) for q in substring(l,0,s).coords];e['b']=nd;edges.append(f);return nd
def anchor(p,tol=17):
    c=[(math.dist(nodes[i],p)-5,('n',i)) for i in range(len(nodes)) if math.dist(nodes[i],p)<tol]
    for k,e in enumerate(edges):
        l=LineString(e['p']);D=l.distance(Point(p))
        if D<tol:c.append((D,('e',k,l.project(Point(p)))))
    if not c:nodes.append(list(p));return len(nodes)-1
    t=min(c,key=lambda q:q[0])[1];return t[1] if t[0]=='n' else split_at(t[1],t[2])
for n,c,w,t in T:
    l=trace(t,11 if c in 'AS' else 5);q=[list(p) for p in l.coords]
    if not edges:q[0]=[-460.4,1217.95]
    a=anchor(q[0]);b=anchor(q[-1])
    if a==b:print('loop?',n,q[0]);continue
    q=[nodes[a]]+[p for p in q[1:-1] if math.dist(p,nodes[a])>6 and math.dist(p,nodes[b])>6]+[nodes[b]];edges.append(dict(n=n,c=c,w=float(w),a=a,b=b,p=q))
# a street end that a later street runs over
ch=True
while ch:
    ch=False
    for i in range(len(nodes)):
        for k,e in enumerate(edges):
            if i in(e['a'],e['b']):continue
            l=LineString(e['p']);p=Point(nodes[i])
            if l.distance(p)<6:
                j=split_at(k,l.project(p))
                for h in edges:
                    for q,z in(('a',0),('b',-1)):
                        if h[q]==i:h[q]=j;h['p'][z]=list(nodes[j])
                nodes[i]=[9e6+i*50,9e6];ch=True;break
        if ch:break
par={}
def f(i):
    par.setdefault(i,i)
    while par[i]!=i:i=par[i]
    return i
for e in edges:par[f(e['a'])]=f(e['b'])
r=f(0)
for e in edges:
    if f(e['a'])!=r:print('ISLAND',e['n'],nodes[e['a']],nodes[e['b']])
# crossings with no junction
Ls=[LineString(e['p']) for e in edges]
for i in range(len(edges)):
    for j in range(i):
        if Ls[i].crosses(Ls[j]):
            x=Ls[i].intersection(Ls[j]);
            if all(min(math.dist((g.x,g.y),nodes[k]) for k in(edges[i]['a'],edges[i]['b']))>1 for g in getattr(x,'geoms',[x]) if g.geom_type=='Point'):print('crosses',edges[i]['n'],edges[j]['n'],x)
edges=[e for e in edges if e['a']!=e['b']];use=sorted({i for e in edges for i in(e['a'],e['b'])});re_={i:k for k,i in enumerate(use)};nodes=[nodes[i] for i in use]
for e in edges:e['a'],e['b']=re_[e['a']],re_[e['b']]
for e in edges:e['a'],e['b']=int(e['a']),int(e['b']);e['p']=[[round(float(v),2) for v in p] for p in e['p']]
json.dump(dict(nodes=[[round(float(v),2) for v in n] for n in nodes],edges=edges),open('gr_roads.json','w'))
print(len(nodes),'nodes',len(edges),'edges',round(sum(l.length for l in Ls)/1e3,1),'km',len({e['n'] for e in edges}),'names')
im=(cv2.cvtColor(I.astype(np.uint8),cv2.COLOR_RGB2BGR)*.6+80).astype(np.uint8)
for i,e in enumerate(edges):
    q=(np.array(e['p'])-[F['x0'],F['z0']])/F['mp'];cv2.polylines(im,[(q*8).astype(np.int32)],False,[(200,40,0),(0,0,200),(0,130,0),(170,0,170)][i%4],4,cv2.LINE_AA,3)
    for p in(q[0],q[-1]):cv2.circle(im,(int(p[0]),int(p[1])),6,(0,0,0),-1)
cv2.imwrite('/tmp/net.jpg',cv2.resize(im,None,fx=.46,fy=.46,interpolation=cv2.INTER_AREA))

"""Procedural PBR material layers. Each layer -> albedo RGB(A) + packed (normal.xy, roughness, night-light mask)."""
import numpy as np,cv2,cairocffi as C,os,json,math
S=1024;OUT='/home/claude/dl/tex';os.makedirs(OUT,exist_ok=True)
rs=np.random.RandomState(7)
def noise(f,oct=5,seed=0,ax=1,ay=1):
    r=np.random.RandomState(seed);o=np.zeros((S,S),np.float32);a=1;t=0
    for i in range(oct):
        nx,ny=max(1,int(f*ax*2**i)),max(1,int(f*ay*2**i))
        if max(nx,ny)>S:break
        g=r.rand(ny,nx).astype(np.float32);g=np.pad(g,((2,3),(2,3)),mode='wrap')
        X=(np.arange(S)+.5)/S*nx+1.5;Y=(np.arange(S)+.5)/S*ny+1.5
        mx,my=np.meshgrid(X.astype(np.float32),Y.astype(np.float32))
        o+=a*cv2.remap(g,mx,my,cv2.INTER_CUBIC);t+=a;a*=.55
    o/=t;return (o-o.mean())/(o.std()+1e-6)
def nrm(h,k):
    h=h.astype(np.float32);gx=(np.roll(h,-1,1)-np.roll(h,1,1))*k;gy=(np.roll(h,-1,0)-np.roll(h,1,0))*k
    l=1/np.sqrt(gx*gx+gy*gy+1);return -gx*l*.5+.5, gy*l*.5+.5   # GL style: +Y up (v down)
names=[]
def save(n,rgb,h,k,rough,em=None):
    i=len(names);names.append(n)
    rgb=np.clip(rgb,0,1);nx,ny=nrm(h,k)
    r=np.broadcast_to(np.asarray(rough,np.float32),(S,S));e=np.zeros((S,S)) if em is None else em
    cv2.imwrite(f'{OUT}/a{i:02d}.png',(np.dstack([rgb[...,2],rgb[...,1],rgb[...,0]])*255).astype(np.uint8))
    cv2.imwrite(f'{OUT}/n{i:02d}.png',(np.dstack([r,ny,nx,e]).clip(0,1)*255).astype(np.uint8))
def col(c,m=None):
    a=np.empty((S,S,3),np.float32);a[:]=np.array(c)/255.;return a
def mul(a,n,k):return a*(1+n[...,None]*k)
def spots(n,rmin,rmax,seed,soft=1.):
    r=np.random.RandomState(seed);m=np.zeros((S,S),np.float32)
    for _ in range(n):
        x,y=r.randint(0,S,2);q=r.randint(rmin,rmax+1);v=float(r.uniform(.3,1))
        for dx in(-S,0,S):
            for dy in(-S,0,S):
                if -q<x+dx<S+q and -q<y+dy<S+q:cv2.circle(m,(int(x+dx),int(y+dy)),int(q),v,-1)
    return cv2.GaussianBlur(m,(0,0),soft) if soft else m
def courses(rows,wmin,wmax,seed,joint,stagger=False,round_=6,hvar=0):
    """blocks: returns id-random, mask(0 joint..1 face), edge height"""
    r=np.random.RandomState(seed);rid=np.zeros((S,S),np.float32);m=np.zeros((S,S),np.float32);hh=np.zeros((S,S),np.float32)
    hs=1+r.uniform(-hvar,hvar,rows);ys=np.round(np.concatenate([[0],np.cumsum(hs)/hs.sum()*S])).astype(int)
    for j in range(rows):
        y0,y1=ys[j],ys[j+1];x=0;ws=[]
        if wmin==wmax:ws=[wmin]*int(round(S/wmin))
        else:
            while x<S-wmin*.6:
                w=r.randint(wmin,wmax);ws.append(w);x+=w
        ws=np.array(ws,float);ws*=S/ws.sum();xs=np.round(np.concatenate([[0],np.cumsum(ws)])).astype(int)
        o=(int(ws[0]//2) if j%2 else 0) if stagger else r.randint(0,S)
        rowm=np.zeros((y1-y0,S),np.float32);rowi=np.zeros_like(rowm);rowh=np.zeros_like(rowm)
        for a,b in zip(xs,xs[1:]):
            rowi[:,a:b]=r.rand();cv2.rectangle(rowm,(int(a+joint),int(joint)),(int(b-joint-1),int(y1-y0-joint-1)),1.,-1);rowh[:,a:b]=r.uniform(.8,1)
        m[y0:y1]=np.roll(rowm,o,1);rid[y0:y1]=np.roll(rowi,o,1);hh[y0:y1]=np.roll(rowh,o,1)
    return rid,cv2.GaussianBlur(m,(0,0),round_/3),hh
f1,f2,f3=noise(4,6,1),noise(16,5,2),noise(128,3,3);f4=noise(3,3,4)
fine=rs.randn(S,S).astype(np.float32);fine=cv2.GaussianBlur(fine,(0,0),.8);fine/=fine.std()
# 0 asphalt (4m)
sp=spots(9000,1,3,1,.6);a=col([74,75,77]);a=mul(a,fine,.13);a+=sp[...,None]*.13
cr=np.abs(noise(5,4,9));crk=np.clip(1-cr/.018,0,1)*(noise(3,2,10)>.7);a*=1-crk[...,None]*.55
save('asphalt',a,sp*.6+fine*.18-crk,1.4,.86-sp*.1)
# 1 paving flags (2.4m)
rid,m,hh=courses(4,256,400,3,3);a=col([140,137,131]);a=mul(a,rid-.5,.18);a=mul(a,fine,.05);a*=(.55+.45*m)[...,None]
gum=spots(60,3,7,5,1);a*=1-gum[...,None]*.25
save('flags',a,m*3+fine*.08+f2*.05,1.3,.82)
# 2 concrete/kerb
a=col([150,147,140]);a=mul(a,fine,.05);save('concrete',a,fine*.2+f2*.15,.8,.85)
# 3 lawn
def grass(base,tip,seed,n=60000,L=16):
    r=np.random.RandomState(seed);im=np.empty((S,S,3),np.float32);im[:]=np.array(base)/255*.62
    h=np.zeros((S,S),np.float32);pts=r.randint(0,S,(n,2));ang=r.normal(-math.pi/2,.75,n);l=r.uniform(.4,1,n)*L;c=r.uniform(0,1,n)
    b=np.array(base)/255.;t=np.array(tip)/255.;br=r.uniform(.65,1.15,n)
    for i in range(n):
        x,y=pts[i];x2,y2=int(x+math.cos(ang[i])*l[i]),int(y+math.sin(ang[i])*l[i]);k=(b*(1-c[i])+t*c[i])*br[i]*(.6+.5*i/n)
        kk=(float(k[0]),float(k[1]),float(k[2]))
        cv2.line(im,(int(x),int(y)),(x2,y2),kk,1);cv2.line(h,(int(x),int(y)),(x2,y2),float(i/n),1)
        if y2<0:cv2.line(im,(int(x),int(y+S)),(x2,y2+S),kk,1)
        if x2<0 or x2>=S:
            d=S if x2<0 else -S;cv2.line(im,(int(x+d),int(y)),(x2+d,y2),kk,1)
    return im,h
a,h=grass([70,82,42],[122,128,74],1);save('lawn',a,h*1.6,1.5,.92)
# 4 rough pasture
a,h=grass([86,92,50],[146,140,88],2,52000,26);a=mul(a,f1,.03);save('pasture',a,h*2,1.6,.95)
# 5 gravel / soil
r1=np.zeros((S,S),np.float32);im=col([96,84,68]);r=np.random.RandomState(5)
for i in range(9000):
    x,y=r.randint(0,S,2);q=r.randint(3,9);v=r.uniform(.6,1.25);c=np.array([128,118,102])/255*v
    cv2.ellipse(im,(int(x),int(y)),(int(q),int(q*r.uniform(.5,1))),r.uniform(0,180),0,360,tuple(map(float,c)),-1);cv2.ellipse(r1,(int(x),int(y)),(int(q),int(q*.7)),0,0,360,float(v),-1)
save('gravel',mul(im,fine,.06),cv2.GaussianBlur(r1,(0,0),1.2)*2,1.5,.93)
# 6 Longridge gritstone, squared & coursed (3m)
rid,m,hh=courses(14,90,230,11,2.2,round_=5,hvar=.25);rid2=np.random.RandomState(3).rand(1024)[(rid*1023).astype(int)]
a=col([164,148,122])*(1-rid2[...,None]*.5)+col([112,107,98])*rid2[...,None]*.5
a=mul(a,rid-.5,.40);a=mul(a,f2,.07);a=mul(a,fine,.07)
mort=col([150,140,120]);a=a*m[...,None]+mort*(1-m[...,None])*.75
save('stone',a,m*hh*4+f2*.5+fine*.22,1.25,.9)
# 7 red brick (1.35m = 6 bricks x 18 courses)
rid,m,hh=courses(18,170.67,170.67,12,3,True,4);a=col([132,78,62])
a=mul(a,rid-.5,.42);a[...,1]*=1+(rid-.5)*.2;a=mul(a,f2,.07);a=mul(a,fine,.09);a=a*m[...,None]+col([172,162,148])*(1-m[...,None])
save('brick',a,m*3+fine*.2,1.2,.88)
# 8 pebbledash render
sp=spots(16000,2,4,8,.7);a=col([206,198,180]);a=mul(a,sp-.4,.16);drip=np.clip(noise(20,4,21,ax=1,ay=.12),0,3);a*=1-drip[...,None]*.035
save('render',a,sp*1.4,1.5,.93)
# 9 slate roof (2.4m, 12 courses)
rid,m,hh=courses(12,85.33,85.33,13,1.6,True,2);y=np.arange(S)%(S/12)/(S/12);a=col([84,88,98]);a=mul(a,rid-.5,.42);a=mul(a,noise(6,5,31,ax=1,ay=6),.05);a=mul(a,f2,.05)
lich=np.clip(noise(10,5,33)-1.2,0,1);a=a*(1-lich[...,None]*.6)+col([130,132,100])*lich[...,None]*.6;a*=(.5+.5*m)[...,None];a*=(.82+.18*y)[:,None,None]
save('slate',a,m*1.2+(y[:,None]*4)+rid*.6,.9,.58+rid*.12)
# 10 concrete interlocking tile (2.4m)
x=np.arange(S)/S*8;y=np.arange(S)/S*7;wx=np.abs(np.sin(x*math.pi))**.6;fy=y%1
a=col([98,72,62]);cell=np.random.RandomState(8).rand(7,8)[(y.astype(int))[:,None]%7,(x.astype(int))[None]%8];a=mul(a,cell-.5,.25);a=mul(a,fine,.07)
sh=np.clip(fy*8,0,1);a*=(sh*.45+.55)[:,None,None];a*=(.72+.28*wx)[None,:,None];save('tile',a,wx[None]*6+fy[:,None]*6,.8,.85)
# 11 profiled steel cladding (4m)
x=np.arange(S)/S*16%1;p=np.clip(np.minimum(x,1-x)*8-.8,0,1);a=col([186,190,192]);a=mul(a,f1,.03);a*=(.8+.2*p)[None,:,None];a*=1-np.clip(noise(8,4,41,ax=2,ay=.2),0,3)[...,None]*.03
save('cladding',a,np.broadcast_to(p[None]*7,(S,S)),1,.45)
# 12 drystone wall (2m)
rid,m,hh=courses(17,50,150,17,3,round_=9,hvar=.4);a=col([134,126,110]);a=mul(a,rid-.5,.5);a=mul(a,f2,.12);a=mul(a,fine,.08);a*=(m**1.5*.85+.15)[...,None]
mo=np.clip(noise(7,5,55)-.8,0,1);a=a*(1-mo[...,None]*.7)+col([92,106,54])*mo[...,None]*.7;save('drystone',a,m*hh*8+f2*.7,1.4,.95)
# 13 timber fence
x=np.arange(S)/S*10;fx=x%1;bi=np.random.RandomState(9).rand(10)[x.astype(int)%10];a=col([134,102,70]);a=mul(a,np.broadcast_to(bi-.5,(S,S)),.3);a=mul(a,noise(30,5,61,ax=2,ay=.08),.1);e=np.clip(np.minimum(fx,1-fx)*18,0,1);a*=(.35+.65*e)[None,:,None]
save('timber',a,np.broadcast_to(e[None]*4,(S,S))+noise(30,4,61,ax=2,ay=.08)*.3,1,.85)
# 14 hedge / foliage
im=col([30,42,18]);hh=np.zeros((S,S),np.float32);r=np.random.RandomState(14)
for i in range(26000):
    x,y=r.randint(0,S,2);q=r.randint(6,15);v=(.35+.75*i/26000)*r.uniform(.8,1.2);c=np.array([70,88,42])/255*v
    for dx in (-S,0,S):
        if -20<x+dx<S+20:
            an=r.uniform(0,180);cv2.ellipse(im,(int(x+dx),int(y)),(int(q),int(q*.5)),an,0,360,tuple(map(float,c)),-1);cv2.ellipse(hh,(int(x+dx),int(y)),(int(q),int(q*.5)),an,0,360,float(i/26000),-1)
save('hedge',im,cv2.GaussianBlur(hh,(0,0),1)*6,1.2,.8)
# 15 plain
a=col([255,255,255]);a=mul(a,fine,.012);save('plain',a*.98,fine*.03,.5,.7)
# 16 block paving
rid,m,hh=courses(24,85.33,85.33,19,2.4,True,3);a=col([146,104,86]);a=mul(a,rid-.5,.35);a=mul(a,fine,.08);a*=(.5+.5*m)[...,None];save('blockpave',a,m*2.4,1.2,.87)
# ---------- drawn layers
def surf():
    s=C.ImageSurface(C.FORMAT_ARGB32,S,S);return s,C.Context(s)
def arr(s):
    a=np.frombuffer(s.get_data(),np.uint8).reshape(S,S,4)[...,:3][...,::-1].astype(np.float32)/255;return a
def R(c,x,y,w,h,col_):c.set_source_rgb(*[v/255 for v in col_]);c.rectangle(x,y,w,h);c.fill()
def G(c,x,y,w,h,c0,c1,vert=True):
    g=C.LinearGradient(x,y,x if vert else x+w,y+h if vert else y);g.add_color_stop_rgb(0,*[v/255 for v in c0]);g.add_color_stop_rgb(1,*[v/255 for v in c1]);c.set_source(g);c.rectangle(x,y,w,h);c.fill()
def pane(c,ce,ch,cr,x,y,w,h,curt=0,seed=0,blind=False):
    r=np.random.RandomState(seed);G(c,x,y,w,h,(58,66,74),(30,33,36))
    if curt:
        k=[(196,186,168),(150,96,88),(110,122,138),(206,204,198)][seed%4]
        for sx in (0,1):
            cw=w*curt
            for i in range(10):
                v=.62+.3*(i%2)+r.uniform(-.05,.05);R(c,(x+i*cw/10) if sx==0 else (x+w-cw+i*cw/10),y,cw/10+1,h,[q*v for q in k])
    if blind:
        for i in range(14):R(c,x,y+i*h*.6/14,w,h*.6/14-3,(196,192,182))
    c.set_source_rgba(.75,.83,.92,.13);c.move_to(x,y+h*.75);c.line_to(x+w*.8,y);c.line_to(x+w,y);c.line_to(x+w,y+h*.2);c.line_to(x+w*.3,y+h);c.line_to(x,y+h);c.fill()
    R(ce,x,y,w,h,(255,255,255));R(cr,x,y,w,h,(18,18,18));R(ch,x,y,w,h,(40,40,40))
def drawn(name,fn,k=2.,base=(150,150,150)):
    A,c=surf();Es,ce=surf();H,ch=surf();Rr,cr=surf();R(c,0,0,S,S,(255,255,255));R(ce,0,0,S,S,(0,0,0));R(ch,0,0,S,S,(128,128,128));R(cr,0,0,S,S,(150,150,150))
    fn(c,ce,ch,cr);a=arr(A)
    a=mul(a,fine,.02);h=cv2.GaussianBlur(arr(H)[...,0],(0,0),1.6);save(name,a,h*10,k,arr(Rr)[...,0],arr(Es)[...,0]*.95)
def fr(c,ch,cr,x,y,w,h,col_,hh=200,ro=90):R(c,x,y,w,h,col_);R(ch,x,y,w,h,(hh,)*3);R(cr,x,y,w,h,(ro,)*3)
STN=(172,158,132);WH=(238,238,234)
def win_upvc(c,ce,ch,cr):  # stone lintel+sill, white uPVC, 1.5 x 1.4
    fr(c,ch,cr,0,0,S,110,STN,190,220);fr(c,ch,cr,0,930,S,94,STN,230,220);fr(c,ch,cr,20,110,S-40,820,WH,120)
    for i,(x,w) in enumerate([(60,280),(372,280),(684,280)]):
        fr(c,ch,cr,x-14,150,w+28,740,(248,248,246),170)
        pane(c,ce,ch,cr,x+16,180,w-32,170,0,i) if i!=1 else None
        pane(c,ce,ch,cr,x+16,380 if i!=1 else 180,w-32,480 if i!=1 else 680,.42 if i!=1 else 0,1)
def win_sash(c,ce,ch,cr):
    fr(c,ch,cr,0,0,S,130,STN,200,220);fr(c,ch,cr,0,920,S,104,STN,235,220);fr(c,ch,cr,0,130,130,790,STN,190,220);fr(c,ch,cr,S-130,130,130,790,STN,190,220)
    fr(c,ch,cr,130,130,S-260,790,(228,226,218),100)
    for y in (170,540):
        for x in (175,527):pane(c,ce,ch,cr,x,y,322,335,.3 if x<300 else .3,3)
    fr(c,ch,cr,130,508,S-260,34,(240,238,230),190)
def win_wide(c,ce,ch,cr):
    fr(c,ch,cr,0,0,S,S,WH,120)
    for i in range(4):pane(c,ce,ch,cr,30+i*248,270,220,710,.35 if i in(0,3) else 0,i//3*2);pane(c,ce,ch,cr,30+i*248,40,220,195,0,i)
def door(c,ce,ch,cr):   # tinted by vertex colour, surround white
    fr(c,ch,cr,0,0,S,S,(255,255,255),150,110)
    for y,h in((330,290),(660,290)):
        for x in(150,550):fr(c,ch,cr,x,y,324,h,(214,214,214),90,110);fr(c,ch,cr,x+36,y+36,252,h-72,(246,246,246),140,110)
    pane(c,ce,ch,cr,170,80,684,190,0,1);R(c,890,560,50,120,(190,170,90));R(ch,890,560,50,120,(240,)*3);R(cr,890,560,50,120,(50,)*3);R(c,400,625,224,26,(200,180,100))
def garage(c,ce,ch,cr):
    for i in range(8):fr(c,ch,cr,0,i*128,S,120,(250,250,250),150,100);R(c,0,i*128+118,S,10,(120,120,120));R(ch,0,i*128+118,S,10,(60,)*3)
def shop(style):
    def f(c,ce,ch,cr):  # frame tinted; sign band is separate geometry
        fr(c,ch,cr,0,0,S,S,(235,235,235),150,120)
        y0=60;h=700
        if style==0:
            pane(c,ce,ch,cr,40,y0,400,h);pane(c,ce,ch,cr,600,y0,384,h);pane(c,ce,ch,cr,470,y0,100,820)
        else:
            pane(c,ce,ch,cr,40,y0,280,h);pane(c,ce,ch,cr,340,y0,280,h);pane(c,ce,ch,cr,690,y0,220,820)
        r=np.random.RandomState(style+4)
        # window display
        areas=[(50,400),(610,370)] if style==0 else [(50,560)]
        for ax,aw in areas:
            for sh in range(3):
                yy=y0+260+sh*170;R(c,ax,yy+130,aw-20,8,(150,130,100));x=ax+8
                while x<ax+aw-60:
                    w=r.randint(18,54);hh=r.randint(40,120);cc=[int(v) for v in r.randint(60,235,3)];R(c,x,yy+130-hh,w,hh,cc);x+=w+r.randint(4,20)
        for i in range(3):R(c,60+i*330,y0+6,180,10,(255,248,225))
        c.set_source_rgba(.8,.9,1,.10);c.move_to(0,700);c.line_to(500,0);c.line_to(700,0);c.line_to(200,760);c.fill()
        fr(c,ch,cr,0,770,S,254,(215,215,215),170,120)
        x=470 if style==0 else 690;w=100 if style==0 else 220
        pane(c,ce,ch,cr,x,y0,w,820);R(c,x+w-26,440,12,120,(210,200,150))
    return f
def indus(c,ce,ch,cr):
    fr(c,ch,cr,0,0,S,S,(70,76,82),140,120)
    for j in range(4):
        for i in range(4):pane(c,ce,ch,cr,16+i*252,16+j*252,236,236,0,i+j)
def gothic(c,ce,ch,cr):
    R(c,0,0,S,S,STN);R(cr,0,0,S,S,(220,)*3);R(ch,0,0,S,S,(200,)*3)
    def arch(ct,x,w,y0,y1,colr):
        ct.set_source_rgb(*[v/255 for v in colr]);ct.move_to(x,y1);ct.line_to(x,y0+w*.8);ct.curve_to(x,y0+w*.35,x+w*.3,y0+w*.1,x+w/2,y0);ct.curve_to(x+w*.7,y0+w*.1,x+w,y0+w*.35,x+w,y0+w*.8);ct.line_to(x+w,y1);ct.close_path();ct.fill()
    r=np.random.RandomState(2);cols=[(140,40,46),(40,64,130),(180,140,50),(48,104,70),(110,60,120)]
    for x in(90,390,690):
        arch(c,x,244,120+(0 if x==390 else 120),980,(34,36,44));arch(ch,x,244,120+(0 if x==390 else 120),980,(50,)*3);arch(ce,x,244,120+(0 if x==390 else 120),980,(200,)*3);arch(cr,x,244,120+(0 if x==390 else 120),980,(30,)*3)
        for j in range(12):
            for i in range(4):
                c.set_source_rgba(*[v/255 for v in cols[r.randint(5)]],.75);c.rectangle(x+16+i*54,320+j*54,48,48);c.fill()
def shutter(c,ce,ch,cr):
    for i in range(24):fr(c,ch,cr,0,i*43,S,36,(240,240,240),160,100);R(c,0,i*43+36,S,7,(110,)*3);R(ch,0,i*43+36,S,7,(60,)*3)
drawn('win_upvc',win_upvc);drawn('win_sash',win_sash);drawn('win_wide',win_wide);drawn('door',door);drawn('garage',garage);drawn('shop0',shop(0));drawn('shop1',shop(1));drawn('win_ind',indus);drawn('win_gothic',gothic);drawn('shutter',shutter)
# ---------- signs
def text(c,t,x,y,w,h,size,colr,font='Liberation Sans',bold=True,it=False):
    c.select_font_face(font,C.FONT_SLANT_ITALIC if it else C.FONT_SLANT_NORMAL,C.FONT_WEIGHT_BOLD if bold else C.FONT_WEIGHT_NORMAL);c.set_font_size(size)
    e=c.text_extents(t);k=min(1,(w*.93)/max(e[2],1));c.save();c.translate(x+w/2-(e[2]/2+e[0])*k,y+h/2-(e[3]/2+e[1]));c.scale(k,1);c.set_source_rgb(*[v/255 for v in colr]);c.move_to(0,0);c.show_text(t);c.restore()
SH=["BUTTY CALL|sandwiches","THE CODFATHER|fish & chips","CURL UP & DYE|hair","PIE EYED|pies & pasties","BREW WITH A VIEW|coffee house","PRESTON'S LAST PIE|bakery","FELL FOR FLOWERS|florist","GRIT & GRIND|hardware","WHIPPET GOOD|pet shop","THE VAPE ESCAPE|vapes","BOWLAND BOOKIES|racing & sport","CHIPPING FORECAST|chip shop","ALREET TREATS|sweets","NOWT TO WEAR|boutique","THE GRILL SERGEANT|kebabs","TAN YER HIDE|tanning","OLD STATION TEAS|cafe","SPECTACULAR SPECS|optician","LANKY LETTINGS|estate agents","DILWORTH DELI|fine foods","ANDERTONS BUTCHERS|quality family butchers","BERRY NICE|greengrocer","THE LOOM & SHUTTLE|public house","QUARRY ARMS|public house","AMMO-NATION STREET|guns & tackle","SPRAY IT AGAIN SAM|resprays & repairs","FELLSIDE FOODS|supermarket","RIBBLE FUELS|petrol","THE WEAVERS REST|public house","GOOSNARGH GIFTS|cards","COD ALMIGHTY|fish bar","WASH THIS SPACE|launderette"]
SH[24]="GRITSTONE GUNS|field sports"
BG=[(20,58,48),(24,40,86),(120,24,34),(36,36,40),(74,48,30),(150,110,30),(66,90,58),(90,30,80)]
for b in range(4):
    def f(c,ce,ch,cr,b=b):
        for i in range(8):
            t,s=SH[b*8+i].split('|');bg=BG[(b*3+i)%8];y=i*128;R(c,0,y,S,128,bg);R(c,8,y+8,S-16,3,(210,180,110));R(c,8,y+116,S-16,3,(210,180,110))
            text(c,t,0,y+8,S,74,66,(248,240,214),'Liberation Serif' if i%2 else 'Liberation Sans');text(c,s,0,y+78,S,34,28,(228,206,150),it=True);R(ce,0,y,S,128,(150,)*3)
            R(cr,0,y,S,128,(90,)*3)
    drawn(f'sign{b}',f,.3)
rd=json.load(open('roads.json'));nm=sorted({e['n'] for e in rd['edges'] if e['n']});print(len(nm),'streets')
for b in range(math.ceil(len(nm)/32)):
    def f(c,ce,ch,cr,b=b):
        for i,t in enumerate(nm[b*32:b*32+32]):
            x=(i%2)*512;y=i//2*64;R(c,x,y,512,64,(246,246,242));c.set_source_rgb(.05,.05,.05);c.set_line_width(4);c.rectangle(x+6,y+5,500,54);c.stroke();text(c,t.upper(),x+8,y,496,64,40,(12,12,12));R(cr,x,y,512,64,(80,)*3)
    drawn(f'street{b}',f,.3)
json.dump(dict(layers=names,streets=nm,shops=SH),open('layers.json','w'));print(list(enumerate(names)))
g=[cv2.resize(cv2.imread(f'{OUT}/a{i:02d}.png'),(256,256),interpolation=cv2.INTER_AREA) for i in range(len(names))]
while len(g)%8:g.append(np.zeros_like(g[0]))
cv2.imwrite(OUT+'/sheet.jpg',np.vstack([np.hstack(g[i:i+8]) for i in range(0,len(g),8)]))

"""Synthesise every sound effect and three original radio loops -> 16 bit mono PCM for the engine to wrap."""
import numpy as np,os,json
from scipy.signal import lfilter,butter
SR=22050;OUT='/home/claude/kd/snd/';os.makedirs(OUT,exist_ok=True);r=np.random.RandomState(3);pi2=2*np.pi
T=lambda d:np.arange(int(d*SR))/SR
def nz(d,lo,hi,dec=0,amp=1.):
    x=r.uniform(-1,1,int(d*SR));b,a=butter(2,[max(lo,20)/(SR/2),min(hi,SR/2*.98)/(SR/2)],'band');y=lfilter(b,a,x);y/=np.abs(y).max()+1e-9;return y*np.exp(-dec*T(d))*amp
def mix(*a):
    n=max(map(len,a));o=np.zeros(n)
    for q in a:o[:len(q)]+=q
    return o
def loop(y,f=.12):  # crossfade ends
    k=int(f*SR);w=np.linspace(0,1,k);z=y[:-k].copy();z[:k]=y[:k]*np.sqrt(w)+y[-k:]*np.sqrt(1-w);return z
sweep=lambda f0,f1,d,dec:np.sin(pi2*np.cumsum(f0+(f1-f0)*T(d)/d)/SR)*np.exp(-dec*T(d))
S={}
S['pistol']=mix(nz(.35,300,9000,19,.9),sweep(190,50,.2,20)*.9);S['smg']=mix(nz(.22,400,9500,28,.85),sweep(200,70,.12,34)*.7);S['rifle']=mix(nz(.6,200,9000,12,.95),sweep(150,40,.25,16)*.9,nz(.6,150,900,7,.3));S['shotgun']=mix(nz(.8,90,6000,8,1.),sweep(110,34,.35,11));S['boom']=mix(nz(2.6,30,900,2.2,1.),sweep(70,24,1.4,2.6),nz(.4,800,6000,9,.4))
t=T(.6);S['crash']=mix(nz(.7,250,7000,9,.8),sum(np.sin(pi2*f*t+i) for i,f in enumerate((311,523,877,1187,1730)))*np.exp(-13*t)*.14,sweep(120,50,.25,14)*.7);S['thud']=mix(nz(.25,50,700,17,.8),sweep(95,45,.2,18)*.8)
t=T(.18);S['clank']=(np.sin(pi2*1900*t)+np.sin(pi2*2750*t)+np.sin(pi2*4210*t)*.5)*np.exp(-38*t)*.33;S['punch']=mix(nz(.14,120,2200,30,.9),sweep(140,60,.1,26)*.6);S['whoosh']=nz(.24,300,2500,0,.4)*np.sin(np.pi*T(.24)/.24)**2;S['step']=nz(.09,150,2400,55,.8);S['click']=nz(.03,1500,9000,150,.5)
c=np.zeros(int(.6*SR))
for a in(.05,.24,.45):k=nz(.05,1200,8000,90,.6);i=int(a*SR);c[i:i+len(k)]+=k
S['reload']=c;S['door']=mix(nz(.22,80,1400,22,.9),nz(.05,1500,6000,80,.3));t=T(.4);S['cash']=(np.sin(pi2*1320*t)*np.exp(-14*t)+np.where(t>.08,np.sin(pi2*1760*t)*np.exp(-11*(t-.08)),0))*.35
sq=lambda f,t,h=9:sum(np.sin(pi2*f*(2*k+1)*t)/(2*k+1) for k in range(h) if f*(2*k+1)<SR/2.2)
t=T(.6);S['horn']=(sq(392,t)+sq(494,t))*.33*np.minimum(1,np.minimum(t*50,(.6-t)*30));t=T(4.);S['alarm']=np.where(t%.5<.25,sq(700,t,4),sq(950,t,4))*.3*(np.sin(np.pi*(t%.25)/.25)**.3)
def voice(d,f,form,br=.05):
    t=T(d);ph=np.cumsum(f(t))/SR;src=2*(ph%1)-1+r.uniform(-1,1,len(t))*br;y=np.zeros(len(t))
    for q,w in form:b,a=butter(1,[(q-w)/(SR/2),(q+w)/(SR/2)],'band');y+=lfilter(b,a,src)
    y/=np.abs(y).max();return y*np.sin(np.pi*np.clip(t/d,0,1))**.5
S['scream']=voice(.8,lambda t:620+260*np.sin(t*4.2)+18*np.sin(t*45),[(950,150),(1500,180),(3000,300)],.12)*.6;S['shout']=voice(.42,lambda t:170+75*np.sin(t*7.4),[(650,110),(1100,140),(2500,250)],.1)*.8
t=T(3.);S['sting']=sum(np.sin(pi2*f*t)*(1/(i*.4+1)) for i,f in enumerate((55,110,130.8,155.6,220)))*np.exp(-1.15*t)*.38;t=T(2.4);p=np.zeros(len(t))
for i,f in enumerate((392,523.25,659.25,783.99)):u=t-i*.15;p+=np.where(u>0,(np.sin(pi2*f*u)+.35*np.sin(pi2*2*f*u))*np.exp(-2.4*np.maximum(u,0)),0)
S['pass']=p*.3;S['radio']=lfilter(*butter(2,[500/(SR/2),2800/(SR/2)],'band'),mix(voice(1.4,lambda t:125+30*np.sin(t*9),[(600,120),(1300,200)],.2)*np.repeat(r.uniform(.1,1,14),int(1.4*SR)//14+1)[:int(1.4*SR)],nz(1.4,500,3000,0,.12)))*.9
L={}
t=T(1.);e=np.zeros(len(t))   # 4 pot at idle-ish pitch, 50 fires/s with uneven cylinders
for k in range(1,40):e+=np.sin(pi2*12.5*k*t+k*k*.7)*(1.4 if k%4==0 else .35)/k**.72
L['eng']=np.tanh(e*.55)*.6;L['eng2']=np.tanh(sum(np.sin(pi2*25*k*t+k*1.3)/k**.55*(1.3 if k%3==0 else .6) for k in range(2,60)))*.45
L['skid']=loop(mix(nz(1.4,700,2600,0,.45),np.sin(pi2*np.cumsum(870+60*np.sin(pi2*7*T(1.4)))/SR)*.12+0));L['amb']=loop(mix(nz(6,40,420,0,.35),nz(6,1800,3500,0,.03)),.6);L['rain']=loop(nz(4,900,9000,0,.32),.5)
t=T(4.);f=900+350*np.sin(pi2*t/4*1-np.pi/2);w=np.cumsum(np.concatenate([f[:len(f)//2],np.where((t[len(f)//2:]%.36)<.18,1200,760)]))/SR;L['siren']=np.tanh(np.sin(pi2*w)*2)*.35
hz=lambda m:440*2**((m-69)/12)
def song(k):
    bpm=[0,112,78,128][k];bt=60/bpm;bars=16;n=int(bars*4*bt*SR);o=np.zeros(n+SR*3);q=np.random.RandomState(k*77)
    ch=[[],[[57,60,64],[53,57,60],[48,52,55],[55,59,62]],[[50,53,57,60],[55,59,62,65],[48,52,55,59],[45,48,52,55]],[[45,48,52],[45,48,52],[41,45,48],[43,47,50]]][k]
    def add(at,y):i=int(at*SR);o[i:i+len(y)]+=y[:max(0,len(o)-i)]
    def note(at,m,d,a,sh):
        t=T(d);f=hz(m)
        if sh==0:y=np.sin(pi2*f*t+1.6*np.sin(pi2*2*f*t)*np.exp(-5*t))
        elif sh==1:y=sum(np.sin(pi2*f*h*(1+.0015*s)*t)/h for h in range(1,9) for s in(-1,1) if f*h<9000)*.5
        elif sh==2:y=sq(f,t,5)
        else:y=np.tanh(sum(np.sin(pi2*f*h*t)/h for h in range(1,6))*1.6)
        add(at,y*a*np.minimum(1,t*80)*np.exp(-t*(2.0/d))*np.minimum(1,(d-t)*60))
    kick=np.sin(pi2*np.cumsum(46+130*np.exp(-30*T(.32)))/SR)*np.exp(-9*T(.32))*.75;sn=mix(nz(.2,900,8000,20,.45),np.sin(pi2*190*T(.16))*np.exp(-24*T(.16))*.3);hh=nz(.06,6000,10500,60,.16)
    for b in range(bars):
        c=ch[b%4];t0=b*4*bt;full=b>=4
        for m in c:
            if k==3:
                for h in(0,1.5,3):note(t0+h*bt,m+12,bt*.7,.07,1)
            else:note(t0,m,4*bt,.075 if k==1 else .10,1 if k==1 else 0)
        for h in range(8):note(t0+h*bt/2,c[0]-12+(12 if(k==3 and h%2) else(7 if h==6 else 0)),bt*.48,.20,3)
        for h in range(4):
            if k==3 or h%2==0:add(t0+h*bt,kick)
            if h%2:add(t0+h*bt,sn)
            for z in range(2):add(t0+(h+z*(.5 if k!=2 else .62))*bt,hh*(1 if z else .6))
        if full:
            st=8 if k!=3 else 16;mel=q.permutation(st)
            for h in range(st):
                if q.rand()<.5:note(t0+h*4*bt/st,c[q.randint(len(c))]+12*(1+q.randint(2)),bt*.55,.085,[0,2,0,2][k])
    o[:SR*3]+=o[n:n+SR*3];o=o[:n];return np.tanh(o*1.25)*.8
for k in(1,2,3):L[f'song{k}']=song(k)
t=T(2.);ph=(t*13)%1;L['heli']=np.tanh((np.exp(-ph*9)*np.sin(pi2*62*t)*1.5+loop(nz(2.12,120,900,0,.8))[:len(t)]*(.35+.65*np.exp(-ph*5))+.10*np.sin(pi2*640*t)))*.7   # 13 blade slaps a second over turbine wash
# lake: a splash, lapping water and the Moot Hall bell
y=mix(nz(.9,250,5200,5.5,.9),nz(.5,90,600,8,.7));b_=np.zeros(int(.95*SR))
for i_ in range(26):
    f_=r.uniform(420,1500);d_=r.uniform(.03,.07);t_=T(d_);k_=np.sin(pi2*(f_*t_+f_*2.2*t_**2/d_))*np.exp(-t_/d_*4)*.22;a_=int(r.uniform(.12,.8)*SR);b_[a_:a_+len(k_)]+=k_
S['splash']=mix(y,b_)
t=T(6.);env=.35+.65*np.clip(np.sin(pi2*t/3.)*.6+np.sin(pi2*t/2.+1)*.4,0,1)**1.5;L['lap']=loop(nz(6.12,180,1600,0,.8)[:int(6.12*SR)]*np.r_[env,env[:int(6.12*SR)-len(env)]])*.55
t=T(3.2);S['bell']=sum(a*np.sin(pi2*f*t)*np.exp(-d*t) for f,a,d in((440,.5,1.1),(881,.32,1.6),(1052,.26,2.1),(1330,.16,2.8),(220,.35,.8),(1770,.10,4)))
r=np.random.RandomState(77)
S['revolver']=mix(nz(.55,180,8500,11,1.),sweep(170,38,.28,13)*1.);S['sniper']=mix(nz(1.3,120,9000,5.5,1.),sweep(130,30,.4,9),nz(1.3,100,700,3.2,.45));S['lmg']=mix(nz(.35,180,8000,18,.95),sweep(140,45,.2,18)*.9);S['minigun']=mix(nz(.13,300,9000,34,.8),sweep(180,70,.09,40)*.6);S['rpg']=mix(nz(1.1,200,5000,3.2,.9)*np.minimum(T(1.1)*18,1),sweep(90,45,.4,7)*.8)
idx={}
for d,lp in((S,0),(L,1)):
    for n,y in d.items():
        y=np.asarray(y,float);y=y/max(1,np.abs(y).max()/.97);(y*32000).astype('<i2').tofile(OUT+n+'.pcm');idx[n]=[len(y),lp]
json.dump(idx,open(OUT+'snd.json','w'));print({n:round(v[0]/SR,2) for n,v in idx.items()})

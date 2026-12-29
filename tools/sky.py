import os;os.environ['OPENCV_IO_ENABLE_OPENEXR']='1'
import cv2,numpy as np,glob,OpenEXR
def rd(n):
    f=(glob.glob(f'src/{n}/*2k*')+glob.glob(f'src/{n}/*2K*'))[0]
    if f.endswith('hdr'):return cv2.imread(f,-1)
    c=OpenEXR.File(f).channels();k=[x for x in c if x.endswith(('RGB','RGBA'))];return c[k[0]].pixels[...,:3][...,::-1] if k else np.dstack([[v.pixels for q,v in c.items() if q.split('.')[-1]==z][0] for z in 'BGR'])
O='/home/claude/kta_androidgame/game/sky/';os.makedirs(O,exist_ok=True);pv=[]
for nm,n,t in [('few','DaySkyHDRI005B',.62),('fair','DaySkyHDRI012B',.62),('broken','DaySkyHDRI008B',.66),('grey','DaySkyHDRI021B',.60),('storm','DaySkyHDRI020B',.42),('sunset','belfast_sunset_puresky',.50)]:
    a=rd(n).astype(np.float32);a=np.nan_to_num(a,posinf=1e4);h,w=a.shape[:2];up=a[:h//2]
    l=up.mean(2);bl=cv2.GaussianBlur(np.minimum(l,np.percentile(l,99.99)),(0,0),6);sy,sx=np.unravel_index(bl.argmax(),bl.shape)
    med=np.median(l);up=up*t*.82/ (np.minimum(l,med*6).mean());print(nm,up.shape,'sun az',sx/w,'el',90-sy/(h/2)*90,'max',up.max(),'mean',up.mean((0,1))[::-1])
    if nm!='sunset':
        g=cv2.GaussianBlur(cv2.copyMakeBorder(np.minimum(up.mean(2),4.),120,120,120,120,cv2.BORDER_REFLECT),(0,0),70)[120:-120,120:-120];m=np.median(g);up=up*(np.minimum(1,(m*1.1/g))**.75)[...,None]
    if nm in('grey','storm'):up=up.mean(2,keepdims=True)*np.array([1.06,1.0,.95],np.float32)*.8+up*.2
    lo=up.max(2,keepdims=True);k=1.55;up=up*np.where(lo>1.0,(1.0+(k-1)*(1-np.exp(-(lo-1)/(k-1))))/lo,1)     # roll the photographed sun off: the game puts its own in
    up=np.roll(up,w//2-sx,1)                            # sun to the middle of the picture
    e=np.sqrt(np.clip(up/1.6,0,1));cv2.imwrite(O+nm+'.png',(e*255+.5).astype(np.uint8));pv.append(cv2.resize((np.clip(up,0,1)**(1/2.2)*255).astype(np.uint8),(1024,256)))
cv2.imwrite('/tmp/sky.jpg',np.vstack(pv))

"""Grimsargh and Preston Road: stitch the street-map pictures (OpenStreetMap) and the measured heights (Terrain Tiles) on LTA's own axes."""
import cv2,glob,math,os,numpy as np
from scipy.ndimage import map_coordinates
D='/tmp/claude-tool-results/49b2f87c-fc31-5109-b789-01a407a4546f/';R='/home/claude/dl/gr/'
N17=256*2**17;PX0,PY0=16533105.608+1485.75*1.2562814,10798761.166+1437.49*1.2562814;M=.8862837/1.2562814;K=1527/1920;CX,CY=960*K,523.5*K;MP=M/K
def l2w(la,lo):return ((lo+180)/360*N17-PX0)*M,((1-math.asinh(math.tan(math.radians(la)))/math.pi)/2*N17-PY0)*M
SH=dict(a=('s6dqpf',53.81863,-2.61299),b=('kd8azk',53.8136,-2.63184),c=('0n42fr',53.8136,-2.61299),d=('gxzew9',53.80857,-2.6507),e=('6u1e3l',53.80857,-2.63184),f=('9xp5le',53.80857,-2.61299),g=('bbt737',53.80355,-2.6507),h=('odovq0',53.80355,-2.63184),i=('4efwgv',53.80355,-2.61299),j=('tlgu6g',53.79852,-2.6507),k=('3zs40p',53.79852,-2.63184),l=('i7w892',53.79852,-2.61299),m=('1bmns3',53.79349,-2.63184))
F=dict(x0=-4050.,z0=960.,x1=-250.,z1=4420.,mp=MP)
HT={(8070,5276):'swufun',(8071,5276):'rrqaog',(8070,5274):'k5919c',(8071,5274):'gfa3qc',(8070,5275):'iwn4dg',(8071,5275):'1uv1l6',(8072,5276):'cz9kiu',(8073,5276):'k9g31e',(8070,5277):'rseqr6',(8071,5277):'yxl7y3',(8072,5277):'hqa8yv',(8073,5277):'znffqq'}
def L(i):g=glob.glob(D+'*-'+i+'-*');assert len(g)==1,(i,g);return cv2.imread(g[0])
def mosaic():
    W,H=int((F['x1']-F['x0'])/MP),int((F['z1']-F['z0'])/MP);img=np.full((H,W,3),(233,239,242),np.uint8);cov=np.zeros((H,W),np.uint8)
    b=np.zeros((789,1527),np.uint8);b[46:776,2:1490]=1;b[45:86,:282]=0;b[750:,:80]=0
    for k,(i,la,lo) in SH.items():
        im=L(i);X,Z=l2w(la,lo);x=round((X-F['x0'])/MP-CX);y=round((Z-F['z0'])/MP-CY);best=(1e9,0,0)
        for dx in range(-3,4):
            for dy in range(-3,4):
                a0,a1,c0,c1=max(x+dx,0),min(x+dx+1527,W),max(y+dy,0),min(y+dy+789,H);o=(cov[c0:c1,a0:a1]>0)&(b[c0-y-dy:c1-y-dy,a0-x-dx:a1-x-dx]>0)
                if o.sum()<4000:continue
                e=np.abs(img[c0:c1,a0:a1].astype(int)-im[c0-y-dy:c1-y-dy,a0-x-dx:a1-x-dx])[o].mean()
                if e<best[0]:best=(e,dx,dy)
        _,dx,dy=best;x+=dx;y+=dy;a0,a1,c0,c1=max(x,0),min(x+1527,W),max(y,0),min(y+789,H);q=(b[c0-y:c1-y,a0-x:a1-x]>0)&(cov[c0:c1,a0:a1]==0);img[c0:c1,a0:a1][q]=im[c0-y:c1-y,a0-x:a1-x][q];cov[c0:c1,a0:a1][q]=1;print(k,best)
    return img,cov
_g=None
def ground(x,z):
    global _g
    if _g is None:
        g=np.full((1536,1536),np.nan,np.float32);h=np.load('/home/claude/dl/geo/h14.npy');g[0:1024,512:1536]=h   # y 5272.., x 8070..
        for (a,b),i in HT.items():
            t=L(i).astype(np.float32);q=t[...,2]*256+t[...,1]+t[...,0]/256-32768;r=g[(b-5272)*256:(b-5272)*256+256,(a-8070)*256:(a-8070)*256+256];n=np.isnan(r);r[n]=q[n]
        from scipy.ndimage import distance_transform_edt,gaussian_filter,median_filter
        _,ix=distance_transform_edt(np.isnan(g),return_indices=True);g=g[tuple(ix)];_g=gaussian_filter(median_filter(g,3),.7)
    x=np.asarray(x,float);z=np.asarray(z,float);return map_coordinates(_g,[(z/M+PY0)/8-5272*256-.5,(x/M+PX0)/8-8070*256-.5],order=1,mode='nearest')
if __name__=='__main__':
    i,c=mosaic();cv2.imwrite(R+'map.png',i);np.save(R+'cov.npy',c);print(i.shape,c.mean());print('green',ground([-2500.],[2980.]),'longridge end',ground([-460.],[1218.]),'old',__import__('survey').ground(-460.,1218.) if os.path.exists('survey.py') else '')
    cv2.imwrite('/tmp/x.jpg',cv2.resize(i,None,fx=.42,fy=.42,interpolation=cv2.INTER_AREA))

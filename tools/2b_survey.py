"""Decode ground-height tiles and stitch the OS and LiDAR map captures (inputs in /home/claude/dl/geo)."""
import os;os.chdir('/home/claude/dl/geo')
import cv2,numpy as np
from scipy.ndimage import gaussian_filter,median_filter
X0,Y0=16533060,10798750
# heights
R=np.zeros((1024,1024,3),np.float32)
for i in range(4):
    for j in range(4):
        m=cv2.imread(f'h_{8072+i}_{5272+j}.jpg').astype(np.float32);R[j*256:j*256+256,i*256:i*256+256]=(m[1::4,1::4]+m[2::4,2::4]+m[1::4,2::4]+m[2::4,1::4])/4
B,G,Rr=R[...,0],R[...,1],R[...,2]
gs=np.where((G<90)&(Rr>=126)&(np.arange(1024)[:,None]<120),256,0)
hg=G+gs;fr=B/256;k=np.round(hg-fr);h=k+fr
h=median_filter(h,5);h=gaussian_filter(h,.8)
print('h',h.min(),h.max())
np.save('h14.npy',h.astype(np.float32))
# OS mosaic
W,H=3840,3600;M=np.full((H,W,3),255,np.uint8);done=np.zeros((H,W),bool);off={}
for j in range(5):
    for i in range(4):
        a=cv2.imread(f'o_{j}_{i}.jpg')[72:868,:1238];x,y=560+i*900-640,370+j*720-450+72
        # refine against what is already there
        best=(0,0)
        gx0,gy0,gx1,gy1=max(x,3),max(y,3),min(x+1238,W-3),min(y+796,H-3)
        dn=done[gy0:gy1,gx0:gx1]
        if dn.sum()>20000:
            A=a[gy0-y:gy1-y,gx0-x:gx1-x].astype(int);e={}
            for dy in range(-3,4):
                for dx in range(-3,4):
                    e[dx,dy]=np.abs(M[gy0+dy:gy1+dy,gx0+dx:gx1+dx].astype(int)-A)[dn].mean()
            best=min(e,key=e.get)
        off[i,j]=best;x+=best[0];y+=best[1]
        x0,y0,x1,y1=max(x,0),max(y,0),min(x+1238,W),min(y+796,H)
        q=~done[y0:y1,x0:x1];M[y0:y1,x0:x1][q]=a[y0-y:y1-y,x0-x:x1-x][q];done[y0:y1,x0:x1]=True
print(off);cv2.imwrite('os.png',M)
L=np.vstack([np.hstack([cv2.imread(f'l_{j}_{i}.jpg',0) for i in range(3)]) for j in range(4)]);cv2.imwrite('lid.png',L);print(L.shape)
# registration against the OS reference tile (17/64589/42188)
t=cv2.resize(cv2.imread('os.jpg'),(256,256),interpolation=cv2.INTER_AREA);r=cv2.matchTemplate(M,t,cv2.TM_CCOEFF_NORMED);_,v,_,l=cv2.minMaxLoc(r);print('ref',v,l,'expected',64589*256-X0,42188*256-Y0)
b=((np.abs(M.astype(int)-np.array([186,216,250])).sum(2)<45)*255).astype(np.uint8)
ov=cv2.cvtColor(L,cv2.COLOR_GRAY2BGR);e=cv2.Canny(b,50,150);ov[e>0]=(0,0,255)
cv2.imwrite('/tmp/ov.jpg',ov[1000:1900,1250:2550]);cv2.imwrite('bmask.png',b)
hh=cv2.resize(h,(900,900));g=((hh-50)/250*255).clip(0,255).astype(np.uint8);cv2.imwrite('/tmp/hh.jpg',cv2.applyColorMap(g,cv2.COLORMAP_TURBO))

import json,glob,re,ctypes as C,numpy as np,cv2,os
SRC='/home/claude/dl/scan/src/';R=C.CDLL('/tmp/cardrast.so');F=np.ctypeslib.ndpointer(np.float32,flags='C');I=np.ctypeslib.ndpointer(np.int32,flags='C');U=np.ctypeslib.ndpointer(np.uint8,flags='C')
R.rast.argtypes=[F,F,I,C.c_int,U,C.c_int,C.c_int,F,F,C.c_int,C.c_int,C.c_float,C.c_float]
def gltf(n):
    p=glob.glob(f'{SRC}{n}/*.gltf')[0];g=json.load(open(p));d=os.path.dirname(p);B=[open(d+'/'+b['uri'],'rb').read() for b in g['buffers']]
    def acc(i):
        a=g['accessors'][i];v=g['bufferViews'][a['bufferView']];k={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']];t={5126:np.float32,5125:np.uint32,5123:np.uint16,5121:np.uint8}[a['componentType']];o=v.get('byteOffset',0)+a.get('byteOffset',0);return np.frombuffer(B[v['buffer']],t,a['count']*k,o).reshape(-1,k)
    out=[]
    for m in g['meshes']:
        P=[]
        for p_ in m['primitives']:
            t=g['materials'][p_['material']];tx=t['pbrMetallicRoughness'].get('baseColorTexture');im=None
            if tx:
                u=g['images'][g['textures'][tx['index']]['source']]['uri'];im=cv2.imread(d+'/'+u,-1)
            if im is None:im=np.full((4,4,3),120,np.uint8)
            if im.shape[2]==3:im=np.dstack([im,np.full(im.shape[:2],255,np.uint8)])
            if im.shape[2]==4 and im[...,3].min()==255 and (im[...,:3].max(2)<9).mean()>.08:im=im.copy();im[...,3]=np.where(im[...,:3].max(2)<16,0,255)
            q=acc(p_['attributes']['POSITION']);P.append((q,acc(p_['attributes']['TEXCOORD_0']) if 'TEXCOORD_0' in p_['attributes'] else np.zeros((len(q),2),np.float32),acc(p_['indices']).astype(np.int32).reshape(-1,3),im,t['name']))
        out.append((m['name'],P))
    return out
def shoot(prims,right,up,x0,x1,y0,y1,w,h,ss=2,shade=.5,mask=None,thin=.6,ztop=None):
    """picture of the prims seen along right x up; returns premultiplied rgb (0..1), alpha"""
    W,H=w*ss,h*ss;o=np.zeros((H,W,4),np.float32);zb=np.full((H,W),-1e9,np.float32);right,up=np.array(right,float),np.array(up,float);fw=np.cross(right,up)
    for P,T,ix,im,nm in prims:
        if mask is not None:
            k=mask(P[ix].mean(1),nm);ix=ix[k]
        if len(ix)==0:continue
        v=np.stack([(P@right-x0)/(x1-x0)*W,(y1-P@up)/(y1-y0)*H,P@fw],1).astype(np.float32);R.rast(np.ascontiguousarray(v),np.ascontiguousarray(T,np.float32).copy(),np.ascontiguousarray(ix),len(ix),im.copy(),im.shape[1],im.shape[0],o,zb,W,H,.4,thin)
    a=o[...,3];hit=a>0
    if hit.any():
        z=zb[hit];z0,z1=np.percentile(z,[3,98]);k=np.clip((zb-z0)/(z1-z0+1e-6),0,1);sh=(1-shade)+shade*k**.8;o[...,:3]*=sh[...,None]
    o[...,:3]*=a[...,None]/255;o=cv2.resize(o,(w,h),interpolation=cv2.INTER_AREA);return o
def bleed(o):   # spread leaf colour under the clear parts, so no dark fringes
    rgb,a=o[...,:3],o[...,3:];acc=rgb.copy();w=a.copy()
    for s in(2,5,12,30,80):b=cv2.GaussianBlur(rgb,(0,0),s);c=cv2.GaussianBlur(a,(0,0),s);c=c[...,None] if c.ndim==2 else c;k=(1-np.clip(w,0,1));acc=acc+b*k*(1/np.maximum(c,1e-4))*np.clip(c*50,0,1);w=np.clip(w+k*np.clip(c*50,0,1),0,1)
    return np.dstack([np.clip(acc,0,1),a[...,0]])

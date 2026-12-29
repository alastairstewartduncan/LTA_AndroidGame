// gcc -O3 -march=native -ffast-math -shared -fPIC: orthographic textured rasteriser with depth, for turning scanned plants into cards
#include <math.h>
// v: n*3 verts (x px, y px, z towards viewer), uv n*2, idx 3*nt, tex th*tw*4 u8 (alpha cut), out w*h*4 float rgb a, zb w*h
void rast(const float*v,const float*uv,const int*ix,int nt,const unsigned char*tex,int tw,int th,float*out,float*zb,int w,int h,float cut,float thin){
 for(int t=0;t<nt;t++){const int*q=ix+3*t;const float*a=v+3*q[0],*b=v+3*q[1],*c=v+3*q[2];
  float x0=fminf(a[0],fminf(b[0],c[0])),x1=fmaxf(a[0],fmaxf(b[0],c[0])),y0=fminf(a[1],fminf(b[1],c[1])),y1=fmaxf(a[1],fmaxf(b[1],c[1]));if(x1<0||y1<0||x0>=w||y0>=h)continue;
  float d=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1]);int X0=(int)fmaxf(0,floorf(x0)),X1=(int)fminf(w-1,floorf(x1)),Y0=(int)fmaxf(0,floorf(y0)),Y1=(int)fminf(h-1,floorf(y1));int hit=0;
  if(fabsf(d)>1e-9f)for(int y=Y0;y<=Y1;y++)for(int x=X0;x<=X1;x++){float X=x+.5f,Y=y+.5f,u=((b[1]-c[1])*(X-c[0])+(c[0]-b[0])*(Y-c[1]))/d,g=((c[1]-a[1])*(X-c[0])+(a[0]-c[0])*(Y-c[1]))/d,s=1-u-g;if(u<-1e-4f||g<-1e-4f||s<-1e-4f)continue;
   float z=u*a[2]+g*b[2]+s*c[2];int o=y*w+x;hit=1;if(z<=zb[o])continue;float U=u*uv[2*q[0]]+g*uv[2*q[1]]+s*uv[2*q[2]],V=u*uv[2*q[0]+1]+g*uv[2*q[1]+1]+s*uv[2*q[2]+1];U-=floorf(U);V-=floorf(V);const unsigned char*p=tex+4*(((int)(V*th)%th)*tw+(int)(U*tw)%tw);if(p[3]<cut*255)continue;zb[o]=z;out[4*o]=p[0];out[4*o+1]=p[1];out[4*o+2]=p[2];out[4*o+3]=1;}
  if(!hit&&thin>0){int x=(int)((a[0]+b[0]+c[0])/3),y=(int)((a[1]+b[1]+c[1])/3);if(x<0||y<0||x>=w||y>=h)continue;int o=y*w+x;float z=(a[2]+b[2]+c[2])/3;if(z<=zb[o])continue;float U=uv[2*q[0]],V=uv[2*q[0]+1];U-=floorf(U);V-=floorf(V);const unsigned char*p=tex+4*(((int)(V*th)%th)*tw+(int)(U*tw)%tw);zb[o]=z;out[4*o]=p[0];out[4*o+1]=p[1];out[4*o+2]=p[2];if(out[4*o+3]<thin)out[4*o+3]=thin;}
 }}

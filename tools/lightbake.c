// gcc -O3 -march=native -ffast-math -shared -fPIC -o /tmp/lightbake.so lightbake.c -lm
#include <math.h>
#include <stdlib.h>
#include <string.h>
// highest point of every triangle over each .5 m cell (n x n grid, origin -100-pad)
void rast(const float*p,int nt,float*g,int n,float ox,float oz,float cs,int lo){
 for(int t=0;t<nt;t++,p+=9){float ax=(p[0]-ox)/cs,az=(p[2]-oz)/cs,bx=(p[3]-ox)/cs,bz=(p[5]-oz)/cs,cx=(p[6]-ox)/cs,cz=(p[8]-oz)/cs;
  float mx=fmaxf(ax,fmaxf(bx,cx)),nx=fminf(ax,fminf(bx,cx)),mz=fmaxf(az,fmaxf(bz,cz)),nz=fminf(az,fminf(bz,cz));if(mx<0||mz<0||nx>n||nz>n)continue;
  float d=(bz-cz)*(ax-cx)+(cx-bx)*(az-cz);
  { // edges first, so walls seen from above count
   const float*q=p;for(int e=0;e<3;e++){const float*a=q+3*e,*b=q+3*((e+1)%3);float l=hypotf(b[0]-a[0],b[2]-a[2])/cs;int k=(int)(l*1.5f)+1;for(int i=0;i<=k;i++){float f=(float)i/k;int x=(int)floorf((a[0]+(b[0]-a[0])*f-ox)/cs),z=(int)floorf((a[2]+(b[2]-a[2])*f-oz)/cs);if(x<0||z<0||x>=n||z>=n)continue;float y=a[1]+(b[1]-a[1])*f;if(!lo&&y>g[z*n+x])g[z*n+x]=y;}}}
  if(fabsf(d)<.3f)continue;
  int x0=(int)fmaxf(0,floorf(nx-.5f)),x1=(int)fminf(n-1,ceilf(mx)),z0=(int)fmaxf(0,floorf(nz-.5f)),z1=(int)fminf(n-1,ceilf(mz));
  for(int z=z0;z<=z1;z++)for(int x=x0;x<=x1;x++){float X=x+.5f,Z=z+.5f,u=((bz-cz)*(X-cx)+(cx-bx)*(Z-cz))/d,v=((cz-az)*(X-cx)+(ax-cx)*(Z-cz))/d,w=1-u-v;if(u<0||v<0||w<0)continue;float y=u*p[1]+v*p[4]+w*p[7];if(y>g[z*n+x])g[z*n+x]=y;}}}
// top,gnd: n x n at cs; out: m x m x 3 at 1 m, starting pad cells in
void sky(const float*top,const float*gnd,int n,float cs,int pad,int m,float*out){
 static float dx[24],dz[24];const int D=20;for(int i=0;i<D;i++){dx[i]=cosf(i*6.2831853f/D+.1f);dz[i]=sinf(i*6.2831853f/D+.1f);}
 int st=(int)(1.f/cs+.5f);const float H[3]={.35f,4.f,9.f};
 for(int j=0;j<m;j++)for(int i=0;i<m;i++){float X=pad+(i+.5f)*st,Z=pad+(j+.5f)*st;int c=(int)Z*n+(int)X;float g=gnd[c],t=top[c];int in=t-g>.6f;float s[3]={0,0,0},h[3];
  for(int k=0;k<3;k++){h[k]=g+H[k];if(in&&h[k]<t+.4f)h[k]=t+.4f;}
  for(int a=0;a<D;a++){float q[3]={0,0,0};for(float r=1.f;r<62.f;r*=1.13f,r+=.25f){int x=(int)(X+dx[a]*r/cs),z=(int)(Z+dz[a]*r/cs);if(x<0||z<0||x>=n||z>=n)break;float y=top[z*n+x];for(int k=0;k<3;k++){float e=(y-h[k])/r;if(e>q[k])q[k]=e;}}
   for(int k=0;k<3;k++)s[k]+=1.f/(1.f+q[k]*q[k]);}
  float*o=out+(j*m+i)*3;for(int k=0;k<3;k++)o[k]=s[k]/D;if(in&&t-g>1.9f)o[0]=.42f*o[0];}}

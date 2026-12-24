/* bộ tô tam giác phẳng có z-buffer cho art/vfx/preview.py (chỉ để xem trước) */
#include <math.h>
static void one(const float*a,const float*b,const float*c,const float*col,float al,int W,int H,float f,float*zb,float*im){
  float x[3],y[3],iz[3];const float*p[3]={a,b,c};
  for(int i=0;i<3;i++){iz[i]=1.f/p[i][2];x[i]=W*.5f+p[i][0]*iz[i]*f;y[i]=H*.5f-p[i][1]*iz[i]*f;}
  float A=(x[1]-x[0])*(y[2]-y[0])-(x[2]-x[0])*(y[1]-y[0]);if(A>=-1e-6f)return; /* mặt sau bị bỏ như Roblox */
  int x0=(int)floorf(fminf(x[0],fminf(x[1],x[2]))),x1=(int)ceilf(fmaxf(x[0],fmaxf(x[1],x[2])));
  int y0=(int)floorf(fminf(y[0],fminf(y[1],y[2]))),y1=(int)ceilf(fmaxf(y[0],fmaxf(y[1],y[2])));
  if(x0<0)x0=0;if(y0<0)y0=0;if(x1>W)x1=W;if(y1>H)y1=H;
  for(int j=y0;j<y1;j++)for(int i=x0;i<x1;i++){
    float X=i+.5f,Y=j+.5f;
    float w0=((x[1]-X)*(y[2]-Y)-(x[2]-X)*(y[1]-Y))/A,w1=((x[2]-X)*(y[0]-Y)-(x[0]-X)*(y[2]-Y))/A,w2=1-w0-w1;
    if(w0<0||w1<0||w2<0)continue;
    float z=w0*iz[0]+w1*iz[1]+w2*iz[2];int k=j*W+i;if(z<=zb[k])continue;
    if(al>.995f){zb[k]=z;im[k*3]=col[0];im[k*3+1]=col[1];im[k*3+2]=col[2];}
    else for(int c3=0;c3<3;c3++)im[k*3+c3]+=(col[c3]-im[k*3+c3])*al;
  }}
void raster(int n,const float*t,const float*c,const float*al,int W,int H,float f,float*zb,float*im){
  const float N=.4f;
  for(int i=0;i<n;i++){const float*v=t+i*9;float o[4][3];int m=0;
    for(int k=0;k<3;k++){const float*a=v+k*3,*b=v+((k+1)%3)*3;
      if(a[2]>N){o[m][0]=a[0];o[m][1]=a[1];o[m][2]=a[2];m++;}
      if((a[2]>N)!=(b[2]>N)){float q=(N-a[2])/(b[2]-a[2]);for(int d=0;d<3;d++)o[m][d]=a[d]+(b[d]-a[d])*q;m++;}}
    if(m>=3)one(o[0],o[1],o[2],c+i*3,al[i],W,H,f,zb,im);
    if(m==4)one(o[0],o[2],o[3],c+i*3,al[i],W,H,f,zb,im);}}

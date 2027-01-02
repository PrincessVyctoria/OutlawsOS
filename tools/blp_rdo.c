// Makes DXT1/DXT5 pictures (.blp) zip smaller: where an earlier block's bytes look as good here, they are used again, so the
// zip finds repeats. Same size, same format, nothing is removed. Called by tools/shrink_blp.py.
#include <stdint.h>
#include <string.h>
#include <stdlib.h>
typedef uint8_t u8; typedef uint32_t u32;
static void colors(const u8*b,int four,int c[4][4]){
  int a=b[0]|b[1]<<8,d=b[2]|b[3]<<8; int v[2]={a,d};
  for(int i=0;i<2;i++){int r=v[i]>>11,g=v[i]>>5&63,l=v[i]&31;c[i][0]=r<<3|r>>2;c[i][1]=g<<2|g>>4;c[i][2]=l<<3|l>>2;c[i][3]=255;}
  if(four||a>d)for(int k=0;k<3;k++){c[2][k]=(2*c[0][k]+c[1][k])/3;c[3][k]=(c[0][k]+2*c[1][k])/3;}
  else for(int k=0;k<3;k++){c[2][k]=(c[0][k]+c[1][k])/2;c[3][k]=0;}
  c[2][3]=255;c[3][3]=(four||a>d)?255:0;
}
static void alphas(const u8*b,int a[8]){a[0]=b[0];a[1]=b[1];
  if(a[0]>a[1])for(int i=1;i<7;i++)a[i+1]=((7-i)*a[0]+i*a[1])/7;
  else{for(int i=1;i<5;i++)a[i+1]=((5-i)*a[0]+i*a[1])/5;a[6]=0;a[7]=255;}}
static void deca(const u8*b,int o[16]){int a[8];alphas(b,a);uint64_t s=0;for(int i=0;i<6;i++)s|=(uint64_t)b[2+i]<<(8*i);for(int i=0;i<16;i++)o[i]=a[s>>(3*i)&7];}
static void decc(const u8*b,int four,int o[16][4]){int c[4][4];colors(b,four,c);u32 s=b[4]|b[5]<<8|b[6]<<16|(u32)b[7]<<24;for(int i=0;i<16;i++)memcpy(o[i],c[s>>(2*i)&3],16);}
static double errc(int r[16][4],const double*w,const u8*b,int four,double best){int t[16][4];decc(b,four,t);double e=0;
  for(int i=0;i<16;i++){if(t[i][3]!=r[i][3])return 1e18;int x=t[i][0]-r[i][0],y=t[i][1]-r[i][1],z=t[i][2]-r[i][2];
    // the eye sees a change of tint more than one of light
    int l=(2*x+5*y+z)/8;double q=(x*x+y*y+z*z)/3.0+0.5*((x-l)*(x-l)+(z-l)*(z-l));e+=w[i]*q;if(e>best)return 1e18;}return e;}
static double erra(const int*r,const u8*b,double best){int t[16];deca(b,t);double e=0;for(int i=0;i<16;i++){int d=t[i]-r[i];if((r[i]==0)!=(t[i]==0)&&(r[i]>3||t[i]>3))return 1e18;if(r[i]==255&&t[i]<250)return 1e18;e+=d*d;if(e>best)return 1e18;}return e;}
// data: the blocks; w,h in texels; dxt5; lam: how much error a saved bit is worth; cap: the most mean error a block may get
void rdo(u8*d,int w,int h,int dxt5,double lam,double cap,int win){
  int bw=(w+3)/4,bh=(h+3)/4,n=bw*bh,st=dxt5?16:8; 
  int *al=malloc(sizeof(int)*(size_t)n*16); u8*src=malloc((size_t)n*st); memcpy(src,d,(size_t)n*st);
  for(int i=0;i<n;i++){ if(dxt5)deca(src+i*st,al+i*16); else for(int k=0;k<16;k++)al[i*16+k]=255; }
  int W=bw*4,H=bh*4;
  #define AT(x,y) al[((y)/4*bw+(x)/4)*16+((y)&3)*4+((x)&3)]
  for(int i=0;i<n;i++){
    int bx=i%bw,by=i/bw; double wt[16]; double any=0;
    for(int k=0;k<16;k++){int x=bx*4+(k&3),y=by*4+(k>>2),m=0;
      for(int yy=y-1;yy<=y+1;yy++)for(int xx=x-1;xx<=x+1;xx++){if(xx<0||yy<0||xx>=W||yy>=H)continue;int v=AT(xx,yy);if(v>m)m=v;}
      wt[k]=m/255.0;any+=wt[k];}
    if(dxt5){ u8*b=d+i*st; const u8*o=src+i*st; const int*r=al+i*16;
      // a soft edge or glow shows a step far sooner than a hard one
      int big=0;for(int k=0;k<16;k++){if(k&3){int q=abs(r[k]-r[k-1]);if(q>big)big=q;}if(k>3){int q=abs(r[k]-r[k-4]);if(q>big)big=q;}}
      double fa=big==0?0.05:big<16?0.05:big<40?0.12:big<90?0.4:1.0, all=lam, most=cap; 
      double lam=all*fa, cap=most*fa; double best=lam*58,e; u8 bb[8]; memcpy(bb,o,8);
      int lo=i-win<0?0:i-win;
      for(int j=i-1;j>=lo;j--){const u8*p=d+j*st; double c=lam*(j==i-1?10:20); if(c>=best)continue; e=erra(r,p,best-c); if(e+c<best&&e<=cap*8){best=e+c;memcpy(bb,p,8);if(e==0&&j>i-4)break;}}
      // the ends of one block with the pattern of another
      for(int j=i-1;j>=lo&&best>lam*40;j--){u8 t[8];memcpy(t,o,2);memcpy(t+2,d+j*st+2,6);double c=lam*38;if(c>=best)break;e=erra(r,t,best-c);if(e+c<best&&e<=cap*8){best=e+c;memcpy(bb,t,8);}}
      memcpy(b,bb,8);}
    { int off=dxt5?8:0; u8*b=d+i*st+off; const u8*o=src+i*st+off; int four=dxt5;
      if(any<=0.01){ if(i>0)memcpy(b,d+(i-1)*st+off,8); else memset(b,0,8); if(!dxt5)memcpy(b,o,8); continue; }
      int r[16][4];decc(o,four,r);
      double m[3]={0},v=0;for(int k=0;k<16;k++)for(int c=0;c<3;c++)m[c]+=r[k][c]/16.0;for(int k=0;k<16;k++)for(int c=0;c<3;c++){double q=r[k][c]-m[c];v+=q*q;}v/=48;
      // smooth blocks (skies, soft light) show a step sooner than busy ones
      double f=v<4?0.12:v<25?0.35:v<100?0.7:1.0+(v>600?0.6:0); double L=lam*f,C=cap*f*16;
      double best=L*60,e;u8 bb[8];memcpy(bb,o,8);int lo=i-win<0?0:i-win;
      for(int j=i-1;j>=lo;j--){const u8*p=d+j*st+off;double c=L*(j==i-1?10:20);if(c>=best)continue;e=errc(r,wt,p,four,best-c);if(e+c<best&&e<=C){best=e+c;memcpy(bb,p,8);}}
      for(int j=i-1;j>=lo&&best>L*42;j--){const u8*p=d+j*st+off;u8 t[8];double c=L*40;if(c>=best)break;
        memcpy(t,o,4);memcpy(t+4,p+4,4);e=errc(r,wt,t,four,best-c);if(e+c<best&&e<=C){best=e+c;memcpy(bb,t,8);}
        c=L*42;memcpy(t,p,4);memcpy(t+4,o+4,4);if(c<best&&(four||((t[0]|t[1]<<8)>(t[2]|t[3]<<8))==((o[0]|o[1]<<8)>(o[2]|o[3]<<8)))){e=errc(r,wt,t,four,best-c);if(e+c<best&&e<=C){best=e+c;memcpy(bb,t,8);}}}
      memcpy(b,bb,8);}
  }
  free(al);free(src);
}

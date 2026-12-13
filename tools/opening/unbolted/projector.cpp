// HOUSE GRAYCROW / The Unbolted Door. Twelve locked engravings, photographed at 30 fps.
// Render with no arguments for a complete take, or list seconds on the command line to proof.
#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <algorithm>
#include <vector>
#include <fstream>
#include <random>
using namespace std;
constexpr int W=1280,H=720,T=80,D=560,N=12,SECONDS=94;
struct RGB { unsigned char r,g,b; };
static_assert(sizeof(RGB)==3,"rgb24");
RGB plates[N][D][W], out[H][W];
using Bytes=vector<unsigned char>;
struct Splinter{float x,y,v,life,seed,s;};
struct Phrase{
 float a,b,entrance,release;
 int x,y,w,h,r,g,blue,style,ash;
 Bytes ink,soft,air;
 vector<Splinter> copper;
};
vector<Phrase> script;
mt19937 dice(44821);
float random01(){return (dice()%1000000)*1e-6f;}
float sq(float x){return x*x;}
float unit(float x){return min(1.f,max(0.f,x));}
float cubic(float x){x=unit(x);return x*x*(3.f-2.f*x);}
float ease(float a,float b,float x){return cubic((x-a)/(b-a));}
float kernel(float x,float y,float cx,float cy,float rx,float ry){
 float k=sq((x-cx)/rx)+sq((y-cy)/ry);return 1.f/(1.f+k*(1.42f+.94f*k));
}
unsigned char lum(float x){return (unsigned char)min(255.f,max(0.f,x+.5f));}
inline void add(int x,int y,float v,float g,float b){
 if((unsigned)x>=W||(unsigned)(y-T)>=D)return;
 auto& c=out[y][x];c.r=lum(c.r+v);c.g=lum(c.g+v*g);c.b=lum(c.b+v*b);
}
void spot(float x,float y,float r,float v,float g,float b){
 if(v<.56f)return;
 int R=ceilf(r*2.56f);
 for(int j=int(y)-R;j<=int(y)+R;j++)for(int i=int(x)-R;i<=int(x)+R;i++){
  float k=(sq(i-x)+sq(j-y))/(r*r);
  add(i,j,v/(1.f+2.3f*k+1.6f*k*k),g,b);
 }
}
struct Seed{float x,y,dx,dy,size,energy,p;};
vector<Seed> dust,rain;
float tooth[D][W],fiber[D][W],wave[D][W],shade[D][W],bloom[D][W],pin[D][W],shaft[D][W];
float frost[D][W],air[D][W],droplet[D][W],needle[D][W];
void prepare(){
 for(int n=0;n<N;n++){
  char path[52];snprintf(path,sizeof(path),"plate%d.rgb",n);
  if(!ifstream(path,ios::binary).read((char*)plates[n],sizeof(plates[n])))exit(2);
 }
 ifstream index("titles"),raw("lettering.bin",ios::binary);
 Phrase p;
 while(index>>p.a>>p.b>>p.entrance>>p.release>>p.x>>p.y>>p.w>>p.h>>p.r>>p.g>>p.blue>>p.style>>p.ash){
  if(p.x<0||p.y<T||p.x+p.w>W||p.y+p.h>T+D)exit(3);
  for(auto buf:{&p.ink,&p.soft,&p.air}){
    buf->resize(p.w*p.h);
    if(!raw.read((char*)buf->data(),buf->size()))exit(4);
  }
  script.push_back(p);
 }
 if(script.empty()||raw.peek()!=EOF)exit(5);
 for(int j=0;j<D;j++)for(int i=0;i<W;i++){
   float grain=random01()-.5f;
   tooth[j][i]=grain;
   float a=.5f*sinf(.019f*i+.012f*j)+.26f*sinf(.035f*i-.024f*j)+.16f*cosf(.064f*j+.051f*i);
   float b=.48f*cosf(.111f*j-.063f*i)+.29f*sinf(.165f*i+.115f*j)+.23f*sinf(.060f*i-.308f*j);
   fiber[j][i]=.39f*a+.29f*b+.21f*sinf(.43f*i+.29f*j)+.40f*grain;
   wave[j][i]=a+.16f*b+.24f*grain;
   frost[j][i]=.58f*a+.16f*b+.26f*cosf(.057f*i+.032f*j)+.1f*grain;
   shade[j][i]=1.f-.135f*sq((i-758)/770.f)-.137f*sq((j-271)/292.f);
   bloom[j][i]=kernel(i,j,865,373,190,198);
   pin[j][i]=kernel(i,j,866,362,47,78);
   shaft[j][i]=kernel(i,j,858-.49f*j,39,172,410);
   droplet[j][i]=kernel(i,j,866,222,9,20);
   needle[j][i]=kernel(i,j,1093,377,94,144);
   air[j][i]=kernel(i,j,986,469,86,98);
 }
 for(int i=0;i<297;i++)dust.push_back({random01()*1410,random01()*700,random01()*32-14,random01()*16+4,.31f+1.28f*sq(random01()),random01(),random01()*6.28f});
 for(int i=0;i<680;i++)rain.push_back({random01()*1500,random01()*720,random01()*.13f+.139f,285.f+random01()*727.f,.2f+random01(),random01(),random01()*6.28f});
 // No audio-dependent RNG or frame history. Exact same emulsion in both languages.
 for(auto &q:script)if(q.ash){
  for(int j=0;j<q.h;j++)for(int i=0;i<q.w;i++){
   if(q.ink[j*q.w+i]<160||random01()>.033f)continue;
   q.copper.push_back({(float)i,(float)j,random01(),random01(),random01(),random01()});
  }
 }
}
void lettering(float t){
 for(auto& q:script){
  if(t<q.a||t>q.b+(q.ash?.55f:0))continue;
  float rise=unit((t-q.a)/q.entrance);
  float fall=unit(1+(t-q.b)/q.release);
  bool mast=q.style==2;
  bool flat=(rise>=1&&fall<=0);
  float sweep=mast?.61f:.43f;
  float tail=q.ash?.48f:.29f;
  float daylight=q.style==4?.82f:1.f;
  if(t<q.b)for(int j=0;j<q.h;j++){
   int y=q.y+j,iy=y-T;
   float vertical=(float)j/q.h-.5f;
   for(int i=0;i<q.w;i++){
    int idx=j*q.w+i;
    int iv=q.ink[idx],bv=q.soft[idx],fv=q.air[idx];
    if(!(iv|bv|fv))continue;
    int x=q.x+i;
    auto& c=out[y][x];
    float grain=tooth[iy][x],stock=fiber[iy][x];
    float ink=iv/255.f,compact=bv/255.f,haze=fv/255.f;
    float coverage=ink,shine=0,filter=0;
    if(!flat){
     float u=float(i)/q.w;
     float bend=.115f*vertical+.15f*frost[iy][x]+.093f*stock;
     // The light finds the spine of each letter through an emulsion. Hairlines settle last.
     float r=unit((rise-(sweep*(.086f+u*.81f+bend)))/(1-sweep));
     float f=unit((fall-tail*(.085f+.83f*u-bend))/(1-tail));
     if(rise>=1)r=1;
     if(fall<=0)f=0;
     float lay=cubic(r),lost=cubic(f);
     float edge=unit(ink-compact+.16f);
     float expose=ease(-.03f,.91f,r+.13f*(compact-.38f)+.085f*stock);
     float lift=ease(.02f,.96f,f+.15f*(.31f-compact)+.10f*stock);
     float body=expose*(1-lift);
     float crisp=cubic(r*1.36f-.19f)*(1-cubic(f*1.43f-.06f));
     coverage=body*(ink*crisp+compact*(1-crisp)*.79f);
     // A short amber ridge runs through the relief, leaving unlit matte paper behind.
     float kiss=lay*(1-lay)*4.f*(1-lost);
     float ebb=lost*(1-lost)*4.f;
     shine=(kiss*(.083f+.21f*edge)+.08f*ebb)*ink;
     filter=haze*(kiss*(mast?.53f:.28f)+ebb*.135f)+compact*.15f*kiss;
    }
    float tint=1.f+.046f*grain+.042f*stock;
    float a=coverage*tint;
    float halo=(filter+shine)*128.f;
    float gap=1.f-unit(coverage*1.27f);
    c.r=lum(c.r*gap+q.r*a+halo);
    c.g=lum(c.g*gap+q.g*a+halo*.76f);
    c.b=lum(c.b*gap+q.blue*a+halo*.51f/daylight);
   }
  }
  // Little detached fragments start on actual printed strokes and follow the updraft.
  if(q.ash&&fall>0){
   for(auto&m:q.copper){
    float d=t-q.b+q.release*(.81f-.42f*m.x/q.w-.23f*m.life);
    if(d<0||d>.92f)continue;
    float a=ease(.00f,.13f,d)*ease(.79f,.09f,d)*(.25f+.75f*m.s);
    float x=q.x+m.x+d*(m.v*20+7)+d*d*(12.f+8*sinf(8*m.seed+5*d));
    float y=q.y+m.y-d*(5+23*m.life)-d*d*(12+18*m.seed);
    spot(x,y,.37f+m.s*.38f,106.f*a,.805f,.567f);
   }
  }
 }
}
// Time at which each exposure opens and shuts. The direction follows the causative light.
struct Cut {int n;float a,b,c,d;};
const Cut cuts[]={
 {0,0,2.54,8.47,9.73},{1,9.00,10.64,18.93,21.55},
 {9,21.49,23.33,24.22,25.60},{3,24.24,25.49,34.00,35.91},
 {4,34.44,36.65,44.38,46.27},{10,44.62,46.31,52.91,54.04},
 {5,54.04,54.68,59.54,60.94},{11,59.87,61.19,64.40,65.82},
 {6,64.87,66.33,70.82,72.38},{7,71.26,73.13,76.61,78.27},
 {8,77.99,79.27,85.71,87.56},{2,86.42,88.03,92.44,94.00}};
struct Print{
 RGB ink;
 unsigned char scatter,local,start,stop;
};
Print etch[N][D][W];
void expose(){
 for(int n=0;n<N;n++)for(int j=0;j<D;j++)for(int i=0;i<W;i++){
  const auto& s=plates[n][j][i];
  auto& e=etch[n][j][i];
  float fade=1,weight=1,act=0,body=0;
  float x=i/1280.f,y=j/560.f;
  float slope=(x-.53f)+.15f*(y-.5f);
  float ink=wave[j][i]*.117f+fiber[j][i]*.104f+.12f*(s.g/255.f-.28f);
  float a=.55f-.45f*slope,b=.5f+.44f*slope;
  float l=shaft[j][i],cold=.0f,red=1.f;
  switch(n){
   case 0:
    act=l;body=kernel(i,j,693,178,227,190);
    a=.24f+.46f*(1-body)+.14f*y;b=.64f-.48f*y;
    break;
   case 1:
    body=kernel(i,j,872,246,190,209);act=l;
    a=.12f+.55f*y+.19f*(1-body);b=.12f+.72f*body+.12f*x;
    cold=.064f;break;
   case 9:
    act=kernel(i,j,908,376,96,127);body=kernel(i,j,696,61,407,258);
    a=.9f-.74f*x;b=.22f+.52f*x;weight=.87f;cold=.074f;break;
   case 3:
    l=kernel(i,j,734,189,269,345);act=l;body=kernel(i,j,787,142,140,125);
    a=.02f+.91f*unit(fabsf((float)i-567.f)*.00189f)+.08f*y;
    b=.26f+.23f*y+.24f*body;
    weight=.976f;red=1.035f;break;
   case 4:
    act=droplet[j][i];
    body=kernel(i,j,848,283,313,134);
    a=.83f-.51f*body-.13f*y;b=.73f-.39f*y-.10f*x;weight=.946f;break;
   case 10:
    body=kernel(i,j,1015,435,159,112);
    act=kernel(i,j,715,61,247,155);
    a=.90f-.49f*x-.27f*y;b=.18f+.65f*body+.17f*x;
    weight=.946f;break;
   case 5:
    act=kernel(i,j,829,127,149,157);body=kernel(i,j,795,327,230,187);
    a=.65f-.49f*act+.16f*y;b=.40f+.32f*body+.10f*x;weight=.923f;break;
   case 11:
    act=needle[j][i];body=kernel(i,j,786,157,257,245);
    a=.77f-.53f*body-.13f*x;b=.31f+.31f*body+.16f*y;red=1.037f;break;
   case 6:
    act=kernel(i,j,968,317,92,104);body=kernel(i,j,745,100,147,237);
    a=.84f-.38f*act-.37f*body-.12f*x;b=.76f-.52f*y+.23f*act;cold=.081f;break;
   case 7:
    act=air[j][i];body=kernel(i,j,895,178,143,306);
    a=.85f-.45f*act-.25f*x-.17f*y;
    b=.15f+.68f*act+.18f*body;weight=.952f;cold=.054f;break;
   case 8:
    act=kernel(i,j,878,19,178,261);body=kernel(i,j,1042,401,163,161);
    a=.16f+.74f*fabsf(x-.54f)+.18f*y;
    b=.26f+.35f*y+.23f*body;cold=.024f;break;
   case 2:
    // The paper is unexposed above the ring, matching the other three spreads.
    act=pin[j][i];body=bloom[j][i];
    a=.8f-.59f*body-.19f*act;b=.14f+.68f*body+.13f*act;
    fade=.07f+.93f*ease(13,55,j)*ease(23,228,i)*ease(1276,1140,i);
    red=1.046f;weight=.946f;break;
  }
  float neg=1-(n==9?.57f:n==10?.42f:.36f)*ease(637,326,i);
  float k=fade*neg*weight*shade[j][i]*(1.086f+.042f*fiber[j][i]);
  e.ink={lum((s.r-6.f)*k*(red-cold)),lum((s.g-5.f)*k),lum((s.b-5.f)*k*(1+cold*1.74f))};
  e.scatter=lum(255*act);e.local=lum(255*body);
  e.start=lum(255*(a-ink));e.stop=lum(255*(b+ink));
 }
}
struct Light{
 int n;
 float enter,leave,bias,q,r,pool,tint,staticgain;
 float alpha;
 float inlut[256],outlut[256];
 bool plain;
};
float pulse(float t,float start,float len){return ease(start,start+.047f,t)*ease(start+len,start+.056f,t);}
Light lights(Cut c,float t,float fx){
 Light e{};
 e.n=c.n;e.enter=unit((t-c.a)/(c.b-c.a));e.leave=unit((t-c.c)/(c.d-c.c));
 e.alpha=cubic(e.enter)*cubic(1-e.leave);e.plain=e.enter>=1&&e.leave<=0;
 e.staticgain=1;
 float second=sin(t*1.31f);
 switch(c.n){
  case 0:e.q=.11f+.07f*second;e.r=.10f+.048f*cos(t*.65f);e.pool=6.f;break;
  case 1:e.q=.18f+.052f*second;e.r=.045f+.054f*second;e.pool=6.f;e.tint=.52f;break;
  case 9:e.q=.18f+.08f*fx;e.r=.09f+.21f*pulse(t,22.31f,.82f);e.pool=9.f+2*fx;e.tint=1;break;
  case 3:e.q=.086f+.042f*fx;e.r=.013f+.044f*second;e.pool=3.f;e.tint=.72f;break;
  case 4:e.q=.13f+.29f*pulse(t,41.9f,1.33f)+fx*.12f;e.r=.07f+.071f*fx;
   e.pool=12.f+19.f*pulse(t,42.f,1.02f);e.tint=1;break;
  case 10:e.q=.06f+.05f*second;e.r=.04f+.14f*ease(46.2f,50.3f,t)+fx*.04f;e.pool=4.f;break;
  case 5:e.q=.24f*pulse(t,54.07f,.47f)+.29f*pulse(t,54.59f,.58f);
   e.r=.06f+.07f*ease(54,57,t);e.pool=3.f;e.tint=.81f;break;
  case 11:e.q=.11f+.13f*fx;e.r=.052f+.07f*fx;e.pool=22+9*fx;e.tint=1;break;
  case 6:e.q=.15f+.19f*ease(66.7f,69.16f,t);e.r=.089f+.051f*second;
   e.pool=2.f+4.f*ease(66.f,68.8f,t);e.tint=.93f;break;
  case 7:e.q=.12f+.15f*fx;e.r=.10f+.07f*second;e.pool=21+12*fx;e.tint=1;break;
  case 8:e.q=.14f+.064f*cos(t*1.53f);e.r=.12f+.046f*second;e.pool=7.f;break;
  case 2:{
   float fire=ease(87.09f,87.49f,t);
   float flare=pulse(t,87.25f,1.28f);
   e.q=-(1-fire)*1.57f+.20f*fire*fx;e.r=-(1-fire)*.54f+(.11f+.095f*fx+.33f*flare)*fire;
   e.pool=fire*(18+11*fx+35*flare);e.tint=1;
   e.staticgain=.42f+.58f*fire;break;
   }
 }
 for(int i=0;i<256;i++){
  float ext=(c.n==3?.70f:c.n==8?.59f:c.n==2?.54f:c.n==5?.38f:.46f);
  float retreat=c.n==1||c.n==2?.56f:.39f;
  e.inlut[i]=cubic((e.enter-ext*(i/255.f))/(1-ext));
  e.outlut[i]=1-cubic((e.leave-retreat*(i/255.f))/(1-retreat));
 }
 return e;
}
struct Exposure{float r,g,b;};
inline Exposure impression(const Light& l, const Print& p){
 float matte=l.plain?1.f:l.inlut[p.start]*l.outlut[p.stop];
 float m=p.scatter/255.f;
 float influence=max(.0f,l.staticgain+l.q*m+l.r*(p.local/255.f));
 float v=l.pool*m;
 return {matte*(influence*p.ink.r+v),matte*(influence*p.ink.g+v*(1-.342f*l.tint)),matte*(influence*p.ink.b+v*(1.09f-.754f*l.tint))};
}
template<int count>void photograph(const Light *beam,int frame){
 for(int j=0;j<D;j++){
  auto *dst=out[j+T];
  auto *stock=tooth[(j+frame*7)%D];
  auto *p=etch[beam[0].n][j];auto* q=etch[beam[1].n][j];
  for(int i=0;i<W;i++){
   auto a=impression(beam[0],p[i]);
   if(count==2){
    const auto b=impression(beam[1],q[i]);
    // The second plate displaces the first in the whites. The shared shadows close last.
    float hi=beam[1].inlut[q[i].start];
    float f=1-hi*.73f;
    a.r=f*a.r+b.r;a.g=f*a.g+b.g;a.b=f*a.b+b.b;
   }
   float bg=4.66f+fiber[j][i]*1.62f+.39f*wave[j][i]+stock[(i+frame*19)%W]*1.72f;
   dst[i]={lum(a.r+bg),lum(a.g+bg-.54f),lum(a.b+bg+.59f)};
  }
 }
}

// Rain streaks integrate the shutter time along a gravity path. Keep the interior and faces dry.
void showers(int n,float t,float level){
 for(auto&m:rain){
  float y=fmodf(m.y+m.dy*t,720.f)-20.f;
  if(y<80||y>=637)continue;
  float x=fmodf(m.x+50000.f-t*m.dy*m.dx+5*cosf(.71f*t+m.p),1500.f)-103;
  if(x<0||x>=W)continue;
  float region=0;
  if(n==3)region=ease(1078,1130,x-.17f*(y-262))*ease(538,434,y)+ease(489,525,x)*ease(599,575,x)*ease(258,197,y);
  if(n==9)region=ease(197,599,x)*.62f;
  if(n==10)region=ease(826,871,x)*ease(925,900,x)*ease(509,448,y)*ease(195,248,y);
  float a=level*region*m.energy*ease(80,134,y)*ease(629,591,y);
  if(a<.095f)continue;
  int size=int(m.dy*.018f)+1;
  for(int i=0;i<size;i++){
   float v=(1-sq(i*2.f/size-1))*(.27f+.73f*m.size)*a*57;
   float u=x-i*m.dx;
   int ix=int(u);
   add(ix,int(y)+i,v*(1-u+ix),.96f,.89f);
   add(ix+1,int(y)+i,v*(u-ix),.96f,.89f);
  }
 }
}
void action(const Light& l,float t,float fx){
 int n=l.n;float opacity=l.alpha;
 if(n==3||n==9||n==10)showers(n,t,opacity);
 if(n==2||n==7||n==11){
  float intensity=opacity*(n==2?ease(87.07f,87.46f,t):1);
  float x=n==2?865:n==7?986:1093;
  float y=n==2?442:n==7?549:454;
  float scale=n==2?1.f:n==7?.48f:.82f;
  float drift=1.95f*fx+.87f*cosf(13*t);
  spot(x+drift*scale,y+3*fx,scale*15,(39+15*fx)*intensity,.72f,.34f);
  for(int k=0;k<14;k++){
   float w=k/14.f;
   spot(x+drift*scale*w*w*2,y-(20+6*fx)*scale*w,scale*(3.51f-2.93f*w),intensity*31,.78f,.49f);
  }
 }
 if(n==4){
  float phase=ease(39.5f,42.69f,t);
  spot(864+2*phase,303+7*phase,1.5f,opacity*phase*(57+33*fx),.74f,.41f);
  spot(867,313,5.3f,opacity*34*pulse(t,42.16f,1.44f),.63f,.34f);
 }
 // Drifting backlit vapour occludes only the tunnel, never the rose or the foreground grille.
 if(n==6||n==7||n==9){
  float cx=n==6?646:n==7?585:684;
  float cy=n==6?442:n==7?544:373;
  float offset=t*13.3f;
  int k=int(offset);float frac=offset-k;
  for(int j=int(cy)-86;j<=min(639,(int)cy+86);j++){
   for(int i=305;i<=893;i++){
    auto *noise=frost[j-T];
    float air=noise[(i+2560-k)%W]*(1-frac)+noise[(i+2559-k)%W]*frac;
    float fog=(.95f+air)*kernel(i,j,cx,cy-12*cosf(.44f*t),179,49)*ease(890,801,i)*opacity;
    add(i,j,fog*(n==6?9.f:5.f),.966f,.902f);
   }
  }
 }
 if(n==9||n==3)return;
 for(auto&m:dust){
  float z=m.size;
  float x=fmodf(2760.f+m.x+t*(m.dx-7)*.65f+z*10*sinf(.91f*t+m.p),1410.f)-44;
  float y=fmodf(2800.f+m.y+((n==2||n==11)?-1:1)*m.dy*t+6*z*sinf(.92f*t+m.p),700.f);
  if(y<80||y>=640)continue;
  float light=(n==2?kernel(x,y,859,395,208,231):n==11?kernel(x,y,1060,375,141,267):
    n==7?kernel(x,y,933,410,191,191):kernel(x,y,880-.31f*y,166,193,334));
  float a=opacity*ease(81,157,y)*ease(638,559,y);
  float v=(8+89*light)*(.60f+.40f*cosf(t*2.03f+m.p))*m.energy*a;
  if(n==4||n==5||n==10)v*=.47f;
  if(n==2)v*=ease(86.77f,87.61f,t);
  spot(x,y,z,v,.87f,.64f);
 }
 if(n==2&&t>87.08f)for(int j=0;j<32;j++){
  auto&m=dust[j];
  float s=t-87.13f-m.energy*.84f;
  if(s<0||s>2.8f)continue;
  float x=865+cosf(m.p)*s*(53+1.83f*m.dx)+sinf(s*4+m.p)*s*9;
  float y=439-s*(32+3.6f*m.dy)-s*s*19;
  spot(x,y,m.size,130*ease(2.8f,.12f,s)*opacity,.64f,.23f);
 }
}
void render(int f){
 float t=f/30.f;
 float fx=.32f*sin(t*5.24f)+.31f*sin(t*9.34f)+.23f*cos(t*16.17f)+.14f*sin(t*30.9f);
 Light beam[2]{};int n=0;
 for(auto&cut:cuts)if(t>=cut.a&&t<cut.d){
  if(n>1)exit(6);
  beam[n++]=lights(cut,t,fx);
 }
 if(n==2)photograph<2>(beam,f);
 else if(n==1)photograph<1>(beam,f);
 else for(int y=T;y<T+D;y++)for(auto& c:out[y])c=RGB{5,4,5};
 for(int i=0;i<n;i++)action(beam[i],t,fx);
 lettering(t);
 if(fwrite(out,1,sizeof(out),stdout)!=sizeof(out))exit(7);
}
int main(int argc,char**argv){
 prepare();expose();
 if(argc>1){for(int n=1;n<argc;n++)render(lround(atof(argv[n])*30));}
 else for(int f=0;f<SECONDS*30;f++)render(f);
 return 0;
}

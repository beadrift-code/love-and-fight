// Compile the approved offline projector into shared plates and sparse animation tracks.
// No platform codec is required by the game. All times use the original 30 fps clock.
#define main offline_main
#include "projector.cpp"
#undef main
#include <cstring>
#include <zlib.h>
constexpr int FRAMES=SECONDS*30;
constexpr int LX=32,LY=182,LW=576,LH=298;
using Byte=unsigned char;
template<class T> void write_data(ofstream& f,const T& v){
 f.write(reinterpret_cast<const char*>(&v),sizeof v);
 if(!f) exit(12);
}
// Each packet can be decoded in isolation. A zero length reuses the preceding packet.
struct Packets{
 ofstream f;
 Bytes previous,encoded;
 Packets(const string& name):f(name,ios::binary) {}
 void push(const Bytes& pixels){
  if(pixels==previous){write_data(f,0u);return;}
  uLongf count=compressBound(pixels.size());
  encoded.resize(count);
  if(compress2(encoded.data(),&count,pixels.data(),pixels.size(),2)!=Z_OK)exit(13);
  write_data(f,(uint32_t)count);
  f.write((char*)encoded.data(),count);
  previous=pixels;
 }
};
void pack_letters(){
 // The original compositor still draws the flying specks. Static type masks are drawn
 // in the game, so the four scripts do not need four independent video streams.
 Packets specks("specks.bin");
 Bytes raster(LW*LH);
 for(auto &q:script){
  if(q.x<LX||q.y<LY||q.x+q.w>LX+LW||q.y+q.h>LY+LH)exit(21);
  for(auto plane:{&q.ink,&q.soft,&q.air})fill(plane->begin(),plane->end(),0);
 }
 for(int frame=0;frame<FRAMES;frame++){
  for(int j=0;j<LH;j++)memset(out[j+LY]+LX,0,LW*sizeof(RGB));
  lettering(frame/30.f);
  for(int j=0;j<LH;j++)for(int i=0;i<LW;i++){
   raster[j*LW+i]=out[j+LY][i+LX].r;
  }
  specks.push(raster);
 }
}
void pack_scene(){
 static_assert(sizeof(Print)==7);
 ofstream paper("paper.bin",ios::binary);
 for(int y=0;y<D;y++)for(int x=0;x<W;x++){
  RGB p={lum(127.5f+126*fiber[y][x]),lum(127.5f+110*frost[y][x]),lum(127.5f+254*tooth[y][x])};
  write_data(paper,p);
 }
 expose();
 ofstream art("plates.bin",ios::binary);
 for(int n=0;n<N;n++){
  for(auto& row:etch[n])for(const auto& p:row)write_data(art,p.ink);
  for(auto& row:etch[n])for(const auto& p:row)art.write((const char*)&p.scatter,4);
 }
 ofstream cue("beams.bin",ios::binary);
 Packets airtrack("weather.bin");
 Bytes airpixels(D*W);
 for(int f=0;f<FRAMES;f++){
  float t=f/30.f;
  float fx=.32f*sin(t*5.24f)+.31f*sin(t*9.34f)+.23f*cos(t*16.17f)+.14f*sin(t*30.9f);
  memset(&out[T][0],0,sizeof(RGB)*W*D);
  int count=0;
  for(auto cut:cuts)if(t>=cut.a&&t<cut.d){
   ++count;auto b=lights(cut,t,fx);action(b,t,fx);
   float edge=b.n==3?.70f:b.n==8?.59f:b.n==2?.54f:b.n==5?.38f:.46f;
   float retreat=b.n==1||b.n==2?.56f:.39f;
   float params[]={float(b.n),b.enter,b.leave,edge,retreat,b.q,b.r,b.pool/255.f,b.staticgain,b.tint};
   write_data(cue,params);
  }
  if(count==1){float unused[10]={-1.f};write_data(cue,unused);}
  else if(count!=2)exit(14);
  for(int j=0;j<D;j++)for(int i=0;i<W;i++){
   int v=out[j+T][i].r;
   airpixels[j*W+i]=v<3?0:v;
  }
  airtrack.push(airpixels);
 }
}
int main(int argc,char**argv){
 prepare();
 if(argc==2&&string(argv[1])=="scene")pack_scene();
 else pack_letters();
 return 0;
}

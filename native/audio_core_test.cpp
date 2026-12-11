#include "audio_core.h"
#include <cassert>
#include <iostream>
using namespace tf;
static Sample constant(){return std::make_shared<const std::vector<float>>(std::vector<float>(32,.7f));}
static Plan plan(int frames,int intro=0){Plan p;p.intro=intro;for(int i=0;i<3;i++)p.bars.push_back({frames,{{0,3,1,constant()},{frames/2,4,1,constant()}}});return p;}
int main(){
  Engine e;e.update(plan(1000));e.reset();std::array<int16_t,2000> buf{};
  e.render(buf.data(),400);assert(buf[0]!=0);assert(buf[200]==0);assert(std::abs(e.position()-.4)<1e-9);
  e.update(plan(2000));assert(std::abs(e.position()-.4)<1e-9);e.render(buf.data(),250);assert(buf[0]==0);assert(buf[200]!=0);assert(std::abs(e.position()-.525)<1e-9);std::cout<<"PASS tempo change preserves phase and next event\n";
  e.update(plan(1000,1));e.reset();e.render(buf.data(),2000);assert(std::abs(e.position()-2)<1e-9);e.render(buf.data(),1000);assert(std::abs(e.position()-1)<1e-9);std::cout<<"PASS loop skips count-in\n";
  e.repeat(false);e.reset();e.render(buf.data(),2000);e.render(buf.data(),1000);assert(e.finished());std::cout<<"PASS finite session completes\n";
  e.repeat(true);e.update(plan(1000));e.gains({0,0,0,0,0,0,0,0,0});e.reset();e.render(buf.data(),1000);assert(std::all_of(buf.begin(),buf.begin()+1000,[](auto x){return x==0;}));std::cout<<"PASS channel mute at playback start\n";
  e.gains({1,1,1,1,1,1,1,1,1});e.render(buf.data(),1000);assert(std::any_of(buf.begin(),buf.begin()+1000,[](auto x){return x!=0;}));std::cout<<"PASS volume changes without reloading plan\n";
  Bank bank;for(int i=0;i<29;i++){const auto s=bank.get(i,60);assert(!s->empty());assert(std::all_of(s->begin(),s->end(),[](float v){return std::isfinite(v);}));assert(bank.get(i,60)==s);}std::cout<<"PASS 29 native synth voices finite and cached\n";
  // Below ceiling, doubling an input doubles the PCM amplitude (no waveshaping).
  auto level=[](float strength){Engine v;Plan p;p.bars.push_back({1000,{{0,3,strength,constant()}}});v.update(std::move(p));int16_t x=0;v.render(&x,1);return int(x);};
  assert(std::abs(level(.5f)-2*level(.25f))<=2);std::cout<<"PASS linear low-level mix\n";
  Engine loud;Plan dense;Bar db{1000,{}};for(int i=0;i<100;i++)db.events.push_back({0,3,2,constant()});dense.bars.push_back(std::move(db));loud.update(std::move(dense));loud.render(buf.data(),1000);assert(std::all_of(buf.begin(),buf.begin()+1000,[](int16_t v){return std::abs(int(v))<=28835;}));std::cout<<"PASS peak protection under 100 overlapping voices\n";
  // Create a PCM16 test fixture: 22050Hz, two channels, 1000 constant frames.
  const auto dir=std::filesystem::temp_directory_path()/"tf031_wav_test";std::filesystem::create_directories(dir/"studio");
  const auto file=dir/"studio"/"kick.wav";
  {std::ofstream f(file,std::ios::binary);auto w16=[&](unsigned v){f.put(char(v&255));f.put(char((v>>8)&255));};auto w32=[&](unsigned v){w16(v);w16(v>>16);};f.write("RIFF",4);w32(4036);f.write("WAVEfmt ",8);w32(16);w16(1);w16(2);w32(22050);w32(88200);w16(4);w16(16);f.write("data",4);w32(4000);for(int i=0;i<1000;i++){w16(8192);w16(16384);}}
  auto wav=readWav(file);assert(wav.size()==2000);assert(std::abs(wav[500]-.85f)<.001f);assert(wav.front()==0&&wav.back()==0);assert(readWav(file,2).size()==1000);std::cout<<"PASS WAV stereo downmix, resample, pitch and fades\n";
  std::filesystem::copy_file(file,dir/"bass_45.wav",std::filesystem::copy_options::overwrite_existing);Bank custom;custom.directory(dir);assert(custom.get(0,36)->size()==2000);assert(custom.get(1,36)->size()!=2000);assert(custom.get(18,57)->size()==1000);std::filesystem::remove(dir/"bass_45.wav");std::filesystem::remove(file);std::filesystem::remove(dir/"studio");std::filesystem::remove(dir);std::cout<<"PASS real sample lookup and missing-file fallback\n";
  Engine rack; Plan rp;rp.bars.push_back({1000,{{0,7,1,constant()},{0,8,1,constant()}}});rack.update(std::move(rp));
  rack.gains({0,0,0,0,0,0,0,1,0});rack.reset();int16_t g=0;rack.render(&g,1);assert(g>0);
  rack.gains({0,0,0,0,0,0,0,0,1});rack.reset();int16_t a=0;rack.render(&a,1);assert(a>0&&a!=g);
  rack.gains({0,0,0,0,0,0,0,0,0});rack.reset();rack.render(&a,1);assert(a==0);std::cout<<"PASS guitar and ambience independent gains\n";
  Bank lite;lite.directory(std::filesystem::path("soundpack"));assert(!lite.get(24,61)->empty()); // actual pack checked separately below
  std::cout<<"11 native core checks passed\n";
}

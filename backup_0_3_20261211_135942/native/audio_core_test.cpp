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
  e.repeat(true);e.update(plan(1000));e.gains({0,0,0,0,0,0,0});e.reset();e.render(buf.data(),1000);assert(std::all_of(buf.begin(),buf.begin()+1000,[](auto x){return x==0;}));std::cout<<"PASS channel mute at playback start\n";
  e.gains({1,1,1,1,1,1,1});e.render(buf.data(),1000);assert(std::any_of(buf.begin(),buf.begin()+1000,[](auto x){return x!=0;}));std::cout<<"PASS volume changes without reloading plan\n";
  Bank bank;for(int i=0;i<24;i++){const auto s=bank.get(i,60);assert(!s->empty());assert(std::all_of(s->begin(),s->end(),[](float v){return std::isfinite(v);}));assert(bank.get(i,60)==s);}std::cout<<"PASS 24 native synth voices finite and cached\n";
  std::cout<<"6 native core checks passed\n";
}

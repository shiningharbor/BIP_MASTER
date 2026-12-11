#pragma once
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <memory>
#include <vector>
#include <map>
#include <utility>

namespace tf {
constexpr int rate = 44100;
constexpr double pi = 3.14159265358979323846;
using Sample = std::shared_ptr<const std::vector<float>>;
// Types: 0..5 drums, 6..11 vintage, 12..17 electro, 18 bass,
// 19 keys, 20 pad, 21 digital, 22 wood, 23 soft.
class Bank {
  std::map<std::pair<int,int>, Sample> cache_;
 public:
  Sample get(int type, int midi) {
    auto key = std::make_pair(type,midi);
    auto it = cache_.find(key); if(it!=cache_.end())return it->second;
    const int base=type<18?type%6:type, kit=type<18?type/6:0;
    const double duration = base==0?.20:base==1?.17:base==2?.055:base==3?.26:base==4?.14:base==5?.15:base==18?.31:base==19?.48:base==20?1.8:.042;
    auto data=std::make_shared<std::vector<float>>(static_cast<size_t>(rate*duration));
    uint32_t noise=0x1234567u+static_cast<uint32_t>(type*131+midi*17);
    const double f=440*std::pow(2.0,(midi-69)/12.0); double previous=0,lp=0;
    for(size_t i=0;i<data->size();++i){
      const double t=static_cast<double>(i)/rate, p=2*pi*f*t;
      noise^=noise<<13;noise^=noise>>17;noise^=noise<<5;
      const double r=static_cast<double>(noise)/2147483648.0-1, hp=r-previous;previous=r;lp=.85*lp+.15*r;
      double x=0;
      switch(base){
       case 0: x=std::sin(2*pi*((kit==2?60:kit==1?43:49)*t+2.4*(1-std::exp(-38*t))))*std::exp(-(kit==2?18:26)*t)+.08*hp*std::exp(-120*t);break;
       case 1: x=(.65*(kit==1?lp*2:r)+.35*std::sin(2*pi*(kit==2?205:180)*t))*std::exp(-(kit==1?27:34)*t);break;
       case 2: case 3: x=.5*hp*std::exp(-(base==2?90:20)*t)*(kit==1?.75:1);break;
       case 4: x=r*std::exp(-38*t)*(.6+.4*std::sin(2*pi*52*t));break;
       case 5: x=std::sin(2*pi*(kit==2?620:510)*t)*std::exp(-36*t);break;
       case 18: x=(std::sin(p)+.25*std::sin(2*p)+.10*std::sin(3*p))*std::exp(-8*t);break;
       case 19: x=(std::sin(p)+.28*std::sin(2*p)+.12*std::sin(3*p))*std::exp(-6*t);break;
       case 20: x=(std::sin(p)+.22*std::sin(2*p)+.10*std::sin(p*1.003))*std::min(1.0,t*9)*std::exp(-1.4*t);break;
       case 22: x=(std::sin(p)+.35*std::sin(p*2.8))*std::exp(-130*t);break;
       case 23: x=std::sin(p)*std::exp(-85*t);break;
       default:x=std::sin(p)*std::exp(-115*t);break;
      }
      const double env=std::min(1.0,i/45.0)*std::min(1.0,(data->size()-i)/100.0);
      (*data)[i]=static_cast<float>(x*env);
    }
    cache_.emplace(key,data);return data;
  }
};
struct Event { int frame,channel; float strength; Sample sample; };
struct Bar { int frames; std::vector<Event> events; };
struct Plan { int intro=0; std::vector<Bar> bars; };
struct Voice { Sample sample; size_t frame=0; int channel=0; float strength=0; int release=-1; };
class Engine {
 Plan plan_; bool repeat_=true, finished_=true; size_t bar_=0,cursor_=0; int frame_=0;
 std::array<Voice,128> voices_{};
 std::array<float,7> gain_{}, target_{};
 void trigger(const Event& e){
   auto it=std::find_if(voices_.begin(),voices_.end(),[](const Voice& v){return !v.sample;});
   if(it==voices_.end())it=std::min_element(voices_.begin(),voices_.end(),[](const Voice&a,const Voice&b){return a.strength<b.strength;});
   *it=Voice{e.sample,0,e.channel,e.strength,-1};
 }
 void nextBar(){
   // Release melodic notes at chord boundaries; percussion can ring through.
   for(auto& v:voices_)if(v.sample&&v.channel>=4&&v.channel<=5&&v.release<0)v.release=220;
   frame_=0;cursor_=0;++bar_;
   if(bar_>=plan_.bars.size()){
     if(repeat_)bar_=static_cast<size_t>(plan_.intro);
     else {finished_=true;bar_=plan_.bars.size()-1;frame_=plan_.bars.back().frames-1;}
   }
 }
 public:
 Engine(){gain_.fill(1);target_.fill(1);}
 void gains(const std::array<float,7>& a){target_=a;}
 void repeat(bool v){repeat_=v;}
 bool finished()const{return finished_;}
 double position()const {return plan_.bars.empty()?0:static_cast<double>(bar_)+static_cast<double>(frame_)/plan_.bars[bar_].frames;}
 void reset(){bar_=0;frame_=0;cursor_=0;finished_=plan_.bars.empty();voices_={};gain_=target_;}
 void update(Plan p){
   if(p.bars.empty())return;
   if(plan_.bars.empty()||finished_){plan_=std::move(p);reset();return;}
   const double frac=static_cast<double>(frame_)/plan_.bars[bar_].frames;
   size_t next=0;
   if(bar_<static_cast<size_t>(plan_.intro))next=p.intro?std::min(bar_,static_cast<size_t>(p.intro-1)):0;
   else next=static_cast<size_t>(p.intro)+(bar_-static_cast<size_t>(plan_.intro))%(p.bars.size()-static_cast<size_t>(p.intro));
   plan_=std::move(p);bar_=next;
   const auto& b=plan_.bars[bar_];frame_=std::min(b.frames-1,static_cast<int>(std::round(frac*b.frames)));
   cursor_=static_cast<size_t>(std::lower_bound(b.events.begin(),b.events.end(),frame_,[](const Event& e,int f){return e.frame<f;})-b.events.begin());
 }
 void render(int16_t* out,size_t count){
   for(size_t i=0;i<count;++i){
     if(!finished_){const auto& b=plan_.bars[bar_];while(cursor_<b.events.size()&&b.events[cursor_].frame<=frame_)trigger(b.events[cursor_++]);}
     float x=0;
     for(size_t g=0;g<gain_.size();++g)gain_[g]+=(target_[g]-gain_[g])*.005f;
     for(auto& v:voices_)if(v.sample){
       if(v.frame>=v.sample->size()||v.release==0){v.sample.reset();continue;}
       const float release=v.release<0?1.f:v.release--/220.f;
       x+=(*v.sample)[v.frame++]*v.strength*gain_[static_cast<size_t>(v.channel)]*release;
     }
     // Soft saturation + headroom. No hard clipping when instruments coincide.
     x*=.72f; x=x/(1.f+std::abs(x));out[i]=static_cast<int16_t>(std::lround(x*32767.f));
     if(!finished_&&++frame_>=plan_.bars[bar_].frames)nextBar();
   }
 }
};
}

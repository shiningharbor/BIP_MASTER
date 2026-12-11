#pragma once
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <memory>
#include <string>
#include <vector>
#include <map>
#include <utility>
#include "sample_wav.h"

namespace tf {
constexpr int rate = 44100;
constexpr double pi = 3.14159265358979323846;
using Sample = std::shared_ptr<const std::vector<float>>;
// Types: 0..5 drums, 6..11 vintage, 12..17 electro, 18 bass,
// 19 keys, 20 pad, 21 digital, 22 wood, 23 soft.
class Bank {
  std::map<std::pair<int,int>, Sample> cache_;
  std::filesystem::path directory_;
 public:
  void directory(const std::filesystem::path& path){directory_=path;cache_.clear();}
  Sample get(int type, int midi) {
    auto key = std::make_pair(type,midi);
    auto it = cache_.find(key); if(it!=cache_.end())return it->second;
    // Optional real samples; a missing or invalid file retains the internal instrument.
    if(!directory_.empty()){
      static const char* names[]={"kick","snare","hat","open","clap","perc"};
      static const char* kits[]={"studio","vintage","electro"};
      std::vector<float> real;
      if(type>=0&&type<18){
        real=readWav(directory_/kits[type/6]/(std::string(names[type%6])+".wav"));
        if(real.empty())real=readWav(directory_/"lite"/kits[type/6]/(std::string(names[type%6])+".wav"));
      }else if(type>=18&&type<=28&&!(type>=21&&type<=23)){
        const std::string name=type==18?"bass":type==19?"piano":type==20?"pad":type==24?"guitar":type==25?"bassPicked":type==26?"epiano":type==27?"mutedGuitar":"strings";
        const int reference=(type==18||type==25)?45:60;
        auto file=[&](const std::filesystem::path& dir,int note){return dir/(name+"_"+std::to_string(note)+".wav");};
        real=readWav(file(directory_,midi));
        if(real.empty()&&std::abs(midi-reference)<=24)real=readWav(file(directory_,reference),std::pow(2.0,(midi-reference)/12.0));
        if(real.empty()){
          for(int distance=0;distance<=12&&real.empty();++distance){
            for(int note:{midi-distance,midi+distance}){
              real=readWav(file(directory_/"lite",note),std::pow(2.0,(midi-note)/12.0));
              if(!real.empty())break;
            }
          }
        }
      }
      if(!real.empty()){auto data=std::make_shared<const std::vector<float>>(std::move(real));cache_.emplace(key,data);return data;}
    }
    const int base=type<18?type%6:type, kit=type<18?type/6:0;
    const double duration = base==0?.18:base==1?.13:base==2?.045:base==3?.22:base==4?.11:base==5?.12:base==18?.27:base==19?.38:(base==20||base==28)?1.8:(base==24||base==27)? .35:base==25?.27:base==26?.38:.042;
    auto data=std::make_shared<std::vector<float>>(static_cast<size_t>(rate*duration));
    uint32_t noise=0x1234567u+static_cast<uint32_t>(type*131+midi*17);
    const double f=440*std::pow(2.0,(midi-69)/12.0); 
    for(size_t i=0;i<data->size();++i){
      const double t=static_cast<double>(i)/rate, p=2*pi*f*t;
      noise^=noise<<13;noise^=noise>>17;noise^=noise<<5;
      const double r=static_cast<double>(noise)/2147483648.0-1;
      double x=0;
      switch(base){
       case 0: x=std::sin(2*pi*((kit==2?58:kit==1?43:48)*t+2.3*(1-std::exp(-38*t))))*std::exp(-24*t);break;
       case 1: x=(.75*r+.25*std::sin(2*pi*180*t))*std::exp(-36*t);break;
       case 2: case 3: x=r*std::sin(2*pi*7900*t)*std::exp(-(base==2?95:24)*t);break;
       case 4: x=r*std::exp(-44*t)*(.65+.35*std::sin(2*pi*53*t));break;
       case 5: x=std::sin(2*pi*510*t)*std::exp(-47*t);break;
       case 25: case 18: x=(std::sin(p)+.22*std::sin(2*p))*std::exp(-9*t);break;
       case 26: case 19: x=(std::sin(p)+.28*std::sin(2*p)+.12*std::sin(3*p))*std::exp(-7*t);break;
       case 28: case 20: x=(std::sin(p)+.2*std::sin(2*p))*std::min(1.0,t*8)*std::exp(-1.8*t);break;
       case 24: case 27: x=(std::sin(p)+.35*std::sin(2*p)+.15*std::sin(3*p))*std::exp(-(base==27?20:9)*t);break;
       case 22: x=(std::sin(p)+.35*std::sin(p*2.8))*std::exp(-130*t);break;
       case 23: x=std::sin(p)*std::exp(-85*t);break;
       default:x=std::sin(p)*std::exp(-115*t);break;
      }
      const double env=std::min(1.0,i/45.0)*std::min(1.0,(data->size()-i)/100.0);
      (*data)[i]=static_cast<float>(x*env*(kit==1?.82:1.0));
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
 std::array<float,9> gain_{}, target_{};
 float limiter_=1.f;
 void trigger(const Event& e){
   // Bass is monophonic: fade the old note instead of layering bass tails.
   if(e.channel==4)for(auto& v:voices_)if(v.sample&&v.channel==4&&v.release<0)v.release=220;
   auto it=std::find_if(voices_.begin(),voices_.end(),[](const Voice& v){return !v.sample;});
   if(it==voices_.end())it=std::min_element(voices_.begin(),voices_.end(),[](const Voice&a,const Voice&b){return a.strength<b.strength;});
   *it=Voice{e.sample,0,e.channel,e.strength,-1};
 }
 void nextBar(){
   // Release melodic notes at chord boundaries; percussion can ring through.
   for(auto& v:voices_)if(v.sample&&(v.channel==4||v.channel==5||v.channel==7||v.channel==8)&&v.release<0)v.release=220;
   frame_=0;cursor_=0;++bar_;
   if(bar_>=plan_.bars.size()){
     if(repeat_)bar_=static_cast<size_t>(plan_.intro);
     else {finished_=true;bar_=plan_.bars.size()-1;frame_=plan_.bars.back().frames-1;}
   }
 }
 public:
 Engine(){gain_.fill(1);target_.fill(1);}
 void gains(const std::array<float,9>& a){for(size_t i=0;i<a.size();++i)target_[i]=std::isfinite(a[i])?std::clamp(a[i],0.f,1.f):0.f;}
 void repeat(bool v){repeat_=v;}
 bool finished()const{return finished_;}
 double position()const {return plan_.bars.empty()?0:static_cast<double>(bar_)+static_cast<double>(frame_)/plan_.bars[bar_].frames;}
 void reset(){bar_=0;frame_=0;cursor_=0;finished_=plan_.bars.empty();voices_={};gain_=target_;limiter_=1.f;}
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
       const float channelTrim=v.channel<=2?.65f:v.channel==5?.85f:v.channel==7?.72f:v.channel==8?.65f:1.f;
       x+=(*v.sample)[v.frame++]*v.strength*gain_[static_cast<size_t>(v.channel)]*release*channelTrim;
     }
     // Linear mix with channel headroom. Peak protection acts only above ceiling.
     x*=.62f;
     const float needed=std::min(1.f,.88f/std::max(.000001f,std::abs(x)));
     limiter_=needed<limiter_?needed:std::min(needed,limiter_+(1.f-limiter_)*.00045f);
     out[i]=static_cast<int16_t>(std::lround(std::clamp(x*limiter_,-.88f,.88f)*32767.f));
     if(!finished_&&++frame_>=plan_.bars[bar_].frames)nextBar();
   }
 }
};
}

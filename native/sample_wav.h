#pragma once
#include <filesystem>
#include <fstream>
#include <vector>
#include <cstdint>
#include <cmath>
#include <algorithm>
#include <cstring>
namespace tf {
// PCM 16/24-bit WAV, mono/stereo. Convert offline to mono 44.1kHz.
inline std::vector<float> readWav(const std::filesystem::path& path, double pitch=1.0) {
 std::ifstream f(path,std::ios::binary|std::ios::ate); if(!f)return {};
 const std::streamoff len=f.tellg(); if(len<44||len>32*1024*1024)return {};
 std::vector<unsigned char> bytes(static_cast<size_t>(len)); f.seekg(0); if(!f.read(reinterpret_cast<char*>(bytes.data()),len))return {};
 auto u16=[&](size_t i){return uint32_t(bytes[i])|(uint32_t(bytes[i+1])<<8);};
 auto u32=[&](size_t i){return u16(i)|(u16(i+2)<<16);};
 auto tag=[&](size_t i,const char* s){return std::memcmp(bytes.data()+i,s,4)==0;};
 if(!tag(0,"RIFF")||!tag(8,"WAVE"))return {};
 uint32_t format=0,channels=0,rate=0,bits=0,align=0; size_t data=0,n=0;
 for(size_t i=12;i+8<=bytes.size();){auto size=u32(i+4);size_t start=i+8;if(size>bytes.size()-start)return {};
  if(tag(i,"fmt ")&&size>=16){format=u16(start);channels=u16(start+2);rate=u32(start+4);align=u16(start+12);bits=u16(start+14);}
  if(tag(i,"data")){data=start;n=size;}
  i=start+size+(size&1u);
 }
 if(format!=1||(channels!=1&&channels!=2)||(bits!=16&&bits!=24)||rate<8000||rate>192000||align!=channels*(bits/8)||!data||n<align||!std::isfinite(pitch)||pitch<=0)return {};
 const size_t frames=n/align; const double step=rate*pitch/44100.0; const size_t count=static_cast<size_t>(std::min(44100.0*4,std::ceil(frames/step))); if(count<2)return {};
 auto sample=[&](size_t i){float sum=0;for(size_t c=0;c<channels;++c){size_t k=data+i*align+c*(bits/8);int32_t v=bits==16?static_cast<int32_t>(u16(k)):static_cast<int32_t>(u16(k)|(uint32_t(bytes[k+2])<<16));if(v&(1<<(bits-1)))v-=1<<bits;sum+=v/static_cast<float>(1<<(bits-1));}return sum/channels;};
 std::vector<float> out(count);float peak=0;
 for(size_t i=0;i<count;++i){const double at=std::min(double(frames-1),i*step);const size_t j=static_cast<size_t>(at);const float a=static_cast<float>(at-j);out[i]=(1-a)*sample(j)+a*sample(std::min(j+1,frames-1));peak=std::max(peak,std::abs(out[i]));}
 if(peak<.0001f)return {};
 const float gain=std::min(4.f,.85f/peak);
 for(size_t i=0;i<count;++i)out[i]*=gain*std::min(1.f,i/32.f)*std::min(1.f,(count-i-1)/220.f);
 return out;
}
}

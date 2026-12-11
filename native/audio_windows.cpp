#define NOMINMAX
#include <windows.h>
#include <mmsystem.h>
#include <atomic>
#include <thread>
#include <mutex>
#include <new>
#include "audio_core.h"

namespace {
constexpr size_t block=512, buffers=6;
struct Buffer { std::array<int16_t,block> data{}; WAVEHDR header{}; bool prepared=false; };
class Output {
 std::mutex mutex_;tf::Engine core_;tf::Bank bank_;std::array<Buffer,buffers> buffers_{};
 HWAVEOUT device_=nullptr;HANDLE event_=nullptr;std::thread thread_;
 std::atomic<bool> quit_{false}, desired_{false};std::atomic<int> state_{0};std::atomic<double> pos_{0};
 void closeDevice(){
   if(device_){waveOutReset(device_);for(auto& b:buffers_)if(b.prepared){waveOutUnprepareHeader(device_,&b.header,sizeof(WAVEHDR));b.prepared=false;}waveOutClose(device_);device_=nullptr;}
   if(event_){CloseHandle(event_);event_=nullptr;}
 }
 void run(){
   SetThreadPriority(GetCurrentThread(),THREAD_PRIORITY_ABOVE_NORMAL);
   bool paused=true; size_t next=0;
   while(!quit_.load()){
     const bool want=desired_.load();
     if(!want){if(!paused){waveOutPause(device_);paused=true;}state_=2;WaitForSingleObject(event_,10);continue;}
     state_=1;bool done=false;
     // Submit in ring order, even when several headers finish together.
     for(size_t i=0;i<buffers;++i){
       auto& b=buffers_[next];
       if((b.header.dwFlags&WHDR_INQUEUE)!=0)break;
       {std::lock_guard<std::mutex> lock(mutex_);done=core_.finished();if(!done){core_.render(b.data.data(),b.data.size());pos_=core_.position();}}
       if(done)break;
       if(waveOutWrite(device_,&b.header,sizeof(WAVEHDR))!=MMSYSERR_NOERROR){state_=-1;return;}
       next=(next+1)%buffers;
     }
     if(paused){if(waveOutRestart(device_)!=MMSYSERR_NOERROR){state_=-1;return;}paused=false;}
     {std::lock_guard<std::mutex> lock(mutex_);done=core_.finished();}
     bool queued=false;for(const auto& b:buffers_)if((b.header.dwFlags&WHDR_INQUEUE)!=0)queued=true;
     if(done&&!queued){state_=3;return;}
     WaitForSingleObject(event_,5);
   }
 }
 public:
 Output(){
   wchar_t path[32768]; const DWORD n=GetEnvironmentVariableW(L"LOCALAPPDATA",path,32768);
   if(n>0&&n<32768)bank_.directory(std::filesystem::path(path)/L"TempoForge"/L"samples");
 }
 ~Output(){stop();}
 // Called by Flutter's UI isolate; sample preparation never happens in render().
 bool plan(const double* d,int n,int repeat){
   if(!d||n<2||n>2000000)return false;
   const int count=static_cast<int>(d[0]), intro=static_cast<int>(d[1]);
   if(count<1||count>132||intro<0||intro>=count)return false;
   tf::Plan p;p.intro=intro;int k=2;
   for(int i=0;i<count;i++){
     if(k+2>n)return false;
     tf::Bar b; b.frames=static_cast<int>(d[k++]);const int events=static_cast<int>(d[k++]);
     if(b.frames<1||events<0||events>4096||k+events*5>n)return false;
     for(int j=0;j<events;j++){
       int frame=static_cast<int>(d[k++]),type=static_cast<int>(d[k++]),midi=static_cast<int>(d[k++]),channel=static_cast<int>(d[k++]);float strength=static_cast<float>(d[k++]);
       if(frame<0||frame>=b.frames||type<0||type>28||midi<0||midi>127||channel<0||channel>8||!std::isfinite(strength)||strength<0||strength>2)return false;
       b.events.push_back({frame,channel,strength,bank_.get(type,midi)});
     }
     std::stable_sort(b.events.begin(),b.events.end(),[](const tf::Event& a,const tf::Event& b){return a.frame<b.frame;});p.bars.push_back(std::move(b));
   }
   if(k!=n)return false;
   std::lock_guard<std::mutex> lock(mutex_);core_.repeat(repeat!=0);core_.update(std::move(p));pos_=core_.position();return true;
 }
 void gains(double a,double b,double c,double d,double e,double f,double g,double h){std::lock_guard<std::mutex> lock(mutex_);core_.gains({static_cast<float>(a),static_cast<float>(b),static_cast<float>(c),static_cast<float>(d),static_cast<float>(e),static_cast<float>(f),1.f,static_cast<float>(g),static_cast<float>(h)});}
 void repeat(int v){std::lock_guard<std::mutex> lock(mutex_);core_.repeat(v!=0);}
 int start(){
   stop();event_=CreateEventW(nullptr,FALSE,FALSE,nullptr);if(!event_)return -1;
   WAVEFORMATEX fmt{};fmt.wFormatTag=WAVE_FORMAT_PCM;fmt.nChannels=1;fmt.nSamplesPerSec=tf::rate;fmt.wBitsPerSample=16;fmt.nBlockAlign=2;fmt.nAvgBytesPerSec=tf::rate*2;
   if(waveOutOpen(&device_,WAVE_MAPPER,&fmt,reinterpret_cast<DWORD_PTR>(event_),0,CALLBACK_EVENT)!=MMSYSERR_NOERROR){device_=nullptr;closeDevice();return -2;}
   for(auto& b:buffers_){b.header={};b.header.lpData=reinterpret_cast<LPSTR>(b.data.data());b.header.dwBufferLength=static_cast<DWORD>(b.data.size()*sizeof(int16_t));if(waveOutPrepareHeader(device_,&b.header,sizeof(WAVEHDR))!=MMSYSERR_NOERROR){closeDevice();return -3;}b.prepared=true;}
   {std::lock_guard<std::mutex> lock(mutex_);core_.reset();if(core_.finished()){closeDevice();return -4;}}
   if(waveOutPause(device_)!=MMSYSERR_NOERROR){closeDevice();return -6;}
   pos_=0;quit_=false;desired_=true;state_=1;
   try{thread_=std::thread([this]{run();});}catch(...){closeDevice();state_=0;return -5;}return 0;
 }
 void stop(){quit_=true;desired_=false;if(event_)SetEvent(event_);if(thread_.joinable())thread_.join();closeDevice();state_=0;pos_=0;}
 void pause(bool p){if(state_==1||state_==2){desired_=!p;state_=p?2:1;if(event_)SetEvent(event_);}}
 int state()const{const int s=state_.load();return (s==1||s==2)?(desired_.load()?1:2):s;}double position()const{return pos_.load();}
};
// Intentionally process-lifetime allocation: avoid joining a worker under the DLL loader lock.
Output& out(){static Output* instance=new Output();return *instance;}
}
#define API extern "C" __declspec(dllexport)
API double* tf_alloc(int n){if(n<1||n>2000000)return nullptr;return new(std::nothrow) double[n];}
API void tf_free(double* p){delete[] p;}
API int tf_plan(const double* p,int n,int repeat){try{return out().plan(p,n,repeat)?0:-1;}catch(...){return -2;}}
API int tf_version(){return 4;}
API void tf_gains_rack(double a,double b,double c,double d,double e,double f,double g,double h){out().gains(a,b,c,d,e,f,g,h);}
API void tf_repeat(int v){out().repeat(v);}
API int tf_start(){try{return out().start();}catch(...){return -99;}}
API void tf_stop(){out().stop();}
API void tf_pause(int p){out().pause(p!=0);}
API int tf_state(){return out().state();}
API double tf_position(){return out().position();}

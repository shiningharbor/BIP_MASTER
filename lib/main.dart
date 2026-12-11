import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:record/record.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'music.dart';
import 'live_audio.dart';

Future<void> main() async {
 WidgetsFlutterBinding.ensureInitialized();
 if(Platform.isAndroid||Platform.isIOS||Platform.isMacOS){await JustAudioBackground.init(androidNotificationChannelId:'com.tempoforge.practice.audio',androidNotificationChannelName:'TempoForge • práctica',androidNotificationOngoing:true);}
 final prefs=await SharedPreferences.getInstance();runApp(ForgeApp(prefs));
}
class ForgeApp extends StatelessWidget {final SharedPreferences prefs;const ForgeApp(this.prefs,{super.key});
 @override Widget build(BuildContext context)=>MaterialApp(debugShowCheckedModeBanner:false,title:'TempoForge',theme:ThemeData(useMaterial3:true,brightness:Brightness.dark,colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xff4ce3be),brightness:Brightness.dark),scaffoldBackgroundColor:const Color(0xff10141b),cardTheme:CardThemeData(color:const Color(0xff1b222d),margin:EdgeInsets.zero,elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18),side:const BorderSide(color:Color(0xff303b4a)))),inputDecorationTheme:const InputDecorationTheme(border:OutlineInputBorder(),isDense:true)),home:Studio(prefs));}
class Studio extends StatefulWidget{final SharedPreferences prefs;const Studio(this.prefs,{super.key});@override State<Studio> createState()=>_StudioState();}
class _StudioState extends State<Studio>{
 final player=AudioPlayer();final mic=AudioRecorder();StreamSubscription<Uint8List>? micSub;StreamSubscription<Duration>? positionSub;StreamSubscription<PlayerState>? stateSub;Timer? hapticTimer;
 Timer? liveTimer; bool? sessionJam; bool liveRendering=false; int liveEpoch=0;
 String appliedSignature=''; bool appliedLoop=true;
 final LiveAudio? liveEngine=LiveAudio.open();
 Timer? nativePoll; bool nativeActive=false,nativePlaying=false; int nativeState=0;
 String nativeSignature='';
 bool get sessionPlaying=>nativeActive?nativePlaying:player.playing;
 String bassInstrument='bass',keysInstrument='piano',guitarInstrument='guitar',padInstrument='pad';
 double guitar=.4,pad=.25;
 List<bool> rackMute=List.filled(5,false);
 String jamScale='Mayor',bassStyle='Auto',keysStyle='Acordes',kit='Studio';
 int fillEvery=4,modulationEvery=4;double intensity=.7;bool surprise=false,chaosRhythm=false;
 static const customProgression='Personalizada';
 List<String> get templateNames=>[...jamProgressions,...progressions.keys,customProgression];
 void setTemplate(String v){
  prog=v;
  if(v==customProgression)return;
  if(jamProgressions.contains(v)){chords=modalProgression(jamScale,v);}
  else{chords=List.of(progressions[v]!);jamScale=switch(v){'Post-punk menor'=>'Menor natural','Menor / flamenco'=>'Menor armónica','Funk dórico'=>'Dórico',_=>'Mayor'};}
  bars=chords.fold<int>(0,(sum,c)=>sum+c.bars).clamp(1,32).toInt();
 }
 void setJamScale(String value){final oldBars=bars;jamScale=value;setTemplate(jamProgressions.contains(prog)?prog:'Circular');bars=oldBars;}
 void applyScene(String scene){
  mode='Fijo';band=true;met=false;loop=true;fillEvery=4;countIn=1;speedStep=0;ramp=0;gapOn=0;gapOff=0;mute=0;polyA=0;polyB=0;polyMeter=0;mixed=0;beats=4;den=4;sub=1;human=0;swing=0;surprise=false;chaosRhythm=false;
  if(scene=='Post-punk nocturno'){groove='Post-punk · Darkwave';key=9;jamScale='Menor natural';setTemplate('Oscura');bpm=132;kit='Vintage';bassStyle='Corcheas';keysStyle='Pad';}
  else if(scene=='Shoegaze etéreo'){groove='Shoegaze';key=4;jamScale='Lidio';setTemplate('Circular');bpm=105;kit='Studio';bassStyle='Octavas';keysStyle='Arpegio';}
  else if(scene=='Funk dórico'){groove='Funk';key=2;jamScale='Dórico';setTemplate('Vamp');bpm=106;kit='Studio';bassStyle='Sincopado';keysStyle='Contratiempo';swing=.12;}
  else if(scene=='Jazz nocturno'){groove='Jazz (estudio)';key=0;jamScale='Menor natural';setTemplate('Cadencia');mode='Armonizado';bpm=112;kit='Studio';bassStyle='Walking';keysStyle='Acordes';swing=.3;}
  else if(scene=='New wave'){groove='New wave';key=7;jamScale='Mixolidio';setTemplate('Circular');bpm=124;kit='Electro';bassStyle='Octavas';keysStyle='Arpegio';}
  else {final r=math.Random();groove=grooves.keys.elementAt(r.nextInt(grooves.length));key=r.nextInt(12);jamScale=jamModes[r.nextInt(jamModes.length)];setTemplate(jamProgressions[r.nextInt(jamProgressions.length)]);bpm=85+r.nextInt(76);kit=['Studio','Vintage','Electro'][r.nextInt(3)];bassStyle=['Corcheas','Walking','Octavas','Sincopado'][r.nextInt(4)];keysStyle=['Acordes','Pad','Arpegio','Contratiempo'][r.nextInt(4)];seed=r.nextInt(1000000);}
  pattern=patternFor(groove);drums=.7;bass=.55;piano=.35;bars=8;
 }

 StreamSubscription<int?>? trackIndexSub; bool trackHasIntro=false,trackCounting=false,trackStarted=false;
 int trackCountBars=1,trackBpm=120,trackBeats=4,trackDen=4;
 int playingCountBars=1,playingCountBeats=4; File? countFile;
 Duration? pointA,pointB;bool abLoop=false,abSeeking=false;
 int page=0,bpm=120,beats=4,den=4,sub=1,bars=4,key=0,seed=17,polyA=0,polyB=0,polyMeter=0,gapOn=0,gapOff=0,speedStep=0,speedEvery=4,maxBpm=180,countIn=0,mixed=0;
 double swing=0,human=0,mute=0,ramp=0,click=.65,subVol=.3,accent=.9,drums=.8,bass=.65,piano=.45,ref=440,trackSpeed=1;
 bool preferNative=true;
 bool met=true,band=true,busy=false,micOn=false,loop=true,vibrate=false,trackLoop=false;String sound='Digital',mode='Fijo',groove='Rock',prog='Pop I–V–vi–IV',scale='Mayor',quality='maj7',active='Sin audio';
 List<int> accents=[2,1,1,1,1,1,1,1,1,1,1,1];List<List<bool>> pattern=patternFor('Rock');List<Chord> chords=List.of(progressions['Pop I–V–vi–IV']!);List<BarInfo> timeline=[];int barIndex=0,beatIndex=0,lastBeat=-1;Duration pos=Duration.zero;Pitch? pitch;String trackName='Ninguna pista';String? trackPath;File? tempAudio;bool pitchBusy=false;List<double> samples=[];int? leftover;final stopwatch=Stopwatch();int totalSeconds=0,sessions=0,answers=0,correct=0,timeCarryMs=0;int earInterval=7,earRoot=60;bool earReady=false;String earResult='Escucha dos notas e identifica el intervalo.';List<int> taps=[];final tapClock=Stopwatch()..start();
 int? rhythmLast;List<double> rhythmErrors=[];int rhythmBpm=120;String status='Listo';
 static const names=['Inicio','Afinador','Metrónomo','Entrenador','Ritmos','Jam Studio','Armonía','Oído','Pistas','Progreso'];
 static const icons=[Icons.home_outlined,Icons.graphic_eq,Icons.timer_outlined,Icons.speed,Icons.grid_on,Icons.music_note,Icons.piano,Icons.hearing,Icons.library_music,Icons.insights];
 @override void initState(){super.initState();totalSeconds=widget.prefs.getInt('seconds')??0;sessions=widget.prefs.getInt('sessions')??0;answers=widget.prefs.getInt('answers')??0;correct=widget.prefs.getInt('correct')??0;loadPreset();positionSub=player.positionStream.listen((p){if(!nativeActive)onPosition(p);});nativePoll=Timer.periodic(const Duration(milliseconds:40),(_)=>pollNative());trackIndexSub=player.currentIndexStream.listen(onTrackIndex);stateSub=player.playerStateStream.listen((s){if(!mounted||nativeActive)return;if(s.playing&&s.processingState==ProcessingState.ready){stopwatch.start();}else{saveTime();}if(s.processingState==ProcessingState.completed&&s.playing){unawaited(player.pause());}setState((){});});}
 void saveTime(){if(stopwatch.isRunning){stopwatch.stop();final elapsed=timeCarryMs+stopwatch.elapsedMilliseconds;totalSeconds+=elapsed~/1000;timeCarryMs=elapsed%1000;stopwatch.reset();unawaited(widget.prefs.setInt('seconds',totalSeconds));}}
 void loadPreset(){try{final raw=widget.prefs.getString('preset');if(raw==null)return;final j=jsonDecode(raw) as Map<String,dynamic>;bpm=j['bpm'] as int;key=j['key'] as int;beats=j['beats'] as int;den=j['den'] as int;sub=j['sub'] as int;groove=j['groove'] as String;pattern=(j['pattern'] as List).map((r)=>(r as List).cast<bool>()).toList();chords=(j['chords'] as List).map((r)=>Chord.fromJson((r as Map).cast<String,dynamic>())).toList();jamScale=jamModes.contains(j['jamScale'])?j['jamScale'] as String:'Mayor';prog=templateNames.contains(j['prog'])?j['prog'] as String:customProgression;bassStyle=['Auto','Raíz y quinta','Corcheas','Octavas','Walking','Sincopado'].contains(j['bassStyle'])?j['bassStyle'] as String:'Auto';keysStyle=['Acordes','Pad','Arpegio','Contratiempo'].contains(j['keysStyle'])?j['keysStyle'] as String:'Acordes';kit=['Studio','Vintage','Electro'].contains(j['kit'])?j['kit'] as String:'Studio';bars=(j['bars'] as int? ?? bars).clamp(1,32).toInt();mode=['Fijo','Diatónico','Armonizado','Modulación','Caos'].contains(j['mode'])?j['mode'] as String:'Fijo';fillEvery=[0,2,4,8,16].contains(j['fillEvery'])?j['fillEvery'] as int:4;intensity=(j['intensity'] as num? ?? .7).clamp(0,1).toDouble();modulationEvery=[2,4,8,16].contains(j['modulationEvery'])?j['modulationEvery'] as int:4;chaosRhythm=j['chaosRhythm']==true;surprise=j['surprise']==true;
  bassInstrument=['bass','bassPicked'].contains(j['bassInstrument'])?j['bassInstrument'] as String:'bass';keysInstrument=['piano','epiano'].contains(j['keysInstrument'])?j['keysInstrument'] as String:'piano';guitarInstrument=['guitar','mutedGuitar'].contains(j['guitarInstrument'])?j['guitarInstrument'] as String:'guitar';padInstrument=['pad','strings'].contains(j['padInstrument'])?j['padInstrument'] as String:'pad';
  double level(String k,double fallback)=>(j[k] as num? ?? fallback).clamp(0,1).toDouble();drums=level('drums',drums);bass=level('bass',bass);piano=level('piano',piano);guitar=level('guitar',guitar);pad=level('pad',pad);final storedMute=j['rackMute'];if(storedMute is List&&storedMute.length==5&&storedMute.every((v)=>v is bool))rackMute=storedMute.cast<bool>().toList();}catch(_){/* invalid old preset ignored */}}
 Future<void> savePreset() async {await widget.prefs.setString('preset',jsonEncode({'bpm':bpm,'key':key,'beats':beats,'den':den,'sub':sub,'groove':groove,'pattern':pattern,'chords':chords.map((c)=>c.toJson()).toList(),'jamScale':jamScale,'prog':prog,'bassStyle':bassStyle,'keysStyle':keysStyle,'kit':kit,'bars':bars,'mode':mode,'fillEvery':fillEvery,'intensity':intensity,'modulationEvery':modulationEvery,'chaosRhythm':chaosRhythm,'surprise':surprise,'bassInstrument':bassInstrument,'keysInstrument':keysInstrument,'guitarInstrument':guitarInstrument,'padInstrument':padInstrument,'drums':drums,'bass':bass,'piano':piano,'guitar':guitar,'pad':pad,'rackMute':rackMute}));message('Configuración básica guardada localmente.');}
 void message(String s){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));}
 void invalidateLive(){liveTimer?.cancel();liveEpoch++;sessionJam=null;appliedSignature='';nativeSignature='';if(nativeActive){liveEngine?.stop();nativeActive=false;nativePlaying=false;nativeState=0;saveTime();}}
 void pollNative(){
  if(!mounted||!nativeActive||timeline.isEmpty)return;
  final state=liveEngine!.state;
  if(state!=nativeState){nativeState=state;nativePlaying=state==1;if(nativePlaying){stopwatch.start();}else{saveTime();}if(state<0)message('La salida nativa de audio se interrumpió. Detén y vuelve a reproducir.');}
  final x=liveEngine!.position;final index=x.floor().clamp(0,timeline.length-1).toInt();final bar=timeline[index];
  final frame=bar.start+((x-index).clamp(0.0,0.999999)*(bar.end-bar.start)).floor();
  onPosition(Duration(microseconds:(frame*1000000/sampleRate).round()));
 }
 String structureSignature(SessionConfig c)=>jsonEncode([c.bpm,c.beats,c.denominator,c.subdivision,c.bars,c.seed,c.key,c.pattern,c.chords.map((v)=>v.toJson()).toList(),c.accents,c.polyA,c.polyB,c.polyMeter,c.gapOn,c.gapOff,c.speedStep,c.speedEvery,c.maxBpm,c.countIn,c.mixedBeats,c.swing,c.humanize,c.mute,c.ramp,c.mode,c.sound,c.groove,c.metronome,c.band,c.tonality,c.bassStyle,c.keysStyle,c.kit,c.fillEvery,c.intensity,c.modulationEvery,c.chaosRhythm,c.rack,c.bassInstrument,c.keysInstrument,c.guitarInstrument,c.padInstrument]);
 void refreshNative(){
  if(!mounted||!nativeActive||sessionJam==null)return;
  try{final c=config(sessionJam!);final sig=structureSignature(c);if(sig==nativeSignature)return;final plan=makeMusicPlan(c);liveEngine!.setPlan(plan,loop);nativeSignature=sig;setState((){timeline=plan.timeline;barIndex=barIndex.clamp(0,timeline.length-1).toInt();active=sessionJam!?'Jam • $groove':'Metrónomo';});pollNative();}catch(e){message('Audio en vivo: $e');}
 }

 String signature(SessionConfig c)=>jsonEncode([c.bpm,c.beats,c.denominator,c.subdivision,c.bars,c.seed,c.key,c.pattern,c.chords.map((v)=>v.toJson()).toList(),c.accents,c.polyA,c.polyB,c.polyMeter,c.gapOn,c.gapOff,c.speedStep,c.speedEvery,c.maxBpm,c.countIn,c.mixedBeats,c.swing,c.humanize,c.mute,c.ramp,c.clickVol,c.subVol,c.accentVol,c.drumsVol,c.bassVol,c.pianoVol,c.mode,c.sound,c.groove,c.metronome,c.band,c.tonality,c.bassStyle,c.keysStyle,c.kit,c.fillEvery,c.intensity,c.modulationEvery,c.chaosRhythm,c.rack,c.bassInstrument,c.keysInstrument,c.guitarInstrument,c.padInstrument,c.guitarVol,c.padVol]);
 void edit(VoidCallback cb){setState(cb);scheduleLive();}
 void scheduleLive(){
  if(sessionJam==null||!mounted)return;
  if(nativeActive){final c=config(sessionJam!);liveEngine!.gains(c);liveEngine!.repeat(loop);if(liveTimer?.isActive!=true&&structureSignature(c)!=nativeSignature)liveTimer=Timer(const Duration(milliseconds:60),refreshNative);return;}
  liveTimer?.cancel();
  if(!liveRendering&&signature(config(sessionJam!))==appliedSignature&&loop==appliedLoop)return;
  liveTimer=Timer(const Duration(milliseconds:180),()=>unawaited(refreshLive()));
 }
 Future<void> refreshLive()async{
  if(!mounted||sessionJam==null||liveRendering||busy)return;
  final jam=sessionJam!;final epoch=liveEpoch;final cfg=config(jam);final sig=signature(cfg);final repeat=loop;
  if(sig==appliedSignature&&repeat==appliedLoop)return;
  setState(()=>liveRendering=true);
  bool failed=false; File? candidate;
  try{
   if(sig==appliedSignature){if(epoch!=liveEpoch)return;setState(()=>busy=true);await player.setLoopMode(repeat?LoopMode.one:LoopMode.off);appliedLoop=repeat;return;}
   final rendered=await compute(renderSession,cfg);
   if(!mounted||epoch!=liveEpoch||busy)return;
   // Discard stale renders while sliders or the sequencer are still changing.
   if(sig!=signature(config(jam)))return;
   final dir=await getTemporaryDirectory();candidate=File('${dir.path}/tempo_live_${DateTime.now().microsecondsSinceEpoch}.wav');await candidate.writeAsBytes(rendered.wav,flush:true);
   if(!mounted||epoch!=liveEpoch||busy||sig!=signature(config(jam)))return;
   setState(()=>busy=true);
   final wasPlaying=player.playing&&player.processingState!=ProcessingState.completed;
   final target=remapPosition(player.position,timeline,rendered.timeline);
   final old=tempAudio;
   await player.pause();
   await player.setAudioSource(AudioSource.file(candidate.path,tag:MediaItem(id:candidate.path,title:jam?'Jam • $groove':'Metrónomo',artist:'TempoForge')),initialPosition:target);
   tempAudio=candidate;candidate=null;
   await player.setSpeed(1);await player.setLoopMode(repeat?LoopMode.one:LoopMode.off);
   if(!mounted||epoch!=liveEpoch)return;
   setState((){timeline=rendered.timeline;barIndex=0;beatIndex=0;lastBeat=-1;active=jam?'Jam • $groove':'Metrónomo';appliedSignature=sig;appliedLoop=repeat;});onPosition(target);
   if(wasPlaying)unawaited(player.play().catchError((Object e){message('Audio: $e');}));
   if(old!=null&&await old.exists()){try{await old.delete();}catch(_){}}
  }catch(e){failed=true;message('No se pudo actualizar el audio: $e');}
  finally{
   if(candidate!=null){try{await candidate.delete();}catch(_){}}
   if(mounted){setState((){liveRendering=false;if(epoch==liveEpoch)busy=false;});if(!failed&&sessionJam!=null)scheduleLive();}
  }
 }
 void onPosition(Duration p){if(!mounted)return;
  if(active=='Pista local'&&!trackCounting&&abLoop&&pointA!=null&&pointB!=null&&player.playing&&p>=pointB!&&!abSeeking){abSeeking=true;unawaited(player.seek(pointA!).catchError((Object e){message('Loop A-B: $e');}).whenComplete(()=>abSeeking=false));}
 var b=0;var bt=0;if(timeline.isNotEmpty){final frame=p.inMicroseconds*sampleRate~/1000000; b=timeline.indexWhere((v)=>frame<v.end);if(b<0)b=timeline.length-1;final x=timeline[b];bt=((frame-x.start)*x.beats/(x.end-x.start)).floor().clamp(0,x.beats-1).toInt();if(vibrate&&sessionPlaying&&(b*32+bt)!=lastBeat){lastBeat=b*32+bt;unawaited(HapticFeedback.selectionClick());}}setState((){pos=p;barIndex=b;beatIndex=bt;});}
 Future<void> stopAudio() async {invalidateLive();trackHasIntro=false;trackCounting=false;trackStarted=false;await player.stop();saveTime();if(mounted)setState((){active='Sin audio';timeline=[];pos=Duration.zero;barIndex=0;beatIndex=0;lastBeat=-1;});}
 Future<void> playBytes(Uint8List data,String title,{bool repeat=false,List<BarInfo> timing=const []})async{
   invalidateLive();trackHasIntro=false;trackCounting=false;trackStarted=false;await player.stop();saveTime();final old=tempAudio;final dir=await getTemporaryDirectory();final f=File('${dir.path}/tempo_${DateTime.now().microsecondsSinceEpoch}.wav');await f.writeAsBytes(data,flush:true);tempAudio=f;
   try{await player.setAudioSource(AudioSource.file(f.path,tag:MediaItem(id:f.path,title:title,artist:'TempoForge')));if(old!=null&&await old.exists()){try{await old.delete();}catch(_){}}await player.setSpeed(1);await player.setLoopMode(repeat?LoopMode.one:LoopMode.off);if(!mounted)return;setState((){active=title;timeline=timing;pos=Duration.zero;barIndex=0;beatIndex=0;lastBeat=-1;});unawaited(player.play().catchError((Object e){message('Error de reproducción: $e');}));}catch(_){rethrow;}
 }
 SessionConfig config(bool jam)=>SessionConfig(bpm:bpm,beats:beats,denominator:den,subdivision:sub,bars:bars,seed:seed,key:key,pattern:pattern.map((r)=>List<bool>.of(r)).toList(),chords:List<Chord>.of(chords),accents:List<int>.of(accents),polyA:polyA,polyB:polyB,polyMeter:polyMeter,gapOn:gapOn,gapOff:gapOff,speedStep:speedStep,speedEvery:speedEvery,maxBpm:maxBpm,countIn:countIn,mixedBeats:mixed,swing:swing,humanize:human,mute:mute,ramp:ramp,clickVol:click,subVol:subVol,accentVol:accent,drumsVol:jam&&rackMute[0]?0:drums,bassVol:jam&&rackMute[1]?0:bass,pianoVol:jam&&rackMute[2]?0:piano,guitarVol:jam&&!rackMute[3]?guitar:0,padVol:jam&&!rackMute[4]?pad:0,rack:jam,bassInstrument:bassInstrument,keysInstrument:keysInstrument,guitarInstrument:guitarInstrument,padInstrument:padInstrument,mode:jam?mode:'Fijo',sound:sound,groove:jam?groove:'Rock',metronome:jam?met:true,band:jam&&band,tonality:jam?jamScale:'Mayor',bassStyle:bassStyle,keysStyle:keysStyle,kit:kit,fillEvery:fillEvery,intensity:intensity,modulationEvery:modulationEvery,chaosRhythm:jam&&chaosRhythm);
 Future<void> start(bool jam)async {
  if(busy)return;setState(()=>busy=true);invalidateLive();
  try{
   await stopMic();await stopAudio();if(!mounted)return;
   final cfg=config(jam);final repeat=loop;
   bool startedNative=false;
   if(liveEngine!=null&&preferNative){
    try{final plan=makeMusicPlan(cfg);liveEngine!.setPlan(plan,repeat);liveEngine!.gains(cfg);liveEngine!.start();
     nativeActive=true;nativePlaying=true;nativeState=1;nativeSignature=structureSignature(cfg);stopwatch.start();startedNative=true;
     setState((){timeline=plan.timeline;barIndex=0;beatIndex=0;lastBeat=-1;pos=Duration.zero;active=jam?'Jam • $groove':'Metrónomo';});
    }catch(e){liveEngine!.stop();nativeActive=false;nativePlaying=false;message('Motor nativo no disponible: $e. Se usará el modo WAV.');}
   }
   if(!startedNative){final rendered=await compute(renderSession,cfg);if(!mounted)return;await playBytes(rendered.wav,jam?'Jam • $groove':'Metrónomo',repeat:repeat,timing:rendered.timeline);}
   sessionJam=jam;appliedSignature=signature(cfg);appliedLoop=repeat;sessions++;await widget.prefs.setInt('sessions',sessions);
  }catch(e){message('$e');}finally{if(mounted){setState(()=>busy=false);scheduleLive();}}
 }
 Future<void> toggleSession(bool jam)async{
  if(busy)return;
  if(nativeActive&&sessionJam!=jam){await start(jam);return;}
  if(nativeActive&&sessionJam==jam){if(nativeState==3||nativeState<0){await start(jam);return;}liveEngine!.pause(nativePlaying);nativePlaying=!nativePlaying;nativeState=nativePlaying?1:2;if(nativePlaying){stopwatch.start();}else{saveTime();}setState((){});return;}
  if(sessionJam!=jam||player.processingState==ProcessingState.completed){await start(jam);return;}
  if(player.playing){await player.pause();}else{unawaited(player.play().catchError((Object e){message('$e');}));}
 }
 Future<void> startMic()async{if(micOn||busy)return;setState(()=>busy=true);try{await stopAudio();if(!await mic.hasPermission()){message('Autoriza el micrófono en ajustes.');return;}final stream=await mic.startStream(const RecordConfig(encoder:AudioEncoder.pcm16bits,sampleRate:sampleRate,numChannels:1,autoGain:false,echoCancel:false,noiseSuppress:false));samples=[];leftover=null;micSub=stream.listen(onMic,onError:(Object e){message('Micrófono: $e');unawaited(stopMic());});if(mounted)setState(()=>micOn=true);}catch(e){message('Micrófono: $e');}finally{if(mounted)setState(()=>busy=false);}}
 void onMic(Uint8List chunk){int i=0;if(leftover!=null&&chunk.isNotEmpty){final v=leftover!|(chunk[0]<<8);samples.add((v>=32768?v-65536:v)/32768);leftover=null;i=1;}for(;i+1<chunk.length;i+=2){final v=chunk[i]|(chunk[i+1]<<8);samples.add((v>=32768?v-65536:v)/32768);}if(i<chunk.length)leftover=chunk[i];if(samples.length>=4096){final block=samples.sublist(samples.length-4096);samples=[];if(!pitchBusy){pitchBusy=true;final a=ref;unawaited(compute(_pitchWorker,{'samples':block,'ref':a}).then((v){if(mounted&&micOn)setState(()=>pitch=v);}).catchError((Object e){if(mounted)message('Análisis de tono: $e');}).whenComplete(()=>pitchBusy=false));}}}
 Future<void> stopMic()async{if(!micOn&&micSub==null)return;await micSub?.cancel();micSub=null;await mic.stop();if(mounted)setState(()=>micOn=false);}
 Future<void> tone(int midi)async{if(busy)return;setState(()=>busy=true);try{await stopMic();await playBytes(renderTone(midi,a:ref),'Referencia • ${midiName(midi)}');}catch(e){message('$e');}finally{if(mounted)setState(()=>busy=false);}}
 void tap(){final t=tapClock.elapsedMilliseconds;if(taps.isNotEmpty&&t-taps.last>6000)taps.clear();taps.add(t);if(taps.length>8)taps.removeAt(0);if(taps.length>1){final dt=(taps.last-taps.first)/(taps.length-1);if(dt>0)edit(()=>bpm=(60000/dt).round().clamp(10,400).toInt());}}
 Future<void> ear()async{if(busy)return;setState(()=>busy=true);try{await stopMic();final r=math.Random();earRoot=55+r.nextInt(13);earInterval=[2,3,4,5,7,8,9,12][r.nextInt(8)];final a=renderTone(earRoot,seconds:.65);final b=renderTone(earRoot+earInterval,seconds:.65);final pcm=Float32List((sampleRate*1.55).round());void copy(Uint8List bytes,int at){final d=ByteData.sublistView(bytes);for(var i=44;i<bytes.length;i+=2){pcm[at+(i-44)~/2]=d.getInt16(i,Endian.little)/32768;}}copy(a,0);copy(b,(sampleRate*.85).round());await playBytes(pcmWav(pcm),'Entrenamiento auditivo');if(mounted)setState((){earReady=true;earResult='¿Qué intervalo ascendente escuchaste?';});}catch(e){message('$e');}finally{if(mounted)setState(()=>busy=false);}}
 void answer(int i){if(!earReady)return;setState((){answers++;if(i==earInterval)correct++;earReady=false;earResult=i==earInterval?'¡Correcto!':'Respuesta: ${intervalNames[earInterval]}';});unawaited(widget.prefs.setInt('answers',answers));unawaited(widget.prefs.setInt('correct',correct));}
 static const intervalNames={2:'2ª mayor',3:'3ª menor',4:'3ª mayor',5:'4ª justa',7:'5ª justa',8:'6ª menor',9:'6ª mayor',12:'Octava'};
 void onTrackIndex(int? index){
  if(!mounted||active!='Pista local'||!trackHasIntro||index==null)return;
  final intro=index==0;
  if(intro==trackCounting)return;
  setState(()=>trackCounting=intro);
  if(!intro)unawaited(player.setLoopMode(trackLoop?LoopMode.one:LoopMode.off).catchError((Object e){message('$e');}));
 }
 Future<void> openTrack()async{
  if(busy)return;bool locked=false;try{final result=await FilePicker.platform.pickFiles(type:FileType.audio);final path=result?.files.single.path;if(path==null||!mounted||busy)return;
   setState(()=>busy=true);locked=true;await stopMic();await stopAudio();
   await player.setAudioSource(AudioSource.file(path,tag:MediaItem(id:path,title:result!.files.single.name,artist:'Archivo local')));
   await player.setLoopMode(trackLoop?LoopMode.one:LoopMode.off);await player.setSpeed(trackSpeed);
   if(mounted)setState((){trackPath=path;trackName=result.files.single.name;pointA=null;pointB=null;abLoop=false;active='Pista local';timeline=[];pos=Duration.zero;});
  }catch(e){message('No se pudo abrir: $e');}finally{if(mounted&&locked)setState(()=>busy=false);}
 }
 Future<void> playTrack({bool fromStart=false})async{
  if(trackPath==null||busy)return;
  if(!fromStart&&active=='Pista local'&&player.playing){await player.pause();return;}
  if(!fromStart&&active=='Pista local'&&player.processingState!=ProcessingState.completed&&(trackStarted||player.position>Duration.zero)){
   unawaited(player.play().catchError((Object e){message('$e');}));return;
  }
  final previous=active=='Pista local'&&!trackCounting&&player.processingState!=ProcessingState.completed&&!fromStart?player.position:Duration.zero;
  setState(()=>busy=true);
  try{
   await stopMic();await stopAudio();final path=trackPath!;final old=countFile;
   final source=AudioSource.file(path,tag:MediaItem(id:path,title:trackName,artist:'Archivo local'));
   final n=trackCountBars;final speed=trackSpeed;final introBpm=trackBpm;final introBeats=trackBeats;final introDen=trackDen;
   if(n>0){
    final dir=await getTemporaryDirectory();final f=File('${dir.path}/tempo_count_${DateTime.now().microsecondsSinceEpoch}.wav');
    final bytes=await compute(_countWorker, <String,num>{'bpm':introBpm,'beats':introBeats,'den':introDen,'bars':n,'speed':speed});
    await f.writeAsBytes(bytes,flush:true);countFile=f;
    await player.setLoopMode(LoopMode.off);await player.setAudioSources([AudioSource.file(f.path,tag:MediaItem(id:f.path,title:'Cuenta de entrada',artist:'TempoForge')),source]);
   }else{await player.setAudioSource(source,initialPosition:previous);await player.setLoopMode(trackLoop?LoopMode.one:LoopMode.off);countFile=null;}
   await player.setSpeed(speed);
   if(old!=null&&await old.exists()){try{await old.delete();}catch(_){}}
   if(!mounted)return;
   setState((){active='Pista local';trackStarted=true;trackHasIntro=n>0;trackCounting=n>0;playingCountBars=n;playingCountBeats=introBeats;timeline=[];pos=Duration.zero;});
   unawaited(player.play().catchError((Object e){message('$e');}));
  }catch(e){message('Pista: $e');}finally{if(mounted)setState(()=>busy=false);}
 }
 void rhythmTap(){final t=tapClock.elapsedMilliseconds;final period=60000/rhythmBpm;if(rhythmLast!=null){final delta=t-rhythmLast!;final cycles=math.max(1,(delta/period).round());rhythmErrors.add((delta-cycles*period).abs());}setState(()=>rhythmLast=t);}
 @override void dispose(){nativePoll?.cancel();if(nativeActive)liveEngine?.stop();saveTime();positionSub?.cancel();stateSub?.cancel();micSub?.cancel();hapticTimer?.cancel();liveTimer?.cancel();liveEpoch++;trackIndexSub?.cancel();unawaited(mic.dispose());unawaited(player.dispose());super.dispose();}
 Widget panel(String title,List<Widget> children)=>Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(title,style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w700)),const SizedBox(height:14),...children])));
 Widget slider(String title,double value,double min,double max,ValueChanged<double> cb,{int? divisions,String? suffix})=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('$title · ${value.toStringAsFixed(suffix=='×'?2:divisions==null?1:0)}${suffix??''}'),Slider(value:value.clamp(min,max).toDouble(),min:min,max:max,divisions:divisions,onChanged:(v)=>edit(()=>cb(v)))]);
 Widget bpmEntry()=>Padding(padding:const EdgeInsets.only(bottom:10),child:TextFormField(key:ValueKey('bpm-$bpm'),initialValue:bpm.toString(),keyboardType:TextInputType.number,inputFormatters:[FilteringTextInputFormatter.digitsOnly,LengthLimitingTextInputFormatter(3)],decoration:const InputDecoration(labelText:'BPM exactos (Enter para aplicar)',suffixText:'BPM'),onFieldSubmitted:(text){final n=int.tryParse(text);if(n!=null)edit(()=>bpm=n.clamp(10,400).toInt());}));
 Widget choose<T>(String title,T value,List<T> values,ValueChanged<T> cb,{String Function(T)? label})=>Padding(padding:const EdgeInsets.only(bottom:10),child:DropdownButtonFormField<T>(key:ValueKey((title,value)),initialValue:value,isExpanded:true,decoration:InputDecoration(labelText:title),items:values.map((v)=>DropdownMenuItem<T>(value:v,child:Text(label?.call(v)??v.toString(),overflow:TextOverflow.ellipsis))).toList(),onChanged:(v){if(v!=null)edit(()=>cb(v));}));
 Widget sw(String title,bool v,ValueChanged<bool> cb)=>SwitchListTile(contentPadding:EdgeInsets.zero,title:Text(title),value:v,onChanged:(x)=>edit(()=>cb(x)));
 Widget transport(bool jam)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Wrap(spacing:10,runSpacing:8,children:[FilledButton.icon(onPressed:busy?null:()=>toggleSession(jam),icon:busy?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):Icon(sessionJam==jam&&sessionPlaying?Icons.pause:Icons.play_arrow),label:Text(busy?'Preparando…':sessionJam==jam&&sessionPlaying?'Pausar':'Reproducir')),OutlinedButton.icon(onPressed:busy?null:stopAudio,icon:const Icon(Icons.stop),label:const Text('Detener')),OutlinedButton.icon(onPressed:savePreset,icon:const Icon(Icons.save_outlined),label:const Text('Guardar'))]),const SizedBox(height:8),Text(nativeActive?'Audio en vivo · PCM nativo':liveRendering?'Actualizando audio…':sessionJam==jam?'Modo WAV · cambios automáticos':liveEngine!=null?preferNative?'Motor nativo disponible':'Modo WAV seleccionado':'Modo WAV disponible',style:Theme.of(context).textTheme.bodySmall),if(liveEngine!=null)SwitchListTile(dense:true,contentPadding:EdgeInsets.zero,title:const Text('Motor en vivo (desactiva para comparar WAV)'),subtitle:const Text('Detén la sesión antes de cambiar de motor.'),value:preferNative,onChanged:sessionJam!=null||busy?null:(v)=>setState(()=>preferNative=v))]);
 Widget grid(List<Widget> children,{double min=340,bool equal=false,int maxCols=2})=>LayoutBuilder(builder:(context,c){final cols=math.max(1,math.min(maxCols,((c.maxWidth+16)/(min+16)).floor()));return Column(children:[for(var i=0;i<children.length;i+=cols)...[if(i>0)const SizedBox(height:16),_gridRow(children.skip(i).take(cols).toList(),cols,equal)]]);});
 Widget _gridRow(List<Widget> children,int cols,bool equal){final row=Row(crossAxisAlignment:equal?CrossAxisAlignment.stretch:CrossAxisAlignment.start,children:[for(var j=0;j<cols;j++)...[if(j>0)const SizedBox(width:16),Expanded(child:j<children.length?children[j]:const SizedBox())]]);return equal?IntrinsicHeight(child:row):row;}
 Widget buildHome()=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Container(width:double.infinity,padding:const EdgeInsets.all(24),decoration:BoxDecoration(borderRadius:BorderRadius.circular(20),gradient:const LinearGradient(colors:[Color(0xff183b38),Color(0xff222b3d)])),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('TU ESTUDIO, TU TEMPO.',style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w900)),const SizedBox(height:6),const Text('Herramientas musicales · sin conexión · edición 0.3.1')])),const SizedBox(height:24),grid(List.generate(names.length-1,(i)=>Card(child:InkWell(borderRadius:BorderRadius.circular(18),onTap:()=>nav(i+1),child:ConstrainedBox(constraints:const BoxConstraints(minHeight:156),child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(icons[i+1],size:32,color:Theme.of(context).colorScheme.primary),const SizedBox(height:14),Text(names[i+1],style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.bold)),const SizedBox(height:6),Text(const ['Afinación y referencia','Tempo y precisión','Entrenamiento rítmico','Editor de patrones','Banda e improvisación','Acordes y escalas','Intervalos melódicos','Audio local y cuenta de entrada','Estadísticas de práctica'][i],style:Theme.of(context).textTheme.bodySmall),const SizedBox(height:8)])))))),min:155,maxCols:3,equal:true)]);
 Widget beatDisplay(){final b=timeline.isEmpty?null:timeline[barIndex];final n=math.max(beats,b?.beats??beats);return Wrap(spacing:7,runSpacing:7,children:List.generate(n,(i)=>InkWell(onTap:()=>edit(()=>accents[i]=(accents[i]+1)%3),child:Container(width:42,height:42,alignment:Alignment.center,decoration:BoxDecoration(borderRadius:BorderRadius.circular(12),color:timeline.isNotEmpty&&sessionPlaying&&i==beatIndex?Theme.of(context).colorScheme.primary:accents[i]==2?const Color(0xff35685d):accents[i]==1?const Color(0xff333e4e):const Color(0xff20252d)),child:Text('${i+1}',style:TextStyle(color:timeline.isNotEmpty&&sessionPlaying&&i==beatIndex?Colors.black:Colors.white))))));}
 Widget tempoPanel()=>panel('TRANSPORTE',[
 Center(child:Text('$bpm',style:const TextStyle(fontSize:76,fontWeight:FontWeight.w800,color:Color(0xff4ce3be),height:1))),const Center(child:Text('BPM · negras por minuto')),slider('Tempo',bpm.toDouble(),10,400,(v)=>bpm=v.round(),divisions:390),bpmEntry(),Wrap(spacing:8,children:[OutlinedButton(onPressed:()=>edit(()=>bpm=math.max(10,bpm-1)),child:const Text('− 1')),OutlinedButton(onPressed:tap,child:const Text('TAP TEMPO')),OutlinedButton(onPressed:()=>edit(()=>bpm=math.min(400,bpm+1)),child:const Text('+ 1'))]),const SizedBox(height:12),grid([choose('Pulsos escritos',beats,List.generate(12,(i)=>i+1),(v)=>beats=v),choose('Denominador',den,[2,4,8,16],(v)=>den=v),choose('Subdivisiones por pulso',sub,[1,2,3,4,5,6,7,8],(v)=>sub=v),choose('Compases de sesión',bars,List.generate(32,(i)=>i+1),(v)=>bars=v)],min:145),beatDisplay(),const SizedBox(height:8),const Text('Toca los pulsos: fuerte / normal / silencio.'),sw('Repetir sesión completa',loop,(v)=>loop=v),sw('Vibración visual aproximada',vibrate,(v)=>vibrate=v),transport(false)]);
 Widget advanced()=>panel('ENTRENAMIENTO COMBINABLE',[choose('Count-in (compases)',countIn,[0,1,2,4],(v)=>countIn=v),choose('Speed Trainer + BPM',speedStep,[0,1,2,3,5,10,15],(v)=>speedStep=v),choose('Cada N compases',speedEvery,[1,2,4,8],(v)=>speedEvery=v),slider('Límite de aumento',maxBpm.toDouble(),10,400,(v)=>maxBpm=v.round(),divisions:390),slider('Tempo Ramp · BPM por compás',ramp,-10,10,(v)=>ramp=v,divisions:20),choose('Gap Click audibles',gapOn,[0,1,2,3,4,8],(v)=>gapOn=v),choose('Gap Click silenciosos',gapOff,[0,1,2,3,4,8],(v)=>gapOff=v),slider('Random Mute',mute,0,.9,(v)=>mute=v),slider('Swing',swing,0,.6,(v)=>swing=v),slider('Humanize (ms)',human,0,25,(v)=>human=v,divisions:25),choose('Compás alterno (pulsos)',mixed,List.generate(13,(i)=>i),(v)=>mixed=v),choose('Polirritmia A',polyA,List.generate(9,(i)=>i),(v)=>polyA=v),choose('Polirritmia B',polyB,List.generate(9,(i)=>i),(v)=>polyB=v),choose('Polimetría · acento cada N pulsos',polyMeter,List.generate(13,(i)=>i),(v)=>polyMeter=v),transport(false)]);
 Widget metronome()=>grid([tempoPanel(),panel('SONIDO',[choose('Click',sound,['Digital','Madera','Suave'],(v)=>sound=v),slider('Pulso',click,0,1,(v)=>click=v),slider('Subdivisión',subVol,0,1,(v)=>subVol=v),slider('Acento',accent,0,1,(v)=>accent=v),const Text('Los cambios de sonido se aplican automáticamente durante la sesión.')])]);
 Widget trainer()=>grid([advanced(),panel('PRECISIÓN DE PULSACIÓN',[slider('Tempo objetivo',rhythmBpm.toDouble(),30,240,(v){rhythmBpm=v.round();rhythmLast=null;rhythmErrors=[];},divisions:210),const Text('Pulsa al ritmo que tengas en mente. Se mide la estabilidad entre pulsaciones, no la latencia contra un click.'),const SizedBox(height:12),FilledButton(onPressed:rhythmTap,child:const Padding(padding:EdgeInsets.all(24),child:Text('TAP'))),Text('Intervalos medidos: ${rhythmErrors.length}'),Text('Error medio: ${rhythmErrors.isEmpty?'—':(rhythmErrors.reduce((a,b)=>a+b)/rhythmErrors.length).toStringAsFixed(1)} ms'),OutlinedButton(onPressed:()=>setState((){rhythmLast=null;rhythmErrors=[];}),child:const Text('Reiniciar'))])]);
 Widget tuner()=>panel('AFINADOR CROMÁTICO · MONOFÓNICO',[Center(child:Text(pitch==null?'—':midiName(pitch!.midi),style:const TextStyle(fontSize:86,fontWeight:FontWeight.bold,color:Color(0xff4ce3be)))),Center(child:Text(pitch==null?'Toca una nota sostenida':'${pitch!.frequency.toStringAsFixed(2)} Hz • ${pitch!.cents.toStringAsFixed(1)} cents')),const SizedBox(height:18),LinearProgressIndicator(value:((pitch?.cents??0)+50).clamp(0,100)/100, minHeight:12),const Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('−50'),Text('0'),Text('+50')]),slider('Referencia A4',ref,415,466,(v)=>ref=v,divisions:51,suffix:' Hz'),Wrap(spacing:8,children:[FilledButton.icon(onPressed:busy?null:micOn?stopMic:startMic,icon:Icon(micOn?Icons.mic_off:Icons.mic),label:Text(micOn?'Detener micrófono':'Activar micrófono')),OutlinedButton(onPressed:()=>tone(69),child:const Text('Escuchar A4'))]),const SizedBox(height:16),const Text('Guitarra estándar · tonos de referencia'),Wrap(spacing:6,children:[40,45,50,55,59,64].map((m)=>ActionChip(label:Text(midiName(m)),onPressed:()=>tone(m))).toList()),const Text('La detección depende del micrófono; el bajo de 5 cuerdas y los acordes simultáneos no están soportados.')]);
 Widget rhythm()=>panel('RHYTHM LAB',[choose('Biblioteca · ${grooves.length} patrones originales',groove,grooves.keys.toList(),(v){groove=v;pattern=patternFor(v);}),const Text('16 pasos por compás · 6 pistas · toca una celda para editar'),const SizedBox(height:14),SingleChildScrollView(scrollDirection:Axis.horizontal,child:Column(children:List.generate(instruments.length,(r)=>Row(children:[SizedBox(width:100,child:Text(instruments[r])),...List.generate(16,(i)=>Padding(padding:const EdgeInsets.all(2),child:InkWell(onTap:()=>edit(()=>pattern[r][i]=!pattern[r][i]),child:Container(width:28,height:35,alignment:Alignment.center,decoration:BoxDecoration(borderRadius:BorderRadius.circular(5),color:pattern[r][i]?Theme.of(context).colorScheme.primary:i%4==0?const Color(0xff425268):const Color(0xff303945)),child:Text('${i+1}',style:TextStyle(fontSize:10,color:pattern[r][i]?Colors.black:Colors.white70))))))])))),const SizedBox(height:12),Wrap(spacing:8,runSpacing:8,children:[OutlinedButton(onPressed:()=>edit(()=>pattern=patternFor(groove)),child:const Text('Restaurar')),OutlinedButton(onPressed:()=>edit(()=>pattern=List.generate(6,(_)=>List.filled(16,false))),child:const Text('Limpiar')),OutlinedButton(onPressed:()async{await Clipboard.setData(ClipboardData(text:jsonEncode(pattern)));message('Patrón copiado como JSON');},child:const Text('Copiar JSON'))]),const SizedBox(height:10),transport(true)]);
 Widget chordEditor()=>panel('PROGRESIONES',[choose('Tonalidad',key,List.generate(12,(i)=>i),(v)=>key=v,label:(i)=>notes[i]),choose('Escala armónica',jamScale,jamModes,setJamScale),choose('Plantilla',prog,templateNames,setTemplate),...List.generate(chords.length,(i){final c=chords[i];void replace({int? degree,String? quality,int? accidental,int? count}){prog=customProgression;chords[i]=Chord(degree??c.degree,quality??c.quality,accidental:accidental??c.accidental,bars:count??c.bars);}return Card(margin:const EdgeInsets.only(bottom:10),color:const Color(0xff252e3c),child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Expanded(child:Text('${i+1} · ${c.name(key)}  /  ${c.label}',style:Theme.of(context).textTheme.titleLarge)),IconButton(onPressed:chords.length==1?null:()=>edit((){prog=customProgression;chords.removeAt(i);}),icon:const Icon(Icons.delete_outline))]),grid([choose('Grado',c.degree,List.generate(7,(j)=>j),(v)=>replace(degree:v),label:(j)=>roman[j]),choose('Alteración',c.accidental,[-1,0,1],(v)=>replace(accidental:v),label:(v)=>v==-1?'♭':v==1?'♯':'Natural'),choose('Tipo',c.quality,qualities.keys.toList(),(v)=>replace(quality:v),label:(v)=>v.isEmpty?'Mayor':v),choose('Compases',c.bars,[1,2,3,4,8],(v)=>replace(count:v))],min:135,maxCols:4)])));}),OutlinedButton.icon(onPressed:chords.length>=32?null:()=>edit((){prog=customProgression;chords.add(scaleChord(jamScale,0));}),icon:const Icon(Icons.add),label:const Text('Agregar acorde')),Text('Duración de la progresión: ${chords.fold<int>(0,(s,c)=>s+c.bars)} compases. La sesión puede repetirla o truncarla.'),const SizedBox(height:8),OutlinedButton(onPressed:savePreset,child:const Text('Guardar progresión y ritmo'))]);
 Widget jamStage(){
  final activeJam=sessionJam==true&&timeline.isNotEmpty;
  final b=activeJam?timeline[barIndex]:null;
  final current=b?.chord??chords.first;final root=b?.key??key;final tonal=b?.tonality??jamScale;
  final next=activeJam?(barIndex+1<timeline.length?timeline[barIndex+1]:loop?timeline.firstWhere((v)=>!v.intro):null):null;
  final showNext=!surprise||b==null||beatIndex>=b.beats-1;
  return Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(borderRadius:BorderRadius.circular(22),gradient:const LinearGradient(colors:[Color(0xff222740),Color(0xff142c2c)]),border:Border.all(color:const Color(0xff414861))),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
   Wrap(spacing:8,runSpacing:6,children:[Chip(label:Text('${notes[root]} $tonal')),Chip(label:Text('${b?.bpm??bpm} BPM')),Chip(label:Text('${b?.beats??beats}/$den')),Chip(label:Text(b?.groove??groove))]),
   const SizedBox(height:16),Center(child:Text(b?.intro==true?'PREPÁRATE':activeJam?'COMPÁS ${barIndex+1} / ${timeline.length}':'ACORDE INICIAL',style:Theme.of(context).textTheme.labelLarge)),
   Center(child:Text(b?.intro==true?'${beatIndex+1}':current.name(root),style:const TextStyle(fontSize:56,fontWeight:FontWeight.w800,color:Color(0xffc1aaff)),textAlign:TextAlign.center)),
   Center(child:Text('${current.label} · ${current.pitches(root).map((n)=>notes[n%12]).join('  ·  ')}')),
   const SizedBox(height:10),Center(child:Text(next==null?'':showNext?'Siguiente: ${next.chord.name(next.key)} · ${notes[next.key]} ${next.tonality}':'Siguiente: ?',style:Theme.of(context).textTheme.titleMedium,textAlign:TextAlign.center)),
   const SizedBox(height:12),Center(child:beatDisplay()),const SizedBox(height:16),
   Text('Escala de referencia',style:Theme.of(context).textTheme.labelMedium),const SizedBox(height:6),
   Wrap(spacing:6,runSpacing:5,children:scaleModes[tonal]!.map((n)=>Chip(label:Text(notes[(root+n)%12]),backgroundColor:n==0?const Color(0xff395b55):const Color(0xff2d3448))).toList()),
   if(activeJam&&!surprise)...[const SizedBox(height:12),Text('Mapa de acordes',style:Theme.of(context).textTheme.labelMedium),const SizedBox(height:6),Wrap(spacing:6,runSpacing:5,children:List.generate(timeline.length,(i){final x=timeline[i];return Chip(label:Text(x.intro?'Entrada':x.chord.name(x.key)),backgroundColor:i==barIndex?const Color(0xff5c468b):const Color(0xff252d3b));}))],
   const SizedBox(height:14),transport(true),
  ]));
 }
 Widget jamColumns(List<Widget> cards)=>LayoutBuilder(builder:(context,c){
  Widget column(List<Widget> items)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[for(var i=0;i<items.length;i++)...[if(i>0)const SizedBox(height:16),items[i]]]);
  if(c.maxWidth<720)return column(cards);
  return Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:column([cards[0],cards[2]])),const SizedBox(width:16),Expanded(child:column([cards[1],cards[3]]))]);
 });
 Widget instrumentRack(){
  final titles=['Batería','Bajo','Teclado','Guitarra','Ambientación'];
  final icons=[Icons.album,Icons.music_note,Icons.piano,Icons.queue_music,Icons.waves];
  final values=[kit,bassInstrument,keysInstrument,guitarInstrument,padInstrument];
  final choices=[['Studio','Vintage','Electro'],['bass','bassPicked'],['piano','epiano'],['guitar','mutedGuitar'],['pad','strings']];
  const labels={'Studio':'Acoustic Studio','Vintage':'Vintage','Electro':'Electronic','bass':'Fingered Bass','bassPicked':'Picked Bass','piano':'Grand Piano','epiano':'Electric Piano','guitar':'Clean Electric','mutedGuitar':'Muted Guitar','pad':'Warm Pad','strings':'Strings'};
  final volumes=[drums,bass,piano,guitar,pad];
  void setInstrument(int i,String v){switch(i){case 0:kit=v;break;case 1:bassInstrument=v;break;case 2:keysInstrument=v;break;case 3:guitarInstrument=v;break;case 4:padInstrument=v;break;}}
  void setVolume(int i,double v){switch(i){case 0:drums=v;break;case 1:bass=v;break;case 2:piano=v;break;case 3:guitar=v;break;case 4:pad=v;break;}}
  Widget strip(int i)=>Card(color:const Color(0xff252e3c),child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Row(children:[Icon(icons[i],color:Theme.of(context).colorScheme.primary,size:20),const SizedBox(width:6),Expanded(child:Text(titles[i],style:Theme.of(context).textTheme.titleSmall)),FilterChip(label:const Text('Mute'),selected:rackMute[i],onSelected:(v)=>edit(()=>rackMute[i]=v))]),const SizedBox(height:10),choose('Instrumento',values[i],choices[i],(v)=>setInstrument(i,v),label:(v)=>labels[v]??v),Row(children:[Expanded(child:Slider(value:volumes[i],min:0,max:1,onChanged:(v)=>edit(()=>setVolume(i,v)))),SizedBox(width:42,child:Text('${(volumes[i]*100).round()}%'))])])));
  return panel('JAM STUDIO · INSTRUMENT RACK',[const Text('Cinco pistas independientes · muestras Lite en Windows con motor nativo.'),const SizedBox(height:12),grid(List.generate(5,strip),min:225,maxCols:3),const SizedBox(height:12),sw('Banda virtual',band,(v)=>band=v),sw('Metrónomo',met,(v)=>met=v),if(met)...[slider('Pulso',click,0,1,(v)=>click=v),slider('Acento',accent,0,1,(v)=>accent=v),slider('Subdivisión',subVol,0,1,(v)=>subVol=v)],const Text('Los cambios de volumen y Mute son directos en PCM nativo. En WAV se usa síntesis de respaldo.')]);
 }
 Widget jam()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
  jamStage(),const SizedBox(height:16),instrumentRack(),const SizedBox(height:16),
  panel('INSPIRACIÓN',[const Text('Elige una atmósfera o genera una combinación sorpresa. Los presets cambian ritmo, armonía, tempo y arreglo.'),const SizedBox(height:10),Wrap(spacing:8,runSpacing:8,children:['Post-punk nocturno','Shoegaze etéreo','Funk dórico','Jazz nocturno','New wave','Sorpréndeme'].map((scene)=>FilledButton.tonalIcon(onPressed:()=>edit(()=>applyScene(scene)),icon:Icon(scene=='Sorpréndeme'?Icons.shuffle:Icons.music_note),label:Text(scene))).toList())]),
  const SizedBox(height:16),jamColumns([
   panel('ARMONÍA Y DESAFÍO',[choose('Tonalidad / raíz',key,List.generate(12,(i)=>i),(v)=>key=v,label:(v)=>notes[v]),choose('Modo / escala',jamScale,jamModes,setJamScale),choose('Generador',mode,['Fijo','Diatónico','Armonizado','Modulación','Caos'],(v)=>mode=v),if(mode=='Modulación')choose('Modular cada N compases',modulationEvery,[2,4,8,16],(v)=>modulationEvery=v),if(mode=='Caos')sw('Caos de ritmos y compases',chaosRhythm,(v)=>chaosRhythm=v),sw('Desafío · revelar siguiente acorde al último pulso',surprise,(v)=>surprise=v),const SizedBox(height:8),OutlinedButton.icon(onPressed:()=>edit((){seed=math.Random().nextInt(1000000);if(mode=='Fijo'){setTemplate(jamProgressions[seed%jamProgressions.length]);}}),icon:const Icon(Icons.shuffle),label:const Text('Nueva variación armónica')),const Text('Al cambiar escala se adapta la plantilla a sus grados. Diatónico respeta la escala; Armonizado puede incluir dominantes; Caos cambia tonalidad y escala.')]),
   panel('RITMO Y ARREGLO',[choose('Ritmo',groove,grooves.keys.toList(),(v){groove=v;pattern=patternFor(v);}),slider('Tempo',bpm.toDouble(),10,400,(v)=>bpm=v.round(),divisions:390),bpmEntry(),grid([choose('Pulsos',beats,List.generate(12,(i)=>i+1),(v)=>beats=v),choose('Denominador',den,[2,4,8,16],(v)=>den=v)],min:120),choose('Compases del ciclo',bars,List.generate(32,(i)=>i+1),(v)=>bars=v),choose('Cuenta de entrada',countIn,[0,1,2,4],(v)=>countIn=v),sw('Repetir ciclo',loop,(v)=>loop=v),choose('Fill cada N compases',fillEvery,[0,2,4,8,16],(v)=>fillEvery=v,label:(v)=>v==0?'Sin fills':v.toString()),slider('Intensidad',intensity,0,1,(v)=>intensity=v),slider('Swing',swing,0,.6,(v)=>swing=v)]),
   panel('SONIDOS LITE',[const Text('Acoustic Studio usa el banco compacto. Si importas DRSKit, sus golpes sustituyen los de Studio. Reinicia la app después de instalar muestras.'),OutlinedButton.icon(onPressed:savePreset,icon:const Icon(Icons.save_outlined),label:const Text('Guardar rack y configuración'))]),
   panel('ESTILO DE INTERPRETACIÓN',[choose('Patrón de bajo',bassStyle,['Auto','Raíz y quinta','Corcheas','Octavas','Walking','Sincopado'],(v)=>bassStyle=v),choose('Patrón de teclado',keysStyle,['Acordes','Pad','Arpegio','Contratiempo'],(v)=>keysStyle=v),const Text('Prueba un bajo en corcheas con un pad oscuro, o un arpegio con batería sincopada.'),const SizedBox(height:12),OutlinedButton.icon(onPressed:savePreset,icon:const Icon(Icons.save_outlined),label:const Text('Guardar configuración básica'))])
  ]),const SizedBox(height:16),if(mode=='Fijo')chordEditor()else panel('PROGRESIÓN GENERATIVA',[const Text('La secuencia se calcula según el modo y la semilla. El editor personalizado vuelve a estar disponible al elegir Fijo.'),OutlinedButton(onPressed:()=>edit(()=>mode='Fijo'),child:const Text('Editar progresión fija'))])]);
 Widget harmony()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[panel('DICCIONARIO',[choose('Raíz',key,List.generate(12,(i)=>i),(v)=>key=v,label:(i)=>notes[i]),choose('Escala',scale,scaleModes.keys.toList(),(v)=>scale=v),Wrap(spacing:6,children:scaleModes[scale]!.map((n)=>ActionChip(label:Text(notes[(key+n)%12]),onPressed:()=>tone(60+key+n))).toList()),const SizedBox(height:18),choose('Acorde',quality,qualities.keys.toList(),(v)=>quality=v,label:(v)=>v.isEmpty?'Mayor':v),Text('${notes[key]}$quality',style:Theme.of(context).textTheme.headlineLarge),Wrap(spacing:6,children:qualities[quality]!.map((n)=>ActionChip(label:Text(notes[(key+n)%12]),onPressed:()=>tone(60+key+n))).toList()),const Text('Notación cromática simplificada; no corrige enarmonías según armadura.')]),const SizedBox(height:16),chordEditor()]);
 Widget earPage()=>panel('INTERVALOS MELÓDICOS',[Text(earResult,style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:12),FilledButton.icon(onPressed:busy?null:ear,icon:const Icon(Icons.headphones),label:const Text('Nueva pregunta')),const SizedBox(height:14),Wrap(spacing:8,runSpacing:8,children:intervalNames.entries.map((e)=>OutlinedButton(onPressed:earReady?()=>answer(e.key):null,child:Text(e.value))).toList()),const SizedBox(height:12),Text('Aciertos: $correct de $answers')]);
 String time(Duration d){final seconds=math.max(0,d.inSeconds);return '${seconds~/60}:${(seconds%60).toString().padLeft(2,'0')}';}
 Widget countBeatDisplay(){
  final duration=player.duration?.inMicroseconds??0;
  final total=math.max(1,playingCountBars*playingCountBeats);
  final index=duration<=0?0:(pos.inMicroseconds*total/duration).floor().clamp(0,total-1).toInt();
  final pulse=index%playingCountBeats;
  return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Compás ${index~/playingCountBeats+1} de $playingCountBars',style:Theme.of(context).textTheme.titleMedium),const SizedBox(height:8),Wrap(spacing:6,runSpacing:6,children:List.generate(playingCountBeats,(i)=>Container(width:32,height:32,alignment:Alignment.center,decoration:BoxDecoration(color:i==pulse?Theme.of(context).colorScheme.primary:const Color(0xff303945),borderRadius:BorderRadius.circular(8)),child:Text('${i+1}',style:TextStyle(color:i==pulse?Colors.black:Colors.white70)))))]);
 }
 Widget tracks(){final loaded=active=='Pista local';final d=loaded&&!trackCounting?(player.duration??Duration.zero):Duration.zero;return grid([panel('REPRODUCTOR LOCAL',[Text(trackName,style:Theme.of(context).textTheme.headlineSmall),const SizedBox(height:12),OutlinedButton.icon(onPressed:busy?null:openTrack,icon:const Icon(Icons.folder_open),label:const Text('Seleccionar audio')),if(trackCounting)...[const SizedBox(height:12),Text('CUENTA DE ENTRADA',style:Theme.of(context).textTheme.titleLarge?.copyWith(color:Theme.of(context).colorScheme.primary)),const SizedBox(height:8),countBeatDisplay(),const SizedBox(height:8),Text('Restan ${time(Duration(milliseconds:(((player.duration??Duration.zero)-pos).inMilliseconds/trackSpeed).round()))}'),LinearProgressIndicator(value:player.duration==null||player.duration==Duration.zero?0:(pos.inMilliseconds/player.duration!.inMilliseconds).clamp(0.0,1.0).toDouble())]else...[Slider(min:0,max:math.max(1,d.inMilliseconds).toDouble(),value:loaded?pos.inMilliseconds.clamp(0,math.max(1,d.inMilliseconds)).toDouble():0,onChanged:busy||d.inMilliseconds==0?null:(v)=>player.seek(Duration(milliseconds:v.round()))),Text('${time(loaded?pos:Duration.zero)} / ${time(d)}')],Wrap(spacing:8,runSpacing:8,children:[FilledButton.icon(onPressed:trackPath==null||busy?null:()=>playTrack(),icon:Icon(loaded&&player.playing?Icons.pause:Icons.play_arrow),label:Text(loaded&&player.playing?'Pausar':'Reproducir')),OutlinedButton.icon(onPressed:trackPath==null||busy?null:()=>playTrack(fromStart:true),icon:const Icon(Icons.restart_alt),label:const Text('Desde el inicio'))]),if(!trackCounting&&!busy)slider('Velocidad',trackSpeed,.5,2,(v){trackSpeed=v;if(active=='Pista local')unawaited(player.setSpeed(v).catchError((Object e){message('$e');}));},suffix:'×'),sw('Repetir pista',trackLoop,(v){trackLoop=v;if(loaded&&!trackCounting&&!busy)unawaited(player.setLoopMode(v?LoopMode.one:LoopMode.off).catchError((Object e){message('$e');}));}),const SizedBox(height:12),const Divider(),Text('Loop A–B',style:Theme.of(context).textTheme.titleMedium),Text('A: ${pointA==null?'—':time(pointA!)} · B: ${pointB==null?'—':time(pointB!)}'),Wrap(spacing:8,runSpacing:8,children:[OutlinedButton(onPressed:loaded&&!trackCounting&&d>Duration.zero?()=>setState((){pointA=player.position;if(pointB!=null&&pointB!<=pointA!){pointB=null;abLoop=false;}}):null,child:const Text('Marcar A')),OutlinedButton(onPressed:loaded&&!trackCounting&&pointA!=null&&player.position>(pointA!+const Duration(milliseconds:200))&&player.position<d?()=>setState(()=>pointB=player.position):null,child:const Text('Marcar B')),TextButton(onPressed:()=>setState((){abLoop=false;pointA=null;pointB=null;}),child:const Text('Limpiar'))]),SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Repetir fragmento'),value:abLoop,onChanged:pointA!=null&&pointB!=null?(v)=>setState(()=>abLoop=v):null),const Text('El loop A–B usa la posición del reproductor; precisión aproximada.'),const Text('Formatos y conservación de tono dependen del backend del sistema.')]),panel('CUENTA DE ENTRADA',[const Text('Escucha los pulsos antes de que empiece la pista. La cuenta no se repite con el loop.'),const SizedBox(height:12),choose('Compases de entrada',trackCountBars,List.generate(9,(i)=>i),(v)=>trackCountBars=v,label:(v)=>v==0?'Desactivada':v==1?'1 compás':'$v compases'),slider('Tempo de entrada',trackBpm.toDouble(),10,400,(v)=>trackBpm=v.round(),divisions:390),grid([choose('Pulsos',trackBeats,List.generate(12,(i)=>i+1),(v)=>trackBeats=v),choose('Denominador',trackDen,[2,4,8,16],(v)=>trackDen=v)],min:125),Text('Duración: ${(60/trackBpm*trackBeats*4/trackDen*trackCountBars).toStringAsFixed(2)} s'),OutlinedButton(onPressed:()=>edit((){trackBpm=bpm;trackBeats=beats;trackDen=den;}),child:const Text('Usar ajustes del metrónomo')),const SizedBox(height:8),const Text('El tempo se configura manualmente para coincidir con la canción. Los ajustes se usan al iniciar desde cero.')])]);}
 Widget progress()=>grid([panel('PRÁCTICA',[Text('${(totalSeconds+stopwatch.elapsed.inSeconds)~/60} min',style:Theme.of(context).textTheme.displayMedium),const Text('Tiempo de reproducción (aproximado)'),Text('$sessions sesiones generadas'),Text('Aciertos auditivos: $correct / $answers'),LinearProgressIndicator(value:answers==0?0:correct/answers),const SizedBox(height:12),const Text('Los datos se guardan en el dispositivo. No mide todavía el rendimiento acústico del instrumento.')]),panel('PRECISIÓN TÁCTIL',[Text(rhythmErrors.isEmpty?'Sin mediciones':'${(rhythmErrors.reduce((a,b)=>a+b)/rhythmErrors.length).toStringAsFixed(1)} ms',style:Theme.of(context).textTheme.headlineLarge),const Text('Error medio respecto al intervalo objetivo, en esta sesión.')])]);
 Widget screen()=>switch(page){0=>buildHome(),1=>tuner(),2=>metronome(),3=>trainer(),4=>rhythm(),5=>jam(),6=>harmony(),7=>earPage(),8=>tracks(),_=>progress()};
 void nav(int i){if(page==1&&i!=1)unawaited(stopMic());setState(()=>page=i);}
 @override Widget build(BuildContext context){final wide=MediaQuery.sizeOf(context).width>=850;final navigation=List.generate(names.length,(i)=>ListTile(leading:Icon(icons[i]),title:Text(names[i]),selected:page==i,onTap:(){nav(i);if(!wide)Navigator.pop(context);}));return Scaffold(appBar:AppBar(title:Text('TEMPOFORGE  /  ${names[page]}'),actions:[if(!wide)IconButton(onPressed:()=>nav(2),icon:const Icon(Icons.timer_outlined),tooltip:'Metrónomo')]),drawer:wide?null:Drawer(child:SafeArea(child:ListView(children:[const Padding(padding:EdgeInsets.all(20),child:Text('TEMPOFORGE',style:TextStyle(fontSize:24,fontWeight:FontWeight.bold))),...navigation]))),body:Row(children:[if(wide)SizedBox(width:215,child:ListView(children:navigation)),Expanded(child:Column(children:[Expanded(child:SingleChildScrollView(key:ValueKey(page),padding:const EdgeInsets.all(16),child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:1200),child:screen())))),if(active!='Sin audio')Material(color:const Color(0xff252e3c),child:SafeArea(top:false,child:ListTile(leading:IconButton(onPressed:busy?null:()async{if(active=='Pista local'){await playTrack();return;}if(nativeActive&&sessionJam!=null){await toggleSession(sessionJam!);return;}if(player.playing){await player.pause();}else{if(player.processingState==ProcessingState.completed)await player.seek(Duration.zero);unawaited(player.play().catchError((Object e){message('$e');}));}},icon:Icon(sessionPlaying?Icons.pause_circle:Icons.play_circle,size:32)),title:Text(active),subtitle:Text(trackCounting?'Cuenta de entrada · ${time(pos)}':time(pos)),trailing:IconButton(onPressed:busy?null:stopAudio,icon:const Icon(Icons.stop)))))]))]));}
}
Pitch? _pitchWorker(Map<String,Object> args)=>detectPitch(args['samples'] as List<double>,reference:args['ref'] as double);

Uint8List _countWorker(Map<String,num> a)=>renderTrackCountIn(bpm:a['bpm']!.toInt(),beats:a['beats']!.toInt(),denominator:a['den']!.toInt(),bars:a['bars']!.toInt(),playbackSpeed:a['speed']!.toDouble());

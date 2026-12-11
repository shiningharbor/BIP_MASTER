import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:tempo_forge/music.dart';
SessionConfig cfg({int bpm=120,int bars=4,String mode='Fijo',int countIn=0,int beats=4,int den=4,int mixed=0})=>SessionConfig(bpm:bpm,beats:beats,denominator:den,subdivision:1,bars:bars,seed:17,key:0,pattern:patternFor('Rock'),chords:progressions['Pop I–V–vi–IV']!,accents:[2,1,1,1],mode:mode,countIn:countIn,mixedBeats:mixed);
void main(){
 test('C major and transposition',(){expect(const Chord(4,'7').name(0),'G7');expect(const Chord(5,'m').name(2),'Bm');expect(const Chord(0,'').pitches(0),[60,64,67]);});
 test('sample accurate timeline at 120 BPM',(){final t=makeTimeline(cfg());expect(t[0].end,88200);expect(t.last.end,352800);expect(t.map((x)=>x.chord.name(x.key)).toList(),['C','G','Am','F']);});
 test('fractional timing does not accumulate rounding',(){final t=makeTimeline(cfg(bpm:137,bars:32));expect(t.last.end,(sampleRate*60/137*4*32).round());});
 test('count-in and alternating 7/8 and 5/8',(){final t=makeTimeline(cfg(countIn:1,beats:7,den:8,mixed:5));expect(t.first.intro,true);expect(t.map((x)=>x.beats).toList(),[7,7,5,7,5]);});
 test('seeded chaos reproducible',(){final a=makeTimeline(cfg(mode:'Caos'));final b=makeTimeline(cfg(mode:'Caos'));expect(a.map((x)=>x.chord.name(x.key)),b.map((x)=>x.chord.name(x.key)));});
 test('WAV header and sample size',(){final x=renderSession(cfg(bars:1));expect(String.fromCharCodes(x.wav.take(4)),'RIFF');expect(ByteData.sublistView(x.wav).getUint32(40,Endian.little),88200*2);expect(x.wav.length,44+88200*2);});
 test('A4 pitch estimation',(){final samples=List.generate(4096,(i)=>.4*math.sin(2*math.pi*440*i/sampleRate));final p=detectPitch(samples);expect(p, isNotNull);expect(p!.midi,69);expect(p.frequency,closeTo(440,1));});
 test('silence yields no pitch',(){expect(detectPitch(List.filled(4096,0.0)),isNull);});
 test('grooves and blues length',(){for(final name in grooves.keys){expect(patternFor(name).length,6);expect(patternFor(name).every((x)=>x.length==16),true);}expect(progressions['Blues 12 compases']!.fold<int>(0,(s,c)=>s+c.bars),12);});
 test('chord JSON round trip',(){const c=Chord(6,'7',accidental:-1,bars:2);expect(Chord.fromJson(c.toJson()).toJson(),c.toJson());});
 test('post-punk grooves and minor progression',(){
  final styles=grooves.keys.where((k)=>k.startsWith('Post-punk')).toList();
  expect(styles.length,3);expect(styles.map((k)=>grooves[k].toString()).toSet().length,3);
  expect(progressions['Post-punk menor']!.map((c)=>c.name(0)).toList(),['Cm','A♭','E♭','B♭']);
 });
 test('live remapping preserves musical position across tempo changes',(){
  final old=makeTimeline(cfg(bpm:120));final next=makeTimeline(cfg(bpm:60));
  expect(remapPosition(const Duration(milliseconds:2500),old,next),const Duration(seconds:5));
 });
 test('live remapping does not restart count-in when editing a playing session',(){
  final old=makeTimeline(cfg(countIn:1));final next=makeTimeline(cfg(countIn:2));
  expect(remapPosition(const Duration(milliseconds:2500),old,next),const Duration(milliseconds:4500));
 });
 test('live remapping wraps shortened session safely',(){
  final old=makeTimeline(cfg(bars:4));final next=makeTimeline(cfg(bars:1));
  expect(remapPosition(const Duration(milliseconds:6500),old,next),const Duration(milliseconds:500));
 });
 test('track count-in duration and accents',(){
  final wav=renderTrackCountIn(bpm:120,beats:4,denominator:4,bars:2);
  final bytes=ByteData.sublistView(wav);expect(bytes.getUint32(40,Endian.little),sampleRate*4*2);
  for(var i=0;i<8;i++){
   final start=44+i*(sampleRate~/2)*2;
   expect(List.generate(200,(j)=>bytes.getInt16(start+j*2,Endian.little)).any((v)=>v!=0),true);
  }
  expect(bytes.getInt16(44+(sampleRate~/4)*2,Endian.little),0);
 });
 test('track count-in follows actual playback speed and odd meter',(){
  final wav=renderTrackCountIn(bpm:120,beats:7,denominator:8,bars:2,playbackSpeed:1.5);
  expect(ByteData.sublistView(wav).getUint32(40,Endian.little),(sampleRate*5.25).round()*2);
 });
 test('track count-in rejects excessive allocation',(){
  expect(()=>renderTrackCountIn(bpm:10,beats:12,denominator:2,bars:8,playbackSpeed:2),throwsArgumentError);
 });

 test('modal circular progression adapts actual roots and chord qualities',(){
  expect(modalProgression('Mayor','Circular').map((c)=>c.name(0)),['C','G','Am','F']);
  expect(modalProgression('Menor natural','Circular').map((c)=>c.name(0)),['Cm','Gm','A♭','Fm']);
  expect(modalProgression('Menor natural','Oscura').map((c)=>c.name(9)),['Am','F','C','G']);
  expect(scaleChord('Dórico',3).name(2),'G');
 });
 test('all nine modes construct exact diatonic triads and sevenths',(){
  for(final mode in jamModes){final sc=scaleModes[mode]!;for(var d=0;d<7;d++){for(final seventh in [false,true]){
   final c=scaleChord(mode,d,seventh:seventh);expect(c.root(0),sc[d]);
   final expected=List.generate(seventh?4:3,(j)=>sc[(d+2*j)%7]);
   expect(c.pitches(0).map((n)=>n%12),expected);
  }}}
 });
 test('random diatonic in minor respects notes',(){
  final plan=makeTimeline(jamCfg(tonality:'Menor natural',mode:'Diatónico'));
  for(final b in plan){expect(b.tonality,'Menor natural');expect(b.chord.pitches(b.key).every((n)=>scaleModes[b.tonality]!.contains((n-b.key)%12)),true);}
 });
 test('modulation changes key at configured interval',(){
  final t=makeTimeline(jamCfg(tonality:'Menor natural',mode:'Modulación',modEvery:2));
  expect(t[0].key,t[1].key);expect(t[2].key,isNot(t[1].key));expect(t[1].chord.quality,'7');expect(t[2].tonality,'Menor natural');
 });
 test('chaos with rhythmic variations is deterministic',(){
  final a=makeTimeline(jamCfg(mode:'Caos',chaosRhythm:true));final b=makeTimeline(jamCfg(mode:'Caos',chaosRhythm:true));
  List<String> signature(List<BarInfo> t)=>t.map((v)=>'${v.key}/${v.tonality}/${v.groove}/${v.beats}/${v.bpm}/${v.chord.name(v.key)}').toList();
  expect(signature(a),signature(b));expect(a.every((v)=>[3,4,5,7].contains(v.beats)&&grooves.containsKey(v.groove)),true);
 });
 test('event plan is ordered and independent of mixer gain',(){
  final a=makeMusicPlan(jamCfg(drums:0));final b=makeMusicPlan(jamCfg(drums:1));
  List<String> sig(MusicPlan p)=>p.events.expand((r)=>r.map((e)=>'${e.frame}/${e.type}/${e.midi}/${e.channel}/${e.strength}')).toList();
  expect(sig(a),sig(b));expect(a.events.first.any((e)=>e.channel==3),true);
  for(var i=0;i<a.timeline.length;i++){final length=a.timeline[i].end-a.timeline[i].start;final row=a.events[i];expect(row.every((e)=>e.frame>=0&&e.frame<length),true);for(var j=1;j<row.length;j++){expect(row[j].frame>=row[j-1].frame,true);}}
 });
 test('intro contains only the count-in clicks',(){
  final p=makeMusicPlan(jamCfg(countIn:1));expect(p.timeline.first.intro,true);expect(p.events.first.length,4);expect(p.events.first.every((e)=>e.channel<=2),true);expect(p.events.first.first.channel,2);
 });
 test('arrangement variants and drum fill produce independent events',(){
  final p=makeMusicPlan(jamCfg(fill:2,kit:'Vintage',bass:'Octavas',keys:'Pad'));
  expect(p.events.first.any((e)=>e.type=='pad'),true);expect(p.events.first.any((e)=>e.type=='kickV'),true);
  final bass=p.events.first.where((e)=>e.type=='bass').toList();expect(bass.length,8);expect(bass[1].midi-bass[0].midi,12);
  expect(p.events[1].where((e)=>e.channel==3&&e.frame>(p.timeline[1].end-p.timeline[1].start)*.74).length,greaterThan(p.events[0].where((e)=>e.channel==3&&e.frame>(p.timeline[0].end-p.timeline[0].start)*.74).length));
 });
 test('rack adds independent guitar and ambience and retains harmonic pitches',(){
  final c=SessionConfig(bpm:120,beats:4,denominator:4,subdivision:1,bars:1,seed:1,key:0,pattern:patternFor('Rock'),chords:[const Chord(0,'')],accents:[2,1,1,1],band:true,rack:true,guitarInstrument:'mutedGuitar',padInstrument:'strings',guitarVol:0,padVol:.25);
  final p=makeMusicPlan(c);final es=p.events.first;
  expect(es.where((e)=>e.channel==7).every((e)=>e.type=='mutedGuitar'&&[0,4,7].contains(e.midi%12)),true);
  expect(es.where((e)=>e.channel==7).length,12);expect(es.where((e)=>e.channel==8).length,3);
  expect(es.where((e)=>e.channel==8).every((e)=>e.type=='strings'),true);
  expect(mixGains(c)[7],0);expect(mixGains(c)[8],.25);expect(renderSession(c).wav.length,44+88200*2);
 });

}
SessionConfig jamCfg({String tonality='Mayor',String mode='Fijo',bool chaosRhythm=false,int modEvery=4,int countIn=0,int fill=0,String kit='Studio',String bass='Auto',String keys='Acordes',double drums=.65})=>SessionConfig(bpm:120,beats:4,denominator:4,subdivision:1,bars:8,seed:17,key:0,pattern:patternFor('Rock'),chords:modalProgression(tonality,'Circular'),accents:[2,1,1,1],mode:mode,countIn:countIn,tonality:tonality,chaosRhythm:chaosRhythm,modulationEvery:modEvery,fillEvery:fill,kit:kit,bassStyle:bass,keysStyle:keys,drumsVol:drums,band:true);

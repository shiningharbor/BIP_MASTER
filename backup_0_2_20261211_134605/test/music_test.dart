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
}

import 'dart:math' as math;
import 'dart:typed_data';

const sampleRate = 44100;
const notes = ['C','C♯','D','E♭','E','F','F♯','G','A♭','A','B♭','B'];
const scaleModes = <String,List<int>>{
  'Mayor':[0,2,4,5,7,9,11], 'Menor natural':[0,2,3,5,7,8,10],
  'Menor armónica':[0,2,3,5,7,8,11], 'Menor melódica':[0,2,3,5,7,9,11],
  'Dórico':[0,2,3,5,7,9,10], 'Frigio':[0,1,3,5,7,8,10],
  'Lidio':[0,2,4,6,7,9,11], 'Mixolidio':[0,2,4,5,7,9,10],
  'Locrio':[0,1,3,5,6,8,10], 'Pentatónica mayor':[0,2,4,7,9],
  'Pentatónica menor':[0,3,5,7,10], 'Blues':[0,3,5,6,7,10],
};
const qualities = <String,List<int>>{'':[0,4,7],'m':[0,3,7],'7':[0,4,7,10], 'maj7':[0,4,7,11],'m7':[0,3,7,10],'dim':[0,3,6],'dim7':[0,3,6,9],'m7♭5':[0,3,6,10],'aug':[0,4,8],'sus2':[0,2,7],'sus4':[0,5,7],'maj9':[0,4,7,11,14],'m9':[0,3,7,10,14],'9':[0,4,7,10,14],'13':[0,4,7,10,14,21],'mMaj7':[0,3,7,11],'augMaj7':[0,4,8,11],'dimMaj7':[0,3,6,11]};
const roman=['I','II','III','IV','V','VI','VII'];
const degreeOffsets=[0,2,4,5,7,9,11];
const midiRef=69;
double hz(int midi, [double a=440]) => a*math.pow(2,(midi-midiRef)/12).toDouble();
String midiName(int midi) => '${notes[midi%12]}${midi~/12-1}';
class Chord {
  final int degree, accidental, bars;
  final String quality;
  const Chord(this.degree,this.quality,{this.accidental=0,this.bars=1});
  int root(int key) => (key+degreeOffsets[degree]+accidental)%12;
  String name(int key) => '${notes[root(key)]}$quality';
  String get label {
    final minor=quality.startsWith('m')&&!quality.startsWith('maj')||quality.startsWith('dim');
    final numeral=minor?roman[degree].toLowerCase():roman[degree];
    final suffix=switch(quality){'m'=>'','m7'=>'7','m9'=>'9','mMaj7'=>'maj7','m7♭5'=>'ø7','dim'=>'°','dim7'=>'°7','dimMaj7'=>'°maj7','aug'=>'+','augMaj7'=>'+maj7',_=>quality};
    return '${accidental==-1?'♭':accidental==1?'♯':''}$numeral$suffix';
  }
  List<int> pitches(int key) => qualities[quality]!.map((i)=>60+root(key)+i).toList();
  Map<String,dynamic> toJson()=>{'degree':degree,'quality':quality,'accidental':accidental,'bars':bars};
  factory Chord.fromJson(Map<String,dynamic> j)=>Chord(j['degree'] as int,j['quality'] as String,accidental:j['accidental'] as int,bars:j['bars'] as int);
}
const progressions = <String,List<Chord>>{
 'Pop I–V–vi–IV':[Chord(0,''),Chord(4,''),Chord(5,'m'),Chord(3,'')],
 'Jazz ii–V–I':[Chord(1,'m7'),Chord(4,'7'),Chord(0,'maj7')],
 'Neo soul':[Chord(0,'maj9'),Chord(5,'m9'),Chord(1,'m9'),Chord(4,'13')],
 'Rock I–IV–V':[Chord(0,''),Chord(3,''),Chord(4,'')],
 'Blues 12 compases':[Chord(0,'7',bars:4),Chord(3,'7',bars:2),Chord(0,'7',bars:2),Chord(4,'7'),Chord(3,'7'),Chord(0,'7'),Chord(4,'7')],
 'Menor / flamenco':[Chord(0,'m'),Chord(6,'',accidental:-1),Chord(5,'',accidental:-1),Chord(4,'')],
 'Post-punk menor':[Chord(0,'m'),Chord(5,'',accidental:-1),Chord(2,'',accidental:-1),Chord(6,'',accidental:-1)],
 'Funk dórico':[Chord(0,'m7',bars:2),Chord(3,'7',bars:2)],
};
const jamModes=['Mayor','Menor natural','Menor armónica','Menor melódica','Dórico','Frigio','Lidio','Mixolidio','Locrio'];
/// Chords retain the existing major-reference degree + accidental storage format.
Chord scaleChord(String mode,int degree,{bool seventh=false,int bars=1}){
 final sc=scaleModes[mode]!;
 if(sc.length!=7||degree<0||degree>6)throw ArgumentError('Escala heptatónica requerida');
 int at(int i)=>sc[i%7]+12*(i~/7);
 final root=at(degree);final intervals=[0,at(degree+2)-root,at(degree+4)-root,if(seventh)at(degree+6)-root];
 final q=qualities.entries.where((e)=>e.value.length==intervals.length&&List.generate(intervals.length,(i)=>e.value[i]==intervals[i]).every((v)=>v));
 // Some uncommon sevenths (e.g. minor-major) need explicit additional qualities.
 return Chord(degree,q.isEmpty?(intervals[1]==3?'m':''):q.first.key,accidental:root-degreeOffsets[degree],bars:bars);
}
List<Chord> modalProgression(String mode,String style){
 final degrees=switch(style){'Cadencia'=>[1,4,0,0],'Oscura'=>[0,5,2,6],'Circular'=>[0,4,5,3],'Vamp'=>[0,3],_=>[0,3,4,0]};
 return degrees.map((d)=>scaleChord(mode,d,seventh:style=='Cadencia',bars:style=='Vamp'?2:1)).toList();
}
const jamProgressions=['Circular','Oscura','Cadencia','Vamp','Clásica'];
const instruments=['Bombo','Caja','Hi-hat','Hat abierto','Palmas','Percusión'];
// Original one-bar step patterns; each list contains step indices (0..15).
const grooves=<String,List<List<int>>>{
 'Gothic rock':[[0,2,8,10,14],[4,12],[0,2,4,6,8,10,12,14],[15],[],[7]],
 'Coldwave':[[0,4,8,11],[4,12],[0,2,6,8,10,14],[6,14],[4,12],[]],
 'Shoegaze':[[0,6,8,10],[4,12],[0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15],[7,15],[],[]],
 'New wave':[[0,4,7,8,12],[4,12],[0,2,4,6,8,10,12,14],[2,10],[4,12],[]],
 'Disco':[[0,4,8,12],[4,12],[0,2,4,6,8,10,12,14],[2,6,10,14],[4,12],[]],
 'Garage rock':[[0,3,8,11],[4,12],[0,2,4,6,8,10,12,14],[14],[],[]],
 'Rock':[[0,8],[4,12],[0,2,4,6,8,10,12,14],[],[],[]],
 'Post-punk · Motorik':[[0,4,8,12],[4,12],[0,2,4,6,8,10,12,14],[14],[],[]],
 'Post-punk · Darkwave':[[0,3,8,10],[4,12],[0,2,4,6,8,10,12,14],[6,14],[12],[]],
 'Post-punk · Driving':[[0,2,6,8,11,14],[4,12],[0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15],[14],[],[]],
 'Funk':[[0,3,6,8,10,15],[4,12],[0,2,3,4,6,7,8,10,12,14,15],[11],[],[]],
 'Hip hop':[[0,7,10],[4,12],[0,2,4,6,8,10,12,14],[],[12],[]],
 'House':[[0,4,8,12],[4,12],[0,4,8,12],[2,6,10,14],[4,12],[]],
 'Reggae':[[8],[8],[2,6,10,14],[],[],[3,7,11,15]],
 'Bossa (estudio)':[[0,6,8,14],[2,7,10,15],[0,2,4,6,8,10,12,14],[],[],[0,3,6,10,12]],
 'Latin (estudio)':[[0,6,10],[4,12],[0,2,4,6,8,10,12,14],[],[],[0,3,6,10,12]],
 'Jazz (estudio)':[[0,8],[4,12],[0,4,7,8,12,15],[],[],[4,12]],
 'Metal':[[0,2,4,6,8,9,10,11,12,14],[4,12],[0,2,4,6,8,10,12,14],[],[],[]],
 'Pop':[[0,6,8,11],[4,12],[0,2,4,6,8,10,12,14],[14],[4,12],[]],
 'Trap':[[0,7,10,14],[8],[0,2,4,6,8,10,12,13,14,15],[],[],[]],
 'Blues (shuffle)':[[0,8],[4,12],[0,3,4,7,8,11,12,15],[],[],[]],
};
List<List<bool>> patternFor(String name)=>grooves[name]!.map((row)=>List.generate(16,row.contains)).toList();
class SessionConfig {
  final int bpm, beats, denominator, subdivision, bars, seed, polyA, polyB, polyMeter, gapOn, gapOff, speedStep, speedEvery, maxBpm, countIn, key, mixedBeats;
  final double swing, humanize, mute, ramp, clickVol, subVol, accentVol, drumsVol, bassVol, pianoVol, guitarVol, padVol;
  final String bassInstrument, keysInstrument, guitarInstrument, padInstrument;
  final bool rack;
  final String mode, sound, groove, tonality, bassStyle, keysStyle, kit;
  final int fillEvery, modulationEvery; final double intensity;
  final bool metronome, band, chaosRhythm;
  final List<int> accents;
  final List<List<bool>> pattern;
  final List<Chord> chords;
  const SessionConfig({required this.bpm,required this.beats,required this.denominator,required this.subdivision,required this.bars,required this.seed,required this.key,required this.pattern,required this.chords,required this.accents,this.polyA=0,this.polyB=0,this.polyMeter=0,this.gapOn=0,this.gapOff=0,this.speedStep=0,this.speedEvery=4,this.maxBpm=400,this.countIn=0,this.mixedBeats=0,this.swing=0,this.humanize=0,this.mute=0,this.ramp=0,this.clickVol=.65,this.subVol=.3,this.accentVol=.9,this.drumsVol=.65,this.bassVol=.45,this.pianoVol=.3,this.guitarVol=.4,this.padVol=.25,this.rack=false,this.bassInstrument='bass',this.keysInstrument='piano',this.guitarInstrument='guitar',this.padInstrument='pad',this.mode='Fijo',this.sound='Digital',this.groove='Rock',this.tonality='Mayor',this.bassStyle='Auto',this.keysStyle='Acordes',this.kit='Studio',this.fillEvery=0,this.modulationEvery=4,this.intensity=.7,this.chaosRhythm=false,this.metronome=true,this.band=false});
}
class BarInfo {
  final int start,end,key,bpm,beats;
  final Chord chord;
  final String tonality, groove;
  final bool intro;
  const BarInfo(this.start,this.end,this.key,this.bpm,this.beats,this.chord,{this.intro=false,this.tonality='Mayor',this.groove='Rock'});
}
class RenderedSession {
  final Uint8List wav;
  final List<BarInfo> timeline;
  const RenderedSession(this.wav,this.timeline);
}
const diatonic=[Chord(0,''),Chord(1,'m'),Chord(2,'m'),Chord(3,''),Chord(4,''),Chord(5,'m'),Chord(6,'dim')];
List<BarInfo> makeTimeline(SessionConfig c){
  final random=math.Random(c.seed); final result=<BarInfo>[]; double pos=0;
  var key=c.key; var tonality=c.tonality; var pendingShift=7; final modEvery=math.max(2,c.modulationEvery); var nextChord=0; var remaining=0; var current=c.chords.first;
  for(var i=-c.countIn;i<c.bars;i++){
    final intro=i<0; final j=math.max(0,i); var meter=!intro&&c.mixedBeats>0&&i.isOdd?c.mixedBeats:c.beats;
    var groove=c.groove;
    var bpm=(c.bpm+c.speedStep*(j~/math.max(1,c.speedEvery))+c.ramp*j).round().clamp(10,math.max(c.bpm,c.maxBpm)).toInt();
    if(!intro){
      if(c.mode=='Modulación'&&i>0&&i%modEvery==0){key=(key+pendingShift)%12;nextChord=0;remaining=0;}
      if(c.mode=='Caos'){if(c.chaosRhythm){groove=grooves.keys.elementAt(random.nextInt(grooves.length));meter=[3,4,5,7][random.nextInt(4)];}key=random.nextInt(12);tonality=jamModes[random.nextInt(jamModes.length)];current=Chord(random.nextInt(7),qualities.keys.elementAt(random.nextInt(qualities.length)),accidental:random.nextInt(3)-1);bpm=(bpm+random.nextInt(31)-15).clamp(10,400).toInt();}
      else if(c.mode=='Diatónico'){current=scaleChord(tonality,random.nextInt(7));}
      else if(c.mode=='Armonizado'||c.mode=='Modulación'){
        // Functional/modal sequence. Applied dominants may be outside the scale.
        final step=c.mode=='Modulación'?i%modEvery:i%4;
        current=scaleChord(tonality,step==0?0:step==1?(random.nextBool()?1:3):step==2?4:0,seventh:true);
        if(c.mode=='Armonizado'&&step==2&&(tonality=='Mayor'||tonality.startsWith('Menor')))current=const Chord(4,'7');
        if(c.mode=='Modulación'&&step==modEvery-1&&i+1<c.bars){pendingShift=random.nextBool()?7:5;current=pendingShift==7?const Chord(1,'7'):const Chord(0,'7');}
      } else {if(remaining==0){current=c.chords[nextChord%c.chords.length];nextChord++;remaining=current.bars;}remaining--;}
    }
    final start=pos.round();pos+=sampleRate*60/bpm*meter*4/c.denominator;
    result.add(BarInfo(start,pos.round(),key,bpm,meter,current,intro:intro,tonality:tonality,groove:groove));
  }return result;
}
Uint8List pcmWav(Float32List pcm){
 final b=ByteData(44+pcm.length*2);void txt(int o,String s){for(var i=0;i<s.length;i++){b.setUint8(o+i,s.codeUnitAt(i));}}
 txt(0,'RIFF');b.setUint32(4,b.lengthInBytes-8,Endian.little);txt(8,'WAVE');txt(12,'fmt ');b.setUint32(16,16,Endian.little);b.setUint16(20,1,Endian.little);b.setUint16(22,1,Endian.little);b.setUint32(24,sampleRate,Endian.little);b.setUint32(28,sampleRate*2,Endian.little);b.setUint16(32,2,Endian.little);b.setUint16(34,16,Endian.little);txt(36,'data');b.setUint32(40,pcm.length*2,Endian.little);
 for(var i=0;i<pcm.length;i++){b.setInt16(44+2*i,(pcm[i].clamp(-1.0,1.0)*32767).round(),Endian.little);}return b.buffer.asUint8List();
}

/// A normalized musical event, independent of mix gain and audio output.
class MusicEvent {
 final int frame,midi,channel;final String type;final double strength;
 const MusicEvent(this.frame,this.type,this.midi,this.strength,this.channel);
}
class MusicPlan {
 final List<BarInfo> timeline;final List<List<MusicEvent>> events;
 const MusicPlan(this.timeline,this.events);
}
List<double> mixGains(SessionConfig c)=>[c.clickVol,c.subVol,c.accentVol,c.drumsVol,c.bassVol,c.pianoVol,1,c.guitarVol,c.padVol];
MusicPlan makeMusicPlan(SessionConfig c){
 final timeline=makeTimeline(c);final random=math.Random(c.seed+1);
 final events=List.generate(timeline.length,(_)=><MusicEvent>[]);
 var index=0;
 void add(int at,String type,int midi,double strength,int channel,BarInfo b){events[index].add(MusicEvent(at-b.start,type,midi,strength,channel));}
 int event(BarInfo b,double fraction,{bool human=false}){final jitter=human?((random.nextDouble()*2-1)*c.humanize*sampleRate/1000).round():0;return (b.start+(b.end-b.start)*fraction+jitter).round().clamp(b.start,b.end-1).toInt();}
 for(var i=0;i<timeline.length;i++){
   index=i;final b=timeline[i];final bar=i-c.countIn;final gap=!b.intro&&c.gapOn>0&&c.gapOff>0&&bar%(c.gapOn+c.gapOff)>=c.gapOn;
   if((c.metronome||b.intro)&&!gap){
     for(var beat=0;beat<b.beats;beat++){final accent=b.intro?(beat==0?2:1):c.accents[beat%c.accents.length];
       for(var s=0;s<(b.intro?1:c.subdivision);s++){
         if(!b.intro&&(accent==0||random.nextDouble()<c.mute))continue;
         final offset=(s+(s.isOdd?c.swing:0))/c.subdivision;
         add(event(b,(beat+offset)/b.beats,human:!b.intro),c.sound,s==0?(accent==2?90:82):76,1,s==0?(accent==2?2:0):1,b);
       }
     }
   }
   if(!b.intro&&!gap&&c.polyA>0&&c.polyB>0){for(var j=0;j<c.polyA;j++){add(event(b,j/c.polyA),'Madera',87,.28,6,b);}for(var j=0;j<c.polyB;j++){add(event(b,j/c.polyB),'Suave',72,.28,6,b);}}
   if(!b.intro&&!gap&&c.polyMeter>0){ // independent count across the whole timeline
     final unit=(b.end-b.start)/b.beats;final before=timeline.take(i).where((x)=>!x.intro).fold<int>(0,(sum,x)=>sum+x.beats);
     for(var j=0;j<b.beats;j++){if((before+j)%c.polyMeter==0)add(b.start+(j*unit).round(),'Madera',95,.4,6,b);}
   }
   if(c.band&&!b.intro){
     const types=['kick','snare','hat','open','clap','perc'];
     final kitSuffix=c.kit=='Vintage'?'V':c.kit=='Electro'?'E':'';
     final pattern=b.groove==c.groove?c.pattern:patternFor(b.groove);
     final fill=c.fillEvery>0&&(bar+1)%c.fillEvery==0;
     for(var row=0;row<pattern.length;row++){
       final steps=pattern[row];for(var s=0;s<steps.length;s++){
         final fraction=(s+(s.isOdd?c.swing:0))/steps.length;
         if(steps[s]&&!(fill&&row==1&&fraction>=.75))add(event(b,fraction,human:true),types[row]+kitSuffix,36,(row == 0 ? 0.70 : 0.45)*(.65+c.intensity*.5),3,b);
       }
     }
     if(fill){for(var j=0;j<4;j++){add(event(b,.75+j/16), (j.isEven?'snare':'perc')+kitSuffix,36,.4+j*.08,3,b);}}
     final root=36+b.chord.root(b.key);
     final intervals=qualities[b.chord.quality]!;
     final fifth=intervals.length>2?intervals[2]:7;
     final style=c.bassStyle=='Auto'?(b.groove.startsWith('Post-punk')||['Gothic rock','Coldwave','New wave','Shoegaze'].contains(b.groove)?'Corcheas':'Raíz y quinta'):c.bassStyle;
     final n=style=='Corcheas'||style=='Octavas'||style=='Sincopado'?b.beats*2:b.beats;
     for(var j=0;j<n;j++){
       if(style=='Sincopado'&&j%4==1)continue;
       final pitch=root+(style=='Octavas'&&j.isOdd?12:style=='Walking'?intervals[j%intervals.length]:style=='Corcheas'&&j%8==7?fifth:style=='Raíz y quinta'&&j%4==2?fifth:0);
       add(event(b,j/n),c.rack?c.bassInstrument:'bass',pitch,(j.isEven ? 0.62 : 0.43)*(.75+c.intensity*.35),4,b);
     }
     final chord=b.chord.pitches(b.key);
     if(c.keysStyle=='Arpegio'){
       for(var j=0;j<b.beats*2;j++){add(event(b,j/(b.beats*2)),c.rack?c.keysInstrument:'piano',chord[j%chord.length],.45,5,b);}
     }else if(c.keysStyle=='Pad'){
       for(final m in chord){add(event(b,0),c.rack?c.keysInstrument:'pad',m,.8/chord.length,5,b);}
     }else{
       for(var j=0;j<b.beats;j+=c.keysStyle=='Contratiempo'?1:2){final f=(j+(c.keysStyle=='Contratiempo' ? 0.5 : 0))/b.beats;for(final m in chord){add(event(b,f),c.rack?c.keysInstrument:'piano',m,1/chord.length,5,b);}}
     }
     if(c.rack){
       // Chord tones in a guitar-friendly register, with short staggered attacks.
       final guitarChord=chord.take(4).map((n)=>n>=72?n-12:n).toList()..sort();
       for(var j=0;j<b.beats;j++){
         final off=(j+.5)/b.beats;
         for(var k=0;k<guitarChord.length;k++){
           final fraction=off+k*.012/b.beats;
           add(event(b,fraction),c.guitarInstrument,guitarChord[k],.65/guitarChord.length,7,b);
         }
       }
       for(final m in chord.take(4)){
         add(event(b,0),c.padInstrument,m,.65/math.min(4,chord.length),8,b);
       }
     }
   }
 }
 for(final row in events){row.sort((a,b)=>a.frame.compareTo(b.frame));}
 return MusicPlan(timeline,events);
}
RenderedSession renderSession(SessionConfig c){
 final plan=makeMusicPlan(c);final timeline=plan.timeline;final length=timeline.last.end;
 if(length>sampleRate*360)throw StateError('La sesión supera 6 minutos. Reduce compases o aumenta BPM.');
 final pcm=Float32List(length);final gains=mixGains(c);
 final cache=<String,Float32List>{};
 Float32List voice(String type,int midi){return cache.putIfAbsent('$type:$midi',(){
   final base=type.endsWith('V')||type.endsWith('E')?type.substring(0,type.length-1):type;
   final vintage=type.endsWith('V');final electro=type.endsWith('E');
   final seconds=switch(base){'kick'=>.18,'snare'=>.13,'hat'=>.045,'open'=>.22,'clap'=>.11,'perc'=>.12,'bass'||'bassPicked'=>.27,'piano'||'epiano'=>.38,'pad'||'strings'=>1.8,'guitar'||'mutedGuitar'=>.35,_=>.035};
   final out=Float32List((sampleRate*seconds).round());final f=hz(midi);final noise=math.Random(17+midi+type.length);
   for(var n=0;n<out.length;n++){
     final t=n/sampleRate;final phase=2*math.pi*f*t;final r=noise.nextDouble()*2-1;final attack=math.min(1.0,n/45);final tail=math.min(1.0,(out.length-n)/100);
     final x=switch(base){
       'kick'=>math.sin(2*math.pi*((electro?58:vintage?43:48)*t+2.3*(1-math.exp(-t*38))))*math.exp(-t*24),
       'snare'=>(r*.75+math.sin(2*math.pi*180*t)*.25)*math.exp(-t*36),
       'hat'||'open'=>r*math.sin(2*math.pi*7900*t)*math.exp(-t*(base=='hat'?95:24)),
       'clap'=>r*math.exp(-t*44)*(.65+.35*math.sin(2*math.pi*53*t)),
       'perc'=>math.sin(2*math.pi*510*t)*math.exp(-t*47),
       'bass'||'bassPicked'=>(math.sin(phase)+.22*math.sin(phase*2))*math.exp(-t*9),
       'pad'||'strings'=>(math.sin(phase)+.2*math.sin(phase*2))*math.min(1.0,t*8)*math.exp(-t*1.8),
       'piano'||'epiano'=>(math.sin(phase)+.28*math.sin(phase*2)+.12*math.sin(phase*3))*math.exp(-t*7),
       'guitar'||'mutedGuitar'=>(math.sin(phase)+.35*math.sin(2*phase)+.15*math.sin(3*phase))*math.exp(-t*(base=='mutedGuitar'?20:9)),
       'Madera'=>(math.sin(phase)+.35*math.sin(phase*2.8))*math.exp(-t*130),
       'Suave'=>math.sin(phase)*math.exp(-t*85),
       _=>math.sin(phase)*math.exp(-t*115),
     };out[n]=x*attack*tail*(vintage ? 0.82 : 1);
   }return out;
 });}
 for(var i=0;i<timeline.length;i++){
  final bar=timeline[i];for(final e in plan.events[i]){
   final vol=e.strength*gains[e.channel];if(vol<=0)continue;
   final v=voice(e.type,e.midi);final at=bar.start+e.frame;
   for(var n=0;n<v.length&&at+n<bar.end;n++){pcm[at+n]+=v[n]*vol;}
  }
 }
 return RenderedSession(pcmWav(pcm),timeline);
}

Uint8List renderTone(int midi,{double a=440,double seconds=1.3}){final pcm=Float32List((sampleRate*seconds).round());for(var i=0;i<pcm.length;i++){pcm[i]=.27*math.sin(2*math.pi*hz(midi,a)*i/sampleRate)*math.min(1.0,i/200)*math.min(1.0,(pcm.length-i)/500);}return pcmWav(pcm);}
class Pitch {final double frequency,cents;final int midi;const Pitch(this.frequency,this.cents,this.midi);}
Pitch? detectPitch(List<double> x,{double reference=440,int rate=sampleRate}){
 if(x.length<2048)return null;final mean=x.reduce((a,b)=>a+b)/x.length;final centered=x.map((v)=>v-mean).toList();final energy=centered.fold<double>(0,(a,b)=>a+b*b)/x.length;if(energy<.000035)return null;
 final maxLag=math.min(x.length~/2,rate~/40);final minLag=math.max(2,rate~/1500);final d=Float64List(maxLag+1);final count=x.length-maxLag;double sum=0;d[0]=1;
 for(var lag=1;lag<=maxLag;lag++){double diff=0;for(var i=0;i<count;i++){final v=centered[i]-centered[i+lag];diff+=v*v;}sum+=diff;d[lag]=sum==0?1:diff*lag/sum;}
 var best=-1;for(var lag=minLag;lag<maxLag;lag++){if(d[lag]<.15){while(lag+1<=maxLag&&d[lag+1]<d[lag]){lag++;}best=lag;break;}}
 if(best<0)return null;double refined=best.toDouble();if(best>0&&best<maxLag){final y0=d[best-1],y1=d[best],y2=d[best+1];final den=y0-2*y1+y2;if(den.abs()>1e-10)refined+=.5*(y0-y2)/den;}
 final f=rate/refined;final exact=69+12*math.log(f/reference)/math.ln2;final midi=exact.round();return Pitch(f,(exact-midi)*100,midi);
}

/// Preserve musical bar and fractional pulse position across a live rebuild.
Duration remapPosition(Duration position,List<BarInfo> old,List<BarInfo> next){
 if(old.isEmpty||next.isEmpty)return Duration.zero;
 final frame=position.inMicroseconds*sampleRate/1000000;
 var i=old.indexWhere((b)=>frame<b.end);if(i<0)i=old.length-1;
 final from=old[i];
 final oldIntro=old.where((b)=>b.intro).length;
 final nextIntro=next.where((b)=>b.intro).length;
 int j;
 if(from.intro){j=nextIntro==0?0:math.min(i,nextIntro-1);}
 else{j=nextIntro+((i-oldIntro)%math.max(1,next.length-nextIntro));}
 final to=next[j.clamp(0,next.length-1).toInt()];
 final fraction=((frame-from.start)/(from.end-from.start)).clamp(0.0,1.0);
 final mapped=(to.start+(to.end-to.start)*fraction).round().clamp(to.start,to.end-1);
 return Duration(microseconds:(mapped*1000000/sampleRate).round());
}

/// Click-only lead-in. BPM is the audible quarter-note tempo at playbackSpeed.
Uint8List renderTrackCountIn({required int bpm,required int beats,required int denominator,required int bars,double playbackSpeed=1}){
 if(bpm<10||bpm>400||beats<1||beats>12||![2,4,8,16].contains(denominator)||bars<1||bars>8||playbackSpeed<.5||playbackSpeed>2)throw ArgumentError('Cuenta de entrada no válida');
 final pulse=sampleRate*60/bpm*4/denominator*playbackSpeed;
 final frames=(pulse*beats*bars).round();
 if(frames>sampleRate*180)throw ArgumentError('La cuenta de entrada supera el límite de 3 minutos de audio generado. Reduce compases o aumenta BPM.');
 final pcm=Float32List(frames);
 for(var i=0;i<beats*bars;i++){
  final start=(i*pulse).round();final end=math.min(pcm.length,((i+1)*pulse).round());
  final f=i%beats==0?1500.0:1000.0;
  for(var n=0;n<math.min(end-start,(sampleRate*.045).round());n++){
   final t=n/sampleRate;pcm[start+n]=.65*math.sin(2*math.pi*f*t)*math.exp(-t*115)*math.min(1.0,n/40);
  }
 }
 return pcmWav(pcm);
}

import 'dart:ffi';
import 'dart:io';
import 'music.dart';

/// Native output is optional; other platforms keep the existing WAV renderer.
class LiveAudio {
  final DynamicLibrary _lib;
  LiveAudio._(this._lib);
  static LiveAudio? open() {
    if (!Platform.isWindows) return null;
    try {
      final path = '${File(Platform.resolvedExecutable).parent.path}${Platform.pathSeparator}tempo_audio.dll';
      final engine = LiveAudio._(DynamicLibrary.open(path));
      if (engine._version() != 4 || engine.state < -1) return null; // Verify the entry point before reporting availability.
      return engine;
    } catch (_) { return null; }
  }
  late final _version = _lib.lookupFunction<Int32 Function(),int Function()>('tf_version');
  late final _alloc = _lib.lookupFunction<Pointer<Double> Function(Int32),Pointer<Double> Function(int)>('tf_alloc');
  late final _free = _lib.lookupFunction<Void Function(Pointer<Double>),void Function(Pointer<Double>)>('tf_free');
  late final _plan = _lib.lookupFunction<Int32 Function(Pointer<Double>,Int32,Int32),int Function(Pointer<Double>,int,int)>('tf_plan');
  late final _gains = _lib.lookupFunction<Void Function(Double,Double,Double,Double,Double,Double,Double,Double),void Function(double,double,double,double,double,double,double,double)>('tf_gains_rack');
  late final _repeat = _lib.lookupFunction<Void Function(Int32),void Function(int)>('tf_repeat');
  late final _start = _lib.lookupFunction<Int32 Function(),int Function()>('tf_start');
  late final _stop = _lib.lookupFunction<Void Function(),void Function()>('tf_stop');
  late final _pause = _lib.lookupFunction<Void Function(Int32),void Function(int)>('tf_pause');
  late final _state = _lib.lookupFunction<Int32 Function(),int Function()>('tf_state');
  late final _position = _lib.lookupFunction<Double Function(),double Function()>('tf_position');
  static const _types=['kick','snare','hat','open','clap','perc','kickV','snareV','hatV','openV','clapV','percV','kickE','snareE','hatE','openE','clapE','percE','bass','piano','pad','Digital','Madera','Suave','guitar','bassPicked','epiano','mutedGuitar','strings'];
  void setPlan(MusicPlan plan, bool repeat) {
    final data=<double>[plan.timeline.length.toDouble(),plan.timeline.where((b)=>b.intro).length.toDouble()];
    for(var i=0;i<plan.timeline.length;i++){
      final b=plan.timeline[i];final events=plan.events[i];
      data.addAll([(b.end-b.start).toDouble(),events.length.toDouble()]);
      for(final e in events){final type=_types.indexOf(e.type);if(type<0)throw StateError('Instrumento desconocido: ${e.type}');data.addAll([e.frame.toDouble(),type.toDouble(),e.midi.toDouble(),e.channel.toDouble(),e.strength]);}
    }
    final ptr=_alloc(data.length);
    if(ptr==nullptr)throw StateError('No se pudo reservar memoria para el motor.');
    try {
      ptr.asTypedList(data.length).setAll(0,data);
      if(_plan(ptr,data.length,repeat?1:0)!=0)throw StateError('El motor rechazó el plan musical.');
    }finally{_free(ptr);}
  }
  void gains(SessionConfig c)=>_gains(c.clickVol,c.subVol,c.accentVol,c.drumsVol,c.bassVol,c.pianoVol,c.guitarVol,c.padVol);
  void repeat(bool v)=>_repeat(v?1:0);
  void start(){final code=_start();if(code!=0)throw StateError('No se pudo abrir la salida de audio ($code).');}
  void stop()=>_stop();
  void pause(bool v)=>_pause(v?1:0);
  int get state=>_state();
  double get position=>_position();
}

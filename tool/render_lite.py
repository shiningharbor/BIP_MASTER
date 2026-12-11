"""Generate a compact mono sample bank from a user-supplied SF2 via FluidSynth.
The bundled example was generated from TimGM6mb.sf2. Run only when rebuilding the pack.
"""
import ctypes as C, ctypes.util, argparse, wave, math, array
from pathlib import Path
P=C.c_void_p; I=C.c_int; D=C.c_double; S=C.c_char_p

def render(sf2, output, library=None):
    lib=C.CDLL(library or ctypes.util.find_library('fluidsynth') or 'libfluidsynth-3.dll')
    def fn(name, ret, *args):
        f=getattr(lib,name);f.restype=ret;f.argtypes=args;return f
    settings=fn('new_fluid_settings',P)(); setnum=fn('fluid_settings_setnum',I,P,S,D);setint=fn('fluid_settings_setint',I,P,S,I)
    rate=22050;setnum(settings,b'synth.sample-rate',rate);setnum(settings,b'synth.gain',.8);setint(settings,b'synth.reverb.active',0);setint(settings,b'synth.chorus.active',0)
    synth=fn('new_fluid_synth',P,P)(settings); load=fn('fluid_synth_sfload',I,P,S,I);sid=load(synth,str(sf2).encode(),1)
    if sid<0:raise RuntimeError('No se pudo abrir SF2')
    select=fn('fluid_synth_program_select',I,P,I,I,I,I);on=fn('fluid_synth_noteon',I,P,I,I,I);off=fn('fluid_synth_noteoff',I,P,I,I);silence=fn('fluid_synth_all_sounds_off',I,P,I);write=fn('fluid_synth_write_s16',I,P,I,P,I,I,P,I,I)
    def make(path,bank,program,note,hold,tail,vel):
        channel=9 if bank==128 else 0
        silence(synth,channel)
        if select(synth,channel,sid,bank,program)!=0:
            if bank!=128 or select(synth,channel,sid,bank,0)!=0:raise RuntimeError(f'Preset ausente {bank}:{program}')
        on(synth,channel,note,vel);samples=[]
        for seconds,release in [(hold,False),(tail,True)]:
            if release:off(synth,channel,note)
            n=round(seconds*rate);l=(C.c_int16*n)();r=(C.c_int16*n)();write(synth,n,l,0,1,r,0,1);samples.extend((a+b)/2 for a,b in zip(l,r))
        peak=max(map(abs,samples));
        if peak<10:raise RuntimeError(f'Muestra silenciosa {path}')
        # Remove initial silence but preserve a small attack; smooth the truncated tail.
        start=next(i for i,v in enumerate(samples) if abs(v)>peak*.003);samples=samples[max(0,start-8):];peak=max(map(abs,samples));scale=25000/peak
        data=array.array('h',(round(v*scale*min(1,i/12,(len(samples)-i-1)/350)) for i,v in enumerate(samples)))
        import sys
        if sys.byteorder!='little':data.byteswap()
        path.parent.mkdir(parents=True,exist_ok=True)
        with wave.open(str(path),'wb') as w:w.setparams((1,2,rate,0,'NONE','not compressed'));w.writeframes(data.tobytes())
    for name,program,notes,hold,tail in [
        ('bass',33,range(36,67,6),.36,.17),('bassPicked',34,range(36,67,6),.36,.17),
        ('piano',0,range(60,91,6),.72,.35),('epiano',4,range(60,91,6),.72,.35),
        ('guitar',27,range(60,73,4),.38,.2),('mutedGuitar',28,range(60,73,4),.21,.15),
        ('pad',89,range(60,91,6),1.7,.4),('strings',48,range(60,91,6),1.7,.4)]:
        for note in notes:make(output/f'{name}_{note}.wav',0,program,note,hold,tail,88)
    for kit,program in [('studio',0),('vintage',0),('electro',0)]:
        for name,note,dur in [('kick',36,.45),('snare',38,.45),('hat',42,.22),('open',46,.85),('clap',39,.4),('perc',45,.55)]:
            make(output/kit/f'{name}.wav',128,program,note,dur,.12,100 if kit=='studio' else 80 if kit=='vintage' else 115)
    fn('delete_fluid_synth',None,P)(synth);fn('delete_fluid_settings',None,P)(settings)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('sf2',type=Path);p.add_argument('output',type=Path);p.add_argument('--library');a=p.parse_args();render(a.sf2,a.output,a.library)

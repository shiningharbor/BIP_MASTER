"""Build a small DRSKit mono kit from the original DrumGizmo XML/WAV distribution.
Reads an extracted directory or ZIP. Uses GM note mapping; no dependencies beyond Python.
"""
import argparse, io, os, posixpath, re, struct, wave, zipfile, xml.etree.ElementTree as ET
from pathlib import Path

def convert(raw, channels, seconds):
    # Handle WAVE_FORMAT_EXTENSIBLE PCM too, without relying on Python 3.12 wave support.
    if raw[:4]!=b'RIFF' or raw[8:12]!=b'WAVE':raise ValueError('No es WAV RIFF')
    chunks={};i=12
    while i+8<=len(raw):
        tag=raw[i:i+4];size=struct.unpack_from('<I',raw,i+4)[0];chunks[tag]=raw[i+8:i+8+size];i+=8+size+(size%2)
    fmt=chunks[b'fmt '];code,n,rate,_,align,bits=struct.unpack_from('<HHIIHH',fmt)
    if code==65534 and len(fmt)>=40:code=struct.unpack_from('<H',fmt,24)[0]
    if code!=1 or bits not in (16,24,32) or align!=n*(bits//8):raise ValueError('Se requiere WAV PCM 16/24/32 bits')
    data=chunks[b'data'];frames=min(len(data)//align,int(rate*seconds));width=bits//8
    channels=[(c,w) for c,w in channels if 0<=c<n]
    if not channels:raise ValueError('Canales de micrófono no válidos')
    result=[]
    for j in range(round(frames*22050/rate)):
        k=min(frames-1,round(j*rate/22050))*align
        result.append(sum(int.from_bytes(data[k+c*width:k+(c+1)*width],'little',signed=True)*w for c,w in channels))
    peak=max(map(abs,result),default=0)
    if not peak:raise ValueError('Muestra sin audio')
    return b''.join(struct.pack('<h',round(v*25000/peak*min(1,j/12,(len(result)-j-1)/350))) for j,v in enumerate(result))

def import_kit(source,dst):
    z=zipfile.ZipFile(source) if source.is_file() else None
    try:
        names=z.namelist() if z else [p.relative_to(source).as_posix() for p in source.rglob('*') if p.is_file()]
        lookup={n.lower():n for n in names}
        def read(name):
            path=lookup[posixpath.normpath(name.replace('\\','/')).lower()]
            return z.read(path) if z else (source/path).read_bytes()
        def xml(name):return ET.fromstring(read(name))
        def relative(name,child):return posixpath.normpath(posixpath.join(posixpath.dirname(name),child.replace('\\','/')))
        kits=[];maps=[]
        for n in names:
            if n.lower().endswith('.xml'):
                try:r=xml(n)
                except (ET.ParseError,KeyError):continue
                if r.tag=='drumkit':kits.append((n,r))
                elif r.tag in ('midimap','midimapping'):maps.append((n,r))
        if not kits:raise ValueError('No se encontró un XML drumkit. Usa la versión original DrumGizmo (no SFZ/FLAC).')
        kit_name,kit=max(kits,key=lambda x:('full' in x[0].lower(),len(x[1].findall('.//instrument'))))
        inst={e.get('name'):relative(kit_name,e.get('file')) for e in kit.findall('.//instrument') if e.get('file') and e.get('name')}
        mapping={}
        if maps:
            _,m=max(maps,key=lambda x:('full' in x[0].lower(),len(x[1].findall('.//map'))))
            for e in m.iter():
                if e.get('note') and e.get('instr'):mapping[int(e.get('note'))]=e.get('instr')
        print('Kit:',kit_name,'Instrumentos:',', '.join(inst))
        slots=[('kick',[36,35],r'kick|kdrum|bassdrum',r'kick|kdrum',.9),('snare',[38,40],r'snare',r'snare.*top|snare',1.0),('hat',[42],r'hihat.*(closed|close)|closed.*hat',r'hi.?hat',.5),('open',[46],r'hihat.*open|open.*hat',r'hi.?hat|overhead',1.5),('perc',[45,47,48,50,43,41],r'tom',r'tom',1.0)]
        results={};logs=[]
        for slot,notes,pattern,mic,secs in slots:
            key=next((mapping[n] for n in notes if mapping.get(n) in inst),None)
            if key is None:key=next((n for n in inst if re.search(pattern,n,re.I)),None)
            if key is None:raise ValueError(f'No se pudo identificar {slot}. Revisa el listado del kit.')
            path=inst[key];r=xml(path);samples=[s for s in r.findall('.//sample') if s.findall('audiofile')]
            if not samples:raise ValueError(f'Sin muestras: {key}')
            def power(s):
                try:return float(s.get('power','0'))
                except ValueError:return 0
            sample=sorted(samples,key=power)[int((len(samples)-1)*.7)]
            files=sample.findall('audiofile');close=next((a for a in files if re.search(mic,a.get('channel',''),re.I)),files[0]);fname=relative(path,close.get('file'))
            ch=int(close.get('filechannel','1'))-1;mix=[(ch,1.)]
            for a in files:
                if a.get('file')==close.get('file') and re.search('amb|overhead',a.get('channel',''),re.I) and a!=close:mix.append((int(a.get('filechannel','1'))-1,.12))
            results[slot]=convert(read(fname),mix,secs);logs.append(f'{slot}: {key} / {fname} / canal {ch+1}')
        dst.mkdir(parents=True,exist_ok=True)
        for slot,raw in results.items():
            with wave.open(str(dst/f'{slot}.wav'),'wb') as w:w.setparams((1,2,22050,0,'NONE','not compressed'));w.writeframes(raw)
        # DRSKit has no handclap: Lite remains the fallback unless a user override exists.
        (dst/'DRSKit_CREDITS.txt').write_text('DRSKit — Lars Muldjord, Bent Bisballe Nyeng / DrumGizmo team; kit lent by Jes Eiler / DRSDrums.\nCC BY 4.0 https://creativecommons.org/licenses/by/4.0/\nSource: https://www.drumgizmo.org/\nAdaptation: selected hits, microphone mix, mono 22050 Hz, trimmed and normalized by TempoForge.\n'+'\n'.join(logs),encoding='utf8')
        print(f'Importados {len(results)} sonidos en {dst}. Clap conserva el sonido Lite. Reinicia TempoForge.')
    finally:
        if z:z.close()
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('source',type=Path,help='Carpeta o ZIP original DRSKit con XML y WAV');p.add_argument('--output',type=Path);a=p.parse_args()
    if a.output is None and not os.environ.get('LOCALAPPDATA'):p.error('Usa --output fuera de Windows')
    dst=a.output or Path(os.environ['LOCALAPPDATA'])/'TempoForge'/'samples'/'studio'
    import_kit(a.source,dst)

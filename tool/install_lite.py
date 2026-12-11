"""Install the supplied small WAV bank into TempoForge's Windows user data."""
import os, shutil
from pathlib import Path
src=Path(__file__).resolve().parents[1]/'soundpack'/'lite'
if not src.is_dir():raise SystemExit('Falta soundpack/lite. Extrae el ZIP completo de la actualización.')
if not os.environ.get('LOCALAPPDATA'):raise SystemExit('Ejecuta este instalador en Windows.')
dst=Path(os.environ['LOCALAPPDATA'])/'TempoForge'/'samples'/'lite'
shutil.copytree(src,dst,dirs_exist_ok=True)
shutil.copy2(src.parent/'source'/'GPL-2.txt',dst/'GPL-2.txt')
shutil.copy2(src.parent/'source'/'COPYRIGHT.txt',dst/'COPYRIGHT.txt')
print(f'Banco Lite instalado: {dst} ({sum(p.stat().st_size for p in dst.rglob("*.wav"))/1048576:.2f} MiB). Reinicia TempoForge.')

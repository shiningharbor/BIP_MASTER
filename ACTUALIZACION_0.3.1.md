# TempoForge 0.3.1 – Clean Audio / Sample Preview
Parche sobre 0.3. Cerrar TempoForge antes de reemplazar archivos.

## Instalación
Desde la raíz del proyecto, con una copia de lib y native:

```powershell
Expand-Archive -Path "$HOME\Downloads\TempoForge_0.3.1_Clean_Audio.zip" -DestinationPath . -Force
flutter clean
flutter pub get
flutter analyze
flutter test
flutter run -d windows
```

No cambia music.dart, las pruebas Dart, las dependencias ni CMake. La configuración de setup_audio.py de 0.3 debe estar ya aplicada. Si no lo está, ejecutar `python tool/setup_audio.py`.

## Cambios
- Elimina waveshaping x/(1+abs(x)) permanente. Mezcla lineal con ganancia global 0.62 y protección de picos a 0.88 FS (aprox. -1.1 dBFS). No es un limitador true-peak. Reduce el nivel de los clicks y las colas solapadas del bajo.
- Recupera envolventes y timbres similares al motor WAV 0.2/0.3, sin intentar una copia exacta de su RNG.
- Windows WinMM: cola circular de seis bloques de 512 muestras (aprox. 70 ms de capacidad, no latencia medida); precarga con dispositivo pausado; prioridad de hilo elevada moderadamente. La salida sigue siendo mono 44.1 kHz.
- Interruptor para elegir WAV o motor nativo, después de detener. El modo WAV sigue usando sintetizador Dart, sin muestras externas.
- Jam: columnas independientes, control de volumen de clicks si está activo el metrónomo. Se conservan modos y progresiones.

## Añadir tus propios sonidos (Windows, solo motor nativo)
Cierra la aplicación por completo antes de añadir/cambiar archivos; la caché se reinicia al abrirla. Crea estas carpetas:

```powershell
$sampleDir = Join-Path $env:LOCALAPPDATA 'TempoForge\samples'
New-Item -ItemType Directory -Force -Path $sampleDir, (Join-Path $sampleDir 'studio'), (Join-Path $sampleDir 'vintage'), (Join-Path $sampleDir 'electro') | Out-Null
explorer.exe $sampleDir
```

Cada carpeta de kit admite archivos kick.wav, snare.wav, hat.wav, open.wav, clap.wav y perc.wav. Elige Studio, Vintage o Electro en Jam según la carpeta. Pueden faltar archivos: el motor usa su sonido interno en ese caso. Para instrumentos melódicos, en la raíz samples usa bass_45.wav (A2), piano_60.wav (C4) y pad_60.wav (C4). Se prioriza una grabación de la nota exacta, por ejemplo bass_40.wav (E2); si no existe, se transpone la nota de referencia por resampling hasta ±24 semitonos. Si tampoco existe, se sintetiza. Los archivos deben contener una nota o golpe aislado, no una canción ni un loop. WAV RIFF PCM entero de 16 o 24 bits, mono/estéreo, 8–192 kHz. Se convierte a mono, 44.1 kHz, se ajustan picos y se aplican fades. Máximo 4 segundos procesados por voz, 32 MB por archivo; no admite WAV float/extensible, SF2, SFZ, MP3, capas de intensidad ni round robin. No se incluyen grabaciones de terceros. Solo usa muestras que tengas derecho de usar y redistribuir; guarda los créditos y las licencias.

Fuentes: VCSL (CC0): https://versilian-studios.com/vcsl/ ; DRSKit (CC BY 4.0): https://sfzinstruments.github.io/drums/drs_kit/ . Los kits SFZ pueden contener múltiples archivos; exporta o elige los golpes aislados con formato compatible, no copies el SFZ directamente. FluidSynth sería una posible integración posterior para instrumentos SF2.

## Validación
10 comprobaciones C++ ejecutadas en Linux (ver native/TEST_RESULTS.txt); incluye mezcla lineal, picos y WAV. No se ha compilado la DLL en Windows ni ejecutado Flutter en este entorno. Se conservan las 25 pruebas Dart de 0.3; vuelve a ejecutarlas. Compara el mismo ritmo y los mismos volúmenes en modo nativo y WAV; prueba primero a volumen físico bajo. Si cruje con un único canal y niveles bajos, puede ser un problema del backend o del dispositivo, no de saturación de mezcla. Reporta si ocurre con metrónomo solo, batería sola, ambos motores o solamente nativo. Si la nueva latencia se nota en cambios, medir y ajustar tras verificar estabilidad.

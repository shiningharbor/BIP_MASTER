# TempoForge 0.3 — Live Audio + Jam Studio

Parche para el proyecto **0.2** que ya funciona en Windows. Conserva el `pubspec.yaml`, el lockfile, los permisos, la configuración de Android y Windows, y el almacenamiento local. No es un instalador ni un binario compilado.

## Aplicar desde PowerShell

1. Cierra TempoForge (si corre con `flutter run`, pulsa `q`).
2. Descarga `TempoForge_0.3_Live_Jam.zip` en Descargas.
3. Desde la raíz de tu proyecto:

```powershell
$backup = Join-Path $PWD ("backup_0_2_" + (Get-Date -Format "yyyyMMdd_HHmmss"))
New-Item -ItemType Directory -Path $backup | Out-Null
Copy-Item .\lib "$backup\lib" -Recurse
Copy-Item .\test "$backup\test" -Recurse
Copy-Item .\windows\CMakeLists.txt "$backup\CMakeLists.txt"
Expand-Archive -Path "$HOME\Downloads\TempoForge_0.3_Live_Jam.zip" -DestinationPath . -Force
python tool/setup_audio.py
flutter clean
flutter pub get
flutter analyze
flutter test
flutter run -d windows
```

El script agrega una única llamada `add_subdirectory` al final de `windows/CMakeLists.txt`, y guarda `CMakeLists.txt.pre_audio03.bak`. Es idempotente. No reinstales dependencias. No hace falta descargar CMake o Visual Studio nuevamente si 0.2 ya se ejecuta. La DLL `tempo_audio.dll` se compila durante la construcción de Windows y se instala junto al ejecutable. Si la DLL no se encuentra o no se abre el dispositivo, se usa el motor anterior de WAV. Comprueba el texto bajo el transporte: **Audio en vivo · PCM nativo**. Si aparece **Modo WAV**, el motor nuevo no está activo. En Android y demás plataformas se conserva el motor WAV (la implementación nativa de esas plataformas queda pendiente).

## Live Audio

- C++17, salida PCM mono a 44.1 kHz por WinMM/waveOut, FFI incluido en Dart, sin paquetes nuevos.
- Cuatro búferes de 256 muestras (aprox. 23 ms de audio en cola, más la latencia de Windows/dispositivo). El hilo de audio no depende de temporizadores de Flutter.
- El mismo plan de eventos musicales alimenta el nuevo motor y el renderizador WAV de respaldo. Las voces sintetizadas se preparan y cachean fuera del procesamiento de muestras. El motor Windows mezcla voces activas, suaviza volúmenes y usa saturación suave.
- Los cambios estructurales se revisan como máximo una vez cada 60 ms mientras se editan. Se intercambia el plan sin cerrar el dispositivo ni reconstruir un archivo WAV; se conserva la fase fraccionaria del compás. Los siguientes eventos siguen el nuevo plan. Los sonidos ya iniciados pueden seguir sonando hasta su cola; los instrumentos melódicos tienen una liberación breve en cada cambio de compás. Los volúmenes se actualizan por bloques y se suavizan.
- La cuenta de entrada se toca una sola vez por sesión en el motor nativo. La repetición continúa desde el primer compás musical.
- BPM exactos escritos con teclado (Enter). El motor nativo está pensado para el metrónomo, entrenador, editor rítmico y Jam. El reproductor de pistas, el afinador y el oído siguen usando sus sistemas anteriores.
- Es una primera implementación de streaming: no se ha medido la latencia ni probado la continuidad de salida con dispositivos Windows; WinMM no es el backend WASAPI/ASIO de una DAW profesional. No garantiza cero cortes. La posición de la interfaz refleja el audio programado (puede adelantarse al audio audible).

## Jam Studio

- 12 raíces × 9 escalas (108 combinaciones): mayor, menor natural, menor armónica, menor melódica ascendente, dórico, frigio, lidio, mixolidio y locrio. Las plantillas modales se reconstruyen a partir de las notas de la escala y generan triadas o séptimas reales. Se mantiene la representación de grado con referencia mayor y alteración, compatible con los presets previos.
- Cinco plantillas adaptativas: Circular, Oscura, Cadencia, Vamp, Clásica. Las plantillas originales siguen disponibles. Algunas plantillas originales cambian la escala al seleccionarlas; cambiar la escala adapta la plantilla actual o reemplaza una personalizada por Circular. El editor fijo permite volver a alterar acordes y duraciones manualmente.
- Fijo, Diatónico, Armonizado, Modulación (cada 2/4/8/16 compases, dominante preparatoria), Caos (cambia raíz, acorde, escala, tempo; ritmo y compás opcionales). Las secuencias aleatorias usan una semilla; el ciclo repite la misma secuencia hasta pulsar Nueva variación. No es generación infinita de material nuevo sin intervención.
- Ambientes: Post-punk nocturno, Shoegaze etéreo, Funk dórico, Jazz nocturno, New wave, Sorpréndeme. Ajustan tempo, progresión, instrumento, groove y configuración de práctica. Cambian también ajustes de entrenamiento compartidos para comenzar con una sesión sencilla.
- 21 grooves (15 anteriores + gothic rock, coldwave, shoegaze, new wave, disco, garage rock); kits Studio, Vintage, Electro (síntesis original, sin muestras comerciales); bajo Auto, Raíz y quinta, Corcheas, Octavas, Walking y Sincopado; teclado Acordes, Pad, Arpegio, Contratiempo; fills de batería cada 2/4/8/16 compases y ajuste de intensidad. El patrón de walking es un patrón de notas del acorde, no un arreglista de líneas de bajo jazz completo. Los grooves en otros compases se distribuyen por fracción del compás; no son patrones estilísticos específicos de cada métrica.
- Pantalla central: acorde actual, grado y notas, tonalidad activa, compás, ritmo, siguiente acorde y mapa de acordes. El desafío revela el siguiente acorde al último pulso. En Caos o con acordes prestados, la escala mostrada es de referencia, no necesariamente contiene todas las notas del acorde.
- Se mantiene el botón Guardar para conservar configuraciones locales; incluye nuevos ajustes de armonía y arreglo. No se agrega una cuenta ni sincronización en la nube.

## Pistas

Conserva la cuenta de entrada 0–8 compases de la versión 0.2, y añade loop A–B: durante la pista marca A, avanza y marca B (al menos 200 ms después y antes del final), activa Repetir fragmento. El loop A–B depende de la posición del reproductor y no tiene precisión a nivel de muestra; no repite la cuenta de entrada. BPM sigue siendo manual; detección automática de BPM, time-stretch garantizado y atajos globales quedan pendientes.

## Validación

- Se conservan las 17 pruebas Dart que pasaron en 0.2; se agregan 8 (25 en total): modos, acordes, modulación, caos, plan de eventos, cuenta de entrada y arreglo. No se ejecutaron en el entorno de entrega, porque no contiene Flutter ni Dart.
- El núcleo C++ (`native/audio_core_test.cpp`) sí se compiló y ejecutó en Linux con GCC, incluyendo ASan y UBSan. Pasaron seis comprobaciones: cambio de tempo conservando fase y evento, loop sin intro, finalización, mute, ganancia en reproducción, voces finitas y cacheadas. La prueba no ejecuta el backend WinMM. El script de configuración se comprobó dos veces y se verificó que CMake genera correctamente un proyecto de ejemplo.
- Para validar Windows: `flutter analyze`, `flutter test`, `flutter run -d windows`. Comprueba el texto de PCM nativo. Cambia 120 → 160 BPM mientras suena; modifica acentos y el mezclador; prueba pausa, reanudar y detención, cambia entre metrónomo y Jam y luego abre una pista. Prueba Do mayor → Do menor y verifica el mapa de acordes, los fills, los presets y el loop A–B.

## Volver a 0.2

Cierra la aplicación; restaura `lib` y `test` desde la copia anterior (o vuelve a aplicar el ZIP 0.2); restaura `windows/CMakeLists.txt` de `CMakeLists.txt.pre_audio03.bak`; ejecuta `flutter clean`, `flutter pub get` y `flutter run -d windows`. La configuración de los presets conserva las claves antiguas. La biblioteca de ritmos nueva puede quedar seleccionada en los presets si se guardaron en 0.3; en 0.2 vuelve a elegir un ritmo anterior.
